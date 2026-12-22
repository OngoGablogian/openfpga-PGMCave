# PGM memory controller regression
From the port root with Verilator 5 and a C++ compiler:
~~~sh
verilator --cc --exe --build --top-module pgm_memory_test -Wno-fatal \
  vendor/pgm/rtl/ddram.sv src/fpga/core/pgm_pocket_ddr.sv \
  src/fpga/core/pgm_pocket_sdram.sv sim/memory/pgm_memory_test.sv \
  "$PWD/sim/memory/test.cpp"
./obj_dir/Vpgm_memory_test
./obj_dir/Vpgm_memory_test early
~~~
The second invocation advances SDRAM data by one controller tick and holds the final word on DQ. Both runs check the very first acknowledged BIOS vector read, then exercise CPU, tile, sprite, sound, and loader SDRAM ports, each ROM
region boundary, byte lanes, and bursts. It also checks CRAM chip selection,
configuration values, byte-masked writes, and a read crossing the two-die
boundary. Device timing and the fitted pin paths need separate Quartus analysis.

The external 68000 work RAM test starts the AS6C2016 with all words nonzero.
It verifies the one-time power-on clear of 65,536 words, reset persistence,
read/write DTACK, individual byte lane writes, and four-cycle sprite DMA reads.
~~~sh
verilator --cc --exe --build --top-module test_sram -Wno-fatal \
  src/fpga/core/pgm_work_sram.sv sim/memory/test_sram.sv \
  "$PWD/sim/memory/test_sram.cpp"
./obj_dir/Vtest_sram
~~~
