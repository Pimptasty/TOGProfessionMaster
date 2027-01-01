---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, gdb
local ALCHEMY, TAILORING = 171, 197
local ME, MATE = "Testchar-Testrealm", "Bob-Testrealm"
local POTION, ELIXIR, BOLT = 2330, 2331, 2963

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
	env.loadModule("Modules/SyncLog.lua")
	env.loadModule("Modules/Price.lua")
	env.loadModule("Modules/ReagentWatch.lua")
	env.loadModule("Modules/AHScanner.lua")
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
	env.loadModule("Modules/Crafting/CraftQueue.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("GUI/MainWindow.lua")
	env.loadModule("GUI/BrowserTab.lua")
	env.loadModule("GUI/CooldownsTab.lua")
	env.loadModule("GUI/MissingRecipesTab.lua")
	env.loadModule("GUI/GuildTab.lua")
	env.loadModule("GUI/AHProfitTab.lua")
	env.loadModule("GUI/CraftingTab.lua")
	env.loadModule("GUI/ReagentTracker.lua")
end)

local function populate()
	env.spellsExist(POTION, ELIXIR, BOLT)
	env.setRecipeDB({
		[ALCHEMY]   = {
			[POTION] = { name = "Healing Potion", icon = 1, reagents = {},
			             craftedItemId = 929, requiredSkill = 60 },
			[ELIXIR] = { name = "Elixir of Fortitude", icon = 1, reagents = {},
			             craftedItemId = 3825, requiredSkill = 120 },
			[17187] = { name = "Transmute: Arcanite", icon = 1, requiredSkill = 275,
			            reagents = { [12359] = 1, [12363] = 1 }, craftedItemId = 12360 },
		},
		[TAILORING] = {
			[BOLT] = { name = "Bolt of Linen", icon = 1, reagents = {},
			           craftedItemId = 2996, requiredSkill = 1 },
		},
	})

	local tag = ns:GetCurrentGuildTag()
	gdb.recipes[ALCHEMY] = {
		[POTION] = { name = "R" .. POTION, icon = 1, crafters = { [MATE] = tag, [ME] = tag } },
		[ELIXIR] = { name = "R" .. ELIXIR, icon = 1, crafters = { [MATE] = tag } },
	}
	gdb.recipes[TAILORING] = {
		[BOLT] = { name = "R" .. BOLT, icon = 1, crafters = { [MATE] = tag } },
	}
	gdb.skills[ME]   = { [ALCHEMY] = { skillRank = 300, skillMax = 300 } }
	gdb.skills[MATE] = { [TAILORING] = { skillRank = 150, skillMax = 300 } }
	gdb.cooldowns[ME] = { [17187] = env.serverTime + 3600 }
	gdb.accountChars[ME] = true

	ns.lib.db.char.shoppingList = { [17187] = { quantity = 2, reagents = {} } }
end

before_each(function()
	env.installFrames()
	gdb = env.resetDb()
	env.roster({
		{ name = "Testchar", isOnline = true },
		{ name = "Bob",      isOnline = true },
	})
	ns.Print = function() end
	populate()
end)

local function drawTwice(tab, opts)
	local container = env.drawTab(tab, opts)
	tab:Draw(container)
	return container
end

local function rowCount(list)
	if type(list) ~= "table" then return 0 end
	local n = 0
	for _ in pairs(list) do n = n + 1 end
	return n
end

describe("every tab builds against real AceGUI, with data in it", function()
	it("Professions (BrowserTab) lists the guild's recipes", function()
		drawTwice(ns.BrowserTab)
		assert.is_true(rowCount(ns.BrowserTab._recipes) > 0)
	end)

	it("Professions reuses one recipe list across redraws", function()
		local container = env.drawTab(ns.BrowserTab)
		local first, host = ns.BrowserTab._rowList, ns.BrowserTab._rowListHost
		assert.is_not_nil(first)
		ns.BrowserTab:Draw(container)
		assert.equal(first, ns.BrowserTab._rowList)
		assert.equal(host, ns.BrowserTab._rowListHost)
		assert.equal(ns.BrowserTab._listSection.content, host:GetParent())
	end)

	it("Cooldowns lists a running cooldown", function()
		drawTwice(ns.CooldownsTab)
		local rows = ns.CooldownsTab._BuildRows(false, "mine")
		assert.is_true(rowCount(rows) > 0)
	end)

	it("Cooldowns creates no new frames when it redraws", function()
		local container = env.drawTab(ns.CooldownsTab)
		ns.CooldownsTab:RedrawTable(container)
		local list = ns.CooldownsTab._rowList
		local made, realCreate = 0, _G.CreateFrame
		_G.CreateFrame = function(...) made = made + 1; return realCreate(...) end
		local ok, err = pcall(ns.CooldownsTab.RedrawTable, ns.CooldownsTab, container)
		_G.CreateFrame = realCreate
		assert.is_true(ok, tostring(err))
		assert.is_true(#ns.CooldownsTab._BuildRows(false, "mine") > 0)
		assert.equal(0, made, "a redraw created raw frames")
		assert.equal(list, ns.CooldownsTab._rowList, "a redraw built a second list")
	end)

	it("Cooldowns' fixed columns leave the cooldown name at least 80 px at the tab's 720 minimum", function()
		env.drawTab(ns.CooldownsTab, { width = 660 })
		local fixed = 0
		for _, col in ipairs(ns.CooldownsTab._rowList.columns) do
			fixed = fixed + (col.width or 0)
		end
		assert.is_true(660 - 20 - fixed >= 80, ("fixed columns take %d of 640 px"):format(fixed))
	end)

	it("a pooled Cooldowns row shows nothing from the group row it drew before", function()
		local tab = ns.CooldownsTab
		env.drawTab(tab)
		local rl, host = tab._rowList, tab._rowListHost
		local now = env.serverTime
		local function shownText()
			local out = {}
			local function walk(f)
				for _, r in ipairs({ f:GetRegions() }) do
					if r.GetText and r:IsVisible() and r:GetText() then out[#out + 1] = r:GetText() end
				end
				for _, c in ipairs({ f:GetChildren() }) do walk(c) end
			end
			walk(host)
			return table.concat(out, "\n")
		end
		rl:SetData({ { expiresAt = now, shortName = "Bob", charKey = MATE,
			cdName = "Transmutes", isGroup = true, isTransmuteGroup = true,
			spellId = 17187, reagentItemId = 12359, reagentQty = 1 } })
		local before = shownText()
		assert.is_truthy(before:find("[+] Transmutes", 1, true))
		assert.is_truthy(before:find("INV_Letter_15", 1, true))

		rl:SetData({ { expiresAt = now, shortName = "Bob", charKey = MATE,
			cdName = "Salt Shaker", spellId = POTION } })
		local after = shownText()
		assert.is_truthy(after:find("Salt Shaker", 1, true))
		assert.is_nil(after:find("[+]", 1, true), "the group row's [+] survived")
		assert.is_nil(after:find("INV_Letter_15", 1, true), "the mail button survived")
	end)

	it("Missing Recipes lists what this character lacks", function()
		drawTwice(ns.MissingRecipesTab)
		assert.is_true(rowCount(ns.MissingRecipesTab._list) > 0)
	end)

	it("Missing Recipes hands its entries to the list, and its row tooltip carries the recipe block", function()
		local MR = ns.MissingRecipesTab
		ns.W:ClearDiagnostics()
		env.drawTab(MR)
		local rl = MR._rowList
		assert.is_truthy(rl)
		assert.equal(MR._list, rl.data)
		assert.is_true(MR._rowListHost:IsShown())

		local calls = {}
		local real = ns.ItemLink.AppendRecipeBlocks
		ns.ItemLink.AppendRecipeBlocks = function(_, profId, recipeId)
			calls[#calls + 1] = { profId = profId, recipeId = recipeId }
		end
		local entry = MR._list[1]
		local ok, err = pcall(rl.onRowEnter, entry, 1, rl, MR._rowListHost)
		ns.ItemLink.AppendRecipeBlocks = real
		assert.is_true(ok, err)
		assert.equal(1, #calls)
		assert.equal(entry.spellId, calls[1].recipeId)
		assert.equal(ALCHEMY, calls[1].profId)
		local diag = ns.W:Diagnostics()
		assert.equal(0, #diag, diag[1] and diag[1].message)
	end)

	it("Missing Recipes sorts through its own SortList when a header is clicked", function()
		local MR = ns.MissingRecipesTab
		env.drawTab(MR)
		local btn = MR._rowList._headerLabels.skill.btn
		local before = MR._sortAsc
		btn:GetScript("OnClick")(btn)
		assert.equal("skill", MR._sortCol)
		assert.equal(not before, MR._sortAsc)
		assert.equal(MR._list, MR._rowList.data)
	end)

	it("Missing Recipes hides the list when a refresh ends on a hint", function()
		local MR = ns.MissingRecipesTab
		env.drawTab(MR)
		assert.is_true(MR._rowListHost:IsShown())
		MR._searchText = "no recipe is called this"
		MR:RefreshList()
		MR._searchText = nil
		assert.equal(0, #MR._list)
		assert.is_false(MR._rowListHost:IsShown())
	end)

	it("Guild counts the profession coverage", function()
		drawTwice(ns.GuildTab)
		local list = ns.GuildTab:BuildCounts()
		local total = 0
		for _, e in ipairs(list) do total = total + (e.total or 0) end
		assert.is_true(total > 0)
	end)

	it("Profit Planner builds its rows", function()
		drawTwice(ns.AHProfitTab)
		assert.is_true(rowCount(ns.AHProfitTab._rows) > 0)
	end)

	it("Profit Planner hands its rows to one list that outlives the redraw", function()
		local PT = ns.AHProfitTab
		ns.W:ClearDiagnostics()
		env.drawTab(PT)
		local list, host = PT._list, PT._listHost
		assert.is_truthy(list)
		assert.equal(PT._rows, list.data)
		PT:RedrawCurrentTable()
		assert.equal(list, PT._list)
		assert.equal(host, PT._listHost)
		assert.equal(PT._rows, list.data)
		local diag = ns.W:Diagnostics()
		assert.equal(0, #diag, diag[1] and diag[1].message)
	end)

	it("Profit Planner sorts through its own SortRows when a header is clicked", function()
		local PT = ns.AHProfitTab
		env.drawTab(PT)
		local recipeHeader = PT._list._headerLabels.recipe.btn
		recipeHeader:GetScript("OnClick")(recipeHeader)
		assert.equal("recipe", PT._sortCol)
		assert.is_true(PT._sortAsc)
		recipeHeader:GetScript("OnClick")(recipeHeader)
		assert.is_false(PT._sortAsc)
		local data = PT._list.data
		for i = 2, #data do
			assert.is_true(data[i - 1].recipe:lower() >= data[i].recipe:lower())
		end
	end)

	it("Profit Planner gives its list host back to UIParent when the tab is released", function()
		local PT = ns.AHProfitTab
		local container = env.drawTab(PT)
		container:ReleaseChildren()
		assert.equal(UIParent, PT._listHost:GetParent())
		assert.is_false(PT._listHost:IsShown())
		assert.is_nil(PT._rows)
	end)

	it("Crafting builds against an open session", function()
		local crafting = env.tradeSkillSession("Alchemy", {
			{ name = "Alchemy", difficulty = "header" },
			{ name = "Healing Potion", available = 3,
			  reagents = { { name = "Peacebloom", need = 1, have = 5 } } },
		})
		assert.is_truthy(crafting)
		assert.is_true(ns.CraftingEngine:IsOpen())
		drawTwice(ns.CraftingTab)
		assert.is_true(env.countWidgets(ns.CraftingTab._container) > 1)
	end)
end)

describe("the Current release box on the drawn lists", function()
	local L, savedIdb, savedBT, savedMR
	local ELIXIR_ITEM = 3825
	local BT_FIELDS = {
		"_selectedProfId", "_selectedProfs", "_selectedTiers", "_viewMode", "_showAllRecipes", "_searchText",
	}
	local MR_FIELDS = {
		"_scope", "_charKey", "_profId", "_includeTrainer", "_canLearnOnly", "_showAll", "_vendorOnly", "_searchText",
	}

	local function save(tab, fields)
		local out = {}
		for _, f in ipairs(fields) do out[f] = tab[f] end
		return out
	end
	local function restore(tab, fields, saved)
		for _, f in ipairs(fields) do tab[f] = saved[f] end
	end

	before_each(function()
		L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")
		savedIdb = ns._itemDB
		savedBT, savedMR = save(ns.BrowserTab, BT_FIELDS), save(ns.MissingRecipesTab, MR_FIELDS)
		ns._itemDB = {
			IsReady        = function() return false end,
			HasReleaseData = function() return true end,
			IsItemReleased = function(_, id) if id == ELIXIR_ITEM then return false end end,
			GetSources     = function() return {} end,
		}
		ns.lib.db.profile.releasedOnly = nil
		gdb.recipes[ALCHEMY][ELIXIR] = nil
		ns.BrowserTab:InvalidateCache()
	end)

	after_each(function()
		ns._itemDB = savedIdb
		restore(ns.BrowserTab, BT_FIELDS, savedBT)
		restore(ns.MissingRecipesTab, MR_FIELDS, savedMR)
		ns.lib.db.profile.releasedOnly = nil
		ns.BrowserTab:InvalidateCache()
	end)

	local function has(list, field, id)
		for _, row in ipairs(list or {}) do if row[field] == id then return true end end
		return false
	end
	local function hint(tab) return tab._listSection.children[1].label:GetText() end

	it("filters Professions, and says why when it hides everything", function()
		local BT = ns.BrowserTab
		BT._selectedProfId, BT._selectedProfs, BT._selectedTiers = ALCHEMY, nil, nil
		BT._viewMode, BT._showAllRecipes, BT._searchText = "guild", true, ""
		env.drawTab(BT)
		assert.is_true(has(BT._recipes, "id", POTION))
		assert.is_false(has(BT._recipes, "id", ELIXIR))
		ns.RecipeGate:SetReleasedOnly(false)
		BT:RefreshList()
		assert.is_true(has(BT._recipes, "id", ELIXIR))
		ns.RecipeGate:SetReleasedOnly(true)
		BT._searchText = "Elixir"
		BT:RefreshList()
		assert.equal(L["AllUnreleased"], hint(BT))
		BT._searchText = "no recipe is called this"
		BT:RefreshList()
		assert.equal(L["NoMatchingRecipes"], hint(BT))
	end)

	it("filters Missing Recipes, and does not claim nothing is missing when it hides everything", function()
		local MR = ns.MissingRecipesTab
		MR._scope, MR._charKey, MR._includeTrainer = "personal", ME, true
		MR._canLearnOnly, MR._showAll, MR._vendorOnly, MR._searchText = false, false, false, nil
		for _, prof in ipairs({ ALCHEMY, "all" }) do
			MR._profId = prof
			ns.RecipeGate:SetReleasedOnly(true)
			env.drawTab(MR)
			assert.equal(0, #MR._list)
			assert.equal(L["AllUnreleased"], hint(MR))
			ns.RecipeGate:SetReleasedOnly(false)
			MR:RefreshList()
			assert.is_true(has(MR._list, "spellId", ELIXIR))
		end
	end)
end)

describe("every tab survives an empty guild", function()
	before_each(function()
		gdb = env.resetDb()
		env.setRecipeDB({})
		ns.lib.db.char.shoppingList = {}
	end)

	it("Professions (BrowserTab)", function()
		assert.has_no.errors(function() env.drawTab(ns.BrowserTab) end)
	end)

	it("Cooldowns", function()
		assert.has_no.errors(function() env.drawTab(ns.CooldownsTab) end)
	end)

	it("Missing Recipes", function()
		assert.has_no.errors(function() env.drawTab(ns.MissingRecipesTab) end)
	end)

	it("Guild", function()
		assert.has_no.errors(function() env.drawTab(ns.GuildTab) end)
	end)

	it("Profit Planner", function()
		assert.has_no.errors(function() env.drawTab(ns.AHProfitTab) end)
	end)

	it("Crafting", function()
		assert.has_no.errors(function() env.drawTab(ns.CraftingTab) end)
	end)
end)
