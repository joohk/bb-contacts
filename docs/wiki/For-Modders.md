# For Modders

The source is in the [repository](https://github.com/joohk/bb-contacts). This page covers the code layout, how state is saved, the conventions, the tests and debug keys, and where the numbers live.

## Layout

```
mod/
  scripts/!mods_preload/mod_contacts.nut   registration, includes, MSU tooltips and screens
  mod_contacts/                            the mod's modules (Squirrel)
    config.nut       most tuning: archetypes, traits, services, tastes, wants, ranks...
    manager.nut      state, Favor/Influence/Standing, links and ripple, generation, saving
    pack.nut         packed save format (the state as a few text chunks in World.Flags)
    contracts.nut    patrons, terms, outcomes, targets, the Work service
    services.nut     the services
    life.nut         wants, deaths and heirs, grudges and bounties, town situations
    battlefield.nut  warband owners, battle record, town defense, writs, troubles and trade wars
    stash.nut        gifts, tastes, item wants, heraldry, patronage trade, loot provenance
    trade.nut        trading with a contact: sell or give, item by item
    ranks.nut        rank ladders
    chronicle.nut    the Chronicle, letters, the witness bridge
    rumors.nut       tavern talk
    voices.nut       greetings
    world.nut        crises, conquest, skipped work
    documents.nut    dispatches, ledgers, writs; heirlooms
    feuds.nut        feuds, raids, AI battles, sponsored situations
    people.nut       origins, recruits' ties, invoke a name
    intrigue.nut     rival company, warrants, schemes, rise/fall/succession
    patrons.nut      champion bounties, patron arcs
    polish.nut       summons, known faces, company talents
    pinnacle.nut     pinnacle services (Famed Arms, Famed Hideouts, A Trained Eye), what beast parts are worth
    ui.nut           tooltips, text helpers, the dialog queue
    ledger.nut       data for the ledger screen
    town_screen.nut  the town's Contacts screen: its data, and what its buttons do
    debug.nut        self-check, keybinds, logging, test helpers
    hooks/           every hook into vanilla and Reforged, grouped by system
  scripts/events/contacts/     the news and Word Travels dialogs (not in the random event pool)
  scripts/events/events/contacts/   the letter event (in the pool, fired by vanilla's news system)
  scripts/entity/world/settlements/situations/   our town situations
  scripts/items/misc/contacts_document_item.nut  papers
  scripts/ui/screens/world/modules/world_town_screen/   the Contacts screen as a dialog of the game's town screen
  ui/mods/mod_contacts/        JS/CSS: ledger screen, the town's Contacts screen and button, relations badges
tests/headless/                logic tests that run without the game
tools/                         check_syntax.sh, test_headless.sh, make_release.sh
```

```mermaid
flowchart LR
    subgraph Vanilla_and_Reforged
      FA[faction actions] --> CT[contracts]
      CM[combat manager] 
      TS[tactical state]
      EV[event manager]
      ST[settlements & situations]
      SH[shop]
    end
    FA -- spawnEntity --> BF[battlefield.nut]
    CT -- add/finish/relation --> CO[contracts.nut]
    CM -- update --> FE[feuds.nut]
    TS -- gatherLoot --> SA[stash.nut]
    EV -- relation changes --> CH[chronicle.nut]
    ST -- addSituation --> LI[life.nut]
    SH -- onSwapItem --> SA
    CO --> MA[(manager.nut<br/>State)]
    BF --> MA
    FE --> MA
    SA --> MA
    LI --> MA
    CH --> MA
    MA --> UI[ui.nut, dialogs, ledger]
```

## State and saving

- **The state table:** everything lives in one table, `::Contacts.Manager.State`: contacts, links, wants, letters backlog, Chronicle, feuds, ranks, schemes, and so on. It's written to the save packed into a few `World.Flags` text chunks (`::Contacts.Pack`, keys `Contacts.Pack.State.*`; MSU's `flagSerialize` spent about eight flags per value against vanilla's limit of 65,535). Saves from before 0.19.1 are read with MSU's `flagDeserialize`. Checked on load (`normalizeState`, `migrate`).
- **Versioning:** the state carries a version (6) and migrates older saves.
- **New fields:** systems added after v6 create their sub-tables on demand, so old saves load without migration.
- **Situations:** custom town situations write a version marker before their own fields.
- **Items:** carry their data in item flags, which vanilla saves.
- **Letters:** use vanilla's news (`statistics_manager.addNews`), which is saved.

## Conventions

- Every hook body runs inside `::Contacts.safeCall(label, fn)`, so an error is logged and the game goes on.
- Every contract employer is a living character. When a contact dies, their contracts move to the heir.
- Vanilla tooltips are extended, not replaced. Text shown in event screens goes through `UI.eventSafe` (`%` is a variable marker there). Names taken from the world go through `UI.plainText`, since Reforged's names carry tooltip markup.
- World-driven Influence changes pass `_byPlayer = false`, so they don't get the 30-day hold, and they move the usual level within a cap.

## Tests and debug keys

- **In game:**
  - Ctrl+Shift+9 runs the self-check (about 300 consistency checks; it writes `SELFCHECK OK` or the failures to `log.html`).
  - Ctrl+Shift+1 writes every contact's state to the log.
  - The test keys (Ctrl+Shift+0, 2–5, 7 and 8: Favor changes, finishing contracts, killing a contact) do nothing unless the **Debug keys** setting is on (MSU settings, Contacts → General, setting `DebugKeys`). It is off by default. Ctrl+Shift+1, 6 and 9 always work.
- **Headless tests:** `tools/test_headless.sh` runs the logic tests in `tests/headless/` on the official Squirrel 3.2 interpreter, with small stubs for the game's API.
- **Syntax:** `tools/check_syntax.sh` compiles every `.nut` file with the official Squirrel 3.2 compiler (it builds it on first use).
- **Release:** `tools/make_release.sh` runs both, then zips `mod/` into `dist/mod_contacts.zip`.

## Tuning

Almost every number is a named field in `config.nut` (`::Contacts.Config.*`) or in a module's `Cfg` table (`Feuds.Cfg`, `Intrigue.Cfg`, `Rumors.Cfg`, `Champions.Cfg`, `Arcs.Cfg`, `Summons.Cfg`, `Documents.Cfg`, `Heirlooms.Cfg`). Trading's numbers are in `::Contacts.Config.Trade` (`trade.nut`), the letters' pacing in `::Contacts.Letters` (`chronicle.nut`), what each beast part is worth in `::Contacts.BeastParts` (`pinnacle.nut`), what counts as intel and who takes it in `::Contacts.IntelSources`, and what each kind of contact's Intel service tells in `::Contacts.IntelKinds` (both `config.nut`). The [trade and economy page](Trade-Economy-WIP.md) lists the trading numbers with their setting names.

**Services** are defined in `::Contacts.Config.Services` and listed in `::Contacts.Config.ServiceOrder`:
- `Standing`, `Influence`, `FavorCost`, `CooldownDays`: the requirements and the price.
- `InfluenceCost` (optional): Influence the contact spends on each use, as the pinnacle services do. It's a deliberate spend, so it doesn't move their usual level.
- `Archetypes` (optional): the kinds of contact who offer it. `Services.offers(contact, id)` checks this (and whether the kind has a patronage discount or intel at all), and the service lists hide what a contact can never offer.
- `Services.getStatus` returns whether a service is ready and, if not, the reason shown to the player.
