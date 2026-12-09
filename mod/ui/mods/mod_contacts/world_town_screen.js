// R10.1: a "Contacts" button in the town footer, left of "Leave". Wraps vanilla (and Reforged) functions; never replaces them.
var ContactsMod = ContactsMod || {};
ContactsMod.ID = 'mod_contacts';
ContactsMod.Hooks = ContactsMod.Hooks || {};

ContactsMod.Hooks.MainDialog_createDIV = WorldTownScreenMainDialogModule.prototype.createDIV;
WorldTownScreenMainDialogModule.prototype.createDIV = function (_parentDiv)
{
	ContactsMod.Hooks.MainDialog_createDIV.call(this, _parentDiv);
	var self = this;
	var bar = $('<div class="contacts-button-bar"/>');
	this.mDialogContainer.findDialogFooterContainer().append(bar);
	var layout = $('<div class="contacts-l-button"/>');
	bar.append(layout);
	this.mContactsButton = layout.createTextButton('Contacts', function ()
	{
		if (self.mParent !== undefined && self.mParent !== null)
			self.mParent.Contacts_notifyBackendContactsButtonPressed();
	}, '', 1);
};

ContactsMod.Hooks.MainDialog_destroyDIV = WorldTownScreenMainDialogModule.prototype.destroyDIV;
WorldTownScreenMainDialogModule.prototype.destroyDIV = function ()
{
	if (this.mContactsButton !== undefined && this.mContactsButton !== null)
	{
		this.mContactsButton.remove();
		this.mContactsButton = null;
	}
	ContactsMod.Hooks.MainDialog_destroyDIV.call(this);
};

ContactsMod.Hooks.MainDialog_bindTooltips = WorldTownScreenMainDialogModule.prototype.bindTooltips;
WorldTownScreenMainDialogModule.prototype.bindTooltips = function ()
{
	ContactsMod.Hooks.MainDialog_bindTooltips.call(this);
	if (this.mContactsButton !== undefined && this.mContactsButton !== null)
		this.mContactsButton.bindTooltip({ contentType: 'msu-generic', modId: ContactsMod.ID, elementId: 'TownScreen.ContactsButton' });
};

ContactsMod.Hooks.MainDialog_unbindTooltips = WorldTownScreenMainDialogModule.prototype.unbindTooltips;
WorldTownScreenMainDialogModule.prototype.unbindTooltips = function ()
{
	if (this.mContactsButton !== undefined && this.mContactsButton !== null)
		this.mContactsButton.unbindTooltip();
	ContactsMod.Hooks.MainDialog_unbindTooltips.call(this);
};

WorldTownScreen.prototype.Contacts_notifyBackendContactsButtonPressed = function ()
{
	if (this.mSQHandle !== null)
		SQ.call(this.mSQHandle, 'Contacts_onContactsButtonPressed');
};

// R10.4: a small dot on each contract whose patron you know, coloured by their Favor (green / tan / red).
// Our wrappers run before Reforged's and vanilla's, so the list is cleared of our dots before they rebuild it.
ContactsMod.Hooks.MainDialog_updateContracts = WorldTownScreenMainDialogModule.prototype.updateContracts;
WorldTownScreenMainDialogModule.prototype.updateContracts = function (_data)
{
	this.mDialogContainer.findDialogContentContainer().find('.contacts-favor-badge').remove();
	ContactsMod.Hooks.MainDialog_updateContracts.call(this, _data);
};

ContactsMod.Hooks.MainDialog_createContract = WorldTownScreenMainDialogModule.prototype.createContract;
WorldTownScreenMainDialogModule.prototype.createContract = function (_data, _i, _isDisabled, _content)
{
	ContactsMod.Hooks.MainDialog_createContract.call(this, _data, _i, _isDisabled, _content);
	if (_data === null || _data === undefined || !('ContactsBadge' in _data) || _data.ContactsBadge === null)
		return;
	// Preferred: the vanilla mood mask on Reforged's patron portrait (same faces as brothers' moods).
	var portrait = _content.find('.rf-contract-character.contract' + _i);
	if (portrait.length > 0 && 'MoodIcon' in _data.ContactsBadge && typeof portrait.showListBrotherMoodImage === 'function')
	{
		portrait.showListBrotherMoodImage(true, _data.ContactsBadge.MoodIcon);
		return;
	}
	var badge = $('<div class="contacts-favor-badge contract' + _i + (_isDisabled ? ' is-disabled' : '') + '"/>');
	badge.css('background-color', _data.ContactsBadge.Color);
	_content.append(badge);
};

// D84 A Trained Eye: on the hiring screen, beside the costs, the talents a contact read for this recruit (after his
// tryout), or a reminder to try him out. Placed where it stays visible in all of Reforged's detail views.
ContactsMod.Hooks.Hire_updateDetailsPanel = WorldTownScreenHireDialogModule.prototype.updateDetailsPanel;
WorldTownScreenHireDialogModule.prototype.updateDetailsPanel = function (_element)
{
	ContactsMod.Hooks.Hire_updateDetailsPanel.call(this, _element);
	if (this.mDetailsPanel === undefined || this.mDetailsPanel === null || this.mDetailsPanel.Container === null)
		return;
	var costs = this.mDetailsPanel.Container.find('.row.is-costs-container');
	costs.find('.contacts-known-talents').remove();
	if (_element === null || _element === undefined || typeof _element.data !== 'function')
		return;
	var data = _element.data('entry');
	if (data === null || data === undefined || data.ContactsRead !== true)
		return;
	var box = $('<div class="contacts-known-talents"/>');
	var talents = data.ContactsTalents;
	if (data.IsTryoutDone === true && talents !== null && talents !== undefined && talents.length > 0)
	{
		box.addClass('is-revealed');
		for (var i = 0; i < talents.length; ++i)
		{
			var line = $('<div class="contacts-talent-line"/>');
			line.append($('<img class="contacts-talent-icon"/>').attr('src', Path.GFX + talents[i].Icon));
			line.append($('<img class="contacts-talent-stars"/>').attr('src', Path.GFX + 'ui/icons/talent_' + talents[i].Stars + '.png'));
			line.append($('<div class="contacts-talent-name text-font-normal font-bottom-shadow font-color-description"/>').text(talents[i].Name));
			box.append(line);
		}
	}
	else
	{
		box.addClass('is-hint');
		// Bug sweep: the long line was cut off at "Sized up by your contact:"; smaller, shorter, allowed to wrap.
		box.append($('<div class="contacts-talent-hint text-font-small font-bottom-shadow font-color-description"/>').text('Talents read by your contact: try him out to see them'));
	}
	costs.append(box);
};
