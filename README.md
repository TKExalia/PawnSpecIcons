# PawnSpecIcons

An independent World of Warcraft: Forever companion addon for [Pawn](https://www.curseforge.com/wow/addons/pawn). It shows which of your visible Pawn scales consider a bag item an upgrade.

**Status:** v0.2.2 fixes unnecessary marker flicker during Pawn refreshes.

## Installation

1. Install Pawn separately.
2. Clone this repository using GitHub Desktop into your game's `Interface/AddOns/PawnSpecIcons` folder.
3. Ensure `PawnSpecIcons.toc` is directly inside that folder (not another nested subfolder).
4. Enable Pawn and PawnSpecIcons, then reload the UI.

Target interface: `16001`. Reference Pawn version: 2.14.12.

## How it works

- A larger specialization icon appears along the lower-left edge of eligible inventory items, alongside Pawn's unmodified green arrow.
- Items that upgrade multiple visible scales show two large bottom markers; a third marker or overflow count appears in the top-right corner.
- Known scales use specialization artwork already available from the game. Custom scales with an unambiguous class-specific specialization name can be recognized automatically; others use a compact text label.
- Results refresh on bag changes, Pawn refreshes, equipment changes, level changes and combat exit. Existing markers remain visible while the same item is being rechecked; definite non-upgrades and moved or emptied slots clear them.
- Scale-specific results use Pawn's calculations. Item-level-only upgrades retain the original Pawn arrow but have no scale marker.
- The companion follows Pawn's bag-arrow setting. It leaves the original arrow and all Pawn settings untouched.

### Commands

| Command | Purpose |
| --- | --- |
| `/psi list` | List visible scales with their configuration numbers |
| `/psi icon 2 frost` | Give scale 2 a Frost icon (or use a numeric texture ID) |
| `/psi label 2 FR` | Give scale 2 a custom 1–3 character label |
| `/psi reset 2` | Restore automatic detection for that scale |
| `/psi on` / `/psi off` | Enable or disable companion overlays |
| `/psi size 46` | Set marker size to 30–48% of the item slot (default: 46%) |
| `/psi status` | Report the version, Pawn readiness and bag compatibility |

To completely exclude a scale from Pawn upgrade detection, open Pawn’s Scale tab, select that scale and uncheck **Show this scale in tooltips**. This also hides its tooltip score.

Scale numbers come from the current `/psi list`. Settings are saved by exact scale identifier, per character. Scales that share the same specialization can look identical; assign custom labels to distinguish them.

## Limitations

Stock bags (legacy and modern/combined API shapes) are implemented; third-party bag replacements are not supported. Overlays are hidden during combat to avoid changing bag frames. The original arrow is deliberately retained; there is no option to hide it yet. The in-game layout and texture availability must be validated on WoW Forever. Mocked regression tests are included.

## Independence and licence

PawnSpecIcons relies on Pawn's installed runtime. It does not distribute, patch or replace Pawn or its assets. Pawn is a separate project by Travis Spomer, under its own licence. The MIT licence in this repository applies only to original PawnSpecIcons code and documentation. This project is unofficial, and is not affiliated with Pawn or World of Warcraft: Forever.

See [DEVELOPMENT.md](DEVELOPMENT.md) for technical details and [CHANGELOG.md](CHANGELOG.md) for version history.
