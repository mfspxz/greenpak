# Title / placeholder asset manifest (RFC-GAME-0047 ART-047-002)

Every placeholder file in this build, with source status. "recovered"
= operator's own art from the INV-2026-004 corpus. "generated" =
procedural solid-color placeholder made for this reconstruction
(stdlib PNG writer, Dec 2026) — replace freely, no provenance value.

| File | Status | Notes |
| --- | --- | --- |
| assets/placeholders/mia/mia_title.png | recovered | Corpus root MIAZAHOLE.png |
| assets/placeholders/mia/mia_chibi.png | recovered | Corpus root MIAZAHOLEchi.png. CORRECTION (Dec 5, verified by viewing): despite the name, this file is the full concept board — title / battle / cutscene mockups — not a chibi sprite. Kept as design reference; NOT used as a sprite anywhere. |
| assets/placeholders/mia/mia_silhouette.png | generated | labeled silhouette slot |
| assets/placeholders/ui/overworld_menu_reference.png | recovered | Corpus OVERWORLDMENUUIUX.png (reference only) |
| assets/placeholders/ui/screen_class_reference_board__title__ph.png | recovered | Art batch 0070-0090 placeholder board |
| assets/placeholders/ui/screen_class_reference_board__battle__ph.png | recovered | Art batch placeholder board |
| assets/placeholders/ui/screen_class_reference_board__overworld__ph.png | recovered | Art batch placeholder board |
| assets/placeholders/ui/screen_class_reference_board__interruption__ph.png | recovered | Art batch placeholder board |
| assets/placeholders/ui/screen_class_reference_board__terminal__ph.png | recovered | Art batch placeholder board |
| assets/placeholders/ui/title_shell.png | generated | handheld shell frame slot |
| assets/placeholders/ui/logo_slot.png | generated | logo slot |
| assets/placeholders/mumons/mumon_rough_1.png | generated | rough Mumon slot |
| assets/placeholders/mumons/mumon_rough_2.png | generated | rough Mumon slot |
| assets/placeholders/mumons/mumon_rough_3.png | generated | rough Mumon slot |
| assets/placeholders/tiles/tile_floor.png | generated | 16px floor tile |
| assets/placeholders/tiles/tile_wall.png | generated | 16px wall tile |
| assets/placeholders/tiles/tile_grime.png | generated | 16px grime tile |
| assets/placeholders/fx/slime_splat.png | generated | slime FX slot |

Runtime Mumon/enemy rendering uses each species' own recovered
`visual_color` + `visual_token` from data/species/mvp_species.json —
data-driven placeholders, no per-species files needed.
