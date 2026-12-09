// D87 Trading with contacts: pick what to sell or give, item by item, with what each earns shown before you choose.
// Modelled on Star Traders: Frontiers: selling ordinary goods to a contact pays crowns and changes nothing else;
// "intel-like" goods (a huntmaster's beast parts from the company's hunts,
// D85) pay fewer crowns but earn Influence, giving earns Favor (capped by the gift ceiling) and, for intel-like goods, full Influence. Relevance counts: parts are worth
// more while the huntmaster's own town suffers a beast hardship. Every number lives in ::Contacts.Config.Trade and is
// documented on the wiki's work-in-progress page (docs/wiki/Trade-Economy-WIP.md) for tuning from play.

::Contacts.Config.Trade <- {
	SellShare = { love = 0.6, like = 0.45 },   // share of an item's value a contact pays; they don't buy what they're neutral about
	PartsSellShare = 0.4,                      // looted beast parts sold to a huntmaster: fewer crowns...
	PartsSellInfluenceShare = 0.5,             // ...and half the Influence of giving them
	SaleFavor = 0.0,                           // selling never changes Favor; giving does
	PartsRelevanceMult = 1.5,                  // parts' Influence while the huntmaster's town has a beast hardship
	RelevantSituations = ["situation.unhold_attacks", "situation.disappearing_villagers", "situation.terrified_villagers", "situation.terrifying_nightmares", "situation.hunting_season"],
	PageSize = 4                               // groups per page (the footer holds six buttons: four, More, Back)
};

::Contacts.Trade <- {
	function cfg()
	{
		return ::Contacts.Config.Trade;
	}

	function isPart( _c, _item )
	{
		return _c.Archetype == "huntmaster" && (_item.getID() in ::Contacts.BeastParts);
	}

	function isLootedPart( _c, _item )
	{
		return this.isPart(_c, _item) && _item.getFlags().has("Contacts.From");
	}

	// A beast hardship in the huntmaster's own town makes parts count for more.
	function relevance( _c )
	{
		local home = ::Contacts.Life.getHome(_c);
		if (home == null)
			return 1.0;
		foreach (sit in home.getSituations())
			if (this.cfg().RelevantSituations.find(sit.getID()) != null) return this.cfg().PartsRelevanceMult;
		return 1.0;
	}

	function partPoints( _c, _item )
	{
		return this.isLootedPart(_c, _item) ? ::Contacts.BeastParts[_item.getID()] * this.relevance(_c) : 0.0;
	}

	// What one item earns from this contact. Uses their real taste (a sale or gift reveals it, as gifts always have).
	function offer( _c, _item )
	{
		local stash = ::Contacts.Stash;
		local taste = stash.tasteOf(_c, _item);
		local share = taste.Level in this.cfg().SellShare ? this.cfg().SellShare[taste.Level] : 0.0;
		if (this.isLootedPart(_c, _item))
			share = this.cfg().PartsSellShare;
		local pts = this.partPoints(_c, _item);
		return {
			Level = taste.Level,
			Shown = taste.Known ? taste.Level : "neutral",
			SellCrowns = (_item.getValue() * share).tointeger(),
			GiveInfluence = pts,
			SellInfluence = pts * this.cfg().PartsSellInfluenceShare
		};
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
			if (!stash.isGiftable(it) && !this.isPart(_c, it))
				continue;
			local o = this.offer(_c, it);
			if (o.Shown == "refuse")
				continue;
			local key = it.getID() + "|" + stash.itemName(it);   // plain name: Reforged's carries the item's own ID (seen in game: two "Silverware" rows)
			if (!(key in byKey))
			{
				local g = { Key = key, Special = null, Items = [], Name = stash.itemName(it), Icon = it.getIcon(),
					Rank = o.Shown == "love" ? 0 : o.Shown == "like" ? 1 : 2, Offer = o };
				byKey[key] <- g;
				list.push(g);
			}
			byKey[key].Items.push(it);
		}
		// Looted parts first within a group, so "give one" spends a part that counts.
		foreach (g in list)
		{
			if (g.Special != null)
				continue;
			local self = this;
			g.Items.sort(@(_a, _b) (_b.getFlags().has("Contacts.From") ? 1 : 0) <=> (_a.getFlags().has("Contacts.From") ? 1 : 0));
			g.Looted <- g.Items.filter(@(_i, _x) self.isLootedPart(_c, _x)).len();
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

	function partsInfluence( _c, _items, _share = 1.0 )
	{
		local p = 0.0;
		foreach (it in _items)
			p += this.partPoints(_c, it) * _share;
		return p;
	}

	// The Influence a raw amount would really add (gains shrink as Influence rises).
	function scaled( _c, _raw )
	{
		return _raw * ::Math.maxf(0.1, 1.0 - _c.Influence / 120.0);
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
	function give( _c, _items, _town )
	{
		local m = ::Contacts.Manager;
		local stash = ::Contacts.Stash;
		local pts = this.partsInfluence(_c, _items);
		local res = null;
		if (_items.len() == 1)
			res = stash.give(_c, _items[0], _town);
		else
		{
			res = { Text = "", List = [] };
			local level = stash.tasteOf(_c, _items[0]).Level;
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
		}
		if (pts > 0)
		{
			local inf0 = _c.Influence;
			m.addInfluence(_c.UID, pts, "trophies from the company's hunts");
			res.List.push({ id = 11, icon = ::Contacts.Icons.Influence, text = format("%s's Influence: [color=%s]+%d[/color] (word of the beasts you killed gets around)",
				_c.Name, ::Const.UI.Color.PositiveEventValue, ((_c.Influence - inf0) + 0.5).tointeger()) });
		}
		::Contacts.Debug.log(format("Trade: gave %d x %s to %s (parts %.1f)", _items.len(), stash.itemName(_items[0]), _c.Name, pts));
		return res;
	}

	// Sell: crowns at their price for what they like or love, a little goodwill, and half a part's Influence.
	function sell( _c, _items )
	{
		local m = ::Contacts.Manager;
		local stash = ::Contacts.Stash;
		local res = { Text = "", List = [] };
		local crowns = 0;
		foreach (it in _items)
			crowns += this.offer(_c, it).SellCrowns;
		if (crowns <= 0)
		{
			res.Text = _c.Name + " shakes their head. \"Not something I'd pay for.\"";
			return res;
		}
		local pts = this.partsInfluence(_c, _items, this.cfg().PartsSellInfluenceShare);
		local name = stash.itemName(_items[0]);
		this.revealTaste(_c, _items[0], res);
		foreach (it in _items)
			::World.Assets.getStash().remove(it);
		::World.Assets.addMoney(crowns);
		if (this.cfg().SaleFavor > 0)
			m.addFavor(_c.UID, this.cfg().SaleFavor, "a fair deal", false);
		m.remember(_c, "Bought " + ::Contacts.UI.counted(_items.len(), name) + " from you", this.cfg().SaleFavor);
		res.List.insert(0, { id = 10, icon = "ui/items/" + _items[0].getIcon(), text = "You sell " + ::Contacts.UI.counted(_items.len(), name) });
		res.List.push({ id = 11, icon = "ui/icons/asset_money.png", text = format("You receive [color=%s]%d[/color] crowns", ::Const.UI.Color.PositiveEventValue, crowns) });
		if (pts > 0)
		{
			local inf0 = _c.Influence;
			m.addInfluence(_c.UID, pts, "trophies from the company's hunts");
			res.List.push({ id = 13, icon = ::Contacts.Icons.Influence, text = format("%s's Influence: [color=%s]+%d[/color] (they'll sell them on with your name attached)",
				_c.Name, ::Const.UI.Color.PositiveEventValue, ((_c.Influence - inf0) + 0.5).tointeger()) });
		}
		res.Text = format("%s counts out the coin without haggling much. \"%s. Good doing business with you.\"", _c.Name,
			_items.len() == 1 ? "A fair price for it" : "A fair price for the lot");
		::Contacts.Debug.log(format("Trade: sold %d x %s to %s for %d crowns (parts %.1f)", _items.len(), name, _c.Name, crowns, pts));
		return res;
	}
};
