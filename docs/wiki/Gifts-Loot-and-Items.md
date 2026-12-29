# Gifts, Loot and Items

What you carry matters to people.

## Trading with a contact

On a contact's page, **Trade with them…** lists what they'd take from your stores, grouped by kind ("Unusually Large Wolf Pelt ×3"), papers and heirlooms first, then by how much they'd like them, four kinds to a page. Pick one to see exactly what it earns, then:

| Button | What you get |
|---|---|
| **Sell one / Sell all** | Crowns, for what they like (45% of its value) or love (60%). Selling doesn't change Favor, and they won't buy what they don't care for (they'd still take it as a gift). [Intel](#intel-what-your-battles-loot-tells) they take pays 40%, and gains them half the Influence a gift of it would bring. |
| **Give one / Give all** | Favor, by their taste (several at once count as one gift); for intel they take, Influence too |

Every button's tooltip shows the crowns, Favor and Influence before you choose. Papers and heirlooms keep their own actions (give back, show the liege, sell to a rival). If they asked for these very items as a [want](Wants-and-Favors.md), the page says so: hand them over from their page to fulfil it. The numbers are on the [work-in-progress economy page](Trade-Economy-WIP.md).

![What a contact would take from your stores, grouped by kind](images/trade-list.jpg)

![One kind of item: sell or give one or all, with the yield shown first](images/trade-item.jpg)

## Gifts

Every contact has **tastes**, from their archetype (which you can see) and their traits (which you may not know yet):

| Contact | Loves (×2) | Likes (×1.25) | Refuses (−2 Favor, item kept) |
|---|---|---|---|
| Huntmaster, or Woodsman | trophies (pelts, hides, scales, glands…) | | |
| Prior, or Pious | relics (chalice, silver bowl, bust, crown, tome, amber) | | vice (happy powder, figurines), reagents |
| Scholar, or Learned | relics, tomes and curiosities | | |
| Herbalist | reagents (glands, saliva, herbs, witch hair, resin…) | | |
| Castellan, Drillmaster, or Old Soldier | named arms | | |
| Greedy | valuables (gems, pearls, rings, coins, silverware…) | | |
| Lord, Vizier, Guildmaster, Fence | | valuables, named arms | |
| Underworld | | vice, valuables | |
| A contact who hates a house | that house's heraldry | | |
| Anyone of a house | | | their own house's shields ("That was carried by one of ours") |

**How much Favor:** item value ÷ 250 × taste (love 2, like 1.25, other 0.75), between 1 and 8.

- A second gift within 7 days counts half, a third a quarter.
- **Gifts never lift Favor above +40**: deeds make allies.
- A loved gift worth 1,500 or more also gives +2 Influence (they show it off).
- A gift they love, like or refuse reveals the trait behind the reaction (a sale does too).
- Scholars, herbalists and priors who love a gift share what they know (a free Intel), at most once every 10 days each.

The offer list ranks items only by what you could know (archetype tastes and known traits), so it never gives away a hidden trait.

## Intel: what your battles' loot tells

**Intel** is what you loot after a battle that tells something about who dropped it: **treasures** (gems, coins, chalices, tomes…), **ingredients** (beast parts, reagents) and **trade goods**. Weapons, armor, shields, helmets, tools, ammunition, potions and food are not intel: they carry no tale.

Intel is about **the enemy who dropped it**, and each kind of contact wants word of certain enemies only. Its tooltip says both: *"Intel on brigands: thief-takers, fences, guildmasters and village elders take it."*

| Intel on | Dropped by | Taken by | Counts half again while their town suffers |
|---|---|---|---|
| **Brigands** | brigands and their camps | thief-taker, fence, guildmaster, village elder | ambushed trade routes, a raid, a siege |
| **Nomads** | desert nomads | vizier, thief-taker, guildmaster | ambushed trade routes, a raid, a siege |
| **Barbarians** | northern barbarians | lord, castellan, thief-taker | ambushed trade routes, a raid, a siege |
| **Greenskins** | orcs and goblins | lord, castellan | greenskins, a raid, a siege |
| **The dead** | the undead: skeletons, wiedergänger, vampires, geists, barrowkin | prior, scholar | terrified villagers, abducted children, a siege |
| **Beasts** | beasts: wolves, webknechts, nachzehrers, unholds, lindwurms… | huntmaster, herbalist, village elder | unhold attacks, disappearing villagers, terrifying nightmares, abducted children, a hunting season, a siege |
| **A house's soldiers** | a noble house's or city-state's troops | lords and viziers **of other houses** | a siege |
| **Caravans and townsfolk** | caravans, militia, peasants | fence (stolen goods) | |
| **A legendary place** | anything taken at a legendary location | scholar | |

The same table by contact:

| Contact | Takes intel on |
|---|---|
| Lord | another house's soldiers, greenskins, barbarians |
| Vizier | another house's soldiers, nomads |
| Castellan | greenskins, barbarians |
| Drillmaster | nothing: they want recruits, not trinkets |
| Guildmaster | brigands, nomads |
| Village elder | brigands, beasts |
| Fence | brigands, caravans and townsfolk |
| Thief-taker | brigands, nomads, barbarians |
| Prior | the dead |
| Huntmaster | beasts |
| Herbalist | beasts |
| Scholar | the dead, legendary places |

**What intel earns.** On their page, **Trade with them…** lists it as *"Gemstones ×2 (intel on brigands)"*:
- **Given:** Favor by their taste, as any [gift](#gifts), and their **Influence** rises by the intel's points.
- **Sold:** 40% of its value in crowns, and half the points.
- **Points:** a beast part counts by the beast's strength (table below); any other intel counts its value ÷ 300, from 1 to 5 (a 1,200-crown gem is 4).
- **Half again** while the contact's own town suffers from those enemies (last column above).
- Gains shrink as Influence rises, like every gain, and hold for 30 days before drifting back.
- **Intel a contact takes is never refused:** a prior takes the dead's vampire dust, though reagents offend him.

**Intel on enemies they don't care about isn't theirs to take.** A prior isn't offered the gems you took from brigands. A contact who'd like or love the thing itself (a lord and gems, say) still trades it as goods: crowns and Favor, no Influence. Bought goods are never intel.

### Beast parts

Beast parts are intel on beasts whoever else was in the fight, and the way to build a huntmaster up to their [Famed Arms](Services.md#pinnacle-services) service (Influence 50; a huntmaster's usual level is 18). Each part counts by the beast's strength in the game's own spawn tables (its Strength ÷ 8):

| Parts | Beast (Strength) | Influence per part |
|---|---|---|
| Gossamer, Poison Gland | Webknecht (13) | 1.5 |
| Unusually Large Wolf Pelt, Adrenaline Gland | Direwolf (15–20) | 2 |
| Raging Hyena Fur, Acidic Saliva | Hyena (15–20) | 2 |
| Jagged Fangs, Nachzehrer Horn and Brain | Nachzehrer (10–25) | 2 |
| Serpent Skin, Glistening Scales | Serpent (20) | 2.5 |
| Parched Skin, Third Eye, Petrified Scream | Alp (30) | 4 |
| Sulfurous Rocks | Ifrit (13–70) | 4.5 |
| Witch Hair, Mysterious Herbs, Poisoned Apple | Hexe (50) | 6 |
| Unhold Hide, Giant Skull and Bones, Unhold's Heart | Unhold (50–70) | 6.5 |
| Thick White Fur | Frost unhold (60–70) | 7.5 |
| Ancient Wood, Glowing Resin, Heart of the Forest | Schrat (70) | 9 |
| Lindwurm Blood, Scales and Bones | Lindwurm (100) | 12.5 |
| Horn Plate, Severed Tentacle | Kraken (200) | 20 |

- **Per part, a lindwurm counts eight times a webknecht.** Per kill the gap is wider (about 19×), since small beasts drop a part less often.
- **Only your own kills count:** parts bought in a shop aren't intel (a huntmaster still buys them as goods).
- Parts a want of theirs is waiting for are kept back for the hand-over.

## Where loot came from

Intel remembers the battle: *"Taken from Brigand Raiders near Lydersted, day 84"* or *"Taken from Manfred the Younger's people…"*. So do papers taken from the dead, and a champion's named gear says *"…the champion you were paid to kill"*. Other gear carries no such line.

## Heraldry

House shields and surcoats show **"Bears the colors of House X"**.

- **Sold in a town of that house:** the people you meet there lose 2 Favor per item (at most 6 a day), and remember it once: "Saw you sell our dead men's shields in our own square".
- **Sold where a contact hates that house:** they gain 1 Favor per item (at most 4 a week), and their hatred is known from then on.
- **Given to a contact who hates the house:** a loved gift.

## Patronage trade

While a contact's **Patronage** runs in their town, trade their modifier touches builds their Influence: **+1 per 600 crowns, at most +4 per patronage**. Fences and thief-takers count your sales; huntmasters and herbalists count sales of trophies and reagents; everyone else counts your purchases. Each item counts once (no selling and buying back).

## Papers taken from the dead

Three kinds of document drop after victories. Shops won't buy them; their worth is to the right person.

| Document | Where it drops | Who wants it | What happens |
|---|---|---|---|
| **Sealed Dispatch of House X** | 25% after beating a house's or city-state's troops | **Buyers:** the author's rivals, and lords or viziers of houses not allied with them. **Back to:** the author, or kin in their house | Buyer +6 Favor, +2 Influence; author −4 Influence. Returned: +8 Favor, +2 Influence |
| **Gang Ledger** | 35% after burning a bandit or barbarian camp | **Buyers:** a thief-taker, or the fence's rivals | Names the nearest fence (you now know them, and one of their dealings). Buyer pays 100–300 crowns, +6 Favor; the fence loses face |
| **Hunter's Writ** | Always, from bounty hunters you beat | **Rival** of the issuer, the issuer's **liege**, or the **issuer** | Rival: issuer −8 Influence, rival +6 Favor. Liege: a Pardon for the grudge costs half. Issuer: pays 200–400 crowns, lifts the bounty, no hunters for 60 days |

Papers sold to a buyer lose value with age: about 3% of the effect a day, down to a quarter after about three weeks. Papers handed back to their author, and every Hunter's Writ, keep their full effect. One buyer takes at most three papers in 30 days (handing papers back to their author has no limit). When whoever wrote a paper is gone with no heir, a thief-taker (a ledger) or a lord or vizier (a dispatch or writ) takes it off your hands for nothing.

## Heirlooms

A lord, vizier or elder whose family piece was taken in a raid may ask for it back. **The camp really holds it**: a named weapon or armor renamed after the family ("The von Gota Family Sword", "Hubert's Family Hammer"), and its tooltip says whose it is.

| What you do | Effect |
|---|---|
| **Give it back** | 25 Favor in all (ripples), 6 Influence, a trait revealed, a memory |
| **Sell it to their rival** (link −20 or below) | Half its value in crowns, +10 Favor with the rival; the owner loses 5 Influence, and 50% of the time hears of it (−25 Favor) |
| **Sell it in a shop near their home** | −15 Favor with the owner |
| **Someone else burns the camp first** | The heirloom is lost |

- **One of your men may carry it:** the want stays open while a brother carries or wears the heirloom (the want says so), but put it back in your stores to hand it over.
- **If the owner dies,** their heir inherits the want. Papers and heirlooms that name someone who has died go to their heir, even several successions later.
