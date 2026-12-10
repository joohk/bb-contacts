// F5 Recruits service (R5.2): a contact sends people from their circle. The service adds the first recruits
// directly; while this lasts, roster refreshes favour the same backgrounds and the town draws more recruits.
this.contacts_recruits_situation <- this.inherit("scripts/entity/world/settlements/situations/situation", {
	m = {
		PatronUID = -1,
		PatronName = "",
		Pool = [],
		RecruitsMult = 1.15
	},
	function create()
	{
		this.situation.create();
		this.m.ID = "situation.contacts_recruits";
		this.m.Icon = "ui/settlement_status/settlement_effect_35.png";
		this.m.Rumors = [
			"Word is a mercenary company is hiring in %settlement%. Half the town\'s layabouts are lining up to sign on.",
			"My cousin went to %settlement% to sign with some sellswords. Someone there vouched for him, he says."
		];
		this.m.IsStacking = true;
		this.m.ValidDays = 5;
		this.updateText();
	}

	function setPatron( _c, _pool, _recruitsMult )
	{
		this.m.PatronUID = _c.UID;
		this.m.PatronName = _c.Name;
		this.m.Pool = clone _pool;
		this.m.RecruitsMult = _recruitsMult;
		this.updateText();
	}

	function updateText()
	{
		this.m.Name = this.m.PatronName == "" ? "Word of Mouth" : this.m.PatronName + "'s Word";
		this.m.Description = (this.m.PatronName == "" ? "A local contact" : this.m.PatronName) + " has spread word that your company is hiring. More recruits come to town, many of them from the contact's own circle.";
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
		_modifiers.RecruitsMult *= this.m.RecruitsMult;
	}

	function onUpdateDraftList( _draftList )
	{
		foreach (bg in this.m.Pool)
		{
			for (local i = 0; i < 3; i++)
				_draftList.push(bg + "_background");
		}
	}

	function onSerialize( _out )
	{
		this.situation.onSerialize(_out);
		// Format version (robustness F6): a negative marker (-1000 - version) before our fields. Saves from 0.3-0.6
		// start directly with the patron UID (>= -1), so old and new formats are told apart on load.
		_out.writeI32(-1000 - 1);
		_out.writeI32(this.m.PatronUID);
		_out.writeString(this.m.PatronName);
		_out.writeF32(this.m.RecruitsMult);
		_out.writeU8(this.m.Pool.len());
		foreach (bg in this.m.Pool)
			_out.writeString(bg);
	}

	function onDeserialize( _in )
	{
		this.situation.onDeserialize(_in);
		local first = _in.readI32();
		local version = first <= -1000 ? -1000 - first : 0;
		this.m.PatronUID = version >= 1 ? _in.readI32() : first;
		this.m.PatronName = _in.readString();
		this.m.RecruitsMult = _in.readF32();
		this.m.Pool = [];
		local n = _in.readU8();
		for (local i = 0; i < n; i++)
			this.m.Pool.push(_in.readString());
		this.updateText();
	}

	// Sweep 3: these stack under one ID, and Reforged's getName appends "(xN)" by ID, so two different feuds or
	// summons in one town read as one doubled. Each has its own name.
	function getName()
	{
		return this.m.Name;
	}
});
