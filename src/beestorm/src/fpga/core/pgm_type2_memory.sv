// SPDX-License-Identifier: GPL-3.0-or-later
// ARM protection and the 68k program share CRAM0. The sound chip uses CRAM1.
module pgm_type2_line_reader(input wire clk, enable, req,
    input wire [31:0] addr, output logic ack = 0,
    output logic [63:0] data, ddr_if.to_host bus);
    typedef enum logic [1:0] {IDLE, CLAIM, WAIT_DATA} state_t;
    state_t state = IDLE;
    assign bus.acquire = state != IDLE;
    assign bus.read = state == CLAIM && !bus.busy;
    assign bus.write = 0;
    assign bus.byteenable = 8'hff;
    assign bus.burstcnt = 1;
    assign bus.wdata = 0;
    assign bus.addr = addr;
    always_ff @(posedge clk) case (state)
        IDLE: if (enable && req != ack) state <= CLAIM;
        CLAIM: if (!bus.busy) state <= WAIT_DATA;
        WAIT_DATA: if (bus.rdata_ready) begin
            data <= bus.rdata;
            ack <= req;
            state <= IDLE;
        end
    endcase
endmodule

// Split the loader by address. The loader holds each transaction's address
// until the physical chip has completed its write.
module pgm_type2_load_split(ddr_if.from_host loader,
                            ddr_if.to_host prot, sound);
    wire to_sound = loader.addr[31:24] == 8'h3d;
    assign prot.acquire = loader.acquire && !to_sound;
    assign prot.read = loader.read && !to_sound;
    assign prot.write = loader.write && !to_sound;
    assign prot.addr = loader.addr;
    assign prot.wdata = loader.wdata;
    assign prot.byteenable = loader.byteenable;
    assign prot.burstcnt = loader.burstcnt;
    assign sound.acquire = loader.acquire && to_sound;
    assign sound.read = loader.read && to_sound;
    assign sound.write = loader.write && to_sound;
    assign sound.addr = loader.addr;
    assign sound.wdata = loader.wdata;
    assign sound.byteenable = loader.byteenable;
    assign sound.burstcnt = loader.burstcnt;
    assign loader.busy = to_sound ? sound.busy : prot.busy;
    assign loader.rdata = to_sound ? sound.rdata : prot.rdata;
    assign loader.rdata_ready = to_sound ? sound.rdata_ready : prot.rdata_ready;
endmodule

// A single 68k request toggle serves two independent memory interfaces.
// Each physical port has its own toggle and acknowledges only its own reads.
module pgm_type2_cpu_rom(input wire clk, enable, req,
    input wire [26:0] addr, output logic ack = 0,
    output logic [63:0] data,
    output logic sdr_req = 0, input wire sdr_ack, input wire [63:0] sdr_data,
    ddr_if.to_host bus);
    logic cram_req = 0;
    wire cram_ack;
    wire [63:0] cram_data;
    wire [31:0] cram_addr = 32'h3c400000 | {10'd0,addr[21:0]};
    pgm_type2_line_reader rd(.clk, .enable, .req(cram_req), .addr(cram_addr),
                            .ack(cram_ack), .data(cram_data), .bus);
    typedef enum logic [1:0] {IDLE, BIOS, CART} state_t;
    state_t state = IDLE;
    always_ff @(posedge clk) case (state)
        IDLE: if (enable && req != ack) begin
            if (addr[26:23] == 4'd1) begin
                cram_req <= ~cram_req;
                state <= CART;
            end else begin
                sdr_req <= ~sdr_req;
                state <= BIOS;
            end
        end
        BIOS: if (sdr_ack == sdr_req) begin
            data <= sdr_data;
            ack <= req;
            state <= IDLE;
        end
        CART: if (cram_ack == cram_req) begin
            data <= cram_data;
            ack <= req;
            state <= IDLE;
        end
    endcase
endmodule
