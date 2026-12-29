// R10.1 town "Contacts" panel, built on the vanilla event dialog: A lists the contacts here, B shows one contact
// with their services, C shows a service result. Lives outside scripts/events/events/ so it never fires at random.
// Uses the event screen's own features: titled icon lists (getUIList), button icons/tooltips, and Reforged's
// portrait hover card (it finds actors stored in this.m).
this.contacts_meeting_event <- this.inherit("scripts/events/event", {
	m = {
		Town = null,
		ContactUID = -1,
		Result = null,
		UsedService = false,
		SavedLastEventID = null,
		Page = 0,
		Lists = [],
		Actor0 = null,     // portrait actors: Reforged's RF_getUICharacterTooltipID scans this.m for actors
		Actor1 = null,
		Offer = [],        // E: the stash items offered on this visit (cleared in onClear)
		Trade = [],        // E/F: what they'd take, grouped (D87)
		TradePage = 0,
		TradeKey = "",
		ServicePage = 0    // D: which four services get buttons
	},

	PageSize = 4,          // the event footer handles at most 6 buttons: 4 people + "Others here" + "Leave"

	function create()
	{
		this.m.ID = "event.contacts_meeting";
		this.m.Title = "Contacts";
		this.m.IsSpecial = true;
		this.m.Screens = [];   // a new instance per visit: don't append to an array shared through the class
		this.m.Lists = [];
		foreach (id in ["A", "B", "C", "D", "E", "F"])
		{
			this.m.Screens.push({
				ID = id,
				Text = "",
				Image = "",
				List = [],
				Characters = [],
				Banner = [],
				Options = [],
				function start( _event )
				{
					_event.buildScreen(this);
				}
			});
		}
	}

	function setTown( _town )
	{
		this.m.Town = _town;   // held only while the dialog is open; cleared in onClear
	}

	function onUpdateScore()
	{
		this.m.Score = 0;
	}

	function onDetermineStartScreen()
	{
		return this.m.ContactUID != -1 ? "B" : "A";
	}

	function onPrepareVariables( _vars )
	{
		_vars.push(["townname", ::MSU.isNull(this.m.Town) ? "" : this.m.Town.getName()]);
	}

	// Several titled lists (vanilla's convertEventToUIData renders each one).
	function getUIList()
	{
		return this.m.Lists.len() != 0 ? this.m.Lists : this.event.getUIList();
	}

	function onClear()
	{
		if (this.m.UsedService)
			::Contacts.UI.refreshTownScreenSoon();
		if (this.m.SavedLastEventID != null)
			::World.Events.m.LastEventID = this.m.SavedLastEventID;   // vanilla set it to ours just before clear()
		this.m.SavedLastEventID = null;
		this.m.Town = null;
		this.m.ContactUID = -1;
		this.m.Result = null;
		this.m.UsedService = false;
		this.m.Trade = [];      // item references don't outlive the dialog
		this.m.TradeKey = "";
		this.m.Page = 0;
		this.m.Lists = [];
		this.m.Actor0 = null;
		this.m.Actor1 = null;
		this.m.Offer = [];
	}

	// ---------------------------------------------------------------- screens
	function buildScreen( _screen )
	{
		this.m.Lists = [];
		this.m.Actor0 = null;
		this.m.Actor1 = null;
		local box = { Done = false };
		local self = this;
		::Contacts.safeCall("meeting screen " + _screen.ID, function() {
			switch (_screen.ID)
			{
				case "A": self.buildList(_screen); break;
				case "B": self.buildContact(_screen); break;
				case "C": self.buildResult(_screen); break;
				case "D": self.buildServices(_screen); break;
				case "E": self.buildOffer(_screen); break;
				case "F": self.buildTradeItem(_screen); break;
			}
			box.Done = true;
		});
		if (!box.Done)
		{
			_screen.Text = "Something went wrong. The details are in the log.";
			_screen.Options = [this.leaveOption()];
		}
	}

	function leaveOption()
	{
		return { Text = "Leave.", function getResult( _event ) { return 0; } };
	}

	function addList( _title, _items )
	{
		if (_items.len() != 0)
			this.m.Lists.push({ title = _title, items = _items, fixed = false });
	}

	function setPortrait( _c, _screen, _slot )
	{
		local e = ::Contacts.Manager.getEntity(_c);
		if (e == null)
			return;
		_screen.Characters.push(e.getImagePath());
		this.m[_slot == 0 ? "Actor0" : "Actor1"] = e;
	}

	function setBanner( _c, _screen )
	{
		local f = ::World.FactionManager.getFaction(_c.FactionID);
		local kind = f == null ? null : ::Contacts.Manager.kindOf(f);
		if (kind == ::Const.FactionType.NobleHouse || kind == ::Const.FactionType.OrientalCityState)
			_screen.Banner = f.getUIBanner();
	}

	// A: who is here
	function buildList( _screen )
	{
		local ui = ::Contacts.UI;
		local contacts = ::Contacts.Services.getTownContacts(this.m.Town);
		local text = "[img]gfx/ui/events/event_20.png[/img]";
		if (contacts.len() == 0)
		{
			_screen.Text = text + "You ask around %townname%, but nobody of note here knows the %companyname% yet. Take work here and your name will get around.";
			_screen.Options.push(this.leaveOption());
			return;
		}
		_screen.Text = text + "Word spreads that the %companyname% is in %townname%. These people know you and will hear you out.";

		local items = [];
		foreach (i, c in contacts)
		{
			local ready = 0;
			foreach (id in ::Contacts.Config.ServiceOrder)
				ready += ::Contacts.Services.getStatus(c, id, this.m.Town).Available ? 1 : 0;
			items.push({ id = 10 + i, icon = ui.archetypeIcon(c.Archetype),
				text = c.Name + ", " + ::Contacts.Archetypes[c.Archetype].Name.tolower() + ": " + ui.favorText(c, true)
					+ (ready > 0 ? " (" + ready + " ready)" : "") + (::Contacts.Life.hasWant(c) ? ", wants something" : "") });
		}
		local unknown = ::Contacts.Services.countUnknownHere(this.m.Town);
		if (unknown > 0)
			items.push({ id = 9, icon = "ui/icons/unknown_traits.png",
				text = (unknown == 1 ? "Someone else here works out of sight." : unknown + " others here work out of sight.") + " One of these people could introduce you." });
		this.addList("People who know you", items);
		this.addList("Recent news", ::Contacts.Chronicle.listItems(4, this.m.Town));   // slice 2c, council #10

		local paged = contacts.len() > this.PageSize + 1;
		local pages = paged ? ((contacts.len() + this.PageSize - 1) / this.PageSize) : 1;
		local page = this.m.Page % pages;
		local from = paged ? page * this.PageSize : 0;
		local to = paged ? ::Math.min(contacts.len(), from + this.PageSize) : contacts.len();
		for (local i = from; i < to; i++)
		{
			_screen.Options.push({
				Text = "Speak with " + contacts[i].Name + ".",
				Tooltip = ui.getContactTooltip(contacts[i].UID),
				UID = contacts[i].UID,
				function getResult( _event )
				{
					_event.m.ContactUID = this.UID;
					return "B";
				}
			});
		}
		if (paged)
		{
			_screen.Options.push({
				Text = format("Others here… (%d of %d)", page + 1, pages),
				function getResult( _event )
				{
					_event.m.Page++;
					return "A";
				}
			});
		}
		_screen.Options.push(this.leaveOption());
	}

	// B: one contact
	function buildContact( _screen )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local svc = ::Contacts.Services;
		local c = m.getContact(this.m.ContactUID);
		if (c == null)
		{
			_screen.Text = "They are gone.";
			_screen.Options = [this.leaveOption()];
			return;
		}
		this.setPortrait(c, _screen, 0);
		this.setBanner(c, _screen);

		local standing = m.getStanding(c);
		// No scene picture here: the portrait sits in the header, and the picture would push the lists below the fold.
		_screen.Text = ui.colorize(c.Name, ui.TextColor) + ", " + ui.describe(c) + ".\n"
			+ "Favor: " + ui.favorText(c, true) + "  |  Influence: " + ui.influenceLabel(c.Influence)
			+ "  |  Standing: " + ui.colorize(format("%+d", standing.tointeger()), ui.favorColor(standing, true));
		// Slice 2c: your rank with their house (sponsors only), and what they say when you walk in (council #18).
		if (::Contacts.Config.Ranks.FullSponsors.find(c.Archetype) != null || ::Contacts.Config.Ranks.LowSponsors.find(c.Archetype) != null)
		{
			local rt = ::Contacts.Ranks.rankText(::World.FactionManager.getFaction(c.FactionID));
			if (rt != null)
				_screen.Text += "\nRank: " + ui.eventSafe(rt);
		}
		_screen.Text += "%SPEECH_ON%" + ui.eventSafe(::Contacts.Voices.greeting(c)) + "%SPEECH_OFF%";

		// what you know of them
		local items = [];
		local hidden = 0;
		foreach (t in c.Traits)
		{
			if (t.Known)
				items.push({ id = 10, icon = ui.traitIcon(t.ID), text = (ui.traitText(t)) });
			else
				hidden++;
		}
		if (hidden > 0)
			items.push({ id = 11, icon = "ui/icons/unknown_traits.png", text = "There is more to them than you know." });
		this.addList("What you know of them", items);

		// M4: what they want from you, and whether they want you dead
		local life = ::Contacts.Life;
		items = [];
		if (life.hasWant(c))
			items.push({ id = 15, icon = ::Contacts.Icons.Want, text = (c.Name + " " + ui.withDays(life.wantText(c), life.wantDaysLeft(c))) });
		if (life.hasBounty(c))
		{
			local wt = ::Contacts.Intrigue.warrantText(c);   // pass 3c: the warrant and its champion
			items.push({ id = 16, icon = ::Contacts.Icons.Bounty, text = wt != null ? (wt) : "Has put a price on your head. Hunters are on their way." });
		}
		// Pass 3c: schemes you've heard of, and contested seats.
		local I = ::Contacts.Intrigue;
		local against = I.schemeAgainst(c.UID);
		local by = I.schemeBy(c.UID);
		local contest = I.contestOf(c.UID);
		foreach (s in [against, by])
		{
			local text = s != null && s.Heard ? I.schemeText(s) : "";
			if (text != "")   // empty when one side has died (sweep 4: an empty row)
				items.push({ id = 18, icon = ::Contacts.Icons.Bounty, text = text });
		}
		if (contest != null)
		{
			local other = m.getContact(contest.Heir == c.UID ? contest.Claimant : contest.Heir);
			items.push({ id = 19, icon = ::Contacts.Icons.Services.Rank, text = (format("Contesting %s's seat with %s (%s)%s", contest.Seat, other == null ? "a rival" : other.Name,
				ui.daysLeft(contest.EndDay - ::World.getTime().Days), contest.Backed == -1 ? "" : (contest.Backed == c.UID ? "; you back them" : "; you back their rival"))) });
		}
		local feud = ::Contacts.Feuds.feudOf(c.UID);   // pass 3a
		if (feud != null)
			items.push({ id = 17, icon = "ui/icons/warning.png", text = (::Contacts.Feuds.describe(feud)) });
		this.addList("What they want", items);
		// Pass 3c: one intrigue action, if there is one (warn the target, help the schemer, back a claim).
		if (against != null && against.Heard && !against.Warned && !against.Abetted && m.getContact(against.A) != null)
		{
			local a = m.getContact(against.A);
			_screen.Options.push({ Text = m.nameable(a) ? "Warn them about " + a.Name + "." : "Warn them someone is scheming against them.", SchemeID = against.ID,
				function getResult( _event ) { return _event.intrigue("warn", this.SchemeID); } });
		}
		else if (by != null && by.Heard && !by.Warned && !by.Abetted && m.getContact(by.B) != null)
		{
			local b = m.getContact(by.B);
			_screen.Options.push({ Text = "Offer to help against " + (m.nameable(b) ? b.Name : "their rival") + ".", SchemeID = by.ID,
				function getResult( _event ) { return _event.intrigue("abet", this.SchemeID); } });
		}
		else if (contest != null && contest.Backed == -1)
		{
			_screen.Options.push({ Text = "Back their claim to " + contest.Seat + "'s seat.", Who = c.UID,
				function getResult( _event ) { return _event.intrigue("back", this.Who); } });
		}

		// PF: the footer holds the hand-over, then the two doors: services and gifts.
		if (life.hasWant(c) && c.Want.Type == "gift" && ::World.Assets.getMoney() >= c.Want.Crowns)
		{
			_screen.Options.push({
				Text = format("Give them %d crowns.", c.Want.Crowns),
				function getResult( _event )
				{
					return _event.giveGift();
				}
			});
		}
		else if (::Contacts.Stash.canHandOver(c))
		{
			_screen.Options.push({
				Text = ::Contacts.Stash.handOverText(c.Want),
				function getResult( _event )
				{
					return _event.handOver();
				}
			});
		}

		// services: a summary here, the details behind "What can you do for me?"
		items = [];
		local ready = [];
		local readyIDs = [];
		foreach (id in ::Contacts.Config.ServiceOrder)
		{
			if (svc.getStatus(c, id, this.m.Town).Available)
			{
				ready.push(svc.getDef(id).Name);
				readyIDs.push(id);
			}
		}
		if (ready.len() != 0)
			items.push({ id = 20, icon = ui.serviceIcon(readyIDs[0]),
				text = ui.colorize(ready.len() + " ready", ::Const.UI.Color.PositiveEventValue) + ": " + (ready.reduce(@(_a, _b) _a + ", " + _b)) });
		else
			items.push({ id = 21, icon = "ui/icons/days_wounded.png", text = "Nothing right now. Ask to hear why." });
		this.addList("What they can do for you", items);
		_screen.Options.push({
			Text = ready.len() != 0 ? format("What can you do for me? (%d ready)", ready.len()) : "What can you do for me?",
			function getResult( _event ) { _event.m.ServicePage = 0; return "D"; }
		});
		if (::Contacts.Trade.groups(c).len() != 0)   // D87: sell or give, item by item
			_screen.Options.push({ Text = "Trade with them…", function getResult( _event ) { _event.m.TradePage = 0; return "E"; } });

		// people they know
		items = [];
		local links = ui.knownLinks(c);
		for (local i = 0; i < ::Math.min(5, links.len()); i++)
			items.push({ id = 30, icon = ui.linkIcon(links[i].Kind), text = links[i].Contact.Name + " (" + links[i].Kind + ")" });
		if (links.len() > 5)
			items.push({ id = 31, icon = "ui/icons/relations.png", text = "... and " + (links.len() - 5) + " more" });
		foreach (t in ::Contacts.People.brosOf(c.UID))   // pass 3b: brothers who know them
			items.push({ id = 32, icon = "ui/icons/asset_brothers.png", text = "In your company: " + t.Bro.getName() + " (" + t.Kind + ")" });
		this.addList("People they know", items);

		if (_screen.Options.len() < 5)
			_screen.Options.push({ Text = "Speak with someone else.", function getResult( _event ) { return "A"; } });
		_screen.Options.push(this.leaveOption());
	}

	// Pass 3c: warn, abet, or back a claim.
	function intrigue( _what, _arg )
	{
		local I = ::Contacts.Intrigue;
		local box = { Result = null };
		::Contacts.safeCall("intrigue " + _what, function() {
			if (_what == "back")
			{
				local k = I.contestOf(_arg);
				if (k != null)
					box.Result = I.back(k, _arg);
				return;
			}
			foreach (s in I.schemes())
			{
				if (s.ID == _arg)
					box.Result = _what == "warn" ? I.warn(s) : I.abet(s);
			}
		});
		this.m.Result = box.Result != null ? box.Result : { Text = "It's too late for that now.", List = [] };
		this.m.UsedService = true;
		return "C";
	}

	// D: what they can do for you (Pardon first when it's available: a price on your head is the most urgent thing to settle)
	function buildServices( _screen )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local svc = ::Contacts.Services;
		local c = m.getContact(this.m.ContactUID);
		if (c == null)
		{
			_screen.Text = "They are gone.";
			_screen.Options = [this.leaveOption()];
			return;
		}
		this.setPortrait(c, _screen, 0);
		this.setBanner(c, _screen);
		_screen.Text = "You ask " + ui.colorize(c.Name, ui.TextColor) + " what they can do for the company.\n"
			+ "Favor: " + ui.favorText(c, true) + "  |  Influence: " + ui.influenceLabel(c.Influence);
		local items = [];
		local order = clone ::Contacts.Config.ServiceOrder;
		if (svc.getStatus(c, "Pardon", this.m.Town).Available)
		{
			order.remove(order.find("Pardon"));
			order.insert(0, "Pardon");
		}
		// Review fix: the footer holds six buttons, so ready services come four to a page, with "More…" and "Back"
		// (they used to stop at four, and the rest said "ask on your next visit", which never helped).
		local statuses = {};
		local readyIDs = [];
		order = order.filter(@(_i, _id) svc.offers(c, _id));   // only what this kind of contact can ever do
		foreach (id in order)
		{
			statuses[id] <- svc.getStatus(c, id, this.m.Town);
			if (statuses[id].Available)
				readyIDs.push(id);
		}
		local pages = ::Math.max(1, (readyIDs.len() + 3) / 4);
		local page = this.m.ServicePage % pages;
		local onPage = readyIDs.slice(page * 4, ::Math.min(readyIDs.len(), page * 4 + 4));
		foreach (id in order)
		{
			local def = svc.getDef(id);
			local st = statuses[id];
			if (st.Available && onPage.find(id) == null)
			{
				items.push({ id = 22, icon = ui.serviceIcon(id), text = def.Name + ": " + ui.colorize("ready", ::Const.UI.Color.PositiveEventValue) + " (" + this.costText(st) + "; under More)" });
			}
			else if (st.Available)
			{
				items.push({ id = 20, icon = ui.serviceIcon(id),
					text = def.Name + ": " + ui.colorize("ready", ::Const.UI.Color.PositiveEventValue) + " (" + this.costText(st) + ")" });
				_screen.Options.push({
					Text = def.Verb + " (" + this.costText(st) + ").",
					Tooltip = this.serviceTooltip(c, id, st),
					Service = id,
					function getResult( _event )
					{
						return _event.useService(this.Service);
					}
				});
			}
			else
			{
				items.push({ id = 21, icon = ui.serviceIcon(id), text = def.Name + ": " + st.Reason });
			}
		}
		this.addList("What they can do for you", items);
		if (pages > 1)
			_screen.Options.push({ Text = format("More… (%d of %d)", page + 1, pages), function getResult( _event ) { _event.m.ServicePage++; return "D"; } });
		_screen.Options.push({ Text = "Back.", function getResult( _event ) { return "B"; } });
		if (pages == 1)
			_screen.Options.push(this.leaveOption());
	}

	// "6 Favor, 300 crowns", "no Favor", "no Favor, 200 crowns" (review: free services said "0 Favor").
	function costText( _st )
	{
		local favor = (_st.FavorCost + 0.5).tointeger();
		local t = favor > 0 ? favor + " Favor" : "no Favor";
		return _st.Crowns > 0 ? t + ", " + _st.Crowns + " crowns" : t;
	}

	// E: offer something from your stores (PF, council #5). Up to 5 items, best match first, ranked only by what
	// you could know of their tastes.
	// D87: what they'd take from your stores, grouped by kind, four to a page. Pick one to see what it earns.
	function buildOffer( _screen )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local c = m.getContact(this.m.ContactUID);
		if (c == null)
		{
			_screen.Text = "They are gone.";
			_screen.Options = [this.leaveOption()];
			return;
		}
		this.setPortrait(c, _screen, 0);
		this.setBanner(c, _screen);
		this.m.Trade = ::Contacts.Trade.groups(c);
		local size = ::Contacts.Config.Trade.PageSize;
		local pages = ::Math.max(1, (this.m.Trade.len() + size - 1) / size);
		local page = this.m.TradePage % pages;
		local from = page * size;
		local to = ::Math.min(this.m.Trade.len(), from + size);
		_screen.Text = "You have the wagon opened and let " + ui.colorize(c.Name, ui.TextColor) + " look over what the company carries. Pick something to see what they'd give for it."
			+ (::Contacts.Stash.recentGifts(c) > 0 ? " They have had a gift from you recently; another so soon will mean less." : "");
		local items = [];
		for (local i = from; i < to; i++)
		{
			local g = this.m.Trade[i];
			items.push({ id = 40 + i, icon = "ui/items/" + g.Icon, text = (this.tradeLabel(g)) + ": " + this.tradeSummary(c, g) });
			_screen.Options.push({ Text = this.tradeLabel(g) + ".", Key = g.Key,
				function getResult( _event ) { _event.m.TradeKey = this.Key; return "F"; } });
		}
		if (items.len() == 0)
			_screen.Text = "There is nothing in the company's stores that " + c.Name + " would want.";
		this.addList("From your stores", items);
		if (pages > 1)
			_screen.Options.push({ Text = format("More… (%d of %d)", page + 1, pages), function getResult( _event ) { _event.m.TradePage++; return "E"; } });
		_screen.Options.push({ Text = "Back.", function getResult( _event ) { return "B"; } });
	}

	function tradeLabel( _g )
	{
		if (_g.Special != null)
			return (::Contacts.Documents.isDocument(_g.Items[0]) ? "The " : "") + _g.Name;
		// Intel they take and the same thing bought are separate rows: say which is which (sweep 4: two rows, one name).
		local intel = ("Intel" in _g) && _g.Intel != null ? " (intel on " + _g.Intel + ")" : "";
		return (_g.Items.len() > 1 ? _g.Name + " ×" + _g.Items.len() : _g.Name) + intel;
	}

	// Items of one kind can differ in condition and so in price (sweep 4: "N each" quoted the best).
	function pricesVary( _c, _g )
	{
		local first = null;
		foreach (x in _g.Items)
		{
			local p = ::Contacts.Trade.offer(_c, x).SellCrowns;
			if (first == null)
				first = p;
			else if (p != first)
				return true;
		}
		return false;
	}

	// A loved gift worth showing off adds +2 Influence first (sweep 4: the give tooltips left it out), then the
	// given raws. Sweep 5: built with push, never extend's return value: in the game's Squirrel 3.0.4 extend
	// returns null, which broke every trade screen.
	function showOffRaw( _o, _item, _rest )
	{
		local r = _o.Shown == "love" && _item.getValue() >= ::Contacts.Config.Stash.ShowOffValue ? [2.0] : [];
		foreach (x in _rest)
			r.push(x);
		return r;
	}

	// One line per kind: what a sale pays and what a gift earns (or the paper's role).
	function tradeSummary( _c, _g )
	{
		local ui = ::Contacts.UI;
		if (_g.Special != null)
			return ui.colorize(::Contacts.Documents.isDocument(_g.Items[0]) ? ::Contacts.Documents.roleText(_g.Special, _g.Items[0]) : ::Contacts.Heirlooms.roleText(_g.Special), ::Const.UI.Color.PositiveEventValue);
		local o = _g.Offer;
		local parts = [];
		if (o.SellCrowns > 0)
			parts.push(format("they'd pay %s%d crowns each", this.pricesVary(_c, _g) ? "up to " : "", o.SellCrowns));
		parts.push(::Contacts.Stash.shownTasteText(o.Shown, o.Intel).tolower());
		local inf = (::Contacts.Trade.scaledRun(_c, this.showOffRaw(o, _g.Items[0], [o.GiveInfluence])) + 0.5).tointeger();
		if (inf > 0)
			parts.push(format("Influence +%d for one if given", inf));   // bug sweep 2: no "+0"; sweep 5: a show-off counts once per gift
		return parts.reduce(@(_a, _b) _a + "; " + _b);
	}

	function tradeGroup()
	{
		foreach (g in this.m.Trade)
			if (g.Key == this.m.TradeKey) return g;
		return null;
	}

	// D87: one kind of item. Sell one or all, give one or all, each with its exact yield in the tooltip.
	function buildTradeItem( _screen )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local T = ::Contacts.Trade;
		local c = m.getContact(this.m.ContactUID);
		local g = c == null ? null : this.tradeGroup();
		if (c == null || g == null)
		{
			_screen.Text = "That's no longer in your stores.";
			_screen.Options = [{ Text = "Back.", function getResult( _event ) { return "E"; } }];
			return;
		}
		this.setPortrait(c, _screen, 0);
		this.setBanner(c, _screen);
		local it = g.Items[0];
		local n = g.Items.len();
		_screen.Text = ui.colorize(c.Name, ui.TextColor) + " looks over the " + ui.eventSafe(n == 1 ? g.Name : ::Contacts.UI.counted(n, g.Name)) + ".";
		local items = [];
		local box = { Tip = [] };
		::Contacts.safeCall("trade tooltip", function() { box.Tip = it.getTooltip(); });
		if (g.Special != null)
		{
			// Papers and heirlooms keep their own actions (give back, show the liege, sell to a rival).
			local isDoc = ::Contacts.Documents.isDocument(it);
			// Looking it over with them is what shows the link behind their interest (sweep 5: opening the page did).
			if (isDoc)
				::Contacts.Documents.roleFor(c, it, true);
			else
				::Contacts.Heirlooms.roleFor(c, it, true);
			local hint = isDoc ? ::Contacts.Documents.roleText(g.Special, it) : ::Contacts.Heirlooms.roleText(g.Special);
			items.push({ id = 50, icon = "ui/items/" + it.getIcon(), text = (g.Name) + ": " + ui.colorize(hint, ::Const.UI.Color.PositiveEventValue) });
			this.addList("What it means to them", items);
			local pays = !isDoc || (it.getFlags().get("Contacts.Kind") == "ledger" && g.Special != "gone");
			local verb = g.Special == "author" || g.Special == "return" ? "Give back " : (g.Special == "liege" ? "Show them " : (pays ? "Sell them " : "Hand them "));
			this.m.Offer = [{ Item = it, Special = g.Special }];
			_screen.Options.push({ Text = verb + (isDoc ? "the " + g.Name : ::Contacts.Heirlooms.ref(g.Name)) + ".", Tooltip = box.Tip,
				function getResult( _event ) { return _event.offerItem(0); } });
			_screen.Options.push({ Text = "Back.", function getResult( _event ) { return "E"; } });
			return;
		}
		local o = g.Offer;
		local intelOn = "Intel" in g ? g.Intel : null;
		// Previews use only what you know of their taste (bug sweep: the real one leaked hidden tastes), and Influence
		// is counted item by item, as the trade applies it.
		local giveFavor1 = T.giftFavor(c, [it], o.Shown);
		local giveFavorAll = T.giftFavor(c, g.Items, o.Shown);
		local share = ::Contacts.Config.Trade.IntelSellInfluenceShare;
		local rawsAll = g.Items.map(@(_x) T.intelPoints(c, _x));
		local infOne = (T.scaledRun(c, this.showOffRaw(o, it, [T.intelPoints(c, it)])) + 0.5).tointeger();
		local infAll = (T.scaledRun(c, this.showOffRaw(o, it, rawsAll)) + 0.5).tointeger();
		local sellInfOne = (T.scaledRun(c, [T.intelPoints(c, it) * share]) + 0.5).tointeger();
		local sellInfAll = (T.scaledRun(c, rawsAll.map(@(_r) _r * share)) + 0.5).tointeger();
		local crownsAll = 0;
		foreach (x in g.Items)
			crownsAll += T.offer(c, x).SellCrowns;
		items.push({ id = 50, icon = "ui/items/" + it.getIcon(), text = (n == 1 ? g.Name : ::Contacts.UI.counted(n, g.Name)) + ": "
			+ (intelOn != null && o.Shown == "neutral" ? "intel on " + intelOn + ", which they want word of"
				: ::Contacts.Stash.shownTasteText(o.Shown).tolower() + (intelOn != null ? "; intel on " + intelOn + ", which they want word of" : "")) });
		if (o.SellCrowns > 0)
			items.push({ id = 51, icon = "ui/icons/asset_money.png", text = format("Sell: %s%d crowns each%s", this.pricesVary(c, g) ? "up to " : "", o.SellCrowns, sellInfOne > 0 ? format(", and their Influence +%d each", sellInfOne) : "") });
		else
			items.push({ id = 51, icon = "ui/icons/asset_money.png", text = "They won't buy this, but they'd take it as a gift" });
		items.push({ id = 52, icon = "ui/icons/relations.png", text = (n == 1 ? format("Give: Favor +%d", (giveFavor1 + 0.5).tointeger())
			: format("Give: Favor +%d for one, +%d for all", (giveFavor1 + 0.5).tointeger(), (giveFavorAll + 0.5).tointeger()))
			+ (infOne > 0 ? (n == 1 ? format("; Influence +%d", infOne) : format("; Influence +%d for one, +%d for all", infOne, infAll)) : "") });
		if (::Contacts.Life.hasWant(c) && c.Want.Type == "items" && ("ItemID" in c.Want) && c.Want.ItemID == it.getID())
			items.push({ id = 55, icon = ::Contacts.Icons.Want, text = format("They asked you for %s: hand them over from their page to fulfil the want", (::Contacts.UI.counted(c.Want.Count, g.Name))) });
		if (intelOn != null && infOne > 0 && T.relevance(c, ::Contacts.Stash.intelOf(it)) > 1.0)
			items.push({ id = 53, icon = "ui/icons/special.png", text = "Their town suffers from " + intelOn + ": this intel counts for half again as much" });
		if (c.Favor >= ::Contacts.Config.Stash.GiftCeiling)
			items.push({ id = 54, icon = "ui/icons/warning.png", text = format("Gifts won't lift their Favor above +%d: deeds will", ::Contacts.Config.Stash.GiftCeiling.tointeger()) });
		this.addList("What they'd give", items);
		local mkTip = function( _title, _crowns, _favor, _inf ) {
			local tip = [{ id = 1, type = "title", text = _title }];
			if (_crowns > 0)
				tip.push({ id = 2, type = "text", icon = "ui/icons/asset_money.png", text = format("Crowns: +%d", _crowns) });
			if ((_favor + 0.5).tointeger() > 0)
				tip.push({ id = 3, type = "text", icon = "ui/icons/relations.png", text = format("Favor: +%d", (_favor + 0.5).tointeger()) });
			if (_inf > 0)
				tip.push({ id = 4, type = "text", icon = ::Contacts.Icons.Influence, text = format("Their Influence: +%d", _inf) });
			return tip;
		};
		if (o.SellCrowns > 0)
		{
			_screen.Options.push({ Text = format("Sell one (%d crowns).", o.SellCrowns), Tooltip = mkTip("Sell one", o.SellCrowns, 0.0, sellInfOne),
				function getResult( _event ) { return _event.trade("sell", 1); } });
			if (n > 1)
				_screen.Options.push({ Text = format("Sell all %d (%d crowns).", n, crownsAll), Tooltip = mkTip("Sell all", crownsAll, 0.0, sellInfAll),
					function getResult( _event ) { return _event.trade("sell", 0); } });
		}
		_screen.Options.push({ Text = "Give one.", Tooltip = mkTip("Give one", 0, giveFavor1, infOne), function getResult( _event ) { return _event.trade("give", 1); } });
		if (n > 1)
			_screen.Options.push({ Text = format("Give all %d.", n), Tooltip = mkTip("Give all", 0, giveFavorAll, infAll), function getResult( _event ) { return _event.trade("give", 0); } });
		_screen.Options.push({ Text = "Back.", function getResult( _event ) { return "E"; } });
	}

	// _count 1: one item; 0: all of that kind.
	function trade( _what, _count )
	{
		local c = ::Contacts.Manager.getContact(this.m.ContactUID);
		local g = this.tradeGroup();
		if (c == null || g == null)
			return "E";
		local items = _count == 1 ? [g.Items[0]] : clone g.Items;
		local box = { Result = null };
		local self = this;
		::Contacts.safeCall("trade " + _what, function() {
			box.Result = _what == "sell" ? ::Contacts.Trade.sell(c, items) : ::Contacts.Trade.give(c, items, self.m.Town);
		});
		this.m.Result = box.Result != null ? box.Result : { Text = "Something went wrong. The details are in the log.", List = [] };
		this.m.UsedService = true;
		return "C";
	}

	function serviceTooltip( _c, _id, _st )
	{
		local def = ::Contacts.Services.getDef(_id);
		local ret = [
			{ id = 1, type = "title", text = def.Name },
			{ id = 2, type = "description", text = ::Contacts.Services.describeEffect(_c, _id, this.m.Town) }
		];
		if ((_st.FavorCost + 0.5).tointeger() > 0)
			ret.push({ id = 3, type = "text", icon = "ui/icons/relations.png", text = format("Costs %d of %s's Favor", (_st.FavorCost + 0.5).tointeger(), _c.Name) });
		if (_st.Crowns > 0)
			ret.push({ id = 4, type = "text", icon = "ui/icons/asset_money.png", text = format("Costs %d crowns", _st.Crowns) });
		if (("InfluenceCost" in def) && def.InfluenceCost > 0)
		{
			// Their own sway too, as far as the company knows them (a known Respected halves it; sweep 4).
			local inf = def.InfluenceCost * ::Contacts.Manager.traitMult(_c, "InfluenceLossMult", true);
			ret.push({ id = 6, type = "text", icon = ::Contacts.Icons.Influence, text = format("Costs about %d of %s's own Influence", (inf + 0.5).tointeger(), _c.Name) });
		}
		ret.push({ id = 5, type = "text", icon = "ui/icons/days_wounded.png", text = format("Can be asked again after %d days", def.CooldownDays) });
		return ret;
	}

	function giveGift()
	{
		local c = ::Contacts.Manager.getContact(this.m.ContactUID);
		if (c == null)
			return 0;
		local crowns = c.Want.Crowns;
		local box = { Lines = null };
		::Contacts.safeCall("gift", function() { box.Lines = ::Contacts.Life.giveGift(c); });
		local list = [{ id = 10, icon = "ui/icons/asset_money.png", text = "You spend " + crowns + " crowns" }];
		if (box.Lines != null)
			list.extend(box.Lines);
		this.m.Result = box.Lines != null
			? { Text = format("You hand over a purse of %d crowns. %s weighs it in one hand and smiles.", crowns, c.Name), List = list }
			: { Text = "They wave the purse away. Not now.", List = [] };
		this.m.UsedService = true;
		return "C";
	}

	function handOver()
	{
		local c = ::Contacts.Manager.getContact(this.m.ContactUID);
		if (c == null)
			return 0;
		local box = { Result = null };
		local self = this;
		::Contacts.safeCall("hand over", function() { box.Result = ::Contacts.Stash.handOver(c, self.m.Town); });
		this.m.Result = box.Result != null ? box.Result : { Text = "They look over what you brought and shake their head. Not enough.", List = [] };
		this.m.UsedService = true;
		return "C";
	}

	function offerItem( _index )
	{
		local c = ::Contacts.Manager.getContact(this.m.ContactUID);
		if (c == null || _index >= this.m.Offer.len())
			return 0;
		local o = this.m.Offer[_index];
		local item = o.Item;
		local box = { Result = null };
		local self = this;
		::Contacts.safeCall("offer item", function() {
			if (o.Special == null)
				box.Result = ::Contacts.Stash.give(c, item, self.m.Town);
			else if (::Contacts.Documents.isDocument(item))
				box.Result = ::Contacts.Documents.hand(c, item, o.Special, self.m.Town);
			else if (o.Special == "return")
				box.Result = ::Contacts.Heirlooms.handBack(c, item, self.m.Town);
			else
				box.Result = ::Contacts.Heirlooms.sellToRival(c, item);
		});
		this.m.Result = box.Result != null ? box.Result : { Text = "Something went wrong. The details are in the log.", List = [] };
		this.m.UsedService = true;
		return "C";
	}

	function useService( _id )
	{
		local c = ::Contacts.Manager.getContact(this.m.ContactUID);
		if (c == null)
			return 0;
		local box = { Result = null };
		local self = this;
		::Contacts.safeCall("service " + _id, function() {
			box.Result = ::Contacts.Services.use(c, _id, self.m.Town);
		});
		this.m.Result = box.Result != null ? box.Result : { Text = "Something went wrong. The details are in the log.", List = [] };
		this.m.UsedService = true;
		return "C";
	}

	// C: what happened
	function buildResult( _screen )
	{
		local m = ::Contacts.Manager;
		local c = m.getContact(this.m.ContactUID);
		local res = this.m.Result;
		if (c != null)
		{
			this.setPortrait(c, _screen, 0);
			this.setBanner(c, _screen);
		}
		// Introductions show the new acquaintance on the right.
		if ("Introduced" in res)
		{
			local other = m.getContact(res.Introduced);
			if (other != null)
			{
				_screen.Banner = [];
				this.setPortrait(other, _screen, 1);
			}
		}
		_screen.Text = ::Contacts.UI.eventSafe(res.Text);
		this.addList("", res.List);
		if (c != null)
			_screen.Options.push({ Text = "Talk more with " + c.Name + ".", function getResult( _event ) { return "B"; } });
		_screen.Options.push(this.leaveOption());
	}
});
