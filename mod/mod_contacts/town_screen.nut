// The town's Contacts screen (0.22.0, replaces the event-dialog pages): what the screen shows and what its buttons do.
// One screen: everyone here on the left, the selected person on the right (Talk, Trade, About), results in place.
//   script side of the dialog: scripts/ui/screens/world/modules/world_town_screen/contacts_dialog_module.nut
//   front end:                 ui/mods/mod_contacts/contacts_town_dialog.js / .css
// Tables go to the UI, so they hold only strings, numbers, booleans, null, arrays and tables: never items or contacts.

::Contacts.TownScreen <- {
	NewsShown = 8,
	LinksShown = 12,

	function toInt( _f )
	{
		return (_f >= 0 ? _f + 0.5 : _f - 0.5).tointeger();
	}

	function upperFirst( _s )
	{
		return _s.len() == 0 ? _s : _s.slice(0, 1).toupper() + _s.slice(1);
	}

	// ---------------------------------------------------------------- the whole screen
	// _uid: who to show (-1: the screen picks). One contact that fails to build is left out, not the screen.
	function getData( _town, _uid = -1 )
	{
		local ret = { Town = "", Company = "", Contacts = [], Hidden = 0, News = [], Selected = -1, Detail = null };
		if (::Contacts.Manager.State == null || ::MSU.isNull(_town))
			return ret;
		ret.Town = _town.getName();
		ret.Company = ::World.Assets.getName();
		local contacts = ::Contacts.Services.getTownContacts(_town);
		foreach (c in contacts)
		{
			local box = { Row = null, C = c };   // closures can't assign outer locals: use a table
			::Contacts.safeCall("town screen row " + c.Name, function() { box.Row = ::Contacts.TownScreen.rowData(box.C, _town); });
			if (box.Row != null)
				ret.Contacts.push(box.Row);
		}
		ret.Hidden = ::Contacts.Services.countUnknownHere(_town);
		::Contacts.safeCall("town screen news", function() {
			foreach (e in ::Contacts.Chronicle.recent(::Contacts.TownScreen.NewsShown, _town))
				ret.News.push({ Day = e.D, Icon = ::Contacts.Chronicle.icon(e), Text = ::Contacts.Chronicle.text(e) });
		});
		ret.Selected = this.pickContact(ret.Contacts, _uid);
		if (ret.Selected != -1)
			ret.Detail = this.getDetail(_town, ret.Selected);
		return ret;
	}

	// Who the screen opens on: the one asked for, else someone whose wish you can grant right now, else the first.
	function pickContact( _rows, _uid )
	{
		foreach (r in _rows)
			if (r.UID == _uid) return _uid;
		foreach (r in _rows)
			if (r.CanGrant) return r.UID;
		return _rows.len() == 0 ? -1 : _rows[0].UID;
	}

	function findContact( _town, _uid )
	{
		foreach (c in ::Contacts.Services.getTownContacts(_town))
			if (c.UID == _uid) return c;
		return null;
	}

	// One line of the list on the left.
	function rowData( _c, _town )
	{
		local ui = ::Contacts.UI;
		local e = ::Contacts.Manager.getEntity(_c);
		local ready = 0;
		foreach (id in ::Contacts.Config.ServiceOrder)
			ready += ::Contacts.Services.getStatus(_c, id, _town).Available ? 1 : 0;
		return {
			UID = _c.UID,
			Name = _c.Name,
			TypeName = ::Contacts.Archetypes[_c.Archetype].Name,
			TypeIcon = ui.archetypeIcon(_c.Archetype),
			ImagePath = e == null ? null : e.getImagePath(),
			MoodIcon = ui.moodIcon(_c.Favor),
			Favor = this.toInt(_c.Favor),
			FavorLabel = ::Contacts.Manager.getFavorLabel(_c.Favor),
			Ready = ready,
			Wants = ::Contacts.Life.hasWant(_c),
			CanGrant = this.canGrant(_c),
			Bounty = ::Contacts.Life.hasBounty(_c)
		};
	}

	// Whether what they ask for can be handed over now.
	function canGrant( _c )
	{
		if (!::Contacts.Life.hasWant(_c))
			return false;
		if (_c.Want.Type == "gift")
			return ::World.Assets.getMoney() >= _c.Want.Crowns;
		return ::Contacts.Stash.canHandOver(_c);
	}

	// ---------------------------------------------------------------- the person on the right
	function getDetail( _town, _uid )
	{
		local box = { Detail = null };
		::Contacts.safeCall("town screen detail", function() {
			local c = ::Contacts.TownScreen.findContact(_town, _uid);
			if (c != null)
				box.Detail = ::Contacts.TownScreen.detailData(c, _town);
		});
		return box.Detail;
	}

	function detailData( _c, _town )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local e = m.getEntity(_c);
		local f = ::World.FactionManager.getFaction(_c.FactionID);
		local kind = f == null ? null : m.kindOf(f);
		local standing = m.getStanding(_c);
		return {
			UID = _c.UID,
			Name = _c.Name,
			TypeIcon = ui.archetypeIcon(_c.Archetype),
			Description = ui.describe(_c),
			Greeting = ::Contacts.Voices.greeting(_c),
			ImagePath = e == null ? null : e.getImagePath(),
			Banner = kind == ::Const.FactionType.NobleHouse || kind == ::Const.FactionType.OrientalCityState ? f.getUIBannerSmall() : null,
			FactionID = _c.FactionID,
			FactionName = f == null ? "their faction" : ui.plainText(f.getName()),
			Favor = this.toInt(_c.Favor),
			FavorLabel = m.getFavorLabel(_c.Favor),
			Influence = this.toInt(_c.Influence),
			InfluenceLabel = ui.influenceLabel(_c.Influence),
			Standing = this.toInt(standing),
			Asks = this.asksData(_c),
			Services = this.servicesData(_c, _town),
			Trade = this.tradeData(_c),
			About = this.aboutData(_c, f, _town)
		};
	}

	// ---------------------------------------------------------------- Talk: what they want
	// [{ Icon, Text, Tone, Action }]; Action: { Do, ID, Text, Enabled } or null.
	function asksData( _c )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local life = ::Contacts.Life;
		local I = ::Contacts.Intrigue;
		local ret = [];
		if (life.hasWant(_c))
			ret.push({ Icon = ::Contacts.Icons.Want, Text = this.upperFirst(ui.withDays(life.wantText(_c), life.wantDaysLeft(_c))), Tone = "want", Action = this.wantAction(_c) });
		if (life.hasBounty(_c))
		{
			local wt = I.warrantText(_c);   // pass 3c: the warrant and its champion
			ret.push({ Icon = ::Contacts.Icons.Bounty, Text = wt != null ? wt : "Has put a price on your head. Hunters are on their way.", Tone = "bad", Action = null });
		}
		// Schemes you've heard of. The text is empty when one side has died.
		local against = I.schemeAgainst(_c.UID);
		if (against != null && against.Heard)
		{
			local text = I.schemeText(against);
			if (text != "")
				ret.push({ Icon = ::Contacts.Icons.Bounty, Text = text, Tone = "bad", Action = against.Warned || against.Abetted ? null
					: { Do = "warn", ID = against.ID, Text = "Warn them", Enabled = true } });
		}
		local by = I.schemeBy(_c.UID);
		if (by != null && by.Heard)
		{
			local text = I.schemeText(by);
			if (text != "")
				ret.push({ Icon = ::Contacts.Icons.Bounty, Text = text, Tone = "plain", Action = by.Warned || by.Abetted ? null
					: { Do = "abet", ID = by.ID, Text = "Offer help", Enabled = true } });
		}
		local contest = I.contestOf(_c.UID);
		if (contest != null)
		{
			local other = m.getContact(contest.Heir == _c.UID ? contest.Claimant : contest.Heir);
			ret.push({ Icon = ::Contacts.Icons.Services.Rank, Text = format("Contesting %s's seat with %s (%s)%s", contest.Seat, other == null ? "a rival" : other.Name,
				ui.daysLeft(contest.EndDay - ::World.getTime().Days), contest.Backed == -1 ? "" : (contest.Backed == _c.UID ? "; you back them" : "; you back their rival")),
				Tone = "plain", Action = contest.Backed != -1 ? null : { Do = "back", ID = _c.UID, Text = "Back them", Enabled = true } });
		}
		local feud = ::Contacts.Feuds.feudOf(_c.UID);
		if (feud != null)
			ret.push({ Icon = "ui/icons/warning.png", Text = ::Contacts.Feuds.describe(feud), Tone = "plain", Action = null });
		return ret;
	}

	// The hand-over button. Greyed out while you're short; none for wishes that are deeds (a camp, a job, a champion).
	function wantAction( _c )
	{
		local w = _c.Want;
		if (w.Type == "gift")
			return { Do = "gift", ID = 0, Text = format("Give %d", w.Crowns), Enabled = this.canGrant(_c) };
		if (w.Type == "heirloom")
			return this.canGrant(_c) ? { Do = "handover", ID = 0, Text = "Give it back", Enabled = true } : null;
		if (["items", "food", "medicine", "armor_parts"].find(w.Type) != null)
			return { Do = "handover", ID = 0, Text = "Hand over", Enabled = this.canGrant(_c) };
		return null;
	}

	// ---------------------------------------------------------------- Talk: what they can do for you
	// Everything this kind of contact can offer: what's ready first (a Pardon at the very top), then the rest with
	// what's missing.
	function servicesData( _c, _town )
	{
		local svc = ::Contacts.Services;
		local ready = [];
		local rest = [];
		foreach (id in ::Contacts.Config.ServiceOrder)
		{
			if (!svc.offers(_c, id))
				continue;
			local st = svc.getStatus(_c, id, _town);
			local row = {
				ID = id,
				Name = svc.getDef(id).Name,
				Icon = ::Contacts.UI.serviceIcon(id),
				Available = st.Available,
				Text = st.Available ? this.effectText(_c, id, st) : st.Reason,
				Favor = this.toInt(st.FavorCost),
				Crowns = st.Crowns,
				Tooltip = this.serviceTooltip(_c, id, st, _town)
			};
			if (!st.Available)
				rest.push(row);
			else if (id == "Pardon")
				ready.insert(0, row);
			else
				ready.push(row);
		}
		foreach (row in rest)
			ready.push(row);
		return ready;
	}

	// One short line per service; the tooltip has the full rules (Services.describeEffect).
	function effectText( _c, _id, _st )
	{
		local svc = ::Contacts.Services;
		local def = svc.getDef(_id);
		switch (_id)
		{
			case "Work": return "A contract of their choosing";
			case "PrivateJob": return format("%d%% more pay, but more at stake", ((def.PayMult - 1.0) * 100 + 0.5).tointeger());
			case "Rank":
				local n = ::Contacts.Ranks.nextFor(_c);
				return "Reason" in n ? n.Reason : "Become the " + ::Contacts.Ranks.title(n.Faction, n.Rank);
			case "Discount":
				local t = svc.getProfile(_c).DiscountText;
				return format("For %d days, %s", def.Days, t == null ? "local traders treat you well" : t);
			case "Recruits": return format("%d for hire now, more over %d days", def.Count, def.Days);
			case "Intel":
				// By their kind, not by what they'd tell today: a lord's "court news" would say, for free, that no
				// hideout is near (review, 0.22.0).
				local kindID = svc.getProfile(_c).Intel;
				if (kindID == null)
					return "They know nothing worth selling";
				local kind = ::Contacts.IntelKinds[kindID];
				return this.upperFirst(kind.Text) + ("Fallback" in kind ? ", or court news" : ("News" in kind ? "" : ", marked on your map"));
			case "Introduction": return "Meet one of their friends or allies";
			case "Pardon": return "Settles the grudge of " + (_st.Target == null ? "someone who hates you" : _st.Target.Name);
			case "Writ": return format("For %d days, you fight in the house's name", def.Days);
			case "BlackMarket": return format("For %d days, loot sells for 15%% more", def.Days);
			case "FamedArms": return "Marks the nearest camp with famed arms";
			case "FamedHideouts": return "Marks the nearest hideout with famed arms";
			case "TrainedEye": return "Reads the talents of this town's recruits";
		}
		return "";
	}

	function serviceTooltip( _c, _id, _st, _town )
	{
		local def = ::Contacts.Services.getDef(_id);
		local ret = [
			{ id = 1, type = "title", text = def.Name },
			{ id = 2, type = "description", text = ::Contacts.Services.describeEffect(_c, _id, _town) }
		];
		local price = this.quote(_c, _id, _st);
		if (price.Favor > 0)
			ret.push({ id = 3, type = "text", icon = "ui/icons/relations.png", text = format("Costs %d of %s's Favor", price.Favor, _c.Name) });
		if (price.Crowns > 0)
			ret.push({ id = 4, type = "text", icon = "ui/icons/asset_money.png", text = price.CrownsMax > price.Crowns ? format("Costs %d to %d crowns", price.Crowns, price.CrownsMax) : format("Costs %d crowns", price.Crowns) });
		if (("InfluenceCost" in def) && def.InfluenceCost > 0)
		{
			// Their own sway too, as far as the company knows them (a known Respected halves it; sweep 4).
			local inf = def.InfluenceCost * ::Contacts.Manager.traitMult(_c, "InfluenceLossMult", true);
			ret.push({ id = 6, type = "text", icon = ::Contacts.Icons.Influence, text = format("Costs about %d of %s's own Influence", this.toInt(inf), _c.Name) });
		}
		ret.push({ id = 5, type = "text", icon = "ui/icons/days_wounded.png", text = format("Can be asked again after %d days", def.CooldownDays) });
		if (!_st.Available && ret[1].text.find(_st.Reason) == null)   // a rank's description may be the reason already
			ret.push({ id = 7, type = "text", icon = "ui/icons/warning.png", text = _st.Reason });
		return ret;
	}

	// What it costs, also while it isn't ready: getStatus stops at the first thing missing, before it has a price in
	// crowns (review, 0.22.0: a locked Writ named only its Favor).
	function quote( _c, _id, _st )
	{
		local ret = { Favor = this.toInt(_st.FavorCost), Crowns = _st.Crowns, CrownsMax = _st.Crowns };
		if (_st.Available || _st.Crowns > 0)
			return ret;
		local def = ::Contacts.Services.getDef(_id);
		local mult = ::Contacts.Manager.traitMult(_c, "ServiceCostMult", true);
		if (_id == "Rank")
		{
			local n = ::Contacts.Ranks.nextFor(_c);
			if ("Reason" in n)
				return { Favor = 0, Crowns = 0, CrownsMax = 0 };
			ret.Favor = this.toInt(n.Def.Favor * mult * ::Contacts.Arcs.costMult(_c));
			ret.Crowns = (n.Def.Fee * mult / 10.0).tointeger() * 10;
			ret.CrownsMax = ret.Crowns;
		}
		else if ("Crowns" in def)
		{
			ret.Crowns = (def.Crowns * mult / 10.0).tointeger() * 10;
			ret.CrownsMax = ret.Crowns;
		}
		else if ("CrownsMin" in def)
		{
			ret.Crowns = (def.CrownsMin * mult / 10.0).tointeger() * 10;
			ret.CrownsMax = (def.CrownsMax * mult / 10.0).tointeger() * 10;
		}
		return ret;
	}

	// ---------------------------------------------------------------- Trade
	// { Rows, Notes }. Prices and tastes are only what you could know (bug sweep: previews leaked hidden tastes).
	function tradeData( _c )
	{
		local ret = { Rows = [], Notes = [] };
		foreach (g in ::Contacts.Trade.groups(_c))
		{
			local box = { Row = null, G = g };
			::Contacts.safeCall("trade row " + g.Name, function() { box.Row = ::Contacts.TownScreen.tradeRow(_c, box.G); });
			if (box.Row != null)
				ret.Rows.push(box.Row);
		}
		if (ret.Rows.len() == 0)
			return ret;
		if (::Contacts.Life.hasWant(_c) && _c.Want.Type == "items" && ("ItemID" in _c.Want) && ::Contacts.Stash.countItems(_c.Want.ItemID) > 0)
			ret.Notes.push({ Icon = ::Contacts.Icons.Want, Text = format("What they asked for (%s) is set aside. Hand it over under Talk.", ::Contacts.UI.counted(_c.Want.Count, _c.Want.ItemName)) });
		if (_c.Favor >= ::Contacts.Config.Stash.GiftCeiling)
			ret.Notes.push({ Icon = "ui/icons/warning.png", Text = format("Gifts won't lift their Favor above +%d: deeds will.", ::Contacts.Config.Stash.GiftCeiling.tointeger()) });
		else if (::Contacts.Stash.recentGifts(_c) > 0)
			ret.Notes.push({ Icon = "ui/icons/days_wounded.png", Text = "They had a gift from you recently: another so soon means less." });
		return ret;
	}

	// Papers and heirlooms: one action of their own. Everything else: sell or give, one or all.
	function tradeRow( _c, _g )
	{
		local T = ::Contacts.Trade;
		local it = _g.Items[0];
		local n = _g.Items.len();
		local row = {
			Key = _g.Key,
			Name = _g.Name,
			Count = n,
			Icon = _g.Icon,
			ItemID = it.getInstanceID(),
			Taste = "",
			Note = "",
			Special = null,   // the verb of the one button
			SellOne = null, SellAll = null, GiveOne = null, GiveAll = null   // { Crowns, Favor, Influence } or null
		};
		if (_g.Special != null)
		{
			local isDoc = ::Contacts.Documents.isDocument(it);
			row.Note = isDoc ? ::Contacts.Documents.roleText(_g.Special, it) : ::Contacts.Heirlooms.roleText(_g.Special);
			row.Special = this.specialVerb(_g.Special, it, isDoc);
			return row;
		}
		local o = _g.Offer;
		row.Taste = o.Shown;
		row.Note = ::Contacts.Stash.shownTasteText(o.Shown, o.Intel);
		if (("Intel" in _g) && _g.Intel != null)
			row.Note = (o.Shown == "neutral" ? "Intel on " : row.Note + "; intel on ") + _g.Intel
				+ (T.relevance(_c, ::Contacts.Stash.intelOf(it)) > 1.0 ? ", who trouble their town" : "");
		// Influence is counted item by item, as the trade applies it.
		local share = ::Contacts.Config.Trade.IntelSellInfluenceShare;
		local raws = _g.Items.map(@(_x) T.intelPoints(_c, _x));
		if (o.SellCrowns > 0)
		{
			row.SellOne = { Crowns = o.SellCrowns, Favor = 0, Influence = this.toInt(T.scaledRun(_c, [raws[0] * share])) };
			if (n > 1)
			{
				local crowns = 0;
				foreach (x in _g.Items)
					crowns += T.offer(_c, x).SellCrowns;
				row.SellAll = { Crowns = crowns, Favor = 0, Influence = this.toInt(T.scaledRun(_c, raws.map(@(_r) _r * share))) };
			}
		}
		row.GiveOne = { Crowns = 0, Favor = this.toInt(T.giftFavor(_c, [it], o.Shown)), Influence = this.toInt(T.scaledRun(_c, this.showOffRaws(o, it, [raws[0]]))) };
		if (n > 1)
			row.GiveAll = { Crowns = 0, Favor = this.toInt(T.giftFavor(_c, _g.Items, o.Shown)), Influence = this.toInt(T.scaledRun(_c, this.showOffRaws(o, it, raws))) };
		return row;
	}

	// The item's own tooltip, asked for by the screen when the mouse rests on it.
	function itemTooltip( _instanceID )
	{
		local box = { Tip = null };
		::Contacts.safeCall("item tooltip", function() {
			foreach (it in ::Contacts.Stash.stashItems())
				if (it.getInstanceID() == _instanceID) box.Tip = it.getTooltip();
		});
		return box.Tip;
	}

	function specialVerb( _role, _item, _isDoc )
	{
		if (_role == "author" || _role == "return")
			return "Give back";
		// Of the papers only ledgers pay crowns.
		return !_isDoc || (_item.getFlags().get("Contacts.Kind") == "ledger" && _role != "gone") ? "Sell" : "Hand over";
	}

	// A loved gift worth showing off adds +2 Influence first, then the given raws. Built with push: in the game's
	// Squirrel 3.0.4 extend returns null (sweep 5).
	function showOffRaws( _o, _item, _rest )
	{
		local r = _o.Shown == "love" && _item.getValue() >= ::Contacts.Config.Stash.ShowOffValue ? [2.0] : [];
		foreach (x in _rest)
			r.push(x);
		return r;
	}

	// ---------------------------------------------------------------- About
	function aboutData( _c, _f, _town )
	{
		local ui = ::Contacts.UI;
		local cfg = ::Contacts.Config.Ranks;
		local ret = { Traits = [], HiddenTraits = 0, Rank = null, Perks = [], Memory = ::Contacts.Ledger.memoryToUI(_c), Links = [], MoreLinks = 0, Brothers = [] };
		foreach (t in _c.Traits)
		{
			if (t.Known)
				ret.Traits.push({ Icon = ui.traitIcon(t.ID), Text = ui.traitText(t) });
			else
				ret.HiddenTraits++;
		}
		if (_f != null && (cfg.FullSponsors.find(_c.Archetype) != null || cfg.LowSponsors.find(_c.Archetype) != null))
		{
			ret.Rank = ::Contacts.Ranks.rankText(_f);
			ret.Perks = ::Contacts.Ranks.perkLines(_f, ::Contacts.Ranks.get(_f.getID()));
		}
		local here = ::Contacts.Services.getTownContacts(_town).map(@(_o) _o.UID);
		local links = ui.knownLinks(_c);
		foreach (i, l in links)
		{
			if (i >= this.LinksShown)
			{
				ret.MoreLinks = links.len() - i;
				break;
			}
			ret.Links.push({ UID = l.Contact.UID, Name = l.Contact.Name, Kind = l.Kind, Icon = ui.linkIcon(l.Kind), IsHere = here.find(l.Contact.UID) != null });
		}
		foreach (t in ::Contacts.People.brosOf(_c.UID))   // pass 3b: brothers who know them
			ret.Brothers.push(t.Bro.getName() + " (" + t.Kind + ")");
		return ret;
	}

	// ---------------------------------------------------------------- the buttons
	// _d: { UID, Do, ID, Key, All } from the UI. Returns the result to show: { Text, List, ... } (never null).
	function act( _town, _d )
	{
		local box = { Result = null };
		::Contacts.safeCall("town screen action " + _d.Do, function() {
			local c = ::Contacts.TownScreen.findContact(_town, _d.UID);
			box.Result = c == null ? { Text = "They are gone.", List = [] } : ::Contacts.TownScreen.doAction(c, _town, _d);
		});
		return box.Result != null ? box.Result : { Text = "Something went wrong. The details are in the log.", List = [] };
	}

	function doAction( _c, _town, _d )
	{
		switch (_d.Do)
		{
			case "service": return ::Contacts.Services.use(_c, _d.ID, _town);
			case "gift": return this.doGift(_c);
			case "handover":
				local res = ::Contacts.Stash.handOver(_c, _town);
				return res != null ? res : { Text = "They look over what you brought and shake their head. Not enough.", List = [] };
			case "warn":
			case "abet":
			case "back": return this.doIntrigue(_d.Do, _d.ID);
			case "sell":
			case "give":
			case "special":
				local before = ::Contacts.Stash.stashItems().len();
				local deal = this.doTrade(_c, _town, _d);
				deal.Taken <- ::Contacts.Stash.stashItems().len() < before;   // a gift can be refused, a sale turned down
				return deal;
		}
		throw "unknown action";
	}

	function doGift( _c )
	{
		local crowns = ::Contacts.Life.hasWant(_c) && _c.Want.Type == "gift" ? _c.Want.Crowns : 0;
		local lines = ::Contacts.Life.giveGift(_c);
		if (lines == null)
			return { Text = "They wave the purse away. Not now.", List = [] };
		local list = [{ id = 10, icon = "ui/icons/asset_money.png", text = "You spend " + crowns + " crowns" }];
		list.extend(lines);
		return { Text = format("You hand over a purse of %d crowns. %s weighs it in one hand and smiles.", crowns, _c.Name), List = list };
	}

	function doIntrigue( _what, _id )
	{
		local I = ::Contacts.Intrigue;
		_id = _id.tointeger();   // it may be stored (whom you backed), and the UI's numbers can come back as floats
		if (_what == "back")
		{
			local k = I.contestOf(_id);
			if (k != null && k.Backed == -1)
				return I.back(k, _id);
		}
		else
		{
			foreach (s in I.schemes())
			{
				if (s.ID == _id && !s.Warned && !s.Abetted)
					return _what == "warn" ? I.warn(s) : I.abet(s);
			}
		}
		return { Text = "It's too late for that now.", List = [] };
	}

	// The goods are looked up again by key, so nothing the screen remembers can sell an item that has moved.
	function doTrade( _c, _town, _d )
	{
		local g = null;
		foreach (x in ::Contacts.Trade.groups(_c))
			if (x.Key == _d.Key) { g = x; break; }
		if (g == null || (g.Special != null) != (_d.Do == "special"))
			return { Text = "That's no longer in your stores.", List = [] };
		if (g.Special == null)
		{
			local items = _d.All ? clone g.Items : [g.Items[0]];
			return _d.Do == "sell" ? ::Contacts.Trade.sell(_c, items) : ::Contacts.Trade.give(_c, items, _town);
		}
		// Handing it over shows the link behind their interest (roleFor's last argument).
		local it = g.Items[0];
		if (::Contacts.Documents.isDocument(it))
		{
			::Contacts.Documents.roleFor(_c, it, true);
			return ::Contacts.Documents.hand(_c, it, g.Special, _town);
		}
		::Contacts.Heirlooms.roleFor(_c, it, true);
		return g.Special == "return" ? ::Contacts.Heirlooms.handBack(_c, it, _town) : ::Contacts.Heirlooms.sellToRival(_c, it);
	}

	// What the strip at the bottom shows. Taken: goods left your stores; Contract: an offer you can hear right away; Met: someone new who is here.
	function resultData( _res, _town )
	{
		local ret = { Text = _res.Text, List = _res.List.map(@(_e) { Icon = "icon" in _e ? _e.icon : null, Text = _e.text }),  Taken = "Taken" in _res && _res.Taken, Contract = null, Met = null };
		if ("ContractID" in _res && ::World.Contracts.getActiveContract() == null)
		{
			foreach (k in ::World.Contracts.getOpenContracts())
				if (k.getID() == _res.ContractID && ::Contacts.Contracts.isOfferedIn(k, _town)) ret.Contract = _res.ContractID;
		}
		if ("Introduced" in _res)
		{
			local c = this.findContact(_town, _res.Introduced);
			if (c != null)
				ret.Met = { UID = c.UID, Name = c.Name };
		}
		return ret;
	}
};
