// SPDX-License-Identifier: GPL-3.0-or-later
// PGM work RAM (128 KiB, battery-backed on the real board) as an APF
// nonvolatile data slot at bridge address 0x20000000.
//
// The file uses the MAME / MiSTer .nv layout: the 68000 work RAM as 16-bit
// words stored low byte first (file byte 2k = odd 68000 address 2k+1). With
// the big-endian bridge, bridge word N carries file bytes 4N..4N+3 in bits
// 31:0, i.e. 68000 word 2N = {bits 23:16, bits 31:24} and word 2N+1 =
// {bits 7:0, bits 15:8}. swap16 converts between the two.
//
// Load: APF writes the save while the PGM is still held in reset (before the
// deferred ROM stream starts). Each bridge word becomes one 32-bit work RAM
// transfer.
//
// Save: APF buffers reads. The word it stores for a read is the value of
// bridge_rd_data when it makes its next read, so each read's data is latched
// on bridge_rd and held until the next one (as core_bridge_cmd does); core_top
// latches which source answered the same way. APF reads back to back at a rate
// this core cannot predict, so reads are answered from BRAM:
//   - words 0..255 (the first KiB) from a copy that is always current: it
//     starts at zero like the cleared work RAM, loading writes through to it,
//     and every 68000 write to the first KiB is snooped into it (the 68000 is
//     the only writer of work RAM; DMA only reads it);
//   - every later word from a 256-word ring that is filled ahead of APF.
// A save happens when the core is being left (or, with sleep, as the Pocket
// sleeps). The first read holds the PGM in reset (hold_pgm):
// the 68000 and the IGS023 DMA stop at once and work RAM belongs to the ring
// filler, which streams it at about 200 ns per word while APF is still on the
// first KiB. A Gray-coded copy of APF's read position keeps the filler from
// overwriting ring entries APF has not read yet. Reads are assumed to be
// sequential from word 0, as APF reads a slot from its start; every read of
// word 0 restarts the ring. APF pauses mid-save while it writes the SD card,
// so hold_pgm is only released about 2 s after the last read. (With a 100 ms
// timeout a pause ended the save early: the game ran again, and the restarted
// ring handed APF words from 256 entries further on.)
module pgm_nvram #(
    parameter [31:0] BASE = 32'h2000_0000
)(
    // APF bridge (clk_74a)
    input  wire        bridge_clk,
    input  wire        bridge_wr,
    input  wire        bridge_rd,
    input  wire [31:0] bridge_addr,
    input  wire [31:0] bridge_wr_data,
    output wire        bridge_hit,
    output reg  [31:0] bridge_rd_data = 0,   // data for the last read (see above)

    // PGM side (clk_sys)
    input  wire        sys_clk,
    input  wire        sys_reset,      // high until the clocks are ready
    input  wire        all_complete,   // APF finished loading the data slots (bridge clock)
    output reg         clear_req = 0,  // to pgm_work_sram: clear the part no save filled
    output reg  [15:0] clear_from = 0, // first SRAM word to clear
    input  wire        workram_ready,  // pgm_work_sram ready (low while clearing)
    output reg         load_done = 0,  // save loaded and the rest cleared: the PGM may run
    input  wire        pgm_in_reset,   // PGM held in reset: work RAM writes allowed
    input  wire        snoop_we,       // a 68000 work RAM write (pgm_work_sram)
    input  wire [15:0] snoop_addr,     // 68000 word address
    input  wire [15:0] snoop_data,
    input  wire [1:0]  snoop_lanes,    // {upper (even byte), lower (odd byte)}
    output reg         hold_pgm = 0,   // hold the PGM in reset while a save is read
    output reg         nv_req = 0,
    output reg         nv_we = 0,
    output reg  [14:0] nv_addr = 0,    // 32-bit word index
    output reg  [31:0] nv_wdata = 0,   // 68000 words {2N, 2N+1}
    input  wire        nv_ack,
    input  wire [31:0] nv_rdata
);
    localparam SHADOW_WORDS = 256;
    // APF can pause mid-save while it writes to the SD card, so a save only
    // counts as over after ~2 s without reads. A new save starts at word 0.
    localparam [27:0] IDLE_CLOCKS = 28'd148_500_000;   // ~2 s at 74.25 MHz

    // file word (big-endian bridge) <-> 68000 words {2N, 2N+1}
    function automatic [31:0] swap_words(input [31:0] w);
        swap_words = {w[23:16], w[31:24], w[7:0], w[15:8]};
    endfunction
    function automatic [14:0] bin2gray(input [14:0] b);
        bin2gray = b ^ (b >> 1);
    endfunction
    function automatic [14:0] gray2bin(input [14:0] g);
        integer i;
        begin
            gray2bin[14] = g[14];
            for (i = 13; i >= 0; i = i - 1) gray2bin[i] = gray2bin[i+1] ^ g[i];
        end
    endfunction

    // ------------------------------------------------------------------
    // Bridge clock domain
    // ------------------------------------------------------------------
    assign bridge_hit = bridge_addr[31:17] == BASE[31:17];
    wire [14:0] word_index = bridge_addr[16:2];

    // Write capture: one bridge word per transaction.
    reg [14:0] wr_index = 0;
    reg [31:0] wr_data = 0;
    reg        wr_toggle = 0;

    // First-KiB copy and read-ahead ring: written in the sys domain, read here.
    // Byte-enabled so 68000 byte writes can be snooped in. File byte order:
    // [3] = bits 31:24 ... [0] = bits 7:0.
    reg [3:0][7:0] shadow [0:SHADOW_WORDS-1];
    reg [31:0] ring [0:255];
    integer init_i;
    initial for (init_i = 0; init_i < SHADOW_WORDS; init_i = init_i + 1) shadow[init_i] = '0;
    reg [31:0] shadow_q = 0, ring_q = 0;

    reg        reading = 0;
    reg [27:0] idle_count = 0;
    reg [14:0] read_gray = 0;     // Gray code of the last word APF read
    reg        start_toggle = 0;  // flips on each read of word 0 (a save starts)

    always @(posedge bridge_clk) begin
        shadow_q <= shadow[word_index[7:0]];
        ring_q <= ring[word_index[7:0]];

        if (bridge_wr && bridge_hit) begin
            wr_index <= word_index;
            wr_data <= bridge_wr_data;
            wr_toggle <= ~wr_toggle;
        end

        // bridge_rd pulses once this address has been sent: latch its data, which
        // APF takes at its next read.
        if (bridge_rd && bridge_hit) begin
            bridge_rd_data <= word_index < SHADOW_WORDS ? shadow_q : ring_q;
            reading <= 1;
            idle_count <= 0;
            read_gray <= bin2gray(word_index);
            if (word_index == 0) start_toggle <= ~start_toggle;
        end else if (reading) begin
            if (idle_count == IDLE_CLOCKS) reading <= 0;
            else idle_count <= idle_count + 1'b1;
        end
    end


    // ------------------------------------------------------------------
    // System clock domain
    // ------------------------------------------------------------------
    (* async_reg = "true" *) reg [2:0] wr_sync = 0, reading_sync = 0, start_sync = 0;
    reg start_seen = 0;
    reg [3:0] settle = 0;   // a new save just started: wait for its read position
    (* async_reg = "true" *) reg [14:0] read_gray_meta = 0, read_gray_sync = 0;
    reg wr_seen = 0, wr_pending = 0;
    (* async_reg = "true" *) reg [2:0] complete_sync = 0;
    reg [15:0] loaded_top = 0;   // 1 + the highest file word loaded (0: no save)
    reg [7:0]  quiet = 0;        // idle sys clocks since loading ended
    reg        clear_issued = 0;
    wire [14:0] last_read = gray2bin(read_gray_sync);

    // Ring fill: next word to fetch. It never overwrites the entry of the last
    // word APF read, nor any later one it has not read yet.
    reg [15:0] fill_index = SHADOW_WORDS;
    wire       fill_room = {1'b0, fill_index[14:0]} < {1'b0, last_read} + 16'd256;
    wire       fill_wanted = hold_pgm && settle == 0 && !fill_index[15] && fill_room;

    localparam S_IDLE = 2'd0, S_WRITE = 2'd1, S_FILL = 2'd2;
    reg [1:0] state = S_IDLE;

    // One write port per BRAM, so each maps onto dual-clock M10K.
    reg        ring_we = 0;
    reg [7:0]  shadow_waddr = 0, ring_waddr = 0;
    reg [3:0]  shadow_be = 0;
    reg [31:0] shadow_wdata = 0, ring_wdata = 0;
    always @(posedge sys_clk) begin
        if (shadow_be[0]) shadow[shadow_waddr][0] <= shadow_wdata[7:0];
        if (shadow_be[1]) shadow[shadow_waddr][1] <= shadow_wdata[15:8];
        if (shadow_be[2]) shadow[shadow_waddr][2] <= shadow_wdata[23:16];
        if (shadow_be[3]) shadow[shadow_waddr][3] <= shadow_wdata[31:24];
    end
    always @(posedge sys_clk) if (ring_we) ring[ring_waddr] <= ring_wdata;

    always @(posedge sys_clk) begin
        wr_sync <= {wr_sync[1:0], wr_toggle};
        reading_sync <= {reading_sync[1:0], reading};
        complete_sync <= {complete_sync[1:0], all_complete};
        start_sync <= {start_sync[1:0], start_toggle};
        read_gray_meta <= read_gray;
        read_gray_sync <= read_gray_meta;

        if (wr_sync[2] != wr_seen) begin
            wr_seen <= wr_sync[2];
            wr_pending <= 1;
        end

        // A save starts (APF reads word 0, or reads begin at all): stop the PGM
        // and restart the ring from word 256 once the read position has crossed.
        if (settle != 0) settle <= settle - 1'b1;
        if ((start_sync[2] != start_seen || (reading_sync[2] && !hold_pgm)) && state != S_FILL) begin
            start_seen <= start_sync[2];
            hold_pgm <= 1;
            fill_index <= SHADOW_WORDS;
            settle <= 4'd15;
        end else if (!reading_sync[2] && hold_pgm && settle == 0 && state != S_FILL) begin
            hold_pgm <= 0;
        end

        if (nv_ack) nv_req <= 0;
        shadow_be <= 0;
        ring_we <= 0;

        // Snoop 68000 writes to the first KiB. Word 2N maps to bits 31:16 and
        // 2N+1 to bits 15:0, each low byte first (file order).
        if (snoop_we && snoop_addr[15:9] == 0) begin
            shadow_waddr <= snoop_addr[8:1];
            if (!snoop_addr[0]) begin
                shadow_wdata <= {snoop_data[7:0], snoop_data[15:8], 16'h0000};
                shadow_be <= {snoop_lanes[0], snoop_lanes[1], 2'b00};
            end else begin
                shadow_wdata <= {16'h0000, snoop_data[7:0], snoop_data[15:8]};
                shadow_be <= {2'b00, snoop_lanes[0], snoop_lanes[1]};
            end
        end

        // Once APF has finished loading (and the last load write is done), clear
        // whatever the save did not fill, then let the PGM run. A full 128 KiB
        // save needs no clear.
        if (clear_req && !workram_ready) clear_req <= 0;
        if (!load_done) begin
            if (!clear_issued) begin
                if (complete_sync[2] && state == S_IDLE && !wr_pending) begin
                    if (&quiet) begin
                        clear_issued <= 1;
                        if (loaded_top[15]) load_done <= 1;
                        else begin
                            clear_from <= {loaded_top[14:0], 1'b0};
                            clear_req <= 1;
                        end
                    end else quiet <= quiet + 1'b1;
                end else quiet <= 0;
            end else if (!clear_req && workram_ready) load_done <= 1;
        end

        if (sys_reset) begin
            clear_req <= 0;
            clear_issued <= 0;
            load_done <= 0;
            loaded_top <= 0;
            quiet <= 0;
            state <= S_IDLE;
            nv_req <= 0;
            hold_pgm <= 0;
            wr_pending <= 0;
            wr_seen <= wr_sync[2];
        end else case (state)
            S_IDLE: if (wr_pending) begin
                // Loads only happen with the PGM in reset; drop stray writes otherwise.
                wr_pending <= 0;
                if (pgm_in_reset) begin
                    if (wr_index < SHADOW_WORDS) begin
                        shadow_be <= 4'b1111;
                        shadow_waddr <= wr_index[7:0];
                        shadow_wdata <= wr_data;
                    end
                    nv_we <= 1;
                    nv_addr <= wr_index;       // stable: the next bridge write is far away
                    if ({1'b0, wr_index} >= loaded_top) loaded_top <= {1'b0, wr_index} + 16'd1;
                    nv_wdata <= swap_words(wr_data);
                    nv_req <= 1;
                    state <= S_WRITE;
                end
            end else if (fill_wanted) begin
                nv_we <= 0;
                nv_addr <= fill_index[14:0];
                nv_req <= 1;
                state <= S_FILL;
            end

            S_WRITE: if (nv_ack) begin
                nv_we <= 0;
                state <= S_IDLE;
            end

            S_FILL: if (nv_ack) begin
                ring_we <= 1;
                ring_waddr <= fill_index[7:0];
                ring_wdata <= swap_words(nv_rdata);
                fill_index <= fill_index + 1'b1;
                state <= S_IDLE;
            end

            default: state <= S_IDLE;
        endcase
    end
endmodule
