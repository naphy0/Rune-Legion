# Phase 7.1A playtest evidence

Godot rendered the captures below at the listed viewport sizes. The images are WebP copies of the original captures at their original dimensions. The short recording shows the tutorial prompts, deployment and absorption interactions, and combat-driven sprite motion from the verification run before the final text placement adjustments. [Download the recording](tutorial-and-combat.mp4)

| Screen | 1920 × 1080 | 1280 × 720 |
| --- | --- | --- |
| Summoning tutorial and spotlight | [Capture](tutorial-1920x1080.webp) | [Capture](tutorial-1280x720.webp) |
| Guided absorption drag | [Capture](absorption-guide-1920x1080.webp) | [Capture](absorption-guide-1280x720.webp) |
| Absorption review | [Capture](absorption-confirmation-1920x1080.webp) | [Capture](absorption-confirmation-1280x720.webp) |
| Skill Shop | [Capture](skill-shop-1920x1080.webp) | [Capture](skill-shop-1280x720.webp) |
| Character inspection | [Capture](character-inspection-1920x1080.webp) | [Capture](character-inspection-1280x720.webp) |
| Relic tooltip | [Capture](relic-tooltip-1920x1080.webp) | [Capture](relic-tooltip-1280x720.webp) |
| Promotion | [Capture](promotion-1920x1080.webp) | [Capture](promotion-1280x720.webp) |
| Elite wave | [Capture](elite-wave-1920x1080.webp) | [Capture](elite-wave-1280x720.webp) |
| Final boss wave | [Capture](boss-wave-1920x1080.webp) | [Capture](boss-wave-1280x720.webp) |
| Combat motion | [Capture](combat-motion-1920x1080.webp) | [Capture](combat-motion-1280x720.webp) |
| Permanent Research | [Capture](permanent-research-1920x1080.webp) | [Capture](permanent-research-1280x720.webp) |
| Rune Core reward | — | [Capture](core-reward-1280x720.webp) |
| Campaign reward | — | [Capture](campaign-reward-1280x720.webp) |

## Focused checks

| Check | Result |
| --- | --- |
| Phase 7.1A rendered mouse at 1920 × 1080 | 63 passed |
| Phase 7.1A rendered simulated touch at 1280 × 720 | 63 passed |
| Phase 4A.3.3 Skill Shop regression | 126 passed |
| Phase 4A.3.4 combat relic regression | 199 passed |
| Phase 4B Permanent Research regression | 430 passed |
| Phase 6.8 interaction regression | 64 passed |

The Phase 7.1A cases seed campaign states to exercise all 14 interactive lessons, including the conditions for upgrade, overflow, promotion, and research. Both input modes exercised the gameplay callbacks through Godot pointer events. The cases also cover blocking an unrelated control, rejecting invalid deployment, canceling and confirming absorption, duplicate confirmation, tutorial Skip and Replay, affordable shop actions, and special wave announcements. They cover scenario transitions and individual lessons across the campaign lifecycle.

The research regression also covers exact Crystal spend, prerequisites, bonuses in the campaign snapshot, and ledger persistence. An active campaign legitimately blocks purchases. The UI now explains that restriction and keeps the highlighted branch and selected node in sync. The shop has an Ultra Rare accent defined while the current relic catalog generates Common through SSR stock.

The layout review included the main menu, campaign map, settings, Help, Foundry odds, character inspection, Skill Shop, research, combat overlays and tooltips, Rune Core offers, campaign rewards, and the growth dialogs. The branch preserves all 80 original premium assets.

[Read the artwork requirements for promotion variants and authored animation](../phase-7-1a-artwork-requirements.md)
