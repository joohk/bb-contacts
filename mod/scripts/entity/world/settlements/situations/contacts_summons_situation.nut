// Polish (council #19): a contact asks to see you. Walking into the town opens their page; the situation lasts 5-7 days.
this.contacts_summons_situation <- this.inherit("scripts/entity/world/settlements/situations/situation", {
	m = {
		ContactName = ""
	},
	function create()
	{
		this.situation.create();
		this.m.ID = "situation.contacts_summons";
		this.m.Icon = "ui/settlement_status/settlement_effect_35.png";
		this.m.Rumors = ["Someone in %settlement% has been asking after your company."];
		this.m.IsStacking = true;
		this.m.ValidDays = 6;
		this.updateText();
	}

	function setContact( _c )
	{
		this.m.ContactName = _c.Name;
		this.updateText();
	}

	function updateText()
	{
		this.m.Name = this.m.ContactName == "" ? "Someone Awaits You" : this.m.ContactName + " Awaits You";
		this.m.Description = (this.m.ContactName == "" ? "Someone" : this.m.ContactName) + " has sent word asking to see your company here. Come while the offer stands.";
	}

	function getAddedString( _s )
	{
		return this.m.Name + " in " + _s;
	}

	function getRemovedString( _s )
	{
		return "Nobody awaits you in " + _s + " any longer";
	}

	function onUpdate( _modifiers )
	{
	}

	function onSerialize( _out )
	{
		this.situation.onSerialize(_out);
		_out.writeI32(-1000 - 1);
		_out.writeString(this.m.ContactName);
	}

	function onDeserialize( _in )
	{
		this.situation.onDeserialize(_in);
		_in.readI32();
		this.m.ContactName = _in.readString();
		this.updateText();
	}

	// Sweep 3: these stack under one ID, and Reforged's getName appends "(xN)" by ID, so two different feuds or
	// summons in one town read as one doubled. Each has its own name.
	function getName()
	{
		return this.m.Name;
	}

	// Hardened adds "This situation has no effect" to situations that change no prices. This one tells you something.
	function getTooltip()
	{
		return this.situation.getTooltip().filter(@(_, _e) !("text" in _e) || _e.text != "This situation has no effect");
	}
});
