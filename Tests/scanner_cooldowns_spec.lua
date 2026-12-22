-- Scanner's own-character cooldown scan.
--
-- This is the only place a cooldown is MINTED — everyone else adopts what this
-- produces — so the rules here are load-bearing:
--   * every transmute shares one bucket, and a known-but-idle transmute is
--     seeded "Ready" (a past timestamp) rather than left absent;
--   * a value is stored as an ABSOLUTE server-time expiry;
--   * a fired GCD (remaining <= 0) must not clobber an existing Ready state;
--   * the UI refresh fires only when something actually changed, because a local
--     scan raises no sync signal to piggyback on and re-runs constantly while
--     the player crafts.

---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, S, gdb, data
local ME  = "Testchar-Testrealm"
local NOW = 1000000

-- Cooldowns the client reports as running: [spellId] = secondsRemaining.
local running = {}

-- Client uptime in seconds — what GetTime() reports.
local UPTIME = 5000

-- The (start, duration) pair the WoW API would return for a cooldown with
-- `remaining` seconds left: it STARTED in the past, at a GetTime() stamp.
local function cooldownPair(remaining)
	local start = UPTIME - 10
	return start, remaining + 10
end

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	S = env.loadModule("Scanner.lua").Scanner
end)

before_each(function()
	env.install()
	env.serverTime = NOW
	gdb = env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true } })
	env.setRecipeDB({})
	running = {}
	S.DS = nil

	-- GetTime is monotonic seconds since client start, and a cooldown's `start` is
	-- a GetTime() stamp from the PAST. That ordering matters: the addon treats
	-- start >= now as a post-2^32ms-rollover timestamp and takes a completely
	-- different branch, so a naive `start = 1, GetTime() = 0` stub silently tests
	-- the rollover path instead of the ordinary one.
	_G.GetTime = function() return UPTIME end
	_G.GetSpellCooldown = function(spellId)
		local remaining = running[spellId]
		if not remaining then return 0, 0 end
		return cooldownPair(remaining)
	end
	_G.IsSpellKnown = function() return false end
	_G.GetContainerNumSlots = function() return 0 end
	_G.GetContainerItemInfo = function() return nil end
	_G.C_Container = nil
	data = ns:GetCooldownData()
end)

local function anyTransmute()
	-- `next` rather than a one-iteration `for`: "any key from this set".
	return (next(data.transmutes))
end

local function plainCooldown()
	for spellId in pairs(data.cooldowns) do
		if not data.transmutes[spellId] then return spellId end
	end
end

describe("ScanCooldowns", function()
	it("stores an active cooldown as an absolute expiry", function()
		local spellId = plainCooldown()
		running[spellId] = 3600
		S:ScanCooldowns()
		assert.equal(NOW + 3600, gdb.cooldowns[ME][spellId])
	end)

	it("reads a cooldown that started before the client clock wrapped round", function()
		local spellId = plainCooldown()
		_G.GetSpellCooldown = function(id)
			if id ~= spellId then return 0, 0 end
			return (2 ^ 32) / 1000 - 100, 86400
		end
		S:ScanCooldowns()
		assert.equal(NOW + 86400 - 100 - UPTIME, gdb.cooldowns[ME][spellId])
	end)

	it("seeds a known idle cooldown as Ready", function()
		local spellId = plainCooldown()
		env.wow.knownSpells[spellId] = true   -- read through C_SpellBook
		S:ScanCooldowns()
		assert.equal(NOW - 1, gdb.cooldowns[ME][spellId])
	end)

	it("does not invent cooldowns for spells the character doesn't know", function()
		-- Say out loud that the bags hold no Salt Shaker. ScanCooldowns also
		-- scans that ITEM, and it is gated on ownership rather than on knowing a
		-- spell -- so with the count unstated this asserted an empty table only
		-- because the bare `GetItemCount` global happened to be absent. Now that
		-- the read goes through addon.Item.GetCount, the harness's C_Item answers
		-- and the branch runs, which is what the client would do. State the
		-- world instead of relying on a gap in it.
		env.itemAPI("GetItemCount", function() return 0 end)
		S:ScanCooldowns()
		assert.same({}, gdb.cooldowns[ME])
	end)

	it("leaves an existing Ready state alone when the GCD fires", function()
		local spellId = plainCooldown()
		gdb.cooldowns[ME] = { [spellId] = NOW - 5 }
		S:ScanCooldowns()
		assert.equal(NOW - 5, gdb.cooldowns[ME][spellId])
	end)

	it("ignores an implausible remaining time", function()
		local spellId = plainCooldown()
		running[spellId] = 60 * 60 * 24 * 400   -- over a year
		S:ScanCooldowns()
		assert.is_nil(gdb.cooldowns[ME][spellId])
	end)

	it("shares one expiry across every transmute the character knows", function()
		local active = anyTransmute()
		running[active] = 7200
		-- A second transmute known through the recipe database.
		local other
		for spellId in pairs(data.transmutes) do
			if spellId ~= active then other = spellId; break end
		end
		gdb.recipes[171] = { [1] = { spellId = other, crafters = { [ME] = "tag" } } }
		S:ScanCooldowns()
		assert.equal(NOW + 7200, gdb.cooldowns[ME][active])
		assert.equal(NOW + 7200, gdb.cooldowns[ME][other])
	end)

	it("seeds a known transmute as Ready when none is running", function()
		local known = anyTransmute()
		gdb.recipes[171] = { [1] = { spellId = known, crafters = { [ME] = "tag" } } }
		S:ScanCooldowns()
		assert.equal(NOW - 1, gdb.cooldowns[ME][known])
	end)

	it("shows the running transmute even before any trade-skill scan", function()
		-- IsSpellKnown returns false for transmutes on Classic Era, so the spell
		-- found on cooldown has to count as known by itself.
		local active = anyTransmute()
		running[active] = 100
		S:ScanCooldowns()
		assert.equal(NOW + 100, gdb.cooldowns[ME][active])
	end)

	it("stamps the scan time the hash layer reads", function()
		S:ScanCooldowns()
		assert.equal(NOW, gdb.lastScan[ME].cooldowns)
		assert.equal(NOW, gdb.syncTimes[ME])
	end)

	it("mints the leaf hash when a sync host is present", function()
		local spellId = plainCooldown()
		running[spellId] = 60
		S.DS = env.deltaSync()
		S:ScanCooldowns()
		S.DS = nil
		assert.is_true(gdb.hashes["cooldown:" .. ME] ~= nil)
		assert.is_true(gdb.hashes["guild:cooldowns"] ~= nil)
	end)

	it("fires a cooldowns-scoped refresh only when something changed", function()
		local fired = {}
		ns.RegisterCallback({}, "GUILD_DATA_UPDATED", function(_e, charKey, scopes)
			fired[#fired + 1] = { charKey = charKey, scopes = scopes }
		end)
		local spellId = plainCooldown()
		running[spellId] = 60
		S:ScanCooldowns()
		assert.equal(1, #fired)
		assert.is_true(fired[1].scopes.cooldowns)

		-- Re-scanning with identical state must not redraw.
		S:ScanCooldowns()
		assert.equal(1, #fired)
	end)

	-- Retail combat: the client hands cooldowns back as secret values, which the
	-- Compat shim turns into nil plus a restricted flag (player report,
	-- 2026-11-07, "attempt to compare local 'start' (a secret number value").
	local function restrictCooldowns(which)
		local real = ns.Spell.GetCooldown
		ns.Spell.GetCooldown = function(spellId)
			if which(spellId) then return nil, nil, nil, nil, true end
			return real(spellId)
		end
		---@diagnostic disable-next-line: undefined-global -- busted's finally
		finally(function() ns.Spell.GetCooldown = real end)
	end

	it("keeps every stored cooldown when the reads are restricted", function()
		local spellId, transmute = plainCooldown(), anyTransmute()
		env.wow.knownSpells[spellId] = true
		gdb.recipes[171] = { [1] = { spellId = transmute, crafters = { [ME] = "tag" } } }
		gdb.cooldowns[ME] = { [spellId] = NOW + 900, [transmute] = NOW + 1800 }
		restrictCooldowns(function() return true end)
		S:ScanCooldowns()
		assert.equal(NOW + 900, gdb.cooldowns[ME][spellId])
		assert.equal(NOW + 1800, gdb.cooldowns[ME][transmute])
	end)

	it("leaves a restricted plain cooldown alone and still stores the rest", function()
		local spellId = plainCooldown()
		env.wow.knownSpells[spellId] = true
		gdb.cooldowns[ME] = { [spellId] = NOW + 900 }
		local active = anyTransmute()
		running[active] = 7200
		restrictCooldowns(function(id) return id == spellId end)
		S:ScanCooldowns()
		assert.equal(NOW + 900, gdb.cooldowns[ME][spellId])
		assert.equal(NOW + 7200, gdb.cooldowns[ME][active])
	end)

	it("copes with no database at all", function()
		local saved = ns.guildDb
		ns.guildDb = { global = nil }
		local ok, err = pcall(function() S:ScanCooldowns() end)
		ns.guildDb = saved          -- restore BEFORE asserting, so a failure here
		assert.is_true(ok, tostring(err))   -- cannot leak into every later test
	end)
end)

describe("ScanSaltShaker", function()
	local SHAKER = 15846

	-- The second tier is `addon.Item.GetCooldown` (findings 29/31), which
	-- prefers C_Item.GetItemCooldown and falls back to the bare name -- so a
	-- stub of the bare name ALONE would be ignored in favour of whatever
	-- C_Item holds. env.itemAPI writes both spellings.
	before_each(function()
		_G.C_Container = nil
		env.itemAPI("GetItemCooldown", function() return 0, 0 end)
		env.itemAPI("GetItemCount", function() return 0 end)
	end)

	it("records the item's cooldown as an absolute expiry", function()
		env.itemAPI("GetItemCooldown", function() return cooldownPair(3600) end)
		local stored = {}
		S:ScanSaltShaker(stored, NOW, SHAKER)
		assert.equal(NOW + 3600, stored[SHAKER])
	end)

	it("prefers the container API where the client has it", function()
		_G.C_Container = { GetItemCooldown = function() return cooldownPair(1800) end }
		env.itemAPI("GetItemCooldown", function() return cooldownPair(9999) end)
		local stored = {}
		S:ScanSaltShaker(stored, NOW, SHAKER)
		assert.equal(NOW + 1800, stored[SHAKER])
	end)

	it("falls back to the item API when the container one answers nothing", function()
		-- Some Classic Era builds ship one but not the other; falling back on the
		-- RESULT (not just existence) is what covers both failure modes.
		_G.C_Container = { GetItemCooldown = function() return 0, 0 end }
		env.itemAPI("GetItemCooldown", function() return cooldownPair(600) end)
		local stored = {}
		S:ScanSaltShaker(stored, NOW, SHAKER)
		assert.equal(NOW + 600, stored[SHAKER])
	end)

	it("reaches C_Item.GetItemCooldown with the bare fallback ABSENT (finding 31)", function()
		-- The CVar-off client: no C_Container copy, no bare global, only C_Item.
		-- The old two-tier ladder never called this spelling and seeded Ready.
		_G.C_Container = nil
		_G.GetItemCooldown = nil
		_G.C_Item.GetItemCooldown = function() return cooldownPair(900) end
		local stored = {}
		S:ScanSaltShaker(stored, NOW, SHAKER)
		assert.equal(NOW + 900, stored[SHAKER])
	end)

	it("seeds Ready, not an error, when no spelling of the API exists", function()
		_G.C_Container = nil
		_G.GetItemCooldown = nil
		_G.C_Item.GetItemCooldown = nil
		env.itemAPI("GetItemCount", function() return 1 end)
		local stored = {}
		S:ScanSaltShaker(stored, NOW, SHAKER)
		assert.equal(NOW - 1, stored[SHAKER])
	end)

	it("seeds Ready when the item is owned but off cooldown", function()
		env.itemAPI("GetItemCount", function() return 1 end)
		local stored = {}
		S:ScanSaltShaker(stored, NOW, SHAKER)
		assert.equal(NOW - 1, stored[SHAKER])
	end)

	it("records nothing when the item isn't owned", function()
		local stored = {}
		S:ScanSaltShaker(stored, NOW, SHAKER)
		assert.same({}, stored)
	end)

	it("does nothing without an item id", function()
		local stored = {}
		S:ScanSaltShaker(stored, NOW, nil)
		assert.same({}, stored)
	end)
end)

describe("OnBagCooldownEvent", function()
	local SHAKER = 15846
	local shakerRemaining, owned, broadcasts, fired
	local realBroadcast, realVanilla
	local listener = {}

	before_each(function()
		_G.C_Container = nil
		shakerRemaining, owned, broadcasts, fired = nil, 1, 0, {}
		env.itemAPI("GetItemCount", function() return owned end)
		env.itemAPI("GetItemCooldown", function()
			if not shakerRemaining then return 0, 0 end
			return cooldownPair(shakerRemaining)
		end)
		realBroadcast, realVanilla = S.ScheduleBroadcast, ns.isVanilla
		S.ScheduleBroadcast = function() broadcasts = broadcasts + 1 end
		ns.isVanilla = true
		S._saltRescanPending = nil
		ns.RegisterCallback(listener, "GUILD_DATA_UPDATED", function(_, charKey, scopes)
			fired[#fired + 1] = { charKey = charKey, scopes = scopes }
		end)
	end)

	after_each(function()
		ns.UnregisterCallback(listener, "GUILD_DATA_UPDATED")
		S.ScheduleBroadcast, ns.isVanilla = realBroadcast, realVanilla
		S._saltRescanPending = nil
		S.DS = nil
	end)

	it("knows the salt shaker by its item id", function()
		assert.equal(SHAKER, data.saltShakerItem)
	end)

	it("does nothing outside Classic Era", function()
		ns.isVanilla = false
		shakerRemaining = 3600
		S:OnBagCooldownEvent()
		assert.is_nil(gdb.cooldowns[ME])
		assert.equal(0, broadcasts)
	end)

	it("does nothing for a character without a salt shaker", function()
		owned = 0
		shakerRemaining = 3600
		S:OnBagCooldownEvent()
		assert.is_nil(gdb.cooldowns[ME] and gdb.cooldowns[ME][SHAKER])
		assert.equal(0, broadcasts)
	end)

	it("records a running cooldown and broadcasts it, with no second look", function()
		shakerRemaining = 3600
		S:OnBagCooldownEvent()
		assert.equal(NOW + 3600, gdb.cooldowns[ME][SHAKER])
		assert.equal(1, broadcasts)
		assert.is_falsy(S._saltRescanPending)
	end)

	it("looks again a second later when the cooldown was not readable yet, and commits it", function()
		S.DS = env.deltaSync()
		S:OnBagCooldownEvent()
		assert.equal(NOW - 1, gdb.cooldowns[ME][SHAKER])
		assert.is_true(S._saltRescanPending)
		local before = broadcasts
		shakerRemaining = 3600
		env.wow.flushTimers()
		assert.equal(NOW + 3600, gdb.cooldowns[ME][SHAKER])
		assert.is_false(S._saltRescanPending)
		assert.equal(before + 1, broadcasts)
		assert.is_table(gdb.hashes["cooldown:" .. ME])
		assert.equal(ME, fired[#fired].charKey)
		assert.same({ cooldowns = true }, fired[#fired].scopes)
	end)

	it("says nothing after the second look when the shaker is still ready", function()
		S:OnBagCooldownEvent()
		local before, firedBefore = broadcasts, #fired
		env.wow.flushTimers()
		assert.equal(before, broadcasts)
		assert.equal(firedBefore, #fired)
		assert.equal(NOW - 1, gdb.cooldowns[ME][SHAKER])
	end)

	it("schedules one second look for a burst of bag cooldown events", function()
		local scans = 0
		local realScan = S.ScanSaltShaker
		S.ScanSaltShaker = function(self, ...)
			scans = scans + 1
			return realScan(self, ...)
		end
		S:OnBagCooldownEvent()
		S:OnBagCooldownEvent()
		S:OnBagCooldownEvent()
		local fromEvents = scans
		env.wow.flushTimers()
		S.ScanSaltShaker = realScan
		assert.equal(fromEvents + 1, scans)
	end)
end)

describe("BackfillReagentItemIds", function()
	it("resolves a missing item id from the reagent's link", function()
		gdb.recipes[171] = { [2330] = { reagents = {
			{ name = "Peacebloom", itemLink = "|cffffffff|Hitem:2447|h[Peacebloom]|h|r" },
		} } }
		env.itemAPI("GetItemInfoInstant", function() return nil end)
		S:BackfillReagentItemIds()
		assert.equal(2447, gdb.recipes[171][2330].reagents[1].itemId)
	end)

	it("falls back to a name lookup", function()
		gdb.recipes[171] = { [2330] = { reagents = { { name = "Peacebloom" } } } }
		env.itemAPI("GetItemInfoInstant", function(name) return name == "Peacebloom" and 2447 or nil end)
		S:BackfillReagentItemIds()
		assert.equal(2447, gdb.recipes[171][2330].reagents[1].itemId)
	end)

	it("counts a reagent it could not resolve, and says so", function()
		gdb.recipes[171] = { [2330] = { reagents = { { name = "Nothing Known" }, { name = "Peacebloom" } } } }
		env.itemAPI("GetItemInfoInstant", function(name) return name == "Peacebloom" and 2447 or nil end)
		env.itemAPI("GetItemInfo", function() return nil end)
		local said = {}
		local realPrint = ns.Print
		ns.Print = function(_, msg) said[#said + 1] = msg end
		S:BackfillReagentItemIds()
		ns.Print = realPrint
		assert.is_nil(gdb.recipes[171][2330].reagents[1].itemId)
		assert.equal(2447, gdb.recipes[171][2330].reagents[2].itemId)
		assert.same({ "Backfill: checked=2 fixed=1 missed=1" }, said)
	end)

	it("says so when there is no guild database to heal", function()
		local said = {}
		local realPrint, realGetGuildDb = ns.Print, ns.GetGuildDb
		ns.Print = function(_, msg) said[#said + 1] = msg end
		ns.GetGuildDb = function() return nil end
		S:BackfillReagentItemIds()
		ns.Print, ns.GetGuildDb = realPrint, realGetGuildDb
		assert.equal(1, #said)
		assert.is_truthy(said[1]:find("no guild DB available", 1, true))
	end)

	it("leaves an already-resolved reagent alone", function()
		gdb.recipes[171] = { [2330] = { reagents = { { name = "x", itemId = 99 } } } }
		env.itemAPI("GetItemInfoInstant", function() return 2447 end)
		S:BackfillReagentItemIds()
		assert.equal(99, gdb.recipes[171][2330].reagents[1].itemId)
	end)

	it("does nothing without the instant lookup API", function()
		-- NEITHER spelling: this drives "the client has no instant lookup at
		-- all", which is what the test is named for. Nilling only the bare
		-- global left C_Item.GetItemInfoInstant answering and tested nothing.
		env.itemAPI("GetItemInfoInstant", nil)
		local ok, err = pcall(function() S:BackfillReagentItemIds() end)
		assert.is_true(ok, tostring(err))
	end)

	it("still runs with the bare fallback ABSENT and C_Item present (finding 30)", function()
		-- The CVar-off client. The old guard tested the bare alias alone and
		-- aborted the whole pass with "GetItemInfoInstant unavailable" -- false
		-- on the client printing it, since C_Item's copy was there all along.
		gdb.recipes[171] = { [2330] = { reagents = { { name = "Peacebloom" } } } }
		env.itemAPI("GetItemInfoInstant", nil)
		env.itemAPI("GetItemInfo", nil)
		_G.C_Item.GetItemInfoInstant = function(name) return name == "Peacebloom" and 2447 or nil end
		S:BackfillReagentItemIds()
		assert.equal(2447, gdb.recipes[171][2330].reagents[1].itemId)
	end)

	it("takes the cache-loading name lookup with the bare GetItemInfo ABSENT (finding 30)", function()
		gdb.recipes[171] = { [2330] = { reagents = { { name = "Peacebloom" } } } }
		env.itemAPI("GetItemInfoInstant", function() return nil end)
		env.itemAPI("GetItemInfo", nil)
		_G.C_Item.GetItemInfo = function() return "Peacebloom", "|cffffffff|Hitem:2447|h[Peacebloom]|h|r" end
		S:BackfillReagentItemIds()
		local rg = gdb.recipes[171][2330].reagents[1]
		assert.equal(2447, rg.itemId)
		assert.is_string(rg.itemLink)
	end)
end)

describe("_ProfSuffix", function()
	it("names a profession for the sync log", function()
		assert.is_true(S:_ProfSuffix(171):find("Alchemy", 1, true) ~= nil)
	end)

	it("says nothing for an id it cannot name", function()
		assert.equal("", S:_ProfSuffix(999999))
	end)
end)

describe("ScanSaltShaker expiry jitter", function()
	local function scanWith(held, duration)
		local stored = { [15846] = held }
		_G.C_Container = _G.C_Container or {}
		_G.C_Container.GetItemCooldown = function() return GetTime(), duration end
		S:ScanSaltShaker(stored, NOW, 15846)
		return stored[15846]
	end

	it("keeps the stored expiry when a rescan lands a second either side", function()
		assert.equal(NOW + 1001, scanWith(NOW + 1001, 1000))
		assert.equal(NOW + 999, scanWith(NOW + 999, 1000))
	end)

	it("takes a genuinely new expiry", function()
		assert.equal(NOW + 1000, scanWith(NOW + 500, 1000))
	end)
end)
