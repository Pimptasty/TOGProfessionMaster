---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local SCROLL = 12656
local QUAIL  = 8952

local ns, IL, Ace, realGetItemDB, realGetVendorBuy, savedEnum

setup(function()
	ns = env.initDb()
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
	env.loadModule("Modules/Price.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("Tooltip.lua")
	IL  = ns.ItemLink
	Ace = ns.lib
	realGetItemDB = ns.GetItemDB
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	ns.sourceDB = {}
	ns._recipeItemIndex = nil
	realGetVendorBuy = realGetVendorBuy or ns.Price.GetVendorBuy
	ns.Price.GetVendorBuy = realGetVendorBuy
	ns._itemDB = false
	savedEnum = _G.Enum
end)

after_each(function()
	ns.sourceDB = {}
	ns._recipeItemIndex = nil
	ns.GetItemDB = realGetItemDB
	ns._itemDB   = nil
	ns.Price.GetVendorBuy = realGetVendorBuy
	Ace.db.profile.tooltipVendorBuy  = nil
	Ace.db.profile.tooltipVendorSell = nil
	Ace.db.profile.tooltipRecipeDetails = nil
	_G.Enum = savedEnum
end)

local function withSellPriceEnum()
	_G.Enum = { TooltipDataLineType = { SellPrice = 11 } }
end

local function tip()
	local t = _G.GameTooltip
	t:ClearLines()
	t._togpmVendorBlock = nil
	t._togpmRecipeBlock = nil
	t._togpmGameSell    = nil
	t._togpmBranded     = nil
	t._togpmAppended    = nil
	return t
end

local function textOf(t)
	local out = {}
	for i = 1, t:NumLines() do
		local line = t:GetLine(i)
		out[#out + 1] = tostring(line and line.left)
	end
	return table.concat(out, "\n")
end

local function cacheItem(id, sellPrice)
	env.wow.items[id] = { name = "Item " .. id, link = "|Hitem:" .. id .. "|h",
	                      quality = 1, level = 1, sellPrice = sellPrice }
end

describe("vendor prices render on an ordinary item with no crafting at all", function()
	it("shows both rows for an item that is neither a recipe nor a scroll", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		local t = tip()
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
		local text = textOf(t)
		assert.is_truthy(text:find("Buy", 1, true),  "no buy row")
		assert.is_truthy(text:find("Sell", 1, true), "no sell row")
	end)

	it("brands itself when it is the ONLY thing we contribute", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		local t = tip()
		IL.AppendVendorPrices(t, QUAIL)
		assert.is_truthy(textOf(t):find("UPM", 1, true))
	end)

	it("does NOT brand itself when anything else already did", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		local t = tip()
		t._togpmBranded = true
		IL.AppendVendorPrices(t, QUAIL)
		local _, count = textOf(t):gsub("UPM", "")
		assert.equal(0, count)
	end)

	it("one label when the crafters line and the vendor block both render", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		local t = tip()
		t:AddLine("[UPM] Bob")
		t._togpmBranded = true
		IL.AppendVendorPrices(t, QUAIL)
		local _, count = textOf(t):gsub("UPM", "")
		assert.equal(1, count)
		assert.is_true(t._togpmBranded)
	end)
end)

describe("each row appears only when its number is real", function()
	it("omits BUY for an item no vendor sells", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return nil end
		local t = tip()
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
		local text = textOf(t)
		assert.is_nil(text:find("Buy", 1, true))
		assert.is_truthy(text:find("Sell", 1, true))
	end)

	it("omits SELL for a cache-cold item with no ItemDB to fall back to", function()
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		local t = tip()
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
		local text = textOf(t)
		assert.is_truthy(text:find("Buy", 1, true))
		assert.is_nil(text:find("Sell", 1, true))
	end)

	it("STILL shows SELL for a cache-cold item when ItemDB carries it", function()
		ns.Price.GetVendorBuy = function() return nil end
		ns._itemDB = { GetVendorSellPrice = function(_, id)
			if id == QUAIL then return 1250 end
		end }
		local t = tip()
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
		local text = textOf(t)
		assert.is_truthy(text:find("Sell", 1, true), "the static tier did not render")
		assert.is_truthy(text:find(ns.Price.Money(1250), 1, true),
			"wrong number from the static tier")
	end)

	it("treats a zero sellPrice as no answer", function()
		cacheItem(QUAIL, 0)
		ns.Price.GetVendorBuy = function() return nil end
		local t = tip()
		assert.is_false(IL.AppendVendorPrices(t, QUAIL))
		assert.equal("", textOf(t))
	end)

	it("adds nothing when neither number is available", function()
		ns.Price.GetVendorBuy = function() return nil end
		local t = tip()
		assert.is_false(IL.AppendVendorPrices(t, QUAIL))
		assert.equal("", textOf(t))
	end)
end)

describe("the block is opt-out and rendered once", function()
	it("adds nothing with both rows switched off", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		Ace.db.profile.tooltipVendorBuy  = false
		Ace.db.profile.tooltipVendorSell = false
		local t = tip()
		assert.is_false(IL.AppendVendorPrices(t, QUAIL))
		assert.equal("", textOf(t))
	end)

	it("the buy toggle hides only the buy row", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		Ace.db.profile.tooltipVendorBuy = false
		local t = tip()
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
		local text = textOf(t)
		assert.is_nil(text:find("Buy", 1, true))
		assert.is_truthy(text:find("Sell", 1, true))
	end)

	it("the sell toggle hides only the sell row", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		Ace.db.profile.tooltipVendorSell = false
		local t = tip()
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
		local text = textOf(t)
		assert.is_truthy(text:find("Buy", 1, true))
		assert.is_nil(text:find("Sell", 1, true))
	end)

	it("does not look up a row that is switched off", function()
		cacheItem(QUAIL, 2000)
		local asked = false
		ns.Price.GetVendorBuy = function() asked = true; return 8000 end
		Ace.db.profile.tooltipVendorBuy = false
		IL.AppendVendorPrices(tip(), QUAIL)
		assert.is_false(asked)
	end)

	it("writes no heading when the only available row is switched off", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return nil end
		Ace.db.profile.tooltipVendorSell = false
		local t = tip()
		assert.is_false(IL.AppendVendorPrices(t, QUAIL))
		assert.equal("", textOf(t))
	end)

	it("renders once per hover even though three hook paths reach it", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		local t = tip()
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
		assert.is_false(IL.AppendVendorPrices(t, QUAIL))
		local _, count = textOf(t):gsub("Buy", "")
		assert.equal(1, count)
	end)

	it("renders for a DIFFERENT item even if the last item's flag survived", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		local t = tip()
		t._togpmVendorBlock = SCROLL
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
	end)

	it("clears its flag on OnTooltipCleared so the next hover renders", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		local t = tip()
		IL.AppendVendorPrices(t, QUAIL)
		ns.Tooltip._OnTooltipCleared(t)
		assert.is_nil(t._togpmVendorBlock)
		t:ClearLines()
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
	end)
end)

describe("the sell row stands down when the game printed its own", function()

	it("drops SELL but keeps BUY after the game's OnTooltipAddMoney", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return 8000, "vendor-static" end
		local t = tip()
		ns.Tooltip._OnTooltipAddMoney(t)
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
		local text = textOf(t)
		assert.is_truthy(text:find("Buy", 1, true), "buy row lost")
		assert.is_nil(text:find("Sell", 1, true), "sell row duplicated the game's")
	end)

	it("adds nothing when sell was the only number and the game has it", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return nil end
		local t = tip()
		ns.Tooltip._OnTooltipAddMoney(t)
		assert.is_false(IL.AppendVendorPrices(t, QUAIL))
		assert.equal("", textOf(t))
	end)

	it("a game-sell flag left from item A does not hide item B's sell row", function()
		cacheItem(QUAIL, 2000)
		ns.Price.GetVendorBuy = function() return nil end
		local t = tip()
		t._togpmGameSell = SCROLL
		assert.is_true(IL.AppendVendorPrices(t, QUAIL))
		assert.is_truthy(textOf(t):find("Sell", 1, true))
	end)

	it("the modern post-call assigns the flag per item, clearing a stale one", function()
		withSellPriceEnum()
		local t = tip()
		ns.Tooltip._OnItemPostCall(t, { id = SCROLL, lines = { { type = 11 } } })
		assert.equal(SCROLL, t._togpmGameSell)
		ns.Tooltip._OnItemPostCall(t, { id = QUAIL, lines = { { type = 0 } } })
		assert.is_nil(t._togpmGameSell)
	end)

	it("the post-call keeps a flag OnTooltipAddMoney set for the same item", function()
		local saved = _G.Enum
		_G.Enum = { TooltipDataLineType = { SellPrice = 11 } }
		local t = tip()
		t._togpmGameSell = QUAIL
		ns.Tooltip._OnItemPostCall(t, { id = QUAIL, lines = {} })
		_G.Enum = saved
		assert.equal(QUAIL, t._togpmGameSell)
	end)

	it("a post-call with no item id still records the game's sell line", function()
		local saved = _G.Enum
		_G.Enum = { TooltipDataLineType = { SellPrice = 11 } }
		local t = tip()
		ns.Tooltip._OnItemPostCall(t, { lines = { { type = 11 } } })
		_G.Enum = saved
		assert.is_true(t._togpmGameSell)
	end)

	it("forgets the game's sell line on OnTooltipCleared", function()
		local t = tip()
		ns.Tooltip._OnTooltipAddMoney(t)
		ns.Tooltip._OnTooltipCleared(t)
		assert.is_nil(t._togpmGameSell)
	end)

	it("recognises Retail's SellPrice data line, and only that", function()
		local saved = _G.Enum
		_G.Enum = { TooltipDataLineType = { SellPrice = 11 } }
		local has = ns.Tooltip._DataHasSellPrice
		local ok1 = has({ lines = { { type = 0 }, { type = 11 } } })
		local ok2 = has({ lines = { { type = 0 } } })
		local ok3 = has(nil)
		_G.Enum = saved
		assert.is_true(ok1)
		assert.is_false(ok2)
		assert.is_false(ok3)
	end)
end)

describe("Price.GetVendorBuy is one implementation, shared", function()
	it("is what Price.Get falls back to", function()
		assert.is_function(ns.Price.GetVendorBuy)
		local seen
		ns.Price.GetVendorBuy = function(id) seen = id; return 4242, "vendor-static" end
		local got = ns.Price.Get(SCROLL)
		assert.equal(SCROLL, seen, "Price.Get no longer routes through GetVendorBuy")
		assert.equal(4242, got)
	end)

	it("answers nil for a non-number", function()
		assert.is_nil(ns.Price.GetVendorBuy("nope"))
		assert.is_nil(ns.Price.GetVendorBuy(nil))
	end)
end)

describe("Price.GetVendorSell is a two-tier ladder, client first", function()

	it("prefers the client's own number over the static table", function()
		cacheItem(QUAIL, 2000)
		ns._itemDB = { GetVendorSellPrice = function() return 9999 end }
		local price, source = ns.Price.GetVendorSell(QUAIL)
		assert.equal(2000, price)
		assert.equal("vendor-sell-client", source)
	end)

	it("falls through to LibItemDB when the client has nothing", function()
		env.wow.items[QUAIL] = nil
		ns._itemDB = { GetVendorSellPrice = function() return 9999 end }
		local price, source = ns.Price.GetVendorSell(QUAIL)
		assert.equal(9999, price)
		assert.equal("vendor-sell-static", source)
	end)

	it("treats zero from EITHER tier as no answer", function()
		cacheItem(QUAIL, 0)
		ns._itemDB = { GetVendorSellPrice = function() return 0 end }
		assert.is_nil(ns.Price.GetVendorSell(QUAIL))
	end)

	it("degrades quietly against a LibItemDB that predates the API", function()
		env.wow.items[QUAIL] = nil
		ns._itemDB = { GetVendorBasePrice = function() return 500 end }
		assert.is_nil(ns.Price.GetVendorSell(QUAIL))
	end)

	it("survives a LibItemDB that throws", function()
		env.wow.items[QUAIL] = nil
		ns._itemDB = { GetVendorSellPrice = function() error("boom") end }
		assert.is_nil(ns.Price.GetVendorSell(QUAIL))
	end)

	it("answers nil for a non-number", function()
		assert.is_nil(ns.Price.GetVendorSell("nope"))
		assert.is_nil(ns.Price.GetVendorSell(nil))
	end)
end)
