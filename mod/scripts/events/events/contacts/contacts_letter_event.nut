// Slice 2c letters (council #7, plumbing PH): a contact's letter, carried by vanilla's saved news. Lives in the event
// pool (scripts/events/events/), so vanilla fires it on the road like its own news events (score 2000 while a letter
// waits). Rendering is the news dialog's; ::Contacts.Letters.compose turns the saved entry into its data.
this.contacts_letter_event <- this.inherit("scripts/events/contacts/contacts_news_event", {
	m = {
		News = null
	},
	function create()
	{
		this.contacts_news_event.create();
		this.m.ID = "event.contacts_letter";
		this.m.Title = "A Letter";   // no cooldown: special events ignore it; Letters.SpacingDays paces them
	}

	function onUpdateScore()
	{
		// Whenever one of ours waits, even with Contacts off after a failed load: vanilla holds back every other event
		// while news waits, so it must be read (it falls back to "the ink has run"; sweep 4).
		this.m.Score = 0;
		if (::World.Statistics.hasNews(::Contacts.Letters.NewsType))
			this.m.Score = 2000;
	}

	function onPrepare()
	{
		this.m.News = ::World.Statistics.popNews(::Contacts.Letters.NewsType);
		local box = { Data = null };   // a closure can't assign an outer local
		local news = this.m.News;
		::Contacts.safeCall("letter", function() { if (news != null) box.Data = ::Contacts.Letters.compose(news); });
		if (box.Data == null)
			box.Data = { Title = "A Letter", Text = "A letter arrives, but the ink has run and you can't make it out.", Characters = [], List = [] };
		this.setNews("news", box.Data);
	}

	function onClear()
	{
		this.contacts_news_event.onClear();
		this.m.News = null;
	}
});
