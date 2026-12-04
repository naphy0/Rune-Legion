# Phase 8.3B.6 icon coverage

All runtime textures come from `Rune_Legion_Consolidated_Icon_Package.zip`. The individual IDs and display names were compared with the current Tactical Shop, Permanent Research and Rune Core data. The runtime manifest is `game/data/approved_icons.json`. It preserves the supplied assignments and uses a separate asset directory so legacy Relic filenames such as Meteor Stone retain their original meaning.

| Area | Verified assignments | Unique textures |
| --- | ---: | ---: |
| Tactical Shop | 63/63 | 63 |
| Permanent Research | 124/124 | 90 |
| Rune Cores | 48/48 | 48 |
| Total | 235/235 | 201 |

Missing mappings and invalid paths totaled zero. Godot loaded all 201 textures and repeated lookups returned the same cached resources. The 34 shared assignments are all in the supplied research mapping. Two reuse groups cross branches. Chaotic Engineering shares Shop Reroll Mastery's icon, and Recovery Engineering shares Recycling Mastery I and II's icon. These two assignments were retained as supplied for owner review. No other distinct files had identical decoded pixels.

The 201 approved WebPs total 3,940,722 bytes (3.76 MiB). Replacing 42 superseded textures removed 1,529,722 bytes, for a net runtime texture increase of 2,411,000 bytes (2.30 MiB). The loaded assets total 9,543,936 bytes (9.10 MiB) of decoded pixel data with every icon resident. This is a pixel payload measurement and excludes driver and engine overhead. The UI loads the textures as needed and uses the existing path-based cache. Pan and zoom draws reuse those textures. The original artwork files were copied byte for byte.

## Rendered review

- [Tactical Skill Shop](shop.webp)
- [Permanent Research constellation](research.webp)
- [Rune Core selection](cores.webp)
- [Equipped Tactical Skills and Rune Cores](equipped.webp)
