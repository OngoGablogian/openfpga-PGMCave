// SPDX-License-Identifier: GPL-3.0-or-later
// Board wiring adapted from Arcade-IGSPGM by Martin Donlon, 2026.
// Pocket integration by EmDav.
import system_consts::*;
`default_nettype none

module core_top (
input   wire            clk_74a,
input   wire            clk_74b,

inout   wire    [7:0]   cart_tran_bank2,
output  wire            cart_tran_bank2_dir,
inout   wire    [7:0]   cart_tran_bank3,
output  wire            cart_tran_bank3_dir,
inout   wire    [7:0]   cart_tran_bank1,
output  wire            cart_tran_bank1_dir,
inout   wire    [7:4]   cart_tran_bank0,
output  wire            cart_tran_bank0_dir,
inout   wire            cart_tran_pin30,
output  wire            cart_tran_pin30_dir,
output  wire            cart_pin30_pwroff_reset,
inout   wire            cart_tran_pin31,
output  wire            cart_tran_pin31_dir,

input   wire            port_ir_rx,
output  wire            port_ir_tx,
output  wire            port_ir_rx_disable,

inout   wire            port_tran_si,
output  wire            port_tran_si_dir,
inout   wire            port_tran_so,
output  wire            port_tran_so_dir,
inout   wire            port_tran_sck,
output  wire            port_tran_sck_dir,
inout   wire            port_tran_sd,
output  wire            port_tran_sd_dir,

output  wire    [21:16] cram0_a,
inout   wire    [15:0]  cram0_dq,
input   wire            cram0_wait,
output  wire            cram0_clk,
output  wire            cram0_adv_n,
output  wire            cram0_cre,
output  wire            cram0_ce0_n,
output  wire            cram0_ce1_n,
output  wire            cram0_oe_n,
output  wire            cram0_we_n,
output  wire            cram0_ub_n,
output  wire            cram0_lb_n,

output  wire    [21:16] cram1_a,
inout   wire    [15:0]  cram1_dq,
input   wire            cram1_wait,
output  wire            cram1_clk,
output  wire            cram1_adv_n,
output  wire            cram1_cre,
output  wire            cram1_ce0_n,
output  wire            cram1_ce1_n,
output  wire            cram1_oe_n,
output  wire            cram1_we_n,
output  wire            cram1_ub_n,
output  wire            cram1_lb_n,

output  wire    [12:0]  dram_a,
output  wire    [1:0]   dram_ba,
inout   wire    [15:0]  dram_dq,
output  wire    [1:0]   dram_dqm,
output  wire            dram_clk,
output  wire            dram_cke,
output  wire            dram_ras_n,
output  wire            dram_cas_n,
output  wire            dram_we_n,

output  wire    [16:0]  sram_a,
inout   wire    [15:0]  sram_dq,
output  wire            sram_oe_n,
output  wire            sram_we_n,
output  wire            sram_ub_n,
output  wire            sram_lb_n,

input   wire            vblank,

output  wire            dbg_tx,
input   wire            dbg_rx,
output  wire            user1,
input   wire            user2,
inout   wire            aux_sda,
output  wire            aux_scl,
output  wire            vpll_feed,

output  wire    [23:0]  video_rgb,
output  wire            video_rgb_clock,
output  wire            video_rgb_clock_90,
output  wire            video_de,
output  wire            video_skip,
output  wire            video_vs,
output  wire            video_hs,

output  wire            audio_mclk,
input   wire            audio_adc,
output  wire            audio_dac,
output  wire            audio_lrck,

output  wire            bridge_endian_little,
input   wire    [31:0]  bridge_addr,
input   wire            bridge_rd,
output  reg     [31:0]  bridge_rd_data,
input   wire            bridge_wr,
input   wire    [31:0]  bridge_wr_data,

input   wire    [31:0]  cont1_key,
input   wire    [31:0]  cont2_key,
input   wire    [31:0]  cont3_key,
input   wire    [31:0]  cont4_key,
input   wire    [31:0]  cont1_joy,
input   wire    [31:0]  cont2_joy,
input   wire    [31:0]  cont3_joy,
input   wire    [31:0]  cont4_joy,
input   wire    [15:0]  cont1_trig,
input   wire    [15:0]  cont2_trig,
input   wire    [15:0]  cont3_trig,
input   wire    [15:0]  cont4_trig
);

// ---------------------------------------------------------------- safe tie-offs
assign port_ir_tx = 1'b0;
assign port_ir_rx_disable = 1'b1;
assign bridge_endian_little = 1'b0;
assign cart_tran_bank3 = 8'hzz;  assign cart_tran_bank3_dir = 1'b0;
assign cart_tran_bank2 = 8'hzz;  assign cart_tran_bank2_dir = 1'b0;
assign cart_tran_bank1 = 8'hzz;  assign cart_tran_bank1_dir = 1'b0;
assign cart_tran_bank0 = 4'hf;   assign cart_tran_bank0_dir = 1'b1;
assign cart_tran_pin30 = 1'b0;   assign cart_tran_pin30_dir = 1'bz;
assign cart_pin30_pwroff_reset = 1'b0;
assign cart_tran_pin31 = 1'bz;   assign cart_tran_pin31_dir = 1'b0;
assign port_tran_so = 1'bz;      assign port_tran_so_dir = 1'b0;
assign port_tran_si = 1'bz;      assign port_tran_si_dir = 1'b0;
assign port_tran_sck = 1'bz;     assign port_tran_sck_dir = 1'b0;
assign port_tran_sd = 1'bz;      assign port_tran_sd_dir = 1'b0;




assign dbg_tx = 1'bZ; assign user1 = 1'bZ; assign aux_scl = 1'bZ; assign vpll_feed = 1'bZ;

wire clk_sys, clk_arm25, clk_sdr, clk_sdr_capture, clk_vid, clk_vid_90, pll_locked, init_done;
mf_pllbase pll(.refclk(clk_74a),.rst(1'b0),.outclk_0(clk_sys),.outclk_1(clk_sdr),
    .outclk_2(clk_vid),.outclk_3(clk_vid_90),.outclk_4(clk_sdr_capture),.outclk_5(clk_arm25),.locked(pll_locked));
reg [1:0] mem_ready = 0;
always @(posedge clk_74a) mem_ready <= {mem_ready[0], init_done & pll_locked};
wire target_read, stream_loaded, read_error;
wire [31:0] file_offset, target_length;
wire [7:0] core_r, core_g, core_b;
wire core_hb, core_vb, core_hs, core_vs, core_ce_pix;
wire [15:0] pcm;
wire        reset_n;
wire [31:0] cmd_bridge_rd_data;
wire        ld_boot_done = mem_ready[1];
wire        status_boot_done  = ld_boot_done;
// APF can enter run mode while the PGM CPUs remain in reset for loading.
// (For a game picked from the core's own menu APF never answers Ready to Run;
// core_bridge_cmd stops waiting for it once APF has started the core.)
wire        status_setup_done = ld_boot_done;
wire        status_running    = reset_n;

wire        dataslot_requestread;      wire [15:0] dataslot_requestread_id;
wire        dataslot_requestwrite;     wire [15:0] dataslot_requestwrite_id;  wire [31:0] dataslot_requestwrite_size;
wire        dataslot_update;           wire [15:0] dataslot_update_id;        wire [31:0] dataslot_update_size;
wire        dataslot_allcomplete;
wire [31:0] rtc_epoch_seconds, rtc_date_bcd, rtc_time_bcd;  wire rtc_valid;
wire [31:0] ss_size;         // savestate blob size, fixed (pgm_savestate)
wire        savestate_start, savestate_load;
wire        savestate_start_ack, savestate_start_busy, savestate_start_ok, savestate_start_err;
wire        savestate_load_ack, savestate_load_busy, savestate_load_ok, savestate_load_err;
wire        osnotify_inmenu;
wire        target_dataslot_ack, target_dataslot_done;  wire [2:0] target_dataslot_err;
wire [31:0] target_buffer_param_struct, target_buffer_resp_struct;
wire  [9:0] datatable_addr;  wire datatable_wren;  wire [31:0] datatable_data, datatable_q;

core_bridge_cmd icb (
    .clk ( clk_74a ), .reset_n ( reset_n ),
    .bridge_endian_little ( bridge_endian_little ),
    .bridge_addr ( bridge_addr ), .bridge_rd ( bridge_rd ), .bridge_rd_data ( cmd_bridge_rd_data ),
    .bridge_wr ( bridge_wr ), .bridge_wr_data ( bridge_wr_data ),
    .status_boot_done ( status_boot_done ), .status_setup_done ( status_setup_done ), .status_running ( status_running ),
    .dataslot_requestread ( dataslot_requestread ), .dataslot_requestread_id ( dataslot_requestread_id ),
    .dataslot_requestread_ack ( 1'b1 ), .dataslot_requestread_ok ( 1'b1 ),
    .dataslot_requestwrite ( dataslot_requestwrite ), .dataslot_requestwrite_id ( dataslot_requestwrite_id ),
    .dataslot_requestwrite_size ( dataslot_requestwrite_size ),
    .dataslot_requestwrite_ack ( 1'b1 ), .dataslot_requestwrite_ok ( 1'b1 ),
    .dataslot_update ( dataslot_update ), .dataslot_update_id ( dataslot_update_id ), .dataslot_update_size ( dataslot_update_size ),
    .dataslot_allcomplete ( dataslot_allcomplete ),
    .rtc_epoch_seconds ( rtc_epoch_seconds ), .rtc_date_bcd ( rtc_date_bcd ), .rtc_time_bcd ( rtc_time_bcd ), .rtc_valid ( rtc_valid ),
    .savestate_supported ( 1'b1 ), .savestate_addr ( 32'h4000_0000 ), .savestate_size ( ss_size ),
    .savestate_maxloadsize ( ss_size ),   // fixed blob size (pgm_savestate)
    .savestate_start ( savestate_start ), .savestate_start_ack ( savestate_start_ack ), .savestate_start_busy ( savestate_start_busy ),
    .savestate_start_ok ( savestate_start_ok ), .savestate_start_err ( savestate_start_err ),
    .savestate_load ( savestate_load ), .savestate_load_ack ( savestate_load_ack ), .savestate_load_busy ( savestate_load_busy ),
    .savestate_load_ok ( savestate_load_ok ), .savestate_load_err ( savestate_load_err ),
    .osnotify_inmenu ( osnotify_inmenu ),
    .target_dataslot_read ( target_read ), .target_dataslot_write ( 1'b0 ),
    .target_dataslot_getfile ( 1'b0 ), .target_dataslot_openfile ( 1'b0 ),
    .target_dataslot_ack ( target_dataslot_ack ), .target_dataslot_done ( target_dataslot_done ), .target_dataslot_err ( target_dataslot_err ),
    .target_dataslot_id ( 16'd1 ), .target_dataslot_slotoffset ( file_offset ),
    .target_dataslot_bridgeaddr ( 32'd0 ), .target_dataslot_length ( target_length ),
    .target_buffer_param_struct ( target_buffer_param_struct ), .target_buffer_resp_struct ( target_buffer_resp_struct ),
    .datatable_addr ( 10'd3 ), .datatable_wren ( 1'b0 ),
    .datatable_data ( 32'd0 ), .datatable_q ( datatable_q )
);

wire        nv_bridge_hit, ss_bridge_hit;
wire [31:0] nv_bridge_rd_data, ss_bridge_rd_data;
// APF takes a read's data at its next read: remember which source answered.
reg [1:0] bridge_sel = 0;   // 0 command bridge, 1 NVRAM, 2 savestate
always @(posedge clk_74a) if (bridge_rd) bridge_sel <= nv_bridge_hit ? 2'd1 : ss_bridge_hit ? 2'd2 : 2'd0;
always @* bridge_rd_data = bridge_sel == 2'd1 ? nv_bridge_rd_data :
                           bridge_sel == 2'd2 ? ss_bridge_rd_data : cmd_bridge_rd_data;
wire rom_load_busy = !stream_loaded;
wire rom_data_wait;
wire rom_data_strobe;
wire [7:0] rom_data;

wire rom_set_map_base;
wire [3:0] rom_base_idx;
wire [31:0] rom_map_base;

board_cfg_t board_cfg;
// Pocket (combined CAVE core): this bitstream only runs DoDonPachi II - Bee
// Storm. The other Type 2 games' decryption and fixes are dropped by passing
// the PGM a constant game; anything else is reported unsupported (held in
// reset, error on the loading screen).
wire supported = board_cfg.game == GAME_DDP2 && board_cfg.flags == 0;

reg cart_present;
reg [23:0] cart_tile_base;
reg [23:0] cart_prog_base;
reg [23:0] cart_music_base;

reg [1:0] apf_run = 0;
// Pocket clock -> V3021. APF sends the time once (host command 0x0090) and
// rtc_valid then stays high, so only its rising edge is passed on: the V3021
// reloads its calendar each time bit 64 changes, and then runs on its own.
// (Toggling on the level reloaded it on almost every clock, freezing the
// clock the game sees.) The PGM waits for the time, for up to ~2.7 s.
reg rtc_toggle = 0;
reg rtc_valid_prev = 0;
reg [2:0] rtc_sync = 0;
reg [64:0] game_rtc = 0;
reg rtc_ready = 0;
reg [26:0] rtc_wait_count = 0;
always @(posedge clk_74a) begin
    rtc_valid_prev <= rtc_valid;
    if (rtc_valid && !rtc_valid_prev) rtc_toggle <= ~rtc_toggle;
end
always @(posedge clk_sys) begin
    rtc_sync <= {rtc_sync[1:0], rtc_toggle};
    if (rtc_sync[2] != game_rtc[64]) begin
        game_rtc <= {rtc_sync[2], 8'h00, 4'd0, rtc_time_bcd[27:24] + 4'd1,
                     rtc_date_bcd[23:0], rtc_time_bcd[23:0]};
        rtc_ready <= 1;
    end
    if (&rtc_wait_count) rtc_ready <= 1;
    else rtc_wait_count <= rtc_wait_count + 1'b1;
end
always @(posedge clk_sys) apf_run <= {apf_run[0], reset_n};
// Pocket menu settings from interact.json (shared with the CAVE bitstream).
// Every entry is write-only and persisted by APF, which writes it before reset
// exit and then once per frame.
//   F0000030..3C  PGM DIP bits 0..3 (1 = switch On: service/test mode,
//                 music off, voice off, free play)
//   F0000040      pause while the Pocket menu is open (1 = on, the default)
//   F0000050      reset game (action; any write)
//   F0000060      screen rotation: scaler slot 0-3 in video.json (0 = default)
//   F0000070      audio low-pass filter: 0 = off, 1-8 (see pgm_av.sv)
reg [3:0] slot_dip = 4'h0;
reg [1:0] slot_rotation = 2'd0;
reg [3:0] audio_filter = 4'd0;   // clk_74a, used there by pgm_av
reg       slot_menu_pause = 1'b1;
reg       slot_reset_toggle = 1'b0;
always @(posedge clk_74a)
    if (bridge_wr)
        case (bridge_addr)
            32'hF0000030: slot_dip[0] <= bridge_wr_data[0];
            32'hF0000034: slot_dip[1] <= bridge_wr_data[0];
            32'hF0000038: slot_dip[2] <= bridge_wr_data[0];
            32'hF000003C: slot_dip[3] <= bridge_wr_data[0];
            32'hF0000040: slot_menu_pause <= bridge_wr_data[0];
            32'hF0000050: slot_reset_toggle <= ~slot_reset_toggle;
            32'hF0000060: slot_rotation <= bridge_wr_data[1:0];
            32'hF0000070: audio_filter <= (bridge_wr_data[3:0] > 4'd8) ? 4'd0 : bridge_wr_data[3:0];
            default: ;
        endcase
// Quasi-static settings: a two-stage synchronizer is enough.
reg [5:0] settings_meta = 6'b100000, settings = 6'b100000;
always @(posedge clk_sys) begin
    settings_meta <= {slot_menu_pause, slot_reset_toggle, slot_dip};
    settings <= settings_meta;
end
wire [7:0] game_dip = {4'h0, settings[3:0]};
// Menu reset: hold the PGM in reset for ~1.3 ms after each "Reset game", and
// when Test Mode is switched on: Bee Storm only reads the test DIP at boot, so
// the restart takes it straight to the test menu, as the CAVE games do.
reg        soft_reset_seen = 0;
reg        test_mode_seen = 0;
reg [15:0] soft_reset_count = 0;
always @(posedge clk_sys) begin
    soft_reset_seen <= settings[4];
    test_mode_seen <= settings[0];
    if (settings[4] != soft_reset_seen || (settings[0] && !test_mode_seen)) soft_reset_count <= 16'hFFFF;
    else if (soft_reset_count != 0) soft_reset_count <= soft_reset_count - 1'b1;
end
wire soft_reset = soft_reset_count != 0;
wire workram_ready;   // pgm_work_sram ready: low only while clearing work RAM (clk_sys)
wire nv_hold;   // pgm_nvram: PGM held in reset while APF reads the save
wire nv_load_done, nv_clear_req;   // pgm_nvram: save loaded, rest of work RAM cleared
wire [15:0] nv_clear_from;
wire reset = !workram_ready || !apf_run[1] || rom_load_busy || !supported || soft_reset || nv_hold || !rtc_ready || !nv_load_done;
reg [31:0] pgm_slot_size = 0;
always @(posedge clk_74a) begin
    if (bridge_wr && bridge_addr == 32'hF0000020) pgm_slot_size <= bridge_wr_data;
    if (dataslot_update && dataslot_update_id == 16'd1) pgm_slot_size <= dataslot_update_size;
end

pgm_slot_stream stream(.bridge_clk(clk_74a), .sys_clk(clk_sys), .pll_locked(mem_ready[1]),
    .all_complete(dataslot_allcomplete), .slot_size(pgm_slot_size), .bridge_wr, .bridge_addr,
    .bridge_data(bridge_wr_data), .target_read, .file_offset, .target_length,
    .target_ack(target_dataslot_ack), .target_done(target_dataslot_done), .target_error(target_dataslot_err),
    .stream_loaded, .read_error, .byte_strobe(rom_data_strobe), .byte_data(rom_data), .byte_wait(rom_data_wait));
wire [26:0] sdr_ch1_addr, sdr_ch2_addr, sdr_ch4_addr, sdr_ch5_addr;
wire sdr_ch1_req, sdr_ch2_req, sdr_ch4_req, sdr_ch5_req;
wire sdr_ch1_ack, sdr_ch2_ack, sdr_ch4_ack, sdr_ch5_ack;
wire [31:0] sdr_ch1_dout;

wire [63:0] sdr_ch2_dout;

wire [63:0] sdr_ch3_dout;
wire sdr_ch3_ack;

wire [63:0] sdr_ch4_dout;

wire [63:0] sdr_ch5_dout;   // sprite A-ROM (colour)

wire [26:0] sdr_cpu_addr, sdr_rom_addr;
wire [15:0] sdr_cpu_din, sdr_rom_din;
wire [1:0] sdr_cpu_be, sdr_rom_be;
wire sdr_cpu_req, sdr_rom_req;
wire sdr_cpu_rw, sdr_rom_rw;

wire [26:0] sdr_ch3_addr = rom_load_busy ? sdr_rom_addr : sdr_cpu_addr;
wire [15:0] sdr_ch3_din = sdr_rom_din;
wire [63:0] sdr_cpu_dout;
wire bios_req, sdr_cpu_ack;
wire [1:0] sdr_ch3_be = rom_load_busy ? sdr_rom_be : 2'b00;
wire sdr_ch3_req = rom_load_busy ? sdr_rom_req : bios_req;

wire sdr_rom_ack = rom_load_busy ? sdr_ch3_ack : sdr_rom_req;
wire sdr_ch3_rnw = rom_load_busy ? sdr_rom_rw  : 1;

pgm_pocket_sdram sdram
(
    .clk_capture(clk_sdr_capture),
    .init(~pll_locked),        // reset to initialize RAM
    .clk(clk_sdr), .init_done(init_done),         // clock 64MHz

    .doRefresh(core_vb),

    .SDRAM_DQ(dram_dq),    // 16 bit bidirectional data bus
    .SDRAM_A(dram_a),     // 13 bit multiplexed address bus
    .SDRAM_DQML(dram_dqm[0]),  // two byte masks
    .SDRAM_DQMH(dram_dqm[1]),  //
    .SDRAM_BA(dram_ba),    // two banks
    .SDRAM_nCS(),   // a single chip select
    .SDRAM_nWE(dram_we_n),   // write enable
    .SDRAM_nRAS(dram_ras_n),  // row address select
    .SDRAM_nCAS(dram_cas_n),  // columns address select
    .SDRAM_CKE(dram_cke),   // clock enable
    .SDRAM_CLK(dram_clk),   // clock for chip

    .ch1_addr(sdr_ch1_addr),    // 25 bit address for 8bit mode. addr[0] = 0 for 16bit mode for correct operations.
    .ch1_dout(sdr_ch1_dout),    // data output to cpu
    .ch1_req(sdr_ch1_req),     // request
    .ch1_ack(sdr_ch1_ack),

    .ch2_addr(27'd0),
    .ch2_dout(),
    .ch2_req(1'b0),
    .ch2_ack(),

    .ch3_addr(sdr_ch3_addr),
    .ch3_dout(sdr_ch3_dout),
    .ch3_din(sdr_ch3_din),
    .ch3_be(sdr_ch3_be),
    .ch3_req(sdr_ch3_req),
    .ch3_rnw(sdr_ch3_rnw),     // 1 - read, 0 - write
    .ch3_ack(sdr_ch3_ack),

    .ch4_addr(sdr_ch4_addr),
    .ch4_dout(sdr_ch4_dout),
    .ch4_req(sdr_ch4_req),
    .ch4_ack(sdr_ch4_ack),

    .ch5_addr(sdr_ch5_addr),
    .ch5_dout(sdr_ch5_dout),
    .ch5_req(sdr_ch5_req),
    .ch5_ack(sdr_ch5_ack)
);
ddr_if ddr_host(), ddr_romload_loader(), ddr_f2(), cpu_bus(), runtime_bus();
// CRAM0 also holds the savestate blob (SS_DDR_BASE = 0x3CE00000, free space).
// The PGM's savestate engine reaches it through ddr_f2 like its caches; the
// APF bridge side (pgm_savestate) shares the ROM loader's CRAM0 port, which is
// idle once the game is loaded.
ddr_if ddr_load_or_ss(), ss_mem_bridge();
ddr_if loader_prot(), loader_sound(), audio_bus(), sound_host();
pgm_type2_load_split split(.loader(ddr_romload_loader), .prot(loader_prot), .sound(loader_sound));
ddr_mux arm_cpu(.clk(clk_sys), .x(runtime_bus), .a(ddr_f2), .b(cpu_bus));
ddr_mux load_or_ss(.clk(clk_sys), .x(ddr_load_or_ss), .a(loader_prot), .b(ss_mem_bridge));
ddr_mux protect_bus(.clk(clk_sys), .x(ddr_host), .a(runtime_bus), .b(ddr_load_or_ss));
ddr_mux sound_bus(.clk(clk_sys), .x(sound_host), .a(audio_bus), .b(loader_sound));
pgm_pocket_ddr protect_memory(.clk(clk_sys), .reset(!pll_locked), .bus(ddr_host), .*);
pgm_pocket_ddr #(.PAGE(8'h3d)) sound_memory(.clk(clk_sys), .reset(!pll_locked), .bus(sound_host),
    .cram0_a(cram1_a), .cram0_dq(cram1_dq), .cram0_wait(cram1_wait), .cram0_clk(cram1_clk),
    .cram0_adv_n(cram1_adv_n), .cram0_cre(cram1_cre), .cram0_ce0_n(cram1_ce0_n), .cram0_ce1_n(cram1_ce1_n),
    .cram0_oe_n(cram1_oe_n), .cram0_we_n(cram1_we_n), .cram0_ub_n(cram1_ub_n), .cram0_lb_n(cram1_lb_n));
pgm_type2_cpu_rom main_rom(.clk(clk_sys), .enable(!rom_load_busy), .req(sdr_cpu_req), .addr(sdr_cpu_addr),
    .ack(sdr_cpu_ack), .data(sdr_cpu_dout), .sdr_req(bios_req), .sdr_ack(sdr_ch3_ack), .sdr_data(sdr_ch3_dout), .bus(cpu_bus));
wire [31:0] audio_addr = sdr_ch2_addr[25] ? {8'h3d,sdr_ch2_addr[23:0]} :
    (32'h3dc00000 + {11'd0,(sdr_ch2_addr[20:0] ^ 21'h100000)});
pgm_type2_line_reader sound_rom(.clk(clk_sys), .enable(!rom_load_busy), .req(sdr_ch2_req), .addr(audio_addr),
    .ack(sdr_ch2_ack), .data(sdr_ch2_dout), .bus(audio_bus));

// Game ID for Memories: a rotate-and-XOR of every byte of the game's ROM
// stream (different games and ROM versions give different IDs).
reg [31:0] rom_id = 0;
always @(posedge clk_sys)
    if (!pll_locked) rom_id <= 0;
    else if (rom_data_strobe) rom_id <= {rom_id[30:0], rom_id[31]} ^ {24'd0, rom_data};
wire       ss_do_save, ss_do_restore;
wire [3:0] ss_state;
pgm_savestate savestate(
    .bridge_clk(clk_74a), .bridge_wr, .bridge_rd, .bridge_addr, .bridge_wr_data,
    .bridge_hit(ss_bridge_hit), .bridge_rd_data(ss_bridge_rd_data),
    .savestate_start, .savestate_start_ack, .savestate_start_busy, .savestate_start_ok, .savestate_start_err,
    .savestate_load, .savestate_load_ack, .savestate_load_busy, .savestate_load_ok, .savestate_load_err,
    .savestate_size(ss_size),
    .sys_clk(clk_sys), .sys_reset(!pll_locked), .pgm_running(!reset), .game_id(rom_id),
    .ss_do_save, .ss_do_restore, .ss_state, .mem(ss_mem_bridge)
);
// Bee Storm only: the loader's decryption is fixed to Bee Storm's.
rom_loader #(.FIXED_GAME(1), .PROFILE_GAME(GAME_DDP2)) rom_loader(
    .sys_clk(clk_sys),

    .ioctl_wr(rom_data_strobe),
    .ioctl_data(rom_data),
    .ioctl_wait(rom_data_wait),

    .sdr_addr(sdr_rom_addr),
    .sdr_data(sdr_rom_din),
    .sdr_be(sdr_rom_be),
    .sdr_req(sdr_rom_req),
    .sdr_ack(sdr_rom_ack),
    .sdr_rw(sdr_rom_rw),

    .ddr(ddr_romload_loader),

    .board_cfg(board_cfg),

    .set_map_base(rom_set_map_base),
    .map_base(rom_map_base),
    .base_idx(rom_base_idx)
);

reg prev_rom_load_busy;

always_ff @(posedge clk_sys) begin
    prev_rom_load_busy <= rom_load_busy;

    if (rom_load_busy & ~prev_rom_load_busy) begin
        cart_present <= 0;
    end

    if (rom_set_map_base) begin
        case (rom_base_idx)
            1: begin
                cart_prog_base <= rom_map_base[23:0];
                cart_present <= 1;
            end
            2: begin
                cart_tile_base <= rom_map_base[23:0];
                cart_present <= 1;
            end
            3: begin
                cart_music_base <= rom_map_base[23:0];
                cart_present <= 1;
            end
            default: begin end
        endcase
    end
end

wire [15:0] pad[0:3];
assign {pad[3],pad[2],pad[1],pad[0]} = {cont4_key[15:0],cont3_key[15:0],cont2_key[15:0],cont1_key[15:0]};
wire [9:0] joystick[0:3];
wire [3:0] start, coin, trig_l;
genvar p;
generate for (p=0;p<4;p=p+1) begin : controls
    reg [15:0] meta=0, key=0;
    always @(posedge clk_sys) begin meta <= pad[p]; key <= meta; end
    assign joystick[p] = {key[9:4], key[0],key[1],key[2],key[3]};
    assign start[p] = key[15];
    assign trig_l[p] = key[8];
    coin_pulse coin_stretch(.clk(clk_sys), .vblank(core_vb), .button(key[14]), .pulse(coin[p]));
end
endgenerate
// Work RAM as the APF nonvolatile slot 2 (bridge 0x20000000, 128 KiB). Boot
// done doesn't wait for anything here: the work RAM is cleared after the save
// has loaded, and only the part the save didn't fill (a late boot done makes
// APF fail with "Host commands ignored").
wire        nv_req, nv_we, nv_ack;
wire [14:0] nv_addr;
wire [31:0] nv_wdata, nv_rdata;
wire        nv_snoop_we;
wire [15:0] nv_snoop_addr, nv_snoop_data;
wire [1:0]  nv_snoop_lanes;
pgm_nvram nvram(
    .bridge_clk(clk_74a), .bridge_wr, .bridge_rd, .bridge_addr, .bridge_wr_data,
    .bridge_hit(nv_bridge_hit), .bridge_rd_data(nv_bridge_rd_data),
    .sys_clk(clk_sys), .sys_reset(!pll_locked), .pgm_in_reset(reset),
    .all_complete(dataslot_allcomplete), .clear_req(nv_clear_req), .clear_from(nv_clear_from),
    .workram_ready, .load_done(nv_load_done),
    .snoop_we(nv_snoop_we), .snoop_addr(nv_snoop_addr), .snoop_data(nv_snoop_data), .snoop_lanes(nv_snoop_lanes),
    .hold_pgm(nv_hold), .nv_req, .nv_we, .nv_addr, .nv_wdata, .nv_ack, .nv_rdata
);

// Pause while the Pocket menu is open (menu setting, on by default). PGM.sv
// stops the 68000, ARM, Z80, sound and clock chip at the next frame boundary
// (MiSTer's OSD pause).
(* async_reg = "true" *) reg [1:0] inmenu_sync = 0;
always @(posedge clk_sys) inmenu_sync <= {inmenu_sync[0], osnotify_inmenu};
wire menu_pause = inmenu_sync[1] && settings[5];
// Pause button: L on player 1's controller toggles the same pause. It clears
// whenever the PGM is reset (a new game, Reset Game) or a Memory is loaded:
// a paused 68000 can't run the restore's register reload or rebuild the
// sprite list, so a load while paused showed a garbled frame until unpaused.
// L is ignored while the Pocket menu is open (the core still sees the pad).
// After a Memory is restored, let the game run until two vblanks have passed
// even if a pause is on (the menu is open during a load): the 68000 has to
// reload its registers and the IGS023 rebuild the sprite list from the loaded
// RAM. The game moves on by at most two frames.
reg restoring = 0, post_load = 0, vb_prev = 0, post_vb = 0;
always @(posedge clk_sys) begin
    vb_prev <= core_vb;
    if (reset) begin
        restoring <= 0;
        post_load <= 0;
    end else if (ss_do_restore) begin
        restoring <= 1;          // held until the PGM's savestate logic starts
    end else if (restoring) begin
        if (ss_state == 0) begin // restore finished
            restoring <= 0;
            post_load <= 1;
            post_vb <= 0;
        end
    end else if (post_load && core_vb && !vb_prev) begin
        post_vb <= 1;
        if (post_vb) post_load <= 0;
    end
end

reg l_prev = 0, button_pause = 0;
always @(posedge clk_sys) begin
    l_prev <= trig_l[0];
    if (reset || ss_do_restore) button_pause <= 0;
    else if (trig_l[0] && !l_prev && !inmenu_sync[1]) button_pause <= !button_pause;
end
wire game_pause = (menu_pause || button_pause) && !post_load;

PGM #(.ENABLE_SAVESTATES(1'b1)) pgm_inst(
    .sram_power_reset(!pll_locked), .workram_ready,
    .workram_clear_req(nv_clear_req), .workram_clear_from(nv_clear_from),
    .nv_req, .nv_we, .nv_addr, .nv_wdata, .nv_ack, .nv_rdata,
    .nv_snoop_we, .nv_snoop_addr, .nv_snoop_data, .nv_snoop_lanes,
    .sram_a, .sram_dq, .sram_oe_n, .sram_we_n, .sram_ub_n, .sram_lb_n,
    .clk_50m(clk_sys),
    .clk_arm25(clk_arm25),
    .reset(reset),

    .pause(game_pause),

    .nvram_wr(1'b0),
    .nvram_addr(17'd0),
    .nvram_data(8'd0),
    .nvram_q(),

    .game(GAME_DDP2),
    .board_flags(8'd0),

    .ce_pixel(core_ce_pix),
    .hsync(core_hs),
    .hblank(core_hb),
    .vsync(core_vs),
    .vblank(core_vb),
    .red(core_r),
    .green(core_g),
    .blue(core_b),

    .dipswitch(game_dip),
    .region(8'hff),

    .joystick_p1(joystick[0]),
    .joystick_p2(joystick[1]),
    .joystick_p3(joystick[2]),
    .joystick_p4(joystick[3]),

    .start(start),
    .coin(coin),

    .audio_out(pcm),

    .diag_fetch_seen(), .diag_fetch_addr(),   // loading-screen debug readouts removed (space)
    .sdr_cpu_addr(sdr_cpu_addr),
    .sdr_cpu_q(sdr_cpu_dout),
    .sdr_cpu_req(sdr_cpu_req),
    .sdr_cpu_ack(sdr_cpu_ack),

    .sdr_tile_addr(sdr_ch1_addr),
    .sdr_tile_q(sdr_ch1_dout),
    .sdr_tile_req(sdr_ch1_req),
    .sdr_tile_ack(sdr_ch1_ack),

    .sdr_audio_addr(sdr_ch2_addr),
    .sdr_audio_q(sdr_ch2_dout),
    .sdr_audio_req(sdr_ch2_req),
    .sdr_audio_ack(sdr_ch2_ack),

    .cart_present,
    .cart_prog_base,
    .cart_tile_base,
    .cart_music_base,

    .sdr_sprite_addr(sdr_ch4_addr),
    .sdr_sprite_q(sdr_ch4_dout),
    .sdr_sprite_req(sdr_ch4_req),
    .sdr_sprite_ack(sdr_ch4_ack),

    .sdr_arom_addr(sdr_ch5_addr),
    .sdr_arom_q(sdr_ch5_dout),
    .sdr_arom_req(sdr_ch5_req),
    .sdr_arom_ack(sdr_ch5_ack),

    .ddr(ddr_f2),

    .ss_index(2'b0),
    .ss_do_save(ss_do_save),
    .ss_do_restore(ss_do_restore),
    .ss_state_out(ss_state),

    .mister_rtc(game_rtc),

    .sync_fix(1'b1),
    .audio_filter_en(2'b00),

    .global_flip_x(1'b0),
    .global_flip_y(1'b0)
);
wire [23:0] game_rgb;
wire game_de, game_hs, game_vs;
// While a Memory loads, the IGS023 shows VRAM and palette as they are being
// rewritten, then a frame or two while the game rebuilds its sprites: show
// black until the loaded frame is ready. Mute while paused (the sound chip
// is stopped mid-sample) and while a Memory is saved or loaded.
wire av_blank = ss_do_restore || restoring || post_load;
wire av_mute = av_blank || ss_state != 0 || game_pause;
pgm_av av(.video_rgb(game_rgb), .video_de(game_de), .video_hs(game_hs), .video_vs(game_vs),
          .blank(av_blank), .mute(av_mute), .*);
reg saw_cpu_read = 0, saw_color = 0;
always @(posedge clk_sys) begin
    if (reset) begin
        saw_cpu_read <= 0;
        saw_color <= 0;
    end else begin
        if (sdr_cpu_req != sdr_cpu_ack) saw_cpu_read <= 1;
        if (core_ce_pix && !core_hb && !core_vb && |{core_r,core_g,core_b}) saw_color <= 1;
    end
end
// Loading screen: a progress bar only. EmDav's debug readouts (status lamps
// and ROM/vector dumps, shown while R was held) were removed to make room
// for Memories, as in the CAVE core.
// The bar shows the share of the file read so far (clk_74a domain, like the
// stream); the loading screen uses video.json slot 2 (rotation 0).
wire [7:0] load_progress;
pgm_load_progress load_prog(.clk(clk_74a), .offset(file_offset), .size(pgm_slot_size),
    .loaded(stream_loaded), .progress(load_progress));
pgm_boot_video #(.BOOT_SLOT(2'd2)) boot_video(
    .clk_vid, .show(reset || !saw_color), .read_error, .scaler_slot(slot_rotation),
    .progress(load_progress), .game_rgb, .game_de, .game_hs, .game_vs,
    .video_rgb, .video_de, .video_hs, .video_vs);
endmodule
`default_nettype wire





