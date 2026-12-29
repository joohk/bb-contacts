// D88 tavern rumors: the tavern as a window onto everything the mod simulates.
// Every category reads live state (feuds, schemes, warrants, wants, hidden contacts, troubles, ...) and offers
// candidates; one is picked by weight. How much a rumor gives away depends on its tier:
//   0  a free rumor: a hint, no state changes beyond leaving a trail
//   1  a paid rumor (or a free one with a friend at the bar): names and places
//   2  a paid rumor with a friend at the bar: also numbers (days left, who is losing sway)
// Rumor text is BBCode (the tavern panel runs it through XBBCODE, which MSU's nested tooltips post-process), so
// people and towns are coloured and, for those the company knows, carry a hover tooltip.

::Contacts.Rumors <- {
	Cfg = {
		PaidChance = 85,          // % of paid rumors that are ours when there is something to tell (vanilla otherwise)
		FreeChance = 40,          // same for the free rumor shown on entering the tavern
		FriendBonus = 15,         // a friend at the bar adds this to both
		FreeTiles = 24,           // how far the talk reaches: free (doubled after sweep 4, decided: to be tuned)
		PaidTiles = 40,           // paid (was 20)
		FriendTiles = 16,         // added by a friend at the bar (was 8)
		LocalMult = 1.5,          // talk about this town is more likely than talk about elsewhere
		RepeatDays = 8,           // the same rumor isn't told again this soon
		NewsDays = 20, NewsTiles = 15, NewsMax = 3,
		HighInfluence = 80.0, LowInfluence = 8.0,
		RivalTie = 20,
		// A friend at the bar: someone here who knows the company (Favor) and has ears in the taproom.
		FriendFavor = 20.0,
		FriendArchetypes = ["fence", "thieftaker", "guildmaster"],
		FriendTraits = ["underworld", "gambler"],
		// Company talents (#23): brothers who can spot the people who work out of sight.
		TalentBackgrounds = ["background.thief", "background.gambler"],
		TalentArchetypes = ["fence", "thieftaker"],
		Links = true,             // hover tooltips on names (MSU nested tooltips); false: colour only
		Icons = true,             // the crown icon in front of sums
		Colors = { Speech = "#bcad8c", Person = "#ffd27f", Place = "#a9c7e8", Danger = "#ff7b6b", Number = "#ffffff" },
		Weights = {
			warrant = 30, scheme = 26, talent = 30, hidden = 24, rank = 22, contest = 20, feud = 16, want = 14,
			grudge = 14, summons = 12, trouble = 12, news = 10, famed = 9, power = 8, away = 8, rival = 7
		}
	},

	// Category -> generator. Order only matters for reading.
	Generators = ["warrant", "grudge", "rank", "scheme", "contest", "feud", "want", "summons", "talent", "hidden",
		"away", "trouble", "famed", "power", "rival", "news"],

	Errors = 0,   // generators that threw (each is guarded on its own; the headless tests expect 0)

	HiddenHere = {
		fence = [
			"Things go missing off the wagons around here and turn up sold. Somebody in the back rooms is buying, and it isn't the guild.",
			"There's thieving about, and the thieves never seem short of a buyer. Somebody in this town takes what can't be sold in daylight."
		],
		thieftaker = [
			"Men who run from their debts get found around here. Somebody makes a living at it, and hangs out no sign.",
			"A cutpurse vanished from the cells last week, and a purse changed hands. There's someone here you pay to find people."
		],
		huntmaster = [
			"The trappers here all answer to one tracker, who knows every beast in these parts. Keeps to the edge of town, not the taverns."
		],
		herbalist = [
			"When the surgeon gives up on a man, folk here carry him somewhere else. Quietly. He often walks back."
		],
		scholar = [
			"Somebody here pays good silver for old books and older maps. Knows the old stories, and the places they happened."
		]
	},
	HiddenAway = {
		fence = "someone who buys what can't be sold in daylight",
		thieftaker = "someone who finds people who'd rather stay lost",
		huntmaster = "a tracker the trappers all answer to",
		herbalist = "a healer folk trust over any surgeon",
		scholar = "a keeper of old books and older maps"
	},

	function today()
	{
		return ::World.getTime().Days;
	}

	function st()
	{
		local s = ::Contacts.Manager.State;
		if (!("Rumors" in s) || s.Rumors == null)
			s.Rumors <- { Heard = {}, Trail = {} };   // rumor key -> day told; "c<uid>" -> day a hidden contact was hinted at
		return s.Rumors;
	}

	// ---------------------------------------------------------------- rich text
	// Names from the game may carry tooltip markup or characters that mean something to BBCode or to vanilla's
	// text templates ("%var%", "{a | b}").
	function clean( _s )
	{
		_s = ::Contacts.UI.plainText(_s + "");
		local out = "";
		foreach (ch in _s)
		{
			if (ch != '%' && ch != '{' && ch != '}' && ch != '|' && ch != '[' && ch != ']')
				out += ch.tochar();
		}
		return out;
	}

	function color( _text, _color )
	{
		return "[color=" + _color + "]" + _text + "[/color]";
	}

	// Coloured text with a nested tooltip (_id: "Contact+<uid>", "WorldEntity+<id>"). The colour goes inside the
	// link: the link's own style (MSU's setting, dark blue by default) would win over a colour around it.
	function link( _text, _id, _color )
	{
		local inner = this.color(_text, _color);
		if (!this.Cfg.Links || !("Mod" in ::Contacts))
			return inner;
		local token = "CTRUMORLINK";
		local parsed = ::Contacts.Mod.Tooltips.parseString("[" + token + "|" + _id + "]");
		local at = parsed.find(token);
		return at == null ? inner : parsed.slice(0, at) + inner + parsed.slice(at + token.len());
	}

	function person( _c )
	{
		local name = this.clean(_c.Name);
		return _c.Known ? this.link(name, "Contact+" + _c.UID, this.Cfg.Colors.Person) : this.color(name, this.Cfg.Colors.Person);
	}

	function town( _s )
	{
		return this.link(this.clean(_s.getName()), "WorldEntity+" + _s.getID(), this.Cfg.Colors.Place);
	}

	function place( _name )
	{
		return this.color(this.clean(_name), this.Cfg.Colors.Place);
	}

	function num( _text )
	{
		return this.color(_text + "", this.Cfg.Colors.Number);
	}

	function danger( _text )
	{
		return this.color(_text, this.Cfg.Colors.Danger);
	}

	function crowns( _n )
	{
		return (this.Cfg.Icons ? "[img]gfx/ui/tooltips/money.png[/img]" : "") + this.num(_n + " crowns");
	}

	function days( _n )
	{
		return this.num(::Contacts.UI.days(::Math.max(1, _n)));
	}

	// For logs and the older entry points: no tags, no icon paths.
	function plain( _text )
	{
		local icon = "[img]gfx/ui/tooltips/money.png[/img]";
		local at = _text.find(icon);
		while (at != null)
		{
			_text = _text.slice(0, at) + _text.slice(at + icon.len());
			at = _text.find(icon);
		}
		return ::Contacts.UI.plainText(_text);
	}

	function replaceFirst( _s, _what, _with )
	{
		local at = _what == "" ? null : _s.find(_what);
		return at == null ? _s : _s.slice(0, at) + _with + _s.slice(at + _what.len());
	}

	// ---------------------------------------------------------------- who and where
	function direction( _from, _to )
	{
		try
		{
			return ::Const.Strings.Direction8[_from.getTile().getDirection8To(_to.getTile())];
		}
		catch (e)
		{
			return "";
		}
	}

	function toThe( _dir )
	{
		return _dir == "" ? "not far from here" : "off to the " + _dir;
	}

	function home( _c )
	{
		return ::Contacts.Life.getHome(_c);
	}

	// Tiles from the tavern to where they live (0: here; 9999: nowhere).
	function reach( _c, _x )
	{
		local h = this.home(_c);
		if (h == null)
			return 9999;
		return h.getID() == _x.SID ? 0 : h.getTile().getDistanceTo(_x.Tile);
	}

	function mult( _c, _x )
	{
		return _c.HomeID == _x.SID ? this.Cfg.LocalMult : 1.0;
	}

	// "here" or "in Town".
	function where( _c, _x )
	{
		local h = this.home(_c);
		return h == null || h.getID() == _x.SID ? "here" : "in " + this.town(h);
	}

	// Whether the patrons would say their name: people the company knows always; public figures when you pay.
	// Those who work out of sight are never named this way (see hidden and talent).
	function named( _c, _x )
	{
		return _c.Known || (_x.Tier >= 1 && ::Contacts.Manager.isPublic(_c));
	}

	function subject( _c, _x, _capital = true )
	{
		return this.named(_c, _x) ? this.person(_c) : (_capital ? "Someone" : "someone");
	}

	function present( _c )
	{
		return ::Contacts.Manager.getEntity(_c) != null;
	}

	// Someone here who knows the company and has ears in the taproom: the best-disposed of them.
	function friendAt( _town )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		local sid = _town.getID();
		local best = null;
		foreach (c in m.State.Contacts)
		{
			if (!c.Known || c.HomeID != sid || c.Favor < cfg.FriendFavor)
				continue;
			local ok = cfg.FriendArchetypes.find(c.Archetype) != null;
			foreach (t in c.Traits)
				ok = ok || (t.Known && cfg.FriendTraits.find(t.ID) != null);   // a hidden trait isn't given away by naming them (sweep 4)
			if (ok && (best == null || c.Favor > best.Favor))
				best = c;
		}
		return best;
	}

	function context( _town, _paid )
	{
		local cfg = this.Cfg;
		local friend = this.friendAt(_town);
		return {
			Town = _town, SID = _town.getID(), Tile = _town.getTile(), Paid = _paid, Friend = friend, Day = this.today(),
			Tier = (_paid ? 1 : 0) + (friend != null ? 1 : 0),
			Radius = (_paid ? cfg.PaidTiles : cfg.FreeTiles) + (friend != null ? cfg.FriendTiles : 0)
		};
	}

	// _mult: relative likelihood within the category. _do: what hearing it changes. _raw: narration, not a patron's words.
	function add( _out, _key, _mult, _text, _do = null, _raw = false )
	{
		_out.push({ Cat = "", Key = _key, M = _mult, W = 0.0, Text = _text, Do = _do, Raw = _raw });
	}

	// ---------------------------------------------------------------- categories
	// A price on the company's head (Life.placeBounty, Intrigue.makeWarrant). Travels everywhere.
	function warrant( _x, _out )
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (!::Contacts.Life.hasBounty(c))
				continue;
			local b = c.Bounty;
			local text;
			if (_x.Tier == 0)
				text = "There's " + this.danger("coin on offer for your company's heads") + ", they say. Somebody with a long memory and a deep purse.";
			else
			{
				text = this.person(c) + " has sworn " + (("Value" in b) ? this.crowns(b.Value) : "good coin") + " " + this.danger("on your company's head") + ".";
				if (("Hunter" in b) && b.Hunter != "")
					text += " A blade called " + this.color(this.clean(b.Hunter), this.Cfg.Colors.Danger) + " carries the warrant"
						+ ((("Company" in b) && b.Company != "") ? ", and " + ::Contacts.Intrigue.company(this.clean(b.Company)) + " ride with them." : ".");
				if (_x.Tier >= 2 && b.AttackDay > _x.Day)
					text += " They'll come for you within " + this.days(b.AttackDay - _x.Day) + ".";
			}
			this.add(_out, "warrant:" + c.UID, 1.0, text);
		}
	}

	// Someone who holds a grudge but hasn't put coin behind it yet.
	function grudge( _x, _out )
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (!::Contacts.Life.holdsGrudge(c) || ::Contacts.Life.hasBounty(c) || this.reach(c, _x) > _x.Radius)
				continue;
			local text = this.subject(c, _x) + " " + this.where(c, _x) + " " + this.danger("curses your company's name") + " to anyone who'll listen.";
			if (_x.Tier >= 1 && ::Contacts.Life.isHostile(c))
				text += " He has the means to do more than curse.";
			if (_x.Tier >= 2)
				text += " A friend of his with some pull could still talk him down.";
			this.add(_out, "grudge:" + c.UID, this.mult(c, _x), text);
		}
	}

	// A rank about to be lost (Ranks.onNewDay: relation below the rank's minimum for LoseDays).
	function rank( _x, _out )
	{
		foreach (k, r in ::Contacts.Ranks.table())
		{
			if (r.BelowSince == -1)
				continue;
			local f = ::World.FactionManager.getFaction(k.slice(1).tointeger())   // Ranks.key: "f<id>";
			local title = f == null ? "" : ::Contacts.Ranks.title(f, r.Rank);
			if (title == "")
				continue;
			local text = "They say your company won't be the " + this.num(this.clean(title)) + " much longer: " + this.danger("their regard for you has cooled") + ".";
			if (_x.Tier >= 1)
				text += " Mend it within " + this.days(::Contacts.Ranks.cfg().LoseDays - (_x.Day - r.BelowSince)) + ", or the title goes.";
			this.add(_out, "rank:" + k, 1.0, text);
		}
	}

	// A scheme brewing (Intrigue). A paid rumor names both and lets you act on it (Heard): warn the target or help
	// the schemer, at either one's door.
	function scheme( _x, _out )
	{
		local m = ::Contacts.Manager;
		foreach (s in ::Contacts.Intrigue.schemes())
		{
			local a = m.getContact(s.A);
			local b = m.getContact(s.B);
			if (a == null || b == null || ::Math.min(this.reach(a, _x), this.reach(b, _x)) > _x.Radius)
				continue;
			local text;
			local act = null;
			// Bug sweep: only those the patrons would name are named (schemers can be people who work out of sight).
			if (_x.Tier == 0 || (!this.named(a, _x) && !this.named(b, _x)))
				text = "Someone's paying men to watch " + (this.named(b, _x) ? this.person(b) + "'s" : "a certain") + " door " + this.where(b, _x) + ". Nobody will say who.";
			else
			{
				text = "They say " + this.subject(a, _x, false) + " is paying men to watch " + (this.named(b, _x) ? this.person(b) + "'s" : "someone's") + " comings and goings. Something's brewing.";
				if (_x.Tier >= 2)
					text += " It comes to a head within " + this.days(s.FuseDay - _x.Day) + (s.Lethal ? ", and " + this.danger("it's meant to end in blood") + "." : ".");
				text += " A word to either of them, while there's time.";
				local sch = s;
				act = function() { sch.Heard = true; };
			}
			this.add(_out, "scheme:" + s.ID, (a.HomeID == _x.SID || b.HomeID == _x.SID) ? this.Cfg.LocalMult : 1.0, text, act);
		}
	}

	// A contested succession (Intrigue.onLordDied): back one of them within ContestDays.
	function contest( _x, _out )
	{
		local m = ::Contacts.Manager;
		foreach (c in ::Contacts.Intrigue.st().Contests)
		{
			local heir = m.getContact(c.Heir);
			local claimant = m.getContact(c.Claimant);
			if (heir == null || claimant == null)
				continue;
			local seat = this.clean(c.Seat);
			local text;
			if (_x.Tier == 0)
				text = "There's a quarrel over who sits in " + seat + "'s chair now. It isn't settled.";
			else
			{
				text = this.person(claimant) + " contests " + this.person(heir) + "'s claim to " + seat + "'s seat. Either would remember a company that stood with him";
				text += _x.Tier >= 2 ? ", if it does so within " + this.days(c.EndDay - _x.Day) + "." : ".";
			}
			this.add(_out, "contest:" + c.Heir + ":" + c.Claimant, 1.0, text);
		}
	}

	function feud( _x, _out )
	{
		local m = ::Contacts.Manager;
		local F = ::Contacts.Feuds;
		foreach (f in F.active())
		{
			local a = m.getContact(f.A);
			local b = m.getContact(f.B);
			if (a == null || b == null || ::Math.min(this.reach(a, _x), this.reach(b, _x)) > _x.Radius)
				continue;
			local kind = F.Cfg.Types[f.Type].Name.tolower();
			local text;
			if ((_x.Tier == 0 && !(a.Known && b.Known)) || !this.named(a, _x) || !this.named(b, _x))   // bug sweep: no hidden names
				text = "There's bad blood between two of the great and good " + (a.HomeID == _x.SID || b.HomeID == _x.SID ? "here" : "not far from here")
					+ ": " + ::Contacts.UI.article(kind) + " " + kind + ". Folk are picking sides.";
			else
			{
				text = this.person(a) + " and " + this.person(b) + " are locked in " + ::Contacts.UI.article(kind) + " " + this.danger(kind) + ".";
				if (_x.Tier >= 1)
					text += " " + (f.Score > 20 ? this.person(a) + " has the upper hand." : (f.Score < -20 ? this.person(b) + " has the upper hand." : "Neither has the upper hand yet."))
						+ " Work for one and you make an enemy of the other.";
				if (_x.Tier >= 2)
					text += " It'll be settled within " + this.days(f.EndDay - _x.Day) + ".";
			}
			this.add(_out, "feud:" + f.ID, (a.HomeID == _x.SID || b.HomeID == _x.SID) ? this.Cfg.LocalMult : 1.0, text);
		}
	}

	function wantLine( _c, _x )
	{
		local w = _c.Want;
		switch (w.Type)
		{
			case "work":
				return "wants a job done for a friend, and would owe whoever did it";
			case "clear":
				local loc = ::World.getEntityByID(w.Target);
				return "wants " + (_x.Tier >= 1 && !::MSU.isNull(loc) ? this.place(loc.getName()) : "a camp") + " near his home cleared out";
			case "gift":
				return "is short of coin, and would remember a gift" + ((_x.Tier >= 2 && ("Crowns" in w)) ? " of " + this.crowns(w.Crowns) : "");
			case "items":
				return "is looking for " + this.num(this.clean(::Contacts.UI.counted(w.Count, w.ItemName)));
			case "food":
				return "is begging provisions for the town" + (_x.Tier >= 1 ? ": " + this.num(w.Count + " sacks") : "");
			case "medicine":
				return "needs medical supplies for the sick" + (_x.Tier >= 1 ? ": " + this.num(w.Count) + " of them" : "");
			case "armor_parts":
				return "needs tools and supplies to hold the walls" + (_x.Tier >= 1 ? ": " + this.num(w.Count) + " of them" : "");
			case "champion":
				return "has posted " + (("Crowns" in w) ? this.crowns(w.Crowns) : "coin") + " on " + this.danger(this.clean(w.Champion));
			case "avenge":
				return "wants " + this.danger(this.clean(w.FactionName)) + " to pay for raiding his home";
			case "heirloom":
				return "wants " + this.num(this.clean(::Contacts.Heirlooms.ref(w.ItemName))) + " back from the raiders who took it";
		}
		return "is asking for help";
	}

	// Someone nearby needs something of a company like yours (Life.rollWant and the wants built on it).
	function want( _x, _out )
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (!::Contacts.Life.hasWant(c) || this.reach(c, _x) > _x.Radius)
				continue;
			local text = this.subject(c, _x) + " " + this.where(c, _x) + " " + this.wantLine(c, _x) + ".";
			if (_x.Tier >= 2)
				text += (c.Want.Type == "champion" ? " The offer won't stand past " : " He won't wait past ") + this.days(::Contacts.Life.wantDaysLeft(c)) + ".";
			else if (!this.named(c, _x))
				text += " Whoever it is, he'd be worth knowing.";
			this.add(_out, "want:" + c.UID + ":" + c.Want.ExpiresDay, this.mult(c, _x), text);
		}
	}

	function summons( _x, _out )
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (!("Summons" in c) || c.Summons == null || !c.Known)
				continue;
			this.add(_out, "summons:" + c.UID, this.mult(c, _x), this.person(c) + " has been asking after your company " + this.where(c, _x)
				+ ". He'll wait " + this.days(c.Summons.Until - _x.Day) + " more, no longer.");
		}
	}

	function hiddenAt( _sid, _archetypes = null )
	{
		local self = this;
		return ::Contacts.Manager.contactsWhere(@(_c) _c.HomeID == _sid && !_c.Known && !::Contacts.Manager.isPublic(_c)
			&& (_archetypes == null || _archetypes.find(_c.Archetype) != null) && self.present(_c));
	}

	function reveal( _c, _how )
	{
		_c.Known = true;
		::Contacts.Manager.remember(_c, _how, 0.0);
		::Contacts.Debug.log("Tavern: " + _c.Name + " is now known");
	}

	// Company talents (#23): a thief or gambler in the company spots the town's fence or thief-taker at once.
	function talent( _x, _out )
	{
		if (!_x.Paid)
			return;
		local bro = ::Contacts.Talents.has(this.Cfg.TalentBackgrounds);
		if (bro == null)
			return;
		local what = ::Contacts.Talents.has(["background.thief"]) != null ? "thief" : "gambler";
		foreach (c in this.hiddenAt(_x.SID, this.Cfg.TalentArchetypes))
		{
			local who = c;
			local self = this;
			local shown = { UID = c.UID, Name = c.Name, Known = true };   // as they will be once heard
			this.add(_out, "hidden:" + c.UID, 1.0, format("Your %s leans over: \"See the one in the corner? That's %s. %s\"", what, this.person(shown), ::Contacts.Voices.tavernHint(c)),
				function() { self.reveal(who, "Found through your company's less reputable members"); }, true);
		}
	}

	// People who work out of sight in this town. First a hint that leaves a trail; with a trail, or a friend at
	// the bar, a paid rumor gives the name.
	function hidden( _x, _out )
	{
		local trail = this.st().Trail;
		local self = this;
		foreach (c in this.hiddenAt(_x.SID))
		{
			local who = c;
			local k = "c" + c.UID;
			if (_x.Paid && ((k in trail) || _x.Friend != null))
			{
				local shown = { UID = c.UID, Name = c.Name, Known = true };
				local townName = _x.Town.getName();
				this.add(_out, "hidden:" + c.UID, 1.5, format("If you need something done around here, you want %s. %s%s", this.person(shown), ::Contacts.Voices.tavernHint(c),
					_x.Friend != null ? " Say " + this.person(_x.Friend) + " sent you." : ""),
					function() { self.reveal(who, "First heard of in the tavern at " + self.clean(townName)); });
				continue;
			}
			local lines = (c.Archetype in this.HiddenHere) ? this.HiddenHere[c.Archetype] : ["There's someone in this town worth knowing who doesn't care to be known. Folk listen to him all the same."];
			local text = lines[c.UID % lines.len()] + (_x.Paid ? " Buy another round and someone might remember a name." : " A round for the house might loosen a name.");
			local day = _x.Day;
			this.add(_out, "hint:" + c.UID, 1.0, text, function() { self.st().Trail[k] <- day; });
		}
	}

	// "There's someone of note up in X; they live that way": hidden people in other towns. Leaves a trail, so the
	// tavern there gives the name at the first paid round.
	function away( _x, _out )
	{
		local self = this;
		local trail = this.st().Trail;
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (c.Known || c.HomeID == _x.SID || ::Contacts.Manager.isPublic(c) || (("c" + c.UID) in trail))
				continue;
			local d = this.reach(c, _x);
			if (d > _x.Radius || !this.present(c))
				continue;
			local h = this.home(c);
			local dir = this.toThe(this.direction(_x.Town, h));
			local text;
			if (_x.Tier == 0)
				text = "They say there's someone worth knowing in " + this.town(h) + ", " + dir + ". Keeps out of sight.";
			else
				text = "There's someone of note up in " + this.town(h) + ", " + dir + ": "
					+ ((c.Archetype in this.HiddenAway) ? this.HiddenAway[c.Archetype] : "someone folk listen to")
					+ ". He doesn't show himself to strangers. Ask in the tavern there.";
			local k = "c" + c.UID;
			local day = _x.Day;
			this.add(_out, "away:" + c.UID, 1.0, text, function() { self.st().Trail[k] <- day; });
		}
	}

	// A town's hardship the company could answer (D86 troubles): beat what it's about near the town.
	function trouble( _x, _out )
	{
		local cfg = ::Contacts.Battle.cfg();
		foreach (s in ::World.EntityManager.getSettlements())
		{
			if (!::Contacts.Manager.isAlive(s))
				continue;
			local here = s.getID() == _x.SID;
			if (!here && s.getTile().getDistanceTo(_x.Tile) > _x.Radius)
				continue;
			local told = {};
			foreach (sit in s.getSituations())
			{
				local id = sit.getID();
				if (!(id in cfg.TroubleSituations) || (id in told))
					continue;
				told[id] <- true;   // a stacked hardship once
				// Its own name: Reforged's getName adds "(xN)" counted from your last visit (sweep 4: "(x0)").
				local name = ::Contacts.Contracts.getM(sit, "Name", id);
				local text = (here ? "This town" : this.town(s)) + " is suffering: " + this.danger(this.clean(name).tolower()) + ".";
				if (_x.Tier >= 1)
					text += " Beat what's behind it within a day's ride of the walls, and everyone of note there will remember it.";
				if (_x.Tier >= 2 && (id in ::Contacts.SituationInfluence))
				{
					local sway = ::Contacts.SituationInfluence[id];
					local sid = s.getID();
					foreach (c in ::Contacts.Manager.contactsWhere(@(_c) _c.Known && _c.HomeID == sid && (_c.Archetype in sway) && sway[_c.Archetype] < 0))
					{
						text += " " + this.person(c) + " is losing sway by the day over it.";
						break;
					}
				}
				this.add(_out, "trouble:" + s.getID() + ":" + id, here ? this.Cfg.LocalMult : 1.0, text);
			}
		}
	}

	// Famed arms (D83): what the huntmaster's service would mark. The rumor never names or marks the place.
	function famed( _x, _out )
	{
		if (!("Hunts" in ::Contacts) || !("Services" in ::Contacts))
			return;
		local t = ::Contacts.Hunts.famedTarget(_x.Town);
		if (t == null)
			return;
		local dir = this.toThe(this.direction(_x.Town, t.Location));
		local text;
		if (_x.Tier == 0)
			text = "They say something with a name on it lies out in the wilds, " + dir + ". A blade, a helm: nobody agrees.";
		else
		{
			local f = ::World.FactionManager.getFaction(t.Location.getFaction());
			local kind = ::Contacts.Heirlooms.kindWord(t.Item).tolower();
			kind = kind == "heirloom" ? "piece" : (kind == "armor" ? "suit of armor" : (kind == "helm" ? "helmet" : kind));
			text = (f == null ? "Somebody" : this.danger(this.clean(f.getName()))) + ", " + dir + ", " + (f == null ? "keeps" : "keep") + " " + ::Contacts.UI.article(kind) + " " + this.num(kind)
				+ " with a name. Not some trinket.";
			if (_x.Tier >= 2)
				text += t.Distance <= 12 ? " Close: a day's march, no more." : " A long march: days, not hours.";
			text += " A huntmaster's trappers would know the very spot.";
		}
		this.add(_out, "famed:" + t.Location.getID(), 1.0, text);
	}

	// People in an extreme state: at the height of their sway, nearly finished, or simply the one who runs the town.
	function power( _x, _out )
	{
		local cfg = this.Cfg;
		local top = null;
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (!this.named(c, _x) || this.reach(c, _x) > _x.Radius)
				continue;
			local h = this.home(c);
			local at = c.HomeID == _x.SID ? "this town" : this.town(h);
			if (c.Influence >= cfg.HighInfluence)
				this.add(_out, "high:" + c.UID, this.mult(c, _x), this.person(c) + "'s word is law in " + at + " these days. A good time to be his friend: what he grants reaches far."
					+ (_x.Tier >= 2 ? " He thinks of your company as " + this.num(::Contacts.Manager.getFavorLabel(c.Favor).tolower()) + "." : ""));
			else if (c.Influence <= cfg.LowInfluence)
				this.add(_out, "low:" + c.UID, this.mult(c, _x), this.person(c) + " is all but finished in " + at + ": nobody takes his coin or his orders."
					+ (_x.Tier >= 1 ? " Work done in his name would turn that around, and he'd know who to thank." : ""));
			else if (c.HomeID == _x.SID && (top == null || c.Influence > top.Influence))
				top = c;
		}
		if (top != null && _x.Tier >= 1)
			this.add(_out, "top:" + top.UID, 0.5, "Nothing much moves in this town without " + this.person(top) + "'s say."
				+ (_x.Tier >= 2 ? " He thinks of your company as " + this.num(::Contacts.Manager.getFavorLabel(top.Favor).tolower()) + "." : ""));
	}

	// The rival company (#16) and who they've been drinking with.
	function rival( _x, _out )
	{
		local rivals = ::Contacts.Intrigue.st().Rivals;
		if (rivals.len() == 0)
			return;
		local r = ::Contacts.Intrigue.rival();
		local name = this.danger(::Contacts.Intrigue.company(this.clean(r.Name)));
		foreach (k, v in r.Ties)
		{
			local c = v < this.Cfg.RivalTie ? null : ::Contacts.Manager.getContact(k.slice(1).tointeger());
			if (c == null || this.reach(c, _x) > _x.Radius)
				continue;
			local text = this.named(c, _x)
				? "Another company, " + name + ", has been drinking with " + this.person(c) + " " + this.where(c, _x) + ". Work you might have had goes to them now."
				: "Another company, " + name + ", has been taking work around here. Somebody " + this.where(c, _x) + " thinks well of them.";
			this.add(_out, "rival:" + c.UID, this.mult(c, _x), text);
		}
	}

	// The region's recent news from the Chronicle, freshest first.
	function news( _x, _out )
	{
		local C = ::Contacts.Chronicle;
		local l = C.list();
		local n = 0;
		for (local i = l.len() - 1; i >= 0 && n < this.Cfg.NewsMax; i--)
		{
			local e = l[i];
			local age = _x.Day - e.D;
			if (age > this.Cfg.NewsDays || e.S == -1)
				continue;
			local t = ::World.getEntityByID(e.S);
			if (::MSU.isNull(t) || (e.S != _x.SID && t.getTile().getDistanceTo(_x.Tile) > this.Cfg.NewsTiles))
				continue;
			// News of people who work out of sight stays out of the taproom unless you know them (bug sweep).
			local hidden = false;
			foreach (uid in [e.A, e.B])
			{
				local c = uid == -1 ? null : ::Contacts.Manager.getContact(uid);
				hidden = hidden || (c != null && !c.Known && !::Contacts.Manager.isPublic(c));
			}
			if (hidden)
				continue;
			local text = this.clean(C.text(e));
			foreach (pair in [[e.A, e.AN], [e.B, e.BN]])
			{
				local c = pair[0] == -1 ? null : ::Contacts.Manager.getContact(pair[0]);
				local name = this.clean(pair[1]);
				text = this.replaceFirst(text, name, c != null ? this.person(c) : this.color(name, this.Cfg.Colors.Person));
			}
			text = this.replaceFirst(text, this.clean(t.getName()), this.town(t));
			this.add(_out, "news:" + e.D + ":" + e.K + ":" + e.A + ":" + e.B, 1.0 / (1.0 + age / 5.0), "Have you heard? " + text);
			n++;
		}
	}

	// ---------------------------------------------------------------- choosing
	// Every rumor that could be told here now. _only: one category.
	function candidates( _x, _only = null )
	{
		local ret = [];
		local heard = this.st().Heard;
		foreach (cat in this.Generators)
		{
			if (_only != null && cat != _only)
				continue;
			local part = [];
			try
			{
				this[cat](_x, part);
			}
			catch (e)
			{
				this.Errors++;
				::logError(::Contacts.LogPrefix + "rumor category " + cat + ": " + e);
				continue;
			}
			foreach (r in part)
			{
				// A free hint (tier 0) doesn't use up the fuller rumor a paid round would give; the reverse does.
				if (_x.Tier == 0)
					r.Key += "~";
				if ((r.Key in heard) && _x.Day - heard[r.Key] < this.Cfg.RepeatDays)
					continue;
				r.Cat = cat;
				r.W = this.Cfg.Weights[cat] * r.M / part.len();   // a category's weight is shared among its rumors
				ret.push(r);
			}
		}
		return ret;
	}

	function choose( _list )
	{
		if (_list.len() == 0)
			return null;
		local total = 0;
		foreach (r in _list)
			total += ::Math.max(1, (r.W * 100).tointeger());
		local roll = ::Math.rand(1, total);
		foreach (r in _list)
		{
			roll -= ::Math.max(1, (r.W * 100).tointeger());
			if (roll <= 0)
				return r;
		}
		return _list.top();
	}

	// What hearing a rumor changes: it won't be told again soon, and some leave a trail or make someone known.
	function tell( _r, _x )
	{
		local heard = this.st().Heard;
		heard[_r.Key] <- _x.Day;
		if (_x.Tier != 0)
			heard[_r.Key + "~"] <- _x.Day;
		if (heard.len() > 80)
		{
			foreach (k, d in clone heard)
				if (_x.Day - d >= this.Cfg.RepeatDays) delete heard[k];
		}
		if (_r.Do != null)
			_r.Do();
		::Contacts.Debug.log(format("Tavern rumor (%s, tier %d): %s", _r.Cat, _x.Tier, this.plain(_r.Text)));
		return _r;
	}

	// One rumor for this town, told. null: nothing to tell.
	function pick( _town, _paid, _only = null )
	{
		if (::Contacts.Manager.State == null || ::MSU.isNull(_town))
			return null;
		local x = this.context(_town, _paid);
		local r = this.choose(this.candidates(x, _only));
		return r == null ? null : this.tell(r, x);
	}

	// Plain text of one rumor of a category (the older entry points: Intrigue.rumorFor, Talents.fenceRumor).
	function one( _cat, _town, _paid )
	{
		local r = this.pick(_town, _paid, _cat);
		return r == null ? null : this.plain(r.Text);
	}

	function chance( _x )
	{
		return (_x.Paid ? this.Cfg.PaidChance : this.Cfg.FreeChance) + (_x.Friend != null ? this.Cfg.FriendBonus : 0);
	}

	function intro( _tavern, _x )
	{
		if (!_x.Paid)
			return "The patrons talk about this and that.";
		if (_x.Friend != null)
			return this.person(_x.Friend) + "'s people at the bar make room for your company, and tongues loosen.";
		local list = ("PayTavernRumorsIntro" in ::Const.Strings) ? ::Const.Strings.PayTavernRumorsIntro : ["The patrons nod approvingly."];
		return _tavern.buildText(list[::Math.rand(0, list.len() - 1)]);
	}

	// The tavern hook: _vanilla is what vanilla (and Reforged) came up with, _last the rumor before it. Returns the
	// rumor to show. Follows Reforged's guards: nothing new after three rounds, and the free rumor stays as it is.
	// Hardened allows more rounds and puts "[Rumors Given: 1/5]" above the text without keeping that in LastRumor.
	function onRumor( _tavern, _paid, _vanilla, _last )
	{
		if (_vanilla == null || _vanilla == _last || ::Contacts.Manager.State == null)
			return _vanilla;
		if (_tavern.m.RumorsGiven > ("HD_getMaximumRumors" in _tavern ? _tavern.HD_getMaximumRumors() : 3))
			return _vanilla;
		local head = "";
		local kept = _tavern.m.LastRumor;
		if (kept != "" && _vanilla.len() > kept.len() && _vanilla.slice(_vanilla.len() - kept.len()) == kept)
		{
			if (kept == _last)
				return _vanilla;   // the same rumor again under a new heading
			head = _vanilla.slice(0, _vanilla.len() - kept.len());
		}
		local town = _tavern.getSettlement();
		if (::MSU.isNull(town))
			return _vanilla;
		local x = this.context(town, _paid);
		if (::Math.rand(1, 100) > this.chance(x))
			return _vanilla;
		local r = this.choose(this.candidates(x));
		if (r == null)
			return _vanilla;
		this.tell(r, x);
		// Our line is not run through vanilla's buildText: "%" and "{ | }" mean something there.
		local rumor = this.intro(_tavern, x) + "\n\n"
			+ (r.Raw ? r.Text : this.color("\"" + r.Text + "\"", this.Cfg.Colors.Speech)) + "\n\n";
		_tavern.m.LastRumor = rumor;
		local flag = ::Contacts.Contracts.getM(_tavern, "MV_LastRumorFlag", null);   // Modular Vanilla keeps the last rumor across saves
		if (flag != null)
			town.getFlags().set(flag, rumor);
		return head + rumor;
	}
};
