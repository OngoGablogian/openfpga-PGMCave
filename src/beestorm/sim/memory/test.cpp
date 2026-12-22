// SPDX-License-Identifier: GPL-3.0-or-later
#include "Vpgm_memory_test.h"
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <set>
using Word = std::uint16_t;
using Beat = std::uint64_t;
static Vpgm_memory_test dut;
static bool early_burst = false;
static unsigned cycle = 0, cr_addr = 0, config = 0, refreshes = 0;
static std::array<unsigned,4> rows{}, last_active{};
static unsigned last_refresh = 0, last_write_start = 0;
static bool was_writing = false, saw_write_address = false;
static std::set<unsigned> modes;
static std::map<unsigned,Word> cr, sd, pending;
static void check(bool pass, const char *why) {
    if (!pass) { std::fprintf(stderr,"FAIL cycle %u: %s\n",cycle,why); std::exit(1); }
}
static void store(Word &word, Word data, unsigned mask) {
    if (mask & 1) word = (word & 0xff00) | (data & 0xff);
    if (mask & 2) word = (word & 0x00ff) | (data & 0xff00);
}
static void tick() {
    ++cycle;
    dut.clk=1; dut.eval(); dut.clk=0; dut.eval();
    if (!dut.ce0 || !dut.ce1) {
        check(dut.ce0 != dut.ce1,"CRAM chip selects");
        if (!dut.adv) {
            if (dut.cre) {
                check(dut.ca==8 && dut.cq==0x9d1f,"BCR address/data");
                config |= 1u << dut.ce0;
            } else cr_addr=(unsigned(dut.ce0)<<22) | (unsigned(dut.ca)<<16) | dut.cq;
        }
        if (!dut.cre && !dut.we && !dut.adv) saw_write_address = true;
        if (!dut.cre && dut.adv && !dut.we)
            store(cr[cr_addr],dut.cq,(!dut.ub<<1)|!dut.lb);
        if (!dut.oe) dut.cin=cr[cr_addr];
    }
    bool writing=!dut.cre && !dut.we;
    if (writing && !was_writing) last_write_start=cycle;
    if (!writing && was_writing) {
        check(cycle-last_write_start>=3 && saw_write_address,"CRAM write setup and pulse width");
        saw_write_address=false;
    }
    was_writing=writing;
    if (dut.cmd==3) {
        check(cycle-last_active[dut.ba]>=7 && cycle-last_refresh>=8,"SDRAM row/refresh recovery");
        last_active[dut.ba]=cycle;
        rows[dut.ba]=dut.sa;
    }
    if (dut.cmd==1) {
        check(cycle-last_refresh>=8,"SDRAM refresh spacing");
        last_refresh=cycle;
    }
    if (dut.cmd==1) ++refreshes;
    if (dut.cmd==0) modes.insert((unsigned(dut.ba)<<13) | dut.sa);
    if (dut.cmd==4 || dut.cmd==5) {
        check(dut.sa & 0x400,"SDRAM auto-precharge");
        check(cycle-last_active[dut.ba]>=2,"SDRAM activate to column");
        unsigned base=(unsigned(dut.sa&0x200)<<15) | (unsigned(dut.ba)<<22)
                    | (rows[dut.ba]<<9) | (dut.sa&511);
        if (dut.cmd==4) store(sd[base],dut.sdq,(~dut.dqm)&3);
        else for (unsigned i=0;i<4;++i)
            pending[cycle+(early_burst ? 2 : 3)+i]=sd[(base&~3u)|((base+i)&3)];
    }
    auto response=pending.find(cycle);
    if(response!=pending.end()) dut.sdev=response->second; // DQ may retain the final burst word
    dut.eval();
}
static void write_cr(unsigned addr, Beat data, unsigned mask=255) {
    check(!dut.busy,"CRAM idle before write");
    dut.addr=addr; dut.wdata=data; dut.mask=mask; dut.wr=1; tick(); dut.wr=0;
    for(unsigned i=0;dut.busy && i<100;++i) tick();
    check(!dut.busy,"CRAM write completes");
}
static void read_cr(unsigned addr, std::initializer_list<Beat> expected) {
    dut.addr=addr; dut.burst=expected.size(); dut.rd=1; tick(); dut.rd=0;
    auto it=expected.begin();
    for(unsigned i=0;dut.busy && i<2000;++i) {
        tick();
        if (dut.ready) {
            check(it!=expected.end() && dut.rdata==*it,"CRAM read data");
            ++it;
        }
    }
    check(!dut.busy && it==expected.end(),"CRAM burst count");
}
static void access_sd(unsigned ch,unsigned addr,bool read,Word data,unsigned mask) {
    dut.vaddr=addr; dut.sread=read; dut.sdin=data; dut.smask=mask;
    dut.req^=1u<<ch;
    for(unsigned i=0;dut.ack!=dut.req && i<100;++i) tick();
    check(dut.req==dut.ack,"SDRAM port acknowledged");
}
int main(int argc, char **) {
    early_burst = argc > 1;
    dut.reset=1; tick(); dut.reset=0;
    for(unsigned i=0;i<33000;++i) tick();
    check(dut.init_done && !dut.busy && config==3,"device initialization");
    check(refreshes>=2 && modes.count(0x232) && modes.count(0x4000),"mobile SDRAM modes and refresh");
    const std::array<Word,4> vectors{0x0082,0,0,0x04d0};
    for (unsigned i=0; i<vectors.size(); ++i)
        access_sd(2,2*i,false,vectors[i],3);
    access_sd(2,0,true,0,3);
    std::printf("CPU vector words %04x %04x %04x %04x\n",Word(dut.s3),Word(dut.s3>>16),Word(dut.s3>>32),Word(dut.s3>>48));
    check(dut.s3==0x04d0000000000082ULL,"first CPU response must return both exact BIOS vectors");
    const Beat a=0x123456789abcdef0ULL, b=0xfedcba9876543210ULL;
    write_cr(0x3c7ffff8,a); write_cr(0x3c800000,b);
    write_cr(0x3c7ffff8,0xff00ff00ff00ff00ULL,0x55);
    read_cr(0x3c7ffff8,{a&0xff00ff00ff00ff00ULL,b});
    write_cr(0x3d800000,a); read_cr(0x3d800000,{0});
    read_cr(0x3c800000,{b});
    // Check both edges of each declared Demon Front ROM section.
    const unsigned m=1u<<20;
    struct Range {unsigned in,out,size;};
    for(auto r : {Range{0,0,5},Range{8,6,2},Range{16,8,8},Range{32,16,8},
                  Range{48,24,16},Range{64,40,24}}) {
        for(unsigned delta : {0u,r.size*m-8}) {
            const unsigned v=r.in*m+delta,p=r.out*m+delta;
            dut.vaddr=v; dut.eval(); check(dut.pword==p/2,"SDRAM map");
            for(unsigned i=0;i<4;++i) {
                access_sd(2,v+2*i,false,0xa010+i,3);
                check(sd[p/2+i]==0xa010+i,"SDRAM write address, both byte enables");
            }
            access_sd(2,v,false,0x55ee,1);
            access_sd(2,v+2,false,0xefaa,2);
            check(sd[p/2]==0xa0ee && sd[p/2+1]==0xef11,"SDRAM byte masks");
            for(unsigned ch=0;ch<5;++ch) {
                access_sd(ch,v,true,0,3);
                Beat got[]={dut.s1,dut.s2,dut.s3,dut.s4,dut.s5};
                check(got[ch]==(ch==0 ? 0xef11a0eeULL:0xa013a012ef11a0eeULL),"SDRAM port burst data");
            }
        }
    }
    std::printf("PASS %u cycles; CRAM two dies, masks, range, burst; SDRAM init, six ranges, five ports, masks and bursts\n",cycle);
}
double sc_time_stamp() { return cycle; }
