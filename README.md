# RUNE LEGION

RUNE LEGION is a landscape 2D fantasy roguelite RPG. Recruit a legion through the Rune Foundry, build your formation, and fight through a branching campaign.

## Play

Extract the project, open `project.godot` in the standard [Godot 4 editor](https://godotengine.org/download/), and press **F5** after the art imports.

- **Rune Foundry.** Each winning line on the reels recruits one hero, with class and rarity rolled separately. One free Nudge per wave rotates its reel downward and pays every winning line touching that reel. Five or more eligible lines award 2 Essence. An eight-line jackpot awards 4 Essence total and guarantees a UR recruit on the final line once UR is unlocked. The odds panel shows current symbol weights, rarity chances, and modifiers.
- **Campaign economy.** A fresh campaign starts with 700 Gold, three lives, and five army slots before research. The six base paid spins per wave cost 100, 150, 200, 250, 300, and 350 Gold. A battle awards 600 base Gold, plus 100 on victory. When the run continues, Gold is topped up as needed to fund the first four paid spins. The early recruitment safeguard improves odds after misses. If the army is empty and no spin is available, the player can call a Common Knight for free. Endless uses a separate economy.
- **Formation and combat.** Drag allies on friendly ground to position them. Completing a winning spin can take the army over capacity. Overflow activates Absorption Mode and blocks paid spins while still allowing battle. Combat is automatic, with pause and ×1, ×2, and ×3 speed controls. Allies start each battle at full HP, and survivors and fallen allies return to their formation after nonterminal outcomes. An ordinary defeat costs one life. Losing a Judgment or boss fight ends the run.
- **Tactical skills.** Spend earned Essence at the Skill Shop. It offers three choices and refreshes every two waves. Six slots start unlocked, with room for up to eight. Skills grant passive effects or deployable structures such as barricades and watchtowers. Rank caps are III for Common, II for Uncommon, and I for Rare and Legendary tactical skills.
- **Rune Cores.** Paid spin milestones at 5, 15, 25, 40, 55, and 70 offer a choice of three cores. Four sockets start unlocked. When those sockets are full, replacing a core requires confirmation. Free rerolls, cascades, and Nudges do not advance core milestones.

## Absorption and evolution

New recruits start at Absorb LV 1. In Absorption Mode, drag an unlocked donor onto a recipient to preview the result. Every absorption grants 1 LV, plus one for every three donor levels, plus each equipped donor imprint's rarity value and rank minus one. You can inherit the donor's separate native imprint or convert it for another 1/2/3/5/8 LV by rarity. The preview includes research bonuses. Conversion research carries fractional progress forward, and canceling leaves both units and that progress intact.

Common through UR units have one through five inherited imprint slots. A duplicate upgrades the matching imprint through rank V. If there is no valid free slot or upgrade, you can replace an eligible imprint or convert it.

| Rarity | Two stars | Three stars |
| --- | ---: | ---: |
| Common | 5 | 12 |
| Rare | 6 | 14 |
| SR | 8 | 18 |
| SSR | 10 | 20 |
| UR | 16 | 28 |

Choose one of two paths at two stars, then advance along that path at three stars. Evolutions keep their native imprint, inherited imprints, and Absorb LV. Units can continue leveling after their final evolution.

## Campaign and permanent progress

- **Chapters.** Easy, Normal, and Hard run for 10, 20, and 30 stages respectively. Nightmare retains each chapter's full 30–50-wave length. Clearing a difficulty unlocks the next one for that chapter. A Normal clear opens the next chapter, and existing Hard clears also qualify. Clearing Abyssal Realm on Hard unlocks Endless.
- **Rune Crystals.** Judgment and intermediate boss clears award Crystals. Final bosses award the map and difficulty completion payout, with separate first-clear and repeat values. Endless awards Crystals every ten cleared waves.
- **Research.** The permanent constellation has 124 nodes including Awakening and seven branches. Purchasing a node reveals connected research as its prerequisites are met. The campaign snapshots research bonuses when it starts. Awakening and Refined Essence add levels to absorption, while Kindled Runes adds conversion LV based on the original conversion value. See the [research catalog and unlock gates](docs/phase-8-3b-research.md).
- **Saves.** The permanent profile lives at `user://legion_profile.json`. The separate campaign checkpoint at `user://legion_active_run.json` resumes preparation, replays a battle from its starting state, or settles a recorded outcome. Reward receipts prevent duplicate payouts. Legacy checkpoints convert earned XP to Absorb LV and deploy former reserve units on friendly ground.

## Animation assets

The six base characters retain their 194 original authored frames in `assets/visuals/animation/originals/`. Royal Guardian, Divine Guardian, Rune Blademaster, Sword Emperor, Sharpshooter, Deadeye, Wind Ranger, and Storm Ranger now have 40 clips with 304 approved frames. The remaining 16 evolved appearances use their static artwork.

Evolution sheets and metadata are paired in `assets/visuals/animation/appearances/<class>/<subclass>_<stars>/`. Use the names `idle`, `walk`, `normal_attack`, `special_attack`, and `hit`. Metadata records frame rectangles, source offsets, ground pivots, durations, and standing height for consistent playback scale. Missing clips fall back to the static sprite. The existing loader loads clips on demand with bounded caches, and uses the combat event windows for action and hit playback.

Windows and Android exports exclude documentation and smoke tests. Runtime evolution sheets are imported losslessly without dimension caps. Static evolution sprite imports retain their existing size cap.

## Developer Admin Mode

Run the project from the Godot editor and press **F12**. For a developer Windows or Android export, add the custom feature `rune_legion_developer` to the export preset and export with debug enabled. Use **F12** on Windows or tap **Developer** on Android. Release builds disable developer access even when the custom feature is present.

- Open **Battles → Open stage** to start a sandbox campaign. Use **Characters** to summon or edit units and **Progression** for currencies, research, Rune Cores, and Tactical Skills.
- During combat, open Admin Mode to pause the simulation and test enemy spawning, battle resets, God mode, and outcome settlement. Close the menu to resume. F8 opens the Rune Core and deterministic slot-board fixtures during sandbox preparation. Choose a board and select **Apply and spin**. The Nudge fixture automatically moves the left reel after the spin settles.
- In **Animations**, choose an appearance and clip. Use **Quick access** for the eight Phase 7.11 evolutions, or pause and step through frames at the selected speed.
- **Close** hides the menu and keeps the sandbox active. **Exit Admin Mode** returns to the regular game. The developer profile and checkpoint live under `user://developer/`. **Reset developer profile and campaign** clears those files. Free spins, God mode, and the research prerequisite override are session toggles.

## Audio

Settings provides separate Master, Music, and Sound Effects levels, plus Mute All and Restore Defaults. Map music continues through preparation and ordinary fights, including in Endless. Elite and Judgment use their own theme, and bosses use the former Battle track. The map theme returns after nonterminal encounters. Victory and Defeat play only when the run ends. The audio pack is bundled for development testing and plays after Godot imports the project. See the [audio credits and remaining provenance checks](docs/audio-credits.md).

## Data and focused tests

Campaign, character growth, tactical skills, permanent research, and Rune Core rules are in [game/data](game/data).

```sh
godot --headless --editor --import
godot --headless --script tests/phase_7_11_evolution_animation_smoke.gd
godot --headless --script tests/phase_7_10_animation_smoke.gd
godot --headless --script tests/phase_7_5a_evolution_smoke.gd
```

Run the admin smoke test with an empty Godot user-data directory, such as a temporary `XDG_DATA_HOME` on Linux, because it creates test-save fixtures.

```sh
godot --headless --script tests/phase_7_11a_admin_smoke.gd
```

The original fork's Fabian Bolte copyright and MIT notice are preserved in [LICENSE](LICENSE). The bundled Liberation Serif font has its license alongside it.
