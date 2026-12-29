# Contacts

**Contacts** is a Battle Brothers mod (for the Reforged stack) that fills the world with **people who remember your company**. Lords, village elders, guildmasters, fences, priors, huntmasters and six other kinds of contact have opinions of you, sway of their own, wants, grudges, rivals and friends. Who you work for, who you fight, what you bring back from the field and what you sell all change how they treat you, and the world keeps moving when you aren't looking.

It is inspired by the contacts system of *Star Traders: Frontiers*, rebuilt on Battle Brothers' own towns, factions, contracts and events.

**[Download the latest release](https://github.com/joohk/bb-contacts/releases/latest)** · [Install](Getting-Started.md#install) · [Every feature](Features.md) · [FAQ](FAQ.md) · [Report a bug](https://github.com/joohk/bb-contacts/issues)

Needs Battle Brothers with the Reforged stack (Reforged 0.9.3 or later). Safe to add to a campaign in progress. Version 0.22.0.

![A contact's page: who they are, what they think of you, and what they want](images/contacts-talk.jpg)

## The mod in one minute

- **Every town has people of note.** Click **Contacts** on a town screen to talk to them: their Favor toward you, their Influence, their traits, who they know, and what they want.
- **Contracts have a face.** Each contract comes from a real person, your **patron**. Do well and they, and their friends, think better of you; fail and they remember. Their rivals notice either way.
- **Favor is currency.** Contacts who like you give you discounts, recruits, intel, introductions, private jobs, ranks in their house, writs and more. Each service costs some of their goodwill. At the top, a huntmaster who knows where famed arms lie, and a drillmaster who can tell you a recruit's talents.
- **They want things.** A job done for a friend, a camp cleared, two wolf pelts, provisions in a famine, their family's stolen sword back. Deliver and they won't forget.
- **Trade is personal.** Sell or give from your stores and see exactly what it earns. A prior loves relics, a thief-taker takes intel on the brigands you beat, and dispatches and gang ledgers found on the dead are worth more to the right person than to any shop.
- **Every warband has an owner.** Kill a lord's men and the lord remembers; save a guildmaster's caravan and you're thanked for it; beat what is plaguing a town and the whole town is grateful.
- **Cross the powerful and they come for you.** A grudge can become a price on your head, and hunters led by a named champion who keeps coming back.
- **The world moves.** Feuds flare between rivals, schemes are hatched, lords are raised, die and are succeeded, raids leave grievances, and a rival company takes the work you pass up. News comes by letter and tavern talk.

```mermaid
flowchart LR
    You([Your company]) -- contracts, gifts, wants --> F[Favor]
    F -- services cost Favor --> S[Services:<br/>patronage, recruits, intel,<br/>ranks, writs, private jobs]
    S --> You
    You -- work for and against them --> I[Influence]
    I -- gates what they can do --> S
    F --> R[Ripple: their friends<br/>and rivals react]
    W[The world:<br/>raids, feuds, crises,<br/>deaths, schemes] --> I
    W --> N[Letters & tavern talk] --> You
```

## In pictures

| | |
|---|---|
| <a href="Interface-Guide.md"><img src="images/contacts-talk.jpg" width="420" alt="A town's Contacts screen"></a><br>**A town's people of note**, their mood, and what they can do for you | <a href="Wants-and-Favors.md"><img src="images/contacts-result.jpg" width="420" alt="Granting a contact's wish"></a><br>**Favors go both ways**: grant a wish, and they remember it |
| <a href="Interface-Guide.md"><img src="images/ledger.jpg" width="420" alt="The contacts ledger"></a><br>**The ledger** (press B): everyone you know, searchable | <a href="News-Letters-and-Chronicle.md"><img src="images/letter.jpg" width="420" alt="A letter"></a><br>**Letters** bring news, thanks, asks and warnings |
| <a href="Grudges-and-Hunters.md"><img src="images/hunters.jpg" width="420" alt="Bounty hunters"></a><br>**Grudges** turn into hunters with a named champion | <a href="News-Letters-and-Chronicle.md"><img src="images/chronicle.jpg" width="420" alt="The Chronicle"></a><br>**The Chronicle**: what you've heard of the world |
| <a href="Gifts-Loot-and-Items.md"><img src="images/contacts-trade.jpg" width="420" alt="Trading with a contact"></a><br>**Trade**: sell or give, with what it earns shown first | <a href="Services.md"><img src="images/hire-stars.jpg" width="420" alt="Talent stars on the hiring screen"></a><br>**A Trained Eye**: a recruit's best talents, after his tryout |

## Where to start

| If you want to... | Read |
|---|---|
| See every feature on one page | [Features](Features.md) |
| Install it and know what to click | [Getting Started](Getting-Started.md) |
| Understand Favor, Influence and Standing | [Core Concepts](Core-Concepts.md) |
| Know what each kind of contact does | [Archetypes and Traits](Archetypes-and-Traits.md) |
| See every service and its price | [Services](Services.md) |
| Know how contracts move people | [Contracts and Patrons](Contracts-and-Patrons.md) |
| Fulfil what people ask for | [Wants and Favors](Wants-and-Favors.md) |
| Trade, give gifts, and use papers and heirlooms | [Gifts, Loot and Items](Gifts-Loot-and-Items.md) |
| Understand battles, warband owners and writs | [The Battlefield](The-Battlefield.md) |
| Climb a house's ranks | [Ranks](Ranks.md) |
| Deal with people who want you dead | [Grudges and Hunters](Grudges-and-Hunters.md) |
| Follow feuds, schemes and successions | [The Living World](The-Living-World.md) |
| Read letters, the Chronicle and tavern talk | [News, Letters and the Chronicle](News-Letters-and-Chronicle.md) |
| Use your origin and your recruits' ties | [People You Bring](People-You-Bring.md) |
| Find your way around the screens | [Interface Guide](Interface-Guide.md) |
| Look something up quickly | [FAQ](FAQ.md) · [Glossary](Glossary.md) · [Changelog](Changelog.md) |
| Tell us what you think of the trade numbers | [Trade and Economy (work in progress)](Trade-Economy-WIP.md) |
| Read the code, hooks and tests | [For Modders](For-Modders.md) |

## At a glance

| | |
|---|---|
| **Version** | 0.22.0 ([what's new](Changelog.md)) |
| **Requires** | Battle Brothers 1.5.2 with the Reforged stack (MSU, Modern Hooks, Reforged 0.9.3+) |
| **Get it** | [Latest release](https://github.com/joohk/bb-contacts/releases/latest) (`mod_contacts.zip`); install steps in [Getting Started](Getting-Started.md#install) |
| **Saves** | Safe to add to a running campaign; everything is saved with the game |
| **Removing** | Not supported once you have saved with it (saves hold its situations and items) |
| **Contacts in a world** | About 80–90 (the factions' nobles, elders and viziers, plus extras in towns) |
| **Issues and feedback** | [github.com/joohk/bb-contacts/issues](https://github.com/joohk/bb-contacts/issues): bug reports, balance feedback and permission requests |
| **License** | All rights reserved, with the same permissions as Reforged: no re-uploads; ask before modifying, forking or reusing its assets ([LICENSE.md](https://github.com/joohk/bb-contacts/blob/main/LICENSE.md)) |
