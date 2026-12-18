# Development

## Conventions

- Default branch: `main`. Use small, descriptive commits and update CHANGELOG.md as behavior changes.
- Keep the manifest, runtime version and changelog coordinated.
- Never commit Pawn's source, assets or modified versions. Do not duplicate its scoring, slot comparisons or scale visibility rules.
- Prefer secure post-hooks, private addon state and independent non-interactive visual regions.

## Integration reference

The supplied Pawn 2.14.12 archive targets interface 16001. Integration points:

| Runtime API | Purpose |
| --- | --- |
| `PawnIsReady()` | Wait until Pawn has initialized. |
| `PawnShouldItemLinkHaveUpgradeArrow(link, true)` | Gate eligible items, including level requirements; nil means defer. |
| `PawnGetItemData(link)` | Retrieve Pawn-parsed item data. |
| `PawnIsItemAnUpgrade(item)` | Read scale-specific upgrade records from its first return value. |
| `PawnBags:RefreshAll()` | Post-hook to invalidate the overlay cache. |
| `PawnBags:IsEnabled()` | Respect the original bag upgrade advisor setting. |
| `PawnGetAllScalesEx()` | Discover currently visible scale names for configuration. |
| `PawnCommon.Scales` | Read optional class, spec and icon metadata; never mutate it. |

Do not register as a third-party bag replacement: doing so can disable Pawn's default bag integration.

## Implementation

- `PawnSpecIcons.lua`: readiness, arrow eligibility and normalized upgrade records.
- `Icons.lua`: per-character configuration, exact scale identifiers, class/spec icon mapping, custom-name detection, labels and commands.
- `Bags.lua`: stock bag discovery, secure hooks, scheduling and independent overlay frames. No changes to the original item button fields, arrow or Pawn code.

The addon handles both legacy container frames and modern `EnumerateValidItems` frames. An event-driven scan coalesces bag refreshes, evaluates a maximum of four new unique links per pass, and retries unresolved items with a short delay. Least-recently-attempted links are evaluated first so pending items cannot starve other slots. Positive and negative results are cached until invalidated by a Pawn refresh or equipment/world/level changes; pending results are not cached. A bounded retry window prevents endless polling on permanently unresolved links. Duplicate links share evaluation results. Refresh invalidates scoring but does not immediately hide existing markers. While a link is pending, retain its existing overlay only in the same slot for the same hyperlink, bounded by the retry window and an eight-second stale limit. Confirmed negatives and changed or empty slots clear immediately; unchanged marker descriptors avoid resetting textures. Keep attempt order through repeated refreshes to prevent starvation. Marks are cleared in combat and recalculated on exit.

Markers default to 46% of the slot dimensions, with two at the bottom and the third at the top-right. A per-character size setting adjusts them between 30% and 48%; the layout clamps the two bottom markers to fit the slot. Each visible button owns up to three non-interactive marker regions via a private weak-key table. Empty, unsupported, moved or non-upgrade items hide the regions. Existing markers are reused.

Custom overrides are saved by exact Pawn scale identifier in `PawnSpecIconsDB`, separately per character. No assumption is made that the current spec equals every enabled Pawn scale.

## Testing

In the repository root with Lua 5.1:

```sh
luac5.1 -p PawnSpecIcons.lua Icons.lua Bags.lua tests/adapter_test.lua tests/bags_test.lua
lua5.1 tests/adapter_test.lua
lua5.1 tests/bags_test.lua
```

GitHub Actions runs these checks. Mock coverage includes readiness, level eligibility, multiple/duplicate scales, custom icon labels, hidden scales, legacy and modern buttons, identical links, empty slots, changed items, delayed item data, fairness, invalidation, combat, toggle/visibility and third-party bag suppression. The mock does not establish live frame/API compatibility.

### Live test checklist

1. Confirm `/psi status` shows version 0.2.2, Pawn ready, default bags.
2. Open bags containing a known Pawn upgrade; check green arrow and marker against the tooltip.
3. Enable two Pawn scales and verify that an item upgrading both shows two markers.
4. Move items between slots, change gear and change selected Pawn scales.
5. Test `/psi list`, `/psi label`, `/psi reset`, on/off, and reload.
6. Report screenshots and any Lua errors. Confirm no clicks are intercepted or native stack counts obscured.

## Follow-up

Initial in-game testing confirmed that indicators appear, but the original markers were too small. Validate the enlarged marker sizing and positions and any custom bag replacement in-game before declaring feature complete. Only consider hiding the original arrow after finding a non-conflicting implementation. A graphical scale settings panel can be built after the first live feedback.
