// F10 minimal UI: contact tooltip (MSU nested tooltip), contract "Offered by" extension, opening the town's Contacts screen.
// R10.5: Favor and Influence show as words with a bar; exact numbers only in tooltips.

::Contacts.UI <- {
	InfluenceLabels = ["Minor", "Modest", "Notable", "Powerful", "Eminent"],
	TextColor = "#bcad8c",

	function influenceLabel( _inf )
	{
		local idx = ::Math.max(0, ::Math.min(this.InfluenceLabels.len() - 1, (_inf / 20.0).tointeger()));
		return this.InfluenceLabels[idx];
	}

	function archetypeIcon( _id )
	{
		return _id in ::Contacts.Icons.Archetypes ? ::Contacts.Icons.Archetypes[_id] : null;
	}

	function serviceIcon( _id )
	{
		return _id in ::Contacts.Icons.Services ? ::Contacts.Icons.Services[_id] : null;
	}

	function linkIcon( _kind )
	{
		return _kind in ::Contacts.Icons.Links ? ::Contacts.Icons.Links[_kind] : null;
	}

	// Favor -> vanilla mood mask: <=-60, -40, -20, +20, +40, +80, above.
	function moodIcon( _favor )
	{
		local bounds = [-60.0, -40.0, -20.0, 20.0, 40.0, 80.0];
		local idx = 0;
		while (idx < bounds.len() && _favor >= bounds[idx])
			idx++;
		return ::Contacts.Icons.Moods[idx];
	}

	function traitIcon( _id )
	{
		return _id in ::Contacts.Icons.Traits ? ::Contacts.Icons.Traits[_id] : ::Contacts.Icons.TraitDefault;
	}

	function colorize( _text, _color )
	{
		return "[color=" + _color + "]" + _text + "[/color]";
	}

	function favorColor( _favor, _forEvent = false )
	{
		if (_favor >= 20.0)
			return _forEvent ? ::Const.UI.Color.PositiveEventValue : ::Const.UI.Color.PositiveValue;
		if (_favor <= -20.0)
			return _forEvent ? ::Const.UI.Color.NegativeEventValue : ::Const.UI.Color.NegativeValue;
		return this.TextColor;
	}

	function favorText( _c, _forEvent = false )
	{
		return this.colorize(::Contacts.Manager.getFavorLabel(_c.Favor), this.favorColor(_c.Favor, _forEvent));
	}

	// Event text treats "%name%" as a variable: write "percent" instead of "%".
	function eventSafe( _s )
	{
		return ::String.replace(_s, "%", " percent");
	}

	// Favor changes (Manager.Report entries), one line per known contact, summed: "Name: Open to Friendly (+15)".
	function changeLines( _changes )
	{
		local m = ::Contacts.Manager;
		local ret = [];
		local byUID = {};
		local order = [];
		foreach (ch in _changes)
		{
			if (!(ch.UID in byUID))
			{
				byUID[ch.UID] <- { Delta = 0.0, Before = ch.Before };
				order.push(ch.UID);
			}
			byUID[ch.UID].Delta += ch.Delta;
		}
		foreach (uid in order)
		{
			local c = m.getContact(uid);
			local e = byUID[uid];
			if (c == null || !c.Known || (e.Delta < 1.0 && e.Delta > -1.0))
				continue;
			local delta = (e.Delta >= 0 ? e.Delta + 0.5 : e.Delta - 0.5).tointeger();
			local color = delta >= 0 ? ::Const.UI.Color.PositiveEventValue : ::Const.UI.Color.NegativeEventValue;
			local before = m.getFavorLabel(e.Before);
			local end = m.clampFavor(e.Before + e.Delta);   // bug sweep 2: this change's own end, not today's Favor
			local after = m.getFavorLabel(end);
			ret.push({ id = 20, icon = this.moodIcon(end),
				text = c.Name + ": " + (before == after ? after : before + " to " + after) + " [color=" + color + "](" + (delta >= 0 ? "+" : "") + delta + ")[/color]" });
		}
		return ret;
	}

	// "2 Unhold Hides", "3 Gossamer", "1 Golden Chalice" (vanilla names; mass nouns and plurals stay as they are).
	function counted( _n, _name )
	{
		if (_n == 1)
			return "1 " + _name;
		local last = split(_name, " ").top();
		if (last.slice(-1) == "s" || ["Gossamer", "Hair", "Insignia", "Silverware", "Amber"].find(last) != null)
			return _n + " " + _name;
		return _n + " " + _name + "s";
	}

	// PI: strip markup from names we store or show elsewhere: "[color=#..]X[/color]" -> "X",
	// Reforged's and MSU's nested tooltip links "[Text|Concept.X]" -> "Text".
	// "1 day", "3 days" (review: "1 days" in several texts).
	function days( _n )
	{
		_n = _n.tointeger();
		return _n == 1 ? "1 day" : _n + " days";
	}

	// "1 day left", "3 days left", "last day".
	function daysLeft( _n )
	{
		_n = _n.tointeger();
		return _n <= 0 ? "last day" : this.days(_n) + " left";
	}

	// "wants 2 pelts (you have 0)" + 13 -> "wants 2 pelts (you have 0; 13 days left)", not two brackets in a row.
	function withDays( _text, _n )
	{
		local d = this.daysLeft(_n);
		return _text.len() != 0 && _text.slice(-1) == ")" ? _text.slice(0, -1) + "; " + d + ")" : _text + " (" + d + ")";
	}

	function lowerFirst( _s )
	{
		return _s.len() == 0 ? _s : _s.slice(0, 1).tolower() + _s.slice(1);
	}

	// "a" or "an" for a word (review: "a intrigue").
	function article( _word )
	{
		return _word.len() != 0 && "aeiouAEIOU".find(_word.slice(0, 1)) != null ? "an" : "a";
	}

	function plainText( _s )
	{
		if (typeof _s != "string" || _s.find("[") == null)
			return _s;
		local out = "";
		local i = 0;
		while (i < _s.len())
		{
			local open = _s.find("[", i);
			if (open == null)
			{
				out += _s.slice(i);
				break;
			}
			out += _s.slice(i, open);
			local close = _s.find("]", open);
			if (close == null)
			{
				out += _s.slice(open);
				break;
			}
			local inner = _s.slice(open + 1, close);
			local bar = inner.find("|");
			if (bar != null)
				out += inner.slice(0, bar);   // a tooltip link keeps its text
			// [color=..], [/color], [b] and the like are dropped
			i = close + 1;
		}
		return out;
	}

	function describe( _c )
	{
		local arch = ::Contacts.Archetypes[_c.Archetype].Name;
		local home = ::Contacts.Debug.homeName(_c);
		local faction = ::Contacts.Debug.factionName(_c);
		if (home == "-")
			return arch + " of " + faction;
		return home == faction ? arch + " of " + home : arch + " of " + faction + ", in " + home;
	}

	function traitText( _t )
	{
		local def = ::Contacts.Traits[_t.ID];
		if (_t.ID == "hates_house" && _t.Param != -1)
		{
			local f = ::World.FactionManager.getFaction(_t.Param);
			return "Hates " + (f == null ? "a rival house" : f.getName());
		}
		return def.Name + ": " + def.Desc;
	}

	function knownLinks( _c )
	{
		local m = ::Contacts.Manager;
		local ret = [];
		foreach (l in m.getLinksOf(_c.UID))
		{
			if (!l.Known)
				continue;
			local other = m.getContact(m.otherEnd(l, _c.UID));
			if (other != null && m.nameable(other))   // sweep 3: a known link to someone never met named them
				ret.push({ Contact = other, Kind = m.linkKind(l.Score), Score = l.Score });
		}
		ret.sort(@(_a, _b) _b.Score <=> _a.Score);
		return ret;
	}

	// ---------------------------------------------------------------- tooltips
	function getContactTooltip( _uid )
	{
		local m = ::Contacts.Manager;
		local c = m.getContact(_uid);
		if (c == null || !m.nameable(c))
			return null;   // sweep 3: no card for someone the company may not know of
		local ret = [
			{ id = 1, type = "title", text = c.Name },
			{ id = 2, type = "text", icon = this.archetypeIcon(c.Archetype), text = this.describe(c) }
		];
		if (!c.Known)
		{
			ret.push({ id = 3, type = "hint", icon = "ui/icons/unknown_traits.png", text = "You haven't met him yet. Taking his contract, visiting his town or an introduction will change that." });
			return ret;
		}
		local standing = m.getStanding(c);
		ret.push({ id = 3, type = "progressbar", icon = this.moodIcon(c.Favor), value = (c.Favor + 100.0).tointeger(), valueMax = 200,
			text = format("Favor: %s (%+d)", m.getFavorLabel(c.Favor), c.Favor.tointeger()), style = "morale-slim" });
		ret.push({ id = 4, type = "progressbar", icon = "ui/icons/asset_business_reputation.png", value = c.Influence.tointeger(), valueMax = 100,
			text = format("Influence: %s (%d)", this.influenceLabel(c.Influence), c.Influence.tointeger()), style = "fatigue-slim" });
		ret.push({ id = 5, type = "text", icon = "ui/icons/special.png",
			text = format("Standing: [color=%s]%+d[/color] (Favor plus your relations with %s)", this.favorColor(standing), standing.tointeger(), ::Contacts.Debug.factionName(c)) });

		local hidden = 0;
		foreach (t in c.Traits)
		{
			if (t.Known)
				ret.push({ id = 10, type = "text", icon = this.traitIcon(t.ID), text = this.traitText(t) });
			else
				hidden++;
		}
		if (hidden > 0)
			ret.push({ id = 11, type = "text", icon = "ui/icons/unknown_traits.png", text = hidden == 1 ? "There is something about him you don't know yet" : "There are things about him you don't know yet" });

		if (::Contacts.Life.hasWant(c))
			ret.push({ id = 14, type = "text", icon = ::Contacts.Icons.Want, text = c.Name + " " + this.withDays(::Contacts.Life.wantText(c), ::Contacts.Life.wantDaysLeft(c)) });
		if (::Contacts.Life.hasBounty(c))
			ret.push({ id = 14, type = "text", icon = ::Contacts.Icons.Bounty, text = "[color=" + ::Const.UI.Color.NegativeValue + "]Has put a price on your head[/color]" });
		local writ = ::Contacts.Writs.forFaction(c.FactionID);
		if (writ != null && writ.GiverUID == c.UID)
			ret.push({ id = 14, type = "text", icon = "ui/icons/contract_scroll.png", text = "Your writ from him runs until day " + writ.UntilDay });
		if (("Memory" in c) && c.Memory != null && c.Memory.len() != 0)
		{
			local last = c.Memory[c.Memory.len() - 1];
			ret.push({ id = 15, type = "text", icon = last.Delta > 0.5 ? "ui/icons/mood_06.png" : (last.Delta < -0.5 ? "ui/icons/mood_02.png" : "ui/icons/mood_04.png"),
				text = format("Remembers (day %d): %s", last.Day, last.Text) });
		}

		local links = this.knownLinks(c);
		for (local i = 0; i < ::Math.min(6, links.len()); i++)
			ret.push({ id = 20, type = "text", icon = this.linkIcon(links[i].Kind),
				text = ::Contacts.Mod.Tooltips.parseString("[" + links[i].Contact.Name + "|Contact+" + links[i].Contact.UID + "]") + " (" + links[i].Kind + ")" });
		if (links.len() > 6)
			ret.push({ id = 21, type = "text", icon = "ui/icons/relations.png", text = "... and " + (links.len() - 6) + " more you know of" });
		return ret;
	}

	// R10.3: the card without its title, appended under vanilla's portrait tooltip (name + "Lord of ...").
	function getPortraitTooltipExtra( _entityId )
	{
		local c = ::Contacts.Manager.getContactByEntity(::Tactical.getEntityByID(_entityId));
		if (c == null)
			return null;
		local card = this.getContactTooltip(c.UID);
		if (card == null)
			return null;
		card.remove(0);
		return card;
	}

	// R10.4: Favor dot on the town contract list. Known patrons only; the contract tooltip has the details.
	BadgeColors = { Good = "#3fa53f", Neutral = "#c8b88a", Bad = "#c03030" },

	function addContractBadges( _settlement, _ui )
	{
		if (!("Contracts" in _ui) || ::Contacts.Manager.State == null)
			return;
		local m = ::Contacts.Manager;
		local contracts = _settlement.getContracts();
		foreach (entry in _ui.Contracts)
		{
			foreach (contract in contracts)
			{
				if (contract.getID() != entry.ID)
					continue;
				local c = m.getContact(::Contacts.Contracts.getPatronUID(contract));
				if (c != null && c.Known)
				{
					local color = c.Favor >= 20.0 ? this.BadgeColors.Good : (c.Favor <= -20.0 ? this.BadgeColors.Bad : this.BadgeColors.Neutral);
					entry.ContactsBadge <- { Color = color, Label = m.getFavorLabel(c.Favor), MoodIcon = this.moodIcon(c.Favor) };
				}
				break;
			}
		}
	}

	// R10.3: relations screen portraits: the faction's own people first, plus type and mood for known contacts.
	function decorateRelationsData( _ui )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || !("Factions" in _ui))
			return;
		foreach (f in _ui.Factions)
		{
			// Slice 2c: the company's rank with this house or city-state, and what it brings.
			local fac = ("ID" in f) ? ::World.FactionManager.getFaction(f.ID) : null;
			local rt = fac == null ? null : ::Contacts.Ranks.rankText(fac);
			if (rt != null && ::Contacts.Ranks.get(fac.getID()) > 0 && ("Description" in f))
			{
				local rank = ::Contacts.Ranks.get(fac.getID());
				local perks = rank == 0 ? "" : ": " + ::Contacts.Ranks.perkLines(fac, rank).reduce(@(_a, _b) _a + "; " + _b);
				// HTML, not BBCode: vanilla's relations screen inserts the description as it is (bug sweep 2: raw tags showed).
				f.Description = "<span style=\"color:" + ::Const.UI.Color.PositiveEventValue + "\">" + rt + perks + "</span><br/><br/>" + f.Description;
			}
			if (!("Characters" in f))
				continue;
			local own = [];
			local extras = [];
			foreach (ch in f.Characters)
			{
				local c = m.getContactByEntity(::Tactical.getEntityByID(ch.ID));
				if (c != null && !m.nameable(c))
					continue;   // sweep 3: the hidden cast of every town was shown and named from day 1
				if (c != null)
				{
					ch.Contacts <- {
						UID = c.UID,
						Known = c.Known,
						TypeIcon = this.archetypeIcon(c.Archetype),
						MoodIcon = c.Known ? this.moodIcon(c.Favor) : null
					};
				}
				if (c != null && c.IsExtra)
					extras.push(ch);
				else
					own.push(ch);
			}
			own.extend(extras);
			f.Characters = own;
		}
	}

	// Council #19 / #2: map tooltips. Settlements list the contacts you know there; stamped parties name their owner.
	function getMapTooltipExtra( _e )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return null;
		local flags = _e.getFlags();
		if (flags.has("Contacts.Owner"))
		{
			local text = ::Contacts.Battle.describeParty(_e);
			if (text == null)
				return null;
			local c = ::Contacts.Battle.ownerOf(_e);
			return [{ id = 7730, type = "text", icon = c != null && c.Known ? this.moodIcon(c.Favor) : "ui/icons/relations.png", text = text }];
		}
		if (!::isKindOf(_e, "settlement"))
			return null;
		local sid = _e.getID();
		local here = m.contactsWhere(@(_c) _c.Known && _c.HomeID == sid);
		local unknown = m.contactsWhere(@(_c) !_c.Known && _c.HomeID == sid).len();
		if (here.len() == 0 && unknown == 0)
			return null;
		here.sort(@(_a, _b) _b.Favor <=> _a.Favor);
		local ret = [];
		for (local i = 0; i < ::Math.min(5, here.len()); i++)
		{
			local c = here[i];
			local extra = ::Contacts.Life.hasBounty(c) ? ", hunting you" : (::Contacts.Life.hasWant(c) ? ", wants something" : "");
			ret.push({ id = 7731, type = "text", icon = this.moodIcon(c.Favor), text = c.Name + " (" + m.getFavorLabel(c.Favor) + extra + ")" });
		}
		if (here.len() > 5)
			ret.push({ id = 7732, type = "text", icon = "ui/icons/relations.png", text = "... and " + (here.len() - 5) + " more you know" });
		if (unknown > 0)
			ret.push({ id = 7733, type = "text", icon = "ui/icons/unknown_traits.png", text = unknown + (unknown == 1 ? " person of note here you haven't met" : " people of note here you haven't met") });
		return ret;
	}

	// Appended to Reforged's "Offered by ..." contract text (R10.4, C3: extend, don't replace).
	function getOfferedByExtra( _contract )
	{
		local m = ::Contacts.Manager;
		local c = m.getContact(::Contacts.Contracts.getPatronUID(_contract));
		if (c == null)
			return "";
		local link = ::Contacts.Mod.Tooltips.parseString("[" + c.Name + "|Contact+" + c.UID + "]");
		if (!c.Known)
			return "\n" + link + " is someone you haven't met yet.";
		local ret = format("\nYour contact %s is %s toward you (Standing %+d).", link, this.favorText(c), m.getStanding(c).tointeger());
		if (_contract.m.Flags != null && _contract.m.Flags.has("Contacts.Private"))
			ret += "\nA private job: better pay, and more at stake with " + c.Name + " either way.";
		local t = m.getContact(::Contacts.Contracts.getTargetUID(_contract));
		if (t != null && t.UID != c.UID)
		{
			local k = m.linkKey(c.UID, t.UID);
			local rel = "";
			if (k in m.State.Links)
			{
				m.State.Links[k].Known = true;   // shown here, so known from now on, as papers do (sweep 5)
				rel = " (" + m.linkKind(m.State.Links[k].Score) + " of " + c.Name + ")";
			}
			ret += "\nAgainst: " + ::Contacts.Mod.Tooltips.parseString("[" + t.Name + "|Contact+" + t.UID + "]") + rel + ". " + t.Name + " will not forget it.";
		}
		foreach (t in c.Traits)
		{
			local def = ::Contacts.Traits[t.ID];
			if (t.Known && (("PayMult" in def) || ("TimeoutMult" in def)))
				ret += "\n" + def.Name + ": " + def.Desc + ".";
		}
		return ret;
	}

	// ---------------------------------------------------------------- the town's Contacts screen (town_screen.nut)
	// The character screen opened from town leaves the town screen up, and a dialog shown then went underneath it and
	// trapped the player (bug sweep 2).
	function characterScreenUp()
	{
		local cs = ::Contacts.Contracts.getM(::World.State, "CharacterScreen", null);
		return cs != null && (cs.isVisible() || cs.isAnimating());
	}

	// Whether the town's Contacts screen is up (or waiting behind an event or the character screen).
	function townScreenOpen()
	{
		local ts = ::MSU.isNull(::World.State) ? null : ::World.State.getTownScreen();
		return ts != null && ts.isVisible() && ts.Contacts_isDialogOpen();
	}

	// _uid: who to show (-1: whoever was selected last on this visit, or the screen's pick). Returns whether they're now on screen.
	function openTownScreen( _town, _uid = -1 )
	{
		if (::MSU.isNull(_town) || ::Contacts.Manager.State == null)
			return false;
		// Only while the company is still in that town with its screen up (bug sweep 2: a summons opened 0.7 s after
		// entering could land on the world map, or under the character screen).
		local state = ::World.State;
		local here = state.getCurrentTown();
		local ts = state.getTownScreen();
		if (::MSU.isNull(here) || here.getID() != _town.getID() || ts == null || !ts.isVisible() || this.characterScreenUp())
			return false;
		if (::World.Events.m.ActiveEvent != null || state.m.EventScreen.isVisible() || state.m.EventScreen.isAnimating() || ts.isAnimating())
			return false;
		::Contacts.Manager.ensureSynced("contacts button");
		if (ts.Contacts_isDialogOpen())
			return _uid == -1 || ts.Contacts_showDialog(_uid);
		// Over a shop (Ctrl+Shift+6 works there too): closing goes back to it.
		local before = ts.m.LastActiveModule;
		if (!ts.Contacts_showDialog(_uid))
			return false;
		state.getMenuStack().push(function() {
			local screen = this.getTownScreen();
			::Contacts.safeCall("contacts dialog closed", @() screen.m.ContactsDialogModule.onClosed());   // whatever happens, the town comes back
			if (before == null)
				return screen.showMainDialog();
			screen.m.LastActiveModule = before;
			screen.showLastActiveDialog();
		}, function() {
			return !this.getTownScreen().isAnimating();
		});
		return true;
	}

	// Someone who sent for you steps up shortly after you enter, once you're on the town's own page: not over a town
	// event, a news dialog or a shop, however long you take there. If you open the screen yourself first, it opens on them.
	function callToTownScreen( _town, _uid )
	{
		local ts = ::World.State.getTownScreen();
		if (ts != null && ts.m.ContactsDialogModule != null)
			ts.m.ContactsDialogModule.m.SelectedUID = _uid;
		this.stepUpSoon(_town, _uid, 700);
	}

	function stepUpSoon( _town, _uid, _delay )
	{
		::Time.scheduleEvent(::TimeUnit.Real, _delay, function( _t ) {
			::Contacts.safeCall("summons", function() {
				if (::MSU.isNull(::World.State) || ::MSU.isNull(_town))
					return;
				local here = ::World.State.getCurrentTown();
				local ts = ::World.State.getTownScreen();
				if (::MSU.isNull(here) || here.getID() != _town.getID() || ts == null || ts.Contacts_isDialogOpen())
					return;   // gone again, or already talking
				if (ts.m.LastActiveModule != null || !::Contacts.UI.openTownScreen(_town, _uid))
					::Contacts.UI.stepUpSoon(_town, _uid, 500);
			});
		}, null);
	}

	// ---------------------------------------------------------------- queued dialogs
	// "Word travels" (synthesis A5), news (deaths, bounties, favors returned) and hunter ambushes are shown once the
	// screen is free. Ambushes and bounty warnings wait for the world map (vanilla fires its ambushes there too).
	Queue = [],
	QueuedHunters = {},   // runtime: bounty warnings and ambushes already queued this session (keys "warn<uid>", "hunt<uid>")

	function queueWordTravels( _changes, _patronUID, _contractName, _outcome )
	{
		if (_changes == null || _changes.len() == 0)
			return;
		this.enqueue({ Kind = "report", WorldOnly = false, Data = { Changes = _changes, PatronUID = _patronUID, Contract = _contractName, Outcome = _outcome } });
	}

	function queueNews( _news, _worldOnly )
	{
		this.enqueue({ Kind = "news", WorldOnly = _worldOnly, Data = _news });
	}

	function queueHunters( _uid )
	{
		local key = "hunt" + _uid;
		if (key in this.QueuedHunters)
			return;
		this.QueuedHunters[key] <- true;
		this.enqueue({ Kind = "hunters", WorldOnly = true, Data = { UID = _uid } });
	}

	function enqueue( _item )
	{
		_item.Tries <- 0;
		_item.Since <- ::Time.getRealTimeF();   // aged in real time (bug sweep: counting calls gave up in ~5 s)
		this.Queue.push(_item);
		if (this.Queue.len() == 1)
			this.scheduleQueueCheck();
	}

	// Called every world frame (world_state.onUpdate): timers scheduled while the game switches between battle and
	// map can be dropped, so the queue is also pumped from here, at most twice a second.
	LastPump = 0.0,

	function pumpQueue()
	{
		if (this.Queue.len() == 0)
			return;
		local now = ::Time.getRealTimeF();
		if (now - this.LastPump < 0.5)
			return;
		this.LastPump = now;
		this.tryShowQueued();
	}

	// One pending check at a time (bug sweep: every call used to start another self-renewing timer chain).
	CheckPending = false,
	CheckPendingSince = 0.0,

	function scheduleQueueCheck()
	{
		if (this.CheckPending && ::Time.getRealTimeF() - this.CheckPendingSince < 2.0)
			return;   // a pending timer can be dropped between map and battle: after 2 s, schedule a fresh one
		this.CheckPending = true;
		this.CheckPendingSince = ::Time.getRealTimeF();
		::Time.scheduleEvent(::TimeUnit.Real, 400, function( _tag ) {
			::Contacts.UI.CheckPending = false;
			::Contacts.safeCall("dialog queue", @() ::Contacts.UI.tryShowQueued());
		}, null);
	}

	function tryShowQueued()
	{
		if (this.Queue.len() == 0 || ::MSU.isNull(::World.State) || ::Contacts.Manager.State == null)
		{
			this.Queue = [];
			return;
		}
		local state = ::World.State;
		local battle = ::Tactical.isVisible() || ::Tactical.isActive()   // never in the middle of a battle
			|| (::LoadingScreen != null && (::LoadingScreen.isVisible() || ::LoadingScreen.isAnimating()));   // nor over a loading screen (bug sweep)
		local busy = battle || ::World.Events.m.ActiveEvent != null || state.m.EventScreen.isVisible() || state.m.EventScreen.isAnimating()
			|| this.characterScreenUp() || this.townScreenOpen();   // news waits until the player is done talking
		local ev = ::World.Events.m.ActiveEvent;
		local ours = ev != null && ev.getID().find("event.contacts") == 0;   // reading one of our own dialogs
		local townScreen = state.getTownScreen();
		// In town only while its screen is up for real: after Leave it stays "visible" through its fade with no town,
		// and a dialog shown then opened over the map unpaused (sweep 3).
		local leaving = townScreen != null && (townScreen.isVisible() || townScreen.isAnimating()) && (townScreen.isAnimating() || ::MSU.isNull(state.getCurrentTown()));
		busy = busy || leaving;
		local inTown = townScreen != null && townScreen.isVisible() && !leaving;
		// On the map, any other screen up (pause menu, relations, the pre-battle dialog, the ledger) holds the queue
		// and its clock (sweep 4: items ran out behind them).
		busy = busy || (!inTown && state.getMenuStack().hasBacksteps());
		// The first item that can show here: world-only items (ambushes, bounty warnings) wait for the map
		// without holding up news that can show in town.
		local index = -1;
		if (!busy)
		{
			foreach (i, it in this.Queue)
			{
				if (inTown ? !it.WorldOnly : !state.getMenuStack().hasBacksteps())
				{
					index = i;
					break;
				}
			}
		}
		if (index == -1)
		{
			// Reports and news give up after 30 real seconds (the log has every change), not counting time the player
			// spends reading one of our own dialogs; world-only items wait as long as it takes.
			local now = ::Time.getRealTimeF();
			for (local i = this.Queue.len() - 1; i >= 0; i--)
			{
				local it = this.Queue[i];
				it.Tries++;
				if (!("Since" in it) || ours || busy)
					it.Since <- now;   // only time it could have shown counts (sweep 3: it ran out behind vanilla screens)
				else if (!it.WorldOnly && now - it.Since >= 30.0)
					this.Queue.remove(i);
			}
			if (this.Queue.len() != 0)
				this.scheduleQueueCheck();
			return;
		}
		local item = this.Queue.remove(index);
		// Review fix: hunters and warnings queued before a Pardon (or a writ bought back, or a grudge that cooled)
		// are dropped once the price on your head is gone.
		local bountyUID = item.Kind == "hunters" ? item.Data.UID : ((item.Kind == "news" && ("WarnUID" in item.Data)) ? item.Data.WarnUID : -1);
		if (bountyUID != -1)
		{
			local bc = ::Contacts.Manager.getContact(bountyUID);
			if (bc == null || !::Contacts.Life.hasBounty(bc))
			{
				local key = (item.Kind == "hunters" ? "hunt" : "warn") + bountyUID;
				if (key in this.QueuedHunters)
					delete this.QueuedHunters[key];
				if (this.Queue.len() != 0)
					this.scheduleQueueCheck();
				return;
			}
		}
		local ev = null;
		if (item.Kind == "report")
		{
			ev = ::new("scripts/events/contacts/contacts_report_event");
			ev.setReport(item.Data);
		}
		else
		{
			ev = ::new("scripts/events/contacts/contacts_news_event");
			ev.setNews(item.Kind, item.Data);
		}
		ev.m.SavedLastEventID = ::World.Events.m.LastEventID;
		::World.Events.m.ActiveEvent = ev;
		ev.fire();
		if (inTown)
			state.showEventScreenFromTown(ev, false, true);
		else if (!state.showEventScreen(ev, false, true))
		{
			::World.Events.m.ActiveEvent = null;
			ev.clear();
			this.Queue.insert(index, item);
		}
		if (this.Queue.len() != 0)
			this.scheduleQueueCheck();
	}
};
