# Wants and Favors

Contacts who know you sometimes **want something**, with a deadline. The town's Contacts screen shows it under **Talk**, in **Matters at hand**, the ledger marks them "wants something", the map tooltip of their town lists it, and if it matters they write to you (or [send for you](News-Letters-and-Chronicle.md#summons)).

## Fulfilling a want

Every fulfilled want pays the same base reward, plus extras by kind:

> **+15 Favor** (ripples to their friends and rivals), **+4 Influence**, one of their hidden traits revealed, a memory, and a Chronicle entry.

```mermaid
stateDiagram-v2
    [*] --> Asked: they ask (3 percent a day, at most 8 at once among people you know)
    Asked --> Fulfilled: you deliver before the deadline
    Asked --> Expired: 10–20 days pass
    Asked --> Gone: the camp burns, the band dies, someone else does it
    Fulfilled --> NextStep: 30 percent, a patron arc begins
    NextStep --> Asked
    Expired --> RivalTook: 35 percent, the rival company did it (−2 Favor)
    Fulfilled --> [*]
    Expired --> [*]
    RivalTook --> [*]
    Gone --> [*]
```

## Kinds of want

| Want | Who asks | How you meet it | Extra reward |
|---|---|---|---|
| **A job for a friend** | anyone with a friend or ally | Finish a contract for that friend successfully (or for their heir, if the friend dies) | — |
| **Clear a camp** | anyone with a hostile camp within 15 tiles | Destroy that camp yourself (the camp is marked on your map) | — |
| **A gift of crowns** | anyone (greedy, dishonest and fences most) | Hand over 200–600 crowns on their page | — |
| **Bring me…** | by archetype: huntmasters (pelts, hides, gossamer), herbalists (poison glands, witch hair), priors (shimmering ashes, a golden chalice), castellans (rank insignia), scholars (tomes, amber, iconographs), guildmasters (silverware, furs), fences (valuables, gemstones), thief-takers (signet rings) | Hand them over on their page (bought items count) | Half the items' value in crowns |
| **Supplies in hard times** | a town hit by a food shortage or drought (elder), sickness (prior or herbalist), a siege or greenskins (castellan) | Hand over provisions, medicine, or tools and supplies | +2 Influence, +2.5 relation with their faction, and the hardship ends early |
| **A beast's trophy** | huntmasters (and priors for ghouls) when unholds or ghouls trouble their town | Hand over the trophy | Half the trophy's value in crowns |
| **Reprisal** | a raided town's elder or castellan | Beat the raiding faction's men within 15 days | — |
| **Their family's heirloom** | lords, viziers and elders (Influence 30+) near a raiders' camp | Clear the camp, then give it back | +10 more Favor and +2 more Influence. See [Heirlooms](Gifts-Loot-and-Items.md#heirlooms) |
| **A champion's head** | thief-takers, castellans and lords (Influence 30+) | Kill the named champion of a nearby raiding band | 200–500 crowns. See [The Battlefield](The-Battlefield.md#champion-bounties) |

![What they asked for, handed over: the result shows at the bottom of the same screen](images/contacts-result.jpg)

## Patron arcs

Sometimes one favor leads to another. After you fulfil a want for a **lord, village elder or vizier** who already likes you (Favor 30+, Influence 35+), there's a 30% chance they ask **two more favors**, one after the other, each by letter and with 10 extra days. Only one arc runs at a time.

- **Finish all three:** +15 more Favor (ripples), +6 Influence, 600–1,000 crowns, and they become **your company's patron**: their services cost a quarter less Favor from then on.
- **Let a step expire:** the arc ends and they take −5 Favor.
- **A step that can't be done any more** (the camp burned by someone else, the band scattered, the contact died): the arc ends quietly, with no penalty, and another contact can start one.

## Gifts without being asked

You can also give things nobody asked for: see [Gifts, Loot and Items](Gifts-Loot-and-Items.md#gifts).
