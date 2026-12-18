# Development

## Project conventions

- Default branch: `main`.
- Treat `PawnSpecIcons.toc`, the runtime version and CHANGELOG.md as a coordinated version.
- Use small, descriptive commits. Update CHANGELOG.md whenever behavior changes.
- Keep Pawn installed and updated independently; never commit its source, assets or modified versions.
- Do not duplicate Pawn's scoring, slot comparisons, weapon restrictions or scale visibility rules.

## Integration reference

The supplied Pawn 2.14.12 archive targets WoW Forever interface 16001. Inspection identified these integration points:

| Runtime API | Purpose |
| --- | --- |
| `PawnShouldItemLinkHaveUpgradeArrow(link, true)` | Normal arrow eligibility, including level requirements; nil means defer/retry. |
| `PawnGetItemData(link)` | Retrieves Pawn's parsed item data. |
| `PawnIsItemAnUpgrade(item)` | Returns scale-specific upgrade records as its first result. |
| `PawnBags:RefreshAll()` | Candidate refresh hook after Pawn settings or gear changes. |

The upgrade records expose scale name, display name and upgrade percentage. The adapter returns original Lua tables containing just those fields. This is a runtime interface integration, not copied implementation code.

## Architecture and next steps

1. Confirm this scaffold loads in the WoW Forever client with the installed Pawn version.
2. Identify the actual inventory button implementation used by the client (default bags, combined bags or a third-party addon).
3. Observe existing bag refreshes using secure post-hooks where available; add independent, non-interactive icon regions. Keep Pawn's original green arrow intact by default.
4. Evaluate only eligible items. Use Pawn's budgeted arrow eligibility API and defer when it returns nil. Cache scale results by item link and invalidate the cache after equipment changes, scale edits and Pawn refreshes.
5. Associate exact scale identifiers with configurable specialization textures. Avoid inferring custom scale identities solely from their names.
6. Implement icon cleanup when slots empty, item links change, bags close or scale eligibility changes. Add configuration and test multiple scales.

Do not register as a third-party bag replacement unless a later design explicitly needs it: registration can disable Pawn's default bag integration.

## Testing

Run the pure adapter smoke test from the repository root using Lua 5.1:

```sh
lua5.1 tests/adapter_test.lua
```

The test uses mocked Pawn APIs. It does not substitute for in-game verification.

Before releasing the overlay feature, test with a single enabled scale, multiple scales, no eligible scales, empty slots, moves between slots, uncached items, items above player level, equipment swaps, scale visibility changes and reloads. Confirm that existing Pawn arrows still work and that mouse interaction is unchanged.

## Current limitations

v0.1.0 contains the manifest, a scale-data adapter and basic mock tests. It does not hook bag frames, render icons, assign specialization textures or provide a settings UI. The adapter assumes callers have already waited for Pawn initialization; a later integration must enforce readiness and frame budgeting. No live in-game compatibility has been verified yet.
