#include "Vtest_sram.h"
#include <array>
#include <cstdio>
#include <cstdlib>
static Vtest_sram d;
static std::array<unsigned short,65536> mem{};
static unsigned t=0, oldaddr=0, changed=0, we_start=0, wpulses=0;
static bool last_we=true;
double sc_time_stamp(){return t;}
static void check(bool ok,const char *msg) {if(!ok){std::fprintf(stderr,"%s at %u\n",msg,t); std::exit(1);}}
static void settle(){
    d.eval();
    if(d.pa!=oldaddr || d.oe) {changed=t;oldaddr=d.pa;}
    d.memory_q=(!d.oe && t-changed>=3)?mem[d.pa]:0;
    d.eval();
    if(!d.we && last_we) we_start=t;
    if(d.we && !last_we){
        ++wpulses;
        check(t-we_start>=3 && d.oe,"write window");
        if(!d.ub)mem[d.pa]=(mem[d.pa]&255)|(d.outdata&0xff00);
        if(!d.lb)mem[d.pa]=(mem[d.pa]&0xff00)|(d.outdata&255);
    }
    last_we=d.we;
}
static void tick(){++t;settle(); d.clk=1;settle();d.clk=0;settle();}
static void access(unsigned a,unsigned data,unsigned lanes){
    d.address=a;d.data=data;d.lanes=lanes;d.sel=1;settle();check(d.wait_cpu,"CPU must wait");
    unsigned i=0;while(d.wait_cpu && ++i<15)tick();
    check(!d.wait_cpu,"CPU ACK");
    if(!lanes)check(d.q==data,"read result");
    for(i=0;i<5;++i)tick();
    d.sel=0;tick();
}
int main(){d.reset=1;d.power_reset=1;mem.fill(0xad55);tick();d.power_reset=0;
    for(unsigned i=0;!d.ready && i<400000;++i)tick();
    check(d.ready && wpulses==65536,"zero fill count");
    for(auto word : mem) check(word==0,"zero fill value");
    wpulses=0;d.reset=0;
    access(0x7f0,0x12ab,3);access(0x7f0,0xde32,2);access(0x7f0,0xdeab,0);
    access(0xffff,0x1234,3);access(0xffff,0x98ee,1);access(0xffff,0x12ee,0);
    d.reset=1;tick();d.reset=0;access(0x7f0,0xdeab,0);
    check(wpulses==4,"repeated write with asserted AS");
    d.dma=1;
    for(unsigned a: {0x7f0,0xffff,0x7f0}){
        d.address=a;settle();for(unsigned i=0;i<3;++i)tick();
        check(d.q==mem[a] && !d.wait_cpu && d.we,"DMA asynchronous read");
        tick();
    }
    std::printf("PASS CPU wait, byte enables, writes held once, 55 ns DMA read model\n");}
