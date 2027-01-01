# Write a conversation for Connection 2.9.6

You can edit the 70 included conversations or add your own. **Studio.html** lets you write both sides and try the replies offline. A small Python tool checks the whole collection and builds the two game files. You decide when to install them.

Read the [writer’s reference guide](Connection-Dialogue-References.md) for seven sources, branching examples and a checklist for consistent voices and memories.

## Try the 71st topic

1. Extract a clean copy of the 2.9.6 release somewhere outside the game. Keep the `authoring` and `scripts` folders side by side. Keep a separate copy of the original files for rollback.
2. Open `authoring/Studio.html` in a browser. It starts with **The lucky ticket**. Try **Jason first** and **NPC first**, then select different responses. **Back one turn** lets you try another route.
3. Copy `authoring/Examples/pier.ticket.json` into `authoring/Topics/`. The example is already complete. Leave the 70 existing files in place.
4. Open a terminal in `authoring`. On Windows, you can open the folder in File Explorer, type `powershell` in the address bar and press Enter. Run the two commands below. Use Python 3.10 or newer. If your system uses `python` or `python3` instead of `py`, substitute that command.

   ```powershell
   py build.py --check
   py build.py
   ```

5. Look for **71 topics** and **Friendly 11**. The builder prints the output folder, starting with `Build`, then `Build-2`, `Build-3` and so on. Each run keeps earlier builds intact. The check command writes nothing.

The new topic is available to Jason with a **Friendly** contact. If you skip step 3 and build the untouched files, the two outputs match the original 2.9.6 files byte for byte.

## Write or revise a topic

In Studio, use **Open JSON** for one or more files, or **Open Topics folder** to browse the collection. Choose a topic and select **Edit draft**.

- **Edit an existing topic.** Keep its ID and tier. Change the title or dialogue, then increase **Revision**. Renaming a file alone does not change the phone title.
- **Add a new topic.** Use the example as a template. Give your topic a new title and ID such as `marina.postcard`. Each half starts with a lowercase letter and allows up to 12 lowercase letters, digits or underscores. The `tide.` prefix belongs to the 70 originals.
- **Write both openings.** Jason can send a line and receive an answer, or the partner can start with a single text. The same first choices follow both openings. Read each choice against both versions.
- **Build a path.** Each turn offers one to six ordinary answers. Choose a destination under **After this reply** or end the conversation there. Use **+ Turn** for a new set of answers. Every path must end within four exchanges including the opener. The separate wrap-up always ends neutrally.
- **Give the partner a detail to remember.** Write a possible later text that makes sense after every positive ending. The game can bring it up in a higher tier on the same subject. It may skip the line if the ending is too long or the conversation is going poorly.
- **Try different partners.** A topic appears at its exact tier. Personality and favorite can narrow the audience. Conditional answers must still leave at least one ordinary option for every eligible partner. Use **Change preview partner** to try the filters.

Click **Save draft** for each edited topic. The browser downloads a JSON file. Move it to `Topics/`, replacing the prior copy when editing. If the browser adds a suffix such as `(1)`, keep only one copy of that ID in the folder. Studio does not edit the original file in place. Run the check and build commands again.

## Install, test and undo

1. Finish any active text thread and close the game. Back up the current `scripts/lib/connection_packs.luau`, `scripts/lib/connection_texts.luau` and, if present, `scripts/.data/connection.json`. Changing a topic can invalidate a pending reply for that topic.
2. In the output folder printed by the builder, open `scripts/lib/`. Copy **both** generated Luau files into the game's `scripts/lib/`, replacing their matching files. Keep Studio, Python and JSON files in your writing folder.
3. Start the game as Jason. Open **Plenty of Flakes → Chats → contact → Messages**. Choose a contact at the intended tier. Finish an older conversation first if needed. Use **Next** to check later pages.
4. To undo a change, close the game and restore the two matching Luau files from your backup. Leave saves alone. To remove only the extra example, move its JSON outside `Topics/`, rebuild and install the new pair.

## What the builder checks

Only JSON files directly inside `Topics/` are compiled. Messages can contain up to 255 characters on one line. Titles can contain up to 36. The check rejects missing originals, repeated IDs, duplicate JSON keys, broken or circular links, unreachable replies and choices that leave a partner stuck. It also checks that every partner has a topic at each tier. The compiled catalog must be smaller than 256 KiB.

The catalog contains the text and content stamps for every topic. When the count exceeds 70, the builder adjusts three checks in a clean copy of the 2.9.6 reader to match the total and the seven tier counts. The game still controls timing, eligibility and rewards. Studio previews the writing only.

A **Reader mismatch** means the base reader differs from the original. Use an untouched release copy with its original line endings. If it is in a different folder, pass `--base "path/to/scripts/lib"` to each build command. To verify the original kit before editing, run `py test_build.py`. Its tests use temporary copies and expect the original 70 topics.
