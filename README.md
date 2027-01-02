# Dragon’s Gate Core

Shared code and updates for Dragon’s Gate player automation in Mudlet 5.0 or newer.

## Install the full player suite

Paste this single line in your Dragon’s Gate player profile in Mudlet 5 or newer. Use a profile with GMCP turned on.

~~~lua
lua installPackage("https://github.com/wizzydizzy-ctrl/dragons-gate-core/releases/latest/download/DragonGateSuiteInstaller.mpackage")
~~~

The installer adds Core, Item Tools (getall, sellall and sellhunt), TheHunt, GrindShield, GrindTurning, GrindTarget, GrindDisarm, GrindQD, GrindSC, NightTrainAll and AutoLight. The HUD is separate. Each package is checked against its release size and SHA-256 checksum. Existing packages and settings are left in place.

Wait for the **Finished** message, then use `dgcore status` to check the list. If a download fails, paste the same line again. Use `dgcore update` for future updates. Installing leaves hunts, training and sales stopped. AutoLight defaults to automatic mode for races without night vision.

## Install only Core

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

Use an individual update command if you only want to update that package. The suite updates installed GitHub copies of TheHunt, GrindShield, GrindTurning, GrindTarget, GrindDisarm, GrindQD, GrindSC, NightTrainAll, AutoLight, and Item Tools, including upgrades from releases before Core. A session that supports pause and resume continues after the update. Updating TheHunt while it is stopped preserves the current character’s confirmed group roster and leaves the hunt stopped. NightTrainAll can update while stopped or waiting on a hidden character. Finish an active pickup, sale, or light change before updating its package.

## Shared behavior

Core provides gear replacement, class and spell rules, common inventory and HUD readers, status formatting, and command abbreviations. Individual scripts control their own combat, recovery thresholds, and training. Core recognizes Dragon stages with wing and color descriptions, including second-stage Drakes.

## Optional backpack storage

Run `dgcore update` and wait for the suite to finish. Open and carry all your backpacks, then use `grindturning backpack on` or `thehunt backpack on`. Each setting defaults to off per character. Keep item pickup on and bag breaking off.

Starting with the switch on or enabling it mid-run records equipped and loose gear and checks each backpack. Core saves the results and confirmed deposits in `DragonGateCoreData/hunt-backpacks-<character>.tsv` in the local Mudlet profile. Identical backpacks share protected item counts because their order can change. A partial check leaves earlier records intact and blocks SellHunt until a successful rescan. Restart with all backpacks open to retry.

`sellhunt preview` checks eligible deposits without moving anything. SellHunt verifies current contents and the game receipt before selling. SellAll leaves backpacks alone and has separate rules for loose gear.

## Monster and loot catalogs

TheHunt uses the shared monster names and target words in Core. Character and area restrictions still apply. Check the active source with `thehunt status`. Use `thehunt debug` to identify an unrecognized monster.

TheHunt, GrindTurning, GetAll, SellAll and SellHunt share item names, command-specific keywords and base costs in silver. A merchant’s payout can vary. If several items have the same description but different prices, the price stays unknown for value comparisons. Saved keyword history stays in your profile.

Run `dgcore update` to get the compatible versions together. After that, `dgcore update core` refreshes these catalogs on its own. Check catalog counts with `dgcore status`.

## Build

```sh
python3 build.py 0.1.0
```

Attach the Core package, the standalone installer, the suite installer and `manifest.json` to the corresponding GitHub release.
