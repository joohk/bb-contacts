// M4 pass 2, slice 2b: the stash. Items carry names, and contacts want specific things (gifts,
// #6 "Bring me...", #13 heraldry, #14 patronage trade; plumbing PE provenance, PF hand-over, PI text hygiene).

::Contacts.Stash <- {
	LastSwap = null,   // runtime: the shop swap in progress (what moved, crowns before)

	function cfg()
	{
		return ::Contacts.Config.Stash;
	}

	function today()
	{
		return ::World.getTime().Days;
	}

	// Saved tallies (created on demand, so older saves need no migration).
	function st()
	{
		local s = ::Contacts.Manager.State;
		if (!("Stash" in s) || s.Stash == null)
			s.Stash <- {};
		foreach (k in ["Trade", "HeraldrySold", "HeraldryRival"])
		{
			if (!(k in s.Stash))
				s.Stash[k] <- {};
		}
		return s.Stash;
	}

	function stashItems()
	{
		local ret = [];
		foreach (it in ::World.Assets.getStash().getItems())
		{
			if (it != null)
				ret.push(it);
		}
		return ret;
	}

	function itemName( _item )
	{
		return ::Contacts.UI.plainText(_item.getName());
	}

	// ---------------------------------------------------------------- what an item is
	// The house whose colors a shield or surcoat bears (vanilla saves the banner number with the item).
	function houseOf( _item )
	{
		local id = _item.getID();
		if (id.find("faction_") == null && id.find("heraldic") == null)
			return null;
		local banner = ::Contacts.Contracts.getM(_item, "Faction", null);
		if (banner == null)
			return null;
		foreach (f in ::World.FactionManager.getFactionsOfType(::Const.FactionType.NobleHouse))
		{
			if (f.getBanner() == banner)
				return f;
		}
		return null;
	}

	function categoriesOf( _item )
	{
		local ret = [];
		local id = _item.getID();
		foreach (cat, ids in ::Contacts.ItemTastes)
		{
			if (ids.find(id) != null)
				ret.push(cat);
		}
		if (_item.isItemType(::Const.Items.ItemType.Named) || _item.isItemType(::Const.Items.ItemType.Legendary))
			ret.push("named");
		if (this.houseOf(_item) != null)
			ret.push("heraldry");
		return ret;
	}

	// How a contact takes an item: { Level = "love"|"like"|"neutral"|"refuse", Trait, Known }.
	// Known: the player could have guessed it (the archetype is public, or the trait behind it is already known).
	function tasteOf( _c, _item )
	{
		local cats = this.categoriesOf(_item);
		// Beast parts are a huntmaster's trade, whatever else they are: never refused, even by a pious one (decided
		// after the bug sweep). So is intel a contact takes: a prior takes the dead's vampire dust (decided 2026-12-10).
		local partsTrade = (_c.Archetype == "huntmaster" && (_item.getID() in ::Contacts.BeastParts)) || ::Contacts.Trade.takes(_c, _item);
		local rank = { neutral = 0, like = 1, love = 2, refuse = 3 };
		// ShownLevel: the best taste the player is entitled to know (public archetype rules and known traits). A hidden
		// trait may outrank it, but previews must still show it (bug sweep 2: they fell back to "neutral", which hid a
		// public taste and hinted at the hidden trait).
		local best = { Level = "neutral", Trait = null, Known = true, ShownLevel = "neutral" };   // fields are updated in place (closures can't assign outer locals)
		local consider = function( _level, _trait ) {
			if (rank[_level] > rank[best.Level] || (rank[_level] == rank[best.Level] && _trait == null))
			{
				best.Level = _level;
				best.Trait = _trait;
				best.Known = _trait == null || _trait.Known;
			}
			if ((_trait == null || _trait.Known) && rank[_level] > rank[best.ShownLevel])
				best.ShownLevel = _level;
		};
		foreach (rule in ::Contacts.TasteRules)
		{
			local why = this.ruleMatch(_c, rule);
			if (why == null)
				continue;
			foreach (pair in [["Refuses", "refuse"], ["Loves", "love"], ["Likes", "like"]])
			{
				if (!(pair[0] in rule))
					continue;
				if (partsTrade && pair[1] == "refuse")
					continue;
				foreach (cat in rule[pair[0]])
				{
					if (cats.find(cat) != null)
						consider(pair[1], why.Trait);
				}
			}
		}
		// A lord who hates a house would hang its shield in his hall.
		local house = cats.find("heraldry") != null ? this.houseOf(_item) : null;
		if (house != null)
		{
			if (_c.FactionID == house.getID())
				consider("refuse", null);   // their own dead men's shields
			foreach (t in _c.Traits)
			{
				if (t.ID == "hates_house" && t.Param == house.getID())
					consider("love", t);
			}
		}
		return best;
	}

	function ruleMatch( _c, _rule )
	{
		if (("Archetypes" in _rule) && _rule.Archetypes.find(_c.Archetype) != null)
			return { Trait = null };
		if ("Traits" in _rule)
		{
			foreach (t in _c.Traits)
			{
				if (_rule.Traits.find(t.ID) != null)
					return { Trait = t };
			}
		}
		return null;
	}

	// ---------------------------------------------------------------- gifts (#5)
	function recentGifts( _c )
	{
		if (!("GiftDays" in _c) || _c.GiftDays == null)
			return 0;
		local since = this.today() - this.cfg().GiftRepeatDays;
		local n = 0;
		foreach (d in _c.GiftDays)
			n += d > since ? 1 : 0;
		return n;
	}

	function giftFavor( _c, _item, _taste )
	{
		local cfg = this.cfg();
		local mult = _taste.Level == "love" ? cfg.LoveMult : _taste.Level == "like" ? cfg.LikeMult : cfg.NeutralMult;
		local v = ::Math.maxf(cfg.GiftMin, ::Math.minf(cfg.GiftMax, _item.getValue() / cfg.GiftValuePerFavor * mult));
		local n = this.recentGifts(_c);
		v *= n == 0 ? 1.0 : n == 1 ? 0.5 : 0.25;
		// Gifts never lift Favor above the ceiling: deeds make allies.
		return ::Math.maxf(0.0, ::Math.minf(v, cfg.GiftCeiling - _c.Favor));
	}

	function isGiftable( _item )
	{
		if (_item.isItemType(::Const.Items.ItemType.Food) || _item.isItemType(::Const.Items.ItemType.Supply)
			|| _item.isItemType(::Const.Items.ItemType.Quest))
			return false;
		return this.categoriesOf(_item).len() != 0;
	}

	// PF: up to 5 stash items, best match first. Ranked only by what the player could know (no hidden-trait leaks).
	function offerCandidates( _c, _max = 5 )
	{
		local order = { love = 0, like = 1, neutral = 2, refuse = 3 };
		local seen = {};
		local list = [];
		foreach (it in this.stashItems())
		{
			// Stretch #4 and #8: papers and heirlooms that concern this contact come first, as what they are.
			local special = ::Contacts.Documents.isDocument(it) ? ::Contacts.Documents.roleFor(_c, it)
				: (::Contacts.Heirlooms.isHeirloom(it) ? ::Contacts.Heirlooms.roleFor(_c, it) : null);
			if (special != null)
			{
				list.push({ Item = it, Shown = "special", Special = special, Rank = -1, Value = it.getValue() });
				continue;
			}
			if (!this.isGiftable(it))
				continue;
			local key = it.getID() + "|" + this.itemName(it);
			if (key in seen)
				continue;   // one of each kind is enough to offer
			seen[key] <- true;
			local t = this.tasteOf(_c, it);
			local shown = t.Known ? t.Level : t.ShownLevel;
			if (shown == "refuse" || (shown == "neutral" && this.intelOf(it) != null && !::Contacts.Trade.takes(_c, it)))
				continue;   // as on the trade screen: intel on enemies they don't care about (decided 2026-12-10)
			list.push({ Item = it, Shown = shown, Special = null, Rank = order[shown], Value = it.getValue() });
		}
		list.sort(function( _a, _b ) {
			if (_a.Rank != _b.Rank)
				return _a.Rank <=> _b.Rank;
			return _b.Value <=> _a.Value;
		});
		return list.len() > _max ? list.slice(0, _max) : list;
	}

	function shownTasteText( _level, _intel = false )
	{
		switch (_level)
		{
			case "love": return "They'd treasure this";
			case "like": return "A fine gift for them";
		}
		return _intel ? "Welcome as intel" : "A polite gift";   // intel they take is wanted for what it tells (2026-12-10)
	}

	// Hand an item over as a gift. Returns { Text, List } for the dialog.
	function give( _c, _item, _town = null )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local cfg = this.cfg();
		local name = this.itemName(_item);
		local taste = this.tasteOf(_c, _item);
		local res = { Text = "", List = [] };
		local learned = null;
		if (taste.Trait != null && !taste.Trait.Known && taste.Level != "neutral")
		{
			taste.Trait.Known = true;
			learned = taste.Trait;
		}
		if (taste.Level == "refuse")
		{
			m.addFavor(_c.UID, cfg.RefuseFavor, "refused gift", false);
			m.remember(_c, "Refused your gift of " + name, cfg.RefuseFavor);
			local house = this.houseOf(_item);
			res.Text = house != null && house.getID() == _c.FactionID
				? format("%s looks at the %s, then at you. \"That was carried by one of ours. Take it away.\"", _c.Name, name)
				: format("%s looks at the %s and does not take it. \"You mistake me for someone else.\"", _c.Name, name);
			res.List.push({ id = 20, icon = "ui/icons/relations.png", text = format("%s's Favor: [color=%s]%d[/color] (now %s)",
				_c.Name, ::Const.UI.Color.NegativeEventValue, cfg.RefuseFavor.tointeger(), m.getFavorLabel(_c.Favor)) });
		}
		else
		{
			local favor = this.giftFavor(_c, _item, taste);
			::World.Assets.getStash().remove(_item);
			if (!("GiftDays" in _c) || _c.GiftDays == null)
				_c.GiftDays <- [];
			_c.GiftDays.push(this.today());
			while (_c.GiftDays.len() > 3)
				_c.GiftDays.remove(0);
			if (favor > 0)
				m.addFavor(_c.UID, favor, "gift", false);
			m.remember(_c, "Gave them " + name, favor);
			res.List.push({ id = 10, icon = "ui/items/" + _item.getIcon(), text = "You give away " + name });
			if (favor > 0)
				res.List.push({ id = 20, icon = "ui/icons/relations.png", text = format("%s's Favor: [color=%s]+%d[/color] (now %s)",
					_c.Name, ::Const.UI.Color.PositiveEventValue, (favor + 0.5).tointeger(), m.getFavorLabel(_c.Favor)) });
			switch (taste.Level)
			{
				case "love":
					res.Text = format("%s turns the %s over in their hands for a long moment. \"Where did you find this?\" They don't hide how pleased they are.", _c.Name, name);
					break;
				case "like":
					res.Text = format("%s accepts the %s with a nod. A fine thing, and they know its worth.", _c.Name, name);
					break;
				default:
					res.Text = format("%s thanks you for the %s, politely enough.", _c.Name, name);
			}
			if (favor <= 0)
				res.Text += " Gifts alone won't win more of their trust: they'll judge you by what you do.";
			if (taste.Level == "love" && _item.getValue() >= cfg.ShowOffValue)
				this.showOff(_c, res);
			// Scholars, herbalists and priors who love a gift share what they know, once, for free.
			if (taste.Level == "love" && _town != null && ["scholar", "herbalist", "prior"].find(_c.Archetype) != null)
				this.freeIntel(_c, _town, res);
		}
		if (learned != null)
			res.List.push({ id = 12, icon = ui.traitIcon(learned.ID), text = "You learn something about them: " + ui.traitText(learned) });
		::Contacts.Debug.log(format("Gift: %s to %s (%s)", name, _c.Name, taste.Level));
		return res;
	}

	// A loved valuable gift is shown off: the Influence it really adds (bug sweep 2: the line always said +2).
	function showOff( _c, _res )
	{
		local inf0 = _c.Influence;
		::Contacts.Manager.addInfluence(_c.UID, 2.0, "showed off a gift");
		local gained = ((_c.Influence - inf0) + 0.5).tointeger();
		if (gained > 0)
			_res.List.push({ id = 21, icon = ::Contacts.Icons.Influence, text = format("%s shows it off to their peers: Influence +%d", _c.Name, gained) });
	}

	// A loved gift's free share of what they know: at most once every FreeIntelDays, on its own timer so it never
	// blocks the paid Intel (decided after bug sweep 2: a scholar gave a legendary site per loved gift).
	function freeIntel( _c, _town, _res )
	{
		local svc = ::Contacts.Services;
		local profile = svc.getProfile(_c);
		if (profile == null || profile.Intel == null)
			return;
		local day = ::World.getTime().Days;
		if (("FreeIntelDay" in _c) && day - _c.FreeIntelDay < this.cfg().FreeIntelDays)
			return;
		local target = svc.findIntel(_c, _town);
		if (target == null)
			return;
		local sub = { Text = "", List = [] };
		svc.doIntel(_c, _town, { Target = target }, sub);
		_c.FreeIntelDay <- day;
		_res.Text += "\n\n" + sub.Text;
		foreach (e in sub.List)
			_res.List.push(e);
	}

	// ---------------------------------------------------------------- item and supply wants (#6)
	function itemInfo( _script )
	{
		local it = ::new("scripts/items/" + _script);
		return { ID = it.getID(), Name = this.itemName(it), Icon = it.getIcon(), Value = it.getValue() };
	}

	function countItems( _id )
	{
		local n = 0;
		foreach (it in this.stashItems())
			n += it.getID() == _id ? 1 : 0;
		return n;
	}

	function foodItems()
	{
		return this.stashItems().filter(@(_i, _it) _it.isItemType(::Const.Items.ItemType.Food));
	}

	// Food counts by amount, a full sack being 25 (decided after sweep 3: scraps of 1-3 counted as whole sacks).
	SackAmount = 25.0,

	function foodSacks()
	{
		local total = 0.0;
		foreach (it in this.foodItems())
			total += it.getAmount();
		return (total / this.SackAmount).tointeger();
	}

	// What the company has towards a want: { Have, Need }.
	function wantProgress( _w )
	{
		switch (_w.Type)
		{
			case "items": return { Have = this.countItems(_w.ItemID), Need = _w.Count };
			case "food": return { Have = this.foodSacks(), Need = _w.Count };
			case "medicine": return { Have = ::World.Assets.getMedicine(), Need = _w.Count };
			case "armor_parts": return { Have = ::World.Assets.getArmorParts(), Need = _w.Count };
		}
		return null;
	}

	function heirloomHeld( _c )
	{
		return ::Contacts.Life.hasWant(_c) && _c.Want.Type == "heirloom" && ::Contacts.Heirlooms.held(_c.UID, true) != null;
	}

	function canHandOver( _c )
	{
		if (!::Contacts.Life.hasWant(_c))
			return false;
		if (_c.Want.Type == "heirloom")
			return this.heirloomHeld(_c);
		local p = this.wantProgress(_c.Want);
		return p != null && p.Have >= p.Need;
	}

	function handOverText( _w )
	{
		switch (_w.Type)
		{
			case "items": return "Hand over " + ::Contacts.UI.counted(_w.Count, _w.ItemName) + ".";
			case "food": return format("Hand over %d sacks of provisions.", _w.Count);
			case "medicine": return format("Hand over %d medical supplies.", _w.Count);
			case "armor_parts": return format("Hand over %d tools and supplies.", _w.Count);
			case "heirloom": local r = ::Contacts.Heirlooms.ref(_w.ItemName); return "Give back " + r + ".";
		}
		return "Hand it over.";
	}

	// Take what they asked for out of the stores, then reward them (D36's reward, plus extras for these kinds).
	function handOver( _c, _town = null )
	{
		if (!this.canHandOver(_c))
			return null;
		local w = _c.Want;
		if (w.Type == "heirloom")
			return ::Contacts.Heirlooms.handBack(_c, ::Contacts.Heirlooms.held(_c.UID, true), _town);
		local m = ::Contacts.Manager;
		local res = { Text = "", List = [] };
		local extra = [];
		local pre = null;   // set where a hand-over adds its own extras before the want's reward (sweep 5)
		local how = "";
		switch (w.Type)
		{
			case "items":
				// Bought copies go first, so looted parts stay to trade (sweep 3: the first matches in stash order went).
				local stash = ::World.Assets.getStash();
				local matches = this.stashItems().filter(@(_i, _it) _it.getID() == w.ItemID);
				matches.sort(@(_a, _b) (_a.getFlags().has("Contacts.From") ? 1 : 0) <=> (_b.getFlags().has("Contacts.From") ? 1 : 0));
				for (local i = 0; i < w.Count && i < matches.len(); i++)
					stash.remove(matches[i]);
				local crowns = (w.Value * w.Count * this.cfg().ItemWantCrownShare).tointeger();
				::World.Assets.addMoney(crowns);
				res.List.push({ id = 10, icon = "ui/items/" + w.Icon, text = "You hand over " + ::Contacts.UI.counted(w.Count, w.ItemName) });
				res.List.push({ id = 11, icon = "ui/icons/asset_money.png", text = format("They pay you [color=%s]%d[/color] crowns for them", ::Const.UI.Color.PositiveEventValue, crowns) });
				res.Text = _c.Name + " looks over what you brought twice, then pays you for it. \"Exactly what I needed.\"";
				how = "you brought them " + ::Contacts.UI.counted(w.Count, w.ItemName);
				break;
			default:
				if (w.Type == "food")
				{
					// The cheapest provisions go first, by amount: w.Count full sacks' worth (decided after sweep 3).
					local food = this.foodItems();
					food.sort(@(_a, _b) _a.getValue() <=> _b.getValue());
					local left = w.Count * this.SackAmount;
					foreach (it in food)
					{
						if (left <= 0.0)
							break;
						local a = it.getAmount();
						if (a <= left)
						{
							::World.Assets.getStash().remove(it);
							left -= a;
						}
						else
						{
							it.setAmount(a - left);
							left = 0.0;
						}
					}
					::World.Assets.updateFood();
					res.List.push({ id = 10, icon = "ui/icons/asset_food.png", text = format("You hand over %d sacks of provisions", w.Count) });
				}
				else if (w.Type == "medicine")
				{
					::World.Assets.addMedicine(-w.Count);
					res.List.push({ id = 10, icon = "ui/icons/asset_medicine.png", text = format("You hand over %d medical supplies", w.Count) });
				}
				else
				{
					::World.Assets.addArmorParts(-w.Count);
					res.List.push({ id = 10, icon = "ui/icons/asset_supplies.png", text = format("You hand over %d tools and supplies", w.Count) });
				}
				res.Text = format("%s sees the supplies unloaded with their own eyes. By nightfall the whole town knows who brought them, and %s makes sure they know who asked.", _c.Name, _c.Name);
				how = "you brought the supplies " + (_town == null ? "their town" : _town.getName()) + " needed";
				pre = { Favor = _c.Favor, Influence = _c.Influence };   // before the supplies' own Influence (sweep 5)
				local inf0 = _c.Influence;
				m.addInfluence(_c.UID, this.cfg().SupplyInfluence, "brought supplies");
				local gainedInf = ((_c.Influence - inf0) + 0.5).tointeger();
				if (gainedInf > 0)
					extra.push({ id = 13, icon = ::Contacts.Icons.Influence, text = format("%s's Influence +%d: they saw the town through", _c.Name, gainedInf) });
				local f = ::World.FactionManager.getFaction(_c.FactionID);
				if (f != null)
				{
					f.addPlayerRelation(this.cfg().SupplyRelation, "Brought supplies in a hard time");
					extra.push({ id = 14, icon = "ui/icons/relations.png", text = "Relations with " + ::Contacts.UI.plainText(f.getName()) + " improve" });
				}
				// The hardship ends early.
				local home = ::Contacts.Life.getHome(_c);
				if (home != null && ("SituationID" in w) && w.SituationID != null && home.getSituationByID(w.SituationID) != null)
				{
					home.removeSituationByID(w.SituationID);
					extra.push({ id = 15, icon = "ui/icons/special.png", text = home.getName() + " recovers sooner than expected" });
				}
		}
		res.List.extend(::Contacts.Life.fulfillWant(_c, how, extra, true, pre));
		return res;
	}

	// A town situation asks something of its people (supply and beast wants; they ignore the world-wide want cap).
	function onSituationAdded( _s, _sit )
	{
		local id = _sit.getID();
		if (!(id in ::Contacts.SituationWants))
			return;
		local def = ::Contacts.SituationWants[id];
		local m = ::Contacts.Manager;
		local life = ::Contacts.Life;
		local sid = _s.getID();
		local pool = m.contactsWhere(@(_c) _c.HomeID == sid && def.Archetypes.find(_c.Archetype) != null && !life.hasWant(_c) && m.getEntity(_c) != null);
		if (pool.len() == 0)
			return;
		pool.sort(@(_a, _b) (_b.Known ? 1 : 0) <=> (_a.Known ? 1 : 0));
		local c = pool[0];
		local day = this.today();
		local want = { Type = def.Type, Target = -1, Crowns = 0, Count = ::Math.rand(def.Count[0], def.Count[1]),
			ExpiresDay = day + ::Math.rand(def.Days[0], def.Days[1]), SituationID = id };
		if (def.Type == "items")
		{
			local info = this.itemInfo(def.Item);
			want.ItemID <- info.ID;
			want.ItemName <- info.Name;
			want.Icon <- info.Icon;
			want.Value <- info.Value;
		}
		c.Want <- want;
		::Contacts.Debug.log("Want (" + id + "): " + c.Name + " " + life.wantText(c));
		::Contacts.Letters.onWantRolled(c);
	}

	// ---------------------------------------------------------------- provenance (PE)
	// After a battle: loot remembers where it was taken and when.
	function tagLoot( _container )
	{
		if (::Contacts.Manager.State == null || ::MSU.isNull(_container))
			return;
		// Stretch #4: papers on the dead (dispatches, gang ledgers, the hunters' writ), tagged like the rest.
		local result = ::Tactical.Entities.getCombatResult();
		local won = result == ::Const.Tactical.CombatResult.EnemyDestroyed || result == ::Const.Tactical.CombatResult.EnemyRetreated;
		::Contacts.safeCall("documents", @() ::Contacts.Documents.onLoot(_container, won));
		::Contacts.safeCall("champion proof", @() ::Contacts.Champions.tagProof(_container));
		local from = ::Contacts.Battle.lootSource();
		if (from == null && won)
		{
			// Scripted fights (the beast hunts among them) have no world party (sweep 3: their parts never counted
			// as the company's own kills).
			local near = ::Contacts.Manager.getNearestSettlement();
			from = ::MSU.isNull(near) ? "a fight in the wilds" : "a fight near " + ::Contacts.UI.plainText(near.getName());
		}
		if (from == null)
			return;
		local intel = ::Contacts.Battle.lootIntel();
		local day = this.today();
		foreach (it in _container.getItems())
		{
			if (it == null || it.getFlags().has("Contacts.From"))
				continue;
			if (it.getLastEquippedByFaction() == ::Const.Faction.Player)
				continue;   // the company's own gear, back from its fallen (sweep 3)
			local doc = ::Contacts.Documents.isDocument(it);
			if (!doc && !this.isIntelType(it))
				continue;   // gear and consumables tell no tale (decided 2026-12-10: every looted item read as intel)
			it.getFlags().set("Contacts.From", from);
			it.getFlags().set("Contacts.Day", day);
			// Beast parts are intel on beasts whoever else was in the fight.
			local cat = doc ? null : ((it.getID() in ::Contacts.BeastParts) ? "beasts" : (intel == null ? null : intel.Cat));
			if (cat == null)
				continue;
			it.getFlags().set("Contacts.Intel", cat);
			if (cat == "soldiers" && intel.House != -1)
				it.getFlags().set("Contacts.IntelHouse", intel.House);
		}
	}

	// ---------------------------------------------------------------- intel (decided 2026-12-10)
	// Treasures, ingredients and trade goods: what a battle's loot can tell about who dropped it.
	function isIntelType( _item )
	{
		foreach (t in ::Contacts.IntelItemTypes)
		{
			if (_item.isItemType(::Const.Items.ItemType[t]))
				return true;
		}
		return false;
	}

	// The enemy a looted item is intel on (a key of ::Contacts.IntelSources), or null.
	function intelOf( _item )
	{
		local f = _item.getFlags();
		if (f.has("Contacts.Intel"))
		{
			local cat = f.get("Contacts.Intel");
			return cat in ::Contacts.IntelSources ? cat : null;
		}
		// Loot from before intel had kinds, and from scripted fights against no known enemy: beast parts still tell.
		return f.has("Contacts.From") && (_item.getID() in ::Contacts.BeastParts) ? "beasts" : null;
	}

	// The house whose soldiers carried it (intel on soldiers only), or -1.
	function intelHouseOf( _item )
	{
		local f = _item.getFlags();
		return f.has("Contacts.IntelHouse") ? f.get("Contacts.IntelHouse") : -1;
	}

	// "brigands", "House Gerhard's soldiers".
	function intelSubject( _item, _cat )
	{
		if (_cat == "soldiers")
		{
			local h = ::World.FactionManager.getFaction(this.intelHouseOf(_item));
			if (h != null)
				return ::Contacts.UI.plainText(h.getName()) + "'s soldiers";
		}
		return ::Contacts.IntelSources[_cat].Text;
	}

	function intelSubjectOr( _item )
	{
		local cat = this.intelOf(_item);
		return cat == null ? "the enemy" : this.intelSubject(_item, cat);
	}

	// "thief-takers, fences, guildmasters and village elders".
	function intelTakers( _cat )
	{
		local names = ::Contacts.IntelSources[_cat].Takers.map(@(_a) ::Contacts.Archetypes[_a].Name.tolower() + "s");
		local ret = names[0];
		for (local i = 1; i < names.len(); i++)
			ret += (i == names.len() - 1 ? " and " : ", ") + names[i];
		return _cat == "soldiers" ? ret + " of other houses" : ret;
	}

	// Lines for an item's tooltip (appended after Reforged's).
	function tooltipLines( _item )
	{
		local ret = [];
		local f = _item.getFlags();
		local intelType = this.isIntelType(_item);
		// Gear looted before 0.20 still carries the tag: only intel, papers and a champion's proof show it.
		if (f.has("Contacts.From") && (intelType || ::Contacts.Documents.isDocument(_item) || f.has("Contacts.Champion")
			|| ("" + f.get("Contacts.From")).find("the champion you were paid to kill") != null))
			ret.push({ id = 7701, type = "hint", icon = "ui/icons/papers.png", text = f.has("Contacts.Day")
				? format("Taken from %s, day %d", "" + f.get("Contacts.From"), f.get("Contacts.Day")) : "Taken from " + f.get("Contacts.From") });
		local cat = intelType ? this.intelOf(_item) : null;
		if (cat != null)
			ret.push({ id = 7704, type = "hint", icon = "ui/icons/vision.png", text = format("Intel on %s: %s take it", this.intelSubject(_item, cat), this.intelTakers(cat)) });
		local house = this.houseOf(_item);
		if (house != null)
			ret.push({ id = 7702, type = "hint", icon = "ui/icons/relations.png", text = "Bears the colors of " + ::Contacts.UI.plainText(house.getName()) });
		if (f.has("Contacts.HeirloomOf"))
		{
			local owner = ::Contacts.Heirlooms.ownerOf(_item);
			ret.push({ id = 7703, type = "hint", icon = ::Contacts.Icons.Want, text = "A family heirloom of " + (owner == null ? f.get("Contacts.HeirloomName") : owner.Name) + "'s, taken in a raid" });
		}
		return ret;
	}

	// ---------------------------------------------------------------- the shop (#13, #14)
	function beforeSellAll()
	{
		local list = [];
		if (::Contacts.Manager.State == null)
			return list;
		foreach (e in ::World.Assets.getStash().getItems())
			if (e != null && e.eimo_shouldBeSold())
				list.push({ Item = e, Price = e.getSellPrice() });
		return list;
	}

	function afterSellAll( _list )
	{
		local town = ::World.State.getCurrentTown();
		if (_list.len() == 0 || ::MSU.isNull(town))
			return;
		local kept = {};
		foreach (e in ::World.Assets.getStash().getItems())
			if (e != null)
				kept[e.getInstanceID()] <- true;
		foreach (s in _list)
		{
			if (s.Item.getInstanceID() in kept)
				continue;
			this.onSold(s.Item, town, s.Price);
			::Contacts.Heirlooms.onSold(s.Item, town);
			this.countTrade(s.Item, town, s.Price, true);
		}
	}

	function beforeSwap( _module, _data )
	{
		this.LastSwap = null;
		if (::Contacts.Manager.State == null)
			return;
		local owner = _data[1];
		local item = null;
		local sale = false;
		if (owner == "world-town-screen-shop-dialog-module.stash")
		{
			local e = ::World.Assets.getStash().getItemAtIndex(_data[0]);
			item = e == null ? null : e.item;
			sale = true;
		}
		else if (owner == "world-town-screen-shop-dialog-module.shop")
		{
			local shop = ::Contacts.Contracts.getM(_module, "Shop", null);
			local e = ::MSU.isNull(shop) ? null : shop.getStash().getItemAtIndex(_data[0]);
			item = e == null ? null : e.item;
		}
		if (item != null)
			this.LastSwap = { Item = item, Sale = sale, Money = ::World.Assets.getMoney() };
	}

	function afterSwap( _module )
	{
		local s = this.LastSwap;
		this.LastSwap = null;
		if (s == null)
			return;
		local delta = ::World.Assets.getMoney() - s.Money;
		if (delta == 0 || (s.Sale && delta < 0) || (!s.Sale && delta > 0))
			return;
		local town = ::World.State.getCurrentTown();
		if (::MSU.isNull(town))
			return;
		if (s.Sale)
		{
			this.onSold(s.Item, town, delta);
			::Contacts.Heirlooms.onSold(s.Item, town);
		}
		this.countTrade(s.Item, town, ::Math.abs(delta), s.Sale);
	}

	// #13: a house's shields sold in its own square, or carried to its enemies.
	function onSold( _item, _town, _crowns )
	{
		local house = this.houseOf(_item);
		if (house == null)
			return;
		local m = ::Contacts.Manager;
		local cfg = this.cfg();
		local tally = this.st();
		local day = this.today();
		local hid = house.getID();
		local houseName = ::Contacts.UI.plainText(house.getName());
		local owner = _town.getOwner();
		local sid = _town.getID();
		if (owner != null && owner.getID() == hid)
		{
			local key = sid + ":" + day;
			local so_far = key in tally.HeraldrySold ? tally.HeraldrySold[key] : 0.0;
			local d = ::Math.maxf(cfg.HeraldrySoldDailyCap - so_far, cfg.HeraldrySoldFavor);
			if (d >= 0)
				return;
			tally.HeraldrySold[key] <- so_far + d;
			foreach (c in ::Contacts.Services.getTownContacts(_town))   // the people you meet there
			{
				m.addFavor(c.UID, d, "heraldry sold", false);
				if (so_far == 0.0)
					m.remember(c, "Saw you sell our dead men's shields in our own square", d);
			}
			::Contacts.Debug.log(format("Heraldry: %s shield sold in %s (Favor %.1f)", houseName, _town.getName(), d));
			return;
		}
		// Sold in another house's town: lords there who hate that house enjoy it.
		local week = day / 7;
		foreach (c in ::Contacts.Services.getTownContacts(_town))
		{
			local hates = null;
			foreach (t in c.Traits)
				if (t.ID == "hates_house" && t.Param == hid) hates = t;
			if (hates == null)
				continue;
			hates.Known = true;   // their delight gives it away, as a gift would (sweep 4: the memory named a hidden trait)
			local key = c.UID + ":" + week;
			local so_far = key in tally.HeraldryRival ? tally.HeraldryRival[key] : 0.0;
			local d = ::Math.minf(cfg.HeraldryRivalWeeklyCap - so_far, cfg.HeraldryRivalFavor);
			if (d <= 0)
				continue;
			tally.HeraldryRival[key] <- so_far + d;
			m.addFavor(c.UID, d, "enemy heraldry sold", false);
			if (so_far == 0.0)
				m.remember(c, "Heard you sold " + houseName + "'s shields in their market", d);
		}
	}

	// #14: trade the patron's own modifier touches builds their Influence, +1 per 600 crowns, at most +4 per patronage.
	function countTrade( _item, _town, _crowns, _sale )
	{
		local sit = _town.getSituationByID("situation.contacts_patronage");
		if (sit == null)
			return;
		local uid = ::Contacts.Contracts.getM(sit, "PatronUID", -1);
		local c = ::Contacts.Manager.getContact(uid);
		if (c == null)
			return;
		local counts = false;
		switch (c.Archetype)
		{
			case "fence":
			case "thieftaker":
				counts = _sale;
				break;
			case "huntmaster":
			case "herbalist":
				counts = _sale && _item.isItemType(::Const.Items.ItemType.Crafting);
				break;
			default:
				counts = !_sale;
		}
		local flags = _item.getFlags();
		if (!counts || flags.has("Contacts.Counted"))
			return;
		flags.set("Contacts.Counted", true);   // a sell-and-buy-back loop counts once
		local key = uid + ":" + _town.getID() + ":" + sit.getInstanceID();
		local tally = this.st().Trade;
		if (!(key in tally))
			tally[key] <- { Crowns = 0, Influence = 0.0, Day = this.today() };
		local t = tally[key];
		t.Crowns += _crowns;
		local cfg = this.cfg();
		local earned = ::Math.minf(cfg.TradeInfluenceCap, (t.Crowns / cfg.TradePerInfluence).tointeger().tofloat());
		if (earned > t.Influence)
		{
			::Contacts.Manager.addInfluence(uid, earned - t.Influence, "patronage trade");
			::Contacts.Debug.log(format("Patronage trade: %s +%.0f Influence (%d crowns)", c.Name, earned - t.Influence, t.Crowns));
			t.Influence = earned;
		}
	}

	// Old tallies are dropped after 30 days.
	function onNewDay( _day )
	{
		local s = this.st();
		foreach (k, t in clone s.Trade)
		{
			if (_day - t.Day > 30)
				delete s.Trade[k];
		}
		foreach (k, v in clone s.HeraldrySold)
		{
			local parts = split(k, ":");
			if (parts.len() == 2 && _day - parts[1].tointeger() > 1)
				delete s.HeraldrySold[k];
		}
		foreach (k, v in clone s.HeraldryRival)
		{
			local parts = split(k, ":");
			if (parts.len() == 2 && _day / 7 - parts[1].tointeger() > 1)
				delete s.HeraldryRival[k];
		}
	}
};
