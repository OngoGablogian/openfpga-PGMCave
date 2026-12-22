# The Gladiator v107 board simulation

The fixture simulates the Pocket core, APF command bridge, slot streamer, video output, controls and the SDRAM, CRAM and SRAM pins. The PLL uses ideal clocks. The active image is 448 by 224 pixels.

Use Verilator 5.054, PowerShell and a C++ compiler. On Windows, start an x64 Visual Studio developer shell, set `VERILATOR_ROOT` and pass `-Verilator` with the path to `verilator_bin.exe`. On Linux or WSL, run the script in PowerShell with Verilator, GNU Make and a C++ compiler on PATH.

```powershell
./Run-Simulation.ps1 -Rom /path/to/theglad.rom -OutputDirectory /path/to/private-sim -Frames 30
```

Use the packed ROM produced by the project's game-image packer. The output directory holds native programs, generated model files, game-derived memory images and sampled PPM frames. Use a separate, private directory for each concurrent run.

By default, a dedicated instance of the fixed-game loader processes every byte of the packed ROM into simulated physical memory. The running board then receives the real region headers and the first eight bytes of each section through its APF slot. The fixture inverts the preloaded BIOS vector words so booting requires the real APF transfer to replace them. This avoids clocking the entire board while transferring 63 MB.

The host acknowledges APF ready-to-run (0140) before deferred reads. The default test releases APF run (0011) early, then sends the first successful read response without an intermediate busy response. Subsequent reads include busy. Use `-LateRun` to hold APF run until the complete image is consumed. The fixture checks that the arcade CPUs wait for both events and the independent diagnostic raster displays while the core loads.

With `-FullSlot`, the memory devices start empty. The fixture transfers the entire packed ROM in the block sizes requested by the APF slot streamer and checks the slot ID, offsets and lengths. This mode takes substantially longer.

The SDRAM model retains the final word after a burst. Its default timing places each new DQ value after the FPGA's capture edge. Use `-FastSdramData` for data valid before that edge. Both cases model a CAS latency of three at 100 MHz. On a cold boot with the BIOS as the first region, the fixture checks the first acknowledged 64-bit SDRAM vector fetch against the actual eight BIOS bytes sent through the slot. Repeat a run with the other timing to exercise both capture windows.

The runner reports frame number, active pixels, color count, CPU program counters and SDRAM reads. It saves early and every tenth non-monochrome frame as binary PPM, plus the last requested frame if it contains multiple colors. Use `-CoinFrame` and `-StartFrame` to press each control for four frames. Both parameters accept a single frame or a comma-separated list of frames in PowerShell. Frame zero disables the corresponding press. Use `-ActionFrames 250,270,290` to press PGM A for four frames at each listed frame, for example to confirm a character selection and fire in the game. A completed run checks video dimensions and APF progress. Inspect the captured images to confirm what the game displays.

To replay a frame with a different set of future controller inputs, add `-CheckpointFrame 220` to save at the end of frame 220. Resume with `-ResumeCheckpoint /path/to/private-sim/frame-220.vlsave -Frames 300`. Controller events and the stop frame use the original frame numbers. Reuse the same ROM, HDL, fixture, compiler and Verilator version. The checkpoint restores the SDRAM data timing used by its original run. A checkpoint includes the complete simulated machine and your ROM in memory, so keep the checkpoint with the private game files.
