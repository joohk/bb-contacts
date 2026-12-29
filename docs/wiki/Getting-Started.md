# Getting Started

## Install

1. Install the Reforged stack (Modern Hooks, MSU, Reforged and its dependencies) as usual.
2. Download `mod_contacts.zip` from the [latest release](https://github.com/joohk/bb-contacts/releases/latest) and put it in your Battle Brothers `data` folder, next to the other mods. To upgrade, replace the old file (the name stays the same in every release).
3. Start a new campaign, or load an existing one: the mod creates the contacts the first time the world updates. Saves made with the mod keep everything (contacts, wants, letters, feuds, ranks…). Once you have saved with it, don't remove the mod from that campaign.

> Requires Reforged 0.9.3 or later. Works with [Hardened](FAQ.md) too. The mod changes no vanilla files: everything is done through hooks, so it fits in with the rest of the stack.

> Building it yourself: in the [repository](https://github.com/joohk/bb-contacts), `tools/make_release.sh` checks, tests and zips the `mod/` folder into `dist/mod_contacts.zip`.

## Your first hour

1. **Walk into a town** and click the **Contacts** button on the town screen. You see the people of note there who know your company, how they feel about you, and how many of their services are ready. Some people (fences, thief-takers, huntmasters, herbalists, scholars) work out of sight: you'll have to [find them](Core-Concepts.md#known-and-hidden).
2. **Talk to someone.** Click anyone on the left. **Talk** shows what they want and what they can do for you, **Trade** what they'd take from your stores, **About** what you know of them and who they know. A greeting in their own voice tells you their mood at a glance.
3. **Take a contract** from the town's list as usual. Its tooltip now says who offers it ("Your contact Ulrich the Castellan is Friendly toward you") and, if it hurts someone, who ("Against: Baron Giselher von Grauwall").
4. **Finish it.** A **Word Travels** dialog lists who heard and how their Favor moved, your patron's friends and rivals included.
5. **Open the ledger** (press **B** on the world map, or the button in the top bar) to see everyone who knows your company: search, filter by type or faction, sort, star favorites, and read the **Chronicle** of recent news.
6. **Visit the tavern.** Most rumors are now about the people around you, and paying gets names. See [tavern talk](News-Letters-and-Chronicle.md#tavern-talk).

![The town's Contacts screen](images/contacts-talk.jpg)

## Keys

| Key | Where | What |
|---|---|---|
| **B** | World map | Open the contacts ledger |
| Ctrl+Shift+6 | In a town | Open the Contacts screen for the town you are in |
| Ctrl+Shift+9 | World map | Run the mod's self-check (writes to the game's `log.html`) |
| Ctrl+Shift+1 | World map | Write every contact's state to the log |

The keys are MSU keybinds. The other Ctrl+Shift numbers (0, 2–5, 7 and 8) are test tools: they change Favor, finish contracts or kill a contact. They are **off by default**; turn on **Debug keys** in the mod's MSU settings (Contacts → General) only for testing.

## Tips

- **Favor is spent, not just earned.** Services cost the contact's goodwill. A friend you lean on every week stops being a friend.
- **Influence decides what someone *can* do.** A beloved herbalist with no sway can't get you recruits; a powerful lord who only just likes you can. Help the people you rely on grow.
- **Watch the friends and the rivals.** Favor changes you cause ripple one step through the network: helping someone pleases their friends and annoys their rivals.
- **Read the mail.** Letters bring wants, thanks, warnings and news of deaths. The Chronicle in the ledger keeps the latest things you heard (up to 40).
