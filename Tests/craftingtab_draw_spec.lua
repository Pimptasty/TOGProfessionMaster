-- GUI/CraftingTab.lua with a live trade-skill session.
--
-- The Crafting tab is the largest file in the addon and was the least covered,
-- for one reason: on Classic there is exactly one way to get a trade-skill
-- session — cast the profession — so none of it runs without one. With the
-- session faked, the whole tab becomes reachable: the recipe list, the detail
-- panel with its reagent rows, the queue panel, and selecting a recipe.
--
-- Smoke by design. What these catch is the class that actually happens in this
-- file — a nil reagent, a renamed field, an anchor to a frame that no longer
-- exists — and they catch it here rather than in front of a player who has
-- just opened their profession.

---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, CT

local RECIPES = {
	{ name = "Alchemy",             difficulty = "header", available = 0 },
	{ name = "Healing Potion",      available = 5, reagents = {
		{ name = "Peacebloom", need = 1, have = 20 },
		{ name = "Silverleaf", need = 1, have = 3  },
	} },
	{ name = "Elixir of Fortitude", available = 0, reagents = {
		{ name = "Goldthorn",  need = 2, have = 0  },
	} },
}

setup(function()
	ns = env.initDb()
	CT = env.loadCraftingTab()
end)

-- WoW Forever: the tab click opens the profession before the redraw
-- (CraftingTab:OpenBeforeDraw), logged as "tab-early" (in game 2026-12-05).
describe("OpenBeforeDraw", function()
	local E, saved, calls
	local KEYS = { "UsesModernAPI", "GetOpenInfo", "GetKnownProfessions", "OpenProfession" }
	before_each(function()
		E, saved, calls = ns.CraftingEngine, {}, {}
		for _, k in ipairs(KEYS) do saved[k] = E[k] end
		E.GetOpenInfo = function() return nil end
		E.GetKnownProfessions = function()
			return { { name = "Leatherworking", castName = "Leatherworking", profId = 165, rank = 1, max = 75 } }
		end
		E.OpenProfession = function(_, name, how) calls[#calls + 1] = { name, how }; return false, "blocked" end
		CT._pendingSelect, CT._earlyBlocked, CT._autoOpenOnUserNav = nil, nil, true
	end)
	after_each(function()
		for _, k in ipairs(KEYS) do E[k] = saved[k] end
		CT._earlyBlocked, CT._autoOpenOnUserNav = nil, nil
	end)

	it("opens the saved profession as tab-early and stops Draw opening it again", function()
		E.UsesModernAPI = function() return true end
		CT:OpenBeforeDraw()
		assert.equal(1, #calls)
		assert.equal("Leatherworking", calls[1][1])
		assert.equal("tab-early", calls[1][2])
		assert.is_nil(CT._autoOpenOnUserNav)
		assert.is_true(CT._earlyBlocked)
	end)

	it("does nothing on a classic client, where Draw keeps the open", function()
		E.UsesModernAPI = function() return false end
		CT:OpenBeforeDraw()
		assert.equal(0, #calls)
		assert.is_true(CT._autoOpenOnUserNav)
	end)

	it("does nothing when a profession is already open", function()
		E.UsesModernAPI = function() return true end
		E.GetOpenInfo = function() return { profId = 165, name = "Leatherworking" } end
		CT:OpenBeforeDraw()
		assert.equal(0, #calls)
	end)
end)

describe("the Crafting tab's secure click target", function()
	local E, MW, saved, calls, selected, realLockdown, tab
	local KEYS = { "UsesModernAPI", "GetOpenInfo", "GetKnownProfessions", "OpenProfession" }
	local SECURE_FLAG = "_secureTabClick"

	local function fakeTabGroup()
		tab = _G.CreateFrame("Button", nil, _G.UIParent)
		tab.value = "crafting"
		tab:SetPoint("TOPLEFT", _G.UIParent, "TOPLEFT", 200, -50)
		tab:SetSize(90, 24)
		tab:Show()
		return {
			tabs = { tab },
			SelectTab = function(_, value)
				selected[#selected + 1] = value
				selected.secureFlag = CT[SECURE_FLAG]
				if value == "crafting" then
					CT._autoOpenOnUserNav = true
					CT:OpenBeforeDraw()
				end
			end,
		}
	end

	before_each(function()
		E, MW, saved, calls, selected = ns.CraftingEngine, ns.MainWindow, {}, {}, {}
		for _, k in ipairs(KEYS) do saved[k] = E[k] end
		realLockdown = _G.InCombatLockdown
		E.UsesModernAPI = function() return true end
		E.GetOpenInfo = function() return nil end
		E.GetKnownProfessions = function()
			return { { name = "Mining", castName = "Smelting", profId = 186, rank = 1, max = 75 } }
		end
		E.OpenProfession = function(_, name, how) calls[#calls + 1] = { name, how }; return true end
		E._forceTakeoverOnce, E._ownOpenAt = false, nil
		CT._pendingSelect, CT._secureTabClick, CT._tabSecureEntry, CT._tabOverlayPending = nil, nil, nil, nil
		MW.frame, MW.activeTab, MW.tabs = {}, "browser", fakeTabGroup()
	end)

	after_each(function()
		for _, k in ipairs(KEYS) do E[k] = saved[k] end
		_G.InCombatLockdown = realLockdown
		if CT._tabOverlay then CT._tabOverlay:Detach() end
		MW.frame, MW.activeTab, MW.tabs = nil, nil, nil
		E._forceTakeoverOnce, E._tabDriven, E._ownOpenAt = false, false, nil
		CT._autoOpenOnUserNav, CT._earlyBlocked = nil, nil
	end)

	it("lies invisibly over the Crafting tab, the tab's size, on WoW Forever", function()
		local btn = CT:AttachTabOverlay()
		assert.is_truthy(btn)
		assert.equal(btn, CT._tabOverlay)
		assert.equal(0, btn:GetAlpha())
		assert.is_true(btn:IsShown())
		assert.is_near(tab:GetLeft(), btn:GetLeft(), 0.01)
		assert.is_near(tab:GetRight(), btn:GetRight(), 0.01)
		assert.is_near(tab:GetTop(), btn:GetTop(), 0.01)
		assert.is_near(tab:GetBottom(), btn:GetBottom(), 0.01)
	end)

	it("asks the library to draw nothing and cover the whole tab", function()
		assert.is_true(CT:LibraryFitsOverlay())
		local realCreate = ns.W.CreateSecureOverlayButton
		local seen
		ns.W.CreateSecureOverlayButton = function(self_, panel, opts)
			seen = opts
			return realCreate(self_, panel, opts)
		end
		local ok, err = pcall(function() CT:AttachTabOverlay() end)
		ns.W.CreateSecureOverlayButton = realCreate
		assert(ok, err)
		assert.is_true(seen.invisible)
		assert.is_true(seen.fit)
		assert.equal(0, CT._tabOverlay:GetAlpha())
	end)

	it("makes itself invisible and the tab's size before LibAceGUIWidgets MINOR 60", function()
		local realFits = CT.LibraryFitsOverlay
		CT.LibraryFitsOverlay = function() return false end
		local ok, err = pcall(function()
			local btn = CT:AttachTabOverlay()
			btn:SetAlpha(1)
			CT:AdoptTabOverlay(btn)
			assert.equal(0, btn:GetAlpha())
			tab:SetSize(150, 24)
			CT:SyncTabOverlay()
			assert.is_near(150, btn:GetWidth(), 0.01)
		end)
		CT.LibraryFitsOverlay = realFits
		assert(ok, err)
	end)

	it("is never a child of the tab or the window", function()
		local btn = CT:AttachTabOverlay()
		local f = btn:GetParent()
		while f do
			assert.are_not.equal(tab, f)
			f = f:GetParent()
		end
	end)

	it("acts on the button's release only, whatever ActionButtonUseKeyDown says", function()
		local btn = CT:AttachTabOverlay()
		assert.is_false(btn:GetAttribute("useOnKeyDown"))
	end)

	it("is not built on a client with the classic trade-skill API", function()
		E.UsesModernAPI = function() return false end
		CT._tabOverlay = nil
		assert.is_nil(CT:AttachTabOverlay())
	end)

	it("hides while the Crafting tab is the one shown", function()
		local btn = CT:AttachTabOverlay()
		MW.activeTab = "crafting"
		CT:SyncTabOverlay()
		assert.is_false(btn:IsShown())
		MW.activeTab = "browser"
		CT:SyncTabOverlay()
		assert.is_true(btn:IsShown())
	end)

	it("follows the tab when it grows", function()
		local btn = CT:AttachTabOverlay()
		tab:SetSize(130, 24)
		CT:SyncTabOverlay()
		assert.is_near(130, btn:GetWidth(), 0.01)
		assert.is_near(tab:GetRight(), btn:GetRight(), 0.01)
	end)

	it("casts the saved profession's spell on the click and claims the show", function()
		local btn = CT:AttachTabOverlay()
		btn:GetScript("PreClick")(btn, "LeftButton", false)
		assert.equal("spell", btn:GetAttribute("type"))
		assert.equal("Smelting", btn:GetAttribute("spell"))
		assert.is_true(E._forceTakeoverOnce)
		assert.is_true(E._tabDriven)
		assert.is_truthy(E._ownOpenAt)
	end)

	it("then logs it as tab-secure, switches to the tab and does not open it again", function()
		local btn = CT:AttachTabOverlay()
		btn:GetScript("PreClick")(btn, "LeftButton", false)
		btn:GetScript("PostClick")(btn, "LeftButton", false)
		assert.is_nil(btn:GetAttribute("type"))
		assert.is_nil(btn:GetAttribute("spell"))
		local rec = E._openLog[#E._openLog]
		assert.equal("tab-secure", rec.how)
		assert.equal(186, rec.skillLine)
		assert.equal("crafting", selected[1])
		assert.equal(1, #selected)
		assert.equal(0, #calls)
		assert.is_nil(CT._autoOpenOnUserNav)
		assert.is_true(selected.secureFlag)
		assert.is_nil(CT[SECURE_FLAG])
	end)

	it("only switches tabs when a profession is already open", function()
		E.GetOpenInfo = function() return { profId = 186, name = "Mining" } end
		local btn = CT:AttachTabOverlay()
		local before = #E._openLog
		btn:GetScript("PreClick")(btn, "LeftButton", false)
		assert.is_nil(btn:GetAttribute("type"))
		btn:GetScript("PostClick")(btn, "LeftButton", false)
		assert.equal(before, #E._openLog)
		assert.equal("crafting", selected[1])
		assert.equal(1, #selected)
	end)

	it("sets nothing on the button in combat", function()
		local btn = CT:AttachTabOverlay()
		_G.InCombatLockdown = function() return true end
		btn:GetScript("PreClick")(btn, "LeftButton", false)
		assert.is_nil(btn:GetAttribute("type"))
		assert.is_false(E._forceTakeoverOnce)
	end)

	it("lights the tab's highlight while the pointer is over it", function()
		local btn = CT:AttachTabOverlay()
		local lit = {}
		tab.LockHighlight = function() lit[#lit + 1] = "lock" end
		tab.UnlockHighlight = function() lit[#lit + 1] = "unlock" end
		btn:GetScript("OnEnter")(btn)
		btn:GetScript("OnLeave")(btn)
		assert.same({ "lock", "unlock" }, lit)
	end)
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true } })
	ns.Print = function() end
	env.tradeSkillSession("Alchemy", RECIPES)
	-- Guard the fixture itself: if the engine does not believe a session is
	-- open, the tab renders its "open a profession" state and every test below
	-- passes while covering nothing. That is how the first version of this file
	-- moved coverage by 2%.
	assert.is_true(ns.CraftingEngine:IsOpen())
	assert.is_truthy(ns.CraftingEngine:GetOpenInfo())
	assert.is_true(#ns.CraftingEngine:GetKnownProfessions() > 0)
end)

-- The addon's own Print goes back (not whatever an earlier file left in
-- ns.Print), so a later spec file prints through the real one.
after_each(function()
	ns.Print = env.addonPrint
end)

describe("the Crafting tab with a profession open", function()
	it("builds the whole tab", function()
		local container = env.drawTab(CT)
		assert.is_true(env.countWidgets(container) > 0)
	end)

	it("builds again on a redraw, against the widgets it just released", function()
		local container = env.drawTab(CT)
		assert.has_no.errors(function() CT:Draw(container) end)
	end)

	it("fills its recipe list from the open session", function()
		env.drawTab(CT)
		assert.has_no.errors(function() CT:FillList() end)
	end)

	it("survives a session with nothing in it", function()
		-- Casting a profession you have no recipes for, and the empty state
		-- most likely to hit an unguarded index.
		env.tradeSkillSession("Alchemy", {})
		assert.has_no.errors(function() env.drawTab(CT) end)
	end)

	it("survives no session at all", function()
		-- The tab can be opened from the main window without any profession
		-- being cast, which is the state a first-time user lands in.
		_G.GetTradeSkillLine = function() return nil end
		_G.GetNumTradeSkills = function() return 0 end
		assert.has_no.errors(function() env.drawTab(CT) end)
	end)
end)

describe("selecting a recipe", function()
	it("shows the detail panel for a craftable recipe", function()
		env.drawTab(CT)
		assert.has_no.errors(function() CT:RequestSelect(171, 2) end)
		assert.has_no.errors(function() CT:RefreshDetail() end)
	end)

	it("shows one a reagent is missing for", function()
		-- available = 0 with an unmet reagent: the branch that greys the Craft
		-- button and colours the shortfall.
		env.drawTab(CT)
		CT:RequestSelect(171, 3)
		assert.has_no.errors(function() CT:RefreshDetail() end)
	end)

	it("refreshes the detail panel repeatedly", function()
		-- It re-renders on every bag change, so it runs constantly while a
		-- player crafts.
		env.drawTab(CT)
		CT:RequestSelect(171, 2)
		assert.has_no.errors(function()
			for _ = 1, 3 do CT:RefreshDetail() end
		end)
	end)

	it("changes the quantity without rebuilding the tab", function()
		env.drawTab(CT)
		CT:RequestSelect(171, 2)
		assert.has_no.errors(function()
			CT:SetQty(5)
			CT:RefreshDetail()
		end)
	end)
end)

-- The reagents under a selected recipe are a LibAceGUIWidgets RowList
-- (CT._dpReagList) since v1.2.0; these read what its columns draw.
describe("the detail panel's reagent list", function()
	local function pick(index)
		env.drawTab(CT)
		CT._selIndex = index
		CT:RefreshDetail()
		assert.equal(index, CT._selIndex)
	end

	local function cell(key, e)
		for _, col in ipairs(CT._dpReagList.columns) do
			if col.key == key then return col.format(nil, e) end
		end
		error("no column " .. key)
	end

	local function column(key)
		for _, col in ipairs(CT._dpReagList.columns) do
			if col.key == key then return col end
		end
	end

	it("draws one row per reagent, the needed count before the name", function()
		pick(2)
		local data = CT._dpReagList.data
		assert.equal(2, #data)
		assert.is_truthy(cell("name", data[1]):find("1x ", 1, true))
		assert.is_truthy(cell("name", data[1]):find("Peacebloom", 1, true))
		assert.is_truthy(cell("name", data[2]):find("Silverleaf", 1, true))
	end)

	it("shows bags / bank, green when they cover the need", function()
		pick(2)
		local cnt = cell("cnt", CT._dpReagList.data[1])
		assert.is_truthy(cnt:find("20/0", 1, true))
		assert.is_truthy(cnt:find("ff40c040", 1, true))
		assert.is_false(CT._dpMiss:IsShown())
	end)

	it("shows a short reagent in red and flags Missing Materials", function()
		pick(3)
		local cnt = cell("cnt", CT._dpReagList.data[1])
		assert.is_truthy(cnt:find("0/0", 1, true))
		assert.is_truthy(cnt:find("ffff4040", 1, true))
		assert.is_true(CT._dpMiss:IsShown())
	end)

	it("replaces the rows when another recipe is picked", function()
		pick(2)
		assert.equal(2, #CT._dpReagList.data)
		CT._selIndex = 3
		CT:RefreshDetail()
		assert.equal(1, #CT._dpReagList.data)
		assert.is_truthy(cell("name", CT._dpReagList.data[1]):find("Goldthorn", 1, true))
	end)

	it("sizes itself to its rows, so the panel can shrink to fit", function()
		pick(2)
		local two = CT._dpReagHost:GetHeight()
		CT._selIndex = 3
		CT:RefreshDetail()
		local one = CT._dpReagHost:GetHeight()
		assert.is_true(two > one, ("two rows %s, one row %s"):format(two, one))
	end)

	it("hides the list when nothing is selected", function()
		pick(2)
		CT._selIndex = nil
		CT:RefreshDetail()
		assert.is_false(CT._dpReagHost:IsShown())
	end)

	it("heads its name and cost columns, each with its explanation", function()
		pick(2)
		local L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")
		assert.equal(L["CraftReagents"], column("name").header)
		assert.equal(L["CraftReagentsDesc"], column("name").headerTip)
		assert.equal(L["CraftColCostHdr"], column("cost").header)
		assert.equal(L["CraftColCostHdrDesc"], column("cost").headerTip)
	end)
end)

describe("the detail panel's crafting station line", function()
	local E, tools, realModern, realT

	before_each(function()
		E = ns.CraftingEngine
		tools = { [2] = { "Loom", nil, "Blacksmith Hammer", 1, n = 4 } }
		realModern, realT = E.UsesModernAPI, _G.C_TradeSkillUI
		local function read(i)
			local t = tools[i]
			if t then return unpack(t, 1, t.n) end
		end
		_G.GetTradeSkillTools = read
		_G.GetCraftSpellFocus = function(i)
			if i == 2 then return "Runed Copper Rod", false end
		end
	end)

	after_each(function()
		_G.GetTradeSkillTools, _G.GetCraftSpellFocus = nil, nil
		E.UsesModernAPI, _G.C_TradeSkillUI = realModern, realT
		E._isCraftWindow = false
	end)

	local function pick(index)
		env.drawTab(CT)
		CT._selIndex = index
		CT:RefreshDetail()
		assert.equal(index, CT._selIndex)
	end

	it("names what the recipe needs, red for what is not there", function()
		pick(2)
		assert.is_true(CT._dpReq:IsShown())
		assert.equal("|cffaaaaaaRequires: |r|cffff4040Loom|r, Blacksmith Hammer", CT._dpReq:GetText())
	end)

	it("is hidden for a recipe that needs no station, and with nothing selected", function()
		pick(2)
		CT._selIndex = 3
		CT:RefreshDetail()
		assert.is_false(CT._dpReq:IsShown())
		pick(2)
		CT._selIndex = nil
		CT:RefreshDetail()
		assert.is_false(CT._dpReq:IsShown())
	end)

	it("turns white when the player walks up to the station", function()
		pick(2)
		tools[2] = { "Loom", 1, n = 2 }
		CT._detailPanel:GetScript("OnUpdate")(CT._detailPanel, 0.6)
		assert.equal("|cffaaaaaaRequires: |rLoom", CT._dpReq:GetText())
	end)

	it("adds its height to the panel", function()
		_G.GetTradeSkillTools = nil
		RECIPES[2].reagents[3] = { name = "A", need = 1, have = 1 }
		for i = 4, 9 do RECIPES[2].reagents[i] = { name = "R" .. i, need = 1, have = 1 } end
		pick(2)
		local without = CT._detailH
		_G.GetTradeSkillTools = function() return "Loom", 1 end
		CT:RefreshDetail()
		local with = CT._detailH
		for i = 9, 3, -1 do RECIPES[2].reagents[i] = nil end
		assert.is_true(with >= without + 17, ("without %s, with %s"):format(without, with))
	end)

	it("reads the Craft window's own call for Enchanting", function()
		E._isCraftWindow = true
		assert.same({ { name = "Runed Copper Rod", met = false } }, E:GetRequirements(2))
		assert.same({}, E:GetRequirements(3))
	end)

	it("reads C_TradeSkillUI by recipe id on WoW Forever", function()
		E.UsesModernAPI = function() return true end
		local asked
		_G.C_TradeSkillUI = { GetRecipeRequirements = function(id)
			asked = id
			return { { name = "Sewing Machine", type = 0, met = false }, { name = "Scissors", type = 1, met = true } }
		end }
		assert.same({ { name = "Sewing Machine", met = false }, { name = "Scissors", met = true } },
			E:GetRequirements(3915))
		assert.equal(3915, asked)
	end)

	it("is empty with no profession open or on a client without the call", function()
		_G.GetTradeSkillTools = nil
		assert.same({}, E:GetRequirements(2))
		assert.same({}, E:GetRequirements(nil))
	end)
end)

-- The Enchant button is LibAceGUIWidgets' overlay button (MINOR 48). Offline
-- nothing runs OnUpdate, so the panel's new rect or strata is handed to it the
-- way its own watcher would, through its public Sync.
local function syncCraft()
	if CT._dpCraft then CT._dpCraft:Sync() end
end

-- In game 2026-09-26: closing TOGPM in combat raised ADDON_ACTION_BLOCKED
-- "Frame:Hide()" from AceGUIContainer-Frame. The secure Craft button made every
-- ancestor protected, and its ancestors were AceGUI's pooled window. It now lives
-- on the library's UIParent holder and only follows the panel.
describe("the secure Craft button", function()
	local realLockdown

	before_each(function() realLockdown = _G.InCombatLockdown end)
	after_each(function()
		_G.InCombatLockdown = realLockdown
		ns.MainWindow.frame, ns.MainWindow.activeTab = nil, nil
		ns.CraftingEngine._isCraftWindow = false
	end)

	-- The offline window is never laid out, so the panel has no rect until one
	-- is given; in game AnchorAll gives it one. Place it, then let the watcher
	-- notice, exactly as it would when the layout lands after RefreshDetail.
	-- The button shows only while TOGPM's window is open on this tab, so the
	-- window's state is set to that. Since 2026-10-18 it is Enchanting's alone
	-- (trade skills craft from a plain button), so the session is the Craft
	-- window; the fixture wires the Craft API to the same recipes.
	local function selectCraftable()
		ns.MainWindow.frame, ns.MainWindow.activeTab = {}, "crafting"
		ns.CraftingEngine._isCraftWindow = true
		env.drawTab(CT)
		CT._selIndex = 2
		CT:RefreshDetail()
		assert.is_truthy(CT._dpSel)
		local panel = CT._detailPanel
		panel:ClearAllPoints()
		panel:SetPoint("TOPLEFT", _G.UIParent, "TOPLEFT", 100, -100)
		panel:SetSize(400, 120)
		syncCraft()
	end

	it("is not inside the detail panel or the AceGUI window", function()
		-- The panel (and the holder with it) is built once and cached; this
		-- test's UIParent is a fresh one from installFrames, so build anew.
		CT._detailPanel = nil
		selectCraftable()
		local btn, panel = CT._dpCraft, CT._detailPanel
		local chain, f = {}, btn:GetParent()
		while f do chain[#chain + 1] = f; f = f:GetParent() end
		for _, ancestor in ipairs(chain) do
			assert.are_not.equal(panel, ancestor)
		end
		-- The library's holder; whatever UIParent it was built under (the named
		-- button lives for the session), it is a top-level frame, not ours.
		local holder = btn:GetParent()
		assert.are_not.equal(panel, holder)
		assert.is_nil(holder:GetParent() and holder:GetParent().obj)
	end)

	it("is anchored to nothing but its holder -- never to the panel", function()
		-- Protection also carries to the frames a protected frame is anchored to
		-- (warcraft.wiki.gg, via Peer Review 2026-09-26).
		selectCraftable()
		local btn = CT._dpCraft
		assert.is_true(btn:GetNumPoints() >= 1)
		for i = 1, btn:GetNumPoints() do
			local _, relativeTo = btn:GetPoint(i)
			assert.equal(btn:GetParent(), relativeTo)
		end
	end)

	it("comes from LibAceGUIWidgets, not a holder of TOGPM's own", function()
		selectCraftable()
		assert.is_function(CT._dpCraft.SetOverlayPoint)
		assert.is_function(CT._dpCraft.Sync)
	end)

	it("lands at the panel's top-right, where it was when it was the panel's child", function()
		selectCraftable()
		local btn, panel = CT._dpCraft, CT._detailPanel
		assert.is_near(panel:GetRight() - 12, btn:GetRight(), 0.01)
		assert.is_near(panel:GetTop() - 6, btn:GetTop(), 0.01)
	end)

	it("follows the panel when the window moves", function()
		selectCraftable()
		local btn, panel = CT._dpCraft, CT._detailPanel
		local p, rel, rp, x, y = panel:GetPoint(1)
		panel:ClearAllPoints()
		panel:SetPoint(p, rel, rp, (x or 0) + 50, (y or 0) - 30)
		syncCraft()
		assert.is_near(panel:GetRight() - 12, btn:GetRight(), 0.01)
		assert.is_near(panel:GetTop() - 6, btn:GetTop(), 0.01)
		-- A trade skill's Craft button sits 34 below the panel's top and, being
		-- the panel's child, moved with it.
		ns.CraftingEngine._isCraftWindow = false
		CT:RefreshDetail()
		assert.is_near(panel:GetTop() - 34, CT._dpCraftPlain:GetTop(), 0.01)
	end)

	-- Discord 2026-09-29: the Enchant button sat dimmed under the panel and took
	-- no clicks. The window is Toplevel, so a click Raises it above the button,
	-- which is not its descendant; the watcher only followed the panel's rect.
	-- Discord 2026-10-30: still dim on every enchant. Re-lifting the button over
	-- each Raise made the two climb levels together; a strata above cannot be
	-- reached by a Raise at any level, and the button's level no longer chases.
	it("draws in the strata above the panel, whatever the panel's level", function()
		selectCraftable()
		local btn, panel = CT._dpCraft, CT._detailPanel
		panel:SetFrameStrata("FULLSCREEN_DIALOG")
		syncCraft()
		assert.equal("TOOLTIP", btn:GetFrameStrata())
		local level = btn:GetFrameLevel()
		panel:SetFrameLevel(level + 500)
		syncCraft()
		assert.equal("TOOLTIP", btn:GetFrameStrata())
		assert.equal(level, btn:GetFrameLevel())
	end)

	it("stays in TOOLTIP when the panel is already there", function()
		selectCraftable()
		CT._detailPanel:SetFrameStrata("TOOLTIP")
		syncCraft()
		assert.equal("TOOLTIP", CT._dpCraft:GetFrameStrata())
	end)

	it("shows with a recipe selected and hides with none", function()
		selectCraftable()
		assert.is_true(CT._dpCraft:IsShown())
		CT._selIndex = nil
		CT:RefreshDetail()
		assert.is_false(CT._dpCraft:IsShown())
	end)

	it("hides when the panel hides, since it is not the panel's child", function()
		selectCraftable()
		CT._detailPanel:Hide()
		assert.is_false(CT._dpCraft:IsShown())
	end)

	-- In game 2026-10-18: the button stayed on screen after the window closed.
	it("hides when TOGPM's window closes, whatever the panel reports", function()
		selectCraftable()
		assert.is_true(CT._dpCraft:IsShown())
		ns.MainWindow.frame = nil
		CT:SyncCraftButton()
		assert.is_false(CT._dpCraft:IsShown())
	end)

	-- LibAceGUIWidgets 48ef6be4 follow-up: the button's width and offsets follow
	-- the library's size scale, so the reagent list must make room for it.
	it("leaves the reagent list clear of the button at a larger size scale", function()
		local W = ns.W
		local saved = W:GetScale()
		local ok, err = pcall(function()
			selectCraftable()
			W:SetScale(1.5)
			syncCraft()
			local btn, host = CT._dpCraft, CT._dpReagHost
			assert.is_true(host:GetRight() <= btn:GetLeft(),
				("reagents end %.1f, button starts %.1f"):format(host:GetRight(), btn:GetLeft()))
			assert.is_near(CT._detailPanel:GetRight() - W:ScaledSize(12), btn:GetRight(), 0.01)
		end)
		W:SetScale(saved)
		assert(ok, err)
	end)

	-- LibAceGUIWidgets 48ef6be4 follow-up: the library detaches the button when
	-- the widget around the panel is released (a tab switch). The panel lives
	-- for the session, so the next draw must hand it back.
	it("comes back on the next draw after the library let it go", function()
		selectCraftable()
		local btn = CT._dpCraft
		btn:Detach()
		assert.is_false(btn:IsShown())
		selectCraftable()
		assert.equal(btn, CT._dpCraft)
		assert.is_true(btn:IsShown())
	end)

	it("hides when the window switches to another tab", function()
		selectCraftable()
		ns.MainWindow.activeTab = "browser"
		CT:SyncCraftButton()
		assert.is_false(CT._dpCraft:IsShown())
	end)

	-- In game 2026-10-18: the button drew behind the window. The panel is first
	-- shown while its host is still under UIParent, then moved into the window's
	-- strata; a move that kept the level never re-placed the button.
	it("follows the panel into a new strata at the same level", function()
		selectCraftable()
		local panel, btn = CT._detailPanel, CT._dpCraft
		local holder = btn:GetParent()
		panel:SetFrameStrata("MEDIUM")
		syncCraft()
		assert.equal("HIGH", btn:GetFrameStrata())
		local level = panel:GetFrameLevel()
		panel:SetFrameStrata("FULLSCREEN_DIALOG")
		panel:SetFrameLevel(level)
		syncCraft()
		assert.equal("TOOLTIP", holder:GetFrameStrata())
		assert.equal("TOOLTIP", btn:GetFrameStrata())
	end)

	-- Peer Review, thread 435f7185, re-answered 2026-10-30: a Raise of the window
	-- must not leave the button under it -- and must not lift the button either,
	-- which is what made the two climb together.
	it("does not chase the window's level when the window is raised", function()
		selectCraftable()
		local win = _G.CreateFrame("Frame", nil, _G.UIParent)
		win:SetFrameStrata("FULLSCREEN_DIALOG")
		win:SetFrameLevel(1)
		ns.MainWindow.frame = { frame = win }
		syncCraft()
		local btn = CT._dpCraft
		local level = btn:GetFrameLevel()
		win:SetFrameLevel(level + 50)
		syncCraft()
		assert.equal(level, btn:GetFrameLevel())
		assert.equal("TOOLTIP", btn:GetFrameStrata())
	end)

	-- Peer Review F2, thread 98ed0622: it only ever casts its macro, so it has
	-- no insecure PreClick crafting beside it, and takes the left button both
	-- ways for the ActionButtonUseKeyDown gate.
	it("casts the enchant's macro with no PreClick of its own", function()
		selectCraftable()
		local btn = CT._dpCraft
		assert.is_nil(btn:GetScript("PreClick"))
		assert.equal("macro", btn:GetAttribute("type"))
		assert.is_truthy(btn:GetAttribute("macrotext"):find("^/cast "))
	end)

	it("is not shown or hidden by TOGPM during combat", function()
		selectCraftable()
		_G.InCombatLockdown = function() return true end
		CT._detailPanel:Hide()
		CT._selIndex = nil
		CT:RefreshDetail()
		assert.is_true(CT._dpCraft:IsShown())   -- untouched; the state driver owns combat
	end)
end)

-- In game 2026-10-18 the secure button showed greyed and took no clicks for a
-- trade skill while reporting itself enabled and topmost. Trade skills now craft
-- from a plain button in the panel, built like Craft Max (which worked).
describe("the trade-skill Craft button", function()
	after_each(function()
		ns.MainWindow.frame, ns.MainWindow.activeTab = nil, nil
		ns.CraftingEngine._isCraftWindow = false
	end)

	local function select(index)
		ns.MainWindow.frame, ns.MainWindow.activeTab = {}, "crafting"
		env.drawTab(CT)
		CT._selIndex = index
		CT:RefreshDetail()
		local panel = CT._detailPanel
		panel:ClearAllPoints()
		panel:SetPoint("TOPLEFT", _G.UIParent, "TOPLEFT", 100, -100)
		panel:SetSize(400, 120)
		syncCraft()
	end

	it("is a child of the panel, not a secure frame", function()
		select(2)
		assert.equal(CT._detailPanel, CT._dpCraftPlain:GetParent())
	end)

	it("shows for a trade skill and the secure button does not", function()
		select(2)
		assert.is_true(CT._dpCraftPlain:IsShown())
		assert.is_truthy(CT._dpCraft)   -- built, so the next line is not passing on nil
		assert.is_false(CT._dpCraft:IsShown())
	end)

	it("crafts the selected recipe at the chosen quantity", function()
		local crafted = env.tradeSkillSession("Alchemy", RECIPES)
		select(2)
		CT._qty = 3
		CT._dpCraftPlain:GetScript("OnClick")(CT._dpCraftPlain, "LeftButton")
		assert.equal(1, #crafted)
		assert.equal(2, crafted[1].index)
		assert.equal(3, crafted[1].count)
	end)

	it("is disabled when nothing can be made", function()
		select(3)
		assert.is_false(CT._dpCraftPlain:IsEnabled())
	end)

	it("hides with no recipe selected", function()
		select(2)
		CT._selIndex = nil
		CT:RefreshDetail()
		assert.is_false(CT._dpCraftPlain:IsShown())
	end)

	it("hides for Enchanting, where the secure button shows instead", function()
		ns.CraftingEngine._isCraftWindow = true
		select(2)
		assert.is_false(CT._dpCraftPlain:IsShown())
		assert.is_true(CT._dpCraft:IsShown())
	end)

	-- Peer Review N1, thread 98ed0622: an enchant with no name cannot be /cast,
	-- and showed no button at all. The plain button takes it, labelled Enchant
	-- and at the top of the column; Engine:Craft opens Blizzard's Craft window.
	it("takes an enchant with no name to cast, instead of showing nothing", function()
		local Engine = ns.CraftingEngine
		local realList, realCraft = Engine.GetRecipeList, Engine.Craft
		Engine.GetRecipeList = function(self_)
			local out = {}
			for i, e in ipairs(realList(self_)) do
				local c = {}
				for k, v in pairs(e) do c[k] = v end
				if c.index == 2 then c.name = "" end
				out[i] = c
			end
			return out
		end
		local calls = {}
		Engine.Craft = function(_, recipeId, index, qty) calls[#calls + 1] = { recipeId, index, qty } end
		Engine._isCraftWindow = true
		local ok, err = pcall(function()
			select(2)
			assert.is_false(CT._dpCraft:IsShown())
			assert.is_true(CT._dpCraftPlain:IsShown())
			local L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")
			assert.equal(L["CraftEnchantButton"], CT._dpCraftPlain:GetText())
			assert.is_near(CT._detailPanel:GetTop() - 6, CT._dpCraftPlain:GetTop(), 0.01)
			CT._dpCraftPlain:GetScript("OnClick")(CT._dpCraftPlain, "LeftButton")
			assert.equal(1, #calls)
			assert.equal(2, calls[1][2])
		end)
		Engine.GetRecipeList, Engine.Craft = realList, realCraft
		assert(ok, err)
	end)

	it("goes back to Craft, 34 below the top, for a trade skill after an enchant", function()
		ns.CraftingEngine._isCraftWindow = true
		select(2)
		ns.CraftingEngine._isCraftWindow = false
		CT:RefreshDetail()
		local L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")
		assert.is_true(CT._dpCraftPlain:IsShown())
		assert.equal(L["CraftButton"], CT._dpCraftPlain:GetText())
		assert.is_near(CT._detailPanel:GetTop() - 34, CT._dpCraftPlain:GetTop(), 0.01)
	end)
end)

-- Peer Review N3, thread 98ed0622: the secure holder hides for all of combat,
-- so the plain Craft and Craft Max buttons must not craft then either.
describe("the plain craft buttons in combat", function()
	-- Everything an example here stubs is put back in one place, so an
	-- assertion that fails mid-example cannot leak a stub into later files
	-- (Peer Review F2, thread f96e17a7).
	local realLockdown, realCan, realCraftWindow, realCraft
	before_each(function()
		realLockdown = _G.InCombatLockdown
		realCan = ns.CraftQueue.CanCraftNext
		realCraftWindow = ns.CraftingEngine._isCraftWindow
		realCraft = CT._dpCraft
	end)
	after_each(function()
		_G.InCombatLockdown = realLockdown
		ns.CraftQueue.CanCraftNext = realCan
		ns.CraftingEngine._isCraftWindow = realCraftWindow
		-- An example that rebuilds the Enchant button leaves a second one on
		-- the holder; hide it and give later examples the original back
		-- (Peer Review F1, thread f96e17a7).
		if CT._dpCraft and CT._dpCraft ~= realCraft then CT._dpCraft:Hide() end
		CT._dpCraft = realCraft
		ns.MainWindow.frame, ns.MainWindow.activeTab = nil, nil
	end)

	local function selectCraftable()
		ns.MainWindow.frame, ns.MainWindow.activeTab = {}, "crafting"
		env.drawTab(CT)
		CT._selIndex = 2
		CT:RefreshDetail()
	end

	-- The regen frame is made at load, before each test's installFrames, so the
	-- event is delivered by calling its script, as the watcher's specs do.
	local function fire(event)
		CT._regenFrame:GetScript("OnEvent")(CT._regenFrame, event)
	end

	it("listens for combat starting and ending", function()
		assert.is_true(CT._regenFrame:IsEventRegistered("PLAYER_REGEN_DISABLED"))
		assert.is_true(CT._regenFrame:IsEventRegistered("PLAYER_REGEN_ENABLED"))
	end)

	it("are disabled when combat starts and enabled when it ends", function()
		selectCraftable()
		assert.is_true(CT._dpCraftPlain:IsEnabled())
		fire("PLAYER_REGEN_DISABLED")
		assert.is_false(CT._dpCraftPlain:IsEnabled())
		assert.is_false(CT._dpCraftMax:IsEnabled())
		fire("PLAYER_REGEN_ENABLED")
		assert.is_true(CT._dpCraftPlain:IsEnabled())
		assert.is_true(CT._dpCraftMax:IsEnabled())
	end)

	it("stay disabled when the panel refreshes mid-combat", function()
		selectCraftable()
		_G.InCombatLockdown = function() return true end
		CT:RefreshDetail()
		assert.is_false(CT._dpCraftPlain:IsEnabled())
		assert.is_false(CT._dpCraftMax:IsEnabled())
	end)

	it("stay disabled out of combat when nothing can be made", function()
		ns.MainWindow.frame, ns.MainWindow.activeTab = {}, "crafting"
		env.drawTab(CT)
		CT._selIndex = 3
		CT:RefreshDetail()
		fire("PLAYER_REGEN_ENABLED")
		assert.is_false(CT._dpCraftPlain:IsEnabled())
		assert.is_false(CT._dpCraftMax:IsEnabled())
	end)

	-- Peer Review NEW-1, thread 98ed0622: the queue's Craft Next and Craft All
	-- reach the same Engine:Craft, so they follow the same rule.
	it("include the queue's Craft Next and Craft All", function()
		ns.CraftQueue.CanCraftNext = function() return true end
		selectCraftable()
		CT:RefreshQueue()
		assert.is_truthy(CT._craftNextBtn)
		assert.is_truthy(CT._craftAllBtn)
		assert.is_true(CT._craftNextBtn:IsEnabled())
		assert.is_true(CT._craftAllBtn:IsEnabled())
		fire("PLAYER_REGEN_DISABLED")
		assert.is_false(CT._craftNextBtn:IsEnabled())
		assert.is_false(CT._craftAllBtn:IsEnabled())
		_G.InCombatLockdown = function() return true end
		CT:RefreshQueue()
		assert.is_false(CT._craftNextBtn:IsEnabled())
		_G.InCombatLockdown = realLockdown
		fire("PLAYER_REGEN_ENABLED")
		assert.is_true(CT._craftNextBtn:IsEnabled())
		assert.is_true(CT._craftAllBtn:IsEnabled())
	end)

	-- Thread fc36c079: between batches of a Craft All run the button says
	-- Continue with what is left, and goes back to Craft All when the run ends.
	it("Craft All reads Continue between batches of a run", function()
		ns.CraftQueue.CanCraftNext = function() return true end
		local L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")
		local realWaiting, realCount = ns.CraftQueue.IsCraftAllWaiting, ns.CraftQueue.Count
		local ok, err = pcall(function()
			selectCraftable()
			ns.CraftQueue.IsCraftAllWaiting = function() return true end
			ns.CraftQueue.Count = function() return 2 end
			CT:RefreshQueue()
			assert.equal("Continue (2 left)", CT._craftAllBtn:GetText())
			ns.CraftQueue.IsCraftAllWaiting = function() return false end
			CT:RefreshQueue()
			assert.equal(L["CraftCraftAll"], CT._craftAllBtn:GetText())
		end)
		ns.CraftQueue.IsCraftAllWaiting, ns.CraftQueue.Count = realWaiting, realCount
		assert(ok, err)
	end)

	it("leave the queue buttons disabled when the queue has nothing to make", function()
		ns.CraftQueue.CanCraftNext = function() return false end
		selectCraftable()
		CT:RefreshQueue()
		assert.is_truthy(CT._craftNextBtn)
		assert.is_false(CT._craftNextBtn:IsEnabled())
		assert.is_false(CT._craftAllBtn:IsEnabled())
	end)

	-- Peer Review F1, thread 0b7ff9c0, pinning the guard from thread 578fcb89: a selection gone by the time combat ends
	-- sends the regen handler through RefreshDetail's no-selection branch, which
	-- skipped the handler's own sync and left the queue buttons greyed.
	it("bring the queue buttons back after combat when the selection is gone", function()
		ns.CraftQueue.CanCraftNext = function() return true end
		local ok, err = pcall(function()
			selectCraftable()
			CT:RefreshQueue()
			fire("PLAYER_REGEN_DISABLED")
			assert.is_false(CT._craftNextBtn:IsEnabled())
			CT._selIndex = 42
			assert.is_truthy(CT._dpSel)
			fire("PLAYER_REGEN_ENABLED")
			assert.is_nil(CT._dpSel)
			assert.is_true(CT._craftNextBtn:IsEnabled())
			assert.is_true(CT._craftAllBtn:IsEnabled())
		end)
		assert(ok, err)
	end)

	-- Peer Review NEW-2, thread 98ed0622: in combat RefreshDetail moves the
	-- selection but cannot touch the secure button, so leaving combat must give
	-- the Enchant button the new enchant's /cast and enabled state.
	it("give the Enchant button the enchant picked mid-combat once combat ends", function()
		ns.CraftingEngine._isCraftWindow = true
		selectCraftable()
		assert.equal("/cast Healing Potion", CT._dpCraft:GetAttribute("macrotext"))
		_G.InCombatLockdown = function() return true end
		CT._selIndex = 3
		CT:RefreshDetail()
		assert.equal("/cast Healing Potion", CT._dpCraft:GetAttribute("macrotext"))
		_G.InCombatLockdown = realLockdown
		fire("PLAYER_REGEN_ENABLED")
		assert.equal("/cast Elixir of Fortitude", CT._dpCraft:GetAttribute("macrotext"))
		assert.is_false(CT._dpCraft:IsEnabled())
	end)

	-- The library's factory returns nil when first asked in combat and builds
	-- the button after combat, calling onCreate (its documented contract). A
	-- named button is built once per session, so that path is driven here by
	-- standing in for the factory exactly as documented: TOGPM asks once, not
	-- per redraw, and onCreate attaches the button and gives it the /cast.
	it("build the Enchant button after a panel drawn in combat", function()
		local W = ns.W
		local real = W.CreateSecureOverlayButton
		local calls, pendingOpts = 0, nil
		local ok, err = pcall(function()
			ns.CraftingEngine._isCraftWindow = true
			W.CreateSecureOverlayButton = function(_, _, opts)
				calls = calls + 1
				pendingOpts = opts
				return nil
			end
			CT._dpCraft, CT._dpCraftPending = nil, nil
			selectCraftable()
			CT:RefreshDetail()
			assert.is_nil(CT._dpCraft)
			assert.equal(1, calls)
			assert.is_true(CT._dpCraftPending)
			W.CreateSecureOverlayButton = real
			pendingOpts.onCreate()
			-- Built at all proves the pending flag cleared: EnsureCraftButton
			-- returns nothing while it is set.
			assert.is_truthy(CT._dpCraft)
			assert.equal("/cast Healing Potion", CT._dpCraft:GetAttribute("macrotext"))
		end)
		W.CreateSecureOverlayButton = real
		CT._dpCraftPending = nil
		assert(ok, err)
	end)

	-- A LibAceGUIWidgets older than MINOR 48 has no overlay button: enchants
	-- craft from the plain button, which opens Blizzard's Craft window.
	it("fall back to the plain button without the library's overlay button", function()
		local W = ns.W
		local real = W.CreateSecureOverlayButton
		local ok, err = pcall(function()
			W.CreateSecureOverlayButton = nil
			ns.CraftingEngine._isCraftWindow = true
			CT._dpCraft = nil
			selectCraftable()
			assert.is_nil(CT._dpCraft)
			assert.is_false(CT._craftIsSecure)
			assert.is_true(CT._dpCraftPlain:IsShown())
		end)
		W.CreateSecureOverlayButton = real
		assert(ok, err)
	end)
end)

describe("the queue panel", function()
	it("renders an empty queue", function()
		env.drawTab(CT)
		assert.has_no.errors(function() CT:RefreshQueue() end)
	end)

	it("renders a queue with entries in it", function()
		env.drawTab(CT)
		-- Peer Review F5, thread 0b7ff9c0: this used to pass Add a table inside a
		-- pcall, so the queue stayed empty and the example drew nothing.
		ns.CraftQueue:Clear()
		ns.CraftQueue:Add(171, 2, 3)
		CT:RefreshQueue()
		assert.equal(1, #CT._queueList.data)
		assert.equal(3, CT._queueList.data[1].qty)
	end)

	it("reacts to the queue changing", function()
		env.drawTab(CT)
		assert.has_no.errors(function() CT:OnQueueChanged() end)
	end)

	it("reacts to the session changing", function()
		-- Switching profession mid-session: the path that used to leave the
		-- previous profession's rows on screen.
		env.drawTab(CT)
		assert.has_no.errors(function() CT:OnSessionChanged() end)
	end)

	it("reacts to a live refresh", function()
		env.drawTab(CT)
		assert.has_no.errors(function() CT:OnLiveRefresh() end)
	end)
end)
