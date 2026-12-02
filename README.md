# RUNE LEGION

RUNE LEGION is an original landscape 2D anime fantasy roguelite RPG in development. This recovery build combines the approved Phase 7.2 and 7.3 work with Phase 7.5A evolutions.

## Play

Extract the project, open `project.godot` in the standard [Godot 4 editor](https://godotengine.org/download/), and press **F5** after the art imports. Godot 4.7.2 was used for development and testing.

- **Spin** matches class symbols along any of eight lines. Each winning line recruits one hero. Use one free **Nudge** per wave to rotate its reel downward and collect any new wins. Tap the skull above the reels to see the current symbol and rarity odds, locks, and active modifiers. Each cell rolls independently. Rarity is rolled separately for each awarded line. The results list shows the class, rarity, and active rarity chance for every recruit.
- **Rune Cores** are earned after 5, 15, 25, 40, 55, and 70 paid spins. Choose one of three offers. Four sockets start unlocked, and a full set requires confirmed replacement. Tap an equipped socket to read its effect or select a class for Class Magnet. Free rerolls, cascades, and Nudges never advance reward progress.
- **Starting economy** is 450 Gold, five lives, five army slots, and up to six spins per wave. A spin starts at 100 Gold and each subsequent spin costs 50 more. A completed battle resets the allowance and price. Existing research modifies starting Gold, lives, capacity, and spin price. If an opening army is still empty when it can no longer spin, the player can explicitly call a Common Knight. This leaves the reel outcome and Gold untouched.
- **Formation** lets you inspect deployed heroes and reserves. Units display their class or chosen subclass. Rarity is shown separately and outlined around the unit sprite. Select a hero and choose **Move formation** to swap them into an occupied slot. Select an empty slot to move the inspected hero there. Locking a hero protects them from being consumed.
- **Absorption** starts with the hero you want to keep. Tap **Absorb** for a single, manually selected source. The first hold shows a warning. After enabling automatic absorption, hold **Absorb** with a mouse, touchscreen, or keyboard to consume eligible allies one at a time, starting with reserves. Release to stop. The selected target and locked allies are protected. The hold pauses for imprint and promotion decisions. If you release while an imprint choice is open, choose an imprint and hold again to apply it. Resolve overflow before spinning or fighting.
- **Promotion** pauses further growth for that character at levels 5 and 12. Choose one of two paths at level 5 and confirm its final evolution at level 12. Each evolution adds the existing passive stat bonus and combat effect. If an absorption reaches both milestones, confirm them in order before the next battle.
- **Next Wave** starts automatic combat. You can pause or switch between ×1, ×2, and ×4 speed. Every battle starts at full HP. After a victory or a nonterminal defeat, fallen allies revive and the entire army returns to its original formation at full HP. Normal defeat costs one life. Judgment or boss defeat ends the run.
- **Campaign** offers Easy, Normal, and Hard from Play → Campaign. Maps have 30–50 waves. Full campaign clears grant Rune Crystals. The first qualifying terminal defeat also grants one Crystal per map and difficulty.
- **Research** opens the rebuilt permanent research tree. Permanent upgrades, unlocked factions, and stages carry over to new runs. The campaign checkpoint at `user://legion_active_run.json` is separate from `user://legion_profile.json`. Opening the game resumes preparation or restores the run results.
- During a battle, the saved checkpoint represents the start of that fight. If the game closes after the outcome was recorded, it settles the result on the next launch. Reward receipts keep an interrupted settlement from crediting the same wave twice.

## Data and tutorial hooks

- [Progression configuration](game/data/progression.json) defines the campaign, difficulties, upgrade prerequisites, level costs, and rarity odds in basis points (10,000 = 100%).
- [Hero catalog](game/data/legion.json) defines the roster and stock class/rarity recruitment pools. Heroes can use a standalone `portrait_path` instead of the stock atlas. Additional roster entries reuse placeholder portraits.
- [Phase 4A.1 balance](game/data/phase_4_balance.json) defines reel weights (Knight 20%, Archer 20%, Mage 20%, Assassin 15%, Healer 15%, Tank 10%), economy, campaign lengths, and combat roles. Battlefield characters are temporary 2D art. Production exports, equippable items, and hero-specific moves beyond existing class behavior are future work.

- [Character growth](game/data/character_growth.json) controls experience, stat growth, imprint slots, native imprints, and subclass choices. Absorption awards **rarity base XP + 100% of source XP + 1 per Hero Awakening research level**. Base XP is 4 (Common), 8 (Rare), 16 (SR), 32 (SSR), or 64 (UR). The default cost to advance from level L is **4 + (L − 1) XP**. Excess XP remains banked while a promotion is pending. Combat uses the equipped imprints and the effects from both chosen promotions. The displayed stars follow appearance stage from one for a base hero to three for a final evolution. The checkpoint still stores the existing promotion indices.

- [Rune Core configuration](game/data/rune_cores.json) defines core effects, activation limits, socket counts, and milestone offers. Draws use tier weights of **50 Common / 30 Rare / 15 SR / 5 SSR**, split evenly among the remaining eligible cores in each tier.

Existing campaign checkpoints migrate in place. The saved army, Gold, wave, and source XP carry over, and a former rank acts as a minimum level for migrated heroes. Previously displayed automatic promotion titles were derived from rank, so migrated heroes can choose their subclass when they reach the new experience threshold. Permanent research and currency still use the separate profile.

For scripted tutorial steps, use `spin_reels(symbols)` with nine class names in row-major order. For character growth, find a Knight with the Spearman role and an Archer in the army and pass the target’s and source’s `unit_key(slot)` values to `preview_absorption(target_key, source_key)` and `confirm_absorption(target_key, source_key, imprint, replace)`. The preview exposes eligible imprints and projected slots. Use `promotion_options(slot)` and `choose_promotion(target_key, tier, option)` at milestones. Tiers and branch indices are zero-based. At the final tier, pass the same branch index chosen at the first tier. Ordinary play and tutorial scripts use the same validation and checkpointing.

## Evolution animation assets

The six base characters use 194 original authored frames under `assets/visuals/animation/originals/`. The 24 evolution PNGs are static and load on demand. To animate an evolution, add paired sheets and metadata under `assets/visuals/animation/appearances/<class>/<subclass>_<stars>/`, using lowercase snake case. Name the pairs `idle`, `walk`, `normal_attack`, `special_attack`, and `hit` and follow the frame, duration, and pivot format of the existing combat sheets. Each absent pair falls back to that evolution's PNG.

The Windows and Android export presets exclude the repository documentation and smoke tests. Evolution textures use alpha-preserving lossless imports capped at 384×384, with the full 640×640 source PNGs retained.

## Tests

From the project directory with Godot 4 on your PATH:

```sh
godot --headless --editor --import
godot --headless --script tests/phase_4_smoke.gd
godot --headless --script tests/phase_4a1_smoke.gd
godot --headless --script tests/phase_4a2_smoke.gd
godot --headless --script tests/phase_4a3_1_core_smoke.gd
godot --resolution 1600x900 --script tests/phase_4_smoke.gd
godot --resolution 1600x900 --script tests/phase_4a1_smoke.gd
godot --resolution 1600x900 --script tests/phase_4a2_smoke.gd
godot --resolution 1600x900 --script tests/phase_4a3_1_rendered_smoke.gd
```

[Phase 4A.3.1 implementation and screenshot evidence](docs/phase-4a3-1) covers the new engine, replacement decisions, and animated cascade playback.

[Phase 4A.2 gameplay screenshots](docs/phase-4a2) cover target selection, continuous mode, imprint inheritance, promotion, all five rarity outlines in preparation and combat, and multi-summon results. The rendered tests can save screenshots when passed `-- --capture-dir=/absolute/path/to/existing-directory`. The legacy gameplay scenes remain available at `game/screens/legion_screen.tscn` (Phase 3) and `game/screens/battle_screen.tscn` (Phase 2), with their respective smoke scripts under `tests/`.

The original fork's Fabian Bolte copyright and MIT notice are preserved in [LICENSE](LICENSE). The hero portraits and battlefield artwork are original generated placeholders. The bundled Liberation Serif font has its license alongside it.
