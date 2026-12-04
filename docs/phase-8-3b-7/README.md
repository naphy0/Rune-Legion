# Phase 8.3B.7 verification

The comparison starts at `1faa7dd0be646d37f49d5607bb635017803b09cb`. Tests and captures used Godot 4.7.2 on cloud Linux. The rendered benchmark used OpenGL Compatibility, Mesa 25.0.7 llvmpipe, 1600 × 900, three virtual AMD EPYC 9V74 cores, and the Godot Dummy audio driver. These are software-rendering measurements. Windows GPU performance, Android GPU performance, touch hardware and physical audio drivers require device testing.

| Metric | Baseline | Updated |
| --- | ---: | ---: |
| Fresh process to main menu | 11,479 ms | 11,595 ms |
| Main menu to first drawn frame after opening | 572.3 ms | 643.0 ms |
| Research to first drawn frame | 195.8 ms | 201.0 ms |
| Campaign to first drawn frame | 460.4 ms | 475.6 ms |
| Shop and first animated frames | 117.7 ms | 86.8 ms |
| Two heroes, mean simulation step | 0.223 ms | 0.212 ms |
| Two heroes, mean render wait | 44.63 ms | 42.20 ms |
| Eight heroes, mean simulation step | 0.537 ms | 0.493 ms |
| Eight heroes, mean render wait | 55.86 ms | 51.08 ms |
| Eight heroes, peak effect events / mean draw calls | 10 / 278.54 | 10 / 278.54 |
| Godot texture memory monitor at end | 114,402,976 B | 114,490,356 B |
| Peak sampled process RSS | 441,872 KiB | 450,080 KiB |
| Tracked source runtime assets | 341,164,308 B | 340,303,292 B |
| Estimated imported runtime asset payload | 405,976,712 B | 405,098,856 B |

Use the same [benchmark script](../../tests/phase_8_3b_7_benchmark.gd) against both revisions with warmed Godot imports, a fresh OS process and fresh XDG directories on a Linux display. Run `godot --path <checkout> --rendering-method gl_compatibility --audio-driver Dummy --script <absolute-script-path>`. Run one case at a time. Sample the engine process's `/proc/<pid>/status` VmRSS every 40 ms. The OS disk cache was not flushed. The eight-hero case uses Wave 9 with tactical structures and effects. Each combat timing averages 80 steps after 30 warm-up steps at a fixed 1/60 s simulation delta. Render wait includes software drawing and presentation. Shop timing includes first rendered animation frames and UI assembly. Imported payload uses existing import remaps and file sizes before pack compression.

Before the seeded repeat, a large-army render sample went from 52.78 to 71.99 ms. The seeded repeat gave identical effect and draw counts in both runs and showed faster combat, with higher memory and slower startup and menu draws. Treat those changes as measurements from paired runs. There is no claim of a consistent whole-game frame-rate improvement. Combat simulation was a small fraction of elapsed time here. There is no standalone per-subsystem timing for targeting, projectile movement, damage or status effects. Health-bar placement now reuses each candidate rectangle. A separate 200-mask workload took 292.06 ms before and 95.26 ms after, with identical output hash. Rendered scenes reuse the existing lazy animation and outline caches.

## Asset and script inventory

- Two lossless Barricade hit frame files, `barricade_hit_00.webp` and `barricade_hit_03.webp`, duplicated `barricade_idle.webp` byte for byte. The frame manifest now uses the shared image with the same alignment and timing. Git and the supplied archive retain the originals.
- The existing dynamic `sungraphica` assets, referenced legacy fallback atlases, evolution sheets, icon manifests, and audio cue catalog are retained. The 45 textures with a dimension over 1,900 px include approved character animation atlases and UI art. The largest inspected active atlas was approximately 4.5 MB on disk. Resize decisions need pose and alpha comparison at actual display scale. Potentially obsolete preview and reference formats stay outside the export filters. No additional runtime artwork was identified with sufficient certainty to remove.
- The old Phase 7.1A playtest now declares the missing `unit_point`. The script load scan reported no remaining compilation errors. Audio players now release stream references on shutdown and when previews or fades finish. Earlier exit diagnostics named Ogg playback and packet-sequence resources. Incidental engine exit and unsupported V-Sync warnings can still occur depending on test and backend. No warnings are suppressed.
- Export presets exclude docs, tests, archives and development/reference artwork. Access to F12 requires a debug build and either the editor or the developer feature flag. There were no platform exports in this phase.

## Artwork integration standard

- Measure the largest projected pose or icon at the reference 1920 × 1080 layout before choosing a runtime resolution. Battlefield frames commonly render around 100–160 px tall. Small selection icons are roughly 72 px, equipped icons about 76 px, and shop icons about 104 px. Use those as starting points and verify enlarged poses, mounting, and zoom against the real screen.
- Use lossless WebP with straight alpha and Godot lossless import. Use linear filtering for these painted assets. Check semi-transparent edges on light and dark terrain for matte halos. Use trimmed frames or atlases with transparent gutters and manifest offsets. Keep feet or the structure foundation fixed against a shared anchor.
- Use stable lowercase identifiers matched to actual game data, explicit ordered frame paths and authored durations in milliseconds. Preserve frame order, contact points, and one-shot or looping behavior from the source. Dedupe only frame data that is genuinely identical.
- Reuse cached textures. Decode only clips needed for the current scene and discard detached or inactive UI animations. Use the existing 48-clip and 32 MiB decoded-sheet cache budgets as the starting limits. Check cache churn during a mixed army and track process and texture memory separately.
- Keep approved originals and reference previews in source storage outside export. Retain the asset provenance, canvas and anchor metadata. Inspect representative frames and complete playback on desktop and touch layouts before signoff. Verify projected silhouette, transparency, alignment, playback timing and consistency with approved artwork.

## Monetization handoff

Retail starts with the ad and billing adapters disconnected. For Android, connect the approved rewarded-ad SDK and billing implementation, configure the permanent product in the selected store, and verify reward completions and purchase tokens before granting entitlement. For Windows, choose a supported storefront and approved ad solution, then implement equivalent validated callbacks and restore. Supply the actual localized store price at runtime. USD 9.99 is the target price. The default reward lasts through the current campaign and can be configured with a positive duration. Test consent, interruption, offline restores, expiry and rejection with provider sandbox accounts before enabling either path.

## Focused Godot checks

| Suite | Result |
| --- | --- |
| Phase 8.3B.7 speed and shop | Zero failures at 1920 × 1080. Actual Fight through Stage 5 settlement, defeat, migration, persistence, tutorial, three offers plus recycling and reroll, and F12 test controls. |
| Phase 7.7.1 rendered absorption | Passed. Compact mode, expanded replacement choices with wrapped research details, genuine overflow fallback, conversion/cancel and mouse/touch input paths. |
| Phase 8.3B.6.1 interfaces and 8.3B.6.2 shop tutorial | Zero failures. |
| Phase 8.3B.6 icon coverage | Zero failures across all 235 assignments. |
| Phase 7.10 animation | 194 frames, pixel-identical sampled outlines and decoded-sheet eviction passed. |
| Phase 7.12 audio, Phase 8.2B tactical shop, Phase 8.3B.4 Jester, Phase 8.3B.4.2 Admin combat and Watchtower tutorial | Zero failures. |
| Full script load scan | No script compilation errors. Phase 7.1A included. |

The rendered absorption fixture still reported eight ObjectDB instances and four resources at exit. The Admin combat rerun had no such diagnostics. Baseline verbose diagnostics identified Ogg playback objects and retained stream resources, so this phase does not establish that audio shutdown is clean on every backend. Historical failures in the older Phase 8.3B.4A.4 suite were outside this batch.

## Rendered interfaces

- [Tactical Shop description and bottom control row](shop-dice.jpg)
- [Bottom controls at 1920 × 1080, cropped](bottom-controls.png)
- [Speed lesson](speed-tutorial.jpg)
- [Locked ×3 popup](speed-unlock.jpg)
- [Expanded absorption preview](absorption-replacements.jpg)
