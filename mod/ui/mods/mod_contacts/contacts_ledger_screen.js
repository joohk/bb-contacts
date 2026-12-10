// R10.2 Contacts ledger: every contact you know, searchable and filterable. Built like the vanilla Factions &
// Relations screen (same dialog, columns, list rows and progress bars) so it looks native; data comes from
// ::Contacts.Ledger.getUIData() in one call, and all filtering happens here.
"use strict";

var ContactsLedgerScreen = function ()
{
	MSUUIScreen.call(this);
	this.mID = "ContactsLedgerScreen";
	this.mDialogContainer = null;
	this.mListContainer = null;
	this.mListScrollContainer = null;
	this.mDetails = null;
	this.mDetailsScroll = null;
	this.mSearchInput = null;
	this.mCountLabel = null;
	this.mButtons = {};
	this.mData = null;
	this.mSelectedUID = -1;
	this.mShowingChronicle = false;   // bug sweep: a list refresh no longer replaces the Chronicle with the first entry
	this.mFilters = { Text: '', Type: 0, Faction: 0, Sort: 0, ReadyOnly: false };
	this.mTypeOptions = [];
	this.mFactionOptions = [];
};

ContactsLedgerScreen.prototype = Object.create(MSUUIScreen.prototype);
Object.defineProperty(ContactsLedgerScreen.prototype, 'constructor', { value: ContactsLedgerScreen, enumerable: false, writable: true });

ContactsLedgerScreen.SortModes = [
	{ Name: 'Standing', Fn: function (_a, _b) { return _b.Standing - _a.Standing; } },
	{ Name: 'Nearest', Fn: function (_a, _b) { return _a.Distance - _b.Distance; } },
	{ Name: 'Influence', Fn: function (_a, _b) { return _b.Influence - _a.Influence; } },
	{ Name: 'Name', Fn: function (_a, _b) { return _a.Name < _b.Name ? -1 : (_a.Name > _b.Name ? 1 : 0); } },
	{ Name: 'Town', Fn: function (_a, _b) { var a = _a.CourtName || _a.Town, b = _b.CourtName || _b.Town; return a < b ? -1 : (a > b ? 1 : 0); } }   // the town the row shows (sweep 4)
];

ContactsLedgerScreen.contactTooltip = function (_uid)
{
	return { contentType: 'msu-generic', modId: 'mod_contacts', elementId: 'Contact+' + _uid };
};

ContactsLedgerScreen.prototype.createDIV = function (_parentDiv)
{
	var self = this;
	MSUUIScreen.prototype.createDIV.call(this, _parentDiv);

	// Reuse the vanilla relations screen classes for layout and skin; contacts-ledger-screen adds our tweaks.
	this.mContainer = $('<div class="world-relations-screen contacts-ledger-screen display-none opacity-none"/>');
	_parentDiv.append(this.mContainer);
	var dialogLayout = $('<div class="l-relations-dialog-container"/>');
	this.mContainer.append(dialogLayout);
	this.mDialogContainer = dialogLayout.createDialog('Contacts', 'People who know your company', '', true, 'dialog-1024-768');

	// toolbar: search + filter buttons
	var toolbar = $('<div class="l-tab-container contacts-ledger-toolbar"/>');
	this.mDialogContainer.findDialogTabContainer().append(toolbar);

	var searchLayout = $('<div class="ui-control contacts-ledger-search"/>');
	toolbar.append(searchLayout);
	this.mSearchInput = searchLayout.createInput('', 0, 24, 1, function (_input)
	{
		self.mFilters.Text = _input.getInputText().toLowerCase();
		self.refreshList();
	}, 'text-font-normal font-color-brother-name');

	this.mButtons.Type = this.createToolbarButton(toolbar, 'is-type', function () { self.cycleFilter('Type', self.mTypeOptions.length); });
	this.mButtons.Faction = this.createToolbarButton(toolbar, 'is-faction', function () { self.cycleFilter('Faction', self.mFactionOptions.length); });
	this.mButtons.Sort = this.createToolbarButton(toolbar, 'is-sort', function () { self.cycleFilter('Sort', ContactsLedgerScreen.SortModes.length); });
	this.mButtons.Ready = this.createToolbarButton(toolbar, 'is-ready', function () { self.mFilters.ReadyOnly = !self.mFilters.ReadyOnly; self.refreshList(); });
	// M5: the Chronicle, in the right-hand pane (clicking a contact brings their details back)
	this.mButtons.Chronicle = this.createToolbarButton(toolbar, 'is-chronicle', function () { self.showChronicle(); });

	var content = this.mDialogContainer.findDialogContentContainer();

	// left: list
	var column = $('<div class="column is-left"/>');
	content.append(column);
	var listLayout = $('<div class="l-list-container"/>');
	column.append(listLayout);
	this.mListContainer = listLayout.createList(1.77);
	this.mListScrollContainer = this.mListContainer.findListScrollContainer();
	this.mCountLabel = $('<div class="contacts-ledger-count text-font-small font-color-description"/>');
	column.append(this.mCountLabel);

	// right: details
	column = $('<div class="column is-right"/>');
	content.append(column);
	var detailsFrame = $('<div class="contacts-ledger-details-frame"/>');
	column.append(detailsFrame);
	// Vanilla scrolling list (aciScrollBar), like the game's description panes, so long details scroll natively.
	this.mDetailsList = detailsFrame.createList(3, 'contacts-ledger-details', true);
	this.mDetails = this.mDetailsList.findListScrollContainer();

	// footer
	var footer = $('<div class="l-button-bar"/>');
	this.mDialogContainer.findDialogFooterContainer().append(footer);
	var layout = $('<div class="l-leave-button"/>');
	footer.append(layout);
	this.mButtons.Close = layout.createTextButton('Close', function () { self.notifyBackendClosePressed(); }, '', 1);
};

ContactsLedgerScreen.prototype.createToolbarButton = function (_toolbar, _class, _callback)
{
	var layout = $('<div class="contacts-ledger-filter ' + _class + '"/>');
	_toolbar.append(layout);
	return layout.createTextButton('', _callback, 'text-font-small', 1);
};

ContactsLedgerScreen.prototype.destroyDIV = function ()
{
	this.mListScrollContainer.empty();
	this.mListScrollContainer = null;
	this.mListContainer.destroyList();
	this.mListContainer = null;
	this.mDetails = null;
	if (this.mDetailsList !== undefined && this.mDetailsList !== null)
	{
		this.mDetailsList.destroyList();
		this.mDetailsList = null;
	}
	this.mSearchInput = null;
	this.mButtons = {};
	this.mDialogContainer = null;
	MSUUIScreen.prototype.destroyDIV.call(this);
};

ContactsLedgerScreen.prototype.show = function (_data)
{
	this.loadData(_data);
	MSUUIScreen.prototype.show.call(this, false);
};

ContactsLedgerScreen.prototype.loadData = function (_data)
{
	this.mData = (_data !== null && _data !== undefined && 'Contacts' in _data) ? _data : { Contacts: [], Total: 0, Known: 0 };
	this.mDialogContainer.findDialogSubTitle().html(this.mData.Known + ' of ' + this.mData.Total + ' people of note know your company');

	// Filters are kept by value, not position: the lists are rebuilt and re-sorted each time (sweep 4: a new
	// faction shifted "House Grauwall" onto another house).
	var pick = function (_opts, _i) { return (_opts && _opts[_i] !== undefined) ? _opts[_i].Value : null; };
	var prevType = pick(this.mTypeOptions, this.mFilters.Type);
	var prevFaction = pick(this.mFactionOptions, this.mFilters.Faction);
	var types = {};
	var factions = {};
	this.mTypeOptions = [{ Value: null, Name: 'All types' }];
	this.mFactionOptions = [{ Value: null, Name: 'All factions' }];
	for (var i = 0; i < this.mData.Contacts.length; ++i)
	{
		var c = this.mData.Contacts[i];
		if (!(c.Type in types)) { types[c.Type] = true; this.mTypeOptions.push({ Value: c.Type, Name: c.TypeName }); }
		if (!(c.FactionID in factions)) { factions[c.FactionID] = true; this.mFactionOptions.push({ Value: c.FactionID, Name: c.FactionName }); }
	}
	this.mTypeOptions.sort(function (_a, _b) { return _a.Value === null ? -1 : (_b.Value === null ? 1 : (_a.Name < _b.Name ? -1 : 1)); });
	this.mFactionOptions.sort(function (_a, _b) { return _a.Value === null ? -1 : (_b.Value === null ? 1 : (_a.Name < _b.Name ? -1 : 1)); });
	var find = function (_opts, _v) { for (var j = 0; j < _opts.length; ++j) if (_opts[j].Value === _v) return j; return 0; };
	this.mFilters.Type = find(this.mTypeOptions, prevType);
	this.mFilters.Faction = find(this.mFactionOptions, prevFaction);
	this.refreshList();
	if (this.mShowingChronicle === true)
		this.showChronicle();   // bug sweep 2: reopening showed the Chronicle as it was last time
};

ContactsLedgerScreen.prototype.cycleFilter = function (_key, _count)
{
	if (_count <= 0)
		return;
	this.mFilters[_key] = (this.mFilters[_key] + 1) % _count;
	this.refreshList();
};

ContactsLedgerScreen.prototype.passesFilters = function (_c)
{
	var f = this.mFilters;
	var type = this.mTypeOptions[f.Type];
	if (type !== undefined && type.Value !== null && _c.Type !== type.Value)
		return false;
	var faction = this.mFactionOptions[f.Faction];
	if (faction !== undefined && faction.Value !== null && _c.FactionID !== faction.Value)
		return false;
	if (f.ReadyOnly && this.countReady(_c) === 0)
		return false;
	if (f.Text !== '')
	{
		var hay = (_c.Name + ' ' + _c.TypeName + ' ' + _c.Town + ' ' + (_c.CourtName || '') + ' ' + _c.FactionName).toLowerCase();   // the shown court too (sweep 4)
		if (hay.indexOf(f.Text) === -1)
			return false;
	}
	return true;
};

ContactsLedgerScreen.prototype.countReady = function (_c)
{
	var n = 0;
	for (var i = 0; i < _c.Services.length; ++i)
		if (_c.Services[i].Available) n++;
	return n;
};

ContactsLedgerScreen.prototype.updateToolbar = function ()
{
	var f = this.mFilters;
	this.mButtons.Type.changeButtonText(this.mTypeOptions.length > 0 ? this.mTypeOptions[f.Type].Name : 'All types');
	this.mButtons.Faction.changeButtonText(this.mFactionOptions.length > 0 ? this.mFactionOptions[f.Faction].Name : 'All factions');
	this.mButtons.Sort.changeButtonText('Sort: ' + ContactsLedgerScreen.SortModes[f.Sort].Name);
	this.mButtons.Ready.changeButtonText(f.ReadyOnly ? 'Ready to help' : 'Everyone');
	this.mButtons.Chronicle.changeButtonText('Chronicle');
};

ContactsLedgerScreen.prototype.refreshList = function ()
{
	if (this.mData === null || this.mListScrollContainer === null)
		return;
	this.updateToolbar();
	this.mListScrollContainer.empty();

	var list = [];
	for (var i = 0; i < this.mData.Contacts.length; ++i)
		if (this.passesFilters(this.mData.Contacts[i])) list.push(this.mData.Contacts[i]);
	var sortFn = ContactsLedgerScreen.SortModes[this.mFilters.Sort].Fn;
	list.sort(function (_a, _b) { if (_a.Starred !== _b.Starred) return _a.Starred ? -1 : 1; return sortFn(_a, _b); });   // starred first

	var selected = null;
	for (var j = 0; j < list.length; ++j)
	{
		var entry = this.addListEntry(list[j]);
		if (list[j].UID === this.mSelectedUID) selected = entry;
	}
	this.mCountLabel.html(list.length + ' shown');

	if (this.mShowingChronicle === true && selected === null)
		return;   // the Chronicle stays open until a contact is picked
	if (selected === null && list.length > 0)
		selected = this.mListScrollContainer.find('.list-entry:first');
	this.selectEntry(selected, true);
};

ContactsLedgerScreen.prototype.addListEntry = function (_c)
{
	var self = this;
	var row = $('<div class="l-row"/>');
	this.mListScrollContainer.append(row);
	var entry = $('<div class="ui-control list-entry contacts-ledger-entry"/>');
	row.append(entry);
	entry.data('contact', _c);
	entry.click(function () { self.selectEntry($(this), false); });

	var left = $('<div class="column is-left"/>');
	entry.append(left);
	if (_c.ImagePath !== null)
	{
		left.createImage(Path.PROCEDURAL + _c.ImagePath, function (_image)
		{
			_image.centerImageWithinParent(0, 0, 0.6);
			_image.removeClass('opacity-none');
		}, null, 'opacity-none contacts-ledger-portrait');
	}
	left.bindTooltip(ContactsLedgerScreen.contactTooltip(_c.UID));

	var right = $('<div class="column is-right"/>');
	entry.append(right);
	var top = $('<div class="row is-top"/>');
	right.append(top);
	if (_c.TypeIcon !== null)
		top.append($('<img class="contacts-type-icon"/>').attr('src', Path.GFX + _c.TypeIcon));
	var nameDiv = $('<div class="name title-font-normal font-bold font-color-brother-name contacts-ledger-name"/>').html(_c.Name);
	nameDiv.bindTooltip(ContactsLedgerScreen.contactTooltip(_c.UID));
	top.append(nameDiv);

	var sub = $('<div class="contacts-ledger-sub text-font-small font-color-description"/>');
	sub.html(_c.TypeName + ' &middot; ' + ((_c.CourtName && _c.CourtName !== _c.Town) ? _c.CourtName : _c.Town) + (_c.IsHere ? ' (here)' : (_c.DistanceText !== '' ? ' (' + _c.DistanceText + ')' : ''))
		+ (_c.Want !== null && _c.Want !== undefined ? ' &middot; <span class="contacts-ok">wants something</span>' : '')
		+ (_c.Starred === true ? ' &middot; <span class="font-color-title">starred</span>' : '')
		+ (_c.Bounty === true ? ' &middot; <span class="contacts-bad">hunting you</span>' : ''));
	right.append(sub);

	var bottom = $('<div class="row is-bottom contacts-ledger-bottom"/>');
	right.append(bottom);
	bottom.append(this.createBar(_c.Favor + 100, 200, _c.FavorLabel, 'relations'));

	var ready = $('<div class="contacts-ledger-ready"/>');
	bottom.append(ready);
	var shown = 0;
	var avail = 0;
	for (var a = 0; a < _c.Services.length; ++a)
		if (_c.Services[a].Available && _c.Services[a].Icon !== null) ++avail;
	for (var i = 0; i < _c.Services.length; ++i)
	{
		var s = _c.Services[i];
		if (s.Available && s.Icon !== null)
		{
			// Nine fit; beyond that, eight and a "+N" (bug sweep 2).
			if (avail > 9 && shown == 8)
			{
				ready.append($('<span class="contacts-ledger-more text-font-small font-color-description"/>').text('+' + (avail - 8)));
				break;
			}
			++shown;
			var icon = $('<img/>').attr('src', Path.GFX + s.Icon);
			icon.bindTooltip({ contentType: 'verbatim', tooltip: [{ id: 1, type: 'title', text: s.Name }, { id: 2, type: 'description', text: 'Ready: ' + ContactsLedgerScreen.costText(s) + '. Visit ' + (_c.VisitText || _c.Town) + ' to ask.' }] });
			ready.append(icon);
		}
	}
	return entry;
};

// Vanilla progress bar markup (the relations screen's), so the bars look like the game's.
ContactsLedgerScreen.prototype.createBar = function (_value, _max, _label, _style)
{
	var container = $('<div class="stats-progressbar-container ui-control-stats-progressbar-container-relations contacts-ledger-bar"></div>');
	var bar = $('<div class="stats-progressbar ui-control-stats-progressbar ' + _style + '"></div>');
	bar.css('width', Math.max(0, Math.min(100, _value / _max * 100)) + '%');
	container.append(bar);
	container.append($('<div class="stats-progressbar-label text-font-small font-color-progressbar-label"></div>').html(_label));
	return container;
};

ContactsLedgerScreen.prototype.selectEntry = function (_element, _scroll)
{
	this.mListContainer.deselectListEntries();
	if (_element === null || _element === undefined || _element.length === 0)
	{
		this.mSelectedUID = -1;
		this.mDetails.empty();
		this.mDetails.append($('<div class="contacts-ledger-empty title-font-normal font-color-description">Nobody matches.</div>'));
		return;
	}
	this.mShowingChronicle = false;
	_element.addClass('is-selected');
	if (_scroll === true)
		this.mListContainer.scrollListToElement(_element);
	var c = _element.data('contact');
	this.mSelectedUID = c.UID;
	this.showDetails(c);
};

ContactsLedgerScreen.prototype.selectByUID = function (_uid)
{
	var found = null;
	this.mListScrollContainer.find('.list-entry').each(function (_i, _el)
	{
		var c = $(_el).data('contact');
		if (c !== undefined && c !== null && c.UID === _uid) found = $(_el);
	});
	if (found === null)
	{
		// The contact is filtered out: clear the filters, then select it.
		this.mFilters = { Text: '', Type: 0, Faction: 0, Sort: this.mFilters.Sort, ReadyOnly: false };
		this.mSearchInput.setInputText('');
		this.mSelectedUID = _uid;
		this.refreshList();
		return;
	}
	this.selectEntry(found, true);
};

ContactsLedgerScreen.prototype.findContact = function (_uid)
{
	for (var i = 0; i < this.mData.Contacts.length; ++i)
		if (this.mData.Contacts[i].UID === _uid) return this.mData.Contacts[i];
	return null;
};

ContactsLedgerScreen.prototype.showDetails = function (_c)
{
	var self = this;
	var d = this.mDetails;
	d.empty();
	d.scrollTop(0);

	// header: portrait, banner, name, description
	var header = $('<div class="contacts-ledger-header"/>');
	d.append(header);
	var portrait = $('<div class="contacts-ledger-header-portrait"/>');
	header.append(portrait);
	if (_c.ImagePath !== null)
	{
		portrait.createImage(Path.PROCEDURAL + _c.ImagePath, function (_image)
		{
			_image.centerImageWithinParent(0, 0, 1.0);
			_image.removeClass('opacity-none');
		}, null, 'opacity-none');
	}
	portrait.bindTooltip(ContactsLedgerScreen.contactTooltip(_c.UID));
	if (_c.FactionBanner !== null)
	{
		var banner = $('<img class="contacts-ledger-banner"/>').attr('src', Path.GFX + _c.FactionBanner);
		banner.bindTooltip({ contentType: 'msu-generic', modId: 'mod_reforged', elementId: 'Faction+' + _c.FactionID });
		header.append(banner);
	}

	var title = $('<div class="contacts-ledger-header-text"/>');
	header.append(title);
	var nameRow = $('<div class="contacts-ledger-header-name title-font-big font-bold font-bottom-shadow font-color-brother-name"/>');
	if (_c.TypeIcon !== null)
		nameRow.append($('<img class="contacts-type-icon"/>').attr('src', Path.GFX + _c.TypeIcon));
	nameRow.append($('<span/>').html(_c.Name));
	title.append(nameRow);
	var self = this;
	var starLayout = $('<div class="contacts-ledger-star"/>');
	header.append(starLayout);
	starLayout.createTextButton(_c.Starred ? 'Unstar' : 'Star', function ()
	{
		if (self.mSQHandle !== null)
			SQ.call(self.mSQHandle, 'onStarToggled', _c.UID);
	}, 'text-font-small', 1);
	title.append($('<div class="description-font-medium font-bottom-shadow font-color-description"/>').html(_c.Description));

	var bars = $('<div class="contacts-ledger-bars"/>');
	title.append(bars);
	bars.append(this.createLabeledBar('Favor', _c.Favor + 100, 200, _c.FavorLabel + ' (' + (_c.Favor >= 0 ? '+' : '') + _c.Favor + ')', 'relations'));
	bars.append(this.createLabeledBar('Influence', _c.Influence, 100, _c.InfluenceLabel + ' (' + _c.Influence + ')', 'fatigue'));
	bars.append($('<div class="contacts-ledger-standing text-font-normal font-bottom-shadow"/>')
		.html('Standing <span style="color:' + _c.StandingColor + '">' + (_c.Standing >= 0 ? '+' : '') + _c.Standing + '</span>'));

	// body sections
	var body = $('<div class="contacts-ledger-body"/>');
	d.append(body);

	var traits = this.createSection(body, 'What you know of them');
	for (var i = 0; i < _c.Traits.length; ++i)
		traits.append(this.createLine(_c.Traits[i].Icon, _c.Traits[i].Text));
	if (_c.HiddenTraits > 0)
		traits.append(this.createLine('ui/icons/unknown_traits.png', _c.HiddenTraits === 1 ? 'There is something about them you don\'t know yet' : 'There are things about them you don\'t know yet', 'is-muted'));
	if (_c.Traits.length === 0 && _c.HiddenTraits === 0)
		traits.append(this.createLine(null, 'Nothing remarkable.', 'is-muted'));

	if ((_c.Want !== null && _c.Want !== undefined) || _c.Bounty === true)
	{
		var wants = this.createSection(body, 'What they want');
		if (_c.Want !== null && _c.Want !== undefined)
			wants.append(this.createLine(_c.Want.Icon, _c.Name + ' ' + ContactsLedgerScreen.withDays(_c.Want.Text, _c.Want.DaysLeft)));
		if (_c.Bounty === true)
			wants.append(this.createLine('ui/icons/warning.png', '<span class="contacts-bad">Has put a price on your head.</span> Someone with sway could talk them down (Pardon).'));
	}

	var services = this.createSection(body, 'What they can do for you' + (_c.IsHere ? '' : ' (in ' + (_c.VisitText || _c.Town) + ')'));
	for (var s = 0; s < _c.Services.length; ++s)
	{
		var sv = _c.Services[s];
		var text = sv.Available
			? '<span class="contacts-ok">' + sv.Name + '</span>: ready, ' + ContactsLedgerScreen.costText(sv)
			: '<span class="contacts-no">' + sv.Name + '</span>: ' + sv.Reason;
		services.append(this.createLine(sv.Icon, text, sv.Available ? '' : 'is-muted'));
	}

	if ('Memory' in _c && _c.Memory.length > 0)
	{
		var memory = this.createSection(body, 'They remember');
		for (var k = 0; k < _c.Memory.length; ++k)
		{
			var mem = _c.Memory[k];
			var delta = mem.Delta === 0 ? '' : ' <span class="' + (mem.Delta > 0 ? 'contacts-ok' : 'contacts-bad') + '">(' + (mem.Delta > 0 ? '+' : '') + mem.Delta + ')</span>';
			memory.append(this.createLine(mem.Icon, 'Day ' + mem.Day + ': ' + mem.Text + delta));
		}
	}

	var links = this.createSection(body, 'People they know');
	if (_c.Links.length === 0)
		links.append(this.createLine(null, 'You know none of their connections yet.', 'is-muted'));
	var chips = $('<div class="contacts-ledger-chips"/>');
	links.append(chips);
	for (var l = 0; l < _c.Links.length; ++l)
	{
		var link = _c.Links[l];
		var known = this.findContact(link.UID) !== null;
		var chip = $('<div class="contacts-ledger-chip is-' + link.Kind + (known ? ' is-clickable' : '') + ' text-font-small"/>');
		if (link.Icon !== null)
			chip.append($('<img/>').attr('src', Path.GFX + link.Icon));
		chip.append($('<span/>').html(link.Name + ' (' + link.Kind + ')'));
		chip.bindTooltip(ContactsLedgerScreen.contactTooltip(link.UID));
		if (known)
			chip.click({ uid: link.UID }, function (_e)
			{
				// The chip goes with the old page: close its tooltip first, or it can stay on screen (bug sweep).
				try { Screens.Tooltip.getModule('TooltipModule').hideTooltip(); } catch (_err) {}
				self.selectByUID(_e.data.uid);
			});
		chips.append(chip);
	}
};

ContactsLedgerScreen.prototype.showChronicle = function ()
{
	this.mListContainer.deselectListEntries();
	this.mSelectedUID = -1;
	this.mShowingChronicle = true;
	var d = this.mDetails;
	d.empty();
	d.scrollTop(0);
	var body = $('<div class="contacts-ledger-body"/>');
	d.append(body);
	var entries = (this.mData !== null && 'Chronicle' in this.mData) ? this.mData.Chronicle : [];
	var section = this.createSection(body, 'Chronicle: what you have heard');
	if (entries.length === 0)
		section.append(this.createLine(null, 'Nothing worth telling yet. The world will talk about your company soon enough.'));
	for (var i = 0; i < entries.length; ++i)
		section.append(this.createLine(entries[i].Icon, '<span class="font-color-title">Day ' + entries[i].Day + '</span> ' + entries[i].Text));
};

ContactsLedgerScreen.prototype.createSection = function (_parent, _title)
{
	var section = $('<div class="contacts-ledger-section"/>');
	section.append($('<div class="contacts-ledger-section-title title-font-normal font-bold font-bottom-shadow font-color-title"/>').html(_title));
	_parent.append(section);
	return section;
};

ContactsLedgerScreen.prototype.createLine = function (_icon, _html, _class)
{
	var line = $('<div class="contacts-ledger-line text-font-normal font-bottom-shadow font-color-description ' + (_class || '') + '"/>');
	if (_icon !== null && _icon !== undefined)
		line.append($('<img/>').attr('src', Path.GFX + _icon));
	line.append($('<span/>').html(_html));
	return line;
};

ContactsLedgerScreen.prototype.createLabeledBar = function (_label, _value, _max, _text, _style)
{
	var row = $('<div class="contacts-ledger-bar-row"/>');
	row.append($('<div class="contacts-ledger-bar-label text-font-normal font-bottom-shadow font-color-description"/>').html(_label));
	row.append(this.createBar(_value, _max, _text, _style));
	return row;
};

ContactsLedgerScreen.prototype.notifyBackendClosePressed = function ()
{
	if (this.mSQHandle !== null)
		SQ.call(this.mSQHandle, 'onClosePressed');
};

var ContactsMod = ContactsMod || {};
ContactsMod.Hooks = ContactsMod.Hooks || {};
ContactsMod.LedgerScreen = new ContactsLedgerScreen();
registerScreen("ContactsLedgerScreen", ContactsMod.LedgerScreen);

// World map top bar: a "Contacts" button left of vanilla's Relations button (the container is flex).
ContactsMod.Hooks.Topbar_createDIV = WorldScreenTopbarOptionsModule.prototype.createDIV;
WorldScreenTopbarOptionsModule.prototype.createDIV = function (_parentDiv)
{
	ContactsMod.Hooks.Topbar_createDIV.call(this, _parentDiv);
	if (this.mRelationsButton === null || this.mRelationsButton === undefined)
		return;
	this.mContactsLedgerButton = this.mRelationsButton.parent().createImageButton(Path.GFX + 'ui/icons/papers.png', function ()
	{
		var screen = ContactsMod.LedgerScreen;
		if (screen.mSQHandle !== null)
			SQ.call(screen.mSQHandle, 'onOpenRequested');
	}, 'l-contacts-ledger-button l-image-button', 6);
	this.mContactsLedgerButton.insertBefore(this.mRelationsButton);
	this.mContactsLedgerButton.bindTooltip({ contentType: 'msu-generic', modId: 'mod_contacts', elementId: 'Ledger.TopbarButton' });
};

ContactsMod.Hooks.Topbar_destroyDIV = WorldScreenTopbarOptionsModule.prototype.destroyDIV;
WorldScreenTopbarOptionsModule.prototype.destroyDIV = function ()
{
	if (this.mContactsLedgerButton !== undefined && this.mContactsLedgerButton !== null)
	{
		this.mContactsLedgerButton.unbindTooltip();
		this.mContactsLedgerButton.remove();
		this.mContactsLedgerButton = null;
	}
	ContactsMod.Hooks.Topbar_destroyDIV.call(this);
};

// "6 Favor, 300 crowns" or "no Favor" (review: free services said "0 Favor").
ContactsLedgerScreen.costText = function (_s)
{
	var t = _s.Cost > 0 ? _s.Cost + ' Favor' : 'no Favor';
	return _s.Crowns > 0 ? t + ', ' + _s.Crowns + ' crowns' : t;
};

// "1 day left", "3 days left", "last day" (review: "1 days left", "0 days left").
ContactsLedgerScreen.daysLeft = function (_n)
{
	return _n <= 0 ? 'last day' : (_n == 1 ? '1 day left' : _n + ' days left');
};

// "wants 2 pelts (you have 0)" -> "wants 2 pelts (you have 0; 13 days left)".
ContactsLedgerScreen.withDays = function (_text, _n)
{
	var d = ContactsLedgerScreen.daysLeft(_n);
	return _text.length > 0 && _text.charAt(_text.length - 1) === ')' ? _text.slice(0, -1) + '; ' + d + ')' : _text + ' (' + d + ')';
};
