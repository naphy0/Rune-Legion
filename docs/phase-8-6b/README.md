# Phase 8.6B · Hidden Admin Panel

The panel works in the normal Windows and Android build. It edits your current local Rune Legion save. Open it only when you intend to use testing tools on that save.

## Set up your private access code

1. Extract the source ZIP and open the folder named **docs**, then **phase-8-6b**. Double-click **create-access-file.html**. It opens locally in your browser and works offline. You can also save the [setup page](create-access-file.html) and open the downloaded file.
2. Enter your own unique phrase of at least 12 characters twice, then select **Create and download access file**. Keep the downloaded **rune-legion-admin.json** private. It contains the salt and password verifier. The actual code stays in the browser form during setup.
3. Open Rune Legion **Settings**. Click or tap the **S** in the heading ten times in a row. The access dialog opens on the tenth tap.
4. Choose **Import access file** once, confirm the file selection, and then enter your code and choose **Unlock**. If a device's file picker cannot open Downloads, copy the access file to a local folder the picker can open. The import button is shown on devices without a valid access file.
5. Use **Minimize** to leave a floating Admin button. Drag it along the screen edges to move it. Tap it to reopen the panel. **Minimize and Return to Game** returns you to the active run. Use **Settings → Lock Admin Panel** when you finish. Restarting also locks access and disables temporary cheats.

Each friend can use the **same game build**. Privately send the access file to each trusted friend, then share the code separately. They import the file on their device and unlock it with the same code. Each person's actions apply to their own save. To change the code, generate a new file in step 2 and replace the old access file in the game's local user-data folder before restarting. On Windows the default folder is **%APPDATA%\Godot\app_userdata\RUNE LEGION**. On Android, access to the folder depends on the device’s file manager.

Access is intentionally local. The file uses PBKDF2-HMAC-SHA256 with 210,000 iterations and a random salt. The app checks the password offline, masks entry, and pauses attempts for 15 seconds after three failures. Anyone able to modify their own game files or provision an unconfigured installation controls that installation. Sharing the access file and code grants the recipient full panel access on their device.

## Live save and test controls

- **Quick Actions** grants resources, restores lives and HP, settles a victory, enables free spins, and selects combat speed.
- **Characters** filters all seven classes and 28 evolutions by name and class, displays the selected portrait, and supports summoning, rarity and Absorb LV edits, removing allies, forcing existing evolutions, and ranked imprints. Jester still uses two slots. Extra recruits go into normal overflow.
- **Resources** shows current amounts, with presets and custom Add or Set. Gold, Essence and Lives require preparation. Crystals are permanent profile currency. Set actions require confirmation.
- **Battle** shows preparation and live-battle actions separately. Use unlocked maps or unlock a selection on **Progression** first. Stage jumps within a run can only move forward. Spawn existing enemies and bosses during battle, defeat selected targets, or force a normal victory settlement. Test flags apply only while unlocked.
- **Progression** unlocks map access without recording a clear, grants existing research, unlocks or grants Tactical Skills and Rune Cores, and previews Premium locally. Research benefits are frozen at the start of each run. Granted Tactical ranks do not create recyclable Essence. Crystal and battle settlements still use the existing save model.
- **Settings** provides manual backup, backup restoration, cheat cleanup and locking. The game keeps a separate snapshot before the first Admin-assisted progression change. Restoring asks first and keeps a copy of the preceding save. This is a rollback of local progression. Genuine Premium entitlement stays with the current profile.

The old F12 entry, visible Developer button, F8 fixture menu, separate testing screen, sandbox run/profile/battle models, developer build flag path and Admin animation/audio preview tools have been removed. Slot fixtures used by regression tests now live in the test code. Old developer save files are left on disk. Normal Stage 5 ×2 and permanent Premium ×3 requirements still apply outside the unlocked session.

## Manual verification

- Start locked. Check that F12 and F8 have no Admin action. Tap nine times, leave Settings, reopen it, then tap ten times.
- Try three incorrect codes, check the cooldown, then unlock using the correct code. On a touch device, check that one tap counts once.
- Open all six tabs. Summon an evolution and a Jester, test overflow, edit an ally and check their saved portrait, rarity and level.
- Back up, change Gold and Crystals, unlock one map, then restore. Verify the backed-up values return and legitimate Premium access remains.
- Open during a battle and watch it pause. Spawn an enemy, minimize and drag the button. Tap the button to reopen. Verify a manually paused battle stays paused after minimizing.
- Turn on a temporary cheat, lock, and check that it is off. Restart and verify there is no floating button and the code is required again.

## Rendered verification

[Screenshots and walkthrough](evidence/) were captured in the running Godot app on Linux. The walkthrough uses a disposable test profile, a masked fixture code and a ring to show pointer input. Mouse and synthesized touchscreen events were tested. Native Windows and Android device checks remain to be run, including the Android system file picker.
