---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")
local wow    = require("env.wow")
local frames = require("env.frames")

local ns, Ace, savedGlobals
local POTION = 118

local function fakeTooltip(name)
	local t = { _name = name, lines = {}, scripts = {}, showHooks = {} }
	t.hasScript  = { OnTooltipSetItem = true, OnTooltipCleared = true }
	t.AddLine    = function(_, text) t.lines[#t.lines + 1] = tostring(text) end
	t.HasScript  = function(_, ev) return t.hasScript[ev] == true end
	t.HookScript = function(_, ev, fn)
		if not t.hasScript[ev] then
			error("bad argument #2 to '?' (Usage: local success = self:HookScript(scriptTypeName, script [, bindingType]))")
		end
		t.scripts[ev] = t.scripts[ev] or {}; table.insert(t.scripts[ev], fn)
	end
	t.Show       = function() end
	t.GetItem    = function() return t._itemName, t._itemLink end
	t.IsOwned    = function() return false end
	t.SetOwner   = function() end
	t.Hide       = function() end
	t.ClearLines = function() t.lines = {} end
	t.NumLines   = function() return #t.lines end
	t.IsShown    = function() return true end
	t.SetText    = function() end
	t.SetItem    = function(_, id)
		t._itemName, t._itemLink = "Item", "|cffffffff|Hitem:" .. id .. "|h[x]|h|r"
	end
	return t
end

local TOOLTIP_GLOBALS = { "GameTooltip", "ItemRefTooltip",
                          "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3" }

local function installTooltipFrames()
	local made = {}
	for _, n in ipairs(TOOLTIP_GLOBALS) do
		made[n] = fakeTooltip(n)
		_G[n] = made[n]
	end
	return made
end

local function login()
	frames.fireEvent("PLAYER_LOGIN")
end

setup(function()
	ns = env.initDb()
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("Tooltip.lua")
	Ace = ns.lib
end)

before_each(function()
	env.install()
	local gdb = env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true }, { name = "Bob", isOnline = true } })
	env.setRecipeDB({
		[171] = { [2330] = { name = "Minor Healing Potion", craftedItemId = POTION, teaches = 2330 } },
	})
	gdb.recipes[171] = { [2330] = { crafters = { ["Bob-Testrealm"] = ns:GetCurrentGuildTag() } } }
	_G.GetItemInfo = function() return nil end
	Ace.db.profile.tooltipShowCrafters = true
	Ace.db.profile.tooltipShowIds      = false

	savedGlobals = {}
	for _, n in ipairs(TOOLTIP_GLOBALS) do savedGlobals[n] = _G[n] end
	savedGlobals.TooltipDataProcessor = _G.TooltipDataProcessor
end)

after_each(function()
	for _, n in ipairs(TOOLTIP_GLOBALS) do _G[n] = savedGlobals[n] end
	_G.TooltipDataProcessor = savedGlobals.TooltipDataProcessor
end)

describe("which tooltip frames get hooked", function()
	it("hooks all five, not just GameTooltip", function()
		local tips = installTooltipFrames()
		login()
		for name, tt in pairs(tips) do
			assert.is_truthy(tt.scripts["OnTooltipSetItem"],
				name .. " never got an OnTooltipSetItem hook")
		end
	end)

	it("hooks OnTooltipCleared too, on every frame", function()
		local tips = installTooltipFrames()
		login()
		for name, tt in pairs(tips) do
			assert.is_truthy(tt.scripts["OnTooltipCleared"], name .. " never got a cleared hook")
		end
	end)

	it("hooks OnTooltipAddMoney where the frame has it, so the sell row can stand down", function()
		local tips = installTooltipFrames()
		tips.GameTooltip.hasScript.OnTooltipAddMoney = true
		login()
		local hooks = tips.GameTooltip.scripts.OnTooltipAddMoney
		assert.is_truthy(hooks, "GameTooltip never got an OnTooltipAddMoney hook")
		hooks[1](tips.GameTooltip)
		assert.is_true(tips.GameTooltip._togpmGameSell)
		assert.is_nil(tips.ItemRefTooltip.scripts.OnTooltipAddMoney)
	end)

	it("survives a client missing some of those frames", function()
		installTooltipFrames()
		_G.ShoppingTooltip2, _G.ShoppingTooltip3 = nil, nil
		assert.has_no.errors(login)
		assert.is_truthy(_G.GameTooltip.scripts["OnTooltipSetItem"])
	end)

	it("skips OnTooltipSetItem on a client whose tooltips lack it, and still hooks the rest", function()
		local tips = installTooltipFrames()
		for _, tt in pairs(tips) do tt.hasScript.OnTooltipSetItem = nil end
		local registered = 0
		_G.TooltipDataProcessor = { AddTooltipPostCall = function() registered = registered + 1 end }
		_G.Enum = _G.Enum or {}
		_G.Enum.TooltipDataType = { Item = 1 }
		assert.has_no.errors(login)
		for name, tt in pairs(tips) do
			assert.is_nil(tt.scripts.OnTooltipSetItem, name .. " was hooked on a script it lacks")
			assert.is_truthy(tt.scripts.OnTooltipCleared, name .. " lost its cleared hook")
		end
		assert.equal(1, registered)
	end)
end)

describe("the legacy hook registers UNCONDITIONALLY", function()
	it("is installed even when the modern path is available", function()
		local tips = installTooltipFrames()
		_G.TooltipDataProcessor = { AddTooltipPostCall = function() end }
		_G.Enum = _G.Enum or {}
		_G.Enum.TooltipDataType = { Item = 1 }
		login()
		assert.is_truthy(tips.GameTooltip.scripts["OnTooltipSetItem"],
			"legacy hook was skipped because the modern path looked available")
	end)

	it("registers the modern post-call when the client offers one", function()
		installTooltipFrames()
		local registered = {}
		_G.TooltipDataProcessor = {
			AddTooltipPostCall = function(kind, fn) registered[#registered + 1] = { kind, fn } end,
		}
		_G.Enum = _G.Enum or {}
		_G.Enum.TooltipDataType = { Item = 7 }
		login()
		assert.equal(1, #registered)
		assert.equal(7, registered[1][1])
	end)

	it("does not reach for the modern path when the client has none", function()
		installTooltipFrames()
		_G.TooltipDataProcessor = nil
		assert.has_no.errors(login)
		assert.is_truthy(_G.GameTooltip.scripts["OnTooltipSetItem"])
	end)

	it("appends through the modern post-call when it does fire", function()
		installTooltipFrames()
		local postCall
		_G.TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCall = fn end }
		_G.Enum = _G.Enum or {}
		_G.Enum.TooltipDataType = { Item = 1 }
		login()
		assert.is_function(postCall)
		_G.GameTooltip:SetItem(POTION)
		postCall(_G.GameTooltip, { id = POTION })
		assert.is_truthy(table.concat(_G.GameTooltip.lines, "\n"):find("Bob", 1, true))
	end)
end)

describe("the dedup that stops three paths tripling the lines", function()
	it("appends once when two paths fire for the same tooltip", function()
		installTooltipFrames()
		local postCall
		_G.TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCall = fn end }
		_G.Enum = _G.Enum or {}
		_G.Enum.TooltipDataType = { Item = 1 }
		login()

		local tt = _G.GameTooltip
		tt:SetItem(POTION)
		postCall(tt, { id = POTION })
		for _, fn in ipairs(tt.scripts["OnTooltipSetItem"]) do fn(tt) end

		local hits = select(2, table.concat(tt.lines, "\n"):gsub("Bob", ""))
		assert.equal(1, hits)
	end)

	it("clears the flag so the NEXT item gets its lines", function()
		installTooltipFrames()
		login()
		local tt = _G.GameTooltip
		tt:SetItem(POTION)
		for _, fn in ipairs(tt.scripts["OnTooltipSetItem"]) do fn(tt) end
		assert.is_truthy(table.concat(tt.lines, "\n"):find("Bob", 1, true))

		for _, fn in ipairs(tt.scripts["OnTooltipCleared"]) do fn(tt) end
		tt.lines = {}
		for _, fn in ipairs(tt.scripts["OnTooltipSetItem"]) do fn(tt) end
		assert.is_truthy(table.concat(tt.lines, "\n"):find("Bob", 1, true))
	end)
end)

describe("the Show-hook fallback", function()
	it("is deferred, not registered immediately", function()
		installTooltipFrames()
		local hooked = 0
		local realHook = _G.hooksecurefunc
		_G.hooksecurefunc = function(t, m, ...)
			if m == "Show" then hooked = hooked + 1 end
			return realHook(t, m, ...)
		end

		login()
		assert.equal(0, hooked, "Show-hook registered immediately; the ordering delay is gone")

		wow.advanceTime(3)
		assert.is_true(hooked > 0, "Show-hook never registered after the delay")
		_G.hooksecurefunc = realHook
	end)

	it("registers straight away on a client with no C_Timer", function()
		installTooltipFrames()
		local savedTimer = _G.C_Timer
		_G.C_Timer = nil
		local hooked = 0
		local realHook = _G.hooksecurefunc
		_G.hooksecurefunc = function(t, m, ...)
			if m == "Show" then hooked = hooked + 1 end
			return realHook(t, m, ...)
		end

		login()
		assert.is_true(hooked > 0, "no deferral available, so it should have registered inline")

		_G.hooksecurefunc = realHook
		_G.C_Timer = savedTimer
	end)

	it("dedups on the ITEM ID, not on a truthy flag", function()
		installTooltipFrames()
		login()
		wow.advanceTime(3)

		local tt = _G.GameTooltip
		tt._togpmAppended = 99999
		tt:SetItem(POTION)
		tt:Show()
		assert.is_truthy(table.concat(tt.lines, "\n"):find("Bob", 1, true),
			"a stale flag from another item swallowed this one")
	end)

	it("forgets the previous item's per-hover flags when no Cleared ran between", function()
		installTooltipFrames()
		login()
		wow.advanceTime(3)

		local tt = _G.GameTooltip
		tt._togpmAppended    = 99999
		tt._togpmRecipeBlock = "stale"
		tt._togpmVendorBlock = "stale"
		tt._togpmBranded     = "stale"
		tt._togpmGameSell    = 99999
		tt:SetItem(POTION)
		tt:Show()
		assert.are_not.equal("stale", tt._togpmRecipeBlock)
		assert.are_not.equal("stale", tt._togpmVendorBlock)
		assert.are_not.equal("stale", tt._togpmBranded)
		assert.are_not.equal(99999, tt._togpmGameSell)
		assert.equal(POTION, tt._togpmAppended)
	end)

	it("stays quiet for a tooltip showing no item", function()
		installTooltipFrames()
		login()
		wow.advanceTime(3)
		local tt = _G.GameTooltip
		assert.has_no.errors(function() tt:Show() end)
		assert.equal(0, #tt.lines)
	end)
end)
