---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ENGINEERING = 202

local RIFLE_SPELL, RIFLE_SCROLL = 22795, 18292

local ns, IL, lib, realGetProfessionDB

local function loadRealProfessionDB()
	local libs = env.libs
	if not libs.available("LibProfessionDB-1.0") then return nil end
	libs.load("LibProfessionDB-1.0")
	for _, file in ipairs({
		"Data/Vanilla/_core/Engineering.lua",
		"Data/Vanilla/_core/RecipeItems.lua",
		"Data/Vanilla/enUS/Engineering.lua",
		"Data/Vanilla/enUS/RecipeScrollPrefixes.lua",
	}) do
		local chunk = loadfile(libs.pathOf("LibProfessionDB-1.0", file))
		if not chunk then return nil end
		chunk("ProfessionDB", {})
	end
	return LibStub("LibProfessionDB-1.0", true)
end

setup(function()
	ns = env.initDb()
	env.loadModule("GUI/SharedWidgets.lua")
	IL = ns.ItemLink
	realGetProfessionDB = ns.GetProfessionDB
	lib = loadRealProfessionDB()
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	if lib then
		ns.GetProfessionDB = function() return lib end
		env.setRecipeDB(lib.recipes)
	end
end)

after_each(function() ns.GetProfessionDB = realGetProfessionDB end)

describe("the shipped data actually reaches this addon", function()
	it("has a ProfessionDB to talk to at all", function()
		assert.is_truthy(lib, "sibling ProfessionDB install not found — this "
			.. "spec cannot verify the integration and must not pass quietly")
	end)

	it("loaded recipe→scroll rows, not an empty table", function()
		local n = 0
		for _ in pairs(lib:GetRecipeItems()) do n = n + 1 end
		assert.is_true(n > 0, "ProfessionDB loaded ZERO recipe items — the "
			.. "shipped data files are registering against another library")
	end)

	it("loaded the localized scroll prefixes", function()
		assert.equal("Schematic: ", lib:GetRecipeScrollPrefix(ENGINEERING))
	end)
end)

describe("a recipe with a real scroll", function()
	it("resolves to the scroll item, not a synthetic record", function()
		local kind, itemId = IL.RecipeTooltipSource(ENGINEERING, RIFLE_SPELL)
		assert.equal("item", kind)
		assert.equal(RIFLE_SCROLL, itemId)
	end)

	it("resolves through the library even with no recipeDB fallback", function()
		env.setRecipeDB({})
		local itemId, isRankBook = IL.TeachingItem(ENGINEERING, RIFLE_SPELL)
		assert.equal(RIFLE_SCROLL, itemId)
		assert.is_false(isRankBook)
	end)

	it("resolves through recipeDB even with no library", function()
		ns.GetProfessionDB = function() return nil end
		local itemId = IL.TeachingItem(ENGINEERING, RIFLE_SPELL)
		assert.equal(RIFLE_SCROLL, itemId,
			"the meta.itemId fallback is dead — Wrath/Cata/Mists have nothing")
	end)
end)

describe("a recipe with no scroll", function()
	local trainerSpell

	setup(function()
		if not lib then return end
		for spellID in pairs(lib.recipes[ENGINEERING] or {}) do
			if not lib:GetRecipeItem(spellID) then trainerSpell = spellID break end
		end
	end)

	it("gets a scroll-SHAPED header with the real localized prefix", function()
		assert.is_truthy(trainerSpell, "no scroll-less Engineering recipe in the shipped data")
		local header = IL.ScrollHeader(ENGINEERING, trainerSpell, "Test Recipe", "Engineering")
		assert.equal("Schematic: Test Recipe", header)
	end)

	it("takes requiredSkill from the recipe, never from the scroll record", function()
		local scroll = lib:GetSyntheticRecipeScroll(trainerSpell)
		assert.is_truthy(scroll)
		assert.is_nil(scroll.requiredSkill)

		local _, requires = IL.ScrollHeader(ENGINEERING, trainerSpell, "Test Recipe", "Engineering")
		local skill = lib.recipes[ENGINEERING][trainerSpell].requiredSkill
		if skill and skill > 1 then
			assert.is_truthy(requires)
			assert.is_truthy(tostring(requires):find(tostring(skill), 1, true),
				"the Requires line must carry the recipe's own skill")
		else
			assert.is_nil(requires)
		end
	end)
end)
