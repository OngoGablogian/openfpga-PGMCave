// SPDX-License-Identifier: GPL-3.0-or-later
#include "VPocket.h"
#include "verilated_save.h"

#if defined(_MSC_VER)
#include <fcntl.h>
#endif
#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdlib>
#include <cstdio>
#include <fstream>
#include <iostream>
#include <iterator>
#include <stdexcept>
#include <sstream>
#include <string>
#include <vector>

static uint64_t half_steps = 0;
double sc_time_stamp() { return static_cast<double>(half_steps) * 5.0; }

struct Devices {
    std::vector<uint16_t> sdram = std::vector<uint16_t>(32u << 20);
    std::vector<uint16_t> cram = std::vector<uint16_t>(8u << 20);
    std::array<unsigned,4> rows{};
    std::array<uint16_t,8> pending{};
    uint8_t pending_valid = 0;
    uint8_t fast_dq = 0;
    uint32_t cram_address = 0;
    uint64_t cycle = 0, reads = 0;

    static void load(const char* path, std::vector<uint16_t>& words) {
        std::ifstream file(path,std::ios::binary);
        std::array<uint8_t,8192> bytes;
        for (size_t base = 0; base < words.size(); base += bytes.size()/2) {
            if (!file.read(reinterpret_cast<char*>(bytes.data()), bytes.size()))
                throw std::runtime_error(std::string("Missing or truncated ") + path);
            for (size_t i=0; i < bytes.size()/2; ++i)
                words[base+i] = bytes[i*2] | (uint16_t(bytes[i*2+1]) << 8);
        }
    }
    static void store(uint16_t& word, uint16_t value, unsigned mask) {
        if (mask & 1) word = (word & 0xff00) | (value & 0x00ff);
        if (mask & 2) word = (word & 0x00ff) | (value & 0xff00);
    }
    void clock(VPocket& p) {
        ++cycle;
        if (!p.ce0 || !p.ce1) {
            if (!p.adv && !p.cre) cram_address = (uint32_t(p.ce0)<<22) | (uint32_t(p.ca)<<16) | p.cq;
            if (!p.cre && p.adv && !p.we) store(cram[cram_address],p.cq,(!p.ub<<1)|!p.lb);
            if (!p.oe) p.cin = cram[cram_address];
        }
        if (p.cmd==3) rows[p.ba] = p.sa;
        if (p.cmd==4 || p.cmd==5) {
            unsigned base = (uint32_t(p.sa&512)<<15) | (uint32_t(p.ba)<<22) | (rows[p.ba]<<9) | (p.sa&511);
            if (p.cmd==4) store(sdram[base],p.sdq,(~p.dqm)&3);
            else {
                ++reads;
                for (unsigned i=0; i<4; ++i) {
                    unsigned slot = (cycle+3+i)&7;
                    pending[slot] = sdram[(base&~3u)|((base+i)&3)];
                    pending_valid |= uint8_t(1u<<slot);
                }
            }
        }
        // The device relinquishes DQ when its burst ends. Preserve the last
        // driven value to exercise the observed board's bus-retention case.
        if (pending_valid & (1u<<(cycle&7))) p.sdev = pending[cycle&7];
        pending_valid &= uint8_t(~(1u<<(cycle&7)));
        pending[cycle&7] = 0;
    }
};

struct Screen {
    std::vector<uint8_t> pixels;
    std::array<bool,4096> colors{};
    unsigned frame=0, stop, last_keys=0;
    std::vector<unsigned> coin, start;
    std::vector<unsigned> action_frames;
    bool enabled=false, last_vs=false, raster_transition=false;
    static std::vector<unsigned> pulses(const std::string& spec) {
        std::vector<unsigned> frames;
        std::istringstream input(spec);
        std::string field;
        while (std::getline(input,field,',')) {
            unsigned n=std::stoul(field);
            if (n) frames.push_back(n);
        }
        return frames;
    }
    bool pressed(const std::vector<unsigned>& frames) const {
        return std::any_of(frames.begin(),frames.end(),[this](unsigned n) { return frame>=n && frame-n<4; });
    }
    Screen(unsigned count, const std::string& coin_frame, const std::string& start_frame):
        stop(count), coin(pulses(coin_frame)), start(pulses(start_frame)) { pixels.reserve(448*224*3); }

    void clock(VPocket& p, uint64_t reads) {
        if (!enabled) return;
        if (p.de) {
            unsigned rgb = p.rgb;
            colors[((rgb>>12)&3840)|((rgb>>8)&240)|((rgb>>4)&15)] = true;
            pixels.insert(pixels.end(), {uint8_t(rgb>>16),uint8_t(rgb>>8),uint8_t(rgb)});
        }
        if (p.vs && !last_vs) {
            ++frame;
            unsigned count = static_cast<unsigned>(std::count(colors.begin(), colors.end(), true));
            size_t active = pixels.size()/3;
            if (frame > 1 && !raster_transition && active != 448*224) throw std::runtime_error("Incorrect count of active display pixels");
            if (frame <= 3 || frame%10==0 || frame==stop) {
                std::printf("frame=%u pixels=%zu RGB444 colors=%u reads=%llu M68K_PC=%06X ARM_PC=%08X\n",
                    frame,active,count,static_cast<unsigned long long>(reads),p.prev_pc,p.arm_pc);
                std::fflush(stdout);
                if (active == 448*224 && count>1) {
                    std::ofstream image("frame-"+std::to_string(frame)+".ppm", std::ios::binary);
                    image << "P6\n448 224\n255\n";
                    if (!image.write(reinterpret_cast<const char*>(pixels.data()),pixels.size()))
                        throw std::runtime_error("Frame capture failed");
                }
            }
            p.keys = (pressed(coin) ? 1u<<14 : 0)
                   | (pressed(start) ? 1u<<15 : 0);
            for (unsigned press : action_frames)
                if (frame >= press && frame-press < 4) p.keys |= 1u<<4;
            if (last_keys != p.keys) {
                std::printf("frame=%u player1_keys=%04X\n", frame, unsigned(p.keys));
                std::fflush(stdout);
                last_keys=p.keys;
            }
            pixels.clear(); colors.fill(false); raster_transition=false;
        }
        last_vs = p.vs;
    }
};

static void save_checkpoint(const std::string& path, VPocket& p, Devices& mem, const Screen& screen, unsigned phase) {
    if (std::ifstream(path,std::ios::binary).good()) throw std::runtime_error("Checkpoint output already exists");
    VerilatedSave out;
    const std::string partial=path+".partial";
    out.open(partial.c_str());
    if (!out.isOpen()) throw std::runtime_error("Could not create checkpoint");
    out << uint32_t(2) << p << half_steps << phase << screen.frame;
    out << mem.cycle << mem.reads << mem.cram_address << mem.pending_valid << mem.fast_dq;
    out.write(mem.rows.data(),sizeof(mem.rows));
    out.write(mem.pending.data(),sizeof(mem.pending));
    out.write(mem.sdram.data(),mem.sdram.size()*sizeof(uint16_t));
    out.write(mem.cram.data(),mem.cram.size()*sizeof(uint16_t));
    out.close();
    if (std::rename(partial.c_str(),path.c_str())!=0) throw std::runtime_error("Could not finalize checkpoint");
}

static void restore_checkpoint(const std::string& path, VPocket& p, Devices& mem, Screen& screen, unsigned& phase) {
    VerilatedRestore input;
    input.open(path.c_str());
    if (!input.isOpen()) throw std::runtime_error("Could not open checkpoint");
    uint32_t version=0;
    input >> version;
    if (version!=2) throw std::runtime_error("Unexpected checkpoint format");
    input >> p >> half_steps >> phase >> screen.frame;
    input >> mem.cycle >> mem.reads >> mem.cram_address >> mem.pending_valid >> mem.fast_dq;
    input.read(mem.rows.data(),sizeof(mem.rows));
    input.read(mem.pending.data(),sizeof(mem.pending));
    input.read(mem.sdram.data(),mem.sdram.size()*sizeof(uint16_t));
    input.read(mem.cram.data(),mem.cram.size()*sizeof(uint16_t));
    input.close();
    // Checkpoints are made immediately after a VS rising edge, after frame buffers are cleared.
    screen.enabled=true;
    screen.last_vs=true;
    screen.last_keys=p.keys;
}
int main(int argc, char** argv) {
  try {
    if (argc<5) throw std::runtime_error("Usage: board <frame count> <coin frame or 0> <start frame or 0> <fast | packed ROM path> [PGM-A press frames...]");
#if defined(_MSC_VER)
    _set_fmode(_O_BINARY);
#endif
    Verilated::commandArgs(argc,argv);
    VPocket p;
    Devices memory;
    Screen screen(std::stoul(argv[1]),argv[2],argv[3]);
    bool late_run=false;
    unsigned checkpoint_frame=0;
    std::string resume;
    for (int i=5; i<argc; ++i) {
        const std::string arg=argv[i];
        if (arg=="--late-run") late_run=true;
        else if (arg.rfind("--save=",0)==0) checkpoint_frame=std::stoul(arg.substr(7));
        else if (arg.rfind("--resume=",0)==0) resume=arg.substr(9);
        else if (arg=="--fast-dq") memory.fast_dq=1;
        else screen.action_frames.push_back(std::stoul(arg));
    }
    if (!screen.stop) throw std::runtime_error("Frame count must be positive");
    bool fast = std::string(argv[4])=="fast";
    if (fast && resume.empty()) {
        Devices::load("sim-sdram.bin",memory.sdram);
        Devices::load("sim-cram.bin",memory.cram);
    }
    std::ifstream input(fast ? "sim-headers.bin" : argv[4],std::ios::binary);
    std::vector<uint8_t> slot((std::istreambuf_iterator<char>(input)),{});
    if (resume.empty() && (slot.size()<2 || (slot[0]!=11 && slot[0]!=12 && slot[0]!=22 && slot[0]!=23 && slot[0]!=24 && slot[0]!=28 && slot[0]!=29) || slot[1]!=0 || slot.size()>0x07ffffff)) throw std::runtime_error("Invalid slot file");
    uint64_t expected_vector = 0;
    bool check_vector = resume.empty() && slot.size() >= 19 && slot[2] == 0;
    // Ketsui and Espgaluda map decrypted cart program at the 68000 reset vector.
    // DaiOuJou runs its BIOS at address zero before entering the cartridge.
    bool cart_vector = !slot.empty() && (slot[0] == 22 || slot[0] == 23);
    size_t vector_word = cart_vector ? (5u << 19) : 0;
    if (check_vector && cart_vector && fast) {
        for (unsigned lane=0; lane<4; ++lane)
            expected_vector |= uint64_t(memory.sdram[vector_word+lane]) << (16*lane);
    } else if (check_vector && !cart_vector) {
        for (unsigned byte=0; byte<8; ++byte)
            expected_vector |= uint64_t(slot[11+byte]) << (byte*8);
    }
    if (check_vector && fast) {
        for (unsigned lane=0; lane<4; ++lane) memory.sdram[vector_word+lane] ^= 0xffff;
    }
    unsigned file_bytes = static_cast<unsigned>(slot.size());
    slot.resize((slot.size()+3)&~size_t(3),0);
    unsigned bridge_phase=0;
    uint64_t diagnostic_pixels=0, game_pixels=0, diagnostic_lamps=0;
    bool diagnostic_seen=false, game_seen=false;
    auto tick = [&] {
        ++half_steps;
        bool old_bridge=p.bridge, old_video=p.vid;
        bool boot=p.boot_display, raw_de=p.game_de, raw_vs=p.game_vs;
        unsigned raw_rgb=p.game_rgb;
        bridge_phase += 297;
        if (bridge_phase>=400) { p.bridge=!p.bridge; bridge_phase-=400; }
        // Align the 25 MHz ARM rising edge to alternate 50 MHz system edges.
        // Five high and three low ticks approximate the PLL duty cycle on 5 ns steps.
        unsigned arm_phase = static_cast<unsigned>((half_steps - 2) & 7);
        p.armclk = arm_phase < 5;
        p.sdr=half_steps&1; p.sys=(half_steps>>1)&1; p.vid=(half_steps/10)&1; p.eval();
        // The forwarded SDRAM clock rises on the controller's falling edge.
        // Capture rises 3.75 ns later. Only the order of DQ and capture events
        // within this 5 ns half-cycle affects the sampled digital value.
        if (!p.sdr) {
            uint16_t previous = p.sdev;
            memory.clock(p);
            uint16_t next = p.sdev;
            p.sdev = memory.fast_dq ? next : previous;
            p.eval();
            p.capture = 1;
            p.eval();
            p.sdev = next;
        } else {
            p.capture = 0;
            p.eval();
        }
        if (p.vid && !old_video) {
            if (boot) {
                diagnostic_seen=true;
                if (p.de) {
                    ++diagnostic_pixels;
                    if (p.rgb==0x43dd80 || p.rgb==0x40546a) ++diagnostic_lamps;
                }
            } else {
                if (p.de!=raw_de || p.vs!=raw_vs || p.rgb!=raw_rgb)
                    throw std::runtime_error("Display differs from sampled game video");
                game_seen=true;
                if (p.de) ++game_pixels;
            }
            if (boot!=bool(p.boot_display)) {
                // The first sync pulse of the other raster can delimit a partial frame.
                screen.raster_transition=true;
            }
            unsigned previous=screen.frame;
            screen.clock(p,memory.reads);
            if (checkpoint_frame && screen.frame==checkpoint_frame && screen.frame!=previous) {
                save_checkpoint("frame-"+std::to_string(screen.frame)+".vlsave",p,memory,screen,bridge_phase);
            }
        }
        return p.bridge && !old_bridge;
    };
    auto bridge_edge = [&] { while (!tick()) {} };
    auto write = [&](uint32_t address,uint32_t value) {
        p.addr=address; p.data=value; p.wr=1; bridge_edge();
        p.wr=0; bridge_edge();
    };
    auto host = [&](uint32_t command) {
        write(0xf8000000,0x434d0000|command);
        for (unsigned i=0; i<12; ++i) bridge_edge();
    };
    auto wait_target = [&](uint32_t command) {
        for (unsigned i=0; i<16000000; ++i) {
            if (p.command==command) return;
            tick();
        }
        throw std::runtime_error("APF target command timeout");
    };
    if (!resume.empty()) {
        restore_checkpoint(resume,p,memory,screen,bridge_phase);
        if (screen.stop < screen.frame) throw std::runtime_error("Requested stop precedes checkpoint");
    } else {
        p.locked=0;
        for (unsigned i=0; i<30; ++i) tick();
        p.locked=1;
        for (unsigned i=0; i<75000; ++i) tick();
        wait_target(0x636d0140);
        write(0xf8001000,0x6f6b0000);
        if (!late_run) host(0x11);
        if (p.running || p.loaded) throw std::runtime_error("Game ran before slot transfer");
        for (unsigned i=0; i<3600000 && !diagnostic_lamps; ++i) tick();
        if (!diagnostic_seen || !diagnostic_pixels || !diagnostic_lamps)
            throw std::runtime_error("Missing diagnostic raster while awaiting the deferred slot");
        {
            write(0xf0000020,file_bytes);
            const char* region = std::getenv("PGM_TEST_REGION");
            write(0xf0000024,region ? std::stoul(region, nullptr, 0) : 0xff);
            write(0xf8000020,1); write(0xf8000024,file_bytes); host(0x8a);
        }
        host(0x8f);
        for (uint32_t offset=0; offset<file_bytes;) {
            wait_target(0x636d0180);
            unsigned length=p.length;
            if (p.file_offset!=offset || !length || length>16384 || length>file_bytes-offset || (length!=file_bytes-offset && length%4) || p.slot_id!=1 || p.bridge_dest!=0)
                throw std::runtime_error("Unexpected APF target read address, slot or length");
            if (offset!=0 || late_run) write(0xf8001000,0x62750000);
            for (unsigned i=0; i<length; i+=4) {
                const uint8_t* bytes=&slot[offset+i];
                write(i,(uint32_t(bytes[0])<<24)|(uint32_t(bytes[1])<<16)|(uint32_t(bytes[2])<<8)|bytes[3]);
            }
            if (p.running || p.loaded) throw std::runtime_error("PGM reset released before final block acknowledgement");
            write(0xf8001000,0x6f6b0000);
            offset+=length;
            if (!fast && !(offset%1048576)) { std::cout << "Slot bytes " << offset << '/' << file_bytes << std::endl; }
        }
        if (late_run) {
            for (unsigned i=0; i<3000000 && !p.loaded; ++i) tick();
            if (!p.loaded || p.running) throw std::runtime_error("Game must wait for APF run even after slot completion");
            host(0x11);
        }
        for (unsigned i=0; i<3000000 && !p.running; ++i) tick();
        if (!p.loaded || !p.running) throw std::runtime_error("Board failed to start");
        std::cout << "APF command handshake completed and the core left reset." << std::endl;
        screen.enabled=true;
    }
    uint64_t deadline=half_steps+uint64_t(screen.stop+2)*3379200;
    while (screen.frame<screen.stop && half_steps<deadline) tick();
    if (p.vector_seen) {
        std::printf("Physical reset-vector words: %016llX (burst order, low word first)\n",
            static_cast<unsigned long long>(p.vector_line));
    }
    if (check_vector && cart_vector && !fast) {
        for (unsigned lane=0; lane<4; ++lane)
            expected_vector |= uint64_t(memory.sdram[vector_word+lane]) << (16*lane);
    }
    if (check_vector && (!p.vector_seen || p.vector_line != expected_vector))
        throw std::runtime_error("Physical SDRAM reset-vector read disagrees with the selected reset-vector image");
    if (screen.frame!=screen.stop) throw std::runtime_error("Video frame timeout");
    if (resume.empty() && fast && screen.stop>=30 && (!game_seen || !game_pixels))
        throw std::runtime_error("Diagnostic raster never switched to game video");
    std::printf("Display checks: diagnostic pixels=%llu lamp pixels=%llu game pixels=%llu\n",
                static_cast<unsigned long long>(diagnostic_pixels),static_cast<unsigned long long>(diagnostic_lamps),
                static_cast<unsigned long long>(game_pixels));
    p.final();
    return 0;
  } catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
    return 1;
  }
}

