---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, B
local ALCHEMY = 171
local POTION  = 2330

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
	env.loadModule("Modules/Price.lua")
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("GUI/MainWindow.lua")
	B = env.loadModule("GUI/BrowserTab.lua").BrowserTab
	env.loadModule("GUI/CooldownsTab.lua")
end)

before_each(function()
	env.installFrames()
	local gdb = env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true } })
	env.spellsExist(POTION)
	env.setRecipeDB({
		[ALCHEMY] = { [POTION] = { name = "Healing Potion", icon = 1, reagents = {},
		                           craftedItemId = 929, requiredSkill = 60 } },
	})
	gdb.recipes[ALCHEMY] = {
		[POTION] = { name = "Healing Potion", icon = 1,
		             crafters = { ["Testchar-Testrealm"] = ns:GetCurrentGuildTag() } },
	}
	ns.Print = function() end
	B._showAllRecipes = false
	B._viewMode = "guild"
end)

after_each(function()
	B._showAllRecipes = false
	B._viewMode = "guild"
end)

local function openViewMenu()
	env.drawTab(B)
	local rec = B._toolbar and B._toolbar.view
	assert.is_truthy(rec and rec.box, "the View dropdown was not built")
	rec.box:GetScript("OnClick")(rec.box)
	local menu = ns.W._menus and ns.W._menus[1]
	assert.is_truthy(menu and menu:IsShown(), "the click opened no menu")
	return menu, rec
end

local function rowTexts(menu)
	local out = {}
	for _, row in ipairs(menu.rows or {}) do
		if row:IsShown() then
			out[#out + 1] = row._lagwItem and row._lagwItem.text or ""
		end
	end
	menu:Hide()
	return out
end

describe("the View dropdown offers exactly the modes it can honour", function()
	it("has no blank row when Show All Recipes is off", function()
		local rows = rowTexts(openViewMenu())
		assert.equal(2, #rows)
		for i, text in ipairs(rows) do
			assert.is_truthy(text ~= "",
				("row %d of the View dropdown is blank"):format(i))
		end
	end)

	it("gains the missing row when Show All Recipes is on", function()
		B._showAllRecipes = true
		local rows = rowTexts(openViewMenu())
		assert.equal(3, #rows)
		for i, text in ipairs(rows) do
			assert.is_truthy(text ~= "",
				("row %d of the View dropdown is blank"):format(i))
		end
	end)

	it("never offers a mode it has no label for", function()
		for _, showAll in ipairs({ false, true }) do
			B._showAllRecipes = showAll
			local menu, rec = openViewMenu()
			local items = rec.opts.items()
			for _, item in ipairs(items) do
				assert.is_truthy(item.value, "a menu item carries no value")
				assert.is_truthy(item.text and item.text ~= "",
					("the menu offered %q with no label"):format(tostring(item.value)))
			end
			assert.equal(#items, #rowTexts(menu))
		end
	end)

	it("drops a stale missing selection when the checkbox goes off", function()
		B._showAllRecipes = false
		B._viewMode = "missing"
		local menu, rec = openViewMenu()
		menu:Hide()
		assert.equal("guild", B._viewMode)
		assert.is_truthy(rec.box.label:GetText() ~= "",
			"the View box shows a blank selection")
	end)
end)

describe("the scope filter has one implementation, shared by both tabs", function()

	it("offers the same base modes and the same default in both tabs", function()
		local items, order = ns.UI.ScopeList()
		assert.same({ "guild", "mine" }, order)
		assert.is_truthy(items.guild)
		assert.is_truthy(items.mine)
		assert.equal("guild", ns.UI.SCOPE_DEFAULT)
		assert.equal(ns.UI.SCOPE_DEFAULT, ns.CooldownsTab._viewMode)
		assert.equal(ns.UI.SCOPE_DEFAULT, B._viewMode)
	end)

	it("appends extra modes in order and never keys one without a label", function()
		local items, order = ns.UI.ScopeList({
			{ key = "missing", label = "Show Missing" },
			{ key = "broken" },
		})
		assert.same({ "guild", "mine", "missing" }, order)
		assert.equal("Show Missing", items.missing)
		assert.is_nil(items.broken)
	end)

	local function code(path)
		local f = assert(io.open(path, "r"), "missing source file: " .. path)
		local body = f:read("*a")
		f:close()
		body = body:gsub("%-%-%[%[.-%]%]", " ")
		body = body:gsub("%-%-[^\n]*", " ")
		return body
	end

	local TABS = { "GUI/BrowserTab.lua", "GUI/CooldownsTab.lua" }

	for _, path in ipairs(TABS) do
		it(path .. " builds its View dropdown from UI.ScopeList", function()
			assert.is_truthy(code(path):find("UI.ScopeList", 1, true),
				path .. " no longer routes through addon.UI.ScopeList — its scope "
				.. "options can now disagree with the other tab's, which is exactly "
				.. "what docs/AUDIT.md finding 2 describes")
		end)

		it(path .. " does not re-inline the base order array", function()
			local body = code(path):gsub("%s+", "")
			assert.is_nil(body:find('{"guild","mine"}', 1, true),
				path .. " writes its own { \"guild\", \"mine\" } order. That belongs "
				.. "to addon.UI.ScopeList alone.")
		end)
	end
end)
