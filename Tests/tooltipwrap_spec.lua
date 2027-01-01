---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ALCHEMY = 171
local TRANSMUTE, POTION = 17187, 12360
local SCROLL = 12656

local ns, IL, Ace, realGetItemDB

setup(function()
	ns = env.initDb()
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
	env.loadModule("Modules/Price.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("Tooltip.lua")
	IL  = ns.ItemLink
	Ace = ns.lib
	realGetItemDB = ns.GetItemDB
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	env.setRecipeDB({
		[ALCHEMY] = {
			[TRANSMUTE] = { name = "Transmute: Arcanite", craftedItemId = POTION,
			                itemId = SCROLL, requiredSkill = 275,
			                difficulty = { 275, 300, 310, 320 } },
		},
	})
	ns.sourceDB = { [ALCHEMY] = { [TRANSMUTE] = { trainer = { [1234] = "" } } } }
	Ace.db.profile.tooltipRecipeDetails = "always"
end)

after_each(function()
	ns.sourceDB = {}
	Ace.db.profile.tooltipRecipeDetails = nil
	ns._recipeItemIndex = nil
	ns.GetItemDB = realGetItemDB
	ns._itemDB   = nil
end)

local function linesOf(tip)
	local out = {}
	for i = 1, tip:NumLines() do
		local line = tip:GetLine(i)
		out[#out + 1] = { text = tostring(line and line.left), wrap = line and line.wrap }
	end
	return out
end

local function renderBlock()
	local tip = _G.GameTooltip
	tip:ClearLines()
	tip._togpmRecipeBlock = nil
	tip._togpmBranded     = nil
	assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE),
		"the block did not render, so this file would assert nothing")
	return tip
end

describe("every line the recipe block adds wraps", function()
	it("renders something to check in the first place", function()
		local tip = renderBlock()
		assert.is_true(#linesOf(tip) >= 4)
	end)

	it("sets wrapText on all of them, with no exceptions", function()
		local tip = renderBlock()
		local unwrapped = {}
		for _, line in ipairs(linesOf(tip)) do
			if line.wrap ~= true then
				unwrapped[#unwrapped + 1] = line.text
			end
		end
		table.sort(unwrapped)
		assert.equal("", table.concat(unwrapped, " | "),
			"these lines cannot wrap, so each one can widen the whole tooltip")
	end)

	it("renders the source as a bare kind word, so it cannot be the wide line", function()
		ns.sourceDB = {
			[ALCHEMY] = { [TRANSMUTE] = { vendor = { [1234] = "Buzzek Bracketswing" } } },
		}
		local tip = renderBlock()
		local sourceLine
		for _, line in ipairs(linesOf(tip)) do
			if line.text:match("^%s+%a") and not line.text:find("%d") then
				sourceLine = sourceLine or line
			end
		end
		assert.is_not_nil(sourceLine, "no source line rendered")
		assert.is_nil(sourceLine.text:find("Buzzek", 1, true),
			"the NPC name reached the tooltip; this spec's premise needs revisiting")
		assert.is_true(sourceLine.wrap)
	end)
end)

describe("the tooltip defaults ship the feature ON", function()
	local DEFAULTS

	setup(function()
		DEFAULTS = ns.SETTINGS_DEFAULTS or (ns.lib and ns.lib.db
		           and ns.lib.db.defaults and ns.lib.db.defaults.profile)
	end)

	it("exposes the defaults table to assert against", function()
		assert.is_table(DEFAULTS)
	end)

	it("shows the crafters line without the player opting in", function()
		assert.is_true(DEFAULTS.tooltipShowCrafters)
	end)

	it("renders the recipe block on game tooltips even with RecipeMaster loaded", function()
		assert.equal("always", DEFAULTS.tooltipRecipeDetails)
	end)

	it("leaves the diagnostic IDs footer off", function()
		assert.is_false(DEFAULTS.tooltipShowIds)
	end)
end)
