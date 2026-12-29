// The town's Contacts screen: everyone here on the left, the person you're talking to on the right. Nothing opens a
// second page: picking someone, asking a service, trading and reading the outcome all happen in this one dialog.
// It is a module of vanilla's town screen, like the shop, so Leave, Escape, the character screen and events work as
// they do there. Data and rules come from the scripts (mod_contacts/town_screen.nut); this file only draws them.
// Runs on the original engine too (old Coherent WebKit): ES5, and no CSS newer than the game's own.
"use strict";

var ContactsTownDialogModule = function (_parent)
{
	this.mSQHandle = null;
	this.mParent = _parent;
	this.mAssets = new WorldTownScreenAssets(_parent);

	this.mContainer = null;
	this.mDialogContainer = null;
	this.mLeaveButton = null;
	this.mPeopleList = null;
	this.mPeople = null;
	this.mPeopleFooter = null;
	this.mPerson = null;
	this.mTabs = {};
	this.mBodyList = null;
	this.mBody = null;
	this.mResult = null;

	this.mData = null;          // what the scripts sent last: Town, Contacts, Hidden, News
	this.mFresh = null;         // the person on the right, as the scripts sent them
	this.mDetail = null;        // the same as shown: after a button press, with what is over still in its place
	this.mSelectedUID = -1;
	this.mTab = 'talk';         // kept when you pick someone else, so prices and services can be compared
	this.mShowsNews = false;
	this.mWaiting = false;      // a button was pressed and its answer isn't in yet
	this.mBusy = false;         // the same, and a moment longer: no other button works
	this.mBusyTimer = null;
	this.mLastDeal = null;      // the last trade: { Do, Key }
	this.mIsVisible = false;
};

ContactsTownDialogModule.ID = 'ContactsDialogModule';
ContactsTownDialogModule.FAVOR_ICON = 'ui/icons/relations.png';
ContactsTownDialogModule.CROWNS_ICON = 'ui/icons/asset_money.png';
ContactsTownDialogModule.INFLUENCE_ICON = 'ui/icons/asset_business_reputation.png';
ContactsTownDialogModule.RESULT_MAX_SHARE = 0.62;   // of the room under the tabs; longer results scroll
ContactsTownDialogModule.SETTLE_DELAY = 350;        // ms before buttons work again after an answer (a double click never buys twice)
ContactsTownDialogModule.ANSWER_TIMEOUT = 3000;

// ---------------------------------------------------------------- small helpers

ContactsTownDialogModule.contactTooltip = function (_uid)
{
	return { contentType: 'msu-generic', modId: 'mod_contacts', elementId: 'Contact+' + _uid };
};

ContactsTownDialogModule.textTooltip = function (_title, _text)
{
	return { contentType: 'verbatim', tooltip: [{ id: 1, type: 'title', text: _title }, { id: 2, type: 'description', text: _text }] };
};

// The game's text markup ([color=...]) to HTML. The game's green and red for events are too dark on our panels.
ContactsTownDialogModule.html = function (_text)
{
	var text = _text.replace(/#1e861e/gi, '#6fbf4a').replace(/#a22424/gi, '#e0604a');
	return XBBCODE.process({ text: text, removeMisalignedTags: false, addInLineBreaks: true }).html;
};

ContactsTownDialogModule.icon = function (_path, _class)
{
	return $('<img class="' + (_class || '') + '"/>').attr('src', Path.GFX + _path);
};

ContactsTownDialogModule.signed = function (_n)
{
	return (_n >= 0 ? '+' : '') + _n;
};

// Colours a feeling: 20 or more is good, -20 or less is bad (as on the relations screen).
ContactsTownDialogModule.setTone = function (_element, _value)
{
	_element.toggleClass('is-good', _value >= 20).toggleClass('is-bad', _value <= -20);
};

// Rows already on screen stay where they are after a button press; new ones go last.
ContactsTownDialogModule.keepOrder = function (_new, _old, _key)
{
	var rank = {};
	for (var i = 0; i < _old.length; ++i)
		rank[_old[i][_key]] = i;
	for (var j = 0; j < _new.length; ++j)
		if (!(_new[j][_key] in rank)) rank[_new[j][_key]] = _old.length + j;
	_new.sort(function (_a, _b) { return rank[_a[_key]] - rank[_b[_key]]; });
};

// Scaled from its own size and centred by CSS, so it doesn't matter whether the dialog is on screen yet.
ContactsTownDialogModule.portrait = function (_parentDiv, _path, _scale)
{
	if (_path === null || _path === undefined)
		return;
	_parentDiv.createImage(Path.PROCEDURAL + _path, function (_image)
	{
		var w = _image[0].naturalWidth * _scale;
		var h = _image[0].naturalHeight * _scale;
		_image.css({ width: w, height: h, 'margin-left': -w / 2, 'margin-top': -h / 2 });
		_image.removeClass('opacity-none');
	}, null, 'opacity-none contacts-td-face');
};

// ---------------------------------------------------------------- module plumbing (as in vanilla's town dialogs)

ContactsTownDialogModule.prototype.isConnected = function ()
{
	return this.mSQHandle !== null;
};

ContactsTownDialogModule.prototype.onConnection = function (_handle)
{
	this.mSQHandle = _handle;
};

ContactsTownDialogModule.prototype.onDisconnection = function ()
{
	this.mSQHandle = null;
};

ContactsTownDialogModule.prototype.isVisible = function ()
{
	return this.mIsVisible;
};

ContactsTownDialogModule.prototype.register = function (_parentDiv)
{
	if (this.mContainer !== null)
		return;
	this.createDIV(_parentDiv);
	this.mAssets.bindTooltips();
};

ContactsTownDialogModule.prototype.unregister = function ()
{
	if (this.mContainer === null)
		return;
	this.mAssets.unbindTooltips();
	this.destroyDIV();
};

ContactsTownDialogModule.prototype.notifyBackend = function (_method, _data)
{
	if (this.mSQHandle !== null)
		SQ.call(this.mSQHandle, _method, _data);
};

ContactsTownDialogModule.prototype.updateAssets = function (_data)
{
	this.mAssets.loadFromData(_data);
};

ContactsTownDialogModule.prototype.createDIV = function (_parentDiv)
{
	var self = this;
	this.mContainer = $('<div class="l-contacts-dialog-container display-none opacity-none"/>');
	_parentDiv.append(this.mContainer);
	this.mDialogContainer = this.mContainer.createDialog('Contacts', '', null, true, 'dialog-1024-768');

	var assets = $('<div class="l-tab-container"/>');
	this.mDialogContainer.findDialogTabContainer().append(assets);
	this.mAssets.createDIV(assets);

	var content = this.mDialogContainer.findDialogContentContainer();

	// left: who is here
	var left = $('<div class="contacts-td-panel is-people"><div class="contacts-td-panel-skin"/></div>');
	content.append(left);
	var peopleFrame = $('<div class="contacts-td-people"/>');
	left.append(peopleFrame);
	this.mPeopleList = peopleFrame.createList(2, null, true);
	this.mPeople = this.mPeopleList.findListScrollContainer();
	this.mPeopleFooter = $('<div class="contacts-td-people-footer"/>');
	left.append(this.mPeopleFooter);

	// right: the person
	var right = $('<div class="contacts-td-panel is-person"><div class="contacts-td-panel-skin"/></div>');
	content.append(right);
	this.mPerson = $('<div class="contacts-td-person"/>');
	right.append(this.mPerson);
	this.createHeader(this.mPerson);

	var tabs = $('<div class="contacts-td-tabs"/>');
	this.mPerson.append(tabs);
	this.createTab(tabs, 'talk');
	this.createTab(tabs, 'trade');
	this.createTab(tabs, 'about');

	this.mBodyFrame = $('<div class="contacts-td-body"/>');
	this.mPerson.append(this.mBodyFrame);
	this.mBodyList = this.mBodyFrame.createList(2, null, true);
	this.mBody = this.mBodyList.findListScrollContainer();

	this.mResult = $('<div class="contacts-td-result display-none"/>');
	this.mPerson.append(this.mResult);

	// instead of a person: nobody here, or the news
	this.mPage = $('<div class="contacts-td-page display-none"/>');
	right.append(this.mPage);

	var bar = $('<div class="l-button-bar"/>');
	this.mDialogContainer.findDialogFooterContainer().append(bar);
	var layout = $('<div class="l-leave-button"/>');
	bar.append(layout);
	this.mLeaveButton = layout.createTextButton('Leave', function () { self.notifyBackend('onLeaveButtonPressed'); }, '', 1);
};

ContactsTownDialogModule.prototype.destroyDIV = function ()
{
	clearTimeout(this.mBusyTimer);
	this.mAssets.destroyDIV();
	this.mPeopleList.destroyList();
	this.mBodyList.destroyList();
	this.mContainer.empty();
	this.mContainer.remove();
	this.mContainer = null;
	this.mDialogContainer = null;
	this.mLeaveButton = null;
	this.mPeopleList = this.mPeople = this.mPeopleFooter = null;
	this.mPerson = this.mBodyFrame = this.mBodyList = this.mBody = this.mResult = this.mPage = null;
	this.mHeader = null;
	this.mTabs = {};
	this.mData = this.mFresh = this.mDetail = null;
	this.mBusy = false;
};

ContactsTownDialogModule.prototype.show = function (_withSlideAnimation)
{
	var self = this;
	var begin = function ()
	{
		$(this).removeClass('display-none').addClass('display-block');
		self.notifyBackend('onModuleAnimating');
		self.scrollToSelected();   // only now do things have a size
		self.mBodyList.trigger('update', true);
	};
	var complete = function ()
	{
		self.mIsVisible = true;
		self.notifyBackend('onModuleShown');
	};
	if (_withSlideAnimation === false)
	{
		this.mContainer.css({ opacity: 0, left: 0 });
		this.mContainer.velocity('finish', true).velocity({ opacity: 1 }, { duration: Constants.SCREEN_FADE_IN_OUT_DELAY, easing: 'swing', begin: begin, complete: complete });
		return;
	}
	this.mContainer.css({ left: -(this.mContainer.parent().width() + this.mContainer.width()) });
	this.mContainer.velocity('finish', true).velocity({ opacity: 1, left: '0', right: '0' }, { duration: Constants.SCREEN_SLIDE_IN_OUT_DELAY, easing: 'swing', begin: begin, complete: complete });
};

ContactsTownDialogModule.prototype.hide = function ()
{
	var self = this;
	var offset = -(this.mContainer.parent().width() + this.mContainer.width());
	this.mContainer.velocity('finish', true).velocity({ opacity: 0, left: offset },
	{
		duration: Constants.SCREEN_SLIDE_IN_OUT_DELAY,
		easing: 'swing',
		begin: function () { self.notifyBackend('onModuleAnimating'); },
		complete: function ()
		{
			self.mIsVisible = false;
			$(this).removeClass('display-block').addClass('display-none');
			self.notifyBackend('onModuleHidden');
		}
	});
};

// ---------------------------------------------------------------- data in

// The screen opens, or comes back after an event or the character screen.
ContactsTownDialogModule.prototype.loadFromData = function (_data)
{
	if (_data === undefined || _data === null || typeof _data !== 'object')
		return;
	if (_data.Returning !== true || this.mSelectedUID !== _data.Selected)
	{
		this.mTab = 'talk';
		this.mShowsNews = false;
	}
	this.setBusy(false);
	this.mData = _data;
	this.mDialogContainer.findDialogSubTitle().text(_data.Town);
	this.mPeople.empty();
	this.renderPeople();
	this.renderPeopleFooter();
	this.closeResult();
	this.mSelectedUID = _data.Selected;
	this.mFresh = this.mDetail = _data.Detail;
	this.markSelected();
	this.renderPerson(false);
	if (this.mIsVisible)
		this.scrollToSelected();
};

// Only as far as it takes to have them in view.
ContactsTownDialogModule.prototype.scrollToSelected = function ()
{
	var row = this.findRow(this.mSelectedUID);
	if (row === null)
		return;
	this.mPeopleList.trigger('update', true);   // first: a list that was hidden has the wrong size until its bar measures it
	var scroller = this.mPeople.parent()[0];
	var top = row[0].offsetTop;
	var bottom = top + row[0].offsetHeight;
	if (top < scroller.scrollTop)
		scroller.scrollTop = top;
	else if (bottom > scroller.scrollTop + scroller.clientHeight)
		scroller.scrollTop = bottom - scroller.clientHeight;
	this.mPeopleList.trigger('update', true);
};

// The answer to picking someone. An answer that comes after yet another click is dropped.
ContactsTownDialogModule.prototype.loadDetail = function (_data)
{
	if (this.mContainer === null || _data === undefined || _data === null || _data.UID !== this.mSelectedUID)
		return;
	this.mFresh = this.mDetail = _data.Detail;
	this.renderPerson(false);
};

// The answer to a button: everyone's state, the person's, and what happened.
ContactsTownDialogModule.prototype.onActionResult = function (_data)
{
	if (this.mContainer === null || _data === undefined || _data === null)
		return;
	this.mWaiting = false;
	this.settle();

	if (this.mData !== null)
		ContactsTownDialogModule.keepOrder(_data.Contacts, this.mData.Contacts, 'UID');
	this.mData = _data;
	this.renderPeople();
	this.renderPeopleFooter();
	this.mParent.loadAssetData(_data.Assets);

	// The one you were talking to is gone: the scripts picked someone else to show.
	var old = this.mSelectedUID === _data.Selected ? this.mDetail : null;
	this.mSelectedUID = _data.Selected;
	this.mFresh = _data.Detail;
	this.mDetail = old !== null && _data.Detail !== null ? this.holdStill(_data.Detail, old, _data.Result.Taken === true) : _data.Detail;
	this.markSelected();
	this.showResult(_data.Result);
	this.renderPerson(old !== null);
	if (old === null)
		this.scrollToSelected();
};

// After a button, nothing moves under the mouse until you turn to something else: one click too many would press
// whatever slid into its place. What is new goes last; what is over stays, greyed. mFresh has the page without that.
ContactsTownDialogModule.prototype.holdStill = function (_new, _old, _taken)
{
	var view = $.extend({}, _new);
	view.Asks = this.holdAsks(_new.Asks, _old.Asks);

	var before = {};
	_old.Services.forEach(function (_s) { before[_s.ID] = _s; });
	view.Services = _new.Services.map(function (_s)
	{
		var was = before[_s.ID];
		return $.extend({}, _s, { WasReady: !_s.Available && was !== undefined && (was.Available || was.WasReady === true) });
	});
	ContactsTownDialogModule.keepOrder(view.Services, _old.Services, 'ID');

	var notes = _old.Trade.Notes;
	view.Trade = { Rows: this.holdGoods(_new.Trade.Rows, _old.Trade.Rows, _taken), Notes: notes, Later: _new.Trade.Notes.filter(function (_n)
	{
		return !notes.some(function (_o) { return _o.Text === _n.Text; });
	}) };
	return view;
};

ContactsTownDialogModule.prototype.holdAsks = function (_new, _old)
{
	var rest = _new.slice();
	var ret = _old.map(function (_o)
	{
		for (var i = 0; i < rest.length; ++i)
		{
			var sameButton = _o.Action !== null && rest[i].Action !== null && _o.Action.Do === rest[i].Action.Do && _o.Action.ID === rest[i].Action.ID;
			if (rest[i].Text === _o.Text || sameButton)
				return $.extend({}, rest.splice(i, 1)[0], { HadButton: _o.Action !== null || _o.HadButton === true });
		}
		return $.extend({}, _o, { Action: null, HadButton: _o.Action !== null || _o.HadButton === true, Done: true });
	});
	return ret.concat(rest);
};

ContactsTownDialogModule.prototype.holdGoods = function (_new, _old, _taken)
{
	var deal = this.mLastDeal;
	var here = {};
	var before = {};
	_old.forEach(function (_g) { before[_g.Key] = _g; });
	var ret = _new.map(function (_g)
	{
		here[_g.Key] = true;
		var was = before[_g.Key];
		return $.extend({}, _g, { WasStack: was !== undefined && (was.Count > 1 || was.WasStack === true) });
	});
	_old.forEach(function (_g)
	{
		if (_g.Key in here)
			return;
		var gone = _g.Gone;
		if (gone === undefined)
		{
			if (deal === null || deal.Key !== _g.Key || !_taken)
				gone = 'They won\'t take it';
			else if (deal.Do === 'sell' || _g.Special === 'Sell')
				gone = 'Sold';
			else
				gone = deal.Do === 'give' ? 'Given' : 'Handed over';
		}
		ret.push($.extend({}, _g, { Gone: gone }));
	});
	ContactsTownDialogModule.keepOrder(ret, _old, 'Key');
	return ret;
};

// ---------------------------------------------------------------- input

ContactsTownDialogModule.prototype.selectContact = function (_uid)
{
	if (this.mWaiting || (_uid === this.mSelectedUID && !this.mShowsNews && this.mDetail !== null))
		return;
	this.mShowsNews = false;
	this.closeResult();
	this.mDetail = this.mFresh;
	if (_uid === this.mSelectedUID && this.mDetail !== null)
	{
		this.markSelected();
		this.renderPerson(false);
		return;
	}
	this.mSelectedUID = _uid;
	this.markSelected();
	this.notifyBackend('onContactSelected', _uid);
};

ContactsTownDialogModule.prototype.selectTab = function (_tab)
{
	this.hideTooltip();
	this.mDetail = this.mFresh;
	this.mTab = _tab;
	this.renderBody(false);
};

ContactsTownDialogModule.prototype.act = function (_do, _id, _key, _all)
{
	if (this.mBusy || this.mDetail === null || this.mDetail.UID !== this.mSelectedUID)
		return;   // the page of someone you've just clicked isn't here yet
	var self = this;
	this.setBusy(true);
	this.mWaiting = true;
	this.mLastDeal = _key === undefined ? null : { Do: _do, Key: _key };
	this.hideTooltip();
	clearTimeout(this.mBusyTimer);
	this.mBusyTimer = setTimeout(function () { self.setBusy(false); }, ContactsTownDialogModule.ANSWER_TIMEOUT);   // never stuck, whatever went wrong
	this.notifyBackend('onAction', { UID: this.mDetail.UID, Do: _do, ID: _id === undefined ? 0 : _id, Key: _key === undefined ? '' : _key, All: _all === true });
};

ContactsTownDialogModule.prototype.setBusy = function (_value)
{
	this.mBusy = _value;
	if (_value)
		return;
	this.mWaiting = false;
	clearTimeout(this.mBusyTimer);
};

// No button for a moment: things have just moved under the mouse.
ContactsTownDialogModule.prototype.settle = function ()
{
	var self = this;
	clearTimeout(this.mBusyTimer);
	this.mBusy = true;
	this.mBusyTimer = setTimeout(function () { self.setBusy(false); }, ContactsTownDialogModule.SETTLE_DELAY);
};

// What the mouse was over may be gone: its tooltip would stay on screen.
ContactsTownDialogModule.prototype.hideTooltip = function ()
{
	try { Screens.Tooltip.getModule('TooltipModule').hideTooltip(); } catch (_e) {}
};

// ---------------------------------------------------------------- left: the people here

ContactsTownDialogModule.prototype.findRow = function (_uid)
{
	var row = this.mPeople.find('.contacts-td-row[data-uid="' + _uid + '"]');
	return row.length > 0 ? row : null;
};

ContactsTownDialogModule.prototype.markSelected = function ()
{
	this.mPeople.find('.contacts-td-row').removeClass('is-selected');
	this.mPeopleFooter.find('.contacts-td-news').toggleClass('is-selected', this.mShowsNews);
	var row = this.mShowsNews ? null : this.findRow(this.mSelectedUID);
	if (row !== null)
		row.addClass('is-selected');
};

// Rows are kept and only their state changes, so portraits don't blink after every button.
ContactsTownDialogModule.prototype.renderPeople = function ()
{
	var people = this.mData.Contacts;
	for (var i = 0; i < people.length; ++i)
	{
		var row = this.findRow(people[i].UID);
		if (row === null)
			row = this.createRow(people[i]);
		this.updateRow(row, people[i]);
	}
	var self = this;
	this.mPeople.find('.contacts-td-row').each(function (_i, _element)
	{
		var uid = $(_element).data('uid');
		if (!self.mData.Contacts.some(function (_c) { return _c.UID === uid; }))
			$(_element).remove();
	});
};

ContactsTownDialogModule.prototype.createRow = function (_c)
{
	var self = this;
	var row = $('<div class="contacts-td-row"/>').attr('data-uid', _c.UID);
	row.data('uid', _c.UID);
	this.mPeople.append(row);
	row.append('<div class="contacts-td-row-skin"/>');
	var face = $('<div class="contacts-td-row-face"/>');
	row.append(face);
	ContactsTownDialogModule.portrait(face, _c.ImagePath, 0.62);
	face.append('<img class="contacts-td-mood"/>');
	face.bindTooltip(ContactsTownDialogModule.contactTooltip(_c.UID));
	var name = $('<div class="contacts-td-row-name title-font-normal font-bold font-color-brother-name"/>').text(_c.Name);
	name.bindTooltip(ContactsTownDialogModule.contactTooltip(_c.UID));   // long names are cut: the card has them whole
	row.append(name);
	row.append($('<div class="contacts-td-row-type text-font-small font-color-description"/>').text(_c.TypeName));
	row.append('<div class="contacts-td-row-favor contacts-td-tone text-font-small"/>');
	row.append('<div class="contacts-td-row-ready text-font-small"/>');
	row.append('<div class="contacts-td-row-marks"/>');
	row.click(function () { self.selectContact(_c.UID); });
	return row;
};

ContactsTownDialogModule.prototype.updateRow = function (_row, _c)
{
	_row.find('.contacts-td-mood').attr('src', Path.GFX + _c.MoodIcon);
	ContactsTownDialogModule.setTone(_row.find('.contacts-td-row-favor').text(_c.FavorLabel), _c.Favor);
	_row.find('.contacts-td-row-ready').text(_c.Ready > 0 ? _c.Ready + ' ready' : '');
	var marks = _row.find('.contacts-td-row-marks').empty();
	if (_c.Bounty === true)
		this.createMark(marks, 'ui/icons/warning.png', 'Hunting you', _c.Name + ' has put a price on your head.');
	if (_c.Wants === true)
	{
		this.createMark(marks, 'ui/icons/special.png', _c.CanGrant ? 'You have what they want' : 'Wants something',
			_c.CanGrant ? _c.Name + ' asked for something you can hand over right now.' : _c.Name + ' has asked something of you.')
			.toggleClass('is-ready', _c.CanGrant === true);
	}
};

ContactsTownDialogModule.prototype.createMark = function (_parentDiv, _icon, _title, _text)
{
	var mark = $('<div class="contacts-td-mark"/>');
	mark.append(ContactsTownDialogModule.icon(_icon));
	mark.bindTooltip(ContactsTownDialogModule.textTooltip(_title, _text));
	_parentDiv.append(mark);
	return mark;
};

ContactsTownDialogModule.prototype.renderPeopleFooter = function ()
{
	var self = this;
	var d = this.mData;
	this.mPeopleFooter.empty();
	var lines = 0;
	if (d.Hidden > 0)
	{
		++lines;
		var hidden = $('<div class="contacts-td-footline text-font-small font-color-description"/>');
		hidden.append(ContactsTownDialogModule.icon('ui/icons/unknown_traits.png'));
		hidden.append($('<span/>').text(d.Hidden + (d.Contacts.length > 0 ? (d.Hidden === 1 ? ' other' : ' others') : (d.Hidden === 1 ? ' person' : ' people')) + ' you haven\'t met'));
		hidden.bindTooltip(ContactsTownDialogModule.textTooltip('Out of sight', 'People of note who keep to themselves here. An introduction, a contract of theirs or talk in the tavern will lead you to them.'));
		this.mPeopleFooter.append(hidden);
	}
	if (d.News.length > 0)
	{
		++lines;
		var news = $('<div class="contacts-td-footline contacts-td-news text-font-small font-color-title"/>');
		news.append(ContactsTownDialogModule.icon('ui/icons/papers.png'));
		news.append($('<span/>').text('News of ' + d.Town));
		news.click(function ()
		{
			if (self.mShowsNews || self.mWaiting)
				return;
			self.mShowsNews = true;
			self.mDetail = self.mFresh;
			self.closeResult();
			self.markSelected();
			self.renderPerson(false);
		});
		this.mPeopleFooter.append(news);
	}
	this.mPeopleFooter.css('height', (lines * 3.4) + 'rem');
	this.mPeopleFooter.siblings('.contacts-td-people').css('bottom', (1.2 + lines * 3.4) + 'rem');
	this.markSelected();
};

// ---------------------------------------------------------------- right: the person

ContactsTownDialogModule.prototype.createHeader = function (_parentDiv)
{
	var h = {};
	h.Root = $('<div class="contacts-td-header"/>');
	_parentDiv.append(h.Root);
	h.Face = $('<div class="contacts-td-header-face"/>');
	h.Root.append(h.Face);
	h.Banner = $('<img class="contacts-td-banner"/>');
	h.Root.append(h.Banner);
	h.Name = $('<div class="contacts-td-name title-font-big font-bold font-bottom-shadow font-color-brother-name"/>');
	h.Root.append(h.Name);
	h.Description = $('<div class="contacts-td-description text-font-normal font-bottom-shadow font-color-description"/>');
	h.Root.append(h.Description);
	h.Greeting = $('<div class="contacts-td-greeting description-font-medium font-bottom-shadow font-color-speech"/>');
	h.Root.append(h.Greeting);
	h.Favor = this.createMeter(h.Root, 'is-favor', ContactsTownDialogModule.FAVOR_ICON);
	h.Influence = this.createMeter(h.Root, 'is-influence', ContactsTownDialogModule.INFLUENCE_ICON);
	h.Standing = $('<div class="contacts-td-standing text-font-medium font-bottom-shadow font-color-description"/>');
	h.Root.append(h.Standing);
	h.UID = -1;
	this.mHeader = h;
};

ContactsTownDialogModule.prototype.createMeter = function (_parentDiv, _class, _icon)
{
	var meter = $('<div class="contacts-td-meter ' + _class + '"/>');
	_parentDiv.append(meter);
	meter.append(ContactsTownDialogModule.icon(_icon, 'contacts-td-meter-icon'));
	var track = $('<div class="contacts-td-meter-track"/>');
	meter.append(track);
	var fill = $('<div class="contacts-td-meter-fill"/>');
	track.append(fill);
	var label = $('<div class="contacts-td-meter-label text-font-small font-color-progressbar-label"/>');
	track.append(label);
	return { Root: meter, Track: track, Fill: fill, Label: label, Value: null };
};

// _animate: the same person after a button press. The bar moves and the change floats up, as crowns do in the shops.
ContactsTownDialogModule.prototype.updateMeter = function (_meter, _value, _share, _label, _animate)
{
	var change = _animate && _meter.Value !== null ? _value - _meter.Value : 0;
	_meter.Value = _value;
	_meter.Label.text(_label);
	var width = Math.max(0, Math.min(100, _share * 100)) + '%';
	_meter.Fill.velocity('finish', true);
	if (change === 0)
	{
		_meter.Fill.css('width', width);
		return;
	}
	_meter.Fill.velocity({ width: width }, { duration: Constants.PROGRESSBAR_CHANGE_DELAY });
	var delta = $('<div class="contacts-td-meter-delta title-font-normal font-bold ' + (change > 0 ? 'is-gain' : 'is-loss') + '"/>').text(ContactsTownDialogModule.signed(change));
	_meter.Root.append(delta);
	delta.velocity({ opacity: 0, top: '-2.4rem' }, { delay: 700, duration: 900, complete: function () { $(this).remove(); } });
};

ContactsTownDialogModule.prototype.renderHeader = function (_animate)
{
	var h = this.mHeader;
	var d = this.mDetail;
	if (h.UID !== d.UID)
	{
		h.Root.find('.contacts-td-meter-delta').remove();   // the last person's change, still floating
		h.Face.empty();
		ContactsTownDialogModule.portrait(h.Face, d.ImagePath, 1.0);
		h.Face.bindTooltip(ContactsTownDialogModule.contactTooltip(d.UID));
		h.Banner.toggleClass('display-none', d.Banner === null);
		if (d.Banner !== null)
		{
			h.Banner.attr('src', Path.GFX + d.Banner);
			h.Banner.bindTooltip({ contentType: 'msu-generic', modId: 'mod_reforged', elementId: 'Faction+' + d.FactionID });
		}
		h.Name.text(d.Name);
		h.UID = d.UID;
	}
	h.Description.text(d.Description);
	h.Greeting.text('"' + d.Greeting + '"');
	this.updateMeter(h.Favor, d.Favor, (d.Favor + 100) / 200, d.FavorLabel + ' (' + ContactsTownDialogModule.signed(d.Favor) + ')', _animate);
	this.updateMeter(h.Influence, d.Influence, d.Influence / 100, d.InfluenceLabel + ' (' + d.Influence + ')', _animate);
	h.Favor.Root.bindTooltip(ContactsTownDialogModule.textTooltip('Favor: ' + d.FavorLabel, 'How ' + d.Name + ' feels about your company. Work for them, gifts and granted wishes raise it; most of what you ask of them costs some.'));
	h.Influence.Root.bindTooltip(ContactsTownDialogModule.textTooltip('Influence: ' + d.InfluenceLabel, 'How much say ' + d.Name + ' has. The more they have, the more they can do for you. Your work for them raises it.'));
	h.Standing.html('Standing <span class="contacts-td-tone">' + ContactsTownDialogModule.signed(d.Standing) + '</span>');
	ContactsTownDialogModule.setTone(h.Standing.find('.contacts-td-tone'), d.Standing);
	h.Standing.bindTooltip(ContactsTownDialogModule.textTooltip('Standing', 'What they go by when you ask for something: their Favor, plus your company\'s relations with ' + d.FactionName + '.'));
};

ContactsTownDialogModule.prototype.createTab = function (_parentDiv, _tab)
{
	var self = this;
	var layout = $('<div class="contacts-td-tab"/>');
	_parentDiv.append(layout);
	this.mTabs[_tab] = layout.createTabTextButton('', function () { self.selectTab(_tab); }, null, 'contactstowntab', 7);
};

ContactsTownDialogModule.prototype.updateTabs = function ()
{
	var d = this.mDetail;
	var goods = d.Trade.Rows.filter(function (_g) { return _g.Gone === undefined; }).length;
	var labels = { talk: 'Talk', trade: goods > 0 ? 'Trade (' + goods + ')' : 'Trade', about: 'About' };
	for (var tab in this.mTabs)
	{
		this.mTabs[tab].findButtonText().text(labels[tab]);
		this.mTabs[tab].toggleClass('is-selected', tab === this.mTab);
	}
};

// _animate: the same person after a button press (keeps the scroll position).
ContactsTownDialogModule.prototype.renderPerson = function (_animate)
{
	var showsPage = this.mShowsNews || this.mDetail === null;
	this.mPerson.toggleClass('display-none', showsPage);
	this.mPage.toggleClass('display-none', !showsPage);
	if (showsPage)
	{
		this.renderPage();
		return;
	}
	this.hideTooltip();
	this.renderHeader(_animate);
	this.renderBody(_animate);
};

ContactsTownDialogModule.prototype.renderBody = function (_keepScroll)
{
	if (this.mDetail === null)
		return;
	this.updateTabs();
	var scroller = this.mBody.parent()[0];
	var top = _keepScroll ? scroller.scrollTop : 0;
	this.mBody.empty();
	switch (this.mTab)
	{
		case 'trade': this.renderTrade(this.mBody); break;
		case 'about': this.renderAbout(this.mBody); break;
		default: this.renderTalk(this.mBody);
	}
	this.layoutBody();
	scroller.scrollTop = top;
	this.mBodyList.trigger('update', true);
};

ContactsTownDialogModule.prototype.createSection = function (_parentDiv, _title)
{
	var section = $('<div class="contacts-td-section"/>');
	section.append($('<div class="contacts-td-section-title title-font-normal font-bold font-bottom-shadow font-color-title"/>').text(_title));
	_parentDiv.append(section);
	return section;
};

ContactsTownDialogModule.prototype.createLine = function (_parentDiv, _icon, _text, _class)
{
	var line = $('<div class="contacts-td-line text-font-medium font-bottom-shadow font-color-description ' + (_class || '') + '"/>');
	if (_icon !== null && _icon !== undefined)
		line.append(ContactsTownDialogModule.icon(_icon));
	line.append($('<div class="contacts-td-line-text"/>').html(ContactsTownDialogModule.html(_text)));
	_parentDiv.append(line);
	return line;
};

ContactsTownDialogModule.prototype.createButton = function (_parentDiv, _html, _enabled, _tooltip, _callback)
{
	var layout = $('<div class="contacts-td-button"/>');
	_parentDiv.append(layout);
	var button = layout.createTextButton(_html, _callback, 'text-font-medium', 1);
	button.enableButton(_enabled);
	if (_tooltip !== null)
		button.bindTooltip(_tooltip);
	return layout;
};

// ---------------------------------------------------------------- Talk

ContactsTownDialogModule.prototype.renderTalk = function (_body)
{
	var d = this.mDetail;
	var i;
	if (d.Asks.length > 0)
	{
		var asks = this.createSection(_body, 'Matters at hand');
		for (i = 0; i < d.Asks.length; ++i)
			this.createAsk(asks, d.Asks[i]);
	}
	var services = this.createSection(_body, 'What they can do for you');
	for (i = 0; i < d.Services.length; ++i)
		this.createService(services, d.Services[i]);
};

ContactsTownDialogModule.prototype.createAsk = function (_parentDiv, _ask)
{
	var self = this;
	var row = $('<div class="contacts-td-ask is-' + _ask.Tone + '"/>').toggleClass('is-done', _ask.Done === true).toggleClass('has-button', _ask.Action !== null || _ask.HadButton === true);
	_parentDiv.append(row);
	row.append(ContactsTownDialogModule.icon(_ask.Icon, 'contacts-td-ask-icon'));
	row.append($('<div class="contacts-td-ask-text text-font-medium font-bottom-shadow font-color-subtitle"/>').html(ContactsTownDialogModule.html(_ask.Text)));
	if (_ask.Action !== null)
		this.createButton(row, _ask.Action.Text, _ask.Action.Enabled, null, function () { self.act(_ask.Action.Do, _ask.Action.ID); });
};

ContactsTownDialogModule.prototype.createService = function (_parentDiv, _s)
{
	var self = this;
	var row = $('<div class="contacts-td-service"/>').addClass(_s.Available ? 'is-ready' : (_s.WasReady === true ? 'is-used' : 'is-locked'));
	_parentDiv.append(row);
	var tooltip = { contentType: 'verbatim', tooltip: _s.Tooltip };
	var info = $('<div class="contacts-td-service-info"/>');
	row.append(info);
	info.append(ContactsTownDialogModule.icon(_s.Icon, 'contacts-td-service-icon'));
	info.append($('<div class="contacts-td-service-name title-font-normal font-bold font-bottom-shadow font-color-title"/>').text(_s.Name));
	info.append($('<div class="contacts-td-service-text text-font-small font-bottom-shadow font-color-description"/>').text(_s.Text));
	info.bindTooltip(tooltip);
	if (!_s.Available)
		return;
	var cost = $('<div class="contacts-td-cost text-font-medium font-bottom-shadow font-color-subtitle"/>');
	row.append(cost);
	if (_s.Favor > 0)
		this.createCost(cost, _s.Favor, ContactsTownDialogModule.FAVOR_ICON);
	if (_s.Crowns > 0)
		this.createCost(cost, Helper.numberWithCommas(_s.Crowns), ContactsTownDialogModule.CROWNS_ICON);
	if (_s.Favor <= 0 && _s.Crowns <= 0)
		cost.append('<span class="contacts-td-free">Free</span>');
	this.createButton(row, 'Ask', true, tooltip, function () { self.act('service', _s.ID); });
};

ContactsTownDialogModule.prototype.createCost = function (_parentDiv, _amount, _icon)
{
	var cost = $('<div class="contacts-td-cost-part"/>');
	cost.append($('<span/>').text(_amount));
	cost.append(ContactsTownDialogModule.icon(_icon));
	_parentDiv.append(cost);
};

// ---------------------------------------------------------------- Trade

ContactsTownDialogModule.prototype.renderTrade = function (_body)
{
	var d = this.mDetail;
	var i;
	if (d.Trade.Rows.length === 0)
	{
		_body.append($('<div class="contacts-td-empty text-font-normal font-bottom-shadow font-color-description"/>').text('Nothing in your stores interests ' + d.Name + '. Loot, trophies and trade goods they care for will show up here.'));
		return;
	}
	for (i = 0; i < d.Trade.Notes.length; ++i)
		this.createLine(_body, d.Trade.Notes[i].Icon, d.Trade.Notes[i].Text, 'is-note');
	for (i = 0; i < d.Trade.Rows.length; ++i)
		this.createGoods(_body, d.Trade.Rows[i]);
	for (i = 0; d.Trade.Later !== undefined && i < d.Trade.Later.length; ++i)
		this.createLine(_body, d.Trade.Later[i].Icon, d.Trade.Later[i].Text, 'is-note is-later');
};

ContactsTownDialogModule.prototype.createGoods = function (_parentDiv, _g)
{
	var self = this;
	var row = $('<div class="contacts-td-goods"/>').toggleClass('is-stack', _g.Count > 1 || _g.WasStack === true).toggleClass('is-special', _g.Special !== null);
	_parentDiv.append(row);
	var info = $('<div class="contacts-td-goods-info"/>');
	row.append(info);
	if (_g.Gone === undefined)
		info.bindTooltip({ contentType: 'msu-generic', modId: 'mod_contacts', elementId: 'StoredItem+' + _g.ItemID });
	var picture = $('<div class="contacts-td-goods-icon"/>');
	info.append(picture);
	picture.append($('<img/>').attr('src', Path.ITEMS + _g.Icon));
	if (_g.Count > 1)
		picture.append($('<div class="contacts-td-goods-count text-font-medium font-bold font-bottom-shadow font-color-subtitle"/>').text(_g.Count));
	info.append($('<div class="contacts-td-goods-name text-font-normal font-bold font-bottom-shadow font-color-subtitle"/>').text(_g.Name));
	info.append($('<div class="contacts-td-goods-note text-font-small font-bottom-shadow font-color-description is-' + (_g.Special !== null ? 'love' : _g.Taste) + '"/>').text(_g.Note));

	if (_g.Gone !== undefined)
	{
		row.addClass('is-gone');
		row.append($('<div class="contacts-td-goods-actions is-give"/>').append($('<div class="contacts-td-goods-none text-font-small font-bottom-shadow font-color-description"/>').text(_g.Gone)));
		return;
	}
	if (_g.Special !== null)
	{
		this.createButton($('<div class="contacts-td-goods-actions is-give"/>').appendTo(row), _g.Special, true, null, function () { self.act('special', 0, _g.Key); });
		return;
	}
	var sell = $('<div class="contacts-td-goods-actions is-sell"/>').appendTo(row);
	if (_g.SellOne === null)
		sell.append('<div class="contacts-td-goods-none text-font-small font-bottom-shadow font-color-description">Won\'t buy it</div>');
	else
	{
		this.createDeal(sell, 'sell', _g, _g.SellOne, false);
		if (_g.SellAll !== null)
			this.createDeal(sell, 'sell', _g, _g.SellAll, true);
	}
	var give = $('<div class="contacts-td-goods-actions is-give"/>').appendTo(row);
	this.createDeal(give, 'give', _g, _g.GiveOne, false);
	if (_g.GiveAll !== null)
		this.createDeal(give, 'give', _g, _g.GiveAll, true);
};

// "Sell all  630 (coin)", "Give 1  +4 (favor)": the button says what you get for it; the tooltip has the rest.
ContactsTownDialogModule.prototype.createDeal = function (_parentDiv, _do, _g, _deal, _all)
{
	var self = this;
	var verb = _do === 'sell' ? 'Sell' : 'Give';
	var amount = _g.Count === 1 ? '' : (_all ? ' all' : ' 1');   // how many there are is on the picture
	// A gift that wins no more Favor may still add to their Influence: show that instead of "+0".
	var isInfluence = _do === 'give' && _deal.Favor <= 0 && _deal.Influence > 0;
	var yields = _do === 'sell' ? Helper.numberWithCommas(_deal.Crowns) : ContactsTownDialogModule.signed(isInfluence ? _deal.Influence : _deal.Favor);
	var icon = _do === 'sell' ? ContactsTownDialogModule.CROWNS_ICON : (isInfluence ? ContactsTownDialogModule.INFLUENCE_ICON : ContactsTownDialogModule.FAVOR_ICON);
	var tooltip = [{ id: 1, type: 'title', text: verb + (_g.Count === 1 ? '' : (_all ? ' all ' + _g.Count : ' one')) + ': ' + _g.Name }];
	if (_do === 'sell')
		tooltip.push({ id: 2, type: 'text', icon: ContactsTownDialogModule.CROWNS_ICON, text: 'You get ' + Helper.numberWithCommas(_deal.Crowns) + ' crowns' });
	else
		tooltip.push({ id: 3, type: 'text', icon: ContactsTownDialogModule.FAVOR_ICON, text: _deal.Favor > 0 ? 'Favor +' + _deal.Favor : 'Hardly any Favor' });   // a note with the list says why
	if (_deal.Influence > 0)
		tooltip.push({ id: 4, type: 'text', icon: ContactsTownDialogModule.INFLUENCE_ICON, text: 'Their Influence +' + _deal.Influence });
	var html = '<span class="contacts-td-deal-verb">' + verb + amount + '</span><span class="contacts-td-deal-yield' + (String(yields).length > 6 ? ' is-long' : '') + '">' + yields
		+ '<img src="' + Path.GFX + icon + '"/></span>';
	this.createButton(_parentDiv, html, true, { contentType: 'verbatim', tooltip: tooltip }, function () { self.act(_do, 0, _g.Key, _all); });
};

// ---------------------------------------------------------------- About

ContactsTownDialogModule.prototype.renderAbout = function (_body)
{
	var a = this.mDetail.About;
	var i;
	var traits = this.createSection(_body, 'What you know of them');
	for (i = 0; i < a.Traits.length; ++i)
		this.createLine(traits, a.Traits[i].Icon, a.Traits[i].Text);
	if (a.HiddenTraits > 0)
		this.createLine(traits, 'ui/icons/unknown_traits.png', a.Traits.length === 0 ? 'You know little of them yet. Dealing with them will tell you more.' : 'There is more to them than you know.', 'is-muted');
	else if (a.Traits.length === 0)
		this.createLine(traits, null, 'Nothing remarkable.', 'is-muted');

	if (a.Rank !== null)
	{
		var rank = this.createSection(_body, 'Your place with ' + this.mDetail.FactionName);
		this.createLine(rank, 'ui/icons/level.png', a.Rank);
		for (i = 0; i < a.Perks.length; ++i)
			this.createLine(rank, 'ui/icons/special.png', a.Perks[i], 'is-muted');
	}

	if (a.Links.length > 0 || a.Brothers.length > 0)
	{
		var links = this.createSection(_body, 'People they know');
		var chips = $('<div class="contacts-td-chips"/>').appendTo(links);
		for (i = 0; i < a.Links.length; ++i)
			this.createChip(chips, a.Links[i]);
		if (a.MoreLinks > 0)
			chips.append($('<div class="contacts-td-chip is-plain text-font-small font-color-description"/>').text('and ' + a.MoreLinks + ' more'));
		for (i = 0; i < a.Brothers.length; ++i)
			this.createLine(links, 'ui/icons/asset_brothers.png', 'In your company: ' + a.Brothers[i]);
	}

	if (a.Memory.length > 0)
	{
		var memory = this.createSection(_body, 'They remember');
		for (i = 0; i < a.Memory.length; ++i)
		{
			var e = a.Memory[i];
			this.createLine(memory, e.Icon, 'Day ' + e.Day + ': ' + e.Text + (e.Delta === 0 ? '' : ' (' + ContactsTownDialogModule.signed(e.Delta) + ')'));
		}
	}
};

// Someone who is here too: click to talk to them.
ContactsTownDialogModule.prototype.createChip = function (_parentDiv, _link)
{
	var self = this;
	var chip = $('<div class="contacts-td-chip text-font-small font-color-subtitle is-' + _link.Kind + '"/>');
	if (_link.Icon !== null)
		chip.append(ContactsTownDialogModule.icon(_link.Icon));
	chip.append($('<span/>').text(_link.Name + ' (' + _link.Kind + (_link.IsHere ? ', here' : '') + ')'));
	chip.bindTooltip(ContactsTownDialogModule.contactTooltip(_link.UID));
	if (_link.IsHere)
	{
		chip.addClass('is-clickable');
		chip.click(function () { self.hideTooltip(); self.goTo(_link.UID); });
	}
	_parentDiv.append(chip);
};

ContactsTownDialogModule.prototype.goTo = function (_uid)
{
	this.selectContact(_uid);
	this.scrollToSelected();
};

// ---------------------------------------------------------------- instead of a person: the news, or nobody

// What a button did, when there's no person left to show it with.
ContactsTownDialogModule.prototype.renderLastResult = function (_parentDiv)
{
	var r = this.mLastResult;
	if (r === undefined || r === null)
		return;
	_parentDiv.append($('<div class="text-font-normal font-bottom-shadow font-color-subtitle"/>').html(ContactsTownDialogModule.html(r.Text)));
	for (var i = 0; i < r.List.length; ++i)
		this.createLine(_parentDiv, r.List[i].Icon, r.List[i].Text);
};

ContactsTownDialogModule.prototype.renderPage = function ()
{
	this.mPage.empty();
	var d = this.mData;
	if (this.mShowsNews)
	{
		var news = this.createSection(this.mPage, 'News of ' + d.Town);
		for (var i = 0; i < d.News.length; ++i)
			this.createLine(news, d.News[i].Icon, 'Day ' + d.News[i].Day + ': ' + d.News[i].Text);
		return;
	}
	var empty = $('<div class="contacts-td-nobody"/>');
	this.mPage.append(empty);
	if (d.Contacts.length > 0)
	{
		// The scripts couldn't build this person's page (they logged why); the others still work.
		empty.append($('<div class="title-font-big font-bold font-bottom-shadow font-color-title"/>').text('Something went wrong'));
		empty.append($('<div class="text-font-normal font-bottom-shadow font-color-description"/>').text('This person\'s page couldn\'t be shown. The details are in the log.'));
		this.renderLastResult(empty);
		return;
	}
	empty.append(ContactsTownDialogModule.icon('ui/events/event_20.png'));
	empty.append($('<div class="title-font-big font-bold font-bottom-shadow font-color-title"/>').text('Nobody here knows you yet'));
	empty.append($('<div class="text-font-normal font-bottom-shadow font-color-description"/>').text('You ask around ' + d.Town + ', but nobody of note has heard of the ' + d.Company + '. Take work here and your name will get around.'));
};

// ---------------------------------------------------------------- what happened

// At the bottom, so the list above it doesn't move under the mouse. Stays until closed, or until the next thing you do.
ContactsTownDialogModule.prototype.showResult = function (_result)
{
	var self = this;
	this.closeResult();
	if (_result === undefined || _result === null)
		return;
	this.mLastResult = _result;
	var r = this.mResult;
	r.removeClass('display-none');
	var close = $('<div class="contacts-td-result-close text-font-normal font-bold font-color-title">&times;</div>');
	r.append(close);
	close.click(function ()
	{
		self.closeResult();
		self.layoutBody();
		if (!self.mWaiting)
			self.settle();   // the list is back under the mouse
	});
	var frame = $('<div class="contacts-td-result-frame"/>');
	r.append(frame);
	this.mResultList = frame.createList(2, null, true);
	var content = $('<div class="contacts-td-result-content"/>');
	this.mResultList.findListScrollContainer().append(content);
	content.append($('<div class="contacts-td-result-text text-font-medium font-bottom-shadow font-color-subtitle"/>').html(ContactsTownDialogModule.html(_result.Text)));
	for (var i = 0; i < _result.List.length; ++i)
		this.createLine(content, _result.List[i].Icon, _result.List[i].Text);
	if (_result.Contract !== null)
		this.createButton($('<div class="contacts-td-result-next"/>').appendTo(content), 'Hear the terms', true, null, function () { self.notifyBackend('onContractPressed', _result.Contract); });
	else if (_result.Met !== null)
		this.createButton($('<div class="contacts-td-result-next"/>').appendTo(content), 'Speak with them', true, ContactsTownDialogModule.contactTooltip(_result.Met.UID), function () { self.goTo(_result.Met.UID); });
	r.css({ opacity: 0 }).velocity('finish', true).velocity({ opacity: 1 }, { duration: Constants.CONTENT_ROLL_IN_OUT_DELAY });
};

ContactsTownDialogModule.prototype.closeResult = function ()
{
	if (this.mResultList !== undefined && this.mResultList !== null)
		this.mResultList.destroyList();
	this.mResultList = null;
	this.mLastResult = null;
	this.mResult.empty().addClass('display-none');
};

// The list gets the room the result leaves.
ContactsTownDialogModule.prototype.layoutBody = function ()
{
	var height = 0;
	if (this.mResultList !== undefined && this.mResultList !== null)
	{
		var room = this.mPerson.height() - this.mBodyFrame[0].offsetTop;
		var content = this.mResult.find('.contacts-td-result-content').outerHeight();
		var padding = this.mResult.outerHeight() - this.mResult.find('.contacts-td-result-frame').height();
		height = Math.min(content + padding, room * ContactsTownDialogModule.RESULT_MAX_SHARE);
		this.mResult.css('height', height);
		this.mResultList.trigger('update', true);
	}
	this.mBodyFrame.css('bottom', height);
	this.mBodyList.trigger('update', true);
};

// ---------------------------------------------------------------- into vanilla's town screen
// The town screen object may have been made before this file loaded, so the module is made on first use.

var ContactsMod = ContactsMod || {};
ContactsMod.Hooks = ContactsMod.Hooks || {};

WorldTownScreen.prototype.Contacts_getModule = function ()
{
	if (this.mContactsDialogModule === undefined || this.mContactsDialogModule === null)
		this.mContactsDialogModule = new ContactsTownDialogModule(this);
	return this.mContactsDialogModule;
};

ContactsMod.Hooks.TownScreen_registerModules = WorldTownScreen.prototype.registerModules;
WorldTownScreen.prototype.registerModules = function ()
{
	ContactsMod.Hooks.TownScreen_registerModules.call(this);
	this.Contacts_getModule().register(this.mContainer);
};

ContactsMod.Hooks.TownScreen_unregisterModules = WorldTownScreen.prototype.unregisterModules;
WorldTownScreen.prototype.unregisterModules = function ()
{
	this.Contacts_getModule().unregister();
	ContactsMod.Hooks.TownScreen_unregisterModules.call(this);
};

ContactsMod.Hooks.TownScreen_onDisconnection = WorldTownScreen.prototype.onDisconnection;
WorldTownScreen.prototype.onDisconnection = function ()
{
	this.Contacts_getModule().onDisconnection();
	ContactsMod.Hooks.TownScreen_onDisconnection.call(this);
};

ContactsMod.Hooks.TownScreen_getModule = WorldTownScreen.prototype.getModule;
WorldTownScreen.prototype.getModule = function (_name)
{
	return _name === ContactsTownDialogModule.ID ? this.Contacts_getModule() : ContactsMod.Hooks.TownScreen_getModule.call(this, _name);
};

ContactsMod.Hooks.TownScreen_getModules = WorldTownScreen.prototype.getModules;
WorldTownScreen.prototype.getModules = function ()
{
	var ret = ContactsMod.Hooks.TownScreen_getModules.call(this);
	ret.push({ name: ContactsTownDialogModule.ID, module: this.Contacts_getModule() });
	return ret;
};

// As vanilla's showShopDialog and the rest.
WorldTownScreen.prototype.Contacts_showDialog = function (_data)
{
	var module = this.Contacts_getModule();
	this.mContainer.addClass('display-block').removeClass('display-none');
	if (this.mActiveModule === module && module.isVisible())
	{
		module.loadFromData(_data);   // already up: someone who sent for you
		this.loadAssetData(_data.Assets);
		return;
	}
	if (this.mActiveModule !== null && this.mActiveModule !== module)
		this.mActiveModule.hide(true);
	else
		this.mMainDialogModule.hide();
	this.mActiveModule = module;
	if (_data !== undefined && _data !== null && typeof _data === 'object')
	{
		this.loadAssetData(_data.Assets);
		module.loadFromData(_data);
	}
	module.show(true);
};
