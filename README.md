# Connection

**2.9.20 · GTA VI single-player · VISE Luau**

Meet someone in free roam, exchange numbers or swipe through **Plenty of Flakes**. Take a walk together, offer them a drink and see what they text you about later. The phone and street menus share the same contact and relationship history.

[Download the project ZIP](https://github.com/Testinginterg/Connection/archive/refs/heads/main.zip) · [Install or update](docs/INSTALL.md) · [Controls](docs/INSTALL.md#companion-controls) · [Write a conversation](docs/CONVERSATIONS.md) · [Writers’ references](docs/Connection-Dialogue-References.md)

## Remembering time together in 2.9.20

After a completed private invitation, check **Profile → Recent moments** to see what your contact remembers and how they felt. In **History → Follow-ups**, pick a memory to preview a message. The same person can bring it up later. See [requirements, scoring and limits](docs/2.9.20.md) and the [follow-up writing guide](authoring/Encounter-followups.md).

## Automatic scene sequences in 2.9.19

Open **Settings → Animation library** to find a scene by class, role, surface, pack or playback status. Details show the next stages and where the sequence ends. With the optional [path extension and a local library](docs/2.9.19.md), an accepted private invitation can play a compatible sequence once, then return control. Existing fixed social gestures keep their own timing.

## Private invitations in 2.9.18

Connection now waits for the native OStim bridge to reply when the initial event returns zero. It sends one invitation and checks the same request for up to 15 seconds. See [how to read the new log entries](docs/2.9.18.md).

## Outings in 2.9.17

**Ending a ride** releases the follower group before one safe passenger exit. **Developer mode** adds private invitations to Plans while your test companion is still with you. See the [release notes](docs/2.9.17.md) for the optional OStim speed setting and invitation logs.

**Walk slowly and hold R2 / RT** with both hands free and focus released. A trailing companion can now move alongside you. For an item, face your companion within two metres, hold **L2 / LT**, then press **D-pad Right** or **G** once when the Give hint appears. If a calm companion falls behind, they can try to catch up even beyond 25 metres.

See [controls, requirements and log checks](docs/2.9.16.md) for the difference between the walking control and the standing invitation.

## Phone startup fix

If **Plenty of Flakes** opens but cannot update, [install the current scripts and phone app together](docs/INSTALL.md#install-or-update). Keep your save. The game script now restores relationships across several ticks and looks up clothes as needed. The app can retry its first read twice. It never automatically resends a text or repeats a booking.

See [the startup log guide](docs/2.9.15.md#check-the-startup-log) if the problem continues, or [run the offline checks](docs/2.9.15.md#offline-tests).

## What your outfit changes

Open **Settings → Current outfit** to see how Jason’s clothes mix **Casual**, **Sporty**, **Smart** and **Street**. Choose **Review items** to check a garment or correct its style. Connection recognizes 12,412 clothing and accessory identifiers across 64 categories.

Open **Chats → contact → Profile** to see **Attraction**. A contact’s preferences, Jason’s current stats and his outfit affect how much you earn. At **1.20×**, five qualifying points become six. Changing clothes leaves previous points and first impressions intact.

Want to try an outing without building up a new relationship? Turn on [Developer mode](docs/INSTALL.md#developer-mode) in **Settings** and choose **Test contacts**. Temporary contacts start at 100%. Open **Plans** to arrange a hangout or date. Turn the mode off to return to your saved contacts.

See [the outfit scoring example from 2.9.14](docs/2.9.14.md#how-the-outfit-adds-up). Back up your save before updating. If you use an older build, review the [2.9.11 save and rollback notes](docs/2.9.11.md#saves-and-rollback).

## Texting and first impressions

Jason can text without an hourly limit. A one-second pause catches double taps. A lively exchange can bring a quicker reply, while a tense moment or a late night can slow things down. In a branching story, wait for the contact’s next line before choosing an answer.

Open **Chats → contact → Profile** to see a new contact’s **First impression**. Each person starts at 0–3% based on their preferences and the available information about Jason. Existing relationships keep their progress.

## First outing

1. Install [VISE](https://github.com/letilav0/VISE) with Luau and native support. Install [Phone Kit](https://github.com/dazacode/phone-kit) for the app. Scheduled meetups need NPC Director, World Nav and tracked actor support. Check the [dependency list](docs/INSTALL.md#what-you-need).
2. Close the game, back up your Connection files and save, then merge the entire `scripts` folder into the game folder. Update the script, libraries and phone app together. Keep other mods in place.
3. Enter free roam as Jason. Look for `[Connection] v2.9.20 ready.` in `vise.log`. Open **Plenty of Flakes → Discover**, or [greet someone twice](docs/INSTALL.md#meet-someone) on foot.
4. At 15 relationship points, open **Chats → contact → Plans** and arrange a hangout. After acceptance, set the waypoint. **Waiting at venue** means the contact is there. **Ready to join** means you can start. Close the phone and approach them on foot. See [Make plans](docs/INSTALL.md#make-plans).

## Try these with your companion

| Action | How to use it |
| --- | --- |
| Walk hand in hand | With both characters’ hands empty, walk beside your companion. Release focus and hold **R2 / RT**. Release to let go. A match, 55 relationship points and their agreement are required. |
| Give an item | Hold an eligible item, focus on your active companion with **L2 / LT** and use **Give drink** or **Give item**. You can also press **D-pad Right / G** once while the Give hint is up. The game must permit the handover. |
| Hold hands while standing | Stop together and choose **Hold hands** in Plans or Activities. This separate scene requires a compatible OStimGTA bridge and animation. |
| Talk about the outing | Return to **Messages** after the outing. Up to two available **Shared moment** topics appear ahead of your usual choices. Your contact can also bring one up first. |

See [Companion controls](docs/INSTALL.md#companion-controls) for positioning, safety checks and ways to end an interaction.

## Conversations in this release

- **70 branching topics** cover seven relationship tiers, from Greetings to Soulmates. Jason and the contact can both start an exchange. Each text can contain up to 255 characters.
- Each original topic combines five openings with ten follow-ups per personality. That gives **50 possible NPC opening messages per topic and personality**, or 17,500 combinations across five personalities. The branching choices are shared across the openings.
- **26 shared moment conversations** draw on up to six recent interactions per contact. They include 130 personality-specific openings. An earlier meetup, a dance or a ride can become the subject of a later text. Availability depends on what happened, the current mood and the thread already in progress.
- The [conversation guide](docs/CONVERSATIONS.md) explains where the stories, opener variations and shared moments live. Open [Studio.html](authoring/Studio.html) from the extracted folder to try a conversation offline. Python is only needed to build changes.

To read all 26 shared conversations and the 22 rules for referring back to earlier stories, open [Shared-moments.json](authoring/Shared-moments.json) or follow [Export the shared conversations](docs/CONVERSATIONS.md#export-the-shared-conversations).

## Changes since 2.9.6

| Preview | What changed |
| --- | --- |
| 2.9.7 | Personality-specific opening messages rotate. A new app match can break the ice after a quiet period. |
| 2.9.8 | Plans separates a booking from a confirmed arrival. The companion checks group membership again after interruptions, gives the player more walking room and pauses commands when ownership is uncertain. More replies refer to earlier milestones. |
| 2.9.9 | Eligible dates and hangouts gained a stationary handholding offer, with a way to cancel a request or let go. |
| 2.9.10 | Adds walking hand in hand, focused item handovers and text branches based on recent shared moments. |
| 2.9.11 | Fixes 13 issues covering saves, profile capacity, conversation history, companion cleanup and interaction controls. |
| 2.9.12 | Tries the native paired walk with the current companion and checks both characters’ movement before recording a shared walk. |
| 2.9.13 | Removes hourly sending limits, adapts replies to the conversation and gives each new contact a personal first impression. |
| 2.9.14 | Scores mixed outfits, adjusts future relationship gains for each contact and adds temporary test contacts in Settings. |
| [2.9.20](docs/2.9.20.md) | Private memories, learned preferences and branching phone follow-ups. |
| [2.9.19](docs/2.9.19.md) | Searchable playback categories and automatic, finite sequences for compatible local packs. |
| [2.9.18](docs/2.9.18.md) | Waits for a matching response when a native animation request reports zero. |
| [2.9.17](docs/2.9.17.md) | Prevents repeated exit commands, adds private invitation tests during outings and supports adjustable playback with an optional OStim source patch. |
| [2.9.16](docs/2.9.16.md) | Improves the walking approach, adds direct Give controls and lets separated companions catch up on foot. |
| [2.9.15](docs/2.9.15.md) | Splits save loading across ticks, scans the wardrobe without coroutines and retries the phone’s initial read if Connection is still starting. |

## Compatibility and reporting issues

The project includes Connection scripts, conversation data, the phone app and the offline author kit. Install external mods separately. Perpetuity Extended, Dance With Me and OStimGTA are optional. The optional provider source patches are in `integrations/ostim`. Animation bridges, provider binaries, scene collections, personal photos and saves are outside this package. See [optional features](docs/INSTALL.md#optional-features).

Offline checks can exercise conversation logic and simulated actor states. They cannot establish how a specific skeleton, venue, traffic situation or mod combination behaves in your game. If you report an issue, include the version, what you did, what Plans showed and the relevant redacted log lines. Keep saves, private messages and portraits out of public reports.

## Credits and licensing

Connection’s scripts and writing are available under the [MIT license](LICENSE). Files marked GPL-3.0-only in the optional [provider extension](integrations/ostim/paths) use [GPL version 3](integrations/ostim/paths/COPYING). See [Credits](docs/CREDITS.md) for map data and external projects, and [Clothing catalog attribution](docs/wardrobe-license.md) for garment identifiers and wardrobe references.
