// Bug sweep 2: the mod's state goes into the save as a few packed text chunks instead of MSU flag serialization.
// MSU spends two World.Flags entries per write (about 8 per stored value): a fresh world already took ~28,700 of
// vanilla's 65,535 (the count is a U16 in tag_collection.onSerialize), and it grows with play. Past the limit a
// save writes fine but can't be loaded. Packed, the whole state is a handful of flags.
//
// Format, one character of type then the value: n (null), t / f (bool), i<int>; , d<float>; , s<len>:<bytes>,
// a<n>:<items>, T<n>:<key><value>... Strings are length-prefixed, so any text is stored as it is.
::Contacts.Pack <- {
	ChunkSize = 4000,           // characters per flag (kept moderate: the engine's string length prefix is unknown)
	Prefix = "Contacts.Pack.",

	function encode( _v )
	{
		local parts = [];
		this.enc(_v, parts);
		return this.joinAll(parts);
	}

	function enc( _v, _out )
	{
		local t = typeof _v;
		if (t == "null")
			_out.push("n");
		else if (t == "bool")
			_out.push(_v ? "t" : "f");
		else if (t == "integer")
			_out.push("i" + _v + ";");
		else if (t == "float")
			_out.push("d" + format("%.6f", (_v != _v || _v > 3.0e38 || _v < -3.0e38) ? 0.0 : _v) + ";");   // sweep 3: inf/nan wouldn't read back
		else if (t == "string")
			_out.push("s" + _v.len() + ":" + _v);
		else if (t == "array")
		{
			_out.push("a" + _v.len() + ":");
			foreach (x in _v)
				this.enc(x, _out);
		}
		else if (t == "table")
		{
			local n = 0;
			foreach (k, x in _v)
				n++;
			_out.push("T" + n + ":");
			foreach (k, x in _v)
			{
				this.enc(k, _out);
				this.enc(x, _out);
			}
		}
		else
			throw "Pack: can't store a " + t;
	}

	// Pairwise joins: concatenating in one loop would copy the growing string every time.
	function joinAll( _parts )
	{
		local p = _parts;
		while (p.len() > 1)
		{
			local next = [];
			for (local i = 0; i < p.len(); i += 2)
				next.push(i + 1 < p.len() ? p[i] + p[i + 1] : p[i]);
			p = next;
		}
		return p.len() == 0 ? "" : p[0];
	}

	function decode( _s )
	{
		local st = { S = _s, I = 0 };
		local v = this.dec(st);
		if (st.I != _s.len())
			throw "Pack: trailing data at " + st.I;
		return v;
	}

	function number( _st, _end )
	{
		local j = _st.S.find(_end, _st.I);
		if (j == null)
			throw "Pack: unterminated number at " + _st.I;
		local text = _st.S.slice(_st.I, j);
		_st.I = j + 1;
		return text;
	}

	function dec( _st )
	{
		if (_st.I >= _st.S.len())
			throw "Pack: data ends early";
		local c = _st.S.slice(_st.I, _st.I + 1);
		_st.I++;
		if (c == "n")
			return null;
		if (c == "t")
			return true;
		if (c == "f")
			return false;
		if (c == "i")
			return this.number(_st, ";").tointeger();
		if (c == "d")
		{
			local text = this.number(_st, ";");
			try { return text.tofloat(); } catch (e) { return 0.0; }   // a non-finite value from an older save
		}
		if (c == "s")
		{
			local n = this.number(_st, ":").tointeger();
			local v = _st.S.slice(_st.I, _st.I + n);
			_st.I += n;
			return v;
		}
		if (c == "a")
		{
			local n = this.number(_st, ":").tointeger();
			local a = [];
			for (local k = 0; k < n; k++)
				a.push(this.dec(_st));
			return a;
		}
		if (c == "T")
		{
			local n = this.number(_st, ":").tointeger();
			local t = {};
			for (local k = 0; k < n; k++)
			{
				local key = this.dec(_st);
				t[key] <- this.dec(_st);
			}
			return t;
		}
		throw "Pack: unknown type '" + c + "' at " + (_st.I - 1);
	}

	// ---------------------------------------------------------------- flags
	function countKey( _id ) { return this.Prefix + _id + ".n"; }
	function chunkKey( _id, _i ) { return this.Prefix + _id + "." + _i; }

	function save( _id, _v, _flags = null )
	{
		local flags = _flags == null ? ::World.Flags : _flags;
		local s = this.encode(_v);   // first: a failure leaves the flags as they were (sweep 3)
		this.clear(_id, flags);
		// Cuts never fall inside a multi-byte character, in case the engine's string writer isn't byte-transparent.
		local n = 0;
		local at = 0;
		while (at < s.len())
		{
			local end = ::Math.min(s.len(), at + this.ChunkSize);
			while (end < s.len() && end > at + 1 && (s[end] & 0xC0) == 0x80)
				end--;
			flags.set(this.chunkKey(_id, n), s.slice(at, end));
			n++;
			at = end;
		}
		flags.set(this.countKey(_id), n);
		return s.len();
	}

	function has( _id, _flags = null )
	{
		local flags = _flags == null ? ::World.Flags : _flags;
		return flags.has(this.countKey(_id));
	}

	// The stored value, or _default when the save has none. The flags are removed once read (as MSU does).
	function load( _id, _default = null, _flags = null )
	{
		local flags = _flags == null ? ::World.Flags : _flags;
		if (!flags.has(this.countKey(_id)))
			return _default;
		local n = flags.get(this.countKey(_id));
		local parts = [];
		for (local i = 0; i < n; i++)
			parts.push(flags.get(this.chunkKey(_id, i)));
		// Decoded before the flags go: if it fails, they stay in the save for a fixed version to read (sweep 3:
		// a failure lost the whole state).
		local v = this.decode(this.joinAll(parts));
		this.clear(_id, flags);
		return v;
	}

	function clear( _id, _flags = null )
	{
		local flags = _flags == null ? ::World.Flags : _flags;
		if (!flags.has(this.countKey(_id)))
			return;
		local n = flags.get(this.countKey(_id));
		for (local i = 0; i < n; i++)
			flags.remove(this.chunkKey(_id, i));
		flags.remove(this.countKey(_id));
	}
};
