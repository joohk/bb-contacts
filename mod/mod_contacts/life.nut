// M4 pass 1: a living cast. Wants , deaths that happen in play (R1.5 succession), grudges that
// send hunters (F8, R8.1) and town situations that move Influence (F7). Runs from the daily tick; anything that
// would change rosters is queued and resolved at the next new day, never inside a contract's own code.

::Contacts.Life <- {
	// ---------------------------------------------------------------- helpers
	function cfg()
	{
		return ::Contacts.Config.Life;
	}

	function today()
	{
		return ::World.getTime().Days;
	}

	function pct( _chance )
	{
		return ::Math.rand(1, 10000) <= (_chance * 100.0).tointeger();
	}

	function getHome( _c )
	{
		local s = _c.HomeID == -1 ? null : ::World.getEntityByID(_c.HomeID);
		return ::Contacts.Manager.isAlive(s) ? s : null;
	}

	function hasWant( _c )
	{
		return ("Want" in _c) && _c.Want != null;
	}

	function hasBounty( _c )
	{
		return ("Bounty" in _c) && _c.Bounty != null;
	}

	// ---------------------------------------------------------------- wants
	HostileFactionTypes = ["Bandits", "Orcs", "Goblins", "Undead", "Zombies", "RF_Draugr", "Beasts", "Barbarians", "OrientalBandits"],

	function findCampNear( _s, _radius, _typeNames = null )
	{
		local types = (_typeNames == null ? this.HostileFactionTypes : _typeNames).filter(@(_, _n) _n in ::Const.FactionType).map(@(_n) ::Const.FactionType[_n]);
		local best = null;
		local bestDist = 0;
		foreach (loc in ::World.EntityManager.getLocations())
		{
			if (::MSU.isNull(loc) || !loc.isAlive() || loc.isLocationType(::Const.World.LocationType.Settlement)
				|| loc.isLocationType(::Const.World.LocationType.AttachedLocation) || loc.isLocationType(::Const.World.LocationType.Unique))
				continue;
			local f = ::World.FactionManager.getFaction(loc.getFaction());
			if (f == null || types.find(f.getType()) == null)
				continue;
			local d = loc.getTile().getDistanceTo(_s.getTile());
			if (d > _radius || (best != null && d >= bestDist))
				continue;
			best = loc;
			bestDist = d;
		}
		return best;
	}

	function countActiveWants()
	{
		// Only people the company knows: town hardship and reprisal wants of contacts never met don't take a slot
		// (decided after sweep 3: they starved the roll for people you know).
		local n = 0;
		foreach (c in ::Contacts.Manager.State.Contacts)
			n += c.Known && this.hasWant(c) ? 1 : 0;
		return n;
	}

	function rollWant( _c, _day )
	{
		local m = ::Contacts.Manager;
		local options = [];
		local total = 0;
		// 1. A job for one of their friends or allies (any contract with that person as employer, e.g. "Ask for work").
		foreach (l in m.getLinksOf(_c.UID))
		{
			if (l.Score < ::Contacts.Config.RippleMinLinkScore)
				continue;
			local other = m.getContact(m.otherEnd(l, _c.UID));
			if (other != null && m.getEntity(other) != null)
			{
				if (!m.nameable(other))
					continue;   // bug sweep 2: the want named a friend the company had never met
				options.push({ Type = "work", Target = other.UID, W = other.Known ? 2 : 1 });
				total += other.Known ? 2 : 1;
			}
		}
		// 2. A camp near their home cleared out.
		local home = this.getHome(_c);
		local camp = home == null ? null : this.findCampNear(home, this.cfg().ClearRadius);
		if (camp != null)
		{
			options.push({ Type = "clear", Target = camp.getID(), W = 3 });
			total += 3;
		}
		// 3. A gift of crowns (greedy, dishonest and fences like it best).
		local giftW = 1;
		foreach (t in _c.Traits)
			if (t.ID == "greedy" || t.ID == "dishonest") giftW += 2;
		if (_c.Archetype == "fence")
			giftW += 2;
		options.push({ Type = "gift", Target = -1, W = giftW });
		total += giftW;
		// 6. M5 (#17): coin on a named champion whose band roams near their home.
		if (::Contacts.Champions.findParty(_c) != null)
		{
			options.push({ Type = "champion", Target = -1, W = ::Contacts.Champions.Cfg.ChanceWeight });
			total += ::Contacts.Champions.Cfg.ChanceWeight;
		}
		// 5. Stretch #8: a family heirloom taken in a raid, held in a camp near their home.
		local hcamp = ::Contacts.Heirlooms.campFor(_c);
		if (hcamp != null && ::Contacts.Heirlooms.held(_c.UID) == null)
		{
			options.push({ Type = "heirloom", Target = hcamp.getID(), W = 1 });
			total += 1;
		}
		// 4. "Bring me...": something from the road (council #6; huntmasters and herbalists have no camps, so they ask most).
		if (_c.Archetype in ::Contacts.ItemWants)
		{
			local w = (_c.Archetype == "huntmaster" || _c.Archetype == "herbalist") ? 4 : 2;
			options.push({ Type = "items", Target = -1, W = w });
			total += w;
		}

		local roll = ::Math.rand(1, total);
		local pick = null;
		foreach (o in options)
		{
			pick = o;
			if (roll <= o.W)
				break;
			roll -= o.W;
		}
		local cfg = this.cfg();
		local want = { Type = pick.Type, Target = pick.Target, Crowns = 0, ExpiresDay = _day + ::Math.rand(cfg.WantDays[0], cfg.WantDays[1]) };
		if (pick.Type == "gift")
		{
			local share = ::Math.minf(1.0, _c.Influence / 100.0);
			want.Crowns = ((cfg.GiftCrowns[0] + share * (cfg.GiftCrowns[1] - cfg.GiftCrowns[0])) / 50.0).tointeger() * 50;
		}
		if (pick.Type == "champion")
		{
			local cw = ::Contacts.Champions.makeWant(_c, _day);
			if (cw == null)
				return;
			want = cw;
		}
		if (pick.Type == "heirloom")
		{
			want.ExpiresDay = _day + ::Contacts.Heirlooms.Cfg.Days;
			::Contacts.Heirlooms.plant(_c, hcamp, want);
			hcamp.setDiscovered(true);
			::World.uncoverFogOfWar(hcamp.getTile().Pos, 400.0);
		}
		if (pick.Type == "items")
		{
			local choices = ::Contacts.ItemWants[_c.Archetype];
			local choice = choices[::Math.rand(0, choices.len() - 1)];
			local info = ::Contacts.Stash.itemInfo(choice[0]);
			want.Count <- choice[1];
			want.ItemID <- info.ID;
			want.ItemName <- info.Name;
			want.Icon <- info.Icon;
			want.Value <- info.Value;
		}
		if (pick.Type == "clear")
		{
			// They tell you where it is.
			camp.setDiscovered(true);
			::World.uncoverFogOfWar(camp.getTile().Pos, 400.0);
		}
		_c.Want <- want;
		::Contacts.Debug.log("Want: " + _c.Name + " " + this.wantText(_c));
		::Contacts.Letters.onWantRolled(_c);   // slice 2c: they send word
	}

	function wantText( _c )
	{
		if (!this.hasWant(_c))
			return "";
		local w = _c.Want;
		local m = ::Contacts.Manager;
		switch (w.Type)
		{
			case "work":
				local o = m.getContact(w.Target);
				local k = m.linkKey(_c.UID, w.Target);
				local kind = (k in m.State.Links) ? m.linkKind(m.State.Links[k].Score) : "friend";
				return "wants you to do a job for " + (o == null ? "a friend" : o.Name) + ", their " + kind;
			case "clear":
				local loc = ::World.getEntityByID(w.Target);
				return "wants " + (::MSU.isNull(loc) ? "a camp" : ::Contacts.UI.plainText(loc.getName())) + " near their home cleared out";
			case "gift":
				return "would welcome a gift of " + w.Crowns + " crowns" + (::World.Assets.getMoney() < w.Crowns ? " (you have " + ::World.Assets.getMoney() + ")" : "");
			case "items":
				return format("wants %s (you have %d)", ::Contacts.UI.counted(w.Count, w.ItemName), ::Contacts.Stash.countItems(w.ItemID));
			case "food":
				return format("needs %d sacks of provisions for the town (you have %d)", w.Count, ::Contacts.Stash.foodSacks());
			case "medicine":
				return format("needs %d medical supplies for the sick (you have %d)", w.Count, ::World.Assets.getMedicine());
			case "armor_parts":
				return format("needs %d tools and supplies to hold the walls (you have %d)", w.Count, ::World.Assets.getArmorParts());
			case "champion":
				return ::Contacts.Champions.wantText(w);
			case "avenge":
				return "wants you to make " + w.FactionName + " pay for raiding their home";
			case "heirloom":
				local loc = ::World.getEntityByID(w.Target);
				return "wants " + ::Contacts.Heirlooms.ref(w.ItemName) + " back, taken from their family by " + (::MSU.isNull(loc) ? "raiders" : "the raiders of " + ::Contacts.UI.plainText(loc.getName()))
					+ (::Contacts.Heirlooms.held(_c.UID, true) != null ? " (you have it)" : (::Contacts.Heirlooms.held(_c.UID) != null ? " (one of your men carries it: put it in your stores to hand it back)" : ""));
		}
		return "wants something";
	}

	function wantDaysLeft( _c )
	{
		return this.hasWant(_c) ? ::Math.max(0, _c.Want.ExpiresDay - this.today()) : 0;
	}

	// _inDialog: the player is standing in front of them (town dialog): return the lines for the dialog's result
	// screen instead of queueing a news pop-up.
	// A want that ends any other way than being met by the company: the summons it raised goes too (sweep 3: it
	// stayed, and lapsing cost Favor for a matter that no longer existed).
	function endWant( _c )
	{
		_c.Want = null;
		::Contacts.safeCall("summons", @() ::Contacts.Summons.clear(_c));
	}

	function fulfillWant( _c, _how, _extra = null, _inDialog = false, _pre = null )
	{
		local m = ::Contacts.Manager;
		local r = this.cfg().WantReward;
		local arcStep = (_c.Want != null && ("Arc" in _c.Want)) ? _c.Want.Arc : 0;   // M5 patron arcs
		_c.Want = null;
		::Contacts.safeCall("summons", @() ::Contacts.Summons.clear(_c));
		local outer = m.Report;   // review fix: a battle's resolve may be collecting its own report around this
		// The arc thresholds are read before this want's reward (sweep 4), including the extras a caller added first
		// (sweep 5: an heirloom's return and supplies' Influence).
		local pre = _pre != null ? _pre : { Favor = _c.Favor, Influence = _c.Influence };
		m.Report = [];
		m.addFavor(_c.UID, r.Favor, "want fulfilled", true);
		local report = m.Report;
		m.Report = outer;
		local before = _c.Influence;
		m.addInfluence(_c.UID, r.Influence, "want fulfilled");
		local gained = _c.Influence - before;   // gains shrink as Influence rises: show what really changed
		local t = m.revealTrait(_c);
		m.remember(_c, "You did what they asked: " + _how, r.Favor);
		::Contacts.Chronicle.add({ K = "want_met", A = _c.UID, T = _how });
		::Contacts.safeCall("arc", @() ::Contacts.Arcs.onWantFulfilled(_c, arcStep, pre));
		::Contacts.Debug.log("Want fulfilled: " + _c.Name + " (" + _how + ")");
		local list = [];
		if (gained >= 0.5)
			list.push({ id = 11, icon = ::Contacts.Icons.Influence, text = format("%s's Influence: [color=%s]+%d[/color]", _c.Name, ::Const.UI.Color.PositiveEventValue, (gained + 0.5).tointeger()) });
		if (t != null)
			list.push({ id = 12, icon = ::Contacts.UI.traitIcon(t.ID), text = "You learn something about them: " + ::Contacts.UI.traitText(t) });   // list items keep "%" (bug sweep 2)
		if (_extra != null)
			list.extend(_extra);
		if (_inDialog)
		{
			list.extend(::Contacts.UI.changeLines(report));
			return list;
		}
		::Contacts.UI.queueNews({
			Title = "A Favor Returned",
			Text = format("%s hears that %s, just as they had hoped. They won't forget it.", _c.Name, _how),
			Characters = [_c.UID],
			List = list,
			Changes = report
		}, false);
	}

	function expireWants( _day )
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (this.hasWant(c) && _day > c.Want.ExpiresDay)
			{
				::Contacts.Debug.log("Want expired: " + c.Name + " " + this.wantText(c));
				local arcStep = ("Arc" in c.Want) ? c.Want.Arc : 0;
				// The rival company can't have done it if the heirloom is still to be found, or the camp or band
				// still stands (bug sweep 2).
				local type = c.Want.Type;
				local target = ("Target" in c.Want) ? ::World.getEntityByID(c.Want.Target) : null;
				local undone = type == "heirloom" || ((type == "clear" || type == "champion") && !::MSU.isNull(target) && target.isAlive());
				local seen = type == "heirloom" && ("Seen" in c.Want);
				c.Want = null;
				::Contacts.Arcs.onWantExpired(c, arcStep);
				if (!c.Known)
					continue;   // they never asked the company: nothing to hold against it (decided after sweep 3)
				// Nobody else did it when it's still undone, so the memory says what's true (sweep 5).
				if (undone)
					::Contacts.Manager.remember(c, seen ? "Heard you had their family's heirloom, and it never came home" : "Gave up waiting on you", 0.0);
				else if (!::Contacts.Intrigue.onWantExpired(c))   // pass 3c: or the rival company did it
					::Contacts.Manager.remember(c, "Found someone else for what they needed", 0.0);
			}
		}
	}

	// A contract finished well: did someone want a job done for that patron?
	function onContractSuccess( _patronUID )
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (this.hasWant(c) && c.Want.Type == "work" && c.Want.Target == _patronUID)
			{
				local p = ::Contacts.Manager.getContact(_patronUID);
				this.fulfillWant(c, "you did good work for " + (p == null ? "their friend" : p.Name));
			}
		}
	}

	// A camp gone for another reason (AI battles, despawns) means someone else dealt with it (council bug B4).
	function checkCampWants()
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (!this.hasWant(c) || c.Want.Type != "clear")
				continue;
			local loc = ::World.getEntityByID(c.Want.Target);
			if (::MSU.isNull(loc) || !loc.isAlive())
			{
				::Contacts.Debug.log("Want ended: " + c.Name + "'s camp was destroyed by someone else");
				::Contacts.Life.endWant(c);
				::Contacts.Manager.remember(c, "Someone else dealt with the camp they had asked about", 0.0);
			}
		}
	}

	// Vanilla's entity_manager.onWorldEntityDestroyed: the same checks it uses for "destroyed by the player"
	// (after a battle, the company within 2 tiles, not allied).
	function onWorldEntityDestroyed( _entity, _isLocation )
	{
		if (!_isLocation || ::Contacts.Manager.State == null || !::Tactical.isVisible())
			return;
		local player = ::World.State.getPlayer();
		if (player == null || player.isAlliedWith(_entity) || player.getTile().getDistanceTo(_entity.getTile()) > 2)
			return;
		local id = _entity.getID();
		::Contacts.Debug.log("The company destroyed " + _entity.getName());
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (this.hasWant(c) && c.Want.Type == "clear" && c.Want.Target == id)
				this.fulfillWant(c, "you destroyed " + ::Contacts.UI.plainText(_entity.getName()));
			// The heirloom's camp burned by the company: whatever becomes of the piece now is the company's doing
			// (sweep 4: left in the loot, it was chronicled as "someone else burned the camp").
			else if (this.hasWant(c) && c.Want.Type == "heirloom" && c.Want.Target == id && !("Seen" in c.Want))
				c.Want.Seen <- true;
		}
	}

	// Town dialog: hand over the gift.
	function giveGift( _c )
	{
		if (!this.hasWant(_c) || _c.Want.Type != "gift" || ::World.Assets.getMoney() < _c.Want.Crowns)
			return null;
		local crowns = _c.Want.Crowns;
		::World.Assets.addMoney(-crowns);
		return this.fulfillWant(_c, "you gave them " + crowns + " crowns", null, true);
	}

	// ---------------------------------------------------------------- deaths (R1.5)
	function queueDeath( _uid, _cause )
	{
		local m = ::Contacts.Manager;
		if (!("PendingDeaths" in m.State))
			m.State.PendingDeaths <- [];
		foreach (d in m.State.PendingDeaths)
			if (d.UID == _uid) return;
		m.State.PendingDeaths.push({ UID = _uid, Cause = _cause });
		::Contacts.Debug.log("Death queued: " + _uid + " (" + _cause + ")");
	}

	function processDeaths()
	{
		local m = ::Contacts.Manager;
		if (!("PendingDeaths" in m.State) || m.State.PendingDeaths.len() == 0)
			return;
		local deaths = m.State.PendingDeaths;
		m.State.PendingDeaths = [];
		foreach (d in deaths)
		{
			local uid = d.UID;
			local cause = d.Cause;
			::Contacts.safeCall("death " + uid, @() ::Contacts.Life.killContact(uid, cause));
		}
	}

	// Removes a roster contact; vanilla refills the roster and syncFaction makes the newcomer the heir (D17).
	// Review fix: what pointed at a dead contact now points at their heir (or is let go): other contacts' "work"
	// wants, brothers' ties, the summons situation. Dead records are deleted, so the dead -> heir map is kept for
	// papers and heirlooms that name someone two successions back (Documents.resolveUID).
	function passOn( _dead, _heir )
	{
		// A seat contest that named the dead is over (sweep 3: backing the claimant wrote to a dead contest while the
		// live one went by Influence). A new contest for the heir is raised by onLordDied.
		local deadUID = _dead.UID;   // sweep 4: this read an undefined _c, threw and dropped nothing
		::Contacts.safeCall("contests", function() {
			local st = ::Contacts.Intrigue.st();
			st.Contests = st.Contests.filter(@(_i, _k) _k.Heir != deadUID && _k.Claimant != deadUID);
		});
		local m = ::Contacts.Manager;
		local uid = _dead.UID;
		if (_heir != null)
		{
			if (!("Heirs" in m.State) || m.State.Heirs == null)
				m.State.Heirs <- {};
			m.State.Heirs["u" + uid] <- _heir.UID;
		}
		foreach (o in m.State.Contacts)
		{
			if (this.hasWant(o) && o.Want.Type == "work" && o.Want.Target == uid)
			{
				if (_heir != null)
					o.Want.Target = _heir.UID;   // the heir has the contracts now (reassignContracts)
				else
					::Contacts.Life.endWant(o);               // nobody left to work for: no blame, no rival
			}
		}
		::Contacts.People.passTies(uid, _heir);
		if (("Summons" in _dead) && _dead.Summons != null)
		{
			local town = ::World.getEntityByID(_dead.Summons.Town);
			if (m.isAlive(town))
				foreach (sit in clone town.getSituations())
					if (sit.getID() == "situation.contacts_summons" && sit.m.ContactName == _dead.Name)
						town.removeSituationByInstance(sit.getInstanceID());
		}
	}

	function killContact( _uid, _cause )
	{
		local m = ::Contacts.Manager;
		local c = m.getContact(_uid);
		if (c == null || c.IsExtra)
			return null;
		local e = m.getEntity(c);
		local f = ::World.FactionManager.getFaction(c.FactionID);
		if (e == null || f == null)
			return null;
		::Contacts.Debug.log("Death: " + c.Name + " " + _cause);
		f.getRoster().remove(e);
		return this.afterDeath(c, f, _cause);
	}

	// Vanilla's own script removed a contact's character: "All is lost" in Drive Away Barbarians' revenge has the
	// barbarians kill the employer with a bare roster removal. Run the death's bookkeeping after the fact (heir,
	// letter, mourning, open offers), and replace a town extra, since extras are only made at world generation and the
	// town would lose its drillmaster for good (sweep 5).
	function onKilledByScript( _uid, _cause )
	{
		local m = ::Contacts.Manager;
		local c = m.getContact(_uid);
		local f = c == null ? null : ::World.FactionManager.getFaction(c.FactionID);
		if (f == null)
			return;
		foreach (e in f.getRoster().getAll())
			if (e.getFlags().get("Contacts.UID") == _uid)
				return;   // still in the roster: nothing happened to them
		::Contacts.Debug.log("Death (by script): " + c.Name + " " + _cause);
		if (!c.IsExtra)
		{
			this.afterDeath(c, f, _cause);
			return;
		}
		local town = this.getHome(c);
		local archetype = c.Archetype;
		f.onUpdateRoster();   // the record goes (syncFaction)
		local host = town == null ? null : m.getExtraHost(town);
		local next = host == null ? null : m.spawnExtra(town, host, archetype);
		this.reassignContracts(_uid, next);   // their other open offers go to whoever takes the post (seen in game)
	}

	// Everything a death sets off once the character has left the roster (split out of killContact in sweep 5).
	function afterDeath( _c, _f, _cause )
	{
		local m = ::Contacts.Manager;
		local c = _c;
		local uid = c.UID;
		local name = c.Name;
		local known = c.Known;
		local where = ::Contacts.Debug.homeName(c);
		local favor = c.Favor;
		_f.onUpdateRoster();
		local heir = null;
		foreach (o in m.State.Contacts)
		{
			if (("PredecessorUID" in o) && o.PredecessorUID == uid)
				heir = o;
		}
		if (heir != null)
		{
			m.remember(heir, "Took " + name + "'s place", 0.0);
			if (this.hasWant(c) && c.Want.Type == "heirloom" && !this.hasWant(heir))
			{
				heir.Want <- clone c.Want;   // the family still wants it back
				if ("Arc" in heir.Want)
					delete heir.Want.Arc;    // the arc was the dead contact's own (Arcs.dropIfStale clears it)
			}
		}
		this.reassignContracts(uid, heir);
		// Tied brothers mourn first, then their ties pass to the heir (bug sweep 2: the ties had already moved, so
		// nobody mourned whenever there was an heir).
		::Contacts.safeCall("tied brothers mourn", @() ::Contacts.People.onContactDied(uid, name));
		::Contacts.safeCall("succession links", @() ::Contacts.Life.passOn(c, heir));
		::Contacts.Chronicle.add({ K = "death", AN = name, AK = known, AP = ::Contacts.Manager.isPublic(c), B = heir == null ? -1 : heir.UID, S = c.HomeID, T = _cause });
		// Slice 2c: the news comes as a letter (saved with the game), written by the heir when you know them. Before
		// any claim on a lord's seat, and urgent then, so it isn't read after the claims (sweep 3).
		if (known)
			::Contacts.Letters.post("death", heir != null && heir.Known ? heir.UID : -1, { DeadName = name, Cause = _cause, Where = where,
				Heir = heir == null ? "" : heir.Name, Mood = favor > 0 ? 1 : favor < 0 ? -1 : 0 }, favor >= 20.0 || favor <= -20.0 || c.Archetype == "lord");   // urgent only if they mattered (soak test: 17 death letters in 310 days)
		if (c.Archetype == "lord")
		{
			local infl = c.Influence;
			::Contacts.safeCall("succession", @() ::Contacts.Intrigue.onLordDied(name, infl, heir, uid));   // pass 3c
		}
		return heir;
	}

	// C1: every contract's employer must be a live character. The dead contact's contracts go to the heir, or are
	// re-assigned among the faction's contacts like a new contract.
	function reassignContracts( _deadUID, _heir )
	{
		local m = ::Contacts.Manager;
		local k = ::Contacts.Contracts;
		local contracts = clone ::World.Contracts.getOpenContracts();
		local active = ::World.Contracts.getActiveContract();
		if (active != null)
			contracts.push(active);
		foreach (contract in contracts)
		{
			if (k.getPatronUID(contract) != _deadUID)
				continue;
			if (contract.m.Flags.has("Contacts.Asked"))
				contract.m.Flags.set("Contacts.AskedOnce", true);   // still listed in town (addAskedOffers)
			contract.m.Flags.remove("Contacts.Asked");   // the "asked for work" slight dies with the one who asked (decided after sweep 4)
			local e = _heir == null ? null : m.getEntity(_heir);
			if (e != null)
			{
				contract.setEmployerID(e.getID());
				contract.m.Flags.set("Contacts.Patron", _heir.UID);
				::Contacts.Debug.log("Contract " + contract.getName() + " passes to " + _heir.Name);
			}
			else
			{
				contract.m.Flags.remove("Contacts.Patron");
				k.assignPatron(contract);
				if (k.getPatronUID(contract) == -1)
				{
					// No contact left to take it: fall back to any living roster character of the faction.
					local f = ::World.FactionManager.getFaction(contract.getFaction());
					local any = f == null ? null : f.getRandomCharacter();
					if (any != null)
						contract.setEmployerID(any.getID());
				}
			}
		}
	}

	function rollOldAge( _day )
	{
		local cfg = this.cfg();
		if (_day < cfg.OldAgeFromDay)
			return;
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (!c.IsExtra && this.pct(cfg.OldAgeChancePerDay))
				this.queueDeath(c.UID, "has died of old age");
		}
	}

	// ---------------------------------------------------------------- town situations (F7) and raids
	function onSituationAdded( _s, _sit, _repeat = false )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || ::MSU.isNull(_s))
			return;
		local id = _sit.getID();
		local sid = _s.getID();
		local residents = m.contactsWhere(@(_c) _c.HomeID == sid);
		if (id in ::Contacts.SituationInfluence)
		{
			local deltas = ::Contacts.SituationInfluence[id];
			local label = ::Contacts.Contracts.getM(_sit, "Name", id);   // getName() carries Reforged's "(x2)" stack suffix
			// A situation the town already has (renewed, or another stack) is old news: a quarter of the change.
			// Raids are each a new attack and count in full.
			local mult = (_repeat && id != "situation.raided") ? this.cfg().RepeatSituationMult : 1.0;
			foreach (c in residents)
			{
				if ((c.Archetype in deltas) && c.UID != ::Contacts.Feuds.Sponsoring)   // a sponsor's own situation isn't news to them
					m.addInfluence(c.UID, deltas[c.Archetype] * mult, label + (mult < 1.0 ? ", again" : ""), false);
			}
		}
		::Contacts.Stash.onSituationAdded(_s, _sit);
		// Pass 3a: raids have a culprit; an ambushed trade road can start a trade dispute.
		if (id == "situation.raided" && ::Contacts.Feuds.CurrentRaider != null)
			::Contacts.Feuds.onRaid(_s, ::Contacts.Feuds.CurrentRaider);
		// With Hardened the company can raid the farms and workshops around a town: its people know who did it.
		if (id == "situation.raided" && ::Contacts.Battle.raidedByUs(_s))
		{
			foreach (c in residents)
			{
				m.addFavor(c.UID, this.cfg().RaidedByUsFavor, "your company raided " + _s.getName(), false);
				m.remember(c, "Saw your company raid " + _s.getName(), this.cfg().RaidedByUsFavor);
			}
			::Contacts.Chronicle.add({ K = "custom", S = _s.getID(), T = "Your company raided " + _s.getName() + "." });
		}
		if (id == "situation.ambushed_trade_routes")
			::Contacts.Feuds.onTradeAmbush(_s, residents, _repeat);
		if (id == "situation.raided" && this.pct(this.cfg().RaidDeathChance))
		{
			local council = residents.filter(@(_i, _c) !_c.IsExtra);
			if (council.len() != 0)
				this.queueDeath(council[::Math.rand(0, council.len() - 1)].UID, "was killed when " + _s.getName() + " was raided");
		}
	}

	function onDefenseFailed( _patronUID )
	{
		if (this.pct(this.cfg().DefenseFailDeathChance))
			this.queueDeath(_patronUID, "fell when the town's defense failed");
	}

	// ---------------------------------------------------------------- grudges and hunters (F8)
	// Council #15 power gate (amends D38): only contacts with real power hire hunters.
	function isHostile( _c )
	{
		local cfg = this.cfg();
		if (_c.Favor > cfg.HunterFavor || _c.Influence < cfg.HunterMinInfluence)
			return false;
		return cfg.HunterArchetypes.find(_c.Archetype) != null || _c.Influence >= cfg.HunterAnyoneInfluence;
	}

	// Holds a grudge (Favor at or below the hunter line), whether or not they can act on it.
	function holdsGrudge( _c )
	{
		return _c.Favor <= this.cfg().HunterFavor;
	}

	function checkGrudges( _day )
	{
		local cfg = this.cfg();
		local state = ::Contacts.Manager.State;
		local active = 0;
		foreach (c in state.Contacts)
			active += this.hasBounty(c) ? 1 : 0;
		local lastHunters = ("LastHuntersDay" in state) ? state.LastHuntersDay : -9999;
		foreach (c in state.Contacts)
		{
			if (this.hasBounty(c))
			{
				if (!this.isHostile(c))
				{
					c.Bounty = null;   // the grudge cooled: hunters called off
					continue;
				}
				// The bounty stays saved until its dialog has actually shown (council bug B2): a save or quit before
				// the ambush, or before the warning, re-queues it after loading.
				if (!("Warned" in c.Bounty) || !c.Bounty.Warned)
					this.queueBountyWarning(c);
				else if (_day >= c.Bounty.AttackDay)
					::Contacts.UI.queueHunters(c.UID);
				continue;
			}
			// World-wide throttle (found by a 200-day simulation): one bounty at a time, and a gap between attacks.
			if (active >= cfg.HunterMaxActive || _day - lastHunters < cfg.HunterGapDays)
				continue;
			if (!this.isHostile(c) || (("HunterCooldownUntil" in c) && _day < c.HunterCooldownUntil))
				continue;
			local chance = cfg.HunterChancePerDay;
			foreach (t in c.Traits)
				if (t.ID == "vindictive") chance *= 2.0;
			if (this.pct(chance))
			{
				this.placeBounty(c, _day);
				active++;
			}
		}
	}

	function placeBounty( _c, _day )
	{
		local cfg = this.cfg();
		_c.Bounty <- { AttackDay = _day + ::Math.rand(cfg.HunterWarningDays[0], cfg.HunterWarningDays[1]), PlacedDay = _day, Warned = false };
		_c.Known = true;   // you learn who wants you dead
		::Contacts.Manager.remember(_c, "Put a price on your company's head", 0.0);
		::Contacts.Chronicle.add({ K = "bounty", A = _c.UID });
		::Contacts.safeCall("warrant", @() ::Contacts.Intrigue.makeWarrant(_c));   // pass 3c
		::Contacts.Debug.log("Bounty: " + _c.Name + " sends hunters around day " + _c.Bounty.AttackDay);
		this.queueBountyWarning(_c);
	}

	// After a load (the dialog queue is not saved): re-queue warnings and ambushes still owed.
	function requeuePending()
	{
		local day = this.today();
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (!this.hasBounty(c))
				continue;
			if (!("Warned" in c.Bounty) || !c.Bounty.Warned)
				this.queueBountyWarning(c);
			else if (day >= c.Bounty.AttackDay)
				::Contacts.UI.queueHunters(c.UID);
		}
	}

	// Called by the hunters' dialog when it shows: now the bounty is spent.
	function onHuntersShown( _uid )
	{
		local c = ::Contacts.Manager.getContact(_uid);
		if (c == null)
			return;
		local day = this.today();
		c.Bounty = null;
		c.HunterCooldownUntil <- day + this.cfg().HunterCooldownDays;
		::Contacts.Manager.State.LastHuntersDay <- day;
	}

	function onBountyWarningShown( _uid )
	{
		local c = ::Contacts.Manager.getContact(_uid);
		if (c != null && this.hasBounty(c))
			c.Bounty.Warned <- true;   // "<-": bounties from 0.7.0 saves have no Warned slot
	}

	function queueBountyWarning( _c )
	{
		local key = "warn" + _c.UID;
		if (key in ::Contacts.UI.QueuedHunters)
			return;
		::Contacts.UI.QueuedHunters[key] <- true;
		local day = this.today();
		::Contacts.UI.queueNews({
			WarnUID = _c.UID,
			Title = "A Price on Your Head",
			Text = format("A rider catches up with the company on the road. %s, %s, has put a price on the heads of the %s. Hunters will come within days, unless someone with enough sway talks them down first.",
				_c.Name, ::Contacts.UI.lowerFirst(::Contacts.UI.describe(_c)), "%companyname%"),
			Characters = [_c.UID],
			List = [{ id = 10, icon = ::Contacts.Icons.Bounty, text = "Hunters expected within " + ::Contacts.UI.days(::Math.max(1, _c.Bounty.AttackDay - day)) }],
			Changes = null
		}, true);
	}

	// Pardon: a hostile contact this one can talk down (linked to them, or in their faction).
	function pardonTarget( _c )
	{
		local m = ::Contacts.Manager;
		local best = null;
		foreach (o in m.State.Contacts)
		{
			// Never someone the company hasn't met (sweep 3: the service named them).
			if (o.UID == _c.UID || !(this.holdsGrudge(o) || this.hasBounty(o)) || !m.nameable(o))
				continue;
			local k = m.linkKey(_c.UID, o.UID);
			local linked = (k in m.State.Links) && m.State.Links[k].Score >= ::Contacts.Config.RippleMinLinkScore;
			// A lord or vizier also speaks for people in towns their house holds (the liege a writ was shown to).
			local liege = ["lord", "vizier"].find(_c.Archetype) != null && ::Contacts.Documents.isLiegeOf(_c, o);
			if (!linked && o.FactionID != _c.FactionID && !liege)
				continue;
			// Review fix: whoever put a price on your head comes first, then a grudge a writ made cheaper, then the
			// deepest grudge (it used to be the lowest Favor only, which could leave the hunters coming).
			if (best == null || this.pardonRank(o) > this.pardonRank(best) || (this.pardonRank(o) == this.pardonRank(best) && o.Favor < best.Favor))
				best = o;
		}
		return best;
	}

	function pardonRank( _o )
	{
		return this.hasBounty(_o) ? 2 : ((("PardonHalf" in _o) && _o.PardonHalf) ? 1 : 0);
	}

	// ---------------------------------------------------------------- daily
	function onNewDay( _day )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return;
		this.processDeaths();
		::Contacts.Writs.expire(_day);
		::Contacts.Stash.onNewDay(_day);
		::Contacts.safeCall("ranks", @() ::Contacts.Ranks.onNewDay(_day));
		::Contacts.safeCall("world", @() ::Contacts.World.onNewDay(_day));
		::Contacts.safeCall("feuds", @() ::Contacts.Feuds.onNewDay(_day));
		::Contacts.safeCall("intrigue", @() ::Contacts.Intrigue.onNewDay(_day));
		::Contacts.safeCall("summons", @() ::Contacts.Summons.onNewDay(_day));
		::Contacts.safeCall("letters", @() ::Contacts.Letters.onNewDay(_day));
		this.expireWants(_day);
		this.checkCampWants();
		::Contacts.safeCall("heirlooms", @() ::Contacts.Heirlooms.checkWants());
		::Contacts.safeCall("champions", @() ::Contacts.Champions.checkWants());
		::Contacts.safeCall("arc step", @() ::Contacts.Arcs.rollPending());
		::Contacts.safeCall("arcs", @() ::Contacts.Arcs.dropIfStale());
		local cfg = this.cfg();
		if (this.countActiveWants() < cfg.WantMaxActive)
		{
			foreach (c in m.State.Contacts)
			{
				if (c.Known && !this.hasWant(c) && this.pct(cfg.WantChancePerDay))
				{
					::Contacts.safeCall("want " + c.Name, @() ::Contacts.Life.rollWant(c, _day));
					if (this.countActiveWants() >= cfg.WantMaxActive)
						break;
				}
			}
		}
		this.rollOldAge(_day);
		this.checkGrudges(_day);
	}
};
