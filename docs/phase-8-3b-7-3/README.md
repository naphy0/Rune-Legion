# Phase 8.3B.7.3 Awakening and balance candidate

## Awakening and formation

Ascendant Mastery unlocks post-evolution Awakening. It retains its 150 Crystal cost, Abyssal Hard clear prerequisite and +5% promoted HP and Attack. The separate research node named Awakening retains its absorption effect. An active checkpoint keeps its frozen research. Start a new run with the purchased node to use the new unlock.

After final evolution, choices become available at LV 30, 50 and 80. Final evolution occurs at LV 12, 14, 18, 20, 28 and 28 for N through UR and Special. The queue resolves evolution first, then all earned Awakening tiers in order. Each tier presents three abilities unique to the class. One can specialize by choosing the same ability at multiple tiers. Selected effects accumulate without using imprint slots. Character details list selected effects and the next requirement. Preparation pauses for the choices, and the model rejects Fight while a choice is pending. Final appearance and animations stay the same.

| Class | Ability | I / II / III | Effect |
| --- | --- | --- | --- |
| Knight | Breach | 8 / 10 / 12% | Additional armor penetration |
| Knight | Finishing Blow | 8 / 10 / 12% | Additional hit damage below 25% target HP |
| Knight | Vanguard | 3.5 / 4.5 / 5.5% | Additional direct-hit guard |
| Archer | Quick Draw | 4 / 5 / 6% | Innate attack haste |
| Archer | Siege Shot | 8 / 10 / 12% | Additional boss damage |
| Archer | Long Sight | 14 / 18 / 22 | Ranged attack distance |
| Mage | Arc Echo | 7.5 / 9 / 10.5% | Echo hit to one eligible nearby enemy |
| Mage | Spell Pierce | 8 / 10 / 12% | Pierce after the Mage armor coefficient |
| Mage | Runic Focus | 4.5 / 5.5 / 6.5% | Additional hit damage |
| Assassin | Siphon | 4.5 / 5.5 / 6.5% | Heal from actual damage, capped at missing HP |
| Assassin | Cull | 8 / 10 / 12% | Additional hit damage below 25% target HP |
| Assassin | Ambush | 8 / 10 / 12% | Additional hit damage above 75% target HP |
| Healer | Greater Mending | 8 / 10 / 12% | Outgoing healing |
| Healer | Ward | 8 / 10 / 12% | Starting shield based on the Healer's max HP |
| Healer | Far Reach | 20 / 25 / 30 | Healing range |
| Tank | Bulwark | 3.5 / 4.5 / 5.5% | Additional Iron Skin mitigation |
| Tank | Fortify | 7 / 9 / 11% | Additional max HP |
| Tank | Aegis | 10 / 12 / 14% | Starting shield based on max HP |
| Jester | Encore | 4.5 / 5.5 / 6.5% | Divide card cooldown by 1 plus selected total |
| Jester | High Roller | 6 / 8 / 10% | Multiply card damage, haste, shields, weakness and slow by 1 plus selected total |
| Jester | Wide Stage | 12 / 16 / 20 | Additional card radius |

Effects add to their existing combat effect keys. Pierce remains capped at 100%, with guard and Iron Skin individually capped at 95%. Low-health effects amplify individual hits and use the same trigger against bosses. Echo damage does not retrigger itself. Ward and Aegis create starting pools. Jester keeps card durations, boss control resistance, reserve rules and two-slot occupancy. [Complete data catalog](../../game/data/awakening.json)

Legion Mastery retains +5% boss damage and unlocks faction formation. Two distinct deployed classes in the same existing faction grant +5% HP and Attack to that faction's deployed members. Duplicate classes and reserve Jesters do not qualify. An individual hero receives at most one formation bonus. Legacy campaigns keep their legacy faction multiplier. Current campaigns use the redesigned research snapshot and its formation rule.

## Permanent power and tuning

The tree keeps its 124 IDs, connections, 5,794 Crystal total and purchased levels. Army HP, Attack and Defense Tier II nodes increase from +4% to +7% apiece. The two-node total per stat at maximum research changes from +7% to +10%. Formation adds a multiplicative 5% to HP and Attack for qualifying members. Promoted heroes retain their existing research factors. The other research bonuses, slot caps and economy remain authored. The test profiles buy nodes through the normal purchase logic at five Crystal budgets, with prerequisites and campaign access established before play.

Phase 8.3B.7.2 Absorb growth, rarity, evolution, shared Attack and Defense and magic's armor coefficient remain in effect. The preceding phase documents unchanged combat and economy paths in detail. [Combat audit](../phase-8-3b-7-2/README.md) The selected Awakening abilities reuse the combat calculations above. No additional enemy max-HP hit or instant execution was added.

| Quantity | Hard before → candidate | Non-Abyssal Nightmare before → candidate |
| --- | --- | --- |
| Wave HP and armor growth | .092 → .067 | .092 → .067 |
| Wave Attack growth | .112 → .042 | .112 → .044 |
| Early HP and armor pressure | .120 → .055 | .120 → .058 |
| Early Attack pressure | .160 → .045 | .160 → .045 |
| Late escort HP growth | .026 → .012 | .018 → .013 |
| Late escort Attack growth | .017 → .007 | .012 → .007 |
| Judgment HP / Attack ranks | 2.35/1.55 → 2.20/1.40 | 2.55/1.63 → 2.40/1.55 |
| Boss HP / Attack ranks | 2.95/1.54 → 2.60/1.40 | 3.35/1.62 → 2.90/1.49 |
| Escorts removed on leader waves | 1 → 2 | 0 → 1 |

Hard and non-Abyssal Nightmare keep their difficulty and chapter multipliers. Hard late growth begins after Wave 12 and Nightmare after Wave 15. Baseline Hard losses clustered at Judgment and Boss waves, which end the run even with lives remaining. The candidate reduces concurrent pressure and the rate of escalation. Abyssal Nightmare keeps its existing local curve. Easy and Normal keep their enemy data. All retain campaign lengths and retry rules.

Endless keeps HP and armor growth at 1 + 0.075 × (wave − 1). Attack now uses 1 + 0.045 × (wave − 1), with the existing chapter baseline, count, Elite and Judgment cadence, and 75-second limit. Decoy Dummy and Reinforced Barricade add 22% of average deployed pre-item max HP above 900 to their old fixed HP. Structure placement and interception are unchanged. Aegis Charm and the Healing Fountain already scale with max HP. Flat attacks and damage-over-time effects retain their current behavior. All other Tactical Skills and Rune Cores retain their authored values. The prior [63 skill](../phase-8-3b-7-2/tactical-skills.csv) and [48 core](../phase-8-3b-7-2/rune-cores.csv) inventories remain useful for coverage. This pass followed the actual stock, triggers and battles. An isolated effectiveness comparison for every rank and combination remains open.

## Reference review

The community documentation describes retaining level and imprints across promotions, separate final-form ability choices, permanent upgrades that unlock systems, and slower enemy Attack than HP growth in its Endless mode. Rune Legion uses its own thresholds and linear curves with its existing combat effects and factions. [Absorb](https://slotbound.net/absorb) · [Awakening](https://slotbound.net/awakening) · [Promotions](https://slotbound.net/promotions) · [Upgrades](https://slotbound.net/upgrades) · [Endless](https://slotbound.net/endless)

## Reproducible playthroughs

Run Godot 4.7.2 with the [player harness](../../tests/phase_8_3b_7_2_campaign.gd). An example command follows.

    godot --headless --path . --script tests/phase_8_3b_7_2_campaign.gd -- frozen_citadel Hard 731 100

Arguments are chapter, difficulty, seed and research-budget percent. Test-only overrides seed campaign entropy and generate stable campaign and attempt IDs. The campaign ID determines shop stock and wave modifiers. Combat seeds derive from the attempt ID. Retries use the remaining lives to distinguish attempts. Fresh Easy seed 731 and candidate Endless seed 733 reproduced identical start, battle and result records on rerun. Production uses engine randomness. The harness uses the actual gameplay actions after campaign initialization, chooses offered growth options, and values faction partners when deciding which units to absorb. The baseline at 77d12a66 uses the same harness and three entropy hooks, with its original gameplay values.

| Campaign / research budget | Paired baseline | Candidate |
| --- | ---: | ---: |
| Whispering Forest Easy / 0% | 3/3 | 3/3 |
| Whispering Forest Easy / 100% | — | 3/3 |
| Crimson Desert Normal / 25% | — | 3/3 |
| Fallen Kingdom Normal / 100% | 3/3 | 3/3 |
| Frozen Citadel Hard / 50% | — | 2/3 |
| Frozen Citadel Hard / 75% | — | 3/3 |
| Frozen Citadel Hard / 100% | 0/6 | 6/6 |
| Abyssal Realm Hard / 100% | 0/6 | 6/6 |
| Crimson Desert Nightmare / 100% | — | 3/3 |
| Abyssal Realm Nightmare / 100% | 3/6 | 5/6 |

The 25% profile spent 1,446 Crystals across 39 nodes; 50% spent 2,896 across 80; 75% spent 4,344 across 106; and 100% spent 5,794 across 124. The 75% fixture did not buy Ascendant Mastery under the tier-ordered purchase policy. [Before-and-after research snapshots](research-comparison.csv) include combat bonuses, maximum slots, starting resources and Awakening access. Fully researched Normal runs earned their first choice on Waves 8, 14 and 9, with peak hero levels of 61, 43 and 53. The winning Abyssal Nightmare armies peaked at LV 107–175. The remaining loss was a Wave 42 wipe with 3,507 enemy HP left. On the same three Easy seeds, all max-research clears finished with five lives, compared with three for all fresh clears. The completion samples are smaller than 20 per scenario and do not establish the requested population targets.

### Endless observation

| Seed | Baseline end | Candidate end | Candidate peak hero LV |
| ---: | --- | --- | ---: |
| 731 | Wave 120 defeat | Wave 230 defeat | 228 |
| 732 | Wave 180 defeat | Cleared Wave 510, 5 lives at the observation cap | 970 |
| 733 | Wave 198 defeat | Cleared Wave 510, 5 lives at the observation cap | 621 |

The Wave 230 defeat was an army wipe with 4,039 enemy HP remaining. The longer runs use recruits and levels earned from the live economy. No high-level army fixture contributes to these rows. Results at an observation or execution cap are censored, with no loss inferred. Seeds 732 and 733 cleared all requested checkpoints through Wave 500. For seed 733, the battle took 21.88 simulated seconds at Wave 500 and 50.95 at the Wave 510 Judgment encounter, below the 75-second limit. These are simulated durations. The runs do not establish renderer performance or typical survival beyond Wave 510.


[Campaign summary with seeds, levels and failure reasons](campaign-summary.csv) · [Milestone and final-wave snapshots](wave-checkpoints.csv) · [Full compressed campaign ledger](campaign-ledger.jsonl.gz)

For a short owner smoke test, grant research in the isolated F12 sandbox, start a new sandbox campaign and summon a final-form LV 80 hero. Confirm all three choices in order and check their effects in character details before pressing Fight. A normal campaign requires the existing Ascendant Mastery purchase.

The [rendered Awakening check](awakening.jpg) covers sequential choices by mouse and emulated touch, an old checkpoint without Awakening fields, save reload, retained imprints and appearance, combat application, formation qualification and isolated Admin. Focused checks also passed for 119 absorption assertions, rendered absorption and overflow, Admin combat, Jester, tactical shop, speed and shop, all 235 icon assignments, research, Rune Core expansion, Watchtower tutorial and final encounter construction. Some fixtures still emit Godot cleanup diagnostics.
