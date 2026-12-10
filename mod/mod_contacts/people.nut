// M4 pass 3b, "people you bring": origin networks (PRD M4 pass 3), brothers who know people (council #23) and
// invoking a contact's name in vanilla's lawmen event (council #22).

::Contacts.People <- {
	// ---------------------------------------------------------------- origin networks
	// Who already knows the company when the campaign starts: [archetype, Favor, "where"] where "home" prefers the
	// starting town's region, "any" takes the nearest of that kind anywhere.
	Origins = {
		["scenario.early_access"]        = [["elder", 15.0], ["guildmaster", 5.0]],
		["scenario.tutorial"]            = [["elder", 15.0], ["castellan", 5.0]],
		["scenario.deserters"]           = [["castellan", -20.0], ["fence", 10.0], ["drillmaster", -10.0]],
		["scenario.raiders"]             = [["fence", 15.0], ["elder", -15.0]],
		["scenario.trader"]              = [["guildmaster", 20.0], ["guildmaster", 10.0], ["fence", 5.0]],
		["scenario.militia"]             = [["elder", 25.0], ["drillmaster", 15.0]],
		["scenario.paladins"]            = [["prior", 20.0], ["lord", 10.0]],
		["scenario.manhunters"]          = [["vizier", 10.0], ["thieftaker", 10.0]],
		["scenario.beast_hunters"]       = [["huntmaster", 20.0], ["herbalist", 10.0]],
		["scenario.lone_wolf"]           = [["castellan", 10.0], ["lord", 5.0]],
		["scenario.gladiators"]          = [["vizier", 15.0], ["guildmaster", 5.0]],
		["scenario.cultists"]            = [["prior", -20.0], ["fence", 10.0], ["herbalist", 10.0]],
		["scenario.anatomists"]          = [["scholar", 20.0], ["herbalist", 10.0], ["prior", -10.0]],
		["scenario.rangers"]             = [["huntmaster", 15.0], ["elder", 10.0]],
		["scenario.southern_quickstart"] = [["vizier", 10.0], ["guildmaster", 10.0]]   // (a "scenario.noble" entry matched no origin in vanilla or the Reforged stack: removed, sweep 3)
	},
	DefaultOrigin = [["elder", 10.0]],

	function applyOrigin()
	{
		local m = ::Contacts.Manager;
		if (m.State == null || ("OriginApplied" in m.State) && m.State.OriginApplied)
			return;
		m.State.OriginApplied <- true;
		local origin = ::World.Assets.getOrigin();
		local id = origin == null ? "" : origin.getID();
		local list = id in this.Origins ? this.Origins[id] : this.DefaultOrigin;
		local player = ::World.State.getPlayer();
		local tile = player == null ? null : player.getTile();
		local used = {};
		local names = [];
		foreach (entry in list)
		{
			local best = null;
			local bestD = 9999;
			foreach (c in m.State.Contacts)
			{
				if (c.Archetype != entry[0] || (c.UID in used) || m.getEntity(c) == null)
					continue;
				local home = ::Contacts.Life.getHome(c);
				local d = (home == null || tile == null) ? 9000 : home.getTile().getDistanceTo(tile);
				if (d < bestD)
				{
					best = c;
					bestD = d;
				}
			}
			if (best == null)
				continue;
			used[best.UID] <- true;
			best.Known = true;
			best.Favor = m.clampFavor(best.Favor + entry[1]);
			m.remember(best, entry[1] >= 0 ? "Knew your company from before" : "Has history with your company, and not a good one", entry[1]);
			names.push(best.Name);
		}
		::Contacts.Debug.log("Origin " + id + ": the company already knows " + (names.len() == 0 ? "nobody" : names.reduce(@(_a, _b) _a + ", " + _b)));
	}

	// ---------------------------------------------------------------- brothers who know people (#23)
	// background -> [archetype, kind, Favor on hiring, kind of tie ("warm" mourns them, "cold" doesn't)]
	// Warm ties: a small thanks (+4 or +2, decided after the bug sweep: +10 and +5 were worth farming).
	Ties = {
		["background.disowned_noble"]    = ["lord", "kin", 4.0, "warm"],
		["background.bastard"]           = ["lord", "kin", 2.0, "warm"],
		["background.adventurous_noble"] = ["lord", "kin", 4.0, "warm"],
		["background.squire"]            = ["lord", "sworn man", 4.0, "warm"],
		["background.deserter"]          = ["castellan", "deserter", -20.0, "cold"],
		["background.thief"]             = ["thieftaker", "wanted man", -15.0, "cold"],
		["background.monk"]              = ["prior", "flock", 4.0, "warm"],
		["background.flagellant"]        = ["prior", "flock", 2.0, "warm"],
		["background.farmhand"]          = ["elder", "nephew", 4.0, "warm"],
		["background.daytaler"]          = ["elder", "neighbour", 2.0, "warm"],
		["background.miller"]            = ["elder", "neighbour", 2.0, "warm"],
		["background.hunter"]            = ["huntmaster", "apprentice", 2.0, "warm"],
		["background.poacher"]           = ["huntmaster", "poacher", -10.0, "cold"],
		["background.gambler"]           = ["fence", "old crew", 4.0, "warm"],
		["background.cultist"]           = ["prior", "heretic", -15.0, "cold"]
	},
	TieChance = 35,
	DeathFavor = -15.0,

	function tieText( _kind, _c )
	{
		local who = _c.Name + ", " + ::Contacts.Archetypes[_c.Archetype].Name.tolower() + " of " + ::Contacts.Debug.homeName(_c);
		switch (_kind)
		{
			case "kin": return "Kin of " + who;
			case "sworn man": return "Once sworn to " + who;
			case "deserter": return "Deserted the banner of " + who;
			case "wanted man": return "Wanted by " + who;
			case "flock": return "One of the flock of " + who;
			case "nephew": return "Nephew of " + who;
			case "neighbour": return "Grew up near " + who;
			case "apprentice": return "Learned the trade from " + who;
			case "poacher": return "Poached the woods of " + who;
			case "old crew": return "Old crew of " + who;
			case "heretic": return "Branded a heretic by " + who;
		}
		return "Knows " + who;
	}

	function onHired( _bro )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || ::MSU.isNull(_bro))
			return;
		local flags = _bro.getFlags();
		if (flags.has("ContactsTieUID"))
			return;
		local bg = _bro.getBackground();
		if (bg == null || !(bg.getID() in this.Ties) || ::Math.rand(1, 100) > this.TieChance)
			return;
		local tie = this.Ties[bg.getID()];
		// The nearest contact of that kind: the people of the region where the recruit was found.
		local town = ::World.State.getCurrentTown();
		local tile = !::MSU.isNull(town) ? town.getTile() : ::World.State.getPlayer().getTile();
		local best = null;
		local bestD = 9999;
		foreach (c in m.State.Contacts)
		{
			if (c.Archetype != tie[0] || m.getEntity(c) == null)
				continue;
			local home = ::Contacts.Life.getHome(c);
			local d = home == null ? 9000 : home.getTile().getDistanceTo(tile);
			if (d < bestD)
			{
				best = c;
				bestD = d;
			}
		}
		if (best == null)
			return;
		flags.set("ContactsTieUID", best.UID);
		flags.set("ContactsTieKind", tie[1]);
		local wasKnown = best.Known;
		best.Known = true;   // a new way to meet people (D28)
		// Hiring their people pleases them, but like gifts it can't buy trust past the gift ceiling (bug sweep).
		local gain = tie[2] > 0 ? ::Math.maxf(0.0, ::Math.minf(tie[2], ::Contacts.Config.Stash.GiftCeiling - best.Favor)) : tie[2];
		// And at most once a month per contact (decided after the bug sweep: hire-and-dismiss farmed it).
		local day = ::World.getTime().Days;
		if (gain > 0 && ("TieHireDay" in best) && day - best.TieHireDay < 30)
			gain = 0.0;
		if (gain > 0)
			best.TieHireDay <- day;
		if (gain != 0)
			m.addFavor(best.UID, gain, "you hired " + _bro.getName(), false);
		m.remember(best, (tie[2] >= 0 ? "Glad you took on " : "Heard you took on ") + _bro.getName(), gain);
		::Contacts.Debug.log(format("Tie: %s (%s) is %s %s%s", _bro.getName(), bg.getID(), tie[1], best.Name, wasKnown ? "" : " (now known)"));
	}

	function tieOf( _bro )
	{
		local f = _bro.getFlags();
		if (!f.has("ContactsTieUID"))
			return null;
		local c = ::Contacts.Documents.resolveUID(f.get("ContactsTieUID"));
		return c == null ? null : { C = c, Kind = f.get("ContactsTieKind") };
	}

	function isWarm( _kind )
	{
		foreach (bg, t in this.Ties)
		{
			if (t[1] == _kind)
				return t[3] == "warm";
		}
		return false;
	}

	// A tied brother dies: kin, flock and neighbours grieve and write.
	function onBroDied( _bro )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return;
		local t = this.tieOf(_bro);
		if (t == null || !this.isWarm(t.Kind))
			return;
		m.addFavor(t.C.UID, this.DeathFavor, _bro.getName() + " died in your service", false);
		m.remember(t.C, _bro.getName() + " died in your company's service", this.DeathFavor);
		::Contacts.Letters.post("brodeath", t.C.UID, { Bro = ::Contacts.UI.plainText(_bro.getName()), Tie = t.Kind }, true);
	}

	// A contact dies: the brothers tied to them mourn.
	function onContactDied( _uid, _name )
	{
		foreach (bro in ::World.getPlayerRoster().getAll())
		{
			local f = bro.getFlags();
			if (f.has("ContactsTieUID") && f.get("ContactsTieUID") == _uid && this.isWarm(f.get("ContactsTieKind")))
				bro.worsenMood(1.0, "Mourns " + _name);
		}
	}

	// Company talents: historians and monks read people (15% per paid service to learn a hidden trait).
	function readerIn()
	{
		foreach (bro in ::World.getPlayerRoster().getAll())
		{
			local bg = bro.getBackground();
			if (bg != null && (bg.getID() == "background.historian" || bg.getID() == "background.monk"))
				return bro;
		}
		return null;
	}

	function onServiceUsed( _c, _res )
	{
		local bro = this.readerIn();
		if (bro == null || ::Math.rand(1, 100) > 15)
			return;
		local t = ::Contacts.Manager.revealTrait(_c);
		if (t != null)
			_res.List.push({ id = 30, icon = ::Contacts.UI.traitIcon(t.ID), text = bro.getName() + " watched them closely: " + ::Contacts.UI.traitText(t) });
	}

	// Review fix: after the brothers mourn, their ties pass to the heir, so the heir's page and the brother's
	// tooltip agree (they used to break after one succession). No heir: the tie stays with the dead.
	function passTies( _uid, _heir )
	{
		if (_heir == null)
			return;
		foreach (bro in ::World.getPlayerRoster().getAll())
		{
			local f = bro.getFlags();
			if (f.has("ContactsTieUID") && f.get("ContactsTieUID") == _uid)
				f.set("ContactsTieUID", _heir.UID);
		}
	}

	// The tie, for the brother's tooltip and the contact's page.
	function brosOf( _uid )
	{
		local ret = [];
		foreach (bro in ::World.getPlayerRoster().getAll())
		{
			local f = bro.getFlags();
			if (f.has("ContactsTieUID") && f.get("ContactsTieUID") == _uid)
				ret.push({ Bro = bro, Kind = f.get("ContactsTieKind") });
		}
		return ret;
	}

	// ---------------------------------------------------------------- invoke a name (#22)
	InvokeCooldown = 14,

	function invokeCandidate( _house )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || ::MSU.isNull(_house))
			return null;
		local best = null;
		local day = ::World.getTime().Days;
		foreach (c in m.State.Contacts)
		{
			if (c.FactionID != _house.getID() || !c.Known || c.Favor < 20.0 || m.getEntity(c) == null)
				continue;
			if (("InvokedDay" in c) && day - c.InvokedDay < this.InvokeCooldown)
				continue;
			if (best == null || c.Influence > best.Influence)
				best = c;
		}
		return best;
	}

	function invokeChance( _c )
	{
		local standing = ::Contacts.Manager.getStanding(_c);
		return ::Math.max(10, ::Math.min(90, (25 + 0.5 * _c.Influence + 0.25 * standing).tointeger()));
	}

	// Screen A of vanilla's lawmen event: one more answer.
	function addInvokeOption( _screen, _event )
	{
		local c = this.invokeCandidate(::Contacts.Contracts.getM(_event, "NobleHouse", null));
		if (c == null || _screen.Options.len() >= 6)
			return;
		local uid = c.UID;
		_screen.Options.push({
			Text = "We ride for " + c.Name + ".",
			Tooltip = [
				{ id = 1, type = "title", text = "Invoke a name" },
				{ id = 2, type = "description", text = format("Name %s as your patron. The stronger they are, the more likely the lawmen back down (about %d%%). It costs a little of their Favor either way, and some of their Influence if the lawmen laugh.", c.Name, this.invokeChance(c)) }
			],
			function getResult( _event )
			{
				return ::Contacts.People.invoke(uid) ? "ContactsInvokeWin" : "ContactsInvokeFail";
			}
		});
	}

	function invoke( _uid )
	{
		local m = ::Contacts.Manager;
		local c = m.getContact(_uid);
		if (c == null)
			return false;
		local ok = ::Math.rand(1, 100) <= this.invokeChance(c);
		c.InvokedDay <- ::World.getTime().Days;
		this.LastInvoked = c.Name;
		local outer = m.Report;
		m.Report = [];
		local inf0 = c.Influence;
		if (ok)
		{
			m.addFavor(_uid, -3.0, "you used their name with the lawmen", false);
			m.remember(c, "You used their name to send the lawmen away", -3.0);
		}
		else
		{
			m.addFavor(_uid, -2.0, "you used their name, and it didn't work", false);
			m.addInfluence(_uid, -2.0, "their name failed to impress the lawmen", false);
			m.remember(c, "You used their name with the lawmen, and they laughed", -2.0);
		}
		// Review fix: the result screens now say what it cost.
		this.LastList = ::Contacts.UI.changeLines(m.Report);
		m.Report = outer;
		local lost = ((inf0 - c.Influence) + 0.5).tointeger();
		if (lost > 0)
			this.LastList.push({ id = 21, icon = ::Contacts.Icons.Influence, text = format("%s's Influence: [color=%s]-%d[/color]", c.Name, ::Const.UI.Color.NegativeEventValue, lost) });
		::Contacts.Debug.log("Invoke: " + c.Name + (ok ? " worked" : " failed"));
		return ok;
	}
	LastInvoked = "",
	LastList = []
};
