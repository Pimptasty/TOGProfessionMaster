-- External recipe data sources (Modules/ExternalSources.lua): guild members'
-- known recipes pulled from Ultimate Guild Roster Helper's UGRHelper.API.
--
-- What must hold: one guild member with the source writes the data exactly as
-- an in-game scan would, and it rides the NORMAL sync to everyone else running
-- UPM (the operator: "just add that data to the normal sync we already have").
-- A member's own UPM data still wins, and the same data is not re-written on
-- every login.

---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, External, Scanner, HM, DS
local TAILOR, ALCHEMY, MINING = 197, 171, 186
local BOLT, VEST, UNKNOWN, POTION = 2963, 3848, 99999, 2330
local ACALY, ROWAN = "Acaly Frost", "Rowan Recipes"
local FETCHED = 1796144516

local members, fetched

setup(function()
	ns       = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	HM       = env.loadModule("Modules/HashManager.lua").HashManager
	Scanner  = env.loadModule("Scanner.lua").Scanner
	External = env.loadModule("Modules/ExternalSources.lua").External
	DS       = env.deltaSync()
end)

before_each(function()
	env.install()
	env.resetDb()
	env.setRecipeDB({
		[TAILOR]  = { [BOLT] = { name = "Bolt of Linen Cloth" }, [VEST] = { name = "Brown Linen Vest" } },
		[ALCHEMY] = { [POTION] = { name = "Minor Healing Potion" } },
	})
	Scanner.DS = nil
	HM._profQueue, HM._drainFrame = nil, nil
	-- `recipes` are the armory's own ids (2359 is Bolt of Linen Cloth's) and
	-- must be ignored; only `spells` is read.
	members = {
		[ACALY] = { { profId = TAILOR, name = "Tailoring", skillRank = 125, skillMax = 150,
		              recipes = { 2359, 2385 }, spells = { BOLT, VEST, UNKNOWN, "x" } } },
		[ROWAN] = { { profId = TAILOR, name = "Tailoring", skillRank = 50, skillMax = 75,
		              recipes = { 2359 } } },
	}
	fetched = { [ACALY] = FETCHED, [ROWAN] = FETCHED }
	_G.UGRHelper = { API = {
		VERSION = 3,
		GetCharacters = function()
			local out = {}
			for k in pairs(members) do out[#out + 1] = k end
			table.sort(out)
			return out
		end,
		GetCharacter = function(key) return fetched[key] and { updated_at = fetched[key] } or nil end,
		GetProfessions = function(key) return members[key] or {} end,
	} }
end)

after_each(function()
	_G.UGRHelper = nil
	Scanner.DS = nil
end)

local function gdb() return ns:GetGuildDb() end

local function drain()
	for _ = 1, 100 do
		if not HM._profQueue then return end
		env.wow.advanceTime(env.wow.tickInterval)
	end
	error("the profession hash queue never drained")
end

local function crafter(spellId, ck)
	local rd = gdb().recipes[TAILOR] and gdb().recipes[TAILOR][spellId]
	return rd and rd.crafters and rd.crafters[ck]
end

describe("External:Import writes what a scan writes", function()
	it("adds the member's known spells as home-guild crafters, with rank and fetch time", function()
		assert.equal(2, External:Import())
		assert.equal(ns:GetCurrentGuildTag(), crafter(BOLT, ACALY))
		assert.equal(ns:GetCurrentGuildTag(), crafter(VEST, ACALY))
		assert.same({ skillRank = 125, skillMax = 150 }, gdb().skills[ACALY][TAILOR])
		assert.equal(FETCHED, gdb().lastScan[ACALY][TAILOR])
		-- The armory's list is the member's authoritative profession snapshot.
		assert.equal(FETCHED, gdb().lastScan[ACALY].professions)
		-- A spell this client's recipe DB lacks, and a non-number: skipped.
		assert.is_nil(gdb().recipes[TAILOR][UNKNOWN])
	end)

	it("reads only `spells`: armory recipe ids alone record the profession but no recipes", function()
		External:Import()
		assert.same({ skillRank = 50, skillMax = 75 }, gdb().skills[ROWAN][TAILOR])
		assert.is_nil(crafter(BOLT, ROWAN))
		-- The armory id 2359 is not mistaken for a spell id either.
		assert.is_nil(gdb().recipes[TAILOR][2359])
	end)

	it("skips a member listed with no professions: absence is no data", function()
		members[ACALY] = {}
		External:Import()
		assert.is_nil(gdb().skills[ACALY])
	end)

	it("skips a member without a fetch time", function()
		fetched[ACALY], fetched[ROWAN] = nil, nil
		assert.equal(0, External:Import())
		assert.is_nil(gdb().skills[ACALY])
		assert.is_nil(crafter(BOLT, ACALY))
	end)

	it("does nothing without a new-enough UGRHelper", function()
		_G.UGRHelper = nil
		assert.equal(0, External:Import())
		_G.UGRHelper = { API = { VERSION = 0 } }
		assert.equal(0, External:Import())
		assert.is_nil(External:GetUGRHelper())
		-- New enough, but missing a call this reads.
		_G.UGRHelper = { API = { VERSION = 3, GetCharacters = function() return {} end,
		                         GetProfessions = function() return {} end } }
		assert.is_nil(External:GetUGRHelper())
	end)
end)

describe("newest profession snapshot wins", function()
	it("never writes the logged-in character", function()
		members[ns:GetCharacterKey()] = members[ACALY]
		fetched[ns:GetCharacterKey()] = FETCHED
		External:Import()
		assert.is_nil(crafter(BOLT, ns:GetCharacterKey()))
	end)

	it("leaves a member whose own UPM snapshot is newer than the fetch", function()
		gdb().lastScan[ACALY] = { professions = FETCHED + 1 }
		External:Import()
		assert.is_nil(crafter(BOLT, ACALY))
	end)

	it("writes over a member's older UPM snapshot", function()
		gdb().lastScan[ACALY] = { professions = FETCHED - 1 }
		External:Import()
		assert.is_not_nil(crafter(BOLT, ACALY))
		assert.equal(FETCHED, gdb().lastScan[ACALY].professions)
	end)
end)

describe("the same data is not written twice", function()
	it("skips a member already held at or after the fetch time", function()
		assert.equal(2, External:Import())
		assert.equal(0, External:Import())
	end)

	it("replaces the member's profession when the source has a newer fetch", function()
		External:Import()
		members[ACALY][1].spells = { VEST }
		fetched[ACALY] = FETCHED + 60
		assert.equal(1, External:Import())
		assert.is_nil(crafter(BOLT, ACALY))
		assert.is_not_nil(crafter(VEST, ACALY))
		assert.equal(FETCHED + 60, gdb().lastScan[ACALY][TAILOR])
	end)

	it("never strips a profession's recipes when no spell is known to this client", function()
		External:Import()
		members[ACALY][1].spells = { UNKNOWN }
		fetched[ACALY] = FETCHED + 60
		External:Import()
		assert.is_not_nil(crafter(BOLT, ACALY))
	end)
end)

describe("a changed profession is detected on import", function()
	it("drops a profession the armory no longer lists and prunes its recipes", function()
		members[ACALY] = {
			{ profId = TAILOR, skillRank = 125, skillMax = 150, spells = { BOLT } },
			{ profId = ALCHEMY, skillRank = 60, skillMax = 75, spells = { POTION } },
		}
		External:Import()
		assert.is_not_nil(crafter(BOLT, ACALY))
		assert.is_not_nil(gdb().recipes[ALCHEMY][POTION].crafters[ACALY])

		-- Dropped Alchemy, took up Mining.
		members[ACALY] = {
			{ profId = TAILOR, skillRank = 130, skillMax = 150, spells = { BOLT } },
			{ profId = MINING, skillRank = 1, skillMax = 75 },
		}
		fetched[ACALY] = FETCHED + 60
		Scanner.DS = DS
		External:Import()
		drain()
		assert.is_nil(gdb().skills[ACALY][ALCHEMY])
		assert.is_nil(gdb().recipes[ALCHEMY][POTION].crafters[ACALY])
		assert.same({ skillRank = 1, skillMax = 75 }, gdb().skills[ACALY][MINING])
		assert.is_not_nil(crafter(BOLT, ACALY))
		-- The snapshot every guildmate adopts carries the drop, stamped with the fetch.
		assert.equal(FETCHED + 60, gdb().hashes["professions:" .. ACALY].updatedAt)
		assert.equal(HM:ComputeCraftersHash(DS, gdb(), ALCHEMY), gdb().hashes["crafters:" .. ALCHEMY].hash)
	end)
end)

describe("imported data rides the normal sync", function()
	it("moves the crafters hash and ships in the crafters leaf payload", function()
		Scanner.DS = DS
		local before = HM:ComputeCraftersHash(DS, gdb(), TAILOR)
		local scheduled = false
		local realSchedule = Scanner.ScheduleBroadcast
		Scanner.ScheduleBroadcast = function() scheduled = true end
		External:Import()
		assert.is_false(scheduled)
		drain()
		Scanner.ScheduleBroadcast = realSchedule
		assert.is_true(scheduled)
		assert.are_not.equal(before, HM:ComputeCraftersHash(DS, gdb(), TAILOR))
		assert.equal(HM:ComputeCraftersHash(DS, gdb(), TAILOR), gdb().hashes["crafters:" .. TAILOR].hash)
		local payload = Scanner:BuildLeafPayload("crafters:" .. TAILOR)
		local set = payload.leaves["crafters:" .. TAILOR].data[BOLT]
		local key = next(set)
		assert.equal(ACALY, key)
		assert.equal(FETCHED, payload.lastScan[ACALY][TAILOR])
	end)

	it("refreshes each roll-up once however many members are imported", function()
		for i = 1, 40 do
			members["Member" .. i] = members[ACALY]
			fetched["Member" .. i] = FETCHED
		end
		Scanner.DS = DS
		local realSchedule, realHash, calls = Scanner.ScheduleBroadcast, DS.ComputeStructuredHash, 0
		Scanner.ScheduleBroadcast = function() end
		DS.ComputeStructuredHash = function(...)
			calls = calls + 1
			return realHash(...)
		end
		local ok, written = pcall(External.Import, External)
		Scanner.ScheduleBroadcast, DS.ComputeStructuredHash = realSchedule, realHash
		assert.is_true(ok, written)
		assert.equal(42, written)
		assert.is_true(calls <= 4, "roll-up hashes: " .. calls)
		assert.equal(HM:ComposeRollup(DS, gdb(), "professions:"), gdb().hashes["guild:professions"].hash)
		assert.equal(HM:ComposeRollup(DS, gdb(), "skills:"), gdb().hashes["guild:skills"].hash)
	end)

	it("hashes the imported professions one per frame, never all in the roster callback", function()
		members[ACALY] = {
			{ profId = TAILOR, skillRank = 125, skillMax = 150, spells = { BOLT } },
			{ profId = ALCHEMY, skillRank = 60, skillMax = 75, spells = { POTION } },
		}
		Scanner.DS = DS
		local realSchedule, realInvalidate = Scanner.ScheduleBroadcast, HM.InvalidateProfession
		local hashed = {}
		Scanner.ScheduleBroadcast = function() end
		HM.InvalidateProfession = function(self, ...)
			hashed[#hashed + 1] = select(3, ...)
			return realInvalidate(self, ...)
		end
		External:Import()
		local inCallback = #hashed
		HM:DrainProfessionQueue()
		local afterOneFrame = #hashed
		drain()
		Scanner.ScheduleBroadcast, HM.InvalidateProfession = realSchedule, realInvalidate
		assert.equal(0, inCallback)
		assert.equal(1, afterOneFrame)
		assert.same({ ALCHEMY, TAILOR }, hashed)
		assert.equal(HM:ComputeCraftersHash(DS, gdb(), ALCHEMY), gdb().hashes["crafters:" .. ALCHEMY].hash)
		assert.equal(HM:ComputeCraftersHash(DS, gdb(), TAILOR), gdb().hashes["crafters:" .. TAILOR].hash)
	end)

	it("hashes a profession once when imports land before the queue drains", function()
		Scanner.DS = DS
		local realSchedule, realInvalidate = Scanner.ScheduleBroadcast, HM.InvalidateProfession
		local hashed, broadcasts = 0, 0
		Scanner.ScheduleBroadcast = function() broadcasts = broadcasts + 1 end
		HM.InvalidateProfession = function(self, ...)
			hashed = hashed + 1
			return realInvalidate(self, ...)
		end
		External:Import()
		members[ACALY][1].spells = { VEST }
		fetched[ACALY] = FETCHED + 60
		External:Import()
		drain()
		Scanner.ScheduleBroadcast, HM.InvalidateProfession = realSchedule, realInvalidate
		assert.equal(1, hashed)
		assert.equal(2, broadcasts)
		assert.equal(HM:ComputeCraftersHash(DS, gdb(), TAILOR), gdb().hashes["crafters:" .. TAILOR].hash)
	end)

	it("drops a queue left over from another guild's data", function()
		Scanner.DS = DS
		local other = { recipes = {}, hashes = {}, lastScan = {}, skills = {} }
		HM:QueueProfessions(DS, other, { [ALCHEMY] = true }, function() error("old guild's callback ran") end)
		External:Import()
		drain()
		assert.is_nil(other.hashes["crafters:" .. ALCHEMY])
		assert.equal(HM:ComputeCraftersHash(DS, gdb(), TAILOR), gdb().hashes["crafters:" .. TAILOR].hash)
	end)

	it("stops ticking once nothing is queued", function()
		Scanner.DS = DS
		External:Import()
		drain()
		assert.is_false(HM._drainFrame:IsShown())
		HM:DrainProfessionQueue()
		assert.is_false(HM._drainFrame:IsShown())
	end)

	it("a guildmate without the source stores it from that payload", function()
		External:Import()
		local payload = Scanner:BuildLeafPayload("crafters:" .. TAILOR)
		local data = payload.leaves["crafters:" .. TAILOR].data
		-- The receiver's view: wipe ours, then merge what the importer shipped.
		gdb().recipes[TAILOR] = {}
		Scanner:MergeCraftersIntoGdb(gdb(), TAILOR, data, "Importer-Realm", false)
		assert.equal(ns:GetCurrentGuildTag(), crafter(BOLT, ACALY))
		assert.equal(ns:GetCurrentGuildTag(), crafter(VEST, ACALY))
	end)
end)
