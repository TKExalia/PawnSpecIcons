# Development

## Current status

- **Baseline** v0.2.15, Forever interface 16001, Pawn 2.14.12. Only this Pawn version can reuse stock bag arrow results. Require a matching cache stamp and exact link. Wait on pending slots. Journal rows, quests and supported fallback paths use the public predicate.
- **Verified locally** Windows Lua 5.1 syntax for eight files, adapter, bag, quest and journal mocks, ZIP integrity and TOC contents. Journal mocks reproduced the missing quest panel and now cover choices, delayed additional rewards, scrolling and tab changes. Journal integration targets the installed 4.0.3 layout.
- **Outstanding** Client verification remains open. Next, verify Elementalist’s Guard on the journal Quests tab, check Band of Crimson Light equipped and unequipped and confirm the reported journal flicker is gone in both layouts (step 9), then time a cold full stock bag and gear swap with Pawn alone, then with overlays off/on and LootAdvisor 0.1.6. Check for delayed or duplicate arrows. Continue with the [live checklist](#live-test-checklist).
- **Deferred** Graphical scale settings and optional native arrow hiding. Preserve Pawn's arrow unless a safe approach is agreed.
- **Resolved in code** Missing companion arrows (0.2.4), Paladin alternate-set selection (0.2.6), normal quest markers (0.2.9) and redundant stock queries (0.2.10). See [release history](CHANGELOG.md) and [archived implementation notes](docs/DEVELOPMENT-archive.md) for details.

## Conventions

- Default branch: `main`. Use small, descriptive commits and update CHANGELOG.md as behavior changes.
- Keep the manifest, runtime version and changelog coordinated.
- Never commit Pawn's source, assets or modified versions. Use its scoring and scale visibility APIs; the explicitly requested cross-handed weapon comparisons are independent.
- Prefer secure post-hooks, private addon state and independent non-interactive visual regions.

## Integration reference

Reference runtime is Pawn 2.14.12 on interface 16001.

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

The addon handles both legacy container frames and modern `EnumerateValidItems` frames. An event-driven scan coalesces bag refreshes, evaluates up to 24 unique links per frame (with a 3 ms scoring budget, or eight links without the profiler), and retries unresolved items with a short delay. Unattempted work continues on the next frame instead of waiting for the retry interval. Least-recently-attempted links are evaluated first so pending items cannot starve other slots. Positive and negative results are cached until invalidated by a Pawn refresh or equipment/world/level changes; pending results are not cached. A bounded retry window prevents endless polling on permanently unresolved links. Duplicate links share evaluation results. Refresh invalidates scoring but does not immediately hide existing markers. While a link is pending, retain its existing overlay only in the same slot for the same hyperlink, bounded by the retry window and an eight-second stale limit. Confirmed negatives and changed or empty slots clear immediately; unchanged marker descriptors avoid resetting textures. Keep attempt order through repeated refreshes to prevent starvation. Marks are cleared in combat and recalculated on exit.

Markers default to 46% of the slot dimensions, with two at the bottom and the third at the top-right. A per-character size setting adjusts them between 30% and 48%; the layout clamps the two bottom markers to fit the slot. Each visible button owns up to three non-interactive marker regions via a private weak-key table. Empty, unsupported, moved or non-upgrade items hide the regions. Existing markers are reused.

Custom overrides are saved by exact Pawn scale identifier in `PawnSpecIconsDB`, separately per character. No assumption is made that the current spec equals every enabled Pawn scale.

- `Journal.lua` watches the optional loot and quest detail scroll frames and post-hooks the final content height update. It shares the quest renderer with a separate overlay pool.
- `QuestRewards.lua` handles reward choices, fixed rewards, delayed turn-in data and cross-weapon tooltip text. Respect Pawn's quest advisor.
- Preserve `PawnSpecIconsAPI` v1 for LootAdvisor. `GetCrossWeaponUpgrades(link)` returns nil while pending and an empty array for a definite negative. Use Pawn's unenchanted scores and invalidate partner-dependent results when bag contents change.

## Windows regression tests

Use PowerShell at the repository root with 64-bit CPython 3.13 and pip. First setup requires PyPI or a cached wheel. Replace `py -3.13` with the full interpreter path if needed.

```powershell
$venv = Join-Path $HOME 'AppData\Local\PawnSpecIcons-tests-py313'
py -3.13 -m venv $venv
& "$venv\Scripts\python.exe" -m pip install --only-binary=:all: lupa==2.6
```

In each new shell run

```powershell
$venv = Join-Path $HOME 'AppData\Local\PawnSpecIcons-tests-py313'
& "$venv\Scripts\python.exe" tools/run_tests.py
$LASTEXITCODE
```

Require exit 0 and the PASS line. The runner reads [Test](.github/workflows/test.yml), checks coverage of root and test Lua files, compiles with Lua 5.1 loadfile and runs each suite in a fresh Lua state. Keep the workflow's single-line commands and runner in sync. CI uses native binaries on Ubuntu.

## CI commands

In the repository root with Lua 5.1:

```sh
luac5.1 -p PawnSpecIcons.lua Icons.lua Bags.lua QuestRewards.lua Journal.lua tests/adapter_test.lua tests/bags_test.lua tests/quest_test.lua
lua5.1 tests/adapter_test.lua
lua5.1 tests/bags_test.lua
lua5.1 tests/quest_test.lua
```

GitHub Actions runs these checks. Mock coverage includes readiness, level eligibility, multiple/duplicate scales, custom icon labels, hidden scales, legacy and modern buttons, identical links, empty slots, changed items, delayed item data, fairness, invalidation, combat, toggle/visibility and third-party bag suppression. The mock does not establish live frame/API compatibility.

### Live test checklist

1. Confirm `/psi status` shows version 0.2.15, Pawn ready, default bags.
2. Open bags containing a known Pawn upgrade; check green arrow and marker against the tooltip.
3. Enable two Pawn scales and verify that an item upgrading both shows two markers.
4. Move items between slots, change gear and change selected Pawn scales.
5. Test `/psi list`, `/psi label`, `/psi reset`, on/off, and reload.
6. Report screenshots and any Lua errors. Confirm no clicks are intercepted or native stack counts obscured.

7. Check marker size, artwork and combat clearing. Compare 2H against 1H plus shield in both directions, remove a partner and toggle `/psi weapons`. Verify Paladin scale preferences and LootAdvisor updates.
8. Check normal and cross-weapon rewards on quest turn-in, including tooltip deduplication. Repeat bag checks with EllesmereUI Bags, verifying API detection, reused slots and bank exclusion.

9. With Forever Dungeon Journal 4.0.3, compare visible multi-scale and cross-weapon loot with Pawn. On the Quests tab compare choices and additional rewards (Elementalist’s Guard, 280696) with Pawn, scroll and switch quests. Wear Band of Crimson Light in either ring slot and verify no companion arrow, scale icon or tooltip line. Unequip and recheck eligibility. Check Dog Training Gloves and Illusionary Rod for an arrow and matching tooltip scale when marked. Watch for blinking while stationary and during repeated same-item refreshes. Scroll, switch bosses, filter, toggle compact mode and check delayed links, combat, clicks and tooltips. Verify `/psi journal off` survives reload without affecting bags or quests, then restore it and test with the journal absent.

## Packaging

The workflow tests only. For a local distribution check from a committed tree run

```powershell
git archive --format=zip --prefix=PawnSpecIcons/ -o PawnSpecIcons.zip HEAD PawnSpecIcons.toc PawnSpecIcons.lua Icons.lua Bags.lua QuestRewards.lua Journal.lua LICENSE
tar -tf PawnSpecIcons.zip
```

Verify one PawnSpecIcons folder with the TOC, every file it loads and LICENSE. Keep the list synchronized with the manifest. Exclude Pawn, tests and tools. Install the extracted folder under Interface/AddOns.
