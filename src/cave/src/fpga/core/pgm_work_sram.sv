// SPDX-License-Identifier: GPL-3.0-or-later
// AS6C2016-55BIN; system clock 50 MHz. The IGS023 DMA holds each address
// through four clocks; the 68000 is held using DTACK until read or write ends.
//
// The ext port moves NVRAM between work RAM and the APF bridge (pgm_nvram),
// 32 bits at a time: ext_addr selects 68000 words {ext_addr,0} (bits 31:16)
// and {ext_addr,1} (bits 15:0), accessed back to back.
// The ext port only runs while the PGM is held in reset (loading or saving),
// so no 68000 or DMA bus cycle can ever collide with it.
// ext_ack pulses for one clock when an access completes; hold ext_req (with
// stable ext_* inputs) until then and drop it afterwards.
//
// snoop_* reports every 68000 write to work RAM (one clock, in HOLD_WRITE),
// so pgm_nvram can keep its copy of the first KiB current.
//
// The ss port serves savestate accesses (pgm_workram_ss below), one 68000 word
// at a time while the PGM is paused for a save or restore, using the 68000
// read/write timing. The pause can freeze the 68000 mid-cycle, leaving its
// cycle selected in DONE, so an ss access may also start from DONE and goes
// back there. ss reads land in ext_rdata[15:0] (the ext port only runs with
// the PGM in reset, ss only while it runs), so the 68000's read data is kept
// and no new register samples the SRAM pins (they have tight I/O timing).
// Restore writes are snooped like 68000 writes.
module pgm_work_sram(
    input wire clk, reset, power_reset, dma, cpu_selected,
    input wire [15:0] address, cpu_wdata,
    input wire [1:0] write_lanes,
    output wire [15:0] q, output wire wait_cpu, output logic ready = 0,
    // Clear request (pgm_nvram): zero work RAM from SRAM word clear_from to the
    // end, once the Pocket has finished loading. Held until ready drops.
    input wire clear_req,
    input wire [15:0] clear_from,
    input wire ext_req, ext_we,
    input wire [14:0] ext_addr,
    input wire [31:0] ext_wdata,
    output logic ext_ack = 0,
    output logic [31:0] ext_rdata = 0,
    output logic snoop_we = 0,
    output logic [15:0] snoop_addr = 0, snoop_data = 0,
    output logic [1:0] snoop_lanes = 0,      // {upper (even byte), lower (odd byte)}
    input wire ss_req, ss_we,
    input wire [15:0] ss_addr, ss_wdata,
    output logic ss_ack = 0,                 // one clock when an ss access completes
    output wire [15:0] ss_rdata,
    output wire [16:0] sram_a, inout wire [15:0] sram_dq,
    output wire sram_oe_n, sram_we_n, sram_ub_n, sram_lb_n
);
    typedef enum logic [3:0] {IDLE, READ_WORD, SETUP_WRITE, WRITE_WORD,
                             HOLD_WRITE, DONE, EXT_READ, EXT_SETUP,
                             EXT_WRITE, EXT_HOLD} state_t;
    state_t state = IDLE;
    logic [1:0] count, lanes;
    logic [15:0] clear_addr;
    logic [15:0] latched_addr, latched_write, latched_read;
    logic [14:0] ext_addr_l;
    logic [31:0] ext_wdata_l;
    logic ext_half = 0;        // 0: word {addr,0} (bits 31:16), 1: word {addr,1}
    logic cpu_served = 0;      // the selected 68000 cycle has completed
    logic ss_cycle = 0;        // the current read/write cycle is an ss access
    logic ss_ret_done = 0;     // ...started from DONE: return there afterwards
    wire  ss_start = ss_req && !ss_ack && !dma && !reset && ready;
    assign ss_rdata = ext_rdata[15:0];
    wire ext_state = state == EXT_READ || state == EXT_SETUP ||
                     state == EXT_WRITE || state == EXT_HOLD;
    wire ext_writing = state == EXT_SETUP || state == EXT_WRITE || state == EXT_HOLD;
    wire cpu_writing = state == SETUP_WRITE || state == WRITE_WORD || state == HOLD_WRITE;
    wire reading = ready && (dma || state == READ_WORD || state == EXT_READ);
    wire writing = cpu_writing || ext_writing;
    wire ext_start = ext_req && !ext_ack && !dma && reset;
    wire [15:0] ext_word = ext_half ? ext_wdata_l[15:0] : ext_wdata_l[31:16];
    assign sram_a = {1'b0, !ready ? clear_addr : dma ? address :
                           ext_state ? {ext_addr_l, ext_half} : latched_addr};
    assign sram_dq = writing ? (!ready ? 16'd0 : ext_writing ? ext_word : latched_write) : 16'bz;
    assign sram_oe_n = !reading;
    assign sram_we_n = !(state == WRITE_WORD || state == EXT_WRITE);
    assign {sram_ub_n,sram_lb_n} = reading ? 2'b00 :
                                   writing ? ((ready && cpu_writing) ? ~lanes : 2'b00) : 2'b11;
    assign q = dma ? sram_dq : latched_read;
    assign wait_cpu = !dma && cpu_selected && !cpu_served;

    always_ff @(posedge clk) begin
        ext_ack <= 0;
        ss_ack <= 0;
        snoop_we <= 0;
        if (power_reset) begin
            // No clear at power-on: "boot done" must not wait for it (APF gives
            // up with "Host commands ignored"). pgm_nvram asks for the clear
            // after APF has loaded the save, for the part the save didn't fill.
            state <= IDLE;
            clear_addr <= 0;
            ready <= 1;
            cpu_served <= 0;
            ss_cycle <= 0;
        end else if (clear_req && ready && state == IDLE) begin
            clear_addr <= clear_from;
            ready <= 0;
        end else if (reset && ready && !ext_state && state != IDLE) begin
            state <= IDLE;
            cpu_served <= 0;
            ss_cycle <= 0;
        end else case (state)
            IDLE: if (!ready) begin
                count <= 0;
                state <= SETUP_WRITE;
            end else if (cpu_selected && !dma && !reset) begin
                latched_addr <= address;
                latched_write <= cpu_wdata;
                lanes <= write_lanes;
                count <= 0;
                state <= |write_lanes ? SETUP_WRITE : READ_WORD;
            end else if (ss_start) begin
                latched_addr <= ss_addr;
                latched_write <= ss_wdata;
                lanes <= {ss_we, ss_we};
                count <= 0;
                ss_cycle <= 1;
                ss_ret_done <= 0;
                state <= ss_we ? SETUP_WRITE : READ_WORD;
            end else if (ext_start) begin
                ext_addr_l <= ext_addr;
                ext_wdata_l <= ext_wdata;
                ext_half <= 0;
                count <= 0;
                state <= ext_we ? EXT_SETUP : EXT_READ;
            end
            READ_WORD: begin
                count <= count+1'b1;
                if (count == 3) begin
                    if (ss_cycle) begin
                        ext_rdata[15:0] <= sram_dq;
                        ss_ack <= 1;
                        ss_cycle <= 0;
                        state <= ss_ret_done ? DONE : IDLE;
                    end else begin
                        latched_read <= sram_dq;
                        cpu_served <= 1;
                        state <= DONE;
                    end
                end
            end
            SETUP_WRITE: state <= WRITE_WORD;
            WRITE_WORD: begin
                count <= count+1'b1;
                if (count == 2) state <= HOLD_WRITE;
            end
            HOLD_WRITE: if (!ready) begin
                clear_addr <= clear_addr+1'b1;
                count <= 0;
                if (&clear_addr) begin
                    ready <= 1;
                    state <= IDLE;
                end else state <= SETUP_WRITE;
            end else begin
                snoop_we <= 1;
                snoop_addr <= latched_addr;
                snoop_data <= latched_write;
                snoop_lanes <= lanes;
                if (ss_cycle) begin
                    ss_ack <= 1;
                    ss_cycle <= 0;
                    state <= ss_ret_done ? DONE : IDLE;
                end else begin
                    cpu_served <= 1;
                    state <= DONE;
                end
            end
            DONE: if (!cpu_selected) begin
                cpu_served <= 0;
                state <= IDLE;
            end else if (ss_start) begin
                // 68000 frozen mid-cycle by the pause: its cycle stays served
                latched_addr <= ss_addr;
                latched_write <= ss_wdata;
                lanes <= {ss_we, ss_we};
                count <= 0;
                ss_cycle <= 1;
                ss_ret_done <= 1;
                state <= ss_we ? SETUP_WRITE : READ_WORD;
            end
            EXT_READ: if (dma) begin
                // Cannot happen in reset; drop the read, ext_req stays up for a retry.
                state <= IDLE;
            end else begin
                count <= count+1'b1;
                if (count == 3) begin
                    count <= 0;
                    if (!ext_half) begin
                        ext_rdata[31:16] <= sram_dq;
                        ext_half <= 1;
                    end else begin
                        ext_rdata[15:0] <= sram_dq;
                        ext_ack <= 1;
                        state <= IDLE;
                    end
                end
            end
            EXT_SETUP: state <= EXT_WRITE;
            EXT_WRITE: begin
                count <= count+1'b1;
                if (count == 2) state <= EXT_HOLD;
            end
            EXT_HOLD: begin
                count <= 0;
                if (!ext_half) begin
                    ext_half <= 1;
                    state <= EXT_SETUP;
                end else begin
                    ext_ack <= 1;
                    state <= IDLE;
                end
            end
            default: state <= IDLE;
        endcase
    end
endmodule

// Savestate adaptor for the work RAM (ssbus device SSIDX_WORK_RAM, 64 Ki
// 16-bit words, as m68k_ram_ss_adaptor #(.WIDTHAD(16)) on MiSTer). Each ssbus
// read or write becomes one pgm_work_sram ss access; the ssbus response is
// repeated until the master drops the access.
module pgm_workram_ss #(parameter SS_IDX = 1) (
    input wire clk,
    ssbus_if.slave ssbus,
    output reg req = 0,
    output reg we = 0,
    output reg [15:0] addr = 0,
    output reg [15:0] wdata = 0,
    input wire ack,
    input wire [15:0] rdata
);
    reg done = 0;
    always @(posedge clk) begin
        ssbus.setup(SS_IDX, 32'h0001_0000, 1);
        if (ssbus.access(SS_IDX)) begin
            if (done) begin
                if (ssbus.write) ssbus.write_ack(SS_IDX);
                else ssbus.read_response(SS_IDX, {48'd0, rdata});   // held by pgm_work_sram
            end else if (!req) begin
                req <= 1;
                we <= ssbus.write;
                addr <= ssbus.addr[15:0];
                wdata <= ssbus.data[15:0];
            end else if (ack) begin
                req <= 0;
                done <= 1;
            end
        end else begin
            done <= 0;
        end
    end
endmodule
