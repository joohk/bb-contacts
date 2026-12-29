// After vanilla refills a roster: top up vanilla members hidden by our extras, then pair
// newcomers with departed contacts (succession, R1.5). Guarded: a throw here would stall the faction (F2).
local paths = ["scripts/factions/noble_faction", "scripts/factions/settlement_faction", "scripts/factions/city_state_faction"];
if (::Hooks.hasMod("mod_crock_pot"))
	paths.push("scripts/factions/cp_southern_settlement_faction");   // its southern villages
foreach (path in paths)
{
	::Contacts.HooksMod.hook(path, function(q) {
		q.onUpdateRoster = @(__original) function()
		{
			__original();
			local self = this;
			::Contacts.safeCall("onUpdateRoster", function() {
				::Contacts.Manager.refillVanillaRoster(self);
				::Contacts.Manager.syncFaction(self);
			});
		}
	});
}
