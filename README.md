# PawnSpecIcons

An independent World of Warcraft: Forever companion addon for [Pawn](https://www.curseforge.com/wow/addons/pawn), intended to identify the Pawn scales for which an inventory item is an upgrade.

**Status:** v0.1.0 is a development foundation, not a feature-complete release. It loads alongside Pawn and provides a small adapter for reading scale-specific upgrade results. Inventory overlays and settings are not implemented yet.

## Installation

1. Install Pawn separately in WoW Forever.
2. Clone this repository into your game's `Interface/AddOns/PawnSpecIcons` directory using GitHub Desktop or Git.
3. Ensure `PawnSpecIcons.toc` is directly inside that folder, not inside a second nested directory.
4. Enable Pawn and PawnSpecIcons in the in-game AddOns list, then reload the UI.

Target interface: `16001`. The reference Pawn version is 2.14.12.

## Planned features

- Show a small specialization or custom scale indicator beside Pawn's green inventory upgrade arrow.
- Show multiple indicators for upgrades across multiple enabled scales.
- Refresh indicators when gear, bag contents or Pawn scales change.
- Support custom scale indicators and an optional original-arrow visibility setting.

## Independence and licence

PawnSpecIcons depends on Pawn's installed runtime and does not distribute, patch or replace Pawn. No Pawn source code or assets are included. Pawn's calculations remain authoritative.

Pawn is a separate project by Travis Spomer, under its own licence. The MIT licence in this repository applies only to original PawnSpecIcons code and documentation. This project is unofficial and is not affiliated with Pawn or World of Warcraft: Forever.

See [DEVELOPMENT.md](DEVELOPMENT.md) for technical details and [CHANGELOG.md](CHANGELOG.md) for version history.
