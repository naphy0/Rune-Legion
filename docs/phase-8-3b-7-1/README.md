# Phase 8.3B.7.1 UI hotfix and progression investigation

The overflow badge now reports the excess below Army Slots, hides during both hover and confirmation previews, restores on cancellation if still needed, and clears when capacity is restored. The vortex uses the upper-right field corner. Summon notices use a separate column below it, with a scrollable list for larger batches. Character details stay clear of the boss card even during a Final Boss preparation screen.

[Combat preparation with character details and overflow](details-and-absorption.jpg) · [Absorption confirmation with summon results](overflow-preview.jpg)

## Absorb LV and combat stats

The owner's Common Iron Fortress at LV 461 is reproducible with all 124 research nodes granted before starting the campaign. It has 3,199 HP, 185 Attack and 134 Defense. The panel previously reported 0.88 attacks/s because it used the hero's period before the flat army speed bonus. The battle already applies the +4% research modifier. The panel now reports 0.91 attacks/s for this case. Item and position effects, slows and casting animations can still change the realized combat cadence.

The campaign model and battle initialization agree on HP, Attack, Defense and base period across the [292 measured character rows](character-progression.csv). The Admin check used the isolated sandbox to grant research and edit the actual roster. The running campaign retains its frozen research. A new campaign picked up the grant as designed. The LV edit recomputed HP, Attack and timing on the next read and battle construction. Defense did not grow with the level edit because there is no level term in the authored formula.

### Catalog base stats

The six original rows use their Common recruit. Jester uses Special. Higher rarities have separate authored catalog entries, so there is no universal rarity multiplier. For example, Common Tank starts at 610 HP, 48 Attack and 80 Defense, while the UR Tank has different catalog stats and a different innate imprint.

| Class | Catalog HP | Catalog Attack | Catalog Defense | Catalog Speed |
| --- | ---: | ---: | ---: | ---: |
| Knight | 480 | 75 | 56 | 82 |
| Archer | 330 | 85 | 33 | 104 |
| Mage | 295 | 102 | 27 | 86 |
| Assassin | 315 | 94 | 30 | 115 |
| Healer | 390 | 52 | 40 | 89 |
| Tank | 610 | 48 | 80 | 62 |
| Jester | 295 | 102 | 27 | 86 |

### Formulas

Let `e = clamp(LV − 1, 0, 29)`, `l = max(LV − 30, 0)`, and `m = min(l, 170)`.

| Stat | Absorb LV multiplier |
| --- | --- |
| HP | `1 + 0.015e + 0.0075l` |
| Attack | `1 + 0.01e + 0.005l` |
| Defense | `1` |
| Haste | `1 + 0.005e + 0.0025m + 0.0005(l − m)` |

Each increment adds a fraction of the **catalog base** before evolution and applicable research, with rounding in the hero model. Per level, Common Tank adds 9.15 base HP and 0.48 base Attack through LV 30, then 4.575 base HP and 0.24 base Attack. There is no hard plateau in HP or Attack. Their incremental gain halves after LV 30 and each fixed increment represents a smaller share of the current total. Haste has breakpoints at LV 30 and LV 200. Defense grows through stats and effects other than Absorb LV.

- Original-class evolution stat multipliers multiply together using each selected branch's authored stat and bonus. Any corresponding combat effects are applied separately. Iron Fortress's two defense choices multiply armor by `1.25 × 1.25` and add two 15% guard effects before research amplifies imprint effects where applicable. Jester evolutions use their authored special mechanics instead of these passive stat multipliers. Rarity also determines evolution milestones and inherited-slot capacity. CSV rows omit evolved forms below their legal milestones.
- Campaign research grants +7% each to army HP, Attack and Defense, +4% army cadence, +5% each to healing, boss damage and imprint power, and +5% HP and Attack for promoted units at maximum. HP also includes applicable fortitude from innate or inherited skills. HP and Attack for a qualifying promoted hero multiply by both relevant army and promoted factors. Legacy HP, Attack, Defense, Speed and conditional faction multipliers exist in the inherited roster code. A newly started authored campaign uses the redesigned research snapshot and leaves those legacy levels empty.
- Base attack period is `class_period × 100 / (max(hero_speed, 55) × absorb_haste × (1 + haste_effect))`. The combat cooldown then ticks at the army/relic cadence, multiplied by tactical, slow and other temporary factors. For example, an Archer Manual raises Archer cadence, while Longbow String raises applicable ranged damage with a cadence penalty. A mounted Archer gains range and late targeting priority. Iron Gauntlet adds attack during combat rather than changing the character card. Aegis Charm provides starting shield, the fountain heals eligible allies in its radius, and Phoenix Egg restores a fallen ally according to its charges.
- A basic hit uses `max(1, attack × 100 / (100 + effective_defense))` before other modifiers. Mage and Jester basic attacks use 45% of target defense before pierce. Armor penetration scales that effective armor down further. Guard, Iron Skin, army guard, tactical reductions and barriers apply in their combat paths; some direct ability packets bypass the basic-attack armor calculation. For example, the Emperor's shockwave is a direct area packet. Armor-only physical effective HP in the CSV is `HP × (1 + defense / 100)`. Raw basic DPS is Attack × baseline attacks/s, with the combat 0.58 multiplier for Healer basic attacks. These columns omit situational buffs, crits, target armor, shielding, area effects, healing and skill uptime.

Representative Common Iron Fortress rows with maximum research follow. Its evolved form is unavailable at the lower sampled levels, which remain in the CSV as unevolved Tank where applicable.

| Absorb LV | HP | Attack | Defense | Attacks/s | Raw DPS | Physical EHP |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 25 | 933 | 67 | 134 | 0.602 | 40.3 | 2183.2 |
| 50 | 1086 | 75 | 134 | 0.642 | 48.2 | 2541.2 |
| 100 | 1344 | 89 | 134 | 0.709 | 63.1 | 3145.0 |
| 250 | 2114 | 129 | 134 | 0.857 | 110.6 | 4946.8 |
| 461 | 3199 | 185 | 134 | 0.914 | 169.0 | 7485.7 |
| 500 | 3400 | 197 | 134 | 0.924 | 182.1 | 7956.0 |

## Abyssal Realm Nightmare

The shipped `game/data/campaign.json` is the configuration reference. Nightmare uses HP ×2.50 and Attack ×2.40 once. The chapter factor 1.75 and wave terms are separate. Normal uses 1.50/1.43 and Hard uses 2.05/1.98, with their own authored late-wave and leader adjustments. Easy uses 1/1 with specific opening/final tuning where configured. Endless uses the final chapter baseline, its own 0.075 wave growth for HP and Attack, Easy base mode, no campaign pressure term and its own cadence of elite and Judgment waves.

- Let `w` be the wave and `p = min(w, 9) − 1`. Base Abyssal HP and armor scale by `1.75 × (1 + 0.092(w−1) + 0.12p)`. Attack uses `1.75 × (1 + 0.112(w−1) + 0.16p)`. Base HP is 188, Attack 31 and Defense 17. The per-archetype HP and armor multipliers apply afterward. At the sampled late waves, six escorts spawn. Nightmare escort HP and Attack get additional multipliers of `1 + 0.018(w−15)` and `1 + 0.012(w−15)`. The Judgment leader instead uses rank multipliers 2.55/1.63 and the Boss or Final Boss uses 3.35/1.62. Nightmare has zero escort reduction.
- Wave 34 without a modifier starts with 4,412–5,515 HP per enemy, about 955 Attack and 149 Defense, with about 0.82 attacks/s for default enemies and 1.10 for Assassins. The Wave 50 Emperor starts at 17,822 HP, 1,638 Attack and 192 Defense. Its 70% and 35% phases introduce area pressure, faster cadence and reinforcements. Authored modifiers can alter defense, enemy cadence, magic damage or friendly healing. [Measured initial encounter stats](encounters.json)
- No duplicate Nightmare multiplier or missing friendly research bonus was found. The high-level Common tank gains meaningful HP and damage, but its armor stays fixed with level and its Attack is low relative to late Nightmare armor. Prolonged exposure to several attackers and armor-bypassing area damage can kill even a developed frontline. Composition, placement, rarity, tactical equipment and modifiers materially affect the outcome. These tests cannot reconstruct the owner's exact party or save from screenshots.

### Controlled results

The baseline matrix uses Godot 4.7.2, the production battle model with measurement overrides, 60 fixed updates/sec and seeds 34107, 34109 and 34123. Modifier state is neutralized for the main comparison. The ordinary scenario is a documented six-slot Common progression proxy at individual LV 41–72 with no research and four rank-one items. It is a fixture, since no owner save was supplied. The balanced scenario has six UR roles and a Special Jester, which occupies two slots, all research, legal evolutions and eight equipped Tactical Skills. Archer mounting is tested through the campaign action. Golden Chalice, Blood and Trickster's Note are equipped as progression tools. They affect systems such as economy, absorption and summoning, respectively, and do not directly multiply combat stats in these prebuilt armies. No random extra imprints or God Mode were used.

| Army | LV | Wave 34 | Wave 35 Judgment | Wave 49 | Wave 50 final |
| --- | ---: | --- | --- | --- | --- |
| Ordinary proxy | 41–72 | Loss · 4.93 s · 31,262 foe HP | Loss · 5.20 s · 42,707 foe HP | Loss · 4.57 s · 48,251 foe HP | Loss · 4.73 s · 67,341 foe HP |
| Max research, balanced | 55 | Loss · 11.37 s · 20,131 foe HP | Loss · 10.67 s · 34,714 foe HP | Loss · 8.08 s · 43,884 foe HP | Loss · 9.02 s · 61,876 foe HP |
| Max research, balanced | 100 | Loss · 13.07 s · 14,166 foe HP | Loss · 12.60 s · 29,085 foe HP | Loss · 8.87 s · 41,122 foe HP | Loss · 10.03 s · 58,458 foe HP |
| Max research, balanced | 250 | Win · 11.62 s · 5 survive | Win · 15.65 s · 3 survive | Loss · 13.15 s · 21,978 foe HP | Loss · 12.65 s · 47,365 foe HP |
| Max research, balanced | 500 | Win · 6.18 s · 7 survive | Win · 6.85 s · 7 survive | Win · 11.58 s · 5 survive | Loss · 20.57 s · 820 foe HP |

Results repeated across the three selected seeds for this matrix. The CSV also provides outgoing and incoming post-mitigation HP damage, separate structure damage, recorded friendly healing, survivors, remaining HP and termination reason. Healing covers calls reported through the combat healing recorder. Revival HP is separate. Values are cumulative and include damage to reinforcements and healed or revived enemies. Damage is classified by the recipient's allegiance. The 75-second time limit was not the cause of the baseline defeats. [All 67 runs](nightmare-simulations.csv) · [Reproducible Godot fixture](../../tests/phase_8_3b_7_1_progression.gd)

### Balance proposal for owner approval

Start with a late Abyssal Nightmare attack adjustment, because growth produced clears through Wave 49 while the last encounter eliminated the LV 500 formation. For that chapter and difficulty only, apply `current_attack × (1 − 0.12 × clamp((wave − 35) / 15.0, 0, 1))` to initial enemies. Their children inherit a fraction of that Attack through the existing summoning logic. Keep HP, armor, rank counts and unit growth as authored while evaluating this isolated change.

| Wave | Projected attack change | Example |
| --- | ---: | --- |
| 34–35 | 0% | Existing Wave 34 pressure retained |
| 40 | −4.0% | Late ramp begins gradually |
| 49 | −11.2% | Escort Attack 1,404 → 1,246 before modifiers |
| 50 | −12.0% | Emperor Attack 1,638 → 1,442 before modifiers |

The Wave 50 prototype in the test fixture only changed initial enemy Attack. Across the same three neutral seeds, it changed LV 500 from a 20.57 s wipe with 820 enemy HP left to a 16.58 s victory with four survivors. Modifier sensitivity at current balance still ranges from 592 enemy HP left under Iron Legion to 17,622 under Arcane Storm. Test those modifier cases and real saves before approving the proposal. The proposed scope leaves Easy, Normal, Hard and Endless at their current values, as well as all other Nightmare chapters and Abyssal Nightmare through Wave 35. There are no production balance edits in this commit.

## Focused checks

- Both campaign and Admin evolution/overflow checks passed. The rendered fixture checks four window sizes, confirms warning suppression and restoration, and checks the vortex against the details and summon panels.
- Rendered absorption passed mouse and emulated touch input, stationary OFF, rotating ON, Reduced Effects, dimming and preview layout.
- Progression/encounter fixture, actual Admin combat, Jester, tactical skills, and speed/shop tests reported zero failures.
- Some fixtures still print shutdown resource diagnostics. The Linux renderer also reports unavailable V-Sync control. Native Windows and Android gameplay remain for owner review. No platform builds were produced.
