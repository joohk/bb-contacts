// M4 pass 2 slice 2a: the battlefield (see battlefield.nut).

// PB: note the faction action that is running, so the parties it spawns can be stamped with an owner.
::Contacts.HooksMod.hook("scripts/factions/faction_action", function(q) {
	q.execute = @(__original) function( _isNewCampaign = false )
	{
		local self = this;
		::Contacts.safeCall("action context", @() ::Contacts.Battle.onActionExecute(self));
		try
		{
			local ret = __original(_isNewCampaign);
			::Contacts.Battle.CurrentAction = null;
			return ret;
		}
		catch (e)
		{
			::Contacts.Battle.CurrentAction = null;
			throw e;
		}
	}
});

::Contacts.HooksMod.hook("scripts/factions/faction", function(q) {
	q.spawnEntity = @(__original) function( _tile, _name, _uniqueName, _template, _resources, _minibossify = 0 )
	{
		local party = __original(_tile, _name, _uniqueName, _template, _resources, _minibossify);
		local self = this;
		::Contacts.safeCall("party stamp", @() ::Contacts.Battle.onPartySpawned(self, party, _tile));
		return party;
	}
});

// PC: who killed whose men during the battle.
::Contacts.HooksMod.hook("scripts/events/event_manager", function(q) {
	q.onActorKilled = @(__original) function( _actor, _killer, _combatID )
	{
		::Contacts.safeCall("battle record", @() ::Contacts.Battle.onActorKilled(_actor, _killer));
		return __original(_actor, _killer, _combatID);
	}
});

// PC: snapshot the battle's parties before vanilla closes it, then let the people who know them react.
::Contacts.HooksMod.hook("scripts/states/world_state", function(q) {
	q.onCombatFinished = @(__original) function()
	{
		local box = { Snap = null };
		local parties = this.m.PartiesInCombat;
		::Contacts.safeCall("battle snapshot", function() { box.Snap = ::Contacts.Battle.snapshot(parties); });
		::Contacts.Battle.PendingSnap = box.Snap;   // resolved before an Ironman autosave inside the original (sweep 3)
		::Contacts.Battle.InPlayerBattle = true;
		try
		{
			__original();
		}
		catch (e)
		{
			::Contacts.Battle.InPlayerBattle = false;
			::Contacts.Battle.PendingSnap = null;
			throw e;
		}
		::Contacts.Battle.InPlayerBattle = false;
		::Contacts.Battle.resolvePending();
	}

	// Sweep 3: in Ironman vanilla autosaves at the end of onCombatFinished, before the battle was scored, so a crash
	// at the world map lost its Favor and Influence. The battle is scored first now (party losses and loot are done).
	q.autosave = @(__original) function()
	{
		if (::Contacts.Battle.PendingSnap != null)
		{
			local was = ::Contacts.Battle.InPlayerBattle;
			::Contacts.Battle.InPlayerBattle = false;
			::Contacts.Battle.resolvePending();
			::Contacts.Battle.InPlayerBattle = was;
		}
		return __original();
	}
});

// A stamped party lost in a battle the company wasn't part of.
::Contacts.HooksMod.hook("scripts/entity/world/party", function(q) {
	q.onCombatLost = @(__original) function()
	{
		local self = this;
		::Contacts.safeCall("party lost", @() ::Contacts.Battle.onPartyLostOffscreen(self));
		return __original();
	}
});

// Council #19 / #2: the map shows who you know (settlements) and whose people these are (parties).
::Contacts.HooksMod.hookTree("scripts/entity/world/world_entity", function(q) {
	q.getTooltip = @(__original) function()
	{
		local ret = __original();
		local self = this;
		::Contacts.safeCall("map tooltip", function() {
			// A tree hook also wraps town subclasses that only inherit getTooltip: add our lines once (sweep 3).
			if (ret == null)
				return;
			foreach (e in ret)
				if (("id" in e) && e.id >= 7730 && e.id <= 7733) return;   // our own numbers: Hardened uses 30 on camps
			local extra = ::Contacts.UI.getMapTooltipExtra(self);
			if (extra != null)
				ret.extend(extra);
		});
		return ret;
	}
});
