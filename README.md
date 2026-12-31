# PawnSpecIcons

An independent World of Warcraft: Forever companion addon for [Pawn](https://www.curseforge.com/wow/addons/pawn). It marks bag items, quest rewards and Forever Dungeon Journal loot with icons for the visible Pawn scales they improve.

Version 0.2.15 extends Forever Dungeon Journal markers to quest choices and guaranteed rewards. PawnSpecIcons reuses confirmed stock bag arrows on Pawn 2.14.12 to reduce delays. Markers may appear while Pawn finishes scanning other slots. Quest rewards, EllesmereUI Bags and other Pawn versions use Pawn's public query.

## Installation

1. Install Pawn separately.
2. Clone this repository using GitHub Desktop into your game's `Interface/AddOns/PawnSpecIcons` folder.
3. Ensure `PawnSpecIcons.toc` is directly inside that folder (not another nested subfolder).
4. Enable Pawn and PawnSpecIcons, then reload the UI.

Target interface: `16001`. Reference Pawn version: 2.14.12.

## How it works

- A larger specialization icon appears along the lower-left edge of eligible inventory items, alongside the green upgrade arrow.
- Items that upgrade multiple visible scales show two large bottom markers; a third marker or overflow count appears in the top-right corner.
- Known scales use specialization artwork already available from the game. Custom scales with an unambiguous class-specific specialization name can be recognized automatically; others use a compact text label.
- Results refresh on bag changes, Pawn refreshes, equipment changes, level changes and combat exit. Existing markers remain visible while the same item is being rechecked; definite non-upgrades and moved or emptied slots clear them.
- Scale-specific results use Pawn's calculations. When wearing a one-handed weapon, a two-handed candidate can additionally earn a scale icon if its unenchanted Pawn score beats the sum of the equipped main-hand and off-hand scores. When wearing a two-hander, each one-handed weapon or shield/held off-hand in your carried bags is compared together with its best compatible partner on each scale. Both pieces can earn upgrade icons even if neither is individually superior. Only visible scales that permit the candidate weapon configuration are considered. If an equipped configuration is excluded for a scale, the companion instead identifies the best valid alternate weapon set in the bags for that scale. Recognized Paladin Holy/Protection scales default to one-hand/off-hand, and Retribution to two-handed, even for imported scales lacking Pawn’s stock restrictions. A companion-only upgrade displays an independent green arrow using the stock game artwork. If Pawn already shows an arrow, the companion does not display an extra one. Other item-level-only upgrades still have no scale icon.
- With Forever Dungeon Journal 4.0.3, visible boss loot and quest rewards (including “also receive” items) show scale markers. Hover a marked item to see the scale name, upgrade type and percentage when available. Journal checks use Pawn eligibility and your cross-weapon settings independently of the bag and quest advisors. When the same item ID is equipped and the tooltip confirms a standalone Unique-Equipped restriction, journal markers and PawnSpecIcons tooltip lines are suppressed. Pawn may still show its own estimate. Category limits are unchanged. Preview-only items are skipped. Uncached items wait for a live link. In-game verification is pending.
- Quest reward choices and fixed rewards show normal and cross-weapon upgrade markers; cross-weapon improvements also appear in the hovered reward tooltip; this follows Pawn’s quest advisor setting. The companion follows Pawn's bag-arrow setting. It leaves the original arrow and all Pawn settings untouched.

### Commands

Use `/psi` or `/pawnspecicons`.

| Command | Purpose |
| --- | --- |
| `/psi list` | List visible scales with their configuration numbers |
| `/psi icon 2 frost` | Give scale 2 a Frost icon (or use a numeric texture ID) |
| `/psi label 2 FR` | Give scale 2 a custom 1–3 character label |
| `/psi reset 2` | Restore automatic detection for that scale |
| `/psi on` / `/psi off` | Enable or disable companion overlays |
| `/psi size 46` | Set marker size to 30–48% of the item slot (default: 46%) |
| `/psi journal on` / `/psi journal off` | Toggle journal markers for this character (default on) |
| `/psi weapons on` / `/psi weapons off` | Toggle cross-weapon comparisons in both directions (default on) |
| `/psi weaponstyle 2 auto\|pawn\|1h\|2h` | Set scale 2’s companion weapon preference; auto detects Paladin spec, pawn follows Pawn, 1h/2h restricts that style |
| `/psi status` | Report the version, Pawn readiness and bag compatibility |

To completely exclude a scale from Pawn upgrade detection, open Pawn’s Scale tab, select that scale and uncheck **Show this scale in tooltips**. This also hides its tooltip score.

Scale numbers and effective companion weapon styles come from the current `/psi list`. Settings are saved by exact scale identifier, per character. Scales that share the same specialization can look identical; assign custom labels to distinguish them.

## Limitations

Reverse comparisons evaluate compatible one-hand + shield or held-off-hand combinations from carried bags only, not bank items or prospective dual-wield weapon pairs. A one-handed weapon can qualify without an off-hand; an off-hand requires a positive-scoring main-hand. When both weapon configurations are allowed, any candidate forming an improved set can be marked, not just the single highest-scoring pair. If the equipped configuration is disallowed, only highest-scoring items of the valid alternate configuration are protected (ties included). Companion restrictions affect cross-weapon comparisons, not Pawn’s original arrow/tooltip or same-configuration calculations; existing Pawn exclusions take priority. Pawn weights are estimates; they do not capture every weapon-specific effect, enchant or set bonus. Disabling visual overlays does not disable the comparison API used by LootAdvisor; use `/psi weapons off` for that.

Stock bags (legacy and modern/combined API shapes) and EllesmereUI Bags versions exposing `EUI_Bags.RegisterItemOverlayIcon` are supported. Other third-party bag replacements are not supported. EllesmereUI markers sit along the top edge to avoid its bottom-right upgrade arrow; carried bags only, not bank slots. Live testing of this bridge is pending. Overlays are hidden during combat to avoid changing bag frames. The original arrow is deliberately retained; there is no option to hide it yet. The in-game layout and texture availability must be validated on WoW Forever. Mocked regression tests are included.

## Independence and licence

PawnSpecIcons relies on Pawn's installed runtime. It does not distribute, patch or replace Pawn or its assets. Pawn is a separate project by Travis Spomer, under its own licence. The MIT licence in this repository applies only to original PawnSpecIcons code and documentation. This project is unofficial, and is not affiliated with Pawn or World of Warcraft: Forever.

See [DEVELOPMENT.md](DEVELOPMENT.md) for technical details and [CHANGELOG.md](CHANGELOG.md) for version history.
