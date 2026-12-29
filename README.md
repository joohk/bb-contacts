# Contacts for Battle Brothers

**Contacts** is a Battle Brothers mod (for the Reforged stack) that fills the world with **people who remember your company**. Lords, village elders, guildmasters, fences, priors, huntmasters and six other kinds of contact have opinions of you, sway of their own, wants, grudges, rivals and friends. Who you work for, who you fight, what you bring back from the field and what you sell all change how they treat you, and the world keeps moving when you aren't looking.

It is inspired by the contacts of *Star Traders: Frontiers*, rebuilt on Battle Brothers' own towns, factions, contracts and events.

**[Download the latest release](https://github.com/joohk/bb-contacts/releases/latest)** · [The wiki](https://github.com/joohk/bb-contacts/wiki) · [Features at a glance](docs/wiki/Features.md) · [Install](docs/wiki/Getting-Started.md#install) · [FAQ](docs/wiki/FAQ.md)

![A contact's page](docs/wiki/images/contacts-talk.jpg)

## Requirements

- Battle Brothers 1.5.2 with the Reforged stack: Modern Hooks, MSU, Reforged 0.9.3 or later, and Reforged's dependencies. Tested with the versions in [tools/reforged_stack.txt](tools/reforged_stack.txt).

## Install

1. Download `mod_contacts.zip` from the [latest release](https://github.com/joohk/bb-contacts/releases/latest) and put it in your Battle Brothers `data` folder, next to your other mods. When upgrading, replace the old file.
2. Start a new campaign or load an existing one. Contacts are generated the first time the world updates.

Safe to add to a campaign in progress. Don't remove it from a campaign you've saved with: saves hold its situations and items.

## Bugs and feedback

Open an [issue](https://github.com/joohk/bb-contacts/issues/new/choose) (there are forms for bugs, balance feedback and permission requests). For a bug, press **Ctrl+Shift+9** (a self-check) and **Ctrl+Shift+1** (every contact's state) on the world map, then attach the game's `log.html` (in your `Documents/Battle Brothers` folder) and say what you did. Balance feedback is welcome too: what feels too generous, too stingy or too chatty.

## For modders

| Path | What |
|---|---|
| `mod/` | The mod: `scripts/` (registration, events, situations, items), `mod_contacts/` (the modules and every hook), `ui/` (JS and CSS) |
| `docs/wiki/` | The wiki's source, published to the Wiki tab with `tools/publish_wiki.sh` |
| `tools/check_syntax.sh` | Compiles every `.nut` file with the official Squirrel 3.2 compiler (built into `third_party/` on first use) |
| `tools/make_release.sh` | Checks, tests and zips `mod/` into `dist/mod_contacts.zip` |
| `tests/headless/`, `tools/test_headless.sh` | Logic tests that run without the game (Squirrel 3.2, built by `check_syntax.sh`) |

The wiki's [For Modders](docs/wiki/For-Modders.md) page covers the layout, the state and saving, the conventions, the debug keys and the tuning tables.

## License

All rights reserved, with the same permissions Reforged uses on Nexus: you may download, play and read the source; no re-uploads; ask before modifying, forking or using its assets; no use in paid mods. See [LICENSE.md](LICENSE.md). To ask, open an issue.

Battle Brothers is the work of Overhype Studios. This mod contains none of the game's files: it changes the game at run time, through hooks. The Reforged stack is the work of its own authors and isn't included here.
