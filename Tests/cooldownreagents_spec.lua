---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local function parseIdQty(src, name)
	local block = src:match("\nlocal " .. name .. " = %{(.-)\n%}")
	assert(block, name .. " not found in Data/CooldownIds.lua — the guard is "
		.. "reading source, so a rename silently disarms it")
	local out = {}
	for key, id, qty in block:gmatch("%[(%d+)%]%s*=%s*{%s*id%s*=%s*(%d+),%s*qty%s*=%s*(%d+)") do
		out[tonumber(key)] = { id = tonumber(id), qty = tonumber(qty) }
	end
	return out
end

local function parseIdMap(src, name)
	local block = src:match("\nlocal " .. name .. " = %{(.-)\n%}")
	assert(block, name .. " not found in Data/CooldownIds.lua")
	local out = {}
	for key, id in block:gmatch("%[(%d+)%]%s*=%s*(%d+),") do
		out[tonumber(key)] = tonumber(id)
	end
	return out
end

local VERSIONS = { "Vanilla", "TBC", "Wrath", "Cata", "Mists" }
local PROFESSIONS = {
	"Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering",
	"Firstaid", "Fishing", "Inscription", "Jewelcrafting", "Leatherworking",
	"Mining", "Tailoring",
}

local CORE_FILES = {}
for _, version in ipairs(VERSIONS) do
	for _, prof in ipairs(PROFESSIONS) do
		CORE_FILES[#CORE_FILES + 1] = ("Data/%s/_core/%s.lua"):format(version, prof)
	end
end

local lib, src, missing, index

local function collectReagents()
	local out = {}
	local capture = {}
	function capture:IsGameVersion() return true end
	function capture:LoadCore(_profId, core)
		for spellId, entry in pairs(core) do
			local id = tonumber(spellId)
			if id and type(entry) == "table" and type(entry.reagents) == "table"
			   and next(entry.reagents) then
				local r = {}
				for itemId, qty in pairs(entry.reagents) do
					r[tonumber(itemId) or itemId] = tonumber(qty) or qty
				end
				out[id] = r
			end
		end
	end
	setmetatable(capture, { __index = function() return function() end end })

	local realStub = _G.LibStub
	_G.LibStub = setmetatable({}, { __call = function(_, major)
		return major == "LibProfessionDB-1.0" and capture or realStub(major, true)
	end })

	missing = {}
	for _, file in ipairs(CORE_FILES) do
		local path  = env.libs.pathOf("LibProfessionDB-1.0", file)
		local chunk = loadfile(path)
		if chunk then chunk("ProfessionDB", {}) else missing[#missing + 1] = file end
	end

	_G.LibStub = realStub
	return out
end

setup(function()
	env.boot()
	src = assert(io.open("Data/CooldownIds.lua")):read("*a")
	if not env.libs.available("LibProfessionDB-1.0") then return end
	env.libs.load("LibProfessionDB-1.0")
	lib   = LibStub("LibProfessionDB-1.0", true)
	index = collectReagents()
end)

local function reagentIndex() return index end

describe("hand-maintained cooldown reagents agree with ProfessionDB", function()
	it("built a populated reagent index across every version", function()
		if not lib then return pending("ProfessionDB is not installed alongside") end
		local n = 0
		for _ in pairs(reagentIndex()) do n = n + 1 end
		assert.is_true(n > 2000, "expected a populated cross-version reagent index, got " .. n)
		assert.is_true(#missing < #CORE_FILES,
			"no core file loaded at all — the path helper is probably wrong")
	end)

	it("covers every hand-maintained entry, rather than skipping the unloaded", function()
		if not lib then return pending("ProfessionDB is not installed alongside") end
		local known = reagentIndex()
		local uncovered = {}
		for spellId in pairs(parseIdMap(src, "FEATURED_REAGENT")) do
			if not known[spellId] then uncovered[#uncovered + 1] = "FEATURED " .. spellId end
		end
		for spellId in pairs(parseIdQty(src, "REAGENT_FALLBACK")) do
			if not known[spellId] then uncovered[#uncovered + 1] = "FALLBACK " .. spellId end
		end
		assert.same({}, uncovered)
	end)

	it("features only a reagent the recipe actually uses", function()
		if not lib then return pending("ProfessionDB is not installed alongside") end
		local known = reagentIndex()
		local bad = {}
		for spellId, itemId in pairs(parseIdMap(src, "FEATURED_REAGENT")) do
			local real = known[spellId]
			if real and not real[itemId] then
				local have = {}
				for i in pairs(real) do have[#have + 1] = i end
				table.sort(have)
				bad[#bad + 1] = ("spell %d features item %d; recipe uses %s")
					:format(spellId, itemId, table.concat(have, ", "))
			end
		end
		assert.same({}, bad)
	end)

	it("keeps no fallback that contradicts the shipped data", function()
		if not lib then return pending("ProfessionDB is not installed alongside") end
		local known = reagentIndex()
		local bad = {}
		for spellId, rg in pairs(parseIdQty(src, "REAGENT_FALLBACK")) do
			local real = known[spellId]
			if real then
				if not real[spellId] and not real[rg.id] then
					bad[#bad + 1] = ("spell %d falls back to item %d, which the recipe does not use")
						:format(spellId, rg.id)
				elseif real[rg.id] and real[rg.id] ~= rg.qty then
					bad[#bad + 1] = ("spell %d falls back to %dx item %d; recipe needs %d")
						:format(spellId, rg.qty, rg.id, real[rg.id])
				end
			end
		end
		assert.same({}, bad)
	end)

	it("no longer carries the tables the wrong ids lived in", function()
		for _, name in ipairs({ "REAGENTS", "TRANSMUTE_REAGENTS", "MULTI_REAGENTS" }) do
			assert.is_nil(src:match("\nlocal " .. name .. " = %{"),
				name .. " is back in Data/CooldownIds.lua — reagents are derived "
				.. "from ProfessionDB now; a second copy is what shipped nine wrong ids")
		end
	end)
end)
