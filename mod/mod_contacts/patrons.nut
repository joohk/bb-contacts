// M5: champion bounties, patron arcs, and the fence's back room (black market).

::Contacts.Champions <- {
	Cfg = {
		Archetypes = ["thieftaker", "castellan", "lord"],
		MinInfluence = 30.0,
		Radius = 20,
		Crowns = [200, 500],
		Days = 30,
		ChanceWeight = 2,
		Titles = ["the Flayer", "the Butcher", "Bloodhand", "the Wolf", "Ironjaw", "the Scourge", "Crowsbane", "the Red"]
	},
	KilledThisBattle = [],   // runtime: champion names killed by the company in the current battle
	ProofItems = [],         // runtime: instance IDs of the champion's own gear

	function today()
	{
		return ::World.getTime().Days;
	}

	// A hostile band near the contact's home (outlaws, raiders, greenskins).
	function findParty( _c )
	{
		if (this.Cfg.Archetypes.find(_c.Archetype) == null || _c.Influence < this.Cfg.MinInfluence)
			return null;
		local home = ::Contacts.Life.getHome(_c);
		if (home == null)
			return null;
		local best = null;
		local bestD = this.Cfg.Radius + 1;
		foreach (type in ["Bandits", "Barbarians", "OrientalBandits", "Orcs", "Goblins"])
		{
			foreach (f in ::World.FactionManager.getFactionsOfType(::Const.FactionType[type]))
			{
				foreach (u in f.getUnits())
				{
					if (::MSU.isNull(u))
						continue;
					local p = (typeof u == "instance" && (u instanceof ::WeakTableRef)) ? u.get() : u;
					if (p.isLocation() || !p.isAlive() || p.getTroops().len() < 3)
						continue;
					local d = p.getTile().getDistanceTo(home.getTile());
					if (d < bestD)
					{
						best = p;
						bestD = d;
					}
				}
			}
		}
		return best;
	}

	// The band's champion, or one we name (as vanilla's addTroop does) when it has none.
	function findTarget( _c )
	{
		local best = this.findParty(_c);
		if (best == null)
			return null;
		local champ = null;
		foreach (t in best.getTroops())
		{
			if (t.Variant > 0 && ("Name" in t) && t.Name != "")
				champ = t;
		}
		if (champ == null)
		{
			champ = best.getTroops()[0];
			champ.Variant = ::Math.rand(1, 255);
			champ.Strength = ::Math.round(champ.Strength * 1.35);
			local first = ::Const.Strings.CharacterNames[::Math.rand(0, ::Const.Strings.CharacterNames.len() - 1)];
			champ.Name <- first + " " + this.Cfg.Titles[::Math.rand(0, this.Cfg.Titles.len() - 1)];
			best.updateStrength();
		}
		return { Party = best, Name = champ.Name };
	}

	function makeWant( _c, _day )
	{
		local t = this.findTarget(_c);
		if (t == null)
			return null;
		local share = ::Math.minf(1.0, _c.Influence / 100.0);
		local crowns = ((this.Cfg.Crowns[0] + share * (this.Cfg.Crowns[1] - this.Cfg.Crowns[0])) / 50.0).tointeger() * 50;
		::World.uncoverFogOfWar(t.Party.getTile().Pos, 500.0);
		t.Party.setDiscovered(true);
		::Contacts.Debug.log(format("Champion bounty: %s posts %d crowns on %s (%s)", _c.Name, crowns, t.Name, t.Party.getName()));
		return { Type = "champion", Target = t.Party.getID(), Champion = t.Name, Crowns = crowns, ExpiresDay = _day + this.Cfg.Days };
	}

	function wantText( _w )
	{
		local p = ::World.getEntityByID(_w.Target);
		return format("has posted %d crowns on %s%s", _w.Crowns, _w.Champion, ::MSU.isNull(p) ? "" : ", who rides with " + ::Contacts.UI.plainText(p.getName()));
	}

	// PC: who the company killed (called from the battle record).
	function onActorKilled( _actor, _killer )
	{
		if (!::Contacts.Battle.byCompany(_actor, _killer))
			return;
		local name = _actor.getName();
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (::Contacts.Life.hasWant(c) && c.Want.Type == "champion" && c.Want.Champion == name)
			{
				this.KilledThisBattle.push(name);
				// His own gear, to mark as proof (bug sweep: every named item in the loot was marked).
				try { foreach (it in _actor.getItems().getAllItems()) if (it != null) this.ProofItems.push(it.getInstanceID()); } catch (e) {}
				local crowns = c.Want.Crowns;
				::World.Assets.addMoney(crowns);
				::Contacts.Life.fulfillWant(c, "you killed " + name + " (and collected " + crowns + " crowns)");
			}
		}
	}

	// Their gear remembers who carried it (PE).
	function tagProof( _container )
	{
		if (this.KilledThisBattle.len() == 0)
			return;
		local name = this.KilledThisBattle[0];
		local mine = this.ProofItems;
		this.KilledThisBattle = [];
		this.ProofItems = [];
		local day = ::Contacts.Stash.today();
		foreach (it in _container.getItems())
		{
			if (it == null || !it.isItemType(::Const.Items.ItemType.Named))
				continue;
			if (mine.len() != 0 && mine.find(it.getInstanceID()) == null)
				continue;   // someone else's named piece
			it.getFlags().set("Contacts.From", name + ", the champion you were paid to kill");
			it.getFlags().set("Contacts.Champion", true);   // the tooltip shows it, though it's gear (decided 2026-12-10)
			it.getFlags().set("Contacts.Day", day);   // bug sweep: the tooltip read a missing day
		}
	}

	// Daily: a band gone (someone else got him) ends the bounty.
	function checkWants()
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (!::Contacts.Life.hasWant(c) || c.Want.Type != "champion")
				continue;
			local p = ::World.getEntityByID(c.Want.Target);
			// The band still rides, but the champion fell in some other fight (sweep 3: the bounty stayed open).
			local champ = false;
			if (!::MSU.isNull(p) && p.isAlive())
				foreach (t in p.getTroops()) champ = champ || (("Name" in t) && t.Name == c.Want.Champion);
			if (::MSU.isNull(p) || !p.isAlive() || !champ)
			{
				// Roaming bands go home and vanish after a few days, so "someone else dealt with him" was often
				// untrue (sweep 4): say only what is known.
				::Contacts.Life.endWant(c);
				::Contacts.Manager.remember(c, !champ && !::MSU.isNull(p) && p.isAlive() ? "Heard the champion they had posted coin on fell in some other fight"
					: "The champion they had posted coin on is gone from the roads", 0.0);
			}
		}
	}
};

// ---------------------------------------------------------------- patron arcs
// A contact who thinks well of you asks three favors over a season; the third earns lasting patronage.
::Contacts.Arcs <- {
	Rolling = false,   // runtime: true while an arc step rolls its want
	Cfg = {
		StartChance = 30,
		MinFavor = 30.0,
		MinInfluence = 35.0,
		FinalFavor = 15.0,
		FinalInfluence = 6.0,
		FinalCrowns = [600, 1000],
		FailFavor = -5.0,
		PatronCostMult = 0.75
	},

	function st()
	{
		local s = ::Contacts.Manager.State;
		if (!("Arc" in s))
			s.Arc <- null;
		return s;
	}

	// Review fix: an arc whose contact is gone, or whose step want ended any other way (a camp burned, a band
	// scattered, an heirloom sold, an heir inheriting the want), used to block every future arc. It is now dropped
	// quietly: daily, and before a new one could start.
	function dropIfStale()
	{
		local s = this.st();
		if (s.Arc == null || this.Rolling)
			return;
		local c = ::Contacts.Manager.getContact(s.Arc.UID);
		if (c != null && ::Contacts.Life.hasWant(c) && ("Arc" in c.Want))
			return;
		if (c != null && ("PendingStep" in s.Arc) && ::World.getTime().Days - s.Arc.Day <= 10)
			return;   // the next ask comes tomorrow
		::Contacts.Debug.log("Arc dropped: " + (c == null ? "contact gone" : c.Name + "'s step ended without them"));
		s.Arc = null;
	}

	// After a want is fulfilled: start, advance or finish an arc.
	// _pre: their Favor and Influence before the want's own reward (the wiki's "Favor 30+, Influence 35+").
	function onWantFulfilled( _c, _step, _pre = null )
	{
		local s = this.st();
		local favor = _pre != null ? _pre.Favor : _c.Favor;
		local influence = _pre != null ? _pre.Influence : _c.Influence;
		if (_step == 0)
			this.dropIfStale();
		if (_step == 0)
		{
			if (s.Arc != null || _c.IsExtra || favor < this.Cfg.MinFavor || influence < this.Cfg.MinInfluence || ("Patron" in _c && _c.Patron)
				|| ::Math.rand(1, 100) > this.Cfg.StartChance)
				return;
			s.Arc = { UID = _c.UID, Step = 2, Day = ::World.getTime().Days, PendingStep = 2 };
			return;
		}
		if (s.Arc == null || s.Arc.UID != _c.UID)
			return;
		if (_step < 3)
		{
			s.Arc.Step = _step + 1;
			s.Arc.Day = ::World.getTime().Days;
			s.Arc.PendingStep <- _step + 1;
			return;
		}
		this.finish(_c);
	}

	// The next ask is rolled the day after a step is done, not mid-battle (bug sweep 2: the camp just burned or the
	// band just broken was still "alive" then and was picked again, and the arc died the next day).
	function rollPending()
	{
		local s = this.st();
		if (s.Arc == null || !("PendingStep" in s.Arc))
			return;
		local c = ::Contacts.Manager.getContact(s.Arc.UID);
		if (c == null)
		{
			s.Arc = null;
			return;
		}
		if (::Contacts.Life.hasWant(c))
			return;   // something else of theirs first; dropIfStale gives up after 10 days
		local step = s.Arc.PendingStep;
		delete s.Arc.PendingStep;
		this.nextStep(c, step);
	}

	function nextStep( _c, _step )
	{
		this.Rolling = true;   // the arc's own letter carries the ask: no separate want letter or summons
		try
		{
			::Contacts.Life.rollWant(_c, ::World.getTime().Days);
		}
		catch (e)
		{
			this.Rolling = false;
			throw e;
		}
		this.Rolling = false;
		if (!::Contacts.Life.hasWant(_c))
		{
			this.st().Arc = null;   // nothing to ask for after all: no letter, and the slot stays free
			::Contacts.Debug.log("Arc: " + _c.Name + " had nothing to ask at step " + _step + "; arc dropped");
			return;
		}
		_c.Want.Arc <- _step;
		_c.Want.ExpiresDay += 10;   // a little more time for a patron's asks
		::Contacts.Letters.post("arc", _c.UID, { Step = _step }, true);
		::Contacts.Debug.log("Arc: " + _c.Name + " step " + _step);
	}

	function finish( _c )
	{
		local m = ::Contacts.Manager;
		local s = this.st();
		s.Arc = null;
		local crowns = (::Math.rand(this.Cfg.FinalCrowns[0], this.Cfg.FinalCrowns[1]) / 50).tointeger() * 50;
		::World.Assets.addMoney(crowns);
		m.addFavor(_c.UID, this.Cfg.FinalFavor, "three favors done", true);
		m.addInfluence(_c.UID, this.Cfg.FinalInfluence, "the company's patron");
		_c.Patron <- true;
		m.remember(_c, "Became your company's patron", this.Cfg.FinalFavor);
		::Contacts.Chronicle.add({ K = "custom", A = _c.UID, T = _c.Name + " has taken your company under their wing." });
		::Contacts.Letters.post("arcdone", _c.UID, { Crowns = crowns }, true);
		::Contacts.Debug.log("Arc finished: " + _c.Name + " is the company's patron");
	}

	function onWantExpired( _c, _step )
	{
		local s = this.st();
		if (_step == 0 || s.Arc == null || s.Arc.UID != _c.UID)
			return;
		s.Arc = null;
		::Contacts.Manager.addFavor(_c.UID, this.Cfg.FailFavor, "you let them down", false);
		::Contacts.Manager.remember(_c, "Gave up on you after you let them down", this.Cfg.FailFavor);
	}

	function costMult( _c )
	{
		return ("Patron" in _c) && _c.Patron ? this.Cfg.PatronCostMult : 1.0;
	}
};
