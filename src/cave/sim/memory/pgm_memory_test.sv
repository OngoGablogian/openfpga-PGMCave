// SPDX-License-Identifier: GPL-3.0-or-later
// Pin-level memory fixture. Read words are supplied by the C++ device model.
module altddio_out #(parameter extend_oe_disable="", intended_device_family="",
    invert_output="", lpm_hint="", lpm_type="", oe_reg="", power_up_high="", width=1)
    (input datain_h, datain_l, outclock, aclr, aset, oe, outclocken, sclr, sset,
     output dataout);
    assign dataout = outclock ? datain_h : datain_l;
endmodule

module pgm_memory_test(
    input clk, reset, rd, wr, input [31:0] addr, input [63:0] wdata,
    input [7:0] burst, mask, output [63:0] rdata, output ready, busy,
    output [5:0] ca, output [15:0] cq, input [15:0] cin,
    output adv,cre,ce0,ce1,oe,we,ub,lb,
    input [26:0] vaddr, input [15:0] sdin, sdev, input [1:0] smask,
    input [4:0] req, input sread, output [4:0] ack, output init_done,
    output [25:1] pword, output [12:0] sa, output [1:0] ba,
    output [2:0] cmd, output [1:0] dqm, output [15:0] sdq,
    output [31:0] s1, output [63:0] s2,s3,s4,s5
);
    ddr_if bus();
    assign bus.read=rd; assign bus.write=wr; assign bus.wdata=wdata;
    assign bus.addr=addr; assign bus.burstcnt=burst; assign bus.byteenable=mask;
    assign rdata=bus.rdata; assign ready=bus.rdata_ready; assign busy=bus.busy;
    tri [15:0] cram;
    assign cram=oe ? 16'bz : cin;
    assign cq=cram;
    pgm_pocket_ddr c(.clk(clk),.reset(reset),.bus(bus),.cram0_a(ca),.cram0_dq(cram),
        .cram0_wait(1'b0),.cram0_adv_n(adv),.cram0_cre(cre),.cram0_ce0_n(ce0),
        .cram0_ce1_n(ce1),.cram0_oe_n(oe),.cram0_we_n(we),.cram0_ub_n(ub),
        .cram0_lb_n(lb),.cram0_clk());
    tri [15:0] sdram;
    assign sdram = cmd==3'b100 ? 16'bz : sdev;
    assign sdq=sdram;
    pgm_pocket_sdram s(.cart_vectors(1'b0),.init(reset),.clk(clk),.clk_capture(~clk),.doRefresh(1'b0),.init_done(init_done),
        .SDRAM_DQ(sdram),.SDRAM_A(sa),.SDRAM_DQML(dqm[0]),.SDRAM_DQMH(dqm[1]),
        .SDRAM_BA(ba),.SDRAM_nWE(cmd[0]),.SDRAM_nCAS(cmd[1]),.SDRAM_nRAS(cmd[2]),
        .SDRAM_nCS(),.SDRAM_CKE(),.SDRAM_CLK(),
        .ch1_addr(vaddr),.ch1_dout(s1),.ch1_req(req[0]),.ch1_ack(ack[0]),
        .ch2_addr(vaddr),.ch2_dout(s2),.ch2_req(req[1]),.ch2_ack(ack[1]),
        .ch3_addr(vaddr),.ch3_dout(s3),.ch3_req(req[2]),.ch3_ack(ack[2]),.ch3_rnw(sread),
        .ch3_din(sdin),.ch3_be(smask),
        .ch4_addr(vaddr),.ch4_dout(s4),.ch4_req(req[3]),.ch4_ack(ack[3]),
        .ch5_addr(vaddr),.ch5_dout(s5),.ch5_req(req[4]),.ch5_ack(ack[4]));
    assign pword=s.physical_word(vaddr);
endmodule
