// Council bug B4: a "clear this camp" want counts only when the company destroys the camp. Vanilla's own check for
// that (entity_manager.onWorldEntityDestroyed) is repeated in ::Contacts.Life.onWorldEntityDestroyed.
::Contacts.HooksMod.hook("scripts/entity/world/entity_manager", function(q) {
	q.onWorldEntityDestroyed = @(__original) function( _entity, _isLocation )
	{
		::Contacts.safeCall("entity destroyed", @() ::Contacts.Life.onWorldEntityDestroyed(_entity, _isLocation));
		return __original(_entity, _isLocation);
	}
});
