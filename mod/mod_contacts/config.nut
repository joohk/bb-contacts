// Tuning and definitions. Numbers come from PRD decisions D1-D27 (§10); M2-only defaults are marked.

::Contacts.Config <- {
	FavorMin = -100.0,
	FavorMax = 100.0,
	InfluenceMin = 0.0,
	InfluenceMax = 100.0,
	InfluenceNoise = 10,                // M2 default: +/- around the archetype base
	StandingFactionWeight = 0.5,        // R3.2: Standing = Favor + w * (relation - 50)
	FavorDriftThreshold = 20.0,         // P-1: Favor beyond +/-20 decays toward +/-20
	FavorDriftPerDay = 0.1,
	InfluenceDriftPerDay = 0.2,         // P-1: Influence drifts toward the archetype base
	InfluenceRecoverShare = 0.05,       // review balance: below it, a contact recovers 5% of the gap a day (at least the drift)
	InfluenceHoldDays = 30,             // D34: a contact you helped keeps their gain this long before drifting down
	HeirPositiveShare = 0.5,            // D17
	HeirNegativeShare = 1.0,            // D17: grudges carry in full
	ExtraSmallSettlementChance = 50,    // P-3: small settlements, % chance of one extra
	ScholarWorldCap = 3,                // P-3
	NobleTitleInfluenceBonus = { Duke = 20, Count = 10, Baron = 0 }, // M2 default
	VanillaRosterSize = { NobleHouse = 4, Settlement = 3, CityState = 4 },

	// P-1 contract deltas (patron Favor / patron Influence / target Influence), scaled by difficulty.
	ContractDeltas = {
		success = { Favor = 10.0,  Influence = 4.0,  TargetInfluence = -4.0 },
		poor    = { Favor = 4.0,   Influence = 1.0,  TargetInfluence = -1.0 },
		fail    = { Favor = -15.0, Influence = -2.0, TargetInfluence = 2.0 },
		cancel  = { Favor = -10.0, Influence = 0.0,  TargetInfluence = 0.0 }
	},
	DifficultyMult = { easy = 0.75, medium = 1.0, hard = 1.5 },  // vanilla DifficultyMult < 0.9 / 0.9-1.1 / > 1.1
	SuccessShareForFull = 0.8,          // >= 80% of the vanilla success relation counts as success, less is "poor"
	CancelReason = "Broke a contract",  // vanilla contract.cancel() reason; failures use other reasons

	// Patron pick (R4.1). M3 defaults.
	PatronFamilyMult = 4.0,             // contract type is in the archetype's families
	PatronBaseCap = 1,                  // open contracts per patron...
	PatronBonusCapStanding = 40.0,      // ...+1 at this Standing (R3.3)

	// D15 ripple and F6 link scores (-100 enemy ... +100 ally).
	RippleShare = 0.5,
	RippleMinLinkScore = 20,            // |score| >= 20 counts as friend/ally or rival/enemy
	LinkScores = { HouseKin = 70, CityStateKin = 60, Council = 30, FortStaff = 50, LiegeTie = 40, TradePartner = 30, HouseRival = -40, HouseEnemy = -60, FenceVsCouncil = -40,
	               LocalTie = 25, FenceVsThieftaker = -60, KinRival = -40, CouncilRival = -30 },   // v5: every town extra knows someone in power; fence and thief-taker are enemies
	// Discovery: these are met by walking into their town; the rest need an introduction or their contract.
	PublicArchetypes = ["lord", "elder", "vizier", "castellan", "prior", "guildmaster", "drillmaster"],
	TradePartnersPerTown = 2
};

// R4.1: contract types each archetype prefers to give (vanilla contract IDs without "contract.").
::Contacts.ContractFamilies <- {
	lord        = ["patrol", "escort_envoy", "raze_attached_location", "siege_fortification", "decisive_battle", "hold_chokepoint",
	               "intercept_raiding_parties", "conquer_holy_site", "defend_holy_site", "break_greenskin_siege", "last_stand",
	               "confront_warlord", "barbarian_king", "free_greenskin_prisoners", "marauding_greenskins", "privateering"],
	elder       = ["defend_settlement_bandits", "defend_settlement_greenskins", "roaming_beasts", "drive_away_bandits",
	               "drive_away_barbarians", "drive_away_nomads", "deliver_item", "escort_caravan", "investigate_cemetery",
	               "destroy_goblin_camp", "destroy_orc_camp"],
	vizier      = ["conquer_holy_site_southern", "defend_holy_site_southern", "slave_uprising", "roaming_beasts_desert",
	               "hunting_sandgolems", "hunting_serpents", "escort_caravan", "deliver_item", "privateering"],
	castellan   = ["defend_settlement_bandits", "defend_settlement_greenskins", "intercept_raiding_parties", "hold_chokepoint",
	               "patrol", "last_stand", "break_greenskin_siege", "destroy_orc_camp", "destroy_goblin_camp"],
	guildmaster = ["escort_caravan", "deliver_item", "return_item", "obtain_item"],
	fence       = ["raid_caravan", "obtain_item", "privateering", "return_item"],
	prior       = ["investigate_cemetery", "root_out_undead", "hunting_hexen", "hunting_alps"],
	huntmaster  = ["hunting_webknechts", "hunting_unholds", "hunting_schrats", "hunting_lindwurms", "hunting_alps",
	               "hunting_serpents", "hunting_sandgolems", "big_game_hunt", "roaming_beasts", "roaming_beasts_desert"],
	drillmaster = ["defend_settlement_bandits", "defend_settlement_greenskins", "patrol", "hold_chokepoint",
	               "drive_away_bandits", "drive_away_barbarians", "drive_away_nomads"],
	thieftaker  = ["intercept_raiding_parties", "return_item", "drive_away_bandits", "destroy_goblin_camp"],
	scholar     = ["discover_location", "find_artifact", "restore_location"],
	herbalist   = ["hunting_hexen", "hunting_alps", "hunting_webknechts", "roaming_beasts"]
};

// D21: 12 archetypes. Roster characters take lord / elder / vizier; extras use the other nine.
// BaseInfluence: roster figures start powerful; extras start small and grow with your help (D34).
::Contacts.Archetypes <- {
	lord        = { Name = "Lord",          Title = null,               BaseInfluence = 55, IsRoster = true },
	elder       = { Name = "Village Elder", Title = null,               BaseInfluence = 35, IsRoster = true },
	vizier      = { Name = "Vizier",        Title = null,               BaseInfluence = 55, IsRoster = true },
	castellan   = { Name = "Castellan",     Title = "the Castellan",    BaseInfluence = 30, IsRoster = false },
	guildmaster = { Name = "Guildmaster",   Title = "the Guildmaster",  BaseInfluence = 28, IsRoster = false },
	fence       = { Name = "Fence",         Title = "the Fence",        BaseInfluence = 22, IsRoster = false },
	prior       = { Name = "Prior",         Title = "the Prior",        BaseInfluence = 25, IsRoster = false },
	huntmaster  = { Name = "Huntmaster",    Title = "the Huntmaster",   BaseInfluence = 18, IsRoster = false },
	drillmaster = { Name = "Drillmaster",   Title = "the Drillmaster",  BaseInfluence = 22, IsRoster = false },
	thieftaker  = { Name = "Thief-taker",   Title = "the Thief-taker",  BaseInfluence = 20, IsRoster = false },
	scholar     = { Name = "Scholar",       Title = "the Scholar",      BaseInfluence = 22, IsRoster = false },
	herbalist   = { Name = "Herbalist",     Title = "the Herbalist",    BaseInfluence = 15, IsRoster = false }   // R1.7: was "Wise Woman"; vanilla has no female bodies
};

::Contacts.SpawnHelpers <- {
	function isForestOrCold( _s )
	{
		local t = _s.getTile().Type;
		return t == ::Const.World.TerrainType.Forest || t == ::Const.World.TerrainType.LeaveForest
			|| t == ::Const.World.TerrainType.AutumnForest || t == ::Const.World.TerrainType.SnowyForest
			|| t == ::Const.World.TerrainType.Tundra || t == ::Const.World.TerrainType.Snow;
	}

	function isCityState( _s )
	{
		return ::isKindOf(_s, "city_state");
	}
};

// P-3 spawn weights for extras (keys are archetype IDs only). Return 0 when it can't appear here.
::Contacts.ExtraSpawnWeights <- {
	castellan = function( _s )
	{
		return _s.isMilitary() ? 5 : 0;
	},
	drillmaster = function( _s )
	{
		local w = 1;
		if (_s.hasAttachedLocation("attached_location.militia_trainingcamp")) w += 3;
		if (_s.hasBuilding("building.training_hall")) w += 2;
		if (_s.isMilitary()) w += 2;
		return w;
	},
	guildmaster = function( _s )
	{
		if (_s.getSize() < 2 || !_s.hasBuilding("building.marketplace"))
			return 0;
		local bonus = 0;
		foreach (id in ["attached_location.harbor", "attached_location.workshop", "attached_location.blast_furnace",
			"attached_location.ore_smelters", "attached_location.silk_farm", "attached_location.winery", "attached_location.dye_maker"])
		{
			if (_s.hasAttachedLocation(id)) bonus += 2;
		}
		return 1 + ::Math.min(4, bonus);
	},
	fence = function( _s )
	{
		if (_s.isMilitary())
			return 0;
		local w = 1;
		if (_s.isCoastal() || _s.hasBuilding("building.port")) w += 3;
		if (_s.hasBuilding("building.tavern")) w += 1;
		return w;
	},
	prior = function( _s )
	{
		return _s.hasBuilding("building.temple") ? 4 : 0;
	},
	huntmaster = function( _s )
	{
		local w = 1;
		if (_s.hasAttachedLocation("attached_location.hunters_cabin") || _s.hasAttachedLocation("attached_location.trapper")) w += 3;
		if (_s.hasBuilding("building.taxidermist") || _s.hasBuilding("building.taxidermist_oriental")) w += 2;
		if (::Contacts.SpawnHelpers.isForestOrCold(_s)) w += 1;
		return w;
	},
	thieftaker = function( _s )
	{
		return (_s.getSize() >= 3 && !_s.isMilitary()) ? 2 : 0;
	},
	scholar = function( _s )
	{
		return (_s.getSize() >= 3 || ::Contacts.SpawnHelpers.isCityState(_s)) ? 2 : 0;
	},
	herbalist = function( _s )
	{
		if (_s.isMilitary())
			return 0;
		local w = 1;
		if (_s.hasAttachedLocation("attached_location.herbalists_grove")) w += 3;
		if (_s.hasAttachedLocation("attached_location.mushroom_grove")) w += 2;
		if (_s.getTile().Type == ::Const.World.TerrainType.Swamp) w += 2;
		return w;
	}
};

// Trait groups, after Star Traders: Frontiers. Effects are read by later milestones;
// M2 uses FactionWeightMult (Standing) and InfluenceLossMult.
::Contacts.Traits <- {
	hates_house  = { Name = "Hates House",  Group = "Grudge",      Desc = "A quarter more grateful when your work hurts the house they hate" },
	gambler      = { Name = "Gambler",      Group = "Disposition", Desc = "Pays 15% more, riskier work (15% harder)", PayMult = 1.15, DifficultyMult = 1.15 },
	impatient    = { Name = "Impatient",    Group = "Disposition", Desc = "Pays 20% more, 20% shorter deadlines", PayMult = 1.2, TimeoutMult = 0.8 },
	greedy       = { Name = "Greedy",       Group = "Disposition", Desc = "Services cost 20% more", ServiceCostMult = 1.2 },
	generous     = { Name = "Generous",     Group = "Disposition", Desc = "Pays 10% more, 10% longer deadlines", PayMult = 1.1, TimeoutMult = 1.1 },
	dishonest    = { Name = "Dishonest",    Group = "Disposition", Desc = "Pays 15% less", PayMult = 0.85 },
	vindictive   = { Name = "Vindictive",   Group = "Disposition", Desc = "Twice as likely to send hunters and to scheme; extra grateful when you hurt their enemies" },
	hardliner    = { Name = "Hardliner",    Group = "Political",   Desc = "Weighs faction standing 30% more", FactionWeightMult = 1.3 },
	influential  = { Name = "Influential",  Group = "Political",   Desc = "Services need 20% less Influence; pays 15% more", PayMult = 1.15, ServiceInfluenceMult = 0.8 },
	respected    = { Name = "Respected",    Group = "Political",   Desc = "Influence losses halved; harder to scheme against", InfluenceLossMult = 0.5 },
	turncoat     = { Name = "Turncoat",     Group = "Political",   Desc = "Weighs faction standing 50% less", FactionWeightMult = 0.5 },
	old_soldier  = { Name = "Old Soldier",  Group = "Background",  Desc = "Knows soldiers", RecruitPool = ["retired_soldier", "militia", "sellsword"] },
	underworld   = { Name = "Underworld",   Group = "Background",  Desc = "Knows thieves", RecruitPool = ["thief", "gambler", "killer_on_the_run"] },
	pious        = { Name = "Pious",        Group = "Background",  Desc = "Knows the devout", RecruitPool = ["monk", "flagellant", "witchhunter"] },
	woodsman     = { Name = "Woodsman",     Group = "Background",  Desc = "Knows hunters", RecruitPool = ["hunter", "poacher", "lumberjack"] },
	learned      = { Name = "Learned",      Group = "Background",  Desc = "Knows scholars", RecruitPool = ["historian", "apprentice", "minstrel"] }
};

// P-2 service tuning (F5). Requirements are Standing and Influence minimums; costs are paid in Favor (no ripple).
::Contacts.Config.Services <- {
	Discount     = { Name = "Patronage",    Verb = "Ask for their patronage",        Standing = 20.0, Influence = 20.0, FavorCost = 6.0,  CooldownDays = 10, Days = 7 },
	Recruits     = { Name = "Recruits",     Verb = "Ask them to send you recruits",  Standing = 25.0, Influence = 35.0, FavorCost = 8.0,  CooldownDays = 14, Days = 5, Count = 2, RecruitsMult = 1.15 },
	Intel        = { Name = "Intel",        Verb = "Buy what they know",             Standing = 0.0,  Influence = 15.0, FavorCost = 3.0,  CooldownDays = 5, CrownsMin = 100, CrownsMax = 300 },   // what and how far: per Intel kind below
	Introduction = { Name = "Introduction", Verb = "Ask for an introduction",        Standing = 30.0, Influence = 40.0, FavorCost = 10.0, CooldownDays = 14, StartFavorShare = 0.25, StartFavorMax = 20.0 },
	// 0.6 "Ask for work": choose your patron instead of luck. Costs no Favor (they want the job done).
	Work         = { Name = "Work",         Verb = "Ask them for work",              Standing = 30.0, Influence = 0.0,  FavorCost = 0.0,  CooldownDays = 14 },
	// M4 Pardon (PRD F5 P1): they settle someone's grudge against you (a kinsman, ally or friend of theirs).
	Pardon       = { Name = "Pardon",       Verb = "Ask them to settle a grudge",    Standing = 40.0, Influence = 45.0, FavorCost = 12.0, CooldownDays = 20, Crowns = 300, SettledFavor = -10.0 }
};
::Contacts.Config.SouthElderRecruits <- ["daytaler_southern", "shepherd_southern", "caravan_hand_southern", "peddler_southern"];
::Contacts.Config.ServiceOrder <- ["Work", "Discount", "Recruits", "Intel", "Introduction", "Pardon"];

// P-2 per-archetype service profiles. Discount: settlement modifier multipliers. Recruits: background IDs
// (without "_background"). Intel: what they know about (see ::Contacts.IntelKinds) or null.
::Contacts.ServiceProfiles <- {
	// Percentages are "about": the effect scales with the patron's Influence (0.75 + Influence/200; sweep 4).
	lord        = { Discount = { BuyPriceMult = 0.9 },                              Recruits = ["squire", "bastard", "adventurous_noble", "retired_soldier"], Intel = "house"      ,  DiscountText = "merchants give about 10 percent off what you buy" },
	elder       = { Discount = { FoodPriceMult = 0.7 },                             Recruits = ["farmhand", "militia", "daytaler", "shepherd"],              Intel = "country",        DiscountText = "food costs about 30 percent less" },
	vizier      = { Discount = { BuyPriceMult = 0.9 },                              Recruits = ["gladiator", "manhunter", "nomad", "caravan_hand_southern"], Intel = "nomads",       DiscountText = "merchants give about 10 percent off what you buy" },
	castellan   = { Discount = { RarityMult = 1.15, BuyPriceMult = 0.95 },          Recruits = ["retired_soldier", "militia", "sellsword", "squire"],        Intel = "war"       ,   DiscountText = "better stock and about 5 percent off what you buy" },
	guildmaster = { Discount = { BuyPriceMult = 0.85 },                             Recruits = ["caravan_hand", "peddler", "messenger", "mason"],            Intel = "trade"     ,   DiscountText = "merchants give about 15 percent off what you buy" },
	fence       = { Discount = { SellPriceMult = 1.15 },                            Recruits = ["thief", "gambler", "killer_on_the_run", "ratcatcher"],      Intel = "dark"   ,      DiscountText = "merchants pay about 15 percent more for what you sell" },
	prior       = { Discount = { MedicalPriceMult = 0.75 },                         Recruits = ["monk", "flagellant", "witchhunter"],                        Intel = "faith" ,       DiscountText = "medicine costs about 25 percent less" },
	huntmaster  = { Discount = { BeastPartsPriceMult = 1.2 },                       Recruits = ["hunter", "poacher", "beast_hunter", "houndmaster", "lumberjack"], Intel = "scout" ,  DiscountText = "beast trophies sell for about 20 percent more" },
	drillmaster = { Discount = { RecruitsMult = 1.25 },                             Recruits = ["militia", "retired_soldier", "sellsword", "brawler"],       Intel = "recruits",           DiscountText = "more recruits come to town" },
	thieftaker  = { Discount = { SellPriceMult = 1.1 },                             Recruits = ["sellsword", "brawler", "hedge_knight"],                     Intel = "dark"   ,      DiscountText = "merchants pay about 10 percent more for what you sell" },
	scholar     = { Discount = null,                                                Recruits = ["historian", "apprentice", "minstrel"],                      Intel = "legendary",    DiscountText = null },
	herbalist   = { Discount = { MedicalPriceMult = 0.8, MedicalRarityMult = 1.25 }, Recruits = ["vagabond", "shepherd", "cultist"],                         Intel = "healing",       DiscountText = "more medicine in stock, and about 20 percent cheaper" }
};

// Intel kinds (decided 2026-12-10: Intel was camp locations for almost everyone). Camps stay with the scouts: the
// huntmaster (any camp or lair), lords and viziers (human hideouts near their lands, else court news) and the
// scholar (a legendary place). Everyone else trades in news: what is happening in the towns around, from the
// town situations of their line. Up to Max items a use, within Radius tiles; places you haven't found, news not
// told in the last NewsDays. News reaches 100 tiles, most of the 140-wide map ("increase the range"). Factions are ::Const.FactionType keys. The wiki's Services page has this table.
::Contacts.IntelKinds <- {
	scout     = { Places = ["Beasts", "Orcs", "Goblins", "Undead", "Zombies", "RF_Draugr"], Radius = 40, Max = 3, Text = "camps and lairs you haven't found",
	              Say = "%s unrolls a trapper's map. \"My people see what passes through the wilds.\"" },
	house     = { Places = ["Bandits", "Barbarians"], Radius = 25, Max = 3, Fallback = "court", Text = "brigand and barbarian hideouts near their lands",
	              Say = "%s lowers their voice. \"These are the hideouts that trouble our lands. Clear them, and we'd both be glad.\"" },
	nomads    = { Places = ["OrientalBandits"], Radius = 25, Max = 3, Fallback = "court", Text = "nomad hideouts near their lands",
	              Say = "%s lowers their voice. \"The desert hides those who raid our caravans. Here is where they lie.\"" },
	legendary = { Places = null, UniqueOnly = true, Radius = 60, Max = 1, Text = "a legendary place",
	              Say = "%s lowers their voice. \"Few people know it's there.\"" },
	court     = { News = ["arena_tournament", "archery_contest", "bread_and_games", "preparing_feast", "ceremonial_season", "local_holiday"],
	              Radius = 100, Max = 3, Text = "court news: tourneys, feasts and holidays", Say = "%s passes on what the courts are talking about." },
	trade     = { News = ["well_supplied", "warehouse_burned_down", "rich_veins", "full_nets", "good_harvest", "short_on_food", "draught", "seasonal_fair",
	                      "collectors", "safe_roads", "ambushed_trade_routes", "mine_cavein", "lost_at_sea", "snow_storms", "sand_storm"],
	              Radius = 100, Max = 3, Text = "trade news: where goods are cheap or scarce", Say = "%s shares the latest from their trading partners." },
	recruits  = { News = ["arena_tournament", "archery_contest", "mustering_troops", "disbanded_troops", "refugees", "high_spirits", "besieged", "raided", "greenskins"],
	              Radius = 100, Max = 3, Text = "news of fighters: tourneys, contests, men looking for work and where blades are wanted", Say = "%s tells you where the fighting men are gathering." },   // the rare ones alone left drillmasters with nothing (in-game run, day 28)
	war       = { News = ["besieged", "raided", "greenskins", "mustering_troops", "disbanded_troops", "refugees", "conquered", "rebuilding_effort"],
	              Radius = 100, Max = 3, Text = "war news: sieges, raids and troops on the move", Say = "%s passes on what the garrisons report." },
	country   = { News = ["good_harvest", "short_on_food", "draught", "sickness", "refugees", "abducted_children", "disappearing_villagers",
	                      "unhold_attacks", "terrified_villagers", "full_nets", "snow_storms"],
	              Radius = 100, Max = 3, Text = "country news: harvests, shortages and trouble in the villages", Say = "%s tells you what the villages are saying." },
	faith     = { News = ["ceremonial_season", "cultist_procession", "witch_burnings", "local_holiday", "sickness", "terrifying_nightmares"],
	              Radius = 100, Max = 3, Text = "news of the faithful: rites, processions and the sick", Say = "%s shares what the temples have heard." },
	healing   = { News = ["sickness", "draught", "hunting_season", "terrifying_nightmares", "good_harvest", "collectors"],
	              Radius = 100, Max = 3, Text = "news of the sick and the wilds", Say = "%s tells you what their patients and gatherers bring in." },
	dark      = { News = ["warehouse_burned_down", "public_executions", "collectors", "ambushed_trade_routes", "raided", "slave_revolt", "safe_roads"],
	              Radius = 100, Max = 3, Text = "news from the back rooms: fires, hangings and roads", Say = "%s tells you what the back rooms are saying." }
};
::Contacts.Config.IntelNewsDays <- 20;   // the same town's news isn't sold to you again this soon

// R1.7: extras dress for their role (bodies are the male councilman / vizier). Item script names under
// scripts/items/armor/ and scripts/items/helmets/; null means bare-headed so the face shows.
::Contacts.Outfits <- {
	castellan   = { North = { Body = ["noble_mail_armor", "heraldic_mail", "mail_hauberk"], Head = [null, null, "mail_coif"] },
	                South = { Body = ["oriental/southern_mail_shirt"], Head = ["oriental/southern_helmet_with_coif"] } },
	drillmaster = { North = { Body = ["gambeson", "padded_surcoat", "basic_mail_shirt"], Head = [null, "aketon_cap", "nasal_helmet"] },
	                South = { Body = ["oriental/padded_vest", "oriental/southern_mail_shirt"], Head = ["oriental/nomad_leather_cap", "oriental/southern_head_wrap"] } },
	guildmaster = { North = { Body = ["noble_tunic", "thick_tunic"], Head = [null, "feathered_hat"] },
	                South = { Body = ["oriental/thick_nomad_robe"], Head = ["oriental/southern_head_wrap"] } },
	fence       = { North = { Body = ["thick_dark_tunic", "ragged_dark_surcoat", "leather_tunic"], Head = [null, "dark_cowl", "hood"] },
	                South = { Body = ["oriental/leather_nomad_robe"], Head = ["oriental/leather_head_wrap", "oriental/assassin_head_wrap"] } },
	prior       = { North = { Body = ["monk_robe"], Head = [null, null, "hood"] },
	                South = { Body = ["oriental/thick_nomad_robe", "oriental/nomad_robe"], Head = ["oriental/southern_head_wrap"] } },
	huntmaster  = { North = { Body = ["leather_tunic", "padded_leather", "blotched_gambeson"], Head = ["hunters_hat", "hood", null] },
	                South = { Body = ["oriental/stitched_nomad_armor"], Head = ["oriental/nomad_head_wrap"] } },
	thieftaker  = { North = { Body = ["reinforced_leather_tunic", "padded_leather", "leather_scale_armor"], Head = [null, "open_leather_cap", "full_leather_cap"] },
	                South = { Body = ["oriental/stitched_nomad_armor", "oriental/leather_nomad_robe"], Head = ["oriental/nomad_head_wrap", "oriental/nomad_leather_cap"] } },
	scholar     = { North = { Body = ["wizard_robe", "linen_tunic"], Head = [null, null, "feathered_hat"] },
	                South = { Body = ["oriental/thick_nomad_robe"], Head = ["oriental/engineer_hat", "oriental/southern_head_wrap"] } },
	herbalist   = { North = { Body = ["thick_tunic", "wanderers_coat", "apron"], Head = [null, "straw_hat", "hood"] },
	                South = { Body = ["oriental/thick_nomad_robe", "oriental/nomad_robe"], Head = ["oriental/southern_head_wrap", "oriental/leather_head_wrap", null] } }
};

// Icons (vanilla and Reforged art, paths checked against the game's file listing).
::Contacts.Icons <- {
	Archetypes = {
		lord        = "ui/backgrounds/background_06.png",   // crown and sword
		elder       = "ui/backgrounds/background_44.png",   // shepherd's crook
		vizier      = "ui/perk_groups/rf_noble.png",        // Reforged: figure on a throne
		castellan   = "ui/backgrounds/background_33.png",   // great helm
		guildmaster = "ui/backgrounds/background_19.png",   // scales
		fence       = "ui/backgrounds/background_11.png",   // mask
		prior       = "ui/backgrounds/background_13.png",   // praying hands
		huntmaster  = "ui/backgrounds/background_22.png",   // deer head
		drillmaster = "ui/backgrounds/background_35.png",   // militia gambeson
		thieftaker  = "ui/backgrounds/background_62.png",   // bound hands (manhunter)
		scholar     = "ui/backgrounds/background_47.png",   // book and quill
		herbalist   = "ui/backgrounds/background_70.png"    // plague-doctor mask (ringed like the others)
	},
	// Same icons as the situations they create, so the service matches what then shows in town.
	Services = {
		Discount     = "ui/settlement_status/settlement_effect_28.png",
		Recruits     = "ui/settlement_status/settlement_effect_35.png",
		Intel        = "ui/icons/vision.png",
		Introduction = "ui/backgrounds/background_46.png",  // messenger: a letter of introduction
		Work         = "ui/icons/contract_scroll.png",
		Pardon       = "ui/icons/relations.png"
	},
	// Vanilla mood masks (angry ... euphoric), the faces brothers show for their mood.
	Want = "ui/icons/special.png",
	Influence = "ui/icons/asset_business_reputation.png",
	Bounty = "ui/icons/warning.png",
	Moods = ["ui/icons/mood_01.png", "ui/icons/mood_02.png", "ui/icons/mood_03.png", "ui/icons/mood_04.png", "ui/icons/mood_05.png", "ui/icons/mood_06.png", "ui/icons/mood_07.png"],
	Links = { ally = "ui/icons/mood_07.png", friend = "ui/icons/mood_06.png", neutral = "ui/icons/mood_04.png", rival = "ui/icons/mood_02.png", enemy = "ui/icons/mood_01.png" },
	Traits = {
		greedy      = "ui/traits/trait_icon_06.png",
		impatient   = "ui/traits/trait_icon_46.png",
		turncoat    = "ui/traits/trait_icon_35.png",
		dishonest   = "ui/traits/trait_icon_60.png",
		vindictive  = "ui/traits/trait_icon_77.png",
		hardliner   = "ui/traits/trait_icon_31.png",
		respected   = "ui/traits/trait_icon_37.png",
		hates_house = "ui/traits/trait_icon_45.png",
		gambler     = "ui/backgrounds/background_20.png",
		generous    = "ui/backgrounds/background_18.png",
		influential = "ui/perk_groups/rf_leadership.png",
		old_soldier = "ui/backgrounds/background_24.png",
		underworld  = "ui/backgrounds/background_11.png",
		pious       = "ui/backgrounds/background_13.png",
		woodsman    = "ui/backgrounds/background_22.png",
		learned     = "ui/backgrounds/background_47.png"
	},
	TraitDefault = "ui/icons/scroll_01.png"
};

// "Ask for work": faction deck actions that create contracts, and the contract type each creates (from vanilla 1.5.2.3).
// Only these are run, so other faction actions (caravans, patrols) never fire from a request.
::Contacts.ContractActions <- {
	barbarian_king_action = "barbarian_king",
	big_game_hunt_action = "big_game_hunt",
	break_siege_action = "break_greenskin_siege",
	confront_warlord_action = "confront_warlord",
	conquer_holy_site_action = "conquer_holy_site_southern",
	decisive_battle_action = "decisive_battle",
	defend_holy_site_action = "defend_holy_site_southern",
	defend_settlements_bandits_action = "defend_settlement_bandits",
	defend_settlements_greenskins_action = "defend_settlement_greenskins",
	destroy_goblin_camp_action = "destroy_goblin_camp",
	destroy_orc_camp_action = "destroy_orc_camp",
	discover_location_action = "discover_location",
	drive_away_bandits_action = "drive_away_bandits",
	drive_away_barbarians_action = "drive_away_barbarians",
	drive_away_nomads_action = "drive_away_nomads",
	escort_caravan_action = "escort_caravan",
	escort_envoy_action = "escort_envoy",
	find_artifact_action = "find_artifact",
	free_greenskin_prisoners_action = "free_greenskin_prisoners",
	hold_chokepoint_action = "hold_chokepoint",
	hunting_alps_action = "hunting_alps",
	hunting_hexen_action = "hunting_hexen",
	hunting_lindwurms_action = "hunting_lindwurms",
	hunting_sand_golems_action = "hunting_sandgolems",   // vanilla's contract type is contract.hunting_sandgolems
	hunting_schrats_action = "hunting_schrats",
	hunting_serpents_action = "hunting_serpents",
	hunting_unholds_action = "hunting_unholds",
	hunting_webknechts_action = "hunting_webknechts",
	intercept_raiding_parties_action = "intercept_raiding_parties",
	investigate_cemetery_action = "investigate_cemetery",
	item_delivery_action = "deliver_item",
	last_stand_action = "last_stand",
	marauding_greenskins_action = "marauding_greenskins",
	obtain_item_action = "obtain_item",
	patrol_action = "patrol",
	privateering_action = "privateering",
	raid_caravan_action = "raid_caravan",
	raze_attached_location_action = "raze_attached_location",
	restore_location_action = "restore_location",
	return_item_action = "return_item",
	roaming_beasts_action = "roaming_beasts",
	roaming_beasts_desert_action = "roaming_beasts_desert",
	root_out_undead_action = "root_out_undead",
	siege_fortification_action = "siege_fortification",
	slave_uprising_action = "slave_uprising"
};

// ---------------------------------------------------------------- M4 pass 1: a living cast (PRD F7, F8; review "Wants", "succession that fires")
::Contacts.Config.Life <- {
	// Wants : known contacts sometimes ask for something, with a deadline.
	WantChancePerDay = 3,        // percent per known contact without a want, per day
	WantMaxActive = 8,           // world-wide cap on wants of people you know, so wants stay special (6 until sweep 3)
	WantDays = [10, 20],
	WantReward = { Favor = 15.0, Influence = 4.0 },
	GiftCrowns = [200, 600],     // scaled by the contact's Influence
	ClearRadius = 15,            // tiles from their home for "clear this camp"

	// Deaths (R1.5 succession now happens in play). Only house nobles, councilmen and viziers die; heirs follow D17.
	RaidDeathChance = 15,        // percent per raid of the town
	RaidedByUsFavor = -15.0,      // Hardened: the company raided a place of theirs
	DefenseFailDeathChance = 30, // percent: the patron of a failed town defense
	OldAgeFromDay = 150,
	OldAgeChancePerDay = 0.05,   // percent per roster contact per day

	// Grudges and hunters (F8, R8.1). Favor drift stops at -25 for grudges (was -20, which never met R8.1).
	GrudgeDriftFloor = -25.0,
	RepeatSituationMult = 0.25,   // a situation renewed while the town still has it moves Influence by a quarter (raids excepted)
	HunterFavor = -25.0,
	HunterMinInfluence = 10.0,
	HunterChancePerDay = 1.5,    // percent; x2 for Vindictive
	HunterWarningDays = [3, 5],
	HunterCooldownDays = 30,
	HunterMaxActive = 1,         // world-wide: one price on your head at a time...
	HunterGapDays = 10,          // ...and at least this many days between hunter attacks
	HunterStrength = [90, 120]   // vanilla event resources, scaled by reputation like vanilla's own ambushes
};

// F7: town situations shift the Influence of the contacts living there (applied when the situation starts).
::Contacts.SituationInfluence <- {
	["situation.ambushed_trade_routes"] = { guildmaster = -5, fence = 5, elder = -2, thieftaker = 2 },
	["situation.safe_roads"]            = { guildmaster = 3, fence = -3, thieftaker = 2 },
	["situation.well_supplied"]         = { guildmaster = 3, elder = 1 },
	["situation.short_on_food"]         = { elder = -3, herbalist = 2 },
	["situation.draught"]               = { elder = -3, herbalist = 2 },
	["situation.good_harvest"]          = { elder = 3 },
	["situation.sickness"]              = { prior = 3, herbalist = 4, elder = -2 },
	["situation.greenskins"]            = { castellan = 4, drillmaster = 3, elder = -3, lord = 2 },
	["situation.raided"]                = { castellan = 3, drillmaster = 3, elder = -4, guildmaster = -3 },
	["situation.besieged"]              = { castellan = 5, drillmaster = 3, elder = -3 },
	["situation.mustering_troops"]      = { drillmaster = 4, castellan = 2, lord = 2 },
	["situation.disbanded_troops"]      = { drillmaster = -2, fence = 2 },
	["situation.witch_burnings"]        = { prior = 3, herbalist = -5 },
	["situation.cultist_procession"]    = { prior = -3 },
	["situation.public_executions"]     = { thieftaker = 3, fence = -3 },
	["situation.seasonal_fair"]         = { guildmaster = 2, fence = 1 },
	["situation.local_holiday"]         = { elder = 2 },
	["situation.refugees"]              = { elder = -2, prior = 2 },
	["situation.hunting_season"]        = { huntmaster = 4 },
	["situation.unhold_attacks"]        = { huntmaster = 3, elder = -2 },
	["situation.terrifying_nightmares"] = { prior = 2, herbalist = 2 },
	["situation.warehouse_burned_down"] = { guildmaster = -4, fence = 2 },
	["situation.rich_veins"]            = { guildmaster = 3 },
	["situation.mine_cavein"]           = { guildmaster = -3 },
	["situation.full_nets"]             = { elder = 2 },
	["situation.lost_at_sea"]           = { elder = -2, guildmaster = -2 }
};

// ---------------------------------------------------------------- M4 pass 2, slice 2a: the battlefield (council #1, #2, #3, #15, #19)
// Party stamps (council PB): which faction actions spawn whose people. Kind -> owner archetypes in order of preference,
// looked up among the contacts living where the party starts (lords and viziers: anywhere in their faction).
::Contacts.PartyKinds <- {
	send_caravan_action = "caravan", send_supplies_action = "supplies", send_ship_action = "ship", receive_ship_action = "ship",
	defend_militia_action = "militia", send_peasants_action = "peasants", send_refugees_action = "peasants",
	patrol_roads_action = "patrol", patrol_area_action = "patrol", defend_military_action = "garrison", defend_citystate_action = "garrison",
	send_military_army_action = "army", send_military_holysite_action = "army", send_citystate_army_action = "army",
	send_citystate_holysite_action = "army", move_troops_action = "troops"
};
::Contacts.PartyOwners <- {
	caravan  = ["guildmaster", "elder", "vizier"],
	supplies = ["guildmaster", "castellan", "elder", "vizier"],
	ship     = ["guildmaster", "elder", "vizier"],
	militia  = ["drillmaster", "elder", "vizier"],
	peasants = ["elder", "prior"],
	patrol   = ["castellan", "drillmaster", "lord", "vizier"],
	garrison = ["castellan", "drillmaster", "lord", "vizier"],
	army     = ["lord", "castellan", "vizier"],
	troops   = ["castellan", "lord", "vizier"]
};
::Contacts.PartyNouns <- { caravan = "caravan", supplies = "supply train", ship = "ship", militia = "militia", peasants = "people",
	patrol = "men", garrison = "men", army = "army", troops = "men" };

::Contacts.Config.Battle <- {
	KillFavor = 3.0,            // killing a named owner's men: -3 Favor, -1 more per kill (cap below), spreads to their links
	KillFavorPerKill = 1.0,
	KillFavorCap = 12.0,
	DestroyedInfluence = -3.0,  // their party wiped out
	BesideFavor = 4.0,          // fought beside their men and they lived
	SavedCaravanFavor = 6.0,
	DefenseRadius = 6,          // tiles: a win this close to a town counts as defending it
	DefenseFavor = 3.0,
	DefenseInfluence = 2.0,
	DefenseArchetypes = ["castellan", "drillmaster", "elder", "lord", "vizier", "guildmaster"],
	WildFactions = ["Bandits", "Orcs", "Goblins", "Undead", "Zombies", "RF_Draugr", "Beasts", "Barbarians", "OrientalBandits"],   // RF_Draugr: Reforged's barrowkin
	// D86 troubles: beat what a town's hardship is about, near it, and the whole town is grateful.
	TroubleRadius = 10,         // tiles from the town
	TroubleFavor = 2.0,         // every contact there you know
	TroubleInfluence = 2.0,     // the people the hardship was hurting get some sway back
	TroubleCooldownDays = 5,    // once per town in this many days
	TroubleCut = 0.5,           // the hardship's remaining days shrink to this share
	TroubleSituations = {       // situation -> the factions it's about ("*" any enemy, "raider" whoever raided the town)
		["situation.greenskins"] = ["Orcs", "Goblins"],
		["situation.ambushed_trade_routes"] = ["Bandits", "OrientalBandits", "Barbarians"],
		["situation.unhold_attacks"] = ["Beasts"],
		["situation.disappearing_villagers"] = ["Beasts"],
		["situation.terrified_villagers"] = ["Undead", "Zombies", "RF_Draugr"],   // vanilla raises it for undead raids only (sweep 4)
		["situation.terrifying_nightmares"] = ["Beasts"],
		["situation.abducted_children"] = ["Beasts", "Undead", "Zombies", "RF_Draugr"],
		["situation.raided"] = ["raider"],
		["situation.besieged"] = ["*"]
	},
	TroubleCrises = { Greenskins = ["Orcs", "Goblins"], Undead = ["Undead", "Zombies", "RF_Draugr"] },   // in a crisis every town counts
	TroubleWords = {            // what the company struck back at (bug sweep 2: "struck back at raided")
		["situation.greenskins"] = "the greenskins",
		["situation.ambushed_trade_routes"] = "the road ambushers",
		["situation.unhold_attacks"] = "the unholds",
		["situation.disappearing_villagers"] = "whatever took the villagers",
		["situation.terrified_villagers"] = "the dead that terrified the villagers",
		["situation.terrifying_nightmares"] = "whatever haunted their nights",
		["situation.abducted_children"] = "whatever took the children",
		["situation.raided"] = "the raiders",
		["situation.besieged"] = "the besiegers"
	},
	// D86 trade wars: caravans destroyed or saved by the company.
	TradeRadius = 15,           // tiles from the battle
	RaidFenceFavor = 3.0,       // fences will move the goods
	RaidFenceInfluence = 1.0,
	RaidGuildFavor = -2.0,      // guildmasters (besides the caravan's owner) and thief-takers mind
	RaidLawFavor = -2.0,
	SaveGuildFavor = 2.0,       // the reverse when you save one
	SaveFenceFavor = -1.0,
	FeudBattlePush = 10.0,      // destroying a feud side's men helps the other side; fighting beside them helps them
	LostPartyInfluence = -2.0,  // their party lost to anyone but the company (off-screen, or beside it in its battle)
	LostCaravanAmbushDays = 4,  // a caravan lost that way puts Ambushed Trade Routes on its home town this long
	WorldShiftShare = 0.25,     // council PA: world-driven Influence moves the base this much...
	WorldShiftRange = 12.0,     // ...within this range of the archetype base (review balance: was 25, which let a guildmaster's usual level sink to 3)...
	WorldShiftCap = 10.0,       // ...and the usual level moves at most this much per contact per 30 days
	WritFavorPerParty = 3.0,
	WritFavorCap = 15.0
};

// Council #15: only contacts with real power send hunters (amends D38); others hold the grudge.
::Contacts.Config.Life.HunterArchetypes <- ["lord", "vizier", "castellan", "guildmaster", "fence", "thieftaker"];
::Contacts.Config.Life.HunterAnyoneInfluence <- 50.0;

// Writ (PRD F5, P1): a lord's or vizier's commission against the house's enemies.
::Contacts.Config.Services.Writ <- { Name = "Writ", Verb = "Ask for a writ against the house's enemies", Standing = 40.0, Influence = 40.0,
	FavorCost = 10.0, CooldownDays = 20, CrownsMin = 300, CrownsMax = 600, Days = 14, Archetypes = ["lord", "vizier"] };
::Contacts.Config.ServiceOrder.push("Writ");
::Contacts.Icons.Services.Writ <- "ui/icons/contract_scroll.png";

// ---------------------------------------------------------------- M4 pass 2, slice 2b: the stash (council #5, #6, #13, #14)
// Item taste categories (vanilla item IDs, checked against the 1.5.2.3 item scripts).
::Contacts.ItemTastes <- {
	trophies  = ["misc.werewolf_pelt", "misc.unhold_hide", "misc.unhold_heart", "misc.unhold_bones", "misc.frost_unhold_fur", "misc.ghoul_teeth",
	             "misc.ghoul_horn", "misc.ghoul_brain", "misc.hyena_fur", "misc.serpent_skin", "misc.lindwurm_scales", "misc.lindwurm_blood",
	             "misc.lindwurm_bones", "misc.spider_silk", "misc.adrenaline_gland", "misc.glistening_scales", "misc.kraken_horn_plate",
	             "misc.kraken_tentacle", "misc.sabertooth", "misc.valuable_furs"],
	reagents  = ["misc.poison_gland", "misc.acidic_saliva", "misc.mysterious_herbs", "misc.witch_hair", "misc.petrified_scream", "misc.third_eye",
	             "misc.glowing_resin", "misc.heart_of_the_forest", "misc.ancient_wood", "misc.sulfurous_rock", "misc.parched_skin", "misc.vampire_dust"],
	relics    = ["misc.golden_chalice", "misc.silver_bowl", "misc.marble_bust", "misc.jeweled_crown", "misc.ornate_tome", "misc.ancient_amber"],
	tomes     = ["misc.ornate_tome", "misc.goblin_carved_ivory_iconographs", "misc.ancient_amber", "misc.soul_splinter", "misc.rainbow_scale",
	             "misc.third_eye", "misc.glittering_rock"],
	valuables = ["misc.gemstones", "misc.white_pearls", "misc.growth_pearls", "misc.jade_broche", "misc.signet_ring", "misc.jeweled_crown",
	             "misc.golden_chalice", "misc.silverware", "misc.looted_valuables", "misc.ancient_gold_coins", "misc.goblin_minted_coins",
	             "misc.lindwurm_hoard", "misc.deformed_valuables", "misc.webbed_valuables", "misc.bead_necklace", "misc.silver_bowl"],
	vice      = ["misc.happy_powder", "misc.bone_figurines", "misc.goblin_carved_ivory_iconographs"]
	// "named" (named weapons, armor and shields) and "heraldry" (house shields and armor) are recognised by item type and flags.
};

// Who loves (x2), likes (x1.25) or refuses (-2 Favor, item kept) what. Archetype or trait matches.
::Contacts.TasteRules <- [
	{ Archetypes = ["huntmaster"], Traits = ["woodsman"], Loves = ["trophies"] },
	{ Archetypes = ["prior"], Traits = ["pious"], Loves = ["relics"], Refuses = ["vice", "reagents"] },
	{ Archetypes = ["scholar"], Traits = ["learned"], Loves = ["relics", "tomes"] },
	{ Archetypes = ["herbalist"], Loves = ["reagents"] },
	{ Archetypes = ["castellan", "drillmaster"], Traits = ["old_soldier"], Loves = ["named"] },
	{ Traits = ["greedy"], Loves = ["valuables"] },
	{ Archetypes = ["lord", "vizier", "guildmaster", "fence"], Likes = ["valuables", "named"] },
	{ Traits = ["underworld"], Likes = ["vice", "valuables"] }
];

// Intel (decided 2026-12-10): the treasures, ingredients and trade goods taken in a battle are intel on whoever
// dropped them; weapons, armor, tools and consumables are not. Each kind of contact takes intel on certain enemies
// only, and selling or giving it to them also raises their Influence (Trade.intelPoints). Factions are
// ::Const.FactionType keys; the wiki's Gifts, Loot and Items page has this table.
::Contacts.IntelItemTypes <- ["Loot", "Crafting", "TradeGood"];
::Contacts.IntelOrder <- ["brigands", "nomads", "barbarians", "greenskins", "undead", "beasts", "soldiers", "caravans", "legendary"];
::Contacts.IntelSources <- {
	brigands   = { Text = "brigands",               Factions = ["Bandits"],                        Takers = ["thieftaker", "fence", "guildmaster", "elder"] },
	nomads     = { Text = "nomads",                 Factions = ["OrientalBandits"],                Takers = ["vizier", "thieftaker", "guildmaster"] },
	barbarians = { Text = "barbarians",             Factions = ["Barbarians"],                     Takers = ["lord", "castellan", "thieftaker"] },
	greenskins = { Text = "greenskins",             Factions = ["Orcs", "Goblins"],                Takers = ["lord", "castellan"] },
	undead     = { Text = "the dead",               Factions = ["Undead", "Zombies", "RF_Draugr"], Takers = ["prior", "scholar"] },
	beasts     = { Text = "beasts",                 Factions = ["Beasts"],                         Takers = ["huntmaster", "herbalist", "elder"] },
	soldiers   = { Text = "a house's soldiers",     Factions = ["NobleHouse", "OrientalCityState"], Takers = ["lord", "vizier"], OtherHouse = true },   // never their own house's
	caravans   = { Text = "caravans and townsfolk", Factions = ["Settlement", "TradingCompany"],   Takers = ["fence"] },
	legendary  = { Text = "a legendary place",      Factions = [],                                 Takers = ["scholar"] }   // any loot from a legendary location
};

// Council #6 "Bring me...": item wants by archetype (item script under scripts/items/, count).
::Contacts.ItemWants <- {
	huntmaster  = [["misc/werewolf_pelt_item", 2], ["misc/unhold_hide_item", 1], ["misc/serpent_skin_item", 3], ["misc/hyena_fur_item", 2], ["misc/spider_silk_item", 3]],
	herbalist   = [["misc/poison_gland_item", 3], ["misc/witch_hair_item", 1], ["misc/spider_silk_item", 2], ["misc/mysterious_herbs_item", 2]],
	prior       = [["misc/vampire_dust_item", 1], ["loot/golden_chalice_item", 1]],
	castellan   = [["loot/goblin_rank_insignia_item", 2]],
	scholar     = [["loot/ornate_tome_item", 1], ["loot/ancient_amber_item", 1], ["loot/goblin_carved_ivory_iconographs_item", 1]],
	guildmaster = [["loot/silverware_item", 2], ["loot/valuable_furs_item", 1]],
	fence       = [["loot/looted_valuables_item", 2], ["loot/gemstones_item", 1]],
	thieftaker  = [["loot/signet_ring_item", 1]]
};

// Supply and beast wants started by town situations (ignore the world-wide want cap).
::Contacts.SituationWants <- {
	["situation.short_on_food"]          = { Archetypes = ["elder"], Type = "food", Count = [4, 8], Days = [8, 12] },
	["situation.draught"]                = { Archetypes = ["elder"], Type = "food", Count = [4, 8], Days = [8, 12] },
	["situation.sickness"]               = { Archetypes = ["prior", "herbalist"], Type = "medicine", Count = [15, 30], Days = [8, 14] },
	["situation.besieged"]               = { Archetypes = ["castellan"], Type = "armor_parts", Count = [20, 40], Days = [8, 14] },
	["situation.greenskins"]             = { Archetypes = ["castellan"], Type = "armor_parts", Count = [20, 40], Days = [8, 14] },
	["situation.unhold_attacks"]         = { Archetypes = ["huntmaster"], Type = "items", Item = "misc/unhold_hide_item", Count = [1, 1], Days = [12, 20] },
	["situation.disappearing_villagers"] = { Archetypes = ["huntmaster", "prior"], Type = "items", Item = "misc/ghoul_teeth_item", Count = [2, 3], Days = [12, 20] }
};

::Contacts.Config.Stash <- {
	GiftValuePerFavor = 250.0,   // Favor = clamp(Value / 250 x mult, 1, 8)
	GiftMin = 1.0,
	GiftMax = 8.0,
	LoveMult = 2.0,
	LikeMult = 1.25,
	NeutralMult = 0.75,
	RefuseFavor = -2.0,
	GiftCeiling = 40.0,          // gifts never lift Favor above +40: deeds make allies
	GiftRepeatDays = 7,          // a second gift within 7 days counts x0.5, a third x0.25
	ShowOffValue = 1500,         // a loved gift worth this much: +2 Influence
	FreeIntelDays = 10,          // a loved gift's free intel at most this often per contact (decided after bug sweep 2)
	ItemWantCrownShare = 0.5,    // item wants also pay 50% of the items' value
	SupplyInfluence = 2.0,       // supply wants: +2 Influence and faction relation +2.5
	SupplyRelation = 2.5,
	HeraldrySoldFavor = -2.0,    // sold in the house's own town: per item, at most -6 a day
	HeraldrySoldDailyCap = -6.0,
	HeraldryRivalFavor = 1.0,    // sold where a lord hates that house: per item, at most +4 a week
	HeraldryRivalWeeklyCap = 4.0,
	TradePerInfluence = 600,     // patronage trade: +1 Influence per 600 crowns...
	TradeInfluenceCap = 4.0      // ...at most +4 per patronage
};

// ---------------------------------------------------------------- M4 pass 2, slice 2c: ranks and news
// Standing ladders (P-4, D25). Standing is with the sponsor; Relation is the faction's relation with you.
::Contacts.Config.Ranks <- {
	Noble = [
		{ Name = "Hired Blades",      Standing = 20.0, Relation = 50.0, Fee = 500,  Favor = 5.0,  Pay = 0.05 },
		{ Name = "Retained Company",  Standing = 40.0, Relation = 60.0, Fee = 1500, Favor = 10.0, Pay = 0.10 },
		{ Name = "Sworn Company",     Standing = 60.0, Relation = 70.0, Fee = 3000, Favor = 15.0, Pay = 0.15, LordOnly = true },
		{ Name = "Household Company", Standing = 80.0, Relation = 80.0, Fee = 6000, Favor = 20.0, Pay = 0.20, LordOnly = true }
	],
	CityState = [
		{ Name = "Contracted Company", Standing = 20.0, Relation = 50.0, Fee = 500,  Favor = 5.0,  Pay = 0.05 },
		{ Name = "Licensed Company",  Standing = 40.0, Relation = 60.0, Fee = 1500, Favor = 10.0, Pay = 0.10 },
		{ Name = "Vizier's Blades",   Standing = 60.0, Relation = 70.0, Fee = 3000, Favor = 15.0, Pay = 0.15, LordOnly = true },
		{ Name = "Gilded Company",    Standing = 80.0, Relation = 80.0, Fee = 6000, Favor = 20.0, Pay = 0.20, LordOnly = true }
	],
	FullSponsors = ["lord", "vizier"],   // every rank
	LowSponsors = ["castellan"],         // ranks 1-2
	LoseDays = 7,                        // relation below the rank's minimum this long: one rank down
	SituationDays = 2,                   // the rank's town situation lasts this long and is refreshed daily
	NobleRecruits = ["squire", "bastard", "adventurous_noble"],
	SouthRecruits = ["gladiator", "assassin_southern"],
	CityBuyPriceMult = 0.95,             // city-state rank 2+
	CityRarityMult = 1.2,                // city-state rank 4
	FailReasons = ["Failed", "Company broke", "Wandered off", "Lost an important battle"]   // noble rank 4 halves these
};
::Contacts.Config.Services.Rank <- { Name = "Rank", Verb = "Ask for a rank in their service", Standing = 20.0, Influence = 30.0,
	FavorCost = 5.0, CooldownDays = 7, Archetypes = ["lord", "vizier", "castellan"] };
::Contacts.Config.ServiceOrder.insert(1, "Rank");   // after Work: rare, and worth a button
::Contacts.Icons.Services.Rank <- "ui/icons/level.png";

// ---------------------------------------------------------------- M5
::Contacts.Config.Services.BlackMarket <- { Name = "Back Room", Verb = "Ask to see the back room", Standing = 30.0, Influence = 30.0,
	FavorCost = 10.0, CooldownDays = 15, Crowns = 200, Days = 5, Archetypes = ["fence"] };
::Contacts.Config.ServiceOrder.push("BlackMarket");
// R4.7 contact-exclusive work (council #18 P3 topic): a better-paid job only this contact offers, with more at stake.
::Contacts.Config.Services.PrivateJob <- { Name = "Private Job", Verb = "Ask for a private job", Standing = 45.0, Influence = 40.0,
	FavorCost = 0.0, CooldownDays = 30, PayMult = 1.25, SuccessMult = 1.5, FailMult = 2.0, ExtraDays = 3,
	Archetypes = ["lord", "vizier", "guildmaster", "fence", "thieftaker", "castellan"] };
::Contacts.Config.ServiceOrder.insert(1, "PrivateJob");
::Contacts.Icons.Services.PrivateJob <- "ui/icons/contract_scroll.png";
::Contacts.Icons.Services.BlackMarket <- "ui/settlement_status/settlement_effect_46.png";
