// SPDX-License-Identifier: GPL-3.0-or-later
// Run against rom_cache, system_consts and dualport_ram_unreg (Verilator model).
module rom_cache_reset_tb;
bit clk=0;
always #1 clk=~clk;
reg reset=1,ack=0,as_n=1;
reg [22:0] addr=0;
wire [15:0] d;
wire [26:0] reqaddr;
wire request,dtack_n;
reg [63:0] mem=64'h04d0000000000082;
rom_cache dut(clk,reset,reqaddr,mem,request,ack,1'b1,23'h80000,as_n,dtack_n,addr,d);
integer i;
reg [63:0] vectors;
initial begin
  // Recreate the exact prior cache false-hit condition.
  @(negedge clk); dut.prev_reset=1; dut.version=0;
  repeat(4) @(negedge clk);
  reset=0;
  for(i=0;i<4;i=i+1)begin
    addr=i; as_n=0;
    repeat(2) @(negedge clk);
    if(i==0)begin
      if(request!==1 || reqaddr!==0 || dtack_n!==1) $fatal(1,"vector false hit or wrong bus address");
      ack=request; @(negedge clk);
    end else if(request!==ack) $fatal(1,"line was not cached");
    if(dtack_n!==0) $fatal(1,"missing DTACK");
    vectors[i*16+:16]=d;
    as_n=1; @(negedge clk);
  end
  if(vectors!==mem) $fatal(1,"vector mismatch");
  $display("PASS reset vectors SP=%h%h PC=%h%h",vectors[15:0],vectors[31:16],vectors[47:32],vectors[63:48]);
  $finish;
end
endmodule
