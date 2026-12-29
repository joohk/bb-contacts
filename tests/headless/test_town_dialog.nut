// Headless test of opening and closing the town's Contacts screen: the game's own town screen, dialog module and menu
// stack (not in the repository) with our hooks on them and a stand-in for the UI.
//   sq test_town_dialog.nut <folder with the game's scripts/>
dofile("stubs.nut");
local GAME = vargv[0] + "/scripts/";
local MOD = "../../mod/";
local table = getroottable();
local fails = 0;
local errors = [];
::logError = function( _s ) { errors.push(_s); };
local function check( _name, _cond )
{
	if (_cond)
		return;
	print("FAIL " + _name + "\n");
	foreach (e in errors)
		print("  logged: " + e + "\n");
	fails++;
}

// ---------------------------------------------------------------- loading the game's scripts
local load = null;
load = function( _path )
{
	local env = {};
	env.setdelegate(table);
	env.inherit <- function( _base, _t ) {
		local b = load(_base == "scripts/ui/screens/ui_module" ? GAME + "ui/screens/ui_module.nut" : _base);
		foreach (k, v in b.m)
			if (!(k in _t.m)) _t.m[k] <- v;
		foreach (k, v in b)
			if (k != "m" && !(k in _t)) _t[k] <- v;
		_t.ui_module <- { create = @() null, destroy = @() null };
		return _t;
	};
	loadfile(_path).call(env);
	foreach (k, v in env)
	{
		if (k == "inherit" || typeof v != "table")
			continue;
		v.setdelegate(table);
		return v;
	}
};

// ---------------------------------------------------------------- the UI, the other dialogs and the world around them
local shown = { Dialog = "main", Log = [] };
local dialogs = { showMainDialog = "main", showShopDialog = "shop", Contacts_showDialog = "contacts", hideAllDialogs = "none" };
local handle = {
	asyncCall = function( _name, _data ) { shown.Log.push(_name); if (_name in dialogs) shown.Dialog = dialogs[_name]; },
	connectToModule = function( _id, _module ) { return { asyncCall = function( _name, _data ) { shown.Log.push(_id + "." + _name); } }; }
};
::UI <- { connect = @(_name, _object) handle, disconnect = @(_handle) null };
::Tooltip <- { hide = function() {} };
::UIDataHelper <- { convertAssetsInformationToUIData = @() {} };
local function otherModule()
{
	return { m = {}, setParent = function( _p ) {}, connectUI = function( _h ) {}, isAnimating = @() false, clear = function() {}, destroy = function() {},
		reload = function() { shown.Log.push("reload"); }, queryShopInformation = @() {} };
}
table["new"] <- function( _path ) {
	if (_path.find("contacts_dialog_module") == null)
		return otherModule();
	local ret = load(MOD + _path + ".nut");
	ret.create();
	return ret;
};

::Contacts.HooksMod <- { hook = function( _path, _fn ) { ::HookFn <- _fn; } };
::Contacts.Icons <- {};
dofile(MOD + "mod_contacts/hooks/ui.nut");
dofile(MOD + "mod_contacts/ui.nut");
::Contacts.Manager <- { State = {}, ensureSynced = function( _why ) {}, getContact = @(_uid) null };
::Contacts.Contracts <- { getM = function( _o, _k, _default = null ) { return _k in _o.m ? _o.m[_k] : _default; } };
local broken = { Data = false, Result = false };
::Contacts.TownScreen <- {
	getData = function( _town, _uid ) { if (broken.Data) throw "no data"; return { Selected = _uid == -1 ? 1 : _uid, Contacts = [] }; },
	getDetail = @(_town, _uid) null,
	act = @(_town, _d) { Text = "Done.", List = [] },
	resultData = function( _res, _town ) { if (broken.Result) throw "no result"; return { Text = _res.Text, List = [], Taken = false, Contract = null, Met = null }; }
};

local ts = load(GAME + "ui/screens/world/world_town_screen.nut");
local hookedM = {}.setdelegate({ _newslot = function( _k, _v ) { ts.m[_k] <- _v; } });   // Modern Hooks' q, as far as we use it
::HookFn({ m = hookedM }.setdelegate({ _newslot = function( _k, _v ) { ts[_k] <- _v; }, _set = function( _k, _wrap ) { local original = ts[_k]; ts[_k] <- _wrap(original); } }));

local stack = load(GAME + "ui/global/menu_stack.nut");
stack.create();
local town = { getID = @() 77, getName = @() "Lydersted", getUIInformation = @() {} };
local event = { Up = false };
local state = {
	m = { MenuStack = stack, EventScreen = { isVisible = @() event.Up, isAnimating = @() false }, CharacterScreen = { isVisible = @() false, isAnimating = @() false }, Town = null },
	getMenuStack = @() stack, getTownScreen = @() ts, getCurrentTown = function() { return this.m.Town; }
};
stack.setEnviroment(state);
::World.State <- state;
::World.Events <- { m = { ActiveEvent = null } };
::World.Assets.isIronman <- @() false;
local timers = [];
::Time.scheduleEvent = function( _unit, _delay, _fn, _tag ) { timers.push(_fn); };
local function tick( _n = 1 ) { for (local i = 0; i < _n; i++) { local due = timers; timers = []; foreach (f in due) f(null); } }

ts.create();
ts.m.OnModuleClosedListener = function() { stack.pop(); };
local contacts = ts.m.ContactsDialogModule;

// As the world state does it.
local function enterTown()
{
	state.m.Town = town;
	ts.setTown(town);
	ts.m.LastActiveModule = null;
	ts.onScreenShown();
	shown.Dialog = "main";
	stack.push(function() { this.m.Town = null; this.getTownScreen().clear(); ts.hide(); ts.onScreenHidden(); }, @() !this.getTownScreen().isAnimating());
}
local function openShop() { ts.showShopDialog(); stack.push(function() { this.getTownScreen().showMainDialog(); }, @() !this.getTownScreen().isAnimating()); }
local function showEvent() { ts.hideAllDialogs(); event.Up = true; stack.push(function() { event.Up = false; this.getTownScreen().showLastActiveDialog(); }, @() false); }
local function at( _name, _dialog, _depth ) { check(_name + " (shows " + shown.Dialog + ", " + stack.m.Stack.len() + " to go back)", shown.Dialog == _dialog && stack.m.Stack.len() == _depth && ts.Contacts_isDialogOpen() == (_dialog == "contacts" || (_dialog == "none" && ts.m.LastActiveModule == contacts))); }

// ---------------------------------------------------------------- opening and leaving
check("our dialog is connected", contacts != null && contacts.isConnected());
enterTown();
at("in town", "main", 1);
ts.Contacts_onContactsButtonPressed();
at("the button opens it", "contacts", 2);
ts.Contacts_onContactsButtonPressed();
at("pressing it again changes nothing", "contacts", 2);
check("news waits while it's open", ::Contacts.UI.townScreenOpen());
contacts.onModuleAnimating();
check("sliding counts as animating", ts.isAnimating() && !stack.pop() && stack.m.Stack.len() == 2);
contacts.onModuleShown();
contacts.onLeaveButtonPressed();
at("Leave goes back to the town", "main", 1);
check("nothing was done: no reload", shown.Log.find("reload") == null && !::Contacts.UI.townScreenOpen());

ts.Contacts_onContactsButtonPressed();
contacts.onAction({ UID = 3.0, Do = "service", ID = "Work", Key = "", All = false });
check("a button answers", shown.Log.top() == "ContactsDialogModule.onActionResult" && contacts.m.SelectedUID == 3);
broken.Result = true;
contacts.onAction({ UID = 3, Do = "service", ID = "Work", Key = "", All = false });
check("a button answers even if its result can't be shown", shown.Log.top() == "ContactsDialogModule.onActionResult" && errors.len() == 1);
broken.Result = false;
errors.clear();
contacts.onLeaveButtonPressed();
at("Leave after doing something", "main", 1);
check("the town's page reloads first", shown.Log[shown.Log.len() - 2] == "reload" && shown.Log.top() == "showMainDialog");

// ---------------------------------------------------------------- events and the character screen over it
ts.Contacts_onContactsButtonPressed();
check("it opens on whoever was picked last", contacts.m.SelectedUID == 3);
showEvent();
at("an event covers it", "none", 3);
check("still ours behind the event", ::Contacts.UI.townScreenOpen());
stack.pop(true);
at("and comes back after it", "contacts", 2);
showEvent();
broken.Data = true;
stack.pop(true);
at("if it can't come back, the town does", "main", 1);
broken.Data = false;
check("which is logged", errors.len() == 1);
errors.clear();
stack.pop();
check("leaving the town forgets who was picked", contacts.m.SelectedUID == -1 && stack.m.Stack.len() == 0);

// ---------------------------------------------------------------- over a shop
enterTown();
openShop();
at("in a shop", "shop", 2);
::Contacts.UI.openTownScreen(town);
at("opened over the shop", "contacts", 3);
stack.pop();
at("closing goes back to the shop", "shop", 2);
stack.pop();
at("and then to the town", "main", 1);
stack.pop();

// ---------------------------------------------------------------- someone sent for you
enterTown();
::Contacts.UI.callToTownScreen(town, 5);
tick();
at("they step up", "contacts", 2);
check("and it is them", contacts.m.SelectedUID == 5);
tick(3);
check("once", timers.len() == 0);
stack.popAll(true);

enterTown();
showEvent();
::Contacts.UI.callToTownScreen(town, 5);
tick(50);
at("not over an event, however long you read", "none", 2);
stack.pop(true);
tick();
at("but right after it", "contacts", 2);
stack.popAll(true);

enterTown();
openShop();
::Contacts.UI.callToTownScreen(town, 5);
tick(50);
at("not over a shop", "shop", 2);
stack.pop();
tick();
at("but once you're out of it", "contacts", 2);
stack.popAll(true);

enterTown();
::Contacts.UI.callToTownScreen(town, 5);
ts.Contacts_onContactsButtonPressed();
check("opening it yourself first lands on them", contacts.m.SelectedUID == 5);
contacts.onContactSelected(8);
tick(3);
check("and nobody pulls you away from someone else", contacts.m.SelectedUID == 8 && timers.len() == 0);
stack.popAll(true);

enterTown();
::Contacts.UI.callToTownScreen(town, 5);
stack.pop();
tick(3);
check("gone before they came: they don't follow", timers.len() == 0 && stack.m.Stack.len() == 0);

// ---------------------------------------------------------------- when things break
enterTown();
broken.Data = true;
ts.Contacts_onContactsButtonPressed();
at("if it can't open, you stay in the town", "main", 1);
broken.Data = false;
errors.clear();
ts.Contacts_onContactsButtonPressed();
contacts.m.IsTownChanged = true;
ts.getMainDialogModule().reload = function() { throw "another mod's error"; };
stack.pop();
at("if the town's page can't reload, it still comes back", "main", 1);
errors.clear();
ts.destroy();
check("destroyed with the town screen", ts.m.ContactsDialogModule == null);

foreach (e in errors)
	check("no errors logged: " + e, false);
print(fails == 0 ? "ALL PASS (town dialog)\n" : fails + " FAILED (town dialog)\n");
