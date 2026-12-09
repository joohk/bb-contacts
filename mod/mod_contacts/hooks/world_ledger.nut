// R10.2: open the ledger from the world map (keybind, or the button the ledger JS adds to the world screen).
::Contacts.HooksMod.hook("scripts/states/world_state", function(q) {
	q.Contacts_showLedger <- function()
	{
		local screen = ::Contacts.LedgerScreen;
		if (screen == null || screen.isVisible() || screen.isAnimating() || this.m.MenuStack.hasBacksteps())
			return false;
		if (this.m.EventScreen.isVisible() || this.m.EventScreen.isAnimating())
			return false;
		this.setAutoPause(true);
		this.Tooltip.hide();   // as vanilla's relations screen (bug sweep 2: a map tooltip could stay up)
		this.m.WorldScreen.hide();
		screen.show(::Contacts.Ledger.getUIData());
		this.m.MenuStack.push(function ()
		{
			::Contacts.LedgerScreen.hide();
			this.m.WorldScreen.show();
			this.setAutoPause(false);
		}, function ()
		{
			return !::Contacts.LedgerScreen.isAnimating();
		});
		return true;
	}
});
