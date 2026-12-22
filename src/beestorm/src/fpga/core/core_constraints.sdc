derive_clock_uncertainty
# The controller-facing APF bridge, the analog outputs and block handshakes
# synchronize across separate clock domains. PGM system, pixel and SDRAM
# clocks remain related in TimeQuest.
set_clock_groups -asynchronous -group [get_clocks clk_74a] -group [get_clocks {*PLL_OUTPUT_COUNTER*}]
set_clock_groups -asynchronous -group [get_clocks bridge_spiclk] -group [get_clocks clk_74a]
read_sdc "core/pgm_memory.sdc"

# 50 MHz video/sound fetch addresses go straight into the SDRAM command
# (pgm_pocket_sdram.sv): a request is served no earlier than the second
# 100 MHz edge after it was launched, and its address is held until ack.
set pgm_sdr_cmd [get_registers {*|pgm_pocket_sdram:sdram|cas_addr[*] *|pgm_pocket_sdram:sdram|SDRAM_A[*] *|pgm_pocket_sdram:sdram|SDRAM_BA[*]}]
set pgm_board [get_clocks -nowarn {ic|pll|mf_pllbase_inst|altera_pll_i|general[0].gpll~PLL_OUTPUT_COUNTER|divclk}]
set_multicycle_path -setup -end 2 -from $pgm_board -to $pgm_sdr_cmd
set_multicycle_path -hold -end 1 -from $pgm_board -to $pgm_sdr_cmd

# tv80 IR, IncDecZ and the two register banks all update on ClkEn (ce_8m
# and !BusAck). ce_8m is the rising transition of divider bit 2, separated
# by at least four system clocks even if the fractional divider catches up.
set z80_ir [get_registers {*|tv80_core:i_tv80_core|IR[*]}]
set z80_dest [get_registers {*|tv80_core:i_tv80_core|IncDecZ* *|tv80_reg:i_reg|RegsH* *|tv80_reg:i_reg|RegsL*}]
set_multicycle_path -setup -end 2 -from $z80_ir -to $z80_dest
set_multicycle_path -hold -end 1 -from $z80_ir -to $z80_dest
# Reserve a routing margin on the 50-to-100 MHz memory handoff. Sign-off
# uses the PLL-derived uncertainty at each operating corner.
if {$::quartus(nameofexecutable) eq "quartus_fit"} {
    set pgm_board_clk [get_clocks -nowarn {ic|pll|mf_pllbase_inst|altera_pll_i|general[0].gpll~PLL_OUTPUT_COUNTER|divclk}]
    set pgm_memory_clk [get_clocks -nowarn {ic|pll|mf_pllbase_inst|altera_pll_i|general[1].gpll~PLL_OUTPUT_COUNTER|divclk}]
    # 0.5 (was 0.35), as in the CAVE core: rom_loader sdr_addr -> sdram ch3_addr_1
    # missed hold at fast 0 C there once the device was 95% full.
    set_clock_uncertainty -add -enable_same_physical_edge -hold -from $pgm_board_clk -to $pgm_memory_clk 0.5
    # Same for the 50 MHz <-> ARM clock handoff (CAVE core, 98% full).
    set pgm_arm_clk [get_clocks -nowarn {ic|pll|mf_pllbase_inst|altera_pll_i|general[5].gpll~PLL_OUTPUT_COUNTER|divclk}]
    set_clock_uncertainty -add -enable_same_physical_edge -hold -from $pgm_board_clk -to $pgm_arm_clk 0.2
    set_clock_uncertainty -add -enable_same_physical_edge -hold -from $pgm_arm_clk -to $pgm_board_clk 0.2
    # And the 100 -> 50 MHz return (sdram ch4_dout -> sprite flip_scan_arom_offset
    # missed hold by 15 ps at fast 0 C, Memories test 3 seed 2).
    set_clock_uncertainty -add -enable_same_physical_edge -hold -from $pgm_memory_clk -to $pgm_board_clk 0.2
    # Type 2 cartridge data feeds the on-chip 68000 ROM cache on the same edge.
    # Add routing margin for short 50 MHz paths into packed M10K registers.
    set_clock_uncertainty -add -enable_same_physical_edge -hold -from $pgm_board_clk -to $pgm_board_clk 0.18
    # Diagnostic snapshots cross from the system clock into the pixel clock.
    set pgm_pixel_clk [get_clocks -nowarn {ic|pll|mf_pllbase_inst|altera_pll_i|general[2].gpll~PLL_OUTPUT_COUNTER|divclk}]
    set_clock_uncertainty -add -enable_same_physical_edge -hold -from $pgm_board_clk -to $pgm_pixel_clk 0.22
}
