// D87 Trading with contacts: pick what to sell or give, item by item, with what each earns shown before you choose.
// Modelled on Star Traders: Frontiers: selling ordinary goods to a contact pays crowns and changes nothing else.
// Intel (decided 2026-12-10, was a huntmaster's looted beast parts only): treasures, ingredients and trade goods
// taken in battle are intel on whoever dropped them (::Contacts.IntelSources). A contact who takes that kind pays
// fewer crowns for it but gains Influence; giving earns Favor (capped by the gift ceiling) and full Influence.
// Relevance counts: intel is worth more while the contact's own town suffers a hardship from those enemies. Contacts
// don't take intel on enemies they don't care about, unless they'd want the thing itself. Every number lives in
// ::Contacts.Config.Trade and is documented on the wiki's work-in-progress page (docs/wiki/Trade-Economy-WIP.md).

::Contacts.Config.Trade <- {
	SellShare = { love = 0.6, like = 0.45 },   // share of an item's value a contact pays; they don't buy what they're neutral about
	IntelSellShare = 0.4,                      // intel sold to a contact who takes it: fewer crowns...
	IntelSellInfluenceShare = 0.5,             // ...and half the Influence of giving it
	IntelValuePerPoint = 300.0,                // Influence points of intel that isn't a beast part: value / 300...
	IntelPointsMin = 1.0, IntelPointsMax = 5.0,   // ...from 1 to 5 (beast parts: ::Contacts.BeastParts, by the beast's strength)
	SaleFavor = 0.0,                           // selling never changes Favor; giving does
	IntelRelevanceMult = 1.5,                  // intel's Influence while the contact's town suffers from those enemies
	RelevantSituations = { beasts = ["situation.hunting_season"] },   // besides the troubles (Config.Battle.TroubleSituations)
	PageSize = 4                               // groups per page (the footer holds six buttons: four, More, Back)
};

::Contacts.Trade <- {
	function cfg()
	{
		return ::Contacts.Config.Trade;
	}

	// Bought beast parts are still a huntmaster's trade (no Influence: they tell nothing of the company's hunts).
	function isPart( _c, _item )
	{
		return _c.Archetype == "huntmaster" && (_item.getID() in ::Contacts.BeastParts);
	}

	// Whether this contact takes this item as intel: their kind wants word of those enemies (a lord or vizier only
	// of another house's soldiers).
	function takes( _c, _item )
	{
		local cat = ::Contacts.Stash.intelOf(_item);
		if (cat == null)
			return false;
		local src = ::Contacts.IntelSources[cat];
		if (src.Takers.find(_c.Archetype) == null)
			return false;
		return !("OtherHouse" in src) || ::Contacts.Stash.intelHouseOf(_item) != _c.FactionID;
	}

	// A hardship in the contact's own town from those enemies makes their intel count for more.
	function relevance( _c, _cat )
	{
		local home = ::Contacts.Life.getHome(_c);
		if (home == null || _cat == null)
			return 1.0;
		foreach (sit in home.getSituations())
			if (this.relevantTo(sit.getID(), _cat)) return this.cfg().IntelRelevanceMult;
		return 1.0;
	}

	function relevantTo( _sid, _cat )
	{
		local extra = this.cfg().RelevantSituations;
		if ((_cat in extra) && extra[_cat].find(_sid) != null)
			return true;
		local troubles = ::Contacts.Config.Battle.TroubleSituations;
		if (!(_sid in troubles) || _cat == "caravans" || _cat == "legendary")
			return false;
		local who = troubles[_sid];
		if (who.find("*") != null)
			return true;   // a siege: any enemy
		if (who.find("raider") != null)
			return ["brigands", "nomads", "barbarians", "greenskins"].find(_cat) != null;
		foreach (n in ::Contacts.IntelSources[_cat].Factions)
			if (who.find(n) != null) return true;
		return false;
	}

	// The Influence one item of intel is worth to this contact (0: not intel they take).
	function intelPoints( _c, _item )
	{
		if (!this.takes(_c, _item))
			return 0.0;
		local id = _item.getID();
		local c = this.cfg();
		local pts = (id in ::Contacts.BeastParts) ? ::Contacts.BeastParts[id]
			: ::Math.maxf(c.IntelPointsMin, ::Math.minf(c.IntelPointsMax, _item.getValue() / c.IntelValuePerPoint));
		return pts * this.relevance(_c, ::Contacts.Stash.intelOf(_item));
	}

	// What one item earns from this contact. Previews use only the taste you know of (bug sweep: prices leaked
	// hidden tastes); the trade itself uses their real taste, and a sale or gift then reveals it.
	function offer( _c, _item )
	{
		local stash = ::Contacts.Stash;
		local taste = stash.tasteOf(_c, _item);
		local shown = taste.Known ? taste.Level : taste.ShownLevel;   // the taste you are entitled to see (bug sweep 2)
		local intel = this.takes(_c, _item);
		local share = intel ? this.cfg().IntelSellShare : (shown in this.cfg().SellShare ? this.cfg().SellShare[shown] : 0.0);
		local realShare = taste.Level == "refuse" ? 0.0 : (intel ? this.cfg().IntelSellShare : (taste.Level in this.cfg().SellShare ? this.cfg().SellShare[taste.Level] : 0.0));
		local pts = taste.Level == "refuse" ? 0.0 : this.intelPoints(_c, _item);
		local shownPts = this.intelPoints(_c, _item);
		return {
			Level = taste.Level,
			Shown = shown,
			Intel = intel,
			SellCrowns = (_item.getValue() * share).tointeger(),       // preview
			RealSellCrowns = (_item.getValue() * realShare).tointeger(),
			GiveInfluence = shownPts,                                   // preview
			SellInfluence = shownPts * this.cfg().IntelSellInfluenceShare,
			RealPoints = pts
		};
	}

	// Influence a run of raw gains really adds, each scaled at the Influence the previous one left (gains shrink as
	// Influence rises). Batches are applied item by item too (bug sweep: one big sum beat giving one at a time).
	function scaledRun( _c, _raws )
	{
		local inf = _c.Influence;
		local total = 0.0;
		foreach (r in _raws)
		{
			local g = r * ::Math.maxf(0.1, 1.0 - inf / 120.0);
			inf = ::Math.minf(100.0, inf + g);
			total += g;
		}
		return total;
	}

	// Everything in the stores this contact would take, grouped by kind (papers and heirlooms one by one), best first.
	function groups( _c )
	{
		local stash = ::Contacts.Stash;
		local byKey = {};
		local list = [];
		foreach (it in stash.stashItems())
		{
			local special = ::Contacts.Documents.isDocument(it) ? ::Contacts.Documents.roleFor(_c, it)
				: (::Contacts.Heirlooms.isHeirloom(it) ? ::Contacts.Heirlooms.roleFor(_c, it) : null);
			if (special != null)
			{
				list.push({ Key = "s" + list.len(), Special = special, Items = [it], Name = stash.itemName(it), Icon = it.getIcon(), Rank = -1 });
				continue;
			}
			if (::Contacts.Heirlooms.isHeirloom(it))
				continue;   // someone else's family heirloom isn't plain trade goods (bug sweep)
			if (!stash.isGiftable(it) && !this.isPart(_c, it) && !this.takes(_c, it))
				continue;   // intel they take counts though it's no gift kind (salt from a caravan, a goblin's insignia)
			local o = this.offer(_c, it);
			if (o.Shown == "refuse")
				continue;
			// Intel on enemies they don't care about isn't theirs to take, unless they'd want the thing itself
			// (decided 2026-12-10: every contact took every kind of intel as a polite gift).
			if (!o.Intel && o.Shown == "neutral" && stash.intelOf(it) != null)
				continue;
			// Items group only when they'd be priced alike: same kind (plain name; Reforged's raw name carries the item's ID),
			// same house colors, intel they take on the same enemy or not (bug sweep: one offer stood for items that differ).
			local house = stash.houseOf(it);
			local key = it.getID() + "|" + stash.itemName(it) + "|" + (house == null ? "-" : house) + "|"
				+ (o.Intel ? stash.intelOf(it) + ":" + stash.intelHouseOf(it) : "-");
			if (!(key in byKey))
			{
				local g = { Key = key, Special = null, Items = [], Name = stash.itemName(it), Icon = it.getIcon(),
					Rank = o.Shown == "love" ? 0 : o.Shown == "like" ? 1 : 2, Offer = o };
				byKey[key] <- g;
				list.push(g);
			}
			byKey[key].Items.push(it);
		}
		// Items a want of theirs is waiting for are kept back for the hand-over on their page, bought ones first so
		// looted parts stay tradeable (bug sweep 2: the wiki promised it, the trade screen sold them).
		if (::Contacts.Life.hasWant(_c) && _c.Want.Type == "items" && ("ItemID" in _c.Want))
		{
			local left = _c.Want.Count;
			foreach (looted in [false, true])
			{
				foreach (g in list)
				{
					if (g.Special != null)
						continue;
					local keep = [];
					foreach (x in g.Items)
					{
						if (left > 0 && x.getID() == _c.Want.ItemID && x.getFlags().has("Contacts.From") == looted)
							left--;
						else
							keep.push(x);
					}
					g.Items = keep;
				}
			}
			list = list.filter(@(_i, _g) _g.Items.len() != 0);
		}
		foreach (g in list)
		{
			if (g.Special != null)
				continue;
			g.Items.sort(@(_a, _b) _b.getValue() <=> _a.getValue());   // the best kept first
			g.Offer = this.offer(_c, g.Items[0]);   // the offer of the item actually traded first
			g.Intel <- g.Offer.Intel ? stash.intelSubject(g.Items[0], stash.intelOf(g.Items[0])) : null;   // what it's intel on, for them
		}
		list.sort(function( _a, _b ) {
			if (_a.Rank != _b.Rank)
				return _a.Rank <=> _b.Rank;
			return (_b.Items[0].getValue() * _b.Items.len()) <=> (_a.Items[0].getValue() * _a.Items.len());
		});
		return list;
	}

	// Favor for giving these items as one gift (their summed value), after the recent-gift and ceiling rules.
	function giftFavor( _c, _items, _level )
	{
		local cfg = ::Contacts.Config.Stash;
		local value = 0;
		foreach (it in _items)
			value += it.getValue();
		local mult = _level == "love" ? cfg.LoveMult : _level == "like" ? cfg.LikeMult : cfg.NeutralMult;
		local v = ::Math.maxf(cfg.GiftMin, ::Math.minf(cfg.GiftMax, value / cfg.GiftValuePerFavor * mult));
		local n = ::Contacts.Stash.recentGifts(_c);
		v *= n == 0 ? 1.0 : n == 1 ? 0.5 : 0.25;
		return ::Math.maxf(0.0, ::Math.minf(v, cfg.GiftCeiling - _c.Favor));
	}

	function revealTaste( _c, _item, _res )
	{
		local taste = ::Contacts.Stash.tasteOf(_c, _item);
		if (taste.Trait != null && !taste.Trait.Known && taste.Level != "neutral")
		{
			taste.Trait.Known = true;
			_res.List.push({ id = 12, icon = ::Contacts.UI.traitIcon(taste.Trait.ID), text = "You learn something about them: " + ::Contacts.UI.traitText(taste.Trait) });
		}
	}

	// Give: one item goes through the gift path (taste lines, show-off, free intel); several count as one gift.
	// A refusal refuses the lot: nothing is taken and no Influence moves (bug sweep).
	function give( _c, _items, _town )
	{
		local m = ::Contacts.Manager;
		local stash = ::Contacts.Stash;
		local level = stash.tasteOf(_c, _items[0]).Level;
		if (level == "refuse")
			return stash.give(_c, _items[0], _town);
		local raws = [];
		foreach (it in _items)
			raws.push(this.offer(_c, it).RealPoints);
		local res = null;
		if (_items.len() == 1)
			res = stash.give(_c, _items[0], _town);
		else
		{
			res = { Text = "", List = [] };
			local favor = this.giftFavor(_c, _items, level);
			this.revealTaste(_c, _items[0], res);
			local name = stash.itemName(_items[0]);
			foreach (it in _items)
				::World.Assets.getStash().remove(it);
			if (!("GiftDays" in _c) || _c.GiftDays == null)
				_c.GiftDays <- [];
			_c.GiftDays.push(::World.getTime().Days);
			while (_c.GiftDays.len() > 3)
				_c.GiftDays.remove(0);
			if (favor > 0)
				m.addFavor(_c.UID, favor, "gift", false);
			m.remember(_c, "Gave them " + ::Contacts.UI.counted(_items.len(), name), favor);
			res.List.insert(0, { id = 10, icon = "ui/items/" + _items[0].getIcon(), text = "You give away " + ::Contacts.UI.counted(_items.len(), name) });
			if (favor > 0)
				res.List.push({ id = 20, icon = "ui/icons/relations.png", text = format("%s's Favor: [color=%s]+%d[/color] (now %s)",
					_c.Name, ::Const.UI.Color.PositiveEventValue, (favor + 0.5).tointeger(), m.getFavorLabel(_c.Favor)) });
			res.Text = level == "love" ? format("%s looks the lot over twice. \"All of it? You know what I like.\"", _c.Name)
				: format("%s accepts the %s with a nod.", _c.Name, ::Contacts.UI.counted(_items.len(), name));
			if (favor <= 0)
				res.Text += " Gifts alone won't win more of their trust: they'll judge you by what you do.";
			// The one-at-a-time extras, once for the whole gift (decided after the bug sweep). Items[0] is the most valuable.
			if (level == "love" && _items[0].getValue() >= stash.cfg().ShowOffValue)
				stash.showOff(_c, res);
			if (level == "love" && _town != null && ["scholar", "herbalist", "prior"].find(_c.Archetype) != null)
				stash.freeIntel(_c, _town, res);
		}
		this.addIntelInfluence(_c, raws, "what it tells of " + stash.intelSubjectOr(_items[0]) + " is worth knowing", res);
		::Contacts.Debug.log(format("Trade: gave %d x %s to %s", _items.len(), stash.itemName(_items[0]), _c.Name));
		return res;
	}

	// Intel's Influence, item by item; one result line with the real change.
	function addIntelInfluence( _c, _raws, _why, _res )
	{
		local inf0 = _c.Influence;
		foreach (r in _raws)
			if (r > 0) ::Contacts.Manager.addInfluence(_c.UID, r, "intel from the company's battles");
		local gained = ((_c.Influence - inf0) + 0.5).tointeger();
		if (gained > 0)
			_res.List.push({ id = 13, icon = ::Contacts.Icons.Influence, text = format("%s's Influence: [color=%s]+%d[/color] (%s)",
				_c.Name, ::Const.UI.Color.PositiveEventValue, gained, _why) });
	}

	// Sell: crowns at their real price for what they like or love. Items they won't pay for stay in your stores
	// (bug sweep: "sell all" used to hand them over for nothing). Intel they take adds half its Influence.
	function sell( _c, _items )
	{
		local m = ::Contacts.Manager;
		local stash = ::Contacts.Stash;
		local res = { Text = "", List = [] };
		local crowns = 0;
		local sold = [];
		local raws = [];
		foreach (it in _items)
		{
			local o = this.offer(_c, it);
			if (o.RealSellCrowns <= 0)
				continue;
			sold.push(it);
			crowns += o.RealSellCrowns;
			raws.push(o.RealPoints * this.cfg().IntelSellInfluenceShare);
		}
		if (sold.len() == 0)
		{
			this.revealTaste(_c, _items[0], res);
			res.Text = _c.Name + " shakes their head. \"Not something I'd pay for.\"";
			return res;
		}
		local name = stash.itemName(sold[0]);
		this.revealTaste(_c, sold[0], res);
		foreach (it in sold)
			::World.Assets.getStash().remove(it);
		::World.Assets.addMoney(crowns);
		if (this.cfg().SaleFavor > 0)
			m.addFavor(_c.UID, this.cfg().SaleFavor, "a fair deal", false);
		m.remember(_c, "Bought " + ::Contacts.UI.counted(sold.len(), name) + " from you", this.cfg().SaleFavor);
		res.List.insert(0, { id = 10, icon = "ui/items/" + sold[0].getIcon(), text = "You sell " + ::Contacts.UI.counted(sold.len(), name) });
		res.List.push({ id = 11, icon = "ui/icons/asset_money.png", text = format("You receive [color=%s]%d[/color] crowns", ::Const.UI.Color.PositiveEventValue, crowns) });
		if (sold.len() < _items.len())
			res.List.push({ id = 12, icon = "ui/icons/warning.png", text = format("They wouldn't pay for the other %d; you keep them", _items.len() - sold.len()) });
		this.addIntelInfluence(_c, raws, "they'll pass it on with your name attached", res);
		res.Text = format("%s counts out the coin without haggling much. \"%s. Good doing business with you.\"", _c.Name,
			sold.len() == 1 ? "A fair price for it" : "A fair price for the lot");
		::Contacts.Debug.log(format("Trade: sold %d x %s to %s for %d crowns", sold.len(), name, _c.Name, crowns));
		return res;
	}
};
