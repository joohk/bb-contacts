// M4 pass 3b: people you bring (see people.nut).

// #23: a new recruit may know someone; a tied brother's death is felt.
::Contacts.HooksMod.hook("scripts/entity/tactical/player", function(q) {
	q.onHired = @(__original) function()
	{
		local ret = __original();
		local self = this;
		::Contacts.safeCall("recruit tie", @() ::Contacts.People.onHired(self));
		return ret;
	}

	q.onDeath = @(__original) function( _killer, _skill, _tile, _fatalityType )
	{
		local self = this;
		if (_fatalityType != ::Const.FatalityType.Unconscious)
			::Contacts.safeCall("tied brother died", @() ::Contacts.People.onBroDied(self));
		return __original(_killer, _skill, _tile, _fatalityType);
	}
});

// The tie in the brother's background tooltip ("Wanted by Ulrich, thief-taker of Tiefbach").
::Contacts.HooksMod.hookTree("scripts/skills/backgrounds/character_background", function(q) {
	q.getTooltip = @(__original) function()
	{
		local ret = __original();
		local self = this;
		::Contacts.safeCall("tie tooltip", function() {
			if (ret == null || ::Contacts.Manager.State == null || self.getContainer() == null)
				return;
			foreach (e in ret)
				if (("id" in e) && e.id == 7720) return;
			local actor = self.getContainer().getActor();
			if (::MSU.isNull(actor))
				return;
			if (typeof actor == "instance" && (actor instanceof ::WeakTableRef))
				actor = actor.get();   // the skill container holds its actor by weak reference
			local t = ::Contacts.People.tieOf(actor);
			if (t != null)
				ret.push({ id = 7720, type = "hint", icon = ::Contacts.UI.archetypeIcon(t.C.Archetype), text = ::Contacts.People.tieText(t.Kind, t.C) });
		});
		return ret;
	}
});

// Polish #22: the warmest contact in town is among those who greet you (vanilla's friendly-town event).
::Contacts.HooksMod.hook("scripts/events/events/enter_friendly_town_event", function(q) {
	q.create = @(__original) function()
	{
		__original();
		foreach (s in this.m.Screens)
		{
			if (s.ID != "A")
				continue;
			local orig = s.start;
			s.start = function( _event )
			{
				orig.call(this, _event);
				local screen = this;
				::Contacts.safeCall("known face", @() ::Contacts.Faces.greet(screen, _event));
			};
		}
	}
});

// Polish #22 (rest): the greenskin investigation comes from the lord you know best.
::Contacts.HooksMod.hook("scripts/events/events/crisis/greenskins_investigation_event", function(q) {
	q.onUpdateScore = @(__original) function()
	{
		__original();
		if (this.m.Score > 0)
		{
			local self = this;
			::Contacts.safeCall("known lord", @() ::Contacts.Faces.preferKnownLord(self));
		}
	}
});

// #22: invoke a contact's name when the lawmen come for one of your men.
::Contacts.HooksMod.hook("scripts/events/events/lawmen_after_criminal_event", function(q) {
	q.create = @(__original) function()
	{
		__original();
		local a = null;
		foreach (s in this.m.Screens)
			if (s.ID == "A") a = s;
		if (a == null)
			return;
		local orig = a.start;
		a.start = function( _event )
		{
			orig.call(this, _event);
			local screen = this;
			::Contacts.safeCall("invoke option", @() ::Contacts.People.addInvokeOption(screen, _event));
		};
		this.m.Screens.push({
			ID = "ContactsInvokeWin",
			Text = "[img]gfx/ui/events/event_78.png[/img]You tell the captain whose company this is, and whose name stands behind it. His face changes. He looks at the bannerman, then back at you, and lets the drawing roll shut.%SPEECH_ON%We'll tell the lord we didn't find him.%SPEECH_OFF%The lawmen turn their horses and ride back the way they came. Somewhere, someone will hear that their name was spent today.",
			Image = "",
			Banner = "",
			List = [],
			Characters = [],
			Options = [{ Text = "A name is worth more than a sword, sometimes.", function getResult( _event ) { return 0; } }],
			function start( _event )
			{
				this.Banner = _event.m.NobleHouse.getUIBannerSmall();
				this.List = ::Contacts.People.LastList;
			}
		});
		this.m.Screens.push({
			ID = "ContactsInvokeFail",
			Text = "[img]gfx/ui/events/event_90.png[/img]You name your patron. The captain laughs, and some of his riders laugh with him.%SPEECH_ON%Then your patron can come and ask for him himself. Hand him over, sellsword.%SPEECH_OFF%So much for that.",
			Image = "",
			Banner = "",
			List = [],
			Characters = [],
			Options = [
				{ Text = "The company would only suffer if we fought over this. The man is yours.", function getResult( _event ) { return "B"; } },
				{ Text = "We'll not give him up.", function getResult( _event ) { return "C"; } }
			],
			function start( _event )
			{
				this.Banner = _event.m.NobleHouse.getUIBannerSmall();
				this.List = ::Contacts.People.LastList;
			}
		});
	}
});
