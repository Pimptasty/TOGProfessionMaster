---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns
local ITEM = 21850

setup(function()
	ns = env.initDb()
end)

local savedInfo, savedGetInfo, savedCreate

before_each(function()
	env.install()
	ns._itemTTText = nil
	savedInfo = _G.C_TooltipInfo
	savedGetInfo = ns.Item.GetInfo
	savedCreate = _G.CreateFrame
	ns.Item.GetInfo = function() return "Azure Gustwoven Belt" end
end)

after_each(function()
	_G.C_TooltipInfo = savedInfo
	ns.Item.GetInfo = savedGetInfo
	_G.CreateFrame = savedCreate
end)

describe("GetItemTooltipSearchText with C_TooltipInfo", function()
	it("reads the game's own tooltip lines and never builds a tooltip frame other addons write into", function()
		local created = 0
		_G.CreateFrame = function(...) created = created + 1; return savedCreate(...) end
		_G.C_TooltipInfo = { GetItemByID = function(id)
			assert.equal(ITEM, id)
			return { lines = {
				{ leftText = "Azure Gustwoven Belt" },
				{ leftText = "Waist", rightText = "Cloth" },
				{ leftText = "+5 Intellect" },
			} }
		end }
		assert.equal("azure gustwoven belt waist +5 intellect", ns:GetItemTooltipSearchText(ITEM))
		assert.equal(0, created)
	end)

	it("keeps a crafter's name out of the text when no tooltip line names them", function()
		_G.C_TooltipInfo = { GetItemByID = function()
			return { lines = { { leftText = "Azure Gustwoven Belt" } } }
		end }
		local text = ns:GetItemTooltipSearchText(ITEM)
		assert.equal("azure gustwoven belt", text)
		assert.is_nil(text:find("vishi", 1, true))
	end)

	it("skips empty and malformed lines", function()
		_G.C_TooltipInfo = { GetItemByID = function()
			return { lines = { { leftText = "" }, "junk", { leftText = 7 }, { leftText = "Belt" } } }
		end }
		assert.equal("belt", ns:GetItemTooltipSearchText(ITEM))
	end)

	it("caches an item with no lines as empty, and answers nil for it", function()
		local calls = 0
		_G.C_TooltipInfo = { GetItemByID = function() calls = calls + 1 end }
		assert.is_nil(ns:GetItemTooltipSearchText(ITEM))
		assert.is_nil(ns:GetItemTooltipSearchText(ITEM))
		assert.equal(1, calls)
		assert.is_false(ns._itemTTText[ITEM])
	end)

	it("waits for the client to have the item before reading it", function()
		local calls = 0
		_G.C_TooltipInfo = { GetItemByID = function() calls = calls + 1; return { lines = {} } end }
		ns.Item.GetInfo = function() return nil end
		assert.is_nil(ns:GetItemTooltipSearchText(ITEM))
		assert.equal(0, calls)
	end)
end)
