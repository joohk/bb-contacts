// M4 news dialogs, shown through ::Contacts.UI's queue once the screen is free:
//  - "news": deaths and heirs, a price on your head, a favor returned (text, portraits, optional Favor changes)
//  - "hunters": a hostile contact's bounty hunters catch up with the company (fight, or pay them off), F8
this.contacts_news_event <- this.inherit("scripts/events/event", {
	m = {
		Kind = "news",
		Data = null,
		Lists = [],
		SavedLastEventID = null,
		Actor0 = null,
		Actor1 = null
	},
	function create()
	{
		this.m.ID = "event.contacts_news";
		this.m.Title = "News";
		this.m.IsSpecial = true;
		this.m.Screens = [];
		this.m.Lists = [];
		this.m.Screens.push({
			ID = "A",
			Text = "",
			Image = "",
			List = [],
			Characters = [],
			Options = [],
			function start( _event )
			{
				local screen = this;   // a lambda's `this` is its caller's, not this table
				::Contacts.safeCall("news screen", @() _event.build(screen));
				if (this.Options.len() == 0)
					this.Options.push({ Text = "So be it.", function getResult( _event ) { return 0; } });
			}
		});
	}

	function setNews( _kind, _data )
	{
		this.m.Kind = _kind;
		this.m.Data = _data;
		if (_kind == "news" && "Title" in _data)
			this.m.Title = _data.Title;
		else if (_kind == "hunters")
			this.m.Title = "Hunters";
	}

	function onUpdateScore()
	{
		this.m.Score = 0;
	}

	function getUIList()
	{
		return this.m.Lists.len() != 0 ? this.m.Lists : this.event.getUIList();
	}

	function onClear()
	{
		if (this.m.SavedLastEventID != null)
			::World.Events.m.LastEventID = this.m.SavedLastEventID;
		this.m.SavedLastEventID = null;
		this.m.Data = null;
		this.m.Lists = [];
		this.m.Actor0 = null;
		this.m.Actor1 = null;
	}

	function addPortrait( _uid, _screen )
	{
		local m = ::Contacts.Manager;
		local c = m.getContact(_uid);
		local e = c == null ? null : m.getEntity(c);
		if (e == null || _screen.Characters.len() >= 2)
			return;
		_screen.Characters.push(e.getImagePath());
		this.m[_screen.Characters.len() == 1 ? "Actor0" : "Actor1"] = e;
	}

	function build( _screen )
	{
		if (this.m.Kind == "hunters")
			this.buildHunters(_screen);
		else
			this.buildNews(_screen);
	}

	function buildNews( _screen )
	{
		local d = this.m.Data;
		if ("WarnUID" in d)
		{
			::Contacts.Life.onBountyWarningShown(d.WarnUID);
			if (("warn" + d.WarnUID) in ::Contacts.UI.QueuedHunters)
				delete ::Contacts.UI.QueuedHunters["warn" + d.WarnUID];
		}
		local m = ::Contacts.Manager;
		_screen.Text = "[img]gfx/ui/events/event_20.png[/img]" + d.Text;
		if ("Characters" in d)
			foreach (uid in d.Characters) this.addPortrait(uid, _screen);
		local items = [];
		if ("List" in d && d.List != null)
			items.extend(d.List);
		// Favor changes, one line per contact (summed), like "Word Travels".
		if ("Changes" in d && d.Changes != null)
			items.extend(::Contacts.UI.changeLines(d.Changes));
		if (items.len() != 0)
			this.m.Lists.push({ title = "", items = items, fixed = false });
		_screen.Options.push({ Text = ("Button" in d) ? d.Button : "So be it.", function getResult( _event ) { return 0; } });
	}

	// F8: the hunters a hostile contact sent. Vanilla's own ambushes (e.g. man_in_forest_event) start the fight
	// the same way: addUnitsToCombat with a spawn list, so Reforged / Dynamic Spawns compose the party (C6).
	function buildHunters( _screen )
	{
		local m = ::Contacts.Manager;
		local c = m.getContact(this.m.Data.UID);
		local box = { W = null };   // pass 3c: the warrant (champion, strike, value) before the bounty is spent
		::Contacts.safeCall("warrant", function() { box.W = ::Contacts.Intrigue.snapshot(c); });
		local w = box.W;
		this.m.Data.Warrant <- w;
		::Contacts.Life.onHuntersShown(this.m.Data.UID);   // only now is the bounty spent (council bug B2)
		if (("hunt" + this.m.Data.UID) in ::Contacts.UI.QueuedHunters)
			delete ::Contacts.UI.QueuedHunters["hunt" + this.m.Data.UID];
		local name = c == null ? "Someone you wronged" : c.Name;
		if (c != null)
			this.addPortrait(c.UID, _screen);
		local crowns = w != null ? w.Value : (c == null ? 300 : 250 + (c.Influence * 5.0).tointeger() / 50 * 50);
		this.m.Data.Crowns <- crowns;
		if (w != null)
			_screen.Text = "[img]gfx/ui/events/event_07.png[/img]A band of hard men steps onto the road, crossbows already wound. At their head walks " + ::Contacts.UI.eventSafe(w.Hunter)
				+ (w.Company != "" ? " of " + ::Contacts.UI.eventSafe(::Contacts.Intrigue.company(w.Company)) : "") + ", who unrolls a warrant and reads it aloud. \"The %companyname%. "
				+ format("%d crowns", w.Value) + ", sworn by " + name + ".\"" + (w.Strikes > 0 ? " You have met these hunters before. There are more of them this time." : "");
		else
			_screen.Text = "[img]gfx/ui/events/event_07.png[/img]A band of hard men steps onto the road, crossbows already wound. Their leader unrolls a writ and squints at it. \"The %companyname%? "
				+ name + " sends regards, and good coin for your heads.\"";
		_screen.Options.push({
			Text = "To arms!",
			function getResult( _event )
			{
				_event.startFight();
				return 0;
			}
		});
		if (w != null && w.Honorable)
			_screen.Text += " There's no talk of payment. This one can't be bought.";
		else if (::World.Assets.getMoney() >= crowns)
		{
			_screen.Options.push({
				Text = format("Offer them %d crowns to forget they found you.", crowns),
				function getResult( _event )
				{
					_event.payOff();
					return 0;
				}
			});
		}
	}

	function startFight()
	{
		::Contacts.Documents.PendingWrit = this.m.Data.UID;   // stretch #4: their writ drops if you win
		local cfg = ::Contacts.Config.Life;
		local c = ::Contacts.Manager.getContact(this.m.Data.UID);
		if (c != null)
			::Contacts.Manager.remember(c, "Sent hunters after you", 0.0);
		local p = ::World.State.getLocalCombatProperties(::World.State.getPlayer().getPos());
		p.CombatID = "Event";
		p.Music = ::Const.Music.BanditTracks;
		p.IsAutoAssigningBases = false;
		p.Entities = [];
		local w = ("Warrant" in this.m.Data) ? this.m.Data.Warrant : null;
		local strength = ::Math.rand(cfg.HunterStrength[0], cfg.HunterStrength[1]) * ::Contacts.Intrigue.huntersStrength(w) / 100.0;
		::Const.World.Common.addUnitsToCombat(p.Entities, ::Const.World.Spawn.BountyHunters, strength * this.getReputationToDifficultyLightMult(), ::Const.Faction.Enemy);
		::Contacts.safeCall("champion", @() ::Contacts.Intrigue.addChampion(p.Entities, w));   // pass 3c: the named champion leads them
		::World.State.startScriptedCombat(p, false, false, true);
		::Contacts.Debug.log("Hunters of " + (c == null ? "?" : c.Name) + ": fight");
	}

	function payOff()
	{
		local c = ::Contacts.Manager.getContact(this.m.Data.UID);
		::World.Assets.addMoney(-this.m.Data.Crowns);
		if (c != null)
			::Contacts.Manager.remember(c, "Their hunters took your coin and left", 0.0);
		::Contacts.Debug.log("Hunters of " + (c == null ? "?" : c.Name) + ": paid " + this.m.Data.Crowns);
	}
});
