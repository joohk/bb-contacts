::Contacts <- {
	ID = "mod_contacts",
	Version = "0.22.1",
	Name = "Contacts",
	LogPrefix = "[Contacts] "
};

::Contacts.HooksMod <- ::Hooks.register(::Contacts.ID, ::Contacts.Version, ::Contacts.Name);
::Contacts.HooksMod.require("mod_reforged >= 0.9.3");

// With Hardened we load after it, as we do after Reforged: our hooks go around its versions of the same functions
// (offers, taverns, relations). Its file comes before ours, so it has registered by now. Without it nothing changes.
::Contacts.HooksMod.queue(">mod_reforged", ">mod_hardened", ">mod_EIMO", function() {
	::Contacts.Mod <- ::MSU.Class.Mod(::Contacts.ID, ::Contacts.Version, ::Contacts.Name);

	// Guard for mod code running inside vanilla flows: log the error instead of breaking the game's own logic.
	::Contacts.safeCall <- function( _what, _fn )
	{
		try
		{
			_fn();
		}
		catch (e)
		{
			::logError(::Contacts.LogPrefix + "error in " + _what + ": " + e);
		}
	};

	::include("mod_contacts/config.nut");
	::include("mod_contacts/pack.nut");
	::include("mod_contacts/manager.nut");
	::include("mod_contacts/contracts.nut");
	::include("mod_contacts/services.nut");
	::include("mod_contacts/life.nut");
	::include("mod_contacts/battlefield.nut");
	::include("mod_contacts/stash.nut");
	::include("mod_contacts/ranks.nut");
	::include("mod_contacts/chronicle.nut");
	::include("mod_contacts/voices.nut");
	::include("mod_contacts/world.nut");
	::include("mod_contacts/documents.nut");
	::include("mod_contacts/feuds.nut");
	::include("mod_contacts/people.nut");
	::include("mod_contacts/intrigue.nut");
	::include("mod_contacts/patrons.nut");
	::include("mod_contacts/polish.nut");
	::include("mod_contacts/pinnacle.nut");
	::include("mod_contacts/trade.nut");
	::include("mod_contacts/rumors.nut");
	::include("mod_contacts/ui.nut");
	::include("mod_contacts/ledger.nut");
	::include("mod_contacts/town_screen.nut");
	::include("mod_contacts/debug.nut");
	foreach (file in ::IO.enumerateFiles("mod_contacts/hooks"))
	{
		::include(file);
	}
	::Contacts.Debug.registerKeybinds();

	::Hooks.registerJS("ui/mods/mod_contacts/world_town_screen.js");
	::Hooks.registerCSS("ui/mods/mod_contacts/world_town_screen.css");
	::Hooks.registerJS("ui/mods/mod_contacts/contacts_town_dialog.js");
	::Hooks.registerCSS("ui/mods/mod_contacts/contacts_town_dialog.css");
	::Hooks.registerJS("ui/mods/mod_contacts/world_relations_screen.js");
	::Hooks.registerJS("ui/mods/mod_contacts/contacts_ledger_screen.js");
	::Hooks.registerCSS("ui/mods/mod_contacts/contacts_ledger_screen.css");
	::Contacts.LedgerScreen <- ::new("scripts/mods/mod_contacts/contacts_ledger_screen");
	::MSU.UI.registerConnection(::Contacts.LedgerScreen);
	::Contacts.Mod.Tooltips.setTooltips({
		Contact = ::MSU.Class.CustomTooltip(@(_data) ::Contacts.UI.getContactTooltip(_data.ExtraData.tointeger())),
		StoredItem = ::MSU.Class.CustomTooltip(@(_data) ::Contacts.TownScreen.itemTooltip(_data.ExtraData)),
		Ledger = {
			TopbarButton = ::MSU.Class.BasicTooltip("Contacts (B)", "Everyone of note who knows your company: who likes you, who has sway, and who can help you right now.")
		},
		TownScreen = {
			ContactsButton = ::MSU.Class.BasicTooltip("Contacts", "Speak with the people of note here who know your company. Contacts can grant patronage, send recruits, sell what they know and introduce you to their friends.")
		}
	});

	::logInfo(::Contacts.LogPrefix + ::Contacts.Name + " " + ::Contacts.Version + " loaded (Reforged " + ::Reforged.Version + (::Hooks.hasMod("mod_hardened") ? ", Hardened" : "") + ")");
}, ::Hooks.hasMod("mod_hardened") ? ::Hooks.QueueBucket.Late : ::Hooks.QueueBucket.Normal);
