// M5 black market: a fence opens the back room for a few days. Better prices for loot, rarer goods on the shelves,
// and a small premium on what you buy.
this.contacts_black_market_situation <- this.inherit("scripts/entity/world/settlements/situations/situation", {
	m = {
		FenceName = ""
	},
	function create()
	{
		this.situation.create();
		this.m.ID = "situation.contacts_black_market";
		this.m.Icon = "ui/settlement_status/settlement_effect_46.png";
		this.m.Rumors = [
			"If you know who to ask in %settlement%, there's a door that opens onto all sorts of things.",
			"Goods are moving through %settlement% that never saw a customs house."
		];
		this.m.IsStacking = false;
		this.m.ValidDays = 5;
		this.updateText();
	}

	function setFence( _c )
	{
		this.m.FenceName = _c.Name;
		this.updateText();
	}

	function updateText()
	{
		this.m.Name = this.m.FenceName == "" ? "The Back Room" : this.m.FenceName + "'s Back Room";
		this.m.Description = (this.m.FenceName == "" ? "A fence" : this.m.FenceName) + " has opened the back room to your company: loot sells for more, rarer goods are on offer, and everything you buy carries a small premium.";
	}

	function getAddedString( _s )
	{
		return _s + " now has " + this.m.Name;
	}

	function getRemovedString( _s )
	{
		return _s + " no longer has " + this.m.Name;
	}

	function onUpdate( _modifiers )
	{
		_modifiers.SellPriceMult *= 1.15;
		_modifiers.RarityMult *= 1.3;
		_modifiers.BuyPriceMult *= 1.05;
	}

	function onSerialize( _out )
	{
		this.situation.onSerialize(_out);
		_out.writeI32(-1000 - 1);
		_out.writeString(this.m.FenceName);
	}

	function onDeserialize( _in )
	{
		this.situation.onDeserialize(_in);
		_in.readI32();
		this.m.FenceName = _in.readString();
		this.updateText();
	}
});
