// M4 pass 2, slice 2c: contacts speak. One greeting per visit, in the archetype's voice and
// shaped by how they feel about you. Bands: 0 hostile (Favor <= -50), 1 cold (<= -15), 2 neutral, 3 warm (>= 15),
// 4 close (>= 50). Two variants each; the day and the contact pick one, so it doesn't change between screens.

::Contacts.Voices <- {
	Lines = {
		lord = [
			["You stand in my hall after what you've done? Say your piece quickly.", "My guards have orders about men like you. Speak, and then go."],
			["I have little time for sellswords today.", "You may speak. I may not listen."],
			["Another company looking for my coin. Well, go on.", "Sellswords come and go. Let's see which you are."],
			["Ah, the captain. My steward speaks well of your company.", "Come in. There may be work worthy of you."],
			["My friend. Sit, drink, and tell me what you need.", "There's always a place at my table for your company."]
		],
		elder = [
			["We've buried enough because of your kind. Say what you came for.", "You're not welcome here, and you know why."],
			["Folk here remember things, sellsword.", "Keep your men out of trouble while you're in my village."],
			["Strangers, eh? We get a few. What do you want?", "If you're here to drink and pay, fine by me."],
			["Good to see you again. The children still talk about your company.", "You've done right by us. What can an old man do for you?"],
			["Our door's always open to you, captain. Always.", "Sit by the fire. You've earned more than one meal here."]
		],
		vizier = [
			["The Gilder's patience with you has ended. So has mine.", "You will be watched every step you take in this city."],
			["The city tolerates you. Do not mistake that for favor.", "State your business, and be brief."],
			["Crownlings are as many as grains of sand. Why should you matter?", "Speak. The Gilder's time, and mine, is not free."],
			["Your name has reached the palace, and not unkindly.", "The Gilder smiles on those who serve the city well."],
			["The city is in your debt, and I keep careful accounts.", "For you, the palace doors open a little wider."]
		],
		castellan = [
			["One more step and my archers will finish this.", "I've hanged better men than you from these walls."],
			["Keep your men outside the gate.", "I've no use for a company I can't trust."],
			["You've the look of men who've seen a fight. Good.", "Mind the watch rotation and we'll get along."],
			["Your company held the line where others ran. I remember.", "There's always a bunk and a ration for your men here."],
			["I'd trust your company with these walls. That's no small thing.", "If we're besieged, I want your banner beside mine."]
		],
		guildmaster = [
			["Your name is poison in every ledger in this town.", "No one here will trade with you, if I have a say."],
			["Business with you has been costly. Make this quick.", "I hope you've come to settle accounts."],
			["Trade or talk, either costs time. Which is it?", "Everyone has a price. What's yours today?"],
			["A pleasure, captain. Your company keeps the roads open.", "Good escorts are worth their weight in silver. Sit."],
			["My partner on the roads! What can the guild do for you?", "For you, the guild's books are always open."]
		],
		fence = [
			["You've a nerve, showing your face round here.", "Walk away while you still can."],
			["I don't know you. Remember that if anyone asks.", "Whatever you're selling, I'm not buying."],
			["Looking for something? Or looking to get rid of something?", "No names, no questions. That's how this works."],
			["Ah, my favorite sellsword. Anything interesting off the road?", "I've a little something set aside for you."],
			["For you, the back room. Always.", "Anything you need moved, you come to me first."]
		],
		prior = [
			["The gods keep a ledger too, sellsword. Yours is long.", "There is no sanctuary here for you."],
			["Have you come to confess? You'd need a week.", "Pray for your soul. I won't."],
			["Peace be with you, and with your blades, for now.", "Even sellswords need blessing. What brings you?"],
			["The brothers pray for your company's safe return.", "You've shown more charity than most lords. Welcome."],
			["Kneel with me a moment. Your company is in my prayers.", "You are always welcome in this house, captain."]
		],
		huntmaster = [
			["I've tracked worse beasts than you. Don't tempt me.", "Get out of my lodge."],
			["Your men trample the game trails. Keep them off.", "I've nothing for you."],
			["Hunting, are you? The woods are full of things that bite.", "Know a wolf from a wolfbane? Then maybe we can talk."],
			["Good to see you, captain. Bring any pelts worth the name?", "Your company hunts the big ones. I respect that."],
			["My lodge is yours. Tell me what's stalking the woods now.", "There's no hunter I'd rather share a fire with."]
		],
		drillmaster = [
			["I'd sooner train goats than help your lot.", "Off my yard."],
			["Your men are soft. I can see it from here.", "Don't waste my time."],
			["Recruits are recruits. Some live, most learn.", "Fighting men? Show me how you hold a spear."],
			["Your company fights like it means it. That's rare.", "Send me your green ones, I'll make them hard."],
			["Your lads are the best I've seen in years. Proud to know you.", "Anything you need from my yard is yours."]
		],
		thieftaker = [
			["I've a rope with your name on it.", "Give me one reason not to haul you in."],
			["I'm watching you, sellsword.", "Your company keeps poor company."],
			["Thieves, killers, sellswords. Some days I can't tell you apart.", "If you're here on business, make it lawful."],
			["You've helped keep this town honest. I won't forget it.", "Seen any faces I should know about?"],
			["Between your blades and my rope, this town sleeps sound.", "If you need a name found, I'm your man."]
		],
		scholar = [
			["I've written about men like you. None of it kind.", "I've nothing to say to you."],
			["Please don't touch anything.", "I'm very busy. Terribly busy."],
			["A sellsword in a library. How unusual.", "You've seen the world. Tell me something I don't know."],
			["Ah, captain! I've been longing to hear what you found out there.", "Your company has given my studies more than any patron."],
			["My dear friend, sit, sit. I've a new manuscript to show you.", "Whatever I know is yours to ask."]
		],
		herbalist = [
			["I'll not brew a drop for you.", "Leave, before I give you something you'll regret."],
			["Mind your boots, those are seedlings.", "I've no remedies for your sort today."],
			["Wounds, fevers, or something worse?", "Everyone needs a healer eventually. What's ailing you?"],
			["Your lads come back alive more often than most. I like that.", "I've set aside a few salves for your company."],
			["Come in, come in. I've your usual ready.", "For you, my best tinctures and no charge for the advice."]
		]
	},

	Want = [
		"Have you brought what I asked for?",
		"I haven't forgotten what I asked of you. Have you?",
		"About that favor I asked..."
	],
	Bounty = [
		"Every crown I've spent on your head will be worth it.",
		"I'm surprised you're still breathing."
	],
	Heir = [
		"I've heard what my predecessor thought of you. We'll see if they were right.",
		"I've inherited many things. Your company is one of them, it seems."
	],
	// A known trait's tell (used now and then instead of the greeting).
	Tells = {
		greedy = "Coin talks. Let's hear what yours has to say.",
		generous = "Never let it be said I sent a friend away empty-handed.",
		pious = "The gods watch us all, captain. Remember that.",
		old_soldier = "I've stood in a shield wall or two myself. Your men stand well.",
		woodsman = "I can smell the forest on you. Been out east?",
		learned = "Did you know the old empire built roads like these? Fascinating.",
		gambler = "Fancy a wager while we talk?",
		impatient = "Get to the point, I haven't got all day.",
		vindictive = "I never forget a slight, captain. Nor a kindness.",
		underworld = "Keep your voice down. Walls have ears in this town."
	},

	function band( _favor )
	{
		return _favor <= -50.0 ? 0 : _favor <= -15.0 ? 1 : _favor < 15.0 ? 2 : _favor < 50.0 ? 3 : 4;
	}

	function pick( _list, _c )
	{
		return _list[(::World.getTime().Days + _c.UID) % _list.len()];
	}

	function greeting( _c )
	{
		local life = ::Contacts.Life;
		if (life.hasBounty(_c))
			return this.pick(this.Bounty, _c);
		if (life.hasWant(_c))
			return this.pick(this.Want, _c);
		if (("PredecessorUID" in _c) && _c.PredecessorUID != -1 && ::World.getTime().Days - _c.CreatedDay < 20)
			return this.pick(this.Heir, _c);
		if ((::World.getTime().Days + _c.UID) % 4 == 0)
		{
			foreach (t in _c.Traits)
			{
				if (t.Known && (t.ID in this.Tells))
					return this.Tells[t.ID];
			}
		}
		local lines = _c.Archetype in this.Lines ? this.Lines[_c.Archetype] : this.Lines.elder;
		return this.pick(lines[this.band(_c.Favor)], _c);
	}

	// What the barkeep says about someone worth knowing (a paid rumor).
	function tavernHint( _c )
	{
		switch (_c.Archetype)
		{
			case "fence": return "Buys what others can't sell, and asks no questions.";
			case "thieftaker": return "Finds people who'd rather not be found.";
			case "huntmaster": return "Knows every beast in these woods by its tracks.";
			case "herbalist": return "Their salves have saved more men than any surgeon's.";
			case "scholar": return "Knows the old stories, and the places they happened.";
			case "prior": return "The faithful listen when they speak.";
			case "drillmaster": return "Trains the militia; knows every fighting man for miles.";
			case "guildmaster": return "Half the coin in town passes through their hands.";
			case "castellan": return "Holds the keep, and the lord's ear.";
		}
		return "Folk around here listen to them.";
	}
};
