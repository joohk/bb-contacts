// F5 Discount service (R5.2): a contact's patronage in their town. Modifiers come from the archetype profile.
// Inherits the vanilla situation so Reforged's name/tooltip hooks apply. Our own fields are saved in our own stream.
this.contacts_patronage_situation <- this.inherit("scripts/entity/world/settlements/situations/situation", {
	m = {
		PatronUID = -1,
		PatronName = "",
		Archetype = ""
	},
	function create()
	{
		this.situation.create();
		this.m.ID = "situation.contacts_patronage";
		this.m.Icon = "ui/settlement_status/settlement_effect_28.png";
		this.m.Rumors = [
			"Some mercenary company has friends in high places at %settlement%, I hear. The traders there treat them like kin.",
			"A sellsword captain did a favor for someone important in %settlement%. Now the whole market bends over backwards for his lot."
		];
		this.m.IsStacking = false;   // a newer patronage in the same town replaces the old one: discounts never stack
		this.m.ValidDays = 7;
		this.updateText();
	}

	function setPatron( _c )
	{
		this.m.PatronUID = _c.UID;
		this.m.PatronName = _c.Name;
		this.m.Archetype = _c.Archetype;
		this.updateText();
	}

	function getProfile()
	{
		return this.m.Archetype in ::Contacts.ServiceProfiles ? ::Contacts.ServiceProfiles[this.m.Archetype] : null;
	}

	function updateText()
	{
		local p = this.getProfile();
		this.m.Name = this.m.PatronName == "" ? "Patronage" : this.m.PatronName + "'s Patronage";
		local effect = (p == null || p.DiscountText == null) ? "local traders treat you well" : p.DiscountText;
		this.m.Description = (this.m.PatronName == "" ? "A local contact" : this.m.PatronName) + " has put in a good word for your company. For now, " + effect + ".";
	}

	function getAddedString( _s )
	{
		return _s + " now has " + this.m.Name;
	}

	function getRemovedString( _s )
	{
		return _s + " no longer has " + this.m.Name;
	}

	// D34: an influential patron's word carries further (Influence 0 -> 75% of the effect, 50 -> 100%, 100 -> 125%).
	// Read live from the contact, so the saved format of this situation doesn't change.
	function getStrength()
	{
		local m = ::Contacts.Manager;
		local c = m.State == null ? null : m.getContact(this.m.PatronUID);
		return c == null ? 1.0 : 0.75 + c.Influence / 200.0;
	}

	function onUpdate( _modifiers )
	{
		local p = this.getProfile();
		if (p == null || p.Discount == null)
			return;
		local k = this.getStrength();
		foreach (key, v in p.Discount)
		{
			if (key in _modifiers)
				_modifiers[key] *= 1.0 + (v - 1.0) * k;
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
		_out.writeString(this.m.Archetype);
	}

	function onDeserialize( _in )
	{
		this.situation.onDeserialize(_in);
		local first = _in.readI32();
		local version = first <= -1000 ? -1000 - first : 0;
		this.m.PatronUID = version >= 1 ? _in.readI32() : first;
		this.m.PatronName = _in.readString();
		this.m.Archetype = _in.readString();
		this.updateText();
	}
});
