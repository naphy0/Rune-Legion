# Phase 8.5E visual verification

Captured in Godot 4.7.2 using the GL Compatibility renderer. The left side shows the Phase 8.5D build. The right side shows the same fixture with Assignment 4B. The menu clip shows one full six-second loop. The combat clip steps through the actual warning, release, and impact paths. Both sides use the same selected camera positions and battlefield backdrop. The playable projectile and chain are shown at review speed.

- [Menu comparison](menu-comparison.mp4)
- [Combat comparison](combat-comparison.mp4)

## Replacement inventory

| Display name | Manifest ID |
| --- | --- |
| Frost Dragon Freeze | `frost_dragon_freeze_impact` |
| Pharaoh Sandstorm | `pharaoh_sandstorm_impact` |
| Abyssal Emperor Fury | `emperor_fury_impact` |
| Cursed King Curse | `cursed_king_curse_impact` |
| Archer Keen Volley | `archer_opening_nature` |
| Mage Echo Thread | `mage_echo_sigil` |

The five menu replacements are `runic_orb_glow`, `staff_filigree_glow`, `blade_edge_glow`, `high_sky_motes`, and `low_ember_motes`. The replacement dagger patch starts at source pixel `[1470, 598]`. The five tracks use their authored placement and motion with a light shader lift. The citadel, hair, and pauldron tracks retain their Phase 8.5D treatment.

## DOT facing follow-up

Judgment Sentinel retains its Phase 8.5D source-left orientation. The following authored poses can still read against the intended aim. File names use the zero-based source frame numbers.

| Actor | Clip | Frames | What to review |
| --- | --- | --- | --- |
| Judgment Sentinel (`judgment`) | `normal_attack` | `04.webp`, `05.webp` | After the leftward extension, the sword crosses to source-right. Clarify the recovery silhouette if the entire swing should read toward the target. |
| Eternal Pharaoh (`eternal_pharaoh`) | `normal_attack` | `03.webp`–`05.webp` | The left-side hand cue can suggest a source-left release even when the target and projectile are source-right. |
| Sorcerer (`sorcerer`) | `normal_attack` | `03.webp`–`05.webp` | The brightest cast cue sits on source-left while the existing projectile tracks its target. |

All enemy character frames and facing metadata are byte-identical to Phase 8.5D. See the [previous full sprite audit](../phase-8-5d/README.md).
