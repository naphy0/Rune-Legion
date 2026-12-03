# Audio credits and clearance

The supplied Rune Legion Audio Pack v1 lists the following candidate recordings. The archive contains no license records, credited rights holders, or original asset URLs. The source filenames below are supplied identifiers only. All candidates are unverified and excluded from repository and release audio. Commercial use and redistribution require source-specific clearance.

| Cue | Supplied source filename | Status |
| --- | --- | --- |
| `music/main_menu.ogg` | `FantasyOrchestralTheme.mp3` | Unverified |
| `music/whispering_forest.ogg` | `wandering_woodlands.mp3` | Unverified |
| `music/fallen_kingdom.ogg` | `great_labyrinth_bpm160.ogg` | Unverified |
| `music/crimson_desert.ogg` | `Desert Mystic.mp3` | Unverified |
| `music/frozen_citadel.ogg` | `bells_of_winter.mp3` | Unverified |
| `music/abyssal_realm.ogg` | `Fantasy Choir 1.wav` | Unverified |
| `music/endless.ogg` | `Battle.mp3` | Unverified |
| `music/battle.ogg` | `hope_orchestral_battle_music_bpm165.ogg` | Unverified |
| `music/boss.ogg` | `the_final_battle.ogg` | Unverified |
| `music/victory.ogg` | `fanfare1.ogg` | Unverified |
| `music/defeat.ogg` | `Piano Loop.wav` | Unverified |
| `sfx/ui/click.ogg` | `click_001.ogg` | Unverified |
| `sfx/ui/back.ogg` | `back_001.ogg` | Unverified |
| `sfx/ui/confirm.ogg` | `confirmation_001.ogg` | Unverified |
| `sfx/ui/error.ogg` | `error_001.ogg` | Unverified |
| `sfx/ui/open.ogg` | `open_001.ogg` | Unverified |
| `sfx/ui/close.ogg` | `close_001.ogg` | Unverified |
| `sfx/ui/select.ogg` | `select_001.ogg` | Unverified |
| `sfx/ui/toggle.ogg` | `toggle_001.ogg` | Unverified |
| `sfx/slot/spin_tick.ogg` | `tick_001.ogg` | Unverified |
| `sfx/slot/reel_stop.ogg` | `metalClick.ogg` | Unverified |
| `sfx/slot/nudge.ogg` | `switch_002.ogg` | Unverified |
| `sfx/slot/win.ogg` | `confirmation_003.ogg` | Unverified |
| `sfx/slot/jackpot.ogg` | `confirmation_004.ogg` | Unverified |
| `sfx/slot/coins.ogg` | `handleCoins.ogg` | Unverified |
| `sfx/slot/summon.ogg` | `pluck_001.ogg` | Unverified |
| `sfx/slot/rare_reveal.ogg` | `bong_001.ogg` | Unverified |
| `sfx/combat/sword.ogg` | `knifeSlice.ogg` | Unverified |
| `sfx/combat/dagger.ogg` | `knifeSlice2.ogg` | Unverified |
| `sfx/combat/arrow_impact.ogg` | `impactWood_light_001.ogg` | Unverified |
| `sfx/combat/armor_hit.ogg` | `impactMetal_light_001.ogg` | Unverified |
| `sfx/combat/heavy_hit.ogg` | `impactMetal_heavy_001.ogg` | Unverified |
| `sfx/combat/body_hit.ogg` | `impactSoft_medium_001.ogg` | Unverified |
| `sfx/combat/body_hit_alt.ogg` | `impactSoft_medium_002.ogg` | Unverified |
| `sfx/combat/shield.ogg` | `impactPlate_medium_001.ogg` | Unverified |
| `sfx/combat/boss_impact.ogg` | `impactPunch_heavy_001.ogg` | Unverified |
| `sfx/combat/magic_impact.ogg` | `impactGlass_light_001.ogg` | Unverified |
| `sfx/combat/magic_cast.ogg` | `pluck_002.ogg` | Unverified |
| `sfx/combat/heal.ogg` | `confirmation_002.ogg` | Unverified |
| `sfx/combat/protection.ogg` | `impactBell_heavy_001.ogg` | Unverified |
| `sfx/progression/absorb.ogg` | `maximize_003.ogg` | Unverified |
| `sfx/progression/evolve.ogg` | `maximize_006.ogg` | Unverified |
| `sfx/progression/research.ogg` | `bookOpen.ogg` | Unverified |
| `sfx/progression/recycle.ogg` | `minimize_003.ogg` | Unverified |
| `sfx/progression/purchase.ogg` | `handleCoins2.ogg` | Unverified |
| `sfx/progression/reward.ogg` | `glass_001.ogg` | Unverified |

## Local developer review

In the Godot editor, open **Project → Open User Data Folder**. Extract only the supplied `music/` and `sfx/` directories into `audio_pack/` there, then restart the game. The layout is `user://audio_pack/music/main_menu.ogg` and `user://audio_pack/sfx/ui/click.ogg`. Open F12 Admin Mode and choose **Audio Preview** to audition the candidates. The local folder is only read in developer builds and remains outside the source tree and export.

After rights are documented, approved OGG files can be added under `res://assets/audio/` with the same relative cue paths. Record the exact rights holder, source URL, license and required attribution before doing so.

The source pack labels the arrow, magic, healing and jackpot mappings as provisional. Review the selected Desert Mystic and Fantasy Choir variants, loop joins, relative loudness, and combat cue readability by ear before release.
