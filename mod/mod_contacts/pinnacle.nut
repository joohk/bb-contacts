// Pinnacle services (D83-D85): the huntmaster's Famed Arms, fed by beast parts, and A Trained Eye for recruits.

// ---------------------------------------------------------------- beast parts (D85)
// What a looted beast part is worth to a huntmaster's Influence: the beast's Strength in the spawn tables
// (Const.World.Spawn.Troops, unchanged by Reforged) divided by 8, per part. Per part, a lindwurm scale is worth
// eight webknecht silks; per kill the gap is wider (about 19x), since small beasts drop a part less often.
// Undead parts (shimmering ashes, Reforged's hollenhund bones and geist tears) aren't beasts and don't count.
::Contacts.BeastParts <- {
	["misc.spider_silk"] = 1.5,          // Webknecht, Strength 13
	["misc.poison_gland"] = 1.5,
	["misc.werewolf_pelt"] = 2.0,        // Direwolf 15-20
	["misc.adrenaline_gland"] = 2.0,
	["misc.hyena_fur"] = 2.0,            // Hyena 15-20
	["misc.acidic_saliva"] = 2.0,
	["misc.ghoul_teeth"] = 2.0,          // Nachzehrer 10-25
	["misc.ghoul_horn"] = 2.0,
	["misc.ghoul_brain"] = 2.0,
	["misc.serpent_skin"] = 2.5,         // Serpent 20
	["misc.glistening_scales"] = 2.5,
	["misc.parched_skin"] = 4.0,         // Alp 30
	["misc.third_eye"] = 4.0,
	["misc.petrified_scream"] = 4.0,
	["misc.sulfurous_rock"] = 4.5,       // Ifrit 13-70; most rocks come from the larger ones
	["misc.witch_hair"] = 6.0,           // Hexe 50
	["misc.mysterious_herbs"] = 6.0,
	["misc.poisoned_apple"] = 6.0,
	["misc.unhold_bones"] = 6.5,         // Unhold 50-70
	["misc.unhold_hide"] = 6.5,
	["misc.unhold_heart"] = 6.5,
	["misc.frost_unhold_fur"] = 7.5,     // Frost unhold 60-70
	["misc.ancient_wood"] = 9.0,         // Schrat 70
	["misc.glowing_resin"] = 9.0,
	["misc.heart_of_the_forest"] = 9.0,
	["misc.lindwurm_blood"] = 12.5,      // Lindwurm 100
	["misc.lindwurm_scales"] = 12.5,
	["misc.lindwurm_bones"] = 12.5,
	["misc.kraken_horn_plate"] = 20.0,   // Kraken 200 (capped)
	["misc.kraken_tentacle"] = 20.0
};

// Famed places: 500 crowns and a 12-day wait (decided 2026-12-10; was free of crowns, 20 days). Lords and viziers
// point to human hideouts only (Factions), the huntmaster to any camp.
::Contacts.Config.Services.FamedArms <- { Name = "Famed Arms", Verb = "Ask where famed arms lie", Standing = 50.0, Influence = 50.0,
	FavorCost = 15.0, InfluenceCost = 20.0, CooldownDays = 12, Crowns = 500, Radius = 35, Archetypes = ["huntmaster"] };
::Contacts.Config.Services.FamedHideouts <- { Name = "Famed Hideouts", Verb = "Ask which hideouts keep famed arms", Standing = 50.0, Influence = 60.0,
	FavorCost = 15.0, InfluenceCost = 20.0, CooldownDays = 12, Crowns = 500, Radius = 35, Factions = ["Bandits", "Barbarians", "OrientalBandits"],
	Archetypes = ["lord", "vizier"] };
::Contacts.Config.Services.TrainedEye <- { Name = "A Trained Eye", Verb = "Ask him to size up the recruits", Standing = 40.0, Influence = 60.0,
	FavorCost = 15.0, InfluenceCost = 10.0, CooldownDays = 10, SharpInfluence = 85.0, Archetypes = ["drillmaster", "castellan"] };
::Contacts.Config.ServiceOrder.insert(1, "TrainedEye");   // rare and costly: near the front
::Contacts.Config.ServiceOrder.insert(1, "FamedArms");
::Contacts.Config.ServiceOrder.insert(2, "FamedHideouts");
::Contacts.Icons.Services.FamedArms <- "ui/icons/special.png";
::Contacts.Icons.Services.FamedHideouts <- "ui/icons/special.png";
::Contacts.Icons.Services.TrainedEye <- "ui/icons/talent_2.png";

::Contacts.Hunts <- {
	// Giving and selling parts is done through the trade screen (::Contacts.Trade, D87), item by item.

	// ---------------------------------------------------------------- Famed Arms (D83)
	function famedItemAt( _loc )
	{
		foreach (it in _loc.getLoot().getItems())
		{
			if (it != null && it.isItemType(::Const.Items.ItemType.Named) && !::Contacts.Heirlooms.isHeirloom(it))
				return it;
		}
		return null;
	}

	// The nearest camp within reach holding a named weapon, armor, helmet or shield: not plain treasure, not a
	// family heirloom (wants cover those), and not a place the company already knows (found on its own, shown by
	// another contact's Intel, or named by this service before).
	function famedTarget( _town, _id = "FamedArms" )
	{
		local def = ::Contacts.Services.getDef(_id);
		local radius = def.Radius;
		local types = ("Factions" in def) ? def.Factions.map(@(_n) ::Const.FactionType[_n]) : null;   // Famed Hideouts: human camps only
		local told = this.told();
		local best = null;
		local bestDist = 9999;
		foreach (loc in ::World.EntityManager.getLocations())
		{
			if (::MSU.isNull(loc) || !loc.isAlive() || loc.isAlliedWithPlayer() || loc.isDiscovered() || ("l" + loc.getID()) in told)
				continue;
			if (types != null)
			{
				local f = ::World.FactionManager.getFaction(loc.getFaction());
				if (f == null || types.find(f.getType()) == null)
					continue;
			}
			local item = this.famedItemAt(loc);
			if (item == null)
				continue;
			local d = loc.getTile().getDistanceTo(_town.getTile());
			if (d <= radius && d < bestDist)
			{
				best = { Location = loc, Item = item, Distance = d };
				bestDist = d;
			}
		}
		return best;
	}

	function told()
	{
		local s = ::Contacts.Manager.State;
		if (!("FamedTold" in s) || s.FamedTold == null)
			s.FamedTold <- {};
		return s.FamedTold;
	}

	function doFamedArms( _c, _town, _st, _res )
	{
		local t = _st.Target;
		local loc = t.Location;
		local item = t.Item;
		local told = this.told();
		told["l" + loc.getID()] <- ::World.getTime().Days;
		::Contacts.Manager.trimTable(told, 40);
		::World.uncoverFogOfWar(loc.getTile().Pos, 500.0);   // as Intel does (revealing like this pays no Cartographer, as with vanilla contracts)
		loc.setDiscovered(true);
		local town = _town;
		local dir = town == null ? "" : ::Const.Strings.Direction8[town.getTile().getDirection8To(loc.getTile())];
		local f = ::World.FactionManager.getFaction(loc.getFaction());
		local who = f == null ? "Whoever holds it keeps" : ::Contacts.UI.plainText(f.getName()) + " keep";
		local itemName = ::Contacts.UI.plainText(item.getName());
		local kindCap = ::Contacts.Heirlooms.kindWord(item);   // "Sword", "Armor", "Helm"...
		local kind = kindCap.tolower();
		kind = kind == "armor" ? "suit of armor" : (kind == "helm" ? "helmet" : (kind == "heirloom" ? "weapon" : kind));   // in game: "an Armor" read oddly
		local at = town == null ? "in the wilds" : "to the " + dir + " of " + town.getName();
		if (_st.ID == "FamedHideouts")
			_res.Text = format("%s unrolls a map of the house's lands and taps a spot %s. \"Our patrols give it a wide berth. %s %s %s there. Not some trinket: a piece with a name. The house would rather see it in your hands than theirs.\" The place is now marked on your map.",
				_c.Name, at, who, ::Contacts.UI.article(kind), kind);
		else
			_res.Text = format("%s spreads a trapper's map stained with old blood and taps a spot %s. \"My people track beasts, not men, but they see what passes. %s %s %s there. Not some trinket: a piece with a name.\" The place is now marked on your map.",
				_c.Name, at, who, ::Contacts.UI.article(kind), kind);
		_res.List.push({ id = 10, icon = "ui/icons/special.png", text = "Famed " + (kindCap == "Heirloom" ? "weapon" : kindCap.tolower()) + ": " + itemName });
		_res.List.push({ id = 11, icon = "ui/icons/vision.png", text = "Marked: " + ::Contacts.UI.plainText(loc.getName()) + (town == null ? "" : " (" + dir + " of " + town.getName() + ")") });
		::Contacts.Debug.log(_st.ID + ": " + _c.Name + " points to " + itemName + " at " + ::Contacts.UI.plainText(loc.getName()) + " (" + t.Distance + " tiles)");
	}

	// ---------------------------------------------------------------- A Trained Eye (D84)
	AttributeNames = ["Hitpoints", "Resolve", "Fatigue", "Initiative", "Melee Skill", "Ranged Skill", "Melee Defense", "Ranged Defense"],
	AttributeIcons = ["ui/icons/health.png", "ui/icons/bravery.png", "ui/icons/fatigue.png", "ui/icons/initiative.png",
		"ui/icons/melee_skill.png", "ui/icons/ranged_skill.png", "ui/icons/melee_defense.png", "ui/icons/ranged_defense.png"],

	function recruitsIn( _town )
	{
		local roster = ::World.getRoster(_town.getID());
		return roster == null ? [] : roster.getAll();
	}

	// Recruits in town with fewer than _n talents read yet (untalented backgrounds have nothing to read). A sharper
	// eye can add the second talent to a man read once (bug sweep).
	function unread( _town, _n = 1 )
	{
		local ret = [];
		foreach (bro in this.recruitsIn(_town))
		{
			local f = bro.getFlags();
			local have = f.has("ContactsKnownTalents") ? split("" + f.get("ContactsKnownTalents"), ",").len() : 0;
			local count = 0;
			foreach (i, v in bro.getTalents())
				if (v > 0 && i < this.AttributeNames.len()) count++;
			// Nothing left to read when every talent he has (up to _n) is known (bug sweep 2: a man with a single
			// talent was "unread" forever at 85+).
			if (count != 0 && have < ::Math.min(_n, count))
				ret.push(bro);
		}
		return ret;
	}

	// The best one (or two) starred attributes, best first; ties broken by chance. Talents already read stay, and
	// the next best is added (bug sweep 2: a sharper re-read re-rolled ties and could swap what was shown).
	function pick( _bro, _n, _keep = null )
	{
		local talents = _bro.getTalents();
		local list = [];
		local ret = _keep == null ? [] : clone _keep;
		foreach (i, v in talents)
		{
			if (v > 0 && i < this.AttributeNames.len() && ret.find(i) == null)
				list.push({ I = i, V = v, R = ::Math.rand(1, 1000) });
		}
		list.sort(function( _a, _b ) {
			if (_a.V != _b.V)
				return _b.V <=> _a.V;
			return _a.R <=> _b.R;
		});
		for (local k = 0; k < list.len() && ret.len() < _n; k++)
			ret.push(list[k].I);
		return ret;
	}

	function doTrainedEye( _c, _town, _res )
	{
		local def = ::Contacts.Services.getDef("TrainedEye");
		local n = _c.Influence >= def.SharpInfluence ? 2 : 1;
		local read = 0;
		foreach (bro in this.unread(_town, n))
		{
			local f = bro.getFlags();
			local keep = f.has("ContactsKnownTalents") ? split("" + f.get("ContactsKnownTalents"), ",").map(@(_x) _x.tointeger()) : [];
			local idx = this.pick(bro, n, keep);
			local s = "";
			foreach (k, i in idx)
				s += (k == 0 ? "" : ",") + i;
			bro.getFlags().set("ContactsKnownTalents", s);
			read++;
		}
		_res.Text = format("%s walks the line of men waiting to be hired, slowly, saying nothing. Then he comes back and tells you, man by man, what %s.",
			_c.Name, n == 2 ? "each does best and next best" : "each of them does best");
		_res.List.push({ id = 10, icon = "ui/icons/talent_2.png", text = format("%d recruit%s in %s sized up: %s", read, read == 1 ? "" : "s", _town.getName(),
			n == 2 ? "each man's two best talents" : "each man's best talent") });
		_res.List.push({ id = 11, icon = "ui/icons/special.png", text = "Try a man out in the hiring screen to see it" + (n == 2 ? "" : " (Influence 85+: his two best)") });
		::Contacts.Debug.log("Trained Eye: " + _c.Name + " read " + read + " recruits in " + _town.getName() + " (" + n + " each)");
	}

	// For the hiring screen: what a tried-out recruit's talents show, once a contact has read him.
	function hireData( _bro )
	{
		if (_bro == null || !_bro.isTryoutDone() || !_bro.getFlags().has("ContactsKnownTalents"))
			return null;
		local talents = _bro.getTalents();
		local ret = [];
		foreach (part in split(_bro.getFlags().get("ContactsKnownTalents"), ","))
		{
			local i = part.tointeger();
			if (i >= 0 && i < this.AttributeNames.len() && i < talents.len() && talents[i] > 0)
				ret.push({ Name = this.AttributeNames[i], Icon = this.AttributeIcons[i], Stars = talents[i] });
		}
		return ret.len() == 0 ? null : ret;
	}
};
