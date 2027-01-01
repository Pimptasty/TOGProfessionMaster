---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env    = require("env_togpm")
local frames = require("env.frames")

local ns, RW, saved, printed

local THORIUM, FELCLOTH = 12359, 14256
local TRANSMUTE, MOONCLOTH_CRAFT = 17187, 18560

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/ReagentWatch.lua")
	RW = ns.ReagentWatch
end)

local function bagsHolding(contents)
	local slots = {}
	for itemId, count in pairs(contents or {}) do
		slots[#slots + 1] = { itemID = itemId, stackCount = count }
	end
	ns.GetNumBagSlots       = function() return 0 end
	ns.GetContainerNumSlots = function() return #slots end
	ns.GetContainerItemInfo = function(_, _bag, slot) return slots[slot] end
end

before_each(function()
	env.installFrames()
	env.resetDb()

	saved = {
		GetCooldownData      = ns.GetCooldownData,
		GetNumBagSlots       = ns.GetNumBagSlots,
		GetContainerNumSlots = ns.GetContainerNumSlots,
		GetContainerItemInfo = ns.GetContainerItemInfo,
		Print                = ns.Print,
		_GetItemInfo         = _G.GetItemInfo,
	}

	printed = {}
	ns.Print = function(_, msg) printed[#printed + 1] = tostring(msg) end
	env.itemAPI("GetItemInfo", function(itemId)
		return ({ [THORIUM] = "Thorium Bar", [FELCLOTH] = "Felcloth" })[itemId]
	end)
	ns.GetCooldownData = function()
		return {
			reagents      = { [TRANSMUTE]        = { id = THORIUM,  qty = 2 } },
			transReagents = { [MOONCLOTH_CRAFT]  = { id = FELCLOTH, qty = 1 } },
		}
	end

	bagsHolding({})
	ns.lib.db.char.shoppingList   = {}
	ns.lib.db.char.shoppingAlerts = {}
	RW:_ResetAlertLatch()
end)

after_each(function()
	for name, fn in pairs(saved or {}) do
		if name == "_GetItemInfo" then env.itemAPI("GetItemInfo", fn) else ns[name] = fn end
	end
end)

local function queue(spellId, quantity)
	ns.lib.db.char.shoppingList[spellId] = { quantity = quantity }
end

local function bagUpdate()
	frames.fireEvent("BAG_UPDATE")
end

describe("reagent counts", function()
	it("tells the tabs to repaint on every bag change", function()
		local listener, fired = {}, 0
		ns.RegisterCallback(listener, "REAGENT_WATCH_UPDATED",
			function() fired = fired + 1 end)
		bagUpdate()
		bagUpdate()
		ns.UnregisterCallback(listener, "REAGENT_WATCH_UPDATED")
		assert.equal(2, fired)
	end)

	it("drops the old watch list's saved table at login", function()
		local KEY = "reagentWatch"
		ns.lib.db.char[KEY] = { [THORIUM] = true }
		assert.is_not_nil(ns.lib.db.char[KEY])
		frames.fireEvent("PLAYER_LOGIN")
		assert.is_nil(ns.lib.db.char[KEY])
	end)
end)

describe("the craft-ready alert", function()
	it("fires once when the reagents first arrive", function()
		queue(TRANSMUTE, 1)
		bagsHolding({ [THORIUM] = 2 })
		bagUpdate()
		assert.equal(1, #printed)
		assert.is_truthy(printed[1]:find("Thorium Bar", 1, true))
	end)

	it("stays quiet while the reagents are still sitting there", function()
		queue(TRANSMUTE, 1)
		bagsHolding({ [THORIUM] = 2 })
		bagUpdate()
		bagUpdate()
		bagUpdate()
		assert.equal(1, #printed)
	end)

	it("says nothing while the reagents are short", function()
		queue(TRANSMUTE, 1)
		bagsHolding({ [THORIUM] = 1 })
		bagUpdate()
		assert.equal(0, #printed)
	end)

	it("re-arms after the bags drop below, and alerts again on restock", function()
		queue(TRANSMUTE, 1)
		bagsHolding({ [THORIUM] = 2 })
		bagUpdate()
		assert.equal(1, #printed)

		bagsHolding({ [THORIUM] = 0 })
		bagUpdate()
		assert.equal(1, #printed)

		bagsHolding({ [THORIUM] = 2 })
		bagUpdate()
		assert.equal(2, #printed)
	end)

	it("counts the queued quantity, not one craft", function()
		queue(TRANSMUTE, 3)
		bagsHolding({ [THORIUM] = 5 })
		bagUpdate()
		assert.equal(0, #printed)

		bagsHolding({ [THORIUM] = 6 })
		bagUpdate()
		assert.equal(1, #printed)
	end)

	it("works for a craft that only the transmute catalogue knows", function()
		queue(MOONCLOTH_CRAFT, 2)
		bagsHolding({ [FELCLOTH] = 2 })
		bagUpdate()
		assert.equal(1, #printed)
	end)

	it("alerts for an ordinary recipe from the reagents the entry carries", function()
		ns.lib.db.char.shoppingList[555] = { name = "Runecloth Bag", quantity = 2,
			reagents = {
				{ itemId = THORIUM,  count = 1, name = "Thorium Bar" },
				{ itemLink = "|Hitem:" .. FELCLOTH .. "::|h[Felcloth]|h", count = 3 },
			} }
		bagsHolding({ [THORIUM] = 2, [FELCLOTH] = 5 })
		bagUpdate()
		assert.equal(0, #printed)

		bagsHolding({ [THORIUM] = 2, [FELCLOTH] = 6 })
		bagUpdate()
		assert.equal(1, #printed)
		assert.is_truthy(printed[1]:find("Runecloth Bag", 1, true))
		assert.is_truthy(printed[1]:find("all 2 reagents", 1, true))
	end)

	it("prefers the entry's reagents over the cooldown catalogue", function()
		ns.lib.db.char.shoppingList[TRANSMUTE] = { quantity = 1,
			reagents = { { itemId = FELCLOTH, count = 1 } } }
		bagsHolding({ [FELCLOTH] = 1 })
		bagUpdate()
		assert.equal(1, #printed)
		assert.is_truthy(printed[1]:find("Felcloth", 1, true))
	end)

	it("never touches the crafter-online opt-in", function()
		local optIn = ns.lib.db.char.shoppingAlerts
		optIn[MOONCLOTH_CRAFT] = true
		queue(TRANSMUTE, 1)
		queue(MOONCLOTH_CRAFT, 1)
		bagsHolding({ [THORIUM] = 2 })
		bagUpdate()
		assert.equal(1, #printed)
		assert.is_nil(optIn[TRANSMUTE])
		assert.is_true(optIn[MOONCLOTH_CRAFT])

		frames.fireEvent("PLAYER_LOGIN")
		assert.is_nil(optIn[TRANSMUTE])
		assert.is_true(optIn[MOONCLOTH_CRAFT])
	end)

	it("re-arms an entry taken off the list, without ClearAlert", function()
		queue(TRANSMUTE, 1)
		bagsHolding({ [THORIUM] = 2 })
		bagUpdate()
		assert.equal(1, #printed)
		ns.lib.db.char.shoppingList[TRANSMUTE] = nil
		bagUpdate()
		queue(TRANSMUTE, 1)
		bagUpdate()
		assert.equal(2, #printed)
	end)

	it("ignores a queued craft whose reagents are unknown", function()
		queue(424242, 1)
		bagsHolding({ [THORIUM] = 99 })
		assert.has_no.errors(bagUpdate)
		assert.equal(0, #printed)
	end)
end)

describe("login", function()
	it("does not announce something already sitting in your bags", function()
		queue(TRANSMUTE, 1)
		bagsHolding({ [THORIUM] = 2 })
		frames.fireEvent("PLAYER_LOGIN")
		assert.equal(0, #printed)
	end)

	it("arms the latch silently, so no alert comes on the next bag change", function()
		queue(TRANSMUTE, 1)
		bagsHolding({ [THORIUM] = 2 })
		frames.fireEvent("PLAYER_LOGIN")
		bagUpdate()
		assert.equal(0, #printed)
	end)

	it("leaves a short craft un-armed, so restocking still alerts", function()
		queue(TRANSMUTE, 1)
		bagsHolding({ [THORIUM] = 1 })
		frames.fireEvent("PLAYER_LOGIN")
		bagsHolding({ [THORIUM] = 2 })
		bagUpdate()
		assert.equal(1, #printed)
	end)
end)

describe("ClearAlert", function()
	it("re-arms a craft removed from the shopping list and queued again", function()
		queue(TRANSMUTE, 1)
		bagsHolding({ [THORIUM] = 2 })
		bagUpdate()
		assert.equal(1, #printed)

		RW:ClearAlert(TRANSMUTE)
		bagUpdate()
		assert.equal(2, #printed)
	end)
end)
