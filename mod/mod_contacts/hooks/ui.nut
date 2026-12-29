// The town's Contacts screen is a dialog of vanilla's town screen, like the shop: the town screen owns it, hides it for
// events and the character screen, and brings it back after them (showLastActiveDialog).
::Contacts.HooksMod.hook("scripts/ui/screens/world/world_town_screen", function(q) {
	q.m.ContactsDialogModule <- null;

	q.create = @(__original) function()
	{
		__original();
		local self = this;
		::Contacts.safeCall("contacts dialog", function() {
			local module = ::new("scripts/ui/screens/world/modules/world_town_screen/contacts_dialog_module");
			module.setParent(self);
			module.connectUI(self.m.JSHandle);
			self.m.ContactsDialogModule = module;
		});
	}

	q.destroy = @(__original) function()
	{
		if (this.m.ContactsDialogModule != null)
			this.m.ContactsDialogModule.destroy();
		this.m.ContactsDialogModule = null;
		__original();
	}

	q.clear = @(__original) function()
	{
		__original();
		if (this.m.ContactsDialogModule != null)
			this.m.ContactsDialogModule.clear();
	}

	q.isAnimating = @(__original) function()
	{
		return __original() || (this.m.ContactsDialogModule != null && this.m.ContactsDialogModule.isAnimating());
	}

	q.showLastActiveDialog = @(__original) function()
	{
		if (!this.Contacts_isDialogOpen())
			return __original();
		local self = this;
		local box = { Shown = false };   // closures can't assign outer locals: use a table
		::Contacts.safeCall("contacts dialog", function() { box.Shown = self.Contacts_showDialog(-1, true); });
		if (!box.Shown)
			::World.State.getMenuStack().pop(true);   // never an empty town screen: close as Leave does
	}

	// Open, or waiting behind an event or the character screen.
	q.Contacts_isDialogOpen <- function()
	{
		return this.m.ContactsDialogModule != null && this.m.LastActiveModule == this.m.ContactsDialogModule;
	}

	// _isReturning: it was only covered (by an event, the character screen): the open tab stays.
	q.Contacts_showDialog <- function( _uid = -1, _isReturning = false )
	{
		if (this.m.JSHandle == null || !this.isVisible() || this.m.ContactsDialogModule == null)
			return false;
		local data = this.m.ContactsDialogModule.queryData(_uid);   // first: if it fails, nothing has changed yet
		data.Returning <- _isReturning;
		this.m.LastActiveModule = this.m.ContactsDialogModule;
		::Tooltip.hide();
		this.m.JSHandle.asyncCall("Contacts_showDialog", data);
		return true;
	}

	// The town footer's "Contacts" button (ui/mods/mod_contacts/world_town_screen.js) calls this.
	q.Contacts_onContactsButtonPressed <- function()
	{
		if (this.isAnimating())
			return;
		local town = this.m.Town;
		::Contacts.safeCall("Contacts button", @() ::Contacts.UI.openTownScreen(town));
	}
});
