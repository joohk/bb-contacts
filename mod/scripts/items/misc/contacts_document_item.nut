// Stretch #4, loot that names names: a dispatch, a gang ledger or a hunter's writ. What it is and
// whom it concerns live in the item's flags (saved with it): Contacts.Kind, Contacts.AuthorUID, Contacts.AuthorName,
// Contacts.FactionID, Contacts.FactionName, Contacts.Day. Can't be sold in shops: its worth is to the right person.
this.contacts_document_item <- this.inherit("scripts/items/item", {
	m = {},
	function create()
	{
		this.item.create();
		this.m.ID = "misc.contacts_document";
		this.m.Name = "Papers";
		this.m.Description = "Papers taken from the dead.";
		this.m.Icon = "misc/inventory_ledger_item.png";
		this.m.SlotType = ::Const.ItemSlot.None;
		this.m.ItemType = ::Const.Items.ItemType.Misc | ::Const.Items.ItemType.Quest;
		this.m.IsSellable = false;
		this.m.Value = 0;
	}

	function getKind()
	{
		local f = this.getFlags();
		return f.has("Contacts.Kind") ? f.get("Contacts.Kind") : "";
	}

	function getName()
	{
		local f = this.getFlags();
		switch (this.getKind())
		{
			case "dispatch": return "Sealed Dispatch of " + f.get("Contacts.FactionName");
			case "ledger": return "Gang Ledger";
			case "writ": return "Hunter's Writ";
		}
		return this.m.Name;
	}

	function getDescription()
	{
		local f = this.getFlags();
		local who = f.has("Contacts.AuthorName") ? f.get("Contacts.AuthorName") : "someone";
		local day = f.has("Contacts.Day") ? f.get("Contacts.Day") : 0;
		switch (this.getKind())
		{
			case "dispatch":
				return format("Orders and reports under %s's seal, written on day %d. Their rivals would pay to read it, and its author would want it back. Old news is worth less every day.", who, day);
			case "ledger":
				return format("A gang's accounts: debts, bribes and a name that keeps coming up, %s's. A thief-taker would pay for this, or anyone who wants the fence brought low.", who);
			case "writ":
				return format("The writ the hunters carried, with %s's seal on it. Proof of who paid for your death: worth something to their rivals, their liege, or to %s.", who, who);
		}
		return this.m.Description;
	}

	function getTooltip()
	{
		local ret = [
			{ id = 1, type = "title", text = this.getName() },
			{ id = 2, type = "description", text = this.getDescription() }
		];
		ret.push({ id = 3, type = "image", image = this.getIcon() });
		ret.push({ id = 65, type = "hint", icon = "ui/icons/papers.png", text = "Show it to the right contact in town (\"Offer something from your stores\"). Shops won't buy it." });
		return ret;
	}
});
