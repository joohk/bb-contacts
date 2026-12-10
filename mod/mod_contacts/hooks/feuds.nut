// M4 pass 3a: the world fights (see feuds.nut).

// #12: note the raiding party while its raid order runs, so the "raided" situation it adds has a culprit.
::Contacts.HooksMod.hook("scripts/ai/world/orders/raid_order", function(q) {
	q.onExecute = @(__original) function( _entity, _hasChanged )
	{
		::Contacts.Feuds.CurrentRaider = _entity;
		try
		{
			local ret = __original(_entity, _hasChanged);
			::Contacts.Feuds.CurrentRaider = null;
			return ret;
		}
		catch (e)
		{
			::Contacts.Feuds.CurrentRaider = null;
			throw e;
		}
	}
});

// PD/#9: AI battles. After each update, see which combats ended and who was left standing.
::Contacts.HooksMod.hook("scripts/entity/world/combat_manager", function(q) {
	q.update = @(__original) function()
	{
		local ret = __original();
		if (::Contacts.Manager.State != null && (this.m.Combats.len() != 0 || ::Contacts.Feuds.Watch.len() != 0))
		{
			local combats = this.m.Combats;
			::Contacts.safeCall("ai battles", @() ::Contacts.Feuds.afterCombatUpdate(combats));
		}
		return ret;
	}
});

// #20: a sponsored situation says who arranged it.
::Contacts.HooksMod.hook("scripts/entity/world/settlements/situations/situation", function(q) {
	q.getTooltip = @(__original) function()
	{
		local ret = __original();
		local self = this;
		::Contacts.safeCall("sponsor tooltip", function() {
			local c = ::Contacts.Feuds.sponsorOf(self);
			if (c != null && ret != null && ::Contacts.Manager.nameable(c))   // sweep 3: never someone the company hasn't met
				ret.push({ id = 7710, type = "hint", icon = ::Contacts.UI.archetypeIcon(c.Archetype), text = "Arranged by " + c.Name });
		});
		return ret;
	}
});
