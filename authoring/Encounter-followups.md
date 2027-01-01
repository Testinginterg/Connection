# Writing a follow-up after a date or hangout

Edit [Encounter-followups.json](Encounter-followups.json) in a development copy. It contains fictional dialogue only. The game supplies the place and the action from a completed encounter. Writers never need a player's messages, a save file or a running game.

## Try a conversation

Run these commands from the repository root with Python 3.9 or newer. The first preview uses a dance at Paradise RV Park and a creative partner who enjoyed it. The second uses a reserved partner with mixed feelings. Both use synthetic data.

```sh
python authoring/compile_followups.py --preview
python authoring/compile_followups.py --preview --action kiss --mood mixed --voice reserved --place "that quiet spot"
```

To preview a marked home, pass `--place "your place"`. The NPC says “your place” and Jason says “my place.” For a mixed reaction the conversation focuses on a disliked action, even when another action came later.

Read the opener, then pick a response and follow it to its ending. The preview prints alternative first lines together. The game sends only one.

| Turn | What the writer controls | Where it leads |
| --- | --- | --- |
| Opening | Jason asks about a particular moment. The partner answers in their own voice. | Three choices |
| `ask` | Jason asks a specific question about comfort, boundaries or what mattered. | `follow` or `close` |
| `short` | Acknowledge the answer without asking for more. | End |
| `space` | Give the other person room or set a boundary. | End |
| `follow` | Respond to the answer the partner actually gave. | End, eligible for ordinary completion credit outside the negative branch |
| `close` | End the exchange simply. | End |
| `wrap` | A way out that works at either decision. | End without credit |

## Write lines that fit

- Keep the 17 action keys, four moods and five voices. Update the text inside the fields. A mood describes this encounter. Personality shapes how the partner puts it into words.
- Give each action a short `title`, a lowercase noun phrase in `memory`, and a complete positive sentence in `detail`. A title like “Dancing together” and a phrase like “our dance” both work for “your place” and “Paradise RV Park”. Use discreet language for private events.
- Write one to twelve Jason `openers`. Use `{memory}` and `{place}` once each. The same encounter key selects the same opener after a restart. A sequence recalls the last specific action matching the reaction. A disliked action takes priority in a mixed encounter. Ending markers never replace a more specific action.
- Each `reaction` has five voices. Positive lines include `{detail}` once. Other moods stand alone. The optional NPC opener `incoming` includes `{memory}`, `{place}` and `{reply}` once each. Leave room for a 96-byte location. The compiler checks expanded texts against the 255-character SMS limit.
- Each branch is an array of two complete lines, Jason first and the partner second. Make sure every response works both after the NPC opens and after Jason opens. Leave scores, scene IDs, location hashes, animation commands and additional placeholders out of the text.

## Build and verify

Run the regular topic builder first if you are also changing the 70 topic slots. It checks the stock reader. Use its output as `--reader` for this final step. These commands use the default reader and write a new file in a staging directory. Pick an empty destination on each run.

```sh
python authoring/test_followups.py
python -c "from pathlib import Path; Path('followup-build').mkdir(exist_ok=True)"
python authoring/compile_followups.py --out followup-build/connection_texts.luau
python authoring/compile_followups.py --reader followup-build/connection_texts.luau --check
```

Use `--pack path/to/custom.json` to preview and compile an alternate file. The compiler changes only the marked section of `connection_texts.luau`. Include the verified reader at `scripts/lib/connection_texts.luau` in a test copy and run `python tests/offline.py` with Luau and Node available. The regression fixture in [followups.luau](../tests/followups.luau) checks stock phrases as well as delivery. Update those phrase assertions when deliberately rewriting those lines. No new runtime module or installed JSON is required.

## Phone and save behavior

`Texts.view(s,c,minute,true).followups` returns up to four rows. After the profile is bound through `Texts.packScope` or a view, `Texts.followups(c)` returns the same list. Pass the state explicitly as `Texts.followups(c,s)` for a newly created profile. Each row contains `key`, `title`, `detail`, `topic` and `discussed`. Show the title and detail. Keep the key and topic internal. Pending rows appear newest first, followed by discussed rows.

A nonempty `topic` is the same opaque choice ID shown in the conversation picker. Send it through the existing text action with the contact ID. Respect the clock, cooldown and pending reply controls. An empty topic disables sending. Refresh the profile after a send or a stale choice. Viewing a row never marks it discussed.

A successful player send or an actual NPC opener marks the event discussed once. Only the newest positive or neutral event can prompt the NPC, between 15 minutes and one day in game. Normal quiet hours, relationship, plan and pacing checks still apply. An unanswered branch blocks a topic change. A player can raise a mixed or negative experience gently. An uncomfortable response never earns a relationship bonus.

Older saves with no encounters retain their original messages and choices. A queued follow-up resumes from the same event and dialogue edition after saving. When an encounter rolls out of the four-record history or a writer installs a different edition, stale choices and pending lines retire without credit. Existing delivered messages stay in the usual bounded history.
