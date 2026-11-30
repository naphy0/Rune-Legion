# RUNE LEGION

RUNE LEGION is an original landscape 2D anime fantasy roguelite RPG in development. Phase 4A combines rune reels, army management, and automatic combat in the campaign screen.

## Play

Extract the project, open `project.godot` in the standard [Godot 4 editor](https://godotengine.org/download/), and press **F5** after the art imports. Godot 4.7.2 was used for development and testing.

- **Spin** matches class symbols along any of eight lines. Each winning line recruits one hero. Use one free **Nudge** per wave to rotate a reel downward and collect any new wins. Spin costs and the six-spin allowance reset after a battle.
- **Formation** lets you select a hero and tap another slot to move or swap. Select **Absorb into…** followed by a recipient to preview and confirm the experience transfer. Lock heroes to protect them from absorption. Resolve reserves before spinning again or fighting.
- **Next Wave** starts automatic combat. You can pause or switch between ×1, ×2, and ×4 speed. Survivors carry over with partial healing. Normal defeat costs one life and restores the pre-battle formation for a rematch. Judgment or boss defeat ends the run.
- **Campaign** offers 10, 20, or 30 waves on Easy, Normal, or Hard. Judgments land at waves ending in 5, and bosses at multiples of 10. Wins grant Gold and permanent Rune Crystals. The first milestone clear per stage and difficulty also grants a bonus.
- **Research** opens the Phase 3 tree. Permanent upgrades, unlocked factions, and stages carry over to new runs. The campaign checkpoint at `user://legion_active_run.json` is separate from `user://legion_profile.json`. Opening the game resumes preparation or restores the run results.
- During a battle, the saved checkpoint represents the start of that fight. If the game closes after the outcome was recorded, it settles the result on the next launch. Reward receipts keep an interrupted settlement from crediting the same wave twice.

## Data and next phase

- [Progression configuration](game/data/progression.json) defines the campaign, difficulties, upgrade prerequisites, level costs, and rarity odds in basis points (10,000 = 100%).
- [Hero catalog](game/data/legion.json) defines the roster and stock class/rarity recruitment pools. Heroes can use a standalone `portrait_path` instead of the stock atlas. Additional roster entries reuse placeholder portraits.
- [Phase 4A balance](game/data/phase_4_balance.json) defines the reel weights, economy, campaign lengths, combat roles, and class promotions. Battlefield characters are temporary 2D art. Production exports, equippable items, and special hero abilities are future work.

## Tests

From the project directory with Godot 4 on your PATH:

```sh
godot --headless --editor --import
godot --headless --script tests/phase_4_smoke.gd
godot --resolution 1600x900 --script tests/phase_4_smoke.gd
```

The rendered test can save screenshots when passed `-- --capture-dir=/absolute/path/to/existing-directory`. The legacy gameplay scenes remain available at `game/screens/legion_screen.tscn` (Phase 3) and `game/screens/battle_screen.tscn` (Phase 2), with their respective smoke scripts under `tests/`.

The original fork's Fabian Bolte copyright and MIT notice are preserved in [LICENSE](LICENSE). The hero portraits and battlefield artwork are original generated placeholders. The bundled Liberation Serif font has its license alongside it.
