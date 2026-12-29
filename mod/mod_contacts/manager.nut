// Contact state (F1-F3), network (F6) and persistence (F12).
// Contacts are keyed by a UID stamped on the character's flags ("Contacts.UID"), so the link
// survives save/load even if the engine renumbers entities.

::Contacts.Manager <- {
	State = null,          // saved packed into a few World.Flags (pack.nut); older saves via MSU flagSerialize
	EntityToUID = {},      // runtime only: entity ID -> contact UID
	NeedsSync = false,     // runtime only: set on load, cleared on the first world tick
	NeedsGeneration = false, // runtime only: save without contacts state; generate at the first safe moment
	Report = null,         // runtime only: collects Favor changes for the "Word travels" report while non-null

	// ---------------------------------------------------------------- basics
	// Runtime state belongs to one campaign: clear it before every load and new campaign (robustness review F1).
	function reset()
	{
		this.State = null;
		this.NeedsSync = false;
		this.NeedsGeneration = false;
		this.EntityToUID = {};
		::Contacts.Contracts.Pending = null;
		::Contacts.Contracts.InRelationHook = false;
		::Contacts.Contracts.CallStack = [];
		// Queued dialogs belong to the campaign they came from (council bug B2).
		::Contacts.UI.Queue = [];
		::Contacts.UI.CheckPending = false;
		::Contacts.UI.QueuedHunters = {};
		::Contacts.Battle.CurrentAction = null;
		::Contacts.Ranks.Clicked = -1;
		::Contacts.Ranks.Fought = [];
		::Contacts.Battle.Record = {};
		::Contacts.Battle.KilledFactions = {};
		::Contacts.Feuds.Watch = [];   // references from the old campaign
		::Contacts.Battle.InPlayerBattle = false;
		::Contacts.Battle.PendingSnap = null;
		::Contacts.Ranks.InDecayHook = false;
		::Contacts.Writs.Refunds = {};
		::Contacts.Stash.LastSwap = null;
		::Contacts.World.LastCheck = 0.0;
		::Contacts.Documents.PendingWrit = -1;
		// Bug sweep 2: runtime leftovers that must not cross into another campaign or a reload.
		this.Report = null;
		::Contacts.Champions.KilledThisBattle = [];
		::Contacts.Champions.ProofItems = [];
		::Contacts.Feuds.CurrentRaider = null;
		::Contacts.Feuds.Sponsoring = -1;
		::Contacts.Arcs.Rolling = false;
		::Contacts.Contracts.LastRequested = null;
	}

	function newState()
	{
		return {
			Version = 6,
			NextUID = 1,
			LastDailyUpdate = ::World.getTime().Days,
			Contacts = {},
			Links = {},      // "a:b" (a < b) -> { A, B, Score, Known }
			PendingDeaths = [],  // M4: deaths resolved at the next new day
			OriginApplied = false   // pass 3b: the origin's network is applied once, on the first tick
		};
	}

	// ---------------------------------------------------------------- network (F6)
	function linkKey( _a, _b )
	{
		return _a < _b ? _a + ":" + _b : _b + ":" + _a;
	}

	function addLink( _a, _b, _score )
	{
		if (_a == _b || this.getContact(_a) == null || this.getContact(_b) == null)
			return false;
		local k = this.linkKey(_a, _b);
		if (k in this.State.Links)
			return false;
		this.State.Links[k] <- { A = ::Math.min(_a, _b), B = ::Math.max(_a, _b), Score = _score, Known = false };
		return true;
	}

	function getLinksOf( _uid )
	{
		local ret = [];
		foreach (l in this.State.Links)
		{
			if (l.A == _uid || l.B == _uid)
				ret.push(l);
		}
		return ret;
	}

	function otherEnd( _link, _uid )
	{
		return _link.A == _uid ? _link.B : _link.A;
	}

	function linkKind( _score )
	{
		if (_score >= 60) return "ally";
		if (_score >= 20) return "friend";
		if (_score <= -60) return "enemy";
		if (_score <= -20) return "rival";
		return "neutral";
	}

	function removeContactLinks( _uid )
	{
		local dead = [];
		foreach (k, l in this.State.Links)
		{
			if (l.A == _uid || l.B == _uid)
				dead.push(k);
		}
		foreach (k in dead)
			delete this.State.Links[k];
	}

	// R1.5: the heir takes over the predecessor's links.
	function transferLinks( _from, _to )
	{
		foreach (l in this.getLinksOf(_from))
		{
			local other = this.otherEnd(l, _from);
			delete this.State.Links[this.linkKey(l.A, l.B)];
			if (other != _to && this.addLink(_to, other, l.Score))
				this.State.Links[this.linkKey(_to, other)].Known = l.Known;
		}
	}

	function revealLinks( _uid )
	{
		local n = 0;
		foreach (l in this.getLinksOf(_uid))
		{
			if (!l.Known)
			{
				l.Known = true;
				n++;
			}
		}
		return n;
	}

	function contactsWhere( _predicate )
	{
		local ret = [];
		foreach (c in this.State.Contacts)
		{
			if (_predicate(c))
				ret.push(c);
		}
		return ret;
	}

	function linkAllPairs( _list, _score )
	{
		local n = 0;
		for (local i = 0; i < _list.len(); i++)
			for (local j = i + 1; j < _list.len(); j++)
				n += this.addLink(_list[i].UID, _list[j].UID, _score) ? 1 : 0;
		return n;
	}

	function pickRandom( _list )
	{
		return _list.len() == 0 ? null : _list[::Math.rand(0, _list.len() - 1)];
	}

	// D14: house kin, liege ties, trade partners, rivalries (plus council colleagues and fort staff).
	function generateLinks()
	{
		local s = ::Contacts.Config.LinkScores;
		local counts = { kin = 0, council = 0, fort = 0, liege = 0, trade = 0, rival = 0 };

		foreach (f in ::World.FactionManager.getFactions())
		{
			if (!this.isContactFaction(f))
				continue;
			local fid = f.getID();
			local members = this.contactsWhere(@(_c) _c.FactionID == fid && !_c.IsExtra);
			local kind = this.kindOf(f);
			if (kind == ::Const.FactionType.NobleHouse)
			{
				counts.kin += this.linkAllPairs(members, s.HouseKin);
				// Fort staff (extras in the house roster) serve all the house's lords.
				foreach (x in this.contactsWhere(@(_c) _c.FactionID == fid && _c.IsExtra))
					foreach (lord in members)
						counts.fort += this.addLink(x.UID, lord.UID, s.FortStaff) ? 1 : 0;
			}
			else if (kind == ::Const.FactionType.OrientalCityState)
				counts.kin += this.linkAllPairs(members, s.CityStateKin);
			else
				counts.council += this.linkAllPairs(members, s.Council);
		}

		foreach (st in ::World.EntityManager.getSettlements())
		{
			if (!this.isAlive(st) || st.isMilitary() || ::isKindOf(st, "city_state"))
				continue;
			local sid = st.getID();
			local council = this.contactsWhere(@(_c) _c.HomeID == sid && _c.Archetype == "elder");
			local owner = st.getOwner();

			// Liege ties: each council member answers to one lord (or vizier) of the owner.
			if (!::MSU.isNull(owner) && owner.getType() != ::Const.FactionType.Settlement)
			{
				local oid = owner.getID();
				local lieges = this.contactsWhere(@(_c) _c.FactionID == oid && !_c.IsExtra);
				foreach (c in council)
				{
					local liege = this.pickRandom(lieges);
					if (liege != null)
						counts.liege += this.addLink(c.UID, liege.UID, s.LiegeTie) ? 1 : 0;
				}
			}

			// A town's fence is the council's rival.
			foreach (x in this.contactsWhere(@(_c) _c.HomeID == sid && _c.Archetype == "fence"))
				foreach (c in council)
					counts.rival += this.addLink(x.UID, c.UID, s.FenceVsCouncil) ? 1 : 0;

			// Trade partners: nearest road-connected civilian towns.
			local traders = this.contactsWhere(@(_c) _c.HomeID == sid && (_c.Archetype == "elder" || _c.Archetype == "guildmaster"));
			local partners = [];
			foreach (other in ::World.EntityManager.getSettlements())
			{
				if (!this.isAlive(other) || other.getID() == sid || other.isMilitary() || ::isKindOf(other, "city_state") || !st.isConnectedToByRoads(other))
					continue;
				partners.push({ S = other, D = st.getTile().getDistanceTo(other.getTile()) });
			}
			partners.sort(@(_a, _b) _a.D <=> _b.D);
			for (local i = 0; i < ::Math.min(::Contacts.Config.TradePartnersPerTown, partners.len()); i++)
			{
				local pid = partners[i].S.getID();
				local a = this.pickRandom(traders);
				local b = this.pickRandom(this.contactsWhere(@(_c) _c.HomeID == pid && (_c.Archetype == "elder" || _c.Archetype == "guildmaster")));
				if (a != null && b != null)
					counts.trade += this.addLink(a.UID, b.UID, s.TradePartner) ? 1 : 0;
			}
		}

		counts.rival += this.generateHouseRivalries();
		counts.council += this.generateLocalLinks();
		counts.rival += this.generateInternalRivalries();

		::Contacts.Debug.log(format("Generated %d links: kin %d, council %d, fort staff %d, liege %d, trade %d, rivals %d",
			this.State.Links.len(), counts.kin, counts.council, counts.fort, counts.liege, counts.trade, counts.rival));
	}

	// v5 (synthesis A7): town extras had no links, so introductions could never reach them. Each one (except the
	// fence, already the council's rival) gets a friend on the council or, in the south, among the viziers;
	// a town's fence and thief-taker are enemies.
	function generateLocalLinks()
	{
		local s = ::Contacts.Config.LinkScores;
		local n = 0;
		foreach (x in this.contactsWhere(@(_c) _c.IsExtra))
		{
			if (x.HomeID == -1)
				continue;
			local home = ::World.getEntityByID(x.HomeID);
			if (!this.isAlive(home) || home.isMilitary())
				continue;
			local hid = x.HomeID;
			if (x.Archetype == "thieftaker")
			{
				foreach (f in this.contactsWhere(@(_c) _c.HomeID == hid && _c.Archetype == "fence"))
					n += this.addLink(x.UID, f.UID, s.FenceVsThieftaker) ? 1 : 0;
			}
			if (x.Archetype == "fence")
				continue;
			local powers = this.contactsWhere(@(_c) _c.HomeID == hid && !_c.IsExtra);
			if (powers.len() == 0 && ::isKindOf(home, "city_state"))
			{
				local oid = home.getOwner() == null ? -1 : home.getOwner().getID();
				powers = this.contactsWhere(@(_c) _c.FactionID == oid && !_c.IsExtra);
			}
			local friend = this.pickRandom(powers);
			if (friend != null)
				n += this.addLink(x.UID, friend.UID, s.LocalTie) ? 1 : 0;
		}
		return n;
	}

	// D32 (0.6, synthesis B): every faction has someone who wants the seat. One pair of house kin (or viziers)
	// become rivals (-40), one pair of councilmen rivals (-30), so helping one member doesn't please everyone.
	function generateInternalRivalries()
	{
		local s = ::Contacts.Config.LinkScores;
		local n = 0;
		foreach (f in ::World.FactionManager.getFactions())
		{
			if (!this.isContactFaction(f))
				continue;
			local fid = f.getID();
			local members = this.contactsWhere(@(_c) _c.FactionID == fid && !_c.IsExtra);
			if (members.len() < 3)
				continue;   // with fewer, a rivalry would split the whole faction
			local a = members.remove(::Math.rand(0, members.len() - 1));
			local b = members.remove(::Math.rand(0, members.len() - 1));
			local score = f.getType() == ::Const.FactionType.Settlement ? s.CouncilRival : s.KinRival;
			local k = this.linkKey(a.UID, b.UID);
			if (k in this.State.Links)
				this.State.Links[k].Score = score;
			else
				this.addLink(a.UID, b.UID, score);
			n++;
			::Contacts.Debug.log("Rivalry inside " + f.getName() + ": " + a.Name + " vs " + b.Name);
		}
		return n;
	}

	function isPublic( _c )
	{
		return ::Contacts.Config.PublicArchetypes.find(_c.Archetype) != null;
	}

	// Whether the player may see this contact's name: known to the company, or a public figure. Everyone else is
	// "someone" in any text (bug sweep 2: schemes, feuds and wants named people the company had never met).
	function nameable( _c )
	{
		return _c != null && (_c.Known || this.isPublic(_c));
	}

	function shownName( _c, _capital = false )
	{
		return this.nameable(_c) ? _c.Name : (_capital ? "Someone" : "someone");
	}

	// D14 rivalries between houses: every lord resents one lord of each other house (-40 rival).
	// Houses are usually allied at campaign start, so alliance only decides how deep it runs: -60 (enemy) when not allied.
	function generateHouseRivalries()
	{
		local s = ::Contacts.Config.LinkScores;
		local n = 0;
		local houses = ::World.FactionManager.getFactionsOfType(::Const.FactionType.NobleHouse);
		foreach (h1 in houses)
		{
			foreach (h2 in houses)
			{
				if (h1.getID() >= h2.getID())
					continue;
				local id1 = h1.getID();
				local id2 = h2.getID();
				local score = ::World.FactionManager.isAllied(id1, id2) ? s.HouseRival : s.HouseEnemy;
				local lords1 = this.contactsWhere(@(_c) _c.FactionID == id1 && _c.Archetype == "lord");
				local lords2 = this.contactsWhere(@(_c) _c.FactionID == id2 && _c.Archetype == "lord");
				foreach (lord in lords1)
				{
					local foe = this.pickRandom(lords2);
					if (foe != null)
						n += this.addLink(lord.UID, foe.UID, score) ? 1 : 0;
				}
				// The other way round, for lords nobody picked (sweep 4: about a third of the second house's lords
				// had no rival in the first).
				foreach (lord in lords2)
				{
					local has = false;
					foreach (o in lords1)
						has = has || (this.linkKey(lord.UID, o.UID) in this.State.Links);
					local foe = has ? null : this.pickRandom(lords1);
					if (foe != null)
						n += this.addLink(lord.UID, foe.UID, score) ? 1 : 0;
				}
			}
		}
		return n;
	}

	// Keep a table to at most _max entries. Values are days (or other numbers): the smallest go first. The game's
	// The game's Squirrel 3.0 tables have no keys method (bug sweep), so this walks the table instead.
	function trimTable( _t, _max )
	{
		while (_t.len() > _max)
		{
			local oldest = null;
			local low = null;
			foreach (k, v in _t)
			{
				local n = typeof v == "integer" || typeof v == "float" ? v : 0;
				if (oldest == null || n < low)
				{
					oldest = k;
					low = n;
				}
			}
			delete _t[oldest];
		}
	}

	function key( _uid )
	{
		return "c" + _uid;
	}

	function getContact( _uid )
	{
		local k = this.key(_uid);
		return (this.State != null && k in this.State.Contacts) ? this.State.Contacts[k] : null;
	}

	function getContactByEntity( _entity )
	{
		if (this.State == null || ::MSU.isNull(_entity))
			return null;
		local flags = _entity.getFlags();
		return flags.has("Contacts.UID") ? this.getContact(flags.get("Contacts.UID")) : null;
	}

	// The contact's roster character (for portraits), or null.
	function getEntity( _c )
	{
		foreach (eid, uid in this.EntityToUID)
		{
			if (uid != _c.UID)
				continue;
			local e = ::Tactical.getEntityByID(eid);
			if (!::MSU.isNull(e) && e.getFlags().get("Contacts.UID") == _c.UID)   // never trust a stale ID (F1)
				return e;
		}
		local roster = ::World.getRoster(_c.FactionID);
		if (roster == null)
			return null;
		foreach (e in roster.getAll())
		{
			if (e.getFlags().get("Contacts.UID") == _c.UID)
				return e;
		}
		return null;
	}

	function isContactFaction( _f )
	{
		if (_f == null)
			return false;
		local t = _f.getType();
		return t == ::Const.FactionType.NobleHouse || t == ::Const.FactionType.Settlement || t == ::Const.FactionType.OrientalCityState;
	}

	// What a faction is to us: its type, except that Crock Pot's southern villages call themselves city-states so that
	// vanilla treats them as southern. They are villages: elders, no ranks, a smaller council.
	function kindOf( _f )
	{
		local t = _f.getType();
		return t == ::Const.FactionType.OrientalCityState && ::Contacts.Contracts.getM(_f, "CP_VizierCount", null) != null ? ::Const.FactionType.Settlement : t;
	}

	// How many people vanilla (or Crock Pot) keeps in a faction's roster, without our extras.
	function rosterSize( _f )
	{
		local villagers = ::Contacts.Contracts.getM(_f, "CP_VizierCount", null);
		if (villagers != null)
			return villagers;
		local n = ::Contacts.Config.VanillaRosterSize;
		switch (_f.getType())
		{
			case ::Const.FactionType.NobleHouse: return n.NobleHouse;
			case ::Const.FactionType.OrientalCityState: return n.CityState;
		}
		return n.Settlement;
	}

	function rosterArchetype( _f )
	{
		switch (this.kindOf(_f))
		{
			case ::Const.FactionType.NobleHouse: return "lord";
			case ::Const.FactionType.Settlement: return "elder";
			case ::Const.FactionType.OrientalCityState: return "vizier";
		}
		return "elder";
	}

	function isAlive( _s )
	{
		return !::MSU.isNull(_s) && _s.isAlive();
	}

	// Home settlement of a faction's roster characters. Noble houses: their largest fort.
	function getFactionHome( _f )
	{
		local best = null;
		foreach (s in _f.getSettlements())
		{
			if (!this.isAlive(s))
				continue;
			if (_f.getType() != ::Const.FactionType.NobleHouse)
				return s;
			if (best == null || (s.isMilitary() && (!best.isMilitary() || s.getSize() > best.getSize())))
				best = s;
		}
		return best;
	}

	// D4 / D24: extras live in the town's council roster; forts use the owning house, city-states their own faction.
	function getExtraHost( _s )
	{
		local host = null;
		if (_s.isMilitary() || ::isKindOf(_s, "city_state"))
			host = _s.getOwner();
		else
		{
			host = _s.getFactionOfType(::Const.FactionType.Settlement);
			if (host == null)   // a southern village's faction (see kindOf)
			{
				foreach (fid in _s.getFactions())
				{
					local f = ::World.FactionManager.getFaction(fid);
					if (f != null && this.kindOf(f) == ::Const.FactionType.Settlement)
						host = f;
				}
			}
		}
		return this.isContactFaction(host) ? host : null;
	}

	// ---------------------------------------------------------------- favor / influence / standing
	function clampFavor( _v )
	{
		return ::Math.maxf(::Contacts.Config.FavorMin, ::Math.minf(::Contacts.Config.FavorMax, _v));
	}

	function clampInfluence( _v )
	{
		return ::Math.maxf(::Contacts.Config.InfluenceMin, ::Math.minf(::Contacts.Config.InfluenceMax, _v));
	}

	// _knownOnly: only traits the company knows (what may be quoted to the player; sweep 4, decided: services work
	// like trade, quoting from known traits and revealing a hidden one when it changes the outcome).
	function traitMult( _c, _field, _knownOnly = false )
	{
		local mult = 1.0;
		foreach (t in _c.Traits)
		{
			if (_knownOnly && !t.Known)
				continue;
			local def = ::Contacts.Traits[t.ID];
			if (_field in def)
				mult *= def[_field];
		}
		return mult;
	}

	// Reveal the hidden traits that change _field, with a "You learn something about them" line each.
	function revealTraitsFor( _c, _field, _res )
	{
		foreach (t in _c.Traits)
		{
			local def = ::Contacts.Traits[t.ID];
			if (t.Known || !(_field in def) || def[_field] == 1.0)
				continue;
			t.Known = true;
			if (_res != null)
				_res.List.push({ id = 12, icon = ::Contacts.UI.traitIcon(t.ID), text = "You learn something about " + _c.Name + ": " + ::Contacts.UI.traitText(t) });
		}
	}

	function addFavor( _uid, _delta, _reason = "", _ripple = false )
	{
		local c = this.getContact(_uid);
		if (c == null)
			return;
		local before = c.Favor;
		c.Favor = this.clampFavor(c.Favor + _delta);
		::Contacts.Debug.log(format("Favor %s%.1f -> %.1f for %s (%s)", _delta >= 0 ? "+" : "", _delta, c.Favor, c.Name, _reason));
		if (this.Report != null)
			this.Report.push({ UID = _uid, Delta = c.Favor - before, Before = before });
		if (_delta > 0 && ("Letters" in ::Contacts))
			::Contacts.safeCall("thanks letter", @() ::Contacts.Letters.onFavorChanged(c, before));   // slice 2c
		if (!_ripple)
			return;

		// D15: 50% to direct allies/friends (same sign) and rivals/enemies (opposite sign), one hop only.
		local cfg = ::Contacts.Config;
		foreach (l in this.getLinksOf(_uid))
		{
			local d = 0.0;
			// D33: ripple follows link strength (RippleShare at |score| 100: kin 70 -> 35%, council 30 -> 15%).
			local strength = cfg.RippleShare * (l.Score < 0 ? -l.Score : l.Score) / 100.0;
			if (l.Score >= cfg.RippleMinLinkScore)
				d = _delta * strength;
			else if (l.Score <= -cfg.RippleMinLinkScore)
				d = -_delta * strength;
			if (d == 0.0)
				continue;
			local other = this.otherEnd(l, _uid);
			this.addFavor(other, d, "ripple: " + this.linkKind(l.Score) + " of " + c.Name, false);
			if (d >= 2.0 || d <= -2.0)
				this.remember(this.getContact(other), (_delta > 0 ? "Heard you helped his " : "Heard you wronged his ") + this.linkKind(l.Score) + (this.nameable(c) ? " " + c.Name : ""), d);   // sweep 3: no unmet names
		}
	}

	// Each contact keeps their last few memories of the company.
	MemorySize = 5,

	function remember( _c, _text, _delta = 0.0 )
	{
		if (_c == null)
			return;
		if (!("Memory" in _c) || _c.Memory == null)
			_c.Memory <- [];
		_c.Memory.push({ Day = ::World.getTime().Days, Text = ::Contacts.UI.plainText(_text), Delta = _delta });
		while (_c.Memory.len() > this.MemorySize)
			_c.Memory.remove(0);
	}

	// Reveal one hidden trait; returns it or null.
	function revealTrait( _c )
	{
		local hidden = _c.Traits.filter(@(_i, _t) !_t.Known);
		if (hidden.len() == 0)
			return null;
		local t = hidden[::Math.rand(0, hidden.len() - 1)];
		t.Known = true;
		::Contacts.Debug.log("Learned " + _c.Name + "'s hidden trait: " + ::Contacts.Traits[t.ID].Name);
		return t;
	}

	// _byPlayer: the company caused this (contracts, wants, services). Only that holds a gain for 30 days (D34);
	// world-driven changes (town situations, D40) drift back normally (council bug B1).
	// _shiftBase: whether a quarter of the change also moves the contact's usual level (council PA). Defaults to
	// world-driven changes; a deliberate spend (paying for a situation or a scheme) passes false.
	function addInfluence( _uid, _delta, _reason = "", _byPlayer = true, _shiftBase = null )
	{
		local c = this.getContact(_uid);
		if (c == null)
			return;
		if (_delta < 0)
			_delta *= this.traitMult(c, "InfluenceLossMult");
		else if (_delta > 0)
		{
			// D34: gains shrink as Influence rises, and the gain holds for 30 days before drifting back.
			_delta *= ::Math.maxf(0.1, 1.0 - c.Influence / 120.0);
			if (_byPlayer)
				c.LastHelpedDay <- ::World.getTime().Days;
		}
		local shift = _shiftBase == null ? !_byPlayer : _shiftBase;
		if (shift && _delta != 0.0)
		{
			// Council PA: the world's own changes (town events, lost parties, feuds) move where Influence drifts back
			// to: a quarter of the change, within the archetype's range, at most WorldShiftCap per 30 days.
			// Review fix: the cap used to clip the change itself (a feud win of 15 came out as 10, and after 10 of
			// gains every loss was blocked). It now caps only the shift of the usual level, in either direction.
			local b = ::Contacts.Config.Battle;
			local day = ::World.getTime().Days;
			if (!("WorldShift" in c) || day - c.WorldShift.Day >= 30)
				c.WorldShift <- { Day = day, Sum = 0.0 };
			local move = b.WorldShiftShare * _delta;
			move = ::Math.maxf(-b.WorldShiftCap - c.WorldShift.Sum, ::Math.minf(b.WorldShiftCap - c.WorldShift.Sum, move));
			c.WorldShift.Sum += move;
			// The band limits how far world events push the usual level, but never pulls one that's legitimately
			// outside it (a Duke, a risen lord, a sponsor) back in (bug sweep: it flattened every Duke to base +12).
			local arch = ::Contacts.Archetypes[c.Archetype].BaseInfluence.tofloat();
			local lo = ::Math.minf(c.InfluenceBase, arch - b.WorldShiftRange);
			local hi = ::Math.maxf(c.InfluenceBase, arch + b.WorldShiftRange);
			c.InfluenceBase = ::Math.maxf(lo, ::Math.minf(hi, c.InfluenceBase + move));
		}
		c.Influence = this.clampInfluence(c.Influence + _delta);
		if (!("InfluencePeak" in c) || c.Influence > c.InfluencePeak)
			c.InfluencePeak <- c.Influence;
		::Contacts.Debug.log(format("Influence %s%.1f -> %.1f for %s (%s)", _delta >= 0 ? "+" : "", _delta, c.Influence, c.Name, _reason));
	}

	// R3.2: Standing = Favor + w * (faction relation - 50), w modified by traits the company knows (sweep 5: a hidden
	// Hardliner or Turncoat showed through the Standing shown beside the exact Favor, and through every gate and sort).
	function getStanding( _c )
	{
		local f = ::World.FactionManager.getFaction(_c.FactionID);
		local relation = f == null ? 50.0 : f.getPlayerRelation();
		local w = ::Contacts.Config.StandingFactionWeight * this.traitMult(_c, "FactionWeightMult", true);
		return _c.Favor + w * (relation - 50.0);
	}

	// D16: vanilla relation words, 20 Favor points each.
	function getFavorLabel( _favor )
	{
		local idx = ((_favor + 100.0) / 20.0).tointeger();
		idx = ::Math.max(0, ::Math.min(::Const.Strings.Relations.len() - 1, idx));
		return ::Const.Strings.Relations[idx];
	}

	// ---------------------------------------------------------------- creation
	function rollInfluenceBase( _entity, _archetypeID )
	{
		local baseInf = ::Contacts.Archetypes[_archetypeID].BaseInfluence;
		if (_archetypeID == "lord")
		{
			foreach (title, bonus in ::Contacts.Config.NobleTitleInfluenceBonus)
			{
				if (_entity.getNameOnly().find(title + " ") == 0)
					baseInf += bonus;
			}
		}
		local noise = ::Contacts.Config.InfluenceNoise;
		return this.clampInfluence((baseInf + ::Math.rand(-noise, noise)).tofloat());
	}

	// R1.3: 1-3 traits, at most one per group, at least one hidden.
	function rollTraits( _c, _faction )
	{
		local byGroup = {};
		foreach (id, def in ::Contacts.Traits)
		{
			if (!(def.Group in byGroup))
				byGroup[def.Group] <- [];
			byGroup[def.Group].push(id);
		}
		local groups = [];
		foreach (g, ids in byGroup)
			groups.push(g);

		local count = ::Math.rand(1, 3);
		while (_c.Traits.len() < count && groups.len() != 0)
		{
			local g = groups.remove(::Math.rand(0, groups.len() - 1));
			local ids = byGroup[g];
			local id = ids[::Math.rand(0, ids.len() - 1)];
			local trait = { ID = id, Known = ::Math.rand(1, 100) <= 50, Param = -1 };
			if (id == "hates_house")
			{
				local target = this.pickRivalHouse(_faction);
				if (target == null)
					continue;
				trait.Param = target.getID();
			}
			_c.Traits.push(trait);
		}

		local anyHidden = false;
		foreach (t in _c.Traits)
			anyHidden = anyHidden || !t.Known;
		if (!anyHidden && _c.Traits.len() != 0)
			_c.Traits[::Math.rand(0, _c.Traits.len() - 1)].Known = false;
	}

	function pickRivalHouse( _faction )
	{
		local houses = [];
		foreach (f in ::World.FactionManager.getFactionsOfType(::Const.FactionType.NobleHouse))
		{
			if (f != null && f.getID() != _faction.getID())
				houses.push(f);
		}
		return houses.len() == 0 ? null : houses[::Math.rand(0, houses.len() - 1)];
	}

	// R1.6: rename a character whose name duplicates another member of the same faction roster.
	function ensureUniqueName( _entity, _faction )
	{
		local taken = {};
		foreach (other in _faction.getRoster().getAll())
		{
			if (other.getID() != _entity.getID())
				taken[other.getName()] <- true;
		}
		if (!(_entity.getName() in taken))
			return;

		local old = _entity.getName();
		for (local i = 0; i < 20 && (_entity.getName() in taken); i++)
		{
			if ("generateName" in _entity)
				_entity.setName(_entity.generateName());
			else
				_entity.setName(this.randomName(_faction.getType() == ::Const.FactionType.OrientalCityState));
		}
		::Contacts.Debug.log("Renamed duplicate '" + old + "' -> '" + _entity.getName() + "'");
	}

	function randomName( _southern )
	{
		if (_southern)
			return ::Const.Strings.SouthernNames[::Math.rand(0, ::Const.Strings.SouthernNames.len() - 1)] + " "
				+ ::Const.Strings.SouthernNamesLast[::Math.rand(0, ::Const.Strings.SouthernNamesLast.len() - 1)];
		return ::Const.Strings.CharacterNames[::Math.rand(0, ::Const.Strings.CharacterNames.len() - 1)];
	}

	function createContact( _entity, _faction, _archetypeID, _home, _isExtra, _predecessor = null )
	{
		this.ensureUniqueName(_entity, _faction);

		local uid = this.State.NextUID;
		this.State.NextUID = uid + 1;
		local baseInf = this.rollInfluenceBase(_entity, _archetypeID);
		local c = {
			UID = uid,
			Archetype = _archetypeID,
			IsExtra = _isExtra,
			FactionID = _faction.getID(),
			HomeID = _home == null ? -1 : _home.getID(),
			Name = ::Contacts.UI.plainText(_entity.getName()),   // PI: Reforged wraps actor names during event screens
			Influence = baseInf,
			InfluenceBase = baseInf,
			Favor = 0.0,
			Known = false,
			Traits = [],
			Cooldowns = {},
			CreatedDay = ::World.getTime().Days,
			PredecessorUID = -1
		};
		this.rollTraits(c, _faction);

		// D17 / R1.5: the heir keeps 50% of positive Favor and all of a grudge.
		if (_predecessor != null)
		{
			local share = _predecessor.Favor > 0 ? ::Contacts.Config.HeirPositiveShare : ::Contacts.Config.HeirNegativeShare;
			c.Favor = this.clampFavor(_predecessor.Favor * share);
			c.Known = _predecessor.Known;
			c.PredecessorUID = _predecessor.UID;
		}

		_entity.getFlags().set("Contacts.UID", uid);
		if (_isExtra)
			_entity.getFlags().set("Contacts.IsExtra", true);

		this.State.Contacts[this.key(uid)] <- c;
		this.EntityToUID[_entity.getID()] <- uid;
		if (_predecessor != null)
			this.transferLinks(_predecessor.UID, uid);
		return c;
	}

	// ---------------------------------------------------------------- world generation
	function generateWorld( _reason )
	{
		this.State = this.newState();
		this.EntityToUID = {};
		// Added mid-campaign: the company's origin is long behind it (bug sweep: it was applied around wherever the
		// party stood, as old saves never are).
		if (_reason != "new campaign")
			this.State.OriginApplied = true;

		foreach (f in ::World.FactionManager.getFactions())
		{
			if (!this.isContactFaction(f))
				continue;
			local home = this.getFactionHome(f);
			local archetype = this.rosterArchetype(f);
			foreach (e in f.getRoster().getAll())
			{
				// Only roster members without our flag (a regenerated state may meet old extras).
				if (e.getFlags().has("Contacts.IsExtra"))
					continue;
				this.createContact(e, f, archetype, home, false);
			}
		}

		local extras = this.generateExtras();
		this.generateLinks();
		local met = this.meetNearestSettlement();
		::Contacts.Debug.log(format("Generated %d contacts (%d extras) for %s; met %d near start",
			this.State.Contacts.len(), extras, _reason, met));
		::Contacts.safeCall("assignMissingPatrons", @() ::Contacts.Contracts.assignMissingPatrons());
		::Contacts.safeCall("stamp parties", @() ::Contacts.Battle.stampExistingParties());
		::Contacts.safeCall("origin network", @() ::Contacts.People.applyOrigin());   // pass 3b: once per campaign
	}

	function rollExtraCount( _s )
	{
		if (::isKindOf(_s, "city_state"))
			return 2;
		switch (_s.getSize())
		{
			case 1: return ::Math.rand(1, 100) <= ::Contacts.Config.ExtraSmallSettlementChance ? 1 : 0;
			case 2: return 1;
		}
		return 2;
	}

	function pickExtraArchetype( _s, _picked, _worldCounts )
	{
		local options = [];
		local total = 0;
		foreach (id, weightFn in ::Contacts.ExtraSpawnWeights)
		{
			if (_picked.find(id) != null)
				continue;
			if (id == "scholar" && (id in _worldCounts) && _worldCounts[id] >= ::Contacts.Config.ScholarWorldCap)
				continue;
			local w = weightFn(_s);
			if (w <= 0)
				continue;
			options.push({ ID = id, Weight = w });
			total += w;
		}
		if (total == 0)
			return null;

		local roll = ::Math.rand(1, total);
		foreach (o in options)
		{
			if (roll <= o.Weight)
				return o.ID;
			roll -= o.Weight;
		}
		return null;
	}

	function generateExtras()
	{
		local worldCounts = {};
		local spawned = 0;
		foreach (s in ::World.EntityManager.getSettlements())
		{
			if (!this.isAlive(s))
				continue;
			local host = this.getExtraHost(s);
			if (host == null)
				continue;

			local count = this.rollExtraCount(s);
			local picked = [];
			if (count > 0 && s.isMilitary() && s.getSize() >= 2)
				picked.push("castellan");   // P-3: guaranteed first pick at medium/large forts
			while (picked.len() < count)
			{
				local id = this.pickExtraArchetype(s, picked, worldCounts);
				if (id == null)
					break;
				picked.push(id);
			}

			foreach (id in picked)
			{
				this.spawnExtra(s, host, id);
				worldCounts[id] <- (id in worldCounts ? worldCounts[id] : 0) + 1;
				spawned++;
			}
		}
		return spawned;
	}

	function spawnExtra( _s, _host, _archetypeID )
	{
		local southern = _s.isSouthern();
		local e = _host.getRoster().create(southern ? "scripts/entity/tactical/humans/vizier" : "scripts/entity/tactical/humans/councilman");
		e.setFaction(_host.getID());
		e.setName(this.randomName(southern));
		e.setTitle(::Contacts.Archetypes[_archetypeID].Title);
		e.setAppearance();
		e.assignRandomEquipment();
		this.dressExtra(e, _archetypeID, southern);
		return this.createContact(e, _host, _archetypeID, _s, true);
	}

	// R1.7: swap the councilman/vizier clothes for the archetype's outfit.
	function dressExtra( _e, _archetypeID, _southern )
	{
		if (!(_archetypeID in ::Contacts.Outfits))
			return;
		local outfit = ::Contacts.Outfits[_archetypeID][_southern ? "South" : "North"];
		local items = _e.getItems();
		foreach (slot in [::Const.ItemSlot.Body, ::Const.ItemSlot.Head])
		{
			local cur = items.getItemAtSlot(slot);
			if (cur != null)
				items.unequip(cur);
		}
		items.equip(::new("scripts/items/armor/" + outfit.Body[::Math.rand(0, outfit.Body.len() - 1)]));
		local head = outfit.Head[::Math.rand(0, outfit.Head.len() - 1)];
		if (head != null)
			items.equip(::new("scripts/items/helmets/" + head));
		_e.getFlags().set("Contacts.Outfit", 1);
	}

	// R1.7 for saves made before 0.4.0: dress existing extras once and refresh renamed titles.
	function dressExistingExtras()
	{
		local n = 0;
		foreach (c in this.State.Contacts)
		{
			if (!c.IsExtra)
				continue;
			local e = this.getEntity(c);
			if (e == null)
				continue;
			local title = ::Contacts.Archetypes[c.Archetype].Title;
			if (title != null && e.getTitle() != title)
			{
				e.setTitle(title);
				c.Name = ::Contacts.UI.plainText(e.getName());
			}
			if (e.getFlags().get("Contacts.Outfit") != 1)
			{
				local home = c.HomeID == -1 ? null : ::World.getEntityByID(c.HomeID);
				this.dressExtra(e, c.Archetype, this.isAlive(home) && home.isSouthern());
				n++;
			}
		}
		if (n > 0)
			::Contacts.Debug.log("Dressed " + n + " extra contact(s) for their role");
	}

	// ---------------------------------------------------------------- knowledge (R1.4, R6.2)
	function meetSettlement( _s )
	{
		if (this.State == null || !this.isAlive(_s))
			return 0;
		local met = 0;
		foreach (c in this.State.Contacts)
		{
			if (!c.Known && c.HomeID == _s.getID() && this.isPublic(c))
			{
				c.Known = true;
				met++;
				::Contacts.Debug.log("Met " + c.Name + " (" + ::Contacts.Archetypes[c.Archetype].Name + ") in " + _s.getName());
			}
		}
		return met;
	}

	function getNearestSettlement()
	{
		local player = ::World.State.getPlayer();
		if (player == null)
			return null;
		local best = null;
		local bestDist = 0;
		foreach (s in ::World.EntityManager.getSettlements())
		{
			if (!this.isAlive(s))
				continue;
			local d = s.getTile().getDistanceTo(player.getTile());
			if (best == null || d < bestDist)
			{
				best = s;
				bestDist = d;
			}
		}
		return best;
	}

	function meetNearestSettlement()
	{
		local s = this.getNearestSettlement();
		return s == null ? 0 : this.meetSettlement(s);
	}

	// ---------------------------------------------------------------- roster sync and succession (R1.5)
	function nonExtraCount( _f )
	{
		local n = 0;
		foreach (e in _f.getRoster().getAll())
		{
			if (!e.getFlags().has("Contacts.IsExtra"))
				n++;
		}
		return n;
	}

	// Vanilla refills rosters with `while (roster.getSize() < N)`. Extras pad that count, so when a
	// vanilla member dies we refill the missing vanilla members ourselves, mirroring vanilla's setup.
	function refillVanillaRoster( _f )
	{
		local typeKey = _f.getType() == ::Const.FactionType.NobleHouse ? "NobleHouse"
			: (_f.getType() == ::Const.FactionType.OrientalCityState ? "CityState" : "Settlement");
		local missing = this.rosterSize(_f) - this.nonExtraCount(_f);
		local roster = _f.getRoster();
		for (local i = 0; i < missing; i++)
		{
			if (typeKey == "NobleHouse")
			{
				local c = roster.create("scripts/entity/tactical/humans/noble");
				c.setFaction(_f.getID());
				c.m.HairColors = ::Const.HairColors.Lineage[_f.m.HairColor];
				c.setAppearance();
				c.setTitle("von " + _f.getNameOnly());
				c.assignRandomEquipment();
			}
			else
			{
				local c = roster.create(typeKey == "CityState" ? "scripts/entity/tactical/humans/vizier" : "scripts/entity/tactical/humans/councilman");
				if (typeKey == "CityState")
					c.setFaction(_f.getID());
				c.setAppearance();
				// As vanilla: keep their own title ("the Steward", "the Vizier of War") unless someone has it already
				// (bug sweep 2: every replacement became "of <town>").
				if (c.getTitle() != "")
					foreach (o in roster.getAll())
						if (o.getID() != c.getID() && o.getTitle() == c.getTitle()) { c.setTitle(""); break; }
				if (c.getTitle() == "")
					c.setTitle("of " + ::Contacts.Contracts.getM(_f, "Name", _f.getName()));   // the town's own name, as vanilla
				c.assignRandomEquipment();
			}
		}
	}

	function syncFaction( _f )
	{
		if (this.State == null || !this.isContactFaction(_f))
			return;

		// Vanilla rosters are never empty in play; an empty one means "not ready", so don't delete anyone.
		local roster = _f.getRoster().getAll();
		if (roster.len() == 0)
			return;

		local present = {};
		local newcomers = [];
		foreach (e in roster)
		{
			local flags = e.getFlags();
			if (flags.has("Contacts.UID") && this.getContact(flags.get("Contacts.UID")) != null)
			{
				local uid = flags.get("Contacts.UID");
				present[uid] <- true;
				this.EntityToUID[e.getID()] <- uid;
			}
			else if (!flags.has("Contacts.IsExtra"))
			{
				newcomers.push(e);
			}
		}

		local vanished = [];
		foreach (c in this.State.Contacts)
		{
			if (c.FactionID == _f.getID() && !(c.UID in present))
				vanished.push(c);
		}
		foreach (c in vanished)
		{
			delete this.State.Contacts[this.key(c.UID)];
			::Contacts.Debug.log("Contact gone: " + c.Name + " (" + c.Archetype + ")");
		}

		local heirs = vanished.filter(@(_i, _c) !_c.IsExtra);
		local succeeded = {};
		foreach (i, e in newcomers)
		{
			local predecessor = i < heirs.len() ? heirs[i] : null;
			local c = this.createContact(e, _f, this.rosterArchetype(_f), this.getFactionHome(_f), false, predecessor);
			if (predecessor != null)
			{
				succeeded[predecessor.UID] <- true;
				::Contacts.Debug.log(format("%s succeeds %s (Favor %.1f -> %.1f)", c.Name, predecessor.Name, predecessor.Favor, c.Favor));
			}
			else
				::Contacts.Debug.log("New contact: " + c.Name + " (" + c.Archetype + ")");
		}
		// Anyone gone without an heir takes their links with them.
		foreach (c in vanished)
		{
			if (!(c.UID in succeeded))
				this.removeContactLinks(c.UID);
		}
	}

	function syncAll()
	{
		foreach (f in ::World.FactionManager.getFactions())
		{
			if (this.isContactFaction(f))
				this.syncFaction(f);
		}
		// Contacts whose faction no longer exists.
		local orphans = [];
		foreach (k, c in this.State.Contacts)
		{
			if (!this.isContactFaction(::World.FactionManager.getFaction(c.FactionID)))
				orphans.push(k);
		}
		foreach (k in orphans)
		{
			this.removeContactLinks(this.State.Contacts[k].UID);
			delete this.State.Contacts[k];
		}
	}

	// Robustness F7: a captured fort changes owner but its house's people stay in the house roster.
	// Move house contacts whose home their house no longer owns to the house's current seat.
	function fixHomes()
	{
		foreach (c in this.State.Contacts)
		{
			local f = ::World.FactionManager.getFaction(c.FactionID);
			if (f == null || f.getType() != ::Const.FactionType.NobleHouse || c.HomeID == -1)
				continue;
			local home = ::World.getEntityByID(c.HomeID);
			local owner = this.isAlive(home) ? home.getOwner() : null;
			if (!::MSU.isNull(owner) && owner.getID() == c.FactionID)
				continue;
			local seat = this.getFactionHome(f);
			local newID = seat == null ? -1 : seat.getID();
			if (newID != c.HomeID)
			{
				::Contacts.Debug.log(c.Name + " moves to " + (seat == null ? "nowhere" : seat.getName()) + " (home lost)");
				c.HomeID = newID;
			}
		}
	}

	// ---------------------------------------------------------------- daily drift (P-1)
	// The world stays paused after loading, so the player can enter a town and take or cancel a contract
	// before the first tick. Every entry point that touches contacts calls this first.
	function ensureSynced( _trigger )
	{
		if (this.NeedsGeneration)
		{
			this.NeedsGeneration = false;
			this.generateWorld("existing campaign (mod added mid-campaign, " + _trigger + ")");
			return;
		}
		if (this.State == null || !this.NeedsSync)
			return;
		this.NeedsSync = false;
		this.syncAll();
		::Contacts.safeCall("dressExistingExtras", @() ::Contacts.Manager.dressExistingExtras());
		::Contacts.safeCall("assignMissingPatrons", @() ::Contacts.Contracts.assignMissingPatrons());
		::Contacts.safeCall("requeue pending", @() ::Contacts.Life.requeuePending());
		::Contacts.safeCall("stamp parties", @() ::Contacts.Battle.stampExistingParties());
		::Contacts.Debug.dumpAll("after load sync (" + _trigger + ")");
	}

	function onTick()
	{
		this.ensureSynced("first tick");
		if (this.State == null)
			return;
		local day = ::World.getTime().Days;
		if (day <= this.State.LastDailyUpdate)
			return;
		local days = ::Math.min(30, day - this.State.LastDailyUpdate);
		this.State.LastDailyUpdate = day;
		::Contacts.Ranks.Clicked = -1;
		::Contacts.safeCall("fixHomes", @() ::Contacts.Manager.fixHomes());

		local cfg = ::Contacts.Config;
		foreach (c in this.State.Contacts)
		{
			for (local i = 0; i < days; i++)
			{
				if (c.Favor > cfg.FavorDriftThreshold)
					c.Favor = ::Math.maxf(cfg.FavorDriftThreshold, c.Favor - cfg.FavorDriftPerDay);
				else if (c.Favor < cfg.Life.GrudgeDriftFloor)
					c.Favor = ::Math.minf(cfg.Life.GrudgeDriftFloor, c.Favor + cfg.FavorDriftPerDay);   // grudges settle at -25, not -20 (R8.1)

				local d = day - (days - 1 - i);   // the day this catch-up step stands for (council bug B5)
				local helped = ("LastHelpedDay" in c) && d - c.LastHelpedDay < cfg.InfluenceHoldDays;
				if (c.Influence > c.InfluenceBase && !helped)
					c.Influence = ::Math.maxf(c.InfluenceBase, c.Influence - cfg.InfluenceDriftPerDay);
				else if (c.Influence < c.InfluenceBase)   // review balance: recovery grows with the gap (5% of it a day)
					c.Influence = ::Math.minf(c.InfluenceBase, c.Influence + ::Math.maxf(cfg.InfluenceDriftPerDay, cfg.InfluenceRecoverShare * (c.InfluenceBase - c.Influence)));
			}
		}
		// M4: wants, deaths, grudges (once per new day).
		::Contacts.safeCall("life", @() ::Contacts.Life.onNewDay(day));
	}

	// ---------------------------------------------------------------- persistence (F12, C2)
	function onBeforeSave()
	{
		if (this.State == null)
			return;
		this.State.Pending <- ::Contacts.Contracts.Pending;   // the active contract's relation total survives save/load (F3)
		local size = ::Contacts.Pack.save("State", this.State);   // bug sweep 2: was ~8 flags per value (flag limit 65,535)
		::Contacts.Debug.log(format("Saved state packed: %d characters in %d flags", size, ::World.Flags.get(::Contacts.Pack.countKey("State"))));
		::Contacts.Debug.checksum("save");
		::Contacts.Debug.log("Saved " + this.State.Contacts.len() + " contacts");
	}

	// F2: tolerate saves from other versions: unknown traits are dropped, unknown archetypes become elders.
	function normalizeState()
	{
		if (!("PendingDeaths" in this.State) || this.State.PendingDeaths == null)
			this.State.PendingDeaths <- [];
		if (!("OriginApplied" in this.State))
			this.State.OriginApplied <- true;   // saves from before 0.13.0: the campaign is under way
		// (Links are not created here: a missing Links table is how v1 saves are recognised for migration.)
		foreach (c in this.State.Contacts)
		{
			if (c.Archetype == "wisewoman")
				c.Archetype = "herbalist";
			if (!(c.Archetype in ::Contacts.Archetypes))
			{
				::logWarning(::Contacts.LogPrefix + "unknown archetype '" + c.Archetype + "' for " + c.Name + ", using elder");
				c.Archetype = "elder";
			}
			if (!("Cooldowns" in c) || c.Cooldowns == null)
				c.Cooldowns <- {};
			c.Traits = c.Traits.filter(@(_i, _t) _t.ID in ::Contacts.Traits);
			// PI (found by the soak test): names stored while an event screen was open carry Reforged's tooltip markup.
			c.Name = ::Contacts.UI.plainText(c.Name);
			if (("Memory" in c) && c.Memory != null)
				foreach (mem in c.Memory) mem.Text = ::Contacts.UI.plainText(mem.Text);
		}
		if (this.State.Version > 6)
			::logWarning(::Contacts.LogPrefix + "save has contacts state v" + this.State.Version + ", newer than this mod understands");
	}

	function onLoad()
	{
		// Packed since bug sweep 2; saves made before keep MSU's flags, read (and removed) the old way.
		local state = null;
		try
		{
			state = ::Contacts.Pack.has("State") ? ::Contacts.Pack.load("State", null) : ::Contacts.Mod.Serialization.flagDeserialize("State", null);
		}
		catch (e)
		{
			// Sweep 3: say so plainly. The packed chunks stay in the save untouched (see Pack.load and the save hook).
			::logError(::Contacts.LogPrefix + "the saved contacts couldn't be read (" + e + "). They are kept in the save as they are; Contacts is off for this session.");
			return;
		}
		this.EntityToUID = {};
		if (state == null)
		{
			// Mod added to an existing campaign: rosters may not be restored yet inside onDeserialize, so
			// generate on the first tick or town/contract action instead (synthesis A1).
			this.NeedsGeneration = true;
			::Contacts.Debug.log("No contacts in this save: generating after load");
			return;
		}
		this.State = state;
		if ("Pending" in this.State && this.State.Pending != null)
			::Contacts.Contracts.Pending = this.State.Pending;
		this.normalizeState();
		::Contacts.safeCall("writ refunds on load", @() ::Contacts.Writs.restoreRelations());   // a refund saved mid-attack
		try
		{
			this.migrate();
		}
		catch (e)
		{
			// Keep the state so the next save writes it back; features may be off until fixed.
			::logError(::Contacts.LogPrefix + "migration failed, contacts run degraded: " + e);
		}
		// Rosters may not be fully restored yet inside onDeserialize: sync on the first tick or town/contract action instead.
		this.NeedsSync = true;
		::Contacts.Debug.log("Loaded " + this.State.Contacts.len() + " contacts (state v" + this.State.Version + "); sync deferred");
		::Contacts.Debug.checksum("load");
	}

	function migrate()
	{
		// v1 (M2) saves have no network yet: build it now from the saved contacts.
		if (!("Links" in this.State))
		{
			this.State.Links <- {};
			this.State.Version = 3;
			this.generateLinks();
		}
		else if (this.State.Version < 3)
		{
			// v2 saves (M3 pass 1) were built before inter-house rivalries existed.
			local n = this.generateHouseRivalries();
			this.State.Version = 3;
			::Contacts.Debug.log("Migrated state to v3: added " + n + " house rivalries");
		}
		// v4 (0.4.0): the "wisewoman" archetype became "herbalist" (R1.7). Entity titles follow in dressExistingExtras.
		if (this.State.Version < 4)
		{
			local renamed = 0;
			foreach (c in this.State.Contacts)
			{
				if (c.Archetype == "wisewoman")
				{
					c.Archetype = "herbalist";
					renamed++;
				}
			}
			this.State.Version = 4;
			::Contacts.Debug.log("Migrated state to v4: " + renamed + " wise women are now herbalists");
		}
		// v5 (0.5.0): local links for town extras.
		if (this.State.Version < 5)
		{
			local n = this.generateLocalLinks();
			this.State.Version = 5;
			::Contacts.Debug.log("Migrated state to v5: added " + n + " local links for extras");
		}
		// v6 (0.6.0): a rivalry inside each house, council and city-state.
		if (this.State.Version < 6)
		{
			local n = this.generateInternalRivalries();
			this.State.Version = 6;
			::Contacts.Debug.log("Migrated state to v6: " + n + " rivalries inside factions");
		}
	}
};
