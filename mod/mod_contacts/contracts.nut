// M3 / F4: contracts come from contacts.
//  - assignPatron: replaces vanilla's random employer with a weighted contact (R4.1), applies trait terms (R4.5)
//    and re-tones the intro by Standing (R4.6). Runs inside contract_manager.addContract, before Reforged's wrapper.
//  - outcome: vanilla has no success flag, so we record the relation change each contract applies to its own
//    faction while it's active, then classify on finishActiveContract (P-1 deltas, D15 ripple).
::Contacts.Contracts <- {
	Pending = null,          // runtime: { ContractID, Total, Reasons } for the active contract
	InRelationHook = false,  // runtime: re-entrancy guard for addPlayerRelation
	CallStack = [],          // runtime: IDs of contracts whose own code is running (processInput/update/cancel)
	ForcedPatronUID = -1,    // runtime: "Ask for work" makes this contact the employer of the contract being created
	ForceReady = false,      // runtime: "Ask for work" lets the faction offer a contract outside vanilla's pacing
	LastRequested = null,    // runtime: the last contract "Ask for work" created (scripted tests use it)

	function typeID( _contract )
	{
		local t = _contract.getType();
		return t.find("contract.") == 0 ? t.slice(9) : t;
	}

	function getPatronUID( _contract )
	{
		local f = _contract.m.Flags;
		return (f != null && f.has("Contacts.Patron")) ? f.get("Contacts.Patron") : -1;
	}

	// Vanilla's rule (settlement.getContracts) for where an offer is listed: at its home, or, for a house's jobs, which
	// have none, in every town of the house except the one the job is about.
	function isOfferedIn( _contract, _town )
	{
		local home = _contract.getHome();
		local origin = _contract.getOrigin();
		local hid = ::MSU.isNull(home) ? -1 : home.getID();
		local oid = ::MSU.isNull(origin) ? -1 : origin.getID();
		local tid = _town.getID();
		return (hid == -1 || hid == tid) && (oid != tid || oid == hid);
	}

	// Hardened lists only some of a town's offers (at most two in a northern fort). Work the player asked a contact for
	// is always listed: it can't be taken otherwise, and it costs Favor when it runs out. _list: what the town shows.
	function addAskedOffers( _town, _list )
	{
		foreach (fid in _town.getFactions())
		{
			local f = ::World.FactionManager.getFaction(fid);
			if (f == null)
				continue;
			foreach (c in f.getContracts())
			{
				if (c.m.Flags == null || !(c.m.Flags.has("Contacts.Asked") || c.m.Flags.has("Contacts.AskedOnce")) || !this.isOfferedIn(c, _town))
					continue;
				local shown = false;
				foreach (o in _list)
					if (o.getID() == c.getID()) { shown = true; break; }
				if (!shown)
					_list.push(c);
			}
		}
	}

	function countOpenFor( _uid )
	{
		local n = 0;
		foreach (c in ::World.Contracts.getOpenContracts())
		{
			if (this.getPatronUID(c) == _uid)
				n++;
		}
		local active = ::World.Contracts.getActiveContract();
		if (active != null && this.getPatronUID(active) == _uid)
			n++;
		return n;
	}

	function isFamilyMatch( _c, _type )
	{
		return ::Contacts.ContractFamilies[_c.Archetype].find(_type) != null;
	}

	function patronWeight( _c, _type )
	{
		local w = this.isFamilyMatch(_c, _type) ? ::Contacts.Config.PatronFamilyMult : 1.0;
		w *= 0.5 + _c.Influence / 100.0;
		local standing = ::Contacts.Manager.getStanding(_c);
		w *= standing >= 0 ? 1.0 + standing / 100.0 : ::Math.maxf(0.25, 1.0 + standing / 100.0);
		return w;
	}

	function assignPatron( _contract )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || _contract.getFaction() == 0 || _contract.m.Flags == null)
			return;
		local f = ::World.FactionManager.getFaction(_contract.getFaction());
		if (!m.isContactFaction(f))
			return;
		::Contacts.Ranks.applyPay(_contract);   // slice 2c: rank pay, once per contract

		local type = this.typeID(_contract);
		local cfg = ::Contacts.Config;
		local forced = this.forcedPick(f);
		if (forced != null)
		{
			this.stampPatron(_contract, forced, f, type, " (asked for work)");
			_contract.m.Flags.set("Contacts.Asked", true);   // slice 2c: never taking it up costs Favor
			return;
		}
		local options = [];
		local total = 0.0;
		foreach (e in f.getRoster().getAll())
		{
			local c = m.getContactByEntity(e);
			if (c == null)
				continue;
			local cap = cfg.PatronBaseCap + (m.getStanding(c) >= cfg.PatronBonusCapStanding ? 1 : 0);
			if (this.countOpenFor(c.UID) >= cap)
				continue;
			local w = this.patronWeight(c, type);
			options.push({ C = c, E = e, W = w });
			total += w;
		}

		local pick = null;
		if (total > 0)
		{
			local roll = ::Math.rand(1, 10000) / 10000.0 * total;
			foreach (o in options)
			{
				pick = o;
				if (roll <= o.W)
					break;
				roll -= o.W;
			}
		}
		if (pick == null)
		{
			// Everyone is at their cap: keep vanilla's employer, but still track them if they're a contact.
			local e = ::Tactical.getEntityByID(_contract.m.EmployerID);
			local c = m.getContactByEntity(e);
			if (c == null)
				return;
			pick = { C = c, E = e, W = 0.0 };
		}

		this.stampPatron(_contract, pick, f, type, "");
	}

	function stampPatron( _contract, _pick, _f, _type, _note )
	{
		local m = ::Contacts.Manager;
		_contract.setEmployerID(_pick.E.getID());
		_contract.m.Flags.set("Contacts.Patron", _pick.C.UID);
		this.applyTraitTerms(_contract, _pick.C);
		::Contacts.Debug.log(format("Contract %s (%s) -> patron %s [%s, Inf %.0f, Standing %+.0f]%s%s",
			_type, _f.getName(), _pick.C.Name, _pick.C.Archetype, _pick.C.Influence, m.getStanding(_pick.C),
			this.isFamilyMatch(_pick.C, _type) ? " family match" : "", _note));
	}

	function forcedPick( _f )
	{
		if (this.ForcedPatronUID == -1)
			return null;
		local m = ::Contacts.Manager;
		local c = m.getContact(this.ForcedPatronUID);
		if (c == null || c.FactionID != _f.getID())
			return null;
		local e = m.getEntity(c);
		return e == null ? null : { C = c, E = e, W = 0.0 };
	}

	// ---------------------------------------------------------------- "Ask for work" (after Star Traders: Frontiers)
	// Run the contact's faction's own contract generators (vanilla faction_action cards), the contact's contract
	// families first, with the contact forced as employer and vanilla's pacing lifted for this one request.
	// Returns the new contract or null. Vanilla generators have random gates, so each gets several tries.
	// Read a field of an object's `m` table, or a default. `"key" in obj.m` is not reliable: engines may copy member
	// tables lazily (the modern engine does), so a field that exists can still fail an `in` check.
	function getM( _obj, _key, _default = null )
	{
		try
		{
			return _obj.m[_key];
		}
		catch (e)
		{
			return _default;
		}
	}

	function requestWork( _c )
	{
		local f = ::World.FactionManager.getFaction(_c.FactionID);
		local deck = f == null ? null : this.getM(f, "Deck");
		if (deck == null)
		{
			::Contacts.Debug.log("Ask for work: " + _c.Name + "'s faction has no contract deck");
			return null;
		}
		local families = ::Contacts.ContractFamilies[_c.Archetype];
		local preferred = [];
		local others = [];
		foreach (a in deck)
		{
			local id = a.getID();
			if (!(id in ::Contacts.ContractActions))
				continue;
			if (families.find(::Contacts.ContractActions[id]) != null)
				preferred.push(a);
			else
				others.push(a);
		}
		local shuffle = function( _arr ) {
			for (local i = _arr.len() - 1; i > 0; i--)
			{
				local j = ::Math.rand(0, i);
				local t = _arr[i];
				_arr[i] = _arr[j];
				_arr[j] = t;
			}
		};
		shuffle(preferred);
		shuffle(others);
		preferred.extend(others);

		local before = {};
		foreach (k in ::World.Contracts.getOpenContracts())
			before[k.getID()] <- true;

		local made = null;
		this.ForcedPatronUID = _c.UID;
		this.ForceReady = true;
		try
		{
			foreach (a in preferred)
			{
				for (local i = 0; i < 25; i++)
				{
					a.m.Score = 0;
					a.onClear();
					a.onUpdate(f);
					if (a.m.Score > 0)
					{
						a.execute(false);
						break;
					}
				}
				foreach (k in ::World.Contracts.getOpenContracts())
				{
					if (!(k.getID() in before) && this.getPatronUID(k) == _c.UID)
						made = k;
				}
				if (made != null)
					break;
			}
		}
		catch (e)
		{
			::logError(::Contacts.LogPrefix + "ask for work failed: " + e);
		}
		this.ForcedPatronUID = -1;
		this.ForceReady = false;
		this.LastRequested = made;
		::Contacts.Debug.log(made == null ? "Ask for work: " + _c.Name + " had nothing" : "Ask for work: " + _c.Name + " offers " + made.getName());
		return made;
	}

	// Contracts created before contacts existed (older saves, the new-campaign simulation, mod added mid-campaign)
	// get a patron too. An already-active contract keeps its employer and is only tagged if that employer is a contact.
	function assignMissingPatrons()
	{
		local n = 0;
		foreach (c in ::World.Contracts.getOpenContracts())
		{
			if (this.getPatronUID(c) != -1)
				continue;
			// A contract the player has already opened keeps its employer; tag it only if they're a contact.
			if (c.m.IsStarted || c.isNegotiated())
			{
				local emp = ::Contacts.Manager.getContactByEntity(::Tactical.getEntityByID(c.m.EmployerID));
				if (emp != null && c.m.Flags != null)
				{
					c.m.Flags.set("Contacts.Patron", emp.UID);
					n++;
				}
				continue;
			}
			this.assignPatron(c);
			if (this.getPatronUID(c) != -1)
				n++;
		}
		local active = ::World.Contracts.getActiveContract();
		if (active != null && active.m.Flags != null && this.getPatronUID(active) == -1)
		{
			local c = ::Contacts.Manager.getContactByEntity(::Tactical.getEntityByID(active.m.EmployerID));
			if (c != null)
			{
				active.m.Flags.set("Contacts.Patron", c.UID);
				this.Pending = { ContractID = active.getID(), Total = 0.0, Reasons = [] };
				::Contacts.Debug.log("Active contract " + this.typeID(active) + " tagged with patron " + c.Name);
				n++;
			}
		}
		if (n > 0)
			::Contacts.Debug.log("Assigned patrons to " + n + " existing contract(s)");
	}

	// R4.5: trait pay and deadline multipliers.
	function applyTraitTerms( _contract, _c )
	{
		local m = ::Contacts.Manager;
		// Once per contract (sweep 3: a patron who died without an heir passed the offer on, and the next patron's
		// terms multiplied on top of the first's).
		if (_contract.m.Flags.has("Contacts.Terms"))
			return;
		_contract.m.Flags.set("Contacts.Terms", true);
		// Traits, and the patron's Influence (0 -> -10%, 50 -> 0, 100 -> +10%; synthesis B "Influence you build").
		local pay = m.traitMult(_c, "PayMult") * (1.0 + (_c.Influence - 50.0) / 500.0);
		if (pay != 1.0)
			_contract.m.PaymentMult *= pay;
		local timeout = m.traitMult(_c, "TimeoutMult");
		local now = ::Time.getVirtualTimeF();
		if (timeout != 1.0 && _contract.m.TimeOut > now)
			_contract.m.TimeOut = now + (_contract.m.TimeOut - now) * timeout;
		// Review fix (R4.5, "riskier work" was never built): a gambler's work runs harder, up to vanilla's top tier
		// (x1.35). Pay follows, since vanilla pays by difficulty. Only before the contract starts.
		local risk = m.traitMult(_c, "DifficultyMult");
		if (risk != 1.0 && !_contract.isStarted())
			_contract.m.DifficultyMult = ::Math.minf(1.35, _contract.m.DifficultyMult * risk);
	}

	// R4.6: vanilla picks the intro by faction relation (<=35 cold, >70 friendly) in importNobleIntro /
	// importSettlementIntro, called from onImportIntro when the offer opens (and again after loading).
	// With a patron, use the same thresholds on 50 + Standing. Returns null to fall back to vanilla.
	function getIntroScreens( _contract, _noble )
	{
		local flags = _contract.m.Flags;
		local c = ::Contacts.Manager.getContact(this.getPatronUID(_contract));
		local tone = null;
		if (c == null)
		{
			// Loading a save: our state comes back after vanilla rebuilds the contract's screens (bug sweep).
			if (flags != null && flags.has("Contacts.IntroTone"))
				tone = flags.get("Contacts.IntroTone");
			return tone == null ? null : ::Const.Contracts[(_noble ? "IntroNobleHouse" : "IntroSettlement") + tone];
		}
		local standing = ::Contacts.Manager.getStanding(c);
		tone = standing <= -15.0 ? "Cold" : (standing > 20.0 ? "Friendly" : "Neutral");
		if (flags != null)
			flags.set("Contacts.IntroTone", tone);
		::Contacts.Debug.log("Intro for " + this.typeID(_contract) + " from " + c.Name + ": " + tone + format(" (Standing %+.0f)", standing));
		return ::Const.Contracts[(_noble ? "IntroNobleHouse" : "IntroSettlement") + tone];
	}

	// ---------------------------------------------------------------- targets (R4.2, synthesis A6)
	// "Every contract helps someone and costs someone else." Vanilla stores the victim in a few contract types; some
	// fields are only set when the contract is first shown (start()), so resolve lazily and stamp once.
	function getTargetUID( _contract )
	{
		if (_contract.m.Flags == null)
			return -1;
		if (_contract.m.Flags.has("Contacts.Target"))
			return _contract.m.Flags.get("Contacts.Target");
		local uid = this.resolveTarget(_contract);
		if (uid != -1)
			_contract.m.Flags.set("Contacts.Target", uid);
		return uid;
	}

	function resolveTarget( _contract )
	{
		local m = ::Contacts.Manager;
		local type = this.typeID(_contract);
		local patronUID = this.getPatronUID(_contract);
		local houseID = -1;
		if (type == "raid_caravan" && _contract.m.Flags.has("EnemyNobleHouse"))
			houseID = _contract.m.Flags.get("EnemyNobleHouse");
		else if (type == "privateering" && _contract.m.Flags.has("FeudingHouseID"))
			houseID = _contract.m.Flags.get("FeudingHouseID");
		if (houseID != -1)
		{
			// A lord of that house; the patron's own rival if they have one there.
			local lords = m.contactsWhere(@(_c) _c.FactionID == houseID && _c.Archetype == "lord");
			local best = null;
			local bestScore = 0;
			foreach (lord in lords)
			{
				local l = (patronUID == -1) ? null : (m.linkKey(patronUID, lord.UID) in m.State.Links ? m.State.Links[m.linkKey(patronUID, lord.UID)] : null);
				local score = l == null ? 0 : l.Score;
				if (best == null || score < bestScore)
				{
					best = lord;
					bestScore = score;
				}
			}
			return best == null ? -1 : best.UID;
		}
		local settlement = type == "raze_attached_location" ? this.getM(_contract, "Settlement") : null;
		if (!::MSU.isNull(settlement))
		{
			local sid = settlement.getID();
			local council = m.contactsWhere(@(_c) _c.HomeID == sid && _c.Archetype == "elder");
			council.sort(@(_a, _b) _b.Influence <=> _a.Influence);
			return council.len() == 0 ? -1 : council[0].UID;
		}
		return -1;
	}

	// Sweep 4: vanilla picks a delivery's recipient from the whole town roster, which holds our extras, so the
	// objective could read "Deliver cargo to Wilfried the Fence" while he was still unmet. Re-pick among the rest.
	function fixRecipient( _contract )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return;
		local c = m.getContactByEntity(::Tactical.getEntityByID(this.getM(_contract, "RecipientID", 0)));
		if (c == null || m.nameable(c))
			return;
		local dest = this.getM(_contract, "Destination");
		if (::MSU.isNull(dest) || dest.getFactions().len() == 0)
			return;
		local fid = dest.getFactions()[0];
		local ok = ::World.getRoster(fid).getAll().filter(function( _i, _x ) {
			local cc = m.getContactByEntity(_x);
			return cc == null || m.nameable(cc);
		});
		if (ok.len() == 0)
			return;   // nobody else: the unmet contact stays (the beneficiary logic still credits them quietly)
		local r = ok[::Math.rand(0, ok.len() - 1)];
		_contract.m.RecipientID = r.getID();
		_contract.m.Flags.set("RecipientName", r.getName());
	}

	// deliver_item: the recipient gains (a beneficiary, not a victim).
	function getBeneficiaryUID( _contract )
	{
		local rid = this.typeID(_contract) == "deliver_item" ? this.getM(_contract, "RecipientID", 0) : 0;
		if (rid == null || rid == 0)
			return -1;
		local c = ::Contacts.Manager.getContactByEntity(::Tactical.getEntityByID(rid));
		return c == null ? -1 : c.UID;
	}

	function applyTargetOutcome( _contract, _patron, _outcome, _mult, _patronGain )
	{
		local m = ::Contacts.Manager;
		local d = ::Contacts.Config.ContractDeltas[_outcome];
		local tUID = this.getTargetUID(_contract);
		local t = m.getContact(tUID);
		// A failed job against them is their small win (decided after bug sweep 2): Influence only, nothing else.
		if (t != null && tUID != _patron.UID && _outcome == "fail" && d.TargetInfluence != 0.0)
			m.addInfluence(tUID, d.TargetInfluence * _mult, "a job against them failed", false);
		if (t != null && tUID != _patron.UID && (_outcome == "success" || _outcome == "poor"))
		{
			local why = "target of " + this.typeID(_contract) + " " + _outcome;
			if (d.TargetInfluence != 0.0)
				m.addInfluence(tUID, d.TargetInfluence * _mult, why);
			// Overt deeds cost Favor with the victim, unless the network ripple already reached them as the patron's rival.
			local k = m.linkKey(_patron.UID, tUID);
			local link = (k in m.State.Links) ? m.State.Links[k] : null;
			if (link == null || link.Score > -::Contacts.Config.RippleMinLinkScore)
				m.addFavor(tUID, -0.5 * _patronGain, why, false);
			// Links change with play (R6.1): working against someone for the patron sours them on each other.
			if (link == null)
				m.addLink(_patron.UID, tUID, -10);
			else
			{
				local before = link.Score;
				link.Score = ::Math.max(-100, link.Score - 10);
				::Contacts.Feuds.onLinkChanged(_patron.UID, tUID, before, link.Score);   // pass 3a: -80 starts a feud
			}
			m.remember(t, "You worked against them for " + _patron.Name, -0.5 * _patronGain);
		}
		local bUID = this.getBeneficiaryUID(_contract);
		local b = m.getContact(bUID);
		if (b != null && bUID != _patron.UID && _outcome == "success")
		{
			m.addFavor(bUID, 2.5 * _mult, "received a delivery", false);
			m.remember(b, "Your company delivered to them", 2.5 * _mult);
		}
	}

	// Trait teeth : a lord who hates the target's house, or a vindictive patron,
	// is extra grateful when you hurt the target.
	function grudgeMult( _contract, _patron )
	{
		local t = ::Contacts.Manager.getContact(this.getTargetUID(_contract));
		if (t == null)
			return 1.0;
		local mult = 1.0;
		foreach (tr in _patron.Traits)
		{
			if (tr.ID == "hates_house" && tr.Param == t.FactionID)
				mult *= 1.25;
			if (tr.ID == "vindictive")
				mult *= 1.5;
		}
		return mult;
	}

	// ---------------------------------------------------------------- outcome
	function onRelation( _faction, _r, _reason )
	{
		local active = ::World.Contracts.getActiveContract();
		if (active == null || active.getFaction() != _faction.getID() || this.getPatronUID(active) == -1)
			return;
		// F3: only changes made by the active contract's own code count (not friendly fire or unrelated events).
		if (this.CallStack.len() == 0 || this.CallStack.top() != active.getID())
		{
			// Logged so a wrong outcome can be traced (e.g. a contract that pays its relation from a combat callback).
			::Contacts.Debug.log(format("Relation %+.1f with %s ignored for the outcome of %s (not from the contract: %s)",
				_r, _faction.getName(), this.typeID(active), _reason));
			return;
		}
		if (this.Pending == null || this.Pending.ContractID != active.getID())
			this.Pending = { ContractID = active.getID(), Total = 0.0, Reasons = [] };
		this.Pending.Total += _r;
		this.Pending.Reasons.push(_reason);
	}

	function onAccepted( _contract )
	{
		::Contacts.Ranks.Clicked = -1;   // an attack called off earlier says nothing about this contract's fights
		local c = ::Contacts.Manager.getContact(this.getPatronUID(_contract));
		if (c == null)
			return;
		local t = ::Contacts.Manager.getContact(this.getTargetUID(_contract));   // stamp now: start() has run
		if (t != null)
			::Contacts.Debug.log("Contract " + this.typeID(_contract) + " works against " + t.Name);
		this.Pending = { ContractID = _contract.getID(), Total = 0.0, Reasons = [] };
		if (!c.Known)
		{
			c.Known = true;
			::Contacts.Debug.log("Met " + c.Name + " by taking their contract");
		}
	}

	function classify( _contract, _cancelled, _rec )
	{
		if (_cancelled)
			return _rec.Reasons.find(::Contacts.Config.CancelReason) != null ? "cancel" : "fail";
		if (_rec.Total < 0)
			return "fail";
		if (_rec.Total == 0)   // completed with the reward relation going to another faction; a zero of its own (a defense
			return _rec.Reasons.len() == 0 ? "success" : "poor";   // that lost buildings and villagers) is a poor job (sweep 4)
		local f = ::World.FactionManager.getFaction(_contract.getFaction());
		local full = f.getType() == ::Const.FactionType.Settlement ? ::Const.World.Assets.RelationCivilianContractSuccess
			: ::Const.World.Assets.RelationNobleContractSuccess;
		return _rec.Total >= full * ::Contacts.Config.SuccessShareForFull ? "success" : "poor";
	}

	function difficultyMult( _contract )
	{
		local d = _contract.m.DifficultyMult;
		local mults = ::Contacts.Config.DifficultyMult;
		return d < 0.9 ? mults.easy : (d > 1.1 ? mults.hard : mults.medium);
	}

	function onFinished( _contract, _cancelled )
	{
		local m = ::Contacts.Manager;
		local uid = this.getPatronUID(_contract);
		local c = m.getContact(uid);
		if (c == null)
			return;
		local rec = (this.Pending != null && this.Pending.ContractID == _contract.getID()) ? this.Pending : { Total = 0.0, Reasons = [] };
		local outcome = this.classify(_contract, _cancelled, rec);
		local mult = this.difficultyMult(_contract);
		// R4.7: a private job counts for more either way.
		local isPrivate = _contract.m.Flags != null && _contract.m.Flags.has("Contacts.Private");
		if (isPrivate)
		{
			local pdef = ::Contacts.Config.Services.PrivateJob;
			mult *= (outcome == "success" || outcome == "poor") ? pdef.SuccessMult : pdef.FailMult;
		}
		local d = ::Contacts.Config.ContractDeltas[outcome];
		local why = "contract " + this.typeID(_contract) + " " + outcome;

		::Contacts.Debug.log(format("Contract outcome: %s -> %s (relation %+.1f on %d change(s), difficulty x%.2f), patron %s",
			this.typeID(_contract), outcome, rec.Total, rec.Reasons.len(), mult, c.Name));
		local outerReport = m.Report;   // nest-safe: another report may be open (bug sweep)
		m.Report = [];
		local gain = d.Favor * mult;
		if (gain > 0)
			gain *= this.grudgeMult(_contract, c);
		m.addFavor(uid, gain, why, true);
		::Contacts.safeCall("target outcome", @() ::Contacts.Contracts.applyTargetOutcome(_contract, c, outcome, mult, gain));
		local report = m.Report;
		m.Report = outerReport;
		::Contacts.safeCall("word travels", @() ::Contacts.UI.queueWordTravels(report, uid, _contract.getName(), outcome));
		// M4: someone may have wanted this patron helped; a lost town defense may cost the patron's life.
		local type = this.typeID(_contract);
		local targetUID = this.getTargetUID(_contract);
		::Contacts.safeCall("feuds", @() ::Contacts.Feuds.onContract(uid, targetUID, outcome));
		if (outcome == "success")
		{
			c.Successes <- (("Successes" in c) ? c.Successes : 0) + 1;   // pass 3c: a lord's rise counts them
			if (isPrivate)
				m.revealTrait(c);   // R4.7: a private job done well, and they let you see a little more
			::Contacts.safeCall("wants", @() ::Contacts.Life.onContractSuccess(uid));
			::Contacts.safeCall("callback", @() ::Contacts.Letters.scheduleCallback(uid));
		}
		else if (outcome == "fail" && type.find("defend_settlement") == 0)
			::Contacts.safeCall("defense failed", @() ::Contacts.Life.onDefenseFailed(uid));
		if (d.Influence != 0.0)
			m.addInfluence(uid, d.Influence * mult, why);
		local words = { success = "You finished %s for them", poor = "You did a poor job on %s", fail = "You failed them on %s", cancel = "You broke your contract (%s)" };
		m.remember(c, format(words[outcome], _contract.getName()), gain);
		// As in Star Traders: Frontiers, working for someone teaches you about them: a hidden trait on your first success.
		if (outcome == "success" && !("FirstSuccess" in c))
		{
			c.FirstSuccess <- ::World.getTime().Days;
			local t = m.revealTrait(c);
			if (t != null)
				m.remember(c, "You learned something about them: " + ::Contacts.UI.traitText(t), 0.0);
		}
		local revealed = m.revealLinks(uid);
		if (revealed > 0)
			::Contacts.Debug.log("Learned " + revealed + " connection(s) of " + c.Name);
		this.Pending = null;
	}
};
