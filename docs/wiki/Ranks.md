# Ranks

Each noble house and each city-state has a **ladder of four ranks** for your company. A rank is granted by a **sponsor** (a lord or vizier for any rank; a castellan for ranks 1–2) through the **Rank** service. It needs your Standing with that sponsor (+20 to ask at all), the sponsor's Influence (30+), the faction's relation with you, a fee, and some of the sponsor's Favor. A sponsor who is your [patron](Wants-and-Favors.md#patron-arcs) asks a quarter less Favor.

## Noble houses

| Rank | Title | Standing | Relation | Fee | Favor | Perks (cumulative) |
|---|---|---|---|---|---|---|
| 1 | **Hired Blades** | +20 | 50+ | 500 | 5 | +5% pay on the house's contracts |
| 2 | **Retained Company** | +40 | 60+ | 1,500 | 10 | +10% pay; the house may keep **two** contracts open for you at once (vanilla allows one per house) |
| 3 | **Sworn Company** | +60 (lord) | 70+ | 3,000 | 15 | +15% pay; good relations fade half as fast |
| 4 | **Household Company** | +80 (lord) | 80+ | 6,000 | 20 | +20% pay; squires, bastards and adventurous nobles recruit in the house's towns; failed contracts cost half the relation |

## City-states

| Rank | Title | Standing | Relation | Fee | Favor | Perks (cumulative) |
|---|---|---|---|---|---|---|
| 1 | **Contracted Company** | +20 | 50+ | 500 | 5 | +5% pay |
| 2 | **Licensed Company** | +40 | 60+ | 1,500 | 10 | +10% pay; traders in their city sell for 5% less |
| 3 | **Vizier's Blades** | +60 (vizier) | 70+ | 3,000 | 15 | +15% pay; gladiators and southern assassins come to recruit |
| 4 | **Gilded Company** | +80 (vizier) | 80+ | 6,000 | 20 | +20% pay; rarer goods in their city's shops |

## Keeping a rank

```mermaid
stateDiagram-v2
    direction LR
    None --> Rank1: sponsor grants
    Rank1 --> Rank2: sponsor grants
    Rank2 --> Rank3: a lord or vizier grants
    Rank3 --> Rank4: a lord or vizier grants
    Rank4 --> Rank3: relation below 80 for 7 days
    Rank3 --> Rank2: relation below 70 for 7 days
    Rank2 --> Rank1: relation below 60 for 7 days
    Rank1 --> None: relation below 50 for 7 days
    Rank4 --> None: you attack the house
    Rank3 --> None: you attack the house
    Rank2 --> None: you attack the house
    Rank1 --> None: you attack the house
```

- **Losing a rank** sends a letter, and the Chronicle notes it.
- **With Hardened,** attacking costs your ranks only if you chose the fight, once the battle is over ([details](FAQ.md)).
- **Where perks show:** local perks (noble rank 4, city-state ranks 2–4) appear as a situation named after your rank (for example "Household Company of House Grauwall") in the faction's towns, for as long as you hold it. Your rank shows on sponsors' pages, their ledger cards, and the vanilla relations screen.
