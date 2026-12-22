-- The trainer scan: profession trainers only, and never chat.
--
-- Player report, 2026-11-07 (WoW Forever): every spell learned at a CLASS
-- trainer printed "Trainer scan: 0 new, 4 updated (65 total recorded)". The
-- scan ran at any trainer, and TRAINER_UPDATE fires after each purchase, so the
-- summary repeated once per spell bought.

---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, S, gdb
local BOLT = 3865   -- spell id of "Bolt of Mageweave"

local TRAINER_GLOBALS = {
	"IsTradeskillTrainer", "GetNumTrainerServices", "GetTrainerServiceInfo",
	"GetTrainerServiceItemLink", "GetTrainerServiceSkillReq", "GetTrainerServiceCost",
	"GetTrainerServiceSkillLine",
}

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	S = env.loadModule("Scanner.lua").Scanner
end)

before_each(function()
	env.install()
	gdb = env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true } })
	env.setRecipeDB({ [197] = { [BOLT] = { name = "Bolt of Mageweave" } } })
	S.DS = nil
	gdb.trainerObservations = nil
	-- One service offering Bolt of Mageweave, linked by spell id.
	_G.GetNumTrainerServices      = function() return 1 end
	_G.GetTrainerServiceInfo      = function() return "Bolt of Mageweave", nil, "available" end
	_G.GetTrainerServiceItemLink  = function() return "|Hspell:" .. BOLT .. "|h[Bolt of Mageweave]|h" end
	_G.GetTrainerServiceSkillReq  = function() return "Tailoring", 175 end
	_G.GetTrainerServiceCost      = function() return 500 end
	_G.GetTrainerServiceSkillLine = function() return 197 end
end)

after_each(function()
	for _, name in ipairs(TRAINER_GLOBALS) do _G[name] = nil end
end)

--- What `addon:Print` is handed while `fn` runs (see pricefacade_spec).
local function chatDuring(fn)
	local lines, saved = {}, ns.Print
	ns.Print = function(_, ...) lines[#lines + 1] = table.concat({ ... }, " ") end
	local ok, err = pcall(fn)
	ns.Print = saved
	if not ok then error(err, 0) end
	return lines
end

describe("BuildSpellNameCache", function()
	local realGetInfo

	before_each(function()
		realGetInfo = ns.Spell.GetInfo
		ns.Spell.GetInfo = function(id)
			return ({ [BOLT] = "Bolt of Mageweave", [2259] = "Alchemy" })[id]
		end
		_G.GetNumSpellTabs = function() return 2 end
		_G.GetSpellTabInfo = function(tab)
			if tab == 1 then return "General", nil, 0, 2 end
			return "Professions", nil, 2, 2
		end
		local book = { [1] = BOLT, [2] = nil, [3] = 2259, [4] = 424242 }
		_G.GetSpellBookItemInfo = function(idx) return "SPELL", book[idx] end
	end)

	after_each(function()
		ns.Spell.GetInfo = realGetInfo
		_G.GetNumSpellTabs, _G.GetSpellTabInfo, _G.GetSpellBookItemInfo = nil, nil, nil
	end)

	it("maps every named spell in every spellbook tab to its id", function()
		assert.same({ ["Bolt of Mageweave"] = BOLT, Alchemy = 2259 }, S:BuildSpellNameCache())
	end)

	it("is empty when the client reports no tabs", function()
		_G.GetNumSpellTabs = function() return nil end
		assert.same({}, S:BuildSpellNameCache())
	end)
end)

describe("the trainer scan", function()
	it("records nothing at a class trainer", function()
		_G.IsTradeskillTrainer = function() return false end
		S:OnTrainerShow()
		assert.is_nil(gdb.trainerObservations and gdb.trainerObservations[BOLT])
	end)

	it("records the requirement at a profession trainer", function()
		_G.IsTradeskillTrainer = function() return true end
		S:OnTrainerShow()
		local obs = gdb.trainerObservations[BOLT]
		assert.equal(175, obs.reqSkill)
		assert.equal(500, obs.moneyCost)
		assert.equal(197, obs.profId)
	end)

	it("still records on a client without IsTradeskillTrainer", function()
		S:OnTrainerShow()
		assert.equal(175, gdb.trainerObservations[BOLT].reqSkill)
	end)

	it("finds the recipe from the crafted item when the link is an item link", function()
		env.setRecipeDB({
			[171] = { [2330] = { name = "Minor Healing Potion", craftedItemId = 118 } },
			[197] = { [BOLT] = { name = "Bolt of Mageweave", craftedItemId = 4339 } },
		})
		_G.GetTrainerServiceItemLink = function() return "|cffffffff|Hitem:4339|h[Bolt of Mageweave]|h|r" end
		_G.GetTrainerServiceInfo = function() return "Something Renamed", nil, "available" end
		S:OnTrainerShow()
		assert.equal(175, gdb.trainerObservations[BOLT].reqSkill)
	end)

	it("finds the recipe by name when the link names neither spell nor known item", function()
		env.setRecipeDB({
			[171] = { [2330] = { name = "Minor Healing Potion" } },
			[197] = { [BOLT] = { name = "Bolt of Mageweave" } },
		})
		_G.GetTrainerServiceItemLink = function() return "|cffffffff|Hitem:99999|h[x]|h|r" end
		S:OnTrainerShow()
		assert.equal(175, gdb.trainerObservations[BOLT].reqSkill)
	end)

	it("skips headers and services it cannot match to a recipe", function()
		local services = {
			{ "Tailoring", "header" },
			{ nil, "available" },
			{ "Unknown One", "available" },
			{ "Unknown Two", "available" },
			{ "Unknown Three", "available" },
			{ "Unknown Four", "available" },
			{ "Bolt of Mageweave", "available" },
		}
		_G.GetNumTrainerServices = function() return #services end
		_G.GetTrainerServiceInfo = function(i) return services[i][1], nil, services[i][2] end
		_G.GetTrainerServiceItemLink = function(i)
			if i == #services then return "|Hspell:" .. BOLT .. "|h[Bolt of Mageweave]|h" end
			return nil
		end
		S:OnTrainerShow()
		local n = 0
		for _ in pairs(gdb.trainerObservations) do n = n + 1 end
		assert.equal(1, n)
		assert.equal(175, gdb.trainerObservations[BOLT].reqSkill)
	end)

	it("does nothing on a client without the trainer API or without a guild database", function()
		_G.GetNumTrainerServices = nil
		S:OnTrainerShow()
		assert.is_nil(gdb.trainerObservations)
		_G.GetNumTrainerServices = function() return 1 end
		local realGetGuildDb = ns.GetGuildDb
		ns.GetGuildDb = function() return nil end
		S:OnTrainerShow()
		ns.GetGuildDb = realGetGuildDb
		assert.is_nil(gdb.trainerObservations)
		S:OnTrainerShow()
		assert.is_table(gdb.trainerObservations)
	end)

	it("prints nothing to chat, whether it captured, updated or neither", function()
		_G.IsTradeskillTrainer = function() return true end
		local lines = chatDuring(function()
			S:OnTrainerShow()                                    -- captured
			_G.GetTrainerServiceCost = function() return 900 end
			S:OnTrainerShow()                                    -- updated
			S:OnTrainerShow()                                    -- unchanged
		end)
		assert.equal(900, gdb.trainerObservations[BOLT].moneyCost)
		assert.same({}, lines)
	end)
end)
