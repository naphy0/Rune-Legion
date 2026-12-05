# Phase 8.5F verification

These captures come from Godot 4.7.2 with the GL Compatibility renderer. The videos use held frames and slower playback to show the cabin release and attack poses clearly.

- [Speed before and after the first Stage 5 clear, plus the Premium explanation](speed-verification.jpg)
- [Watchtower drag, cabin preview, and mounted attacks](watchtower.mp4)
- [Judgment Sentinel walking and attacking toward both sides](judgment-facing.mp4)

Speed ×2 unlocks after the first Stage 5 victory. The early button explains the requirement. The locked ×3 dialog explains the permanent Premium entitlement and lets players cancel or return to ×1. Old checkpoint fields for temporary ×3 are ignored. Admin speed controls affect the isolated session and do not write entitlements.

The full drop region is 1.5 times the cabin bounds in both dimensions. The capture moves into the expanded edge, leaves it to restore the field sprite, then returns and drops. The shot fixture uses near, far, and left-side targets. It also checks that an arrow already in flight keeps its launch position if the tower is destroyed.

Judgment's walk uses source-right facing, based on the leading boot and shield across the eight authored walk frames. The normal and special clips retain their earlier source-left metadata. The normal swing still crosses the body in frames `04.webp` and `05.webp`. The forward read in those recovery poses remains a DOT artwork question.
