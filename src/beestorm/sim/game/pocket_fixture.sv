// SPDX-License-Identifier: GPL-3.0-or-later
// The host advances these clocks at the configured PLL frequencies.
module mf_pllbase(
    input refclk, rst,
    output outclk_0, outclk_1, outclk_2, outclk_3, outclk_4, outclk_5, locked
);
    assign outclk_0 = $root.pocket_fixture.sys;
    assign outclk_1 = $root.pocket_fixture.sdr;
    assign outclk_2 = $root.pocket_fixture.vid;
    assign outclk_3 = $root.pocket_fixture.vid;
    assign outclk_4 = $root.pocket_fixture.capture;
    assign outclk_5 = $root.pocket_fixture.armclk;
    assign locked = $root.pocket_fixture.locked;
endmodule

module mf_datatable(
    input [9:0] address_a, address_b,
    input clock_a, clock_b,
    input [31:0] data_a, data_b,
    input wren_a, wren_b,
    output reg [31:0] q_a, q_b
);
    reg [31:0] words [0:1023];
    always @(posedge clock_a) begin
        if (wren_a) words[address_a] <= data_a;
        q_a <= words[address_a];
    end
    always @(posedge clock_b) begin
        if (wren_b) words[address_b] <= data_b;
        q_b <= words[address_b];
    end
endmodule

module pocket_fixture(
    input sys, armclk, sdr, capture, vid, bridge, locked, wr,
    input [31:0] addr, data, keys,
    output [31:0] command, file_offset, length, slot_id, bridge_dest,
    output loaded, running, boot_display, game_de, game_vs, output [23:0] game_rgb,
    output [5:0] ca, output [15:0] cq, input [15:0] cin,
    output adv, cre, ce0, ce1, oe, we, ub, lb,
    output [5:0] ca1, output [15:0] cq1, input [15:0] cin1,
    output adv1, cre1, ce01, ce11, oe1, we1, ub1, lb1,
    output [12:0] sa, output [1:0] ba, output [2:0] cmd, output [1:0] dqm,
    output [15:0] sdq, input [15:0] sdev,
    output [23:0] rgb, output de, vs,
    output [23:0] prev_pc, output [31:0] arm_pc, output vector_seen, output [63:0] vector_line
);
    wire [16:0] work_addr;
    wire work_oe_n, work_we_n, work_ub_n, work_lb_n;
    tri [15:0] work_dq;
    reg [15:0] work_words [0:131071];
    assign work_dq = work_oe_n ? 16'hzzzz : work_words[work_addr];
    always @(posedge work_we_n) begin
        if (!work_ub_n) work_words[work_addr][15:8] <= work_dq[15:8];
        if (!work_lb_n) work_words[work_addr][7:0] <= work_dq[7:0];
    end

    tri [15:0] cram, sound, dram;
    assign sound = oe1 ? 16'bz : cin1;
    assign cq1 = sound;
    assign cram = oe ? 16'bz : cin;
    assign dram = cmd == 3'b100 ? 16'bz : sdev;
    assign cq = cram;
    assign sdq = dram;

    core_top core(
        .clk_74a(bridge), .bridge_wr(wr), .bridge_rd(1'b0),
        .bridge_addr(addr), .bridge_wr_data(data),
        .cont1_key(keys), .cont2_key('0), .cont3_key('0), .cont4_key('0),
        .cram1_a(ca1), .cram1_dq(sound), .cram1_wait(1'b0),
        .cram1_adv_n(adv1), .cram1_cre(cre1), .cram1_ce0_n(ce01), .cram1_ce1_n(ce11),
        .cram1_oe_n(oe1), .cram1_we_n(we1), .cram1_ub_n(ub1), .cram1_lb_n(lb1),
        .cram0_a(ca), .cram0_dq(cram), .cram0_wait(1'b0),
        .cram0_adv_n(adv), .cram0_cre(cre), .cram0_ce0_n(ce0), .cram0_ce1_n(ce1),
        .cram0_oe_n(oe), .cram0_we_n(we), .cram0_ub_n(ub), .cram0_lb_n(lb),
        .sram_a(work_addr), .sram_dq(work_dq), .sram_oe_n(work_oe_n),
        .sram_we_n(work_we_n), .sram_ub_n(work_ub_n), .sram_lb_n(work_lb_n),
        .dram_dq(dram), .dram_a(sa), .dram_ba(ba), .dram_dqm(dqm),
        .dram_ras_n(cmd[2]), .dram_cas_n(cmd[1]), .dram_we_n(cmd[0]),
        .video_rgb(rgb), .video_de(de), .video_vs(vs)
    );

    // Observe the exact APF target command and its four parameter registers.
    assign command     = core.icb.target_0;
    assign slot_id     = core.icb.target_20;
    assign file_offset = core.icb.target_24;
    assign bridge_dest = core.icb.target_28;
    assign length      = core.icb.target_2C;
    assign boot_display = core.boot_video.display_boot;
    assign game_de = core.game_de;
    assign game_vs = core.game_vs;
    assign game_rgb = core.game_rgb;
    assign loaded      = core.stream_loaded;
    assign running     = !core.reset;
    assign vector_seen = core.diag_vector_seen;
    assign vector_line = core.diag_vector_line;
    assign prev_pc     = {core.pgm_inst.m68000.excUnit.PcH[7:0], core.pgm_inst.m68000.excUnit.PcL};
    assign arm_pc      = core.pgm_inst.arm_dbg_pc;
endmodule
