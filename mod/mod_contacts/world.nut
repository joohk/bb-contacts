// M4 pass 2, slice 2c: the world doesn't wait (crises and conquest, #16 skipped work).
// All world-driven Influence (PA: _byPlayer = false), except a no-show, which is the player's own doing.

::Contacts.World <- {
	// Applied once when a crisis goes live; half of it reversed when the crisis ends.
	CrisisInfluence = {
		[1] = { Name = "civil war", Deltas = { lord = 4.0, castellan = 6.0, drillmaster = 5.0, fence = 3.0, guildmaster = -4.0 } },
		[2] = { Name = "greenskin invasion", Deltas = { castellan = 6.0, drillmaster = 4.0, huntmaster = 2.0, elder = -4.0, guildmaster = -2.0 } },
		[3] = { Name = "undead scourge", Deltas = { prior = 8.0, herbalist = 3.0, scholar = 3.0, elder = -3.0 } },
		[4] = { Name = "holy war", Deltas = { vizier = 5.0, prior = 4.0, lord = 2.0 } }
	},
	OffscreenChance = { easy = 70, medium = 55, hard = 40 },
	NoShowFavor = -5.0,

	function today()
	{
		return ::World.getTime().Days;
	}

	function state()
	{
		local s = ::Contacts.Manager.State;
		if (!("World" in s) || s.World == null)
			s.World <- { Crisis = -1, LastOffscreenDay = -1 };
		return s.World;
	}

	// ---------------------------------------------------------------- crises (#9)
	function onNewDay( _day )
	{
		local fm = ::World.FactionManager;
		local live = fm.getGreaterEvilPhase() == ::Const.World.GreaterEvilPhase.Live ? fm.getGreaterEvilType() : -1;
		local st = this.state();
		if (live == st.Crisis)
			return;
		if (st.Crisis != -1)
			this.applyCrisis(st.Crisis, -0.5, "ended");
		if (live != -1)
		{
			this.applyCrisis(live, 1.0, "began");
			::Contacts.safeCall("border war", @() ::Contacts.Feuds.onCrisis(live));
		}
		st.Crisis = live;
	}

	function applyCrisis( _type, _scale, _verb )
	{
		if (!(_type in this.CrisisInfluence))
			return;
		local def = this.CrisisInfluence[_type];
		local m = ::Contacts.Manager;
		foreach (c in m.State.Contacts)
		{
			if (c.Archetype in def.Deltas)
				m.addInfluence(c.UID, def.Deltas[c.Archetype] * _scale, "the " + def.Name + " " + _verb, false);
		}
		::Contacts.Chronicle.add({ K = "crisis", T = _verb == "began"
			? "The " + def.Name + " has begun. Some people's stars rise in hard times; others' fall."
			: "The " + def.Name + " is over. The world settles, a little." });
	}

	// ---------------------------------------------------------------- conquest (#9)
	// A town changes hands (vanilla's conquer orders; never during world generation).
	function onOwnerChanged( _s, _old, _new )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || ::MSU.isNull(_s) || ::MSU.isNull(_new) || ::MSU.isNull(_old) || _old.getID() == _new.getID())
			return;
		local sid = _s.getID();
		// The old lord whose seat this was loses face; the conqueror's most influential lord gains it.
		local loser = null;
		foreach (c in m.contactsWhere(@(_c) _c.FactionID == _old.getID() && _c.Archetype == "lord"))
		{
			if (loser == null || c.HomeID == sid || (loser.HomeID != sid && c.Influence > loser.Influence))
				loser = c;
		}
		local winner = null;
		foreach (c in m.contactsWhere(@(_c) _c.FactionID == _new.getID() && _c.Archetype == "lord"))
		{
			if (winner == null || c.Influence > winner.Influence)
				winner = c;
		}
		if (loser != null)
			m.addInfluence(loser.UID, -10.0, "lost " + _s.getName(), false);
		if (winner != null)
			m.addInfluence(winner.UID, 5.0, "took " + _s.getName(), false);
		// One elder of the town stays loyal to the old house: no love for the new lord.
		if (winner != null)
		{
			foreach (c in m.contactsWhere(@(_c) _c.HomeID == sid && _c.Archetype == "elder"))
			{
				local k = m.linkKey(c.UID, winner.UID);
				if (k in m.State.Links)
					m.State.Links[k].Score = ::Math.minf(m.State.Links[k].Score, -30.0);
				else
					m.addLink(c.UID, winner.UID, -30);
				m.remember(c, "Stayed loyal to " + ::Contacts.UI.plainText(_old.getName()) + " when " + _s.getName() + " fell", 0.0);
				break;
			}
		}
		::Contacts.Chronicle.add({ K = "conquest", S = sid, T = ::Contacts.UI.plainText(_new.getName()), W = ::Contacts.UI.plainText(_old.getName()) });
		// The house's people leave the fort now (sweep 3: until the next day the conqueror's patrols from it could
		// be stamped to the old castellan).
		::Contacts.safeCall("fix homes", @() ::Contacts.Manager.fixHomes());
	}

	// ---------------------------------------------------------------- skipped work (#16)
	// Called before vanilla drops timed-out offers: work you asked for and never took costs Favor; other offers
	// with a patron are taken by another company, and how that went moves the patron's Influence.
	LastCheck = 0.0,

	function onOffersExpiring( _open )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || (::Time.getVirtualTimeF() < this.LastCheck + 1.0 && ::Time.getVirtualTimeF() >= this.LastCheck))
			return;
		this.LastCheck = ::Time.getVirtualTimeF();
		local k = ::Contacts.Contracts;
		foreach (c in _open)
		{
			if (c == null || !c.isTimedOut() || c.m.Flags == null || c.m.Flags.has("Contacts.Expired"))
				continue;
			c.m.Flags.set("Contacts.Expired", true);   // vanilla removes it on its next pass; count it once
			local uid = k.getPatronUID(c);
			local p = m.getContact(uid);
			if (p == null)
				continue;
			if (c.m.Flags.has("Contacts.Asked"))
			{
				m.addFavor(uid, this.NoShowFavor, "asked for work, never came", false);
				m.remember(p, "Asked for work, then never came", this.NoShowFavor);
				::Contacts.Chronicle.add({ K = "noshow", A = uid });
				continue;
			}
			local d = c.m.DifficultyMult;
			local chance = d < 0.9 ? this.OffscreenChance.easy : d > 1.1 ? this.OffscreenChance.hard : this.OffscreenChance.medium;
			local ok = ::Math.rand(1, 100) <= chance;
			local delta = ok ? ::Contacts.Config.ContractDeltas.success.Influence * 0.5 : -1.0;
			m.addInfluence(uid, delta, "another company " + (ok ? "did the work" : "botched the work"), false);
			::Contacts.Debug.log(format("Offscreen: %s for %s %s (Influence %+.1f)", c.getName(), p.Name, ok ? "done" : "botched", delta));
			local st = this.state();
			if (st.LastOffscreenDay != this.today())
			{
				st.LastOffscreenDay = this.today();
				local rival = ::Contacts.Intrigue.rival().Name;   // pass 3c: the rival company took it
				if (ok)
					::Contacts.Intrigue.tieRival(uid, 10);
				::Contacts.Chronicle.add({ K = "custom", A = uid, T = ::Contacts.Intrigue.company(rival, true) + " took the work " + p.Name + " offered you. " + (ok ? "It went well for them." : "It went badly.") });
			}
		}
	}
};
