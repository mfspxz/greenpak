# MIA ZAHOLE: GREEN PAK EDUSHUN — RECONSTRUCTION BUILD

**This is a reconstruction, not the lost original project.** The
original Godot project files are DISPROVEN in every surviving source
(INV-2026-004, CLOSED — see
`~/workspace/rea-lab/results/INV-2026-004-GREENPAK.md`). This project
was rebuilt Dec 2026 from the recovered corpus: the data files, art,
and the RFC build specs (RFC-GAME-0044/0045/0046/0047/0048/0051/0091)
that survived in `C_PYPELINE` backups. Nothing here is an original
project file; the data and art are the operator's own recovered
material, copied verbatim.

## What runs

Boot → title → overworld (all 30 data maps load; the first-hour chain
is fully wired) → wild encounters → turn-based battles (FIGHT / CUP
catch / ITEM / FLEE, trainer gauntlets, party rotation on faint) →
battery pressure → interruption scene with custody fallback → dream
terminal → debug menu with all 15 recovered presets → the Bell Spec
Archive → Receipt Warden boss → Receipt Fang slice-complete state.

Verified by the RFC-GAME-0044 scene-flow acceptance harness:
**STEP-001…STEP-010 all PASS** (see `receipts/`).

## Run it

- A fresh clone does not include the gitignored engine. Download [official
  Godot 4.3.stable](https://github.com/godotengine/godot/releases/tag/4.3-stable)
  for your platform.
- Linux x86-64 release archive SHA-256:
  `7de56444b130b10af84d19c7e0cf63cf9e9937ee4ba94364c3b7dd114253ca21`.
- Run `godot --path game` (or use the downloaded executable's path), or
  open `game/project.godot` in a Godot 4.3 editor.

## Controls

- Arrows / WASD: move
- `Z` / Enter / Space: interact / confirm / advance dialogue
- `X` / Esc: cancel / back
- `C`: overworld pause menu (GOALS / ITEMS / PARTY / SAVE — a field
  save burns 2 battery)
- Title screen hooks: `P` hidden placeholder, `T` dream terminal,
  `D` debug menu
- Overworld: `F1` debug menu

## Verify

On Linux, with the official pinned Godot binary, Python 3 and GNU timeout:

```sh
sh verify.sh /path/to/Godot_v4.3-stable_linux.x86_64
```

The script runs a clean import, data and asset validators, and the real
scene-flow harness in an isolated copy. It rejects script errors and checks
a fresh receipt contains every one of STEP-001…STEP-010 with a passing
result, zero failures, and a completed slice. Your saved game and committed
receipts are not modified. GitHub Actions uses the same SHA-256-pinned engine.

The legacy standalone `tools/run_smoke_tests.gd` resource-loading check is
not a script compilation test: autoload names are unavailable in that mode.
Do not interpret its exit status as a clean game boot. The verification
above uses the actual project scene flow rather than this legacy proxy.
Known corpus findings are preserved; this is not a claim of error-free
shutdown or exhaustive gameplay testing.

Save data: `user://miazahole_green_pak_save.json`.

## Known corpus findings (not build bugs)

- `spillwalk_spur`'s encounter table references 5 icebox species that
  also sit in the main 169 roster — a contradiction inside the
  recovered data itself. The validator reports them as ICEBOX_REF
  findings; the data is shipped verbatim.
- The corpus file named `MIAZAHOLEchi.png` is the concept board
  (title/battle/cutscene mockups), not a chibi sprite. Kept as design
  reference under `assets/placeholders/mia/mia_chibi.png`.
- 66 audio cues are defined in data; none have audio files. The audio
  layer is placeholder-safe by design (RFC-GAME-0047): missing files
  warn, never crash.
- Canon drift, surfaced per the canon docs' own rule: the May 2026
  operator canon (adult spoof, Drippy stalker, Twasn't capture,
  ML-assisted battles) post-dates the RFC planning layer this build
  implements. This build is faithful to the RFC MVP spec; reconciling
  canon vs RFC is an operator decision, not something this build
  silently does.

— Muse (reconstruction build, Dec 2026)
