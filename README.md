<div align="center">

# IGS PolyGame Master CAVE core for Analogue Pocket

**A fork of EmDav's IGS PolyGame Master cores for the Analogue Pocket, focused on the CAVE shooters as well as DoDonPachi II - Bee Storm:**

<table>
<tr>
<td align="center" valign="top" width="20%">
<a href="Screenshots/ddpdoj.png"><img src="Screenshots/ddpdoj.png" width="130" alt="DoDonPachi Dai-Ou-Jou title screen"></a><br>
<b>DoDonPachi<br>Dai&#8209;Ou&#8209;Jou</b><br>
<sub><i>CAVE · 2002</i></sub>
</td>
<td align="center" valign="top" width="20%">
<a href="Screenshots/ddpdojblk.png"><img src="Screenshots/ddpdojblk.png" width="130" alt="DoDonPachi Dai-Ou-Jou Black Label title screen"></a><br>
<b>DoDonPachi<br>Dai&#8209;Ou&#8209;Jou<br>Black Label</b><br>
<sub><i>CAVE · 2002</i></sub>
</td>
<td align="center" valign="top" width="20%">
<a href="Screenshots/ket.png"><img src="Screenshots/ket.png" width="130" alt="Ketsui: Kizuna Jigoku Tachi title screen"></a><br>
<b>Ketsui: Kizuna Jigoku Tachi</b><br>
<sub><i>CAVE · 2003</i></sub>
</td>
<td align="center" valign="top" width="20%">
<a href="Screenshots/espgal.png"><img src="Screenshots/espgal.png" width="130" alt="Espgaluda title screen"></a><br>
<b>Espgaluda</b><br>
<sub><i>CAVE · 2003</i></sub>
</td>
<td align="center" valign="top" width="20%">
<a href="Screenshots/ddp2.png"><img src="Screenshots/ddp2.png" width="130" alt="DoDonPachi II - Bee Storm title screen"></a><br>
<b>DoDonPachi II - Bee Storm</b><br>
<sub><i>IGS · 2001</i></sub>
</td>
</tr>
</table>

</div>

## Changes from EmDav's Releases

- **All PGM CAVE Games, DoDonPachi II - Bee Storm, and Their Variants Are Supported**: Games are named after the MAME titles and include starting NVRAM saves.
- **Test Mode and Reset**: Available in the core menu, which gives access to each game's test menu (autofire, difficulty, continues, and so on) and to reset the current game.
- **NVRAM Saving**: Allows test-menu settings and high scores to be saved. This also lets DoDonPachi Dai-Ou-Jou Black Label (and its variants) boot.
- **Pause in Menu**: Gameplay pauses while the Pocket menu is open (can be disabled).
- **Pause Button**: **L** pauses and resumes the game (can be remapped in the core menu).
- **Screen Rotation**: Includes a core menu setting to rotate the screen 90°, 180°, or 270° counter-clockwise.
- **Loading Another Game from the Core Menu**: This now works (it used to hang on the loading screen).
- **Simplified Loading Screen**: A white progress bar at the bottom of the screen, similar to the Pocket's stock loading screen. It turns red if the game can't be loaded.
- **Memories (Save States)**: Built on the MiSTer core's save-state engine, with a fix for a MiSTer bug that could break the sound after loading a state.
- **Sleep and Wake Supported**: Quick press the power button during gameplay to put the Pocket to sleep. When woken up, the game is reloaded and the state is restored.
- **Audio Filter**: A core menu setting with MiSTer's eight "Arcade LPF" filters (2, 4, 6 or 8 kHz, 1st or 2nd order), recalculated for the Pocket.
- **Fixed Real Time Clock**: The clock is set from the Pocket's time when the game starts, then keeps running. EmDav's DoDonPachi II - Bee Storm core kept reloading the time from when the core started, so the clock never moved.
- **Updated ROM Builder Script**: A new cross-platform Python script for building your IGS PGM ROMs. It supports every game, so it can be used with EmDav's other PGM cores.

## Supported Games

| Game | Set | Info |
| --- | :---: | :---: |
| DoDonPachi - Feng Bao (China, ver. 100)                                     | `ddp2100c`   | -                                                                                          |
| DoDonPachi - Feng Bao (China, ver. 101)                                     | `ddp2101c`   | -                                                                                          |
| DoDonPachi - Feng Bao (China, ver. 102)                                     | `ddp2c`      | -                                                                                          |
| DoDonPachi - Feng Bao (Taiwan, ver. 100)                                    | `ddp2100t`   | -                                                                                          |
| DoDonPachi - Feng Bao (Taiwan, ver. 101)                                    | `ddp2101t`   | -                                                                                          |
| DoDonPachi - Feng Bao (Taiwan, ver. 102)                                    | `ddp2t`      | -                                                                                          |
| DoDonPachi Dai-Ou-Jou (Japan, 2002.04.05 Master Ver)                        | `ddpdojb`    | -                                                                                          |
| DoDonPachi Dai-Ou-Jou (Japan, 2002.04.05 Master Ver, location test)         | `ddpdojp`    | -                                                                                          |
| DoDonPachi Dai-Ou-Jou (Japan, 2002.04.05.Master Ver, 68k Label V100)        | `ddpdoja`    | -                                                                                          |
| DoDonPachi Dai-Ou-Jou (Japan, 2002.04.05.Master Ver, 68k Label V101)        | `ddpdoj`     | -                                                                                          |
| DoDonPachi Dai-Ou-Jou - Blue Label Arrange                                  | `ddpdojblue` | [`Patched`](https://retro-meister.github.io/ddpdoj-blue-label/)                            |
| DoDonPachi Dai-Ou-Jou Black Label (2011.03.03 CONVERSION+)                  | `ddpdojblkp` | [`Patched`](https://ikotsu.blogspot.com/2012/05/dodonpachi-doj-black-label-save-hack.html) |
| DoDonPachi Dai-Ou-Jou Black Label (Japan, 2002.10.07 Black Ver)             | `ddpdojblkb` | -                                                                                          |
| DoDonPachi Dai-Ou-Jou Black Label (Japan, 2002.10.07.Black Ver, newer)      | `ddpdojblk`  | -                                                                                          |
| DoDonPachi Dai-Ou-Jou Black Label (Japan, 2002.10.07.Black Ver, older)      | `ddpdojblka` | -                                                                                          |
| DoDonPachi II (Japan, ver. 100)                                             | `ddp2100j`   | -                                                                                          |
| DoDonPachi II (Japan, ver. 101)                                             | `ddp2101j`   | -                                                                                          |
| DoDonPachi II (Japan, ver. 102)                                             | `ddp2j`      | -                                                                                          |
| DoDonPachi II - Bee Storm (Korea, ver. 100)                                 | `ddp2100k`   | -                                                                                          |
| DoDonPachi II - Bee Storm (Korea, ver. 101)                                 | `ddp2101k`   | -                                                                                          |
| DoDonPachi II - Bee Storm (Korea, ver. 102)                                 | `ddp2k`      | -                                                                                          |
| DoDonPachi II - Bee Storm (World, ver. 100)                                 | `ddp2100`    | -                                                                                          |
| DoDonPachi II - Bee Storm (World, ver. 101)                                 | `ddp2101`    | -                                                                                          |
| DoDonPachi II - Bee Storm (World, ver. 102)                                 | `ddp2`       | -                                                                                          |
| DoDonPachi II - Fung Bou (Hong Kong, ver. 100)                              | `ddp2100hk`  | -                                                                                          |
| DoDonPachi II - Fung Bou (Hong Kong, ver. 101)                              | `ddp2101hk`  | -                                                                                          |
| DoDonPachi II - Fung Bou (Hong Kong, ver. 102)                              | `ddp2hk`     | -                                                                                          |
| DoDonPachi III (World, 2002.05.15 Master Ver)                               | `ddp3`       | -                                                                                          |
| Espgaluda (2003.10.15 Master Ver)                                           | `espgal`     | -                                                                                          |
| Espgaluda (2003.10.15 SAVEFIX VER)                                          | `espgalhs`   | [`Patched`](https://ikotsu.blogspot.com/2015/01/espgaluda-save-hack.html)                  |
| Ketsui - Kizuna Jigoku Tachi (2003.01.01 Master Ver)                        | `ketb`       | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2003.01.01 Master Ver.)                       | `keta`       | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2003.01.01. Master Ver.)                      | `ket`        | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2003.01.01. Master Ver.) (alt ROM fill)       | `ket1`       | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2003.01.01. SAVEFIX VER)                      | `keths`      | [`Patched`](https://ikotsu.blogspot.com/2012/08/ketsui-save-hack.html)                     |
| Ketsui - Kizuna Jigoku Tachi (2012.04.17 ARRANGE VER) (hack)                | `ketarr10`   | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2012.04.17 FAST. VER) (hack)                  | `ketarrf`    | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2012.06.26 ARRANGE 1.5 VER) (hack)            | `ketarr15`   | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2012.06.26 ARRANGE 1.51 VER) (hack)           | `ketarr151`  | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2012.06.27 MR.STOIC 1.5 VER) (hack)           | `ketarrs15`  | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2012.06.27 MR.STOIC 1.51 VER) (hack)          | `ketarrs151` | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (2014.07.16 ARRANGE 1.7 VER) (hack)            | `ketarr`     | -                                                                                          |
| Ketsui - Kizuna Jigoku Tachi (IKD 2007 Special - 2007 Cave Matsuri Version) | `ketikd`     | -                                                                                          |
| Ketsui Deathtiny - Kizuna Jigoku Tachi (Custom Difficulty 2)                | `ketps402`   | `Patched`                                                                                  |
| Ketsui Deathtiny - Kizuna Jigoku Tachi (Custom Difficulty 3)                | `ketps403`   | `Patched`                                                                                  |
| Ketsui Deathtiny - Kizuna Jigoku Tachi (Custom Difficulty 4)                | `ketps404`   | `Patched`                                                                                  |
| Ketsui Deathtiny - Kizuna Jigoku Tachi (Custom Difficulty 5)                | `ketps405`   | `Patched`                                                                                  |
| Ketsui Deathtiny - Kizuna Jigoku Tachi (Custom Difficulty 6)                | `ketps406`   | `Patched`                                                                                  |
| Ketsui Deathtiny - Kizuna Jigoku Tachi (Custom Difficulty 7)                | `ketps407`   | `Patched`                                                                                  |
| Ketsui Deathtiny - Kizuna Jigoku Tachi (Custom Difficulty 8)                | `ketps408`   | `Patched`                                                                                  |
| Ketsui Deathtiny - Kizuna Jigoku Tachi (Custom Difficulty 9)                | `ketps409`   | `Patched`                                                                                  |
| Ketsui Deathtiny - Kizuna Jigoku Tachi (Super Easy)                         | `ketps4se`   | `Patched`                                                                                  |

**Games marked `Patched` in the Info field aren't in MAME, but you only need the standard MAME sets: the ROM builder patches them while building the `.rom` files.**

- **The below list is the basic set of MAME Merged ROMs (0.289 or newer) you'll need to run every game on this core.**

| MAME Merged Set |
| :---: |
| `ddp2.zip`   |
| `ddp3.zip`   |
| `espgal.zip` |
| `ket.zip`    |
| `pgm.zip`    |

## Installing

Download the latest `PGMCave-<version>.zip` from [Releases](../../releases) and copy these folders onto the SD card:

- `Assets/igspgmcave/common` (empty: your `.rom` files go here, see [Building the Games](#building-the-games))
- `Assets/igspgmcave/Ongo.PGMCave`
- `Cores/Ongo.PGMCave`
- `Platforms`
- `Saves/igspgmcave/common`

The core shows up in the menu under **IGS PGM CAVE**, and doesn't touch EmDav's IGS PolyGame Master cores.

**Don't let the release's `Saves` replace saves already on your card**, or your settings and high scores will be lost. In Finder, choose **Skip** for those files; on Windows, choose **Skip these files**.

**Updating from a version installed as `EmDav.PGMCave`:** this core used to replace EmDav's Cave core, and now has its own folders.

1. Move your CAVE and DoDonPachi II - Bee Storm `.rom` files from `Assets/igspgm/common` to `Assets/igspgmcave/common`, or copy them if you also use EmDav's Cave or Bee Storm cores (or build them again with the ROM builder).
2. Move your `.sav` files for these games from `Saves/igspgm/common` to `Saves/igspgmcave/common`, so your settings and high scores carry over.
3. Delete `Cores/EmDav.PGMCave` and `Assets/igspgm/EmDav.PGMCave`, then copy the new folders. To use EmDav's stock Cave core too, install it again from his release, or let the ROM builder (without `-c`) write its menu entries.
4. Memories and core menu settings are kept per core, so they start fresh (old Memories stay with the old core name).

### Building the Games

The games are packed `.rom` images built from your own MAME ZIPs by the Python ROM builder. Each release has it as its own download, `PGMCave-ROM-Builder-<version>.zip`, holding a `PGMCave ROM Builder` folder (the same as [`tools/rom_builder`](tools/rom_builder/README-pack_pgm.md) in the repo). It needs only Python 3.8 or newer (on Windows, type `py` instead of `python3`). From inside that folder:

```
python3 pack_pgm.py <folder with your MAME ZIPs> -c
```

(From a copy of the repo, run `tools/rom_builder/pack_pgm.py` instead.) This writes a `PGM Pocket Output` folder next to the script, laid out like the SD card: copy what's inside it to the root of your card. With `-c` (`--cave`) it builds only this core's games, the CAVE games and DoDonPachi II - Bee Storm, as `.rom` files in `Assets/igspgmcave/common`; their menu entries, MRAs and saves come with the release.

| Option | What it does |
| --- | --- |
| `-c`, `--cave` | This core's games (`.rom` files only). |
| `-o <folder>` | Write somewhere else, for example straight to your SD card. |
| `--only ddp3 ket` | Only these sets. |

With `-e` (`--emdav`) it builds games for EmDav's PGM cores instead: every PGM game it finds in your ZIPs, as `.rom` files in `Assets/igspgm/common` (EmDav's platform), with a menu entry for each in his cores' folders. With `-p` (`--pgm`) it builds the games for the [PGM core](https://github.com/OngoGablogian/openfpga-PGM), as `.rom` files in `Assets/pgm/common`. The options can be combined, for example `-c -p`. Run that way on your card (`-o`), it also moves menu entries from an earlier release into or out of `_alternatives`.

#### Using Other MRA Tools

The `.rom` files are plain MRA output: the core's headers are written into the MRAs, so the ROM builder only assembles each one and applies its `<patch>` elements. Other MRA tools build the same files. Built from the same MAME ZIPs with [mra-tools-c](https://github.com/mist-devel/mra-tools-c), they come out byte-identical to the ROM builder's. Each game's MRA comes with the core, next to its menu entry and with the same name (for example `Assets/igspgmcave/Ongo.PGMCave/Ketsui - Kizuna Jigoku Tachi (2003.01.01. Master Ver.).mra` beside its `.json`), and each MRA has the MD5 of the `.rom` it builds, which the ROM builder checks. A few things to know:

- **File names:** each `.rom` must be named after the MRA's `<setname>` (for example `ket.rom`), since that's the file its menu entry loads. They go in `Assets/igspgmcave/common`.
- **Patched games:** the tool must support MRA `<patch>` elements (mra-tools-c does).
- **Finding ROMs:** MRA tools look for the file names the MRA lists, in the ZIPs it names. The ROM builder also matches each file by CRC across all your ZIPs, so it can still build a game from a MAME set of a different version where an MRA tool reports files missing.

**Updaters:** the MRAs next to the menu entries are there so updaters such as pupdate can build the games from your MAME ZIPs themselves, as proposed in [jotego/jtbin#430](https://github.com/jotego/jtbin/issues/430). Until your updater does that, build them with the ROM builder or an MRA tool as above.

## Pocket Menu Options

| Option | What it does |
| --- | --- |
| Load Arcade Game | Loads a new game |
| Test Mode (DIP) | PGM DIP 1. Enabling this setting boots into the board's test menu, where the games keep their settings. Turn it off and exit or reset again to play. DoDonPachi II - Bee Storm restarts when it's turned on, since the game only checks it when it starts. |
| Pause in Menu | On by default: the game pauses while the Pocket menu is open. Turn it off to keep the game running behind the menu. |
| Screen Rotation (CCW) | Rotates the picture counter-clockwise by **90°**, **180°**, or **270°** (default is **0°**). Great for playing docked on a rotated display. |
| Audio Filter | Softens the sound with one of MiSTer's "Arcade LPF" filters: **2KHz**, **4KHz**, **6KHz** or **8KHz**, each as **1st** order (plus a gentle cut at 20 kHz) or **2nd** order (steeper). Default is **Off**. |
| Reset Game | Resets the PGM without reloading the ROM. With **Pause in Menu** on, the game starts again once the menu is closed. |

The Pocket remembers the Test Mode, Pause in Menu, Screen Rotation and Audio Filter settings, and both bitstreams read them from the same place. The core also accepts PGM DIPs 2–4 (Music, Voice, Free Play) at `0xF0000034`–`0xF000003C`. They aren't in the menu because these games keep those settings in their own test menus. DIPs 5–8 are set per game by its menu entry (`0xF0000028`, bits 7–4, 1 = On): every CAVE entry writes them, normally all off, and the Espgaluda save hack's entry turns DIP 8 on, which it needs to keep high scores.

## Two Bitstreams

The CAVE games use the PGM's type 1 protection board, and DoDonPachi II - Bee Storm uses type 2, with a different protection ARM setup. The two can't fit in the Pocket's FPGA together, so the core ships two bitstreams, as Dyreschlock's Toaplan 2 core does.

- **`core.json`** lists both: `pgmcave.rbf_r` (id 0) and `beestorm.rbf_r` (id 1).
- **Menu entries** pick their bitstream with `"core_select": {"id": N, "select": true}`. With `select` on, the Pocket switches bitstreams when needed, so the right one is always running.
- **Shared files:** `data.json`, `interact.json`, `video.json`, `input.json` and `audio.json` are shared by both bitstreams, so every data slot, menu option and input means the same thing in both.
- **DoDonPachi II - Bee Storm's saves:** each DoDonPachi II - Bee Storm entry names its own `.sav` in slot 2. Without that, the Pocket kept the previous game's save in slot 2 when switching from a CAVE game to DoDonPachi II - Bee Storm, and quitting it overwrote that game's save.
- **DoDonPachi II - Bee Storm's memory:** the 68000 program and the protection ARM's ROM and RAM live in CRAM0, and the sound samples in CRAM1. The CAVE games' program is in SDRAM.
- **DoDonPachi II - Bee Storm Only:** the DoDonPachi II - Bee Storm bitstream accepts only the DoDonPachi II - Bee Storm sets. The other type 2 games (Knights of Valour 2, Martial Masters, Dragon World 2001 and Pretty Chance) are dropped to make room for Memories, and the loading bar turns red if one is picked.

## NVRAM Saving

The PGM's 128 KiB work RAM is battery-backed on the real board, and the games keep their test-menu settings and high scores there. The core treats it as a nonvolatile data slot (slot 2, bridge address `0x20000000`). The Pocket loads it when a game starts and writes it back when you quit the core or power off. (Sleep is enabled since Memories need it; see below.)

- **File:** `Saves/igspgmcave/common/<set>.sav`, a 128 KiB work RAM image in the same layout as MAME and MiSTer `.nv` files (16-bit words, low byte first), so those can be copied over and renamed.
- **Menu entries:** each one names its save file in slot 2.
- **Swapping with MiSTer:** MiSTer `.nvm` files load on the Pocket once renamed to `<set>.sav`, and Pocket saves keep the same layout.
- **Default saves:** DoDonPachi Dai-Ou-Jou, Ketsui, and their variants ship with MAME's default NVRAM as their first save. Espgaluda and DoDonPachi II - Bee Storm have no default, so they ship with a blank (all-zero) save instead: the Pocket only writes a save back to a file that already exists. DoDonPachi Dai-Ou-Jou Black Label (and its variants) show `ROM ERROR !` without their default. DoDonPachi II - Bee Storm keeps its operator settings (credits, demo sound, continues, lives, difficulty) and high scores there, separately for each version.
- **How saving works:** the Pocket saves when the core is being left. Its first read of the slot holds the PGM in reset, which stops the 68000 and sprite DMA so work RAM can be streamed out unchanged. The Pocket buffers bridge reads: the word it stores for a read is the data the core shows at its next read, so `pgm_nvram.sv` latches each word on `bridge_rd` and holds it until then (as `core_bridge_cmd.v` does). Reads come back to back (about 500 ns per word), too fast to reach the SRAM, so they are answered from block RAM: the first KiB from a copy kept current by snooping every 68000 write to it (loading writes through to it too), and the rest from a 256-word ring that streams work RAM about 200 ns per word ahead of the Pocket and never overwrites a word the Pocket has not read yet. Every read of word 0 restarts the ring. The Pocket can pause mid-save while it writes the SD card, so the game stays stopped until reads have been idle for about 2 s. The core never touches work RAM while a game is running.
- **Boot:** the core reports "boot done" as soon as its clocks and SDRAM are up, as in EmDav's release. The work RAM is cleared afterwards, once the Pocket has loaded the save, and only the part the save didn't fill. (Waiting for the clear before "boot done" sometimes made the Pocket give up with `Error in framework RS: Host commands ignored`.)

## Clock, Sound and Pause

- **Clock:** the PGM's V3021 clock starts from the Pocket's time, which the Pocket sends once at boot, and then runs on its own. The game waits for that time (up to ~3 s). (EmDav's Bee Storm core reloaded the boot-time value over and over, so its clock never advanced.)
- **Audio filter:** **Audio Filter** (`0xF0000070`, 0 = off, 1–8) runs MiSTer's "Arcade LPF" set (from [Filters_MiSTer](https://github.com/MiSTer-devel/Filters_MiSTer)) on the game's sound before it goes to the Pocket. MiSTer's coefficients are for its 7.056 MHz audio rate, so the same analog filters were recalculated for this core's filter rate (74.25 MHz ÷ 192 ≈ 386.7 kHz, fast enough that it also smooths the step from the sound chip's ~33 kHz to the Pocket's 48 kHz), with unity gain at the lowest frequencies; the response matches MiSTer's to within 0.1 dB up to 20 kHz. "1st" is a 1st-order filter at the cutoff plus 2nd order at 20 kHz, "2nd" a 2nd-order filter. One multiplier does the sums in turn (`pgm_av.sv`), and with it off the sound is unchanged.
- **Pause:** with **Pause in Menu** on, opening the Pocket menu stops the 68000, protection ARM, Z80, sound and clock chip at the next frame boundary (the pause MiSTer uses for its OSD), and the game carries on from the same frame when the menu closes.
- **Pause button:** **L** on player 1's controller toggles the same pause (it's ignored while the Pocket menu is open). A reset (a new game, **Reset Game**) or loading a Memory clears it, so the game carries on from the loaded state once the menu closes. After a load the game runs for up to two frames even behind the menu, so the 68000 can reload its registers and the sprite list is rebuilt before the picture is held. The picture is black until then, rather than showing video and palette RAM as they are rewritten.
- **Sound while paused:** the sound is muted while the game is paused (menu or **L**) and while a Memory is saved or loaded; the stopped sound chip otherwise left a faint static.

## Memories (Save States)

The Pocket's **Memories** save and load the whole machine with the MiSTer core's save-state logic, which both bitstreams now build in. The Pocket only offers Memories to cores that set `sleep_supported` in `core.json` (sleep uses the same save states), so sleep is enabled too.

- **What's saved:** 68000 work RAM, video and palette RAM, the Z80 and its RAM, the ICS2115 sound chip, the IGS023/026 and the protection ARM. A state is 637,696 bytes in both bitstreams, laid out like a MiSTer `.ss` file without the protection chips these games don't have, and stored padded to 640 KiB. MiSTer and Pocket states aren't interchangeable.
- **Wrong-game check:** the last 8 bytes of a state hold `PGMS` and an ID computed from the game's ROM, and the core refuses to load a state made with a different game or ROM version (the Pocket reports an error instead of the game crashing). This also stops a CAVE state loading into DoDonPachi II - Bee Storm and the reverse.
- **Where it lives:** the state is built in free space in CRAM0, the PSRAM that already holds the protection ARM's ROM and RAM (`0x3CE00000`; MiSTer uses DDR at `0x3E000000`).
- **Saving:** the core pauses the game (as the MiSTer OSD does), writes the state to CRAM0 and checks its header. Every game's state is the same size; the Pocket sees a fixed 640 KiB (padding, then the ID) and anything larger is an error. The Pocket then reads it from bridge address `0x40000000`, served from a 256-word ring that is refilled from CRAM0 ahead of the Pocket, as for NVRAM.
- **Loading:** the Pocket writes the state to `0x40000000`. It is copied to CRAM0 as it arrives, then the core restores it and the game carries on from the saved frame.
- **Sound after a load:** the Z80 writes to its RAM straight from its bus signals, whether it's running or paused. A restore brings its registers back one at a time, with the write signal before the address and data, so a state saved while the Z80 was writing could make it write a stray byte into its freshly restored RAM. Depending on where that byte landed, the sound came back silent, loud and garbled, or the game stopped with `Z80 CMD ERROR`. The Z80 can't write to its RAM during a restore now, and the interrupted write finishes once the restore is done. This bug is in the MiSTer core too; it showed up most in Ketsui after saving during heavy sound, and in DoDonPachi II - Bee Storm.
- **Sleep:** at sleep the Pocket takes a savestate while the game runs (saved as `/System/user_sleepstate.sta`), then stops the core as it would when quitting (Reset Enter, then the NVRAM save). On wake it starts the core again and loads that state before the game ROM has streamed in (the core only streams it once the load is finished), so with no game running yet the core reports the load done as soon as the state is in CRAM0, and restores it once the game starts, if the state's game ID matches the ROM.
- **Work RAM:** it lives in the Pocket's SRAM rather than block RAM, so save-state accesses go through the SRAM controller's own port instead of MiSTer's block-RAM adaptor. Loading a state also loads its high scores and settings, which then reach the `.sav` file.
- **Fitting it in:** the save logic is large for the Pocket's FPGA, so each bitstream sheds what its games never use: the IGS022, IGS025 and ASIC3 protection chips (other PGM games) are kept out of the save logic so synthesis still removes them, as is the protection ARM's second shared-RAM chip (type 3 boards only, saved as zeros); the CAVE bitstream accepts only Ketsui, Espgaluda and DoDonPachi Dai-Ou-Jou (plus the unprotected plain PGM board of the Dai-Ou-Jou location test), and the DoDonPachi II - Bee Storm bitstream only its own sets, so the other games' ROM decryption and fixes are dropped; the loading screen is just a progress bar (the debug readouts are gone); and both are synthesized for area (`OPTIMIZATION_TECHNIQUE AREA`, `BALANCED` mode) instead of EmDav's `AGGRESSIVE PERFORMANCE`. To keep timing that way, the SDRAM controller maps the video and sound fetch addresses as it serves them (giving those 50 MHz paths two 100 MHz periods instead of one) and checks for an overdue refresh a clock ahead, and the protection ROM cache keeps its valid bits in its tag RAM instead of a 512-entry register array (in DoDonPachi II - Bee Storm it also clears them at every reset, since another version from the menu brings a different internal ROM). CRAM0's outputs (and in DoDonPachi II - Bee Storm CRAM1's, for the sound samples) are driven from registers in the FPGA's I/O cells, so their timing to the pins is the same in every build; the accesses take the same number of clocks as before.
- **Z80:** the Z80 is the MiSTer core's `tv80_auto_ss.sv` (the tv80 with generated savestate access, built with `USE_AUTO_SS`), as on MiSTer; the plain tv80 has no way to save its registers.
- **Files** (in `src/cave/` and `src/beestorm/`): `src/fpga/core/pgm_savestate.sv` (bridge side, CRAM0 copy, Pocket commands), `src/fpga/core/pgm_work_sram.sv` (work RAM port), `vendor/pgm/rtl/PGM.sv`, `igs027a.sv` and `system_consts.sv` (save logic trimmed to each bitstream's hardware), `vendor/pgm/rtl/tv80_auto_ss.sv` (Z80).

## Loading Games

The core asks the Pocket for the game's `.rom` itself (a deferred data slot), streaming it in 16 KiB blocks while the loading screen shows its progress. Before it can, it tells the Pocket "Ready to Run". On a normal launch the Pocket answers that once it has loaded the game's other files. When a game is picked from the core's own menu, the Pocket starts the core running without ever answering it, and the core used to wait for that answer forever, so the ROM was never requested. The core now stops waiting once the Pocket has started it running (after about 0.1 s), and the ROM loads as usual. This applies to both bitstreams, so you can move between any of the games from the core menu.

## Building

The repository holds one folder per bitstream in `src/`: `src/cave/` (the CAVE games) and `src/beestorm/` (DoDonPachi II - Bee Storm), each with its own `src`, `vendor` and `sim`. `dist/` holds the shared Pocket files, and `tools/` the ROM builder and build scripts. The GitHub Actions workflow builds both bitstreams in parallel with Quartus Prime Lite 23.1std, checks timing at all four corners (trying further fitter seeds if needed, and remembering the last one that passed), and packs both into one zip; pushing a tag that matches `core.json`'s version (for example `v0.1.0`) makes the release.

## Credits

- **Martin Donlon** for the original [IGS PolyGame Master core for MiSTer FPGA](https://github.com/MiSTer-devel/Arcade-IGSPGM_MiSTer). Based on commit [6f757e42779a93e940134018c25f08aafaf95b93](https://github.com/MiSTer-devel/Arcade-IGSPGM_MiSTer/commit/6f757e42779a93e940134018c25f08aafaf95b93).
- **EmDav (with wolf)** for [porting the MiSTer core to the Analogue Pocket](https://github.com/emdavfpga-code/openFPGA-PolyGameMaster). This fork is based on that work.
- **MiSTer FPGA Project** for their [Low-Pass Filters](https://github.com/MiSTer-devel/Filters_MiSTer).
- **ikotsu** for the [DoDonPachi Dai-Ou-Jou Black Label](https://ikotsu.blogspot.com/2012/05/dodonpachi-doj-black-label-save-hack.html), [Ketsui](https://ikotsu.blogspot.com/2012/08/ketsui-save-hack.html) and [Espgaluda](https://ikotsu.blogspot.com/2015/01/espgaluda-save-hack.html) high-score save hacks.
- **retromeister** for [DoDonPachi Dai-Ou-Jou - Blue Label Arrange](https://retro-meister.github.io/ddpdoj-blue-label/).

## License

See `LICENSE`. Vendored sources keep the notices in their own headers, and the Analogue framework and generated Intel FPGA files retain their original notices.
