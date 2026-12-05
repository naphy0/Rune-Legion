# Phase 8.6C · Endless progression

Base revision **fece9716c6969b5b08b834a6cf4b0b85019ac8ee**. Engine **Godot 4.7.2**. All high-wave tests and screenshots in this directory use labeled deterministic fixtures.

## Research

Endless is open on a fresh account. Campaign map and difficulty gates are unchanged. Permanent Upgrades has separate Normal and Endless views sharing Rune Crystals. Both apply to new runs in both modes and to deliberate Endless milestone restorations. A normal autosave continues the active run with its locked research snapshot.

- [64-node catalog](endless-nodes.csv) gives IDs, tiers, prices, gates, dependencies, and effects. Stable IDs start with **endless_**. Tiers I–VII have **9 / 10 / 9 / 8 / 9 / 8 / 11** nodes. Full cost is **2,755 Rune Crystals**. Each upgrade line has its own prerequisite chain. Early HP, Attack and Defense are available without an Endless clear.
- [Normal redistribution](normal-redistribution.csv) gives old and new values. All 124 IDs, prices, prerequisites, and normal content unlocks are preserved. Existing purchases use the new values on the next eligible run, at no additional charge. Normal sources for capacity, lives, paid spins, nudges, and Absorb LV already met their approved caps. Battle Rhythm adds the movement effect while keeping attack-speed progression on the same node.
- Both trees use one account ledger with distinct IDs and the previous profile schema version. A Wave 5 defeat is not a clear. Legacy Endless records only stored greatest wave reached, so they conservatively count through the preceding wave until a confirmed clear is saved. Already-settled matching runs keep their receipts.

| Attribute | Base | Normal maximum | Endless addition | Combined |
| --- | ---: | ---: | ---: | ---: |
| HP / Attack / Defense | 100% | 150% | +50 points each | 200% each |
| Attack speed | 100% | 120% | +20 points | 140% |
| Movement speed | 100% | 110% | +10 points | 120% |
| Healing / Boss damage | 100% | 125% | +25 points each | 150% each |
| Capacity | 5 | 8 | +3 | 11 |
| Starting lives | 3 | 5 | +2 | 7 |
| Campaign starting Gold | 700 | 1,050 | +350 | 1,400 |
| Campaign paid spins | 6 | 8 | +2 | 10 |
| Free nudges | 1 | 3 | +2 | 5 |
| Spin discount | 0% | 15% | +15 points | 30% |
| Additional Absorb LV | 0 | +3 | +3 | +6 |

Permanent stat bonuses sum first. Existing conditional formation, promotion and item effects still apply through their established rules. Endless retains its 450 Gold and five-spin baseline, giving 1,150 Gold and nine paid spins at full research.

## Rewards and checkpoints

Wave 5 through 50 rewards are **5, 10, 5, 15, 10, 20, 10, 25, 10, 30** at intervals of five waves. That gives **100 by Wave 40** and **140 by Wave 50**. After Wave 50, non-tenth multiples of five award 10 and multiples of ten award 30. Existing settlement commits Crystals with the run/wave receipt. Restarting a new run or deliberately restoring a milestone permits new rewards after replayed wins. Reloading an active run or resubmitting the same settlement keeps the same receipt.

The active checkpoint remains independent of the single manually saved Endless milestone. At Waves 51, 101, 151 and each following multiple-of-50 boundary, preparation waits for Save or Continue Without Saving. Starting over, skipping, or losing preserves the saved milestone. Replacing it with a lower wave requires separate confirmation. The milestone file uses the checkpoint store's atomic primary, recovery and backup copies.

Restore loads the saved run, preserves army identity, deploy positions, gear, counters, RNG, Gold and Essence, and starts a fresh settlement lineage. The current account replaces the old research snapshot, applies current capacity and adds only the positive difference between the current and saved starting-life caps. Repeat restoration recomputes from the saved snapshot. Equipped shop ranks retain their historical paid investment when research prices change. New acquisitions follow the current research. No permanent account state or Premium entitlement is restored from a milestone.

## Presentation and verification

The Judgment Sentinel's production walk and hit clips have different facing metadata, even though their inspected frames show the sword on the same side. Switching to hit also switched from the walk or action direction to the generic direction. The Sentinel now omits the hit pose, keeping its current walk, normal attack, special attack or idle pose. Damage, health updates, abilities and other actors' hit reactions are unchanged.

Focused headless and desktop-rendered fixtures cover fresh entry, blocked Campaign maps, research counts and totals, both modes' starting values, combat stats, repeat rewards, defeat retention, duplicate receipts, checkpoint overwrite and recovery, immutable restore, and the defeat screen. The existing Admin Panel, Stage 5 speed/shop, and Assignment 4 asset binding and cache regressions also ran. Godot emitted shutdown resource diagnostics in some runs after the assertions completed. Native Windows and Android devices were not tested. These fixtures do not establish a legitimate Wave 40/50 progression rate. That test remains reserved for Phase 8.6D.

Production textures and animation assets added or changed **0 bytes**. The new catalog is 27,637 bytes of JSON. Saved milestones retain one logical snapshot plus atomic recovery copies and are loaded on demand. No new image cache was introduced. The desktop Assignment 4 smoke reported an existing **8.00 MiB** frame-cache peak estimate. Rendered PNG evidence is documentation only and excluded from normal exports.

### Rendered fixture screenshots

- [Normal Research](evidence/normal-research.png)
- [Endless Research](evidence/endless-research.png)
- [Endless entry and saved checkpoint summary](evidence/endless-entry.png)
- [Milestone checkpoint prompt](evidence/milestone-reached.png)
- [Campaign defeat options](evidence/campaign-defeat.png)

### Changed areas

Campaign availability and settlement, account validation and research, the new Endless catalog, milestone snapshots, shop investment compatibility, current-research application in combat, the existing constellation map and panel, campaign routing and dialogs, the Sentinel pose selector, and focused fixtures. No other gameplay systems were added.
