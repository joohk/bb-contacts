// M4 pass 2, slice 2a: the battlefield. Who you fight now matters to the people who know you (#1 fights near towns, #2 every warband has an owner, #3 whose men you kill / fight beside, Writ; plumbing PB, PC).

::Contacts.Battle <- {
	CurrentAction = null,   // runtime: the faction action running right now (party stamps read it)
	Record = {},            // runtime: party ID -> { Killed, ByPlayer } for the battle being fought
	KilledFactions = {},    // runtime: faction ID -> enemies of it killed with no world party (scripted fights; intel)
	InPlayerBattle = false, // runtime: set while vanilla closes the player's battle (party losses there are ours)
	PendingSnap = null,     // runtime: the player's battle waiting to be scored (sweep 3: before an Ironman autosave)

	function cfg()
	{
		return ::Contacts.Config.Battle;
	}

	// ---------------------------------------------------------------- party stamps (PB)
	function onActionExecute( _action )
	{
		local id = _action.getID();
		if (!(id in ::Contacts.PartyKinds))
		{
			this.CurrentAction = null;
			return;
		}
		local k = ::Contacts.Contracts;
		local home = k.getM(_action, "Start");
		if (::MSU.isNull(home))
			home = k.getM(_action, "Settlement");
		this.CurrentAction = { Kind = ::Contacts.PartyKinds[id], Home = ::MSU.isNull(home) ? null : home };
	}

	function onPartySpawned( _faction, _party, _tile )
	{
		local a = this.CurrentAction;
		local m = ::Contacts.Manager;
		if (a == null || m.State == null || ::MSU.isNull(_party) || !m.isContactFaction(_faction))
			return;
		local home = a.Home;
		if (home == null)
			home = this.nearestSettlementOf(_faction, _tile);
		local owner = this.pickOwner(_faction, a.Kind, home);
		if (owner == null)
			return;
		local flags = _party.getFlags();
		flags.set("Contacts.Owner", owner.UID);
		flags.set("Contacts.Kind", a.Kind);
		flags.set("Contacts.From", home == null ? -1 : home.getID());
	}

	// Parties that existed before contacts did (world creation, or the mod added mid-campaign) get owners too,
	// guessed from what vanilla already marks on them.
	function stampExistingParties()
	{
		local m = ::Contacts.Manager;
		local n = 0;
		foreach (f in ::World.FactionManager.getFactions())
		{
			if (f == null || !m.isContactFaction(f))
				continue;
			foreach (u in f.getUnits())
			{
				if (::MSU.isNull(u) || !u.isAlive() || u.getFlags().has("Contacts.Owner"))
					continue;
				local name = u.getName();
				local kind = u.getFlags().get("IsCaravan") == true ? "caravan"
					: (name.find("Militia") != null ? "militia"
					: (name.find("Peasant") != null || name.find("Refugee") != null ? "peasants"
					: (name.find("Company") != null ? "patrol" : "troops")));
				this.CurrentAction = { Kind = kind, Home = null };
				this.onPartySpawned(f, u, u.getTile());
				this.CurrentAction = null;
				n += u.getFlags().has("Contacts.Owner") ? 1 : 0;
			}
		}
		if (n > 0)
			::Contacts.Debug.log("Stamped " + n + " existing parties with owners");
	}

	function nearestSettlementOf( _faction, _tile )
	{
		local best = null;
		local bestDist = 0;
		foreach (s in _faction.getSettlements())
		{
			if (!::Contacts.Manager.isAlive(s))
				continue;
			local d = s.getTile().getDistanceTo(_tile);
			if (best == null || d < bestDist)
			{
				best = s;
				bestDist = d;
			}
		}
		return best;
	}

	function pickOwner( _faction, _kind, _home )
	{
		local m = ::Contacts.Manager;
		local fid = _faction.getID();
		local hid = _home == null ? -1 : _home.getID();
		foreach (arch in ::Contacts.PartyOwners[_kind])
		{
			local any = arch == "lord" || arch == "vizier";
			local best = null;
			foreach (c in m.State.Contacts)
			{
				if (c.Archetype != arch || (!any && c.HomeID != hid) || (any && c.FactionID != fid))
					continue;
				if (best == null || c.Influence > best.Influence)
					best = c;
			}
			if (best != null)
				return best;
		}
		return null;
	}

	function ownerOf( _party )
	{
		if (::MSU.isNull(_party))
			return null;
		local flags = _party.getFlags();
		if (!flags.has("Contacts.Owner"))
			return null;
		local uid = flags.get("Contacts.Owner");
		local c = ::Contacts.Manager.getContact(uid);
		if (c == null && uid >= 0)
		{
			// The owner died: their heir takes over the men (bug sweep 2). Re-stamped once so the scan isn't repeated.
			c = ::Contacts.Documents.resolveUID(uid);
			flags.set("Contacts.Owner", c == null ? -1 : c.UID);
		}
		return c;
	}

	// "Ulrich the Castellan's men, out of Redwall Keep" (map tooltip, council #19 / #2).
	function describeParty( _party )
	{
		local c = this.ownerOf(_party);
		if (c == null)
			return null;
		local flags = _party.getFlags();
		local kind = flags.has("Contacts.Kind") ? flags.get("Contacts.Kind") : "troops";
		local noun = kind in ::Contacts.PartyNouns ? ::Contacts.PartyNouns[kind] : "men";
		local from = flags.has("Contacts.From") ? ::World.getEntityByID(flags.get("Contacts.From")) : null;
		local where = ::Contacts.Manager.isAlive(from) ? ", out of " + from.getName() : "";
		if (!c.Known)
			return "They answer to someone in " + ::Contacts.Debug.homeName(c) + " you haven't met";
		return c.Name + "'s " + noun + where;
	}

	// ---------------------------------------------------------------- battle record (PC)
	// Whether the company made this kill. Bleeding and other damage over time report the victim (or nobody) as the
	// killer, and in Reforged they are a main way to kill; in a tactical fight an enemy dying that way is the
	// company's work (bug sweep: such kills lost champion bounties).
	function byCompany( _actor, _killer )
	{
		if (_killer != null && !::MSU.isNull(_killer) && _killer.getID() != _actor.getID())
			return _killer.isPlayerControlled();
		if (!::Tactical.isActive())
			return false;
		try { return !_actor.isAlliedWithPlayer(); } catch (e) { return false; }
	}

	function onActorKilled( _actor, _killer )
	{
		if (::Contacts.Manager.State == null)
			return;
		::Contacts.safeCall("champion kill", @() ::Contacts.Champions.onActorKilled(_actor, _killer));   // M5 #17
		local wt = _actor.getWorldTroop();
		if (wt == null || !("Party" in wt) || wt.Party == null || wt.Party.isNull())
		{
			this.countKilledType(_actor);
			return;
		}
		local id = wt.Party.getID();
		if (!(id in this.Record))
			this.Record[id] <- { Killed = 0, ByPlayer = 0 };
		this.Record[id].Killed++;
		if (this.byCompany(_actor, _killer))
			this.Record[id].ByPlayer++;
	}

	// Before vanilla closes the battle: what was in it, and on which side.
	function snapshot( _parties )
	{
		local ret = [];
		local player = ::World.State.getPlayer();
		foreach (p in _parties)
		{
			if (::MSU.isNull(p))
				continue;
			ret.push({
				Party = ::MSU.asWeakTableRef(p),
				ID = p.getID(),
				Name = ::Contacts.UI.plainText(p.getName()),   // Reforged party names carry tooltip markup
				Faction = p.getFaction(),
				Allied = p.isAlliedWithPlayer(),
				IsLocation = p.isLocation(),
				Owner = this.ownerOf(p),
				IsCaravan = p.getFlags().get("IsCaravan") == true,
				From = p.getFlags().has("Contacts.From") ? p.getFlags().get("Contacts.From") : -1,
				Tile = p.getTile()
			});
		}
		return { Parties = ret, PlayerTile = player == null ? null : player.getTile() };
	}

	// Did the company, in the battle just ending, fight a farm or workshop of this town? Defending one that falls anyway
	// isn't a raid, and "make it look like brigands did it" keeps its own account (the contract's).
	function raidedByUs( _town )
	{
		if (!this.InPlayerBattle || this.PendingSnap == null)
			return false;
		local active = ::World.Contracts.getActiveContract();
		if (active != null && active.getType() == "contract.raze_attached_location")
			return false;
		foreach (p in this.PendingSnap.Parties)
		{
			if (p.Allied || !p.IsLocation || ::MSU.isNull(p.Party))
				continue;
			local place = p.Party.get();
			if (::isKindOf(place, "attached_location") && !::MSU.isNull(place.getSettlement()) && place.getSettlement().getID() == _town.getID())
				return true;
		}
		return false;
	}

	// Scripted fights: the enemy's faction type, when it is a real world faction (the generic "enemy" of events
	// tells nothing).
	function countKilledType( _actor )
	{
		local fid = _actor.getFaction();
		if (fid == ::Const.Faction.Player || fid == ::Const.Faction.PlayerAnimals || fid == ::Const.Faction.Enemy)
			return;
		if (::World.FactionManager.getFaction(fid) == null || ::World.FactionManager.isAlliedWithPlayer(fid))
			return;
		this.KilledFactions[fid] <- (fid in this.KilledFactions ? this.KilledFactions[fid] : 0) + 1;
	}

	// Intel (decided 2026-12-10): what the battle's loot is intel on. { Cat, House } or null.
	function lootIntel()
	{
		local p = this.beatenParty();
		local fid = -1;
		if (p != null)
		{
			if (p.isLocation() && p.isLocationType(::Const.World.LocationType.Unique))
				return { Cat = "legendary", House = -1 };
			fid = p.getFaction();
		}
		else
		{
			local most = 0;
			foreach (id, n in this.KilledFactions)
			{
				if (n > most)
				{
					fid = id;
					most = n;
				}
			}
		}
		local f = fid == -1 ? null : ::World.FactionManager.getFaction(fid);
		if (f == null)
			return null;
		local type = ::Contacts.Manager.kindOf(f);
		local house = fid;
		foreach (cat in ::Contacts.IntelOrder)
		{
			foreach (n in ::Contacts.IntelSources[cat].Factions)
			{
				if ((n in ::Const.FactionType) && ::Const.FactionType[n] == type)
					return { Cat = cat, House = cat == "soldiers" ? house : -1 };
			}
		}
		return null;
	}

	// The beaten party that lost the most men, while vanilla still holds the battle's parties.
	function beatenParty()
	{
		local parties = ::Contacts.Contracts.getM(::World.State, "PartiesInCombat", null);
		if (parties == null)
			return null;
		local best = null;
		local bestKilled = -1;
		foreach (p in parties)
		{
			if (::MSU.isNull(p) || p.isAlliedWithPlayer())
				continue;
			local id = p.getID();
			local killed = id in this.Record ? this.Record[id].Killed : 0;
			if (killed > bestKilled)
			{
				best = p;
				bestKilled = killed;
			}
		}
		return best;
	}

	// PE: "Brigand Raiders near Lydersted" or "Manfred the Younger's people near Lydersted": the beaten party
	// that lost the most men (tactical_state.gatherLoot).
	function lootSource()
	{
		local best = this.beatenParty();
		if (best == null)
			return null;
		local owner = this.ownerOf(best);
		local who = owner != null ? owner.Name + "'s people" : ::Contacts.UI.plainText(best.getName());
		local town = this.nearestTown(best.getTile(), 12);
		return town == null ? who : who + " near " + town.getName();
	}

	function nearestTown( _tile, _maxDist )
	{
		local best = null;
		local bestD = _maxDist + 1;
		foreach (s in ::World.EntityManager.getSettlements())
		{
			local d = s.getTile().getDistanceTo(_tile);
			if (d < bestD)
			{
				best = s;
				bestD = d;
			}
		}
		return best;
	}

	function isWild( _factionID )
	{
		local f = ::World.FactionManager.getFaction(_factionID);
		if (f == null)
			return false;
		foreach (n in this.cfg().WildFactions)
			if ((n in ::Const.FactionType) && f.getType() == ::Const.FactionType[n]) return true;
		return false;
	}

	function resolvePending()
	{
		::Contacts.safeCall("ranks after battle", @() ::Contacts.Ranks.afterBattle());
		local snap = this.PendingSnap;
		this.PendingSnap = null;
		if (snap != null)
			::Contacts.safeCall("battle resolve", @() ::Contacts.Battle.resolve(snap));
	}

	function resolve( _snap )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || _snap == null)
			return;
		::Contacts.safeCall("forget ai battle", @() ::Contacts.Feuds.forgetPlayerBattle(_snap));
		local cfg = this.cfg();
		local savedCaravan = ::World.Statistics.getFlags().get("LastCombatSavedCaravan") == true;
		local outerReport = m.Report;   // nest-safe: another report may be open (bug sweep)
		m.Report = [];
		local notes = [];
		local playerWon = true;
		local wildBeaten = null;
		local defended = null;
		local writsEarned = {};
		local thanked = {};   // owners already thanked for fighting beside them in this battle

		foreach (e in _snap.Parties)
		{
			if (!e.Allied && !e.Party.isNull() && e.Party.isAlive() && e.Party.getTroops().len() != 0)
				playerWon = false;   // known before any thanks are given (bug sweep)
		}
		foreach (e in _snap.Parties)
		{
			local alive = !e.Party.isNull() && e.Party.isAlive() && e.Party.getTroops().len() != 0;
			local rec = e.ID in this.Record ? this.Record[e.ID] : { Killed = 0, ByPlayer = 0 };
			if (!e.Allied && !alive && this.isWild(e.Faction))
				wildBeaten = e;
			// Writ: the house's enemies you beat earn the writ-giver's thanks.
			if (!e.Allied && !alive)
			{
				::Contacts.Feuds.onEnemiesBeaten(e.Faction);   // pass 3a: an elder's reprisal against raiders
				foreach (fid, w in ::Contacts.Writs.active())
				{
					if (fid != e.Faction && !::World.FactionManager.isAllied(fid, e.Faction))
						writsEarned[fid] <- (fid in writsEarned ? writsEarned[fid] : 0) + 1;
				}
			}
			local c = e.Owner;
			if (c == null)
				continue;
			if (!alive && (e.Allied || rec.ByPlayer == 0))
				::Contacts.safeCall("party lost", @() ::Contacts.Battle.partyLost(c, e.Name, e.IsCaravan, e.From));
			if (!e.Allied && rec.ByPlayer > 0)
			{
				local loss = ::Math.minf(cfg.KillFavorCap, cfg.KillFavor + cfg.KillFavorPerKill * rec.ByPlayer);
				m.addFavor(c.UID, -loss, "you killed " + rec.ByPlayer + " of their men", true);
				m.remember(c, format("You killed %d of their men", rec.ByPlayer), -loss);
				if (!alive)
					m.addInfluence(c.UID, cfg.DestroyedInfluence, "their " + e.Name + " destroyed by you");
				notes.push(c.UID);
			}
			else if (e.Allied && alive && playerWon && !(c.UID in thanked))
			{
				// Bug sweep: only a won fight counts (joining and retreating at once farmed this), once per owner.
				thanked[c.UID] <- true;
				local gain = (e.IsCaravan && savedCaravan) ? cfg.SavedCaravanFavor : cfg.BesideFavor;
				m.addFavor(c.UID, gain, e.IsCaravan && savedCaravan ? "you saved their caravan" : "you fought beside their men", true);
				m.remember(c, e.IsCaravan && savedCaravan ? "You saved their caravan" : "You fought beside their men", gain);
				notes.push(c.UID);
			}
		}

		// Council #1: a win near a town against bandits, beasts, greenskins or the dead is the town's win too.
		if (playerWon && wildBeaten != null && _snap.PlayerTile != null)
		{
			local town = null;
			local best = 0;
			foreach (s in ::World.EntityManager.getSettlements())
			{
				if (!m.isAlive(s))
					continue;
				local d = s.getTile().getDistanceTo(_snap.PlayerTile);
				if (d <= cfg.DefenseRadius && (town == null || d < best))
				{
					town = s;
					best = d;
				}
			}
			if (town != null)
			{
				defended = town;
				::Contacts.Chronicle.add({ K = "defended", S = town.getID(), T = wildBeaten.Name });
				local tid = town.getID();
				foreach (c in m.contactsWhere(@(_c) _c.HomeID == tid))
				{
					if (cfg.DefenseArchetypes.find(c.Archetype) == null)
						continue;
					m.addFavor(c.UID, cfg.DefenseFavor, "you drove off " + wildBeaten.Name + " near " + town.getName(), false);
					m.addInfluence(c.UID, cfg.DefenseInfluence, "the company drove off " + wildBeaten.Name);
					m.remember(c, "You drove off " + wildBeaten.Name + " near " + town.getName(), cfg.DefenseFavor);
					notes.push(c.UID);
				}
			}
		}

		// D86: troubles, trade wars and feuds.
		if (playerWon && _snap.PlayerTile != null)
		{
			local beaten = [];
			foreach (e in _snap.Parties)
			{
				local alive2 = !e.Party.isNull() && e.Party.isAlive() && e.Party.getTroops().len() != 0;
				if (!e.Allied && !alive2)
					beaten.push(e.Faction);
			}
			::Contacts.safeCall("troubles", @() ::Contacts.Battle.troubles(beaten, _snap.PlayerTile, notes));
		}
		::Contacts.safeCall("trade wars", @() ::Contacts.Battle.tradeAndFeuds(_snap, savedCaravan && playerWon, notes, playerWon));

		foreach (fid, n in writsEarned)
		{
			local giver = ::Contacts.Writs.onEnemiesBeaten(fid, n);
			if (giver != null)
				notes.push(giver);   // bug sweep 2: writ Favor was given silently
		}
		::Contacts.Writs.restoreRelations();

		local report = m.Report;
		m.Report = outerReport;
		this.Record = {};
		this.KilledFactions = {};
		// Shown when the change touched someone you know, with a face you know (bug sweep 2: an unmet contact's face
		// over an empty list).
		local face = [];
		foreach (uid in notes)
		{
			local c = m.getContact(uid);
			if (c != null && c.Known)
			{
				face.push(uid);
				break;
			}
		}
		if (report.len() != 0 && ::Contacts.UI.changeLines(report).len() != 0)
		{
			::Contacts.UI.queueNews({
				Title = "Word Travels",
				Text = defended != null
					? "Word of the fight near " + defended.getName() + " spreads. The people there won't soon forget who drove off the " + wildBeaten.Name + "."
					: "Word of the battle spreads. Some of the people who know the %companyname% take note.",
				Characters = face,
				List = [],
				Changes = report
			}, false);
		}
	}

	// A stamped party lost somewhere the company wasn't (AI battles, combat_manager).
	// ---------------------------------------------------------------- D86 troubles and trade wars
	function factionIs( _fid, _names )
	{
		local f = ::World.FactionManager.getFaction(_fid);
		if (f == null)
			return false;
		foreach (n in _names)
			if ((n in ::Const.FactionType) && f.getType() == ::Const.FactionType[n]) return true;
		return false;
	}

	// The troubles of _town that the beaten factions answer: a list of situations (or "crisis").
	function troublesAnswered( _town, _beaten )
	{
		local cfg = this.cfg();
		local ret = [];
		foreach (sit in _town.getSituations())
		{
			local id = sit.getID();
			if (!(id in cfg.TroubleSituations))
				continue;
			local who = cfg.TroubleSituations[id];
			foreach (fid in _beaten)
			{
				local hit = false;
				if (who.find("*") != null)
				{
					// Any enemy, but not the town's own side (bug sweep: attacking its militia "relieved" the siege).
					local owner = _town.getOwner();
					hit = owner == null || (fid != owner.getID() && !::World.FactionManager.isAllied(fid, owner.getID()));
				}
				else if (who.find("raider") != null)
				{
					local g = ::Contacts.Feuds.st().Grievances;
					local key = "s" + _town.getID();
					if (key in g)
						foreach (gr in g[key]) hit = hit || gr.By == fid;
					else
						hit = this.isWild(fid);   // no record of who raided it: any raiders will do
				}
				else
					hit = this.factionIs(fid, who);
				if (hit)
				{
					ret.push(sit);
					break;
				}
			}
		}
		local fm = ::World.FactionManager;
		if (fm.getGreaterEvilPhase() == ::Const.World.GreaterEvilPhase.Live)
		{
			foreach (name, who in cfg.TroubleCrises)
			{
				if (fm.getGreaterEvilType() != ::Const.World.GreaterEvilType[name])
					continue;
				foreach (fid in _beaten)
				{
					if (this.factionIs(fid, who))
					{
						ret.push("crisis");
						break;
					}
				}
			}
		}
		return ret;
	}

	// Beat what a town's hardship is about, within TroubleRadius: every contact there you know is grateful, those the
	// hardship hurt get some sway back, and the hardship's remaining days are cut. Once per town per few days.
	function troubles( _beaten, _tile, _notes )
	{
		if (_beaten.len() == 0)
			return;
		local m = ::Contacts.Manager;
		local cfg = this.cfg();
		local day = ::World.getTime().Days;
		local st = m.State;
		if (!("TroubleDays" in st) || st.TroubleDays == null)
			st.TroubleDays <- {};
		foreach (town in ::World.EntityManager.getSettlements())
		{
			if (!m.isAlive(town) || town.getTile().getDistanceTo(_tile) > cfg.TroubleRadius)
				continue;
			local key = "t" + town.getID();
			if ((key in st.TroubleDays) && day - st.TroubleDays[key] < cfg.TroubleCooldownDays)
				continue;
			local answered = this.troublesAnswered(town, _beaten);
			if (answered.len() == 0)
				continue;
			st.TroubleDays[key] <- day;
			local names = [];
			local hurt = {};
			foreach (sit in answered)
			{
				if (sit == "crisis")
				{
					if (names.find("the crisis") == null)
						names.push("the crisis");
					continue;
				}
				local label = sit.getID() in cfg.TroubleWords ? cfg.TroubleWords[sit.getID()]
					: ::Contacts.UI.plainText(::Contacts.Contracts.getM(sit, "Name", sit.getID())).tolower();
				if (names.find(label) == null)
					names.push(label);   // stacked hardships are named once
				if (sit.getID() in ::Contacts.SituationInfluence)
					foreach (arch, d in ::Contacts.SituationInfluence[sit.getID()]) if (d < 0) hurt[arch] <- true;
				// Relief: the hardship passes sooner (contract-bound ones keep their own clock).
				local until = sit.getValidUntil();
				local now = ::Time.getVirtualTimeF();
				if (until > now)
					sit.m.ValidUntil = now + (until - now) * cfg.TroubleCut;
			}
			local what = names.reduce(@(_a, _b) _a + " and " + _b);
			local tid = town.getID();
			foreach (c in m.contactsWhere(@(_c) _c.HomeID == tid && _c.Known))
			{
				m.addFavor(c.UID, cfg.TroubleFavor, "you struck back at " + what + " near " + town.getName(), false);
				if (c.Archetype in hurt)
					m.addInfluence(c.UID, cfg.TroubleInfluence, "the company struck back at " + what, false);
				_notes.push(c.UID);
			}
			::Contacts.Chronicle.add({ K = "struck", S = tid, T = "The company struck back at " + what.tolower() + " near " + town.getName() + "." });
			::Contacts.Debug.log("Troubles: " + town.getName() + " answered (" + what + ")");
		}
	}

	// Caravans raided or saved by the company sway fences, guildmasters and thief-takers nearby; destroying a feud
	// side's men helps the other side, and fighting beside them helps them (in a Trade Dispute, that's a trade war).
	function tradeAndFeuds( _snap, _savedCaravan, _notes, _won = true )
	{
		local m = ::Contacts.Manager;
		local cfg = this.cfg();
		local pushed = {};   // each feud moves once per battle, whatever the number of parties (bug sweep)
		local swayed = {};   // each nearby contact reacts once per battle
		foreach (e in _snap.Parties)
		{
			local alive = !e.Party.isNull() && e.Party.isAlive() && e.Party.getTroops().len() != 0;
			local rec = e.ID in this.Record ? this.Record[e.ID] : { Killed = 0, ByPlayer = 0 };
			local raided = e.IsCaravan && !e.Allied && !alive && rec.ByPlayer > 0;
			local saved = e.IsCaravan && e.Allied && alive && _savedCaravan;
			if ((raided || saved) && _snap.PlayerTile != null)
			{
				local ownerUID = e.Owner == null ? -1 : e.Owner.UID;
				foreach (c in m.State.Contacts)
				{
					if (c.UID == ownerUID || !c.Known || (c.UID in swayed))
						continue;
					local home = ::Contacts.Life.getHome(c);
					if (home == null || home.getTile().getDistanceTo(_snap.PlayerTile) > cfg.TradeRadius)
						continue;
					local favor = 0.0;
					local why = "";
					if (c.Archetype == "fence")
					{
						favor = raided ? cfg.RaidFenceFavor : cfg.SaveFenceFavor;
						why = raided ? "you raided a caravan: goods for them to move" : "you saved a caravan they'd have liked to see robbed";
						if (raided)
							m.addInfluence(c.UID, cfg.RaidFenceInfluence, "goods from a raided caravan", false);
					}
					else if (c.Archetype == "guildmaster")
					{
						favor = raided ? cfg.RaidGuildFavor : cfg.SaveGuildFavor;
						why = raided ? "you raided a caravan on their roads" : "you saved a caravan on their roads";
					}
					else if (c.Archetype == "thieftaker" && raided)
					{
						favor = cfg.RaidLawFavor;
						why = "you raided a caravan";
					}
					if (favor != 0.0)
					{
						swayed[c.UID] <- true;
						m.addFavor(c.UID, favor, why, false);
						_notes.push(c.UID);
					}
				}
			}
			// Feuds through battle.
			if (e.Owner != null)
			{
				local f = ::Contacts.Feuds.feudOf(e.Owner.UID);
				if (f != null && !(("f" + f.ID) in pushed))
				{
					local side = ::Contacts.Feuds.sideOf(f, e.Owner.UID);
					if (!e.Allied && rec.ByPlayer > 0 && !alive)
					{
						pushed["f" + f.ID] <- true;
						::Contacts.Feuds.push(f, -side * cfg.FeudBattlePush, -side);   // their losses are the rival's gain
					}
					else if (e.Allied && alive && _won)
					{
						pushed["f" + f.ID] <- true;
						::Contacts.Feuds.push(f, side * cfg.FeudBattlePush, side);
					}
				}
			}
		}
	}

	function onPartyLostOffscreen( _party )
	{
		if (this.InPlayerBattle || ::Contacts.Manager.State == null)
			return;
		local flags = _party.getFlags();
		this.partyLost(this.ownerOf(_party), ::Contacts.UI.plainText(_party.getName()), flags.get("IsCaravan") == true,
			flags.has("Contacts.From") ? flags.get("Contacts.From") : -1);
	}

	// A contact's party lost to someone else: off-screen, or in the player's battle where the company didn't kill
	// it (sweep 3: those cost the owner nothing).
	function partyLost( _c, _name, _isCaravan, _fromID )
	{
		if (_c == null)
			return;
		local m = ::Contacts.Manager;
		local c = _c;
		m.addInfluence(c.UID, this.cfg().LostPartyInfluence, "their " + _name + " was lost", false);
		// Council quick win 3: a caravan robbed off-screen hurts its town's trade (D40's rules do the rest).
		if (_isCaravan && _fromID != -1)
		{
			local from = ::World.getEntityByID(_fromID);
			if (m.isAlive(from) && !from.hasSituation("situation.safe_roads"))   // its onAdded would strip a (perhaps contract-bound) Safe Roads
			{
				local has = null;
				foreach (s in from.getSituations())
					if (s.getID() == "situation.ambushed_trade_routes") { has = s; break; }
				if (has == null)
					from.addSituation(::new("scripts/entity/world/settlements/situations/ambushed_trade_routes_situation"), this.cfg().LostCaravanAmbushDays);
				else
				{
					// Review fix: it used to be added with no days, deleted by vanilla within seconds, and re-added at full
					// cost by every lost caravan. Now it lasts, and a further loss renews it as old news.
					if (has.getValidUntil() != 0)
						has.setValidForDays(this.cfg().LostCaravanAmbushDays);
					::Contacts.Life.onSituationAdded(from, has, true);
				}
			}
		}
		::Contacts.Debug.log("Party lost: " + _name + " of " + c.Name);
	}
};

// ---------------------------------------------------------------- Writ (PRD F5, P1)
::Contacts.Writs <- {
	function list()
	{
		local s = ::Contacts.Manager.State;
		if (!("Writs" in s) || s.Writs == null)
			s.Writs <- {};
		return s.Writs;
	}

	// Writs still running: faction ID (string key) -> writ.
	function active()
	{
		local ret = {};
		if (::Contacts.Manager.State == null)
			return ret;
		local day = ::World.getTime().Days;
		foreach (k, w in this.list())
		{
			if (w.UntilDay >= day)
				ret[w.FactionID] <- w;
		}
		return ret;
	}

	function grant( _c, _days )
	{
		local w = { FactionID = _c.FactionID, GiverUID = _c.UID, UntilDay = ::World.getTime().Days + _days, Earned = 0.0 };
		this.list()["f" + _c.FactionID] <- w;
		return w;
	}

	function expire( _day )
	{
		::Contacts.safeCall("writ refunds", @() ::Contacts.Writs.restoreRelations());   // anything left from an attack called off
		local l = this.list();
		local gone = [];
		foreach (k, w in l)
			if (w.UntilDay < _day) gone.push(k);
		foreach (k in gone)
			delete l[k];
	}

	function forFaction( _fid )
	{
		local l = this.list();
		local k = "f" + _fid;
		return (k in l && l[k].UntilDay >= ::World.getTime().Days) ? l[k] : null;
	}

	function onEnemiesBeaten( _fid, _n )
	{
		local w = this.forFaction(_fid);
		local cfg = ::Contacts.Config.Battle;
		if (w == null || w.Earned >= cfg.WritFavorCap)
			return null;
		local m = ::Contacts.Manager;
		local c = m.getContact(w.GiverUID);
		if (c == null)
		{
			c = ::Contacts.Documents.resolveUID(w.GiverUID);   // the giver died: the heir honours the writ (bug sweep 2)
			if (c == null)
				return null;
			w.GiverUID = c.UID;
		}
		local gain = ::Math.minf(cfg.WritFavorCap - w.Earned, cfg.WritFavorPerParty * _n);
		w.Earned += gain;
		m.addFavor(c.UID, gain, "enemies of the house beaten under their writ", false);
		m.remember(c, "You fought the house's enemies under their writ", gain);
		return gain > 0 ? c.UID : null;
	}

	// Relation shield: under a writ from house A, attacking A's enemies (not allied with A) costs no lasting relation
	// with them. Vanilla's "Attacked them" wipe must still happen (it is what makes their men hostile in battle), so
	// the old relation is restored once the battle is over; the -0.5 per kill (no reason text) is skipped outright.
	// Returns true when the change should be skipped.
	Refunds = {},   // unused since the bug sweep: refunds are saved in State.WritRefunds ("f<id>" -> relation)

	function refunds()
	{
		local s = ::Contacts.Manager.State;
		if (!("WritRefunds" in s) || s.WritRefunds == null)
			s.WritRefunds <- {};
		return s.WritRefunds;
	}

	function beforeRelation( _faction, _r, _reason )
	{
		if (::Contacts.Manager.State == null || _r >= 0)
			return false;
		local isWipe = _reason == "Attacked them";
		local isKill = (_reason == "" || _reason == "Killed one of their units") && _r == ::Const.World.Assets.RelationUnitKilled;   // Hardened names it
		if (!isWipe && !isKill)
			return false;
		local target = _faction.getID();
		foreach (fid, w in this.active())
		{
			if (fid == target || ::World.FactionManager.isAllied(fid, target))
				continue;
			if (isWipe)
			{
				local r = this.refunds();
				if (!(("f" + target) in r))
					r["f" + target] <- _faction.getPlayerRelation();   // saved with the game (bug sweep: a reload or a cancelled attack lost it)
				// A town passes a quarter of the loss to its owner (vanilla settlement_faction); that comes back too
				// unless the owner is the writ's house or its ally (sweep 3).
				try
				{
					foreach (s in _faction.getSettlements())
					{
						// A house passes half of a loss on to each of its towns' own factions (vanilla noble_faction /
						// city_state_faction, through the unhooked addPlayerRelationEx): those come back too (sweep 4:
						// the towns stayed down and could close).
						local sf = s.getFaction();
						if (sf != target && sf != fid && !(("f" + sf) in r))
						{
							local sfo = ::World.FactionManager.getFaction(sf);
							if (sfo != null)
								r["f" + sf] <- sfo.getPlayerRelation();
						}
						local owner = s.getOwner();
						if (owner == null || owner.getID() == target || owner.getID() == fid || ::World.FactionManager.isAllied(fid, owner.getID()))
							continue;
						if (!(("f" + owner.getID()) in r))
							r["f" + owner.getID()] <- owner.getPlayerRelation();
					}
				}
				catch (e) {}
				::Contacts.Debug.log("Writ: relation with " + _faction.getName() + " will be restored after the battle");
				return false;
			}
			return true;
		}
		return false;
	}

	// After the battle, and also at the next new day and on load, so an attack called off at the combat dialog or a
	// reload never leaves the relation wiped.
	function restoreRelations()
	{
		if (::Contacts.Manager.State == null)
			return;
		local r = this.refunds();
		foreach (key, rel in r)
		{
			local f = ::World.FactionManager.getFaction(key.slice(1).tointeger());
			if (f == null)
				continue;
			f.setPlayerRelation(rel);
			f.updatePlayerRelation();
			::Contacts.Debug.log(format("Writ: relation with %s restored to %.1f", ::Contacts.UI.plainText(f.getName()), rel));
		}
		local done = [];
		foreach (key, rel in r)
			done.push(key);
		foreach (key in done)
			delete r[key];   // not clear(): keep to what the game's Squirrel 3.0 surely has
	}
};
