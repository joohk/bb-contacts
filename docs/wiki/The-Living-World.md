# The Living World

The world doesn't wait for you. Contacts rise and fall, die and are succeeded, feud and scheme, and big events move their fortunes. Most of it happens whether or not you're there; you hear about it by [letter and tavern talk](News-Letters-and-Chronicle.md).

## Town situations move people

When vanilla puts a situation on a town, the contacts there gain or lose Influence:

| Situation | Who gains | Who loses |
|---|---|---|
| Ambushed trade routes | fence +5, thief-taker +2 | guildmaster −5, elder −2 |
| Safe roads | guildmaster +3, thief-taker +2 | fence −3 |
| Well supplied | guildmaster +3, elder +1 | |
| Short on food, drought | herbalist +2 | elder −3 |
| Good harvest | elder +3 | |
| Sickness | herbalist +4, prior +3 | elder −2 |
| Greenskins | castellan +4, drillmaster +3, lord +2 | elder −3 |
| Raided | castellan +3, drillmaster +3 | elder −4, guildmaster −3 |
| Besieged | castellan +5, drillmaster +3 | elder −3 |
| Mustering troops | drillmaster +4, castellan +2, lord +2 | |
| Disbanded troops | fence +2 | drillmaster −2 |

…and more (26 situations in all). A situation the town **already has** (a renewal, or a second stack) is old news: it moves Influence by **a quarter** as much. Raids always count in full, since each is a new attack. Some situations also make people **ask for help**: see [Wants](Wants-and-Favors.md).

## Raids have a culprit

A raid records **who did it**. The town's most influential elder or castellan wants reprisal: beat that faction's men within 15 days. If the same house raids his town twice within 60 days, he comes to **hate that house** (the trait is earned in play). A raid by a house whose lord is the town's liege's rival starts a **blood feud**.

## Feuds

Two contacts at odds settle it over weeks. A feud has two sides, a score from −100 to +100, and a deadline.

| Feud | Between | Starts when | Lasts | Stakes |
|---|---|---|---|---|
| **Trade Dispute** | guildmasters or elders of different towns | each new ambush on a town's trade road sours one of its guildmasters or elders on a trade partner elsewhere (−10); at −40 the dispute starts | 20–30 days | ±10 Influence |
| **Blood Feud** | lords of houses not allied | a raid by a rival house, a lord link pushed to −80 | 30–45 days | ±15 Influence; 35% the losing lord dies |
| **Border War** | top lords of two houses | civil war breaks out | 30–40 days | ±10 Influence; +5 relation with the winner if you helped |
| **Intrigue** | any two contacts with Influence 40+ | a rivalry pushed to −80, or boiling over | 15–25 days | ±15 Influence; if you backed the winner, the loser's secrets come out |

```mermaid
stateDiagram-v2
    [*] --> Running: a trigger, or a rare roll among rivals (−40 or worse)
    Running --> Running: each day (Influence A − Influence B) ÷ 20 ± 3
    Running --> Running: your contracts +20 success, +8 poor, −10 failure, +10 against the other side
    Running --> Running: AI battles between their men ±10
    Running --> Won: score reaches ±100, or the deadline passes at ±20 or more
    Running --> Stalemate: deadline passes between −20 and +20
    Won --> [*]: winner gains, loser loses, you are thanked or remembered
    Stalemate --> [*]
```

- At most three feuds run at once, and a contact is in at most one.
- **When a feud ends, the quarrel is spent:** however it ended, the two cool to at least neutral (a link of 0), and won't feud with each other again for 60 days.
- **You take a side** by working for one of them: your side is the one your successful jobs helped most (a failed job moves the feud but never picks your side). If your side wins, the contact you helped gains **+15 Favor** (ripples) and the side you opposed loses **20**. If your side loses, −5.
- **Where to see it:** a situation named after the feud (**"Blood Feud: A against B"**, "Trade Dispute: …") in both home towns while it runs, and a line on both contacts' pages ("…has the upper hand, 12 days left").

## Schemes

A contact with Influence 30+ and a rival may **plot** against him: about 5% a day somewhere in the world, at most four at once, each contact once per 20 days (Vindictive twice as often).

- **You hear of it** through a letter from a friend of the target, or a paid tavern rumor in either town.
- **Then on either contact's page:**
  - **Warn the target:** +6 Favor with him; half the time the schemer hears it was you (−6).
  - **Help the schemer:** +6 Favor and 150 crowns; half the time the target hears (−8).
- **After five days it resolves:** each side rolls Influence ÷ 10 six-sided dice. A warning adds 2 dice to the target, help adds 2 to the schemer, and Respected adds 2 to the target. The schemer always spends 4 Influence.
  - Success: the target loses 6 Influence and their link worsens.
  - Exposed: the schemer loses 3 and the link worsens more.
  - A link that falls to −80 starts a feud.
- **Some schemes are deadly:** against a weak contact (Influence 15 or less, link −60 or worse, not warned, no contract of his open), there's a 15% chance he dies "in a suspicious accident".

## The rival company

A named mercenary company (taken from vanilla's company names) works the same ground as you:

- It takes the offers you let expire.
- About a third of the time, it does what someone asked of you after the deadline passes (−2 Favor with him).
- Contacts who come to rely on it hire it as their bounty hunters.

## Sponsored situations

A contact who is 8 or more above his usual Influence may **spend** it on his town, about 4% a day (at most two a week world-wide):

| Contact | Pays for |
|---|---|
| Guildmaster | a seasonal fair, or a well-supplied market |
| Elder | a local holiday |
| Lord | mustering troops (in war or crisis only) |
| Castellan | safe roads |
| Thief-taker | public executions |
| Huntmaster | a hunting season |
| Vizier | bread and games |
| Prior | witch burnings |

It costs the contact Influence now, but 40% of the cost raises his usual level for good. The situation's tooltip says **"Arranged by X"**. Well Supplied and Safe Roads, which have no length of their own, last 3 days. A sponsor won't pay for those two where a contract's ambush is in place, since they would clear it.

## Crises and conquest

- **Crises:** when a greater evil begins, some people's stars rise and others' fall, and half of it reverses when it ends.
  - Civil war: castellans +6, drillmasters +5, lords +4, fences +3; guildmasters −4. It also starts a border war.
  - Greenskin invasion: castellans +6, drillmasters +4, huntmasters +2; elders −4, guildmasters −2.
  - Undead scourge: priors +8, herbalists and scholars +3; elders −3.
  - Holy war: viziers +5, priors +4, lords +2.
- **Conquest:** when a town changes hands, the old house's lord there loses 10 Influence and the conqueror's top lord gains 5. One elder stays loyal to the old house: a −30 link to the new lord.

## Rise, fall and succession

- **Rise:** a lord at Influence 85+ for 20 days, for whom you've had two successes, is **raised**: Baron → Count → Duke (one Duke per house). The name changes on the character, his rivals lose face, and he writes to thank you.
- **Fall:** a contact at Influence 5 or less for 15 days has fallen from grace, and the Chronicle notes it.
- **Deaths:** councilmen can die when their town is raided (15%), council patrons (lords, elders, viziers) when a defense fails (30%), lords in lost blood feuds, lords, elders and viziers in deadly schemes (never while a contract of theirs is on offer or under way), and after the first 150 days lords, elders and viziers of old age. An **heir** takes the dead man's place, with half the goodwill you'd earned and every grudge. The heir also takes over his contracts, the brothers tied to him, wants that named him ("a job for a friend"), and papers or heirlooms that concern him.
- **Contested succession:** when a lord dies, a kinsman with 60% of the dead lord's Influence may contest the heir for 10 days. Both write to you. **Back a claim** on either page (+10 Favor with that claimant, −10 with the other). Whoever you backed wins (otherwise the stronger): +50% of the dead lord's Influence, and lasting bad blood with the loser.
