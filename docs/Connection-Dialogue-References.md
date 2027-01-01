# Connection dialogue review guide

Use this guide when reviewing the in-game phone conversations between Jason and his contacts. Read the last exchange first. Find the line where one person stops responding to the other. Rewrite from there, keeping any dialogue that already works.

## Listening and storytelling

| Reference | What to look for | How to apply it to Connection |
| --- | --- | --- |
| [MIT Center for Constructive Communication](https://www.ccc.mit.edu/) | The center explores how people can listen to and understand each other with help from technology. | Identify the question, feeling or invitation the contact has offered. Let the first answer show Jason heard it. Keep the answer true to the player’s chosen intent. |
| [Clarfeld et al., A general model of conversational dynamics and an example application in serious illness communication](https://pmc.ncbi.nlm.nih.gov/articles/PMC8248661/) · [Publisher’s full text](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0253124) | The researchers examine sequences of shorter and longer turns as a way to study information flow. Their example is clinical conversation. | Read several messages together. If both speakers take turns giving speeches, try a short reaction after the interesting line. If they trade empty acknowledgments, let one of them supply a detail. The study does not establish a formula for texting. |
| [David Farland, A checklist for writing your story](https://mystorydoctor.com/writing-your-story-checklist/) | Farland checks how setting, character and story choices work together, including whether details repeat. | Replace a generic venue with something that affects the exchange. A quiet diner and a diner where the cook knows your order can prompt different replies. Use only shared history that the thread supports. |
| [Micaela Blei, How to tell a better story](https://psyche.co/guides/how-to-tell-a-better-story-with-tips-from-a-pro-storyteller) | Blei walks through choosing a personal story, shaping its meaning, telling it and reflecting on its effect. | Find one moment worth telling. Give the listener room to interrupt, tease, ask or opt out. Read the exchange aloud and shorten any line that feels rehearsed. |

The suggestions in the last column are editorial choices for this mod. These sources are references for the writer. Never send a thread to a reference site or copy its wording into dialogue.

## Texting style and personality

| Reference | What it covers | Try this in a scene |
| --- | --- | --- |
| [Mike Caceres, Texting Stereotypes](https://www.mikecaceres.com/journal/texting-stereotypes) | A humor piece about habits like rewriting a text, answering immediately or sending a long story. | Give a character one recognizable habit. A careful texter might send a precise address, then admit they checked it twice. Let a moment of excitement break their usual rhythm. |
| [Newswise, When Texting, Eligible Women Express Themselves Better](https://www.newswise.com/articles/when-texting-eligible-women-express-themselves-better) | A report on length, abbreviations and expressive marks in texts sent to an Italian music TV show. The audience could see the messages. | Write one line the character would send to the whole group. Then write the quieter detail they would trust only to Jason. Use the private version when the relationship has earned it. |
| [UCLA Languaged Life, Decoding Text Messages](https://languagedlife.ucla.edu/sociolinguistics/decoding-text-messages-gender-differences-in-communication-at-ucla/) | A campus project on directness, emotion and word choice among students aged 18–23. | Keep the invitation fixed. Try a direct answer, a nervous hedge and a teasing counteroffer. Check that Jason can tell which plans are firm and which need a follow-up. |

Use these as writing prompts. Avoid assigning habits by gender. Choose the voice from the individual’s personality, mood, trust, previous messages and the stakes of this moment. The 255-character limit leaves room for a story. Most replies can be shorter.

### Try one invitation three ways

Jason asks, “Tacos at eight? I can pick you up.”

| Contact’s reply | Jason’s next line | What the branch knows |
| --- | --- | --- |
| “Eight works. I’ll meet you there. I’m already two blocks away.” | “See you there. Want me to grab us a table?” | Time agreed. No pickup. |
| “I’m still at work. Can I let you know when I’m out?” | “Yeah. I’ll hold off on ordering.” | No booking yet. Let the contact follow up. |
| “Only if we’re calling that thing you did with the hot sauce a draw.” | “Deal. Still want a ride?” | The joke needs a shared memory. The ride is still undecided. |

Only use the last exchange when the earlier branch established the hot sauce incident. A line about a time or a pickup cannot create a real plan on its own. Keep the wording consistent with the Plans system.

## Example · Keep the detail alive

An original example for a new topic. The contact has just sent “I bought a lamp at a yard sale. Turns out it only works if you hold the cord at a very specific angle.”

| Jason’s intent | What Jason sends | How the contact might answer |
| --- | --- | --- |
| Curious | “What made you buy it?” | “The shade has little boats on it. My grandma had one just like it.” |
| Playful | “So you bought yourself a part-time job.” | “Night shift. Terrible pay. Great lighting.” |
| Direct | “Unplug that thing. I like your place the way it is.” | “Already did. I’m keeping the shade though.” |
| Personal | “I’ve got a chair like that. Everybody knows which leg to avoid.” | “You let guests figure it out on their own?” |
| Wrap up | “Gotta go. Let me know if you keep it.” | “You’ll be the first to know.” |

The boats belong only to the curious branch. “Good luck with the boats” would be a nice callback on that path. The helper shares a single wrap across all branches, so the wrap above works even for someone who never heard about the boats. Other branches must never remember a fact that only the player saw in a different preview.

## Before saving a draft

1. **Read the actual last turn.** Answer any direct question. Preserve who said what, any agreed time and place, and how familiar the two people are.
2. **Give each person a voice.** An outgoing contact might rope Jason into a story. A reserved contact might share one unexpected detail. A competitive contact might turn a joke into a challenge. Let the situation decide when warmth, bluntness, hesitation or a playful comeback fits.
3. **Change what happens next.** Make each answer lead to a distinct response. Let a callback, a small admission or an honest disagreement carry the branch. Avoid repeating a greeting, ending every line with a question or turning every topic into a date.
4. **Check continuity.** Read each reachable path aloud, including early exits. Respect a decline and the player’s choice to stop. Preserve the NPC’s name and established interests. Use up to 255 characters per message. A one-word reply can work.
5. **Check the file.** Use the Studio schema, a unique topic ID and revision, and predictable turn IDs. Validate with the helper. Play the shortest and longest paths, test an excluded personality, and verify that only the intended ending proposes a relationship effect.
6. **Protect live conversations.** Save a new JSON draft with a short change note. Validate the JSON and play through both opening routes offline. Keep any pending reply intact and stage the update outside the active game. A separate manual dialogue review is optional. Never edit a save or send a message to test a draft.

See [Write a conversation](CONVERSATIONS.md) for the editor, build commands and installation steps.
