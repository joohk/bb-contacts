// R10.2 Contacts ledger: an MSU UI screen (JS: ui/mods/mod_contacts/contacts_ledger_screen.js), shown from the world map.
this.contacts_ledger_screen <- ::inherit("scripts/mods/msu/ui_screen", {
	m = {},
	function create()
	{
		this.m.ID = "ContactsLedgerScreen";
	}

	function onClosePressed()
	{
		if (!::MSU.isNull(::World.State))
			::World.State.getMenuStack().pop();
	}

	// The world map's top bar button.
	function onOpenRequested()
	{
		::Contacts.safeCall("open ledger", @() ::World.State.Contacts_showLedger());
	}

	// Polish: star a contact ; starred ones sort first.
	function onStarToggled( _uid )
	{
		local c = ::Contacts.Manager.State == null ? null : ::Contacts.Manager.getContact(_uid);
		if (c == null)
			return;
		c.Starred <- !(("Starred" in c) && c.Starred);
		this.onRefreshRequested();
	}

	function onRefreshRequested()
	{
		if (this.m.JSHandle != null && this.isVisible())
			this.m.JSHandle.asyncCall("loadData", ::Contacts.Ledger.getUIData());
	}
});
