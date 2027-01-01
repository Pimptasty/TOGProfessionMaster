---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env  = require("env_togpm")
local libs = require("env.libs")

local SV_DIR = "C:/Program Files (x86)/World of Warcraft/_classic_era_/WTF/Account/IANPLAMONDON/SavedVariables/"
local function svPath()
	local override = os.getenv("TOGPM_SV")
	if override then return override end
	local new = SV_DIR .. "UltimateProfessionMaster.lua"
	local f = io.open(new, "r")
	if f then f:close(); return new end
	return SV_DIR .. "TOGProfessionMaster.lua"
end
local SV_PATH = svPath()

local GUILD, FACTION = "The Old Gods", "Horde"

local BUILD_BUDGET_MS      = 250
local ALT_GATE_BUDGET_US   = 50

local BEST_OF = 5
local function bestMs(fn)
	return (env.wow.bestTime(fn, BEST_OF)) * 1000
end

local function deepCopy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = deepCopy(x) end
	return out
end

local ns, B, gdb, sv
local stats = {}

local VANILLA_PROFS = { "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering",
                        "Firstaid", "Fishing", "Leatherworking", "Mining", "Tailoring" }

local function loadSavedVariables(path)
	local chunk = loadfile(path)
	if not chunk then return nil end
	local sandbox = {}
	setfenv(chunk, sandbox)
	chunk()
	local db = sandbox.UPM_GuildDB or sandbox.TOGPM_GuildDB
	return db and db.global
end

local function loadRecipeDB()
	if not libs.available("LibProfessionDB-1.0") then return nil end
	libs.load("LibProfessionDB-1.0")
	for _, prof in ipairs(VANILLA_PROFS) do
		for _, dir in ipairs({ "_core", "enUS" }) do
			local chunk = loadfile(libs.pathOf("LibProfessionDB-1.0", "Data/Vanilla/" .. dir .. "/" .. prof .. ".lua"))
			if chunk then chunk("ProfessionDB", {}) end
		end
	end
	local lib = LibStub("LibProfessionDB-1.0", true)
	if not lib then return nil end
	local db = {}
	for _, profId in ipairs(lib:GetProfessions()) do db[profId] = lib:GetRecipes(profId) end
	return db
end

local function ms(seconds) return seconds * 1000 end

local function count(t)
	local n = 0
	for _ in pairs(t or {}) do n = n + 1 end
	return n
end

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
	env.loadModule("Modules/SyncLog.lua")
	env.loadModule("Modules/Price.lua")
	env.loadModule("Modules/ReagentWatch.lua")
	env.loadModule("Modules/AHScanner.lua")
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
	env.loadModule("Modules/Crafting/CraftQueue.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("GUI/MainWindow.lua")
	B = env.loadModule("GUI/BrowserTab.lua").BrowserTab
	env.loadModule("GUI/CooldownsTab.lua")
	env.loadModule("GUI/MissingRecipesTab.lua")
	env.loadModule("GUI/GuildTab.lua")
	env.loadModule("GUI/AHProfitTab.lua")
	env.loadModule("GUI/ReagentTracker.lua")
end)

before_each(function()
	sv = loadSavedVariables(SV_PATH)
	if not sv then return end
	env.install()
	env.installFrames()
	env.guildName, env.faction = GUILD, FACTION
	gdb = env.resetDb()
	ns.Print = function() end

	for k, v in pairs(sv) do gdb[k] = v end

	local members = {}
	for charKey in pairs(sv.lastScan or {}) do
		members[#members + 1] = { name = charKey, isOnline = false }
	end
	env.roster(members)

	local db = loadRecipeDB()
	env.setRecipeDB(db)
	for _, recipes in pairs(db or {}) do
		for spellId in pairs(recipes) do env.spellsExist(spellId) end
	end
	env.itemAPI("GetItemInfo", function() return nil end)
	env.itemAPI("GetItemIcon", function() return nil end)
	_G.GetSpellTexture = function(_spell) return nil end
end)

describe("the real database, described", function()
	it("is the reporter's scale, so the numbers below mean something", function()
		if not sv then return pending("SavedVariables not found at " .. SV_PATH) end
		local pairsN, uniqueCrafters, recipesN = 0, {}, 0
		for _, prof in pairs(gdb.recipes or {}) do
			for _, rd in pairs(prof) do
				recipesN = recipesN + 1
				for ck in pairs(rd.crafters or {}) do
					pairsN = pairsN + 1
					uniqueCrafters[ck] = true
				end
			end
		end
		local altEntries = 0
		for _, arr in pairs(gdb.altGroups or {}) do altEntries = altEntries + #arr end
		local claimEntries = 0
		for _, arr in pairs(gdb.altClaims or {}) do claimEntries = claimEntries + #arr end
		stats.recipes, stats.pairs, stats.crafters = recipesN, pairsN, count(uniqueCrafters)
		stats.altKeys, stats.altEntries, stats.claimEntries = count(gdb.altGroups), altEntries, claimEntries
		stats.roster = count(sv.lastScan)
		io.write(("  [openperf] recipes with crafters %d | recipe-crafter pairs %d | unique crafters %d | roster %d\n")
			:format(recipesN, pairsN, stats.crafters, stats.roster))
		io.write(("  [openperf] altGroups: %d keys, %d entries serialized | altClaims: %d keys, %d entries (the source)\n")
			:format(stats.altKeys, altEntries, count(gdb.altClaims), claimEntries))
		assert.is_true(pairsN > 10000, "expected a large guild; got " .. pairsN .. " pairs")
	end)
end)

describe("the synchronous open path", function()
	it("BuildFullList(0, 'guild') -- what a cache miss on open costs the player", function()
		if not sv then return pending("SavedVariables not found at " .. SV_PATH) end
		local list
		local elapsed = bestMs(function() list = B._BuildFullList(0, "guild", { showAll = false }) end)
		stats.buildMs, stats.rows = elapsed, #list
		io.write(("  [openperf] BuildFullList(All) synchronous: %.0f ms for %d rows (budget %d ms)\n")
			:format(elapsed, #list, BUILD_BUDGET_MS))
		assert.is_true(#list > 500, "the build produced almost nothing; the fixture is wrong, not fast")
		assert.is_true(elapsed <= BUILD_BUDGET_MS,
			("synchronous All-professions build took %.0f ms; budget is %d ms"):format(elapsed, BUILD_BUDGET_MS))
	end)

	it("the warm rebuilds every profession on top of All -- the total the 4 ms/frame budget has to absorb", function()
		if not sv then return pending("SavedVariables not found at " .. SV_PATH) end
		local t0 = os.clock()
		local rows = 0
		for profId in pairs(gdb.recipes or {}) do
			rows = rows + #B._BuildFullList(profId, "guild", { showAll = false })
		end
		local perProf = ms(os.clock() - t0)
		local total = perProf + (stats.buildMs or 0)
		io.write(("  [openperf] per-profession builds: %.0f ms (%d rows); whole warm ~%.0f ms CPU, "
			.. "~%.1f s wall at 4 ms/frame\n"):format(perProf, rows, total, total * (16.7 / 4) / 1000))
		assert.is_true(perProf > 0)
	end)
end)

describe("each tab drawn cold on the real database", function()
	local TAB_BUDGET_MS = 250
	local function timeDraw(tab, prep)
		return bestMs(function()
			if prep then prep() end
			env.drawTab(tab)
		end)
	end

	local tabs = {
		{ "Professions (Browser)", "BrowserTab",        function() B._listCache = {} end },
		{ "Cooldowns",             "CooldownsTab" },
		{ "Missing Recipes",       "MissingRecipesTab" },
		{ "Guild",                 "GuildTab" },
		{ "Profit Planner",        "AHProfitTab" },
	}
	for _, spec in ipairs(tabs) do
		local label, field, prep = spec[1], spec[2], spec[3]
		it(label .. " draws inside the budget", function()
			if not sv then return pending("SavedVariables not found at " .. SV_PATH) end
			local elapsed = timeDraw(ns[field], prep)
			io.write(("  [openperf] %s Draw (cold): %.0f ms (budget %d ms)\n"):format(label, elapsed, TAB_BUDGET_MS))
			assert.is_true(elapsed <= TAB_BUDGET_MS,
				("%s cold draw took %.0f ms; budget %d ms"):format(label, elapsed, TAB_BUDGET_MS))
		end)
	end
end)

describe("the alt-group visibility gate", function()
	it("IsAltOfInRosterCharacter walks the WHOLE altGroups table per call", function()
		if not sv then return pending("SavedVariables not found at " .. SV_PATH) end
		local GC = ns.Scanner.GuildRoster
		local probes = {}
		for _, prof in pairs(gdb.recipes or {}) do
			for _, rd in pairs(prof) do
				for ck in pairs(rd.crafters or {}) do
					if not probes[ck] and not GC:IsInGuild(ck) then probes[ck] = true end
				end
			end
		end
		local n = count(probes)
		local hits
		local elapsed = bestMs(function()
			hits = 0
			for ck in pairs(probes) do
				if ns:IsAltOfInRosterCharacter(ck) then hits = hits + 1 end
			end
		end)
		local perCallUs = n > 0 and (elapsed * 1000 / n) or 0
		io.write(("  [openperf] alt gate: %d not-in-roster crafters, %d kept as alts, %.0f ms total, "
			.. "%.1f us/call (budget %d us)\n"):format(n, hits, elapsed, perCallUs, ALT_GATE_BUDGET_US))
		assert.is_true(n > 0, "no crafter was outside the roster; the roster fixture is wrong")
		assert.is_true(perCallUs <= ALT_GATE_BUDGET_US,
			("%.1f us per IsAltOfInRosterCharacter call; budget %d us"):format(perCallUs, ALT_GATE_BUDGET_US))
	end)
end)

describe("the login path on the real database", function()
	local STAGE_BUDGET_MS = 100

	it("REPORT + budget: every synchronous login stage, in order", function()
		if not sv then return pending("SavedVariables not found at " .. SV_PATH) end
		local S  = ns.Scanner
		local real = env.deltaSync()
		local DS = {
			BroadcastItemHashes = function() return true, 0 end,
			BroadcastData       = function() return true, 0 end,
			p2p = { OnItemCompleted = function() end },
			ComputeHash           = function(_, t) return real:ComputeHash(t) end,
			ComputeStructuredHash = function(_, t) return real:ComputeStructuredHash(t) end,
		}
		S.DS = DS
		S._lastBroadcastHashes, S._lastBroadcastAt = nil, 0
		local stages = {
			{ "OnInitialize: MigrateGuildDb",          function() ns:MigrateGuildDb() end },
			{ "OnInitialize: RemapItemKeysToSpellIds", function() ns:RemapItemKeysToSpellIds() end },
			{ "OnInitialize: RemoveBogusCooldowns",    function() ns:RemoveBogusCooldowns() end },
			{ "Scanner:Init: RebuildAltGroups",        function() S:RebuildAltGroups(gdb) end },
			{ "PEW: HashManager:RebuildOnFirstLoad",   function() ns.HashManager:RebuildOnFirstLoad(DS, gdb) end,
			  fresh = { "hashes", "lastScan" } },
			{ "PEW: ScrubObsoleteRecipeNames",         function() S:ScrubObsoleteRecipeNames() end },
			{ "+2s: ScanCooldowns",                    function() S:ScanCooldowns() end },
			{ "+2s: ScanGatheringProfessions",         function() S:ScanGatheringProfessions() end },
			{ "+2s: BroadcastHashes (payload build)",  function() S:BroadcastHashes() end },
			{ "+3s: BackfillReagentItemIds",           function()
				_G.GetItemInfoInstant = function() return nil end
				S:BackfillReagentItemIds()
				_G.GetItemInfoInstant = nil
			end },
			{ "+4s: BackfillBogusRecipeNames",         function() S:BackfillBogusRecipeNames() end },
			{ "on request: BuildFullGuildPayload",     function() S:BuildFullGuildPayload() end },
		}
		local total, worst, worstMs = 0, nil, 0
		for _, stage in ipairs(stages) do
			local label, fn = stage[1], stage[2]
			local elapsed
			if stage.fresh then
				local saved = {}
				for _, f in ipairs(stage.fresh) do saved[f] = gdb[f] end
				elapsed = math.huge
				for _ = 1, BEST_OF do
					for _, f in ipairs(stage.fresh) do gdb[f] = deepCopy(saved[f]) end
					local t0 = os.clock()
					fn()
					elapsed = math.min(elapsed, ms(os.clock() - t0))
				end
			else
				local t0 = os.clock()
				fn()
				elapsed = ms(os.clock() - t0)
			end
			total = total + elapsed
			if elapsed > worstMs then worst, worstMs = label, elapsed end
			io.write(("  [openperf] login %-40s %6.0f ms\n"):format(label, elapsed))
		end
		io.write(("  [openperf] login stages total: %.0f ms of Lua; worst: %s at %.0f ms (budget %d ms per stage)\n")
			:format(total, tostring(worst), worstMs, STAGE_BUDGET_MS))
		assert.is_true(worstMs <= STAGE_BUDGET_MS,
			("login stage '%s' took %.0f ms; budget %d ms"):format(tostring(worst), worstMs, STAGE_BUDGET_MS))
	end)

	it("REPORT + budget: the wire cost of each crafters leaf, serialized and deserialized", function()
		if not sv then return pending("SavedVariables not found at " .. SV_PATH) end
		local S    = ns.Scanner
		local real = env.deltaSync()
		S.DS = real
		local WIRE_BUDGET_MS = 100
		local worst, worstMs, worstBytes, worstWire = nil, 0, 0, nil
		for profId in pairs(gdb.recipes or {}) do
			local key = "crafters:" .. profId
			local t0 = os.clock()
			local payload = S:BuildLeafPayload(key)
			local buildMs = ms(os.clock() - t0)
			if payload then
				t0 = os.clock()
				local wire = real:SerializeWithChecksum(payload)
				local serMs = ms(os.clock() - t0)
				t0 = os.clock()
				local ok = real:DeserializeWithChecksum(wire)
				local deserMs = ms(os.clock() - t0)
				assert.is_true(ok, "round trip failed for " .. key)
				local pairsN = 0
				for _, set in pairs(payload.leaves[key].data or {}) do pairsN = pairsN + count(set) end
				io.write(("  [openperf] wire %-16s %6d pairs %8d bytes  build %4.0f ms  serialize+checksum %4.0f ms  "
					.. "checksum+deserialize %4.0f ms\n"):format(key, pairsN, #wire, buildMs, serMs, deserMs))
				if deserMs > worstMs then worst, worstMs, worstBytes, worstWire = key, deserMs, #wire, wire end
			end
		end
		assert.is_truthy(worst, "no crafters leaf was built; the fixture is wrong")
		worstMs = bestMs(function() real:DeserializeWithChecksum(worstWire) end)
		io.write(("  [openperf] wire worst receive: %s at %.0f ms for %d bytes (budget %d ms)\n")
			:format(tostring(worst), worstMs, worstBytes, WIRE_BUDGET_MS))
		assert.is_true(worstMs <= WIRE_BUDGET_MS,
			("receiving %s costs %.0f ms of Lua; budget %d ms"):format(tostring(worst), worstMs, WIRE_BUDGET_MS))
	end)
end)

local function svLines(v)
	if type(v) ~= "table" then return 1 end
	local n = 2
	for _, x in pairs(v) do n = n + svLines(x) end
	return n
end

describe("what the SavedVariables carry", function()
	it("REPORT: lines per section, and what each recipe entry stores besides its crafters", function()
		if not sv then return pending("SavedVariables not found at " .. SV_PATH) end
		local total = svLines(sv)
		local rows = {}
		for k, v in pairs(sv) do rows[#rows + 1] = { k, svLines(v) } end
		table.sort(rows, function(a, b) return a[2] > b[2] end)
		io.write(("  [openperf] TOGPM_GuildDB.global: %d serialized lines\n"):format(total))
		for _, r in ipairs(rows) do
			if r[2] >= 50 then
				io.write(("  [openperf]   %-20s %7d lines  %5.1f%%\n"):format(r[1], r[2], 100 * r[2] / total))
			end
		end
		local fields, recipesN, crafterLines = {}, 0, 0
		for _, prof in pairs(sv.recipes or {}) do
			for _, rd in pairs(prof) do
				recipesN = recipesN + 1
				crafterLines = crafterLines + svLines(rd.crafters or {})
				for k, v in pairs(rd) do
					if k ~= "crafters" then
						fields[k] = fields[k] or { n = 0, lines = 0 }
						fields[k].n = fields[k].n + 1
						fields[k].lines = fields[k].lines + svLines(v) + 0
					end
				end
			end
		end
		io.write(("  [openperf] recipes: %d entries; crafter maps %d lines; other fields:\n"):format(recipesN, crafterLines))
		for k, f in pairs(fields) do
			io.write(("  [openperf]   %-12s on %4d recipes, %5d lines\n"):format(k, f.n, f.lines))
		end
		local function keys(t) return count(t) end
		io.write(("  [openperf] per-character keys: skills %d | cooldowns %d | lastScan %d | specializations %d "
			.. "| altClaims %d\n"):format(keys(sv.skills), keys(sv.cooldowns), keys(sv.lastScan),
			                              keys(sv.specializations), keys(sv.altClaims)))
		io.write(("  [openperf] hashes %d leaves | syncLog %d entries | pendingPurge %d | sisterRosters %d\n")
			:format(keys(sv.hashes), keys(sv.syncLog), keys(sv.pendingPurge), keys(sv.sisterRosters)))
		assert.is_true(total > 0)
	end)

	it("altGroups is a derived view and is serialized LARGER than its source", function()
		if not sv then return pending("SavedVariables not found at " .. SV_PATH) end
		local altEntries, claimEntries = 0, 0
		for _, arr in pairs(sv.altGroups or {}) do altEntries = altEntries + #arr end
		for _, arr in pairs(sv.altClaims or {}) do claimEntries = claimEntries + #arr end
		local ratio = claimEntries > 0 and altEntries / claimEntries or 0
		io.write(("  [openperf] SV altGroups entries %d vs altClaims entries %d (%.1fx)\n")
			:format(altEntries, claimEntries, ratio))
		if sv.altGroups ~= nil then
			assert.is_true(altEntries > claimEntries,
				("altGroups (%d) is not larger than altClaims (%d); the premise is wrong"):format(altEntries, claimEntries))
		else
			io.write("  [openperf] altGroups is absent from the file: written by a client with the fix\n")
		end

		ns.Scanner:RebuildAltGroups(gdb)
		assert.is_truthy(gdb.altGroups, "altGroups no longer answers at all after a rebuild")
		assert.is_true(count(gdb.altGroups) > 0, "altGroups rebuilt empty from a populated altClaims")
		assert.is_nil(rawget(gdb, "altGroups"),
			("altGroups is a raw field of the database, so %d entries (%.1fx altClaims) are written to disk")
				:format(altEntries, ratio))
	end)
end)
