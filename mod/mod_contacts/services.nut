// F5 services (P-2): Discount, Recruits, Intel, Introduction. Each use costs Favor (no ripple) and starts a cooldown.
// Town-scoped effects are custom situations (R5.2), so they show in the town UI, expire and save themselves.

::Contacts.Services <- {
	function today()
	{
		return ::World.getTime().Days;
	}

	function getDef( _id )
	{
		return ::Contacts.Config.Services[_id];
	}

	function getProfile( _c )
	{
		return ::Contacts.ServiceProfiles[_c.Archetype];
	}

	// Known contacts the player can speak to in this town: residents, plus the lords of the house that owns it.
	function getTownContacts( _town )
	{
		local m = ::Contacts.Manager;
		local ret = [];
		if (m.State == null || ::MSU.isNull(_town))
			return ret;
		local owner = _town.getOwner();
		local ownerID = ::MSU.isNull(owner) ? -1 : owner.getID();
		foreach (c in m.State.Contacts)
		{
			if (c.Known && (c.HomeID == _town.getID() || (c.Archetype == "lord" && c.FactionID == ownerID)))
				ret.push(c);
		}
		ret.sort(@(_a, _b) m.getStanding(_b) <=> m.getStanding(_a));
		return ret;
	}

	function countUnknownHere( _town )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || ::MSU.isNull(_town))
			return 0;
		local tid = _town.getID();
		return m.contactsWhere(@(_c) !_c.Known && _c.HomeID == tid).len();
	}

	// Whether this kind of contact can ever offer the service (lists hide the ones they can't, instead of a row of
	// "Has no authority to grant that").
	function offers( _c, _id )
	{
		local def = this.getDef(_id);
		local profile = this.getProfile(_c);
		if (_id == "Discount" && profile.Discount == null)
			return false;
		if (_id == "Intel" && profile.Intel == null)
			return false;
		return !("Archetypes" in def) || def.Archetypes.find(_c.Archetype) != null;
	}

	// Requirements and quoted costs come from traits the company knows (decided after sweep 4: a hidden trait showed
	// through as "needs 32" or a dearer price). The real price is charged on use, and the trait revealed then.
	function influenceNeeded( _c, _id )
	{
		return this.getDef(_id).Influence * ::Contacts.Manager.traitMult(_c, "ServiceInfluenceMult", true);
	}

	function favorCost( _c, _id )
	{
		return this.getDef(_id).FavorCost * ::Contacts.Manager.traitMult(_c, "ServiceCostMult", true) * ::Contacts.Arcs.costMult(_c);   // M5: a patron asks less
	}

	// Real cost over quoted cost: hidden traits that change prices.
	function hiddenCostRatio( _c )
	{
		local m = ::Contacts.Manager;
		return m.traitMult(_c, "ServiceCostMult") / m.traitMult(_c, "ServiceCostMult", true);
	}

	function cooldownLeft( _c, _id )
	{
		if (!("Cooldowns" in _c))
			_c.Cooldowns <- {};
		return (_id in _c.Cooldowns) ? ::Math.max(0, _c.Cooldowns[_id] - this.today()) : 0;
	}

	// ---------------------------------------------------------------- availability
	// Returns { ID, Available, Reason, FavorCost, Crowns, Target }. Reason says what's missing ("Lacks the influence for this").
	function getStatus( _c, _id, _town )
	{
		local m = ::Contacts.Manager;
		local def = this.getDef(_id);
		local profile = this.getProfile(_c);
		local st = { ID = _id, Available = false, Reason = "", FavorCost = this.favorCost(_c, _id), Crowns = 0, Target = null };

		if (_id == "Discount" && profile.Discount == null)
		{
			st.Reason = "Has no sway with the traders here";
			return st;
		}
		if (_id == "Intel" && profile.Intel == null)
		{
			st.Reason = "Doesn't trade in information";
			return st;
		}
		if ("Archetypes" in def && def.Archetypes.find(_c.Archetype) == null)
		{
			st.Reason = "Has no authority to grant that";
			return st;
		}
		local needInf = this.influenceNeeded(_c, _id);
		if (_c.Influence < needInf)
		{
			st.Reason = format("Lacks the influence for this (needs %d)", needInf.tointeger());
			return st;
		}
		local standing = m.getStanding(_c);
		if (standing < def.Standing)
		{
			st.Reason = format("Your Standing is too low (needs %+d, you have %+d)", def.Standing.tointeger(), standing.tointeger());
			return st;
		}
		local wait = this.cooldownLeft(_c, _id);
		if (wait > 0)
		{
			st.Reason = format("Not again so soon (%d more day%s)", wait, wait == 1 ? "" : "s");
			return st;
		}
		// D83/D84 pinnacle services: something to point at, or someone to size up. Famed places cost crowns too
		// (decided 2026-12-10: 500, and a 12-day wait).
		if (_id == "FamedArms" || _id == "FamedHideouts")
		{
			local t = ::Contacts.Hunts.famedTarget(_town, _id);
			if (t == null)
			{
				st.Reason = format(_id == "FamedArms" ? "Has heard of no famed arms within %d tiles" : "Knows of no hideout keeping famed arms within %d tiles", def.Radius);
				return st;
			}
			st.Target = t;
			st.Crowns = (def.Crowns * ::Contacts.Manager.traitMult(_c, "ServiceCostMult", true) / 10.0).tointeger() * 10;
			if (::World.Assets.getMoney() < st.Crowns)
			{
				st.Reason = format("You can't afford it (%d crowns)", st.Crowns);
				return st;
			}
		}
		if (_id == "TrainedEye" && ::Contacts.Hunts.unread(_town, _c.Influence >= this.getDef(_id).SharpInfluence ? 2 : 1).len() == 0)
		{
			st.Reason = ::Contacts.Hunts.recruitsIn(_town).len() == 0 ? "There are no recruits here to size up" : "Has already sized up the recruits here";
			return st;
		}

		if (_id == "Intel")
		{
			st.Target = this.findIntel(_c, _town);
			if (st.Target == null)
			{
				st.Reason = "Knows of nothing new nearby";
				return st;
			}
			st.Crowns = st.Target.Crowns;
			if (::World.Assets.getMoney() < st.Crowns)
			{
				st.Reason = format("You can't afford it (%d crowns)", st.Crowns);
				return st;
			}
		}
		else if (_id == "Introduction")
		{
			st.Target = this.findIntroduction(_c);
			if (st.Target == null)
			{
				st.Reason = "Has no one new to introduce you to";
				return st;
			}
		}
		else if (_id == "Writ")
		{
			if (::Contacts.Writs.forFaction(_c.FactionID) != null)
			{
				st.Reason = "A writ from their house is already in force";
				return st;
			}
			local share = ::Math.minf(1.0, _c.Influence / 100.0);
			st.Crowns = ((def.CrownsMin + share * (def.CrownsMax - def.CrownsMin)) * ::Contacts.Manager.traitMult(_c, "ServiceCostMult", true) / 10.0).tointeger() * 10;
			if (::World.Assets.getMoney() < st.Crowns)
			{
				st.Reason = format("You can't afford it (%d crowns)", st.Crowns);
				return st;
			}
		}
		else if (_id == "BlackMarket")
		{
			st.Crowns = (def.Crowns * ::Contacts.Manager.traitMult(_c, "ServiceCostMult", true) / 10.0).tointeger() * 10;
			if (::World.Assets.getMoney() < st.Crowns)
			{
				st.Reason = format("You can't afford it (%d crowns)", st.Crowns);
				return st;
			}
		}
		else if (_id == "Rank")
		{
			if (!::Contacts.Ranks.checkStatus(_c, st))
				return st;
		}
		else if (_id == "Pardon")
		{
			st.Target = ::Contacts.Life.pardonTarget(_c);
			if (st.Target == null)
			{
				st.Reason = "Knows of no one they could talk out of a grudge";
				return st;
			}
			st.Crowns = (def.Crowns * ::Contacts.Manager.traitMult(_c, "ServiceCostMult", true) / 10.0).tointeger() * 10;
			// Stretch #4: their liege has seen the hunters' writ; settling it now costs half.
			if (("PardonHalf" in st.Target) && st.Target.PardonHalf)
			{
				st.Crowns = (st.Crowns / 20).tointeger() * 10;
				st.FavorCost *= 0.5;
			}
			if (::World.Assets.getMoney() < st.Crowns)
			{
				st.Reason = format("You can't afford it (%d crowns)", st.Crowns);
				return st;
			}
		}

		st.Available = true;
		return st;
	}

	// One-line effect description for button tooltips.
	function describeEffect( _c, _id, _town )
	{
		local def = this.getDef(_id);
		switch (_id)
		{
			case "Rank":
				return ::Contacts.Ranks.describe(_c);
			case "FamedArms":
				return format("Their trappers have seen what the camps around here keep. They point you to the nearest camp within %d tiles holding a famed weapon or armor (a named piece, not plain loot), mark it on your map and name the piece. It costs them some of their own sway too.", def.Radius);
			case "FamedHideouts":
				return format("Their patrols know which hideouts are worth the raid. They point you to the nearest brigand, barbarian or nomad camp within %d tiles holding a famed weapon or armor (a named piece, not plain loot), mark it on your map and name the piece. It costs them some of their own sway too.", def.Radius);
			case "TrainedEye":
				return format("They size up the recruits in this town today. Try a man out in the hiring screen and you'll see his best talent (his two best if their Influence is %d or more). It costs them some of their own sway too.", def.SharpInfluence.tointeger());
			case "PrivateJob":
				return format("Work only %s offers: %d%% more pay, success counts half again toward their Favor and reveals something about them, and failure costs twice as much.", _c.Name, ((def.PayMult - 1.0) * 100).tointeger());
			case "BlackMarket":
				return format("For %d days, %s's back room in %s: loot sells for 15%% more, rarer goods are on the shelves, and purchases cost 5%% more.", def.Days, _c.Name, _town.getName());
			case "Discount":
				local t = this.getProfile(_c).DiscountText;
				return format("For %d days in %s, %s.", def.Days, _town.getName(), t == null ? "local traders treat you well" : t);
			case "Recruits":
				return format("%d people from their circle join the hire list now, and more recruits come to %s for %d days.", def.Count, _town.getName(), def.Days);
			case "Intel":
				local kindID = this.getProfile(_c).Intel;
				if (kindID == null)
					return "They know nothing worth selling.";
				local kind = ::Contacts.IntelKinds[kindID];
				local ret = ("News" in kind)
					? format("Tells you %s, from towns within %d tiles of %s: up to %d at a time, never the same news twice in %d days.", kind.Text, kind.Radius, _town.getName(), kind.Max, ::Contacts.Config.IntelNewsDays)
					: format("Marks %s within %d tiles of %s on your map%s.", kind.Text, kind.Radius, _town.getName(), kind.Max > 1 ? format(": up to %d at a time", kind.Max) : "");
				if ("Fallback" in kind)
					ret += " If there are none, they tell you " + ::Contacts.IntelKinds[kind.Fallback].Text + " instead.";
				local def = this.getDef("Intel");
				return ret + (kind.Max > 1 ? format(" %d crowns for one thing, up to %d for %d.", def.CrownsMin, def.CrownsMax, kind.Max)
					: format(" %d to %d crowns, more the further it lies.", def.CrownsMin, def.CrownsMax));
			case "Introduction":
				return "They introduce you to one of their friends or allies, who starts out well disposed toward you.";
			case "Work":
				return "They offer you a contract of their own, usually the kind of work they care about. It appears with their faction's contracts.";
			case "Writ":
				return format("For %d days: beating the house's enemies earns this contact's Favor, and attacking a house that isn't allied with theirs costs no lasting relation with it.", def.Days);
			case "Pardon":
				local t = ::Contacts.Life.pardonTarget(_c);
				return (t == null ? "They talk someone" : "They talk " + t.Name) + " out of a grudge against you. Any hunters sent after you are called off.";
		}
		return "";
	}

	// ---------------------------------------------------------------- use
	// Returns { Text, List } for the result screen. Charges Favor and crowns, sets the cooldown.
	function use( _c, _id, _town )
	{
		local st = this.getStatus(_c, _id, _town);
		if (!st.Available)
			return { Text = _c.Name + " can't help you with that right now: " + st.Reason + ".", List = [] };

		local res = { Text = "", List = [] };
		switch (_id)
		{
			case "Discount": this.doDiscount(_c, _town, res); break;
			case "Recruits": this.doRecruits(_c, _town, res); break;
			case "Intel": this.doIntel(_c, _town, st, res); break;
			case "Introduction": this.doIntroduction(_c, st, res); break;
			case "Work": this.doWork(_c, res); break;
			case "Pardon": this.doPardon(_c, st, res); break;
			case "Writ": this.doWrit(_c, res); break;
			case "Rank": ::Contacts.Ranks.doRank(_c, st, res); break;
			case "BlackMarket": this.doBlackMarket(_c, _town, res); break;
			case "PrivateJob": this.doPrivateJob(_c, res); break;
			case "FamedArms":
			case "FamedHideouts": ::Contacts.Hunts.doFamedArms(_c, _town, st, res); break;
			case "TrainedEye": ::Contacts.Hunts.doTrainedEye(_c, _town, res); break;
		}
		if ("NoCharge" in res)
		{
			// Nothing happened: no cost. Review fix: "no work today" now waits a day, so Work and Private Job
			// don't stay "ready" for good and hold the services screen's buttons.
			if (_id == "Work" || _id == "PrivateJob")
				_c.Cooldowns[_id] <- this.today() + 1;
			return res;
		}

		local m = ::Contacts.Manager;
		// The real price: hidden traits that change it are revealed now, as a trade reveals a taste (sweep 4).
		local ratio = this.hiddenCostRatio(_c);
		if (ratio != 1.0 && (st.FavorCost > 0 || st.Crowns > 0))
		{
			st.FavorCost = st.FavorCost * ratio;
			st.Crowns = ::Math.min(::World.Assets.getMoney(), (st.Crowns * ratio / 10.0).tointeger() * 10);
			m.revealTraitsFor(_c, "ServiceCostMult", res);
		}
		if (st.FavorCost > 0)
		{
			m.addFavor(_c.UID, -st.FavorCost, "service " + _id, false);
			res.List.push({ id = 20, icon = "ui/icons/relations.png", text = format("%s's Favor: [color=%s]-%d[/color] (now %s)",
				_c.Name, ::Const.UI.Color.NegativeEventValue, (st.FavorCost + 0.5).tointeger(), m.getFavorLabel(_c.Favor)) });
		}
		if (("InfluenceCost" in this.getDef(_id)) && this.getDef(_id).InfluenceCost > 0)
		{
			// Pinnacle services spend the contact's own sway too (they call in favors for you).
			local inf0 = _c.Influence;
			m.addInfluence(_c.UID, -this.getDef(_id).InfluenceCost, "spent their sway on your behalf", true);
			m.revealTraitsFor(_c, "InfluenceLossMult", res);   // a hidden Respected shows in how little it cost them (sweep 4)
			res.List.push({ id = 22, icon = ::Contacts.Icons.Influence, text = format("%s's Influence: [color=%s]-%d[/color] (they called in favors)",
				_c.Name, ::Const.UI.Color.NegativeEventValue, ((inf0 - _c.Influence) + 0.5).tointeger()) });
		}
		if (st.Crowns > 0)
		{
			::World.Assets.addMoney(-st.Crowns);
			res.List.push({ id = 21, icon = "ui/icons/asset_money.png", text = format("You spend [color=%s]%d[/color] crowns", ::Const.UI.Color.NegativeEventValue, st.Crowns) });
		}
		_c.Cooldowns[_id] <- this.today() + this.getDef(_id).CooldownDays;
		if (st.FavorCost > 0 || st.Crowns > 0)   // only paid services (sweep 4: the wiki says so; free asks read nobody)
			::Contacts.safeCall("company reader", @() ::Contacts.People.onServiceUsed(_c, res));   // pass 3b: historians and monks read people
		if (_id != "Rank")   // the rank keeps its own memory ("Sponsored your company as ...")
			m.remember(_c, _id == "Work" ? "Gave you work" : "Did you a favor: " + this.getDef(_id).Name.tolower(), -st.FavorCost);
		::Contacts.Debug.log(format("Service %s used with %s in %s (Favor -%.1f, crowns %d)", _id, _c.Name, _town.getName(), st.FavorCost, st.Crowns));
		return res;
	}

	// M4 Pardon: they talk a kinsman, ally or friend out of a grudge against you; any bounty is called off.
	function doPardon( _c, _st, _res )
	{
		local m = ::Contacts.Manager;
		local t = _st.Target;
		local settled = this.getDef("Pardon").SettledFavor;
		local had = ::Contacts.Life.hasBounty(t);
		if (t.Favor < settled)
			m.addFavor(t.UID, settled - t.Favor, "grudge settled by " + _c.Name, false);
		if (had)
			t.Bounty = null;
		t.PardonHalf <- false;
		m.remember(t, "Made peace with you at " + _c.Name + "'s word", 0.0);
		::Contacts.Chronicle.add({ K = "pardon", A = _c.UID, B = t.UID });
		_res.Text = format("%s sends for %s, and the two talk long into the night. In the end %s agrees to let the matter rest%s.",
			_c.Name, t.Name, t.Name, had ? ", and to call off the hunters" : "");
		_res.List.push({ id = 10, icon = ::Contacts.UI.moodIcon(t.Favor), text = t.Name + " is now " + m.getFavorLabel(t.Favor) + " toward you" });
		if (had)
			_res.List.push({ id = 11, icon = ::Contacts.Icons.Bounty, text = "The price on your head is lifted" });
	}

	// Writ (PRD F5): a commission against the house's enemies for some days.
	function doWrit( _c, _res )
	{
		local def = this.getDef("Writ");
		local w = ::Contacts.Writs.grant(_c, def.Days);
		local f = ::World.FactionManager.getFaction(_c.FactionID);
		local house = f == null ? "the house" : f.getName();
		_res.Text = format("%s seals a writ bearing the arms of %s. For %d days, the %s fights the house's enemies in its name: they will hear of every enemy band you break, and a house that isn't allied with %s can't hold your attacks against you for long.",
			_c.Name, house, def.Days, "company", house);
		_res.List.push({ id = 10, icon = "ui/icons/contract_scroll.png", text = "Writ of " + house + " until day " + w.UntilDay });
	}

	function doWork( _c, _res )
	{
		local k = ::Contacts.Contracts.requestWork(_c);
		if (k == null)
		{
			_res.Text = _c.Name + " thinks for a while, then shakes their head. There is nothing they need done right now. Ask again another day.";
			_res.NoCharge <- true;
			return;
		}
		local home = k.getHome();
		local where = ::MSU.isNull(home) ? "" : " in " + home.getName();
		_res.Text = format("%s has something in mind for your company. \"%s. Come see me%s and we'll talk terms.\"",
			_c.Name, k.getName(), where);
		_res.List.push({ id = 10, icon = "ui/icons/contract_scroll.png", text = "New contract" + where + ": " + k.getName() });
		_res.ContractID <- k.getID();   // the Contacts screen offers to hear the terms right away
	}

	// R4.7: a private job (contact-exclusive work): Ask for work's contract, on the contact's own terms.
	function doPrivateJob( _c, _res )
	{
		local def = this.getDef("PrivateJob");
		local k = ::Contacts.Contracts.requestWork(_c);
		if (k == null)
		{
			_res.Text = _c.Name + " shakes their head. \"Nothing I'd trust to anyone else, not today.\"";
			_res.NoCharge <- true;
			return;
		}
		k.m.Flags.set("Contacts.Private", true);
		k.m.PaymentMult *= def.PayMult;
		// Review fix: with Reforged's Agent follower the contract was already started inside addContract, its pay
		// pool fixed before the line above. Raise the pool itself then.
		local pay = ::Contacts.Contracts.getM(k, "Payment", null);   // bug sweep: "in k.m" can miss inherited fields
		if (k.isStarted() && pay != null && ("Pool" in pay))
			pay.Pool *= def.PayMult;
		local now = ::Time.getVirtualTimeF();
		if (k.m.TimeOut > now)
			k.m.TimeOut += ::World.getTime().SecondsPerDay * def.ExtraDays;
		local home = k.getHome();
		local where = ::MSU.isNull(home) ? "" : " in " + home.getName();
		_res.Text = format("%s closes the door before saying a word. \"%s. This stays between us. Do it well and I won't forget it; botch it and I won't forget that either.\"", _c.Name, k.getName());
		_res.List.push({ id = 10, icon = "ui/icons/contract_scroll.png", text = "Private job" + where + ": " + k.getName() });
		_res.ContractID <- k.getID();
		_res.List.push({ id = 11, icon = "ui/icons/asset_money.png", text = format("%d%% more pay than usual", ((def.PayMult - 1.0) * 100).tointeger()) });
	}

	// M5: the fence's back room (black market) in their town.
	function doBlackMarket( _c, _town, _res )
	{
		local def = this.getDef("BlackMarket");
		local home = ::Contacts.Life.getHome(_c);
		local town = home != null ? home : _town;
		local s = ::new("scripts/entity/world/settlements/situations/contacts_black_market_situation");
		s.setFence(_c);
		town.addSituation(s, def.Days);
		_res.Text = format("%s looks you over, then nods at a door you hadn't noticed. \"For a few days, the back room is open to you. Don't make me regret it.\"", _c.Name);
		_res.List.push({ id = 10, icon = s.getIcon(), text = town.getName() + " now has " + s.getName() });
	}

	function doDiscount( _c, _town, _res )
	{
		local def = this.getDef("Discount");
		local s = ::new("scripts/entity/world/settlements/situations/contacts_patronage_situation");
		s.setPatron(_c);
		_town.addSituation(s, def.Days);
		_res.Text = format("%s sends word to the traders of %s that your company is to be treated well. For the next %d days, %s.",
			_c.Name, _town.getName(), def.Days, this.getProfile(_c).DiscountText);
		_res.List.push({ id = 10, icon = s.getIcon(), text = _town.getName() + " now has " + s.getName() });
	}

	// Who this kind of contact sends, without their traits. An elder of a southern village (Crock Pot) sends southerners.
	function baseRecruits( _c )
	{
		if (_c.Archetype == "elder")
		{
			local home = ::Contacts.Life.getHome(_c);
			if (home != null && home.isSouthern())
				return ::Contacts.Config.SouthElderRecruits;
		}
		return this.getProfile(_c).Recruits;
	}

	function getRecruitPool( _c )
	{
		local pool = clone this.baseRecruits(_c);
		foreach (t in _c.Traits)
		{
			local def = ::Contacts.Traits[t.ID];
			if ("RecruitPool" in def)
			{
				foreach (bg in def.RecruitPool)
				{
					if (pool.find(bg) == null)
						pool.push(bg);
				}
			}
		}
		return pool;
	}

	function doRecruits( _c, _town, _res )
	{
		local def = this.getDef("Recruits");
		local pool = this.getRecruitPool(_c);
		local s = ::new("scripts/entity/world/settlements/situations/contacts_recruits_situation");
		s.setPatron(_c, pool, def.RecruitsMult);
		_town.addSituation(s, def.Days);

		local roster = ::World.getRoster(_town.getID());
		local added = [];
		local picked = [];
		for (local i = 0; i < def.Count; i++)
		{
			local bro = roster.create("scripts/entity/tactical/player");
			local bg = pool[::Math.rand(0, pool.len() - 1)];
			picked.push(bg);
			bro.setStartValuesEx([bg + "_background"]);
			added.push(bro);
		}
		// A recruit from a hidden trait's circle gives the trait away: say so (sweep 4).
		local basePool = this.baseRecruits(_c);
		foreach (t in _c.Traits)
		{
			local td = ::Contacts.Traits[t.ID];
			if (t.Known || !("RecruitPool" in td))
				continue;
			foreach (bg in picked)
			{
				if (basePool.find(bg) == null && td.RecruitPool.find(bg) != null)
				{
					t.Known = true;
					_res.List.push({ id = 12, icon = ::Contacts.UI.traitIcon(t.ID), text = "You learn something about them: " + ::Contacts.UI.traitText(t) });
					break;
				}
			}
		}
		// Origins filter hire lists (e.g. Peasant Militia keeps only lowborn): apply it like vanilla's updateRoster.
		::World.Assets.getOrigin().onUpdateHiringRoster(roster);
		local names = [];
		local remaining = roster.getAll();
		foreach (bro in added)
		{
			if (remaining.find(bro) != null)
				names.push(bro.getName() + ", " + bro.getBackground().getNameOnly().tolower());
		}
		_res.Text = names.len() == 0
			? format("%s puts the word out, but nobody they send is the kind your company takes on. More recruits will still come to %s over the next %d days.", _c.Name, _town.getName(), def.Days)
			: format("%s puts the word out among people they trust. Before long, %s waiting to speak with you, and more will come to %s over the next %d days.",
				_c.Name, names.len() == 1 ? "one of them is" : names.len() + " of them are", _town.getName(), def.Days);
		foreach (n in names)
			_res.List.push({ id = 10, icon = "ui/icons/asset_brothers.png", text = n + " is available for hire" });
		_res.List.push({ id = 11, icon = s.getIcon(), text = _town.getName() + " now has " + s.getName() });
	}

	// ---------------------------------------------------------------- intel
	// Decided 2026-12-10: up to a few things a use, by the contact's kind (::Contacts.IntelKinds): places you haven't
	// found for the scouts (huntmaster, lord, vizier, scholar), news of the towns around for everyone else. Lords and
	// viziers with no hideout near tell court news instead. { Kind, Items, Crowns } or null.
	function findIntel( _c, _town )
	{
		local kindID = this.getProfile(_c).Intel;
		if (kindID == null || ::MSU.isNull(_town))
			return null;
		local kind = ::Contacts.IntelKinds[kindID];
		local items = ("News" in kind) ? this.findNews(kind, _town) : this.findPlaces(kind, _town);
		if (items.len() == 0 && ("Fallback" in kind))
		{
			kindID = kind.Fallback;
			kind = ::Contacts.IntelKinds[kindID];
			items = this.findNews(kind, _town);
		}
		if (items.len() == 0)
			return null;
		local def = this.getDef("Intel");
		local mult = ::Contacts.Manager.traitMult(_c, "ServiceCostMult", true);   // quoted from known traits (sweep 4)
		// The least for one thing, an even step more for each further one. A single place (the scholar's legendary
		// one) costs more the further it lies, as before.
		local share = kind.Max > 1 ? (items.len() - 1) / (kind.Max - 1).tofloat() : ::Math.minf(1.0, items[0].Distance / kind.Radius.tofloat());
		local crowns = (def.CrownsMin + share * (def.CrownsMax - def.CrownsMin)) * mult;
		return { Kind = kindID, Items = items, Crowns = (crowns / 10.0).tointeger() * 10 };
	}

	// Camps (or a legendary place) you haven't found within reach, nearest first; roaming beast packs after them.
	function findPlaces( _kind, _town )
	{
		local types = _kind.Places == null ? null : _kind.Places.filter(@(_, _n) _n in ::Const.FactionType).map(@(_n) ::Const.FactionType[_n]);
		local found = [];
		foreach (loc in ::World.EntityManager.getLocations())
		{
			if (::MSU.isNull(loc) || !loc.isAlive() || loc.isDiscovered())
				continue;
			if (loc.isLocationType(::Const.World.LocationType.Settlement) || loc.isLocationType(::Const.World.LocationType.AttachedLocation))
				continue;
			local unique = loc.isLocationType(::Const.World.LocationType.Unique);
			if (("UniqueOnly" in _kind) != unique)
				continue;   // legendary places are the scholar's alone (a nomad-held one isn't a hideout)
			if (!unique)
			{
				local f = ::World.FactionManager.getFaction(loc.getFaction());
				if (f == null || types.find(f.getType()) == null)
					continue;
			}
			local d = loc.getTile().getDistanceTo(_town.getTile());
			if (d <= _kind.Radius)
				found.push({ Location = loc, Distance = d, IsParty = false });
		}
		// Council bug B3: vanilla has no beast camps; beasts roam as parties. Kinds that include beasts also tell of
		// roaming packs (told as last seen; packs move), after the camps.
		if (types != null && types.find(::Const.FactionType.Beasts) != null)
		{
			local beasts = ::World.FactionManager.getFactionOfType(::Const.FactionType.Beasts);
			if (beasts != null)
			{
				foreach (u in beasts.getUnits())
				{
					if (::MSU.isNull(u) || !u.isAlive())
						continue;
					local d = u.getTile().getDistanceTo(_town.getTile());
					if (d <= _kind.Radius)
						found.push({ Location = u, Distance = d, IsParty = true });
				}
			}
		}
		found.sort(function( _a, _b ) {
			if (_a.IsParty != _b.IsParty)
				return _a.IsParty ? 1 : -1;
			return _a.Distance <=> _b.Distance;
		});
		return found.len() > _kind.Max ? found.slice(0, _kind.Max) : found;
	}

	// News of the towns within reach (not this one: you can see what's happening here), from the situations of the
	// kind's line, nearest first and one per town before a second from the same town. News told in the last
	// IntelNewsDays isn't sold again.
	function findNews( _kind, _town )
	{
		local told = this.newsTold();
		local today = this.today();
		local found = [];
		foreach (s in ::World.EntityManager.getSettlements())
		{
			if (!::Contacts.Manager.isAlive(s) || s.getID() == _town.getID())
				continue;
			local d = s.getTile().getDistanceTo(_town.getTile());
			if (d > _kind.Radius)
				continue;
			local seen = {};
			foreach (sit in s.getSituations())
			{
				local id = sit.getID();
				local short = id.find("situation.") == 0 ? id.slice(10) : id;
				if (_kind.News.find(short) == null || (id in seen))
					continue;
				seen[id] <- true;   // a stacked situation once
				local key = "n" + s.getID() + ":" + id;
				if ((key in told) && today - told[key] < ::Contacts.Config.IntelNewsDays)
					continue;
				found.push({ Town = s, Situation = sit, Key = key, Distance = d });
			}
		}
		found.sort(@(_a, _b) _a.Distance <=> _b.Distance);
		local ret = [];
		local towns = {};
		foreach (x in found)
		{
			if (ret.len() < _kind.Max && !(x.Town.getID() in towns))
			{
				ret.push(x);
				towns[x.Town.getID()] <- true;
			}
		}
		foreach (x in found)
		{
			if (ret.len() < _kind.Max && ret.find(x) == null)
				ret.push(x);
		}
		return ret;
	}

	function newsTold()
	{
		local s = ::Contacts.Manager.State;
		if (!("IntelNewsTold" in s) || s.IntelNewsTold == null)
			s.IntelNewsTold <- {};
		return s.IntelNewsTold;
	}

	// "far, to the north-west of Lydersted": vanilla's six distance words spread over 100 tiles (Intel's news reach).
	function whereFrom( _town, _tile, _dist )
	{
		local words = ::Const.Strings.Distance;
		local dist = words[::Math.min(words.len() - 1, (_dist / 100.0 * (words.len() - 1)).tointeger())];
		return dist + ", to the " + ::Const.Strings.Direction8[_town.getTile().getDirection8To(_tile)] + " of " + _town.getName();
	}

	function doIntel( _c, _town, _st, _res )
	{
		local t = _st.Target;
		local kind = ::Contacts.IntelKinds[t.Kind];
		local told = this.newsTold();
		local marked = 0;
		foreach (x in t.Items)
		{
			if ("Town" in x)
			{
				told[x.Key] <- this.today();
				local name = ::Contacts.UI.plainText(::Contacts.Contracts.getM(x.Situation, "Name", x.Situation.getID()));   // not Reforged's "(xN)" name (sweep 4)
				local desc = ::Contacts.UI.plainText(::Contacts.Contracts.getM(x.Situation, "Description", ""));
				_res.List.push({ id = 10, icon = x.Situation.getIcon(), text = format("%s (%s): %s%s", x.Town.getName(),
					this.whereFrom(_town, x.Town.getTile(), x.Distance), name, desc == "" ? "" : ". " + desc) });
				continue;
			}
			local loc = x.Location;
			local name = ::Contacts.UI.plainText(loc.getName());
			::World.uncoverFogOfWar(loc.getTile().Pos, 500.0);
			if (x.IsParty)
			{
				_res.List.push({ id = 10, icon = "ui/icons/vision.png", text = "Last seen: " + name + " (" + this.whereFrom(_town, loc.getTile(), x.Distance) + "). Packs move, so don't dawdle." });
				continue;
			}
			loc.setDiscovered(true);
			marked++;
			_res.List.push({ id = 10, icon = "ui/icons/vision.png", text = "Marked on your map: " + name + " (" + this.whereFrom(_town, loc.getTile(), x.Distance) + ")" });
		}
		::Contacts.Manager.trimTable(told, 60);
		_res.Text = format(kind.Say, _c.Name) + (marked > 0 ? (marked == 1 ? " The place is now marked on your map." : " The places are now marked on your map.") : "");
	}

	function withArticle( _name )
	{
		local first = _name.slice(0, 1).tolower();
		return ("aeiou".find(first) != null ? "an " : "a ") + _name;
	}

	// ---------------------------------------------------------------- introductions
	// An unknown contact linked to _c, allies first (highest link score).
	function findIntroduction( _c )
	{
		local m = ::Contacts.Manager;
		local best = null;
		local bestScore = 0;
		foreach (l in m.getLinksOf(_c.UID))
		{
			if (l.Score < ::Contacts.Config.RippleMinLinkScore)
				continue;
			local other = m.getContact(m.otherEnd(l, _c.UID));
			if (other == null || other.Known)
				continue;
			if (best == null || l.Score > bestScore)
			{
				best = { Contact = other, Link = l };
				bestScore = l.Score;
			}
		}
		return best;
	}

	function doIntroduction( _c, _st, _res )
	{
		local m = ::Contacts.Manager;
		local def = this.getDef("Introduction");
		local other = _st.Target.Contact;
		local link = _st.Target.Link;
		local start = ::Math.minf(def.StartFavorMax, ::Math.maxf(0.0, m.getStanding(_c) * def.StartFavorShare));
		other.Known = true;
		link.Known = true;
		_res.Introduced <- other.UID;
		local noble = ::Contacts.Talents.nobleIntroBonus(other);   // polish #23: a noble in the company
		if (noble != null)
			start += 10.0;
		if (other.Favor < start)
			m.addFavor(other.UID, start - other.Favor, "introduced by " + _c.Name, false);
		m.remember(other, "Met you through " + _c.Name, 0.0);

		local where = ::Contacts.Debug.homeName(other);
		_res.Text = format("%s writes a letter of introduction to %s, %s %s in %s. \"Tell them I sent you. They'll hear you out.\"",
			_c.Name, other.Name, m.linkKind(link.Score) == "ally" ? "a close ally" : "a friend", "of theirs", where);
		_res.List.push({ id = 10, icon = "ui/icons/special.png", text = "You now know " + other.Name + " (" + ::Contacts.Archetypes[other.Archetype].Name + ", " + where + ")" });
		if (start > 0)
			_res.List.push({ id = 11, icon = "ui/icons/relations.png", text = format("%s's Favor starts at %s", other.Name, m.getFavorLabel(other.Favor)) });
		if (noble != null)
			_res.List.push({ id = 12, icon = "ui/icons/asset_brothers.png", text = noble.getName() + "'s noble blood opens the door a little wider" });
		::Contacts.Debug.log("Introduced to " + other.Name + " by " + _c.Name);
	}
};
