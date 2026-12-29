// M4 pass 3a, "the world fights": raids with a culprit (council #12), feuds (PRD P-5), AI battles between owned
// parties (PD, council #9) and sponsored situations (PJ, council #20). Everything here is world-driven Influence
// (PA), except what the player pushes.

::Contacts.Feuds <- {
	CurrentRaider = null,   // runtime: the party whose raid order is running (raid_order.onExecute)
	Sponsoring = -1,        // runtime: the contact whose sponsored situation is being added (skip D40 for them)
	Watch = [],             // runtime: AI combats seen last frame [{ ID, Parties = [{ Ref, Faction, Owner }] }]

	Cfg = {
		MaxActive = 3,
		FallbackChance = 2,        // % per day, among rival pairs at RivalScore or below, when fewer than 3 feuds run
		RivalScore = -40,          // P-5 said -60; generated worlds have no links below -59 (standup note)
		Types = {
			trade    = { Name = "Trade Dispute", Days = [20, 30], Influence = 10.0 },
			blood    = { Name = "Blood Feud",    Days = [30, 45], Influence = 15.0 },
			border   = { Name = "Border War",    Days = [30, 40], Influence = 10.0 },
			intrigue = { Name = "Intrigue",      Days = [15, 25], Influence = 15.0 }
		},
		PushSuccess = 20.0, PushPoor = 8.0, PushFail = -10.0, PushTarget = 10.0,
		WinFavor = 15.0, LoseFavor = -5.0, OpposedFavor = -20.0,
		BloodDeathChance = 35,
		GrievanceDays = 60,
		AvengeDays = 15,
		// AI battles (PD): world-driven, capped by PA's 30-day cap
		BeatOutlaws = 2.0, HouseWin = 3.0, HouseLoss = -4.0,
		// sponsored situations (#20)
		SponsorSway = 8.0, SponsorChance = 4, SponsorPerWeek = 2,
		Sponsors = {
			guildmaster = [["seasonal_fair", 8.0], ["well_supplied", 6.0]],
			elder       = [["local_holiday", 5.0]],
			lord        = [["mustering_troops", 8.0]],
			castellan   = [["safe_roads", 6.0]],
			thieftaker  = [["public_executions", 6.0]],
			huntmaster  = [["hunting_season", 5.0]],
			vizier      = [["bread_and_games", 8.0]],
			prior       = [["witch_burnings", 6.0]]
		},
		TradeSour = 10,        // a new ambush on a town's trade road lowers one trade-partner link this much
		CoolTo = 0,            // when a feud ends, the pair's link rises to at least this: the quarrel is spent
		PairCooldownDays = 60, // and the same two can't feud again this soon
		SponsorDays = 3,   // for sponsored situations that have no default length (Well Supplied, Safe Roads)
		SponsorBlock = ["situation.raided", "situation.conquered", "situation.besieged", "situation.short_on_food", "situation.contacts_patronage"]
	},

	function today()
	{
		return ::World.getTime().Days;
	}

	function st()
	{
		local s = ::Contacts.Manager.State;
		if (!("Feuds" in s) || s.Feuds == null)
			s.Feuds <- { List = [], NextID = 1, Grievances = {}, Sponsored = {}, SponsorDays = [] };
		if (!("Ended" in s.Feuds))
			s.Feuds.Ended <- {};   // review: "<lowUID>:<highUID>" -> the day their last feud ended
		return s.Feuds;
	}

	// ---------------------------------------------------------------- feuds (P-5)
	function get( _id )
	{
		foreach (f in this.st().List)
		{
			if (f.ID == _id)
				return f;
		}
		return null;
	}

	function active()
	{
		return this.st().List;
	}

	function feudOf( _uid )
	{
		foreach (f in this.active())
		{
			if (f.A == _uid || f.B == _uid)
				return f;
		}
		return null;
	}

	function sideOf( _f, _uid )
	{
		return _f.A == _uid ? 1 : (_f.B == _uid ? -1 : 0);
	}

	// _masked: anyone the company may not know of is "someone" (bug sweep 2). The Chronicle keeps real names and
	// shows the entry only once both sides can be named.
	function title( _f, _masked = true )
	{
		local m = ::Contacts.Manager;
		local a = m.getContact(_f.A);
		local b = m.getContact(_f.B);
		// Names are kept on the feud, so one ended by a death still reads right (review fix: it said "?").
		if (a != null) { _f.AN <- a.Name; _f.AOK <- m.nameable(a); }
		if (b != null) { _f.BN <- b.Name; _f.BOK <- m.nameable(b); }
		local show = function( _n, _ok ) { return !_masked || _ok ? _n : "someone"; };
		local an = show("AN" in _f ? _f.AN : "someone", "AOK" in _f ? _f.AOK : true);
		local bn = show("BN" in _f ? _f.BN : "someone", "BOK" in _f ? _f.BOK : true);
		return this.Cfg.Types[_f.Type].Name + ": " + an + " against " + bn;
	}

	function describe( _f )
	{
		local m = ::Contacts.Manager;
		local a = m.getContact(_f.A);
		local b = m.getContact(_f.B);
		// Each side in both cases, for the start and the middle of a sentence (sweep 4: "someone has the upper hand").
		local an = a == null ? "One side" : m.shownName(a, true);
		local bn = b == null ? "the other" : m.shownName(b);
		local anLow = a == null ? "one side" : m.shownName(a);
		local bnCap = b == null ? "The other" : m.shownName(b, true);
		local lead = _f.Score > 20 ? an + " has the upper hand" : (_f.Score < -20 ? bnCap + " has the upper hand" : "Neither side has the upper hand yet");
		local you = _f.PlayerSide == 0 ? "Your company has stayed out of it." : "Your company has sided with " + (_f.PlayerSide > 0 ? anLow : bn) + ".";
		local kind = this.Cfg.Types[_f.Type].Name.tolower();
		return format("%s and %s are locked in %s %s. %s (%s). %s Work for one side pushes it their way.",
			an, bn, ::Contacts.UI.article(kind), kind, lead, ::Contacts.UI.daysLeft(_f.EndDay - this.today()), you);
	}

	function canStart( _a, _b )
	{
		if (_a == null || _b == null || _a.UID == _b.UID)
			return false;
		if (this.active().len() >= this.Cfg.MaxActive)
			return false;
		local k = this.pairKey(_a.UID, _b.UID);
		local ended = this.st().Ended;
		if ((k in ended) && this.today() - ended[k] < this.Cfg.PairCooldownDays)
			return false;   // the same two settled a feud lately
		return this.feudOf(_a.UID) == null && this.feudOf(_b.UID) == null;
	}

	function pairKey( _a, _b )
	{
		return ::Math.min(_a, _b) + ":" + ::Math.max(_a, _b);
	}

	function start( _type, _a, _b, _why )
	{
		if (!this.canStart(_a, _b))
			return null;
		local s = this.st();
		local def = this.Cfg.Types[_type];
		local f = { ID = s.NextID++, Type = _type, A = _a.UID, B = _b.UID, Score = 0.0, StartDay = this.today(),
			EndDay = this.today() + ::Math.rand(def.Days[0], def.Days[1]), PlayerSide = 0, Pushed = 0.0, Helped = 0.0 };
		s.List.push(f);
		this.placeSituations(f);
		::Contacts.Chronicle.add({ K = "custom", A = _a.UID, B = _b.UID, T = this.title(f, false) + " has begun: " + _why + "." });
		local kind = def.Name.tolower();
		::Contacts.Manager.remember(_a, "Started " + ::Contacts.UI.article(kind) + " " + kind + " with " + ::Contacts.Manager.shownName(_b), 0.0);
		::Contacts.Manager.remember(_b, "Started " + ::Contacts.UI.article(kind) + " " + kind + " with " + ::Contacts.Manager.shownName(_a), 0.0);
		::Contacts.Debug.log("Feud started: " + this.title(f) + " (" + _why + ")");
		if (_a.Known || _b.Known)
			::Contacts.Letters.post("feud", _a.Known ? _a.UID : _b.UID, { FeudID = f.ID, Why = _why });
		return f;
	}

	// Both home towns show the feud for its remaining days. Called at the start and every day (review fix: a
	// situation added with no days was deleted by vanilla's updateSituations within seconds; this also restores
	// the marker in saves made before the fix). Refreshes in place, never stacks a second copy.
	function placeSituations( _f )
	{
		local m = ::Contacts.Manager;
		local t = this.title(_f);
		local days = ::Math.max(1, _f.EndDay - this.today() + 1);
		foreach (uid in [_f.A, _f.B])
		{
			local home = ::Contacts.Life.getHome(m.getContact(uid));
			if (home == null)
				continue;
			local found = null;
			foreach (sit in home.getSituations())
			{
				if (sit.getID() == "situation.contacts_feud" && sit.getFeudID() == _f.ID)
				{
					found = sit;
					break;
				}
			}
			if (found != null)
			{
				found.setFeud(_f.ID, t);   // sweep 3: a side met since then is named now
				found.setValidForDays(days);
				continue;
			}
			local sit = ::new("scripts/entity/world/settlements/situations/contacts_feud_situation");
			sit.setFeud(_f.ID, t);
			home.addSituation(sit, days);
		}
	}

	function removeSituations( _f )
	{
		foreach (s in ::World.EntityManager.getSettlements())
		{
			foreach (sit in clone s.getSituations())
			{
				if (sit.getID() == "situation.contacts_feud" && sit.getFeudID() == _f.ID)
					s.removeSituationByInstance(sit.getInstanceID());
			}
		}
	}

	// A contract for one side (or against one side) moves the score.
	function onContract( _patronUID, _targetUID, _outcome )
	{
		local f = this.feudOf(_patronUID);
		if (f != null)
		{
			local side = this.sideOf(f, _patronUID);
			local push = _outcome == "success" ? this.Cfg.PushSuccess : (_outcome == "poor" ? this.Cfg.PushPoor : (_outcome == "fail" || _outcome == "cancel" ? this.Cfg.PushFail : 0.0));
			this.push(f, side * push, side);
		}
		if (_targetUID != -1 && _outcome == "success")
		{
			local g = this.feudOf(_targetUID);
			if (g != null)
			{
				local side = -this.sideOf(g, _targetUID);   // working against B helps A
				this.push(g, side * this.Cfg.PushTarget, side);
			}
		}
	}

	function push( _f, _delta, _side )
	{
		if (_delta == 0.0)
			return;
		_f.Score = ::Math.maxf(-100.0, ::Math.minf(100.0, _f.Score + _delta));
		// Your side is the one your successful work helped most (decided after bug sweep 2: the first job touched,
		// even a failed one, used to decide it). Helped sums only the pushes that helped someone, toward A positive;
		// failures move the score but never pick a side.
		if (!("Helped" in _f))
			_f.Helped <- _f.PlayerSide * 1.0;   // feuds from older saves keep the side they had, lightly
		if (_side != 0 && _delta * _side > 0)
			_f.Helped += _delta;
		_f.PlayerSide = _f.Helped > 0.0 ? 1 : (_f.Helped < 0.0 ? -1 : 0);
		_f.Pushed += _delta;
		::Contacts.Debug.log(format("Feud %d pushed %+.0f (score %.0f)", _f.ID, _delta, _f.Score));
		if (_f.Score >= 100.0 || _f.Score <= -100.0)
			this.resolve(_f);
	}

	function onNewDay( _day )
	{
		local m = ::Contacts.Manager;
		foreach (f in clone this.active())
		{
			local a = m.getContact(f.A);
			local b = m.getContact(f.B);
			if (a == null || b == null)
			{
				this.end(f, a == null ? -1 : 1, "with one side gone");
				continue;
			}
			// World drift: the stronger side slowly wins (P-5), with a little luck.
			f.Score = ::Math.maxf(-100.0, ::Math.minf(100.0, f.Score + (a.Influence - b.Influence) / 20.0 + ::Math.rand(-3, 3)));
			if (f.Score >= 100.0 || f.Score <= -100.0 || _day >= f.EndDay)
				this.resolve(f);
			else
				this.placeSituations(f);
		}
		this.fallbackStart();
		this.expireGrievances(_day);
		this.sponsorTick(_day);
	}

	function resolve( _f )
	{
		local winner = _f.Score >= 20.0 ? 1 : (_f.Score <= -20.0 ? -1 : 0);
		this.end(_f, winner, winner == 0 ? "a stalemate" : "");
	}

	function end( _f, _winner, _why )
	{
		local m = ::Contacts.Manager;
		local s = this.st();
		s.List.remove(s.List.find(_f));
		this.removeSituations(_f);
		// Review (soak): the quarrel is spent. The pair's link cools to at least CoolTo and they won't feud again for
		// a while; before, the same two restarted a trade dispute at the next ambush.
		s.Ended[this.pairKey(_f.A, _f.B)] <- this.today();
		::Contacts.Manager.trimTable(s.Ended, 60);
		local lk = ::Contacts.Manager.linkKey(_f.A, _f.B);
		if ((lk in ::Contacts.Manager.State.Links) && ::Contacts.Manager.State.Links[lk].Score < this.Cfg.CoolTo)
			::Contacts.Manager.State.Links[lk].Score = this.Cfg.CoolTo;
		local def = this.Cfg.Types[_f.Type];
		local a = m.getContact(_f.A);
		local b = m.getContact(_f.B);
		if (_winner == 0 || a == null || b == null)
		{
			::Contacts.Chronicle.add({ K = "custom", A = _f.A, B = _f.B, T = this.title(_f, false) + " ended " + (_why == "" || _why == "a stalemate" ? "in a stalemate" : _why) + "." });
			return;
		}
		local w = _winner > 0 ? a : b;
		local l = _winner > 0 ? b : a;
		m.addInfluence(w.UID, def.Influence, "won the " + def.Name.tolower(), false);
		m.addInfluence(l.UID, -def.Influence, "lost the " + def.Name.tolower(), false);
		local cfg = this.Cfg;
		local outerReport = m.Report;   // nest-safe: another report may be open (bug sweep)
		m.Report = [];
		if (_f.PlayerSide == _winner)
		{
			m.addFavor(w.UID, cfg.WinFavor, "you helped them win", true);
			m.remember(w, "You helped them win the " + def.Name.tolower() + " against " + m.shownName(l), cfg.WinFavor);
			m.addFavor(l.UID, cfg.OpposedFavor, "you opposed them", false);
			m.remember(l, "You helped " + m.shownName(w) + " beat them", cfg.OpposedFavor);
		}
		else if (_f.PlayerSide == -_winner)
		{
			m.addFavor(l.UID, cfg.LoseFavor, "the side you backed lost", false);
		}
		local report = m.Report;
		m.Report = outerReport;
		if (_f.PlayerSide != 0 && report.len() != 0)
			::Contacts.UI.queueNews({ Title = "The Feud Is Over", Text = format("%s has won the %s against %s. Everyone remembers which side your company took.", m.shownName(w, true), def.Name.tolower(), m.shownName(l)),
				Characters = [w, l].filter(@(_i, _x) m.nameable(_x)).map(@(_x) _x.UID), List = [], Changes = report }, false);
		// Type extras
		if (_f.Type == "blood" && l.Archetype == "lord" && !l.IsExtra && ::Math.rand(1, 100) <= cfg.BloodDeathChance)
			::Contacts.Life.queueDeath(l.UID, "was killed in the " + def.Name.tolower() + " with " + w.Name);
		if (_f.Type == "intrigue" && _f.PlayerSide == _winner)
		{
			foreach (t in l.Traits)
				t.Known = true;
			m.revealLinks(l.UID);
		}
		if (_f.Type == "border" && _f.PlayerSide == _winner)
		{
			local fw = ::World.FactionManager.getFaction(w.FactionID);
			if (fw != null)
				fw.addPlayerRelation(5.0, "Helped them in the border war");
		}
		::Contacts.Chronicle.add({ K = "custom", A = w.UID, B = l.UID, T = w.Name + " won the " + def.Name.tolower() + " against " + l.Name + "." });
		::Contacts.Debug.log("Feud ended: " + w.Name + " beat " + l.Name + " (" + def.Name + ")");
	}

	// Feuds start from play; this fallback keeps the world from going quiet (P-5's daily roll, much rarer).
	function fallbackStart()
	{
		if (this.active().len() >= this.Cfg.MaxActive || ::Math.rand(1, 100) > this.Cfg.FallbackChance)
			return;
		local m = ::Contacts.Manager;
		local pairs = [];
		foreach (k, l in m.State.Links)
		{
			if (l.Score <= this.Cfg.RivalScore)
				pairs.push(l);
		}
		if (pairs.len() == 0)
			return;
		local l = pairs[::Math.rand(0, pairs.len() - 1)];
		this.startFromLink(m.getContact(l.A), m.getContact(l.B), "old rivalry boiled over");
	}

	// The right kind of feud for two people.
	// Review fix: trade disputes could never start, because the only links between trade towns are friendly (+30
	// trade partners) and nothing lowered them. Now each ambush on a town's trade road sours one of its guildmasters
	// or elders on a trade partner elsewhere ("their roads, their fault"); at RivalScore the dispute starts.
	function onTradeAmbush( _s, _residents, _repeat )
	{
		if (_repeat)
			return;   // a renewal is the same trouble: only a new ambush sours anyone (soak: renewals made disputes constant)
		local m = ::Contacts.Manager;
		local pairs = [];
		foreach (c in _residents)
		{
			if (c.Archetype != "guildmaster" && c.Archetype != "elder")
				continue;
			foreach (l in m.getLinksOf(c.UID))
			{
				local o = m.getContact(m.otherEnd(l, c.UID));
				if (o != null && o.HomeID != c.HomeID && (o.Archetype == "guildmaster" || o.Archetype == "elder"))
					pairs.push({ C = c, O = o, L = l });
			}
		}
		if (pairs.len() == 0)
			return;
		local p = pairs[::Math.rand(0, pairs.len() - 1)];
		local before = p.L.Score;
		if (before > this.Cfg.RivalScore)
			p.L.Score = ::Math.max(-100, before - this.Cfg.TradeSour);
		::Contacts.Debug.log(format("Trade road ambushed: %s blames %s (link %d -> %d)", p.C.Name, p.O.Name, before.tointeger(), p.L.Score.tointeger()));
		if (p.L.Score <= this.Cfg.RivalScore)
			this.start("trade", p.C, p.O, "the trade road to " + _s.getName() + " was ambushed once too often");
	}

	function startFromLink( _a, _b, _why )
	{
		if (_a == null || _b == null)
			return null;
		local fm = ::World.FactionManager;
		if (_a.Archetype == "lord" && _b.Archetype == "lord" && _a.FactionID != _b.FactionID && !fm.isAllied(_a.FactionID, _b.FactionID))
			return this.start("blood", _a, _b, _why);
		if ((_a.Archetype == "guildmaster" || _a.Archetype == "elder") && (_b.Archetype == "guildmaster" || _b.Archetype == "elder") && _a.HomeID != _b.HomeID)
			return this.start("trade", _a, _b, _why);
		if (_a.Influence >= 40.0 && _b.Influence >= 40.0)
			return this.start("intrigue", _a, _b, _why);
		return null;
	}

	// Called when a link changes (contracts against a contact's rival, schemes): crossing -80 starts a feud.
	function onLinkChanged( _a, _b, _before, _after )
	{
		if (_before > -80 && _after <= -80)
			this.startFromLink(::Contacts.Manager.getContact(_a), ::Contacts.Manager.getContact(_b), "a rivalry turned to open hostility");
	}

	// Civil war (council #9, P-5 Border War): two non-allied houses that share a border go to war.
	function onCrisis( _type )
	{
		if (_type != ::Const.World.GreaterEvilType.CivilWar)
			return;
		local m = ::Contacts.Manager;
		local fm = ::World.FactionManager;
		local houses = fm.getFactionsOfType(::Const.FactionType.NobleHouse);
		foreach (i, h1 in houses)
		{
			foreach (j, h2 in houses)
			{
				if (j <= i || fm.isAllied(h1.getID(), h2.getID()))
					continue;
				local a = this.topLord(h1.getID());
				local b = this.topLord(h2.getID());
				if (a != null && b != null && this.start("border", a, b, "the civil war set their lands against each other") != null)
					return;
			}
		}
	}

	function topLord( _fid )
	{
		local best = null;
		foreach (c in ::Contacts.Manager.contactsWhere(@(_c) _c.FactionID == _fid && _c.Archetype == "lord"))
		{
			if (best == null || c.Influence > best.Influence)
				best = c;
		}
		return best;
	}

	// ---------------------------------------------------------------- raids with a culprit (#12)
	function onRaid( _s, _raider )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || ::MSU.isNull(_s) || ::MSU.isNull(_raider))
			return;
		local fid = _raider.getFaction();
		local f = ::World.FactionManager.getFaction(fid);
		if (f == null)
			return;
		local sid = _s.getID();
		local g = this.st().Grievances;
		local key = "s" + sid;
		if (!(key in g))
			g[key] <- [];
		local owner = ::Contacts.Battle.ownerOf(_raider);
		g[key].push({ By = fid, Owner = owner == null ? -1 : owner.UID, Day = this.today() });
		while (g[key].len() > 2)
			g[key].remove(0);
		local fname = ::Contacts.UI.plainText(f.getName());
		local kind = m.kindOf(f);
		local house = kind == ::Const.FactionType.NobleHouse || kind == ::Const.FactionType.OrientalCityState;
		::Contacts.Chronicle.add({ K = "custom", S = sid, T = fname + (house ? "'s men raided " : " raided ") + _s.getName() + "." });   // not "Orcs's men"
		::Contacts.Debug.log("Raid: " + fname + " raided " + _s.getName());
		// The town's most influential elder wants reprisal.
		local elder = null;
		foreach (c in m.contactsWhere(@(_c) _c.HomeID == sid && (_c.Archetype == "elder" || _c.Archetype == "castellan")))
		{
			if (elder == null || c.Influence > elder.Influence)
				elder = c;
		}
		if (elder == null)
			return;
		if (!::Contacts.Life.hasWant(elder))
		{
			elder.Want <- { Type = "avenge", Target = fid, Crowns = 0, ExpiresDay = this.today() + this.Cfg.AvengeDays, FactionName = fname };
			::Contacts.Letters.onWantRolled(elder);
		}
		// A second raid by the same house within 60 days: they now hate that house (the trait is earned in play).
		local count = 0;
		foreach (gr in g[key])
			count += (gr.By == fid && this.today() - gr.Day <= this.Cfg.GrievanceDays) ? 1 : 0;
		if (count >= 2 && f.getType() == ::Const.FactionType.NobleHouse && fid != elder.FactionID)
		{
			local has = false;
			foreach (t in elder.Traits)
				has = has || t.ID == "hates_house";
			if (!has)
			{
				elder.Traits.push({ ID = "hates_house", Known = elder.Known, Param = fid });
				if (elder.Known)   // a hidden trait isn't spelled out in a memory (sweep 4)
					m.remember(elder, "Swore never to forgive " + fname + " for the raids", 0.0);
				::Contacts.Debug.log("Grievance: " + elder.Name + " now hates " + fname);
			}
		}
		// A raid by a house whose lord is the town liege's enemy (-60): a blood feud.
		if (owner != null && owner.Archetype == "lord")
		{
			foreach (l in m.getLinksOf(owner.UID))
			{
				local other = m.getContact(m.otherEnd(l, owner.UID));
				if (other != null && other.Archetype == "lord" && l.Score <= this.Cfg.RivalScore && _s.getOwner() != null && other.FactionID == _s.getOwner().getID())
				{
					this.start("blood", other, owner, owner.Name + "'s men raided " + _s.getName());
					break;
				}
			}
		}
	}

	// The avenge want: met when the company beats that faction's men (Battle.resolve).
	function onEnemiesBeaten( _factionID )
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (::Contacts.Life.hasWant(c) && c.Want.Type == "avenge" && c.Want.Target == _factionID)
				::Contacts.Life.fulfillWant(c, "you made " + c.Want.FactionName + " pay for the raid");
		}
	}

	function expireGrievances( _day )
	{
		local g = this.st().Grievances;
		local days = this.Cfg.GrievanceDays;
		foreach (k, list in clone g)
		{
			local keep = list.filter(@(_i, _x) _day - _x.Day <= days);
			if (keep.len() == 0)
				delete g[k];
			else
				g[k] = keep;
		}
	}

	// ---------------------------------------------------------------- AI battles (PD, #9)
	// combat_manager.update: remember who is fighting; when a combat disappears, the survivors won.
	// The player joined (vanilla aborted the AI fight): it's scored by Battle.resolve, not again as an AI battle
	// (bug sweep: the watcher used to count it twice once the world unpaused).
	function forgetPlayerBattle( _snap )
	{
		if (_snap == null)
			return;
		local ids = {};
		foreach (e in _snap.Parties)
			ids[e.ID] <- true;
		this.Watch = this.Watch.filter(function( _i, _w ) {
			foreach (p in _w.Parties)
				if (p.ID in ids) return false;   // by the stored ID: a beaten party's Ref may be gone
			return true;
		});
	}

	// Bug sweep 2: vanilla (and Reforged's tickCombat) take a beaten party out of the combat the moment its last man
	// falls, a tick before the combat itself ends. Rebuilding the watch from scratch every update lost the loser, so
	// no AI battle was ever scored. Entries now persist while their combat runs: new parties are added, and a party
	// that drops out of a running combat is marked Lost (parties only leave a combat when their troops are gone).
	function afterCombatUpdate( _combats )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return;
		local nowIDs = {};
		foreach (c in _combats)
			nowIDs[c.ID] <- true;
		local prev = {};
		foreach (w in this.Watch)
		{
			if (!(w.ID in nowIDs))
			{
				if (w.Seen > 1)
					::Contacts.safeCall("ai battle", @() ::Contacts.Feuds.resolveAIBattle(w));
			}
			else
				prev[w.ID] <- w;
		}
		local watch = [];
		foreach (c in _combats)
		{
			local w = c.ID in prev ? prev[c.ID] : { ID = c.ID, Parties = [], Seen = 0 };
			local here = {};
			foreach (fid, list in c.Factions)
			{
				if (list == null)
					continue;
				foreach (p in list)
				{
					if (::MSU.isNull(p))
						continue;
					local id = p.getID();
					here[id] <- true;
					local known = false;
					foreach (e in w.Parties)
						known = known || e.ID == id;
					if (!known)
					{
						local o = ::Contacts.Battle.ownerOf(p);
						w.Parties.push({ ID = id, Ref = p, Faction = p.getFaction(), Owner = o == null ? -1 : o.UID, Name = ::Contacts.UI.plainText(p.getName()), Lost = false });
					}
				}
			}
			foreach (e in w.Parties)
			{
				if (!e.Lost && !(e.ID in here))
					e.Lost = true;   // gone from a combat that's still running: beaten
			}
			w.Seen = ::Math.max(w.Seen, w.Parties.len());
			watch.push(w);
		}
		this.Watch = watch;
	}

	// The survivors beat the parties that fell, if they were on opposite sides. Each owner is credited once per
	// beaten party, each loser charged once, and a feud between two owners moves once (bug sweep 2: allies who fell
	// beside the winners counted as beaten, and every winning party scored again).
	function resolveAIBattle( _w )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		local alive = [];
		local dead = [];
		foreach (p in _w.Parties)
		{
			local lost = ("Lost" in p) && p.Lost;
			if (!lost && !::MSU.isNull(p.Ref) && p.Ref.isAlive())
				alive.push(p);
			else
				dead.push(p);
		}
		if (alive.len() == 0 || dead.len() == 0)
			return;
		local done = {};
		foreach (ls in dead)
		{
			local charged = false;
			foreach (wn in alive)
			{
				if (wn.Owner == -1 || ls.Faction == wn.Faction || ::World.FactionManager.isAllied(wn.Faction, ls.Faction))
					continue;
				local key = wn.Owner + ":" + ls.ID;   // per beaten party (sweep 3: two "Brigands" bands counted once)
				if (key in done)
					continue;
				done[key] <- true;
				if (::Contacts.Battle.isWild(ls.Faction))
					m.addInfluence(wn.Owner, cfg.BeatOutlaws, "their men beat " + ls.Name, false);
				else if (ls.Owner != -1 && ls.Owner != wn.Owner)
				{
					m.addInfluence(wn.Owner, cfg.HouseWin, "their men beat " + ls.Name, false);
					if (!charged)
						m.addInfluence(ls.Owner, cfg.HouseLoss, "their men were beaten", false);
					charged = true;
					// A live feud between the two owners moves with the battle, once.
					local f = this.feudOf(wn.Owner);
					local fk = "feud" + (f == null ? -1 : f.ID);
					if (f != null && (f.A == ls.Owner || f.B == ls.Owner) && !(fk in done))
					{
						done[fk] <- true;
						f.Score = ::Math.maxf(-100.0, ::Math.minf(100.0, f.Score + 10.0 * this.sideOf(f, wn.Owner)));
						::Contacts.Debug.log("Feud " + f.ID + " moved by an AI battle");
					}
				}
			}
		}
	}

	// ---------------------------------------------------------------- sponsored situations (#20, PJ)
	function sponsorTick( _day )
	{
		local m = ::Contacts.Manager;
		local s = this.st();
		s.SponsorDays = s.SponsorDays.filter(@(_i, _d) _day - _d < 7);
		if (s.SponsorDays.len() >= this.Cfg.SponsorPerWeek)
			return;
		foreach (c in m.State.Contacts)
		{
			if (!(c.Archetype in this.Cfg.Sponsors) || c.Influence - c.InfluenceBase < this.Cfg.SponsorSway)
				continue;
			local chance = this.Cfg.SponsorChance;
			foreach (t in c.Traits)
				if (t.ID == "influential") chance = (chance * 1.5).tointeger();
			if (::Math.rand(1, 100) > chance)
				continue;
			if (this.sponsor(c))
			{
				s.SponsorDays.push(_day);
				return;
			}
		}
	}

	function sponsor( _c )
	{
		local m = ::Contacts.Manager;
		local home = ::Contacts.Life.getHome(_c);
		if (home == null || !home.isAlive())
			return false;
		local sits = home.getSituations().filter(@(_i, _s) _s.getID().find("situation.contacts_") != 0);   // the mod's own don't count
		if (sits.len() > 1)
			return false;
		foreach (sit in sits)
		{
			if (this.Cfg.SponsorBlock.find(sit.getID()) != null)
				return false;
		}
		local player = ::World.State.getPlayer();
		if (player != null && player.getTile().getDistanceTo(home.getTile()) <= 10)
			return false;
		local options = this.Cfg.Sponsors[_c.Archetype];
		local pick = options[::Math.rand(0, options.len() - 1)];
		// War or crisis only (bug sweep 2: the type is Random, not None, between crises, so this never blocked).
		if (pick[0] == "mustering_troops" && !::World.FactionManager.isGreaterEvil())
			return false;   // only in war or crisis
		local sit = ::new("scripts/entity/world/settlements/situations/" + pick[0] + "_situation");
		// Well Supplied and Safe Roads strip a contract-bound ambush when added (vanilla onAdded): leave those towns be.
		if (pick[0] == "well_supplied" || pick[0] == "safe_roads")
		{
			foreach (s in sits)
				if (s.getID() == "situation.ambushed_trade_routes" && s.getValidUntil() == 0)
					return false;
		}
		this.Sponsoring = _c.UID;
		local id = -1;
		try
		{
			// Review fix: those two have no default days and vanished within seconds; vanilla contracts give 3 and 2.
			id = home.addSituation(sit, sit.getDefaultDays() > 0 ? 0 : this.Cfg.SponsorDays);
		}
		catch (e)
		{
			this.Sponsoring = -1;
			throw e;
		}
		this.Sponsoring = -1;
		local cost = pick[1];
		m.addInfluence(_c.UID, -cost, "paid for " + ::Contacts.Contracts.getM(sit, "Name", pick[0]), false, false);   // a spend: the usual level rises 40% of it (D63)
		local cap = ::Contacts.Archetypes[_c.Archetype].BaseInfluence + 25.0;
		_c.InfluenceBase = ::Math.maxf(_c.InfluenceBase, ::Math.minf(cap, _c.InfluenceBase + cost * 0.4));   // never lowers it
		local sp = this.st().Sponsored;
		sp["s" + home.getID() + ":" + id] <- _c.UID;
		this.pruneSponsored(sp);
		::Contacts.Manager.trimTable(sp, 40);   // a last resort: values are UIDs, so it drops an arbitrary entry
		local label = ::Contacts.Contracts.getM(sit, "Name", pick[0]);
		::Contacts.Chronicle.add({ K = "custom", A = _c.UID, S = home.getID(), T = ::Contacts.UI.plainText(label) + " in " + home.getName() + ", paid for by " + _c.Name + "." });
		::Contacts.Debug.log("Sponsored: " + _c.Name + " paid for " + label + " in " + home.getName());
		return true;
	}

	// Forget the ones whose situation has ended (bug sweep: the cap dropped live entries while ended ones stayed).
	function pruneSponsored( _sp )
	{
		local gone = [];
		foreach (k, uid in _sp)
		{
			local parts = split(k.slice(1), ":");
			local town = parts.len() == 2 ? ::World.getEntityByID(parts[0].tointeger()) : null;
			local live = false;
			if (!::MSU.isNull(town))
				foreach (s in town.getSituations()) live = live || ("" + s.getInstanceID()) == parts[1];
			if (!live)
				gone.push(k);
		}
		foreach (k in gone)
			delete _sp[k];
	}

	// The situation's tooltip says who arranged it.
	function sponsorOf( _sit )
	{
		if (::Contacts.Manager.State == null)
			return null;
		foreach (k, uid in this.st().Sponsored)
		{
			if (split(k, ":").top() == "" + _sit.getInstanceID())
				return ::Contacts.Manager.getContact(uid);
		}
		return null;
	}
};
