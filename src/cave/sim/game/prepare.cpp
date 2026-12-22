// SPDX-License-Identifier: GPL-3.0-or-later
#include "VFixedLoad.h"
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <iostream>
#include <iterator>
#include <stdexcept>
#include <vector>
using Bytes = std::vector<uint8_t>;
static uint64_t ticks = 0;
double sc_time_stamp() { return static_cast<double>(ticks); }

// The physical SDRAM stores six non-overlapping windows from the MiSTer address map.
static size_t physical_sdram(uint32_t address) {
    struct Window { uint32_t logical, physical, size; };
    constexpr size_t MiB = 1u << 20;
    for (auto window : {Window{0,0,5}, Window{8,5,4}, Window{16,9,8},
                        Window{32,17,4}, Window{48,21,13}, Window{64,34,30}}) {
        if (address >= window.logical * MiB && address < (window.logical + window.size) * MiB)
            return (address - window.logical * MiB) + window.physical * MiB;
    }
    throw std::runtime_error("ROM loader wrote outside the Pocket SDRAM map");
}
static void save(const char* name, const Bytes& bytes) {
    std::ofstream out(name, std::ios::binary);
    if (!out.write(reinterpret_cast<const char*>(bytes.data()), bytes.size()))
        throw std::runtime_error(name);
}
int main(int argc, char** argv) {
    try {
        if (argc != 2) throw std::runtime_error("Usage: prepare <game.rom>");
        std::ifstream input(argv[1], std::ios::binary);
        Bytes rom((std::istreambuf_iterator<char>(input)), {});
        if (rom.size() < 2 || (rom[0]!=11 && rom[0]!=12 && rom[0]!=22 && rom[0]!=23 && rom[0]!=24 && rom[0]!=28 && rom[0]!=29) || rom[1] != 0)
            throw std::runtime_error("Expected a packed Type 1 PGM profile");
        Bytes sdram(64u << 20), cram(16u << 20), headers{rom[0], rom[1]};
        uint64_t payload = 0, expected_cram = 0, sbytes = 0, cbytes = 0;
        for (size_t off = 2; off < rom.size();) {
            if (rom.size() - off < 9) throw std::runtime_error("Truncated region header");
            uint32_t size = 0;
            for (size_t i = 1; i <= 4; ++i) size = (size << 8) | rom[off+i];
            if (size < 8 || size > rom.size() - off - 9) throw std::runtime_error("Invalid region size");
            if (rom[off] == 9) expected_cram += size;
            headers.push_back(rom[off]);
            headers.insert(headers.end(), {0,0,0,8});
            headers.insert(headers.end(), rom.begin()+off+5, rom.begin()+off+17);
            off += 9 + size;
            payload += size;
        }
        VFixedLoad loader;
        auto tick = [&] {
            ++ticks;
            loader.clk = 0; loader.eval();
            loader.clk = 1; loader.eval();
            if (loader.dwrite) {
                if (loader.daddr < 0x3c000000 || loader.daddr > 0x3cfffff8)
                    throw std::runtime_error("ROM loader wrote outside Pocket CRAM");
                size_t offset = loader.daddr & 0xffffff;
                for (unsigned i = 0; i < 8; ++i) cram[offset+i] = loader.ddata >> (8*i);
                cbytes += 8;
            }
            if (loader.sreq != loader.sack) {
                if (loader.srw || loader.sbe != 3) throw std::runtime_error("Unexpected ROM loader SDRAM request");
                size_t offset = physical_sdram(loader.saddr);
                sdram.at(offset) = loader.sdata;
                sdram.at(offset+1) = loader.sdata >> 8;
                loader.sack = loader.sreq;
                sbytes += 2;
            }
        };
        for (uint8_t byte : rom) {
            loader.data = byte; loader.wr = 1; tick(); loader.wr = 0;
            unsigned wait = 0;
            while (loader.wait_out) {
                tick();
                if (++wait > 1024) throw std::runtime_error("ROM loader stalled");
            }
        }
        if (sbytes + cbytes != payload || expected_cram != 16384 || cbytes != expected_cram)
            throw std::runtime_error("Unexpected transfer length");
        save("sim-sdram.bin", sdram); save("sim-cram.bin", cram); save("sim-headers.bin", headers);
        std::cout << "Loaded " << sbytes << " SDRAM bytes and " << cbytes << " CRAM bytes.\n";
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
