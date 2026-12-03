# Phase 8.3B.1–B.3 Rune Cores

The offer pool contains 48 Cores. 22 are available at the start, and 26 unlock through Permanent Research. Tier selection keeps existing rarity weights. Cross Rune moves from Rare to SSR in new campaigns to achieve the requested distribution. It keeps its ID, effect and unlock, and older checkpoints continue to roll it as Rare.

## Settlement and compatibility

- Paid boards resolve all eight matching lines. A Nudge that completes an unsettled jackpot pays all eight lines, four Essence and one guaranteed UR on the final base line. Normal Nudges still settle intersecting lines. The jackpot receipt belongs to the current board, and independent cascade boards can earn their own jackpot.
- Joker Seed and Wild Spirit add their per-cell probabilities. Guaranteed Jokers use distinct eligible cells when both guarantees coincide. Memory and Binding Nail protect held cells before Joker generation. A forced Joker takes precedence over a chance-based Joker in the same cell. The saved symbol key remains `Wild`. A three-Joker line uses the existing deterministic class selection, cached per line. No Jester class is required.
- Binding Nail holds the first natural matching pair in row order. Memory has priority if it occupies one of those cells. Foresight shows the actual down-Nudge symbol on Reel 1 without consuming RNG. Joker Candle overrides the entering symbol, including with Cycle Rune equipped. Fresh campaigns draw a normal entering symbol unless Cycle Rune restores the outgoing symbol. Older runs retain their original cyclic reels.
- Golden Destiny upgrades the first eligible base recruit through the marked cell. Jackpot UR takes priority. Joker’s Blessing skips that guaranteed UR. Echo Lantern and Fortune Clover add summons without re-running line effects. Mystic Torch keeps winning cells and protected symbols, and settles each newly completed line once. New Joker chance rolls affect the initial paid board. Cascade refills preserve falling Jokers and draw natural new symbols.
- Rewind deducts 25 Gold after the standard Core multiplier, then Essence Leaf halves the nonnegative remainder. Mercenary choices are stable until a purchase and do not advance the main RNG. The purchase is blocked during overflow and may fill the last slot or exceed capacity by one under the usual rules.
- Core Reroll Mastery I and II occupy the former Jackpot Mastery slots and retain the research costs and gates. Free rerolls use the same three-attempt offer cap and leave paid prices unchanged. Checkpoint v13 stores remaining charges, pending Core effects, and the board jackpot receipt. Existing snapshots retain their owned unlocks and do not gain free rerolls or expansion Cores.
- Temporary UI artwork uses the existing Joker glyph, star and clover markers, and Core icons. Future artwork can supply a Joker reel symbol, golden and clover cell overlays, and distinct icons for all 18 added Cores.

## Complete catalog


### Common

| ID | Core | Access | Effect |
| --- | --- | --- | --- |
| `foresight_lens` | Foresight Lens | Starting pool | Preview the incoming symbol of one reel after a failed spin. |
| `essence_leaf` | Essence Leaf | Starting pool | The first absorption each wave halves the next paid spin price. |
| `mercenary_contract` | Mercenary Contract | Starting pool | Pay 200 Gold to choose one of three Common heroes, twice per run. |
| `binding_nail` | Binding Nail | Starting pool | Once per wave, hold two matching natural symbols from a failed spin for the next paid spin. |
| `merchant_purse` | Merchant's Purse | Starting pool | Earn 20 Gold per unused spin after victory. |
| `echo` | Echo Bell | Starting pool | Reroll the first failed paid spin each wave once for free. |
| `golden` | Golden Rune | Starting pool | Reduce the current paid spin price by 15%, rounded to the nearest Gold. |
| `precision` | Precision Rune | Starting pool | Gain one extra Nudge per wave. |
| `lucky` | Lucky Coin | Starting pool | Gain 10 Gold for each newly resolved matching line. |
| `reverse` | Reverse Rune | Reverse Engineering | Allows upward Nudges using the same charges and matching rules. |
| `refund` | Refund Rune | Recovery Engineering | 10% chance to refund the actual paid spin price. The spin still counts. |
| `diagonal` | Diagonal Master | Geometric Mastery | Earn 25 Gold for each newly resolved diagonal. |

### Rare

| ID | Core | Access | Effect |
| --- | --- | --- | --- |
| `cycle_rune` | Cycle Rune | Motion Mastery | A Nudged-out symbol returns at the opposite end of the reel. |
| `jokers_blessing` | Joker's Blessing | Wild Engineering | Keep the better of two rarity rolls for one Joker-assisted summon per wave. |
| `golden_chalice` | Golden Chalice | Recovery Engineering | Bank 100 Gold per winning paid spin, up to 300. Failure clears it. Receive the bank when battle begins. |
| `mystic_torch` | Mystic Torch | Starting pool | Reroll nonwinning cells after the first successful paid spin each wave. |
| `echo_lantern` | Echo Lantern | Starting pool | A repeated winning class grants one extra summon per paid spin transaction. |
| `rewind_clock` | Rewind Clock | Starting pool | A failed paid spin reduces the next paid spin price by 25 Gold. |
| `tricksters_note` | Trickster's Note | Starting pool | Guarantee one Joker every sixth paid spin. |
| `joker_seed` | Joker Seed | Starting pool | Each eligible cell has a 1.5% chance to become a Joker. |
| `blood` | Blood Rune | Starting pool | The first absorption each wave primes a matching line of the source’s base class on the next paid spin. |
| `time` | Time Rune | Starting pool | Gain one extra paid spin per wave. |
| `fortune` | Fortune Rune | Starting pool | If the third paid spin of a wave fails, reroll up to twice for free. Echo Bell resolves first. |
| `magnet` | Class Magnet | Starting pool | Increase your selected class’s symbol weight by 50% before normalization. Tap to choose a class. |
| `memory` | Memory Rune | Memory Studies | Once per wave, carry one natural symbol in its current cell through the next paid spin and its rerolls. |
| `chaos` | Chaos Rune | Chaotic Engineering | Once per wave on a losing spin, regenerate two distinct unprotected cells. |
| `free_motion` | Free Motion | Motion Mastery | 25% chance to refund a successful Nudge, once per wave. |
| `rebound` | Rebound Rune | Recovery Engineering | Refund the first unsuccessful Nudge each wave. |

### SR

| ID | Core | Access | Effect |
| --- | --- | --- | --- |
| `joker_candle` | Joker Candle | Echo Engineering | One random reel receives a Joker as its incoming Nudge symbol per paid spin. |
| `fortune_clover` | Fortune Clover | Symbol Control | One marked cell per wave grants two extra summons for its first newly resolved line. |
| `tricksters_cube` | Trickster's Cube | Chaotic Engineering | Rotate one chosen 2×2 section clockwise per wave and settle new matches. |
| `dark_note` | Dark Note | Memory Studies | Guarantee one Joker on the first paid spin each wave. |
| `cascade` | Cascade Rune | Starting pool | After a paid spin wins, clear winning cells and let symbols fall. Refill and evaluate again, up to three refills. |
| `twin` | Twin Rune | Starting pool | Every resolved matching line has a 10% chance to summon one more hero of its base class with independent rarity. |
| `royal` | Royal Rune | Starting pool | Increase unlocked non-Common hero rarity weights by 25% before normalization. |
| `mirror` | Mirror Rune | Chaotic Engineering | Once per wave, copy an orthogonally adjacent natural symbol to repair a losing board. |
| `ban` | Symbol Ban | Symbol Control | Exclude a selected class from random symbols. A pending Blood guarantee can still place it. |
| `resonance` | Resonance Rune | Soul Engineering | Summon one extra hero per class with at least two resolved lines on the same board. |
| `soul` | Soul Harvester | Soul Engineering | Every five absorptions earn a free summon after the absorption action or hold ends. |
| `corner` | Corner Rune | Symbol Control | Match a fourth corner to three matching natural corners, respecting protected cells and Symbol Ban. |

### SSR

| ID | Core | Access | Effect |
| --- | --- | --- | --- |
| `golden_destiny` | Golden Destiny | Royal Engineering | Every fifth paid spin marks a cell. Its first newly resolved line upgrades one summon to the next unlocked rarity. |
| `thunder` | Thunder Rune | Starting pool | Guarantee a matching line on the first paid spin each wave. A pending Blood Rune supplies the class when both apply. |
| `wild` | Wild Spirit | Wild Engineering | Each eligible cell has a 2% Joker chance. Each newly resolved Joker-assisted class line summons one extra hero. |
| `endless` | Endless Cascade | Cascade Mastery | Cascade Rune can refill up to six times. Requires an equipped Cascade Rune. |
| `triple` | Triple Crown | Royal Engineering | 5% chance per line to summon three heroes. Takes priority over Twin Rune. |
| `ascension` | Ascension Rune | Royal Engineering | 10% chance to upgrade a reel summon to the next unlocked rarity. |
| `cross` | Cross Rune | Geometric Mastery | Earn 50 Gold when a newly resolved line forms a horizontal and vertical cross. |
| `echo_crystal` | Echo Crystal | Echo Engineering | Once per wave, restore a consumed activation of an eligible equipped core. |
