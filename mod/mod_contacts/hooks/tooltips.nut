// R10.3: a contact's portrait tooltip (relations screen, and anywhere vanilla shows "CharacterNameAndTitles")
// gets the contact card under vanilla's name and titles.
::Contacts.HooksMod.hook("scripts/ui/screens/tooltip/tooltip_events", function(q) {
	q.general_queryUIElementTooltipData = @(__original) function( _entityId, _elementId, _elementOwner )
	{
		local ret = __original(_entityId, _elementId, _elementOwner);
		if (_elementId != "CharacterNameAndTitles" || _entityId == null || ret == null)
			return ret;
		local box = { Extra = null };
		::Contacts.safeCall("portrait tooltip", function() { box.Extra = ::Contacts.UI.getPortraitTooltipExtra(_entityId); });
		if (box.Extra != null)
			ret.extend(box.Extra);
		return ret;
	}
});
