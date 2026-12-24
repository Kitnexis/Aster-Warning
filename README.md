# Aster Warning

A simple warning system with its own window. Players can see their own warnings, staff can warn and manage everyone. Works on its own, with [Aster Admin](https://github.com/Kitnexis/Aster-Admin) or with ULX.

**Steam Workshop:** https://steamcommunity.com/sharedfiles/filedetails/?id=3862237027

## Install

**Workshop (easiest):** subscribe, or add it to your server's Workshop collection.

**Raw (from GitHub):**
1. Click **Code → Download ZIP** and unzip it.
2. Rename the folder to `astwarn` (lowercase, no spaces).
3. Put it in `garrysmod/addons/` on your server.
4. Restart the server.

Use either the Workshop version or this one, not both.

## Usage

- `!warns` (or `!warn`) in chat opens the window.
- Staff can warn straight from chat: `!warn <name> <reason>`
- Names with spaces go in quotes: `!warn "Big Bob" spamming`
- Server console: `astwarn <SteamID> <reason>`

## Features

- **Players see their own warnings**: who warned them, why and when.
- **Staff see everyone**: pick a player or search by SteamID, read their history, add or remove warnings.
- **Warnings expire**: choose after how many days a warning stops counting (or never).
- **Automatic steps**: for example kick at 3 warnings, ban for a day at 5, permanent ban at 7.
- **Saved reasons**: pick a reason from the ▼ list. Ready-made reasons for DarkRP, TTT and Sandbox.
- **Fair by rank**: staff can only warn players they may target, and cannot remove their own warnings.

## Permissions

Uses CAMI, so you set these in your admin mod (Aster, ULX and others):

| Permission | Does | Default |
|---|---|---|
| Aster Warning Warn | Give warnings and see everyone's | admin |
| Aster Warning Remove | Remove warnings | admin |
| Aster Warning Settings | Expire days and automatic steps | superadmin |
| Aster Warning Reasons | Edit the saved reasons (without Aster) | superadmin |

## With Aster Admin

- Settings move into the Aster menu (Settings → Warnings).
- Saved reasons are shared with Aster: reasons tagged "Warn" show up here.
- Warnings show in Aster's logs, and bans go through Aster's ban system.

## With ULX

Bans go through ULX, and ULX's kick reasons are added to the ▼ list.

## For developers

Server only:
- `AstWarn.Add(admin, steamID64, reason)` gives a warning (admin may be nil for console).
- Hook `AstWarn.Warned(steamID64, name, admin, reason, count)` runs after a warning.
- Hook `AstWarn.Removed(steamID64, id, admin)` runs after a warning is removed.

## Also by Kitnexis

- [Aster Admin](https://github.com/Kitnexis/Aster-Admin) – admin mod ([Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3862235406))
- [Aster Chat](https://github.com/Kitnexis/Aster-Chat) – custom chat box ([Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3862238008))

## License

You may use and change Aster Warning on your own servers, but not republish it. See [LICENSE](LICENSE). Official copies are only on this GitHub account and the Steam Workshop page above.

Bugs and ideas: open an issue. Please include any red console errors.
