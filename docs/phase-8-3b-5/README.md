# Phase 8.3B.5 verification

## Asset inventory

| Tracked files | Before | After |
| --- | ---: | ---: |
| Repository tree | 588.8 MB | 329.4 MB |
| Documentation | 198.2 MB | 1.9 MB |
| Animations and effects | 291.1 MB | 236.8 MB |
| Jester animations | 88.0 MB | 72.1 MB |
| Archer evolution sheets | 67.8 MB | 55.2 MB |
| Knight evolution sheets | 52.3 MB | 41.8 MB |
| Six ordinary original animation sets | 57.8 MB | 42.4 MB |
| Static evolution portraits | 25.3 MB | 19.5 MB |
| Premium boss portraits | 15.9 MB | 12.8 MB |

Removed 121 development screenshots and recordings from the active tree. The [prior commit](https://github.com/naphy0/Rune-Legion/tree/da14fd7520971b3ead1a5169d81ec149f82c8f26) retains them and the original artwork. Essential Markdown, manifests, metrics, and licenses remain. Existing history was preserved. An SHA-256 scan found no byte-identical duplicate asset files in the optimized tree. Assets with uncertain usage, including legacy artwork and scene resources, remain available.

Converted 458 PNGs to exact lossless WebP. Original per-frame transparent margins were cropped and the removed corner offsets were recorded in each affected clip manifest. Existing evolution atlases already use trimmed rectangles and spacing around frames. Their sheet dimensions, rectangles and frames remain pixel-identical. Static portraits retain their original dimensions.

## Visual and runtime comparison

The representative base Jester frame was 418 KB as authored, 417 KB as optimized PNG, 332 KB as exact WebP, and 122 KB as quality-95 WebP with full-quality alpha. The [gameplay-scale comparison](quality-comparison.png) includes 256, 384, 512, and 640 px resolution candidates and quality-95 WebP. The resolution candidates and lossy sample are review material. Their source versions were excluded from game assets and exports.

A Godot 4.7.2 Linux headless sample compared 104 Jester, Phantom Maestro, Wind Ranger, and Sword Emperor frames. All rendered pixel hashes and display bounds matched. The largest sampled display rectangle was about 148 × 143 px at 1920 × 1080. Across 58 distinct sources, estimated RGBA8 decoded bytes decreased from 147.8 MB to 118.1 MB. This is the sum across sources, not peak resident memory. The largest sampled sheet remained 14.7 MB decoded. One run measured 1.60 s cold and 0.21 ms warm before, and 1.45 s cold and 0.20 ms warm after. These timings include sample extraction and verification and are not a gameplay FPS benchmark.

Godot continues to use lossless texture imports and the existing 32 MiB decoded-sheet cache. ETC2 RGBA8 is an Android-compatible VRAM compression candidate with an approximate 4:1 storage ratio against RGBA8. Changing import modes needs device and alpha-edge verification because the animation loader also reads CPU image data. Existing audio is already Ogg Vorbis. The sampled Whispering Forest track is 44.1 kHz stereo at approximately 102 kb/s. Windows and Android export presets already exclude documentation and tests. Developer-mode feature restrictions are unchanged.

## Absorption and warning checks

In Admin Mode, character creation can leave a high-level character awaiting evolution even though the sandbox skips the automatic promotion queue. Absorption correctly rejected that state, but the drag discarded rejected drops before the screen could explain them. Selecting the promotion-ready character also switched off manually enabled absorption mode. Rejected drops now explain the locked donor or pending evolution. Manual mode survives the selection and evolution, and the recipient sprite is a valid drop target as well as its ground anchor. Preview and commit continue using the existing level and Imprint calculations.

The Final Boss Wave 10 fixture shows 6 occupied slots out of 5 and the persistent warning centered relative to the full viewport. The test checked its bounds at 1920 × 1080, 1600 × 900, 1366 × 768, and 1280 × 720. The warning leaves Fight and drag input available, and clears on resolving overflow. Captures are available at [1920 × 1080](overflow-1920x1080.jpg) and [1280 × 720](overflow-1280x720.jpg).
