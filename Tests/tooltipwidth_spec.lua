---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local SPELL_ID, CRAFTED_ID = 3967, 4394

local BREADCRUMB = "ATT > Zone > Kalimdor > Tanaris > Professions > Engineering"
local TITLE      = "Schematic: Advanced Target Dummy"

local ns, IL, frames
local real = {}

setup(function()
	ns = env.initDb()
	frames = env.installFrames()
	env.loadModule("GUI/SharedWidgets.lua")
	IL = ns.ItemLink
	real.Bank, real.Price, real.GetItemDB = ns.Bank, ns.Price, ns.GetItemDB
end)

before_each(function()
	frames = env.installFrames()
	env.resetDb()
	frames.setStringWidth(BREADCRUMB, 580)
	frames.setStringWidth(TITLE, 300)
	ns.Bank, ns.Price = nil, nil
	ns.GetItemDB = function() return nil end
end)

after_each(function()
	ns.Bank, ns.Price, ns.GetItemDB = real.Bank, real.Price, real.GetItemDB
end)

local function newTip()
	local tip = _G.GameTooltip
	tip:ClearLines()
	return tip
end

describe("an unwrapped line sets the frame — which is the whole mechanism", function()
	it("a long UNWRAPPED line widens the tooltip", function()
		local tip = newTip()
		tip:AddLine(TITLE)
		local narrow = tip:GetWidth()

		tip:AddLine(BREADCRUMB)
		assert.is_true(tip:GetWidth() > narrow)
	end)

	it("the SAME line wrapped does not widen it", function()
		local tip = newTip()
		tip:AddLine(TITLE)
		local narrow = tip:GetWidth()

		tip:AddLine(BREADCRUMB, nil, nil, nil, true)
		assert.equal(narrow, tip:GetWidth())
	end)

	it("a tooltip whose EVERY line wraps derives no width at all", function()
		local tip = newTip()
		tip:AddLine(TITLE, nil, nil, nil, true)
		tip:AddLine(BREADCRUMB, nil, nil, nil, true)
		assert.equal(0, tip:GetWidth())
	end)

	it("leaving the title unwrapped is what gives it one back", function()
		local tip = newTip()
		tip:AddLine(TITLE)
		tip:AddLine(BREADCRUMB, nil, nil, nil, true)
		assert.is_true(tip:GetWidth() > 0)
	end)
end)

describe("the shim is what stops a third party setting our width", function()
	it("WITHOUT it, a foreign unwrapped line widens the tooltip", function()
		local tip = newTip()
		tip:AddLine(TITLE)
		local narrow = tip:GetWidth()

		ns.GetItemDB = function()
			return { AttachExternalRecipeInfo = function(_, tt, _spellID)
				tt:AddLine(BREADCRUMB)
			end }
		end
		local idb = ns:GetItemDB()
		idb:AttachExternalRecipeInfo(tip, SPELL_ID)
		assert.is_true(tip:GetWidth() > narrow)
	end)

	it("WITH it, the identical call leaves the width alone", function()
		local tip = newTip()
		tip:AddLine(TITLE)
		local narrow = tip:GetWidth()

		ns.GetItemDB = function()
			return { AttachExternalRecipeInfo = function(_, tt, _spellID)
				tt:AddLine(BREADCRUMB)
			end }
		end
		IL.AppendIntegrations(tip, SPELL_ID, CRAFTED_ID)

		assert.equal(narrow, tip:GetWidth())
	end)

	it("and the line is still THERE — it wraps, it is not dropped", function()
		local tip = newTip()
		ns.GetItemDB = function()
			return { AttachExternalRecipeInfo = function(_, tt, _spellID)
				tt:AddLine(BREADCRUMB)
			end }
		end
		IL.AppendIntegrations(tip, SPELL_ID, CRAFTED_ID)

		local found = false
		for _, line in ipairs(tip._lines or {}) do
			if line.left == BREADCRUMB then found = true end
		end
		assert.is_true(found)
	end)
end)

describe("a double line costs BOTH halves, not the wider one", function()
	it("sums left + gap + right", function()
		frames.setStringWidth("Requires", 100)
		frames.setStringWidth("Engineering (185)", 200)

		local tip = newTip()
		tip:AddDoubleLine("Requires", "Engineering (185)")
		local expected = 100 + frames.tooltipDoubleGap + 200 + frames.tooltipPadding * 2
		assert.equal(expected, tip:GetWidth())
	end)

	it("so a double line can beat a longer single one", function()
		frames.setStringWidth("Requires", 100)
		frames.setStringWidth("Engineering (185)", 200)
		frames.setStringWidth("a single line", 250)

		local tip = newTip()
		tip:AddLine("a single line")
		local single = tip:GetWidth()

		tip:AddDoubleLine("Requires", "Engineering (185)")
		assert.is_true(tip:GetWidth() > single)
	end)
end)
