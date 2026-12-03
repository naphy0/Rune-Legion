# Phase 8.3B permanent research

124 listed nodes cost **5,794 Rune Crystals**. Payline research applies to existing line-triggered Rune Core Gold. Fractional Gold carries across settlements in the same run. Core Reroll Mastery adds free Rune Core offer rerolls. See the [48-Core catalog](phase-8-3b-core-expansion.md).

## Starting unlocks

Tactical Shop: longbow_string, piercing_arrow, shield_wall, decoy_dummy, reinforced_barricade, first_aid, hunters_mark, command_banner, iron_gauntlet, aegis_charm, vanguard_armor, knight_manual, archer_manual, mage_manual, assassin_manual, tank_manual, healer_manual, heavy_bowstring, crossfire_emblem, runic_boots

Imprints: Buildup, Iron Skin.

Rune Cores: see the [22 starting Cores and 26 research unlocks](phase-8-3b-core-expansion.md).

## Awakening

| ID | Cost | Effect | Prerequisites | Campaign gate |
| --- | ---: | --- | --- | --- |
| `awakening` | 1 | +1 Absorb LV per absorption | None | None |

## Summoning

| ID | Cost | Effect | Prerequisites | Campaign gate |
| --- | ---: | --- | --- | --- |
| `summoning_rare_fortune_i` | 5 | +2 percentage points Rare chance. | awakening | None |
| `summoning_rare_fortune_ii` | 10 | +1 percentage point Rare chance. | summoning_rare_fortune_i | None |
| `summoning_silver_discovery` | 15 | Unlock SR at 1%. | awakening | whispering_forest Easy |
| `summoning_silver_fortune_i` | 20 | +0.5 percentage points SR chance. | summoning_silver_discovery | None |
| `summoning_rare_fortune_iii` | 25 | +1 percentage point Rare chance. | summoning_rare_fortune_ii | None |
| `summoning_silver_fortune_ii` | 30 | +0.5 percentage points SR chance. | summoning_silver_fortune_i | None |
| `summoning_golden_discovery` | 40 | Unlock SSR at 0.2%. | summoning_silver_discovery | fallen_kingdom Easy |
| `summoning_golden_fortune_i` | 45 | +0.1 percentage points SSR chance. | summoning_golden_discovery | None |
| `summoning_silver_fortune_iii` | 50 | +0.5 percentage points SR chance. | summoning_silver_fortune_ii | None |
| `summoning_golden_fortune_ii` | 60 | +0.2 percentage points SSR chance. | summoning_golden_fortune_i | None |
| `summoning_astral_discovery` | 80 | Unlock UR at 0.05%. | summoning_golden_discovery | crimson_desert Hard |
| `summoning_astral_fortune_i` | 90 | +0.025 percentage points UR chance. | summoning_astral_discovery | None |
| `summoning_golden_fortune_iii` | 100 | +0.2 percentage points SSR chance. | summoning_golden_fortune_ii | None |
| `summoning_astral_fortune_ii` | 120 | +0.025 percentage points UR chance. | summoning_astral_fortune_i | None |
| `summoning_constellation_fortune_i` | 150 | +5% relative non-Common rarity weight. | summoning_astral_discovery | None |
| `summoning_constellation_fortune_ii` | 200 | Additional +5% relative non-Common rarity weight. | summoning_constellation_fortune_i | abyssal_realm Hard |

## Army

| ID | Cost | Effect | Prerequisites | Campaign gate |
| --- | ---: | --- | --- | --- |
| `army_heart_of_the_legion_i` | 5 | +3% army HP. | awakening | None |
| `army_tempered_weapons_i` | 8 | +3% army damage. | awakening | None |
| `army_armored_cohort_i` | 10 | +3% army defense. | awakening | None |
| `army_army_expansion_i` | 20 | Sixth hero slot. | army_heart_of_the_legion_i | whispering_forest Easy |
| `army_battle_rhythm` | 25 | +4% attack speed. | army_tempered_weapons_i | None |
| `army_restorative_arts` | 25 | +5% healing. | army_heart_of_the_legion_i | None |
| `army_heart_of_the_legion_ii` | 35 | Additional +4% army HP. | army_heart_of_the_legion_i | None |
| `army_army_expansion_ii` | 50 | Seventh hero slot. | army_army_expansion_i | fallen_kingdom Hard |
| `army_tempered_weapons_ii` | 60 | Additional +4% army damage. | army_tempered_weapons_i | None |
| `army_armored_cohort_ii` | 65 | Additional +4% army defense. | army_armored_cohort_i | None |
| `army_army_expansion_iii` | 100 | Eighth hero slot. | army_army_expansion_ii | frozen_citadel Hard |
| `army_legion_mastery` | 120 | +5% boss damage. | army_tempered_weapons_ii, army_army_expansion_iii | abyssal_realm Easy |

## Tactical Shop

| ID | Cost | Effect | Prerequisites | Campaign gate |
| --- | ---: | --- | --- | --- |
| `tactical_phantom_arts` | 8 | Phantom Cloak. | awakening | whispering_forest Easy |
| `tactical_venom_studies` | 12 | Venom Fang and Venom Mushroom. | awakening | whispering_forest Easy |
| `tactical_flame_studies` | 12 | Burning Blade and Infernal Strike. | awakening | whispering_forest Easy |
| `tactical_frost_studies` | 12 | Frost Trap and Frostwalker Powder. | awakening | whispering_forest Easy |
| `tactical_siege_training` | 15 | Shieldbreaker and Siege Hammer. | awakening | whispering_forest Easy |
| `tactical_emergency_defense` | 15 | Escape Mantle and Last Stand. | awakening | whispering_forest Easy |
| `tactical_precision_engineering` | 18 | Scatter Lens and Ricochet Lens. | tactical_phantom_arts | fallen_kingdom Easy |
| `tactical_battle_rhythm` | 18 | War Drum and Vengeance Thorn. | tactical_venom_studies | fallen_kingdom Easy |
| `tactical_advanced_protection` | 22 | Shattered Aegis and Stoneheart Helm. | tactical_flame_studies | fallen_kingdom Easy |
| `tactical_hunting_arts` | 18 | Pursuit Rune and Thorn Buckler. | tactical_frost_studies | fallen_kingdom Easy |
| `tactical_frozen_arsenal` | 20 | Glacial Net. | tactical_siege_training | fallen_kingdom Easy |
| `tactical_siege_construction` | 24 | Wooden Watchtower. | tactical_emergency_defense | fallen_kingdom Easy |
| `tactical_restoration_engineering` | 30 | Healing Fountain and Overflowing Chalice. | tactical_precision_engineering | crimson_desert Easy |
| `tactical_arcane_engineering` | 30 | Arcane Circle and Branching Rune. | tactical_battle_rhythm | crimson_desert Easy |
| `tactical_projectile_mastery` | 28 | Ricochet Crystal and Gale Blade. | tactical_advanced_protection | crimson_desert Easy |
| `tactical_legion_unity` | 25 | Necklace of Unity. | tactical_hunting_arts | crimson_desert Easy |
| `tactical_celestial_impact` | 30 | Meteor Stone. | tactical_frozen_arsenal | crimson_desert Easy |
| `tactical_shadow_arts` | 35 | Shadow Tunnel. | tactical_siege_construction | crimson_desert Easy |
| `tactical_guardian_engineering` | 50 | Guardian Totem and Guardian Golem. | tactical_restoration_engineering | frozen_citadel Easy |
| `tactical_spectral_weapons` | 45 | Guardian Blades and Reaper Hourglass. | tactical_arcane_engineering | frozen_citadel Easy |
| `tactical_sacred_purification` | 35 | Purification Fruit. | tactical_projectile_mastery | frozen_citadel Easy |
| `tactical_eternal_flame` | 60 | Phoenix Egg and Burning Heart. | tactical_legion_unity | frozen_citadel Easy |
| `tactical_frozen_sovereignty` | 55 | Frozen Scepter. | tactical_celestial_impact | frozen_citadel Easy |
| `tactical_legendary_warfare` | 75 | Retaliation Sigil and Guardian's Charge. | tactical_guardian_engineering | abyssal_realm Easy |
| `tactical_abyssal_protection` | 90 | Infernal Barrier and Astral Rift. | tactical_spectral_weapons | abyssal_realm Easy |
| `tactical_master_merchant` | 65 | Merchant's Satchel. | tactical_sacred_purification | abyssal_realm Easy |
| `tactical_shop_reroll_mastery` | 6 | Reduce reroll cost by 1, minimum 1. | awakening | None |
| `tactical_tactical_supply` | 8 | +2 starting Essence. | tactical_shop_reroll_mastery | None |
| `tactical_merchant_discount` | 15 | First successful tactical purchase per run costs 1 less Essence, minimum 1. | tactical_shop_reroll_mastery | None |
| `tactical_recycling_mastery_i` | 20 | Recycling refund increases to 65%. | tactical_merchant_discount | whispering_forest Easy |
| `tactical_rare_supplier` | 25 | +15% relative Rare item weight. | tactical_merchant_discount | whispering_forest Easy |
| `tactical_tactical_satchel_i` | 35 | Seventh tactical inventory slot. | tactical_tactical_supply | fallen_kingdom Easy |
| `tactical_recycling_mastery_ii` | 45 | Recycling refund increases to 80%. | tactical_recycling_mastery_i | crimson_desert Easy |
| `tactical_legendary_supplier` | 60 | +20% relative Legendary item weight. | tactical_rare_supplier | frozen_citadel Easy |
| `tactical_tactical_satchel_ii` | 80 | Eighth tactical inventory slot. | tactical_tactical_satchel_i | frozen_citadel Hard |

## Rune Cores

| ID | Cost | Effect | Prerequisites | Campaign gate |
| --- | ---: | --- | --- | --- |
| `engineering_reverse_engineering` | 5 | Unlock Reverse Rune. | awakening | None |
| `engineering_core_calibration_i` | 8 | +10% relative higher-rarity Core weight. | awakening | None |
| `engineering_socket_etching_i` | 12 | Fifth Core socket. | awakening | whispering_forest Easy |
| `engineering_memory_studies` | 15 | Unlock Memory Rune. Also unlocks Dark Note. | engineering_reverse_engineering | None |
| `engineering_recovery_engineering` | 18 | Unlock Refund Rune and Rebound Rune. Also unlocks Golden Chalice. | engineering_reverse_engineering | None |
| `engineering_chaotic_engineering` | 20 | Unlock Chaos Rune and Mirror Rune. Also unlocks Trickster's Cube. | engineering_memory_studies | None |
| `engineering_geometric_mastery` | 25 | Unlock Cross Rune and Diagonal Master. | engineering_core_calibration_i | None |
| `engineering_early_resonance` | 30 | Additional Core reward at 10 paid spins. | engineering_core_calibration_i | None |
| `engineering_symbol_control` | 35 | Unlock Symbol Ban and Corner Rune. Also unlocks Fortune Clover. | engineering_memory_studies | fallen_kingdom Easy |
| `engineering_socket_etching_ii` | 40 | Sixth Core socket. | engineering_socket_etching_i | fallen_kingdom Easy |
| `engineering_motion_mastery` | 45 | Unlock Free Motion. Also unlocks Cycle Rune. | engineering_reverse_engineering | None |
| `engineering_expanded_selection_i` | 50 | +1 Core choice per reward. | engineering_early_resonance | None |
| `engineering_wild_engineering` | 60 | Unlock Wild Spirit. Also unlocks Joker's Blessing. | engineering_symbol_control | crimson_desert Easy |
| `engineering_soul_engineering` | 65 | Unlock Soul Harvester and Resonance Rune. | engineering_recovery_engineering | crimson_desert Easy |
| `engineering_socket_etching_iii` | 80 | Seventh Core socket. | engineering_socket_etching_ii | crimson_desert Hard |
| `engineering_cascade_mastery` | 90 | Unlock Endless Cascade. | engineering_chaotic_engineering | frozen_citadel Easy |
| `engineering_royal_engineering` | 100 | Unlock Triple Crown and Ascension Rune. Also unlocks Golden Destiny. | engineering_wild_engineering | frozen_citadel Hard |
| `engineering_core_calibration_ii` | 120 | Additional +10% higher-rarity Core weight. | engineering_core_calibration_i | frozen_citadel Hard |
| `engineering_echo_engineering` | 150 | Unlock Echo Crystal. Also unlocks Joker Candle. | engineering_soul_engineering, engineering_royal_engineering | abyssal_realm Easy |
| `engineering_socket_etching_iv` | 180 | Eighth Core socket. | engineering_socket_etching_iii | abyssal_realm Hard |

## Evolution and Imprints

| ID | Cost | Effect | Prerequisites | Campaign gate |
| --- | ---: | --- | --- | --- |
| `evolution_kindled_runes_i` | 5 | +5% conversion level gain. | awakening | None |
| `evolution_clear_imprints_i` | 8 | +3 percentage points summon Imprint chance. | awakening | None |
| `evolution_piercing_arts` | 10 | Unlock Pierce. | awakening | whispering_forest Easy |
| `evolution_swift_arts` | 12 | Unlock Haste. | awakening | whispering_forest Easy |
| `evolution_essence_transfer` | 15 | Unlock Transfer. | awakening | whispering_forest Easy |
| `evolution_blood_arts` | 18 | Unlock Vampirism. | awakening | whispering_forest Easy |
| `evolution_fortified_soul` | 20 | Unlock Fortitude. | evolution_piercing_arts | fallen_kingdom Easy |
| `evolution_sacred_protection` | 25 | Unlock Barrier. | evolution_fortified_soul | fallen_kingdom Easy |
| `evolution_sacred_restoration` | 30 | Unlock Sacred Light. | evolution_sacred_protection | crimson_desert Easy |
| `evolution_hunters_knowledge` | 35 | Unlock Hunter. | evolution_essence_transfer | crimson_desert Easy |
| `evolution_refined_essence_i` | 40 | +1 absorption level. | evolution_kindled_runes_i | None |
| `evolution_imprint_resonance_i` | 45 | +5% scalable Imprint strength. | evolution_clear_imprints_i | None |
| `evolution_volley_mastery` | 50 | Unlock Volley. | evolution_swift_arts | frozen_citadel Easy |
| `evolution_execution_mastery` | 60 | Unlock Execution. | evolution_piercing_arts | abyssal_realm Easy |
| `evolution_kindled_runes_ii` | 75 | Additional +5% conversion level gain. | evolution_kindled_runes_i | None |
| `evolution_clear_imprints_ii` | 90 | Additional +3 percentage points summon Imprint chance. | evolution_clear_imprints_i | None |
| `evolution_refined_essence_ii` | 120 | Additional +1 absorption level. | evolution_refined_essence_i | frozen_citadel Hard |
| `evolution_ascendant_mastery` | 150 | +5% HP and damage for promoted heroes. | evolution_imprint_resonance_i | abyssal_realm Hard |

## Supply

| ID | Cost | Effect | Prerequisites | Campaign gate |
| --- | ---: | --- | --- | --- |
| `economy_campaign_purse_i` | 5 | +50 starting Gold. | awakening | None |
| `economy_war_spoils_i` | 8 | +3% victory Gold. | awakening | None |
| `economy_recovery_supplies_i` | 12 | +25 Gold after nonterminal defeat. | awakening | None |
| `economy_campaign_purse_ii` | 18 | Additional +50 starting Gold. | economy_campaign_purse_i | None |
| `economy_judgment_supplies` | 25 | +1 Essence per cleared Judgment wave. | economy_recovery_supplies_i | whispering_forest Easy |
| `economy_war_spoils_ii` | 35 | Additional +3% victory Gold. | economy_war_spoils_i | None |
| `economy_second_wind` | 50 | +1 starting campaign life. | awakening | fallen_kingdom Easy |
| `economy_boss_supplies` | 60 | +1 Essence per defeated boss. | economy_judgment_supplies | fallen_kingdom Easy |
| `economy_campaign_purse_iii` | 80 | Additional +75 starting Gold. | economy_campaign_purse_ii | crimson_desert Easy |
| `economy_recovery_supplies_ii` | 100 | Additional +25 Gold after nonterminal defeat. | economy_recovery_supplies_i | crimson_desert Hard |
| `economy_war_spoils_iii` | 120 | Additional +4% victory Gold. | economy_war_spoils_ii | frozen_citadel Easy |
| `economy_legions_resolve` | 180 | Additional +1 starting campaign life. | economy_second_wind | abyssal_realm Hard |

## Slot Mastery

| ID | Cost | Effect | Prerequisites | Campaign gate |
| --- | ---: | --- | --- | --- |
| `slots_precision_reels_i` | 8 | +1 Nudge per wave. | awakening | None |
| `slots_deep_pockets_i` | 12 | +1 allowed spin per wave. | awakening | None |
| `slots_efficient_foundry_i` | 15 | -5% spin Gold cost. | awakening | None |
| `slots_precision_reels_ii` | 25 | Additional +1 Nudge per wave. | slots_precision_reels_i | whispering_forest Easy |
| `slots_lucky_lines_i` | 30 | +5% existing payline Gold rewards. | slots_deep_pockets_i | None |
| `slots_deep_pockets_ii` | 40 | Additional +1 allowed spin per wave. | slots_deep_pockets_i | fallen_kingdom Easy |
| `slots_efficient_foundry_ii` | 50 | Additional -5% spin Gold cost. | slots_efficient_foundry_i | crimson_desert Easy |
| `slots_lucky_lines_ii` | 60 | Additional +5% payline Gold rewards. | slots_lucky_lines_i | frozen_citadel Easy |
| `slots_jackpot_mastery_i` | 80 | One additional free Rune Core offer reroll per run. | slots_lucky_lines_ii | frozen_citadel Hard |
| `slots_jackpot_mastery_ii` | 120 | One additional free Rune Core offer reroll per run. | slots_jackpot_mastery_i | abyssal_realm Hard |

## Artwork

Reuse the current constellation UI. Tactical Shop, Supply, and Slot Mastery can receive dedicated branch icons in a later artwork pass.

## Economy and compatibility

New campaign runs begin with three lives and a five-hero capacity that research can expand to eight. Ordinary waves grant no Crystals. Judgment waves grant one and intermediate bosses grant two. Final bosses use the map and difficulty clear reward. Endless grants each ten-wave milestone once per run. Nightmare retains its existing completion rates because the Phase 8.3B brief sets rates for Easy, Normal, and Hard only.

Version-7 profiles refund the paid amounts in the historical research ledger and keep unspent Crystals and other permanent progress. The profile recovery copy records the migration in the same transaction. Active runs retain their saved research, shop access, capacity, and reward rules.
