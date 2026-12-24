Weapon FOV Menu for Black Mesa - version 1.1.0
==============================================

Install
-------
1. Extract the WeaponFOV_Tool folder into "Black Mesa\bms", so you have
   Black Mesa\bms\WeaponFOV_Tool\Weapon FOV Menu.bat
   (In Steam: right-click Black Mesa > Manage > Browse local files, open "bms".)
2. Close Black Mesa.
3. Double-click "Weapon FOV Menu.bat".
4. Tick a weapon and drag its slider (65-110), or use "Apply to all weapons".
5. Press "Save & apply", then start the game.

Unticked weapons keep their own FOV. Your choices are saved for next time.
If the folder is somewhere else, the menu looks for Black Mesa through Steam and
asks you to pick the folder if it can't find it.

Using it with MBWS and other weapon mods
----------------------------------------
The menu starts from the weapon scripts you have installed, so a weapon mod's own
changes are kept. The mod has to be in bms\custom, though: the game loads Workshop
subscriptions first, so a subscribed weapon mod overrides your FOVs. The menu shows
a red warning when it finds one. To fix it:

1. Copy the mod's .vpk from steamapps\workshop\content\362890\<id> to
   Black Mesa\bms\custom.
2. Unsubscribe from it on the Workshop. (It will no longer update by itself.)
3. Open the menu again and press "Save & apply".

Weapon sounds muted after moving a mod to custom? Close the game, delete that mod's
".vpk.sound.cache" file in bms\custom (the small cache file, NOT the .vpk), and
start the game. It rebuilds the cache.

Press "Save & apply" again whenever you add, update or remove a weapon mod, or
after a Black Mesa update.

Zoom fix for the crossbow and .357 Magnum
-----------------------------------------
Black Mesa zooms to a fixed view, so if you raised your game FOV above 90, aiming
zooms in much further than intended. The zoom fix, on by default, brings back the
original zoom feel for your game FOV. The menu reads that FOV from your game
settings, and you can correct the number if it's wrong. At 90 or below it changes
nothing. If you change your game FOV later, press "Save & apply" again.

Is the mouse too slow while zoomed in? That is a game setting, not this mod: raise
"Zoom Acceleration" in the mouse options (the default is 1.4).

Notes
-----
- A high weapon FOV can make the Magnum's iron sights and the crossbow scope look
  smaller when zoomed in. Lower their sliders if you don't like it.
- A small console window stays open behind the menu. It closes with the menu.
- The Glock slider also covers the second Glock script the game ships.

What it changes
---------------
It creates bms\custom\000_WeaponFOV.vpk, and settings.json in this folder.
It doesn't change the game's own files or your other mods, and doesn't go online.

Uninstall
---------
Press "Remove mod" in the menu, then delete the WeaponFOV_Tool folder.

Changes in 1.1.0
----------------
- Added the zoom fix for the crossbow and .357 Magnum.

Changes in 1.0.1
----------------
- The console window is no longer hidden.
- Added the .357 Magnum zoom note.
