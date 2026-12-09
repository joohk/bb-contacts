// R10.1: the town footer's "Contacts" button (ui/mods/mod_contacts/world_town_screen.js) calls this.
::Contacts.HooksMod.hook("scripts/ui/screens/world/world_town_screen", function(q) {
	q.Contacts_onContactsButtonPressed <- function()
	{
		if (this.isAnimating())
			return;
		local town = this.m.Town;
		::Contacts.safeCall("Contacts button", @() ::Contacts.UI.openTownMeeting(town));
	}
});
