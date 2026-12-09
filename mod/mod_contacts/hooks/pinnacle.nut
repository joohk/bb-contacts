// D84 A Trained Eye: each recruit's hiring-screen data says whether a contact has sized him up, and after his tryout
// which talents they told you of. One choke point: the same function feeds the dialog when it opens and after a tryout.
::Contacts.HooksMod.hook("scripts/ui/global/data_helper", function(q) {
	q.convertEntityHireInformationToUIData = @(__original) function( _entity )
	{
		local ret = __original(_entity);
		if (ret == null)
			return ret;
		local box = { Read = false, Talents = null };
		::Contacts.safeCall("hire talents", function() {
			box.Read = _entity.getFlags().has("ContactsKnownTalents");
			box.Talents = ::Contacts.Hunts.hireData(_entity);
		});
		ret.ContactsRead <- box.Read;
		ret.ContactsTalents <- box.Talents;
		return ret;
	}
});
