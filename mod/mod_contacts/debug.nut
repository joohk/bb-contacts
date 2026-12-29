// M2 debug tooling: state dumps to log.html and MSU keybinds (world map only).
::Contacts.Debug <- {
	function log( _msg )
	{
		::logInfo(::Contacts.LogPrefix + _msg);
	}

	function homeName( _c )
	{
		local s = _c.HomeID == -1 ? null : ::World.getEntityByID(_c.HomeID);
		return ::MSU.isNull(s) ? "-" : s.getName();
	}

	function factionName( _c )
	{
		local f = ::World.FactionManager.getFaction(_c.FactionID);
		return f == null ? "?" : f.getName();
	}

	function traitsText( _c )
	{
		local parts = [];
		foreach (t in _c.Traits)
		{
			local text = t.ID;
			if (t.Param != -1)
			{
				local target = ::World.FactionManager.getFaction(t.Param);
				text += "(" + (target == null ? "?" : target.getName()) + ")";
			}
			parts.push(t.Known ? text : text + "*");
		}
		return parts.len() == 0 ? "-" : parts.reduce(@(_a, _b) _a + ", " + _b);
	}

	function contactLine( _c )
	{
		local m = ::Contacts.Manager;
		local links = ("Links" in m.State) ? m.getLinksOf(_c.UID) : [];
		local knownLinks = links.filter(@(_i, _l) _l.Known).len();
		return format("#%d %-11s %s | %s @ %s | Inf %.1f (base %.1f) | Favor %+.1f %s | Standing %+.1f | %s | links %d (%d known) | traits: %s",
			_c.UID, _c.Archetype, _c.Name, this.factionName(_c), this.homeName(_c),
			_c.Influence, _c.InfluenceBase, _c.Favor, m.getFavorLabel(_c.Favor), m.getStanding(_c),
			_c.Known ? "known" : "unknown", links.len(), knownLinks, this.traitsText(_c));
	}

	function dumpLinksHere()
	{
		local m = ::Contacts.Manager;
		local here = this.contactsAtCurrentTown();
		if (here.Town == null)
			return;
		this.log("--- Connections of contacts at " + here.Town.getName() + " ---");
		foreach (c in here.Contacts)
		{
			foreach (l in m.getLinksOf(c.UID))
			{
				local other = m.getContact(m.otherEnd(l, c.UID));
				if (other != null)
					this.log(format("    %s -> %s (%s, %+d, %s) [%s]", c.Name, other.Name, m.linkKind(l.Score), l.Score,
						this.factionName(other), l.Known ? "known" : "hidden"));
			}
		}
	}

	function dumpAll( _reason )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
		{
			this.log("=== Contacts: no state (" + _reason + ") ===");
			return;
		}
		local byArchetype = {};
		local known = 0;
		local extras = 0;
		foreach (c in m.State.Contacts)
		{
			byArchetype[c.Archetype] <- (c.Archetype in byArchetype ? byArchetype[c.Archetype] : 0) + 1;
			if (c.Known) known++;
			if (c.IsExtra) extras++;
		}
		local counts = [];
		foreach (a, n in byArchetype)
			counts.push(a + " " + n);
		this.log(format("=== Contacts dump: %s | %d contacts (%d extras, %d known) | day %d | next UID %d ===",
			_reason, m.State.Contacts.len(), extras, known, ::World.getTime().Days, m.State.NextUID));
		this.log("    by archetype: " + (counts.len() == 0 ? "-" : counts.reduce(@(_a, _b) _a + ", " + _b)));
		if ("Links" in m.State)
		{
			local kinds = {};
			local knownLinks = 0;
			foreach (l in m.State.Links)
			{
				local k = m.linkKind(l.Score);
				kinds[k] <- (k in kinds ? kinds[k] : 0) + 1;
				if (l.Known) knownLinks++;
			}
			local parts = [];
			foreach (k, n in kinds)
				parts.push(k + " " + n);
			this.log(format("    links: %d (%d known) | %s", m.State.Links.len(), knownLinks,
				parts.len() == 0 ? "-" : parts.reduce(@(_a, _b) _a + ", " + _b)));
		}
		foreach (c in m.State.Contacts)
			this.log("    " + this.contactLine(c));
		this.log("=== end dump (traits marked * are hidden) ===");
	}

	function dumpSettlement( _s )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return;
		this.log("--- Entered " + _s.getName() + " ---");
		local owner = _s.getOwner();
		foreach (c in m.State.Contacts)
		{
			local isHere = c.HomeID == _s.getID();
			local isOwnerLord = !::MSU.isNull(owner) && c.FactionID == owner.getID() && c.Archetype == "lord";
			if (isHere || isOwnerLord)
				this.log("    " + this.contactLine(c));
		}
	}

	function contactsAtCurrentTown()
	{
		local m = ::Contacts.Manager;
		local town = ::World.State.getCurrentTown();
		if (::MSU.isNull(town))
			town = m.getNearestSettlement();
		local list = [];
		if (m.State == null || ::MSU.isNull(town))
			return { Town = null, Contacts = list };
		foreach (c in m.State.Contacts)
		{
			if (c.HomeID == town.getID())
				list.push(c);
		}
		return { Town = town, Contacts = list };
	}

	function adjustFavorHere( _delta )
	{
		local here = this.contactsAtCurrentTown();
		if (here.Town == null)
			return;
		foreach (c in here.Contacts)
			::Contacts.Manager.addFavor(c.UID, _delta, "debug keybind at " + here.Town.getName(), true);
		this.log(format("Debug: Favor %+d to %d contacts at %s", _delta, here.Contacts.len(), here.Town.getName()));
	}

	// Test aid for slow setups: end the active contract the way its last screen would (relation change, then finish).
	// No pay or reputation; only the faction relation and the contact outcome happen.
	function finishActiveContract( _success )
	{
		local active = ::World.Contracts.getActiveContract();
		if (active == null)
		{
			this.log("Debug: no active contract to finish");
			return;
		}
		local f = ::World.FactionManager.getFaction(active.getFaction());
		local civilian = f.getType() == ::Const.FactionType.Settlement;
		local a = ::Const.World.Assets;
		this.log("Debug: finishing " + active.getName() + (_success ? " as a success" : " as a failure"));
		::Contacts.Contracts.CallStack.push(active.getID());   // count this as the contract's own doing (F3 scoping)
		if (_success)
		{
			f.addPlayerRelation(civilian ? a.RelationCivilianContractSuccess : a.RelationNobleContractSuccess, "Completed a contract (debug)");
			::World.Contracts.finishActiveContract(false);
		}
		else
		{
			f.addPlayerRelation(civilian ? a.RelationCivilianContractFail : a.RelationNobleContractFail, "Failed a contract (debug)");
			::World.Contracts.finishActiveContract(true);
		}
		::Contacts.Contracts.CallStack.pop();
	}

	// One greppable line at save and after load (robustness F9): a mismatch shows round-trip drift.
	function checksum( _tag )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return;
		local favor = 0.0;
		local known = 0;
		local memories = 0;
		foreach (c in m.State.Contacts)
		{
			favor += c.Favor;
			known += c.Known ? 1 : 0;
			memories += ("Memory" in c && c.Memory != null) ? c.Memory.len() : 0;
		}
		local knownLinks = 0;
		foreach (l in m.State.Links)
			knownLinks += l.Known ? 1 : 0;
		this.log(format("CHECKSUM %s: v%d contacts %d known %d favorSum %.2f links %d knownLinks %d memories %d nextUID %d",
			_tag, m.State.Version, m.State.Contacts.len(), known, favor, m.State.Links.len(), knownLinks, memories, m.State.NextUID));
	}

	// Scripted test runs: make every contact known, spread Favor, reveal links, add a memory.
	function testSetup()
	{
		local m = ::Contacts.Manager;
		m.ensureSynced("test setup");
		foreach (c in m.State.Contacts)
		{
			c.Known = true;
			m.addFavor(c.UID, ::Math.rand(-60, 70), "test setup", false);
			m.revealLinks(c.UID);
			m.remember(c, "Heard of your company (test setup)", 2.0);
		}
		this.log("PROBE testSetup: " + m.State.Contacts.len() + " contacts known");
	}

	// Click through whatever event is showing (the new-campaign intro, ambitions...), up to 6 screens.
	function testDismissEvents()
	{
		local n = 0;
		while (::World.Events.m.ActiveEvent != null && n < 6)
		{
			::World.Events.processInput(0);
			n++;
		}
		this.log("PROBE dismissed " + n + " event screen(s)");
	}

	// Enter the settlement nearest the player (as if walking in); returns its name.
	function testEnterNearestTown()
	{
		local s = ::Contacts.Manager.getNearestSettlement();
		local ok = s != null && ::World.State.enterLocation(s);
		this.log("PROBE entered " + (s == null ? "nothing" : s.getName()) + ": " + ok);
		return ok;
	}

	// Log which event and screen are active (scripted runs click through dialogs blind).
	function testEventState( _tag )
	{
		local ev = ::World.Events.m.ActiveEvent;
		local scr = (ev == null || ev.m.ActiveScreen == null) ? "-" : ev.m.ActiveScreen.ID;
		local opts = (ev == null || ev.m.ActiveScreen == null) ? "" : ev.m.ActiveScreen.Options.map(@(_o) _o.Text).reduce(@(_a, _b) _a + " | " + _b);
		this.log("PROBE " + _tag + ": event " + (ev == null ? "none" : ev.getID()) + " screen " + scr + " options [" + (opts == null ? "" : opts) + "] eventScreenVisible " + ::World.State.m.EventScreen.isVisible());
	}

	// Save/load round trip (scripted runs): build state worth checking in the town nearest the player.
	function testBuildState()
	{
		local m = ::Contacts.Manager;
		local svc = ::Contacts.Services;
		local town = ::World.State.getCurrentTown();
		if (::MSU.isNull(town))
			town = m.getNearestSettlement();
		local here = svc.getTownContacts(town);
		local used = [];
		foreach (c in here)
		{
			foreach (id in ["Discount", "Recruits", "Work"])
			{
				if (svc.getStatus(c, id, town).Available)
				{
					svc.use(c, id, town);
					used.push(c.Name + ":" + id);
				}
			}
			if (used.len() >= 3)
				break;
		}
		this.testAcceptRequested();
		this.log("PROBE built state in " + town.getName() + ": " + (used.len() == 0 ? "nothing" : used.reduce(@(_a, _b) _a + ", " + _b)));
	}

	// One block of greppable lines describing the state; compare the block before saving and after loading.
	function testDescribe( _tag )
	{
		local m = ::Contacts.Manager;
		m.ensureSynced("describe");
		this.checksum(_tag);
		local town = m.getNearestSettlement();
		local here = ::Contacts.Services.getTownContacts(town);
		here.sort(@(_a, _b) _a.UID <=> _b.UID);
		foreach (c in here)
		{
			local cds = [];
			foreach (k, v in c.Cooldowns)
				cds.push(k + "@" + v);
			cds.sort();
			this.log(format("STATE %s | %s | favor %.2f | inf %.2f | known %s | cooldowns %s | memories %d | firstSuccess %s | entity %s",
				_tag, c.Name, c.Favor, c.Influence, c.Known ? "yes" : "no", cds.len() == 0 ? "-" : cds.reduce(@(_a, _b) _a + "," + _b),
				("Memory" in c && c.Memory != null) ? c.Memory.len() : 0, ("FirstSuccess" in c) ? "" + c.FirstSuccess : "-", m.getEntity(c) == null ? "MISSING" : "ok"));
		}
		foreach (sit in town.getSituations())
		{
			if (sit.getID().find("contacts") != null)
				this.log(format("STATE %s | situation %s | %s | valid %s", _tag, sit.getID(), sit.getName(), sit.isValid() ? "yes" : "no"));
		}
		local k = ::World.Contracts.getActiveContract();
		local p = ::Contacts.Contracts.Pending;
		this.log(format("STATE %s | active %s | patron %d | target %d | pending %s", _tag,
			k == null ? "none" : k.getName(), k == null ? -1 : ::Contacts.Contracts.getPatronUID(k), k == null ? -1 : ::Contacts.Contracts.getTargetUID(k),
			p == null ? "none" : format("%d %.1f", p.ContractID, p.Total)));
		local open = 0;
		foreach (c in ::World.Contracts.getOpenContracts())
			open += ::Contacts.Contracts.getPatronUID(c) != -1 ? 1 : 0;
		this.log(format("STATE %s | open contracts with patrons %d of %d | roster at %s %d", _tag, open,
			::World.Contracts.getOpenContracts().len(), town.getName(), ::World.getRoster(town.getID()).getSize()));
	}

	// ---- M4 probes (scripted runs)
	function testTownContacts()
	{
		local town = ::World.State.getCurrentTown();
		if (::MSU.isNull(town))
			town = ::Contacts.Manager.getNearestSettlement();
		local list = ::Contacts.Services.getTownContacts(town);
		return { Town = town, Contacts = list };
	}

	// The town's top contact asks for a gift; another for a job for a friend.
	function testForceWants()
	{
		local here = this.testTownContacts();
		if (here.Contacts.len() == 0)
			return;
		local c = here.Contacts[0];
		c.Want <- { Type = "gift", Target = -1, Crowns = 250, ExpiresDay = ::World.getTime().Days + 12 };
		this.log("PROBE want: " + c.Name + " " + ::Contacts.Life.wantText(c));
	}

	// A council member here dies now (queued, then resolved) and an heir takes over.
	function testForceDeath()
	{
		local here = this.testTownContacts();
		foreach (c in here.Contacts)
		{
			if (!c.IsExtra && c.Archetype == "elder")
			{
				::Contacts.Life.queueDeath(c.UID, "was found dead in an alley (test)");
				::Contacts.Life.processDeaths();
				foreach (o in ::Contacts.Manager.State.Contacts)
					if (("PredecessorUID" in o) && o.PredecessorUID == c.UID) this.log("PROBE heir: " + o.Name + " follows " + c.Name + " (favor " + o.Favor + ")");
				return;
			}
		}
		this.log("PROBE no elder here to kill");
	}

	// Someone linked to the town's top contact holds a grudge and places a bounty; the top contact can Pardon it.
	function testForceGrudge()
	{
		local m = ::Contacts.Manager;
		local here = this.testTownContacts();
		if (here.Contacts.len() == 0)
			return;
		local peacemaker = here.Contacts[0];
		peacemaker.Favor = 70.0;
		peacemaker.Influence = 60.0;
		local target = null;
		foreach (l in m.getLinksOf(peacemaker.UID))
		{
			if (l.Score >= 20)
			{
				target = m.getContact(m.otherEnd(l, peacemaker.UID));
				break;
			}
		}
		if (target == null)
		{
			this.log("PROBE no linked contact for a grudge");
			return;
		}
		target.Favor = -60.0;
		target.Influence = ::Math.maxf(target.Influence, 30.0);
		::Contacts.Life.placeBounty(target, ::World.getTime().Days);
		this.log("PROBE grudge: " + target.Name + " (bounty " + ::Contacts.Life.hasBounty(target) + "), peacemaker " + peacemaker.Name
			+ ", pardon target " + (::Contacts.Life.pardonTarget(peacemaker) == null ? "none" : ::Contacts.Life.pardonTarget(peacemaker).Name));
	}

	// The hunters arrive now (world map only, like vanilla ambushes).
	function testForceHunters()
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (::Contacts.Life.hasBounty(c))
			{
				c.Bounty.AttackDay = ::World.getTime().Days;
				::Contacts.Life.checkGrudges(::World.getTime().Days);
				this.log("PROBE hunters queued for " + c.Name);
				return;
			}
		}
		this.log("PROBE no bounty to trigger");
	}

	function testAddSituation( _id )
	{
		local here = this.testTownContacts();
		here.Town.addSituation(::new("scripts/entity/world/settlements/situations/" + _id + "_situation"));
		this.log("PROBE situation " + _id + " added to " + here.Town.getName());
	}

	// Slice 2a: feed the real after-battle code two crafted battles (no tactical fight needed).
	function testBattleResolve()
	{
		local m = ::Contacts.Manager;
		local B = ::Contacts.Battle;
		local stamped = null;
		foreach (f in ::World.FactionManager.getFactions())
		{
			if (f == null) continue;
			foreach (u in f.getUnits())
				if (stamped == null && u.getFlags().has("Contacts.Owner")) stamped = u;
		}
		if (stamped != null)
		{
			local owner = B.ownerOf(stamped);
			local before = owner.Favor;
			local snap = B.snapshot([stamped]);
			snap.Parties[0].Allied = false;
			B.Record[stamped.getID()] <- { Killed = 3, ByPlayer = 3 };
			B.resolve(snap);
			this.log(format("PROBE battle 1: killed 3 of %s's men: Favor %.1f -> %.1f, last memory: %s", owner.Name, before, owner.Favor,
				owner.Memory.len() == 0 ? "-" : owner.Memory.top().Text));
		}
		local town = m.getNearestSettlement();
		local owner = town.getOwner();
		local lord = null;
		foreach (c in m.State.Contacts)
			if (lord == null && c.Archetype == "lord" && !::MSU.isNull(owner) && c.FactionID == owner.getID()) lord = c;
		if (lord != null)
			::Contacts.Writs.grant(lord, 14);
		local bandits = ::World.FactionManager.getFactionOfType(::Const.FactionType.Bandits);
		local band = bandits.spawnEntity(town.getTile(), "Brigand Raiders", false, ::Const.World.Spawn.BanditRoamers, 60);
		local snap2 = B.snapshot([band]);
		snap2.PlayerTile = town.getTile();
		B.Record[band.getID()] <- { Killed = 4, ByPlayer = 4 };
		band.die();
		local tid = town.getID();
		local defenders = m.contactsWhere(@(_c) _c.HomeID == tid);
		local before2 = defenders.map(@(_c) _c.Favor);
		local lordBefore = lord == null ? 0.0 : lord.Favor;
		B.resolve(snap2);
		foreach (i, c in defenders)
			this.log(format("PROBE battle 2: %s (%s) Favor %.1f -> %.1f", c.Name, c.Archetype, before2[i], c.Favor));
		if (lord != null)
			this.log(format("PROBE battle 2: writ from %s: Favor %.1f -> %.1f", lord.Name, lordBefore, lord.Favor));
	}

	// Scripted battles: kill every enemy once the tactical scene is up (safe to call before it is).
	function testKillEnemies()
	{
		if (!::Tactical.isVisible() || !("Entities" in ::Tactical) || ::Tactical.Entities == null)
		{
			this.log("PROBE battle not loaded yet");
			return;
		}
		local bro = ::World.getPlayerRoster().getAll()[0];
		local n = 0;
		foreach (a in ::Tactical.Entities.getAllInstancesAsArray())
		{
			if (a.isAlive() && !a.isAlliedWithPlayer())
			{
				a.kill(bro, null, ::Const.FatalityType.None, false);
				n++;
			}
		}
		this.log("PROBE killed " + n + " enemies");
	}

	function testExitBattle()
	{
		if (!::Tactical.isVisible() || ::Tactical.State == null)
		{
			this.log("PROBE not in battle");
			return;
		}
		::Tactical.State.exitTactical();
		this.log("PROBE exit tactical");
	}

	// Accept the contract "Ask for work" last created, as the player would after reading the offer.
	// ---- slice 2b probes (scripted runs)
	function testAddItems( _script, _n = 1 )
	{
		for (local i = 0; i < _n; i++)
			::World.Assets.getStash().add(::new("scripts/items/" + _script));
	}

	// Pick the event option whose text starts with _prefix (scripted runs click through dialogs blind).
	function testChooseOption( _prefix )
	{
		local ev = ::World.Events.m.ActiveEvent;
		if (ev == null || ev.m.ActiveScreen == null)
			return this.log("PROBE choose '" + _prefix + "': no event");
		foreach (i, o in ev.m.ActiveScreen.Options)
		{
			if (o.Text.find(_prefix) == 0)
			{
				::World.Events.processInput(i);
				return this.testEventState("chose '" + _prefix + "'");
			}
		}
		this.testEventState("choose '" + _prefix + "': no such option");
	}

	// The whole stash slice in the nearest town: an item want handed over, gifts by taste, heraldry sold, trade counted.
	function testStash()
	{
		local m = ::Contacts.Manager;
		local st = ::Contacts.Stash;
		local here = this.testTownContacts();
		local town = here.Town;
		local wanter = null;
		foreach (c in here.Contacts)
			if (wanter == null && (c.Archetype in ::Contacts.ItemWants)) wanter = c;
		if (wanter == null)
			wanter = here.Contacts[0];
		// 1. "Bring me...": an item want, the items, the hand-over
		local arch = (wanter.Archetype in ::Contacts.ItemWants) ? wanter.Archetype : "huntmaster";
		local choice = ::Contacts.ItemWants[arch][0];
		local info = st.itemInfo(choice[0]);
		wanter.Want <- { Type = "items", Target = -1, Crowns = 0, Count = choice[1], ItemID = info.ID, ItemName = info.Name, Icon = info.Icon, Value = info.Value,
			ExpiresDay = ::World.getTime().Days + 15 };
		this.log("PROBE stash want: " + wanter.Name + " (" + wanter.Archetype + ") " + ::Contacts.Life.wantText(wanter) + " canHandOver " + st.canHandOver(wanter));
		this.testAddItems(choice[0], choice[1]);
		local money = ::World.Assets.getMoney();
		local f0 = wanter.Favor;
		this.log("PROBE stash want now: " + ::Contacts.Life.wantText(wanter) + " canHandOver " + st.canHandOver(wanter) + " button '" + st.handOverText(wanter.Want) + "'");
		local res = st.handOver(wanter, town);
		this.log(format("PROBE stash hand-over: favor %.1f -> %.1f, crowns +%d, items left %d, want %s, text: %s", f0, wanter.Favor,
			::World.Assets.getMoney() - money, st.countItems(info.ID), ::Contacts.Life.hasWant(wanter) ? "still there" : "fulfilled", res == null ? "null" : res.Text));
		// 2. gifts: what each contact here would be offered, then one gift each way
		foreach (s in ["misc/werewolf_pelt_item", "loot/golden_chalice_item", "misc/happy_powder_item", "loot/silverware_item", "loot/ornate_tome_item"])
			this.testAddItems(s);
		foreach (c in here.Contacts)
		{
			local offers = st.offerCandidates(c);
			this.log("PROBE stash offers for " + c.Name + " (" + c.Archetype + "): " + (offers.len() == 0 ? "-" : offers.map(@(_o) st.itemName(_o.Item) + "=" + _o.Shown).reduce(@(_a, _b) _a + ", " + _b)));
		}
		local giver = here.Contacts[here.Contacts.len() - 1];
		local offers = st.offerCandidates(giver);
		if (offers.len() != 0)
		{
			local f1 = giver.Favor;
			local r = st.give(giver, offers[0].Item, town);
			this.log(format("PROBE stash gift to %s: %s, favor %.1f -> %.1f: %s", giver.Name, st.itemName(offers[0].Item), f1, giver.Favor, r.Text));
			local again = st.offerCandidates(giver);
			if (again.len() != 0)
			{
				f1 = giver.Favor;
				st.give(giver, again[0].Item, town);
				this.log(format("PROBE stash second gift to %s within the week: favor %.1f -> %.1f", giver.Name, f1, giver.Favor));
			}
		}
		// 3. heraldry: a house's shield sold in a town of that house
		local owner = town.getOwner();
		if (owner != null && owner.getType() == ::Const.FactionType.NobleHouse)
		{
			local shield = ::new("scripts/items/shields/faction_heater_shield");
			shield.setFaction(owner.getBanner());
			::World.Assets.getStash().add(shield);
			local lines = st.tooltipLines(shield);
			local before = here.Contacts.map(@(_c) _c.Favor);
			st.onSold(shield, town, 50);
			st.onSold(shield, town, 50);
			st.onSold(shield, town, 50);
			st.onSold(shield, town, 50);
			local after = here.Contacts.map(@(_c) _c.Favor);
			local moved = [];
			foreach (i, c in here.Contacts)
				if (after[i] != before[i]) moved.push(format("%s %.1f", c.Name, after[i] - before[i]));
			this.log("PROBE stash heraldry: tooltip '" + (lines.len() == 0 ? "-" : lines[lines.len() - 1].text) + "'; four shields sold in " + town.getName() + ": " + (moved.len() == 0 ? "nobody minded" : moved.reduce(@(_a, _b) _a + ", " + _b)));
		}
		else
			this.log("PROBE stash heraldry: " + town.getName() + " has no noble owner");
		// 4. patronage trade: buy through a patron
		local patron = null;
		foreach (c in here.Contacts)
		{
			if (patron == null && ::Contacts.Services.getStatus(c, "Discount", town).Available && ["fence", "thieftaker", "huntmaster", "herbalist"].find(c.Archetype) == null)
				patron = c;
		}
		if (patron != null)
		{
			::Contacts.Services.use(patron, "Discount", town);
			local i0 = patron.Influence;
			for (local i = 0; i < 6; i++)
			{
				local it = ::new("scripts/items/loot/golden_chalice_item");
				st.countTrade(it, town, 900, false);
				if (i == 0)
					st.countTrade(it, town, 900, false);   // bought back: counts once
			}
			this.log(format("PROBE stash patronage trade: %s (%s) Influence %.1f -> %.1f after 5400 crowns of purchases", patron.Name, patron.Archetype, i0, patron.Influence));
		}
		else
			this.log("PROBE stash patronage trade: no patron available here");
	}

	// ---- slice 2c probes (scripted runs)
	// A rank bought from a lord here, its pay on a contract, local perks, a demotion, then all lost by attacking.
	function testRanks()
	{
		local m = ::Contacts.Manager;
		local R = ::Contacts.Ranks;
		local here = this.testTownContacts();
		local lord = null;
		foreach (c in m.State.Contacts)
		{
			local f = ::World.FactionManager.getFaction(c.FactionID);
			if (lord == null && c.Archetype == "lord" && f != null && f.getType() == ::Const.FactionType.NobleHouse && m.getEntity(c) != null)
				lord = c;
		}
		local f = ::World.FactionManager.getFaction(lord.FactionID);
		lord.Favor = 90.0;
		lord.Influence = 60.0;
		f.setPlayerRelation(90.0);
		::World.Assets.addMoney(20000);
		local town = here.Town;
		for (local i = 1; i <= 4; i++)
		{
			lord.Cooldowns = {};
			local st = ::Contacts.Services.getStatus(lord, "Rank", town);
			local res = st.Available ? ::Contacts.Services.use(lord, "Rank", town) : null;
			this.log(format("PROBE rank %d: available %s %s | %s", i, "" + st.Available, st.Reason, res == null ? "-" : res.Text));
		}
		local sits = 0;
		foreach (s in ::World.EntityManager.getSettlements())
			sits += s.getSituationByID("situation.contacts_rank") != null ? 1 : 0;
		this.log(format("PROBE rank now %d (%s); rank situations in %d towns; second contract allowed %s; decay mult %.1f; failure -10 -> %.1f",
			R.get(f.getID()), R.rankText(f), sits, "" + R.allowsSecondContract(f), R.decayMult(f), R.beforeRelation(f, -10.0, "Failed to deliver cargo")));
		// pay: a fake contract
		local k = { m = { PaymentMult = 1.0, Flags = ::new("scripts/tools/tag_collection") }, getFaction = @() f.getID() };
		R.applyPay(k);
		R.applyPay(k);
		this.log(format("PROBE rank pay mult on a house contract: %.2f (applied once)", k.m.PaymentMult));
		// a week below the minimum: one rank down
		f.setPlayerRelation(60.0);
		local d0 = ::World.getTime().Days;
		for (local d = d0 + 1; d <= d0 + 8; d++)
			R.onNewDay(d);
		this.log("PROBE rank after a week at relation 60: " + R.rankText(f) + "; letters pending " + ::Contacts.Letters.pendingCount());
		f.addPlayerRelation(-10.0, "Attacked them");
		this.log("PROBE rank after attacking them: " + R.rankText(f));
	}

	// Letters: one of each kind, read through the real pool event.
	function testLetters()
	{
		local m = ::Contacts.Manager;
		local L = ::Contacts.Letters;
		local here = this.testTownContacts();
		local c = here.Contacts[0];
		c.Known = true;
		c.Favor = 30.0;
		m.addFavor(c.UID, 15.0, "test", false);   // crosses into Friendly: a thanks letter
		L.state().LastDay = -100;
		L.post("callback", c.UID, { Sub = "gift", Crowns = 120 });
		this.log(format("PROBE letters pending %d backlog %d", L.pendingCount(), L.state().Backlog.len()));
	}

	function testFireLetter()
	{
		local money = ::World.Assets.getMoney();
		local ok = ::World.Events.fire("event.contacts_letter");
		local ev = ::World.Events.m.ActiveEvent;
		this.log(format("PROBE letter fired %s: %s | %s | crowns +%d", "" + ok, ev == null ? "-" : ev.m.Title,
			ev == null || ev.m.Data == null ? "-" : ev.m.Data.Text, ::World.Assets.getMoney() - money));
	}

	// Witness: a vanilla event in this town moves the town's relation; who heard?
	function testWitness()
	{
		local m = ::Contacts.Manager;
		local here = this.testTownContacts();
		local ev = ::World.Events.m.Events[0];
		local hadTown = ::Contacts.Contracts.getM(ev, "Town", "none") != "none";
		local oldTown = hadTown ? ev.m.Town : null;
		if (hadTown)
			ev.m.Town = here.Town;
		else
			ev.m.Town <- here.Town;
		local oldScreen = ::Contacts.Contracts.getM(ev, "ActiveScreen", null);
		ev.m.ActiveScreen <- { List = [] };   // Hardened adds the relation change to the screen's list
		::World.Events.m.ActiveEvent = ev;
		local f = here.Town.getFactionOfType(::Const.FactionType.Settlement);
		local before = here.Contacts.map(@(_c) _c.Favor);
		f.addPlayerRelation(8.0, "You helped build a mill");
		::World.Events.m.ActiveEvent = null;
		ev.m.ActiveScreen = oldScreen;
		if (hadTown)
			ev.m.Town = oldTown;
		else
			delete ev.m.Town;
		foreach (i, c in here.Contacts)
			if (c.Favor != before[i]) this.log(format("PROBE witness: %s %+.1f (%s)", c.Name, c.Favor - before[i], ("Memory" in c && c.Memory != null && c.Memory.len() != 0) ? c.Memory[c.Memory.len() - 1].Text : ""));
	}

	// Conquest, a crisis, and offers that expire (asked-for and ordinary).
	function testWorldNews()
	{
		local m = ::Contacts.Manager;
		local W = ::Contacts.World;
		local here = this.testTownContacts();
		local town = here.Town;
		local old = town.getOwner();
		local other = null;
		foreach (f in ::World.FactionManager.getFactionsOfType(::Const.FactionType.NobleHouse))
			if (other == null && f.getID() != old.getID()) other = f;
		town.setOwner(other);
		town.setOwner(old);
		W.applyCrisis(1, 1.0, "began");
		local n = 0;
		foreach (c in ::World.Contracts.m.Open)
		{
			if (::Contacts.Contracts.getPatronUID(c) == -1 || n >= 2)
				continue;
			if (n == 0)
				c.m.Flags.set("Contacts.Asked", true);
			c.m.TimeOut = ::Time.getVirtualTimeF() - 0.5;
			if (c.m.TimeOut == 0.0)
				c.m.TimeOut = -0.25;
			n++;
		}
		W.LastCheck = -10.0;
		W.onOffersExpiring(::World.Contracts.m.Open);
		this.log(format("PROBE expired %d offers at time %.2f; open %d", n, ::Time.getVirtualTimeF(), ::World.Contracts.m.Open.len()));
		foreach (e in ::Contacts.Chronicle.recent(8))
			this.log("PROBE chronicle: " + ::Contacts.Chronicle.text(e));
		this.log("PROBE tavern (paid): " + ::Contacts.Chronicle.rumorFor(town, true));
		this.log("PROBE tavern (free): " + ::Contacts.Chronicle.rumorFor(town, false));
	}

	// ---- 2b stretch probes (scripted runs): documents dropped by the real loot code, then handed over; an heirloom
	function testDocuments()
	{
		local m = ::Contacts.Manager;
		local D = ::Contacts.Documents;
		local st = ::World.State;
		local saved = st.m.PartiesInCombat;
		local oldD = D.Cfg.DispatchChance;
		local oldL = D.Cfg.LedgerChance;
		D.Cfg.DispatchChance = 100;
		D.Cfg.LedgerChance = 100;
		local box = ::new("scripts/items/stash_container");
		box.setResizable(true);
		// a noble patrol beaten
		local house = ::World.FactionManager.getFactionsOfType(::Const.FactionType.NobleHouse)[0];
		local party = house.spawnEntity(::World.State.getPlayer().getTile(), "Probe Company", true, ::Const.World.Spawn.Noble, 120);
		st.m.PartiesInCombat = [party];
		local allied = party.isAlliedWithPlayer();
		::World.FactionManager.getFaction(party.getFaction()).setPlayerRelation(0.0);
		D.onLoot(box, true);
		// a bandit camp burned
		local camp = null;
		foreach (loc in ::World.EntityManager.getLocations())
		{
			local f = ::World.FactionManager.getFaction(loc.getFaction());
			if (camp == null && f != null && f.getType() == ::Const.FactionType.Bandits && loc.isAlive() && D.nearestFence(loc.getTile()) != null)
				camp = loc;
		}
		st.m.PartiesInCombat = [camp];
		D.onLoot(box, true);
		// hunters beaten: their writ
		local issuer = null;
		foreach (c in m.State.Contacts)
			if (issuer == null && c.Archetype != "lord" && m.getEntity(c) != null && c.FactionID == party.getFaction()) issuer = c;
		D.PendingWrit = issuer == null ? -1 : issuer.UID;
		D.onLoot(box, true);
		st.m.PartiesInCombat = saved;
		D.Cfg.DispatchChance = oldD;
		D.Cfg.LedgerChance = oldL;
		local docs = box.getItems().filter(@(_i, _it) _it != null);
		this.log("PROBE documents dropped: " + docs.len() + " (patrol was allied " + allied + "): " + (docs.len() == 0 ? "-" : docs.map(@(_d) _d.getName() + " [" + _d.getFlags().get("Contacts.AuthorName") + "]").reduce(@(_a, _b) _a + ", " + _b)));
		foreach (d in docs)
		{
			::World.Assets.getStash().add(d);
			local roles = [];
			foreach (c in m.State.Contacts)
			{
				local r = D.roleFor(c, d);
				if (r != null)
					roles.push({ C = c, R = r });
			}
			roles.sort(@(_a, _b) (_a.R == "buyer" ? 0 : 1) <=> (_b.R == "buyer" ? 0 : 1));
			this.log(format("PROBE %s: %d people care (%s)", d.getName(), roles.len(), roles.len() == 0 ? "-" : roles.map(@(_x) _x.C.Name + "=" + _x.R).slice(0, ::Math.min(4, roles.len())).reduce(@(_a, _b) _a + ", " + _b)));
			if (roles.len() == 0)
				continue;
			local pick = roles[0];
			if (d.getFlags().get("Contacts.Kind") == "writ")
			{
				foreach (x in roles)
					if (x.R == "liege") pick = x;
			}
			local f0 = pick.C.Favor;
			local money = ::World.Assets.getMoney();
			local res = D.hand(pick.C, d, pick.R, ::Contacts.Life.getHome(pick.C));
			this.log(format("PROBE handed %s to %s as %s: favor %.1f -> %.1f, crowns +%d | %s", d.getName(), pick.C.Name, pick.R, f0, pick.C.Favor,
				::World.Assets.getMoney() - money, res.Text));
			if (pick.R == "liege" && issuer != null)
			{
				issuer.Favor = -60.0;
				foreach (c in m.State.Contacts)
				{
					local ps = ::Contacts.Services.getStatus(c, "Pardon", ::Contacts.Life.getHome(c));
					if (ps.Target != null && ps.Target.UID == issuer.UID)
					{
						this.log(format("PROBE pardon for %s via %s: %d crowns, %.1f Favor (half: %s)", issuer.Name, c.Name, ps.Crowns, ps.FavorCost, "" + issuer.PardonHalf));
						break;
					}
				}
			}
		}
	}

	function testHeirloom()
	{
		local m = ::Contacts.Manager;
		local H = ::Contacts.Heirlooms;
		local owner = null;
		local camp = null;
		foreach (c in m.State.Contacts)
		{
			if (owner != null || H.Cfg.Archetypes.find(c.Archetype) == null)
				continue;
			c.Influence = ::Math.maxf(c.Influence, 40.0);
			local cp = H.campFor(c);
			if (cp != null)
			{
				owner = c;
				camp = cp;
			}
		}
		if (owner == null)
			return this.log("PROBE heirloom: nobody with a camp nearby");
		owner.Known = true;
		owner.Want <- null;
		local want = { Type = "heirloom", Target = camp.getID(), Crowns = 0, ExpiresDay = ::World.getTime().Days + 30 };
		H.plant(owner, camp, want);
		owner.Want <- want;
		this.log("PROBE heirloom want: " + owner.Name + " " + ::Contacts.Life.wantText(owner) + "; canHandOver " + ::Contacts.Stash.canHandOver(owner));
		// the camp is cleared: its loot is yours
		local item = null;
		foreach (it in camp.getLoot().getItems())
			if (it != null && H.isHeirloom(it)) item = it;
		camp.getLoot().remove(item);
		::World.Assets.getStash().add(item);
		local tip = ::Contacts.Stash.tooltipLines(item);
		this.log("PROBE heirloom in stash: " + item.getName() + " | " + (tip.len() == 0 ? "-" : tip[tip.len() - 1].text) + " | button '" + ::Contacts.Stash.handOverText(owner.Want) + "' canHandOver " + ::Contacts.Stash.canHandOver(owner));
		local f0 = owner.Favor;
		local i0 = owner.Influence;
		local res = ::Contacts.Stash.handOver(owner, ::Contacts.Life.getHome(owner));
		this.log(format("PROBE heirloom returned: favor %.1f -> %.1f, influence %.1f -> %.1f, want %s | %s", f0, owner.Favor, i0, owner.Influence,
			::Contacts.Life.hasWant(owner) ? "still there" : "fulfilled", res == null ? "null" : res.Text));
	}

	// ---- pass 3a probes (scripted runs)
	function testFeuds()
	{
		local m = ::Contacts.Manager;
		local F = ::Contacts.Feuds;
		local fm = ::World.FactionManager;
		// 1. a blood feud between two lords of non-allied houses
		local a = null;
		local b = null;
		foreach (x in m.State.Contacts)
			foreach (y in m.State.Contacts)
				if (a == null && x.Archetype == "lord" && y.Archetype == "lord" && x.FactionID != y.FactionID && !fm.isAllied(x.FactionID, y.FactionID)) { a = x; b = y; }
		if (a == null)
		{
			foreach (x in m.State.Contacts)
				foreach (y in m.State.Contacts)
					if (a == null && x.Archetype == "lord" && y.Archetype == "lord" && x.FactionID != y.FactionID) { a = x; b = y; }
		}
		local f = F.start("blood", a, b, "a probe");
		local sits = 0;
		foreach (s in ::World.EntityManager.getSettlements())
			foreach (sit in s.getSituations()) sits += sit.getID() == "situation.contacts_feud" ? 1 : 0;
		this.log("PROBE feud: " + (f == null ? "none" : F.title(f)) + "; situations " + sits + "; " + (f == null ? "" : F.describe(f)));
		F.onContract(a.UID, -1, "success");
		F.onContract(a.UID, -1, "success");
		local fa = a.Favor;
		F.push(f, 70.0, 1);
		sits = 0;
		foreach (s in ::World.EntityManager.getSettlements())
			foreach (sit in s.getSituations()) sits += sit.getID() == "situation.contacts_feud" ? 1 : 0;
		this.log(format("PROBE feud resolved: active %d, situations left %d, %s favor %.1f -> %.1f, %s favor %.1f", F.active().len(), sits, a.Name, fa, a.Favor, b.Name, b.Favor));
		// 2. raids with a culprit: two raids by the same house
		local town = this.testTownContacts().Town;
		local house = null;
		foreach (h in fm.getFactionsOfType(::Const.FactionType.NobleHouse))
			if (house == null && (town.getOwner() == null || h.getID() != town.getOwner().getID())) house = h;
		local raider = house.spawnEntity(::World.State.getPlayer().getTile(), "Raiders", true, ::Const.World.Spawn.Noble, 100);
		foreach (i in [1, 2])
		{
			F.CurrentRaider = raider;
			town.addSituation(::new("scripts/entity/world/settlements/situations/raided_situation"), 2);
			F.CurrentRaider = null;
		}
		local avenger = null;
		foreach (c in m.State.Contacts)
			if (::Contacts.Life.hasWant(c) && c.Want.Type == "avenge") avenger = c;
		local hates = false;
		if (avenger != null)
			foreach (t in avenger.Traits) hates = hates || (t.ID == "hates_house" && t.Param == house.getID());
		this.log("PROBE raid: " + (avenger == null ? "no avenger" : avenger.Name + " " + ::Contacts.Life.wantText(avenger) + "; hates the house now: " + hates));
		F.onEnemiesBeaten(house.getID());
		this.log("PROBE raid avenged: want " + (avenger != null && ::Contacts.Life.hasWant(avenger) ? "still there" : "fulfilled"));
		// 3. an AI battle: the owned patrol beat bandits
		local owner = ::Contacts.Battle.ownerOf(raider);
		if (owner == null)
		{
			owner = this.testTownContacts().Contacts[0];
			raider.getFlags().set("Contacts.Owner", owner.UID);
		}
		local i0 = owner.Influence;
		local bandits = ::World.FactionManager.getFactionOfType(::Const.FactionType.Bandits).getID();
		F.resolveAIBattle({ ID = 1, Seen = 2, Parties = [{ ID = raider.getID(), Ref = raider, Faction = raider.getFaction(), Owner = owner.UID, Name = "Raiders", Lost = false }, { ID = -2, Ref = null, Faction = bandits, Owner = -1, Name = "Brigands", Lost = true }] });
		this.log(format("PROBE AI battle: %s's men beat brigands, Influence %.1f -> %.1f", owner.Name, i0, owner.Influence));
		// 4. a sponsored situation
		local sp = null;
		foreach (c in m.State.Contacts)
		{
			if (sp != null || !(c.Archetype in F.Cfg.Sponsors) || c.Archetype == "lord")
				continue;
			local home = ::Contacts.Life.getHome(c);
			if (home == null || home.getTile().getDistanceTo(::World.State.getPlayer().getTile()) <= 10 || home.getSituations().len() > 1)
				continue;
			c.Influence = c.InfluenceBase + 12.0;
			if (F.sponsor(c))
				sp = c;
		}
		if (sp != null)
		{
			local home = ::Contacts.Life.getHome(sp);
			foreach (sit in home.getSituations())
			{
				local by = F.sponsorOf(sit);
				if (by != null)
				{
					local tip = sit.getTooltip();
					this.log("PROBE sponsored: " + sit.getName() + " in " + home.getName() + "; tooltip ends: " + tip[tip.len() - 1].text + "; base now " + sp.InfluenceBase);
				}
			}
		}
		else
			this.log("PROBE sponsored: nobody could sponsor");
	}

	// ---- pass 3c probes (scripted runs)
	function testIntrigue()
	{
		local m = ::Contacts.Manager;
		local I = ::Contacts.Intrigue;
		local day = ::World.getTime().Days;
		// 1. a scheme, heard of, and a warning
		I.Cfg.SchemeChancePerDay = 100;
		I.maybeStartScheme(day);
		I.Cfg.SchemeChancePerDay = 5;
		local s = I.schemes().len() == 0 ? null : I.schemes()[0];
		if (s == null)
			this.log("PROBE scheme: none could start");
		else
		{
			s.Heard = true;
			this.log("PROBE scheme: " + I.schemeText(s));
			local b = m.getContact(s.B);
			local f0 = b.Favor;
			local res = I.warn(s);
			this.log(format("PROBE warned %s: favor %.1f -> %.1f | %s", b.Name, f0, b.Favor, res.Text));
			local a = m.getContact(s.A);
			local ia = a.Influence;
			local ib = b.Influence;
			I.resolveScheme(s);
			this.log(format("PROBE scheme resolved: %s Influence %.1f -> %.1f, %s %.1f -> %.1f; schemes left %d", a.Name, ia, a.Influence, b.Name, ib, b.Influence, I.schemes().len()));
		}
		// 2. the rival company
		local any = null;
		foreach (c in m.State.Contacts)
			if (any == null && m.getEntity(c) != null) any = c;
		I.Cfg.RivalTakesWant = 100;
		local f1 = any.Favor;
		I.onWantExpired(any);
		I.Cfg.RivalTakesWant = 35;
		this.log(format("PROBE rival: %s took a want of %s (favor %.1f -> %.1f, tie %d)", I.rival().Name, any.Name, f1, any.Favor, I.rivalTie(any.UID)));
		// 3. a lord's rise
		local lord = null;
		foreach (c in m.State.Contacts)
			if (lord == null && c.Archetype == "lord" && c.Name.find("Baron ") == 0 && m.getEntity(c) != null) lord = c;
		if (lord != null)
		{
			lord.Influence = 90.0;
			lord.Successes <- 2;
			I.checkRiseFall(day);
			I.checkRiseFall(day + 20);
			this.log("PROBE rise: now " + lord.Name + "; entity name " + m.getEntity(lord).getName());
		}
		// 4. a contested succession
		local dead = null;
		foreach (c in m.State.Contacts)
			if (dead == null && c.Archetype == "lord" && !c.IsExtra && (lord == null || c.UID != lord.UID) && m.getEntity(c) != null) dead = c;
		foreach (c in m.contactsWhere(@(_c) _c.FactionID == dead.FactionID && _c.Archetype == "lord" && _c.UID != dead.UID))
			c.Influence = 80.0;
		local heir = ::Contacts.Life.killContact(dead.UID, "fell from his horse (probe)");
		local k = heir == null ? null : I.contestOf(heir.UID);
		this.log("PROBE succession: heir " + (heir == null ? "none" : heir.Name) + "; contest " + (k == null ? "none" : m.getContact(k.Claimant).Name + " against " + m.getContact(k.Heir).Name));
		if (k != null)
		{
			I.back(k, k.Claimant);
			I.resolveContests(k.EndDay);
			local cl = m.getContact(k.Claimant);
			this.log(format("PROBE succession resolved: %s Influence %.1f, contests left %d", cl.Name, cl.Influence, I.st().Contests.len()));
		}
	}

	// ---- M5 balance: a 200-day simulation with distributions before and after
	function stats( _tag )
	{
		local m = ::Contacts.Manager;
		local inf = [];
		local fav = [];
		foreach (c in m.State.Contacts)
		{
			inf.push(c.Influence);
			fav.push(c.Favor);
		}
		local f = function( _a ) {
			_a.sort();
			local sum = 0.0;
			foreach (x in _a) sum += x;
			return format("min %.0f p25 %.0f mean %.1f p75 %.0f max %.0f", _a[0], _a[_a.len() / 4], sum / _a.len(), _a[_a.len() * 3 / 4], _a.top());
		};
		local low = m.contactsWhere(@(_c) _c.Influence <= 5.0).len();
		local high = m.contactsWhere(@(_c) _c.Influence >= 85.0).len();
		this.log(format("BALANCE %s | contacts %d | Influence %s | <=5: %d, >=85: %d | Favor %s", _tag, m.State.Contacts.len(), f(inf), low, high, f(fav)));
	}

	function testBalance( _days = 200 )
	{
		local m = ::Contacts.Manager;
		m.ensureSynced("balance");
		foreach (c in m.State.Contacts)
			c.Known = true;
		this.stats("start");
		for (local d = 2; d <= _days; d++)
		{
			::Contacts.Life.onNewDay(d);
			while (::World.Statistics.hasNews("contacts_letter"))
				::World.Statistics.popNews("contacts_letter");
		}
		::Contacts.Life.processDeaths();
		this.stats("end");
		this.log(format("BALANCE world | feuds active %d | schemes %d | chronicle %d | rival ties %d", ::Contacts.Feuds.active().len(),
			::Contacts.Intrigue.schemes().len(), ::Contacts.Chronicle.list().len(), ::Contacts.Intrigue.rival().Ties.len()));
	}

	// ---- soak test: the world runs on its own (sped up); events are clicked through, battles won, a status every 10 days.
	SoakSpeed = 8.0,
	SoakLastDay = -1,
	SoakTicks = 0,
	SoakStats = null,
	SoakActive = false,
	SoakLastTick = 0.0,

	function testSoak( _speed = 8.0 )
	{
		this.SoakSpeed = _speed;
		this.SoakActive = true;
		this.SoakStats = { Events = 0, Battles = 0, OurEvents = 0, StartDay = ::World.getTime().Days };
		::Contacts.Manager.ensureSynced("soak");
		local player = ::World.State.getPlayer();
		if (player != null)
			player.setAttackableByAI(false);   // the company stays out of the world's fights
		this.log("PROBE soak started at day " + ::World.getTime().Days + ", speed x" + _speed);
	}

	// Soak with play: every 3 days the company works for someone, uses a service, offers a gift; a save/load mid-run.
	SoakPlay = false,
	SoakPlayDay = -1,
	SoakSaveDay = -1,

	function testSoakPlay( _speed = 16.0, _saveDay = 150 )
	{
		this.SoakPlay = true;
		this.SoakSaveDay = _saveDay;
		this.SoakStats = null;
		this.testSoak(_speed);
		this.SoakStats.Jobs <- 0;
		this.SoakStats.Services <- 0;
		this.SoakStats.Gifts <- 0;
		this.SoakStats.Loads <- 0;
	}

	function soakPlayStep( _day )
	{
		local m = ::Contacts.Manager;
		local st = this.SoakStats;
		if (!("Jobs" in st))
		{
			st.Jobs <- 0; st.Services <- 0; st.Gifts <- 0; st.Loads <- 0;   // after a load, the stats table is fresh
		}
		if (this.SoakSaveDay != -1 && _day >= this.SoakSaveDay)
		{
			this.SoakSaveDay = -1;
			this.log("PROBE soak saving and reloading at day " + _day);
			::World.State.saveCampaign("soak");
			::Time.scheduleEvent(::TimeUnit.Real, 200, function( _t ) {   // load from a timer, not from inside the map's update
				::Contacts.Debug.SoakStats.Loads++;
				::World.State.loadCampaign("soak");
			}, null);
			return;
		}
		local known = m.contactsWhere(@(_c) _c.Known && ::Contacts.Life.getHome(_c) != null && m.getEntity(_c) != null);
		if (known.len() == 0)
			return;
		local c = known[::Math.rand(0, known.len() - 1)];
		local home = ::Contacts.Life.getHome(c);
		// A job: ask, accept, finish (70% success, 10% poor-ish failure, 20% failure).
		if (::World.Contracts.getActiveContract() == null)
		{
			foreach (id in ["PrivateJob", "Work"])
			{
				local stt = ::Contacts.Services.getStatus(c, id, home);
				if (!stt.Available)
					continue;
				local box = { Res = null };
				::Contacts.safeCall("soak job " + id, function() { box.Res = ::Contacts.Services.use(c, id, home); });
				if (box.Res == null || ("NoCharge" in box.Res))
					continue;
				::Contacts.safeCall("soak accept", @() ::Contacts.Debug.testAcceptRequested());
				::Contacts.safeCall("soak finish", @() ::Contacts.Debug.finishActiveContract(::Math.rand(1, 100) <= 70));
				st.Jobs++;
				break;
			}
		}
		// A service.
		local svcs = ["Discount", "Recruits", "Intel", "Introduction", "Rank", "Pardon", "Writ", "BlackMarket"];
		local id = svcs[::Math.rand(0, svcs.len() - 1)];
		if (::Contacts.Services.getStatus(c, id, home).Available)
		{
			::Contacts.safeCall("soak service " + id, @() ::Contacts.Services.use(c, id, home));
			st.Services++;
		}
		// A gift or a hand-over, sometimes.
		if (::Contacts.Stash.canHandOver(c))
			::Contacts.Stash.handOver(c, home);
		else if (::Math.rand(1, 3) == 1)
		{
			this.testAddItems("loot/silverware_item", 1);
			local offers = ::Contacts.Stash.offerCandidates(c);
			if (offers.len() != 0)
			{
				local o = offers[0];
				if (o.Special == null)
					::Contacts.Stash.give(c, o.Item, home);
				st.Gifts++;
			}
		}
	}

	// Called from the world's and the battle's own updates (timers are dropped when the game switches between them).
	function soakPump()
	{
		if (!this.SoakActive)
			return;
		local now = ::Time.getRealTimeF();
		if (now - this.SoakLastTick < 1.5)
			return;
		this.SoakLastTick = now;
		::Contacts.safeCall("soak tick", @() ::Contacts.Debug.soakStep());
	}

	function soakStep()
	{
		this.SoakTicks++;
		local st = this.SoakStats;
		if (this.SoakTicks % 20 == 0)
		{
			local ws = ::World.State;
			local ev = ::World.Events.m.ActiveEvent;
			this.log(format("SOAKBEAT tick %d day %d hour %d | paused %s auto %s speed %.1f | event %s screen %s | tactical %s | backsteps %s | eventScreen %s",
				this.SoakTicks, ::World.getTime().Days, ::World.getTime().Hours, "" + ws.m.IsGamePaused, "" + ws.m.IsGameAutoPaused, ::World.getSpeedMult(),
				ev == null ? "-" : ev.getID(), (ev == null || ev.m.ActiveScreen == null) ? "-" : ev.m.ActiveScreen.ID, "" + ::Tactical.isVisible(),
				"" + ws.m.MenuStack.hasBacksteps(), "" + ws.m.EventScreen.isVisible()));
		}
		if (::Tactical.isVisible())
		{
			local alive = 0;
			if (("Entities" in ::Tactical) && ::Tactical.Entities != null)
			{
				foreach (a in ::Tactical.Entities.getAllInstancesAsArray())
					alive += (a.isAlive() && !a.isAlliedWithPlayer()) ? 1 : 0;
			}
			if (alive > 0)
			{
				// Only on one of our turns: with every enemy dead before the first turn, the game can't leave the battle.
				local active = ::Tactical.TurnSequenceBar.getActiveEntity();
				if (active != null && active.isPlayerControlled())
					this.testKillEnemies();
			}
			else if (::Tactical.State != null)
			{
				// Leave as a player does, from the results screen: forcing the way out before it opened could hang
				// (found with Hardened, 0.21.0). End the turn if the battle hasn't noticed it is over.
				local ts = ::Tactical.State;
				local results = ts.m.TacticalCombatResultScreen;
				if (results != null && results.isVisible() && !results.isAnimating())
				{
					ts.tactical_combat_result_screen_onLeavePressed();
					st.Battles++;
				}
				else if (!ts.isBattleEnded() && this.SoakTicks % 4 == 0)
					::Tactical.TurnSequenceBar.onNextTurnButtonPressed();
			}
			return;
		}
		local ev = ::World.Events.m.ActiveEvent;
		if (ev != null)
		{
			if (ev.getID().find("event.contacts") == 0)
				st.OurEvents++;
			else
				st.Events++;
			::World.Events.processInput(0);
			return;
		}
		// Events picked with option 1 let brothers go, and nobody is ever hired: by day ~290 the roster was empty and
		// the game ended (soak "sq"). Keep at least six men.
		local roster = ::World.getPlayerRoster();
		while (roster.getSize() < 6)
		{
			local bro = ::World.getTemporaryRoster().create("scripts/entity/tactical/player");   // as vanilla's events hire
			bro.setStartValuesEx(["militia_background"]);
			roster.add(bro);
			::World.getTemporaryRoster().clear();
			bro.onHired();
			st.Hired <- ("Hired" in st ? st.Hired : 0) + 1;
		}
		// An idle company starves and deserts by day 12 (game over): keep it fed and paid.
		if (::World.Assets.getMoney() < 5000)
			::World.Assets.addMoney(20000);
		if (::World.Assets.getFood() < 60)
		{
			for (local i = 0; i < 6; i++)
				::World.Assets.getStash().add(::new("scripts/items/supplies/ground_grains_item"));
			::World.Assets.updateFood();
		}
		local ws = ::World.State;
		local player = ws.getPlayer();
		if (player != null && player.isAttackableByAI())
			player.setAttackableByAI(false);   // again after a load
		if (ws.m.MenuStack.hasBacksteps())
		{
			ws.m.MenuStack.pop(true);   // close whatever screen is open (town, character, hiring...), past its validator
			return;
		}
		if (ws.m.IsGameAutoPaused)
		{
			// Force-closing the town screen re-pauses the map until one exact frame (vanilla's AutoUnpauseFrame);
			// when the harness misses that frame the map stays paused for good. Nothing is open now, so unpause.
			ws.m.AutoUnpauseFrame = 0;
			ws.setAutoPause(false);
			st.Unstuck <- ("Unstuck" in st ? st.Unstuck : 0) + 1;
		}
		if (ws.m.IsGamePaused || ::World.getSpeedMult() != this.SoakSpeed)
		{
			ws.m.LastWorldSpeedMult = this.SoakSpeed;   // setFastTime would reset it to its own 2x
			ws.m.IsGamePaused = true;
			ws.setPause(false);
		}
		local day = ::World.getTime().Days;
		if (this.SoakPlay && day != this.SoakPlayDay && day % 3 == 0)
		{
			this.SoakPlayDay = day;
			::Contacts.safeCall("soak play", @() ::Contacts.Debug.soakPlayStep(day));
		}
		if (day != this.SoakLastDay && day % 10 == 0)
		{
			this.SoakLastDay = day;
			local m = ::Contacts.Manager;
			local alive = m.State.Contacts.len();
			local wants = m.contactsWhere(@(_c) ::Contacts.Life.hasWant(_c)).len();
			this.log(format("SOAK day %d | contacts %d, wants %d, feuds %d, schemes %d, chronicle %d, letters pending %d | vanilla events %d, ours %d, battles %d%s",
				day, alive, wants, ::Contacts.Feuds.active().len(), ::Contacts.Intrigue.schemes().len(), ::Contacts.Chronicle.list().len(),
				::Contacts.Letters.pendingCount(), st.Events, st.OurEvents, st.Battles,
				("Jobs" in st) ? format(" | jobs %d, services %d, gifts %d, loads %d, unpaused %d, roster %d (refilled %d)", st.Jobs, st.Services, st.Gifts, st.Loads, "Unstuck" in st ? st.Unstuck : 0, ::World.getPlayerRoster().getSize(), "Hired" in st ? st.Hired : 0) : ""));
			this.selfCheck();
		}
	}

	function testAcceptRequested()
	{
		local k = ::Contacts.Contracts.LastRequested;
		if (k == null)
		{
			this.log("PROBE nothing requested to accept");
			return;
		}
		local emp = ::Tactical.getEntityByID(k.m.EmployerID);
		local home = ::Contacts.Contracts.getM(k, "Home", null);
		if (emp == null || ::MSU.isNull(home))
		{
			this.log(format("PROBE accept diag: %s id %d employer %s home %s started %s", ::Contacts.Contracts.typeID(k), k.getID(),
				emp == null ? "MISSING (" + k.m.EmployerID + ")" : emp.getName(), ::MSU.isNull(home) ? "MISSING" : home.getName(), "" + k.isStarted()));
			return;
		}
		if (!k.isStarted())
			k.start();
		::World.Contracts.setActiveContract(k);
		this.log("PROBE accepted " + k.getName() + " (active: " + (::World.Contracts.getActiveContract() == k) + ")");
	}

	// Ctrl+Shift+9: invariant check. Logs "SELFCHECK OK" or "SELFCHECK FAIL" lines (grep log.html).
	function selfCheck()
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
		{
			this.log("SELFCHECK FAIL: no state");
			return;
		}
		m.ensureSynced("selfcheck");
		local fails = [];
		local checks = 0;
		foreach (k, c in m.State.Contacts)
		{
			checks++;
			if (k != m.key(c.UID) || c.UID >= m.State.NextUID)
				fails.push("bad key/UID " + k);
			if (!(c.Archetype in ::Contacts.Archetypes))
				fails.push(c.Name + ": unknown archetype " + c.Archetype);
			foreach (t in c.Traits)
				if (!(t.ID in ::Contacts.Traits)) fails.push(c.Name + ": unknown trait " + t.ID);
			if (::World.FactionManager.getFaction(c.FactionID) == null)
				fails.push(c.Name + ": faction " + c.FactionID + " missing");
			if (c.HomeID != -1 && !m.isAlive(::World.getEntityByID(c.HomeID)))
				fails.push(c.Name + ": home " + c.HomeID + " gone");
			if (m.getEntity(c) == null)
				fails.push(c.Name + ": no roster character");
		}
		foreach (k, l in m.State.Links)
		{
			checks++;
			if (m.getContact(l.A) == null || m.getContact(l.B) == null)
				fails.push("link " + k + " has a missing end");
			else if (k != m.linkKey(l.A, l.B) || l.A >= l.B)
				fails.push("link " + k + " key/order wrong");
		}
		foreach (contract in ::World.Contracts.getOpenContracts())
		{
			checks++;
			local uid = ::Contacts.Contracts.getPatronUID(contract);
			if (uid == -1)
				continue;
			local c = m.getContact(uid);
			if (c == null)
				fails.push("contract " + contract.getName() + ": patron " + uid + " missing");
			else
			{
				local e = ::Tactical.getEntityByID(contract.m.EmployerID);
				if (::MSU.isNull(e) || e.getFlags().get("Contacts.UID") != uid)
					fails.push("contract " + contract.getName() + ": employer is not patron " + c.Name);
			}
		}
		local active = ::World.Contracts.getActiveContract();
		local p = ::Contacts.Contracts.Pending;
		if (p != null && (active == null || p.ContractID != active.getID()))
			fails.push("pending outcome belongs to no active contract");
		foreach (f in ::World.FactionManager.getFactions())
		{
			if (f == null || !m.isContactFaction(f) || f.getRoster().getSize() == 0)
				continue;
			checks++;
			local want = m.rosterSize(f);
			if (m.nonExtraCount(f) != want)
				fails.push(f.getName() + ": " + m.nonExtraCount(f) + " vanilla roster members, expected " + want);
		}
		if (fails.len() == 0)
			this.log("SELFCHECK OK (" + checks + " checks)");
		else
		{
			this.log("SELFCHECK FAIL (" + fails.len() + " of " + checks + " checks)");
			foreach (f in fails)
				this.log("SELFCHECK FAIL: " + f);
		}
		this.checksum("selfcheck");
	}

	// Ctrl+Shift+0: test succession (vanilla almost never removes roster members). Removes one non-extra contact
	// living in the current town (or nearest) and lets the roster refill; syncFaction then runs the heir rule.
	function killContactHere()
	{
		local m = ::Contacts.Manager;
		local here = this.contactsAtCurrentTown();
		foreach (c in here.Contacts)
		{
			if (c.IsExtra)
				continue;
			local e = m.getEntity(c);
			local f = ::World.FactionManager.getFaction(c.FactionID);
			if (e == null || f == null)
				continue;
			this.log("Debug: " + c.Name + " dies (succession test)");
			f.getRoster().remove(e);
			f.onUpdateRoster();
			return;
		}
		this.log("Debug: no council contact here to remove");
	}

	// MSU mod setting (robustness F8 / synthesis A9). Review fix: off by default, so Ctrl+Shift+0/2-5/7/8 can't
	// kill contacts, change Favor or end contracts by accident. Ctrl+Shift+1, 6 and 9 (log, dialog, self-check)
	// work either way.
	function debugKeysOn()
	{
		local setting = ::Contacts.Mod.ModSettings.getSetting("DebugKeys");
		return setting != null && setting.getValue();
	}

	function registerKeybinds()
	{
		local page = ::Contacts.Mod.ModSettings.addPage("General");
		page.addBooleanSetting("DebugKeys", false, "Debug keys", "Ctrl+Shift+2 to 5, 7, 8 and 0: Favor changes, finishing contracts and succession tests, for testing only. (Ctrl+Shift+1, 6 and 9 always work.)");
		local kb = ::Contacts.Mod.Keybinds;
		local world = ::MSU.Key.State.World;
		kb.addSQKeybind("DumpContacts", "ctrl+shift+1", world, function() {
			::Contacts.Debug.dumpAll("keybind");
			return true;
		}, "Debug: log all contacts", null, "Writes every contact's state to log.html");
		kb.addSQKeybind("OpenLedger", "b", world, function() {
			local box = { Shown = false };
			::Contacts.safeCall("open ledger", function() { box.Shown = ::World.State.Contacts_showLedger(); });
			return box.Shown;
		}, "Contacts: open the contacts ledger", null, "Lists every contact you know, with search and filters");
		kb.addSQKeybind("OpenContactsHere", "ctrl+shift+6", world, function() {
			local town = ::World.State.getCurrentTown();
			if (::MSU.isNull(town))
				::Contacts.Debug.log("Ctrl+Shift+6 opens the Contacts dialog inside a town");
			else
				::Contacts.UI.openTownMeeting(town);
			return true;
		}, "Contacts: open the dialog in this town", null, "Same as the Contacts button on the town screen");
		kb.addSQKeybind("SelfCheck", "ctrl+shift+9", world, function() {
			::Contacts.safeCall("selfcheck", @() ::Contacts.Debug.selfCheck());
			return true;
		}, "Debug: contacts self-check", null, "Logs SELFCHECK OK or the failed invariants to log.html");
		kb.addSQKeybind("KillContactHere", "ctrl+shift+0", world, function() {
			if (!::Contacts.Debug.debugKeysOn())
				return false;
			::Contacts.safeCall("kill contact", @() ::Contacts.Debug.killContactHere());
			return true;
		}, "Debug: a council contact here dies", null, "Tests succession: the roster refills and the heir inherits");
		kb.addSQKeybind("FinishContractSuccess", "ctrl+shift+7", world, function() {
			if (!::Contacts.Debug.debugKeysOn())
				return false;
			::Contacts.Debug.finishActiveContract(true);
			return true;
		}, "Debug: finish active contract (success)", null, "Applies the success relation and ends the contract, without pay");
		kb.addSQKeybind("FinishContractFail", "ctrl+shift+8", world, function() {
			if (!::Contacts.Debug.debugKeysOn())
				return false;
			::Contacts.Debug.finishActiveContract(false);
			return true;
		}, "Debug: finish active contract (failure)", null, "Applies the failure relation and ends the contract");
		kb.addSQKeybind("FavorUpHere", "ctrl+shift+2", world, function() {
			if (!::Contacts.Debug.debugKeysOn())
				return false;
			::Contacts.Debug.adjustFavorHere(10);
			return true;
		}, "Debug: +10 Favor here", null, "+10 Favor with every contact living in the current (or nearest) settlement");
		kb.addSQKeybind("FavorDownHere", "ctrl+shift+3", world, function() {
			if (!::Contacts.Debug.debugKeysOn())
				return false;
			::Contacts.Debug.adjustFavorHere(-10);
			return true;
		}, "Debug: -10 Favor here", null, "-10 Favor with every contact living in the current (or nearest) settlement");
		kb.addSQKeybind("RevealAll", "ctrl+shift+4", world, function() {
			if (!::Contacts.Debug.debugKeysOn())
				return false;
			if (::Contacts.Manager.State == null)
				return true;
			foreach (c in ::Contacts.Manager.State.Contacts)
				c.Known = true;
			::Contacts.Debug.log("Debug: revealed all contacts");
			return true;
		}, "Debug: reveal all contacts", null, "Marks every contact as known");
		kb.addSQKeybind("LinksHere", "ctrl+shift+5", world, function() {
			if (!::Contacts.Debug.debugKeysOn())
				return false;
			::Contacts.Debug.dumpLinksHere();
			return true;
		}, "Debug: log connections here", null, "Logs the links of every contact living in the current (or nearest) settlement");
	}
};
