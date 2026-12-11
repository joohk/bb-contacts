# FAQ

**Can I add the mod to a campaign already under way?**
Yes. Contacts are created the first time the world updates after loading (or when you open the ledger). Your origin's network only applies to new campaigns: a company already under way has made its own acquaintances.

**Can I remove it?**
Saves made with it keep its state in the save, along with a few custom items and town situations. Removing the mod from such a save isn't supported: the custom situations and the papers need the mod's scripts to load.

**Does it change vanilla files?**
No. Everything is a hook (Modern Hooks), and tooltips are extended, not replaced. It is built and tested against the Reforged stack.

**Why can't someone help me even though they like me?**
Services need both **Standing** (how they and their faction see you) and **Influence** (how much sway they have). Their page and ledger card say which one is missing.

**Why did someone I've never helped turn against me?**
Ripple. When you help or hurt someone, up to half of it spreads one step (more to kin than to a trade partner): their rivals take the opposite view. Their memories say why ("Heard you helped their rival…").

**I keep getting letters. Can I have fewer?**
Letters only come from people you know, at most two waiting at once, ordinary ones five days apart. Knowing more people means more mail. If it still feels like too much, tell us. (Modders: the pacing is `Letters.SpacingDays` in `chronicle.nut`.)

**Someone put a price on my head. What now?**
See [Grudges and Hunters](Grudges-and-Hunters.md):
- beat the hunters (their writ drops)
- pay the warrant (unless the champion is honorable)
- get a Pardon from a friend of theirs, half price if you show their liege the writ
- sell the writ back to them

**What happens when a contact dies?**
An heir takes their place, keeping half the goodwill you'd earned and every grudge. Their contracts move to the heir, so no contract is left with a dead employer. So do the brothers tied to them, other contacts' wants that named them, and papers or heirlooms that concern them. A dead lord's seat may be contested. See [The Living World](The-Living-World.md#rise-fall-and-succession).

**Why doesn't everyone offer every service?**
Each kind of contact offers only some services: only lords and viziers grant writs, only fences have a Back Room, only huntmasters know where famed arms lie. Their page and the ledger list only what that kind can ever offer. A service that is listed but not ready says why. See [Services](Services.md).

**How do I get the pinnacle services?**
Famed Arms (huntmaster) needs Influence 50, Famed Hideouts (lord or vizier) 60 and A Trained Eye (drillmaster or castellan) 60, well above where those contacts usually sit. Raise it with contracts and wants for them; a huntmaster also takes your [beast parts](Gifts-Loot-and-Items.md#beast-parts), intel on beasts. Each use costs them some Influence again. See [Pinnacle services](Services.md#pinnacle-services).

**Does the world really change when I'm not there?**
Yes:
- AI battles, raids, crises and conquests move people's Influence
- feuds and schemes play out
- offers you pass up go to a rival company

The Chronicle keeps track.

**Is it balanced?**
Not finely yet. It has had balance passes with 200-day simulations and long test runs of the living world (up to 400 game days), which check that nothing collapses or runs away. The fine tuning waits for real playthroughs: [tell us](https://github.com/joohk/bb-contacts/issues) what feels too generous, too stingy or too chatty. The trading numbers are open for comment on the [trade and economy page](Trade-Economy-WIP.md); all the numbers are in `mod/mod_contacts/config.nut` and the module files.

**Does it work with other mods?**
It is built for the Reforged stack and changes no vanilla files, so mods that also use hooks usually get along with it. Other mods that rewrite the town screen, contracts or town situations heavily are the likeliest to clash. Tested so far with the Reforged stack only.

**Does it slow the game down?**
It keeps about 80 to 90 people and does most of its work once a day of game time, plus small checks when a battle ends or a contract finishes. It hasn't been profiled yet; tell us if you notice a hitch at the start of a day.

**I found a bug. What helps?**
On the world map, press **Ctrl+Shift+9** (a self-check that writes `SELFCHECK OK` or what's wrong to the game's `log.html`) and **Ctrl+Shift+1** (writes every contact's state to the log). Then open an issue at [github.com/joohk/bb-contacts/issues](https://github.com/joohk/bb-contacts/issues), attach `log.html` (in your `Documents/Battle Brothers` folder), and say what you did. Balance feedback and ideas are welcome there too.
