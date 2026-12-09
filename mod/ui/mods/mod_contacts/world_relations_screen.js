// Relations screen (R10.3). Vanilla CSS only positions 4 portraits (.character0-3, 12rem apart); towns and houses
// with extra contacts have 5-7. Overlap full-size busts across the same strip instead of shrinking them (they have
// transparent backgrounds, so they read as a group); the hovered one comes to the front. Known contacts get a type
// icon and a mood mask (their Favor) at the portrait's feet.
var ContactsMod = ContactsMod || {};
ContactsMod.Hooks = ContactsMod.Hooks || {};

ContactsMod.Hooks.Relations_updateDetailsPanel = WorldRelationsScreen.prototype.updateDetailsPanel;
WorldRelationsScreen.prototype.updateDetailsPanel = function (_element)
{
	ContactsMod.Hooks.Relations_updateDetailsPanel.call(this, _element);
	if (_element === null || _element === undefined || _element.length === 0)
		return;
	var data = _element.data('entry');
	if (data === null || data === undefined || !('Characters' in data))
		return;
	var count = data['Characters'].length;
	var panel = this.mDetailsPanel.CharacterPanel;
	var step = count > 4 ? 36.0 / (count - 1) : 12.0;   // rem between slot starts; vanilla uses 12

	for (var i = 0; i < count; ++i)
	{
		var character = panel.find('.character' + i);
		if (character.length === 0)
			continue;
		var ch = data['Characters'][i];
		if (count > 4)
		{
			character.css({ 'position': 'absolute', 'left': (i * step) + 'rem', 'bottom': '0rem', 'width': '12.0rem', 'height': '20.0rem', 'z-index': i + 1 });
			character.data('contacts-z', i + 1);
			character.on('mouseenter.contacts', function () { $(this).css('z-index', 50); });
			character.on('mouseleave.contacts', function () { $(this).css('z-index', $(this).data('contacts-z')); });
		}
		if (ch !== undefined && ch !== null && 'Contacts' in ch && ch.Contacts !== null && ch.Contacts.Known === true)
		{
			// Crowded rows (6+) keep only the mood face, centred, so badges don't collide.
			var crowded = count > 5;
			if (ch.Contacts.TypeIcon !== null && !crowded)
				character.append($('<img class="contacts-relations-badge is-type"/>').attr('src', Path.GFX + ch.Contacts.TypeIcon));
			if (ch.Contacts.MoodIcon !== null)
				character.append($('<img class="contacts-relations-badge is-mood' + (crowded ? ' is-crowded' : '') + '"/>').attr('src', Path.GFX + ch.Contacts.MoodIcon));
		}
	}
};
