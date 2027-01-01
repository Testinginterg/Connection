# Install and use Connection 2.9.20

Connection adds street conversations, phone messages and outings in GTA VI free roam. Its phone app is called **Plenty of Flakes**. Play as **Jason** to use the 70 relationship topics and follow-up texts about shared moments.

This release uses offline simulations for automated checks. Live venue streaming, hand placement, item transfers and compatibility with other mods still need in-game verification.

## What you need

Install external dependencies separately, following each project's instructions. The paths below are relative to the game folder that contains your active VISE installation.

| Component | What it does |
| --- | --- |
| **[VISE](https://github.com/letilav0/VISE) with Luau and native support** | Check for `plugins/vise-luau.asi`. Runs `scripts/connection.luau`. Connection needs working native calls, events, input and script storage. |
| **Connection's own modules** | Keep the full set of `scripts/lib/connection_*.luau` files from this release together. The reader, original stories and opening variations come from `connection_texts.luau`, `connection_packs.luau` and `connection_variants.luau`. |
| **[Phone Kit](https://github.com/dazacode/phone-kit)** | Required for Plenty of Flakes. Check for `plugins/phone-kit.asi`, `scripts/phone_kit_runtime.luau` and Phone Kit's SDK files. Keep the UI Kit dependencies for your phone runtime, including `scripts/lib/ui_kit_draw.luau` where required. The app folder alone cannot run the phone host. |
| **NPC Director and World Nav** | Required for scheduled meetup actors. Check for `scripts/lib/npc_director.luau` and `scripts/lib/world_nav.luau`. Verify that your VISE build exposes `VISE::_CREATE_PED_TRACKED`, `VISE::_CREATE_RESULT` and `VISE::_CREATE_RELEASE`. |

### Optional features

- **Walking hand in hand** uses VISE to ask the game to pair the current companion with Jason. If that task is unavailable, Connection can use the game’s arm targets and live bone positions. Walking needs no new download or animation bridge.
- **Giving an item** requires game support for that item and recipient. With `scripts/lib/prompt_helpers.luau`, the game can show a prompt on the person. A controller and keyboard fallback is included.
- **Native list menus** use `scripts/lib/list_menu_helpers.luau` when available. Connection also has a street menu fallback.
- **Perpetuity Extended** can share resident identity and memory through compatible integration APIs. Connection maintains its own contact history. A partial or outdated integration can block an outing if it cannot confirm control of the actor.
- **Dance invitations** use a compatible Dance With Me provider and the Connection Dance bridge (`plugins/ConnectionDance.asi`). **Stationary paired animations**, including the **Hold hands** menu option, use a compatible OStimGTA installation, the Connection OStim bridge (`plugins/ConnectionOStim.asi`) and suitable scenes. Neither bridge is bundled. The public phone app ships with an empty scene catalog. A stock installation of an animation mod alone may lack the required events. An invitation can still be declined.
- **Player stats** work with the game data available through VISE. A compatible mod can optionally [supply additional body and focus measurements](2.9.13.md#optional-player-stats).
- **Outfit detection** uses read-only VISE calls and the included [clothing catalog](wardrobe-license.md). You can use it without installing another wardrobe mod.
- **Other mods** can cooperate through actor reservations and safety checks. Compatibility patches for Perpetuity Extended, NPC Director, Camp Life, Mobile Tuning Network and Panic Spread are separate and **not bundled**. Installing Connection alone leaves those mods unchanged.

Street small talk uses the game’s ambient speech. The separate model-specific voice catalog starts empty. A speech score is insufficient to verify that a particular NPC can play a line.

For [private memories and follow-ups](2.9.20.md), install matching versions of the scene provider and bridge with completion reporting. Older builds cannot supply the list of completed actions.

For automatic playback, see [Scene sequences](2.9.19.md). Preserve the matching provider, local Connection scene folder and phone index when updating.

The optional [OStim speed patch and INI setting](2.9.17.md#optional-ostim-playback-speed) let a compatible provider slow or speed up clips.

## Install or update

**Before upgrading**, keep a copy of your save. The [2.9.11 save notes](2.9.11.md#saves-and-rollback) explain when a large save needs the new reader and how to roll back.

1. End any active outing, close the game and back up the files you will replace. If present, also back up `scripts/.data/connection.json` and any linked mod saves. Keep the backups outside the active scripts folder.
2. Extract this release into a separate folder. If you wrote custom stories, back up your topic JSON and rebuild it against this release using the [author guide](CONVERSATIONS.md). Find the release’s `scripts` folder. Merge its contents into the game's existing `scripts` folder. Preserve unrelated files and directories. Replace the Connection files together when updating. If you have a custom scene catalog, preserve your own `scripts/phone_kit/apps/connection/library.js` and portrait directory.
3. Check the paths below. A second `scripts` directory or a repository name between the game folder and the files will prevent discovery.

   | File | Location |
   | --- | --- |
   | Main script | `scripts/connection.luau` |
   | Relationship save reader | `scripts/lib/connection_store.luau` |
   | Core and dialogue modules | `scripts/lib/connection_core.luau`, `scripts/lib/connection_texts.luau`, `scripts/lib/connection_packs.luau`, `scripts/lib/connection_variants.luau` |
   | Outfit, preferences and milestones | `scripts/lib/connection_appearance.luau`, `scripts/lib/connection_bonds.luau`, `scripts/lib/connection_progress.luau` |
   | Phone app | `scripts/phone_kit/apps/connection/app.json`, with `app.js`, `index.html` and the app assets alongside it |

4. Keep only one active copy of the main script. Start the game and enter free roam as Jason. The `[Connection] v2.9.20 ready.` line in `vise.log` marks script startup. Saved relationships load on the following ticks.
5. Open **Plenty of Flakes**. Check **Chats** for an existing contact or **Discover** on a new save. If the app says **Waiting for Connection…**, let the initial read finish. See [the startup log guide](2.9.15.md#check-the-startup-log) if no data arrives.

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

## Check a meetup

**Plans** distinguishes the booking from the actor and the player. **Scheduled** means the time window has yet to open. **Waiting at venue** means the game has confirmed the contact at the location. **Ready to join** means the player can start the outing. A waypoint by itself only identifies where to go.

A reservation holds the contact. The game still needs a clear spot for the actor. It tries nearby pedestrian locations, checks the ground around sidewalks and can widen the search to 14 metres from the venue. When the player is at the location, it can also check a point near the player within the 18-metre meetup area. Look for the companion marker, which can be a short walk from the original waypoint.

| Log entry | What it tells you |
| --- | --- |
| `pin search` | The last scan had no usable position. For example, `farSnap` means the game returned a spot too far away, `noFooting` means the ground could not be verified and `visible` means the spot was on screen. |
| `tracked proxy requested` | The game received a creation request. Wait for a confirmed actor before expecting the marker. |
| `tracked venue actor linked` | The verified actor is linked to the contact. |
| `automatic start` | The outing has begun. |

## Meet someone

**On the phone**, open **Discover**. Choose **Like** or **Pass**, or swipe right or left. Open a match in **Chats**. In **Messages**, read the opening line before selecting a topic. Short choices send immediately. Longer choices open a preview with **Go back** and **Send message**. Your available responses depend on the current exchange and can vary with the contact's interests and personality. Finish the topic or use its wrap-up option to move on.

**On foot**, put your weapon away and get within five metres of an eligible pedestrian. Hold **L2**, **LT** or the **right mouse button** to focus. Use the game's friendly greeting twice on the same person, allowing each spoken line to finish. After the second confirmed greeting, release the greeting button and wait for the menu. Choose **Talk** or **Exchange numbers** when offered.

To reopen the menu for someone you've greeted or matched with, focus on them and press **D-pad Right** or **G**. Follow the displayed prompts. The fallback menu uses D-pad Up/Down or the arrow keys to move, Cross/A or Enter to select, and Circle/B or Backspace to go back.

## Current outfit

1. Dress Jason in the game. Open **Plenty of Flakes → Settings → Current outfit**. Give the scan time to finish. The app shows the classified item count and a percentage for **Casual**, **Sporty**, **Smart** and **Street**.
2. Select **Review items** and choose a piece to see its eight-digit hash. Select a style to use it whenever Jason wears that piece. This changes how Connection scores the item and leaves the actual clothing alone.
3. Select **Reset to automatic** on a tagged piece to restore its original classification. Up to 128 custom item tags can be stored per player. Reset an old tag to free a slot.

Only equipped pieces count. An **Unclassified** piece contributes nothing until you tag it. If none of the pieces have a classification, an existing whole-outfit choice can still apply. You can choose a fallback or use **Clear fallback**. As soon as at least one piece has a style, the item mix takes precedence.

Go to **Chats → contact → Profile**. **Style fit** measures how well the outfit suits that person’s taste. **Attraction** shows how their overall preferences affect new positive relationship points. A rate of **1.20×** means five base points earn six in the same component, provided there’s room under the cap. Fractions carry forward separately for friendship, trust and attraction. A change of clothes cannot remove earned progress. See the [worked example](2.9.14.md#how-the-outfit-adds-up).

## Developer mode

1. Enter free roam as Jason. Finish any interaction, end or cancel your meetup and wait for the companion to leave. Connection needs a working save before it can switch modes.
2. Open **Plenty of Flakes → Settings → Developer mode → Turn on developer mode**. Choose **Test contacts** to jump to Chats. If you see **Find a test contact**, walk past civilians and like an eligible profile in Discover.
3. Choose a temporary contact and open **Plans**. Try **Plan hangout**, **Plan a drive** or **Ask out**. Test plans request a meetup now, preferably on a safe sidewalk near Jason. Check the pin and wait for the companion to arrive.
4. Meet on foot. Try the [companion controls](#companion-controls), including standing or walking hand in hand. Animation and dance providers, valid surroundings and agreement still matter. See [Optional features](#optional-features).
5. During a test date or hangout, stop within 2.5 metres on level ground. Open **Plans → Test invitations → Private invitation**. Close the phone within 20 seconds after acceptance. See [requirements](2.9.17.md#test-a-private-invitation) and [bridge diagnostics](2.9.18.md).
6. End the outing, wait for cleanup, then choose **Turn off developer mode** in Settings. Switching characters or reloading Connection also ends testing.

Test contacts start at 100% with a completed date and their preferences revealed. They have separate message histories. Connection keeps test changes to relationships, messages, memories and style tags out of the regular save and suppresses forwarding to the native phone and Perpetuity. Contact deletion and saved home edits are unavailable during testing. Actions still take place in the game world, so turning testing off cannot undo a physical item transfer or restore a vehicle’s position.

## Text a contact

Open **Chats → contact → Profile** to see their first impression, if recorded. A new relationship starts at **0–3%**. A score of 0 or 1 opens **Greetings**. A score of 2 or 3 opens **Get to Know**. An older contact keeps their history and current score, even if they have no first impression on file.

Return to **Messages** to chat. Jason has no hourly message limit. A one-second pause prevents a second send to the same person. During a story, wait for the answer before choosing your next line. **Waiting for a reply** and **Typing…** show that a turn is in progress.

The game schedules normal replies about **1.5–10 seconds** after sending. Frequent exchanges and mutual interest tend to speed up replies. Personality, time of day and a tense conversation can slow them down. After 30 seconds of silence, the pace of the last exchange stops affecting response time. Pauses and unavailable game time can postpone delivery.

## Make plans

Open **Chats → contact → Plans**. Hangouts and drives unlock at 15 points, selfies at 30 and **Ask out** at 55. Choose **Plan hangout**, **Plan a drive** or **Ask out**. Wait for a reply before travelling.

1. After acceptance, select **Set waypoint**. Only one companion can be active at a time. An eligible booking stays open until you arrive or cancel.
2. Travel toward the pin. Connection looks for a clear, navigable spot outside your view. It creates a temporary actor using the contact's model and leaves the original pedestrian in place. The outfit may differ without changing the saved profile.
3. Close the phone, get out of your vehicle and approach on foot. The outing starts automatically when you are within 18 metres of the pin and less than five metres from the companion, on the same level with clear sight.
4. Use **Plans** or the street menu to **Wait here**, **Come along**, **Stay together** or **Let them mingle** when available. Move within 25 metres before asking them to come along. A reunion enters Memory once you are back together. For a drive, take the driver's seat and stay parked with a free passenger seat while they board. Stop safely before ending the ride.
5. Choose **End hangout**, **End drive** or **End date** to finish. Use **Withdraw invitation** before the reply or **Cancel plan** after acceptance. For an eligible expired booking, **Resume meetup** keeps the same location.

## Companion controls

Start a hangout or date with your matched contact. The person must be your active companion. The confirmation in **Plans** matters even if a similar-looking pedestrian is standing nearby.

When an active companion falls behind, stop in a safe place on foot and put your weapon away. A calm companion may catch up from as far as 55 metres away. An explicit **Wait here** order still holds. See the [recovery limits and diagnostics](2.9.16.md#when-a-companion-falls-behind).

### Walk hand in hand

1. At **55 relationship points** or more, close the phone and any open menus. Put your weapon away and make sure neither of you is holding an item. If your companion is waiting, choose **Come along**. If they are exploring, choose **Stay together**.
2. Start within five metres on level ground. Release **L2 / LT**, then hold **R2 / RT** while they follow. Stay on a straight path so they have room to come alongside. Real contacts can decline. Temporary developer contacts skip the random refusal for walking and standing hand offers.
3. Keep walking at a similar pace. Give your companion room to line up. Sharp turns, crossing sides, stairs or drifting too far apart can break contact. Release **R2 / RT** to let go.

If your companion is still approaching, Connection guides them to your side. When you start close together, it tries the game’s follow-and-converse task. They keep their own appearance and profile. If their hands fail to meet, Connection can switch to guiding the two arms while your companion follows alongside. Skeletons, terrain and other mods can affect the result. Both people must move with their hands together to record **Walking hand in hand**.

### Give an item

Hold an item that the game allows Jason to hand over. Approach within about two metres on foot. Hold **L2 / LT** or the **right mouse button** to focus on your companion. Use **Give drink** or **Give item** as shown. When the Give hint appears, **D-pad Right** or **G** also works, even if another prompt hides the native one. If there is no lock-on, face your visible companion within two metres and on the same level. Targeting another actor cancels the offer. Release the action button before trying another item.

Your companion must have empty hands and the game must approve the interaction. A prop in the world, an item stored in a bag or an inventory entry alone cannot trigger it. Stay nearby for up to six seconds. Connection checks that Jason lost the item and that the same companion received it. An unconfirmed handover earns no memory credit.

### Hold hands while standing

Stop within 2.5 metres of each other, on level ground with clear sight. With a compatible scene available, use **Plans → Hold hands** or **Activities → Hold hands** in the street menu. This offer also requires 55 points and agreement. Close the phone to start the scene. Use **Cancel request** while waiting or **Let go** while it plays. With the phone closed, press **L3** or **G** during the scene to let go.

### Follow up in Messages

Each contact can retain up to six recent shared moments. Repeating the same action during one outing counts once. Finish the current chat branch, then open **Messages**. Up to two unused topics about recent events appear before the ordinary tier topics. Giving an item and going for a walk can lead to different questions. A brief greeting or meetup can fill in when there is no more specific event.

A contact can bring up a shared moment in their next eligible message. NPCs start new chats between 8 a.m. and 11 p.m. in game. Quiet periods, a pending answer, the relationship and recent mood still matter. A follow-up can arrive later. Opening the topic list leaves your choices intact.

### Invitations and memory

Finish the current conversation or choose **Wrap up** and wait for the reply before a private invitation. Private scene invitations use the one-second guard and give an immediate answer. These exchanges stay inside Connection. A pin repair updates Plans without replacing a pending conversation.

In **Memory**, completed conversations appear by title with the grade from the ending. A separate nearby dance entry means the companion danced on their own. Paired dance dialogue requires a confirmed shared dance.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Missing app or a page stuck on Connecting | Check the latest `vise.log` for a missing module or a Phone Kit registration error. Verify that the app folder is named `connection`, check other phone pages and restart after fixing the files. |
| **Connection unavailable** or **Could not update** | Select **Refresh** once in free roam. If that fails, [check the startup log](2.9.15.md#check-the-startup-log). A script that stopped while loading the save needs the updated game files too. Keep the save intact. |
| **No confirmation** after an action | Refresh and check the thread, Plans or contact list before repeating the action. The action may already have succeeded. Only the opening read retries automatically. |
| Empty Discover page | Walk around populated areas in free roam. Discovery samples nearby eligible pedestrians. |
| Outfit looks incomplete | Choose **Hide items** to resume automatic refresh. Wait for the next scan, then open **Review items**. Tag any unclassified piece. If the result stays empty, check `[Connection] wardrobe` in `vise.log` and use a fallback style. |
| Developer mode will not switch | Exit the active interaction, check Plans for an accepted booking and wait for companion cleanup. Resolve any save warning, then reopen Settings as Jason in free roam. |
| Avatars or initials instead of photos | These are built-in fallbacks. Captured portraits live under `scripts/vise_exports/connection/photos/`. The web app looks under its own `photos/live/` path. Preserve any existing mapping when updating. |
| No street menu | Close the phone, leave missions or combat, release the controls and focus again. The game must register speech for both greetings. |
| No new messages | Check for a pending answer, finish any older thread and resume free roam as Jason. If the game clock is unavailable, replies wait until it returns. Install the script, phone app and reader from the same release. |
| Contact hasn't arrived | Check **Plans** for a status message. Move closer, look away from the entrance and leave space for a pedestrian. Check the meetup dependencies and any actor-control integrations. If a creation result is uncertain, Connection avoids making another copy. |
| Plans says **Checking companion** | Stay close and close the phone. Connection checks that the same person can still follow. Another mod taking control can end the outing. |
| Companion reaches but hands stay apart | Walk more slowly on a clear, level stretch. Release the trigger, line up side by side and try again. During a stationary scene use **Let go** first. |
| **Hold hands** is unavailable in Plans | Read the hint beside it. Check the score, current activity, consent cooldown and OStimGTA scene support. The walking control is separate. |
| No **Give drink** or **Give item** prompt | Confirm the outing is active, focus on the intended person and try an item the game allows you to hand over. Both the native prompt and fallback need a valid item. |
| No **Shared moment** topic | Check that the interaction completed with this contact. Finish any active thread. A moment may have already started a conversation or been replaced by a more recent event. |
| Storage warning | Check **Settings**. If storage is nearly full, background discovery pauses. Back up the existing save before deciding whether to remove contacts. If writing failed, keep the game open while the mod retries. |
| Log says `save protected` | Exit and preserve the current save. Check storage access and the matching script version before trying again. Avoid deleting the file to clear the warning. |

### What to look for in the log

Search `vise.log` for `[Connection] touch` and `[Connection] moment`. A walking request means the companion is trying to line up. To confirm a shared walk, look for contact while both people move. A handoff request can still end with `handoff unconfirmed`. A `moment` line identifies an event that can later become a conversation. For a walk that breaks early, use the [2.9.12 in-game checks](2.9.12.md#in-game-checks). Remove personal details and identifiers before sharing excerpts.

## Roll back or uninstall

End the outing and close the game. Remove only files supplied by this release, using its file list as a guide. Preserve shared libraries, other phone apps, portrait mappings and `scripts/.data/`. To roll back, restore the previous Connection script, modules and phone app as a matching set. Keep a copy of the newest saves before restoring any older backup. Restoring an older save loses progress made since that backup.
