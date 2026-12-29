// The town's Contacts screen, script side: one more dialog of vanilla's town screen, beside the shop and the hiring
// hall (hooks/ui.nut adds it). It only passes data and button presses on: everything it shows and does is in
// mod_contacts/town_screen.nut. Answers are pushed to the UI ("loadDetail", "onActionResult") instead of returned to
// a callback: on the original engine a callback can be answered with nothing when the script calls the UI meanwhile.
this.contacts_dialog_module <- this.inherit("scripts/ui/screens/ui_module", {
	m = {
		SelectedUID = -1,
		IsTownChanged = false   // a button was used: the town's own page (contracts, situations) needs a reload
	},
	function create()
	{
		this.m.ID = "ContactsDialogModule";
		this.ui_module.create();
	}

	function destroy()
	{
		this.ui_module.destroy();
	}

	// The company leaves the town.
	function clear()
	{
		this.m.SelectedUID = -1;
		this.m.IsTownChanged = false;
	}

	// _uid: who to show; -1 keeps whoever was selected last on this visit.
	function queryData( _uid = -1 )
	{
		local ret = ::Contacts.TownScreen.getData(this.m.Parent.getTown(), _uid != -1 ? _uid : this.m.SelectedUID);
		this.m.SelectedUID = ret.Selected;
		ret.Assets <- this.m.Parent.queryAssetsInformation();
		return ret;
	}

	// Called when the dialog closes, before the town's page (or the shop it was opened over) comes back.
	function onClosed()
	{
		if (!this.m.IsTownChanged)
			return;
		this.m.IsTownChanged = false;
		this.m.Parent.getMainDialogModule().reload();
	}

	function onLeaveButtonPressed()
	{
		this.m.Parent.onModuleClosed();
	}

	function onContactSelected( _uid )
	{
		_uid = _uid.tointeger();
		this.m.SelectedUID = _uid;
		this.m.JSHandle.asyncCall("loadDetail", { UID = _uid, Detail = ::Contacts.TownScreen.getDetail(this.m.Parent.getTown(), _uid) });
	}

	// _data: { UID, Do, ID, Key, All }
	function onAction( _data )
	{
		_data.UID = _data.UID.tointeger();
		local town = this.m.Parent.getTown();
		if (::MSU.isNull(town))
			return;
		local res = ::Contacts.TownScreen.act(town, _data);
		this.m.IsTownChanged = true;
		this.m.SelectedUID = _data.UID;
		local ret = this.queryData();   // everyone: crowns spent and Favor rippling change the others too
		ret.Result <- { Text = res.Text, List = [], Taken = false, Contract = null, Met = null };   // it has happened: say so, whatever else fails
		::Contacts.safeCall("contacts result", function() { ret.Result = ::Contacts.TownScreen.resultData(res, town); });
		this.m.JSHandle.asyncCall("onActionResult", ret);
	}

	// "Hear the terms": the offer a contact has just made, as if clicked on the town's page.
	function onContractPressed( _id )
	{
		this.m.IsTownChanged = true;
		this.m.Parent.onContractClicked(_id.tointeger());
	}
});
