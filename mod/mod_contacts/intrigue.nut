// M4 pass 3c, "rivals and successions": a rival company (council #16), named hunters and warrants (#15), schemes
// between rivals (#21), and rise, fall and contested succession (#24).

::Contacts.Intrigue <- {
	Cfg = {
		// #16
		RivalTakesWant = 35,          // % an expired want went to the rival company (balance pass: 50% / -3 made Favor sag)
		RivalWantFavor = -2.0,
		// #15
		WarrantBase = 400, WarrantPerInfluence = 10,
		StrikeStrength = [90, 110, 130],
		HonorableChance = 25,          // % of champions who never take a bribe
		ChampionLapseDays = 30,
		ChampionFallInfluence = -5.0,
		ChampionTroops = ["HedgeKnight", "Swordmaster", "MasterArcher"],
		ChampionNames = ["Old Mother Hagen", "Gerhold the Hound", "Bertolf Ironjaw", "Wendel Two-Knives", "Ulla the Quiet",
			"Ragnar Coin-Eater", "Sigrun the Patient", "Black Haldor", "Konrad Ninefingers", "Ilse of the Gallows"],
		// #21
		SchemeChancePerDay = 5,        // % a day that someone starts a scheme (at most 4 at once); about 15 in 200 days
		SchemeMinInfluence = 30.0,
		SchemeLink = -20,
		SchemeCooldown = 20,
		SchemeFuseDays = 5,            // the council said 3; 5 gives you time to hear of it
		WarnFavor = 6.0, WarnLeakFavor = -6.0,
		AbetFavor = 6.0, AbetLeakFavor = -8.0, AbetCrowns = 150,
		SchemeCost = 4.0, SchemeHit = -6.0, SchemeHitLink = -5, SchemeExposed = -3.0, SchemeExposedLink = -10,
		LethalChance = 15,
		// #24
		RiseInfluence = 85.0, RiseDays = 20, RiseSuccesses = 2,
		FallInfluence = 5.0, FallDays = 15,
		Titles = ["Baron", "Count", "Duke"],
		ContestDays = 10, ContestShare = 0.6, BackFavor = 10.0
	},

	function today()
	{
		return ::World.getTime().Days;
	}

	function st()
	{
		local s = ::Contacts.Manager.State;
		if (!("Intrigue" in s) || s.Intrigue == null)
			s.Intrigue <- { Rivals = [], Schemes = [], NextScheme = 1, Contests = [] };
		return s.Intrigue;
	}

	// ---------------------------------------------------------------- the rival company (#16)
	function rival()
	{
		local s = this.st();
		if (s.Rivals.len() == 0)
		{
			local names = ::Const.Strings.MercenaryCompanyNames;
			s.Rivals.push({ Name = names[::Math.rand(0, names.len() - 1)], Ties = {} });
		}
		// Hardened's company names are templates ("%randomname%'s Fellowship"); this also mends one already saved raw.
		if (s.Rivals[0].Name.find("%randomname%") != null)
		{
			local people = ::Const.Strings.CharacterNames;
			s.Rivals[0].Name = ::MSU.String.replace(s.Rivals[0].Name, "%randomname%", people[::Math.rand(0, people.len() - 1)]);
		}
		return s.Rivals[0];
	}

	// A company's name in a sentence: "the Iron Crows", but "Ulf's Fellowship".
	function company( _name, _starts = false )
	{
		if (_name.find("%randomname%") != null)
			_name = this.rival().Name;   // a warrant written before the name was filled in
		if (_name.find("'s ") != null)
			return _name;
		return (_starts ? "The " : "the ") + _name;
	}

	function tieRival( _uid, _delta )
	{
		local r = this.rival();
		local k = "c" + _uid;
		r.Ties[k] <- ::Math.max(-100, ::Math.min(100, (k in r.Ties ? r.Ties[k] : 0) + _delta));
	}

	function rivalTie( _uid )
	{
		local r = this.rival();
		local k = "c" + _uid;
		return k in r.Ties ? r.Ties[k] : 0;
	}

	// An expired want: sometimes the rival company did it for them.
	function onWantExpired( _c )
	{
		if (::Math.rand(1, 100) > this.Cfg.RivalTakesWant)
			return false;
		local r = this.rival();
		::Contacts.Manager.addFavor(_c.UID, this.Cfg.RivalWantFavor, this.company(r.Name) + " did what you didn't", false);
		::Contacts.Manager.remember(_c, "Got what they needed from " + this.company(r.Name) + " instead", this.Cfg.RivalWantFavor);
		this.tieRival(_c.UID, 10);
		::Contacts.Chronicle.add({ K = "custom", A = _c.UID, T = this.company(r.Name, true) + " did what " + _c.Name + " had asked of you." });
		return true;
	}

	// ---------------------------------------------------------------- warrants and named hunters (#15)
	function makeWarrant( _c )
	{
		if (!::Contacts.Life.hasBounty(_c))
			return;
		local b = _c.Bounty;
		if ("Value" in b)
			return;
		local cfg = this.Cfg;
		// The same champion keeps coming until you cut them down; each strike is heavier (kept on the contact).
		if (!("Champion" in _c) || _c.Champion == null)
			_c.Champion <- { Name = cfg.ChampionNames[::Math.rand(0, cfg.ChampionNames.len() - 1)], Troop = cfg.ChampionTroops[::Math.rand(0, cfg.ChampionTroops.len() - 1)],
				Honorable = ::Math.rand(1, 100) <= cfg.HonorableChance, Strikes = 0 };
		b.Value <- ((cfg.WarrantBase + cfg.WarrantPerInfluence * _c.Influence) / 50.0).tointeger() * 50;
		b.Hunter <- _c.Champion.Name;
		b.Troop <- _c.Champion.Troop;
		b.Strikes <- _c.Champion.Strikes;
		b.Honorable <- _c.Champion.Honorable;
		// A contact close to the rival company hires them.
		b.Company <- this.rivalTie(_c.UID) >= 20 ? this.rival().Name : "";
		::Contacts.Debug.log(format("Warrant: %s, %d crowns, carried by %s%s", _c.Name, b.Value, b.Hunter, b.Honorable ? " (honorable)" : ""));
	}

	function warrantText( _c )
	{
		if (!::Contacts.Life.hasBounty(_c) || !("Value" in _c.Bounty))
			return null;
		local b = _c.Bounty;
		return format("Has sworn a warrant on your head: %d crowns, carried by %s%s%s.", b.Value, b.Hunter,
			b.Company != "" ? " of " + this.company(b.Company) : "", b.Strikes > 0 ? format(" (strike %d)", b.Strikes + 1) : "");
	}

	// The hunters' party: heavier each strike, led by the named champion. _w: the warrant snapshot from the dialog.
	function huntersStrength( _w )
	{
		local s = _w != null && ("Strikes" in _w) ? this.Cfg.StrikeStrength[::Math.min(2, _w.Strikes)] : 100;
		// A thief, killer on the run or manhunter in the company knows how hunters work: -15%.
		foreach (bro in ::World.getPlayerRoster().getAll())
		{
			local bg = bro.getBackground();
			if (bg != null && ["background.thief", "background.killer_on_the_run", "background.manhunter"].find(bg.getID()) != null)
				return s * 0.85;
		}
		return s;
	}

	// Called when the hunters' dialog shows (before the bounty is spent): what the fight will be.
	function snapshot( _c )
	{
		if (_c == null || !::Contacts.Life.hasBounty(_c) || !("Hunter" in _c.Bounty))
			return null;
		local b = _c.Bounty;
		if ("Champion" in _c && _c.Champion != null)
			_c.Champion.Strikes++;
		return { Hunter = b.Hunter, Troop = b.Troop, Strikes = b.Strikes, Value = b.Value, Honorable = b.Honorable, Company = b.Company };
	}

	function addChampion( _entities, _w )
	{
		if (_w == null)
			return;
		local unit = clone ::Const.World.Spawn.Troops[_w.Troop];
		unit.Faction <- ::Const.Faction.Enemy;
		unit.Name <- _w.Hunter;
		_entities.push(unit);
	}

	// The champion fell (the hunters were beaten): the warrant lapses for a while and the holder loses face.
	function onHuntersBeaten( _uid )
	{
		local c = ::Contacts.Manager.getContact(_uid);
		if (c == null)
			return;
		c.HunterCooldownUntil <- this.today() + this.Cfg.ChampionLapseDays;
		c.Champion <- null;   // the champion fell; the next warrant brings someone new
		::Contacts.Manager.addInfluence(_uid, this.Cfg.ChampionFallInfluence, "their hunters were beaten", false);
		::Contacts.Chronicle.add({ K = "custom", A = _uid, T = "The hunters " + c.Name + " sent after your company were cut down." });
	}

	// ---------------------------------------------------------------- schemes (#21)
	function schemes()
	{
		return this.st().Schemes;
	}

	function schemeAgainst( _uid )
	{
		foreach (s in this.schemes())
			if (s.B == _uid) return s;
		return null;
	}

	function schemeBy( _uid )
	{
		foreach (s in this.schemes())
			if (s.A == _uid) return s;
		return null;
	}

	function maybeStartScheme( _day )
	{
		local st = this.st();
		if (st.Schemes.len() >= 4 || ::Math.rand(1, 100) > this.Cfg.SchemeChancePerDay)
			return;
		local m = ::Contacts.Manager;
		local options = [];
		foreach (k, l in m.State.Links)
		{
			if (l.Score > this.Cfg.SchemeLink)
				continue;
			foreach (pair in [[l.A, l.B], [l.B, l.A]])
			{
				local a = m.getContact(pair[0]);
				local b = m.getContact(pair[1]);
				if (a == null || b == null || a.Influence < this.Cfg.SchemeMinInfluence || m.getEntity(a) == null || m.getEntity(b) == null)
					continue;
				if (("SchemeDay" in a) && _day - a.SchemeDay < this.Cfg.SchemeCooldown)
					continue;
				if (this.schemeBy(a.UID) != null || this.schemeAgainst(b.UID) != null)
					continue;
				local w = 1;
				foreach (t in a.Traits)
					if (t.ID == "vindictive") w = 2;
				for (local i = 0; i < w; i++)
					options.push([a, b, l.Score]);
			}
		}
		if (options.len() == 0)
			return;
		local pick = options[::Math.rand(0, options.len() - 1)];
		local a = pick[0];
		local b = pick[1];
		a.SchemeDay <- _day;
		local lethal = !b.IsExtra && b.Influence <= 15.0 && pick[2] <= -60;
		local s = { ID = st.NextScheme++, A = a.UID, B = b.UID, FuseDay = _day + this.Cfg.SchemeFuseDays, Warned = false, Abetted = false, Lethal = lethal, Heard = false };
		st.Schemes.push(s);
		::Contacts.Debug.log("Scheme: " + a.Name + " plots against " + b.Name + (lethal ? " (lethal)" : ""));
		// A known friend of the target may tip you off.
		if (b.Known || a.Known)
			this.leak(s, "letter");
	}

	// You hear of it: a letter from someone who'd want you to know, or a rumor in either town.
	function leak( _s, _how )
	{
		local m = ::Contacts.Manager;
		if (_how != "letter")
		{
			_s.Heard = true;
			return;
		}
		local informant = null;
		foreach (l in m.getLinksOf(_s.B))
		{
			local o = m.getContact(m.otherEnd(l, _s.B));
			if (o != null && o.Known && l.Score >= 20 && o.UID != _s.A)
				informant = o;
		}
		if (informant != null)
		{
			_s.Heard = true;   // only when someone actually tells you (bug sweep 2: every scheme near a known contact was "heard")
			::Contacts.Letters.post("scheme", informant.UID, { SchemeID = _s.ID }, true);   // urgent: useless after the fuse (bug sweep)
		}
	}

	function schemeText( _s )
	{
		local m = ::Contacts.Manager;
		local a = m.getContact(_s.A);
		local b = m.getContact(_s.B);
		if (a == null || b == null)
			return "";
		return format("%s is %s against %s (%s).", m.shownName(a, true), _s.Lethal ? "plotting something deadly" : "scheming", m.shownName(b), ::Contacts.UI.daysLeft(_s.FuseDay - this.today()));
	}

	function warn( _s )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		local a = m.getContact(_s.A);
		local b = m.getContact(_s.B);
		if (a == null || b == null)   // review fix: one side has died since; nothing to warn about
			return { Text = "By the time you raise it, the matter has settled itself: one of them is dead.", List = [] };
		_s.Warned = true;
		m.addFavor(b.UID, cfg.WarnFavor, "you warned them about " + m.shownName(a), false);
		m.remember(b, "You warned them that " + m.shownName(a) + " was scheming", cfg.WarnFavor);
		local res = { Text = m.nameable(a)
			? format("%s listens, very still. \"%s? I should have known.\" They thank you, and you can see them already making plans.", b.Name, a.Name)
			: format("%s listens, very still. \"I have an idea who that might be.\" They thank you, and you can see them already making plans.", b.Name), List = [] };
		res.List.push({ id = 10, icon = ::Contacts.UI.moodIcon(b.Favor), text = format("%s's Favor +%d", b.Name, cfg.WarnFavor.tointeger()) });
		if (::Math.rand(1, 2) == 1)
		{
			m.addFavor(a.UID, cfg.WarnLeakFavor, "you ruined their scheme", false);
			m.remember(a, "Learned you warned " + b.Name, cfg.WarnLeakFavor);
			res.List.push({ id = 11, icon = ::Contacts.Icons.Bounty, text = m.shownName(a, true) + " will hear who warned " + m.shownName(b) });
		}
		return res;
	}

	function abet( _s )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		local a = m.getContact(_s.A);
		local b = m.getContact(_s.B);
		if (a == null || b == null)
			return { Text = "By the time you raise it, the matter has settled itself: one of them is dead.", List = [] };
		_s.Abetted = true;
		m.addFavor(a.UID, cfg.AbetFavor, "you helped their scheme", false);
		m.remember(a, "You helped them against " + m.shownName(b), cfg.AbetFavor);
		::World.Assets.addMoney(cfg.AbetCrowns);
		local res = { Text = format("%s smiles thinly and slides a purse across the table. \"Then we understand each other. %s won't see it coming.\"", a.Name, m.nameable(b) ? b.Name : "They"), List = [] };
		res.List.push({ id = 10, icon = "ui/icons/asset_money.png", text = format("You receive [color=%s]%d[/color] crowns", ::Const.UI.Color.PositiveEventValue, cfg.AbetCrowns) });
		if (::Math.rand(1, 2) == 1)
		{
			m.addFavor(b.UID, cfg.AbetLeakFavor, "you helped " + a.Name + " against them", false);
			m.remember(b, "Learned you helped " + m.shownName(a) + " against them", cfg.AbetLeakFavor);
			res.List.push({ id = 11, icon = ::Contacts.Icons.Bounty, text = m.shownName(b, true) + " will hear whose side you took" });
		}
		return res;
	}

	function roll( _dice )
	{
		local sum = 0;
		for (local i = 0; i < _dice; i++)
			sum += ::Math.rand(1, 6);
		return sum;
	}

	function resolveScheme( _s )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		local a = m.getContact(_s.A);
		local b = m.getContact(_s.B);
		local st = this.st();
		st.Schemes.remove(st.Schemes.find(_s));
		if (a == null || b == null)
			return;
		local da = ((a.Influence + 9.0) / 10.0).tointeger() + (_s.Abetted ? 2 : 0);
		local db = ((b.Influence + 9.0) / 10.0).tointeger() + (_s.Warned ? 2 : 0);
		foreach (t in b.Traits)
			if (t.ID == "respected") db += 2;
		local ra = this.roll(da);
		local rb = this.roll(db);
		m.addInfluence(a.UID, -cfg.SchemeCost, "spent on a scheme", false, false);
		local k = m.linkKey(a.UID, b.UID);
		local link = k in m.State.Links ? m.State.Links[k] : null;
		local before = link == null ? 0 : link.Score;
		if (ra > rb)
		{
			m.addInfluence(b.UID, cfg.SchemeHit, a.Name + "'s scheme", false);
			if (link != null)
				link.Score = ::Math.max(-100, link.Score + cfg.SchemeHitLink);
			local died = false;
			if (_s.Lethal && !_s.Warned && ::Contacts.Contracts.countOpenFor(b.UID) == 0 && ::Math.rand(1, 100) <= cfg.LethalChance)
			{
				::Contacts.Life.queueDeath(b.UID, "died in a suspicious accident");
				died = true;
			}
			// The death itself comes tomorrow, with its own entry (sweep 3: this said "died" a day early, twice).
			::Contacts.Chronicle.add({ K = "custom", A = a.UID, B = b.UID, T = a.Name + "'s scheme against " + b.Name + " worked." });
		}
		else
		{
			m.addInfluence(a.UID, cfg.SchemeExposed, "their scheme was exposed", false);
			if (link != null)
				link.Score = ::Math.max(-100, link.Score + cfg.SchemeExposedLink);
			::Contacts.Chronicle.add({ K = "custom", A = a.UID, B = b.UID, T = a.Name + "'s scheme against " + b.Name + " came to light." });
		}
		::Contacts.Debug.log(format("Scheme resolved: %s (%d dice: %d) against %s (%d dice: %d)", a.Name, da, ra, b.Name, db, rb));
		if (link != null)
			::Contacts.Feuds.onLinkChanged(a.UID, b.UID, before, link.Score);
	}

	// ---------------------------------------------------------------- rise, fall and contested succession (#24)
	function checkRiseFall( _day )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		foreach (c in m.State.Contacts)
		{
			// Rise: a lord holding Influence 85+ for 20 days, with 2 of your successes for them.
			if (c.Archetype == "lord" && c.Influence >= cfg.RiseInfluence && ("Successes" in c) && c.Successes >= cfg.RiseSuccesses)
			{
				if (!("HighSince" in c) || c.HighSince == -1)
					c.HighSince <- _day;
				else if (_day - c.HighSince >= cfg.RiseDays)
				{
					c.HighSince = -1;
					this.raise(c);
				}
			}
			else if ("HighSince" in c)
				c.HighSince = -1;
			// Fall: Influence 5 or lower for 15 days.
			if (c.Influence <= cfg.FallInfluence)
			{
				if (!("LowSince" in c) || c.LowSince == -1)
					c.LowSince <- _day;
				else if (_day - c.LowSince == cfg.FallDays)
				{
					m.remember(c, "Lost everything that made them matter", 0.0);
					::Contacts.Chronicle.add({ K = "custom", A = c.UID, T = c.Name + " has fallen from grace. Few listen to them now." });
				}
			}
			else if ("LowSince" in c)
				c.LowSince = -1;
		}
	}

	function raise( _c )
	{
		local m = ::Contacts.Manager;
		local titles = this.Cfg.Titles;
		local cur = -1;
		foreach (i, t in titles)
			if (_c.Name.find(t + " ") == 0) cur = i;
		if (cur == -1 || cur >= titles.len() - 1)
			return;
		local next = titles[cur + 1];
		if (next == "Duke")
		{
			foreach (o in m.State.Contacts)
				if (o.FactionID == _c.FactionID && o.Name.find("Duke ") == 0) return;   // one duke per house
		}
		local old = _c.Name;
		_c.Name = next + _c.Name.slice(titles[cur].len());
		local e = m.getEntity(_c);
		if (e != null)
		{
			try { e.setName(_c.Name.slice(next.len() + 1)); e.setTitle(""); } catch (x) {}
			try { e.m.Name = _c.Name; } catch (x) {}
		}
		// A summons marker carries the name: rename it, or it outlives the summons (sweep 4).
		if (("Summons" in _c) && _c.Summons != null)
		{
			local town = ::World.getEntityByID(_c.Summons.Town);
			if (!::MSU.isNull(town))
				foreach (sit in town.getSituations())
					if (sit.getID() == "situation.contacts_summons" && ::Contacts.Contracts.getM(sit, "ContactName", "") == old) sit.setContact(_c);
		}
		// Their Patronage and Word situations carry the name too, in any town of the house, and Word stacks (sweep 5).
		foreach (town in ::World.EntityManager.getSettlements())
			foreach (sit in town.getSituations())
				if ((sit.getID() == "situation.contacts_patronage" || sit.getID() == "situation.contacts_recruits")
					&& ::Contacts.Contracts.getM(sit, "PatronUID", -1) == _c.UID)
				{
					sit.m.PatronName = _c.Name;
					sit.updateText();
				}
		_c.InfluenceBase = ::Math.minf(100.0, _c.InfluenceBase + 10.0);
		foreach (l in m.getLinksOf(_c.UID))
		{
			if (l.Score <= -20)
				m.addInfluence(m.otherEnd(l, _c.UID), -8.0, old + " was raised over them", false);
		}
		m.remember(_c, "Raised to " + next.tolower() + " by their liege", 0.0);
		::Contacts.Chronicle.add({ K = "custom", A = _c.UID, T = old + " has been raised to " + next.tolower() + ": " + _c.Name + "." });
		::Contacts.Letters.post("raised", _c.UID, { Old = old, Title = next }, true);
		::Contacts.Debug.log("Rise: " + old + " is now " + _c.Name);
	}

	// A lord died and their heir took over (D17): a strong kinsman may contest it.
	function onLordDied( _deadName, _deadInfluence, _heir, _deadUID )
	{
		local m = ::Contacts.Manager;
		if (_heir == null || _heir.Archetype != "lord")
			return;
		local claimant = null;
		foreach (o in m.contactsWhere(@(_o) _o.FactionID == _heir.FactionID && _o.Archetype == "lord" && _o.UID != _heir.UID))
		{
			if (o.Influence >= _deadInfluence * this.Cfg.ContestShare && (claimant == null || o.Influence > claimant.Influence))
				claimant = o;
		}
		if (claimant == null || m.getEntity(claimant) == null)
			return;
		local c = { Heir = _heir.UID, Claimant = claimant.UID, EndDay = this.today() + this.Cfg.ContestDays, Backed = -1, Seat = _deadName, Influence = _deadInfluence };
		this.st().Contests.push(c);
		::Contacts.Chronicle.add({ K = "custom", A = claimant.UID, B = _heir.UID, T = claimant.Name + " contests " + _heir.Name + "'s claim to " + _deadName + "'s seat." });
		if (claimant.Known)
			::Contacts.Letters.post("claim", claimant.UID, { Other = _heir.UID, Seat = _deadName, Until = c.EndDay }, true);
		if (_heir.Known)
			::Contacts.Letters.post("claim", _heir.UID, { Other = claimant.UID, Seat = _deadName, Until = c.EndDay }, true);
		::Contacts.Debug.log("Succession contested: " + claimant.Name + " against " + _heir.Name);
	}

	function contestOf( _uid )
	{
		foreach (c in this.st().Contests)
			if (c.Heir == _uid || c.Claimant == _uid) return c;
		return null;
	}

	function back( _contest, _uid )
	{
		local m = ::Contacts.Manager;
		_contest.Backed = _uid;
		local other = _contest.Heir == _uid ? _contest.Claimant : _contest.Heir;
		local a = m.getContact(_uid);
		local b = m.getContact(other);
		m.addFavor(_uid, this.Cfg.BackFavor, "you backed their claim", false);
		m.addFavor(other, -this.Cfg.BackFavor, "you backed their rival's claim", false);
		m.remember(a, "Backed their claim to " + _contest.Seat + "'s seat", this.Cfg.BackFavor);
		if (b != null)
			m.remember(b, "Backed " + a.Name + "'s claim against them", -this.Cfg.BackFavor);
		return { Text = format("%s clasps your hand. \"With your company behind me, the others will fall in line.\"", a.Name),
			List = [{ id = 10, icon = ::Contacts.UI.moodIcon(a.Favor), text = format("%s's Favor +%d; %s's Favor -%d", a.Name, this.Cfg.BackFavor.tointeger(), b == null ? "their rival" : b.Name, this.Cfg.BackFavor.tointeger()) }] };
	}

	function resolveContests( _day )
	{
		local m = ::Contacts.Manager;
		local st = this.st();
		foreach (c in clone st.Contests)
		{
			if (_day < c.EndDay)
				continue;
			st.Contests.remove(st.Contests.find(c));
			local h = m.getContact(c.Heir);
			local cl = m.getContact(c.Claimant);
			if (h == null || cl == null)
				continue;
			local winner = c.Backed != -1 ? m.getContact(c.Backed) : (h.Influence >= cl.Influence ? h : cl);
			if (winner == null)
				winner = h;
			local loser = winner.UID == h.UID ? cl : h;
			m.addInfluence(winner.UID, c.Influence * 0.5, "won the succession", false);
			local k = m.linkKey(winner.UID, loser.UID);
			if (k in m.State.Links)
				m.State.Links[k].Score = -60;
			else
				m.addLink(winner.UID, loser.UID, -60);
			::Contacts.Chronicle.add({ K = "custom", A = winner.UID, B = loser.UID, T = winner.Name + " won the contest for " + c.Seat + "'s seat. " + loser.Name + " will not forget it." });
			::Contacts.Debug.log("Succession: " + winner.Name + " beat " + loser.Name);
		}
	}

	// ---------------------------------------------------------------- daily
	function onNewDay( _day )
	{
		this.maybeStartScheme(_day);
		foreach (s in clone this.schemes())
		{
			if (_day >= s.FuseDay)
				this.resolveScheme(s);
		}
		this.checkRiseFall(_day);
		this.resolveContests(_day);
	}

	// A paid tavern rumor may give away a scheme brewing in or near this town (rumors.nut, "scheme").
	function rumorFor( _town )
	{
		return ::Contacts.Rumors.one("scheme", _town, true);
	}
};
