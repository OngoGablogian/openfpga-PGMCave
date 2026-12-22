#include <cstdio>
#include "Vproof.h"

double sc_time_stamp() { return 0; }

int main() {
    Vproof decoder;
    unsigned writes = 0;
    for (unsigned bits = 0; bits < (1u << 18); ++bits) {
        decoder.kind = bits & 15;
        decoder.opcode = (bits >> 4) & 15;
        decoder.phase = (bits >> 8) & 7;
        decoder.count = (bits >> 11) & 31;
        decoder.exec = (bits >> 16) & 1;
        decoder.thumb = (bits >> 17) & 1;
        decoder.eval();
        if (decoder.write) {
            ++writes;
            if (decoder.size != decoder.store_size) {
                std::fprintf(stderr, "Store width mismatch for input 0x%x\n", bits);
                return 1;
            }
        }
    }
    std::printf("Checked 262144 decoder inputs and %u write cases\n", writes);
    return writes == 10016 ? 0 : 1;
}
