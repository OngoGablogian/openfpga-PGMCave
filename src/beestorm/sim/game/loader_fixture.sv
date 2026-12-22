// SPDX-License-Identifier: GPL-3.0-or-later
import system_consts::*;
module loader_reference(input logic clk, input logic wr, input logic [7:0] data,
  output logic wait_out, output logic [26:0] saddr, output logic [15:0] sdata,
  output logic [1:0] sbe, output logic sreq, input logic sack, output logic srw,
  output logic [31:0] daddr, output logic [63:0] ddata, output logic dwrite);
  ddr_if mem();
  assign mem.busy = 0;
  assign mem.rdata = 0;
  assign mem.rdata_ready = 0;
  assign daddr = mem.addr;
  assign ddata = mem.wdata;
  assign dwrite = mem.write;
  rom_loader dut(.sys_clk(clk), .ioctl_wr(wr), .ioctl_data(data),
      .ioctl_wait(wait_out), .sdr_addr(saddr), .sdr_data(sdata), .sdr_be(sbe),
      .sdr_req(sreq), .sdr_ack(sack), .sdr_rw(srw), .ddr(mem),
      .board_cfg(), .base_idx(), .map_base(), .set_map_base());
endmodule


