---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ALCHEMY, TRANSMUTE, POTION = 171, 17187, 12360

local ns, realAppend, calls

setup(function()
	ns = env.initDb()
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("Tooltip.lua")
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	env.setRecipeDB({
		[ALCHEMY] = { [TRANSMUTE] = { name = "Transmute", craftedItemId = POTION,
		                              difficulty = { 275, 300, 310, 320 } } },
	})
	calls = {}
	realAppend = ns.ItemLink.AppendRecipeBlocks
	ns.ItemLink.AppendRecipeBlocks = function(tooltip, profId, recipeId, craftedItemId)
		calls[#calls + 1] = { profId = profId, recipeId = recipeId, craftedItemId = craftedItemId }
		return realAppend(tooltip, profId, recipeId, craftedItemId)
	end
end)

after_each(function()
	ns.ItemLink.AppendRecipeBlocks = realAppend
	realAppend = nil
end)

describe("the Crafting tab", function()
	it("passes the recipe id through to the shared block", function()
		env.loadModule("GUI/CraftingTab.lua")
		local anchor = CreateFrame("Frame")
		ns.CraftingTab:ShowItemTooltip(anchor, 1, nil, TRANSMUTE)
		assert.equal(1, #calls, "ShowItemTooltip did not call the shared block")
		assert.equal(TRANSMUTE, calls[1].recipeId)
	end)

	it("still calls it on the index-based branch, which carries no item", function()
		env.loadModule("GUI/CraftingTab.lua")
		ns.CraftingTab:ShowItemTooltip(CreateFrame("Frame"), 7, nil, TRANSMUTE)
		assert.equal(TRANSMUTE, calls[1].recipeId)
	end)

	it("does not blow up when the row has no recipe id", function()
		env.loadModule("GUI/CraftingTab.lua")
		assert.has_no.errors(function()
			ns.CraftingTab:ShowItemTooltip(CreateFrame("Frame"), 1, nil, nil)
		end)
	end)
end)

describe("every tab that shows a recipe wires the shared block", function()
	local WIRED = {
		["GUI/MissingRecipesTab.lua"] = "private tooltip frame — the global hook cannot reach it",
		["GUI/CooldownsTab.lua"]      = "spell: hyperlink — carries no item",
		["GUI/AHProfitTab.lua"]       = "SetText fallback — carries no item",
		["GUI/CraftingTab.lua"]       = "trade-skill index — carries no item",
		["GUI/BrowserTab.lua"]        = "hand-built tooltip — carries no item",
	}

	for path, why in pairs(WIRED) do
		it(path .. " calls the shared block (" .. why .. ")", function()
			local f = assert(io.open(path, "r"), "missing source file: " .. path)
			local body = f:read("*a")
			f:close()
			assert.is_truthy(body:find("AppendRecipeBlocks", 1, true)
			                 or body:find("AppendRecipeDetails", 1, true),
				path .. " no longer renders the recipe block — that tab's recipes "
				.. "would silently show less than the same recipe does elsewhere")
		end)
	end
end)

describe("the resolver the wiring depends on", function()
	it("answers for a recipe id with no profession in hand", function()
		assert.equal(ALCHEMY, ns.ItemLink.ProfessionForRecipe(TRANSMUTE))
	end)
end)
