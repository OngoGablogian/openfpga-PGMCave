module test_sram(input clk,reset,power_reset,dma,sel,input [15:0] address, data,
    input [1:0] lanes,input [15:0] memory_q, output [15:0] q, outdata,
    output ready, wait_cpu,output [16:0] pa,output oe,we,ub,lb);
    tri [15:0] dq;
    assign dq = oe ? 16'bz : memory_q;
    assign outdata = dq;
    pgm_work_sram s(.clk(clk),.reset(reset),.power_reset(power_reset),.ready(ready),.dma(dma),.cpu_selected(sel),
        .address(address),.cpu_wdata(data),.write_lanes(lanes),.q(q),
        .wait_cpu(wait_cpu),.sram_a(pa),.sram_dq(dq),.sram_oe_n(oe),
        .sram_we_n(we),.sram_ub_n(ub),.sram_lb_n(lb));
endmodule
