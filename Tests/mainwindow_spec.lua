-- GUI/MainWindow.lua — the window itself, and switching between tabs.
--
-- Opening the window and clicking through its tabs is the single most-travelled
-- path in the addon, and until the harness had a widget layer none of it could
-- run outside the game. It is also where the pooled-widget hazards bite: every
-- tab switch releases one tab's widgets and hands them to the next, so anything
-- a tab fails to clean up surfaces in whichever tab happens to be opened after
-- it — which is why these specs switch tabs repeatedly rather than once.
--
-- Smoke by design (see Tests/gui_draw_spec.lua for the same reasoning): what is
-- asserted is that the window builds, routes to the right tab, and survives
-- being cycled — not what it looks like.

---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, MW
local ALCHEMY = 171
local ME, MATE = "Testchar-Testrealm", "Bob-Testrealm"
local POTION = 2330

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
	env.loadModule("Modules/API.lua")
	MW = ns.MainWindow
end)

before_each(function()
	env.installFrames()
	local gdb = env.resetDb()
	env.roster({
		{ name = "Testchar", isOnline = true },
		{ name = "Bob",      isOnline = true },
	})
	ns.Print = function() end

	env.spellsExist(POTION)
	env.setRecipeDB({
		[ALCHEMY] = { [POTION] = { name = "Healing Potion", icon = 1, reagents = {},
		                           craftedItemId = 929, requiredSkill = 60 } },
	})
	gdb.recipes[ALCHEMY] = {
		[POTION] = { name = "Healing Potion", icon = 1,
		             crafters = { [MATE] = ns:GetCurrentGuildTag(), [ME] = ns:GetCurrentGuildTag() } },
	}
	gdb.skills[ME]       = { [ALCHEMY] = { skillRank = 300, skillMax = 300 } }
	gdb.accountChars[ME] = true
end)

after_each(function()
	-- The window is a persistent frame; leaving it open would hand the next
	-- spec file a half-built one.
	if MW.Close then pcall(function() MW:Close() end) end
end)

-- Operator, 2026-10-20: "the cooldowns and the guild tabs are noticable smaller
-- and it's jarring when you switch tothem because the screen moves". Every tab
-- must apply the SAME size profile with the SAME floor.
describe("tab sizes", function()
	it("gives every tab one shared size profile and one floor, so a switch never moves the window", function()
		local seen = {}
		local real = ns.W.SetWindowProfile
		ns.W.SetWindowProfile = function(lib, frame, name, spec)
			seen[#seen + 1] = { name = name, minW = spec.minWidth, minH = spec.minHeight,
			                    resizable = spec.resizable }
			return real(lib, frame, name, spec)
		end
		local ok, err = pcall(function()
			MW:Open("cooldowns")
			for _, key in ipairs({ "browser", "cooldowns", "missing", "guild", "crafting", "ahprofit" }) do
				MW:ApplyTabSize(key)
			end
		end)
		ns.W.SetWindowProfile = real
		if not ok then error(err, 0) end
		assert.is_true(#seen >= 6)
		local minW, minH = MW._SharedSizeFloor()
		assert.equal(920, minW) -- Profit Planner's floor, the widest any tab needs
		for _, call in ipairs(seen) do
			assert.equal(seen[1].name, call.name)
			assert.equal(minW, call.minW)
			assert.equal(minH, call.minH)
			assert.is_true(call.resizable)
		end
	end)
end)

-- Ultimate Guild Roster, inbox 7ea82459 (2026-12-02): a click on a member's
-- professions opens UPM on that character, docked beside UGR's panel.
describe("TOGPM.API.ShowMember", function()
	local API, GT
	before_each(function()
		API, GT = ns.API, ns.GuildTab
		GT._filter.text, GT._filter.rawText, GT._filter.member = "", nil, nil
		GT._filter.minSkill, GT._filter.maxSkill = nil, nil
	end)
	after_each(function()
		GT._filter.text, GT._filter.rawText, GT._filter.member = "", nil, nil
	end)

	--- A stand-in for another addon's panel frame: right edge 400, top 700, at
	--- effective scale `scale`.
	local function panel(scale)
		return {
			GetRight = function() return 400 end,
			GetTop   = function() return 700 end,
			GetEffectiveScale = function() return scale or 1 end,
		}
	end

	--- The window's last SetPoint, captured from the real frame.
	local function capturePoints()
		local f = MW.frame.frame
		local got = {}
		local real = f.SetPoint
		f.SetPoint = function(self, ...) got[#got + 1] = { ... }; return real(self, ...) end
		return got, function() f.SetPoint = real end
	end

	it("opens the Guild tab focused on that exact character", function()
		local ok, why = API.ShowMember(ME)
		assert.is_true(ok)
		assert.is_nil(why)
		assert.equal("guild", MW.activeTab)
		assert.equal(ME, GT._filter.member)
		assert.equal("Testchar", GT._filter.rawText)
	end)

	it("answers no_record, opening nothing, for a key with no professions", function()
		ns:GetGuildDb().talents["Carl-Testrealm"] = { a = "Fire" }   -- HasData, but no professions
		for _, key in ipairs({ "Nobody-Testrealm", "Carl-Testrealm", "", 42 }) do
			local ok, why = API.ShowMember(key)
			assert.is_false(ok)
			assert.equal("no_record", why)
		end
		assert.is_nil(MW.frame)
	end)

	it("answers no_ui when the window does not open", function()
		local real = MW.Open
		MW.Open = function() end
		local ok, why = API.ShowMember(ME)
		MW.Open = real
		assert.is_false(ok)
		assert.equal("no_ui", why)
	end)

	it("docks the window's top-left at the anchor's top-right, in its own units", function()
		MW:Open("browser")
		local got, restore = capturePoints()
		local ok = API.ShowMember(ME, panel(2))
		restore()
		assert.is_true(ok)
		assert.equal("guild", MW.activeTab)
		local last = got[#got]
		assert.equal("TOPLEFT", last[1])
		assert.equal(UIParent, last[2])
		assert.equal("BOTTOMLEFT", last[3])
		local k = 2 / MW.frame.frame:GetEffectiveScale()
		assert.equal(400 * k, last[4])
		assert.equal(700 * k, last[5])
	end)

	it("leaves the window where it is for a missing or unplaced anchor", function()
		MW:Open("browser")
		local got, restore = capturePoints()
		local unplaced = panel()
		unplaced.GetRight = function() return nil end
		assert.is_true(API.ShowMember(ME, unplaced))
		assert.is_true(API.ShowMember(ME, "not a frame"))
		restore()
		assert.equal(0, #got)
	end)

	it("DockBeside does nothing while the window is closed", function()
		assert.is_false(MW:DockBeside(panel()))
	end)
end)

describe("opening the window", function()
	it("builds a frame with a tab group", function()
		MW:Open()
		assert.is_truthy(MW.frame)
		assert.is_truthy(MW.tabs)
	end)

	it("opens on the tab it was asked for", function()
		MW:Open("cooldowns")
		assert.equal("cooldowns", MW.activeTab)
	end)

	it("opens twice without rebuilding into a broken state", function()
		-- Persistent-window rule: a second Open refreshes rather than
		-- recreating, and must not leave two windows or a released one.
		MW:Open()
		local first = MW.frame
		MW:Open()
		assert.equal(first, MW.frame)
	end)

	it("closes and reopens", function()
		MW:Open()
		MW:Close()
		assert.has_no.errors(function() MW:Open() end)
	end)

	-- Peer Review ce2c84ce on thread bb693605: Close() releases the frame, and
	-- AceGUI:Release hides it before clearing its callbacks, so the Frame's
	-- OnHide -> OnClose ran the whole close path a second time.
	it("runs the close path once for a programmatic Close()", function()
		local Engine = ns.CraftingEngine
		local real, closed = Engine.OnMainWindowClosed, 0
		Engine.OnMainWindowClosed = function() closed = closed + 1 end
		MW:Open()
		local ok, err = pcall(function() MW:Close() end)
		Engine.OnMainWindowClosed = real
		if not ok then error(err, 0) end
		assert.equal(1, closed)
	end)

	it("runs the close path once when the window is hidden, as the X button does", function()
		local Engine = ns.CraftingEngine
		local real, closed = Engine.OnMainWindowClosed, 0
		Engine.OnMainWindowClosed = function() closed = closed + 1 end
		MW:Open()
		local ok, err = pcall(function() MW.frame.frame:Hide() end)
		Engine.OnMainWindowClosed = real
		if not ok then error(err, 0) end
		assert.equal(1, closed)
		assert.is_nil(MW.frame)
	end)

	-- Reported on Discord 2026-08-30: the title bar sat above the top of the
	-- screen, unreachable, until the reporter dropped UI scale to 65%. The
	-- status table restores top/left saved under whatever coordinate space the
	-- player had at the time; the window must stay on the screen it has now.
	-- Asserted from where the window LANDED, not from a flag: PersistWindow
	-- (LibAceGUIWidgets MINOR 36) moves a restored window fully onto the screen
	-- and writes the corrected position back into the saved table.
	it("is clamped to the screen, so a restored off-screen position cannot strand it", function()
		ns.lib.db.char.frames.mainWindow = { width = 720, height = 500, top = 2000, left = 100 }
		MW:Open()
		local _, screenH = UIParent:GetWidth(), UIParent:GetHeight()
		assert.is_true(MW.frame.frame:GetTop() <= screenH)
		assert.is_true(ns.lib.db.char.frames.mainWindow.top <= screenH)
	end)

	-- PersistWindow clamps only on restore, so a title bar dragged past the top
	-- edge mid-session needs the frame's own clamp while the window is open --
	-- and the pooled frame must get its old setting back, or the flag follows
	-- it into the next addon AceGUI hands it to.
	it("stays clamped while open and hands the pooled frame back unclamped", function()
		MW:Open()
		local raw = MW.frame.frame
		assert.is_true(raw:IsClampedToScreen())
		MW:Close()
		assert.is_false(raw:IsClampedToScreen())
	end)

	-- Peer Review ffb53f3f on thread 31001deb: before the re-entry guard, a
	-- Close() from code ran _ReleaseFrame twice, and the second run cleared the
	-- clamp the first had just restored. A fresh harness frame starts unclamped,
	-- so the spec above cannot tell the two apart; this one starts clamped.
	it("hands a pooled frame that was clamped before back clamped after a Close() from code", function()
		MW:Open()
		local raw = MW.frame.frame
		MW._priorClamp = true
		local ok, err = pcall(function() MW:Close() end)
		local clamped = raw:IsClampedToScreen()
		-- The frame stays in AceGUI's pool for later specs; hand it back as found,
		-- even when Close() threw.
		raw:SetClampedToScreen(false)
		if not ok then error(err, 0) end
		assert.is_true(clamped)
	end)

	it("caps a saved Browser size at the screen instead of restoring it taller than the display", function()
		-- 1024x768 harness screen; a size saved under a bigger coordinate space.
		ns.lib.db.char.frames.mainWindow = { width = 720, height = 500,
		                                     browserWidth = 1400, browserHeight = 1200 }
		MW:Open("browser")
		assert.equal(768,  MW.frame.frame:GetHeight())
		assert.equal(1024, MW.frame.frame:GetWidth())
	end)

	-- A /reload never closes the window, so a size saved only on close was lost
	-- (operator, in game 2026-11-13). Every resize must reach the saved table,
	-- and a fresh Open must come back at it.
	it("saves a resize at once, so a reload with the window open keeps the size", function()
		ns.lib.db.char.frames.mainWindow = { width = 720, height = 500 }
		MW:Open("browser")
		local fr = MW.frame.frame
		fr:SetSize(980, 640)
		fr:GetScript("OnSizeChanged")(fr, 980, 640)
		local saved = ns.lib.db.char.frames.mainWindow
		assert.same({ width = 980, height = 640 }, saved.profiles.browse)
		-- What the next session sees: the same saved table, a brand-new window.
		MW.frame, MW.tabs = nil, nil
		MW:Open("browser")
		assert.equal(980, MW.frame.frame:GetWidth())
		assert.equal(640, MW.frame.frame:GetHeight())
	end)

	it("restores a saved Browser size that fits, unchanged", function()
		-- Above the shared 920x540 floor and inside the 1024x768 screen.
		ns.lib.db.char.frames.mainWindow = { width = 720, height = 500,
		                                     browserWidth = 960, browserHeight = 600 }
		MW:Open("browser")
		assert.equal(600, MW.frame.frame:GetHeight())
		assert.equal(960, MW.frame.frame:GetWidth())
	end)

	it("raises a saved size below the shared floor up to it", function()
		ns.lib.db.char.frames.mainWindow = { width = 720, height = 500,
		                                     browserWidth = 800, browserHeight = 500 }
		MW:Open("browser")
		local minW, minH = MW._SharedSizeFloor()
		assert.equal(minW, MW.frame.frame:GetWidth())
		assert.equal(minH, MW.frame.frame:GetHeight())
	end)
end)

describe("the help and settings icons", function()
	it("anchors the help tooltip to the ICON, not to the MainWindow table", function()
		-- Reported in game 2026-09-11: "Wrong object type for function
		-- 'SetOwner'" from MainWindow.lua's help-icon OnEnter. A lint rename had
		-- dropped the handler's `self` parameter while the body still passed
		-- `self` to SetOwner -- which inside Open() is the MainWindow table. The
		-- harness's SetOwner takes anything, so the check is on WHAT arrived.
		MW:Open()
		local icon = MW._helpIcon
		icon:GetScript("OnEnter")(icon)
		local owner = GameTooltip:GetOwner()
		assert.equal(icon, owner)
		assert.is_not.equal(MW, owner)
		icon:GetScript("OnLeave")(icon)
	end)

	it("anchors the settings tooltip to the gear icon", function()
		MW:Open()
		local gear = MW._gearIcon
		gear:GetScript("OnEnter")(gear)
		assert.equal(gear, (GameTooltip:GetOwner()))
		gear:GetScript("OnLeave")(gear)
	end)
end)

-- Settings -> Display -> "Background opacity". The window's two FILLS fade; its
-- contents do not; and the pooled widgets get their stock colours back on close.
describe("background opacity", function()
	local function fills()
		local _, _, _, frameA = MW.frame.frame:GetBackdropColor()
		local _, _, _, paneA  = MW.tabs.border:GetBackdropColor()
		return frameA, paneA
	end

	after_each(function() ns.lib.db.profile.windowOpacity = nil end)

	it("opens fully opaque by default: AceGUI's own fills", function()
		MW:Open()
		local frameA, paneA = fills()
		assert.equal(1,   frameA)
		assert.equal(0.5, paneA)
	end)

	it("applies the saved opacity on open, to the fills and in proportion", function()
		ns.lib.db.profile.windowOpacity = 0.4
		MW:Open()
		local frameA, paneA = fills()
		assert.equal(0.4, frameA)
		assert.is_true(math.abs(paneA - 0.2) < 1e-9)       -- the pane's 0.5 scaled by 0.4
	end)

	it("does NOT fade the window itself -- text and borders stay readable", function()
		-- SetAlpha on the frame would take the contents with it; the setting is
		-- the background only. The frame's alpha is the tell.
		ns.lib.db.profile.windowOpacity = 0.4
		MW:Open()
		assert.equal(1, MW.frame.frame:GetAlpha())
	end)

	it("changes live while the window is open", function()
		MW:Open()
		ns.lib.db.profile.windowOpacity = 0.7
		MW:ApplyOpacity()
		local frameA = fills()
		assert.equal(0.7, frameA)
	end)

	it("clamps: never below 20%, never above 100%", function()
		ns.lib.db.profile.windowOpacity = 0.01
		MW:Open()
		assert.equal(0.2, (fills()))
		ns.lib.db.profile.windowOpacity = 3
		MW:ApplyOpacity()
		assert.equal(1, (fills()))
	end)

	it("puts the stock colours back before the widgets return to the pool", function()
		-- Both widgets are recycled across addons and neither resets its
		-- backdrop colour on release; a faded fill would surface in whichever
		-- addon acquires them next.
		ns.lib.db.profile.windowOpacity = 0.3
		MW:Open()
		local frame, pane = MW.frame.frame, MW.tabs.border
		MW:Close()
		local _, _, _, frameA = frame:GetBackdropColor()
		local _, _, _, paneA  = pane:GetBackdropColor()
		assert.equal(1,   frameA)
		assert.equal(0.5, paneA)
	end)
end)

describe("switching tabs", function()
	local TABS = { "browser", "cooldowns", "missing", "guild", "ahprofit" }

	it("routes to each tab in turn", function()
		MW:Open()
		for _, key in ipairs(TABS) do
			MW:SelectTab(key)
			assert.equal(key, MW.activeTab)
		end
	end)

	it("survives a full cycle twice over", function()
		-- The pooled-widget pass: every tab has now been handed widgets another
		-- tab released. Anything not cleaned up shows up here.
		MW:Open()
		assert.has_no.errors(function()
			for _ = 1, 2 do
				for _, key in ipairs(TABS) do MW:SelectTab(key) end
			end
		end)
	end)

	it("goes back to a tab it has already shown", function()
		MW:Open("browser")
		MW:SelectTab("cooldowns")
		MW:SelectTab("browser")
		assert.equal("browser", MW.activeTab)
	end)
end)

-- Discord 2026-08-28, with a screenshot: six expanded Shadoweave recipes and
-- the shopping-list section drew past the bottom of the window, taking the
-- "Recipes / Crafters" header and the recipe list with it. This is the report
-- end to end: the real window, the real Browser draw, the real InlineGroup,
-- and the geometry a player would see.
describe("a long shopping list inside the real window", function()
	local function longList(recipes)
		local sl = ns.lib.db.char.shoppingList
		local expanded = {}
		for i = 1, recipes or 6 do
			local rs = {}
			for j = 1, 4 do rs[j] = { itemId = 1000 + j, count = j, name = "Reagent " .. j } end
			sl[500 + i] = { name = ("Shadoweave %02d"):format(i), quantity = 1, reagents = rs }
			expanded[500 + i] = true
		end
		ns.BrowserTab._slExpanded = expanded
	end

	after_each(function()
		ns.BrowserTab._slExpanded = {}
	end)

	-- Pooled widgets must go back the way AceGUI handed them out: another
	-- addon gets them next. Operator, 2026-10-13: "i think we may have some
	-- tabs not recycling widgets properly, and they are getting corrupted
	-- widgets from teh pool".
	it("leaves the pooled TabGroup its own auto-size method", function()
		MW:Open("browser")
		local tg = MW.tabs
		MW:SelectTab("cooldowns")
		MW:SelectTab("browser")
		assert.equal("function", type(rawget(tg, "LayoutFinished")))
		MW:Close()
		assert.equal("function", type(rawget(tg, "LayoutFinished")))
		assert.is_nil(tg.noAutoHeight)
	end)

	it("forgets the shopping-list section when the window closes", function()
		ns.lib.db.char.shoppingList[602] = { name = "Linen Bandage", quantity = 1, reagents = {} }
		MW:Open("browser")
		local BT = ns.BrowserTab
		assert.is_not_nil(BT._slSection)
		MW:Close()
		ns.lib.db.char.shoppingList[602] = nil
		-- A late refill (the TOG Bank watcher, a scale change) now has
		-- nothing to park our list in.
		assert.is_nil(BT._slSection)
	end)

	it("hands a column header back with word wrap on", function()
		local AceGUI = LibStub("AceGUI-3.0")
		local parent = AceGUI:Create("SimpleGroup")
		local lbl = ns.GUI.MakeColumnHeader({ parent = parent, label = "Name", width = 80 })
		local last
		local real = lbl.label.SetWordWrap
		lbl.label.SetWordWrap = function(fs, on) last = on; return real(fs, on) end
		AceGUI:Release(parent)
		lbl.label.SetWordWrap = nil
		assert.is_true(last)
	end)

	-- Peer Review on Discord 872cd3bf: the section was sized once, at draw
	-- time. Another addon raising the shared LibAceGUIWidgets scale grew the
	-- row but not the section, and one item floored to zero rows again.
	it("refits the section when the shared scale changes", function()
		ns.lib.db.char.shoppingList[601] = { name = "Runecloth Bag", quantity = 1, reagents = {} }
		MW:Open("browser")
		local BT, W = ns.BrowserTab, ns.W
		-- Restore the scale it found even when an assert throws.
		local found = W:GetScale()
		local ok, err = pcall(function()
			assert.equal(W:ScaledSize(14) + BT.SL_CHROME + BT.SL_SLACK, BT._slSection.frame:GetHeight())
			W:SetScale(2.0)
			assert.equal(28 + BT.SL_CHROME + BT.SL_SLACK, BT._slSection.frame:GetHeight())   -- 14 x 2.0
			assert.equal(1, BT._slList.visibleRowCount)   -- the row the player sees
		end)
		W:SetScale(found)
		ns.lib.db.char.shoppingList[601] = nil
		if not ok then error(err, 0) end
	end)

	-- The InlineGroup reserves a 17 px title strip even with no title; the
	-- section lifts its border into it, and must hand the pooled group back
	-- with AceGUI's own anchor so the next owner's title has its room.
	it("lifts the empty title strip and puts it back on release", function()
		ns.lib.db.char.shoppingList[601] = { name = "Runecloth Bag", quantity = 1, reagents = {} }
		MW:Open("browser")
		local section = ns.BrowserTab._slSection
		local border  = section.content:GetParent()
		local function topOffset()
			for i = 1, border:GetNumPoints() do
				local point, _, _, _, y = border:GetPoint(i)
				if point == "TOPLEFT" then return y end
			end
			error("border has no TOPLEFT point")
		end
		local ok, err = pcall(function()
			assert.equal(0, topOffset())
			MW:Close()   -- releases the section the way the game does
			assert.equal(-17, topOffset())
		end)
		ns.lib.db.char.shoppingList[601] = nil
		if not ok then error(err, 0) end
	end)

	-- The column header anchors to the section's BOTTOM and the recipe list
	-- to the header's, so "the section is taller than the tab" IS the report.
	-- Sizes are what the harness measures reliably; its anchor resolution for
	-- an AceGUI List child is not (it reported the section's bottom above its
	-- top), so the geometry itself is not asserted here.
	it("keeps the section shorter than the tab, with every row still reachable", function()
		longList()
		MW:Open("browser")
		local BT = ns.BrowserTab
		local tabH = BT._container.frame:GetHeight()
		assert.is_true(tabH > 0)
		-- 30 rows exist in the list...
		local rl = BT._slList
		assert.equal(30, #rl.data)
		-- ...the section is capped at its share of the tab, in whole rows, well
		-- inside it...
		local shown = math.floor(BT:ShoppingListMaxHeight() / 14)
		local sectionH = BT._slSection.frame:GetHeight()
		assert.equal(shown * 14 + BT.SL_CHROME + BT.SL_SLACK, sectionH)
		assert.is_true(sectionH < tabH * 0.6)
		-- ...and the scrollbar is what reaches the rest.
		assert.is_true(rl.scrollbar:IsShown())
		local _, maxScroll = rl.scrollbar:GetMinMaxValues()
		assert.equal(30 - shown, maxScroll)
	end)

	it("REPRODUCES the report when the cap is taken away: the section outgrows the tab", function()
		-- The control: the same window with the fix removed sizes the section
		-- to every row, past the tab's own height. Ten recipes (50 rows), not
		-- six: since every tab shares the 920x540 floor (2026-10-20) the tab is
		-- tall enough that 30 uncapped rows still fit inside it.
		longList(10)
		local real = ns.BrowserTab.ShoppingListMaxHeight
		ns.BrowserTab.ShoppingListMaxHeight = function() return 100000 end
		local ok, err = pcall(function() MW:Open("browser") end)
		local BT = ns.BrowserTab
		local sectionH, tabH = BT._slSection.frame:GetHeight(), BT._container.frame:GetHeight()
		ns.BrowserTab.ShoppingListMaxHeight = real
		for i = 7, 10 do ns.lib.db.char.shoppingList[500 + i] = nil end
		if not ok then error(err, 0) end
		assert.equal(50 * 14 + BT.SL_CHROME + BT.SL_SLACK, sectionH)
		assert.is_true(sectionH > tabH)
	end)
end)

describe("the shortcuts users actually use", function()
	it("opens the browser", function()
		ns:OpenBrowser()
		assert.equal("browser", MW.activeTab)
	end)

	it("toggles shut and open again", function()
		MW:Open()
		MW:Toggle()
		MW:Toggle()
		assert.is_truthy(MW.frame)
	end)
end)

describe("refresh", function()
	it("redraws the open tab without error", function()
		-- Fired on every GUILD_DATA_UPDATED, so it runs constantly in a live
		-- guild and is the most-repeated path in the addon.
		MW:Open("browser")
		assert.has_no.errors(function() MW:Refresh() end)
	end)

	it("redraws after the data underneath it changes", function()
		MW:Open("guild")
		local gdb = ns:GetGuildDb()
		gdb.skills["Ann-Testrealm"] = { [ALCHEMY] = { skillRank = 1, skillMax = 300 } }
		assert.has_no.errors(function() MW:Refresh() end)
	end)
end)
