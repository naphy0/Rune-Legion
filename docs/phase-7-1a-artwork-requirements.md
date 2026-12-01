# Character artwork needed for Phase 7.1A

The game uses the six existing class chibis and portraits at recruitment. The promotion choices at levels 5 and 12 have no matching class-specific chibi or portrait art in the current asset inventory. The game now looks for the named variant and uses the base class art until a variant exists.

## Promotion artwork

For each filename below, supply two lossless WebP images with transparency. Put a 512 × 512 chibi in `assets/visuals/chibi/` and a 512 × 640 portrait in `assets/visuals/portraits/`. Keep the chibi feet aligned consistently across all art for a class and preserve the silhouette at battlefield scale. Use the same subject in the portrait. Rarity outlines are rendered separately.

| Base class | Promotion level | Subclass | Filename in both folders |
| --- | ---: | --- | --- |
| Knight | 5 | Oathwarden | `knight_t1_oathwarden.webp` |
| Knight | 5 | Cinderblade | `knight_t1_cinderblade.webp` |
| Knight | 12 | Bastion Marshal | `knight_t2_bastion_marshal.webp` |
| Knight | 12 | Ember Duelist | `knight_t2_ember_duelist.webp` |
| Archer | 5 | Briar Marksman | `archer_t1_briar_marksman.webp` |
| Archer | 5 | Sable Fletcher | `archer_t1_sable_fletcher.webp` |
| Archer | 12 | Thornwatch Captain | `archer_t2_thornwatch_captain.webp` |
| Archer | 12 | Dusk Volley | `archer_t2_dusk_volley.webp` |
| Mage | 5 | Veil Conduit | `mage_t1_veil_conduit.webp` |
| Mage | 5 | Ash Invoker | `mage_t1_ash_invoker.webp` |
| Mage | 12 | Rift Weaver | `mage_t2_rift_weaver.webp` |
| Mage | 12 | Pyre Sage | `mage_t2_pyre_sage.webp` |
| Assassin | 5 | Hollow Strider | `assassin_t1_hollow_strider.webp` |
| Assassin | 5 | Gloam Fang | `assassin_t1_gloam_fang.webp` |
| Assassin | 12 | Shadow Courier | `assassin_t2_shadow_courier.webp` |
| Assassin | 12 | Umbral Talon | `assassin_t2_umbral_talon.webp` |
| Healer | 5 | Dawn Mender | `healer_t1_dawn_mender.webp` |
| Healer | 5 | Lantern Keeper | `healer_t1_lantern_keeper.webp` |
| Healer | 12 | Aurora Shepherd | `healer_t2_aurora_shepherd.webp` |
| Healer | 12 | Beacon Warden | `healer_t2_beacon_warden.webp` |
| Tank | 5 | Rune Bulwark | `tank_t1_rune_bulwark.webp` |
| Tank | 5 | Iron Rampart | `tank_t1_iron_rampart.webp` |
| Tank | 12 | Citadel Keeper | `tank_t2_citadel_keeper.webp` |
| Tank | 12 | Briar Colossus | `tank_t2_briar_colossus.webp` |

## Animation artwork

For the six base classes and each promoted subclass listed above, supply one transparent sheet per applicable clip in `assets/visuals/chibi/animations/`. Use `<chibi-filename-without-extension>_<clip>.png` and arrange 256 × 256 frames in a single left-to-right row. The base stems are `knight`, `archer`, `mage`, `assassin`, `healer`, and `tank`. Draw right-facing assets, with a consistent foot anchor at pixel (128, 222). The game can mirror art to face left. Retain class identity and distinct silhouettes through each clip.

| Clip | Frames | Sheet dimensions | Use |
| --- | ---: | --- | --- |
| `idle` | 8 | 2048 × 256 | Loop for all classes |
| `walk` | 8 | 2048 × 256 | Loop for all classes |
| `melee` | 8 | 2048 × 256 | Knight, Assassin, Tank |
| `ranged` | 8 | 2048 × 256 | Archer, including projectile release |
| `cast` | 8 | 2048 × 256 | Mage and Healer attack spell |
| `heal` | 8 | 2048 × 256 | Healer support action |
| `hit` | 4 | 1024 × 256 | All classes |
| `death` | 8 | 2048 × 256 | All classes |
| `revive` | 8 | 2048 × 256 | All classes |

Mark the contact or release frame for melee, ranged, cast, and heal. Draw the contact poses so they can be aligned to the simulation event without altering damage, healing, or cooldown timing. Provide a color reference for each new appearance using the existing class palette and equipment language. The current build animates existing still artwork with combat-driven transforms. Integrating authored frame sequences requires a follow-up after art approval.

For equivalent authored enemy motion, use the same frame dimensions and clip suffixes in `assets/visuals/enemies/animations/`. Supply the common clips (`idle`, `walk`, `hit`, `death`, and `revive`) for these existing artwork stems. Add the action clips shown for each group. Use left-facing art with the same foot anchor.

| Existing artwork stems | Additional clips |
| --- | --- |
| `assassin`, `berserker`, `warrior`, `guardian`, `shield_bearer` | `melee` |
| `ranger` | `ranged` |
| `necromancer`, `sorcerer`, `summoner` | `cast` |
| `shaman` | `cast`, `heal` |
| `judgment`, `forest_guardian`, `cursed_king`, `eternal_pharaoh`, `frost_dragon`, `abyssal_emperor` | `melee`, `cast` |
