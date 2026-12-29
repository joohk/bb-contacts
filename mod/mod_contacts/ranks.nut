// M4 pass 2, slice 2c: Standing ladders (P-4, D25). Four ranks with each noble house and each city-state, bought
// from a sponsor (lords and viziers: every rank; castellans: ranks 1-2) with Standing, the faction's relation,
// a fee and Favor. Perks: pay, a second open contract, slower relation decay, local recruits and prices.

::Contacts.Ranks <- {
	InDecayHook = false,   // runtime: inside the rank-3 decay wrapper (sweep 3: it ran twice on noble houses)
	function cfg()
	{
		return ::Contacts.Config.Ranks;
	}

	function today()
	{
		return ::World.getTime().Days;
	}

	// Saved: "f<factionID>" -> { Rank, SponsorUID, Day, BelowSince }
	function table()
	{
		local s = ::Contacts.Manager.State;
		if (!("Ranks" in s) || s.Ranks == null)
			s.Ranks <- {};
		return s.Ranks;
	}

	function key( _fid )
	{
		return "f" + _fid;
	}

	function ladderOf( _f )
	{
		if (::MSU.isNull(_f))
			return null;
		local t = ::Contacts.Manager.kindOf(_f);
		if (t == ::Const.FactionType.NobleHouse)
			return this.cfg().Noble;
		if (t == ::Const.FactionType.OrientalCityState)
			return this.cfg().CityState;
		return null;
	}

	function isCityState( _f )
	{
		return !::MSU.isNull(_f) && ::Contacts.Manager.kindOf(_f) == ::Const.FactionType.OrientalCityState;
	}

	function get( _fid )
	{
		if (::Contacts.Manager.State == null)
			return 0;
		local t = this.table();
		local k = this.key(_fid);
		return k in t ? t[k].Rank : 0;
	}

	function rankDef( _f, _rank )
	{
		local ladder = this.ladderOf(_f);
		return ladder == null || _rank < 1 || _rank > ladder.len() ? null : ladder[_rank - 1];
	}

	function title( _f, _rank )
	{
		local d = this.rankDef(_f, _rank);
		return d == null ? "" : d.Name + " of " + ::Contacts.UI.plainText(_f.getName());
	}

	// What each rank adds (shown in the dialog, tooltips and on the relations screen).
	function perkLines( _f, _rank )
	{
		local d = this.rankDef(_f, _rank);
		if (d == null)
			return [];
		local ret = [format("+%d%% pay on their contracts", (d.Pay * 100).tointeger())];
		if (this.isCityState(_f))
		{
			if (_rank >= 2) ret.push("traders in their city sell for 5% less");
			if (_rank >= 3) ret.push("gladiators and southern assassins come to recruit");
			if (_rank >= 4) ret.push("rarer goods in their city's shops");
		}
		else
		{
			if (_rank >= 2) ret.push("HD_getMaxConcurrentContracts" in _f ? "the house keeps one more contract open for you than for others" : "the house can keep two contracts open for you");
			if (_rank >= 3) ret.push("their regard for you fades half as fast");
			if (_rank >= 4) ret.push("noble recruits in their towns; failed contracts cost half the relation");
		}
		return ret;
	}

	// ---------------------------------------------------------------- the service
	// The next rank this contact could grant: { Rank, Def, Faction } or { Reason }.
	function nextFor( _c )
	{
		local f = ::World.FactionManager.getFaction(_c.FactionID);
		local ladder = this.ladderOf(f);
		if (ladder == null)
			return { Reason = "Has no ranks to give" };
		local next = this.get(_c.FactionID) + 1;
		if (next > ladder.len())
			return { Reason = "You already hold their highest rank" };
		local d = ladder[next - 1];
		local cfg = this.cfg();
		if (cfg.LowSponsors.find(_c.Archetype) != null && next > 2)
			return { Reason = "Can't raise you above " + ladder[1].Name + "; ask a " + (this.isCityState(f) ? "vizier" : "lord") };
		if (("LordOnly" in d) && d.LordOnly && cfg.FullSponsors.find(_c.Archetype) == null)
			return { Reason = "Only a " + (this.isCityState(f) ? "vizier" : "lord") + " can grant " + d.Name };
		return { Rank = next, Def = d, Faction = f };
	}

	// Called by Services.getStatus: fills st and returns false with a reason when the rank can't be granted now.
	function checkStatus( _c, _st )
	{
		local n = this.nextFor(_c);
		if ("Reason" in n)
		{
			_st.Reason = n.Reason;
			return false;
		}
		local d = n.Def;
		local standing = ::Contacts.Manager.getStanding(_c);
		if (standing < d.Standing)
		{
			_st.Reason = format("%s needs Standing %+d (you have %+d)", d.Name, d.Standing.tointeger(), standing.tointeger());
			return false;
		}
		local rel = n.Faction.getPlayerRelation();
		if (rel < d.Relation)
		{
			_st.Reason = format("%s needs relations of %d with %s (now %d)", d.Name, d.Relation.tointeger(), ::Contacts.UI.plainText(n.Faction.getName()), rel.tointeger());
			return false;
		}
		_st.FavorCost = d.Favor * ::Contacts.Manager.traitMult(_c, "ServiceCostMult", true) * ::Contacts.Arcs.costMult(_c);   // review fix: the patron discount applies here too
		_st.Crowns = (d.Fee * ::Contacts.Manager.traitMult(_c, "ServiceCostMult", true) / 10.0).tointeger() * 10;   // known traits only (sweep 4)
		_st.Target = n;
		if (::World.Assets.getMoney() < _st.Crowns)
		{
			_st.Reason = format("You can't afford the fee (%d crowns)", _st.Crowns);
			return false;
		}
		return true;
	}

	function describe( _c )
	{
		local n = this.nextFor(_c);
		if ("Reason" in n)
			return n.Reason + ".";
		local lines = this.perkLines(n.Faction, n.Rank);
		return format("Become the %s (rank %d of 4): %s.", this.title(n.Faction, n.Rank), n.Rank, lines.reduce(@(_a, _b) _a + "; " + _b));
	}

	function doRank( _c, _st, _res )
	{
		local n = _st.Target;
		this.setRank(n.Faction, n.Rank, _c.UID);
		local t = this.title(n.Faction, n.Rank);
		_res.Text = format("%s reads your company's record twice, then sets their seal to the papers. From today your company is known as the %s.", _c.Name, t);
		_res.List.push({ id = 10, icon = ::Contacts.Icons.Services.Rank, text = "Rank " + n.Rank + " of 4: " + t });
		foreach (l in this.perkLines(n.Faction, n.Rank))
			_res.List.push({ id = 11, icon = "ui/icons/special.png", text = l });
		::Contacts.Chronicle.add({ K = "rank", A = _c.UID, V = n.Rank, T = t });
		::Contacts.Manager.remember(_c, "Sponsored your company as the " + ::Contacts.Ranks.rankDef(n.Faction, n.Rank).Name, 0.0);
	}

	function setRank( _f, _rank, _sponsorUID = -1 )
	{
		local t = this.table();
		local k = this.key(_f.getID());
		if (_rank <= 0)
		{
			if (k in t)
				delete t[k];
		}
		else
			t[k] <- { Rank = _rank, SponsorUID = _sponsorUID, Day = this.today(), BelowSince = -1 };
		::Contacts.Debug.log(format("Rank with %s: %d", _f.getName(), _rank));
		this.reconcile();
	}

	// ---------------------------------------------------------------- perks
	// Pay: once per contract, when vanilla adds it (Contracts.assignPatron).
	function applyPay( _contract )
	{
		if (_contract.m.Flags == null || _contract.m.Flags.has("Contacts.RankPay"))
			return;
		local f = ::World.FactionManager.getFaction(_contract.getFaction());
		local d = this.rankDef(f, this.get(_contract.getFaction()));
		if (d == null)
			return;
		_contract.m.PaymentMult *= 1.0 + d.Pay;
		_contract.m.Flags.set("Contacts.RankPay", true);
	}

	// Noble rank 2+: a second open contract (vanilla keeps one per house), with vanilla's 3-day spacing.
	function allowsSecondContract( _f )
	{
		if (this.isCityState(_f) || this.get(_f.getID()) < 2)
			return false;
		local k = ::Contacts.Contracts;
		local contracts = k.getM(_f, "Contracts", []);
		local last = k.getM(_f, "LastContractTime", 0);
		return contracts.len() < this.contractLimit(_f)
			&& (last == 0 || ::Time.getVirtualTimeF() > last + ::World.getTime().SecondsPerDay * ("HD_getMaxConcurrentContracts" in _f ? 1.0 : 3.0));
	}

	// Offers a house keeps open for a company of rank 2+: one more than for others. Vanilla allows one, Hardened three.
	function contractLimit( _f )
	{
		return ("HD_getMaxConcurrentContracts" in _f ? _f.HD_getMaxConcurrentContracts() : 1) + 1;
	}

	// Noble rank 3+: good relations fade half as fast.
	function decayMult( _f )
	{
		// Good relations only: below 50 vanilla uses the same rate to recover, which must stay full (bug sweep 2).
		return !this.isCityState(_f) && this.get(_f.getID()) >= 3 && _f.getPlayerRelation() > 50.0 ? 0.5 : 1.0;
	}

	// Hardened says "Attacked them" at the start of every battle, whoever began it. Vanilla says it only when you turn on
	// them, which is what costs a rank: you clicked to attack them, or went for something of theirs with no contract
	// sending you. A contract against them, or their patrol coming for you, doesn't.
	Clicked = -1,    // runtime: the faction you last clicked to attack while on good terms
	Fought = [],     // runtime: factions whose ranks go once the battle is over

	function choseFight( _f )
	{
		return this.Clicked == _f.getID() || (_f.isTemporaryEnemy() && ::World.Contracts.getActiveContract() == null);
	}

	function afterBattle()
	{
		local list = this.Fought;
		this.Fought = [];
		this.Clicked = -1;
		foreach (fid in list)
		{
			local f = ::World.FactionManager.getFaction(fid);
			if (f != null)
				this.loseAll(f, "you attacked their men");
		}
	}

	// Called first in our addPlayerRelation wrapper: returns the change to apply.
	function beforeRelation( _f, _r, _reason )
	{
		local rank = this.get(_f.getID());
		if (rank == 0)
			return _r;
		if (_reason == "Attacked them")
		{
			if (!("Hardened" in ::getroottable()))
				this.loseAll(_f, "you attacked their men");
			else if (this.choseFight(_f) && this.Fought.find(_f.getID()) == null)
				this.Fought.push(_f.getID());   // settled after the battle: the clock is at zero while it starts
			return _r;
		}
		if (_r < 0 && rank >= 4 && !this.isCityState(_f))
		{
			foreach (p in this.cfg().FailReasons)
			{
				if (_reason.find(p) == 0)
					return _r * 0.5;
			}
		}
		return _r;
	}

	function loseAll( _f, _why )
	{
		local rank = this.get(_f.getID());
		if (rank == 0)
			return;
		local t = this.title(_f, rank);
		this.setRank(_f, 0);
		::Contacts.Chronicle.add({ K = "rank_lost", V = 0, T = t, W = _why });
		::Contacts.Letters.post("rank", -1, { Faction = _f.getID(), Rank = 0, Title = t, Why = _why }, true);
	}

	// Daily: a rank whose minimum relation isn't met for 7 days drops by one.
	function onNewDay( _day )
	{
		local t = this.table();
		foreach (k, r in clone t)
		{
			local f = ::World.FactionManager.getFaction(k.slice(1).tointeger());   // not split(): 3.2 keeps the empty first piece
			local d = this.rankDef(f, r.Rank);
			if (d == null)
			{
				delete t[k];
				continue;
			}
			if (f.getPlayerRelation() >= d.Relation)
			{
				r.BelowSince = -1;
				continue;
			}
			if (r.BelowSince == -1)
			{
				r.BelowSince = _day;
				continue;
			}
			if (_day - r.BelowSince >= this.cfg().LoseDays)
			{
				local old = this.title(f, r.Rank);
				this.setRank(f, r.Rank - 1, r.SponsorUID);
				local now = this.get(f.getID());
				::Contacts.Chronicle.add({ K = "rank_down", V = now, T = old, W = now == 0 ? "" : this.title(f, now) });
				local sponsor = ::Contacts.Documents.resolveUID(r.SponsorUID);   // review fix: a dead sponsor's letter was dropped
				::Contacts.Letters.post("rank", sponsor != null && sponsor.Known ? sponsor.UID : -1, { Faction = f.getID(), Rank = now, Title = old, Why = "their regard for you has cooled" }, true);
			}
		}
		this.reconcile();
	}

	// Keep the rank situation in each town where a rank has local perks; take it away where it doesn't.
	function reconcile()
	{
		if (::Contacts.Manager.State == null)
			return;
		foreach (s in ::World.EntityManager.getSettlements())
		{
			local owner = ::MSU.isNull(s) ? null : s.getOwner();
			local rank = ::MSU.isNull(owner) ? 0 : this.get(owner.getID());
			local city = this.isCityState(owner);
			local wants = rank >= (city ? 2 : 4);
			local sit = s.getSituationByID("situation.contacts_rank");
			if (!wants)
			{
				if (sit != null)
					s.removeSituationByID("situation.contacts_rank");
				continue;
			}
			// Review fix: a situation added with no days is deleted by vanilla's updateSituations within seconds, so the
			// rank situation lasts 2 days and is refreshed in place every day (re-adding would re-run add hooks).
			if (sit != null && sit.getRank() == rank && sit.getFactionID() == owner.getID())
			{
				sit.setValidForDays(this.cfg().SituationDays);
				continue;
			}
			local n = ::new("scripts/entity/world/settlements/situations/contacts_rank_situation");
			n.setRank(owner.getID(), rank, city, this.title(owner, rank));
			s.addSituation(n, this.cfg().SituationDays);
		}
	}

	// Lines for a contact's page, the relations screen and the ledger.
	function rankText( _f )
	{
		if (this.ladderOf(_f) == null)
			return null;
		local rank = this.get(_f.getID());
		if (rank == 0)
			return "No rank with " + ::Contacts.UI.plainText(_f.getName());
		return format("%s (rank %d of 4)", this.title(_f, rank), rank);
	}
};
