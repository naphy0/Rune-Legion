# Phase 4A.3.1 · Rune Core Engine

The campaign has twelve Rune Cores, six paid-spin rewards, and eight sockets. The player starts with four unlocked sockets and an empty loadout. At a reward, the player can equip one offered core, replace a socket with confirmation, or explicitly decline. Discarded cores return to the eligible pool for later rewards.

## Design

- [Rune Core configuration](../../game/data/rune_cores.json) defines the IDs, presentation, category, trigger, conditions, priority, limits, effects, sockets, and offers. Definitions can specify research gates for eligibility. The offer sampler uses tier weights of **50 Common / 30 Rare / 15 SR / 5 SSR**. Each draw splits the tier's weight among its remaining eligible cores and removes the drawn core from the pool.
- [Rune Core engine](../../game/progression/rune_cores.gd) owns campaign and wave state. It dispatches events to equipped effects by priority, then core ID. New cores that reuse an effect use the existing handlers. New effects register handlers and receive the context of the events they subscribe to.
- [Campaign run](../../game/progression/campaign_run.gd) resolves the spin synchronously, then atomically saves the outcome. Version 3 checkpoints store offers, pending replacement or decline decisions, slot unlocks, class selection, wave activations, and bonus allowance history. Earlier versions migrate with zero campaign paid-spin progress and preserve the wave-spin count already recorded in the save.
- [Campaign screen](../../game/screens/campaign_screen.gd), [core panel](../../game/screens/rune_core_panel.gd), and [reel grid](../../game/screens/rune_grid.gd) replay the committed result as an animation. Closing during playback restores the completed result and any reward due. A write failure restores the pre-spin model and RNG state. Gameplay actions are locked during playback.

## Paid spin order

1. Validate preparation, allowance, Gold, pending rewards, and overflow. Charge the displayed price and increment paid counters once.
2. Generate the initial board with effective symbol weights. Apply a pending Blood line or the Thunder guarantee. If both apply, use Blood's class and consume both effects.
3. Evaluate the board. On a loss, try Echo Bell first, then eligible Fortune rerolls until a board wins or the retry budget is exhausted.
4. Resolve each new line once. Apply Lucky Coin and Twin Rune, and roll each hero's rarity using the effective rarity distribution. Summons beyond army capacity go into reserves.
5. When Cascade Rune applies, clear the union of winning cells, keep the relative order of each column's surviving symbols, and refill from above. Resolve each refill's lines, including at the three-refill limit.
6. Generate any milestone offer, save the completed transaction, replay the recorded visual stages, then open the offer or restore controls.

A rematch preserves effects already used during that wave. It resets the ordinary spin allowance and Nudge as in the previous campaign. Removing Time or Precision removes the unspent bonus while the socket is empty of that effect. Reacquiring it can make any previously granted, unspent allowance available again, without generating more charges.

## Rendered evidence

The current Godot project was run with deterministic test fixtures at 1600 × 900. The interface suite also checks controls at 1280 × 720 and 1536 × 864, using mouse events and simulated touch through Godot's configured input emulation. Windows and Android native builds were outside this test run.

| State | Screenshot |
| --- | --- |
| Foundry HUD, four unlocked sockets and four locked sockets | [Foundry](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/01-foundry-sockets.webp) |
| Three distinct choices at five paid spins | [Selection](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/02-core-selection.webp) |
| Equipped core and description | [Core inspection](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/03-equipped-description.webp) |
| Class Magnet and adjusted class probabilities | [Class Magnet](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/04-class-magnet.webp) |
| Cascade winning symbols and line highlight | [Winning line](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/05-cascade-winning-line.webp) |
| Additional summon and simultaneous activation notifications | [Cascade rewards](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/06-cascade-summons-and-activations.webp) |
| Fading winning symbols | [Removal](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/07-cascade-removal.webp) |
| Surviving and newly generated symbols falling | [Refill](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/08-cascade-falling.webp) |
| Total summons and overflow | [Overflow](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/09-cascade-overflow.webp) |
| Equipped cores and reserves restored from a checkpoint | [Restored campaign](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/10-restored-campaign.webp) |
| Four occupied sockets and replacement choices | [Choose socket](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/11-replacement-selection.webp) |
| Outgoing and incoming core comparison | [Confirm replacement](https://github.com/naphy0/Rune-Legion/blob/da14fd7520971b3ead1a5169d81ec149f82c8f26/docs/phase-4a3-1/12-replacement-confirmation.webp) |
