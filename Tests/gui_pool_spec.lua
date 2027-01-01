---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, GUI

setup(function()
	ns = env.initDb()
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("GUI/MainWindow.lua")
end)

before_each(function()
	env.installFrames()
	GUI = env.aceGUI()
end)

describe("AceGUIFrameScripts", function()
	it("installs the script on the widget's own frame", function()
		local group = GUI:Create("SimpleGroup")
		local hits  = 0

		ns.AceGUIFrameScripts(group, {
			OnMouseDown = function(_, button) hits = button end,
		})

		group.frame:GetScript("OnMouseDown")(group.frame, "RightButton")
		assert.equal("RightButton", hits)
	end)

	it("RESTORES the prior script on release, rather than nilling it", function()
		local group = GUI:Create("SimpleGroup")
		local prior = function() end
		group.frame:SetScript("OnMouseDown", prior)

		ns.AceGUIFrameScripts(group, { OnMouseDown = function() end })
		assert.is_not.equal(prior, group.frame:GetScript("OnMouseDown"))

		GUI:Release(group)
		assert.equal(prior, group.frame:GetScript("OnMouseDown"))
	end)

	it("clears a script that had no prior handler", function()
		local group = GUI:Create("SimpleGroup")
		group.frame:SetScript("OnMouseDown", nil)
		assert.is_nil(group.frame:GetScript("OnMouseDown"))

		ns.AceGUIFrameScripts(group, { OnMouseDown = function() end })
		GUI:Release(group)

		assert.is_nil(group.frame:GetScript("OnMouseDown"))
	end)

	it("does not fire for the next owner of a recycled widget", function()
		local group, fired = GUI:Create("SimpleGroup"), false
		ns.AceGUIFrameScripts(group, {
			OnMouseDown = function() fired = true end,
		})
		GUI:Release(group)

		local recycled = GUI:Create("SimpleGroup")
		local handler  = recycled.frame:GetScript("OnMouseDown")
		if handler then handler(recycled.frame, "LeftButton") end
		assert.is_false(fired)
	end)

	it("restores every event it was given, not just the first", function()
		local group = GUI:Create("SimpleGroup")
		local a, b = function() end, function() end
		group.frame:SetScript("OnMouseDown", a)
		group.frame:SetScript("OnMouseUp", b)

		ns.AceGUIFrameScripts(group, {
			OnMouseDown = function() end,
			OnMouseUp   = function() end,
		})
		GUI:Release(group)

		assert.equal(a, group.frame:GetScript("OnMouseDown"))
		assert.equal(b, group.frame:GetScript("OnMouseUp"))
	end)

	it("ignores a widget with no frame, and a nil script table", function()
		assert.has_no.errors(function() ns.AceGUIFrameScripts(nil, {}) end)
		assert.has_no.errors(function() ns.AceGUIFrameScripts({}, {}) end)
		assert.has_no.errors(function() ns.AceGUIFrameScripts(GUI:Create("SimpleGroup"), nil) end)
	end)
end)

describe("list scroll speed", function()
	local saved
	before_each(function() saved = ns.lib.db.profile.listScrollRows end)
	after_each(function() ns.lib.db.profile.listScrollRows = saved end)

	local function fakeList()
		local rl = { rows = nil }
		function rl:SetWheelRows(n) self.rows = n end
		return rl
	end

	it("defaults to one row and floors bad values to at least one", function()
		ns.lib.db.profile.listScrollRows = nil
		assert.equal(1, ns.GUI.WheelRows())
		ns.lib.db.profile.listScrollRows = 0
		assert.equal(1, ns.GUI.WheelRows())
		ns.lib.db.profile.listScrollRows = 4.7
		assert.equal(4, ns.GUI.WheelRows())
	end)

	it("applies the setting to a list and reaches it live on a change", function()
		ns.lib.db.profile.listScrollRows = 3
		local rl = fakeList()
		assert.equal(rl, ns.GUI.ScrollSpeed(rl))
		assert.equal(3, rl.rows)
		ns.lib.db.profile.listScrollRows = 7
		ns.GUI.ApplyScrollSpeed()
		assert.equal(7, rl.rows)
	end)

	it("leaves a list from an older library alone", function()
		local old = {}
		assert.equal(old, ns.GUI.ScrollSpeed(old))
		assert.has_no.errors(function() ns.GUI.ApplyScrollSpeed() end)
	end)

	it("gives a ParkList-built list the setting", function()
		ns.lib.db.profile.listScrollRows = 5
		local owner, group = {}, GUI:Create("SimpleGroup")
		local rl = ns.GUI.ParkList(owner, "_list", group, function() return fakeList() end)
		assert.equal(5, rl.rows)
		GUI:Release(group)
	end)

	it("the REAL RowList takes it (LibAceGUIWidgets MINOR 55)", function()
		local W = LibStub("LibAceGUIWidgets-1.0")
		local host = CreateFrame("Frame", nil, UIParent)
		local rl = W.RowList:New(host, { rowHeight = 14, columns = { { key = "name" } } })
		assert.is_function(rl.SetWheelRows, "LibAceGUIWidgets older than MINOR 55 is loaded")
		ns.lib.db.profile.listScrollRows = 6
		ns.GUI.ScrollSpeed(rl)
		assert.equal(6, rl:GetWheelRows())
		rl:Detach()
	end)
end)
