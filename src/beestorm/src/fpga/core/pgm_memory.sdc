# AS4C32M16MSA-6BIN, Alliance Memory rev 1.0, AC characteristics.
# CL3 tAC=5.5, tOH=2.5, setup=2.0, hold=1.0 ns. Allow 0.3 ns
# output flight mismatch and 0.6 ns round trip. PCB delays are estimates.
set pgm_mem_pll [get_pins -compatibility_mode {ic|pll|mf_pllbase_inst|altera_pll_i|general[1].gpll~PLL_OUTPUT_COUNTER|divclk}]
create_generated_clock -name pgm_dram -source $pgm_mem_pll -invert [get_ports dram_clk]
set pgm_dram_out [get_ports {dram_a[*] dram_ba[*] dram_dq[*] dram_dqm[*] dram_ras_n dram_cas_n dram_we_n dram_cke}]
set_output_delay -clock pgm_dram -max 2.3 $pgm_dram_out
set_output_delay -clock pgm_dram -min -1.3 $pgm_dram_out
set_input_delay -clock pgm_dram -max 6.1 [get_ports {dram_dq[*]}]
set_input_delay -clock pgm_dram -min 2.5 [get_ports {dram_dq[*]}]

# The -1.25 ns PLL samples the previous SDRAM beat ~13.75 ns after its
# launch, ~3.75 ns into the next beat's clock-to-pin round trip. Check
# setup to the later sample. TimeQuest derives hold against the immediately
# subsequent SDRAM launch (3.75 ns); overriding hold would skip a beat.
set pgm_read_sample [get_registers {*|sdram|pin_sample[*]}]
set_multicycle_path -setup -end 2 -from [get_clocks pgm_dram] -to $pgm_read_sample

# AS1C8M16PL-70BIN, asynchronous multiplexed bus. One address hold
# cycle after ADV rises, four 20 ns write cycles, data sampled three
# cycles after OE falls at the pins. tAA=70, tOE=20, tWP=45, tAVH=2 ns. Include pin routing in
# these windows with 10 ns output and 8 ns input. Every CRAM0 output now comes from a fast output register in its I/O cell (clock network,
# clock-to-out and the output buffer, ~7 ns, the same in every fit), and all outputs reach the pins one clock after the controller's state.
# OE is low at the pins for 60 ns before the sample edge: 60 - 10 - 8 = 42 ns for tOE=20, and the address (ADV) leads the sample by
# 120 ns: 120 - 10 - 8 = 102 ns for tAA=70. Address hold after ADV rises is at least 20 - 10 = 10 ns (tAVH=2); the WE pulse spans six
# cycles, far over tWP=45. No clock on CRAM.
set pgm_cram_out [get_ports {cram0_dq[*] cram0_a[*] cram0_oe_n cram0_we_n cram0_adv_n cram0_ce0_n cram0_ce1_n cram0_cre cram0_lb_n cram0_ub_n}]
set_max_delay 10.0 -from [get_registers {*|protect_memory|*}] -to $pgm_cram_out
set_max_delay 8.0 -from [get_ports {cram0_dq[*]}] -to [get_registers {*|protect_memory|read_data[*]}]
# AS6C2016-55BIN async SRAM; 4 board clocks per DMA word gives 80 ns.
# 80 - 12 - 10 = 58 ns for SRAM tAA=55 and PCB propagation (12 ns, as in the
# CAVE core: with the savestate port the address mux is three levels deep).
set_max_delay 12.0 -from [get_registers {*|pgm_inst|*}] -to [get_ports {sram_a[*] sram_oe_n sram_we_n sram_lb_n sram_ub_n}]
# sram_dq is only driven for writes: SETUP_WRITE drives it one clock before
# WE falls, and WE rises three clocks later (80 ns after the data launch;
# tDW = 25 ns), so the 12 ns read budget doesn't apply. 15 ns also keeps the
# turn-off inside the clock that always follows a write before OE can fall.
set_max_delay 15.0 -from [get_registers {*|pgm_inst|*}] -to [get_ports {sram_dq[*]}]
set_max_delay 10.0 -from [get_ports {sram_dq[*]}] -to [get_registers {*|pgm_inst|*}]

set pgm_cram_out [get_ports {cram1_dq[*] cram1_a[*] cram1_oe_n cram1_we_n cram1_adv_n cram1_ce0_n cram1_ce1_n cram1_cre cram1_lb_n cram1_ub_n}]
# CRAM1 (sound) uses the same controller, so the same 10 ns budget applies.
set_max_delay 10.0 -from [get_registers {*|sound_memory|*}] -to $pgm_cram_out
set_max_delay 8.0 -from [get_ports {cram1_dq[*]}] -to [get_registers {*|sound_memory|read_data[*]}]
