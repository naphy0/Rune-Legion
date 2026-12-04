# Phase 8.3B.5.2 tactical art

Runtime art comes from the owner-supplied `Rune_Legion_Phase_8.1_All_Recovered_Approved_Artwork.zip`, SHA-256 `235f7610e3be66e08bb84d14e3d301b59bc1b97bf931431d8ede815104cfea89`. The ZIP CRC check passed. The recovery manifest attributes the assets to the Phase 8.1 Approved Artwork Master, After Healing Circle ZIP, and Healing Magic Circle six-frame sheet. Runtime manifests retain source directories, frame order, authored timing, and crop geometry.

| Effect | Integration |
| --- | --- |
| Protective Shield Bubble V2 | Six frames at 150 ms. The bubble follows the displayed sprite bounds while a living ally has a positive active shield. Timed Chalice and Jester shields stop at their deadlines. The bubble replaces the sustained blue silhouette treatment. Tank still uses its native guard animation and timed guard art. |
| Healing Magic Circle V1 | Six frames at 110 ms. Positive healing recorded by existing Healer, tactical, or relic logic starts one feet-anchored circle per recipient. Repeated healing during the active clip shares that clip. |
| Hunter’s Mark V1 | Six frames at 150 ms. The renderer reads the enemy slot actually chosen by each eligible living ranged ally. Markers move with that enemy, disappear on death, and deduplicate when several allies choose the same enemy. |
| Phoenix Revival V1 | Six frames at 150 ms. A successful existing Phoenix Feather or Phoenix Egg revival supplies the revived ally’s timestamp and position. |
| Attack Buff Aura V1 | Approval pending. A soft color matte removes the pale background of the six original opaque frames. [Transparent preview](review/attack-buff-aura-cleaned.webp) and [actual battlefield composite](review/attack-buff-aura-battlefield.webp). |
| Shield Break candidate | Approval pending. [Original recovered GIF](review/shield-break-candidate.gif). The existing procedural break treatment still handles shield-depletion events. |

## Structures and icons

The five structures previously used shop or relic icons over procedural pedestal outlines. They now use the approved battlefield art. Wooden Watchtower loops at 150 ms per frame, Healing Fountain and Command Banner loop at 160 ms, and Decoy Dummy and Reinforced Barricade play their 140 ms frames after the actual damage impact. The two hit clips return to their static pose once complete. The renderer aligns each frame against the structure’s static footing. Lethal damage still removes the structure. The 26 animation frames and five static entries share 26 unique textures because all five static originals match their respective first frame.

The 30 native Imprint images and 12 Tactical Shop images have no exact decoded-pixel matches in the prior runtime inventory. They now use their existing game-data IDs in inspection, absorption, and the shop. Jester’s shared Echo Thread uses the approved Echo Thread icon. The supplied decorative icon backgrounds were preserved.

The existing F12 skill grant, roster, stage and Fight tools can equip Aegis Charm, Healing Fountain, Hunter’s Mark, Phoenix Egg and the approved structures for testing. The isolated Admin combat regression also exercises the same battle implementation with those presentation hooks available.

## Size and checks

| Runtime additions | Encoded bytes, including manifests | Decoded RGBA8 upper bound |
| --- | ---: | ---: |
| Tactical VFX | 1,413,894 | 18,957,336 |
| Structures | 1,616,780 | 21,889,744 |
| Native Imprint icons | 2,930,446 | 7,864,320 |
| Tactical Shop icons | 1,354,340 | 3,145,728 |
| Total | 7,315,460 | 51,857,128 |

The tracked runtime asset tree grew from 326,270,254 to 333,585,714 bytes. These are decoded texture estimates if all new frames and icons are resident. Godot reported 49,104,616 decoded bytes for the complete set, including RGB icons; graphics memory depends on import and backend. Animations use shared textures loaded on demand. The source archive, GIFs, sprite sheets and unconverted PNG frames are outside runtime assets. Only the requested review GIF and composited previews are included under the ignored documentation directory.

Godot 4.7.2 verification covered the actual combat triggers, alpha and timing, shield expiry and depletion, Hunter’s Mark reassignment, healing, successful revival, structure hits, and all new icons. The rendered Linux fixture exercised simultaneous effects. The tactical C/D, Jester, evolution and absorption, and Admin Combat regression suites passed. [Combat capture](tactical-combat.jpg) · [Healing and revival capture](tactical-heal-revival.jpg)
