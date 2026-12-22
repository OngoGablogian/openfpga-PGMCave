module store_proof(input [3:0] kind, opcode, input [2:0] phase, input [4:0] count,
                   input exec, thumb, output write, output [1:0] size, store_size);
  Control dut(.clock(1'b0), .reset(1'b0), .io_nextStatus_thumb(thumb),
              .io_signals_memWidth(size), .io_signals_storeWidth(store_size),
              .io_signals_memWrite(write));
  always_comb begin
    force dut.instruction_kind = kind;
    force dut.instruction_opcode = opcode;
    force dut.stage = phase;
    force dut.counter = count;
    force dut.execute = exec;
  end
endmodule
