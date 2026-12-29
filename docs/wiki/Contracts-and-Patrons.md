# Contracts and Patrons

Every contract on a town's board comes from a person: its **patron**. The mod picks the patron among the faction's contacts when vanilla creates the contract, and makes that person the employer you talk to.

## Who becomes your patron

- **Fit:** each archetype prefers certain contract kinds (a guildmaster escorts caravans, a prior roots out the dead, a lord fights battles). A matching patron is much more likely.
- **Influence:** more influential contacts hand out more work.
- **Caps:** one contact is the patron of at most one open contract at a time, or two once your Standing with him reaches +40. (Separately, [rank 2](Ranks.md) with a noble house lets the house as a whole keep a second contract open for you.)
- **Asking:** the **Work** service and **Private Job** pick the patron directly: you choose who you work for.

The contract tooltip says who offers it, how he feels about you, who the contract hurts, and any trait that changes the terms:

> Your contact **Count Erhard von Gota** is Friendly toward you (Standing +34).
> Against: **Baron Giselher von Grauwall** (enemy of Count Erhard von Gota). Baron Giselher von Grauwall will not forget it.
> Impatient: Pays 20% more, 20% shorter deadlines.

## Terms

- **Pay:** a patron's traits (Gambler, Impatient, Generous, Dishonest, Influential) and his Influence (0 → −10%, 50 → 0, 100 → +10%) change the pay. A [rank](Ranks.md) with his house adds 5–20%. A [private job](Services.md) adds 25%.
- **Deadline:** Impatient patrons give 20% less time, Generous ones 10% more.
- **Tone:** the contract's opening uses the patron's Standing with you (cold, neutral or friendly), not just the faction's.

## Outcomes

When a contract ends, the mod looks at what the contract itself did to the faction's relation and classifies it:

```mermaid
flowchart LR
    A[Contract ends] --> B{What did it do?}
    B -- relation rose --> S[Success]
    B -- rose a little --> P[Poor job]
    B -- fell --> F[Failure]
    B -- you broke it --> C[Cancelled]
    S --> R[Patron Favor and Influence move]
    P --> R
    F --> R
    C --> R
    R --> RP[Up to half ripples to his friends and rivals]
    R --> T[The contract's target, if any, loses Influence]
    RP --> W[Word Travels dialog]
    T --> W
```

| Outcome | Patron Favor | Patron Influence | Target's Influence |
|---|---|---|---|
| Success | +10 | +4 | −4 |
| Poor | +4 | +1 | −1 |
| Failure | −15 | −2 | +2 |
| Cancelled | −10 | 0 | 0 |

All values scale with the contract's difficulty (easy ×0.75, medium ×1, hard ×1.5). A private job multiplies them again (×1.5 good, ×2 bad).

- **Word Travels:** after each outcome a dialog lists everyone whose Favor moved, the patron and the ripple to his friends and rivals.
- **Your first success** for a patron reveals one of his hidden traits.
- **Working against someone:** some contracts also hurt a contact. See [below](#working-against-someone).
- **Feuds:** work for one side of a [feud](The-Living-World.md#feuds) pushes the feud's score toward that side.
- **A town defense that fails** may cost the patron his life (30%).

## Working against someone

Some contracts hurt a contact as well as helping your patron. The tooltip names him ("Against: Baron Giselher von Grauwall").

| Contract | Who it hurts |
|---|---|
| Raiding a house's caravans, privateering | a lord of that house (your patron's own rival there, if he has one) |
| Burning a town's outlying buildings | the town's most influential elder |

- **When the job fails**, the target gains a little Influence (the +2 in the table): your failure is his win. Nothing else changes for him.
- **When it goes well for your patron** (success or a poor job), the victim loses Influence (the *Target's Influence* column above) and Favor (half of your patron's gain), unless he was already your patron's rival and the ripple reached him. He remembers it.
- **Your patron and the victim sour on each other** (−10 to their link). Pushed to −80, that link starts a [feud](The-Living-World.md#feuds).
- **Grateful patrons:** a Vindictive patron gains 50% more Favor from such work, and one who hates the victim's house 25% more.
- **Deliveries:** when a delivery is for a contact, he gains a little Favor too (+2.5, scaled by difficulty) when it arrives safely.

## Work you don't take

Offers don't wait forever:

- **Work you asked for and never took up** costs the contact 5 Favor and a memory: "Asked for work, then never came".
- **Other offers that expire** go to the **rival company** (a named mercenary company): if it does well, the patron's Influence rises a little; if not, it falls. The Chronicle says which company it was.
