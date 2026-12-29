// M4 pass 2, 2b stretch goals (loot that names names, #8 heirlooms come home).
// Documents (a dispatch, a gang ledger, a hunter's writ) and heirlooms are items whose worth is to the right person:
// shown, sold or returned through a contact's "Trade with them…" screen.

::Contacts.Documents <- {
	PendingWrit = -1,   // runtime: the contact whose hunters the company is fighting (their writ drops on a win)

	Cfg = {
		DispatchChance = 25,      // a win against noble or city-state troops
		LedgerChance = 35,        // a bandit or barbarian camp destroyed
		BuyerFavor = 6.0,
		BuyerInfluence = 2.0,
		AuthorInfluence = -4.0,
		LedgerCrowns = [100, 300],
		ReturnFavor = 8.0,
		ReturnInfluence = 2.0,
		AgeDays = 30,             // effects x max(0.25, 1 - age / 30)
		MaxPerBuyer = 3,          // documents one contact will take in 30 days
		WritRivalInfluence = -8.0,
		WritRivalFavor = 6.0,
		WritReturnCrowns = [200, 400],
		WritPeaceDays = 60
	},

	function today()
	{
		return ::World.getTime().Days;
	}

	function isDocument( _item )
	{
		return _item != null && _item.getID() == "misc.contacts_document";
	}

	function make( _kind, _author )
	{
		local f = ::World.FactionManager.getFaction(_author.FactionID);
		local it = ::new("scripts/items/misc/contacts_document_item");
		local flags = it.getFlags();
		flags.set("Contacts.Kind", _kind);
		flags.set("Contacts.AuthorUID", _author.UID);
		flags.set("Contacts.AuthorName", _author.Name);
		flags.set("Contacts.FactionID", _author.FactionID);
		flags.set("Contacts.FactionName", f == null ? "a noble house" : ::Contacts.UI.plainText(f.getName()));
		flags.set("Contacts.Day", this.today());
		return it;
	}

	// The current holder of a dead author's place (D17 heirs), so old papers still concern someone.
	function resolveUID( _uid )
	{
		if (_uid == null || _uid < 0)
			return null;   // "nobody": the predecessor scan would match any first-generation contact (bug sweep)
		local m = ::Contacts.Manager;
		local uid = _uid;
		local c = m.getContact(uid);
		local guard = 0;
		while (c == null && guard < 8)   // review fix: follows a chain of successions, not just one
		{
			local next = -1;
			if (("Heirs" in m.State) && m.State.Heirs != null && ("u" + uid) in m.State.Heirs)
				next = m.State.Heirs["u" + uid];
			else
			{
				foreach (o in m.State.Contacts)   // saves from before the map: a living direct heir
					if (("PredecessorUID" in o) && o.PredecessorUID == uid)
						next = o.UID;
			}
			if (next == -1)
				return null;
			uid = next;
			c = m.getContact(uid);
			guard++;
		}
		return c;
	}

	// ---------------------------------------------------------------- drops (after a battle, from gatherLoot)
	function onLoot( _container, _victory )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || ::MSU.isNull(_container))
			return;
		local writ = this.PendingWrit;
		this.PendingWrit = -1;
		if (!_victory)
			return;
		// Hunters always carry the writ of the contact who sent them.
		if (writ != -1)
		{
			local issuer = m.getContact(writ);
			::Contacts.safeCall("hunters beaten", @() ::Contacts.Intrigue.onHuntersBeaten(writ));   // pass 3c: the champion fell
			if (issuer != null)
			{
				_container.add(this.make("writ", issuer));
				::Contacts.Debug.log("Document: the hunters carried " + issuer.Name + "'s writ");
			}
			return;
		}
		local parties = ::Contacts.Contracts.getM(::World.State, "PartiesInCombat", null);
		if (parties == null)
			return;
		foreach (p in parties)
		{
			if (::MSU.isNull(p) || p.isAlliedWithPlayer())
				continue;
			local f = ::World.FactionManager.getFaction(p.getFaction());
			if (f == null)
				continue;
			local t = ::Contacts.Manager.kindOf(f);
			if (!p.isLocation() && (t == ::Const.FactionType.NobleHouse || t == ::Const.FactionType.OrientalCityState))
			{
				if (::Math.rand(1, 100) > this.Cfg.DispatchChance)
					continue;
				local author = this.dispatchAuthor(p, f);
				if (author != null)
				{
					_container.add(this.make("dispatch", author));
					::Contacts.Debug.log("Document: a dispatch under " + author.Name + "'s seal");
				}
				return;
			}
			if (p.isLocation() && (t == ::Const.FactionType.Bandits || t == ::Const.FactionType.Barbarians))
			{
				if (::Math.rand(1, 100) > this.Cfg.LedgerChance)
					continue;
				local fence = this.nearestFence(p.getTile());
				if (fence != null)
				{
					_container.add(this.make("ledger", fence));
					this.readLedger(fence);
				}
				return;
			}
		}
	}

	// The party's owner if they write orders (PB stamps), else the house's lord or vizier nearest the fight.
	function dispatchAuthor( _party, _f )
	{
		local m = ::Contacts.Manager;
		local owner = ::Contacts.Battle.ownerOf(_party);
		if (owner != null && ["lord", "vizier", "castellan"].find(owner.Archetype) != null)
			return owner;
		local tile = _party.getTile();
		local best = null;
		local bestD = 9999;
		foreach (c in m.contactsWhere(@(_c) _c.FactionID == _f.getID() && (_c.Archetype == "lord" || _c.Archetype == "vizier")))
		{
			local home = ::Contacts.Life.getHome(c);
			local d = home == null ? 9000 : home.getTile().getDistanceTo(tile);
			if (m.getEntity(c) != null && d < bestD)
			{
				best = c;
				bestD = d;
			}
		}
		return best;
	}

	function nearestFence( _tile )
	{
		local m = ::Contacts.Manager;
		local best = null;
		local bestD = 31;   // within 30 tiles: the nearest towns' fence
		foreach (c in m.contactsWhere(@(_c) _c.Archetype == "fence"))
		{
			local home = ::Contacts.Life.getHome(c);
			local d = home == null ? 9999 : home.getTile().getDistanceTo(_tile);
			if (m.getEntity(c) != null && d < bestD)
			{
				best = c;
				bestD = d;
			}
		}
		return best;
	}

	// Discovery through loot (D28): the ledger names the fence and one of their dealings.
	function readLedger( _fence )
	{
		local m = ::Contacts.Manager;
		if (!_fence.Known)
		{
			_fence.Known = true;
			m.remember(_fence, "Named in a gang ledger you found", 0.0);
		}
		foreach (l in m.getLinksOf(_fence.UID))
		{
			if (!l.Known)
			{
				l.Known = true;
				break;
			}
		}
		::Contacts.Debug.log("Document: a gang ledger names " + _fence.Name);
	}

	// ---------------------------------------------------------------- who wants it
	// "author" (it's theirs, or their predecessor's), "liege" (a writ, to the issuer's lord), "buyer" (a rival, a house
	// at war with the author's, a thief-taker for ledgers), or null.
	function roleFor( _c, _item, _reveal = false )
	{
		local m = ::Contacts.Manager;
		local f = _item.getFlags();
		local author = this.resolveUID(f.get("Contacts.AuthorUID"));
		local kind = f.get("Contacts.Kind");
		local ruler = ["lord", "vizier"].find(_c.Archetype) != null;
		if (author == null)
		{
			// Its writer's line has ended: a thief-taker (a ledger) or a lord or vizier (a dispatch or a writ) takes it
			// off your hands, for nothing (sweep 3: such papers were stuck in the stores for good).
			if ((kind == "ledger" && _c.Archetype == "thieftaker") || (kind != "ledger" && ruler))
				return "gone";
			return null;
		}
		if (_c.UID == author.UID)
			return "author";
		local k = m.linkKey(_c.UID, author.UID);
		local score = k in m.State.Links ? m.State.Links[k].Score : 0;
		// The issuer's liege: a lord or vizier of their house, or of the house that holds their town (sweep 3: town
		// issuers carry the town's own faction, so no lord ever matched, and the south has no lords).
		if (kind == "writ" && ruler && ["lord", "vizier"].find(author.Archetype) == null && this.isLiegeOf(_c, author))
			return "liege";
		// A role that rests on a link shows the link: when the paper is looked over on their page, the contact tells you
		// why they want it, and the link is known from then on (sweep 4; sweep 5: only then, not on every visit).
		if (kind == "dispatch" && score >= 20 && _c.FactionID == author.FactionID)
		{
			if (_reveal)
				m.State.Links[k].Known = true;
			return "author";   // kin or an ally in the same house takes it back for them
		}
		if (score <= -20)
		{
			if (_reveal)
				m.State.Links[k].Known = true;
			return "buyer";
		}
		if (kind == "ledger" && _c.Archetype == "thieftaker")
			return "buyer";
		if (kind == "dispatch" && ["lord", "vizier"].find(_c.Archetype) != null && _c.FactionID != author.FactionID
			&& !::World.FactionManager.isAllied(_c.FactionID, author.FactionID))
			return "buyer";
		return null;
	}

	function isLiegeOf( _c, _author )
	{
		if (_c.FactionID == _author.FactionID)
			return true;
		local home = ::Contacts.Life.getHome(_author);
		local owner = home == null ? null : home.getOwner();
		return owner != null && owner.getID() == _c.FactionID;
	}

	function roleText( _role, _item )
	{
		local kind = _item.getFlags().get("Contacts.Kind");
		switch (_role)
		{
			case "gone": return "Whoever wrote it is gone: they'd take it off your hands";
			case "author": return kind == "writ" ? "They'd pay to have this back" : "It's theirs: they'd want it back";
			case "liege": return "Their liege should see this";
			case "buyer": return kind == "ledger" ? "They'd pay for this" : "They'd use this against a rival";   // only ledgers pay crowns (bug sweep 2)
		}
		return "";
	}

	function sold( _c )
	{
		if (!("DocsTaken" in _c) || _c.DocsTaken == null)
			_c.DocsTaken <- [];
		local since = this.today() - 30;
		_c.DocsTaken = _c.DocsTaken.filter(@(_i, _d) _d > since);
		return _c.DocsTaken.len();
	}

	// Hand a document over. Returns { Text, List }.
	function hand( _c, _item, _role, _town )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		local fl = _item.getFlags();
		local kind = fl.get("Contacts.Kind");
		local author = this.resolveUID(fl.get("Contacts.AuthorUID"));
		local name = _item.getName();
		local res = { Text = "", List = [] };
		if (_role == "gone")
		{
			::World.Assets.getStash().remove(_item);
			res.List.push({ id = 10, icon = "ui/items/" + _item.getIcon(), text = "You hand over the " + name });
			res.Text = format("%s glances over the %s and shrugs. \"Whoever wrote this is beyond caring now. I'll see it burned.\"", _c.Name, name);
			return res;
		}
		if (_role == "buyer" && this.sold(_c) >= cfg.MaxPerBuyer)
			return { Text = format("%s glances at the %s and pushes it back. \"I've bought enough of your papers for now.\"", _c.Name, name), List = [] };
		if (_role == "buyer")
			_c.DocsTaken.push(this.today());   // writs count toward the three in 30 days too (bug sweep 2)
		::World.Assets.getStash().remove(_item);
		res.List.push({ id = 10, icon = "ui/items/" + _item.getIcon(), text = "You hand over the " + name });
		local age = ::Math.maxf(0.25, 1.0 - (this.today() - fl.get("Contacts.Day")) / cfg.AgeDays.tofloat());
		local outerReport = m.Report;   // nest-safe: another report may be open (bug sweep)
		m.Report = [];
		if (kind == "writ")
			this.handWrit(_c, author, _role, res);
		else if (_role == "author")
		{
			m.addFavor(_c.UID, cfg.ReturnFavor, "returned their papers", true);
			m.addInfluence(_c.UID, cfg.ReturnInfluence, "papers returned");
			m.remember(_c, "Returned the " + name, cfg.ReturnFavor);
			res.Text = format("%s breaks the seal, reads, and lets out a long breath. \"You could have sold this. I won't forget that you didn't.\"", _c.Name);
		}
		else
		{
			m.addFavor(_c.UID, cfg.BuyerFavor * age, "bought papers", true);
			m.addInfluence(_c.UID, cfg.BuyerInfluence * age, "papers against a rival");
			if (author != null)
			{
				m.addInfluence(author.UID, cfg.AuthorInfluence * age, "papers fell into a rival's hands", false);
				m.remember(author, "Heard you sold their papers to " + _c.Name, 0.0);
				res.List.push({ id = 13, icon = ::Contacts.Icons.Influence, text = author.Name + " loses face" });
			}
			m.remember(_c, "Bought the " + name + " from you", cfg.BuyerFavor * age);
			local crowns = 0;
			if (kind == "ledger")
			{
				crowns = (::Math.rand(cfg.LedgerCrowns[0], cfg.LedgerCrowns[1]) * age / 10.0).tointeger() * 10;
				::World.Assets.addMoney(crowns);
				res.List.push({ id = 11, icon = "ui/icons/asset_money.png", text = format("They pay you [color=%s]%d[/color] crowns", ::Const.UI.Color.PositiveEventValue, crowns) });
			}
			res.Text = format("%s reads the %s twice, slowly%s. \"This will be useful. Very useful.\"", _c.Name, name, age < 0.6 ? ", though the news is stale" : "");
		}
		local report = m.Report;
		m.Report = outerReport;
		res.List.extend(::Contacts.UI.changeLines(report));
		::Contacts.Debug.log(format("Document: %s (%s) handed to %s as %s", name, kind, _c.Name, _role));
		return res;
	}

	function handWrit( _c, _issuer, _role, _res )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		if (_issuer == null)
		{
			_res.Text = _c.Name + " looks at the writ and shrugs. Whoever signed it is beyond caring now.";
			return;
		}
		switch (_role)
		{
			case "author":
				local crowns = (::Math.rand(cfg.WritReturnCrowns[0], cfg.WritReturnCrowns[1]) / 10).tointeger() * 10;
				::World.Assets.addMoney(crowns);
				_issuer.Bounty <- null;
				_issuer.HunterCooldownUntil <- this.today() + cfg.WritPeaceDays;
				m.remember(_issuer, "Bought back the writ their hunters carried", 0.0);
				_res.Text = format("%s turns the writ over, then counts out coin without meeting your eye. \"This never happened. Nor will it again.\"", _issuer.Name);
				_res.List.push({ id = 11, icon = "ui/icons/asset_money.png", text = format("They pay you [color=%s]%d[/color] crowns", ::Const.UI.Color.PositiveEventValue, crowns) });
				_res.List.push({ id = 12, icon = ::Contacts.Icons.Bounty, text = "No more hunters from " + _issuer.Name + " for " + cfg.WritPeaceDays + " days" });
				break;
			case "liege":
				_issuer.PardonHalf <- true;
				m.addFavor(_c.UID, 3.0, "showed them the writ", false);
				m.remember(_c, "Showed you what " + _issuer.Name + " has been doing", 3.0);
				_res.Text = format("%s reads the writ and goes very quiet. \"%s will answer for this. If you want this settled, come to me.\"", _c.Name, _issuer.Name);
				_res.List.push({ id = 12, icon = ::Contacts.Icons.Services.Pardon, text = "A Pardon for " + _issuer.Name + "'s grudge now costs half" });
				break;
			default:
				m.addInfluence(_issuer.UID, cfg.WritRivalInfluence, "proof they hired hunters", false);
				m.addFavor(_c.UID, cfg.WritRivalFavor, "proof against a rival", true);
				m.remember(_c, "Brought proof that " + _issuer.Name + " hires killers", cfg.WritRivalFavor);
				_res.Text = format("%s smiles for the first time. \"%s hires killers. Everyone will know by tomorrow.\"", _c.Name, _issuer.Name);
				_res.List.push({ id = 13, icon = ::Contacts.Icons.Influence, text = _issuer.Name + " loses face" });
		}
	}
};

// ---------------------------------------------------------------- heirlooms (#8)
::Contacts.Heirlooms <- {
	Cfg = {
		Archetypes = ["lord", "vizier", "elder"],
		RaiderTypes = ["Bandits", "Barbarians", "OrientalBandits", "Orcs", "Goblins"],   // people who raid and keep what they take
		MinInfluence = 30.0,
		CampRadius = 15,
		Days = 30,
		ReturnExtraFavor = 10.0,     // on top of D36's +15 (total +25, ripples)
		ReturnExtraInfluence = 2.0,  // on top of D36's +4 (total +6)
		RivalFavor = 10.0,
		RivalShare = 0.5,            // crowns: the item's value x 0.5
		OwnerInfluence = -5.0,
		LeakChance = 50,
		LeakFavor = -25.0,
		SoldNearFavor = -15.0,
		SoldNearRadius = 20
	},

	function today()
	{
		return ::World.getTime().Days;
	}

	function isHeirloom( _item )
	{
		return _item != null && _item.getFlags().has("Contacts.HeirloomOf");
	}

	function ownerOf( _item )
	{
		return this.isHeirloom(_item) ? ::Contacts.Documents.resolveUID(_item.getFlags().get("Contacts.HeirloomOf")) : null;
	}

	// Called from Life.rollWant: can this contact want an heirloom back? Returns the camp or null.
	function campFor( _c )
	{
		if (this.Cfg.Archetypes.find(_c.Archetype) == null || _c.Influence < this.Cfg.MinInfluence)
			return null;
		local home = ::Contacts.Life.getHome(_c);
		local camp = this.campHolding(_c);   // where their piece already is, if an earlier want ran out (sweep 3)
		if (camp == null)
			camp = home == null ? null : ::Contacts.Life.findCampNear(home, this.Cfg.CampRadius, this.Cfg.RaiderTypes);
		if (camp == null || this.isContractDestination(camp) || ::MSU.isNull(camp.getLoot()))
			return null;
		return camp;
	}

	function campHolding( _c )
	{
		foreach (loc in ::World.EntityManager.getLocations())
		{
			if (::MSU.isNull(loc) || !loc.isAlive() || ::MSU.isNull(loc.getLoot()))
				continue;
			foreach (it in loc.getLoot().getItems())
			{
				local o = it == null ? null : this.ownerOf(it);
				if (o != null && o.UID == _c.UID)
					return loc;
			}
		}
		return null;
	}

	function isContractDestination( _loc )
	{
		local id = _loc.getID();
		local list = clone ::World.Contracts.getOpenContracts();
		local active = ::World.Contracts.getActiveContract();
		if (active != null)
			list.push(active);
		foreach (k in list)
		{
			local d = ::Contacts.Contracts.getM(k, "Destination", null);
			if (!::MSU.isNull(d) && d.getID() == id)
				return true;
		}
		return false;
	}

	// The family piece the camp's people took: a named item already in its loot (balance-neutral), else a new one.
	function plant( _c, _camp, _want )
	{
		local loot = _camp.getLoot();
		local item = null;
		local told = ("l" + _camp.getID()) in ::Contacts.Hunts.told();   // its famed piece was promised to you as such (bug sweep)
		foreach (it in loot.getItems())
		{
			if (!told && it != null && it.isItemType(::Const.Items.ItemType.Named) && !this.isHeirloom(it))
				item = it;
		}
		// Their own piece from an earlier want that ran out is still here: it's the same heirloom (sweep 3: each new
		// want planted another named piece in the camp).
		foreach (it in loot.getItems())
		{
			local o = it == null ? null : this.ownerOf(it);
			if (o != null && o.UID == _c.UID)
				item = it;
		}
		if (item == null)
		{
			local weapons = ::Const.Items.NamedWeapons;
			item = ::new("scripts/items/" + weapons[::Math.rand(0, weapons.len() - 1)]);
			loot.add(item);
		}
		local family = this.familyName(_c);
		try
		{
			item.setName(family + " " + this.kindWord(item));   // named weapons, shields, helmets and armor all have it
		}
		catch (e)
		{
			::Contacts.Debug.log("Heirloom: " + item.getID() + " keeps its own name");
		}
		item.getFlags().set("Contacts.HeirloomOf", _c.UID);
		item.getFlags().set("Contacts.HeirloomName", _c.Name);
		_want.ItemName <- ::Contacts.UI.plainText(item.getName());
		_want.Icon <- item.getIcon();
		::Contacts.Debug.log("Heirloom: " + _want.ItemName + " planted in " + _camp.getName() + " for " + _c.Name);
	}

	// How to name it in a sentence: "the von Gota Family Sword", "Ruprecht's Family Axe".
	function ref( _name )
	{
		if (_name.find("The ") == 0)
			return "the " + _name.slice(4);
		return _name.find("'s ") != null ? _name : "the " + _name;
	}

	// "The von Gota Family Sword", "Ruprecht's Family Axe".
	function familyName( _c )
	{
		local i = _c.Name.find(" von ");
		if (i != null)
			return "The" + _c.Name.slice(i) + " Family";
		local first = split(_c.Name, " ")[0];
		return first + "'s Family";
	}

	function kindWord( _item )
	{
		// Weapons say what they are ("Axe, Two-Handed", "Polearm, Two-Handed"; vanilla m.Categories).
		local cats = ::Contacts.Contracts.getM(_item, "Categories", "");
		if (typeof cats == "string" && cats != "")
		{
			local first = strip(split(cats, ",")[0]);
			if (["Sword", "Axe", "Mace", "Hammer", "Spear", "Polearm", "Flail", "Cleaver", "Dagger", "Bow", "Crossbow", "Whip"].find(first) != null)
				return first;
		}
		// Helmets, body armor and shields by their prefix first (bug sweep 2: "named_sellswords_armor" read as a Sword,
		// helmets without "helmet" in the ID as Armor).
		local id = _item.getID();
		if (id.find("armor.head") == 0)
			return "Helm";
		if (id.find("armor.body") == 0)
			return "Armor";
		if (id.find("shield.") == 0)
			return "Shield";
		if (typeof cats == "string" && cats.find("Firearm") != null)
			return "Firearm";
		if (typeof cats == "string" && cats.find("Throwing Weapon") != null)
			return "Javelin";
		foreach (w in [["sword", "Sword"], ["axe", "Axe"], ["mace", "Mace"], ["hammer", "Hammer"], ["spear", "Spear"], ["pike", "Pike"],
			["flail", "Flail"], ["bow", "Bow"], ["dagger", "Dagger"], ["cleaver", "Cleaver"], ["shield", "Shield"], ["helmet", "Helm"], ["armor", "Armor"]])
		{
			if (id.find(w[0]) != null)
				return w[1];
		}
		return "Heirloom";
	}

	// The family's heirloom, if the company has it: in the stores first, then (unless _stashOnly) carried or worn by
	// a brother. Review fix: only the stores were searched, so equipping a recovered heirloom lost the want.
	function held( _uid, _stashOnly = false )
	{
		foreach (it in ::Contacts.Stash.stashItems())
		{
			if (this.isHeirloom(it))
			{
				local o = this.ownerOf(it);
				if (o != null && o.UID == _uid)
					return it;
			}
		}
		if (_stashOnly)
			return null;
		foreach (bro in ::World.getPlayerRoster().getAll())
		{
			foreach (it in bro.getItems().getAllItems())
			{
				if (it != null && this.isHeirloom(it))
				{
					local o = this.ownerOf(it);
					if (o != null && o.UID == _uid)
						return it;
				}
			}
		}
		return null;
	}

	function roleFor( _c, _item, _reveal = false )
	{
		local owner = this.ownerOf(_item);
		if (owner == null)
			return null;
		if (owner.UID == _c.UID)
			return "return";
		local m = ::Contacts.Manager;
		local k = m.linkKey(_c.UID, owner.UID);
		if (!(k in m.State.Links) || m.State.Links[k].Score > -20)
			return null;
		if (_reveal)
			m.State.Links[k].Known = true;   // their interest shows the rivalry when it's looked over (sweep 4, sweep 5)
		return "rival";
	}

	function roleText( _role )
	{
		return _role == "return" ? "It belongs to their family" : "Their rival's family heirloom: they'd pay for it";
	}

	// Returning it fulfils the want (or, if the want ran out, is still remembered).
	function handBack( _c, _item, _town )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		local name = ::Contacts.UI.plainText(_item.getName());
		::World.Assets.getStash().remove(_item);
		local res = { Text = format("%s holds %s for a long time without a word. When they finally look up, their eyes are wet. \"My father's. I never thought I'd see it again.\"", _c.Name, this.ref(name)), List = [] };
		res.List.push({ id = 10, icon = "ui/items/" + _item.getIcon(), text = "You return " + this.ref(name) });
		local pre = { Favor = _c.Favor, Influence = _c.Influence };   // before the return's own extras (sweep 5)
		local outerReport = m.Report;   // nest-safe: another report may be open (bug sweep)
		m.Report = [];
		m.addFavor(_c.UID, cfg.ReturnExtraFavor, "heirloom returned", true);
		local report = m.Report;
		m.Report = outerReport;
		m.addInfluence(_c.UID, cfg.ReturnExtraInfluence, "heirloom returned");
		if (::Contacts.Life.hasWant(_c) && _c.Want.Type == "heirloom")
			res.List.extend(::Contacts.Life.fulfillWant(_c, "you brought back " + this.ref(name), ::Contacts.UI.changeLines(report), true, pre));
		else
		{
			m.remember(_c, "Brought back " + this.ref(name), cfg.ReturnExtraFavor);
			res.List.extend(::Contacts.UI.changeLines(report));
		}
		return res;
	}

	function sellToRival( _c, _item )
	{
		local m = ::Contacts.Manager;
		local cfg = this.Cfg;
		local owner = this.ownerOf(_item);
		local name = ::Contacts.UI.plainText(_item.getName());
		local crowns = (_item.getValue() * cfg.RivalShare / 10.0).tointeger() * 10;
		::World.Assets.getStash().remove(_item);
		::World.Assets.addMoney(crowns);
		local res = { Text = format("%s weighs %s in their hands and laughs. \"%s's family treasure, on my wall. Name your price.\"", _c.Name, this.ref(name), owner.Name), List = [] };
		res.List.push({ id = 10, icon = "ui/items/" + _item.getIcon(), text = "You sell " + this.ref(name) });
		res.List.push({ id = 11, icon = "ui/icons/asset_money.png", text = format("They pay you [color=%s]%d[/color] crowns", ::Const.UI.Color.PositiveEventValue, crowns) });
		local outerReport = m.Report;   // nest-safe: another report may be open (bug sweep)
		m.Report = [];
		m.addFavor(_c.UID, cfg.RivalFavor, "bought a rival's heirloom", false);
		m.addInfluence(owner.UID, cfg.OwnerInfluence, "lost their heirloom to a rival", false);
		if (::Math.rand(1, 100) <= cfg.LeakChance)
		{
			m.addFavor(owner.UID, cfg.LeakFavor, "sold their heirloom to " + _c.Name, false);
			m.remember(owner, "Sold our family's " + name + " to " + _c.Name, cfg.LeakFavor);
			res.List.push({ id = 14, icon = ::Contacts.Icons.Bounty, text = "Word of it reaches " + owner.Name });
		}
		local report = m.Report;
		m.Report = outerReport;
		res.List.extend(::Contacts.UI.changeLines(report));
		if (::Contacts.Life.hasWant(owner) && owner.Want.Type == "heirloom")
			::Contacts.Life.endWant(owner);
		return res;
	}

	// Sold in a shop near the owner's home: they hear of it.
	function onSold( _item, _town )
	{
		local owner = this.ownerOf(_item);
		if (owner == null)
			return;
		if (::Contacts.Life.hasWant(owner) && owner.Want.Type == "heirloom")
			::Contacts.Life.endWant(owner);   // sold anywhere, it's gone (bug sweep: a far sale left the want to be "lost" by someone else)
		local home = ::Contacts.Life.getHome(owner);
		if (home == null || home.getTile().getDistanceTo(_town.getTile()) > this.Cfg.SoldNearRadius)
			return;
		local name = ::Contacts.UI.plainText(_item.getName());
		::Contacts.Manager.addFavor(owner.UID, this.Cfg.SoldNearFavor, "heirloom sold nearby", false);
		::Contacts.Manager.remember(owner, "Saw our family's " + name + " in a market stall in " + _town.getName(), this.Cfg.SoldNearFavor);
		if (::Contacts.Life.hasWant(owner) && owner.Want.Type == "heirloom")
			::Contacts.Life.endWant(owner);
	}

	// Daily: a camp burned by someone else takes the heirloom with it (unless you already have it).
	function checkWants()
	{
		local m = ::Contacts.Manager;
		foreach (c in m.State.Contacts)
		{
			if (!::Contacts.Life.hasWant(c) || c.Want.Type != "heirloom")
				continue;
			if (this.held(c.UID) != null)
			{
				if (!("Seen" in c.Want))
					c.Want.Seen <- true;   // the company has it: whatever happens next is the company's doing
				continue;
			}
			local loc = ::World.getEntityByID(c.Want.Target);
			if (::MSU.isNull(loc) || !loc.isAlive())
			{
				local yours = "Seen" in c.Want;
				::Contacts.Life.endWant(c);
				if (yours)
				{
					m.remember(c, "Heard you had their family's heirloom, and it never came home", 0.0);
					continue;
				}
				m.remember(c, "Their family's heirloom was lost when the camp burned", 0.0);
				::Contacts.Chronicle.add({ K = "custom", A = c.UID, T = c.Name + "'s family heirloom was lost when someone else burned the camp that held it." });
			}
		}
	}
};
