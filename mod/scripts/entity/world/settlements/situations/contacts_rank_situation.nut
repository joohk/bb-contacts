// Slice 2c, Standing ladders (P-4): the company's rank with the house or city-state that owns this town.
// Added only where a rank has local perks (noble rank 4: noble recruits; city-state rank 2+: prices, rank 3+:
// southern recruits, rank 4: rarer stock). Never expires; ::Contacts.Ranks.reconcile adds and removes it daily.
this.contacts_rank_situation <- this.inherit("scripts/entity/world/settlements/situations/situation", {
	m = {
		FactionID = -1,
		Rank = 0,
		IsCityState = false,
		Title = ""
	},
	function create()
	{
		this.situation.create();
		this.m.ID = "situation.contacts_rank";
		this.m.Icon = "ui/settlement_status/settlement_effect_28.png";
		this.m.Rumors = [
			"That company of yours has friends in high places now, I hear.",
			"They say the lord has sworn your lot to his service. Must pay well."
		];
		this.m.IsStacking = false;
		this.m.ValidDays = 2;   // refreshed daily while the rank lasts (a 0-day situation is deleted by vanilla)
		this.updateText();
	}

	function setRank( _factionID, _rank, _isCityState, _title )
	{
		this.m.FactionID = _factionID;
		this.m.Rank = _rank;
		this.m.IsCityState = _isCityState;
		this.m.Title = _title;
		this.updateText();
	}

	function getRank()
	{
		return this.m.Rank;
	}

	function getFactionID()
	{
		return this.m.FactionID;
	}

	function updateText()
	{
		this.m.Name = this.m.Title == "" ? "Company Standing" : this.m.Title;
		local perks = [];
		if (this.m.IsCityState)
		{
			if (this.m.Rank >= 2)
				perks.push("traders sell to you for a little less");
			if (this.m.Rank >= 3)
				perks.push("gladiators and southern assassins seek you out");
			if (this.m.Rank >= 4)
				perks.push("merchants bring out their rarer goods");
		}
		else if (this.m.Rank >= 4)
			perks.push("squires, bastards and adventurous nobles come to serve with you");
		this.m.Description = "Your company holds a rank with the rulers of this town" + (perks.len() == 0 ? "." : ": " + perks.reduce(@(_a, _b) _a + ", " + _b) + ".");
	}

	// The rank lasts while you hold it: drop Reforged's "expected to last N days" line (id 21).
	function getTooltip()
	{
		return this.situation.getTooltip().filter(@(_i, _e) !("id" in _e) || _e.id != 21);
	}

	function getAddedString( _s )
	{
		return _s + " now knows you as " + this.m.Name;
	}

	function getRemovedString( _s )
	{
		return _s + " no longer knows you as " + this.m.Name;
	}

	function onUpdate( _modifiers )
	{
		local cfg = ::Contacts.Config.Ranks;
		if (this.m.IsCityState && this.m.Rank >= 2)
			_modifiers.BuyPriceMult *= cfg.CityBuyPriceMult;
		if (this.m.IsCityState && this.m.Rank >= 4)
			_modifiers.RarityMult *= cfg.CityRarityMult;
	}

	function onUpdateDraftList( _draftList )
	{
		local cfg = ::Contacts.Config.Ranks;
		local pool = this.m.IsCityState ? (this.m.Rank >= 3 ? cfg.SouthRecruits : []) : (this.m.Rank >= 4 ? cfg.NobleRecruits : []);
		foreach (bg in pool)
		{
			_draftList.push(bg + "_background");
			_draftList.push(bg + "_background");
		}
	}

	function onSerialize( _out )
	{
		this.situation.onSerialize(_out);
		_out.writeI32(-1000 - 1);   // format version marker, as in contacts_patronage_situation
		_out.writeI32(this.m.FactionID);
		_out.writeU8(this.m.Rank);
		_out.writeBool(this.m.IsCityState);
		_out.writeString(this.m.Title);
	}

	function onDeserialize( _in )
	{
		this.situation.onDeserialize(_in);
		_in.readI32();
		this.m.FactionID = _in.readI32();
		this.m.Rank = _in.readU8();
		this.m.IsCityState = _in.readBool();
		this.m.Title = _in.readString();
		this.updateText();
	}
});
