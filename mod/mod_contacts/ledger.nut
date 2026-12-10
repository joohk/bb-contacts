// R10.2 Contacts ledger: data for the world-map screen (ui/mods/mod_contacts/contacts_ledger_screen.js).
// Every known contact with what the JS needs to search, filter, sort and show details without calling back.

::Contacts.Ledger <- {
	function getUIData()
	{
		local m = ::Contacts.Manager;
		local ret = { Contacts = [], Total = 0, Known = 0, Day = ::World.getTime().Days };
		m.ensureSynced("ledger");   // first, so a campaign the mod was just added to generates (sweep 3: "0 of 0")
		if (m.State == null)
			return ret;
		foreach (c in m.State.Contacts)
		{
			ret.Total++;
			if (!c.Known)
				continue;
			ret.Known++;
			local box = { Entry = null, C = c };   // closures can't assign outer locals: use a table
			::Contacts.safeCall("ledger entry " + c.Name, function() { box.Entry = ::Contacts.Ledger.contactToUI(box.C); });
			if (box.Entry != null)
				ret.Contacts.push(box.Entry);
		}
		ret.Contacts.sort(@(_a, _b) _b.Standing <=> _a.Standing);
		// M5: the Chronicle tab, newest first, what you would have heard of
		ret.Chronicle <- [];
		::Contacts.safeCall("ledger chronicle", function() {
			local ch = ::Contacts.Chronicle;
			foreach (e in ch.recent(40))
				ret.Chronicle.push({ Day = e.D, Icon = ch.icon(e), Text = ch.text(e) });
		});
		return ret;
	}

	// Where the contact can be met: their home; lords also hold court in every town of their house.
	function getHome( _c )
	{
		local s = _c.HomeID == -1 ? null : ::World.getEntityByID(_c.HomeID);
		return ::Contacts.Manager.isAlive(s) ? s : null;
	}

	// Slice 2c: a sponsor's card says where your company stands with their house.
	function rankSuffix( _c, _f )
	{
		local cfg = ::Contacts.Config.Ranks;
		if (_f == null || (cfg.FullSponsors.find(_c.Archetype) == null && cfg.LowSponsors.find(_c.Archetype) == null))
			return "";
		if (::Contacts.Ranks.get(_f.getID()) == 0)
			return "";   // only a rank you hold (a long "No rank with ..." crowded the card header)
		local rt = ::Contacts.Ranks.rankText(_f);
		return rt == null ? "" : ". " + rt;
	}

	function memoryToUI( _c )
	{
		local ret = [];
		if (!("Memory" in _c) || _c.Memory == null)
			return ret;
		for (local i = _c.Memory.len() - 1; i >= 0; i--)
		{
			local e = _c.Memory[i];
			ret.push({ Day = e.Day, Text = e.Text, Delta = (e.Delta >= 0 ? e.Delta + 0.5 : e.Delta - 0.5).tointeger(),
				Icon = e.Delta > 0.5 ? "ui/icons/mood_06.png" : (e.Delta < -0.5 ? "ui/icons/mood_02.png" : "ui/icons/mood_04.png") });
		}
		return ret;
	}

	// Tiles from the player's party to the contact's home (9999 when unknown), and vanilla's distance words.
	function distanceTo( _home )
	{
		local player = ::World.State.getPlayer();
		if (_home == null || player == null)
			return 9999;
		return _home.getTile().getDistanceTo(player.getTile());
	}

	function distanceText( _home )
	{
		local d = this.distanceTo(_home);
		if (d == 9999)
			return "";
		if (d <= 2)
			return "here";
		local words = ::Const.Strings.Distance;
		return words[::Math.min(words.len() - 1, (d / 30.0 * (words.len() - 1)).tointeger())];
	}

	// Lords hold court in every town of their house: the nearest one counts (bug sweep 2: only their home did).
	function nearestCourt( _c, _f, _home )
	{
		if (_c.Archetype != "lord" || _f == null)
			return _home;
		local player = ::World.State.getPlayer();
		local best = _home;
		local bestD = this.distanceTo(_home);
		try
		{
			foreach (s in _f.getSettlements())
			{
				if (::MSU.isNull(s) || !s.isAlive() || player == null)
					continue;
				local d = s.getTile().getDistanceTo(player.getTile());
				if (d < bestD)
				{
					best = s;
					bestD = d;
				}
			}
		}
		catch (e) {}
		return best;
	}

	function contactToUI( _c )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local arch = ::Contacts.Archetypes[_c.Archetype];
		local e = m.getEntity(_c);
		local f = ::World.FactionManager.getFaction(_c.FactionID);
		local home = this.getHome(_c);
		local standing = m.getStanding(_c);

		local traits = [];
		local hidden = 0;
		foreach (t in _c.Traits)
		{
			if (t.Known)
				traits.push({ Name = ::Contacts.Traits[t.ID].Name, Text = ui.traitText(t), Icon = ui.traitIcon(t.ID) });
			else
				hidden++;
		}

		local links = [];
		foreach (l in ui.knownLinks(_c))
			links.push({ UID = l.Contact.UID, Name = l.Contact.Name, Kind = l.Kind, Known = l.Contact.Known, Icon = ui.linkIcon(l.Kind) });

		local services = [];
		foreach (id in ::Contacts.Config.ServiceOrder)
		{
			if (!::Contacts.Services.offers(_c, id))
				continue;   // what this kind of contact can never do isn't listed
			local def = ::Contacts.Services.getDef(id);
			local st = home == null ? { Available = false, Reason = "Has nowhere to receive you", FavorCost = 0, Crowns = 0 } : ::Contacts.Services.getStatus(_c, id, home);
			services.push({ ID = id, Name = def.Name, Icon = ui.serviceIcon(id), Available = st.Available, Reason = st.Reason,
				Cost = (st.FavorCost + 0.5).tointeger(), Crowns = st.Crowns });
		}

		return {
			UID = _c.UID,
			Name = _c.Name,
			Type = _c.Archetype,
			TypeName = arch.Name,
			TypeIcon = ui.archetypeIcon(_c.Archetype),
			ImagePath = e == null ? null : e.getImagePath(),
			FactionID = _c.FactionID,
			FactionName = f == null ? "?" : f.getName(),
			FactionBanner = f == null ? null : f.getUIBannerSmall(),   // bug sweep 2: `in` misses inherited functions
			TownID = home == null ? -1 : home.getID(),
			Town = home == null ? "-" : home.getName(),
			Favor = _c.Favor.tointeger(),
			FavorLabel = m.getFavorLabel(_c.Favor),
			FavorColor = ui.favorColor(_c.Favor),
			Influence = _c.Influence.tointeger(),
			InfluenceLabel = ui.influenceLabel(_c.Influence),
			Standing = standing.tointeger(),
			StandingColor = ui.favorColor(standing),
			Description = ui.describe(_c) + this.rankSuffix(_c, f),
			Traits = traits,
			HiddenTraits = hidden,
			Links = links,
			Services = services,
			Memory = this.memoryToUI(_c),
			Want = ::Contacts.Life.hasWant(_c) ? { Text = ::Contacts.Life.wantText(_c), DaysLeft = ::Contacts.Life.wantDaysLeft(_c), Icon = ::Contacts.Icons.Want } : null,
			Bounty = ::Contacts.Life.hasBounty(_c),
			Starred = ("Starred" in _c) && _c.Starred,   // polish: starred contacts
			IsHere = home != null && !::MSU.isNull(::World.State.getCurrentTown()) && ::World.State.getCurrentTown().getID() == home.getID(),
			Distance = this.distanceTo(this.nearestCourt(_c, f, home)),
			DistanceText = this.distanceText(this.nearestCourt(_c, f, home)),
			CourtName = (function( _court ) { return _court == null ? "" : _court.getName(); })(this.nearestCourt(_c, f, home)),   // the town the distance is to (sweep 3)
			VisitText = _c.Archetype == "lord" && f != null ? "any town of " + ::Contacts.UI.plainText(f.getName()) : (home == null ? "-" : home.getName())
		};
	}
};
