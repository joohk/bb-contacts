# The Battlefield

Who you fight, and who you fight beside, matters to the people who own those men.

## Every warband has an owner

Parties sent out by factions are stamped with an **owner** and a **home**:

| Party | Owner (the first of these the town or faction has) |
|---|---|
| Caravans, ships | guildmaster, elder, vizier |
| Supply trains | guildmaster, castellan, elder, vizier |
| Militia | drillmaster, elder, vizier |
| Peasants and refugees | elder, prior |
| Patrols, garrisons | castellan, drillmaster, lord, vizier |
| Other troop movements | castellan, lord, vizier |
| Armies | a lord of the house (a castellan if the house has no lord you could know; a vizier for a city-state) |

The map tooltip names him: *"Manfred the Younger's people, out of Lydersted"*. Parties of someone you haven't met say *"They answer to someone in Lydersted you haven't met"*.

## What a battle does

```mermaid
flowchart TB
    B[Battle ends] --> K{Whose men?}
    K -- you killed an owner's men --> KM["Owner: −3 Favor, −1 more per kill (max −12, ripples)<br/>−3 Influence if the party died"]
    K -- you fought beside an owner's men --> FB["Owner: +4 Favor"]
    K -- you saved his caravan --> SC["Owner: +6 Favor"]
    B --> D{Near a town?<br/>within 6 tiles}
    D -- you beat bandits, barbarians, beasts,<br/>greenskins, the dead or nomads --> DF["The town's defenders:<br/>+3 Favor, +2 Influence"]
    B --> WR{Writ in force?}
    WR -- you beat the house's enemies --> WF["Writ-giver: +3 Favor per band (max 15)"]
    KM --> WT[Word Travels dialog]
    FB --> WT
    SC --> WT
    DF --> WT
    WF --> WT
```

![Word Travels after a fight near a town](images/word-travels.jpg)

- **Defenders** are the town's castellan, drillmaster, elders, guildmaster, lord and vizier.
- **Parties lost to others:** a party lost to anyone but you (off-screen, or beside you in your battle) costs its owner 2 Influence. A robbed caravan also brings **Ambushed Trade Routes** to its town for 4 days; another robbed caravan renews it as old news. A new ambush can sour the town's guildmasters and elders on their trade partners and start a [trade dispute](The-Living-World.md#feuds).
- **Loot** remembers the battle (see [Gifts, Loot and Items](Gifts-Loot-and-Items.md#where-loot-came-from)), and papers may drop.

## Troubles: beat what a town is suffering from

When you win within **10 tiles** of a town against what its hardship is about, the whole town is grateful: every contact there you know gets **+2 Favor**, those the hardship was hurting get **+2 Influence**, and the hardship's remaining days are **halved**. Once per town every 5 days.

| Town hardship | Beat |
|---|---|
| Greenskins | orcs or goblins |
| Ambushed Trade Routes | bandits, nomads or barbarians |
| Unhold Attacks, Disappearing Villagers, Terrifying Nightmares | beasts |
| Terrified Villagers | the undead |
| Abducted Children | beasts or the dead |
| Raided | whoever raided the town |
| Besieged | any enemy |

During a greenskin invasion or an undead scourge, every town counts as troubled by them.

## Trade wars: caravans

| You… | Fences nearby | Guildmasters nearby | Thief-takers nearby |
|---|---|---|---|
| **raid a caravan** | +3 Favor, +1 Influence (goods to move) | −2 Favor | −2 Favor |
| **save a caravan** | −1 Favor | +2 Favor | |

"Nearby" is within 15 tiles of the fight; the caravan's owner reacts as usual on top. **Feuds through battle:** destroying a feud side's men pushes the feud 10 toward the other side, and fighting beside a side's men pushes it 10 toward that side. In a [trade dispute](The-Living-World.md#feuds), raiding one guild's caravans helps the rival guild.

## Writs

A lord or vizier can grant a **Writ** (see [Services](Services.md)): 14 days, 300–600 crowns and 10 Favor.

- Every enemy band of the house you beat earns the writ-giver **+3 Favor** (at most 15).
- **Attacking a faction not allied with the house costs no lasting relation**: vanilla's "Attacked them" penalty applies during the battle and is restored afterwards, and the −0.5 per kill is waived.

## AI battles

The world's own fights count too. When an owned party beats outlaws, its owner gains 2 Influence. When it beats another house's owned party, its owner gains 3 and the loser's owner loses 4, and a [feud](The-Living-World.md#feuds) between the two moves by 10.

## Champion bounties

Thief-takers, castellans and lords (Influence 30+) sometimes post coin, **200–500 crowns**, on the **named champion** of a raiding band near their home. The band is marked on your map. Kill the champion in battle and the coin is yours, along with the usual want reward; his named gear remembers who carried it. If the champion falls in someone else's fight, or the band leaves the roads (raiding bands go home after a few days), the bounty lapses.
