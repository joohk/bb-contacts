::logInfo <- function(s) { /* print(s + "\n"); */ };
::logError <- function(s) { print("ERR " + s + "\n"); };
::Math <- { min = function(a,b){return a<b?a:b;}, max = function(a,b){return a>b?a:b;},
  minf = function(a,b){return a<b?a:b;}, maxf = function(a,b){return a>b?a:b;},
  rand = function(a,b){ return a + (::rand() % (b - a + 1)); } };
::Const <- { Strings = { Relations = ["Hostile","Threatening","Unfriendly","Cold","Neutral","Neutral","Open","Friendly","Very Friendly","Allied"] },
  FactionType = { NobleHouse = 1, Settlement = 2, OrientalCityState = 3, Orcs = 7, Goblins = 8, Beasts = 9, Bandits = 10, OrientalBandits = 11, Barbarians = 12, Undead = 13, Zombies = 14 },
  World = { Assets = { RelationCivilianContractSuccess = 10.0, RelationNobleContractSuccess = 5.0 }, TerrainType = {} } };
local factions = { [1] = { t = 1, r = 50.0 }, [2] = { t = 2, r = 70.0 }, [7] = { t = 7, r = 0.0 }, [9] = { t = 9, r = 0.0 } };
::World <- { getTime = function() { return { Days = 1 }; },
  FactionManager = { getFaction = function(id) { if (!(id in factions)) return null; local f = factions[id];
    return { getPlayerRelation = function() { return f.r; }, getType = function() { return f.t; }, getID = function() { return id; }, getName = function() { return "House " + id; } }; } } };
::Contacts <- { LogPrefix = "[C] ", safeCall = function(w, f) { try { f(); } catch (e) { ::logError(w + ": " + e); } } };
// Extra stubs for ui.nut / newer manager code.
::Const.UI <- { Color = { PositiveValue = "#0f0", NegativeValue = "#f00", PositiveEventValue = "#0f0", NegativeEventValue = "#f00" } };
::logWarning <- function(s) { print("WARN " + s + "\n"); };
// Slice 2b: item types and an empty stash.
::Const.Items <- { ItemType = { Loot = 1, Crafting = 2, Misc = 4, Legendary = 8, Named = 16, Shield = 64, MeleeWeapon = 1024, Weapon = 2048,
	Armor = 8192, Usable = 131072, Supply = 262144, Food = 524288, TradeGood = 1048576, Quest = 2097152 } };   // vanilla's values
::World.Assets <- { getStash = function() { return { getItems = function() { return []; } }; }, getMedicine = function() { return 0; }, getArmorParts = function() { return 0; }, getMoney = function() { return 1000; } };
// Slice 2c: getName/getBanner on factions, game time.
::World.getEntityByID <- function(id) { return null; };
if (!("MSU" in getroottable())) ::MSU <- { isNull = function(o) { return o == null; } };
// Pass 3a: vanilla news (letters) and settlement lookups.
::World.Statistics <- { m = { News = [] },
  createNews = function() { return { t = {}, set = function(k, v) { this.t[k] <- v; }, get = function(k) { return this.t[k]; }, has = function(k) { return k in this.t; } }; },
  addNews = function(_type, _n) { _n.Type <- _type; this.m.News.push(_n); },
  hasNews = function(_type) { foreach (n in this.m.News) if (n.Type == _type) return true; return false; } };
::World.FactionManager.isAllied <- function(a, b) { return a == b; };
::World.EntityManager <- { getSettlements = function() { return []; }, getLocations = function() { return []; } };
::Time <- { scheduleEvent = function(a, b, c, d) {}, getVirtualTimeF = function() { return 0.0; }, getRealTimeF = function() { return 0.0; } };
::TimeUnit <- { Real = 0, Virtual = 1 };
// D86: crises.
::Const.World.GreaterEvilPhase <- { NotSet = 0, Warning = 1, Live = 2 };
::Const.World.GreaterEvilType <- { Random = 0, CivilWar = 1, Greenskins = 2, Undead = 3, HolyWar = 4, None = 255 };
::World.FactionManager.getGreaterEvilPhase <- function() { return ::Const.World.GreaterEvilPhase.NotSet; };
::World.FactionManager.getGreaterEvilType <- function() { return ::Const.World.GreaterEvilType.None; };
// D88 tavern rumors: compass words, the company roster, the paid-rumor intros.
::Const.Strings.Direction8 <- ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"];
::Const.Strings.PayTavernRumorsIntro <- ["The patrons nod approvingly."];
// Intel (2026-12-10): vanilla's location types and distance words.
::Const.World.LocationType <- { None = 0, Settlement = 1, AttachedLocation = 2, Lair = 4, Mobile = 8, Passive = 16, Inactive = 32, Unique = 64, Exploration = 128 };
::Const.Strings.Distance <- ["close by", "not far", "some way", "a long way", "far", "far away"];
::World.getPlayerRoster <- function() { return { getAll = function() { return []; } }; };
