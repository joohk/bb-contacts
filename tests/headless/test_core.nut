// Headless tests for contact logic (run: tools/test_headless.sh). Uses the official Squirrel 3.2 interpreter with
// small stubs for the game API (stubs.nut). Covers what is hard to reach in game at 1-4 fps.
dofile("stubs.nut");
local root = "../../mod/mod_contacts/";
foreach (f in ["config.nut", "pack.nut", "manager.nut", "debug.nut", "contracts.nut", "services.nut", "ui.nut", "life.nut", "battlefield.nut", "stash.nut", "ranks.nut", "chronicle.nut", "voices.nut", "world.nut", "documents.nut", "feuds.nut", "people.nut", "intrigue.nut", "patrons.nut", "polish.nut", "pinnacle.nut", "trade.nut", "rumors.nut"])
	dofile(root + f);

local fails = 0;
local function check( _name, _cond )
{
	if (!_cond)
	{
		print("FAIL " + _name + "\n");
		fails++;
	}
}

local m = ::Contacts.Manager;
local function mk( _fid, _arch = "lord" )
{
	local uid = m.State.NextUID++;
	m.State.Contacts[m.key(uid)] <- { UID = uid, Archetype = _arch, IsExtra = false, FactionID = _fid, HomeID = -1, Name = "C" + uid,
		Influence = 50.0, InfluenceBase = 50.0, Favor = 0.0, Known = true, Traits = [], Cooldowns = {}, CreatedDay = 0, PredecessorUID = -1 };
	return m.getContact(uid);
}

// --- ripple, standing, labels (from the robustness review's scratch test)
m.State = m.newState();
foreach (fid in [1, 1, 2, 2])
	mk(fid);
m.addLink(1, 2, 70);
m.addLink(1, 3, -60);
m.addFavor(1, 10.0, "test", true);
check("patron +10", m.getContact(1).Favor == 10.0);
// D33: ripple = 50% x |score| / 100 -> ally 70: +3.5, enemy -60: -3.0
check("ally ripple +3.5", m.getContact(2).Favor == 3.5);
check("enemy ripple -3", m.getContact(3).Favor == -3.0);
check("unlinked untouched", m.getContact(4).Favor == 0.0);
check("standing faction 2", m.getStanding(m.getContact(3)) == -3.0 + 0.5 * 20.0);
// Sweep 5: a hidden Hardliner or Turncoat doesn't show through Standing; a known one does.
m.getContact(3).Traits = [{ ID = "turncoat", Known = false, Param = -1 }];
check("sweep 5: hidden turncoat leaves Standing alone", m.getStanding(m.getContact(3)) == -3.0 + 0.5 * 20.0);
m.getContact(3).Traits = [{ ID = "turncoat", Known = true, Param = -1 }];
check("sweep 5: known turncoat halves the weight", m.getStanding(m.getContact(3)) == -3.0 + 0.25 * 20.0);
m.getContact(3).Traits = [];
check("label", m.getFavorLabel(100.0) == "Allied" && m.getFavorLabel(-100.0) == "Hostile");

// --- outcome classification
local k = ::Contacts.Contracts;
local fake = { getFaction = function() { return 2; } };
check("cancel", k.classify(fake, true, { Total = -10.0, Reasons = ["Broke a contract"] }) == "cancel");
check("fail", k.classify(fake, true, { Total = -20.0, Reasons = ["Failed"] }) == "fail");
check("civ success", k.classify(fake, false, { Total = 10.0, Reasons = ["x"] }) == "success");
check("civ poor", k.classify(fake, false, { Total = 5.0, Reasons = ["x"] }) == "poor");

// --- report collection: every Favor change while Report is set, ripple included
m.Report = [];
m.addFavor(1, 4.0, "report", true);
check("report collects patron + 2 ripples", m.Report.len() == 3);
m.Report = null;

// --- memory ring buffer and ripple memories
local c1 = m.getContact(1);
for (local i = 0; i < 8; i++)
	m.remember(c1, "deed " + i, 1.0);
check("memory capped at 5", c1.Memory.len() == 5 && c1.Memory[0].Text == "deed 3" && c1.Memory[4].Text == "deed 7");
m.addFavor(1, 10.0, "big", true);
local c2 = m.getContact(2);
check("ripple >= 2 is remembered", ("Memory" in c2) && c2.Memory.len() >= 1 && c2.Memory.top().Text.find("helped his") != null);

// --- D34 Influence: gains shrink near the top, peak tracked, help remembered for the drift hold
local c3 = m.getContact(3);
c3.Influence = 60.0;
m.addInfluence(3, 4.0, "test");
check("gain at 60 halves (+2)", c3.Influence == 62.0);
check("peak tracked", c3.InfluencePeak == 62.0);
check("last helped day set", ("LastHelpedDay" in c3) && c3.LastHelpedDay == 1);
m.addInfluence(3, -2.0, "loss");
check("losses are not shrunk", c3.Influence == 60.0 && c3.InfluencePeak == 62.0);

// --- services config: Work is first, costs no Favor; gates raised
check("work first", ::Contacts.Config.ServiceOrder[0] == "Work" && ::Contacts.Config.Services.Work.FavorCost == 0.0);
check("recruits gate 35", ::Contacts.Config.Services.Recruits.Influence == 35.0);
check("every contract action maps to a contract family somewhere", (function() {
	local fams = {};
	foreach (a, list in ::Contacts.ContractFamilies) foreach (t in list) fams[t] <- true;
	local mapped = 0;
	foreach (act, t in ::Contacts.ContractActions) if (t in fams) mapped++;
	return mapped >= 30;
})());

// --- trait reveal
local c4 = m.getContact(4);
c4.Traits = [{ ID = "greedy", Known = true, Param = -1 }, { ID = "impatient", Known = false, Param = -1 }];
local t = m.revealTrait(c4);
check("reveal the hidden trait", t != null && t.ID == "impatient" && c4.Traits[1].Known);
check("nothing left to reveal", m.revealTrait(c4) == null);
c4.Traits = [{ ID = "greedy", Known = false, Param = -1 }, { ID = "influential", Known = true, Param = -1 }];
check("sweep 4: quoted service costs use known traits only", m.traitMult(c4, "ServiceCostMult", true) == 1.0 && m.traitMult(c4, "ServiceCostMult") == 1.2);
m.revealTraitsFor(c4, "ServiceCostMult", null);
check("sweep 4: paying reveals the hidden trait behind the price", c4.Traits[0].Known && m.traitMult(c4, "ServiceCostMult", true) == 1.2);
c4.Traits = [{ ID = "greedy", Known = true, Param = -1 }, { ID = "impatient", Known = true, Param = -1 }];

// --- normalizeState: no Links invented (v1 detection), renames, unknown IDs dropped
local s = m.newState();
delete s.Links;
s.Version = 1;
s.Contacts["c1"] <- { UID = 1, Archetype = "wisewoman", IsExtra = true, FactionID = 1, HomeID = -1, Name = "W",
	Influence = 20.0, InfluenceBase = 20.0, Favor = 0.0, Known = false, Traits = [{ ID = "nonsense", Known = true, Param = -1 }, { ID = "pious", Known = false, Param = -1 }],
	CreatedDay = 0, PredecessorUID = -1 };
s.Contacts["c2"] <- { UID = 2, Archetype = "astronaut", IsExtra = true, FactionID = 1, HomeID = -1, Name = "X",
	Influence = 20.0, InfluenceBase = 20.0, Favor = 0.0, Known = false, Traits = [], Cooldowns = {}, CreatedDay = 0, PredecessorUID = -1 };
m.State = s;
m.normalizeState();
check("normalize keeps Links missing for v1 migration", !("Links" in m.State));
check("wisewoman -> herbalist", m.State.Contacts["c1"].Archetype == "herbalist");
check("unknown archetype -> elder", m.State.Contacts["c2"].Archetype == "elder");
check("unknown trait dropped", m.State.Contacts["c1"].Traits.len() == 1 && m.State.Contacts["c1"].Traits[0].ID == "pious");
check("cooldowns added", "Cooldowns" in m.State.Contacts["c1"]);

// --- mood masks and icons
local ui = ::Contacts.UI;
check("mood -100", ui.moodIcon(-100.0) == "ui/icons/mood_01.png");
check("mood 0", ui.moodIcon(0.0) == "ui/icons/mood_04.png");
check("mood 40", ui.moodIcon(40.0) == "ui/icons/mood_06.png");
check("mood 100", ui.moodIcon(100.0) == "ui/icons/mood_07.png");
foreach (id, a in ::Contacts.Archetypes)
	check("icon for " + id, ui.archetypeIcon(id) != null);
foreach (id, def in ::Contacts.Traits)
	check("trait icon " + id, ui.traitIcon(id) != null);
foreach (id in ::Contacts.Config.ServiceOrder)
	check("service icon " + id, ui.serviceIcon(id) != null);
check("public archetypes known", ::Contacts.Config.PublicArchetypes.filter(@(_i, _a) !(_a in ::Contacts.Archetypes)).len() == 0);

// --- M4 life: hostility, Pardon target, queued deaths, want text, grudge drift floor
local life = ::Contacts.Life;
m.State = m.newState();
local a = mk(1);   // the would-be peacemaker
local b = mk(1);   // holds the grudge, same faction
local x = mk(2);   // holds a grudge, unrelated
b.Favor = -40.0; b.Influence = 30.0;
x.Favor = -80.0; x.Influence = 30.0;
check("hostile at -40 with influence", life.isHostile(b));
check("not hostile at -20", (function() { b.Favor = -20.0; local r = !life.isHostile(b); b.Favor = -40.0; return r; })());
check("not hostile without influence", (function() { b.Influence = 5.0; local r = !life.isHostile(b); b.Influence = 30.0; return r; })());
check("pardon picks the same-faction grudge, not a stranger's", life.pardonTarget(a) == b);
m.addLink(a.UID, x.UID, 40);
check("pardon prefers the worst linked grudge", life.pardonTarget(a) == x);
life.queueDeath(b.UID, "test");
life.queueDeath(b.UID, "test again");
check("queued deaths are unique", m.State.PendingDeaths.len() == 1);
a.Want <- { Type = "gift", Target = -1, Crowns = 300, ExpiresDay = 10 };
check("gift want text", life.wantText(a) == "would welcome a gift of 300 crowns");
check("days left", life.wantDaysLeft(a) == 9);
check("grudge floor below R8.1 threshold", ::Contacts.Config.Life.GrudgeDriftFloor <= ::Contacts.Config.Life.HunterFavor);
check("pardon is a service", ::Contacts.Config.ServiceOrder.find("Pardon") != null && ::Contacts.UI.serviceIcon("Pardon") != null);
check("situation table keys look like vanilla IDs", (function() { foreach (k, v in ::Contacts.SituationInfluence) if (k.find("situation.") != 0) return false; return true; })());

// --- slice 2a: power gate, world-driven base shift with cap
local g = mk(2, "prior");
g.Favor = -40.0; g.Influence = 30.0;
check("2a power gate: a prior holds a grudge without hunters", !life.isHostile(g) && life.holdsGrudge(g));
g.Influence = 55.0;
check("2a power gate: anyone with Influence 50+ can hire hunters", life.isHostile(g));
local lord = mk(2, "lord");
lord.Favor = -40.0; lord.Influence = 30.0;
check("2a power gate: a lord can hire hunters", life.isHostile(lord));
local s0 = mk(2, "elder");
s0.Influence = 30.0; s0.InfluenceBase = 35.0;
m.addInfluence(s0.UID, -4.0, "town trouble", false);
check("2a world shift moves the base a quarter", s0.InfluenceBase == 35.0 - 1.0 && s0.Influence == 26.0);
for (local i = 0; i < 20; i++)
	m.addInfluence(s0.UID, -3.0, "town trouble", false);
check("review: world changes land in full", s0.Influence == 0.0);
check("review: the usual level moves at most 10 per 30 days", s0.WorldShift.Sum == -10.0 && s0.InfluenceBase == 25.0);
m.addInfluence(s0.UID, 8.0, "good harvest", false);
check("review: a gain after the cap still moves the usual level back", s0.InfluenceBase > 25.0 && s0.WorldShift.Sum > -10.0);
local sp0 = mk(2, "guildmaster");
sp0.Influence = 40.0; sp0.InfluenceBase = 28.0;
m.addInfluence(sp0.UID, -6.0, "paid for a situation", false, false);
check("review: a deliberate spend leaves the usual level alone", sp0.Influence == 34.0 && sp0.InfluenceBase == 28.0);

// --- council bugs: B1 world gains aren't held; B2 reset clears the dialog queue
local w = mk(2);
w.Influence = 30.0;
m.addInfluence(w.UID, 3.0, "town situation", false);
check("B1 world gain raises influence", w.Influence > 30.0);
check("B1 world gain is not held", !("LastHelpedDay" in w));
m.addInfluence(w.UID, 3.0, "contract");
check("B1 player help is held", ("LastHelpedDay" in w));
::Contacts.UI.Queue.push({ Kind = "news", WorldOnly = true, Data = {} });
::Contacts.UI.QueuedHunters["hunt1"] <- true;
m.reset();
check("B2 reset clears the dialog queue", ::Contacts.UI.Queue.len() == 0 && ::Contacts.UI.QueuedHunters.len() == 0);

// --- slice 2b: tastes, gift Favor, the ceiling, repeats, text hygiene, item wants
m.State = m.newState();
local st = ::Contacts.Stash;
local T = ::Const.Items.ItemType;
local function item( _id, _value, _types = 4 )
{
	local fl = {};
	local flags = { has = @(_k) _k in fl, get = @(_k) fl[_k], set = function( _k, _v ) { fl[_k] <- _v; } };
	return { getID = @() _id, getName = @() "Item " + _id, getValue = @() _value, isItemType = @(_t) (_types & _t) != 0, getIcon = @() "x.png", getFlags = @() flags };
}
local hunt = mk(2, "huntmaster");
check("2b huntmaster loves pelts", st.tasteOf(hunt, item("misc.werewolf_pelt", 500)).Level == "love");
check("2b huntmaster is polite about silverware", st.tasteOf(hunt, item("misc.silverware", 350)).Level == "neutral");
local prior = mk(2, "prior");
check("2b prior refuses happy powder", st.tasteOf(prior, item("misc.happy_powder", 400)).Level == "refuse");
check("2b prior loves a chalice", st.tasteOf(prior, item("misc.golden_chalice", 980)).Level == "love");
local pious = mk(2, "elder");
pious.Traits.push({ ID = "pious", Known = false, Param = -1 });
local pt = st.tasteOf(pious, item("misc.golden_chalice", 980));
check("2b a hidden pious trait loves relics, unknown to the player", pt.Level == "love" && !pt.Known && pt.Trait.ID == "pious");
check("2b offer ranking ignores hidden tastes", (pt.Known ? pt.Level : "neutral") == "neutral");
check("2b named gear is a category", st.categoriesOf(item("weapon.named_sword", 3000, T.Named)).find("named") != null);
check("2b neutral gift Favor", st.giftFavor(hunt, item("misc.silverware", 500), { Level = "neutral" }) == 1.5);
check("2b loved gift Favor", st.giftFavor(hunt, item("misc.werewolf_pelt", 500), { Level = "love" }) == 4.0);
check("2b gift Favor is capped at 8", st.giftFavor(hunt, item("misc.witch_hair", 5000), { Level = "love" }) == 8.0);
hunt.Favor = 38.0;
check("2b gifts never lift Favor above 40", st.giftFavor(hunt, item("misc.werewolf_pelt", 500), { Level = "love" }) == 2.0);
hunt.Favor = 45.0;
check("2b gifts above the ceiling earn nothing", st.giftFavor(hunt, item("misc.werewolf_pelt", 500), { Level = "love" }) == 0.0);
hunt.Favor = 0.0;
hunt.GiftDays <- [1];
check("2b a second gift within 7 days counts half", st.giftFavor(hunt, item("misc.werewolf_pelt", 500), { Level = "love" }) == 2.0);
hunt.GiftDays.push(1);
check("2b a third counts a quarter", st.giftFavor(hunt, item("misc.werewolf_pelt", 500), { Level = "love" }) == 1.0);
check("2b food is not a gift", !st.isGiftable(item("supplies.bread", 65, T.Food)));
check("2b plainText strips color", ::Contacts.UI.plainText("[color=#ffffff]Bob[/color] the Bold") == "Bob the Bold");
check("2b plainText keeps link text", ::Contacts.UI.plainText("Ally of [House Gota|Concept.Faction]") == "Ally of House Gota");
check("soak: Reforged's event-actor markup is stripped", ::Contacts.UI.plainText("[116111111108116105112=109111100095114101102111114103101100046069118101110116065099116111114043052055051048049]Berthold of Erlach[/116111111108116105112]") == "Berthold of Erlach");
check("2b plainText leaves plain names alone", ::Contacts.UI.plainText("Lydersted") == "Lydersted");
hunt.Want <- { Type = "items", Target = -1, Crowns = 0, ExpiresDay = 20, Count = 2, ItemID = "misc.werewolf_pelt", ItemName = "Werewolf Pelt", Icon = "x.png", Value = 500 };
check("2b item want text", life.wantText(hunt) == "wants 2 Werewolf Pelts (you have 0)");
check("2b counted mass nouns", ::Contacts.UI.counted(3, "Gossamer") == "3 Gossamer" && ::Contacts.UI.counted(2, "Valuable Furs") == "2 Valuable Furs");
check("2b no hand-over without the items", !st.canHandOver(hunt));
foreach (k, v in ::Contacts.SituationWants)
	check("2b situation want archetypes exist: " + k, v.Archetypes.filter(@(_i, _a) !(_a in ::Contacts.Archetypes)).len() == 0);
foreach (a, list in ::Contacts.ItemWants)
	check("2b item want archetype exists: " + a, a in ::Contacts.Archetypes);

// --- slice 2c: ladder thresholds, sponsors, rank text, voices, chronicle text
m.State = m.newState();
local R = ::Contacts.Ranks;
local lordR = mk(1, "lord");
local cast = mk(1, "castellan");
local elderR = mk(2, "elder");
check("2c a village elder has no ranks to give", "Reason" in R.nextFor(elderR));
local n1 = R.nextFor(lordR);
check("2c a lord offers rank 1 first", ("Rank" in n1) && n1.Rank == 1 && n1.Def.Name == "Hired Blades");
local st1 = { Reason = "", FavorCost = 0.0, Crowns = 0, Target = null };
lordR.Favor = 10.0;
check("2c rank 1 needs Standing 20", !R.checkStatus(lordR, st1) && st1.Reason.find("Standing") != null);
m.State.Ranks <- { f1 = { Rank = 2, SponsorUID = lordR.UID, Day = 1, BelowSince = -1 } };
check("2c rank is read back", R.get(1) == 2);
check("2c a castellan can't grant rank 3", "Reason" in R.nextFor(cast));
check("2c a lord can grant rank 3", ("Rank" in R.nextFor(lordR)) && R.nextFor(lordR).Rank == 3);
check("2c rank text", R.rankText(::World.FactionManager.getFaction(1)).find("Retained Company") == 0);
check("2c perks grow with rank", R.perkLines(::World.FactionManager.getFaction(1), 4).len() > R.perkLines(::World.FactionManager.getFaction(1), 1).len());
check("2c decay halves from rank 3 only", R.decayMult(::World.FactionManager.getFaction(1)) == 1.0);
m.State.Ranks.f1.Rank = 4;
check("2c rank 4 halves contract failures", R.beforeRelation(::World.FactionManager.getFaction(1), -10.0, "Failed to deliver cargo") == -5.0);
check("2c other losses are untouched", R.beforeRelation(::World.FactionManager.getFaction(1), -10.0, "Killed their men") == -10.0);
check("2c voice bands", ::Contacts.Voices.band(-60.0) == 0 && ::Contacts.Voices.band(0.0) == 2 && ::Contacts.Voices.band(60.0) == 4);
foreach (a, lines in ::Contacts.Voices.Lines)
	check("2c voices: 5 bands x 2 for " + a, lines.len() == 5 && lines.filter(@(_i, _b) _b.len() != 2).len() == 0 && (a in ::Contacts.Archetypes));
local voiceless = 0;
foreach (a, _x in ::Contacts.Archetypes) if (!(a in ::Contacts.Voices.Lines)) voiceless++;
check("2c every archetype has a voice", voiceless == 0);
check("2c no percent signs in voices", (function() { foreach (a, l in ::Contacts.Voices.Lines) foreach (b in l) foreach (x in b) if (x.find("%") != null) return false; return true; })());
check("2c greeting", typeof ::Contacts.Voices.greeting(lordR) == "string");
local ch = ::Contacts.Chronicle;
check("2c chronicle death text", ch.text({ K = "death", AN = "Old Hubert", BN = "Young Hubert", T = "died in his sleep", S = -1 }) == "Old Hubert died in his sleep. Young Hubert takes his place.");
check("2c chronicle pardon text", ch.text({ K = "pardon", AN = "A", BN = "B", S = -1 }) == "A talked B out of his grudge against your company.");

// --- 2b stretch: heirloom names, document roles
local H = ::Contacts.Heirlooms;
check("stretch family name, noble", H.familyName({ Name = "Count Erhard von Gota" }) == "The von Gota Family");
check("stretch family name, commoner", H.familyName({ Name = "Ruprecht of Hollowbrook" }) == "Ruprecht's Family");
check("stretch kind word", H.kindWord({ getID = @() "weapon.named_greatsword" }) == "Sword" && H.kindWord({ getID = @() "shield.named_kite" }) == "Shield");
check("stretch kind word from categories", H.kindWord({ getID = @() "weapon.named_billhook", m = { Categories = "Polearm, Two-Handed" } }) == "Polearm");
check("stretch heirloom names in a sentence", H.ref("The von Gota Family Sword") == "the von Gota Family Sword" && H.ref("Ruprecht's Family Axe") == "Ruprecht's Family Axe" && H.ref("Golden Chalice") == "the Golden Chalice");
check("stretch document role text", ::Contacts.Documents.roleText("liege", { getFlags = @() { get = @(_k) "writ" } }) == "As the issuer's liege, he should see this");

// --- pass 3a: feuds (P-5)
m.State = m.newState();
local F = ::Contacts.Feuds;
local la = mk(1, "lord"); local lb = mk(2, "lord"); local lc = mk(2, "lord");
la.HomeID = -1; lb.HomeID = -1;
local fd = F.start("blood", la, lb, "test");
check("3a a blood feud starts", fd != null && F.active().len() == 1 && F.feudOf(la.UID) == fd);
check("3a one feud per person", F.start("intrigue", la, lc, "test") == null);
check("3a sides", F.sideOf(fd, la.UID) == 1 && F.sideOf(fd, lb.UID) == -1);
F.onContract(la.UID, -1, "success");
check("3a work for a side pushes it", fd.Score == 20.0 && fd.PlayerSide == 1);
F.onContract(lc.UID, lb.UID, "success");
check("3a work against a side pushes the other way", fd.Score == 30.0);
la.Favor = 0.0; lb.Favor = 0.0; la.Influence = 50.0; lb.Influence = 50.0;
F.push(fd, 80.0, 1);
check("3a a feud resolves at 100", F.active().len() == 0);
check("3a the winner you backed is grateful", la.Favor == 15.0 && la.Influence > 50.0);
check("3a the loser you opposed remembers", lb.Favor == -20.0 && lb.Influence < 50.0);
check("3a a fresh rivalry at -80 starts a feud", (function() { F.onLinkChanged(la.UID, lc.UID, -75, -85); return F.feudOf(la.UID) != null; })());
check("review: an ended feud cools the pair and blocks a rematch", (function() {
	local f2 = F.feudOf(la.UID);
	F.end(f2, 0, "a stalemate");
	local lk = m.linkKey(la.UID, lc.UID);
	return F.active().len() == 0 && (!(lk in m.State.Links) || m.State.Links[lk].Score >= 0) && F.start("intrigue", la, lc, "again") == null;
})());

// --- review: patron arcs drop quietly when their step is gone
local A = ::Contacts.Arcs;
local ac = mk(1, "lord");
A.st().Arc = { UID = ac.UID, Step = 2, Day = 0 };
ac.Want <- null;
A.dropIfStale();
check("review: a stale arc is dropped", A.st().Arc == null);
A.st().Arc = { UID = 99999, Step = 2, Day = 0 };
A.dropIfStale();
check("review: an arc whose contact is gone is dropped", A.st().Arc == null);

// --- pass 3c: warrants, scheme dice, titles
local I = ::Contacts.Intrigue;
::Const.Strings.MercenaryCompanyNames <- ["The Iron Wolves"];
check("3c rival company named", I.rival().Name == "The Iron Wolves");
local hunter = mk(1, "lord");
hunter.Bounty <- { AttackDay = 5, PlacedDay = 1, Warned = false };
hunter.Influence = 60.0;
I.makeWarrant(hunter);
check("3c warrant value 400 + 10 x Influence", hunter.Bounty.Value == 1000 && hunter.Bounty.Hunter != "");
check("3c warrant text", I.warrantText(hunter).find("1000 crowns") != null);
local snap = I.snapshot(hunter);
check("3c strikes grow on the contact", snap.Strikes == 0 && hunter.Champion.Strikes == 1);
check("3c dice", I.roll(3) >= 3 && I.roll(3) <= 18);

// --- soak: a renewed town situation moves Influence by a quarter (raids in full)
{
	local gm = mk(1, "guildmaster");
	gm.HomeID = 4242;
	gm.Influence = 30.0;
	local town = { getID = @() 4242, getName = @() "Testburg" };
	local amb = { m = { Name = "Ambushed Trade Routes" }, getID = @() "situation.ambushed_trade_routes" };
	::Contacts.Life.onSituationAdded(town, amb, false);
	local first = 30.0 - gm.Influence;
	local before = gm.Influence;
	::Contacts.Life.onSituationAdded(town, amb, true);
	local again = before - gm.Influence;
	check("soak: new situation moves Influence in full", (first > 4.99 && first < 5.01));
	check("soak: renewed situation moves a quarter", (again > 1.24 && again < 1.26));
	gm.HomeID = -1;
}


// --- D83-D85 pinnacle services
{
	local H = ::Contacts.Hunts;
	local part = @(_id) { getID = @() _id };
	check("D85 parts: a lindwurm scale and a webknecht silk", ::Contacts.BeastParts["misc.lindwurm_scales"] + ::Contacts.BeastParts["misc.spider_silk"] == 14.0);
	check("D85 parts: a lindwurm part is worth about eight spider parts", ::Contacts.BeastParts["misc.lindwurm_scales"] / ::Contacts.BeastParts["misc.spider_silk"] > 8.0);
	check("D85 parts: undead parts don't count", !("misc.vampire_dust" in ::Contacts.BeastParts));
	local bro = { getTalents = @() [0, 2, 0, 1, 3, 0, 0, 0] };
	local one = H.pick(bro, 1);
	local two = H.pick(bro, 2);
	check("D84 the best talent first", one.len() == 1 && one[0] == 4);
	check("D84 the best two at 85+", two.len() == 2 && two[0] == 4 && two[1] == 1);
	local flags = { V = "4,1", has = function( _k ) { return _k == "ContactsKnownTalents"; }, get = function( _k ) { return this.V; } };
	local recruit = { Tried = false, getTalents = @() [0, 2, 0, 1, 3, 0, 0, 0], getFlags = @() flags, isTryoutDone = function() { return this.Tried; } };
	check("D84 nothing shown before the tryout", H.hireData(recruit) == null);
	recruit.Tried = true;
	local shown = H.hireData(recruit);
	check("D84 after the tryout: names and stars", shown != null && shown.len() == 2 && shown[0].Name == "Melee Skill" && shown[0].Stars == 3 && shown[1].Name == "Resolve" && shown[1].Stars == 2);
	check("D83/D84 services are registered", ::Contacts.Config.ServiceOrder.find("FamedArms") != null && ::Contacts.Config.ServiceOrder.find("TrainedEye") != null);
}

// --- decided 2026-12-10: Intel by kind (the scouts mark places, the rest tell news); famed places cost 500 crowns
{
	local S = ::Contacts.Services;
	local H = ::Contacts.Hunts;
	m.State = m.newState();
	local realSettlements = ::World.EntityManager.getSettlements;
	local realLocations = ::World.EntityManager.getLocations;
	local realFaction = ::World.FactionManager.getFaction;
	local hadFoT = "getFactionOfType" in ::World.FactionManager;
	local realFoT = hadFoT ? ::World.FactionManager.getFactionOfType : null;
	local tileAt = @(_x) { X = _x, Pos = null, getDistanceTo = function( _o ) { return ::abs(this.X - _o.X); }, getDirection8To = function( _o ) { return _o.X >= this.X ? 2 : 6; } };
	local mkTown = function( _id, _name, _x, _sits ) {
		local tile = tileAt(_x);
		return { Sits = _sits, getID = @() _id, getName = @() _name, getTile = @() tile, isAlive = @() true, getSituations = function() { return this.Sits; } };
	};
	local sit = @(_id, _name) { getID = @() "situation." + _id, getIcon = @() "x.png", m = { Name = _name, Description = "About " + _name } };
	local home = mkTown(1, "Aldburg", 0, [sit("well_supplied", "Well Supplied")]);
	local brunnen = mkTown(2, "Brunnen", 10, [sit("well_supplied", "Well Supplied"), sit("arena_tournament", "Tournament"), sit("good_harvest", "Good Harvest")]);
	local corwick = mkTown(3, "Corwick", 20, [sit("warehouse_burned_down", "Warehouse Burned Down")]);
	local farholm = mkTown(4, "Farholm", 300, [sit("seasonal_fair", "Seasonal Fair")]);   // beyond any reach
	local camp = function( _id, _x, _type, _unique = false ) {
		local tile = tileAt(_x);
		local item = { isItemType = @(_t) _t == ::Const.Items.ItemType.Named, getFlags = @() { has = @(_k) false }, getName = @() "Named Blade", getID = @() "weapon.named" };
		return { D = false, getID = @() _id, getName = @() "Camp " + _id, getTile = @() tile, isAlive = @() true, isDiscovered = function() { return this.D; },
			setDiscovered = function( _d ) { this.D = _d; }, isAlliedWithPlayer = @() false, getFaction = @() _type,
			isLocationType = @(_t) _unique && _t == ::Const.World.LocationType.Unique,
			getLoot = @() { getItems = @() [item] } };
	};
	local FT = ::Const.FactionType;
	local camps = [camp(101, 5, FT.Bandits), camp(102, 3, FT.Orcs), camp(103, 40, FT.Bandits), camp(104, 30, FT.Undead)];
	::World.EntityManager.getSettlements = function() { return [home, brunnen, corwick, farholm]; };
	::World.EntityManager.getLocations = function() { return camps; };
	::World.FactionManager.getFaction = function( _id ) { return { getType = @() _id, getName = @() "Faction " + _id }; };
	::World.FactionManager.getFactionOfType <- function( _t ) { return null; };
	local hadFog = "uncoverFogOfWar" in ::World;
	if (!hadFog)
		::World.uncoverFogOfWar <- function( _pos, _r ) {};
	local all = true;
	foreach (a, p in ::Contacts.ServiceProfiles)
		all = all && p.Intel != null && (p.Intel in ::Contacts.IntelKinds);
	check("intel service: every kind of contact has intel now, the drillmaster too", all);
	// Famed places first (the scouting below marks the camps found).
	check("famed: 500 crowns and a 12-day wait", S.getDef("FamedArms").Crowns == 500 && S.getDef("FamedArms").CooldownDays == 12
		&& S.getDef("FamedHideouts").Crowns == 500 && S.getDef("FamedHideouts").CooldownDays == 12 && S.getDef("FamedHideouts").Influence == 60.0);
	check("famed: hideouts are for lords and viziers", S.offers(mk(1, "lord"), "FamedHideouts") && S.offers(mk(1, "vizier"), "FamedHideouts") && !S.offers(mk(1, "huntmaster"), "FamedHideouts"));
	check("famed: the huntmaster's nearest camp, any kind", H.famedTarget(home).Location.getID() == 102);
	check("famed: a lord's nearest human hideout", H.famedTarget(home, "FamedHideouts").Location.getID() == 101);
	local golden = camp(105, 4, FT.OrientalBandits, true);
	camps.push(golden);
	check("intel service: a legendary place held by nomads is no hideout, and a scholar's to tell", S.findPlaces(::Contacts.IntelKinds.nomads, home).len() == 0
		&& S.findPlaces(::Contacts.IntelKinds.legendary, home)[0].Location.getID() == 105);
	camps.pop();
	// News.
	local gm = mk(1, "guildmaster");
	local t = S.findIntel(gm, home);
	local names = t == null ? [] : t.Items.map(@(_x) _x.Town.getName() + ":" + _x.Situation.m.Name);
	check("intel service: trade news from the towns around (not here, not too far), up to 3", t != null && t.Kind == "trade" && t.Items.len() == 3
		&& names.find("Brunnen:Well Supplied") != null && names.find("Corwick:Warehouse Burned Down") != null && names.find("Brunnen:Good Harvest") != null);
	check("intel service: one item per town before a second", names.len() == 3 && names[0].find("Brunnen") == 0 && names[1] == "Corwick:Warehouse Burned Down");
	local dm = mk(1, "drillmaster");
	check("intel service: 100 crowns for one thing, 300 for three", t.Crowns == 300 && S.findIntel(dm, home).Crowns == 100);
	check("intel service: a drillmaster tells of the tournament", S.findIntel(dm, home).Items[0].Situation.m.Name == "Tournament");
	local res = { Text = "", List = [] };
	S.doIntel(gm, home, { Target = t }, res);
	check("intel service: news reads town, where, what and the game's description", res.List.len() == 3
		&& res.List[0].text.find("Brunnen (close by, to the east of Aldburg): ") == 0 && res.List[0].text.find(". About ") != null);
	check("intel service: news told isn't sold again", S.findIntel(gm, home) == null);
	// Places.
	local lord = mk(1, "lord");
	local lt = S.findIntel(lord, home);
	check("intel service: a lord marks the brigand hideout near their lands", lt != null && lt.Kind == "house" && lt.Items.len() == 1 && lt.Items[0].Location.getID() == 101 && lt.Crowns == 100);
	local hm = mk(1, "huntmaster");
	local ht = S.findIntel(hm, home);
	check("intel service: the huntmaster marks the camps nearest first, never a human one", ht != null && ht.Items.len() == 2 && ht.Items[0].Location.getID() == 102 && ht.Items[1].Location.getID() == 104);
	res = { Text = "", List = [] };
	S.doIntel(hm, home, { Target = ht }, res);
	check("intel service: the places are marked", camps[1].D && camps[3].D && res.Text.find("The places are now marked on your map.") != null);
	S.doIntel(lord, home, { Target = lt }, { Text = "", List = [] });
	local ct = S.findIntel(lord, home);
	check("intel service: with no hideout left near, a lord tells court news", ct != null && ct.Kind == "court" && ct.Items.len() == 1 && ct.Items[0].Situation.m.Name == "Tournament");
	check("intel service: the effect text names what they know", S.describeEffect(lord, "Intel", home).find("brigand and barbarian hideouts near his lands") != null
		&& S.describeEffect(lord, "Intel", home).find("court news") != null);
	::World.EntityManager.getSettlements = realSettlements;
	::World.EntityManager.getLocations = realLocations;
	::World.FactionManager.getFaction = realFaction;
	if (hadFoT)
		::World.FactionManager.getFactionOfType = realFoT;
	else
		delete ::World.FactionManager.getFactionOfType;
	if (!hadFog)
		delete ::World.uncoverFogOfWar;
}

// --- D86 troubles: which hardships a win answers
{
	local B = ::Contacts.Battle;
	local sit = @(_id) { getID = @() _id };
	local town = { getID = @() 77, getSituations = @() [sit("situation.greenskins"), sit("situation.good_harvest")] };
	check("D86 beating orcs answers Greenskins", B.troublesAnswered(town, [7]).len() == 1);
	check("D86 beating a noble house answers nothing", B.troublesAnswered(town, [1]).len() == 0);
	local beasts = { getID = @() 78, getSituations = @() [sit("situation.unhold_attacks")] };
	check("D86 beating beasts answers Unhold Attacks", B.troublesAnswered(beasts, [9]).len() == 1 && B.troublesAnswered(beasts, [7]).len() == 0);
	local sieged = { getID = @() 79, getSituations = @() [sit("situation.besieged")], getOwner = @() ::World.FactionManager.getFaction(2) };
	check("D86 any enemy answers a siege", B.troublesAnswered(sieged, [1]).len() == 1);
	check("sweep: killing the town's own men doesn't relieve its siege", B.troublesAnswered(sieged, [2]).len() == 0);
}

// --- D87 trading: what a sale pays and a gift earns
{
	local T = ::Contacts.Trade;
	local realTaste = ::Contacts.Stash.tasteOf;
	local realHome = ::Contacts.Life.getHome;
	::Contacts.Stash.tasteOf = function( _c, _item ) { return { Level = _item.L, Known = true, Trait = null }; };
	::Contacts.Life.getHome = function( _c ) { return { getSituations = @() [] }; };
	local item = function( _id, _value, _level, _looted ) {
		local f = { has = @(_k) _looted && _k == "Contacts.From" };
		return { L = _level, getID = @() _id, getValue = @() _value, getFlags = @() f };
	};
	local hm = mk(1, "huntmaster");
	local gm = mk(1, "guildmaster");
	local pelt = item("misc.werewolf_pelt", 500, "love", true);
	local bought = item("misc.werewolf_pelt", 500, "love", false);
	local cup = item("misc.golden_chalice", 1000, "love", false);
	local junk = item("misc.junk", 200, "neutral", false);
	check("D87 a huntmaster pays less for looted parts but adds Influence", T.offer(hm, pelt).SellCrowns == 200 && T.offer(hm, pelt).GiveInfluence == 2.0 && T.offer(hm, pelt).SellInfluence == 1.0);
	check("D87 bought parts: an ordinary loved item, no Influence", T.offer(hm, bought).SellCrowns == 300 && T.offer(hm, bought).GiveInfluence == 0.0);
	check("D87 a loved valuable sells at 60%", T.offer(gm, cup).SellCrowns == 600);
	check("D87 they don't buy what they're neutral about", T.offer(gm, junk).SellCrowns == 0);
	::Contacts.Life.getHome = function( _c ) { return { getSituations = @() [{ getID = @() "situation.unhold_attacks" }] }; };
	check("D87 beast trouble at home: parts count half again", T.offer(hm, pelt).GiveInfluence == 3.0);
	::Contacts.Life.getHome = function( _c ) { return { getSituations = @() [] }; };
	// Bug sweep: previews show only the taste you know of; a hidden refusal neither buys nor adds Influence.
	::Contacts.Stash.tasteOf = function( _c, _item ) { return { Level = _item.L, Known = false, Trait = null, ShownLevel = "neutral" }; };
	check("sweep: a hidden like isn't priced in the preview", T.offer(gm, cup).SellCrowns == 0 && T.offer(gm, cup).RealSellCrowns == 600);
	local refused = item("misc.werewolf_pelt", 500, "refuse", true);
	check("sweep: a hidden refusal neither buys nor credits parts", T.offer(hm, refused).RealSellCrowns == 0 && T.offer(hm, refused).RealPoints == 0.0);
	// Influence of a batch, item by item, never beats giving one at a time.
	hm.Influence = 25.0;
	local one = 0.0;
	local inf = 25.0;
	for (local i = 0; i < 6; i++) { local g = 8.0 * ::Math.maxf(0.1, 1.0 - inf / 120.0); inf += g; one += g; }
	check("sweep: a batch's Influence matches giving one by one", ::abs(T.scaledRun(hm, [8.0, 8.0, 8.0, 8.0, 8.0, 8.0]) - one) < 0.01);
	// Decided after the sweep: a pious huntmaster still takes beast parts that are reagents; a pious prior doesn't.
	::Contacts.Stash.tasteOf = realTaste;
	local gland = { getID = @() "misc.poison_gland", getValue = @() 100, isItemType = @(_t) false, getFlags = @() { has = @(_k) false } };
	local piousHm = mk(1, "huntmaster");
	piousHm.Traits.push({ ID = "pious", Known = true });
	local piousLord = mk(1, "lord");
	piousLord.Traits.push({ ID = "pious", Known = true });
	check("decided: a pious huntmaster never refuses beast parts", ::Contacts.Stash.tasteOf(piousHm, gland).Level != "refuse");
	check("decided: a pious lord still refuses reagents", ::Contacts.Stash.tasteOf(piousLord, gland).Level == "refuse");
	// Bug sweep 2: a hidden trait doesn't mask a public taste in previews.
	local cup = { getID = @() "misc.golden_chalice", getValue = @() 1000, isItemType = @(_t) false, getFlags = @() { has = @(_k) false } };
	local fence = mk(1, "fence");
	fence.Traits.push({ ID = "greedy", Known = false });
	local t = ::Contacts.Stash.tasteOf(fence, cup);
	check("sweep 2: hidden Greedy loves valuables, the preview still shows the fence's public like", t.Level == "love" && !t.Known && t.ShownLevel == "like");
	check("sweep 2: a fence with hidden Greedy still offers to buy at the public price", T.offer(fence, cup).SellCrowns == 450 && T.offer(fence, cup).RealSellCrowns == 600);
	::Contacts.Stash.tasteOf = realTaste;
	::Contacts.Life.getHome = realHome;
}

// --- decided 2026-12-10: intel is the treasures and ingredients a battle drops; each kind of contact takes some kinds
{
	local S = ::Contacts.Stash;
	local T = ::Contacts.Trade;
	local IT = ::Const.Items.ItemType;
	m.State = m.newState();
	local realHome = ::Contacts.Life.getHome;
	local realItems = S.stashItems;
	local realFaction = ::World.FactionManager.getFaction;
	::Contacts.Life.getHome = function( _c ) { return { getSituations = @() [] }; };
	local loot = function( _id, _value, _types, _cat = null, _house = -1 ) {
		local fl = {};
		if (_cat != null)
		{
			fl["Contacts.From"] <- "Brigand Raiders";
			fl["Contacts.Intel"] <- _cat;
			if (_house != -1)
				fl["Contacts.IntelHouse"] <- _house;
		}
		local flags = { has = @(_k) _k in fl, get = @(_k) fl[_k], set = function( _k, _v ) { fl[_k] <- _v; } };
		return { getID = @() _id, getName = @() "Item " + _id, getValue = @() _value, isItemType = @(_t) (_types & _t) != 0,
			getIcon = @() "x.png", getFlags = @() flags };
	};
	check("intel: treasures, ingredients and trade goods count", S.isIntelType(loot("misc.gemstones", 1120, IT.Misc | IT.Loot))
		&& S.isIntelType(loot("misc.werewolf_pelt", 500, IT.Misc | IT.Crafting)) && S.isIntelType(loot("misc.salt", 340, IT.TradeGood)));
	check("intel: weapons, armor, potions and food don't", !S.isIntelType(loot("weapon.axe", 500, IT.Weapon | IT.MeleeWeapon))
		&& !S.isIntelType(loot("armor.mail", 900, IT.Armor)) && !S.isIntelType(loot("misc.potion_of_knowledge", 750, IT.Usable))
		&& !S.isIntelType(loot("supplies.bread", 50, IT.Food)));
	local gems = loot("misc.gemstones", 1200, IT.Misc | IT.Loot, "brigands");
	local tt = mk(1, "thieftaker");
	local pr = mk(1, "prior");
	local lord = mk(1, "lord");
	check("intel: a thief-taker takes intel on brigands, a prior doesn't", T.takes(tt, gems) && !T.takes(pr, gems));
	check("intel: points are value / 300, from 1 to 5", T.intelPoints(tt, gems) == 4.0 && T.intelPoints(pr, gems) == 0.0
		&& T.intelPoints(tt, loot("misc.bead_necklace", 150, IT.Misc | IT.Loot, "brigands")) == 1.0
		&& T.intelPoints(tt, loot("misc.lindwurm_hoard", 9000, IT.Misc | IT.Loot, "brigands")) == 5.0);
	check("intel: taken intel sells at 40% with half its Influence", T.offer(tt, gems).SellCrowns == 480 && T.offer(tt, gems).SellInfluence == 2.0);
	::Contacts.Life.getHome = function( _c ) { return { getSituations = @() [{ getID = @() "situation.raided" }] }; };
	check("intel: a raided town makes brigand intel count half again", T.intelPoints(tt, gems) == 6.0);
	::Contacts.Life.getHome = function( _c ) { return { getSituations = @() [{ getID = @() "situation.unhold_attacks" }] }; };
	check("intel: a beast hardship doesn't", T.intelPoints(tt, gems) == 4.0);
	::Contacts.Life.getHome = function( _c ) { return { getSituations = @() [] }; };
	local mine = loot("misc.silverware", 350, IT.Misc | IT.Loot, "soldiers", 1);
	local theirs = loot("misc.silverware", 350, IT.Misc | IT.Loot, "soldiers", 2);
	check("intel: a lord takes intel on another house's soldiers, never his own", T.takes(lord, theirs) && !T.takes(lord, mine));
	local pelt = loot("misc.werewolf_pelt", 500, IT.Misc | IT.Crafting);
	pelt.getFlags().set("Contacts.From", "a fight in the wilds");
	check("intel: a looted beast part from before intel had kinds is intel on beasts", S.intelOf(pelt) == "beasts" && T.takes(mk(1, "herbalist"), pelt));
	// A pious prior refuses reagents, but not the dead's vampire dust he takes as intel.
	local dust = loot("misc.vampire_dust", 1000, IT.Misc | IT.Crafting, "undead");
	local dust2 = loot("misc.vampire_dust", 1000, IT.Misc | IT.Crafting, "beasts");
	check("intel: a prior takes the dead's reagents, refuses others", S.tasteOf(pr, dust).Level != "refuse" && S.tasteOf(pr, dust2).Level == "refuse");
	// The trade list: intel on enemies they don't care about isn't offered unless they'd want the thing itself.
	local bought = loot("misc.gemstones", 1120, IT.Misc | IT.Loot);
	local salt = loot("misc.salt", 340, IT.TradeGood, "brigands");
	S.stashItems = function() { return [gems, bought, salt]; };
	local names = @(_c) T.groups(_c).map(@(_g) ("Intel" in _g) && _g.Intel != null ? "intel" : "plain");
	local trow = names(tt);
	check("intel: the thief-taker sees the brigands' gems and salt as intel, the bought gems as a polite gift", trow.len() == 3
		&& trow.filter(@(_i, _r) _r == "intel").len() == 2 && trow.find("plain") != null);
	check("intel: taken intel that is no gift kind still has a price and Influence", T.offer(tt, salt).SellCrowns == 136 && ::abs(T.offer(tt, salt).GiveInfluence - 340 / 300.0) < 0.01
		&& ::Contacts.Stash.shownTasteText(T.offer(tt, salt).Shown, true) == "Welcome as intel");
	check("intel: the prior isn't offered the brigands' gems, only the bought ones", names(pr).len() == 1 && names(pr)[0] == "plain");
	local lg = T.groups(lord);
	check("intel: a lord likes gems whatever their source: one row of both, no intel", lg.len() == 1 && lg[0].Items.len() == 2 && lg[0].Intel == null
		&& lg[0].Offer.Shown == "like");
	// Tooltips: only intel, papers and a champion's proof say where they were taken.
	::World.FactionManager.getFaction = function( _id ) { return { getName = @() "House Test" }; };
	local axe = loot("weapon.axe", 500, IT.Weapon);
	axe.getFlags().set("Contacts.From", "Brigand Raiders");
	local lines = function( _it ) { local r = []; foreach (l in S.tooltipLines(_it)) r.push(l.id); return r; };
	check("intel: old loot tags on gear no longer show", lines(axe).find(7701) == null);
	check("intel: intel shows where it was taken and who takes it", lines(gems).find(7701) != null && lines(gems).find(7704) != null);
	local tip = S.tooltipLines(theirs).filter(@(_i, _l) _l.id == 7704)[0].text;
	check("intel: the tooltip names the takers", tip == "Intel on House Test's soldiers: lords and viziers of other houses take it");
	check("intel: brigand takers listed", S.intelTakers("brigands") == "thief-takers, fences, guildmasters and village elders");
	axe.getFlags().set("Contacts.Champion", true);
	check("intel: a champion's proof still shows", lines(axe).find(7701) != null && lines(axe).find(7704) == null);
	::World.FactionManager.getFaction = realFaction;
	S.stashItems = realItems;
	::Contacts.Life.getHome = realHome;
}

// --- D88 tavern rumors: what is told, how much it gives away, and what hearing it changes
{
	local R = ::Contacts.Rumors;
	local L = ::Contacts.Life;
	local I = ::Contacts.Intrigue;
	local plain = @(_r) R.plain(_r.Text);
	local has = @(_s, _what) _s.find(_what) != null;
	// A small world: Aldburg (the tavern), Brunnen 10 tiles east, Farholm 100 tiles away.
	local mkTown = function( _id, _name, _x ) {
		local t = { X = _x, Sits = [], Flags = {} };
		local tile = { X = _x, getDistanceTo = function( _o ) { return ::abs(this.X - _o.X); }, getDirection8To = function( _o ) { return _o.X >= this.X ? 2 : 6; } };
		t.getID <- @() _id;
		t.getName <- @() _name;
		t.getTile <- @() tile;
		t.isAlive <- @() true;
		t.getSituations <- function() { return this.Sits; };
		t.getFlags <- function() { local f = this.Flags; return { set = function( _k, _v ) { f[_k] <- _v; } }; };
		return t;
	};
	local here = mkTown(9001, "Aldburg", 0);
	local near = mkTown(9002, "Brunnen", 10);
	local far = mkTown(9003, "Farholm", 100);
	local towns = { [9001] = here, [9002] = near, [9003] = far };
	local realByID = ::World.getEntityByID;
	local realSettlements = ::World.EntityManager.getSettlements;
	local realEntity = m.getEntity;
	local realRoster = ::World.getPlayerRoster;
	local realRand = ::Math.rand;
	::World.getEntityByID = function( _id ) { return _id in towns ? towns[_id] : null; };
	::World.EntityManager.getSettlements = function() { return [here, near, far]; };
	m.getEntity = function( _c ) { return {}; };
	m.State = m.newState();
	R.Errors = 0;
	local at = function( _c, _town, _name ) { _c.HomeID = _town.getID(); _c.Name = _name; return _c; };
	local x = @(_paid) R.context(here, _paid);
	local cat = @(_name, _paid) R.candidates(R.context(here, _paid), _name);

	check("D88 an empty world has nothing to tell", R.candidates(x(true)).len() == 0 && R.pick(here, true) == null);

	// Rich text.
	check("D88 names lose markup and template characters", R.clean("[color=#fff]Odo[/color] {the|a} 50%") == "Odo thea 50");
	local odo = at(mk(2, "elder"), here, "Odo");
	check("D88 without the tooltip system a name is only coloured", R.person(odo) == "[color=" + R.Cfg.Colors.Person + "]Odo[/color]");
	::Contacts.Mod <- { Tooltips = { parseString = function( _s ) { local bar = _s.find("|"); return "[T=" + _s.slice(bar + 1, _s.len() - 1) + "]" + _s.slice(1, bar) + "[/T]"; } } };
	check("D88 a known name is a tooltip link with the colour inside", R.person(odo) == "[T=Contact+" + odo.UID + "][color=" + R.Cfg.Colors.Person + "]Odo[/color][/T]");
	check("D88 a town links to its map tooltip", R.town(near) == "[T=WorldEntity+9002][color=" + R.Cfg.Colors.Place + "]Brunnen[/color][/T]");
	odo.Known = false;
	check("D88 someone unknown gets no tooltip", R.person(odo).find("[T=") == null);
	odo.Known = true;
	delete ::Contacts.Mod;

	// Reach and tiers.
	check("D88 tiers: free 0, paid 1", x(false).Tier == 0 && x(true).Tier == 1);
	check("D88 a paid rumor reaches further", x(true).Radius > x(false).Radius);

	// Wants: a hint for free, a name when paid; far towns stay out of it.
	odo.Known = false;
	odo.Want <- { Type = "food", Count = 4, ExpiresDay = 6 };
	local farWant = at(mk(2, "elder"), far, "Fara");
	farWant.Want <- { Type = "gift", Crowns = 100, ExpiresDay = 6 };
	local w0 = cat("want", false);
	local w1 = cat("want", true);
	check("D88 want: only people within reach", w0.len() == 1 && w1.len() == 1);
	check("D88 want, free: someone here, no name", has(plain(w0[0]), "Someone here is begging provisions") && !has(plain(w0[0]), "Odo"));
	check("D88 want, paid: the name and the amount", has(plain(w1[0]), "Odo here is begging provisions for the town: 4 sacks"));
	odo.Known = true;
	farWant.Want = null;

	// A friend at the bar: better odds, further reach, more detail.
	local fence = at(mk(2, "fence"), here, "Sly");
	fence.Favor = 10.0;
	check("D88 friend: a fence who is merely neutral doesn't count", R.friendAt(here) == null);
	fence.Favor = 30.0;
	check("D88 friend: a fence who likes you does", R.friendAt(here) == fence);
	local gossip = at(mk(2, "elder"), here, "Gossip");
	gossip.Favor = 50.0;
	check("D88 friend: an elder doesn't, however fond", R.friendAt(here) == fence);
	gossip.Traits = [{ ID = "underworld", Known = false }];
	check("sweep 4: a hidden trait doesn't make them the friend (naming them would give it away)", R.friendAt(here) == fence);
	gossip.Traits = [{ ID = "underworld", Known = true }];
	check("D88 friend: unless they have the trait for it; the fondest wins", R.friendAt(here) == gossip);
	gossip.HomeID = far.getID();
	check("D88 friend: tier, reach and odds", x(true).Tier == 2 && x(false).Tier == 1 && x(true).Radius == R.Cfg.PaidTiles + R.Cfg.FriendTiles
		&& R.chance(x(true)) == R.Cfg.PaidChance + R.Cfg.FriendBonus && R.chance(x(false)) == R.Cfg.FreeChance + R.Cfg.FriendBonus);
	check("D88 want, with a friend: the days left", has(plain(cat("want", true)[0]), "He won't wait past 5 days."));
	odo.Want = null;
	fence.Favor = 0.0;

	// Hidden contacts: a hint that leaves a trail, then the name.
	local hm = at(mk(2, "huntmaster"), here, "Wolfram");
	hm.Known = false;
	local h0 = cat("hidden", false);
	check("D88 hidden, free: a hint without the name", h0.len() == 1 && h0[0].Key == "hint:" + hm.UID + "~" && has(plain(h0[0]), "tracker") && !has(plain(h0[0]), "Wolfram"));
	local h1 = cat("hidden", true);
	check("D88 hidden, paid and no trail: still a hint", h1.len() == 1 && has(plain(h1[0]), "Buy another round") && !has(plain(h1[0]), "Wolfram"));
	check("D88 hidden: candidates change nothing", !hm.Known && R.st().Trail.len() == 0);
	R.tell(h0[0], x(false));
	check("D88 hidden: a told hint leaves a trail, and they stay hidden", !hm.Known && ("c" + hm.UID) in R.st().Trail);
	check("D88 hidden: the same hint isn't told again", cat("hidden", false).len() == 0);
	check("D88 repeats: a free hint doesn't use up the paid rumor, but the paid one covers the hint", ("hint:" + hm.UID + "~") in R.st().Heard && !(("hint:" + hm.UID) in R.st().Heard));
	local h2 = cat("hidden", true);
	check("D88 hidden, paid with a trail: the name", h2.len() == 1 && has(plain(h2[0]), "you want Wolfram. Knows every beast"));
	R.tell(h2[0], x(true));
	check("D88 hidden: now known, with a memory of where", hm.Known && hm.Memory.top().Text == "First heard of in the tavern at Aldburg");
	check("D88 hidden: nothing more to hint at", cat("hidden", true).len() == 0);
	// A friend at the bar skips the trail.
	local sch = at(mk(2, "scholar"), here, "Anselm");
	sch.Known = false;
	fence.Favor = 30.0;
	local h3 = cat("hidden", true);
	check("D88 hidden, with a friend: named at once, in the friend's name", h3.len() == 1 && has(plain(h3[0]), "you want Anselm.") && has(plain(h3[0]), "Say Sly sent you."));
	check("D88 hidden, free with a friend: still only a hint", !has(plain(cat("hidden", false)[0]), "Anselm"));
	fence.Favor = 0.0;
	sch.HomeID = -1;

	// Someone of note in another town.
	local herb = at(mk(2, "herbalist"), near, "Hilda");
	herb.Known = false;
	local farHidden = at(mk(2, "fence"), far, "Nobody");
	farHidden.Known = false;
	local a0 = cat("away", false);
	local a1 = cat("away", true);
	check("D88 away: only towns within reach", a0.len() == 1 && a1.len() == 1);
	check("D88 away, free: the town and the way", plain(a0[0]) == "They say there's someone worth knowing in Brunnen, off to the east. Keeps out of sight.");
	check("D88 away, paid: what they are, never who", has(plain(a1[0]), "someone of note up in Brunnen, off to the east: a healer folk trust") && !has(plain(a1[0]), "Hilda"));
	R.tell(a1[0], x(true));
	check("D88 away: leaves a trail and isn't repeated", !herb.Known && ("c" + herb.UID) in R.st().Trail && cat("away", true).len() == 0);
	local there = R.candidates(R.context(near, true), "hidden");
	check("D88 away: the tavern there then gives the name", there.len() == 1 && has(plain(there[0]), "you want Hilda."));
	herb.HomeID = -1;
	farHidden.HomeID = -1;

	// Company talents.
	local thief = { getBackground = @() { getID = @() "background.thief" } };
	local hiddenFence = at(mk(2, "fence"), here, "Mags");
	hiddenFence.Known = false;
	check("D88 talent: nothing without the right brother", cat("talent", true).len() == 0);
	::World.getPlayerRoster = function() { return { getAll = function() { return [thief]; } }; };
	check("D88 talent: nothing for free", cat("talent", false).len() == 0);
	local line = ::Contacts.Talents.fenceRumor(here);
	check("D88 talent: the thief points out the fence", line != null && has(line, "Your thief leans over") && has(line, "That's Mags.") && hiddenFence.Known);
	::World.getPlayerRoster = realRoster;

	// Schemes.
	local plotter = at(mk(1, "lord"), near, "Raban");
	local victim = at(mk(2, "elder"), here, "Emich");
	local scheme = { ID = 1, A = plotter.UID, B = victim.UID, FuseDay = 9, Warned = false, Abetted = false, Lethal = true, Heard = false };
	I.st().Schemes.push(scheme);
	local s0 = cat("scheme", false);
	check("D88 scheme, free: the target, not the schemer", s0.len() == 1 && has(plain(s0[0]), "watch Emich's door") && !has(plain(s0[0]), "Raban") && s0[0].Do == null);
	R.tell(s0[0], x(false));
	check("D88 scheme, free: you can't act on a hint", !scheme.Heard);
	fence.Favor = 30.0;
	local s2 = cat("scheme", true);
	check("D88 scheme, paid with a friend: both names, the day and the stakes", has(plain(s2[0]), "Raban is paying men to watch Emich's comings and goings") && has(plain(s2[0]), "within 8 days") && has(plain(s2[0]), "end in blood"));
	fence.Favor = 0.0;
	R.st().Heard = {};
	check("D88 scheme: the old entry point tells it and lets you act", has(I.rumorFor(here), "Raban is paying men") && scheme.Heard);
	I.st().Schemes.clear();

	// Feuds, contested seats, the rival company.
	::Contacts.Feuds.st().List.push({ ID = 7, Type = "blood", A = plotter.UID, B = victim.UID, Score = 40, EndDay = 21, PlayerSide = 0 });
	local f1 = cat("feud", true);
	check("D88 feud, paid: who, what and who leads", f1.len() == 1 && has(plain(f1[0]), "Raban and Emich are locked in a blood feud. Raban has the upper hand."));
	victim.Known = false;
	check("D88 feud, free and not known to you: no names", !has(plain(cat("feud", false)[0]), "Raban") && has(plain(cat("feud", false)[0]), "a blood feud"));
	victim.Known = true;
	::Contacts.Feuds.st().List.clear();
	I.st().Contests.push({ Heir = victim.UID, Claimant = plotter.UID, EndDay = 11, Backed = -1, Seat = "Old Gero", Influence = 50.0 });
	check("D88 contest, paid: claimant against heir", has(plain(cat("contest", true)[0]), "Raban contests Emich's claim to Old Gero's seat."));
	check("D88 contest, free: only that there is one", plain(cat("contest", false)[0]) == "There's a quarrel over who sits in Old Gero's chair now. It isn't settled.");
	I.st().Contests.push({ Heir = 999, Claimant = 998, EndDay = 11, Backed = -1, Seat = "Someone Else", Influence = 50.0 });
	local passErr = null;
	try { ::Contacts.Life.passOn(plotter, null); } catch (e) { passErr = e; }
	check("sweep 4: a dead claimant's seat contest is dropped, others stay (the sweep 3 fix threw)", passErr == null
		&& I.st().Contests.len() == 1 && I.st().Contests[0].Heir == 999);
	I.st().Contests.clear();
	I.st().Rivals.push({ Name = "Iron Crows", Ties = { ["c" + victim.UID] = 30, ["c" + plotter.UID] = 10 } });
	local rv = cat("rival", true);
	check("D88 rival: only those close to them", rv.len() == 1 && has(plain(rv[0]), "the Iron Crows, has been drinking with Emich here"));
	I.st().Rivals.clear();

	// Danger: warrants, grudges, a rank slipping.
	local foe = at(mk(1, "lord"), far, "Gunther");
	foe.Favor = -80.0;
	foe.Influence = 60.0;
	check("D88 grudge: too far away to hear of", cat("grudge", true).len() == 0);
	foe.HomeID = near.getID();
	check("D88 grudge: named, with the means to act", has(plain(cat("grudge", true)[0]), "Gunther in Brunnen curses your company's name") && has(plain(cat("grudge", true)[0]), "more than curse"));
	foe.HomeID = far.getID();
	foe.Bounty <- { AttackDay = 4, PlacedDay = 1, Warned = false, Value = 1000, Hunter = "Black Ulf", Company = "", Strikes = 0, Honorable = false };
	check("D88 warrant: travels any distance; free gives no name", cat("warrant", false).len() == 1 && !has(plain(cat("warrant", false)[0]), "Gunther") && cat("grudge", true).len() == 0);
	local wr = cat("warrant", true)[0];
	check("D88 warrant, paid: who, how much and who carries it", has(plain(wr), "Gunther has sworn 1000 crowns on your company's head. A blade called Black Ulf carries the warrant."));
	check("D88 warrant: the crown icon", has(wr.Text, "[img]gfx/ui/tooltips/money.png[/img]"));
	fence.Favor = 30.0;
	check("D88 warrant, with a friend: when they come", has(plain(cat("warrant", true)[0]), "within 3 days"));
	fence.Favor = 0.0;
	foe.Bounty = null;
	foe.Favor = 0.0;
	m.State.Ranks <- { f1 = { Rank = 2, SponsorUID = -1, Day = 1, BelowSince = -1 } };
	check("D88 rank: nothing while the house is content", cat("rank", true).len() == 0);
	m.State.Ranks.f1.BelowSince = -2;
	local rk = cat("rank", true);
	check("D88 rank: the title and the days left", rk.len() == 1 && has(plain(rk[0]), "won't be the Retained Company of House 1 much longer") && has(plain(rk[0]), "within 4 days"));
	m.State.Ranks = {};

	// Summons, power, troubles, famed arms, news.
	victim.Summons <- { Until = 4, Town = here.getID() };
	check("D88 summons", plain(cat("summons", false)[0]) == "Emich has been asking after your company here. He'll wait 3 days more, no longer.");
	victim.Summons = null;
	plotter.Influence = 90.0;
	victim.Influence = 5.0;
	local pw = cat("power", true);
	local pwText = "";
	foreach (r in pw)
		pwText += plain(r) + "\n";
	check("D88 power: the mighty, the fallen and the one who runs the town", has(pwText, "Raban's word is law in Brunnen") && has(pwText, "Emich is all but finished in this town") && has(pwText, "Nothing much moves in this town without"));
	check("D88 power, free: no word on who runs the town", cat("power", false).filter(@(_i, _r) _r.Key.find("top:") == 0).len() == 0);
	plotter.Influence = 50.0;
	victim.Influence = 50.0;
	near.Sits = [{ getID = @() "situation.greenskins", getName = @() "Greenskins (x0)", m = { Name = "Greenskins" } }, { getID = @() "situation.good_harvest", getName = @() "Good Harvest", m = { Name = "Good Harvest" } }];   // Reforged's "(x0)" must not show (sweep 4)
	local nearElder = at(mk(2, "elder"), near, "Bertha");
	local tr = cat("trouble", true);
	check("D88 trouble: only hardships a win can answer", tr.len() == 1 && has(plain(tr[0]), "Brunnen is suffering: greenskins. Beat what's behind it"));
	fence.Favor = 30.0;
	check("D88 trouble, with a friend: who it is hurting", has(plain(cat("trouble", true)[0]), "Bertha is losing sway by the day"));
	fence.Favor = 0.0;
	near.Sits = [];
	local hadServices = "Services" in ::Contacts;
	if (!hadServices)
		::Contacts.Services <- {};
	local realFamed = ::Contacts.Hunts.famedTarget;
	local lair = { getID = @() 555, getName = @() "Secret Hollow", getFaction = @() 7, getTile = @() near.getTile() };
	::Contacts.Hunts.famedTarget = function( _town ) { return { Location = lair, Item = { getID = @() "weapon.named_sword", m = {} }, Distance = 10 }; };
	local fm0 = plain(cat("famed", false)[0]);
	local fm1 = plain(cat("famed", true)[0]);
	check("D88 famed arms, free: a direction and no more", has(fm0, "off to the east") && !has(fm0, "Secret Hollow") && !has(fm0, "sword"));
	check("D88 famed arms, paid: who holds what, never where", has(fm1, "House 7, off to the east, keep a sword with a name") && !has(fm1, "Secret Hollow") && has(fm1, "huntmaster"));
	::Contacts.Hunts.famedTarget = realFamed;
	if (!hadServices)
		delete ::Contacts.Services;
	::Contacts.Chronicle.add({ K = "custom", A = victim.UID, T = "Emich has fallen from grace. Few listen to him now." });
	::Contacts.Chronicle.add({ K = "custom", A = farWant.UID, T = "Fara did something far away." });
	local nw = cat("news", false);
	check("D88 news: the region's, not the world's", nw.len() == 1 && plain(nw[0]) == "Have you heard? Emich has fallen from grace. Few listen to him now.");
	check("D88 news: the name is highlighted", has(nw[0].Text, "[color=" + R.Cfg.Colors.Person + "]Emich[/color]"));
	R.tell(nw[0], x(false));
	check("D88 news: told once", cat("news", false).len() == 0);
	m.State.Chronicle = [];

	// Choosing: weights, repeats, and the old entry point.
	check("D88 choose: nothing from nothing", R.choose([]) == null);
	::Math.rand = function( _a, _b ) { return _b; };
	check("D88 choose: the roll walks the weights", R.choose([{ W = 1.0 }, { W = 3.0, Last = true }]).W == 3.0);
	::Math.rand = function( _a, _b ) { return _a; };
	check("D88 choose: a low roll takes the first", R.choose([{ W = 1.0 }, { W = 3.0 }]).W == 1.0);
	::Math.rand = realRand;
	R.st().Heard = {};
	victim.Want <- { Type = "medicine", Count = 3, ExpiresDay = 9 };
	foe.Bounty <- { AttackDay = 4, PlacedDay = 1, Warned = false, Value = 500, Hunter = "Black Ulf", Company = "Iron Crows", Strikes = 0, Honorable = false };
	local all = R.candidates(x(true));
	local total = 0.0;
	local byCat = {};
	foreach (r in all)
	{
		byCat[r.Cat] <- (r.Cat in byCat ? byCat[r.Cat] : 0.0) + r.W;
		check("D88 every rumor is free of template characters: " + r.Key, r.Text.find("%") == null && r.Text.find("{") == null && r.Text.find("|") == null);
	}
	check("D88 weights: a warrant outweighs a want", ("warrant" in byCat) && ("want" in byCat) && byCat.warrant > byCat.want);
	check("D88 weights: a category shares its weight among its rumors", byCat.warrant == R.Cfg.Weights.warrant);
	local first = ::Contacts.Chronicle.rumorFor(here, true);
	check("D88 the Chronicle's old entry point returns plain text", first != null && first.find("[") == null);
	local told = 1;
	while (R.pick(here, true) != null)
		told++;
	check("D88 repeats: every rumor is told once, then the tavern runs dry", told == all.len() && R.candidates(x(true)).len() == 0);
	local realDays = ::World.getTime;
	::World.getTime = function() { return { Days = 1 + R.Cfg.RepeatDays }; };
	check("D88 repeats: after a while they come round again", R.candidates(x(true)).len() != 0);
	::World.getTime = realDays;
	R.st().Heard = {};

	// The tavern hook.
	local tavern = { m = { LastRumor = "", RumorsGiven = 1, MV_LastRumorFlag = "MV_LastRumorFlag" }, getSettlement = @() here, buildText = @(_t) _t };
	local realPaid = R.Cfg.PaidChance;
	R.Cfg.PaidChance = 100;
	local out = R.onRumor(tavern, true, "vanilla", "");
	check("D88 hook: our rumor, in the patrons' voice", out != "vanilla" && has(out, "The patrons nod approvingly.\n\n[color=#bcad8c]\"") && has(out, "\"[/color]\n\n"));
	check("D88 hook: remembered as the last rumor, for Modular Vanilla too", tavern.m.LastRumor == out && here.Flags.MV_LastRumorFlag == out);
	check("D88 hook: the same rumor again is left alone", R.onRumor(tavern, false, out, out) == out);
	tavern.m.RumorsGiven = 4;
	check("D88 hook: nothing after three rounds", R.onRumor(tavern, true, "enough", out) == "enough");
	tavern.m.RumorsGiven = 1;
	check("D88 hook: vanilla's refusal stands", R.onRumor(tavern, true, null, out) == null);
	R.Cfg.PaidChance = 0;
	check("D88 hook: vanilla when the roll says so", R.onRumor(tavern, true, "vanilla", out) == "vanilla");
	R.Cfg.PaidChance = 100;
	fence.Favor = 30.0;
	check("D88 hook: a friend at the bar is the one who opens mouths", has(::Contacts.UI.plainText(R.onRumor(tavern, true, "vanilla", out)), "Sly's people at the bar make room"));
	// Hardened: more rounds, and a heading that isn't part of LastRumor.
	R.st().Heard = {};
	tavern.HD_getMaximumRumors <- @() 5;
	tavern.m.RumorsGiven = 5;
	tavern.m.LastRumor = "vanilla";
	local hd = R.onRumor(tavern, true, "[Rumors Given: 5/5]\nvanilla", out);
	check("D88 Hardened: our rumor on the fifth round, under its heading", hd.find("[Rumors Given: 5/5]\n") == 0 && hd.find("vanilla") == null && tavern.m.LastRumor == hd.slice(20));
	local again = "[Rumors Given: 5/5]\n" + tavern.m.LastRumor;
	check("D88 Hardened: the same rumor again is left alone", R.onRumor(tavern, false, again, tavern.m.LastRumor) == again);
	delete tavern.HD_getMaximumRumors;
	tavern.m.RumorsGiven = 1;
	fence.Favor = 0.0;
	R.st().Heard = {};
	foreach (c in m.State.Contacts)
	{
		c.Want <- null;
		c.Bounty <- null;
		c.Known = true;
	}
	local realFree = R.Cfg.FreeChance;
	R.Cfg.FreeChance = 100;
	tavern.m.LastRumor = "";
	check("D88 hook: vanilla when there is nothing to tell", R.candidates(x(false)).len() == 0 && R.onRumor(tavern, false, "vanilla", "") == "vanilla" && tavern.m.LastRumor == "");
	R.Cfg.FreeChance = realFree;
	R.Cfg.PaidChance = realPaid;
	check("D88 no category threw", R.Errors == 0);

	::World.getEntityByID = realByID;
	::World.EntityManager.getSettlements = realSettlements;
	m.getEntity = realEntity;
}

// --- bug sweep: trimming tables without table.keys() (absent in the game's Squirrel)
{
	local t = { a = 5, b = 1, c = 9, d = 3 };
	::Contacts.Manager.trimTable(t, 2);
	check("sweep: trimTable keeps the newest", t.len() == 2 && ("a" in t) && ("c" in t));
}

// --- bug sweep: a Duke's usual level isn't flattened by world events
{
	local duke = mk(1, "lord");
	duke.Influence = 80.0; duke.InfluenceBase = 80.0;
	m.addInfluence(duke.UID, 2.0, "an offer done by others", false);
	check("sweep: a world gain doesn't pull a Duke's usual level down", duke.InfluenceBase >= 80.0);
	m.addInfluence(duke.UID, -2.0, "a lost patrol", false);
	check("sweep: a world loss moves it a little, not to base +12", duke.InfluenceBase > 79.0 && duke.InfluenceBase < 80.0);
}

// --- bug sweep 2: AI battles are scored though the loser leaves the combat a tick before it ends
{
	local F = ::Contacts.Feuds;
	local realOwner = ::Contacts.Battle.ownerOf;
	local realAllied = ::World.FactionManager.isAllied;
	local lord = mk(1, "lord");
	local elder = mk(2, "elder");
	lord.Influence = 40.0; elder.Influence = 40.0;
	local party = function( _id, _fid, _owner ) { local a = { v = true }; return { Owner = _owner, getID = @() _id, getFaction = @() _fid, getName = @() "P" + _id, isAlive = @() a.v, kill = function() { a.v = false; } }; };
	::Contacts.Battle.ownerOf = function( _p ) { return "Owner" in _p && _p.Owner != null ? _p.Owner : null; };
	F.Watch = [];
	local patrol = party(901, 1, lord);
	local beasts = party(902, 9, null);
	F.afterCombatUpdate([{ ID = 5, Factions = { [1] = [patrol], [9] = [beasts] } }]);
	beasts.kill();
	F.afterCombatUpdate([{ ID = 5, Factions = { [1] = [patrol], [9] = [] } }]);   // the loser leaves first
	local i0 = lord.Influence;
	F.afterCombatUpdate([]);                                                       // then the combat ends
	check("sweep 2: an AI battle won against beasts is scored", lord.Influence > i0);
	// Allies who fall beside the winners aren't "beaten" by them.
	::World.FactionManager.isAllied = function( a, b ) { return a == b || (a <= 2 && b <= 2); };
	local patrol2 = party(911, 1, lord);
	local militia = party(912, 2, elder);
	local beasts2 = party(913, 9, null);
	F.afterCombatUpdate([{ ID = 6, Factions = { [1] = [patrol2], [2] = [militia], [9] = [beasts2] } }]);
	militia.kill(); beasts2.kill();
	F.afterCombatUpdate([{ ID = 6, Factions = { [1] = [patrol2] } }]);
	local e0 = elder.Influence;
	local l0 = lord.Influence;
	F.afterCombatUpdate([]);
	check("sweep 2: a fallen ally isn't charged as beaten", elder.Influence == e0);
	check("sweep 2: the winner is credited once for the beasts", lord.Influence > l0 && lord.Influence - l0 < 3.0);
	::Contacts.Battle.ownerOf = realOwner;
	::World.FactionManager.isAllied = realAllied;
	F.Watch = [];
}

// --- bug sweep 2: nobody the company hasn't met is named (Chronicle, names in texts)
{
	local fence = mk(1, "fence");
	fence.Known = false;
	local lord = mk(1, "lord");
	lord.Known = false;
	local e = { K = "custom", A = fence.UID, B = -1, AN = fence.Name, BN = "", AK = false, BK = false, AP = false, BP = false, S = -1, T = "x" };
	check("sweep 2: a Chronicle entry naming an unmet fence stays hidden", !::Contacts.Chronicle.isVisible(e));
	fence.Known = true;
	check("sweep 2: once met, the entry can show", ::Contacts.Chronicle.isVisible(e));
	local stranger = mk(1, "fence");
	stranger.Known = false;
	check("sweep 2: an unmet fence is 'someone', an unmet lord is named", m.shownName(stranger) == "someone" && m.shownName(lord) == lord.Name);
}

// --- bug sweep 2: the state is saved packed into a few flags, and comes back exactly
{
	local P = ::Contacts.Pack;
	local deepEq = null;
	deepEq = function( _a, _b ) {
		if (typeof _a != typeof _b)
			return false;
		if (typeof _a == "float")
			return ::fabs(_a - _b) < 0.000002;
		if (typeof _a == "array")
		{
			if (_a.len() != _b.len()) return false;
			foreach (i, x in _a) if (!deepEq(x, _b[i])) return false;
			return true;
		}
		if (typeof _a == "table")
		{
			local n = 0;
			foreach (k, x in _a) { n++; if (!(k in _b) || !deepEq(x, _b[k])) return false; }
			foreach (k, x in _b) n--;
			return n == 0;
		}
		return _a == _b;
	};
	local sample = { a = 1, b = -2.5, c = "x;y:z \"quoted\" T3:", d = [1, 2.25, null, true, false, "", [], {}], e = { [7] = "seven", nested = { deep = [{ q = 0.000001 }] } } };
	check("sweep 2: pack round-trips every kind of value", deepEq(sample, P.decode(P.encode(sample))));
	// The real thing: a generated state with links, memories and wants.
	local st = m.State;
	local back = P.decode(P.encode(st));
	check("sweep 2: a whole state round-trips", deepEq(st, back));
	// Through flags, in chunks.
	local store = {};
	local flags = { set = function( k, v ) { store[k] <- v; }, get = function( k ) { return store[k]; }, has = function( k ) { return k in store; }, remove = function( k ) { delete store[k]; } };
	P.ChunkSize = 50;
	local chars = P.save("T", sample, flags);
	local nFlags = store.len();
	local again = P.load("T", null, flags);
	P.ChunkSize = 4000;
	check("sweep 2: saved in chunks and read back, flags removed", deepEq(sample, again) && nFlags == (chars + 49) / 50 + 1 && store.len() == 0);
}

// --- sweep 3
{
	local P = ::Contacts.Pack;
	// Non-finite floats are stored as 0 and read back; a cut never falls inside a multi-byte character.
	local inf = 1e300 * 1e300;
	local back = P.decode(P.encode({ a = inf, b = 1.5 }));
	check("sweep 3: a non-finite float saves as 0 and loads", back.a == 0.0 && back.b == 1.5);
	local store = {};
	local flags = { set = function( k, v ) { store[k] <- v; }, get = function( k ) { return store[k]; }, has = function( k ) { return k in store; }, remove = function( k ) { delete store[k]; } };
	P.ChunkSize = 7;
	local text = "J\xc3\xb6rg \xc3\xbcber M\xc3\xbcller";
	P.save("U", { name = text }, flags);
	local cutOk = true;
	foreach (k, v in store)
		if (typeof v == "string" && v.len() > 0 && (v[0] & 0xC0) == 0x80) cutOk = false;
	local u = P.load("U", null, flags);
	P.ChunkSize = 4000;
	check("sweep 3: chunks never start inside a character, and the text comes back", cutOk && u.name == text);
	// Food wants count by amount, a full sack being 25.
	local realFood = ::Contacts.Stash.foodItems;
	::Contacts.Stash.foodItems = function() { return [{ getAmount = @() 3.0 }, { getAmount = @() 2.0 }, { getAmount = @() 25.0 }, { getAmount = @() 30.0 }]; };
	check("sweep 3: food counts by amount (60 units = 2 sacks, not 4 items)", ::Contacts.Stash.foodSacks() == 2);
	::Contacts.Stash.foodItems = realFood;
	// Wants of people the company hasn't met don't take a slot.
	local before = ::Contacts.Life.countActiveWants();
	local stranger = mk(2, "elder");
	stranger.Known = false;
	stranger.Want <- { Type = "food", Count = 4, ExpiresDay = 99 };
	check("sweep 3: an unmet contact's want doesn't count toward the cap", ::Contacts.Life.countActiveWants() == before);
	stranger.Want = null;
	// A known link to someone never met isn't listed.
	local elder = mk(2, "elder");
	local fence = mk(2, "fence");
	fence.Known = false;
	m.addLink(elder.UID, fence.UID, -40);
	m.State.Links[m.linkKey(elder.UID, fence.UID)].Known = true;
	local named = false;
	foreach (l in ::Contacts.UI.knownLinks(elder)) named = named || l.Contact.UID == fence.UID;
	check("sweep 3: 'people they know' leaves out someone never met", !named && ::Contacts.UI.getContactTooltip(fence.UID) == null);
	// Chronicle: town-local news isn't dropped the moment it's written once 40 entries are visible.
	local C = ::Contacts.Chronicle;
	local l = C.list();
	l.clear();
	for (local i = 0; i < C.Max; i++)
		l.push({ D = 1, K = "conquest", A = -1, B = -1, AN = "", BN = "", AK = false, BK = false, AP = false, BP = false, S = -1, V = 0, T = "x" + i, W = "" });
	C.add({ K = "custom", S = 4242, T = "A raid near town" });
	local kept = false;
	foreach (e in l) kept = kept || e.T == "A raid near town";
	check("sweep 3: fresh town news survives a full Chronicle", kept && l.len() == C.Max);
	l.clear();
}

// --- decided after bug sweep 2: your side in a feud is the one your successful work helped most
{
	local F = ::Contacts.Feuds;
	local f = { ID = 99, A = 1, B = 2, Score = 0.0, PlayerSide = 0, Pushed = 0.0, Helped = 0.0, Type = "trade" };
	F.push(f, -10.0, 1);   // failed a job for A
	check("sweep 2: a failed job doesn't make you a backer", f.PlayerSide == 0);
	F.push(f, 20.0, 1);    // one success for A
	F.push(f, -20.0, -1);  // then two for B
	F.push(f, -20.0, -1);
	check("sweep 2: switching sides counts: you back the side you helped most", f.PlayerSide == -1);
}

// --- Hardened and Crock Pot (0.21.0)
{
	local T = ::Const.FactionType;
	local fac = function( _type, _m = null ) { return { m = _m == null ? {} : _m, getType = @() _type }; };
	local village = fac(T.OrientalCityState, { CP_VizierCount = 2 });
	local city = fac(T.OrientalCityState);
	check("Crock Pot's southern village is a village", m.kindOf(village) == T.Settlement && m.rosterArchetype(village) == "elder" && m.rosterSize(village) == 2);
	check("a city-state is still one", m.kindOf(city) == T.OrientalCityState && m.rosterArchetype(city) == "vizier" && m.rosterSize(city) == 4);
	check("no ranks from a village", !::Contacts.Ranks.isCityState(village) && ::Contacts.Ranks.ladderOf(village) == null && ::Contacts.Ranks.ladderOf(city) != null);

	// Second contract: one more than the house keeps open for others.
	check("vanilla: two contracts at rank 2", ::Contacts.Ranks.contractLimit(fac(T.NobleHouse)) == 2);
	local hd = fac(T.NobleHouse);
	hd.HD_getMaxConcurrentContracts <- @() 3;
	check("Hardened: four contracts at rank 2", ::Contacts.Ranks.contractLimit(hd) == 4);

	// The rival company's name.
	local names = "MercenaryCompanyNames" in ::Const.Strings ? ::Const.Strings.MercenaryCompanyNames : null;
	::Const.Strings.MercenaryCompanyNames <- ["%randomname%'s Fellowship"];
	::Const.Strings.CharacterNames <- ["Ulf"];
	if (!("String" in ::MSU)) ::MSU.String <- {};
	local had = "replace" in ::MSU.String ? ::MSU.String.replace : null;
	::MSU.String.replace <- function( _s, _a, _b ) { local i = _s.find(_a); return i == null ? _s : _s.slice(0, i) + _b + _s.slice(i + _a.len()); };
	local st = ::Contacts.Intrigue.st();
	local rivals = st.Rivals;
	st.Rivals = [];
	check("a company name template is filled in", ::Contacts.Intrigue.rival().Name == "Ulf's Fellowship");
	st.Rivals = [{ Name = "%randomname%'s Watch", Ties = {} }];
	check("a raw name from an older save is mended", ::Contacts.Intrigue.rival().Name == "Ulf's Watch");
	st.Rivals = rivals;
	if (names != null) ::Const.Strings.MercenaryCompanyNames = names;
	if (had != null) ::MSU.String.replace = had;

	// Asked-for work is always on the town's list; other hidden offers stay hidden.
	local offer = function( _id, _asked, _home, _origin = null ) {
		return { m = { Flags = { has = @(_f) _asked && _f == "Contacts.Asked" } }, getID = @() _id, getHome = @() _home == null ? null : { getID = @() _home }, getOrigin = @() _origin == null ? null : { getID = @() _origin } };
	};
	local a = offer(1, true, 5), b = offer(2, false, 5), c = offer(3, true, 6), d = offer(4, true, null), e = offer(5, true, 5), g = offer(6, true, null, 5);
	local town = { getID = @() 5, getFactions = @() [1] };
	local getFaction = ::World.FactionManager.getFaction;
	::World.FactionManager.getFaction = function( _id ) { return { getContracts = @() [a, b, c, d, e, g] }; };
	local shown = [e];
	::Contacts.Contracts.addAskedOffers(town, shown);
	::World.FactionManager.getFaction = getFaction;
	// a: this town's; d: a house's job, listed in all its towns; not b (not asked for), c (another town's), g (about this town).
	check("asked-for work is listed, once, where vanilla would list it", shown.len() == 3 && shown[0] == e && shown[1] == a && shown[2] == d);

	// Ranks with Hardened: only a fight you chose costs them, and only once the battle is over.
	local K = ::Contacts.Ranks, enemy = false, contract = null;
	local house = { m = {}, getID = @() 1, getName = @() "House 1", getType = @() T.NobleHouse, isTemporaryEnemy = @() enemy };
	local fm = ::World.FactionManager.getFaction, hadC = "Contracts" in ::World ? ::World.Contracts : null;
	::World.FactionManager.getFaction = function( _id ) { return house; };
	::World.Contracts <- { getActiveContract = @() contract };
	local reconcile = K.reconcile;
	K.reconcile = function() {};
	::Hardened <- {};
	K.setRank(house, 3);
	K.beforeRelation(house, -5.0, "Attacked them");
	K.afterBattle();
	check("Hardened: their patrol came for you, no rank lost", K.get(1) == 3);
	enemy = true; contract = {};
	K.beforeRelation(house, -5.0, "Attacked them");
	K.afterBattle();
	check("Hardened: a contract sent you, no rank lost", K.get(1) == 3);
	K.Clicked = 1;
	K.beforeRelation(house, -5.0, "Attacked them");
	check("Hardened: you chose it, but nothing changes before the battle is over", K.get(1) == 3);
	K.afterBattle();
	check("Hardened: you chose it, the rank is gone", K.get(1) == 0 && K.Clicked == -1);
	delete getroottable().Hardened;
	K.setRank(house, 3);
	K.beforeRelation(house, -50.0, "Attacked them");
	check("without Hardened a rank is lost at once, as before", K.get(1) == 0);
	K.reconcile = reconcile;
	::World.FactionManager.getFaction = fm;
	if (hadC != null) ::World.Contracts = hadC; else delete ::World.Contracts;

	// Whose raid was it?
	local B = ::Contacts.Battle, kind = "isKindOf" in ::getroottable() ? ::isKindOf : null, hadC2 = "Contracts" in ::World ? ::World.Contracts : null;
	::isKindOf <- function( _o, _k ) { return _o.kind == _k; };
	::World.Contracts <- { getActiveContract = @() contract };
	contract = null;
	local farm = { kind = "attached_location", getSettlement = @() { getID = @() 5 } };
	local snap = function( _allied ) { return { Parties = [{ Allied = _allied, IsLocation = true, Party = { get = @() farm } }] }; };
	B.InPlayerBattle = true;
	B.PendingSnap = snap(false);
	check("the company raided this town's farm", B.raidedByUs(town) && !B.raidedByUs({ getID = @() 6 }));
	contract = { getType = @() "contract.raze_attached_location" };
	check("not on the raze contract", !B.raidedByUs(town));
	contract = null;
	B.PendingSnap = snap(true);
	check("defending a farm that falls isn't a raid", !B.raidedByUs(town));
	B.InPlayerBattle = false;
	B.PendingSnap = null;
	if (kind != null) ::isKindOf = kind; else delete getroottable().isKindOf;
	if (hadC2 != null) ::World.Contracts = hadC2; else delete ::World.Contracts;

	check("a company in a sentence", ::Contacts.Intrigue.company("Iron Crows") == "the Iron Crows" && ::Contacts.Intrigue.company("Iron Crows", true) == "The Iron Crows" && ::Contacts.Intrigue.company("Ulf's Watch", true) == "Ulf's Watch");
}

print(fails == 0 ? "ALL PASS\n" : fails + " FAILED\n");
if (fails != 0)
	throw "headless tests failed";
