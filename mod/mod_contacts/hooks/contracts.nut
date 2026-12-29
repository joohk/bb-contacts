// F4 hooks. Our code is guarded so a bug in the mod logs an error instead of breaking vanilla contracts.
::Contacts.HooksMod.hook("scripts/contracts/contract_manager", function(q) {
	// We load after Reforged, so this runs before Reforged's addContract wrapper (C1: patron set before RF_fakeStart).
	q.addContract = @(__original) function( _contract, _isNewContract = true )
	{
		if (_isNewContract)
			::Contacts.safeCall("assignPatron", @() ::Contacts.Contracts.assignPatron(_contract));
		return __original(_contract, _isNewContract);
	}

	q.setActiveContract = @(__original) function( _contract, _alreadyStarted = false )
	{
		::Contacts.safeCall("ensureSynced", @() ::Contacts.Manager.ensureSynced("contract accepted"));
		local ret = __original(_contract, _alreadyStarted);
		if (this.m.Active == _contract)
			::Contacts.safeCall("onAccepted", @() ::Contacts.Contracts.onAccepted(_contract));
		return ret;
	}

	q.finishActiveContract = @(__original) function( _isCancelled = false )
	{
		local active = this.m.Active;
		::Contacts.safeCall("ensureSynced", @() ::Contacts.Manager.ensureSynced("contract finished"));
		if (active != null)
			::Contacts.safeCall("onFinished", @() ::Contacts.Contracts.onFinished(active, _isCancelled));
		return __original(_isCancelled);
	}
});

// R4.6: intro tone follows Standing with the patron instead of faction relation.
::Contacts.HooksMod.hook("scripts/contracts/contract", function(q) {
	// F3: mark when a contract's own code runs, so relation changes from elsewhere aren't counted as its outcome.
	q.processInput = @(__original) function( _option )
	{
		::Contacts.Contracts.CallStack.push(this.getID());
		try
		{
			local ret = __original(_option);
			::Contacts.Contracts.CallStack.pop();
			return ret;
		}
		catch (e)
		{
			::Contacts.Contracts.CallStack.pop();
			throw e;
		}
	}

	q.update = @(__original) function()
	{
		::Contacts.Contracts.CallStack.push(this.getID());
		try
		{
			local ret = __original();
			::Contacts.Contracts.CallStack.pop();
			return ret;
		}
		catch (e)
		{
			::Contacts.Contracts.CallStack.pop();
			throw e;
		}
	}

	q.cancel = @(__original) function()
	{
		::Contacts.Contracts.CallStack.push(this.getID());
		try
		{
			local ret = __original();
			::Contacts.Contracts.CallStack.pop();
			return ret;
		}
		catch (e)
		{
			::Contacts.Contracts.CallStack.pop();
			throw e;
		}
	}

	// R10.4 / C3: add the patron's contact line under Reforged's "Offered by ..." (contract tooltips and town list).
	q.RF_getOfferedByText = @(__original) function()
	{
		local ret = __original();
		local box = { Extra = "" };
		local self = this;
		::Contacts.safeCall("RF_getOfferedByText", function() { box.Extra = ::Contacts.UI.getOfferedByExtra(self); });
		return ret + box.Extra;
	}

	q.importNobleIntro = @(__original) function()
	{
		local box = { Screens = null };
		local self = this;
		::Contacts.safeCall("importNobleIntro", function() { box.Screens = ::Contacts.Contracts.getIntroScreens(self, true); });
		if (box.Screens == null)
			return __original();
		this.m.Screens.extend(box.Screens);
	}

	q.importSettlementIntro = @(__original) function()
	{
		local box = { Screens = null };
		local self = this;
		::Contacts.safeCall("importSettlementIntro", function() { box.Screens = ::Contacts.Contracts.getIntroScreens(self, false); });
		if (box.Screens == null)
			return __original();
		this.m.Screens.extend(box.Screens);
	}
});

// "Ask for work": while a request runs, the contact's faction may offer a contract outside vanilla's pacing.
::Contacts.HooksMod.hookTree("scripts/factions/faction", function(q) {
	q.isReadyForContract = @(__original) function()
	{
		if (::Contacts.Contracts.ForceReady || __original())
			return true;
		local self = this;
		local box = { OK = false };
		::Contacts.safeCall("rank contracts", function() { box.OK = ::Contacts.Ranks.allowsSecondContract(self); });   // noble rank 2+
		return box.OK;
	}

	// Slice 2c: noble rank 3+ halves how fast good relations fade.
	q.normalizeRelation = @(__original) function()
	{
		// Sweep 3: a tree hook also wraps subclasses that only inherit this function, so it ran twice on a noble
		// house (decay a quarter, not half). The inner call goes straight to the original.
		if (::Contacts.Ranks.InDecayHook)
			return __original();
		local self = this;
		local box = { Mult = 1.0 };
		::Contacts.safeCall("rank decay", function() { box.Mult = ::Contacts.Ranks.decayMult(self); });
		if (box.Mult == 1.0)
			return __original();
		local old = this.m.RelationDecayPerDay;
		this.m.RelationDecayPerDay = old * box.Mult;
		::Contacts.Ranks.InDecayHook = true;
		try
		{
			__original();
		}
		catch (e)
		{
			::Contacts.Ranks.InDecayHook = false;
			this.m.RelationDecayPerDay = old;
			throw e;
		}
		::Contacts.Ranks.InDecayHook = false;
		this.m.RelationDecayPerDay = old;
	}
});

// Record the raw relation change each contract applies (leaf call, before settlement-size scaling), once per call.
::Contacts.HooksMod.hookTree("scripts/factions/faction", function(q) {
	q.addPlayerRelation = @(__original) function( _r, _reason = "" )
	{
		if (::Contacts.Contracts.InRelationHook)
			return __original(_r, _reason);
		// With Hardened, clicking to attack an ally only makes them an enemy until you confirm or call it off, and costs
		// nothing yet. The real loss comes when the fight starts, through here again with a smaller number.
		if (_reason == "Attacked them" && _r < 0 && -_r == this.getPlayerRelation() && ("Hardened" in ::getroottable())
			&& !(("HD_RelationAttackedThem" in ::Const.World.Assets) && _r == ::Const.World.Assets.HD_RelationAttackedThem))
		{
			::Contacts.Ranks.Clicked = this.getID();
			return __original(_r, _reason);
		}
		// Writ (slice 2a): attacking the house's enemies costs no lasting relation with them.
		local self = this;
		local box = { Skip = false };
		::Contacts.safeCall("writ shield", function() { box.Skip = ::Contacts.Writs.beforeRelation(self, _r, _reason); });
		if (box.Skip)
			return;
		// Ranks (slice 2c): attacking a house you serve costs every rank; noble rank 4 halves contract-failure losses.
		local rbox = { R = _r };
		::Contacts.safeCall("rank relation", function() { rbox.R = ::Contacts.Ranks.beforeRelation(self, _r, _reason); });
		_r = rbox.R;

		::Contacts.Contracts.InRelationHook = true;
		local self = this;
		::Contacts.safeCall("onRelation", @() ::Contacts.Contracts.onRelation(self, _r, _reason));
		::Contacts.safeCall("witness", @() ::Contacts.Witness.onRelation(self, _r, _reason));   // slice 2c, #11
		try
		{
			local ret = __original(_r, _reason);
			::Contacts.Contracts.InRelationHook = false;
			return ret;
		}
		catch (e)
		{
			::Contacts.Contracts.InRelationHook = false;
			throw e;
		}
	}
});

// Sweep 4: a delivery never names a contact the company hasn't met (see Contracts.fixRecipient).
::Contacts.HooksMod.hook("scripts/contracts/contracts/deliver_item_contract", function(q) {
	q.start = @(__original) function()
	{
		__original();
		local self = this;
		::Contacts.safeCall("delivery recipient", @() ::Contacts.Contracts.fixRecipient(self));
	}
});

// Sweep 5: "All is lost" in Drive Away Barbarians' revenge kills the employer with a bare roster removal, which skipped
// the death's bookkeeping, and a town extra (a drillmaster) was lost for good. Run it after vanilla's option, when the
// active contract is already finished, so nothing moves the contract to the heir first.
::Contacts.HooksMod.hook("scripts/contracts/contracts/drive_away_barbarians_contract", function(q) {
	q.createScreens = @(__original) function()
	{
		__original();
		local wrap = function( _orig )
		{
			return function()
			{
				local c = null;
				local town = "their town";
				try { c = ::Contacts.Manager.getContactByEntity(::Tactical.getEntityByID(this.Contract.m.EmployerID)); } catch (x) {}
				try { town = this.Contract.m.Home.getName(); } catch (x) {}
				local ret = _orig.call(this);
				if (c != null)
				{
					local uid = c.UID;
					local cause = "was killed when barbarians sacked " + town;
					::Contacts.safeCall("barbarian revenge death", @() ::Contacts.Life.onKilledByScript(uid, cause));
				}
				return ret;
			};
		};
		foreach (s in this.m.Screens)
			if (s.ID == "Revenge3")
				foreach (o in s.Options)
					o.getResult = wrap(o.getResult);
	}
});
