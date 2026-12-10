// M4 pass 2, slice 2c: news (plumbing PH; #7 letters, #10 chronicle and tavern talk,
// #11 witness bridge). The Chronicle keeps coded entries and writes their text when shown; letters ride vanilla's
// saved news (statistics_manager.addNews) and are read through a pool event (contacts_letter_event).

::Contacts.Chronicle <- {
	Max = 40,

	function today()
	{
		return ::World.getTime().Days;
	}

	function list()
	{
		local s = ::Contacts.Manager.State;
		if (!("Chronicle" in s) || s.Chronicle == null)
			s.Chronicle <- [];
		return s.Chronicle;
	}

	// _e: { K = kind, A = uid, B = uid, S = settlement ID, V = number, T = text, W = text }. Names are kept with the
	// entry, so it still reads after a contact dies.
	function add( _e )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return;
		local e = { D = this.today(), K = _e.K, A = -1, B = -1, AN = "", BN = "", AK = false, BK = false, AP = false, BP = false, S = -1, V = 0, T = "", W = "" };
		foreach (k, v in _e)
			e[k] <- v;
		foreach (pair in [["A", "AN", "AK", "AP"], ["B", "BN", "BK", "BP"]])
		{
			local c = e[pair[0]] == -1 ? null : m.getContact(e[pair[0]]);
			if (c != null)
			{
				if (e[pair[1]] == "")
					e[pair[1]] = c.Name;
				e[pair[2]] = c.Known;
				e[pair[3]] = m.isPublic(c);   // a public figure may be named even unmet
				if (e.S == -1 && c.HomeID != -1)
					e.S = c.HomeID;
			}
		}
		e.T = ::Contacts.UI.plainText(e.T);
		e.W = ::Contacts.UI.plainText(e.W);
		e.AN = ::Contacts.UI.plainText(e.AN);
		e.BN = ::Contacts.UI.plainText(e.BN);
		local l = this.list();
		l.push(e);
		// Over the cap: first what may never be named, then town news past the age taverns still tell it, then the
		// oldest (sweep 3: anything heard only in its own town was dropped the moment it was written).
		local newsDays = ::Contacts.Rumors.Cfg.NewsDays;
		while (l.len() > this.Max)
		{
			local drop = -1;
			foreach (i, x in l)
				if (drop == -1 && !this.namesOk(x)) drop = i;
			if (drop == -1)
				foreach (i, x in l)
					if (drop == -1 && !this.isVisible(x) && this.today() - x.D > newsDays) drop = i;
			l.remove(drop == -1 ? 0 : drop);
		}
		::Contacts.Debug.log("Chronicle: " + this.text(e));
	}

	function townName( _id )
	{
		local s = _id == -1 ? null : ::World.getEntityByID(_id);
		return ::MSU.isNull(s) ? "" : s.getName();
	}

	function text( _e )
	{
		local town = this.townName(_e.S);
		switch (_e.K)
		{
			case "death":
				return _e.AN + " " + _e.T + "." + (_e.BN != "" ? " " + _e.BN + " takes their place." : "");
			case "bounty":
				return _e.AN + " has put a price on your company's head.";
			case "pardon":
				return _e.AN + " talked " + _e.BN + " out of their grudge against your company.";
			case "want_met":
				return _e.AN + " got what they asked of you: " + _e.T + ".";
			case "defended":
				return "Your company drove off " + _e.T + (town != "" ? " near " + town : "") + ".";
			case "rank":
				return _e.AN + " made your company the " + _e.T + ".";
			case "rank_lost":
				return "Your company is no longer the " + _e.T + ": " + _e.W + ".";
			case "rank_down":
				return "Your company is no longer the " + _e.T + (_e.W != "" ? "; it is now the " + _e.W : "") + ".";
			case "conquest":
				return _e.T + " took " + town + " from " + _e.W + ".";
			case "crisis":
				return _e.T;
			case "offscreen":
				return "Another company took the work " + _e.AN + " offered you. " + _e.T;
			case "noshow":
				return _e.AN + " remembers that you asked for work and never came.";
		}
		return _e.T;
	}

	function icon( _e )
	{
		switch (_e.K)
		{
			case "death": return "ui/icons/kills.png";
			case "bounty": return ::Contacts.Icons.Bounty;
			case "pardon": return ::Contacts.Icons.Services.Pardon;
			case "want_met": return ::Contacts.Icons.Want;
			case "defended": return "ui/icons/melee_skill.png";
			case "rank":
			case "rank_lost":
			case "rank_down": return ::Contacts.Icons.Services.Rank;
			case "conquest":
			case "crisis": return "ui/icons/warning.png";
		}
		return "ui/icons/papers.png";
	}

	// Never an entry that names someone the company may not know of (bug sweep 2): each named side must be known
	// now, or have been known or public when it happened.
	function namesOk( _e )
	{
		local m = ::Contacts.Manager;
		foreach (side in [["A", "AN", "AK", "AP"], ["B", "BN", "BK", "BP"]])
		{
			if (_e[side[1]] == "")
				continue;
			local c = _e[side[0]] == -1 ? null : m.getContact(_e[side[0]]);
			local ok = c != null ? m.nameable(c) : (_e[side[2]] || ((side[3] in _e) && _e[side[3]]));
			if (!ok)
				return false;
		}
		return true;
	}

	// What you'd have heard: entries about someone you know, about your company, or about this town.
	function isVisible( _e, _town = null )
	{
		local m = ::Contacts.Manager;
		if (!this.namesOk(_e))
			return false;
		if (_e.AK || _e.BK)
			return true;
		foreach (uid in [_e.A, _e.B])
		{
			local c = uid == -1 ? null : m.getContact(uid);
			if (c != null && c.Known)
				return true;
		}
		if (["defended", "struck", "rank_lost", "rank_down", "conquest", "crisis"].find(_e.K) != null)   // "struck": the company's own deed (sweep 3)
			return true;
		return _town != null && _e.S == _town.getID();
	}

	function recent( _n, _town = null )
	{
		local ret = [];
		local l = this.list();
		for (local i = l.len() - 1; i >= 0 && ret.len() < _n; i--)
		{
			if (this.isVisible(l[i], _town))
				ret.push(l[i]);
		}
		return ret;
	}

	function listItems( _n, _town = null )
	{
		local ret = [];
		foreach (e in this.recent(_n, _town))
			ret.push({ id = 50, icon = this.icon(e), text = format("Day %d: %s", e.D, this.text(e)) });
		return ret;
	}

	// ---------------------------------------------------------------- tavern talk (#10)
	// Tavern rumors moved to rumors.nut (D88). Kept for the debug probes: one rumor, told, as plain text.
	function rumorFor( _s, _paid )
	{
		local r = ::Contacts.Rumors.pick(_s, _paid);
		return r == null ? null : ::Contacts.Rumors.plain(r.Text);
	}
};

// ---------------------------------------------------------------- letters (#7)
::Contacts.Letters <- {
	NewsType = "contacts_letter",
	MaxPending = 2,      // vanilla keeps 10 news; ours never take more than 2, so crisis news is never pushed out
	SpacingDays = 5,     // non-urgent letters at least 5 days apart (vanilla's own events come often enough)
	MaxBacklog = 6,

	function today()
	{
		return ::World.getTime().Days;
	}

	function state()
	{
		local s = ::Contacts.Manager.State;
		if (!("Letters" in s) || s.Letters == null)
			s.Letters <- { Backlog = [], LastDay = -100, Callbacks = [] };
		return s.Letters;
	}

	function pendingCount()
	{
		local n = 0;
		foreach (x in ::Contacts.Contracts.getM(::World.Statistics, "News", []))
			n += x.Type == this.NewsType ? 1 : 0;
		return n;
	}

	// _fields: plain ints, floats, strings and bools only (vanilla saves news as tag collections).
	function post( _kind, _uid, _fields = {}, _urgent = false )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return;
		if (_uid != -1)
		{
			local c = m.getContact(_uid);
			if (c == null || !c.Known)
				return;
		}
		local st = this.state();
		local letter = { Kind = _kind, UID = _uid, Fields = clone _fields, Urgent = _urgent };
		if (this.pendingCount() < this.MaxPending && (_urgent || this.today() - st.LastDay >= this.SpacingDays))
		{
			this.send(letter);
			return;
		}
		st.Backlog.push(letter);
		while (st.Backlog.len() > this.MaxBacklog)
		{
			local drop = 0;
			foreach (i, l in st.Backlog)
			{
				if (!l.Urgent)
				{
					drop = i;
					break;
				}
			}
			st.Backlog.remove(drop);
		}
	}

	function send( _letter )
	{
		local n = ::World.Statistics.createNews();
		foreach (k, v in _letter.Fields)
			n.set(k, v);
		n.set("Kind", _letter.Kind);   // set after the fields: a field named Kind or UID must never replace them (bug sweep)
		n.set("UID", _letter.UID);
		::World.Statistics.addNews(this.NewsType, n);
		this.state().LastDay = this.today();
		::Contacts.Debug.log("Letter posted: " + _letter.Kind + " from " + _letter.UID);
	}

	function onNewDay( _day )
	{
		local st = this.state();
		// Follow-ups after good work : due ones become letters.
		foreach (cb in clone st.Callbacks)
		{
			if (cb.Day > _day)
				continue;
			st.Callbacks.remove(st.Callbacks.find(cb));
			this.postCallback(cb.UID);
		}
		if (st.Backlog.len() != 0 && this.pendingCount() < this.MaxPending)
		{
			// An urgent letter first (bug sweep: it waited behind ordinary ones), else the oldest once spacing allows.
			local idx = -1;
			foreach (i, l in st.Backlog)
			{
				if (l.Urgent)
				{
					idx = i;
					break;
				}
			}
			if (idx == -1 && _day - st.LastDay >= this.SpacingDays)
				idx = 0;
			if (idx != -1)
			{
				local first = st.Backlog[idx];
				st.Backlog.remove(idx);
				this.send(first);
			}
		}
	}

	// A new want is worth a letter when it points somewhere (a camp marked on your map), answers a town's
	// emergency, or comes from someone who already thinks well of you. Others wait for your next visit.
	function onWantRolled( _c )
	{
		local w = _c.Want;
		if (w == null || ::Contacts.Arcs.Rolling)
			return;
		if (w.Type == "clear" || ("SituationID" in w) || _c.Favor >= 20.0)
		{
			if (!::Contacts.Summons.maybeSummon(_c))   // polish #19: someone who likes you asks you to come
				this.post("want", _c.UID);
		}
	}

	// After a contract well done: 20% chance of a follow-up 5-15 days later.
	function scheduleCallback( _uid )
	{
		if (::Math.rand(1, 100) > 20)
			return;
		this.state().Callbacks.push({ UID = _uid, Day = this.today() + ::Math.rand(5, 15) });
	}

	function postCallback( _uid )
	{
		local m = ::Contacts.Manager;
		local c = m.getContact(_uid);
		if (c == null || !c.Known || m.getEntity(c) == null)
			return;
		local roll = ::Math.rand(1, 100);
		if (roll <= 30)
		{
			// An introduction: someone they think well of, whom you don't know yet.
			foreach (l in m.getLinksOf(_uid))
			{
				local o = m.getContact(m.otherEnd(l, _uid));
				if (o != null && !o.Known && l.Score >= 20 && m.getEntity(o) != null)
					return this.post("callback", _uid, { Sub = "intro", Other = o.UID });
			}
		}
		if (roll <= 50)
		{
			// A warning: someone who wants you dead, or holds a grudge.
			foreach (o in m.State.Contacts)
			{
				if (o.UID != _uid && (::Contacts.Life.hasBounty(o) || ::Contacts.Life.holdsGrudge(o)))
					return this.post("callback", _uid, { Sub = "warning", Other = o.UID });
			}
		}
		this.post("callback", _uid, { Sub = "gift", Crowns = (::Math.rand(5, 15) * 10 * (0.5 + c.Influence / 100.0)).tointeger() });
	}

	// Thanks when someone comes to think of you as Friendly (40) or Allied (80), once each.
	function onFavorChanged( _c, _before )
	{
		if (!_c.Known)
			return;
		local level = _c.Favor >= 80.0 ? 2 : _c.Favor >= 40.0 ? 1 : 0;
		local had = ("Thanked" in _c) ? _c.Thanked : 0;
		if (level <= had || _before >= _c.Favor)
			return;
		_c.Thanked <- level;
		this.post("thanks", _c.UID, { Level = level, Crowns = ((50 + ::Math.rand(0, 100)) * (level == 2 ? 2 : 1) / 10).tointeger() * 10 });
	}

	// The letter event: turn a news entry into what the news dialog shows. Effects (crowns, introductions) happen
	// here, once, when the letter is read; a letter whose sender is gone still reads (and is consumed).
	function compose( _n )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local kind = _n.get("Kind");
		local uid = _n.get("UID");
		local c = uid == -1 ? null : m.getContact(uid);
		local name = c == null ? "An old acquaintance" : c.Name;
		local d = { Title = "A Letter", Text = "", Characters = c == null ? [] : [uid], List = [], Button = "Fold the letter away." };
		switch (kind)
		{
			case "want":
				if (c != null && ::Contacts.Life.hasWant(c))
				{
					d.Text = format("A rider catches up with the company on the road, with word from %s, who %s.", name, ::Contacts.Life.wantText(c));
					d.List.push({ id = 10, icon = ::Contacts.Icons.Want, text = name + " " + ui.withDays(::Contacts.Life.wantText(c), ::Contacts.Life.wantDaysLeft(c)) });
				}
				else
					d.Text = format("A rider brings a letter from %s, asking a favor. By now the matter seems to have settled itself.", name);
				break;
			case "thanks":
				local crowns = _n.get("Crowns");
				::World.Assets.addMoney(crowns);
				d.Title = "A Letter of Thanks";
				d.Text = format("%s writes to thank you. \"%s\" A small purse comes with the letter.", name,
					_n.get("Level") == 2 ? "There are few I trust as I trust your company. Should you ever need me, you have only to ask." : "Your company has done right by me. I won't forget it.");
				d.List.push({ id = 10, icon = "ui/icons/asset_money.png", text = format("You receive [color=%s]%d[/color] crowns", ::Const.UI.Color.PositiveEventValue, crowns) });
				break;
			case "callback":
				local sub = _n.get("Sub");
				if (sub == "intro")
				{
					local o = m.getContact(_n.get("Other"));
					if (o != null)
					{
						o.Known = true;
						m.revealLinks(o.UID);
						m.remember(o, "Introduced by letter from " + name, 0.0);
						d.Characters.push(o.UID);
						d.Text = format("A letter from %s: \"You should know %s, %s. I've told them about your company. Look them up.\"", name, o.Name, ui.describe(o));
						d.List.push({ id = 10, icon = ::Contacts.Icons.Services.Introduction, text = "You now know " + o.Name });
						break;
					}
				}
				else if (sub == "warning")
				{
					local o = m.getContact(_n.get("Other"));
					// Still true when read? A pardon or an expired bounty in the meantime turns it into the purse
					// (bug sweep 2: a stale warning named someone who no longer meant harm).
					if (o != null && (::Contacts.Life.hasBounty(o) || ::Contacts.Life.holdsGrudge(o)))
					{
						if (!o.Known)
						{
							o.Known = true;
							m.remember(o, "Warned about them by " + name, 0.0);
						}
						d.Characters.push(o.UID);
						d.Text = format("A letter from %s, short and to the point: \"%s has been asking about your company, and not kindly. Watch your back.\"", name, o.Name);
						d.List.push({ id = 10, icon = ::Contacts.Icons.Bounty, text = o.Name + " means you harm" });
						break;
					}
				}
				local crowns = _n.has("Crowns") ? _n.get("Crowns") : 50;
				::World.Assets.addMoney(crowns);
				d.Text = format("A rider brings a small purse and a note from %s: \"For the work you did. Drink to my health.\"", name);
				d.List.push({ id = 10, icon = "ui/icons/asset_money.png", text = format("You receive [color=%s]%d[/color] crowns", ::Const.UI.Color.PositiveEventValue, crowns) });
				break;
			case "rank":
				local f = ::World.FactionManager.getFaction(_n.get("Faction"));
				local fname = f == null ? "your patrons" : ui.plainText(f.getName());
				d.Title = "Word from " + fname;
				d.Text = format("A sealed letter from %s: your company is no longer the %s. They say %s.", fname, _n.get("Title"), _n.get("Why"));
				if (_n.get("Rank") > 0 && f != null)
					d.List.push({ id = 10, icon = ::Contacts.Icons.Services.Rank, text = "You are now the " + ::Contacts.Ranks.title(f, _n.get("Rank")) });
				break;
			case "feud":
				local f = ::Contacts.Feuds.get(_n.get("FeudID"));
				d.Title = "Bad Blood";
				if (f == null)
					d.Text = format("A letter from %s about a quarrel that has since been settled.", name);
				else
				{
					d.Text = format("%s writes: %s. \"%s\" Work for one side and you'll make a friend of them, and an enemy of the other.",
						name, _n.get("Why"), ::Contacts.Feuds.title(f));
					local o = m.getContact(f.A == uid ? f.B : f.A);
					if (o != null && m.nameable(o))
						d.Characters.push(o.UID);   // bug sweep 2: no face of someone the company hasn't met
				}
				break;
			case "scheme":
				local s = null;
				foreach (x in ::Contacts.Intrigue.schemes())
					if (x.ID == _n.get("SchemeID")) s = x;
				d.Title = "A Word in Your Ear";
				if (s == null)
					d.Text = format("A note from %s about trouble between two people you know. Whatever it was, it's over now.", name);
				else
				{
					local a = m.getContact(s.A);
					local b = m.getContact(s.B);
					// Only people the company knows are named (bug sweep: a hidden schemer was named outright).
					local aName = a != null && a.Known ? a.Name : null;
					local bName = b != null && b.Known ? b.Name : null;
					d.Text = format("A hurried note from %s: \"%s is moving against %s.%s Do what you think is right, but do it soon.\"", name,
						aName == null ? "Someone" : aName, bName == null ? "a friend of mine" : bName, aName != null && bName != null ? " You know them both." : "");
					d.List.push({ id = 10, icon = ::Contacts.Icons.Bounty, text = "Warn " + (bName == null ? "them" : bName) + ", help " + (aName == null ? "the schemer" : aName)
						+ ", or stay out of it (talk to " + (aName != null && bName != null ? "either" : "them") + " in their town)" });
				}
				break;
			case "raised":
				d.Title = "A New Title";
				d.Text = format("%s writes to tell you they have been raised to %s by their liege. \"Your company had a part in this. I remember my friends.\"", name, _n.get("Title").tolower());
				break;
			case "claim":
				local o = m.getContact(_n.get("Other"));
				d.Title = "Back My Claim";
				if (c == null || ::Contacts.Intrigue.contestOf(c.UID) == null)
				{
					// Read after the seat was settled (sweep 3: it still gave a live deadline).
					d.Text = format("A letter from %s about %s's seat. By now the matter has settled itself.", name, _n.get("Seat"));
					break;
				}
				d.Text = format("%s writes about %s's seat: \"%s means to take what is mine. Stand with me, and I will not forget it.\"", name, _n.get("Seat"), o == null ? "Another" : o.Name);
				local until = _n.has("Until") ? _n.get("Until") : this.today() + 10;
				d.List.push({ id = 10, icon = ::Contacts.Icons.Services.Rank, text = "Back a claim by talking to either of them within " + ui.days(::Math.max(1, until - this.today())) });
				if (o != null)
					d.Characters.push(o.UID);
				break;
			case "arc":
				d.Title = "Another Favor";
				d.Text = format("%s writes again. \"You've been a good friend to me. I have %s favor to ask, and I'd trust no one else with it.\"", name,
					_n.get("Step") == 3 ? "one last" : "another");
				if (c != null && ::Contacts.Life.hasWant(c))
					d.List.push({ id = 10, icon = ::Contacts.Icons.Want, text = name + " " + ui.withDays(::Contacts.Life.wantText(c), ::Contacts.Life.wantDaysLeft(c)) });
				break;
			case "arcdone":
				local crowns = _n.get("Crowns");   // paid when the arc finished (review fix: the letter paid it a second time)
				d.Title = "A Patron";
				d.Text = format("%s writes: \"Three times I asked, and three times your company came through. From now on, consider me your patron. Ask, and you'll find me generous.\"", name);
				d.List.push({ id = 10, icon = "ui/icons/asset_money.png", text = format("With it came [color=%s]%d[/color] crowns", ::Const.UI.Color.PositiveEventValue, crowns) });
				if (c != null)
					d.List.push({ id = 11, icon = ::Contacts.Icons.Services.Discount, text = name + "'s services now cost a quarter less Favor" });
				break;
			case "summons":
				d.Title = "Sent For";
				if (c == null || !("Summons" in c) || c.Summons == null)
				{
					// Read after you came, or after it lapsed or was settled (sweep 3).
					d.Text = format("A message from %s asking the company to come to %s. By now the matter has settled itself.", name, _n.get("Town"));
					break;
				}
				local left = _n.has("Until") ? ::Math.max(1, _n.get("Until") - this.today()) : _n.get("Days");
				d.Text = format("A rider finds the company with a message from %s: \"Come to %s within %s. There's something I'd rather say in person.\"", name, _n.get("Town"), ui.days(left));
				if (c != null && ::Contacts.Life.hasWant(c))
					d.List.push({ id = 10, icon = ::Contacts.Icons.Want, text = format("%s %s", name, ::Contacts.Life.wantText(c)) });
				break;
			case "brodeath":
				d.Title = "A Cold Letter";
				d.Text = format("A letter from %s, short and cold: \"%s went with your company and did not come back. I had hoped for better from you.\"", name, _n.get("Bro"));
				break;
			case "death":
				d.Title = "News from " + _n.get("Where");
				d.Text = format("A letter edged in black: %s %s.", _n.get("DeadName"), _n.get("Cause"));
				local heir = _n.get("Heir");
				local mood = _n.get("Mood");
				if (heir != "")
					d.Text += " " + heir + " takes their place" + (mood > 0 ? ", and keeps half of the goodwill you had earned." : (mood < 0 ? ", and every grudge with it." : "."));
				if (c != null && mood > 0)
					d.Text += format(" %s adds a line of their own: \"My predecessor spoke well of your company.\"", name);
				break;
			default:
				d.Text = "A letter arrives, but the ink has run and you can't make it out.";
		}
		d.Text = ui.eventSafe(d.Text);
		return d;
	}
};

// ---------------------------------------------------------------- witness bridge (#11)
// When a vanilla event moves a faction's relation, the contact who was there (or would have heard) remembers it.
::Contacts.Witness <- {
	function onRelation( _f, _r, _reason )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || (_r < 1.0 && _r > -1.0))
			return;
		local ev = ::World.Events.m.ActiveEvent;
		if (ev == null || ev.getID().find("event.contacts") == 0)
			return;
		local who = null;
		local weight = 0.0;
		// 1. A contact who appears in the event.
		foreach (k, v in ev.m)
		{
			if (who == null && ::MSU.isKindOf(v, "actor"))
			{
				local c = m.getContactByEntity(v);
				if (c != null && c.FactionID == _f.getID())
				{
					who = c;
					weight = 1.0;
				}
			}
		}
		// 2. The town's most influential resident of that faction.
		if (who == null)
		{
			local town = ::Contacts.Contracts.getM(ev, "Town", null);
			if (!::MSU.isNull(town))
			{
				local tid = town.getID();
				foreach (c in m.contactsWhere(@(_c) _c.HomeID == tid && _c.FactionID == _f.getID()))
				{
					if (who == null || c.Influence > who.Influence)
						who = c;
				}
				weight = 0.5;
			}
		}
		// 3. A noble house's lord nearest the company.
		if (who == null && _f.getType() == ::Const.FactionType.NobleHouse)
		{
			local tile = ::World.State.getPlayer().getTile();
			local best = 9999;
			foreach (c in m.contactsWhere(@(_c) _c.FactionID == _f.getID() && _c.Archetype == "lord"))
			{
				local e = m.getEntity(c);
				local home = ::Contacts.Life.getHome(c);
				local d = home == null ? 9999 : home.getTile().getDistanceTo(tile);
				if (e != null && d < best)
				{
					who = c;
					best = d;
				}
			}
			weight = 0.3;
		}
		if (who == null)
			return;
		local favor = ::Math.maxf(-10.0, ::Math.minf(10.0, _r * weight));
		if (favor < 1.0 && favor > -1.0)
			return;
		if (!who.Known && weight == 1.0)
			who.Known = true;   // you met them in the event
		m.addFavor(who.UID, favor, "event: " + _reason, favor >= 3.0 || favor <= -3.0);
		m.remember(who, "Heard: " + ::Contacts.UI.plainText(_reason), favor);
		::Contacts.Debug.log(format("Witness: %s heard '%s' (%+.1f Favor, event %s)", who.Name, _reason, favor, ev.getID()));
	}
};
