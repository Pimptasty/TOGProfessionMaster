---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, MW

setup(function()
	ns = env.initDb()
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
	MW = ns.MainWindow
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true } })
	env.setRecipeDB({})
end)

after_each(function()
	if MW and MW.Close then pcall(function() MW:Close() end) end
end)

local function openHelpIcon()
	ns:OpenBrowser()
	return assert(MW._helpIcon, "help icon not built")
end

local function enter(help)
	local onEnter = assert(help:GetScript("OnEnter"), "help icon has no OnEnter")
	onEnter(help)
	return help
end

local function hoverHelpIcon()
	return enter(openHelpIcon())
end

local function leaveHelpIcon(help)
	local onLeave = assert(help:GetScript("OnLeave"), "help icon has no OnLeave")
	onLeave(help)
end

describe("the help icon restores GameTooltip's minimum width", function()
	it("raises it while hovered, so the help text reads as paragraphs", function()
		hoverHelpIcon()
		assert.equal(280, _G.GameTooltip:GetMinimumWidth())
	end)

	it("puts it back to 0 on leave when nothing had set one", function()
		local help = hoverHelpIcon()
		leaveHelpIcon(help)
		assert.equal(0, _G.GameTooltip:GetMinimumWidth())
	end)

	it("leaves no floor behind for the next tooltip in the game", function()
		local help = hoverHelpIcon()
		leaveHelpIcon(help)
		local width = _G.GameTooltip:GetMinimumWidth()
		assert.equal(0, width)
	end)

	it("restores another addon's width rather than zeroing it", function()
		_G.GameTooltip:SetMinimumWidth(360)
		local help = hoverHelpIcon()
		assert.equal(280, _G.GameTooltip:GetMinimumWidth(), "our width did not take effect")
		leaveHelpIcon(help)
		assert.equal(360, _G.GameTooltip:GetMinimumWidth())
	end)

	it("restores the FORCED flag, not just the width", function()
		_G.GameTooltip:SetMinimumWidth(360, true)
		local help = hoverHelpIcon()
		leaveHelpIcon(help)
		local width, forced = _G.GameTooltip:GetMinimumWidth()
		assert.equal(360, width)
		assert.is_true(forced, "the forced flag was dropped by the restore")
	end)

	it("survives repeated hovers without accumulating", function()
		local help = openHelpIcon()
		for _ = 1, 3 do
			enter(help)
			leaveHelpIcon(help)
		end
		assert.equal(0, _G.GameTooltip:GetMinimumWidth())
	end)
end)
