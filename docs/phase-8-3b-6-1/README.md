# Phase 8.3B.6.1 interface review

## Research and equipped icons

All 90 unique research textures were inspected on a dark background at consistent scale. Thirty-five contained visible rectangular matte edges. Only their alpha was edited. The cleanup removes smooth background connected to transparent edges, with feathered boundaries to preserve fine ornament and nearby glow. The original pixel colors, dimensions and 124 assignments remain in place. Some warm atmospheric halo is still visible where it blends into the ornament. The remaining 55 textures were retained as supplied.

The eight category emblems use 46 × 46 design-pixel boxes and readable UI labels. The packed lettering beneath the approved emblems was cropped out so the live category labels remain legible. Tactical slots use 88 × 88 design-pixel buttons with a 76 px maximum icon width. Shop shelf slots use 87 × 87 buttons with the same maximum. Rune Cores use 86 × 86 local buttons with an 80 px maximum, giving a 72.8 px maximum after the foundry's 0.91 scale. Image content follows the supplied aspect ratios and transparent padding. Shop offers use 104 × 104 icon boxes.

## Animated artwork

Merchant and cat use six approved frames each at 250 ms and 350 ms per frame, respectively. Each sequence uses one shared crop and scale so the counter, controls and character anchors stay fixed. The cat's tail silhouette varies across the supplied frames. Shop nodes stop processing when removed. The Absorption control is 122 × 122 design pixels. It uses the complete 12-frame sequence at 100 ms per frame, with a localized rotation on the inner whirlpool and a fixed outer rim. Reduced Effects freezes these loops and disables menu pulses.

The main menu uses the original flattened background with localized color pulses on the mage orb, healer staff and assassin blade. Character silhouettes and UI positions stay fixed. Natural motion needs registered transparent layers and clean underlying plates for the following areas.

- Blonde heroine torso, alternate eyelid poses, and front and back hair.
- Knight torso and cape, with overlap at the nearby heroine and mage.
- Mage torso and a clean separate purple orb and energy layer.
- Healer front and back hair and separate staff glow.
- Assassin torso, scarf, and separate dagger glow.
- Clean background and overlap fills for the pixels revealed by any character movement. Keep each layer registered to the original menu canvas.

## Artwork integration standard

Inspect alpha on light and dark backgrounds. Retain the original canvas alignment across a sequence and crop against a shared bounding box. Keep cap dimensions close to projected display size, retain aspect ratio and use linear filtering. Keep source frame cadence in the runtime clip, cache textures by path, and stop processing hidden or detached interfaces. Preserve source art in its approved package and put review captures under an export-excluded documentation path.

The added runtime art is 2,462,434 bytes, plus 5,488 bytes net from the research alpha cleanup. The 24 animation frames account for 4,650,912 decoded RGBA bytes (4.44 MiB) when all are resident. All added artwork, including the background and controls, has a conservative RGBA pixel payload of 7,901,568 bytes (7.54 MiB). Figures exclude driver and engine overhead.

## Rendered review

- [Research](research.webp) · [Shop](shop.webp) · [Recycle confirmation](recycle.webp) · [Equipped rows](equipped.webp)
- [Absorption](absorption.webp) · [Main menu](menu.webp)
- [Merchant and cat idle](merchant-cat.webp) · [Vortex](vortex.webp) · [Menu glow loop](menu-idle.webp)

## Focused verification

Godot 4.7.2 passed the interface and icon integration checks with zero failures. The rendered absorption regression passed with mouse and touch events, including hold-at-drop, cancel and confirm. In a 1600 × 900 Linux llvmpipe run, the same shop scene averaged 63.13 ms per rendered frame with Reduced Effects enabled and 66.97 ms with animation enabled over 30 frames per setting. This software-rendered sample does not establish Windows or Android frame rates.
