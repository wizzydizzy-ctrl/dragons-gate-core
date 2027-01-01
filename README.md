# Dragon’s Gate Core

Shared code and updates for Dragon’s Gate player automation in Mudlet 5.0 or newer.

## Install

Paste this line into the Mudlet command bar in your player profile.

```lua
lua installPackage("https://github.com/wizzydizzy-ctrl/dragons-gate-core/releases/latest/download/DragonGateCoreInstaller.mpackage")
```

## Commands

- `dgcore status` shows versions and whether the installed automations are running.
- `dgcore check` checks Core and installed automation packages for releases.
- `dgcore update` updates Core and the installed automation packages in order.
- `dgcore update core` updates Core alone.
- `dgcore rollback` restores the previously saved Core release.

Use an individual update command if you only want to update that package. The suite updates installed GitHub copies of TheHunt, GrindShield, GrindTurning, GrindTarget, GrindDisarm, GrindQD, GrindSC, NightTrainAll, AutoLight, and Item Tools, including upgrades from releases before Core. A session that supports pause and resume continues after the update. NightTrainAll can update while stopped or waiting on a hidden character. Finish an active pickup, sale, or light change before updating its package.

## Shared behavior

Core provides gear replacement, class and spell rules, common inventory and HUD readers, status formatting, and command abbreviations. Individual scripts control their own combat, recovery thresholds, and training. Item Tools owns the loot keywords and values. Use `getall update` for a catalog-only update.

## Build

```sh
python3 build.py 0.1.0
```

Attach both packages and `manifest.json` to the corresponding GitHub release.
