# Trade and Economy (work in progress)

> **This page is a tuning sheet, not final rules.** It lists everything that earns **crowns**, **Favor** (a contact's opinion of you) or **Influence** (their own sway) from them, with today's numbers. The numbers will change as people play. If something feels too generous, too stingy or too grindy, say which line and why ([open an issue](https://github.com/joohk/bb-contacts/issues)); that's exactly the feedback we need. Every number here is a named setting in the mod's files, mostly `config.nut` (`Config.Trade` is in `trade.nut`, the beast parts in `pinnacle.nut`), so changing one is a one-line edit.

## The three currencies

| | What it is | What spends it | Ways to earn it |
|---|---|---|---|
| **Crowns** | your money | fees for ranks, Pardons, Writs, Intel, the Back Room | contracts, selling to contacts, some wants and letters |
| **Favor** | how one contact feels about you, −100 to +100 | services cost Favor | contracts, wants, gifts, battles beside them |
| **Influence** | how much sway the contact has, 0 to 100 | gates services; pinnacle services spend some | contracts for them, wants, beast parts (huntmaster), town events, feuds |

**The model, after *Star Traders: Frontiers* (STF):**
- **Selling ordinary goods** to a contact pays crowns and changes nothing else.
- **"Intel-like" goods,** which in this mod means a huntmaster's beast parts, pay fewer crowns but raise the contact's Influence.
- **Giving** earns Favor, and Influence for intel-like goods.
- **Favor from gifts is capped,** so you can't buy a friend with money alone. STF works the same way.

## Trading with a contact (their page → Trade with them…)

You pick each kind of item and choose **sell one, sell all, give one or give all**. The tooltip on every button shows exactly what you'd get.

| | Crowns | Favor | Their Influence | Setting (`Config.Trade` / `Config.Stash`) |
|---|---|---|---|---|
| **Sell** something they love | 60% of its value | none | none | `SellShare.love = 0.6` |
| **Sell** something they like | 45% of its value | none | none | `SellShare.like = 0.45` |
| **Sell** something they're neutral about | they won't buy it | | | |
| **Sell** a huntmaster a beast part from your hunts | 40% of its value | none | half the part's points | `PartsSellShare = 0.4`, `PartsSellInfluenceShare = 0.5` |
| **Give** one item | none | value ÷ 250 × taste (love ×2, like ×1.25, neutral ×0.75), between 1 and 8 | none (see below) | `GiftValuePerFavor = 250`, `GiftMin = 1`, `GiftMax = 8` |
| **Give** several of a kind at once | none | as one gift worth their total value (still 1 to 8) | | |
| **Give** a huntmaster beast parts from your hunts | none | as above | the parts' full points | [beast parts table](Gifts-Loot-and-Items.md#beast-parts-for-the-huntmaster) |
| **Give** something they love worth 1,500+ | none | as above | +2 (they show it off) | `ShowOffValue = 1500` |

Limits:
- **Gifts never lift Favor above +40** (`GiftCeiling`); deeds do the rest.
- **Gifts lose effect when repeated:** a second gift within 7 days counts half, a third a quarter (`GiftRepeatDays = 7`).
- **Influence gains shrink as Influence rises:** a gain is multiplied by (1 − Influence ÷ 120), so at 60 you get half and at 90 a quarter. The gain holds for 30 days, then drifts back (`InfluenceHoldDays = 30`).
- **Relevance:** beast parts count 1.5× while the huntmaster's own town has a beast hardship or a hunting season (`PartsRelevanceMult = 1.5`).
- **Selling or giving reveals** a hidden taste, the way a gift always has.

## Other ways Favor and Influence move

### Work and wants
| | Favor | Influence |
|---|---|---|
| Contract success for a patron | +10 | +4 (the contact it hurt loses 4) |
| Contract failure | −15 | −2 |
| A want fulfilled | +15 (ripples to friends and rivals) | +4 |
| A patron arc finished | +15 | +6, plus 600–1,000 crowns |

### Battles ([The Battlefield](The-Battlefield.md))
| | Favor | Influence |
|---|---|---|
| You kill a contact's men | −3, and −1 more per kill (at most −12) | −3 if the party is wiped out |
| You fight beside their men | +4 | |
| You save their caravan | +6 | |
| You win near a town (within 6 tiles) against bandits, barbarians, beasts, greenskins, the dead or nomads | its defenders +3 | its defenders +2 |
| **Troubles:** you beat what a town's hardship is about (within 10 tiles) | every contact there you know +2 | those the hardship hurt +2, and the hardship's remaining days are halved |
| **Trade wars:** you raid a caravan (contacts within 15 tiles) | fences +3; guildmasters and thief-takers −2 | fences +1 |
| **Trade wars:** you save a caravan | guildmasters +2; fences −1 | |
| You destroy a feud side's men, or fight beside them | the feud moves 10 toward the other side, or toward them | |

### Services (what Favor and Influence buy)
| Service | Favor cost | Influence spent |
|---|---|---|
| Work, Private Job | none | none |
| Rank | 5–20 by rank (plus a fee) | none |
| Patronage, Recruits, Intel, Introduction | 6, 8, 3, 10 | none |
| Pardon, Writ, Back Room | 12, 10, 10 (plus crowns) | none |
| **Famed Arms** (huntmaster) | 15 | 20 |
| **A Trained Eye** (drillmaster, castellan) | 15 | 10 |

### Drift
- **Favor:** beyond ±20, Favor moves 0.1 a day back toward ±20. Grudges settle at −25 and stay.
- **Influence:** above the usual level it drifts down 0.2 a day, after the 30-day hold. Below it, it recovers 5% of the gap a day (at least 0.2).
- **The usual level itself:** a quarter of world-driven changes move it, at most ±10 in 30 days and never more than 12 from the kind's base.

## Open questions (tell us what you think)
1. Should selling ever earn a little Favor? In STF it doesn't. A small "good customer" bonus would make selling to contacts more attractive than shops.
2. Are 60% and 45% the right prices against your town's shops?
3. Should other contact types have "intel-like" goods too? Papers already have their own rules; a prior might value relics, and a scholar legendary finds.
4. Beast-part points follow each beast's Strength ÷ 8. Is reaching Influence 50 for Famed Arms too slow or too fast?
5. Should a sale also nudge the buyer's **rivals'** Influence down?
6. Troubles and trade-war rewards: too small to notice, or about right?
