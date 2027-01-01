# Install and use Connection 2.9.6

Connection adds street conversations, phone messages and outings in GTA VI free roam. Its phone app is called **Plenty of Flakes**. Play as **Jason** to use the 70 new conversation topics across seven relationship tiers.

This preview has been tested in an offline simulator. Live venue streaming, actor placement and compatibility with other mods still need in-game verification.

## What you need

Install external dependencies separately, following each project's instructions. The paths below are relative to the game folder that contains your active VISE installation.

| Component | What it does |
| --- | --- |
| **[VISE](https://github.com/letilav0/VISE) with Luau and native support** | Check for `plugins/vise-luau.asi`. Runs `scripts/connection.luau`. Connection needs working native calls, events, input and script storage. |
| **Connection's own modules** | Keep the full set of `scripts/lib/connection_*.luau` files from this release together. The 2.9.6 conversations come from `connection_packs.luau`. |
| **[Phone Kit](https://github.com/dazacode/phone-kit)** | Required for Plenty of Flakes. Check for `plugins/phone-kit.asi`, `scripts/phone_kit_runtime.luau` and Phone Kit's SDK files. Keep the UI Kit dependencies for your phone runtime, including `scripts/lib/ui_kit_draw.luau` where required. The app folder alone cannot run the phone host. |
| **NPC Director and World Nav** | Required for scheduled meetup actors. Check for `scripts/lib/npc_director.luau` and `scripts/lib/world_nav.luau`. Verify that your VISE build exposes `VISE::_CREATE_PED_TRACKED`, `VISE::_CREATE_RESULT` and `VISE::_CREATE_RELEASE`. |

### Optional features

- **Native list menus** use `scripts/lib/list_menu_helpers.luau` when available. Connection also has a street menu fallback.
- **Perpetuity Extended** can share resident identity and memory through compatible integration APIs. Connection maintains its own contact history. A partial or outdated integration can block an outing if it cannot confirm control of the actor.
- **Dance invitations** use a compatible Dance With Me provider and the Connection Dance bridge (`plugins/ConnectionDance.asi`). **Paired animations** use a compatible OStimGTA installation, the Connection OStim bridge (`plugins/ConnectionOStim.asi`) and suitable scenes. Neither bridge is bundled. The public phone app ships with an empty scene catalog. A stock installation of an animation mod alone may lack the required events. An invitation can still be declined.
- **Other mods** can cooperate through actor reservations and safety checks. Compatibility patches for Perpetuity Extended, NPC Director, Camp Life, Mobile Tuning Network and Panic Spread are separate and **not bundled**. Installing Connection alone leaves those mods unchanged.

Street small talk uses the game’s ambient speech. The separate model-specific voice catalog starts empty. A speech score is insufficient to verify that a particular NPC can play a line.

## Install or update

1. End any active outing, close the game and back up the files you will replace. If present, also back up `scripts/.data/connection.json` and any linked mod saves. Keep the backups outside the active scripts folder.
2. Extract the release and find its `scripts` folder. Merge its contents into the game's existing `scripts` folder. Preserve unrelated files and directories. Replace the Connection files together when updating. If you have a custom scene catalog, preserve your own `scripts/phone_kit/apps/connection/library.js` and portrait directory.
3. Check the paths below. A second `scripts` directory or a repository name between the game folder and the files will prevent discovery.

   | File | Location |
   | --- | --- |
   | Main script | `scripts/connection.luau` |
   | Core and dialogue modules | `scripts/lib/connection_core.luau`, `scripts/lib/connection_texts.luau`, `scripts/lib/connection_packs.luau` |
   | Phone app | `scripts/phone_kit/apps/connection/app.json`, with `index.html` and the app assets alongside it |

4. Start the game and enter free roam. Look for a `[Connection] v2.9.6` startup line in `vise.log`, then open **Plenty of Flakes** on the phone. Keep only one active copy of the main script.

### Optional portrait setup on Windows

The phone app can display captured photos through a directory junction. Skip this if you already have a working `photos/live` mapping, or if you prefer generated avatars. With the game closed, open PowerShell in the game folder containing `scripts`. The commands below create the folders and link only if the live directory is missing.

```powershell
$photos = 'scripts\phone_kit\apps\connection\photos'
$captures = 'scripts\vise_exports\connection\photos'
if (!(Test-Path 'scripts\phone_kit\apps\connection\app.json')) { throw 'Check the game directory first.' }
New-Item -ItemType Directory -Force -Path $photos, $captures | Out-Null
$live = Join-Path $photos 'live'
if (!(Test-Path -LiteralPath $live)) {
    New-Item -ItemType Junction -Path $live -Target (Resolve-Path $captures).Path
}
```

If a mapping already exists, leave it intact. No pictures are downloaded. Captures depend on the host and visibility of the target. Avoid sharing the photo directory with bug reports.

## Check the meetup patch

Look for `[Connection] meetup patch 2.9.6-p1 ready` in `vise.log`. The main script still reports `v2.9.6-preview`. If you are already running 2.9.6, back up and replace just `scripts/lib/connection_arrival.luau` with the game closed. Leave your saves and plan in place.

A reservation holds the contact. The game still needs a clear spot for the actor. It tries nearby pedestrian locations, checks the ground around sidewalks and can widen the search to 14 metres from the venue. When the player is at the location, it can also check a point near the player within the 18-metre meetup area. Look for the companion marker, which can be a short walk from the original waypoint.

| Log entry | What it tells you |
| --- | --- |
| `pin search` | The last scan had no usable position. For example, `farSnap` means the game returned a spot too far away, `noFooting` means the ground could not be verified and `visible` means the spot was on screen. |
| `tracked proxy requested` | The game received a creation request. Wait for a confirmed actor before expecting the marker. |
| `tracked venue actor linked` | The verified actor is linked to the contact. |
| `automatic start` | The outing has begun. |

## Meet someone

**On the phone**, open **Discover**. Choose **Like** or **Pass**, or swipe right or left. Open a match in **Chats**. In **Messages**, read the opening line before selecting a topic. Short choices send immediately. Longer choices open a preview with **Go back** and **Send message**. Replies take time. Your available responses depend on the current exchange and can vary with the contact's interests and personality. Finish the topic or use its wrap-up option to move on.

**On foot**, put your weapon away and get within five metres of an eligible pedestrian. Hold **L2**, **LT** or the **right mouse button** to focus. Use the game's friendly greeting twice on the same person, allowing each spoken line to finish. After the second confirmed greeting, release the greeting button and wait for the menu. Choose **Talk** or **Exchange numbers** when offered.

To reopen the menu for someone you've greeted or matched with, focus on them and press **D-pad Right** or **G**. Follow the displayed prompts. The fallback menu uses D-pad Up/Down or the arrow keys to move, Cross/A or Enter to select, and Circle/B or Backspace to go back.

## Make plans

Open **Chats → contact → Plans**. Hangouts and drives unlock at 15 points, selfies at 30 and **Ask out** at 55. Choose **Plan hangout**, **Plan a drive** or **Ask out**. Wait for a reply before travelling.

1. After acceptance, select **Set waypoint**. Only one companion can be active at a time. An eligible booking stays open until you arrive or cancel.
2. Travel toward the pin. Connection looks for a clear, navigable spot outside your view. It creates a temporary actor using the contact's model and leaves the original pedestrian in place. The outfit may differ without changing the saved profile.
3. Close the phone, get out of your vehicle and approach on foot. The outing starts automatically when you are within 18 metres of the pin and less than five metres from the companion, on the same level with clear sight.
4. Use **Plans** or the street menu to **Wait here**, **Come along**, **Stay together** or **Let them mingle** when available. For a drive, take the driver's seat and stay parked with a free passenger seat while they board. Stop safely before ending the ride.
5. Choose **End hangout**, **End drive** or **End date** to finish. Use **Withdraw invitation** before the reply or **Cancel plan** after acceptance. For an eligible expired booking, **Resume meetup** keeps the same location.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Missing app or a page stuck on Connecting | Check the latest `vise.log` for a missing module or a Phone Kit registration error. Verify that the app folder is named `connection`, check other phone pages and restart after fixing the files. |
| Empty Discover page | Walk around populated areas in free roam. Discovery samples nearby eligible pedestrians. |
| Avatars or initials instead of photos | These are built-in fallbacks. Captured portraits live under `scripts/vise_exports/connection/photos/`. The web app looks under its own `photos/live/` path. Preserve any existing mapping when updating. |
| No street menu | Close the phone, leave missions or combat, release the controls and focus again. The game must register speech for both greetings. |
| No new messages | Check for a pending reply, cooldown or the 50-text limit per contact per in-game hour. Finish any older conversation first. Check the active protagonist and the installed conversation module. |
| Contact hasn't arrived | Check **Plans** for a status message. Move closer, look away from the entrance and leave space for a pedestrian. Check the meetup dependencies and any actor-control integrations. If a creation result is uncertain, Connection avoids making another copy. |
| Log says `save protected` | Exit and preserve the current save. Check storage access and the matching script version before trying again. Avoid deleting the file to clear the warning. |

## Roll back or uninstall

End the outing and close the game. Remove only files supplied by this release, using its file list as a guide. Preserve shared libraries, other phone apps, portrait mappings and `scripts/.data/`. To roll back, restore the previous Connection script, modules and phone app as a matching set. Keep a copy of the newest saves before restoring any older backup. Restoring an older save loses progress made since that backup.
