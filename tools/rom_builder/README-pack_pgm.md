# pack_pgm.py — cross-platform PGM ROM builder

`pack_pgm.py` (version 3.1.0) builds Analogue Pocket games for the PGMCave core (`Ongo.PGMCave`), the PGM core (`Ongo.PGM`) and EmDav's IGS PolyGame Master cores from your MAME ZIPs. It uses only the Python standard library (3.8 or newer), so it runs on Windows, macOS and Linux with nothing else to install. Choose what to build with `-c` (PGMCave), `-p` (the PGM core) or `-e` (EmDav's cores), or any mix of them. The same script is in both cores' repos.

## Usage

Give the folder that holds your PGM ZIPs (games, parents and `pgm.zip`):

```
python3 tools/rom_builder/pack_pgm.py ~/MAME/roms -c
python3 tools/rom_builder/pack_pgm.py ~/MAME/roms -p
```

On Windows, type `py` instead of `python3`. If you leave out the ROM folder, the script asks for it, and you can drag the folder into the terminal window. Sub-folders are searched too, and chips are matched by CRC32, so merged, split and non-merged sets all work.

The output goes to a `PGM Pocket Output` folder next to the script, laid out like the SD card: copy what's inside it to the root of your card. Running it again adds to the same folder.

| Option | What it does |
|---|---|
| `-c`, `--cave` | The games for PGMCave (the CAVE games and DoDonPachi II - Bee Storm), as `.rom` files only. Their menu entries and saves come with the core's release. |
| `-p`, `--pgm` | The games for the PGM core (`Ongo.PGM`), as `.rom` files only. Their menu entries and saves come with the core's release. |
| `-e`, `--emdav` | The games for EmDav's PGM cores, as `.rom` files with a menu entry for each. |
| `-o`, `--output <folder>` | Write to another folder instead, for example straight to your SD card (`-o /Volumes/POCKET`, or `-o E:\` on Windows). The folder must already exist. |
| `-s`, `--only ddp3 ket` | Build only these sets. |
| `-f`, `--force` | Replace `.rom` files and menu entries that already exist. |
| `-j`, `--json-only` | Write the menu entries only, for the cores chosen, without needing any ROMs. |
| `-l`, `--include-oversize` | Also build sets that are too large for their profile. These won't load on the Pocket. |
| `-n`, `--include-not-working` | Also build the games in `manifests/not_working`. |
| `-v`, `--version` | Show the builder's version. |

## What it writes

PGMCave has its own platform, `igspgmcave`, the PGM core has `pgm`, and EmDav's cores use `igspgm`. The Pocket looks for a core's ROMs, menu entries and saves under its own platform, so each mode writes to its own folders.

- **With `-c` (PGMCave):** the `.rom` files for PGMCave's games in `Assets/igspgmcave/common`, and nothing else. Its menu entries and saves come with the core's release.
- **With `-p` (the PGM core):** the `.rom` files for the PGM core's games in `Assets/pgm/common`, and nothing else. Its menu entries and saves come with the core's release.
- **With `-e` (EmDav's cores):** every PGM game it has ROMs for, except the ones in `manifests/not_working`, as `.rom` files in `Assets/igspgm/common`, with a menu entry (instance JSON) for each game in `Assets/igspgm/<core>/`. Nothing is written for PGMCave or the PGM core. This includes EmDav's stock Cave core (`EmDav.PGMCave`), which gets plain entries for the CAVE games (no save slot, bitstream choice or DIPs 5–8), even for versions it may not run, like Black Label; and DoDonPachi II - Bee Storm in EmDav's Bee Storm core. Existing entries in EmDav's stock Cave folder that came from an earlier version of PGMCave (installed as `EmDav.PGMCave`) are made plain again, and its Bee Storm entries there are removed.

`pack-results.json` in the output folder lists each game as built, missing (with the chips it needs), failed or not supported.

## NVRAM saves (PGMCave and the PGM core)

Each core's release ships every game's first save (PGMCave's in `Saves/igspgmcave/common/`, the PGM core's in `Saves/pgm/common/`). PGMCave's are MAME's default NVRAM for every game whose MRA includes one (all DoDonPachi DOJ and Ketsui versions, including Black Label and Blue Label Arrange), and a blank (all-zero) save for games without one, like Espgaluda and Bee Storm, because the Pocket only writes a save back to a file that already exists. The PGM core's are all blank, since none of its games' MRAs has default NVRAM. The builder doesn't write saves. EmDav's cores have no save slot.

To regenerate a core's menu entries (as in its repo's `dist` folder), run `--json-only -c` for PGMCave or `--json-only -p` for the PGM core; each entry names its save file, `<set>.sav`. Each entry also gets its game's MRA next to it, with the same name (`<title>.mra` beside `<title>.json`; moved or renamed along with the entry, and removed with it), so updaters can build the `.rom` with an MRA tool. The workflow checks that `dist` matches this output.

## Menu entry names

Each menu entry is named after its MRA file, for example `DoDonPachi III (World, 2002.05.15 Master Ver).json`. Entries from a release or from earlier runs that load the same `.rom` file are renamed and keep their contents, so no game shows up twice. Parent sets (the MRAs at the top of `manifests/`) go straight in the core's folder and every other version in its `_alternatives` subfolder, as on MiSTer; a few popular versions stay in the main folder too (DoDonPachi Dai-Ou-Jou V101, Blue Label Arrange and Black Label newer, and Ketsui IKD 2007 Special; `MAIN_FOLDER_SETS` in the script). Entries already in the output folder are moved into or out of `_alternatives` to match.

Each game's profile is chosen from its board ID, the first byte of the MRA (`SET_PROFILE` overrides it for the DoDonPachi Dai-Ou-Jou location test, a plain PGM board that goes in PGMCave and EmDav's Cave core). The instance JSON gets the packed size at `0xF0000020`, and on Cave and Type 1 the region byte at `0xF0000024`. PGMCave's CAVE entries also get PGM DIPs 5–8 at `0xF0000028` (bits 7–4, 1 = On), taken from the MRA's default switches.

## Checks

- Each game's `.rom` is checked against the `md5` on its MRA's `<rom index="0">` and shows as `verified`; every MRA has one. A mismatch is reported and the file is not written. After changing an MRA, rebuild that game with `--write-md5` (a developer option, not in `--help`): it records the new `md5` of the `.rom` (and of the default NVRAM, `<rom index="8">`) in `manifests/`. Then run `--json-only` to update `dist`.
- ZIPs are read with Python's `zipfile`, so ZIP64, bzip2 and LZMA archives work too.

## Manifests

- `manifests/` holds the upstream MiSTer core's MRAs, with all 83 alternatives in `_alternatives/`, plus **DoDonPachi Dai-Ou-Jou - Blue Label Arrange** (`ddpdojblue`), the **Ketsui Deathtiny** (PS4) sets, the **DoDonPachi Dai-Ou-Jou location test** (`ddpdojp`) and three high-score save hacks (`keths`, `espgalhs`, `ddpdojblkp`) for PGMCave.
- MRA `<patch offset="…">` elements are applied the way MiSTer applies them: the hex bytes are written over the assembled ROM at that offset, after all the parts (`operation="xor"` XORs them in). The high-score hacks, Blue Label Arrange and the Ketsui Deathtiny sets use this, so they build from the standard MAME `ket`, `espgal` and `ddp3` sets: the high-score hacks patch their parent's program ROM (`ketsui_v100.u38`, `espgaluda_v100.u38`, and Black Label's `ddb10.u45` for `ddpdojblkp`), Blue Label Arrange patches Black Label's `ddb10_10_8_434f.u45` and two standard sprite ROMs, and the Deathtiny sets patch `ketsui_v100_alt_fill.u38` (`ket1`).
- **Xiyou Shi E Zhuan Super** (`olds103t`, Classic profile) is in the main folder.

## Untested on hardware

- EmDav has not tested any of the alternative versions for his cores. Versions that keep their parent's board ID and layout (DDP2 regions, KOV2/KOVSH/Gladiator/Demon Front revisions, Ketsui arranges, DOJ/Black Label) are the most likely to work.
- Bootlegs and conversions run on a different profile from their parent: Xiyou Shi E Zhuan Super runs on Classic. With `-e -n`, the three CAVE bootlegs in `manifests/not_working/` go to EmDav's cores: the Espgaluda and Ketsui bootleg carts to Classic, and DOJ Black Label on KOVSH hardware to Type 1.
- `manifests/not_working/` is for games known not to work on the Pocket; they are skipped (no `.rom` file or menu entry) unless you add `--include-not-working`, which works with each of `-c`, `-p` and `-e`. It holds 14 sets. 11 are sets MiSTer also marks as not working, which the PGM core can load but which haven't been checked properly, so they get no menu entry, save or README listing: Knights of Valour 2 Plus - Nine Dragons ver. M200XX–M204XX (`kov2p200`, `kov2p202`, `kov2p203`, `kov2p204`) and Chuugokuryuu Pretty Chance V101 (`dwpc101j`) on Type 2; Happy 6-in-1 V100CN, V100HK and V101CN (`happy6100cn`, `happy6100hk`, `happy6101`) and S.V.G. ver. 101TW (`svgtw`, with the same execute-only area fix as 101HK) on Type 3; and the Knights of Valour and Knights of Valour Plus bootlegs (`kovbl`, `kovplusbl`, which also need MAME's `kov.zip` and `kovplus.zip`) on Classic. Some run, others have issues. To try them, build their `.rom` files with `-p -n` and their menu entries with `--json-only -p -n` (the menu entries for the PGM core's other games come out the same as the release's). They have no save, so their settings and high scores aren't kept. The other three are the CAVE bootleg conversions, DoDonPachi Dai-Ou-Jou Black Label (`ddpdojblkbl`, on a Knights of Valour Super Heroes board) and the Ketsui and Espgaluda bootleg carts (`ketbl`, `espgalbl`, on a plain PGM board). MiSTer runs them, but neither PGMCave nor the PGM core does: the two carts fail on a plain board (Espgaluda hangs at the end of loading, Ketsui shows a glitched screen), and PGMCave's CAVE bitstream doesn't accept the Knights of Valour Super Heroes board that Black Label needs. EmDav's cores never shipped them either. MiSTer marks Dragon World Pretty Chance (`dwpc`), Knights of Valour 2 Plus - Nine Dragons ver. 205 (`kov2p`), Martial Masters ver. 102 (`martmast102c`) and Happy 6-in-1 (`happy6`) as not working, but all four run in the PGM core (tested on the Pocket), so they are with the other games: `dwpc`, `kov2p` and `happy6` in the main folder (they are parent sets in MAME) and `martmast102c` in `_alternatives`.
- **Martial Masters (ver. 102, 101, 101CN)** (`martmast102c`). Its 4 MB external ARM ROM (`mm_v101_u10.u10`, real data in both halves) puts it at 0x0542405C bytes, over EmDav's Type 2 core's 0x05224100 limit; the PGM core's limit is 0x05424100, so it fits there. Any set too large for its profile is skipped and listed as `unsupported` in pack-results.json; `--include-oversize` builds it anyway.
