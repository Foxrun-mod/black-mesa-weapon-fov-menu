# Weapon FOV Menu for Black Mesa

Set your own viewmodel FOV for every weapon in Black Mesa, from 65 to 110, with a simple menu. Works with the base game and with weapon mods like MBWS.

Black Mesa removed the `viewmodel_fov` console command, so the way to change how close a weapon sits to the camera is to edit that weapon's script file. This tool does it for you.

**[Download Weapon FOV Menu 1.1.0 (.zip)](../../raw/main/download/WeaponFOV_Menu_1.1.0.zip)**

Older version: [1.0.1](../../raw/main/download/WeaponFOV_Menu_1.0.1.zip)

## Features

- A slider for each of the 14 weapons, plus a button to set them all at once
- Untick a weapon to keep its own FOV
- Reads the weapon scripts from your installed game and mods, and changes only the FOV (and the zoom of the .357 and crossbow, if the zoom fix is on), so a weapon mod's damage, sounds and tweaks stay intact
- Zoom fix that keeps the original .357 Magnum and crossbow zoom feel if you play at a game FOV above 90
- Remembers your choices
- One-click **Remove mod**

## Install

You need Black Mesa on Windows 10 or 11. Nothing else to install.

1. Extract the `WeaponFOV_Tool` folder into `Black Mesa\bms\`, for example `C:\Program Files (x86)\Steam\steamapps\common\Black Mesa\bms\WeaponFOV_Tool`.
2. Close Black Mesa.
3. Double-click `Weapon FOV Menu.bat`, set your sliders and press **Save & apply**.
4. Start the game.

If you extract it somewhere else, the menu looks for Black Mesa through Steam and asks you to pick the folder if it can't find it.

## Values to start from

These are the values I use. They were the highest I could go without clipping or floating hands.

| Weapon | FOV |
| --- | --- |
| Crowbar | 90 |
| Glock (both versions) | 90 |
| .357 Magnum | 90 |
| MP5 | 88 |
| Shotgun | 73 |
| Crossbow | 75 |
| Frag Grenades | 90 |
| Satchel Charges | 90 |
| Tripmines | 80 |
| RPG | 90 |
| Tau Cannon | 90 |
| Gluon Gun | 73 |
| Hivehand | 85 |
| Snarks | 90 |

**Don't want a menu?** [Tuned Weapon FOV](https://steamcommunity.com/sharedfiles/filedetails/?id=3861341175) on the Steam Workshop has these values built in, for the base game's weapons. Use one or the other: unsubscribe from it before using this menu, or it will override your values.

## Zoom fix for the crossbow and .357 Magnum

Black Mesa zooms to a fixed view, so if you raised your game FOV above 90, aiming zooms in much further than intended. For example, at 120 the crossbow zooms about 20 times instead of about 11.

The zoom fix brings back the original feel for your game FOV. It's the checkbox at the bottom of the menu, and it's on by default. The menu reads your FOV from your game settings, and you can correct the number if it's wrong. At 90 or below it changes nothing. If you change your game FOV later, open the menu and press **Save & apply** again.

**Mouse too slow while zoomed in?** That's a game setting: raise Zoom Acceleration in the mouse options (the default is 1.4).

## Using it with MBWS and other weapon mods

Black Mesa loads Steam Workshop subscriptions before anything in the `custom` folder, so a weapon mod you're subscribed to will override your FOVs. The menu shows a red warning when it finds one. To combine them:

1. Copy the mod's `.vpk` from `steamapps\workshop\content\362890\<id>\` into `Black Mesa\bms\custom\`.
2. Unsubscribe from it on the Workshop. It will no longer update by itself.
3. Open the menu and press **Save & apply** again.

**Weapon sounds muted afterwards?** Close the game, delete that mod's `.vpk.sound.cache` file in `bms\custom` (the small cache file, not the `.vpk`), and start the game. It rebuilds the cache.

## Notes

- A high weapon FOV can make the Magnum's iron sights and the crossbow scope look smaller when zoomed in. Lower their sliders if you don't like it.
- Restart the game after saving. Black Mesa only reads mods at startup.
- Press **Save & apply** again after you add, update or remove a weapon mod, or after a Black Mesa update.

## What it does to your PC

- Creates `bms\custom\000_WeaponFOV.vpk`, and `settings.json` in its own folder
- Doesn't change the game's own files or your other mods
- Doesn't go online or ask for administrator rights

It's a plain PowerShell script you can read: [`WeaponFOV.ps1`](WeaponFOV_Tool/WeaponFOV.ps1). The `.bat` starts it with `-ExecutionPolicy Bypass` because the script isn't signed, and Windows blocks unsigned scripts by default. Some antivirus tools flag scripts like this, even when they're harmless. If yours blocks the download, please open an issue with the name of the detection instead of turning your antivirus off.

## Changes

- **1.1.0:** added the zoom fix for the crossbow and .357 Magnum.
- **1.0.1:** the console window is no longer hidden, and added a note about the .357 Magnum zoom.

## Uninstall

Press **Remove mod** in the menu, then delete the `WeaponFOV_Tool` folder.

## Permissions and AI disclosure

Please ask before modifying or reusing these files, and don't re-upload them to other sites.

The code and this page were written by Claude (Anthropic's AI) at my direction. I came up with the mod and tested it in my own game.

Black Mesa is made by Crowbar Collective. This is an unofficial fan mod and includes no game files.
