# Connection

**2.9.6 preview · Meetup patch p1 · GTA VI single-player · VISE Luau**

Meet someone on the street, exchange numbers or find a match in **Plenty of Flakes**. A contact can start a conversation, remember a detail from an earlier exchange and make plans with you. The phone and street menus share the same contact and relationship history.

[Download the project ZIP](https://github.com/Testinginterg/Connection/archive/refs/heads/main.zip) · [Installation and troubleshooting](docs/INSTALL.md) · [Controls and first meetup](docs/INSTALL.md#meet-someone) · [Write a conversation](docs/CONVERSATIONS.md) · [Writers’ references](docs/Connection-Dialogue-References.md)

## Meetup fix for 2.9.6

If a contact never appears near a shop, install the latest `scripts/lib/connection_arrival.luau`. On a complete 2.9.6 installation this is the only changed runtime file. The new search can place your contact on a clear, level sidewalk near an entrance when the ordinary path points too far away. An existing reservation can resume without sending another invitation.

## Start playing

1. Install [VISE](https://github.com/letilav0/VISE) with its Luau and native support. Install [Phone Kit](https://github.com/dazacode/phone-kit) for the phone app. Scheduled meetups also need **NPC Director**, **World Nav** and tracked actor support. See the [dependency checklist](docs/INSTALL.md#what-you-need) before copying files.
2. With the game closed, back up any existing Connection files and saves. Merge only this project's `scripts` directory into the game folder. Keep the other mods in place.
3. Start free roam as Jason. Check `vise.log` for `[Connection] v2.9.6-preview ready.` Open **Plenty of Flakes → Discover**, or focus on an eligible pedestrian and greet them twice.
4. In **Chats → contact → Plans**, arrange a hangout. Wait for acceptance, set the waypoint, then close the phone and approach on foot. See [Make plans](docs/INSTALL.md#make-plans) for arrival conditions, how to resume an old plan and how to end an outing.

## What's in this preview

- **70 branching topics** across seven relationship tiers, from Greetings to Soulmates. Both Jason and the contact can start exchanges. Messages can be up to 255 characters.
- **Persistent contacts** with personality, interests, relationship changes, conversation history and callbacks to earlier milestones.
- **Meetup actors** for eligible contacts. The mod can create a temporary actor with the contact's model near the agreed location, without moving the original pedestrian. Story, mission and protected characters have additional restrictions. The outfit can differ.
- **An offline editor** with a playable example, editable JSON and a validator. No Python installation is needed for normal gameplay.

The public build includes Connection's scripts and phone assets. Other mod packages, local compatibility patches, dance and animation bridges, scene inventories, portraits and saves are excluded. Perpetuity Extended, Dance With Me and OStimGTA are optional. See [optional features](docs/INSTALL.md#optional-features) for what those integrations require.

Offline tests cover dialogue paths, saved state and simulated meetup behavior. Live actor placement, traffic, passenger behavior and cooperation with other mods can vary by installation. When reporting a problem, include the version, the action you took and the relevant redacted log lines. Keep saves, personal message history and photos private.

## Write a conversation

Open [Studio.html](authoring/Studio.html) **from the extracted folder** in your browser. Try the sample from either side, choose a path and export a JSON file. Follow the [author guide](docs/CONVERSATIONS.md) to add the example as topic 71 or write your own.

To check the original kit with Python 3.10 or later, run these commands from the project root.

```powershell
py authoring/build.py --check
py authoring/test_build.py
```

## Credits and licensing

Connection's original code and writing are available under the [MIT license](LICENSE). See [Credits](docs/CREDITS.md) for map data attribution and external projects.
