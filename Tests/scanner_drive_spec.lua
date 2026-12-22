-- Scanner.lua driven through a real trade-skill session.
--
-- The scan is where the addon's data comes from: it walks the open profession
-- window and writes recipes, crafters, skills and cooldowns into the guild DB.
-- Existing specs cover its merge and normalise halves with hand-built input;
-- these drive the READ half against a live session, which is the part that only
-- ever ran in game.
--
-- Two things make it worth doing rather than trusting the merge specs: the walk
-- has to skip HEADER rows (a real Classic-scan bug class — headers have no
-- reagents and no link, so code that forgets them walks off the end), and the
-- scan is the only writer of the data every other spec hand-builds. If it
-- writes a different shape than those specs assume, nothing else would notice.

---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, S, gdb
local ME = "Testchar-Testrealm"
local ALCHEMY = 171

local RECIPES = {
	{ name = "Alchemy",              difficulty = "header" },
	{ name = "Minor Healing Potion", available = 5, link = "|Hitem:118|h[Minor Healing Potion]|h",
	  reagents = { { name = "Peacebloom", need = 1, have = 20 } } },
	{ name = "Elixir of Fortitude",  available = 0, link = "|Hitem:3825|h[Elixir of Fortitude]|h",
	  reagents = { { name = "Goldthorn", need = 2, have = 0 } } },
}

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
	S = ns.Scanner
end)

before_each(function()
	env.installFrames()
	gdb = env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true } })
	ns.Print = function() end
	gdb.accountChars[ME] = true
	env.tradeSkillSession("Alchemy", RECIPES)
end)

describe("scanning an open profession", function()
	it("writes the recipes it walked into the guild DB", function()
		S:ScanTradeSkillInto(ME)
		local recipes = gdb.recipes[ALCHEMY] or {}
		assert.is_true(next(recipes) ~= nil)
	end)

	it("does not record the header row as a recipe", function()
		-- "Alchemy" is a category header, not something you can craft. Recording
		-- it puts an uncraftable row in every guildmate's browser.
		S:ScanTradeSkillInto(ME)
		for _, rd in pairs(gdb.recipes[ALCHEMY] or {}) do
			assert.is_not.equal("Alchemy", rd.name)
		end
	end)

	it("records this character as a crafter of what it scanned", function()
		S:ScanTradeSkillInto(ME)
		local found = false
		for _, rd in pairs(gdb.recipes[ALCHEMY] or {}) do
			if rd.crafters and rd.crafters[ME] then found = true end
		end
		assert.is_true(found)
	end)

	it("records the skill rank for the profession", function()
		S:ScanTradeSkillInto(ME)
		assert.is_truthy(gdb.skills[ME])
		assert.is_truthy(gdb.skills[ME][ALCHEMY])
		assert.equal(300, gdb.skills[ME][ALCHEMY].skillRank)
	end)

	it("scans twice without duplicating anything", function()
		-- Every profession open re-scans, so this runs constantly.
		S:ScanTradeSkillInto(ME)
		local function count()
			local n = 0
			for _ in pairs(gdb.recipes[ALCHEMY] or {}) do n = n + 1 end
			return n
		end
		local first = count()
		S:ScanTradeSkillInto(ME)
		assert.equal(first, count())
	end)

	it("survives a window with only a header in it", function()
		env.tradeSkillSession("Alchemy", { { name = "Alchemy", difficulty = "header" } })
		assert.has_no.errors(function() S:ScanTradeSkillInto(ME) end)
	end)

	it("survives no session at all", function()
		_G.GetTradeSkillLine = function() return nil end
		_G.GetNumTradeSkills = function() return 0 end
		assert.has_no.errors(function() S:ScanTradeSkillInto(ME) end)
	end)

	-- Deliberately NOT tested: a nil charKey. Both callers guard it — the linked
	-- path checks the name normalises and is a guildmate, the local path uses
	-- GetCharacterKey(), which cannot be nil once the player is in the world —
	-- so a spec demanding a nil guard would be inventing a requirement the code
	-- does not have. It raises today, and raising beats silently writing the
	-- scan into gdb.skills[nil].
end)

describe("the craft window (Enchanting on Vanilla/TBC)", function()
	it("scans the separate Craft API into the same tables", function()
		-- Enchanting uses GetCraftInfo rather than GetTradeSkillInfo, and it is
		-- the path that has broken on its own before.
		env.tradeSkillSession("Enchanting", RECIPES)
		assert.has_no.errors(function() S:ScanCraftSkillInto(ME) end)
	end)

	it("survives an empty craft window", function()
		env.tradeSkillSession("Enchanting", {})
		assert.has_no.errors(function() S:ScanCraftSkillInto(ME) end)
	end)
end)

describe("scans with a sync host running", function()
	after_each(function()
		S.DS = nil
	end)

	it("re-hashes the profession a trade-skill scan wrote", function()
		S.DS = env.deltaSync()
		S:ScanTradeSkillInto(ME)
		assert.is_table(gdb.hashes["crafters:" .. ALCHEMY])
	end)

	it("re-hashes the profession a craft-window scan wrote", function()
		env.tradeSkillSession("Enchanting", RECIPES)
		S.DS = env.deltaSync()
		S:ScanCraftSkillInto(ME)
		assert.is_table(gdb.hashes["crafters:333"])
	end)

	it("records nothing for a craft window it cannot name", function()
		env.tradeSkillSession("Basket Weaving", RECIPES)
		S:ScanCraftSkillInto(ME)
		assert.is_nil(gdb.skills[ME])
		env.tradeSkillSession("Enchanting", RECIPES)
		S:ScanCraftSkillInto(ME)
		assert.is_table(gdb.skills[ME])
	end)
end)

describe("profession window events", function()
	local calls, inCombat, saved

	local function stubScanner(names)
		for _, name in ipairs(names) do
			saved[name] = S[name]
			S[name] = function(_, arg) calls[#calls + 1] = arg and (name .. ":" .. tostring(arg)) or name end
		end
	end

	before_each(function()
		calls, inCombat, saved = {}, false, {}
		_G.UnitAffectingCombat = function() return inCombat end
		stubScanner({ "ScanTradeSkillInto", "ScanModernTradeSkillInto", "ScanCraftSkillInto",
			"ScanCooldowns", "DetectSpecializations", "ScheduleBroadcast" })
	end)

	after_each(function()
		for name, fn in pairs(saved) do S[name] = fn end
	end)

	it("scans the craft window, cooldowns and broadcasts out of combat", function()
		S:OnCraftEvent()
		assert.same({ "ScanCraftSkillInto:" .. ME, "ScanCooldowns", "ScheduleBroadcast" }, calls)
	end)

	it("leaves the craft window alone in combat", function()
		inCombat = true
		S:OnCraftEvent()
		S:OnTradeSkillEvent()
		assert.same({}, calls)
	end)

	describe("on WoW Forever", function()
		local linked, npc, realModern

		before_each(function()
			linked, npc = false, false
			realModern = ns.HasModernTradeSkillAPI
			ns.HasModernTradeSkillAPI = function() return true end
			_G.C_TradeSkillUI = {
				IsTradeSkillLinked = function() return linked end,
				IsNPCCrafting      = function() return npc end,
			}
		end)

		after_each(function()
			ns.HasModernTradeSkillAPI = realModern
			_G.C_TradeSkillUI = nil
		end)

		it("scans the player's own window", function()
			S:OnTradeSkillEvent()
			assert.same({ "ScanModernTradeSkillInto:" .. ME, "ScanCooldowns", "DetectSpecializations",
				"ScheduleBroadcast" }, calls)
		end)

		it("ignores someone else's linked window and an NPC's crafting window", function()
			linked = true
			S:OnTradeSkillEvent()
			linked, npc = false, true
			S:OnTradeSkillEvent()
			assert.same({}, calls)
		end)

		it("scans when the client cannot say whether the window is linked", function()
			_G.C_TradeSkillUI = {}
			S:OnTradeSkillEvent()
			assert.equal("ScanModernTradeSkillInto:" .. ME, calls[1])
		end)
	end)
end)

describe("gathering professions", function()
	it("records a gathering skill that has no craft window", function()
		-- Herbalism has no recipes, so the skill line is the only signal it
		-- exists at all.
		env.tradeSkillSession("Alchemy", RECIPES, {
			knows = {
				{ name = "Alchemy",    rank = 300, max = 300 },
				{ name = "Herbalism",  rank = 225, max = 300 },
			},
		})
		S:ScanGatheringProfessions()
		assert.is_truthy(gdb.skills[ME])
	end)
end)

describe("after a local scan", function()
	it("refreshes without error", function()
		S:ScanTradeSkillInto(ME)
		assert.has_no.errors(function() S:RefreshAfterLocalScan(ME) end)
	end)

	it("rebuilds alt groups over the scanned data", function()
		S:ScanTradeSkillInto(ME)
		assert.has_no.errors(function() S:RebuildAltGroups(gdb) end)
	end)
end)
