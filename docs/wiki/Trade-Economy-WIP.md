# Trade and Economy (work in progress)

> **This page is a tuning sheet, not final rules.** It lists everything that earns **crowns**, **Favor** (a contact's opinion of you) or **Influence** (their own sway) from them, with today's numbers. The numbers will change as people play. If something feels too generous, too stingy or too grindy, say which line and why ([open an issue](https://github.com/joohk/bb-contacts/issues)); that's exactly the feedback we need. Every number here is a named setting in the mod's files, mostly `config.nut` (`Config.Trade` is in `trade.nut`, the beast parts in `pinnacle.nut`, who takes which intel in `IntelSources`), so changing one is a one-line edit.

## The three currencies

| | What it is | What spends it | Ways to earn it |
|---|---|---|---|
| **Crowns** | your money | fees for ranks, Pardons, Writs, Intel, the Back Room | contracts, selling to contacts, some wants and letters |
| **Favor** | how one contact feels about you, −100 to +100 | services cost Favor | contracts, wants, gifts, battles beside them |
| **Influence** | how much sway the contact has, 0 to 100 | gates services; pinnacle services spend some | contracts for them, wants, intel from your battles, town events, feuds |

**The model, after *Star Traders: Frontiers* (STF):**
- **Selling ordinary goods** to a contact pays crowns and changes nothing else.
- **Intel,** the treasures, ingredients and trade goods you loot, pays fewer crowns but raises the Influence of a contact who takes intel on that enemy ([who takes what](Gifts-Loot-and-Items.md#intel-what-your-battles-loot-tells)).
- **Giving** earns Favor, and Influence for intel they take.
- **Favor from gifts is capped,** so you can't buy a friend with money alone. STF works the same way.

## Trading with a contact (their page → Trade with them…)

You pick each kind of item and choose **sell one, sell all, give one or give all**. The tooltip on every button shows exactly what you'd get.

| | Crowns | Favor | Their Influence | Setting (`Config.Trade` / `Config.Stash`) |
|---|---|---|---|---|
| **Sell** something they love | 60% of its value | none | none | `SellShare.love = 0.6` |
| **Sell** something they like | 45% of its value | none | none | `SellShare.like = 0.45` |
| **Sell** something they're neutral about | they won't buy it | | | |
| **Sell** intel they take | 40% of its value | none | half its points | `IntelSellShare = 0.4`, `IntelSellInfluenceShare = 0.5` |
| **Give** one item | none | value ÷ 250 × taste (love ×2, like ×1.25, neutral ×0.75), between 1 and 8 | none (see below) | `GiftValuePerFavor = 250`, `GiftMin = 1`, `GiftMax = 8` |
| **Give** several of a kind at once | none | as one gift worth their total value (still 1 to 8) | | |
| **Give** intel they take | none | as above | its full points: a beast part's from the [beast parts table](Gifts-Loot-and-Items.md#beast-parts), other intel its value ÷ 300, from 1 to 5 | `IntelValuePerPoint = 300`, `IntelPointsMin = 1`, `IntelPointsMax = 5` |
| **Give** something they love worth 1,500+ | none | as above | +2 (they show it off) | `ShowOffValue = 1500` |

Limits:
- **Gifts never lift Favor above +40** (`GiftCeiling`); deeds do the rest.
- **Gifts lose effect when repeated:** a second gift within 7 days counts half, a third a quarter (`GiftRepeatDays = 7`).
- **Influence gains shrink as Influence rises:** a gain is multiplied by (1 − Influence ÷ 120), so at 60 you get half and at 90 a quarter. The gain holds for 30 days, then drifts back (`InfluenceHoldDays = 30`).
- **Relevance:** intel counts 1.5× while the contact's own town suffers from those enemies (a beast hardship or a hunting season for beasts, a raid for brigands…; `IntelRelevanceMult = 1.5`).
- **Intel on enemies they don't care about isn't offered** to them, unless they'd like or love the thing itself; then it trades as goods, with no Influence.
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
| **Famed Arms** (huntmaster), **Famed Hideouts** (lord, vizier) | 15, plus 500 crowns, every 12 days | 20 |
| **A Trained Eye** (drillmaster, castellan) | 15 | 10 |

### Intel and famed places (settings to tune)
| | Now | Setting |
|---|---|---|
| Intel price | 100 crowns for one thing, an even step more per thing up to 300 for three (a scholar's single legendary place: 100–300 by distance); 3 Favor; every 5 days | `Services.Intel`: `CrownsMin = 100`, `CrownsMax = 300`, `FavorCost = 3`, `CooldownDays = 5` |
| What each kind knows, how far, how many | huntmaster camps and lairs 40 tiles; lord and vizier hideouts 25 (else court news); scholar a legendary place 60; everyone else news 100; at most 3 (scholar 1). The full list is on the [Services page](Services.md#intel) | `::Contacts.IntelKinds` (`config.nut`): `Places` or `News`, `Radius`, `Max`, `Fallback` |
| The same news again | not within 20 days | `Config.IntelNewsDays = 20` |
| Famed Arms / Famed Hideouts | 500 crowns, 15 Favor, 20 of their Influence, every 12 days, within 35 tiles; Influence needed 50 / 60 | `Services.FamedArms`, `Services.FamedHideouts` (`pinnacle.nut`): `Crowns`, `CooldownDays`, `Radius`, `Influence` |

### Drift
- **Favor:** beyond ±20, Favor moves 0.1 a day back toward ±20. Grudges settle at −25 and stay.
- **Influence:** above the usual level it drifts down 0.2 a day, after the 30-day hold. Below it, it recovers 5% of the gap a day (at least 0.2).
- **The usual level itself:** a quarter of world-driven changes move it, at most ±10 in 30 days and never more than 12 from the kind's base.

## Open questions (tell us what you think)
1. Should selling ever earn a little Favor? In STF it doesn't. A small "good customer" bonus would make selling to contacts more attractive than shops.
2. Are 60% and 45% the right prices against your town's shops?
3. Looted intel now goes to every kind of contact but the drillmaster, by the enemy it came from. Is value ÷ 300 (1 to 5 points) right against the beast parts' strength-based points?
4. Beast-part points follow each beast's Strength ÷ 8. Is reaching Influence 50 for Famed Arms too slow or too fast?
5. Intel: are three things a use and 100-tile news right? Does any kind of contact too often have nothing to tell?
6. Should a sale also nudge the buyer's **rivals'** Influence down?
7. Troubles and trade-war rewards: too small to notice, or about right?
