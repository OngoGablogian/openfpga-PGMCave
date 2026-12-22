// SPDX-License-Identifier: GPL-3.0-or-later
// Pocket Memories (APF savestates) for the PGM core.
//
// The MiSTer savestate logic in PGM.sv (memory_stream / save_state_data)
// gathers the whole machine state into one blob and scatters it back. On
// MiSTer the blob lives in DDR at SS_DDR_BASE; here SS_DDR_BASE points at free
// space in CRAM0 (0x3CE0_0000), behind the same controller as the protection
// caches. The blob has the MiSTer .ss layout (64-bit little-endian words,
// header first), minus the chunks of devices this port leaves out.
//
// APF sees the blob at bridge address BASE (0x4000_0000):
//   Save (0x00A0 start): pause the PGM (ss_do_save), wait for the state
//     machine to finish writing CRAM0, check the header (fixed size), then
//     answer APF's reads from a 256-word ring that is filled ahead of APF
//     from CRAM0 (as pgm_nvram does for the work RAM). APF reads at its own
//     pace with no flow control; the ring holds 256 words of lead and CRAM0
//     refills it far faster than APF has read so far on this core.
//   Load: APF writes the blob before it sends 0x00A4. Writes land in a
//     256-word buffer (indexed by address; a write to word 0 starts a new
//     blob) that is copied to CRAM0 in 64-bit words as they arrive. On 0x00A4
//     the rest is copied and the PGM restores (ss_do_restore).
//     On wake from sleep APF loads the blob into a freshly started core,
//     before the game ROM has streamed in, and the ROM only streams (target
//     command 0x0180) once APF has finished the load. So if no game is
//     running yet, the load is reported done as soon as the blob is in CRAM0,
//     and the restore runs once the game starts (if the blob's game ID
//     matches the ROM that was loaded; the ID isn't known before that).
//
// Bridge data is big-endian: bridge word N holds blob bytes 4N..4N+3 in bits
// 31:24..7:0, so each 32-bit half of a CRAM0 word is byte-swapped.
module pgm_savestate #(
    parameter [31:0] BASE     = 32'h4000_0000,   // bridge window (1 MiB)
    parameter [31:0] MEM_BASE = 32'h3CE0_0000,   // = SS_DDR_BASE (system_consts)
    // APF sees a fixed size, which keeps this small: the blob is padded up to
    // it (restore only reads the length in the header). Every CAVE game has
    // the same hardware, so the blob is the same size each time: MiSTer's
    // states (both checked) are 658,264 bytes; this port leaves out the ASIC3
    // (24 bytes with its chunk header), IGS025 (32) and IGS022 (4,112 +
    // 2 x 8,200), so 637,808 (with the Z80's 112). The last 8 bytes of the window hold "PGMS" and
    // the game ID (see id_pair). A blob that would overlap them is an error.
    parameter [31:0] SIZE     = 32'd655_360     // 640 KiB
)(
    // APF bridge (clk_74a)
    input  wire        bridge_clk,
    input  wire        bridge_wr,
    input  wire        bridge_rd,
    input  wire [31:0] bridge_addr,
    input  wire [31:0] bridge_wr_data,
    output wire        bridge_hit,
    output reg  [31:0] bridge_rd_data = 0,

    // core_bridge_cmd savestate handshake (clk_74a)
    input  wire        savestate_start,
    output reg         savestate_start_ack = 0,
    output wire        savestate_start_busy,
    output wire        savestate_start_ok,
    output wire        savestate_start_err,
    input  wire        savestate_load,
    output reg         savestate_load_ack = 0,
    output wire        savestate_load_busy,
    output wire        savestate_load_ok,
    output wire        savestate_load_err,
    output wire [31:0] savestate_size,   // = SIZE

    // PGM side (clk_sys)
    input  wire        sys_clk,
    input  wire        sys_reset,
    input  wire        pgm_running,      // PGM out of reset (a game is running)
    input  wire [31:0] game_id,          // identifies the loaded ROM set (core_top)
    output reg         ss_do_save = 0,
    output reg         ss_do_restore = 0,
    input  wire  [3:0] ss_state,         // PGM ss state machine, 0 = idle
    ddr_if.to_host     mem               // ss memory (CRAM0), shared with PGM via ddr_mux
);
    function automatic [31:0] bswap(input [31:0] w);
        bswap = {w[7:0], w[15:8], w[23:16], w[31:24]};
    endfunction
    function automatic [17:0] bin2gray(input [17:0] b);
        bin2gray = b ^ (b >> 1);
    endfunction
    function automatic [17:0] gray2bin(input [17:0] g);
        integer i;
        begin
            gray2bin[17] = g[17];
            for (i = 16; i >= 0; i = i - 1) gray2bin[i] = gray2bin[i+1] ^ g[i];
        end
    endfunction
    localparam [17:0] WORDS = SIZE[19:2];   // blob size in 32-bit words
    localparam [31:0] ID_MAGIC = 32'h5047_4D53;  // "PGMS"
    assign savestate_size = SIZE;

    // ------------------------------------------------------------------
    // Bridge clock domain
    // ------------------------------------------------------------------
    assign bridge_hit = bridge_addr[31:20] == BASE[31:20];
    wire [17:0] word_index = bridge_addr[19:2];

    reg [31:0] ld_buf [0:255];     // load: bridge writes -> sys copies to CRAM0
    reg [31:0] sv_ring [0:255];    // save: sys fills from CRAM0 -> bridge reads
    reg [31:0] ring_q = 0;

    reg [17:0] wr_count_gray = 0;  // Gray code of (last written word + 1)
    reg        ld_start_toggle = 0;
    reg [17:0] read_gray = 0;      // Gray code of the last word APF read
    reg        cmd_toggle = 0;     // flips for each start/load command
    reg        cmd_is_load = 0;
    reg        start_prev = 0, load_prev = 0;

    // sys -> bridge
    reg        sv_epoch = 0;       // flips when a save starts: read position restarts
    (* async_reg = "true" *) reg [2:0] epoch_sync = 0;
    reg        epoch_seen = 0;
    reg        st_ack = 0, st_busy = 0, st_ok = 0, st_err = 0, st_is_load = 0;
    (* async_reg = "true" *) reg [4:0] st_meta = 0, st_sync = 0;

    always @(posedge bridge_clk) begin
        ring_q <= sv_ring[word_index[7:0]];
        if (bridge_wr && bridge_hit) begin
            ld_buf[word_index[7:0]] <= bridge_wr_data;
            wr_count_gray <= bin2gray(word_index + 18'd1);
            if (word_index == 0) ld_start_toggle <= ~ld_start_toggle;
        end

        epoch_sync <= {epoch_sync[1:0], sv_epoch};
        if (epoch_sync[2] != epoch_seen) begin
            epoch_seen <= epoch_sync[2];
            read_gray <= 0;
        end else if (bridge_rd && bridge_hit) begin
            read_gray <= bin2gray(word_index);
        end
        // bridge_rd pulses once the address is stable: latch its data, which
        // APF takes at its next read.
        if (bridge_rd && bridge_hit) bridge_rd_data <= ring_q;

        start_prev <= savestate_start;
        load_prev <= savestate_load;
        savestate_start_ack <= 0;
        savestate_load_ack <= 0;
        if (savestate_start && !start_prev) begin
            savestate_start_ack <= 1;
            cmd_is_load <= 0;
            cmd_toggle <= ~cmd_toggle;
        end else if (savestate_load && !load_prev) begin
            savestate_load_ack <= 1;
            cmd_is_load <= 1;
            cmd_toggle <= ~cmd_toggle;
        end

        st_meta <= {st_ack, st_busy, st_ok, st_err, st_is_load};
        st_sync <= st_meta;
    end

    // Until the sys side has taken the newest command, report it as busy.
    wire pending = cmd_toggle != st_sync[4];
    wire s_busy = st_sync[3], s_ok = st_sync[2], s_err = st_sync[1], s_load = st_sync[0];
    assign savestate_start_busy = pending ? !cmd_is_load : (!s_load && s_busy);
    assign savestate_start_ok   = !pending && !s_load && s_ok;
    assign savestate_start_err  = !pending && !s_load && s_err;
    assign savestate_load_busy  = pending ? cmd_is_load : (s_load && s_busy);
    assign savestate_load_ok    = !pending && s_load && s_ok;
    assign savestate_load_err   = !pending && s_load && s_err;

    // ------------------------------------------------------------------
    // System clock domain
    // ------------------------------------------------------------------
    (* async_reg = "true" *) reg [2:0] cmd_sync = 0, ld_start_sync = 0;
    (* async_reg = "true" *) reg [17:0] wr_gray_meta = 0, wr_gray_sync = 0;
    (* async_reg = "true" *) reg [17:0] rd_gray_meta = 0, rd_gray_sync = 0;
    (* async_reg = "true" *) reg cmd_load_meta = 0, cmd_load_sync = 0;
    always @(posedge sys_clk) begin
        cmd_sync <= {cmd_sync[1:0], cmd_toggle};
        ld_start_sync <= {ld_start_sync[1:0], ld_start_toggle};
        wr_gray_meta <= wr_count_gray;
        wr_gray_sync <= wr_gray_meta;
        rd_gray_meta <= read_gray;
        rd_gray_sync <= rd_gray_meta;
        cmd_load_meta <= cmd_is_load;
        cmd_load_sync <= cmd_load_meta;
    end
    wire [17:0] wr_count = gray2bin(wr_gray_sync);
    wire [17:0] last_read = gray2bin(rd_gray_sync);

    // Load buffer read port (the save ring's write port is below the FSM state)
    reg  [7:0] ld_raddr = 0;
    reg [31:0] ld_q = 0;
    always @(posedge sys_clk) ld_q <= ld_buf[ld_raddr];

    // ss memory master (single 64-bit beats)
    assign mem.burstcnt = 8'd1;
    assign mem.byteenable = 8'hFF;
    reg mem_acquire = 0;
    assign mem.acquire = mem_acquire;
    reg mem_read = 0, mem_write = 0;
    assign mem.read = mem_read;
    assign mem.write = mem_write;

    localparam [4:0]
        S_IDLE       = 5'd0,
        S_SAVE_REQ   = 5'd1,
        S_SAVE_RUN   = 5'd2,
        S_HDR_RD     = 5'd3,
        S_HDR_WAIT   = 5'd4,
        S_FILL_RD    = 5'd5,
        S_FILL_WAIT  = 5'd6,
        S_FILL_HI    = 5'd7,
        S_DRAIN_A    = 5'd8,
        S_DRAIN_B    = 5'd9,
        S_DRAIN_WR   = 5'd11,
        S_DRAIN_WAIT = 5'd12,
        S_LOAD_QUIET = 5'd13,
        S_LOAD_REQ   = 5'd14,
        S_LOAD_RUN   = 5'd15,
        S_FAIL       = 5'd16;
    reg [4:0] state = S_IDLE;
    wire draining = state == S_DRAIN_WR || state == S_DRAIN_WAIT;

    reg        cmd_seen = 0, ld_start_seen = 0;
    reg        serving = 0;          // a save is in CRAM0 and being read out
    reg [17:0] fill_index = 0;       // next blob word (32-bit) to put in the ring
    reg        loading = 0;          // a blob is being written by APF
    reg [17:0] drain_index = 0;      // next blob word to copy to CRAM0
    reg [3:0]  settle = 0;
    reg        magic_ok = 0;         // the blob being loaded ends with ID_MAGIC
    reg [31:0] blob_id = 0;          // ...and this game ID
    reg        restore_pending = 0;  // loaded before the game ran: restore once it does
    reg [30:0] timeout = 0;          // low 27 bits: ~2.7 s at 50 MHz; all 31: ~43 s
    wire timed_out = &timeout[26:0];
    wire long_timed_out = &timeout;
    reg [31:0] drain_lo = 0;

    // Memory address and write data come straight from the indices and the
    // load buffer (the controller latches them when it takes the request).
    // The header is read with fill_index = 0.
    assign mem.addr  = MEM_BASE + {draining ? drain_index : fill_index, 2'b00};
    assign mem.wdata = {bswap(ld_q), bswap(drain_lo)};

    // Save ring write port: both halves of a CRAM word, straight from the
    // controller's read data (it holds until the next read).
    wire       ring_we    = (state == S_FILL_WAIT && mem.rdata_ready) || state == S_FILL_HI;
    wire [7:0] ring_waddr = {fill_index[7:1], state == S_FILL_HI};
    // The last two words of the window carry ID_MAGIC and game_id instead of
    // padding, so a Memory made with another game (or ROM version) is refused.
    wire        id_pair    = fill_index == WORDS - 18'd2;
    wire [31:0] ring_wdata = id_pair ? (state == S_FILL_HI ? game_id : ID_MAGIC) :
                             state == S_FILL_HI ? bswap(mem.rdata[63:32]) : bswap(mem.rdata[31:0]);
    always @(posedge sys_clk) if (ring_we) sv_ring[ring_waddr] <= ring_wdata;

    wire fill_room = {1'b0, fill_index} + 19'd1 < {1'b0, last_read} + 19'd256;
    wire fill_wanted = serving && fill_index < WORDS && fill_room;
    wire drain_wanted = loading && settle == 0 && wr_count >= drain_index + 18'd2;

    task automatic fail;
        begin
            st_busy <= 0;
            st_ok <= 0;
            st_err <= 1;
            ss_do_save <= 0;
            ss_do_restore <= 0;
            mem_acquire <= 0;
            mem_read <= 0;
            mem_write <= 0;
            state <= S_IDLE;
        end
    endtask

    always @(posedge sys_clk) begin
        if (settle != 0) settle <= settle - 1'b1;

        // A write to word 0: a new blob is arriving.
        if (ld_start_sync[2] != ld_start_seen) begin
            ld_start_seen <= ld_start_sync[2];
            loading <= 1;
            serving <= 0;
            restore_pending <= 0;
            drain_index <= 0;
            magic_ok <= 0;
            settle <= 4'd15;
        end

        if (sys_reset) begin
            state <= S_IDLE;
            serving <= 0;
            loading <= 0;
            restore_pending <= 0;
            ss_do_save <= 0;
            ss_do_restore <= 0;
            mem_acquire <= 0;
            mem_read <= 0;
            mem_write <= 0;
            st_busy <= 0;
            cmd_seen <= cmd_sync[2];
            st_ack <= cmd_sync[2];
            ld_start_seen <= ld_start_sync[2];
        end else case (state)
            S_IDLE: begin
                mem_acquire <= 0;
                if (cmd_sync[2] != cmd_seen) begin
                    cmd_seen <= cmd_sync[2];
                    st_ack <= cmd_sync[2];
                    st_is_load <= cmd_load_sync;
                    st_busy <= 1;
                    st_ok <= 0;
                    st_err <= 0;
                    timeout <= 0;
                    if (cmd_load_sync) state <= S_LOAD_QUIET;
                    else if (!pgm_running) fail();
                    else begin
                        serving <= 0;
                        loading <= 0;
                        restore_pending <= 0;
                        sv_epoch <= ~sv_epoch;
                        fill_index <= 0;
                        ss_do_save <= 1;
                        state <= S_SAVE_REQ;
                    end
                end else if (restore_pending && pgm_running) begin
                    // Loaded before the game ran (wake from sleep): restore now.
                    restore_pending <= 0;
                    if (blob_id == game_id) begin
                        ss_do_restore <= 1;
                        timeout <= 0;
                        state <= S_LOAD_REQ;
                    end
                end else if (drain_wanted) begin
                    mem_acquire <= 1;
                    ld_raddr <= drain_index[7:0];
                    state <= S_DRAIN_A;
                end else if (fill_wanted) begin
                    mem_acquire <= 1;
                    state <= S_FILL_RD;
                end
            end

            // ---------------- save ----------------
            S_SAVE_REQ: begin
                timeout <= timeout + 1'b1;
                if (ss_state != 0) begin
                    ss_do_save <= 0;
                    state <= S_SAVE_RUN;
                end else if (timed_out) fail();
            end
            S_SAVE_RUN: begin
                timeout <= timeout + 1'b1;
                if (ss_state == 0) begin
                    mem_acquire <= 1;
                    state <= S_HDR_RD;
                end else if (timed_out) fail();
            end
            S_HDR_RD: if (!mem.busy) begin
                mem_read <= 1;
                state <= S_HDR_WAIT;
            end
            S_HDR_WAIT: begin
                if (!mem.busy) mem_read <= 0;
                if (mem.rdata_ready) begin
                    // header: [31:0] save counter, [63:32] length in 32-bit words
                    // after the header (includes the end marker)
                    if (mem.rdata[63:50] != 0 || mem.rdata[49:32] == 0 ||
                        mem.rdata[49:32] > WORDS - 18'd4) fail();
                    else begin
                        serving <= 1;
                        mem_acquire <= 0;
                        state <= S_IDLE;
                    end
                end
            end
            S_FILL_RD: if (!mem.busy) begin
                mem_read <= 1;
                state <= S_FILL_WAIT;
            end
            S_FILL_WAIT: begin
                if (!mem.busy) mem_read <= 0;
                if (mem.rdata_ready) state <= S_FILL_HI;   // low half written now
            end
            S_FILL_HI: begin                            // high half written now
                fill_index <= fill_index + 18'd2;
                // The ring now holds the first 256 words (or the whole blob):
                // APF may start reading.
                if (st_busy && !st_is_load &&
                    fill_index[7:0] == 8'd254) begin
                    st_busy <= 0;
                    st_ok <= 1;
                end
                mem_acquire <= 0;
                state <= S_IDLE;
            end

            // ---------------- load ----------------
            // Copy two buffered words into one CRAM0 word.
            S_DRAIN_A: begin
                ld_raddr <= drain_index[7:0] + 8'd1;
                state <= S_DRAIN_B;
            end
            S_DRAIN_B: begin
                drain_lo <= ld_q;                    // word drain_index
                state <= S_DRAIN_WR;                 // ld_q now holds word drain_index+1
            end
            S_DRAIN_WR: if (!mem.busy) begin
                mem_write <= 1;
                state <= S_DRAIN_WAIT;
            end
            S_DRAIN_WAIT: if (!mem.busy) begin
                mem_write <= 0;
                if (drain_index == WORDS - 18'd2) begin
                    magic_ok <= drain_lo == ID_MAGIC;
                    blob_id <= ld_q;
                end
                drain_index <= drain_index + 18'd2;
                mem_acquire <= 0;
                state <= (st_busy && st_is_load) ? S_LOAD_QUIET : S_IDLE;
            end
            // Load command: wait until the whole blob (a fixed size) has been
            // written and copied and the game is running, then restore.
            S_LOAD_QUIET: begin
                mem_acquire <= 0;
                timeout <= timeout + 1'b1;
                // APF writes the blob before it sends 0x00A4; should it come
                // first, wait for the blob (APF may pause between writes).
                if (long_timed_out) fail();
                else if (drain_wanted) begin
                    mem_acquire <= 1;
                    ld_raddr <= drain_index[7:0];
                    state <= S_DRAIN_A;
                end else if (loading && settle == 0 && wr_count == WORDS &&
                             drain_index == WORDS) begin
                    loading <= 0;
                    if (!magic_ok) fail();
                    else if (!pgm_running) begin
                        // No game yet (wake): done for APF; restore once it runs.
                        restore_pending <= 1;
                        st_busy <= 0;
                        st_ok <= 1;
                        state <= S_IDLE;
                    end else if (blob_id != game_id) fail();
                    else begin
                        ss_do_restore <= 1;
                        timeout <= 0;
                        state <= S_LOAD_REQ;
                    end
                end
            end
            S_LOAD_REQ: begin
                timeout <= timeout + 1'b1;
                if (ss_state != 0) begin
                    ss_do_restore <= 0;
                    state <= S_LOAD_RUN;
                end else if (timed_out) fail();
            end
            S_LOAD_RUN: begin
                timeout <= timeout + 1'b1;
                if (ss_state == 0) begin
                    st_busy <= 0;
                    st_ok <= 1;
                    state <= S_IDLE;
                end else if (timed_out) fail();
            end

            default: fail();
        endcase
    end
endmodule
