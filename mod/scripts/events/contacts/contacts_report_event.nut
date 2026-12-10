// "Word travels" (synthesis A5, the contact's history made visible): shown after a contract with a contact ends.
// Lists the patron and everyone whose Favor moved through the network, with mood masks and label changes.
this.contacts_report_event <- this.inherit("scripts/events/event", {
	m = {
		Report = null,
		Lists = [],
		SavedLastEventID = null,
		Actor0 = null,
		Actor1 = null
	},
	function create()
	{
		this.m.ID = "event.contacts_report";
		this.m.Title = "Word Travels";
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
				::Contacts.safeCall("word travels screen", @() _event.build(screen));
				if (this.Options.len() == 0)
					this.Options.push({ Text = "So be it.", function getResult( _event ) { return 0; } });
			}
		});
	}

	function setReport( _r )
	{
		this.m.Report = _r;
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
		this.m.Report = null;
		this.m.Lists = [];
		this.m.Actor0 = null;
		this.m.Actor1 = null;
	}

	function build( _screen )
	{
		local m = ::Contacts.Manager;
		local ui = ::Contacts.UI;
		local r = this.m.Report;

		// One line per contact: sum their changes (ripple can touch someone twice).
		local byUID = {};
		local order = [];
		foreach (ch in r.Changes)
		{
			if (!(ch.UID in byUID))
			{
				byUID[ch.UID] <- { UID = ch.UID, Delta = 0.0, Before = ch.Before };
				order.push(ch.UID);
			}
			byUID[ch.UID].Delta += ch.Delta;
		}

		local verbs = { success = "finished", poor = "barely finished", fail = "failed", cancel = "walked away from" };
		_screen.Text = "[img]gfx/ui/events/event_20.png[/img]Word of how the %companyname% " + verbs[r.Outcome] + " the contract '" + r.Contract + "' spreads among those who care.";

		local items = [];
		local unknown = 0;
		local biggest = null;
		foreach (uid in order)
		{
			local e = byUID[uid];
			local c = m.getContact(uid);
			if (c == null)
				continue;
			if (uid != r.PatronUID && (e.Delta < 1.0 && e.Delta > -1.0))
				continue;   // first, so a tiny ripple doesn't count as "someone you haven't met heard" (sweep 3)
			if (!c.Known)
			{
				unknown++;
				continue;
			}
			local before = m.getFavorLabel(e.Before);
			local end = m.clampFavor(e.Before + e.Delta);   // bug sweep 2: this report's own end, not today's Favor
			local after = m.getFavorLabel(end);
			local change = before == after ? after : before + " to " + after;
			local delta = (e.Delta >= 0 ? e.Delta + 0.5 : e.Delta - 0.5).tointeger();
			local color = delta >= 0 ? ::Const.UI.Color.PositiveEventValue : ::Const.UI.Color.NegativeEventValue;
			local who = uid == r.PatronUID ? c.Name + " (your employer)" : c.Name;
			items.push({ id = 10, icon = ui.moodIcon(end), text = who + ": " + change + " [color=" + color + "](" + (delta >= 0 ? "+" : "") + delta + ")[/color]" });
			if (uid != r.PatronUID && (biggest == null || ::Math.abs(delta) > ::Math.abs(biggest.D)))
				biggest = { C = c, D = delta };
		}
		if (unknown > 0)
			items.push({ id = 11, icon = "ui/icons/unknown_traits.png", text = unknown == 1 ? "Someone you haven't met heard about it too." : unknown + " people you haven't met heard about it too." });
		if (items.len() != 0)
			this.m.Lists.push({ title = "Who heard", items = items, fixed = false });

		local patron = m.getContact(r.PatronUID);
		if (patron != null)
		{
			local e0 = m.getEntity(patron);
			if (e0 != null)
			{
				_screen.Characters.push(e0.getImagePath());
				this.m.Actor0 = e0;
			}
		}
		if (biggest != null)
		{
			local e1 = m.getEntity(biggest.C);
			if (e1 != null && _screen.Characters.len() == 1)
			{
				_screen.Characters.push(e1.getImagePath());
				this.m.Actor1 = e1;
			}
		}
		_screen.Options.push({ Text = "Word gets around.", function getResult( _event ) { return 0; } });
	}
});
