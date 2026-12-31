# Changelog

## Unreleased (development only)

- Added Windows Lua 5.1 regression checks, a development handoff and a packaging checklist. No addon changes.

## 0.2.15 — 2026-12-31

- Added upgrade arrows, scale markers and tooltip details to Forever Dungeon Journal quest choices and guaranteed rewards. Skip quest objectives, starters and navigation buttons. Both tabs follow `/psi journal`.

## 0.2.14 — 2026-12-31

- Suppress journal markers and companion tooltip lines for an already equipped copy of a standalone Unique-Equipped item. Match item IDs across enchants. Leave ordinary duplicates, category limits and Pawn’s own tooltip alone.

## 0.2.13 — 2026-12-31

- Show a green arrow on every marked Forever Dungeon Journal item, including normal armor upgrades. Bag and quest arrow behavior is unchanged.
- Explain each marked scale in the journal tooltip using the row’s comparison result, including weapon sets and percentages when available.

## 0.2.12 — 2026-12-31

- Fixed a source of Forever Dungeon Journal flicker. Same-item rebuilds and temporary item data delays keep existing markers visible. Reassigned rows clear immediately.

## 0.2.11 — 2026-12-31

- Added optional scale and cross-weapon markers to Forever Dungeon Journal 4.0.3 loot rows, including compact mode. Use `/psi journal off` or `/psi journal on` per character.
- Clear reused rows, skip preview-only items and retry pending item links. Added mocked journal lifecycle and command tests.

## 0.2.10 — 2026-12-25

- Reuse confirmed native Pawn 2.14.12 stock bag arrow results instead of repeating its budgeted predicate. Wait for unresolved slots; guard the exact hyperlink and cache stamp. Leave unsupported versions, quest rewards and third-party bags on the original public API path.
- Preserve independent cross-weapon scoring, cache and stale-overlay guards. Regression tests cover pending, mismatched and confirmed arrow results. Live timing pending.

## 0.2.9 — 2026-12-25

- Process ready bag items over consecutive frames with a time/count budget; reserve delayed retries for unresolved data, and allow fresh UI requests to supersede slow retry timers.
- Show normal scale-upgrade icons as well as companion weapon-set upgrades on quest rewards, including the quest completion window. Retry late reward data/buttons and retain Pawn's own arrows.
- Regression coverage for scan batching, retry scheduling and quest reward behavior. Live testing pending.

## 0.2.8 — 2026-12-25

- Support EllesmereUI Bags through its public item-overlay callback when available, including secure-safe icon hosting and native Pawn arrow coexistence.
- Preserve stock behavior and suppress unsupported replacements; validate repainted slots and ignore bank/placeholder items.
- Report EllesmereUI API availability in `/psi status`; expand mock bag lifecycle coverage. Live validation pending.

## 0.2.7 — 2026-12-24

- Show cross-handed weapon upgrade arrows and specialization markers on quest reward choices and fixed rewards, before claiming them.
- Show cross-weapon percentage improvements (or best alternate set) on the hovered quest reward tooltip. Respect Pawn’s quest advisor and existing scale/weapon policies.
- Refresh/clear on quest display, inventory and settings changes, quest close and combat; retry unresolved reward data. Add mocked quest UI regression tests. Live testing pending.

## 0.2.6 — 2026-12-22

- Apply Paladin’s normal weapon-style preferences to recognized Holy and Protection (1H + off-hand) and Retribution (2H) scales, including imported scales without the stock restrictions. Never override a Pawn exclusion.
- Add per-character, per-scale cross-weapon preferences (/psi weaponstyle <number> auto|pawn|1h|2h), and report effective styles in /psi list.
- If the equipped weapon configuration is excluded for a scale, protect that scale’s best valid carried items rather than comparing against an inappropriate raw equipped score. Keep ties for best alternate gear; avoid protecting every inferior weapon.
- Preserve ordinary numeric comparisons when both styles are allowed, and invalidate alternate sets when the bag inventory changes.
- Regression coverage for both directions, custom Paladin scales, explicit preferences and independent Holy/Protection sets. Live testing pending.

## 0.2.5 — 2026-12-21

- Add reverse cross-weapon comparisons: while a two-handed weapon is equipped, evaluate each one-hand or shield/held-off-hand candidate with its best compatible carried partner for every visible Pawn scale.
- Mark both pieces of an improving set, including the existing LootAdvisor API protection. A main-hand may qualify alone; an off-hand requires a usable, positive-score main-hand. Respect level requirements and per-scale weapon restrictions.
- Share complete carried-bag snapshots and per-scale partner scores; invalidate pair-dependent results when bag contents, item data, equipment or Pawn settings change. Incomplete partner data defers evaluation.
- Cover the Restoration-versus-Enhancement example, cross-slot bag changes, ties, missing/over-level partners, and UI/API behavior. Live testing pending.

## 0.2.4 — 2026-12-21

- Show an independent native-style green up arrow for companion-only two-handed upgrades. Match the original bag icon’s artwork/position when available.
- Never show an extra companion arrow when Pawn’s native result already requests one or the stock icon is visible. Keep the original icon untouched.
- Reuse arrow regions and preserve existing refresh, stale-result, combat and slot cleanup behavior.
- Regression coverage for native item-level-only results, cached and pending updates, native visibility, and fallback layout. In-game appearance pending.

## 0.2.3 — 2026-12-21

- Optionally identify two-handed upgrades against the currently equipped one-hand and off-hand combination, using the sum of their unenchanted Pawn scores for each visible scale. Enabled per character by default; /psi weapons on/off.
- Respect Pawn’s per-scale two-handed restrictions, level eligibility and positive candidate scores; missing data defers evaluation. Native Pawn remains unchanged.
- Expose a versioned read-only comparison API and settings-change notifications for LootAdvisor.
- Regression coverage for comparisons, exclusions, empty/off-hand slots, incomplete scoring and toggle notifications. Live testing pending.

## 0.2.2

- Fix markers disappearing and reappearing during ordinary Pawn refreshes: retain confirmed indicators while the same item is re-evaluated.
- Clear markers immediately on changed or empty slots, confirmed non-upgrades, or disabled advisor; bound pending results to the retry window and eight seconds.
- Avoid redundant texture updates when the indicator is unchanged, and preserve evaluation fairness across repeated refreshes.
- Add regression tests for pending refreshes, replacement items and eventual cleanup.

## 0.2.1

- Enlarge markers to 46% of item slot size by default, after live feedback.
- Fit two large markers side by side along the bottom, with a third/overflow marker at the top-right.
- Add `/psi size 30–48` for per-character sizing and scale text labels with the marker size.
- Add layout and resize regression coverage.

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
