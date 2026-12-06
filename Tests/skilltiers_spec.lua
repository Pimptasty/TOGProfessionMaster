-- The skill-tier column and the learn-skill used by the tier filter and the
-- "Can learn now" gate, against ProfessionDB's UNANCHORED rule (its README):
-- a recipe's difficulty tiers are placeholders -- difficulty[1] must not be
-- shown or used as a threshold -- exactly when requiredSkill is ABSENT and
-- difficulty[1] == 1. The four combinations are all pinned here because each
-- one-field version of the rule is wrong for one of them.

package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
end)

before_each(function() env.install() end)

local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

describe("IsUnanchoredDifficulty", function()
	it("is unanchored when requiredSkill is absent and difficulty[1] is 1", function()
		assert.is_true(ns.IsUnanchoredDifficulty({ 1, 25, 37, 50 }, nil))
	end)

	it("is anchored when requiredSkill is absent but difficulty[1] is above 1", function()
		assert.is_false(ns.IsUnanchoredDifficulty({ 90, 115, 127, 140 }, nil))
	end)

	it("is anchored for a real apprentice craft: requiredSkill 1 and difficulty[1] 1", function()
		assert.is_false(ns.IsUnanchoredDifficulty({ 1, 30, 45, 60 }, 1))
	end)

	it("is not unanchored with no tiers at all", function()
		assert.is_false(ns.IsUnanchoredDifficulty(nil, nil))
	end)
end)

describe("FormatSkillTiers", function()
	-- Only the ORANGE tier is unknown when unanchored; yellow / green / grey are
	-- the build's own thresholds (operator, Forever, 2026-11-13: most recipes
	-- showed "-" while their colours were known).
	it("shows unanchored tiers with orange unknown and the other three as data", function()
		assert.equal("? 25 37 50", plain(ns.FormatSkillTiers({ 1, 25, 37, 50 }, nil)))
	end)

	it("shows '-' when every unanchored tier is a placeholder", function()
		assert.equal("-", ns.FormatSkillTiers({ 1, 1, 1, 1 }, nil))
	end)

	it("shows anchored tiers with no requiredSkill", function()
		assert.equal("90 115 127 140", plain(ns.FormatSkillTiers({ 90, 115, 127, 140 }, nil)))
	end)

	it("shows a real apprentice craft's orange 1", function()
		assert.equal("1 30 45 60", plain(ns.FormatSkillTiers({ 1, 30, 45, 60 }, 1)))
	end)

	it("falls back to requiredSkill alone, and '-' for nothing", function()
		assert.equal("75", plain(ns.FormatSkillTiers(nil, 75)))
		assert.equal("-", ns.FormatSkillTiers(nil, nil))
	end)
end)

-- WoW Forever ships trainer-taught recipes unanchored (operator, 2026-12-05:
-- Dusky Bracers "? 180 190 200"). A trainer window seen teaching the recipe
-- supplies the orange tier.
describe("trainer skill capture", function()
	local DUSKY, GUARDIAN, TWIN_A, TWIN_B = 9201, 3779, 90001, 90002
	local saved = {}
	local services

	before_each(function()
		saved.recipeDB = ns.recipeDB
		saved.store = ns.lib.db.global.trainerSkill
		for _, k in ipairs({ "GetNumTrainerServices", "GetTrainerServiceInfo", "GetTrainerServiceSkillReq" }) do
			saved[k] = _G[k]
		end
		ns.lib.db.global.trainerSkill = {}
		ns.recipeDB = { [165] = {
			[DUSKY]    = { name = "Dusky Bracers" },
			[GUARDIAN] = { name = "Guardian Gloves" },
			[TWIN_A]   = { name = "Twin" },
			[TWIN_B]   = { name = "Twin" },
		} }
		services = {}
		_G.GetNumTrainerServices = function() return #services end
		_G.GetTrainerServiceInfo = function(i) return services[i][1], services[i][2] end
		_G.GetTrainerServiceSkillReq = function(i) return services[i][3], services[i][4] end
	end)

	after_each(function()
		ns.recipeDB = saved.recipeDB
		ns.lib.db.global.trainerSkill = saved.store
		for _, k in ipairs({ "GetNumTrainerServices", "GetTrainerServiceInfo", "GetTrainerServiceSkillReq" }) do
			_G[k] = saved[k]
		end
	end)

	it("records the rank a trainer asks for, matched by name within its profession", function()
		services = {
			{ "Leatherworking", "header" },
			{ "Dusky Bracers", "used", "Leatherworking", 175 },
			{ "Guardian Gloves", "available", "Leatherworking", 190 },
		}
		ns.Scanner:CaptureTrainerSkills()
		assert.equal(175, ns.TrainerSkill(DUSKY))
		assert.equal(190, ns.TrainerSkill(GUARDIAN))
	end)

	it("skips a name two recipes share rather than guess", function()
		services = { { "Twin", "available", "Leatherworking", 100 } }
		ns.Scanner:CaptureTrainerSkills()
		assert.is_nil(ns.TrainerSkill(TWIN_A))
		assert.is_nil(ns.TrainerSkill(TWIN_B))
	end)

	it("skips a service with no skill requirement", function()
		services = { { "Dusky Bracers", "available", nil, nil } }
		ns.Scanner:CaptureTrainerSkills()
		assert.is_nil(ns.TrainerSkill(DUSKY))
	end)

	it("fills the unknown orange tier from the trainer", function()
		ns.lib.db.global.trainerSkill[DUSKY] = 175
		assert.equal("175 180 190 200", plain(ns.FormatSkillTiers({ 1, 180, 190, 200 }, nil, DUSKY)))
		assert.equal("? 180 190 200", plain(ns.FormatSkillTiers({ 1, 180, 190, 200 }, nil, GUARDIAN)))
	end)
end)

describe("RecipeLearnSkill", function()
	it("prefers requiredSkill", function()
		assert.equal(75, ns.RecipeLearnSkill({ requiredSkill = 75, difficulty = { 80, 90, 100, 110 } }))
	end)

	it("falls back to an anchored orange breakpoint", function()
		assert.equal(90, ns.RecipeLearnSkill({ difficulty = { 90, 115, 127, 140 } }))
	end)

	it("answers unknown for unanchored tiers rather than 1", function()
		assert.is_nil(ns.RecipeLearnSkill({ difficulty = { 1, 25, 37, 50 } }))
	end)

	it("keeps a real requiredSkill of 1", function()
		assert.equal(1, ns.RecipeLearnSkill({ requiredSkill = 1, difficulty = { 1, 30, 45, 60 } }))
	end)

	it("answers unknown with nothing to go on", function()
		assert.is_nil(ns.RecipeLearnSkill({}))
		assert.is_nil(ns.RecipeLearnSkill(nil))
	end)
end)
