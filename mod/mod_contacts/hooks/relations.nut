// R10.3: relations screen data: order portraits (house/council first, extras after) and add type/mood badges.
::Contacts.HooksMod.hook("scripts/ui/screens/world/world_relations_screen", function(q) {
	q.convertFactionsToUIData = @(__original) function()
	{
		local ret = __original();
		::Contacts.safeCall("relations data", @() ::Contacts.UI.decorateRelationsData(ret));
		return ret;
	}
});
