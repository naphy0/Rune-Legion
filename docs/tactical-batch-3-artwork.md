# Phase 8.2D tactical catalog and artwork

Each new item needs a unique icon. The combat column lists additional artwork for a later visual pass. Current visuals reuse existing icons and effects.

| Item | Rarity | Implemented effect | Additional artwork |
| --- | --- | --- | --- |
| `phantom_cloak` | Common | Reduce the first incoming ranged hit against each ally by 40/60/80%. | Ranged hit deflection |
| `venom_mushroom` | Common | On enemy death, transfer 30/45/60% of remaining tactical poison to a nearby enemy once. | Poison transfer trail |
| `war_drum` | Common | Allied attack speed +5/8/11% for the first 10 seconds. | Icon only |
| `frostwalker_powder` | Common | Incoming slow strength reduced by 25/50/75%. Freeze is unaffected. | Icon only |
| `runic_boots` | Common | Allied movement speed +5/8/11%. | Icon only |
| `vengeance_thorn` | Common | Primary damage +5/8/11% below half health. | Icon only |
| `shattered_aegis` | Common | On shield break, grant a nearby ally 20/30/40% of the depleted shield, capped at 8% of their max HP. Once per source hero. | Shield transfer trail |
| `stoneheart_helm` | Uncommon | Prevent one lethal hit per army, leaving 1 HP and granting a shield for 0/5% max HP. | Lethal-hit prevention flash |
| `scatter_lens` | Uncommon | Primary damage +10/15% on switching enemy targets. 3-second cooldown. | Icon only |
| `last_stand` | Uncommon | Starting shield equal to 12/18% max HP if three or fewer allies deploy. | Icon only |
| `ricochet_crystal` | Uncommon | Transfer 30/45% of lethal primary overkill to a nearby enemy, capped at half the original hit. | Overkill bounce trail |
| `arcane_circle` | Uncommon | Deploy a circle with 300/375 HP at ranks I/II. Nearby Mage attack speed +10/15%. | Structure sprite and Mage haste aura |
| `branching_rune` | Uncommon | Mage primary attacks have a 15/25% chance to hit a nearby enemy for 40% damage. | Secondary spell trail |
| `infernal_strike` | Uncommon | Every fifth primary attack deals 30/45% more damage. | Fifth-hit impact |
| `gale_blade` | Uncommon | Every fifth melee primary attack hits another enemy for 35/50% damage. | Ranged slash |
| `guardian_totem` | Rare | Deploy a 400 HP totem. Nearby allies take 12% less damage. | Structure sprite and protection aura |
| `shadow_tunnel` | Rare | Deploy the strongest Assassin behind the enemy formation if space permits. | Deployment transition |
| `reaper_hourglass` | Rare | Primary kills grant the attacker 15% attack speed for four seconds. | Icon only |
| `guardian_blades` | Rare | Every five seconds, strike up to two foes near the foremost ally for 25% of average allied attack. | Two spectral blade strikes |
| `purification_fruit` | Rare | Remove the first supported timed debuff on each ally. Once per battle. | Cleanse burst |
| `merchants_satchel` | Legendary | Gain one army bonus for this battle: +12% primary damage, +12% attack speed, 10% damage reduction, or +15% healing. | Icon only |
| `guardian_golem` | Legendary | Deploy a 500 HP golem. Every two seconds it hits a nearby foe for 40% of average allied attack. | Structure sprite and attack effect |
| `retaliation_sigil` | Legendary | Retaliate for 25% of direct HP damage, capped at half the defender’s attack. Four-second cooldown. | Counterattack trail |
| `guardians_charge` | Legendary | Knights and Tanks gain 25% movement speed and 15% damage reduction for eight seconds. | Icon only |
| `infernal_barrier` | Legendary | Allies take 25% less damage from enemy area attacks. | Area barrier flash |
| `astral_rift` | Legendary | Deploy a 450 HP rift. Nearby allies gain 12% primary damage and 10% attack speed. | Structure sprite and damage/haste aura |

## Combat rules

Damage is reduced before shields absorb it. Imprint, relic, and Chalice shields are checked in that order for Shattered Aegis. Transferred shields absorb remaining damage and cannot trigger another transfer. Stoneheart resolves before death and leaves 1 HP. First Aid remains available after a Stoneheart save. Phoenix Egg only queues on an actual death. Direct enemy primary hits can trigger Retaliation Sigil. An attributed allied primary kill can trigger Reaper Hourglass and Ricochet Crystal separately from the normal death receipt. The secondary damage does not inherit primary-hit attribution.

Purification Fruit removes incoming chill or weakening, the currently supported timed debuffs on allies. Frostwalker Powder reduces slow strength while preserving freeze. Shadow Tunnel stays within the battlefield and keeps at least 48 units of clearance from occupied positions. The Assassin retains its saved preparation coordinates. If the landing fails, the hero deploys normally.

## Complete catalog

**Common (24)** — `longbow_string`, `piercing_arrow`, `shield_wall`, `iron_gauntlet`, `aegis_charm`, `vanguard_armor`, `knight_manual`, `archer_manual`, `mage_manual`, `assassin_manual`, `tank_manual`, `venom_fang`, `burning_blade`, `frost_trap`, `shieldbreaker`, `pursuit_rune`, `siege_hammer`, `phantom_cloak`, `venom_mushroom`, `war_drum`, `frostwalker_powder`, `runic_boots`, `vengeance_thorn`, `shattered_aegis`.

**Uncommon (20)** — `decoy_dummy`, `reinforced_barricade`, `first_aid`, `hunters_mark`, `command_banner`, `healer_manual`, `heavy_bowstring`, `crossfire_emblem`, `ricochet_lens`, `glacial_net`, `thorn_buckler`, `escape_mantle`, `stoneheart_helm`, `scatter_lens`, `last_stand`, `ricochet_crystal`, `arcane_circle`, `branching_rune`, `infernal_strike`, `gale_blade`.

**Rare (10)** — `wooden_watchtower`, `healing_fountain`, `necklace_of_unity`, `meteor_stone`, `overflowing_chalice`, `guardian_totem`, `shadow_tunnel`, `reaper_hourglass`, `guardian_blades`, `purification_fruit`.

**Legendary (9)** — `phoenix_egg`, `burning_heart`, `frozen_scepter`, `merchants_satchel`, `guardian_golem`, `retaliation_sigil`, `guardians_charge`, `infernal_barrier`, `astral_rift`.
