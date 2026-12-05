# Phase 8.6B.2 verification

Rendered in Godot 4.7.2 on Linux at 1920×1080. Screenshots use a temporary test profile.

- [Quick Actions and the adjacent ON switch](v2-quick-actions.png)
- [Settings and Premium Entitlement Override](v2-settings.png)
- [Framed item sections](items.png)
- [Expanded Tactical Skill list](v2-shop-dropdown.png)
- [Expanded Rune Core list](v2-cores-dropdown.png)
- [Wave 2 speed lock with Admin authenticated and Premium Override active](v2-fresh-speed.png)

The focused Admin fixture passed headless and rendered. It checked ten-tap entry, direct authentication, cooldown, a single Minimize action, preserved combat pause, removed actions, names and textures for all 111 item entries, search and previews, grants, backup and restore, the speed gate and reset preservation of genuine Premium. The existing speed and shop smoke test passed, including Stage 5 settlement and speed multipliers. A fresh process also confirmed lock on restart.

Input verification used mouse and synthesized touch where supported. Native Android and Windows builds were not exercised.
