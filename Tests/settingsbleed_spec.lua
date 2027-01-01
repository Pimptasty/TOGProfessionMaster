---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")
local ace = require("env.ace")

local ns, MW, savedDb

setup(function()
	ns = env.initDb()
	ace.load("AceConfig-3.0", "AceConfigDialog-3.0", "AceConfigRegistry-3.0")
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
	env.loadModule("Modules/Price.lua")
	env.loadModule("Modules/AHScanner.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("GUI/MainWindow.lua")
	env.loadModule("GUI/BrowserTab.lua")
	env.loadModule("GUI/CooldownsTab.lua")
	env.loadModule("GUI/MissingRecipesTab.lua")
	env.loadModule("GUI/GuildTab.lua")
	env.loadModule("GUI/AHProfitTab.lua")
	env.loadModule("GUI/ReagentTracker.lua")
	env.loadModule("GUI/Settings.lua")
	MW = ns.MainWindow

	local registry = LibStub("AceConfigRegistry-3.0")
	if not registry:GetOptionsTable("TOGProfessionMaster") then
		savedDb = ns.lib.db
		ns.lib:OnInitialize()
	end
end)

teardown(function()
	if savedDb then ns.lib.db = savedDb end
end)

before_each(function()
	env.installFrames()
	local gdb = env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true }, { name = "Bob", isOnline = true } })

	local ALCHEMY, POTION = 171, 2330
	env.spellsExist(POTION)
	env.setRecipeDB({
		[ALCHEMY] = { [POTION] = { name = "Healing Potion", icon = 1,
		                           reagents = { { name = "Peacebloom", itemId = 2447, count = 1 } },
		                           craftedItemId = 929 } },
	})
	gdb.recipes[ALCHEMY] = {
		[POTION] = { name = "Healing Potion", icon = 1,
		             reagents = { { name = "Peacebloom", itemId = 2447, count = 1 } },
		             crafters = { ["Testchar-Testrealm"] = ns:GetCurrentGuildTag() } },
	}
	gdb.skills["Testchar-Testrealm"] = { [ALCHEMY] = { skillRank = 300, skillMax = 300 } }
end)

after_each(function()
	local AceDialog = LibStub("AceConfigDialog-3.0")
	if AceDialog.OpenFrames["TOGProfessionMaster"] then
		AceDialog:Close("TOGProfessionMaster")
		env.wow.advanceTime(0.05)
	end
	if MW and MW.Close then pcall(function() MW:Close() end) end
end)

local function browserRawFrames()
	local BT = ns.BrowserTab
	local out = {}
	if BT._rowListHost then out[#out + 1] = BT._rowListHost end
	if BT._detailOuter then out[#out + 1] = BT._detailOuter end
	return out
end

local function isDescendantOf(frame, ancestor)
	local p = frame
	local guard = 0
	while p and guard < 50 do
		if p == ancestor then return true end
		p = p.GetParent and p:GetParent() or nil
		guard = guard + 1
	end
	return false
end

describe("opening Settings with the main window open", function()
	it("draws the main window with a Professions recipe list to begin with", function()
		ns:OpenBrowser()
		assert.is_truthy(MW.frame)
		assert.is_truthy(ns.BrowserTab._rowList)
		assert.is_truthy(ns.BrowserTab._rowListHost)
	end)

	it("leaves the recipe list parented inside the main window", function()
		ns:OpenBrowser()
		local host = assert(ns.BrowserTab._rowListHost)
		assert.is_true(isDescendantOf(host, MW.frame.frame or MW.frame))

		ns:OpenSettings()

		assert.is_true(isDescendantOf(host, MW.frame.frame or MW.frame))
	end)

	it("does not hand the main window's recipe list to the Settings dialog", function()
		ns:OpenBrowser()
		local host = assert(ns.BrowserTab._rowListHost)

		ns:OpenSettings()

		local AceDialog = LibStub("AceConfigDialog-3.0")
		local dlg = AceDialog.OpenFrames and AceDialog.OpenFrames["TOGProfessionMaster"]
		if not dlg then return pending("Settings dialog did not open in the harness") end
		assert.is_false(isDescendantOf(host, dlg.frame))
	end)

	it("never re-anchors the list to chrome that has been detached", function()
		ns:OpenBrowser()
		local BT        = ns.BrowserTab
		local host      = assert(BT._rowListHost)
		local container = assert(BT._container)

		local section = assert(BT._listSection)
		LibStub("AceGUI-3.0"):Release(section)
		for i = #container.children, 1, -1 do
			if container.children[i] == section then table.remove(container.children, i) end
		end

		if type(container.LayoutFinished) == "function" then
			container:LayoutFinished(0, 0)
		end

		assert.is_false(host:IsShown())
		assert.is_nil((host:GetPoint(1)))
	end)

	it("keeps every pooled row inside the main window, or hidden", function()
		ns:OpenBrowser()
		ns:OpenSettings()

		local stray = {}
		for _, f in ipairs(browserRawFrames()) do
			if f:IsShown() and not isDescendantOf(f, MW.frame.frame or MW.frame) then
				stray[#stray + 1] = tostring(f._name or f)
			end
		end
		assert.equal(0, #stray)
	end)
end)
