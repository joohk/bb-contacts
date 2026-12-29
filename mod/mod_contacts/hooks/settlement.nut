::Contacts.HooksMod.hook("scripts/entity/world/settlement", function(q) {
	// R6.2: visiting a settlement meets the contacts who live there.
	q.onEnter = @(__original) function()
	{
		::Contacts.safeCall("ensureSynced", @() ::Contacts.Manager.ensureSynced("entered town"));
		local ret = __original();
		local self = this;
		::Contacts.safeCall("meetSettlement", function() {
			::Contacts.Manager.meetSettlement(self);
			::Contacts.Debug.dumpSettlement(self);
			::Contacts.Summons.onEnter(self);   // polish #19: whoever sent for you is waiting
		});
		return ret;
	}

	// F7 / M4: town situations move local contacts' Influence; a raid may kill a councilman (queued, next day).
	q.addSituation = @(__original) function( _s, _validForDays = 0 )
	{
		// Vanilla re-adds a situation each time it recurs (every caravan lost renews "Ambushed Trade Routes"); a town
		// that already has it is a repeat, which moves Influence less (found by the 600-day soak test).
		local self = this;
		local box = { Repeat = false };
		::Contacts.safeCall("situation repeat", function() {
			if (_s != null)
				foreach (old in self.m.Situations)
					if (old.getID() == _s.getID()) { box.Repeat = true; break; }
		});
		local ret = __original(_s, _validForDays);
		::Contacts.safeCall("situation added", @() ::Contacts.Life.onSituationAdded(self, _s, box.Repeat));
		return ret;
	}

	q.getContracts = @(__original) function()
	{
		local ret = __original();
		local self = this;
		::Contacts.safeCall("asked-for offers", @() ::Contacts.Contracts.addAskedOffers(self, ret));
		return ret;
	}

	// R10.4: each contract entry in the town list carries the patron's Favor colour (drawn as a dot by our town JS).
	q.getUIContractInformation = @(__original) function()
	{
		local ret = __original();
		local self = this;
		::Contacts.safeCall("contract badges", @() ::Contacts.UI.addContractBadges(self, ret));
		return ret;
	}

	q.getUIInformation = @(__original) function()
	{
		local ret = __original();
		local self = this;
		::Contacts.safeCall("contract badges", @() ::Contacts.UI.addContractBadges(self, ret));
		return ret;
	}
});
