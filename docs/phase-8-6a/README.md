# Rune Legion Phase 8.6A balance audit

Audited master **35ba227e6a167cc00aaf7c15cc92aeedb3ff14be**. All recommendations are pending owner approval. The branch contains the audit and its evidence.

## Campaign

| Map | Stat factor | Stages E/N/H/NM | Easy | Normal | Hard | Nightmare |
| --- | ---: | --- | --- | --- | --- | --- |
| Whispering Forest | 1.00 | 10/20/30/30 | Clear, 3 lives | Clear, 4 lives | Clear, 5 lives | Clear, 5 lives |
| Fallen Kingdom | 1.18 | 10/20/30/35 | Clear, 2 lives | Defeat 9 | Clear, 5 lives | Clear, 4 lives |
| Crimson Desert | 1.36 | 10/20/30/40 | Defeat 10 | Defeat 9 | Clear, 4 lives | Clear, 4 lives |
| Frozen Citadel | 1.55 | 10/20/30/45 | Defeat 9 | Defeat 6 | Clear, 4 lives | Clear, 4 lives |
| Abyssal Realm | 1.75 | 10/20/30/50 | Defeat 10 | Defeat 6 | Clear, 4 lives | Clear, 4 lives |

Seed 731 matrix. Fixtures grant prerequisite clears and spend 0 Crystals for Forest Easy, 576 for other Easy maps, 868 for Normal, 2,896 for Hard and 5,794 for Nightmare. The observed Hard and Nightmare clears measure heavily researched builds. Two extra Abyssal Nightmare seeds cleared at wave 50 with four lives and failed at 49 with zero.

**Low-budget progression.** Forest Easy cleared 3/3 without research or lost lives. Forest Normal with 21 of 22 Crystals spent (starting Crystal plus first Easy rewards) cleared 1/3. Seeds 731 and 991 ran out of lives at regular waves 9 and 17. Fallen Easy at 56 Crystals (first Forest Easy and Normal reward budget) cleared 2/3. All three seeds lost to the final boss at least once. Two probes on Abyssal Easy with 416 spent failed at waves 8 and 9. These fixtures grant previous clear records consistent with their target gates. They measure a deterministic buy policy, with no implication that a different build would fail.

Regular enemies start at 188 HP, 31 ATK and 17 DEF, with Forest stage 1 at 125/17/14. Easy/Normal adds 9.2% HP and 11.2% ATK of base per elapsed stage, plus 12%/16% per elapsed stage for the first eight increments. DEF follows the HP index and armor modifiers. Difficulty HP/ATK factors are 1/1, 1.50/1.43, 2.05/1.98 and 2.50/2.40. Hard adds 6.7%/4.2% HP/ATK per stage with early 5.5%/4.5% pressure, Nightmare adds 6.7%/4.4% with early 5.8%/4.5%, and Abyssal Nightmare adds 6.5%/3.6% with early 5.5%/3.5%. Normal removes two escorts at leader fights and uses 2.15× Judgment/boss HP, with 1.48×/1.24× leader ATK. Hard and Abyssal Nightmare also remove two escorts; other Nightmare maps remove one. Hard uses 2.2×/2.6× Judgment/boss HP and 1.4× ATK. Nightmare uses 2.4×/2.9× HP and 1.55×/1.49× ATK, reduced in Abyssal to 2.35×/2.85× HP and 1.50×/1.45× ATK. Formation jumps from one enemy to three at wave 3 and four escorts plus Judgment at wave 5 before difficulty adjustments.

Campaign Judgment occurs at stages ending in 5, chapter bosses at intermediate multiples of 10, and the final boss at the cap. Elite is exclusive to Endless. Easy defaults to 2.7× Judgment HP, 4× boss HP and 1.7× leader ATK. Forest Easy's final encounter applies 52% leader HP, 73% escort HP and 64% ATK after the usual scaling. Forest Normal's final Guardian has two Regrows at 14s and heals 8% per cast versus the standard three at 10s and 13%. Fallen's curse and summons, Pharaoh's barrier and area damage, Dragon's freeze and Emperor's phase changes put different demands on the same army. Frozen and Abyssal Normal also failed wave 6 in the matrix. That result merits more builds before a map-specific nerf.

New runs start at three lives and can reach five through two +1 research nodes. Every defeat spends one life. Surviving runs retry the same stage with full army HP, reset reels and base nudge. Campaign defeat pays 600 base Gold and the four-spin floor applies while active. Final-life defeat ends the run. Battle and wave receipts protect settlement. Army investment stays available through retries and fresh Forest needed 40 paid spins and 25–35 summons to end with mean LV 7.0–11.2. Its opening needs no extra grind under this policy. The later Normal gate cannot be inferred from the generous researched matrix.

## Seven classes and 28 evolutions

Baseline LV1 HP/ATK/DEF/SPD and attack period before gear, research, imprints and formation. [All 43 recruit rows and native imprints](recruits.csv) · [All 28 evolution options](evolutions.csv).

| Class | HP/ATK/DEF/SPD | Period / range | Role and path tradeoff |
| --- | --- | --- | --- |
| Knight | 480/75/56/82 | 1.02s / 74 | Hybrid frontline. Royal/Divine Guardian gain defense and push. Rune Blademaster/Sword Emperor gain ATK and chain, with more need for protection. |
| Archer | 330/85/33/104 | 0.90s / 380 | Sustained reach and Keen Volley. Sharpshooter/Deadeye gain speed and reach. Wind/Storm Ranger gain ranged damage with less safety. |
| Mage | 295/102/27/86 | 1.47s / 300 | Uses 45% of enemy armor in normal-hit calculation. Arcanist/Archmage chain into density. Flamecaller/Inferno Archmage favor stronger hits and HP. |
| Assassin | 315/94/30/115 | 0.49s / 63 | Fast, high theoretical melee DPS with short reach. Shadowblade/Shadow Reaper increase contact uptime. Phantom/Night Phantom favor larger hits. |
| Healer | 390/52/40/89 | 1.24s / 400 | Healing starts at 70% ATK, fallback damage at 58%. Priestess/High Priestess improve healing and HP. Oracle/Divine Oracle improve cadence and heal range. Vulnerable to burst and anti-heal. |
| Tank | 610/48/80/62 | 1.94s / 70 | Highest base HP/DEF. Iron Guardian/Iron Fortress stack defense and guard. Rune/Titan Sentinel stack HP and push, which can disrupt enemies or reduce allied melee uptime. |
| Jester | 295/102/27/86 | 1.47s / 300 | Two capacity, one active Jester. Base Chaos Deck every 8s gives damage, weakness or haste. Harlequin/Maestro add area control; Showman/Illusionist grant haste, with Illusionist adding a 10% HP shield. |

Evolution bonuses compound (+15% twice gives +32.25%), while same effect ranks can add (two +15-point guard choices). Promotion thresholds are LV 5/12, 6/14, 8/18, 10/20 and 16/28 for N, R, SR, SSR and UR/Special. When unlocked, Awakening adds choices at 30/50/80. LV30 growth before other bonuses is 1.609× HP, 1.435× ATK, 1.116× DEF and 1.145× haste. DEF caps at 1.236× at LV60 while HP and ATK keep scaling. Higher rarity adds stronger base stats, new native imprints, conversion levels (+1/2/3/5/8) and better imprint-roll odds (15/30/50/75/100% before eligibility). Ordinary LV1 absorption starts at one level before conversion, imprints and research. Jester transfers use donor weights 4/8/16/32/64/64 plus donor LV−1. That gives the class a distinct investment path.

**Four-slot Jester comparison.** At LV12, Knight/Archer/Jester cleared waves 3 and 5 faster than Knight/Archer/Healer/Tank across three seeds. It lost all three final-boss fights with 1,435–1,903 HP remaining, while the conventional roster cleared all three at 24.20s. LV12 N units in this comparison had both first-path promotions and Jester was still below its LV16 promotion threshold. It confirms a support/frontline tradeoff for this roster. It does not establish a general Jester buff or a ranged damage nerf. [Results](jester-fixture.csv)

## Slot machine and Gold

Campaign opens with 700 Gold, six paid-spin allowance and costs of 100/150/200/250/300/350. Four cost 700, six cost 1,350. Base win Gold is 600 plus 100, with four funded spins in active preparation. Base nudges are one per preparation plus Core/research allowances. Capacity starts at five and caps at eight with research. Overflow blocks paid spins and combat until resolved, and recruits can be absorbed to build stronger units without exceeding capacity.

Reel weights for Knight/Archer/Mage/Assassin/Healer/Tank are 20/20/20/15/15/10. An independent unmodified board has 3.175% probability per matching line, 22.7405% of any line (accounting for shared cells) and 0.0001614% of a natural eight-line jackpot. Actual spins include protection, transformations and nudges. Miss protection can inject a line on the third stage miss at 70% on waves 2–5, 45% on 6 and 20% on 7, and guarantees one on the seventh consecutive miss. A fresh recruit rolls 95% N/5% R before upgrades.

Ordinary Joker chance is 0% without Cores, 1.5% with Joker Seed, 2% with Wild and 3.5% with both per eligible cell. Forced Cores follow their own cadences. A three-Joker line recruits the two-slot Special Jester. With 3.5% independent placement, an eligible line has a 0.00429% three-Joker chance before other effects. The eight-line jackpot gives four Essence, a guaranteed UR and normal eligible line payouts; five to seven lines give two Essence. No base reel, jackpot, nudge or settlement changes are recommended.

## Tactical Skills and Rune Cores

[All 63 skills, authored effects and ranks](tactical-skills.csv) · [All 48 Core triggers, parameters and limits](rune-cores.csv).

**Shop.** 24 Common, 20 Uncommon, 10 Rare and nine Legendary. Three offers, refreshed every two waves, start from 20 unlocked skills and six equip slots (max eight). Base rarity weights 50/30/15/5. Rank caps 3/2/1/1 and the same base price per rank. Consecutive rerolls cost 2/3/4… per stock period. Recycling returns floor(50% × invested) before research. Routine victories award 1 Essence, Judgment 4 and bosses 6 before bonuses. The combat code separately records kill Essence at 2/10/50/100 for normal/Elite/Judgment/boss, but current settlement never credits that recorded amount. Confirm the intended economy before reconnecting it. Paying the legacy totals would materially change shop throughput.

**Purchases and stacks.** In isolation, rank-I Longbow String yields 1.20 × 0.90 = 1.08× sustained ranged DPS. Rank-I Heavy Bowstring yields 1.25 × 0.80 = 1.00× and the pair 1.45 × 0.90 × 0.80 = 1.044× on normal ranged hits. Heavy can still improve volley breakpoints, but the cheaper item wins this sustained-DPS comparison. Aegis Charm gives 8/12/16% max-HP shield for 3 Essence per rank. First Aid heals 15/18% once below 25% HP for 4 and cannot save a lethal hit. Phoenix Egg revives the first fallen hero at 30% HP for 10. Stacked Shield Wall/Vanguard, gear shields, Totem and team healing deserve a survival probe. Poison, burn and kill ricochet depend on encounter length and target density. Mixed armies unlock Crossfire cheaply; specialized class manuals and aura offers should be assessed against roster coverage.

**All nine automatic structures.** Dummy (320/400 HP) buys time by attracting attacks; Barricade (450/565 HP) obstructs. Both gain reinforcement from higher average army HP. Banner adds 8/11% nearby damage and issues commands every 3s. Fountain heals 2% max HP every 3s in range. Watchtower costs 7 Essence, grants one Archer +50% range (380→570 base) and defers targeting that Archer. It benefits a protected carry and costs a skill slot. Circle gives Mages 10/15% local haste; Totem gives 12% local damage reduction; Golem deals 40% average allied ATK every 2s to a nearby target within 150; Rift adds 12% primary damage and 10% haste nearby. Aura dwell time is a stronger determinant of effective value than listed percentages. Keep placement and Watchtower mechanics.

**Cores.** 12 Common, 16 Rare, 12 SR and eight SSR. Three choices from baseline weights 50/30/15/5, four sockets to start, eight maximum. Paid-spin milestones 5/15/25/40/55/70 are supplemented by research. Safety limits are six cascades and three reroll actions. Blood Rune plus Essence Leaf can convert the first eligible absorption into a matching-line guarantee and a half-price next spin. Cycle, binding, cascades and Joker guarantees can reinforce line credits, nudges and recruitment. Echo Crystal can restore an eligible spent activation once per wave. These are high-value hypotheses in an optimized build. Compare Gold per useful donor, activation rates, and the socket opportunity cost before changing caps. Prerequisite or long-cadence Cores may underpay in short campaigns. The 35 run fixtures saw zero jackpots.

## Permanent Research and Endless

| Branch | Nodes | Cost | Value and bottlenecks |
| --- | ---: | ---: | --- |
| Awakening root | 1 | 1 | +1 Absorb LV per absorption, affordable at profile creation. |
| Summoning | 16 | 1,040 | Better odds and rarity; effectiveness depends on roster turnover. |
| Army | 12 | 523 | Capacity, stats and mitigation improve each encounter. Early best candidates when the gate is difficult. |
| Tactical | 35 | 1,141 | Shop access and support can be strong, but require an affordable offer and free skill slot. |
| Engineering | 20 | 1,148 | Core access and extra choice compound utility. Dependent picks can take longer to pay back. |
| Evolution | 18 | 808 | Absorption conversion and imprints compound with recruits. Awakening requires enough growth to reach its thresholds. |
| Economy | 12 | 693 | Funding and life nodes reduce recovery friction, with some behind the encounter lane they would support. |
| Slots | 10 | 440 | Capacity and preparation tools help most when roster space or spins are scarce. |
| **Total** | **124** | **5,794** | One purchase per node. |

Parents, branch counts and campaign gates govern availability. 76 nodes are directly clear-gated (61 Easy and 15 Hard), with more gates inherited through their parents. A new map requires prior Normal or Hard. Each map's difficulties unlock sequentially, and Endless requires Abyssal Hard. Research cannot be bought mid-run. [All exact nodes, costs, effects and prerequisites](research.csv)

First-clear bonuses E/N/H by map are 20/30/45, 30/45/65, 45/65/90, 60/85/120 and 80/110/160. Nightmare pays 40 first and 20 repeat. E/N/H repeats pay 40% of the first clear bonus. Nonfinal Judgment adds one Crystal and nonfinal bosses two. All 20 first clears produce 1,250 clear bonus plus 111 in milestones. Including the starting Crystal leaves a 4,432 shortfall. This is equivalent to 63 repeat Abyssal Hard runs at 71 Crystals each if using only that route. Real wall-clock completion time depends on routes, play speed and preparation time and was not measured.

**Endless.** Starts at 450 Gold, three lives and five paid spins (625 Gold/five lives in the max-research fixture). Costs 100/165/230/295/360. Base reward is 180 Gold on an ordinary clear or 285 on milestones, which fund one and two full-price spins respectively by themselves. No ordinary loss payout or minimum four-spin floor. Elites are every fifth non-tenth wave (first enemy 1.7× HP/1.3× ATK); Judgment every tenth (2.7× leader HP/1.7× leader ATK). Regulars cap at six plus the Judgment leader before reinforcements. Enemy base 160/24/17 HP/ATK/DEF uses Abyssal 1.75 and linear growth of 7.5% HP/DEF and 4.5% ATK per elapsed wave. Essence follows victory categories. Judgment Crystals are 5/10/15/20/25 through wave 50, then 25 per Judgment per run.

Both Endless runs cleared wave 150; the 2,896-Crystal fixture ended at Judgment 190 with five wipes and 1,339 enemy HP remaining each time. The full tree run ended at Judgment 280 with five wipes and 17,473–18,059 HP remaining. Those are build- and seed-dependent walls. Long successful fights grow from 7.07s at wave 10 to 33.43s at wave 279 in the latter run, increasing time spent processing attacks, reinforcements and effects. Combat caps at 75s. Rendered FPS, memory and Android performance were outside the headless measurements.

## Numerical recommendations for owner approval

| Priority | Finding | Current → proposed first trial | Expected impact |
| --- | --- | --- | --- |
| **High** | Forest Normal regular-wave gate reproduced at the first-clear research budget | Forest Normal regular HP **1.50 → 1.40**, ATK **1.43 → 1.34**, waves **6–17**. Keep leader values for this trial. | Gives army growth more time before the next map unlock. Replay the three gate seeds and check fresh Easy. |
| **High** | Fallen Easy final boss forced at least one retry per sampled seed | Fallen Easy final leader HP **4.00 → 3.55** and ATK **1.70 → 1.60**. | Reduce the final gate spike with curse timing, escort count and all other maps held constant. |
| **High** | Confirmed research funding gap | Tree total **5,794 → about 4,500**, using the **3,594** combined Tier IV–V budget as the starting point and an effective cut of about **36%** across that budget. Abyssal Hard repeat bonus **64 → 80**. | Roughly **37** repeat-equivalent clears versus 63. Verify exact tree total and early unlock curve first. |
| **Medium** | Two late Endless Judgment walls, with retry funding a plausible contributor | After wave **100**, Judgment leader ATK **1.70 → 1.55**. If needed, trial a second change with **0 → 100 Gold** for the first defeat of each Judgment wave with lives remaining. | Separate boss pressure from limited reinvestment. Check repeated-failure and reward behavior. |
| **Medium** | Rank-I Heavy Bowstring is neutral sustained DPS in isolation | Speed factor **0.80 → 0.85** at both ranks, keep damage and price. | Makes rank I **1.0625×** isolated and **1.10925×** when paired with rank-I Longbow before other bonuses. Replay proc builds. |
| **Medium** | Fountain may underpay where its aura sees limited use | **2.0% → 2.5%** max HP per **3s**, with radius, HP, cost and positions held constant. | At full uptime, approximately **0.67% → 0.83% HP/s**. Compare with cheaper mitigation during actual combat. |
| **Low** | Jester's two-slot support value depends heavily on formation | Trial Showman cooldown **7.0s → 6.5s** only if evolved support repeats the boss deficit. Keep base **8s**, **two slots**. | Small support uptime increase without raising base deck damage or donor yield. |

No Critical issue was established. The numerical candidates have not been applied or validated as fixes. The strongest findings are early progression, the tree funding gap and Heavy Bowstring's isolated damage math. Later map tuning, narrow skills, archetype generalizations and Core combinations need more varied builds.

## Evidence

[35 run summaries](simulations.csv) cover the 20 campaign cells, eight gate-budget probes, five additional campaign baselines and two Endless runs. [Wave checkpoints](checkpoints.csv) contain every failed attempt and representative wins. [The Jester comparison](jester-fixture.csv) contains 18 battles. The [normal simulation harness](../../tests/phase_8_3b_7_2_campaign.gd) accepts map, difficulty, seed and research percentage and runs in Godot 4.7.2 headless. The [gate fixture diff](gate-fixture.diff) substitutes a Crystal budget and restricts prerequisite records, and the [Jester fixture](jester-fixture.gd.txt) builds fixed rosters. Apply the gate fixture diff to a temporary copy of the harness or copy the Jester fixture to a temporary .gd script and use Godot's --headless --path PROJECT --script SCRIPT. The balanced policy has a fixed buy priority, does not reroll the tactical shop and absorbs overflow. The 35 runs settled 1,207 battles. The existing encounter and research balance smoke passed with zero failures. The reconstructed gate fixture replayed Forest Normal seed 731 at the 22-Crystal budget with byte-identical output. These samples measure the named policy and seeds, with no population win-rate estimate or exhaustive combination testing.

Primary references are [campaign data](../../game/data/campaign.json), [combat](../../game/progression/auto_battle.gd), [run settlement](../../game/progression/campaign_run.gd), [Tactical combat](../../game/progression/tactical_combat.gd), [research data](../../game/data/permanent_research.json), and [research requirements](../../game/progression/profile.gd).
