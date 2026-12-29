// M4 pass 2 slice 2b: the stash (see stash.nut).

// PE: loot remembers where it was taken (the battle's parties are still known here).
::Contacts.HooksMod.hook("scripts/states/tactical_state", function(q) {
	q.gatherLoot = @(__original) function()
	{
		local ret = __original();
		local loot = this.m.CombatResultLoot;
		::Contacts.safeCall("loot provenance", @() ::Contacts.Stash.tagLoot(loot));
		return ret;
	}
});

// PE: one or two lines at the end of an item's tooltip. Subclasses that call their parent's getTooltip would
// add the lines twice, so skip ids already there.
::Contacts.HooksMod.hookTree("scripts/items/item", function(q) {
	q.getTooltip = @(__original) function()
	{
		local ret = __original();
		local self = this;
		::Contacts.safeCall("item tooltip", function() {
			if (ret == null || ::Contacts.Manager.State == null)
				return;
			foreach (e in ret)
			{
				if (("id" in e) && e.id >= 7701 && e.id <= 7704)   // any of ours: an heirloom or intel line alone counts too
					return;
			}
			ret.extend(::Contacts.Stash.tooltipLines(self));
		});
		return ret;
	}
});

// #13 and #14: what was sold or bought, and where.
::Contacts.HooksMod.hook("scripts/ui/screens/world/modules/world_town_screen/town_shop_dialog_module", function(q) {
	q.onSwapItem = @(__original) function( _data )
	{
		local self = this;
		::Contacts.safeCall("shop swap", @() ::Contacts.Stash.beforeSwap(self, _data));
		local ret = __original(_data);
		::Contacts.safeCall("shop swap", @() ::Contacts.Stash.afterSwap(self));
		return ret;
	}

	// EIMO's "Sell All" sells without going through onSwapItem.
	if (q.contains("eimo_onSellAllButtonClicked", true))
	{
		q.eimo_onSellAllButtonClicked = @(__original) function()
		{
			local box = { List = [] };
			::Contacts.safeCall("sell all", function() { box.List = ::Contacts.Stash.beforeSellAll(); });
			local ret = __original();
			::Contacts.safeCall("sell all", @() ::Contacts.Stash.afterSellAll(box.List));
			return ret;
		}
	}
});
