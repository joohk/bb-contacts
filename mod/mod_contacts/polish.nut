// Polish (council leftovers): summons (#19), known faces in vanilla's town-entry event (#22), company talents (#23).

::Contacts.Summons <- {
	Cfg = { MinFavor = 30.0, Chance = 50, Days = [5, 7], ComeFavor = 3.0, MissFavor = -2.0 },

	function today()
	{
		return ::World.getTime().Days;
	}

	// Instead of a plain want letter, someone who likes you asks you to come.
	function maybeSummon( _c )
	{
		if (!_c.Known || _c.Favor < this.Cfg.MinFavor || ::Math.rand(1, 100) > this.Cfg.Chance || (("Summons" in _c) && _c.Summons != null))
			return false;   // bug sweep 2: never from someone the company hasn't met
		local home = ::Contacts.Life.getHome(_c);
		if (home == null || !home.isAlive())
			return false;
		local days = ::Math.rand(this.Cfg.Days[0], this.Cfg.Days[1]);
		local sit = ::new("scripts/entity/world/settlements/situations/contacts_summons_situation");
		sit.setContact(_c);
		home.addSituation(sit, days + 1);   // shown through the last day it counts (sweep 3: it left a day early)
		_c.Summons <- { Until = this.today() + days, Town = home.getID() };
		::Contacts.Letters.post("summons", _c.UID, { Town = home.getName(), Days = days, Until = _c.Summons.Until }, true);
		::Contacts.Debug.log("Summons: " + _c.Name + " awaits you in " + home.getName());
		return true;
	}

	function onEnter( _s )
	{
		local m = ::Contacts.Manager;
		if (m.State == null)
			return;
		local sid = _s.getID();
		local first = -1;
		foreach (c in m.State.Contacts)   // review fix: everyone who sent for you here is credited, not just the first
		{
			if (!("Summons" in c) || c.Summons == null || c.Summons.Town != sid)
				continue;
			c.Summons = null;
			m.addFavor(c.UID, this.Cfg.ComeFavor, "you came when they called", false);
			m.remember(c, "You came when they sent for you", this.Cfg.ComeFavor);
			if (first == -1)
				first = c.UID;
		}
		if (first == -1)
			return;
		foreach (sit in clone _s.getSituations())
			if (sit.getID() == "situation.contacts_summons") _s.removeSituationByInstance(sit.getInstanceID());
		local town = _s;
		::Time.scheduleEvent(::TimeUnit.Real, 700, function( _t ) {
			::Contacts.safeCall("summons dialog", @() ::Contacts.UI.openTownMeeting(town, first));
		}, null);
	}

	// The want behind it was met elsewhere: no need to come (bug sweep 2: it still cost Favor when it ran out).
	function clear( _c )
	{
		if (!("Summons" in _c) || _c.Summons == null)
			return;
		local town = ::World.getEntityByID(_c.Summons.Town);
		_c.Summons = null;
		if (::MSU.isNull(town))
			return;
		foreach (sit in clone town.getSituations())
			if (sit.getID() == "situation.contacts_summons" && ::Contacts.Contracts.getM(sit, "ContactName", "") == _c.Name)
				town.removeSituationByInstance(sit.getInstanceID());
	}

	function onNewDay( _day )
	{
		foreach (c in ::Contacts.Manager.State.Contacts)
		{
			if (("Summons" in c) && c.Summons != null && _day > c.Summons.Until)
			{
				this.clear(c);   // the town's marker goes with it (sweep 3)
				::Contacts.Manager.addFavor(c.UID, this.Cfg.MissFavor, "you didn't come", false);
				::Contacts.Manager.remember(c, "Sent for you; you never came", this.Cfg.MissFavor);   // the want may still be open (sweep 4)
			}
		}
	}
};

// #22: known faces. Vanilla's "you enter a friendly town" greeting comes from someone you know there.
::Contacts.Faces <- {
	GreetDays = 7,

	function greeter( _town )
	{
		local m = ::Contacts.Manager;
		if (m.State == null || ::MSU.isNull(_town))
			return null;
		local best = null;
		local day = ::World.getTime().Days;
		foreach (c in ::Contacts.Services.getTownContacts(_town))
		{
			if (c.Favor < 20.0 || (("GreetDay" in c) && day - c.GreetDay < this.GreetDays))
				continue;
			if (best == null || c.Favor > best.Favor)
				best = c;
		}
		return best;
	}

	function greet( _screen, _event )
	{
		local town = ::Contacts.Contracts.getM(_event, "Town", null);
		local c = this.greeter(town);
		if (c == null)
			return;
		local m = ::Contacts.Manager;
		local e = m.getEntity(c);
		if (e != null && _screen.Characters.len() == 0)
			_screen.Characters.push(e.getImagePath());
		c.GreetDay <- ::World.getTime().Days;
		m.addFavor(c.UID, 2.0, "greeted you in town", false);
		_screen.List.push({ id = 30, icon = ::Contacts.UI.moodIcon(c.Favor), text = c.Name + " is among those who come out to greet you" });
	}
};

// #22 (rest): vanilla's greenskin investigation asks a favor of a random noble of the house; prefer the lord you
// know best, so the witness bridge (D54) credits them by name.
::Contacts.Faces.preferKnownLord <- function( _event )
{
	local m = ::Contacts.Manager;
	local house = ::Contacts.Contracts.getM(_event, "NobleHouse", null);
	if (m.State == null || ::MSU.isNull(house))
		return;
	local best = null;
	foreach (c in m.contactsWhere(@(_c) _c.FactionID == house.getID() && _c.Archetype == "lord" && _c.Known && _c.Favor >= 0.0))
	{
		if (m.getEntity(c) != null && (best == null || c.Favor > best.Favor))
			best = c;
	}
	if (best != null)
		_event.m.Noble = m.getEntity(best);
};

// #23 company talents: a noble in the company warms introductions to lords; a thief or gambler hears where the fence is.
::Contacts.Talents <- {
	function has( _ids )
	{
		foreach (bro in ::World.getPlayerRoster().getAll())
		{
			local bg = bro.getBackground();
			if (bg != null && _ids.find(bg.getID()) != null)
				return bro;
		}
		return null;
	}

	function nobleIntroBonus( _other )
	{
		if (_other.Archetype != "lord")
			return null;
		return this.has(["background.disowned_noble", "background.bastard", "background.adventurous_noble"]);
	}

	// A thief or gambler in the company points out the town's hidden fence or thief-taker (rumors.nut, "talent").
	function fenceRumor( _s )
	{
		return ::Contacts.Rumors.one("talent", _s, true);
	}
};
