// Verilator regression for the APF target-read interface. No game ROM required.
#include "Vpgm_slot_stream.h"
#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <stdexcept>

double sc_time_stamp() { return 0; }

constexpr unsigned block_bytes = 16384;
static uint8_t pattern(unsigned index) {
    uint32_t x = (index + 1) * 0x9e3779b9u;
    return static_cast<uint8_t>((x >> 24) ^ (x >> 11));
}

static void run(unsigned size, unsigned failed_reads, bool permanent_failure, bool skip_busy = false) {
    Vpgm_slot_stream d;
    d.bridge_clk = d.sys_clk = d.pll_locked = d.all_complete = 0;
    d.slot_size = d.bridge_wr = d.bridge_addr = d.bridge_data = 0;
    d.target_ack = d.target_done = d.target_error = d.byte_wait = 0;
    d.eval();

    unsigned requests = 0, received = 0, offset = 0, length = 0;
    unsigned host_phase = 0, host_word = 0, fail_remaining = failed_reads;
    unsigned random = 0x71c9a73u;
    bool current_failed = false;
    for (unsigned t = 0; t < 2400000; ++t) {
        // Host and FPGA clocks have different frequencies and relative phase.
        bool bridge = (t % 10) < 5;
        bool sys = (t % 7) < 3;
        bool host_edge = bridge && !d.bridge_clk;
        bool sys_edge = sys && !d.sys_clk;
        if (!bridge && d.bridge_clk) {
            d.all_complete = t >= 65; // level from host 008F
            d.pll_locked = t >= 115;
            d.slot_size = t >= 195 ? size : 0; // table response arrives late
            d.bridge_wr = 0;
            if (host_phase == 1) {
                d.target_done = 0;
                d.target_error = 0;
                d.target_ack = !skip_busy;
                host_phase = 2;
            } else if (host_phase == 2) {
                // Include gaps between writes and pad the final bridge word.
                if ((t / 10) % 5 != 0) {
                    uint32_t word = 0;
                    for (unsigned lane = 0; lane < 4; ++lane) {
                        unsigned i = 4 * host_word + lane;
                        uint8_t b = i < length ? pattern(offset + i) : 0xee;
                        word = (word << 8) | (current_failed ? uint8_t(~b) : b);
                    }
                    d.bridge_wr = 1;
                    d.bridge_addr = host_word * 4;
                    d.bridge_data = word;
                    if (++host_word == (length + 3) / 4) host_phase = 3;
                }
            } else if (host_phase == 3) {
                d.target_done = 1; // sticky until next target operation begins
                d.target_ack = 0;
                d.target_error = current_failed ? 2 : 0;
                host_phase = 0;
            }
        }

        if (!sys && d.sys_clk) {
            random = random * 1664525u + 1013904223u;
            d.byte_wait = ((random >> 26) < 21) || (t % 823 < 43);
        }
        d.eval();
        if (sys_edge && d.byte_strobe) {
            if (d.byte_wait || received >= size || d.byte_data != pattern(received))
                throw std::runtime_error("Incorrect byte, byte order, or violated backpressure");
            ++received;
        }
        d.bridge_clk = bridge;
        d.sys_clk = sys;
        d.eval();
        if (host_edge && d.target_read) {
            if (host_phase != 0 || t < 195) throw std::runtime_error("Premature request");
            offset = d.file_offset;
            length = d.target_length;
            if (offset != received || length != std::min(block_bytes, size - offset))
                throw std::runtime_error("Bad target offset or length");
            ++requests;
            current_failed = fail_remaining != 0;
            if (current_failed) --fail_remaining;
            host_word = 0;
            host_phase = 1;
        }
        if (d.read_error || d.stream_loaded) {
            bool success = d.stream_loaded && !d.read_error && received == size &&
                requests == failed_reads + (size + block_bytes - 1) / block_bytes;
            bool expected_error = d.read_error && !d.stream_loaded && received == 0 &&
                requests == 3;
            if (permanent_failure ? !expected_error : !success)
                throw std::runtime_error("Unexpected completion or error");
            std::printf("PASS %u bytes, %u APF requests, %u consumed, error=%d\n",
                        size, requests, received, int(d.read_error));
            // Exercise both terminal states on real clock edges. Both sticky
            // flags must clear and the host must not issue a read during reset.
            d.pll_locked = 0;
            for (unsigned edge = 0; edge < 8; ++edge) {
                d.bridge_clk = d.sys_clk = 0;
                d.eval();
                d.bridge_clk = d.sys_clk = 1;
                d.eval();
            }
            if (d.stream_loaded || d.read_error || d.target_read || d.byte_strobe || d.file_offset)
                throw std::runtime_error("Slot stream failed to clear on memory reset");
            d.final();
            return;
        }
    }
    throw std::runtime_error("Timed out waiting for transfer");
}

int main() {
    try {
        run(1, 0, false);
        run(block_bytes, 0, false);
        run(2 * block_bytes + 7, 0, false);
        run(block_bytes + 1, 2, false);
        run(block_bytes + 1, 3, true);
        run(2 * block_bytes + 7, 0, false, true);
        run(block_bytes + 1, 2, false, true);
        run(block_bytes + 1, 3, true, true);
    } catch (const std::exception& err) {
        std::fprintf(stderr, "FAIL: %s\n", err.what());
        return 1;
    }
    return 0;
}
