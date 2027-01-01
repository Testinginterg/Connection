# Write a conversation for Connection 2.9.20

For an encounter-based conversation, start with the [follow-up writing guide](../authoring/Encounter-followups.md) and its [editable JSON](../authoring/Encounter-followups.json). Run that compiler after the standard builder if you change both.

You can edit the 70 included conversations or add your own. **Studio.html** lets you write both sides and try the replies offline. A small Python tool checks the whole collection and builds the two game files. You decide when to install them.

Read the [writer’s reference guide](Connection-Dialogue-References.md) for seven sources, branching examples and a checklist for consistent voices and memories.

## Where the conversations live

| What you want to change | Source in this release |
| --- | --- |
| The 70 branching stories, titles, choices and default openings | [authoring/Topics](../authoring/Topics). Each JSON file represents one story. The builder turns these files into [connection_packs.luau](../scripts/lib/connection_packs.luau). |
| The rotating NPC openings for the original stories | [connection_variants.luau](../scripts/lib/connection_variants.luau). Each original story has five openings and ten continuations per personality. |
| Replies about earlier milestones and outings | [connection_texts.luau](../scripts/lib/connection_texts.luau). The reader checks the contact’s history and includes the shared moment conversations. |

The seven tiers are **Greetings**, **Get to Know**, **Friendly**, **Flirty**, **Relationship**, **In Love** and **Soulmates**. Each ships with ten topics. The five contact personalities are outgoing, reserved, competitive, creative and relaxed.

A new contact can start in **Greetings** at 0–1% or **Get to Know** at 2–3%. Write openers in either tier that work without a previous chat. Use a memory callback when a line depends on something the contact has actually experienced.

Write the contact’s reaction to an ending without promising a fixed number of points. [Attraction](2.9.14.md#what-attraction-changes) adjusts qualifying positive gains when the reply arrives. It leaves the memory grade and authored ending intact. [Developer mode](INSTALL.md#developer-mode) starts contacts at 100%, so use Studio’s preview partner to check lower tiers.

The game schedules one pending story reply at a time. It sets the pace from the recent exchange, the selected response and the contact’s mood. A warm answer can arrive quickly. Let the next turn make sense even if the player takes a break. Studio previews the writing without simulating the timer.

Studio edits the JSON stories. The builder preserves the reader’s existing handling of earlier messages and shared moments. Leave the release’s `connection_variants.luau` installed when copying a custom build. The 50-opening cycle only applies to original stories with a matching content stamp. New or revised stories use their own **NPC first** opening. Write it so the first set of answers works from either side.

## Export the shared conversations

Read [Shared-moments.json](../authoring/Shared-moments.json) for all 26 branches and the earlier story callbacks. To regenerate the same file, open a terminal in the extracted release’s `authoring` folder and run the command below using Python 3.10 or later.

```powershell
py build.py --export-moments
```

Open `Shared-moments.json` in the new `Build/` folder. If that folder already exists, look in `Build-2/`, `Build-3/` or the folder named in the output. The export contains **26 event conversations**, **130 personality-specific openings** and **22 callback rules with 110 lines**. Each callback rule describes when a contact can refer to an earlier story.

Keep this JSON as a reference outside `Topics/` and the game. The exporter reads the original 2.9.20 `connection_texts.luau` and `connection_packs.luau` in `scripts/lib/`. It works with an edited `Topics/` folder and needs no saves, logs or game installation.

## Try the 71st topic

1. Extract a clean copy of the 2.9.20 release somewhere outside the game. Keep the `authoring` and `scripts` folders side by side. Keep a separate copy of the original files for rollback.
2. Open `authoring/Studio.html` in a browser. It starts with **The lucky ticket**. Try **Jason first** and **NPC first**, then select different responses. **Back one turn** lets you try another route.
3. Copy `authoring/Examples/pier.ticket.json` into `authoring/Topics/`. The example is already complete. Leave the 70 existing files in place.
4. Open a terminal in `authoring`. On Windows, you can open the folder in File Explorer, type `powershell` in the address bar and press Enter. Run the two commands below. Use Python 3.10 or newer. If your system uses `python` or `python3` instead of `py`, substitute that command.

   ```powershell
   py build.py --check
   py build.py
   ```

5. Look for **71 topics** and **Friendly 11**. The builder prints the output folder, starting with `Build`, then `Build-2`, `Build-3` and so on. Each run keeps earlier builds intact. The check command writes nothing.

The new topic is available to Jason with a **Friendly** contact. If you skip step 3 and build the untouched files, the two outputs match the original 2.9.20 files byte for byte.

## Write or revise a topic

In Studio, use **Open JSON** for one or more files, or **Open Topics folder** to browse the collection. Choose a topic and select **Edit draft**.

- **Edit an existing topic.** Keep its ID and tier. Change the title or dialogue, then increase **Revision**. Renaming a file alone does not change the phone title.
- **Add a new topic.** Use the example as a template. Give your topic a new title and ID such as `marina.postcard`. Each half starts with a lowercase letter and allows up to 12 lowercase letters, digits or underscores. The `tide.` prefix belongs to the 70 originals. Reserve `outing.` for shared moments.
- **Write both openings.** Jason can send a line and receive an answer, or the partner can start with a single text. The same first choices follow both openings. Read each choice against both versions.
- **Build a path.** Each turn offers one to six ordinary answers. Choose a destination under **After this reply** or end the conversation there. Use **+ Turn** for a new set of answers. Every path must end within four exchanges including the opener. The separate wrap-up always ends neutrally.
- **Give the partner a detail to remember.** Write a possible later text that makes sense after every positive ending. The game can bring it up in a higher tier on the same subject. It may skip the line if the ending is too long or the conversation is going poorly.
- **Try different partners.** A topic appears at its exact tier. Personality and favorite can narrow the audience. Conditional answers must still leave at least one ordinary option for every eligible partner. Use **Change preview partner** to try the filters.

Click **Save draft** for each edited topic. The browser downloads a JSON file. Move it to `Topics/`, replacing the prior copy when editing. If the browser adds a suffix such as `(1)`, keep only one copy of that ID in the folder. Studio does not edit the original file in place. Run the check and build commands again.

## Install, test and undo

1. Finish any active text thread and close the game. Back up the current `scripts/lib/connection_packs.luau`, `scripts/lib/connection_texts.luau` and, if present, `scripts/.data/connection.json`. Changing a topic can invalidate a pending reply for that topic.
2. In the output folder printed by the builder, open `scripts/lib/`. Copy **both** generated Luau files into the game's `scripts/lib/`, replacing their matching files. Keep Studio, Python and JSON files in your writing folder.
3. Start the game as Jason. Open **Plenty of Flakes → Chats → contact → Messages**. Choose a contact at the intended tier. Finish an older conversation first if needed. Shared moments may appear first. Use **Next** to check later pages.
4. To undo a change, close the game and restore the two matching Luau files from your backup. Leave saves alone. To remove only the extra example, move its JSON outside `Topics/`, rebuild and install the new pair.

## How shared moments work

If the game confirms an outing event, the contact can remember it. The reader keeps up to six recent events on that profile. Each event-based conversation has an opening for Jason, a personality-specific text the contact can send first, three reply choices and an optional follow-up.

**Walking hand in hand** (`outing.walkHands`) requires both people to move with their hands together. An offer, a reach or a stationary pose alone cannot unlock that conversation. Both the native walk and the fallback use the same event on the same contact. **Holding hands** (`outing.hands`) belongs to the separate standing scene. See [Companion controls](INSTALL.md#companion-controls) to try each interaction.

Up to two eligible shared topics can appear before the ordinary stories. Related moments share a slot, so two similar handholding events do not crowd out other topics. A greeting or meetup can appear when no more specific topic fits. The contact can also initiate one of these conversations, with specific memories taking priority over greetings and ordinary subjects when the usual timing rules allow.

A preview or failed send preserves the moment. Once either side starts the exchange, it counts as used. The active thread can still finish as more events arrive. A refusal, a scare or a separation allows a check-in without turning the setback into a positive reward.

## What the builder checks

Only JSON files directly inside `Topics/` are compiled. Messages can contain up to 255 characters on one line. Titles can contain up to 36. The check rejects missing originals, repeated IDs, duplicate JSON keys, broken or circular links, unreachable replies and choices that leave a partner stuck. It also checks that every partner has a topic at each tier. The compiled catalog must be smaller than 256 KiB.

The catalog contains the text and content stamps for every topic. When the count exceeds 70, the builder adjusts three checks in a clean copy of the 2.9.20 reader to match the total and the seven tier counts. The game still controls timing, eligibility and rewards. Studio previews the writing only.

A **Reader mismatch** means the base reader differs from the original. Use an untouched release copy with its original line endings. If it is in a different folder, pass `--base "path/to/scripts/lib"` to each build command. To verify the original kit before editing, run `py test_build.py`. Its tests use temporary copies and expect the original 70 topics.
