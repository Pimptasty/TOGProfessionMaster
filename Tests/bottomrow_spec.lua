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

local function windowWidget()
	return MW.frame
end

local function sizers(widget)
	return { s = widget.sizer_s, se = widget.sizer_se, e = widget.sizer_e }
end

local function topSizerLevel(widget)
	local top = -1
	for _, sz in pairs(sizers(widget)) do
		if sz and sz.IsMouseEnabled and sz:IsMouseEnabled() then
			local lvl = sz:GetFrameLevel() or 0
			if lvl > top then top = lvl end
		end
	end
	return top
end

describe("the AceGUI frame really does lay mouse-enabled sizers on the bottom", function()
	it("creates a bottom strip and a bottom-right corner", function()
		ns:OpenBrowser()
		local sz = sizers(windowWidget())
		assert.is_truthy(sz.s)
		assert.is_truthy(sz.se)
	end)

	it("overlaps the bottom-row icons, which is the whole problem", function()
		ns:OpenBrowser()
		local frames = require("env.frames")
		local sz = sizers(windowWidget())
		local gear = assert(ns.MainWindow._gearIcon)
		assert.is_true(frames.overlaps(gear, sz.s),
			"gear does not overlap the bottom resize strip — premise no longer holds")
	end)
end)

describe("bottom-row buttons clear the resize strips", function()
	it("the settings gear does", function()
		ns:OpenBrowser()
		local w = windowWidget()
		local gear = assert(MW._gearIcon, "gear icon not built")
		assert.is_true(gear:GetFrameLevel() > topSizerLevel(w),
			"gear sits at or below the resize strips, so its lower half eats clicks")
	end)

	it("the help icon does", function()
		ns:OpenBrowser()
		local w = windowWidget()
		local help = assert(MW._helpIcon, "help icon not built")
		assert.is_true(help:GetFrameLevel() > topSizerLevel(w),
			"help icon sits at or below the resize strips")
	end)
end)

describe("the sweep — nothing else on the window sits under a sizer", function()
	it("every raw frame WE park on the window clears the strips", function()
		ns:OpenBrowser()
		local frames = require("env.frames")
		local w   = windowWidget()
		local sz  = sizers(w)
		local top = topSizerLevel(w)

		local ours = {
			_helpIcon = ns.MainWindow._helpIcon,
			_gearIcon = ns.MainWindow._gearIcon,
		}
		local offenders = {}
		for name, child in pairs(ours) do
			local hits = {}
			for k, s in pairs(sz) do
				if s and frames.overlaps(child, s) then hits[#hits + 1] = k end
			end
			if #hits > 0 and (child:GetFrameLevel() or 0) <= top then
				offenders[#offenders + 1] = ("%s level=%s over sizer_%s"):format(
					name, tostring(child:GetFrameLevel()), table.concat(hits, "+"))
			end
		end
		table.sort(offenders)
		assert.equal("", table.concat(offenders, " | "))
	end)
end)

