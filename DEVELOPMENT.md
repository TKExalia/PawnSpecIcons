# Development

## Conventions

- Default branch: `main`. Use small, descriptive commits and update CHANGELOG.md as behavior changes.
- Keep the manifest, runtime version and changelog coordinated.
- Never commit Pawn's source, assets or modified versions. Use its scoring and scale visibility APIs; the explicitly requested cross-handed weapon comparisons are independent.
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

The addon handles both legacy container frames and modern `EnumerateValidItems` frames. An event-driven scan coalesces bag refreshes, evaluates up to 24 unique links per frame (with a 3 ms scoring budget, or eight links without the profiler), and retries unresolved items with a short delay. Unattempted work continues on the next frame instead of waiting for the retry interval. Least-recently-attempted links are evaluated first so pending items cannot starve other slots. Positive and negative results are cached until invalidated by a Pawn refresh or equipment/world/level changes; pending results are not cached. A bounded retry window prevents endless polling on permanently unresolved links. Duplicate links share evaluation results. Refresh invalidates scoring but does not immediately hide existing markers. While a link is pending, retain its existing overlay only in the same slot for the same hyperlink, bounded by the retry window and an eight-second stale limit. Confirmed negatives and changed or empty slots clear immediately; unchanged marker descriptors avoid resetting textures. Keep attempt order through repeated refreshes to prevent starvation. Marks are cleared in combat and recalculated on exit.

Markers default to 46% of the slot dimensions, with two at the bottom and the third at the top-right. A per-character size setting adjusts them between 30% and 48%; the layout clamps the two bottom markers to fit the slot. Each visible button owns up to three non-interactive marker regions via a private weak-key table. Empty, unsupported, moved or non-upgrade items hide the regions. Existing markers are reused.

Custom overrides are saved by exact Pawn scale identifier in `PawnSpecIconsDB`, separately per character. No assumption is made that the current spec equals every enabled Pawn scale.

## Testing

In the repository root with Lua 5.1:

```sh
luac5.1 -p PawnSpecIcons.lua Icons.lua Bags.lua QuestRewards.lua tests/adapter_test.lua tests/bags_test.lua tests/quest_test.lua
lua5.1 tests/adapter_test.lua
lua5.1 tests/bags_test.lua
lua5.1 tests/quest_test.lua
```

GitHub Actions runs these checks. Mock coverage includes readiness, level eligibility, multiple/duplicate scales, custom icon labels, hidden scales, legacy and modern buttons, identical links, empty slots, changed items, delayed item data, fairness, invalidation, combat, toggle/visibility and third-party bag suppression. The mock does not establish live frame/API compatibility.

### Live test checklist

1. Confirm `/psi status` shows version 0.2.10, Pawn ready, default bags.
2. Open bags containing a known Pawn upgrade; check green arrow and marker against the tooltip.
3. Enable two Pawn scales and verify that an item upgrading both shows two markers.
4. Move items between slots, change gear and change selected Pawn scales.
5. Test `/psi list`, `/psi label`, `/psi reset`, on/off, and reload.
6. Report screenshots and any Lua errors. Confirm no clicks are intercepted or native stack counts obscured.

## v0.2.3 compatibility extension

Pawn removed the global both-weapon-types option and suppresses cross-handedness native upgrades. Use PawnGetSingleValueFromItem's second (unenchanted) return rather than implementing stat calculations. For a 2H candidate and an equipped 1H, sum the currently equipped main-hand and off-hand scores (empty off-hand = zero); compare strictly greater. Evaluate each visible scale and consult PawnGetShowUpgradesForWeapons(name, 2). Check required level before scoring and reject zero-score/unusable candidates. Missing metadata/scores defer; the existing bounded scans handle retries. This original version only supported the forward comparison; v0.2.5 adds the reverse direction.

PawnSpecIconsAPI.version = 1; GetCrossWeaponUpgrades(link) returns a fresh scale result array (empty = definite no; nil = pending). RegisterForUpdates(callback) subscribes to changes in the per-character crossWeapons setting. Normal Pawn refreshes and equipment changes are still handled by each consumer. The comparison is on by default, independent of overlay visibility. No changes to Pawn's arrow, tooltips, configuration or data.

Live test: with 1H/shield equipped, compare the candidate 2H's raw weight scores against both equipped items for a visible scale allowing 2H. A higher combined value displays the companion spec icon and independent green arrow when the Pawn arrow is absent. Check a weaker two-hander, switch weapons, toggle /psi weapons off/on, and confirm both PawnSpecIcons and LootAdvisor 0.1.4 update. Verify /psi status and screenshot before treating this as client-validated.

## v0.2.4 companion arrow

Live feedback confirmed companion 2H spec markers appear but lacked the up arrow. Keep native eligibility in the result array as companionArrow only when Pawn’s arrow predicate was false and an independent upgrade was found. Bags.lua renders a separate non-interactive texture, reading the native UpgradeIcon atlas/texture and geometry where present; otherwise use the stock bags-greenarrow atlas at the top-left. Native visibility is checked on cache hits and while retained results are pending. Never write to the stock arrow, and reuse the companion texture with unchanged layout. The integration API remains version 1, so LootAdvisor does not need updating.

Live check: compare an ordinary native upgrade with a 2H companion-only upgrade, verify both have a single green arrow, then move, equip or remove the item and toggle /psi weapons off/on. Confirm no duplicate icons or flicker.

## v0.2.5 reverse weapon sets

With a 2H main-hand equipped, classify a candidate as 1H/main-hand or shield/held-off-hand. For each visible scale that permits 1H upgrades (PawnGetShowUpgradesForWeapons(name, 1)), compare the candidate's positive unenchanted score plus the highest-scoring opposite-role eligible carried item against the equipped 2H score. An off-hand requires a positive-score main-hand; a main-hand can qualify alone. Strictly greater means upgrade. This evaluates each candidate, so both members of a better pair receive the scale marker and companion arrow. No prospective dual-wield sets or bank partners are included.

Use carried container indices 0..NUM_BAG_SLOTS (4 fallback). Read item links and level requirements from the client; incomplete eligible partner metadata or scores defer instead of encouraging disposal. Cache a complete bag snapshot and best partner values per scale/role. Explicitly invalidate on bag content or item-data events; return a bagDependent flag on reverse results including confirmed negatives, so stationary slots re-evaluate when a partner is removed/received. Native positive results and ordinary slot caches remain unaffected by mere bag moves. Clear pair cache on gear, level, Pawn refresh and explicit configuration changes. Existing version-1 public API returns the same array semantics and LootAdvisor 0.1.4 already consumes it and invalidates on BAG_UPDATE_DELAYED.

Live check: equip a two-handed axe for Enhancement while carrying a one-handed healing weapon and shield (can be in separate bags). Enable Restoration as a visible scale that permits 1H upgrades. The two items should show the Restoration icon and green arrow, with no LootAdvisor disposal markers if the pair beats the axe for that scale. Remove the shield and recheck the stationary main-hand. Switch back to the 1H/shield and verify the forward comparison continues working. Verify no flicker or client errors.

## v0.2.6 weapon policy and alternate sets

Live feedback showed a two-hander marked for Protection while a sword/shield was equipped. Pawn's stock Classic/Forever templates set Holy and Protection to hide 2H upgrades and Retribution to hide 1H upgrades; custom/imported scales may lack these exclusions. Apply the same preferences only to unambiguously recognized Paladin scales (provider class/spec metadata preferred, otherwise whole-word spec name/alias on Paladin). Never override a native Pawn exclusion. Other classes default to Pawn's policy. Per-character exact-scale weaponStyles settings support auto, pawn, 1h or 2h; /psi list reports the effective style. Notify LootAdvisor subscribers and invalidate companion caches upon changes.

When the equipped weapon configuration is excluded by effective policy, do not use its raw score as a baseline. Select the highest positive-scoring eligible carried item(s) per valid role for each visible scale: best 2H, or best 1H and best positive shield/frill when a positive main-hand exists. Ties protect all tied choices. Do not mark inferior alternatives simply because the current configuration is invalid. These results have no numerical percent, and both positive and negative results depend on bag contents. Keep original comparison when both configurations are permitted. The existing version-1 API remains compatible with LootAdvisor 0.1.4.

Live check: sword/shield equipped on Paladin with Holy, Protection and Retribution scales visible (including imported scales), inspect a 2H that formerly showed Protection; only Ret may qualify. Equip 2H and verify best Holy/Prot 1H and off-hands remain protected. Confirm /psi list reports 1h, 1h, 2h for those recognized scales. If names cannot be inferred, set the specific scale's weaponstyle explicitly. Pawn's own native comparator is unchanged.

## v0.2.7 quest rewards

QuestRewards.lua adds an independent post-hook for QuestInfo_Display (reward templates only), resolves reward hyperlinks using the client’s quest item APIs or a private tooltip fallback, and annotates cross-weapon upgrades with a separate non-interactive icon overlay. Choice indices precede fixed rewards. GameTooltip quest-item post-hooks add cross-weapon improvement text, deduplicated until the tooltip clears. Honor Pawn’s quest upgrade advisor, companion settings and combat safety. Reuse the same scoring API and policies as bags; refresh on inventory/settings changes and clear on quest close or non-reward display. Mock tests check both reward sources, delayed data, reused buttons, tooltip deduplication and disable/close status. Live check: open the Earthen Echo reward screen on a Shaman with a one-hand and shield, verify Healer’s Staff shows Restoration if its weighted score exceeds the equipped pair, and inspect its reward tooltip.

## v0.2.8 EllesmereUI bridge

EllesmereUI replaces the default bag buttons and registers itself as Pawn's third-party bag advisor; the stock-only scanner previously suppressed all overlays. Its published overlay API (observed in the EllesmereUI 9.3.8 5.4.8 port) accepts `EUI_Bags.RegisterItemOverlayIcon(name, callback)` with `callback(button, data)` where data contains bag, slot and itemLink. Register at login or late addon load, and only retain copied slot identity. Do not copy upstream addon implementation. Do not set fields or hook click handlers on the secure EUI item button. Parent companion overlays to `button._textOverlay`, validate the current link against the callback identity, and reuse the existing budgeted scanner/cache. Ignore bank/placeholder slots. Render primary markers at the top to leave EUI's bottom-right Pawn arrow undisturbed. Preserve stock bag scanning only when Pawn has no third-party registration. Unknown bag replacements remain unsupported. Registering the overlay does not replace Pawn's advisor. `/psi status` reports whether EUI's overlay API was found. Tests cover late registration, transient/reused paint data, stale links, hidden/placeholder/bank slots, icon host sizing, companion arrows and toggling. The exact installed Forever version needs live validation; if it lacks the public API, obtain its Bags module source before implementing a fallback.

## Follow-up

Initial in-game testing confirmed that indicators appear, but the original markers were too small. Validate the enlarged marker sizing and positions and any custom bag replacement in-game before declaring feature complete. Only consider hiding the original arrow after finding a non-conflicting implementation. A graphical scale settings panel can be built after the first live feedback.

## v0.2.9 latency and quest turn-in

Budget ready bag evaluations by elapsed profiling time (3 ms, max 24; fallback eight) and continue remaining ready work on the next frame. Nil results back off for 120 ms, and slow retry timers can be superseded by immediate UI requests. Preserve Pawn's own budget throttle, fair ordering, cache invalidation and stale-overlay safety; a single expensive evaluation can exceed the target. Quest rewards now use the same normalized evaluation as bag items (native plus optional cross-weapon), independently of the weapon toggle for normal upgrades. A QUEST_COMPLETE fallback and bounded retries for missing buttons/counts support delayed turn-in data. Only companion-only upgrades draw an extra arrow; never modify Pawn's quest advisor. Live check opening a large bag cold/after a gear change, and completing a quest with an ordinary armor upgrade plus a cross-weapon candidate. Actual latency depends on Pawn and client data.

## v0.2.10 native arrow result reuse

Pawn 2.14.12 has one budgeted arrow predicate shared by native bags and consumers. Its 8.33 ms allowance per 250 ms can be exhausted by duplicate companion calls. For that verified version only, read the stock button's published-in-instance cache stamp, exact checked hyperlink and UpgradeIcon visibility (never write them). Pending or mismatched slots wait for Pawn's own processing rather than re-querying. A ready duplicate link can supply the result for other slots. Pass confirmed true/false into the existing scale evaluator; cross-weapon checks are unchanged. If Pawn's bag advisor is disabled, another bag addon owns the advisor, the version differs, or the native icon is absent, retain the previous public-query path where applicable. Quest reward evaluation remains unchanged. This is intentionally version-gated because the fields are implementation details, not a stable API. Verify with a cold full stock bag, /psi off/on and LootAdvisor 0.1.6; compare native arrow latency with companion addons disabled. No changes to Pawn or its throttle.
