# Core Concepts

Every contact has three numbers that matter to you, a few traits, a place in a network of friends and rivals, and a memory of what your company did.

```mermaid
flowchart TB
    subgraph Contact
      F["Favor<br/>−100 … +100<br/>how they feel about you"]
      I["Influence<br/>0 … 100<br/>how much sway they have"]
      T[Traits<br/>known and hidden]
      M[Memories<br/>last 5 things you did]
    end
    R[Faction relation<br/>vanilla, 0 … 100] --> S
    F --> S["Standing = Favor + ½ × (relation − 50)"]
    S -- gates --> SV[Services, ranks, private jobs]
    I -- gates --> SV
    F -- cost --> SV
    L[Links to other contacts<br/>ally, friend, rival, enemy] -- ripple --> F
```

## Favor

How a contact feels about **your company**, from −100 to +100. It uses vanilla's relation words, 20 points each:

| Favor | Word |
|---|---|
| −100 … −80 | Hostile |
| −80 … −60 | Threatening |
| −60 … −40 | Unfriendly |
| −40 … −20 | Cold |
| −20 … +20 | Neutral |
| +20 … +40 | Open |
| +40 … +60 | Friendly |
| +60 … +80 | Very Friendly |
| +80 … +100 | Allied |

- **Gained** by contracts for them, wants fulfilled, gifts, saving their caravans, defending their town, backing them in feuds and claims.
- **Lost** by failing them, working against them or their friends, killing their men, selling their family's heirloom, and by **spending** it on services.
- **Drift:** beyond ±20, Favor slowly returns toward ±20 (0.1 a day). Grudges stop drifting at −25, so a real enemy stays an enemy.
- **Faces:** throughout the UI a mood mask shows Favor at a glance, from angry to euphoric.

## Influence

How much **sway** a contact has in their world, from 0 to 100. Each archetype has a usual level (a lord 55, a herbalist 15; see [Archetypes](Archetypes-and-Traits.md)), and Influence drifts back toward it.

- **What it does:** services need a minimum Influence ("lacks the influence for this"), stronger patrons pay more for contracts (0 → −10%, 100 → +10%), patronage is stronger (75% to 125% strength), only the powerful hire bounty hunters, and Influence decides who wins feuds and schemes.
- **Above the usual level** it drifts down by 0.2 a day. **Gains you cause are held for 30 days** before they start to drift, so helping someone grow is lasting.
- **Below the usual level** it recovers by 5% of the gap a day (at least 0.2), so someone knocked far down climbs back quickly at first. A huntmaster knocked from 18 to 2 gets back about 0.8 the first day, and less each day after.
- **The world moves it too:** town situations (a raid, a good harvest, a siege), crises, conquests, AI battles, feuds and schemes. These changes land in full. A quarter of each also moves their *usual* level (at most ±10 in 30 days, and never more than 12 from their kind's base), so a guildmaster whose roads are always ambushed really does decline.
- **Spent on purpose:** a contact can spend Influence to pay for a town situation, a scheme, or one of the two [pinnacle services](Services.md#pinnacle-services) they do for you. Spending doesn't lower their usual level.
- **Words:** Minor (0–19), Modest (20–39), Notable (40–59), Powerful (60–79), Eminent (80+).

## Standing

Your overall standing with a contact, mixing their Favor with their faction's view of you:

> **Standing = Favor + ½ × (faction relation − 50)**

Hardliners weigh the faction more (×1.3), turncoats less (×0.5). Standing gates most services and the [rank ladders](Ranks.md), and sets the tone of a patron's contract introduction (cold at −15 or below, friendly above +20).

## Known and hidden

- **Contacts start unknown.** Walking into a town meets its public figures: lords, elders, viziers, castellans, priors, guildmasters and drillmasters. **Fences, thief-takers, huntmasters, herbalists and scholars work out of sight** (the town's Contacts dialog says how many): you meet them through an introduction, by taking their contract, by letter, by following a [tavern trail](News-Letters-and-Chronicle.md#tavern-talk), from a gang ledger found on a bandit, or through a recruit who knows them. Your [origin](People-You-Bring.md#origin-networks) may start you with a few acquaintances.
- **Traits start hidden.** You learn them from your first success for someone, a want fulfilled, a gift they love, like or refuse, a sale to them (or their refusing to buy), a private job, a historian or monk in your company, or an intrigue you won against them. Some show themselves when they make a difference: a service whose price a hidden trait changed, a pinnacle service, recruits from a trait's own circle, or a house's heraldry sold in the town of a lord who hates that house.

## Links and ripple

Contacts know each other: **ally** (60+), **friend** (20+), **neutral**, **rival** (−20 or below) and **enemy** (−60 or below). When a contact's Favor changes because of you, **half of it ripples one step**, scaled by link strength: their allies and friends move the same way, their rivals and enemies the opposite way. A big ripple leaves a memory ("Heard you helped their ally Konrad").

Where links come from:
- a noble house's lords are kin (allies), and so are a city-state's viziers; a town's councilmen are friends
- each councilman answers to a lord of the house that owns the town (a friend)
- elders and guildmasters have trade partners in the nearest towns by road (friends)
- every lord resents one lord of each other house: a rival, or an enemy if the houses aren't allied
- inside every house, city-state and council, one pair are rivals
- a fort's staff serve their house's lords; every other extra knows someone on their town's council (or a vizier); a town's fence is the council's rival and its thief-taker's enemy

Links change with play: working against someone for a patron sours those two on each other, and links pushed to −80 start [feuds](The-Living-World.md#feuds).

## Memories

Each contact remembers the last five things your company did that mattered to them ("You saved their caravan", "Saw you sell our dead men's shields in our own square"). Memories show on their ledger card ("They remember"), and the latest on their tooltip.
