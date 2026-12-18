# Changelog

## 0.2.0 - 2026-12-18

- Add specialization markers to stock bag items for each visible Pawn scale that sees an upgrade.
- Use Pawn's readiness and budgeted arrow eligibility before reading scale-specific upgrades.
- Add Classic specialization textures, automatic custom-scale recognition and per-character icon/label overrides.
- Add /psi commands, refresh hooks, cached evaluation, bounded fair retries and stale-marker cleanup.
- Retain Pawn's original arrow; support item-level-only upgrades without displaying a misleading scale.
- Hide overlays in combat and disable them when a third-party bag replacement is registered.
- Expand mock regression coverage for configuration and bag lifecycle; add automated checks for both suites.

Initial in-game test build; live frame compatibility and appearance are not yet verified.

## 0.1.0 - 2026-12-18

- Initialize the independent PawnSpecIcons addon for WoW Forever (interface 16001).
- Declare Pawn as a required dependency.
- Add a scale-specific upgrade data adapter and mock smoke test.
- Document the intended inventory integration and test plan.
- Add the MIT licence.
