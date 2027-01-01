---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, IL
local ALCHEMY = 171
local TRANSMUTE_SPELL, SCROLL_ITEM = 17187, 12656
local TRAINER_SPELL = 2259
local RANK_BOOK_SPELL, RANK_BOOK_ITEM = 7732, 16083

setup(function()
	ns = env.initDb()
	env.loadModule("GUI/SharedWidgets.lua")
	IL = ns.ItemLink
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	ns._profDB = nil
	env.setRecipeDB({})
end)

after_each(function() ns._profDB = nil end)

local function itemDBWith(map, rankBooks)
	ns._profDB = {
		GetRecipeItem = function(_, spellID)
			local id = map[spellID]
			if not id then return nil, false end
			return id, (rankBooks or {})[spellID] == true
		end,
	}
end

local function professionDBWith(recipeId, fields, profId)
	env.setRecipeDB({ [profId or ALCHEMY] = { [recipeId] = fields } })
end

describe("TeachingItem — where the answer comes from", function()
	it("uses ItemDB's DBC-derived mapping when it has one", function()
		itemDBWith({ [TRANSMUTE_SPELL] = SCROLL_ITEM })
		assert.equal(SCROLL_ITEM, (IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)))
	end)

	it("keys on the recipe's SPELL id, which is how ProfessionDB keys recipes", function()
		local asked = {}
		ns._profDB = { GetRecipeItem = function(_, id) asked[#asked + 1] = id end }
		IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)
		assert.same({ TRANSMUTE_SPELL }, asked)
	end)

	it("falls back to ProfessionDB where ItemDB has no data for the flavour", function()
		itemDBWith({})
		professionDBWith(TRANSMUTE_SPELL, { name = "Transmute", itemId = SCROLL_ITEM })
		assert.equal(SCROLL_ITEM, (IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)))
	end)

	it("prefers ItemDB over ProfessionDB when the two disagree", function()
		itemDBWith({ [TRANSMUTE_SPELL] = SCROLL_ITEM })
		professionDBWith(TRANSMUTE_SPELL, { name = "Transmute", itemId = 99999 })
		assert.equal(SCROLL_ITEM, (IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)))
	end)

	it("works with no ItemDB installed at all", function()
		ns._profDB = false
		professionDBWith(TRANSMUTE_SPELL, { name = "Transmute", itemId = SCROLL_ITEM })
		assert.equal(SCROLL_ITEM, (IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)))
	end)

	it("survives an older ItemDB without GetRecipeItem", function()
		ns._profDB = {}
		professionDBWith(TRANSMUTE_SPELL, { name = "Transmute", itemId = SCROLL_ITEM })
		assert.equal(SCROLL_ITEM, (IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)))
	end)
end)

describe("TeachingItem — nil is an answer, not a failure", function()
	it("returns nil for a trainer-taught recipe", function()
		itemDBWith({})
		professionDBWith(TRAINER_SPELL, { name = "Apprentice Alchemy" })
		assert.is_nil((IL.TeachingItem(ALCHEMY, TRAINER_SPELL)))
	end)

	it("returns nil rather than raising without a recipe id", function()
		assert.is_nil((IL.TeachingItem(ALCHEMY, nil)))
	end)

	it("treats a zero itemId in ProfessionDB as absent", function()
		itemDBWith({})
		professionDBWith(TRANSMUTE_SPELL, { name = "Transmute", itemId = 0 })
		assert.is_nil((IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)))
	end)

	it("does not need a profession id to use ItemDB", function()
		itemDBWith({ [TRANSMUTE_SPELL] = SCROLL_ITEM })
		assert.equal(SCROLL_ITEM, (IL.TeachingItem(nil, TRANSMUTE_SPELL)))
	end)
end)

describe("TeachingItem — skill-rank books", function()
	it("flags a rank book so a recipe list can exclude it", function()
		itemDBWith({ [RANK_BOOK_SPELL] = RANK_BOOK_ITEM }, { [RANK_BOOK_SPELL] = true })
		local itemId, isRankBook = IL.TeachingItem(ALCHEMY, RANK_BOOK_SPELL)
		assert.equal(RANK_BOOK_ITEM, itemId)
		assert.is_true(isRankBook)
	end)

	it("reports false for an ordinary recipe scroll", function()
		itemDBWith({ [TRANSMUTE_SPELL] = SCROLL_ITEM })
		local _, isRankBook = IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)
		assert.is_false(isRankBook)
	end)

	it("reports false, never nil, on the ProfessionDB fallback", function()
		itemDBWith({})
		professionDBWith(TRANSMUTE_SPELL, { name = "Transmute", itemId = SCROLL_ITEM })
		local _, isRankBook = IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)
		assert.is_false(isRankBook)
	end)
end)

describe("what this means for the tooltip swap", function()
	it("resolves a link for the scroll, never for the crafted item", function()
		itemDBWith({ [TRANSMUTE_SPELL] = SCROLL_ITEM })
		professionDBWith(TRANSMUTE_SPELL, {
			name = "Transmute: Arcanite", itemId = SCROLL_ITEM, craftedItemId = 12360,
		})
		local teaching = IL.TeachingItem(ALCHEMY, TRANSMUTE_SPELL)
		local crafted  = ns:GetRecipeCraftedItemId(ALCHEMY, TRANSMUTE_SPELL)
		assert.equal(SCROLL_ITEM, teaching)
		assert.is_not.equal(teaching, crafted)
	end)
end)

describe("ScrollHeader — the hand-built tooltip opens like a real scroll", function()
	local LEATHER, PROFNAME = 165, "Leatherworking"

	it("uses LibItemDB's localized prefix, never a hardcoded one", function()
		ns._profDB = {
			GetSyntheticRecipeScroll = function(_, id)
				if id ~= TRAINER_SPELL then return nil end
				return { prefix = "Plans: ", professionID = LEATHER, requiredSkill = 200 }
			end,
		}
		local title = IL.ScrollHeader(LEATHER, TRAINER_SPELL, "Barbaric Shoulders", PROFNAME)
		assert.equal("Plans: Barbaric Shoulders", title)
	end)

	it("honours a locale whose prefix is not 'Word: '", function()
		ns._profDB = {
			GetSyntheticRecipeScroll = function()
				return { prefix = "Plans : ", professionID = LEATHER }
			end,
		}
		local title = IL.ScrollHeader(LEATHER, TRAINER_SPELL, "Épaulières", PROFNAME)
		assert.equal("Plans : Épaulières", title)
	end)

	it("takes the required skill from ProfessionDB, not from ItemDB", function()
		ns._profDB = {
			GetSyntheticRecipeScroll = function()
				return { prefix = "Plans: ", professionID = LEATHER, requiredSkill = 1 }
			end,
		}
		professionDBWith(TRAINER_SPELL, { name = "Barbaric Shoulders", requiredSkill = 200 }, LEATHER)
		local _, requires = IL.ScrollHeader(LEATHER, TRAINER_SPELL, "Barbaric Shoulders", PROFNAME)
		assert.equal("Requires Leatherworking (200)", requires)
	end)

	it("omits the line entirely rather than printing a skill of 1", function()
		ns._profDB = {
			GetSyntheticRecipeScroll = function()
				return { prefix = "Plans: ", professionID = LEATHER, requiredSkill = 1 }
			end,
		}
		professionDBWith(TRAINER_SPELL, { name = "Thing", requiredSkill = 1 }, LEATHER)
		local _, requires = IL.ScrollHeader(LEATHER, TRAINER_SPELL, "Thing", PROFNAME)
		assert.is_nil(requires)
	end)

	it("omits the line when ProfessionDB has no skill for the recipe", function()
		ns._profDB = {
			GetSyntheticRecipeScroll = function()
				return { prefix = "Plans: ", professionID = LEATHER, requiredSkill = 200 }
			end,
		}
		professionDBWith(TRAINER_SPELL, { name = "Thing" }, LEATHER)
		local _, requires = IL.ScrollHeader(LEATHER, TRAINER_SPELL, "Thing", PROFNAME)
		assert.is_nil(requires)
	end)

	it("falls back to the old Profession: Name form with no prefix available", function()
		ns._profDB = false
		local title = IL.ScrollHeader(LEATHER, TRAINER_SPELL, "Barbaric Shoulders", PROFNAME)
		assert.equal("Leatherworking: Barbaric Shoulders", title)
	end)

	it("falls back again to the bare name when there is no profession either", function()
		ns._profDB = false
		local title = IL.ScrollHeader(nil, TRAINER_SPELL, "Barbaric Shoulders", nil)
		assert.equal("Barbaric Shoulders", title)
	end)

	it("returns nothing without a recipe name", function()
		local title, requires = IL.ScrollHeader(LEATHER, TRAINER_SPELL, nil, PROFNAME)
		assert.is_nil(title)
		assert.is_nil(requires)
	end)

	it("uses the profession-wide prefix for a recipe with no synthetic record", function()
		ns._profDB = {
			GetSyntheticRecipeScroll = function() return nil end,
			GetRecipeScrollPrefix    = function(_, id) return id == LEATHER and "Pattern: " or nil end,
		}
		local title = IL.ScrollHeader(LEATHER, TRANSMUTE_SPELL, "Thing", PROFNAME)
		assert.equal("Pattern: Thing", title)
	end)
end)
