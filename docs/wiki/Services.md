# Services

A contact who thinks well of you can do things for your company. Each **service** has requirements (your [Standing](Core-Concepts.md#standing) with them and their [Influence](Core-Concepts.md#influence)), a **cost** in their Favor (and sometimes crowns, or some of their own Influence), and a **cooldown**. Ask on their page under **What can you do for me?** The ledger lists every contact's services and why one isn't ready ("Your Standing is too low (needs +30, you have +12)", "Lacks the influence for this (needs 40)", "Not again so soon (3 more days)").

Both lists show only what that kind of contact can ever offer: a herbalist's has no Rank, Writ or Famed Arms.

All of these numbers are first settings, to be tuned from play: if one feels off, say which.

![What a contact can do for you](images/services.jpg)

## All services

| Service | Who | Standing | Influence | Favor cost | Crowns | Cooldown | What it does |
|---|---|---|---|---|---|---|---|
| **Work** | anyone | +30 | — | none | — | 14 days | Their faction draws up a contract of the kind they prefer, with them as your patron; it appears with the town's other contracts |
| **Famed Arms** | huntmaster | +50 | 50 | 15, and 20 of their Influence | 500 | 12 days | Points you to a camp within 35 tiles that holds a **named** weapon, armor, helmet or shield, in a place you haven't found yet, and marks it on your map. See [Pinnacle services](#pinnacle-services) |
| **Famed Hideouts** | lord, vizier | +50 | 60 | 15, and 20 of their Influence | 500 | 12 days | The same for **human** hideouts only: the nearest brigand, barbarian or nomad camp within 35 tiles holding a named piece. See [Pinnacle services](#pinnacle-services) |
| **A Trained Eye** | drillmaster, castellan | +40 | 60 | 15, and 10 of their Influence | — | 10 days | They size up the recruits in town today: after you **try a man out**, the hiring screen shows the stars on his best talent (his best two if their Influence is 85+). See [Pinnacle services](#pinnacle-services) |
| **Private Job** | lord, vizier, guildmaster, fence, thief-taker, castellan | +45 | 40 | none | — | 30 days | Work only they offer: 25% more pay (also with the Agent follower), 3 more days to take it; success counts 1.5× and reveals a trait, failure costs 2× |
| **Rank** | lord, vizier (all ranks); castellan (ranks 1–2) | per rank | 30 | per rank (5–20) | per rank (500–6,000) | 7 days | Raises your company's rank with their house or city-state. See [Ranks](Ranks.md) |
| **Patronage** | anyone but scholars | +20 | 20 | 6 | — | 10 days | A town situation for 7 days with their discount (see [archetypes](Archetypes-and-Traits.md)), stronger the more Influence they have |
| **Recruits** | anyone | +25 | 35 | 8 | — | 14 days | Two recruits from their circle join the town's hiring roster at once; for 5 days more people come, many of their kind |
| **Intel** | anyone | 0 | 15 | 3 | 100–300 | 5 days | Up to three things of their line: the scouts mark places you haven't found, everyone else tells you the news of the towns around. See [Intel](#intel) |
| **Introduction** | anyone | +30 | 40 | 10 | — | 14 days | You meet one of their unknown friends or allies, who starts with up to +20 Favor (+10 more for lords if a noble rides with you) |
| **Pardon** | anyone with the right friend | +40 | 45 | 12 | 300 | 20 days | Talks a kinsman, ally or friend of theirs out of a grudge against you, starting with whoever put a price on your head; any bounty is called off. Half price if their liege has seen the hunters' writ |
| **Writ** | lord, vizier | +40 | 40 | 10 | 300–600 | 20 days | A 14-day commission against the house's enemies. See [The Battlefield](The-Battlefield.md#writs) |
| **Back Room** | fence | +30 | 30 | 10 | 200 | 15 days | The fence's black market in their town for 5 days: loot sells for 15% more, rarer goods, purchases 5% dearer |

Notes:

- **Favor costs don't ripple**: spending a contact's goodwill doesn't upset their friends.
- **Traits change prices**: Greedy contacts charge 20% more Favor and crowns; Influential ones need 20% less Influence. A contact who became your **patron** through a [patron arc](Wants-and-Favors.md#patron-arcs) charges a quarter less Favor.
- **A historian or monk** in your company has a 15% chance to read something hidden about the contact each time you pay for a service.
- **Seeing who can help:** the town list shows "(N ready)" next to each person, and their page's button says "What can you do for me? (N ready)".
- **More than four ready:** the services screen has buttons for four at a time; **More…** shows the next four. A ready service on another page says "under More".
- **"No work today":** if Work or a Private Job finds nothing to offer, it costs nothing, and you can ask again the next day.

## Intel

What a contact knows depends on their kind. **Scouts mark places:** the huntmaster any camp or lair, lords and viziers the human hideouts near their lands, the scholar a legendary place. **Everyone else tells news:** what is happening in the towns around, from the town events of their line. Each line names the town, how far and which way, what is happening, and the game's own description of it.

| Contact | Intel | Reach (tiles) | Most at once |
|---|---|---|---|
| **Huntmaster** | camps and lairs you haven't found: beasts, greenskins, the dead (roaming beast packs too, as "last seen", after the camps) | 40 | 3 |
| **Lord** | brigand and barbarian hideouts near their lands; with none near, court news | 25 (news 100) | 3 |
| **Vizier** | nomad hideouts near their lands; with none near, court news | 25 (news 100) | 3 |
| **Scholar** | a legendary place you haven't found | 60 | 1 |
| **Guildmaster** | trade news: where goods are cheap or scarce | 100 | 3 |
| **Drillmaster** | news of fighters: tourneys, contests, men looking for work, where blades are wanted | 100 | 3 |
| **Castellan** | war news: sieges, raids, troops on the move | 100 | 3 |
| **Village elder** | country news: harvests, shortages, trouble in the villages | 100 | 3 |
| **Prior** | news of the faithful: rites, processions, the sick | 100 | 3 |
| **Herbalist** | news of the sick and the wilds | 100 | 3 |
| **Fence, Thief-taker** | news from the back rooms: fires, hangings, roads | 100 | 3 |

Which town events each kind of news covers:

| News | Town events |
|---|---|
| **Court** (lord, vizier) | Tournament, Archery Contest, Bread and Games, Preparing a Feast, Ceremonial Season, Local Holiday |
| **Trade** (guildmaster) | Well Supplied, Warehouse Burned Down, Rich Veins, Full Nets, Good Harvest, Short on Food, Drought, Seasonal Fair, Collectors, Safe Roads, Ambushed Trade Routes, Mine Cave-in, Lost at Sea, Snow Storms, Sand Storm |
| **Fighters** (drillmaster) | Tournament, Archery Contest, Mustering Troops, Disbanded Troops, Refugees, High Spirits, Besieged, Raided, Greenskins |
| **War** (castellan) | Besieged, Raided, Greenskins, Mustering Troops, Disbanded Troops, Refugees, Conquered, Rebuilding Effort |
| **Country** (village elder) | Good Harvest, Short on Food, Drought, Sickness, Refugees, Abducted Children, Disappearing Villagers, Unhold Attacks, Terrified Villagers, Full Nets, Snow Storms |
| **Faith** (prior) | Ceremonial Season, Cultist Procession, Witch Burnings, Local Holiday, Sickness, Terrifying Nightmares |
| **The sick and the wilds** (herbalist) | Sickness, Drought, Hunting Season, Terrifying Nightmares, Good Harvest, Collectors |
| **Back rooms** (fence, thief-taker) | Warehouse Burned Down, Public Executions, Collectors, Ambushed Trade Routes, Raided, Slave Revolt, Safe Roads |

- **Price:** 100 crowns for one thing, 200 for two, 300 for three (a scholar's legendary place: 100 to 300, more the further it lies). Plus 3 Favor, every 5 days.
- **Only what you don't know yet:** places you've found yourself, or that a contact showed you, aren't named again. News from your own town isn't sold (you can see it), and the same town's same news isn't sold again for 20 days.
- **Nothing new:** the service isn't ready ("Knows of nothing new nearby") and costs nothing. Early in a campaign towns have few events, so some news-trading contacts have nothing to tell for the first days.
- Scholars, herbalists and priors who love a gift share their Intel for free, at most once every 10 days each ([gifts](Gifts-Loot-and-Items.md#gifts)).
- Not to be confused with **intel** from your battles, the loot a contact takes for Influence ([who takes what](Gifts-Loot-and-Items.md#intel-what-your-battles-loot-tells)).

## Pinnacle services

Famed Arms, Famed Hideouts and A Trained Eye are the top of the ladder. Besides 15 Favor, they spend some of the contact's own **Influence**: they call in favors for you. Few huntmasters, drillmasters or castellans start with that much sway, so you'll have to build it first: contracts and wants for them, and [intel](Gifts-Loot-and-Items.md#intel-what-your-battles-loot-tells) from your battles (for a huntmaster, [beast parts](Gifts-Loot-and-Items.md#beast-parts)). Lords and viziers start powerful but need Influence 60 for Famed Hideouts.

**Famed Arms** (huntmaster) and **Famed Hideouts** (lord, vizier)

- **Cost:** 15 Favor, 20 of their Influence and **500 crowns**; once every **12 days**.
- They look for the nearest camp within 35 tiles of their town whose loot holds a **named** weapon, armor, helmet or shield: any camp for a huntmaster, only brigand, barbarian and nomad camps for a lord or vizier. Plain treasure doesn't count, and neither does a family [heirloom](Gifts-Loot-and-Items.md#heirlooms) (wants cover those). Camps of factions allied with you don't count.
- **Only places you don't know yet.** It never names a camp you've found yourself, one another contact's Intel showed you, or one it named before.
- The camp is marked on your map, and the result names the piece and whose camp it is.
- Nothing new within reach: the service isn't ready ("Has heard of no famed arms within 35 tiles", or for a lord "Knows of no hideout keeping famed arms within 35 tiles") and costs nothing. New camps appear over time, so ask again later.
- Neither one names a camp the other already named.

**A Trained Eye** (drillmaster or castellan)

- They size up the men on the town's hiring roster today. Men who arrive later aren't read.
- Before his tryout, a man's panel on the hiring screen says "Talents read by your contact: try him out to see them". After it, the stars on his best talent show beside his costs (ties broken by chance), or his best two if the contact's Influence is 85+.
- Men with no talents have nothing to read. With no one left to read, the service isn't ready: "There are no recruits here to size up" or "Has already sized up the recruits here".

![A recruit's best two talents, shown beside his costs after his tryout](images/hire-stars.jpg)

**What the Influence cost means**

- The contact needs the full Influence to offer the service (Influential ones 20% less), then loses the cost (Respected ones half of it, since their losses are halved). Greedy raises the Favor cost, not the Influence cost.
- Spending it doesn't lower their usual level: see [Influence](Core-Concepts.md#influence).

## Where services happen

Most services act in the town you're in. Patronage, Recruits and the Back Room add a **town situation** (visible on the town's status bar and its tooltip), so you can see what's in effect, for how long, and whose doing it is.
