# Phase 8.3B.7.2 campaign balance candidate

Three of five unseeded Abyssal Nightmare candidate runs cleared Wave 50, including a complete rendered run. The two remaining armies died at Waves 44 and 47. The original two balanced runs ended at Waves 5 and 10, and an original concentrated-growth run ended at Wave 5. No tested Nightmare army reached Absorb LV 250. This establishes a legitimate route to a clear with the tested policy. Five runs do not establish a population completion rate.

## How the campaigns were played

The [Godot 4.7.2 player harness](../../tests/phase_8_3b_7_2_campaign.gd) starts each run at Wave 1 through the campaign entry point. It pre-unlocks access and, except for the fresh Easy case, supplies the 124-node research profile before starting. After that, it calls the normal actions for paid spins, visible-board Nudges, confirmed absorption, selecting an available evolution, choosing offered Rune Cores, purchasing offered Skills, deploying heroes, optionally mounting an Archer, and starting and settling each battle. It advances the actual battle at 60 fixed ticks/sec and uses the ordinary retry and termination rules. The rendered runs use the campaign field and real battle data with accelerated painting between groups of ticks. Captures show the observer view, where the boss card can still display the opening HP snapshot.

The balanced policy preserves distinct classes, gives extra priority to a Tank and Healer, and distributes absorption toward viable lower-level recruits. The focus policy concentrates growth on the highest-level recipient. It spends available paid spins and accepts inexpensive useful offers. It does not search unobserved future random outcomes or use Admin, free resources, equipped-item edits, forced rosters or skipped defeats. The engine generated independent run IDs, shop rolls, and battle seeds. The starting RNG state and run ID are recorded for diagnosis. These are observed runs, not seed-paired reruns. Exact deterministic replay would require a testable initialization seed for the campaign IDs, battle seeds and campaign RNG together.

[Run summary](campaign-summary.csv) · [Per-attempt ledgers, equipped items and roster](campaign-waves.csv) · [Original Wave 5 capture](baseline-wave-05.jpg) · [Candidate Wave 20](candidate-wave-20.jpg) · [Candidate Wave 50](candidate-wave-50.jpg)

## Progression observed

| Version | Strategy | Completed | Where losses ended | Highest individual LV |
| --- | --- | ---: | --- | ---: |
| Original | Balanced | 0/2 | 5, 10 | 43 |
| Original | Focused | 0/1 | 5 | 99 |
| First candidate | Balanced | 0/3 | 10, 20, 10 | 54 |
| Second candidate | Balanced | 0/3 | 8, 10, 15 | 43 |
| Third candidate | Balanced | 0/4 | 39, 20, 30, 24 | 134 |
| Final headless candidate | Balanced | 2/4 | 44, 47 | 187 |
| Final rendered candidate | Balanced | 1/1 | — | 115 |

One original focused hero reached LV 99 at Wave 5 while the army averaged LV 13.25 and failed Judgment. The highest original balanced army reached LV 43 and averaged 32.38 at Wave 10. The two headless wins finished with peak levels of 158 and 152, with army means of 143.88 and 144.50. Those clears ended with two and four lives. Neither saw a jackpot or a UR recruit. The rendered winner finished with every life, a peak of LV 115 and an army mean of LV 104.75. It saw two UR recruits and no jackpot. The higher peak of 187 in a failed run came with more retries, so high individual level alone still did not guarantee a clear.

In the following representative candidate clear, the gold, spin, Nudge, recruit and absorption totals are cumulative. The CSV includes every attempt, including repeat losses, rarity counts, the evolution choices reflected in the roster, number of selections made, items, cores, remaining lives, enemy HP, damage, recorded healing and shield changes. Gold received includes settlement adjustments, floors, refunds and spin rewards together. Shield change measures visible shield pools consumed or cleared during damage processing. It is not total protection supplied. Healing does not include revival HP.

| Wave | Max / mean LV | Lives | Paid spins | Nudges | Summons | Absorptions | Gold received / spent |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | 1 / 1.0 | 5 | 4 | 1 | 2 | 0 | 770 / 630 |
| 5 | 17 / 7.38 | 5 | 23 | 5 | 21 | 13 | 4043 / 3713 |
| 10 | 40 / 22.63 | 5 | 48 | 15 | 48 | 40 | 7893 / 7900 |
| 15 | 56 / 38.75 | 5 | 74 | 26 | 73 | 65 | 11936 / 12267 |
| 20 | 67 / 54.38 | 5 | 98 | 36 | 102 | 94 | 15979 / 16139 |
| 25 | 84 / 67.63 | 5 | 125 | 43 | 123 | 115 | 20022 / 20753 |
| 30 | 95 / 78.63 | 5 | 151 | 49 | 141 | 133 | 24065 / 25119 |
| 35 | 105 / 90.63 | 5 | 176 | 54 | 161 | 153 | 28108 / 29305 |
| 40 | 120 / 106.13 | 5 | 202 | 65 | 191 | 183 | 32344 / 33717 |
| 45 | 140 / 127.75 | 3 | 236 | 76 | 226 | 218 | 37687 / 39366 |
| 50 | 158 / 143.88 | 2 | 265 | 82 | 250 | 242 | 42187 / 44228 |

## Changes and original formulas

Let `e = min(LV−1, 29)`, `l = max(LV−30, 0)`, and `f = min(LV−1, 59)` for legal levels. The candidate preserves Absorb LV gains, slot requirements, confirmation, imprints and evolution thresholds.

| Stat | Original | Candidate | Why |
| --- | --- | --- | --- |
| HP multiplier | `1 + 0.015e + 0.0075l` | Original + `0.006f` | Early survivors stay active longer, and HP-based shields and healing gain value |
| Attack multiplier | `1 + 0.010e + 0.005l` | Original + `0.005f` | Reliable early damage and Healer throughput |
| Defense multiplier | `1.0` | `1 + 0.004f` | Up to 23.6% more armor, on the existing diminishing mitigation curve |
| Intrinsic haste | `1 + 0.005e + 0.0025min(l,170) + 0.0005max(l−170,0)` | Same | Avoid extreme cadence or visually rushed attack loops |

The extra growth stops accruing at LV 60. LV 1 stats are identical. At LV 30, original to candidate multipliers are HP 1.435 → 1.609, Attack 1.290 → 1.435 and Defense 1.000 → 1.116. At LV 60 those are 1.660 → 2.014, 1.440 → 1.735 and 1.000 → 1.236. A tank gets more absolute armor from its higher base and applicable evolution factors. Healers keep their authored heal coefficient and gain healing through the revised Attack multiplier. Beyond LV 60, HP and Attack use their original increments, including in Endless.

Only Abyssal Realm Nightmare has changed enemy configuration. The difficulty multipliers stay HP ×2.50 and Attack ×2.40 and the chapter multiplier stays 1.75. The following growth terms are additive inside the chapter multiplier.

| Abyssal Nightmare term | Original | Candidate |
| --- | ---: | ---: |
| HP and armor growth per wave after Wave 1 | 0.092 | 0.065 |
| Attack growth per wave after Wave 1 | 0.112 | 0.036 |
| Early HP and armor pressure per step, capped at Wave 9 | 0.120 | 0.055 |
| Early Attack pressure per step, capped at Wave 9 | 0.160 | 0.035 |
| Escort HP growth per wave after 15 | 0.018 | 0.012 |
| Escort Attack growth per wave after 15 | 0.012 | 0.006 |
| Judgment leader HP / Attack | 2.55 / 1.63 | 2.35 / 1.50 |
| Boss leader HP / Attack | 3.35 / 1.62 | 2.85 / 1.45 |
| Escort count on leader waves | authored count | authored count minus 2 |
| Arcane Storm magic damage | +30% | +15% |

The first pass softened wave growth alone. Two runs still ended at Wave 10 with three lives, because Judgment and Boss defeats terminate authored campaigns even if other lives remain. The next pass softened leader ranks and removed one escort, and remained inconsistent at Waves 8–15. A third pass widened the space between late ordinary attacks and available sustain, and removed a second escort. Its three headless losses all occurred under Arcane Storm, where Mage hits and direct area packets benefit from the modifier. The final candidate reduces the modifier locally and reports the actual percentage in the UI. The independent rolls and limited sample cannot isolate this last change's effect from roster and shop variance. No global fixed-percentage cut, economy grant or change to lives was applied. [Full encounter configuration](encounter-config.json)

## Combat formula audit

- **Stats and roles.** The engine stores one Attack, one Defense, HP, cadence and movement. Catalog rarity is a separate base row, not a uniform multiplier. Hero stats round after each authored stage of calculation. Original-class evolution branches multiply their listed stat, and their passive effects accumulate by effect key. Research applies the frozen army and promoted factors. Jester evolves its timed card behavior and keeps two army slots. Placement, melee movement, target re-evaluation and collision avoidance all affect observed DPS.
- **Basic hit.** The engine starts with Attack and a 1.50 crit multiplier on a successful percentage roll. Opening, strike, tactical and conditional bonuses apply along their attack paths. Effective defense uses full armor against ordinary attacks and 45% armor against Mage and Jester basics, then multiplies by `1 − pierce`, with pierce clamped from 0 to 1. The basic damage factor is `100 / (100 + effective armor)`, with a minimum of 1 before later modifiers. There is no separate Magic Attack, Magic Defense, accuracy or evasion stat. The rule already differentiates magical basics. Another attack/defense pair would require a larger redesign without demonstrated benefit here.
- **Cadence and movement.** Base period is the role's period × 100 divided by `max(55, hero Speed) × Absorb haste × (1 + innate haste)`. Combat spends cooldown using army/relic speed plus temporary tactical or status multipliers. Movement uses the role value plus motion effects, then movement-only bonuses/slows and separation. Base periods span Assassin 0.56 s to Mage and Jester 1.26 s. The character card includes permanent cadence and does not try to display temporary or formation-dependent DPS. Structure/item effects such as Knight Manual, Tank Manual and Burning Heart change actual starting HP after the card calculation.
- **Mitigation and shielding.** Guard and Iron Skin are capped at 95% each at their individual application point. Tactical damage reducers, class armor items, shields and research guard have separate stages, and Shield Wall and Vanguard Armor multiply for Knight/Tank. Imprint, legacy relic, tactical and Jester shields consume their own pools. Aegis starts at 8%, 12% or 16% of current max HP. Tank's visual guard is feedback, while its actual reduction comes from configured modifiers. Enemy barriers have a 3 s duration and 16% max HP. Shieldbreaker increases depletion, and does not grant blanket armor bypass.
- **Healing, damage over time and revival.** Healer casts start at 70% of Attack, multiplied by the authored healing effects, relevant research, Tactical Skills and current campaign modifier. Effective healing is capped at missing HP and only living injured targets qualify for a normal heal. Healing Fountain gives 2% max HP every 3 s in its radius. First Aid is limited to once per hero per fight. Tactical poison and burn are separate rates based on Attack and duration, and same-status primary hits refresh their own timer rather than stack independent copies. The tactical variants tick damage directly. Phoenix Egg revives once at 30% HP. Enemy Necromancers can restore an eligible fallen unit, and the Emperor adds attacks and reinforcements as the phase changes.
- **Control and specials.** Freeze prevents action during its timer, while chill and designated slows change cadence or motion. Tactical slow immunity windows limit refresh; Jester weakness and slow are halved on bosses. Knockback, follow-ups, poison ticks, Meteor and some direct boss area packets call the damage pipeline without the basic-hit armor formula. They can still encounter relevant tactical mitigation or shields. Specials are authored per passive, item or ability, with triggers such as hit count, cooldown, proximity, health threshold or death. They do not all share a universal special-attack period. Arena timeout remains 75 simulated seconds.

### Classes, rarity and evolutions

| Class | Combat role and trade-off |
| --- | --- |
| Knight | Durable melee with faster basic cadence than Tank. Choose damage or defense according to the two authored stages. |
| Archer | Longest ordinary damage range, with low Common armor and high positioning sensitivity. Watchtower adds range and late target priority. |
| Mage | Uses partial armor, with fewer but harder hits than Assassin. Evolution choice affects damage and passive coverage. |
| Assassin | High cadence and movement, low durability, and needs a clear approach to hit consistently. |
| Healer | Trades basic damage for sustain. Healing depends on Attack, targeting radius and effective missing HP. |
| Tank | Highest Common HP and Defense, a target preference on normal targeting and useful defense branches. Direct AoE and vulnerable-target enemies can still bypass the intended tanking pattern. |
| Jester | Ranged partial-armor basic, periodic weakness and branching card utility. Both clears were possible without it, which demonstrates it is optional in those runs. |

The [43 base rows and their rarity milestones](roster.csv) and [all 28 branch entries](evolutions.csv) are indexed separately. Higher rarity brought stronger base rows and more imprint slots, but the clears included many leveled Common units. The harness did not perform controlled win-rate ranking for every class, rarity and path. In particular, relative Jester slot efficiency and opposite-branch matchup balance still need direct gameplay tests.

### Tactical Shop, Rune Cores and Research

- [All 63 Tactical Skills](tactical-skills.csv) list costs, rarity, per-rank values, structure HP and effect descriptions, with source references for investigation. Frontline tools compete for the same slots and Essence as damage tools. Aegis scales with max HP; its rank-one shield can still disappear to a single late packet. Decoy and Barricade have fixed HP and buy fewer hits as enemy damage rises. Watchtower depends on placement and an eligible Archer, Fountain on staying within its radius, and Banner on its aura and periodic orders. Healing throughput depended heavily on positioning and incoming damage. The candidate changes the scaling around these effects without altering item values, costs, structure positions or timing.
- [All 48 Rune Cores](rune-cores.csv) include trigger, limits, prerequisites and authored parameters. Event dispatch orders effects by priority, checks limits and required cores, and composes resource grants, guarantees, rerolls and cascades. The most consequential benefits in this policy were extra economic opportunities and recruit consistency. For example, Blood primes a line after absorption and Trickster's Note guarantees an eligible Joker on its paid-spin cadence. These benefits grow rosters through actual settlement, without adding a universal direct combat multiplier.
- [All 124 Research nodes](research.csv) include their contribution, branch and source references. The smoke test exercises each node's individual contribution to the snapshot. Consumers apply numeric bonuses, ordered unlocks and eligibility rules in the campaign, shop, cores or battle. That test verifies aggregation for all nodes. It does not independently measure gameplay impact or purchase value for all 124. Early capacity and absorption nodes improve recruiting throughput, while later army bonuses compound with real roster investment. Army stats, essence and Tactical Shop access do not all advance on the same thresholds.
- Cost, condition and source inventories are static audit aids. They do not imply that every possible purchase, stacking interaction or event was observed in the campaign sample. Items and equipment retain their authored values, so second-order balance should be tested on more actual player portfolios.

## Economy and other modes

Existing campaign gold starts at 700 before research and rises to 875 in the max-research fixture. Ordinary settlement uses base 600 battle gold and 100 extra on victory before applicable bonuses, with funded-spin floors. Paid spin price rises within a wave, and paid spin and Nudge budgets are limited by the existing policy and equipped cores. Slots and conversion incentives make retaining a full roster and allocating donors an explicit trade-off. Essences come from line and battle settlements, and shop rarity/refresh rules determine what can actually be bought. Rune Cores come from paid-spin milestones. Crystal rewards follow the existing permanent settlement rules. Failed ordinary fights can fund retry preparations; a Judgment or Boss loss can terminate the run even with gold and lives available. No change to gold, Essence, Crystal rewards, odds, item availability, core cadence, level gains or recruit capacity was made.

The same player harness cleared Whispering Forest Easy with no permanent research (Wave 10, three lives), Fallen Kingdom Normal (Wave 20, five lives), and Crimson Desert Normal (Wave 20, five lives). Frozen Citadel Hard ended at Wave 15 with three lives, so that wall remains unresolved in this sample. Endless cleared 20 waves with five lives and was stopped at the observation limit. A focused formula smoke instantiated final encounters for all five chapters at all four campaign difficulties, verified the locally scoped modifier, and verified each research node's contribution. These observations are single runs outside Nightmare. Native Windows/Android testing, exact fixed-seed replay, additional Hard runs and independent effectiveness validation for each tactical/core/research combination remain open. Some Godot fixtures reported resource diagnostics on shutdown.

Focused tests passed for the balance formulas, absorption, Jester, 235 icon assignments, speed/shop, research and Rune Core expansion. No platform export was produced.
