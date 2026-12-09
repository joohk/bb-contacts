// Daily drift (P-1) and the deferred post-load sync run off the world asset update tick.
::Contacts.HooksMod.hook("scripts/states/world/asset_manager", function(q) {
	q.update = @(__original) function( _worldState )
	{
		__original(_worldState);
		::Contacts.safeCall("onTick", @() ::Contacts.Manager.onTick());
	}
});
