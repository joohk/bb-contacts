// Pass 3a feuds (P-5): "Feud: X against Y", shown in both sides' home towns while the feud runs. No modifiers; the
// tooltip says who is winning. Removed by ::Contacts.Feuds when the feud ends.
this.contacts_feud_situation <- this.inherit("scripts/entity/world/settlements/situations/situation", {
	m = {
		FeudID = -1,
		Title = ""
	},
	function create()
	{
		this.situation.create();
		this.m.ID = "situation.contacts_feud";
		this.m.Icon = "ui/settlement_status/settlement_effect_13.png";
		this.m.Rumors = [
			"There's bad blood between two of the big names around here. Pick a side and you'll make a friend, and an enemy.",
			"Mark my words, this feud will end with someone in the ground."
		];
		this.m.IsStacking = true;
		this.m.ValidDays = 0;   // always added with the feud's remaining days (see ::Contacts.Feuds.placeSituations)
		this.updateText();
	}

	function setFeud( _id, _title )
	{
		this.m.FeudID = _id;
		this.m.Title = _title;
		this.updateText();
	}

	function getFeudID()
	{
		return this.m.FeudID;
	}

	function updateText()
	{
		this.m.Name = this.m.Title == "" ? "Feud" : this.m.Title;
		local f = ::Contacts.Manager.State == null ? null : ::Contacts.Feuds.get(this.m.FeudID);
		this.m.Description = f == null ? "Two powerful people are at each other's throats." : ::Contacts.Feuds.describe(f);
	}

	function getDescription()
	{
		this.updateText();
		return this.m.Description;
	}

	function getAddedString( _s )
	{
		return _s + " is caught up in a feud";
	}

	function getRemovedString( _s )
	{
		return "The feud in " + _s + " is over";
	}

	function onUpdate( _modifiers )
	{
	}

	function onSerialize( _out )
	{
		this.situation.onSerialize(_out);
		_out.writeI32(-1000 - 1);
		_out.writeI32(this.m.FeudID);
		_out.writeString(this.m.Title);
	}

	function onDeserialize( _in )
	{
		this.situation.onDeserialize(_in);
		_in.readI32();
		this.m.FeudID = _in.readI32();
		this.m.Title = _in.readString();
		this.m.Name = this.m.Title == "" ? "Feud" : this.m.Title;   // the description is rebuilt when shown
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
