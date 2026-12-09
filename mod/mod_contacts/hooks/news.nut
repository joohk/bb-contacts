// M4 pass 2 slice 2c: ranks and news (see ranks.nut, chronicle.nut, world.nut).

// #16 skipped work: look at offers about to time out before vanilla drops them.
::Contacts.HooksMod.hook("scripts/contracts/contract_manager", function(q) {
	q.update = @(__original) function( _force = false )
	{
		local open = this.m.Open;
		::Contacts.safeCall("offers expiring", @() ::Contacts.World.onOffersExpiring(open));
		return __original(_force);
	}
});

// #9 conquest: a town changes hands (vanilla's conquer orders; ignored during world generation).
::Contacts.HooksMod.hook("scripts/entity/world/settlement", function(q) {
	q.setOwner = @(__original) function( _o )
	{
		local old = this.m.Owner;
		local oldRef = ::MSU.isNull(old) ? null : old.get();
		__original(_o);
		if (oldRef == null || ::Contacts.Manager.State == null)
			return;
		local self = this;
		::Contacts.safeCall("conquest", @() ::Contacts.World.onOwnerChanged(self, oldRef, _o));
	}
});

// D88 tavern rumors (rumors.nut): most paid rumors, and some free ones, are real news of the people around here.
// Vanilla's (and Reforged's) rumor is the fallback, and its guards are kept (Rumors.onRumor).
::Contacts.HooksMod.hook("scripts/entity/world/settlements/buildings/tavern_building", function(q) {
	q.getRumor = @(__original) function( _isPaidFor = false )
	{
		local last = this.m.LastRumor;
		local ret = __original(_isPaidFor);
		local self = this;
		local box = { Rumor = ret };
		::Contacts.safeCall("tavern rumors", function() { box.Rumor = ::Contacts.Rumors.onRumor(self, _isPaidFor, ret, last); });
		return box.Rumor;
	}
});
