# Phase 8.5D visual evidence

The captures use Godot 4.7.2 and GL Compatibility on Linux. The menu video contains one complete six-second loop. Combat images show held frames from the live battle renderer after invoking the existing attack or cast. The Judgment clip shows the eight normal attack frames on both sides at a review speed.

- [Main menu loop](menu-loop.mp4)
- [Playable, enemy, and boss VFX](combat-evidence.jpg)
- [Upper-rear Watchtower cabin preview](watchtower.jpg)
- [Judgment Sentinel normal attack, both sides](judgment-facing.mp4)

## Enemy artwork audit

Reviewed the eight authored WebP frames of each walk, normal attack, and special attack clip for Warrior, Ranger, Guardian, Assassin, Shaman, Berserker, Summoner, Sorcerer, Shield Bearer, Necromancer, Judgment Sentinel, Ancient Forest Guardian, Cursed King, Eternal Pharaoh, Frost Dragon, and Abyssal Emperor. Ranger's draw and release point toward source-right. The Guardian's punch, Assassin's lunge, Shield Bearer's thrust, and Berserker's axe follow-through also lead source-right. The Frost Dragon's special breath is explicitly source-right. The remaining front-facing spell poses rely on the in-game launch direction or recorded cast point.

Judgment Sentinel uses source-left metadata. Its normal attack extends the blade source-left in frames 02–03 and carries it across the chest into a raised source-right pose in frames 04–05. The Warrior starts its swing with the sword to source-left in frames 00–02 and finishes across the body to source-right in frames 03–04. The Cursed King and Abyssal Emperor similarly finish across their bodies. A consistent flip for the whole clip preserves the weapon hand and avoids snapping the body between frames.

The Pharaoh's normal attack frames 03–05 and Sorcerer's normal attack frames 03–05 emphasize the hand on source-left, which can look like a release away from a source-right target. Their actual projectile direction is set by the target. DOT can supply a stronger directional release pose or clarify Judgment's cross-body recovery if the silhouette should read toward the target throughout. No source pixels were changed.

The menu keeps the original image and camera. The supplied character tracks move one hair lock and a small pauldron patch. Broader character motion or a separately animated crystal prop would require dedicated DOT layers.
