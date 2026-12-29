// Headless test of the town's Contacts screen (mod/mod_contacts/town_screen.nut): what it shows and what its buttons do.
// With "json" as an argument it prints the tables it sends to the UI instead; tests/ui/check_contract.js reads them.
dofile("stubs.nut");
local root = "../../mod/mod_contacts/";
foreach (f in ["config.nut", "pack.nut", "manager.nut", "debug.nut", "contracts.nut", "services.nut", "ui.nut", "life.nut", "battlefield.nut", "stash.nut", "ranks.nut", "chronicle.nut", "voices.nut", "world.nut", "documents.nut", "feuds.nut", "people.nut", "intrigue.nut", "patrons.nut", "polish.nut", "pinnacle.nut", "trade.nut", "rumors.nut", "ledger.nut", "town_screen.nut"])
	dofile(root + f);

local wantsJson = vargv.len() != 0 && vargv[0] == "json";
local errors = [];
::logError = function( _s ) { errors.push(_s); };
local fails = 0;
local function check( _name, _cond )
{
	if (_cond)
		return;
	print("FAIL " + _name + "\n");
	foreach (e in errors)
		print("  logged: " + e + "\n");
	fails++;
}

// ---------------------------------------------------------------- a town, its people and the company's stores
local m = ::Contacts.Manager;
local purse = { Crowns = 2000 };
local stores = [];
local stash = {
	getItems = @() stores,
	remove = function( _item ) { local i = stores.find(_item); if (i != null) stores.remove(i); }
};
::World.Assets.getStash = @() stash;
::World.Assets.getMoney = @() purse.Crowns;
::World.Assets.addMoney <- function( _n ) { purse.Crowns += _n; };
::World.Assets.getName <- @() "Probe Company";
local tile = { getDistanceTo = @(_t) 5 };
local town = { getID = @() 77, getName = @() "Lydersted", getOwner = @() ::World.FactionManager.getFaction(1), getSituations = @() [], getTile = @() tile, isAlive = @() true, getFactions = @() [] };
::World.getEntityByID = @(_id) _id == 77 ? town : null;
::Contacts.Life.getHome = @(_c) _c.HomeID == 77 ? town : null;
local getFaction = ::World.FactionManager.getFaction;
::World.FactionManager.getFaction = function( _id ) {
	local f = getFaction(_id);
	if (f != null)
		f.getUIBannerSmall <- @() "ui/banners/factions/banner_01s.png";
	return f;
};
::World.FactionManager.getFactionsOfType <- @(_t) [];
::World.FactionManager.getFactionOfType <- @(_t) null;
local offers = [];
::World.Contracts <- { getActiveContract = @() null, getOpenContracts = @() offers };
::World.getRoster <- @(_id) { getAll = @() [], getSize = @() 0 };
::Tactical <- { getEntityByID = @(_id) null };
::Contacts.Services.findIntel = @(_c, _t) { Kind = "house", Items = [{}], Crowns = 100 };
::Contacts.People.brosOf = @(_uid) _uid == 1 ? [{ Bro = { getName = @() "Ulrich" }, Kind = "kin" }] : [];
::Contacts.People.onServiceUsed = function( _c, _res ) {};

m.State = m.newState();
local function mk( _name, _arch, _favor, _influence = 60.0, _fid = 1, _home = 77 )
{
	local uid = m.State.NextUID++;
	m.State.Contacts[m.key(uid)] <- { UID = uid, Archetype = _arch, IsExtra = false, FactionID = _fid, HomeID = _home, Name = _name,
		Influence = _influence, InfluenceBase = 50.0, Favor = _favor, Known = true, Traits = [], Cooldowns = {}, CreatedDay = 0, PredecessorUID = -1, Memory = [] };
	return m.getContact(uid);
}
local nextItem = 0;
local function item( _id, _value, _name, _types = 4 )
{
	local iid = "i" + (++nextItem);
	local fl = {};
	local flags = { has = @(_k) _k in fl, get = @(_k) _k in fl ? fl[_k] : null, set = function( _k, _v ) { fl[_k] <- _v; } };
	return { getID = @() _id, getName = @() _name, getValue = @() _value, isItemType = @(_t) (_types & _t) != 0, getIcon = @() "loot/x.png", getFlags = @() flags,
		getInstanceID = @() iid, getTooltip = @() [{ id = 1, type = "title", text = _name }], m = {} };
}

local lord = mk("Duke Espen", "lord", 60.0, 70.0);
local guild = mk("Bjarne the Guildmaster", "guildmaster", 70.0, 40.0, 2);
local elder = mk("Hubert", "elder", 5.0, 30.0, 2);
local taker = mk("Konrad the Thief-taker", "thieftaker", -70.0, 30.0, 2);
local away = mk("Baron Hugo", "lord", 0.0, 50.0, 2, 99);
local hidden = mk("Nobody Yet", "fence", 0.0, 20.0, 2);
hidden.Known = false;
lord.Traits = [{ ID = "learned", Known = true, Param = -1 }, { ID = "greedy", Known = false, Param = -1 }];
m.addLink(lord.UID, guild.UID, 60);
m.addLink(lord.UID, away.UID, -70);
foreach (l in m.State.Links)
	l.Known = true;
m.remember(lord, "You broke the brigands", 12.0);
lord.Want <- { Type = "items", ItemID = "misc.werewolf_pelt", ItemName = "Unusually Large Wolf Pelt", Value = 150, Icon = "loot/x.png", Count = 2, ExpiresDay = 14 };
elder.Want <- { Type = "gift", Crowns = 5000, ExpiresDay = 6 };
taker.Bounty <- { Day = 1, Value = 900, Hunter = "Ragnar", Company = "", Strikes = 1 };
::Contacts.Intrigue.st().Schemes.push({ ID = 3, A = away.UID, B = lord.UID, FuseDay = 7, Warned = false, Abetted = false, Lethal = true, Heard = true });

::Contacts.Chronicle.add({ K = "custom", A = lord.UID, B = guild.UID, T = "Duke Espen made peace with Bjarne the Guildmaster." });
::Contacts.Ranks.table()[::Contacts.Ranks.key(1)] <- { Rank = 2, SponsorUID = lord.UID, Day = 1, BelowSince = -1 };

foreach (x in [item("misc.werewolf_pelt", 150, "Unusually Large Wolf Pelt"), item("misc.werewolf_pelt", 150, "Unusually Large Wolf Pelt"),
	item("misc.golden_chalice", 1000, "Golden Chalice"), item("misc.silverware", 350, "Silverware"), item("misc.silverware", 350, "Silverware"), item("misc.silverware", 350, "Silverware")])
	stores.push(x);
local ledger = item("misc.contacts_document", 0, "Gang Ledger");
ledger.getFlags().set("Contacts.Kind", "ledger");
ledger.getFlags().set("Contacts.AuthorUID", -1);
ledger.getFlags().set("Contacts.Day", 1);
stores.push(ledger);

local screen = ::Contacts.TownScreen;
local function names( _rows ) { return _rows.map(@(_r) _r.Name); }
local function act( _c, _do, _id = 0, _key = "", _all = false ) { return screen.act(town, { UID = _c.UID, Do = _do, ID = _id, Key = _key, All = _all }); }

// ---------------------------------------------------------------- what the UI gets, as JSON (plain data only)
local toJson = null;
toJson = function( _v, _path )
{
	switch (typeof _v)
	{
		case "null": return "null";
		case "bool": return _v ? "true" : "false";
		case "integer":
		case "float": return _v.tostring();
		case "string":
			local out = "";
			foreach (ch in _v)
				out += ch == '"' ? "\\\"" : (ch == '\\' ? "\\\\" : (ch == '\n' ? "\\n" : ch.tochar()));
			return "\"" + out + "\"";
		case "array":
			local out = "";
			foreach (i, x in _v)
				out += (i == 0 ? "" : ",") + toJson(x, _path + "[]");
			return "[" + out + "]";
		case "table":
			local out = "";
			foreach (k, x in _v)
				out += (out == "" ? "" : ",") + "\"" + k + "\":" + toJson(x, _path + "." + k);
			return "{" + out + "}";
	}
	throw "not plain data at " + _path + ": " + (typeof _v);
};

local data = screen.getData(town);
if (wantsJson)
{
	local intro = { Text = "They write a letter.", List = [{ id = 1, icon = "ui/icons/special.png", text = "You now know Hubert" }], Introduced = elder.UID };
	print(toJson({ Screen = data, Details = [screen.getDetail(town, lord.UID), screen.getDetail(town, guild.UID), screen.getDetail(town, elder.UID), screen.getDetail(town, taker.UID)],
		Results = [screen.resultData(intro, town), screen.resultData(act(guild, "sell", 0, screen.getDetail(town, guild.UID).Trade.Rows[0].Key, true), town)] }, "") + "\n");
	return;
}

// ---------------------------------------------------------------- the list
check("everyone known here is listed, nobody else", data.Contacts.len() == 4 && names(data.Contacts).find("Baron Hugo") == null && names(data.Contacts).find("Nobody Yet") == null);
check("someone unmet is only counted", data.Hidden == 1);
check("opens on the one whose wish you can grant", data.Selected == lord.UID && data.Detail != null && data.Detail.UID == lord.UID);
check("opens on the one asked for", screen.getData(town, elder.UID).Selected == elder.UID);
check("someone who isn't here can't be opened", screen.getData(town, away.UID).Selected == lord.UID && screen.getDetail(town, away.UID) == null);
local rows = {};
foreach (r in data.Contacts)
	rows[r.UID] <- r;
check("marks: can grant, can't yet, hunting you", rows[lord.UID].Wants && rows[lord.UID].CanGrant && rows[elder.UID].Wants && !rows[elder.UID].CanGrant && rows[taker.UID].Bounty);
check("the count of ready services matches the page", rows[lord.UID].Ready == data.Detail.Services.filter(@(_i, _s) _s.Available).len());

// ---------------------------------------------------------------- Talk
local d = data.Detail;
check("the wish comes first, with its button", d.Asks[0].Tone == "want" && d.Asks[0].Text.find("Wants 2 Unusually") == 0 && d.Asks[0].Action.Do == "handover" && d.Asks[0].Action.Enabled);
check("a scheme you heard of can be warned about", d.Asks[1].Action.Do == "warn" && d.Asks[1].Action.ID == 3);
check("a gift you can't afford is shown greyed out", (function() { local a = screen.getDetail(town, elder.UID).Asks[0].Action; return a.Do == "gift" && !a.Enabled; })());
check("a warrant has no button", screen.getDetail(town, taker.UID).Asks[0].Action == null && screen.getDetail(town, taker.UID).Asks[0].Tone == "bad");
local seenLocked = false;
local sorted = true;
foreach (s in d.Services)
{
	if (!s.Available)
		seenLocked = true;
	else if (seenLocked)
		sorted = false;
	check("service " + s.ID + " says something", s.Text != "" && s.Tooltip.len() >= 3);
}
check("ready services come first, the rest say why not", sorted && seenLocked);
// Review, 0.22.0: a service that isn't ready still names its price in crowns, and says why only once.
local function tipOf( _c, _id ) { return screen.serviceTooltip(_c, _id, ::Contacts.Services.getStatus(_c, _id, town), town).map(@(_l) _l.text).reduce(@(_a, _b) _a + "\n" + _b); }
elder.Influence = 5.0;
check("a locked Pardon names its crowns", tipOf(elder, "Pardon").find("Costs 300 crowns") != null);
check("locked Intel names its range", tipOf(elder, "Intel").find("Costs 100 to 300 crowns") != null);
elder.Influence = 30.0;
local rankTip = tipOf(lord, "Rank");
check("a locked rank names the rank's own fee", ::Contacts.Services.getStatus(lord, "Rank", town).Available || rankTip.find("crowns") != null);
check("a lord's Intel line doesn't say what he knows today", screen.effectText(lord, "Intel", { Target = { Kind = "court" } }) == screen.effectText(lord, "Intel", { Target = { Kind = "house" } }));
foreach (id in ::Contacts.Config.ServiceOrder)
	check("effect line for " + id, screen.effectText(lord, id, { Target = null }) != "");

// ---------------------------------------------------------------- Trade
local g = screen.getDetail(town, guild.UID).Trade.Rows;
local silver = g.filter(@(_i, _r) _r.Name == "Silverware")[0];
check("a stack sells and gives one or all", silver.Count == 3 && silver.SellAll.Crowns == 3 * silver.SellOne.Crowns && silver.GiveAll.Favor >= silver.GiveOne.Favor);
local cup = g.filter(@(_i, _r) _r.Name == "Golden Chalice")[0];
check("a single item has no 'all'", cup.SellAll == null && cup.GiveAll == null);
check("what the lord asked for is set aside, and said so", d.Trade.Rows.filter(@(_i, _r) _r.Name.find("Pelt") != null).len() == 0 && d.Trade.Notes.len() >= 1);
local paper = screen.getDetail(town, taker.UID).Trade.Rows[0];
check("papers have one button of their own", paper.Special != null && paper.SellOne == null && paper.GiveOne == null);

local before = purse.Crowns;
local res = act(guild, "sell", 0, silver.Key, false);
check("sell one: pays the price on the button", purse.Crowns - before == silver.SellOne.Crowns && res.List.len() >= 2 && stores.len() == 6);
act(guild, "sell", 0, silver.Key, true);
check("sell all: the rest of the stack goes", purse.Crowns - before == 3 * silver.SellOne.Crowns && stores.len() == 4);
before = purse.Crowns;
res = act(guild, "sell", 0, silver.Key, true);
check("sold out: nothing happens, and it says so", purse.Crowns == before && res.List.len() == 0 && res.Text.find("no longer") != null);
res = act(guild, "special", 0, cup.Key);
check("the wrong button for the goods does nothing", stores.len() == 4 && res.List.len() == 0);
local favor = guild.Favor;
act(guild, "give", 0, cup.Key);
check("a gift leaves the stores", stores.len() == 3 && guild.Favor >= favor);
check("the screen knows the goods changed hands", screen.resultData(act(taker, "special", 0, paper.Key), town).Taken);
check("and that a service moves none", !screen.resultData(act(lord, "service", "Introduction"), town).Taken);
check("the ledger is handed over", stores.find(ledger) == null);

// ---------------------------------------------------------------- the other buttons
favor = lord.Favor;
res = act(lord, "handover");
check("handing over grants the wish", !::Contacts.Life.hasWant(lord) && lord.Favor > favor && stores.len() == 0);
res = act(lord, "handover");
check("handing over twice is refused", res.Text.find("Not enough") != null);
res = act(lord, "warn", 3);
check("warning works once", res.List.len() >= 1 && act(lord, "warn", 3).Text.find("too late") != null);
res = act(elder, "gift");
check("a purse you don't have isn't given", ::Contacts.Life.hasWant(elder) && res.List.len() == 0);
purse.Crowns = 6000;
act(elder, "gift");
check("a purse you have is", !::Contacts.Life.hasWant(elder) && purse.Crowns == 1000);
res = act(lord, "service", "Introduction");
check("a service that can't be done says why", res.Text.find("can't help you") != null);
res = act(away, "service", "Work");
check("nobody who isn't here can be asked", res.Text == "They are gone.");
res = act(lord, "nonsense");
check("an unknown button is caught and logged", res.Text.find("went wrong") != null && errors.len() == 1);
errors.clear();

// ---------------------------------------------------------------- the strip at the bottom
local made = { getID = @() 12, getHome = @() town, getOrigin = @() town };
offers.push(made);
check("a new offer here can be heard right away", screen.resultData({ Text = "", List = [], ContractID = 12 }, town).Contract == 12);
::World.Contracts.getActiveContract = @() made;
check("not while a contract is running", screen.resultData({ Text = "", List = [], ContractID = 12 }, town).Contract == null);
check("someone new who lives here can be spoken to", screen.resultData({ Text = "", List = [], Introduced = elder.UID }, town).Met.UID == elder.UID);
check("someone new elsewhere can't", screen.resultData({ Text = "", List = [], Introduced = away.UID }, town).Met == null);
check("a line without an icon is fine", screen.resultData({ Text = "", List = [{ id = 1, text = "x" }] }, town).List[0].Icon == null);
check("an empty town still makes a screen", (function() { foreach (c in m.State.Contacts) c.Known = false; local e = screen.getData(town); return e.Contacts.len() == 0 && e.Selected == -1 && e.Detail == null; })());
toJson(data, "");   // throws if anything but plain data would go to the UI

foreach (e in errors)
	check("no errors logged: " + e, false);
print(fails == 0 ? "ALL PASS (town screen)\n" : fails + " FAILED (town screen)\n");
