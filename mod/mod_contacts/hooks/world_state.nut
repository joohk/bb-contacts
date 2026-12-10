::Contacts.HooksMod.hook("scripts/states/world_state", function(q) {
	// Factions, rosters and the player party all exist once the original returns.
	// Reset first: vanilla runs our roster/contract hooks during world creation (robustness review F1).
	q.startNewCampaign = @(__original) function()
	{
		::Contacts.Manager.reset();
		__original();
		::Contacts.safeCall("generateWorld", function() {
			::Contacts.Manager.generateWorld("new campaign");
			::Contacts.Debug.dumpAll("new campaign");
		});
	}

	// World.Flags is written inside the original, so our state goes into the flags first (MSU pattern).
	q.onSerialize = @(__original) function( _out )
	{
		::Contacts.safeCall("onBeforeSave", @() ::Contacts.Manager.onBeforeSave());
		__original(_out);
		// Written: no need to keep them in memory. Unless the state failed to load: then the old chunks are all there is,
		// and they stay in the save (sweep 3).
		if (::Contacts.Manager.State != null)
			::Contacts.safeCall("pack clear", @() ::Contacts.Pack.clear("State"));
	}

	// Reset before the original: vanilla re-activates the saved contract and re-imports intros while loading,
	// and our hooks must not see the previous save's state (F1).
	// Dialog queue pump (see ::Contacts.UI.pumpQueue): cheap when the queue is empty.
	q.onUpdate = @(__original) function()
	{
		local ret = __original();
		if (::Contacts.UI.Queue.len() != 0)
			::Contacts.safeCall("queue pump", @() ::Contacts.UI.pumpQueue());
		if (::Contacts.Debug.SoakActive)
			::Contacts.Debug.soakPump();   // test harness only (testSoak)
		return ret;
	}

	q.onDeserialize = @(__original) function( _in )
	{
		::Contacts.Manager.reset();
		__original(_in);
		::Contacts.safeCall("onLoad", @() ::Contacts.Manager.onLoad());
	}
});

// Test harness only: the soak test also has to run while a battle is on screen.
::Contacts.HooksMod.hook("scripts/states/tactical_state", function(q) {
	q.onUpdate = @(__original) function()
	{
		local ret = __original();
		if (::Contacts.Debug.SoakActive)
			::Contacts.Debug.soakPump();
		return ret;
	}
});
