---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, CT

local N = 60

local function session()
	local recipes = { { name = "Alchemy", difficulty = "header", available = 0 } }
	for i = 1, N do
		local name = ("Recipe %02d"):format(i)
		recipes[#recipes + 1] = { name = name, available = 1,
			link = ("|cffffffff|Hitem:%d::::::::60:::::|h[%s]|h|r"):format(5000 + i, name) }
	end
	env.tradeSkillSession("Alchemy", recipes)
end

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
	env.loadModule("Modules/Price.lua")
	env.loadModule("Modules/ReagentWatch.lua")
	env.loadModule("Modules/AHScanner.lua")
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
	env.loadModule("Modules/Crafting/CraftQueue.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("GUI/MainWindow.lua")
	env.loadModule("GUI/CraftingTab.lua")
	CT = ns.CraftingTab
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true } })
	ns.Print = function() end
	session()
	CT._sortCol, CT._sortAsc, CT._selIndex = nil, true, nil
	ns.GUI.ListScroll.Set("crafting", 0)
end)

local function target(n)
	local name = ("Recipe %02d"):format(n)
	for _, e in ipairs(ns.CraftingEngine:GetRecipeList()) do
		if e.kind == "recipe" and e.name == name then return e end
	end
	error("no recipe " .. name)
end

local function rowOf(e)
	for i, r in ipairs(CT._rows) do
		if r.kind == "recipe" and r.index == e.index then return i end
	end
end

local function jump(e)
	CT:RequestSelect(ns.CraftingEngine:GetOpenInfo().profId, e.recipeId)
	CT:FillList()
end

describe("the recipe list on screen", function()
	it("draws the category tree, with the header first", function()
		env.drawTab(CT)
		assert.equal(N + 1, #CT._rows)
		assert.equal("header", CT._rows[1].kind)
		local vis = CT._list.visibleRowCount or 0
		assert.is_true(vis > 5 and vis < N - 10, "visible rows: " .. vis)
	end)

	it("brings a recipe below the screen into view, two rows of context under it", function()
		env.drawTab(CT)
		local e = target(40)
		assert.is_truthy(e.recipeId)
		jump(e)
		assert.equal(e.index, CT._selIndex)
		assert.equal(e.index, CT._list:GetSelected().index)
		local vis = CT._list.visibleRowCount
		assert.equal(rowOf(e) - vis + 2, CT._list:GetScrollOffset())
	end)

	it("does not move a list that already shows the recipe", function()
		env.drawTab(CT)
		jump(target(2))
		assert.equal(0, CT._list:GetScrollOffset())
		assert.equal(target(2).index, CT._selIndex)
	end)

	it("scrolls UP to a recipe above the screen, two rows of context over it", function()
		env.drawTab(CT)
		CT._list:SetScrollOffset(35)
		assert.equal(35, CT._list:GetScrollOffset())
		local e = target(20)
		jump(e)
		assert.equal(e.index, CT._selIndex)
		assert.equal(rowOf(e) - 1 - 2, CT._list:GetScrollOffset())
	end)

	it("puts the list back where it was on the next draw", function()
		env.drawTab(CT)
		CT._list:SetScrollOffset(17)
		assert.equal(17, ns.GUI.ListScroll.Get("crafting"))
		env.drawTab(CT)
		assert.equal(17, CT._list:GetScrollOffset())
	end)

	it("keeps the scroll through a live refresh", function()
		env.drawTab(CT)
		CT._list:SetScrollOffset(12)
		CT:FillList()
		assert.equal(12, CT._list:GetScrollOffset())
	end)
end)

describe("sorting the recipe list", function()
	it("drops the category rows while sorted and brings them back on the third click", function()
		env.drawTab(CT)
		CT:OnSortChanged("name", true)
		assert.equal(N, #CT._rows)
		assert.equal("Recipe 60", CT._rows[1].name)
		CT:OnSortChanged(nil, nil)
		assert.equal("header", CT._rows[1].kind)
		assert.equal(N + 1, #CT._rows)
	end)
end)

describe("clicking a recipe row", function()
	it("selects it and highlights it", function()
		env.drawTab(CT)
		local e = target(3)
		CT._list.onRowClick(e, rowOf(e), CT._list, "LeftButton")
		assert.equal(e.index, CT._selIndex)
		assert.equal(e.index, CT._list:GetSelected().index)
		assert.is_truthy(CT._dpSel)
	end)

	it("ignores a click on a category row", function()
		env.drawTab(CT)
		CT._list.onRowClick(CT._rows[1], 1, CT._list, "LeftButton")
		assert.is_nil(CT._selIndex)
	end)
end)
