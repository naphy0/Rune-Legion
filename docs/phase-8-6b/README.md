# Phase 8.6B · Hidden Admin Panel

The panel works in the normal Windows and Android build. It edits your current local Rune Legion save. Open it only when you intend to use testing tools on that save.

## Set the code before exporting

1. On Windows, open **PowerShell** and paste the full block below. At the prompt, enter a unique secret phrase of at least 12 characters. The input is masked. PowerShell copies a salted verifier to the clipboard.
2. In your local source folder, open [game/admin/session.gd](../../game/admin/session.gd). Find **CODE_VERIFIER** near the top and paste the clipboard value **between its quotation marks**. Keep the original secret phrase private. The empty value in the public source gives nobody access.
3. Run the game in Godot to try the code. Export your Windows and Android builds from this configured source. If you change the verifier later, export the builds again.

```powershell
$secret = Read-Host "New Rune Legion code" -AsSecureString
$code = [System.Net.NetworkCredential]::new("", $secret).Password
if ($code.Length -lt 12 -or [Text.Encoding]::UTF8.GetByteCount($code) -gt 256) {
    throw "Use at least 12 characters and no more than 256 UTF-8 bytes."
}
$salt = New-Object byte[] 16
$rng = [Security.Cryptography.RandomNumberGenerator]::Create()
$rng.GetBytes($salt)
$derive = [Security.Cryptography.Rfc2898DeriveBytes]::new($code, $salt, 210000, [Security.Cryptography.HashAlgorithmName]::SHA256)
try {
    $saltHex = [BitConverter]::ToString($salt).Replace("-", "").ToLowerInvariant()
    $hashHex = [BitConverter]::ToString($derive.GetBytes(32)).Replace("-", "").ToLowerInvariant()
    Set-Clipboard -Value "${saltHex}:${hashHex}"
    Write-Host "Verifier copied. Paste it into CODE_VERIFIER."
} finally {
    $derive.Dispose()
    $rng.Dispose()
    $secret.Dispose()
    Remove-Variable code
}
```

## Open and share the panel

Open **Settings**, tap or click the **S** ten times in a row, enter your code and select **Unlock**. Share the configured game build and the phrase privately with trusted friends. Everyone running that build can unlock offline using the same code. Changes affect the current local save on each person's device.

Use **Minimize** to leave a movable Admin button. Tap it to reopen. **Minimize and Return to Game** returns to the active run. Select **Settings → Lock Admin Panel** when finished. Restarting also locks access and disables temporary cheats. Three incorrect attempts trigger a 15-second cooldown.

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

[Screenshots and walkthrough](evidence/) were captured in the running Godot app on Linux. The walkthrough uses a disposable test profile, a masked fixture code and a ring to show pointer input. Mouse and synthesized touchscreen events were tested. Native Windows and Android device checks remain to be run.
