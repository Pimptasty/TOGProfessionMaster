---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, Price, DB

local ORE    = 2770
local BOP    = 12345
local THREAD = 2320
local VIAL   = 3371

setup(function()
	ns    = env.initDb()
	Price = env.loadModule("Modules/Price.lua").Price
end)

before_each(function()
	env.install()
	_G.GetCoinTextureString = nil
	env.itemAPI("GetItemInfo", function() return nil end)
	DB = env.priceDB()
end)

after_each(function()
	ns._itemDB = nil
end)

local function shippedVendorPrices(prices)
	DB.vendorPrice = {}
	DB:LoadVendorPrices(prices or {})
end

local function standIn(stub)
	ns._itemDB = stub or false
end

local function installAuctionator(live, vendor, historical)
	_G.Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID    = function() return live end,
		GetVendorPriceByItemID     = function() return vendor end,
		GetHistoricalPriceByItemID = historical and function() return historical end or nil,
	} } }
end

local function bindOnPickup(itemId)
	env.itemAPI("GetItemInfo", function(id)
		if id == itemId then
			return "Soulbound Thing", "|cffffffff|Hitem:" .. id .. "|h[x]|h|r",
			       1, 60, 60, "", "", 1, "", "", 0, 0, 0, 1
		end
		return nil
	end)
end

describe("source presentation", function()
	it("labels and colours a known source from the shared tables", function()
		assert.equal(ns.PriceSourceLabels["scan"], Price.GetSourceLabel("scan"))
		assert.equal(ns.PriceSourceColors["scan"], Price.GetSourceColor("scan"))
	end)

	it("carries a label and a colour for EVERY id the library can answer with", function()
		local sources = DB:GetPriceSources()
		assert.is_true(#sources >= 4, "the library lists its sources")
		for _, src in ipairs(sources) do
			assert.is_string(ns.PriceSourceLabels[src.id], "no label for " .. src.id)
			assert.is_string(ns.PriceSourceColors[src.id], "no colour for " .. src.id)
		end
		for _, id in ipairs({ "auctionator-vendor", "merchant", "vendor-static",
		                      "vendor-sell-client", "vendor-sell-static" }) do
			assert.is_string(ns.PriceSourceLabels[id], "no label for " .. id)
			assert.is_string(ns.PriceSourceColors[id], "no colour for " .. id)
		end
	end)

	it("falls back to the raw source name and a neutral grey", function()
		assert.equal("something-new", Price.GetSourceLabel("something-new"))
		assert.equal("ffaaaaaa", Price.GetSourceColor("something-new"))
	end)

	it("handles no source at all", function()
		assert.equal("Unknown", Price.GetSourceLabel(nil))
		assert.equal("ffaaaaaa", Price.GetSourceColor(nil))
	end)

	it("wraps the label in its colour code", function()
		local out = Price.ColorizeSource("scan")
		assert.is_true(out:find(ns.PriceSourceColors["scan"], 1, true) ~= nil)
		assert.is_true(out:sub(-2) == "|r")
	end)
end)

describe("Price.Get -- what an item is WORTH, through the library's ladder", function()
	it("rejects a non-numeric item", function()
		assert.is_nil(Price.Get("2770"))
		assert.is_nil(Price.Get(nil))
	end)

	it("returns nothing when no source knows the item", function()
		assert.is_nil(Price.Get(ORE))
	end)

	it("returns the library's scanned auction price, with its source and age", function()
		env.serverTime = 1000
		DB:StoreScannedPrice(ORE, 500, 3)
		env.serverTime = 1600
		local price, source, age = Price.Get(ORE)
		assert.equal(500, price)
		assert.equal("scan", source)
		assert.equal(600, age)
	end)

	it("honours the library's own-scan toggle, which is where the setting lives now", function()
		DB:StoreScannedPrice(ORE, 500)
		assert.is_true(DB:SetPriceSetting("useOwnScan", false))
		assert.is_nil(Price.Get(ORE))
	end)

	it("walks the library's precedence: an enabled Auctionator outranks the own scan", function()
		installAuctionator(777)
		DB:StoreScannedPrice(ORE, 500)
		assert.equal("scan", select(2, Price.Get(ORE)))
		assert.is_true(DB:SetPriceSetting("useAuctionator", true))
		local price, source = Price.Get(ORE)
		assert.equal(777, price)
		assert.equal("auctionator", source)
	end)

	it("falls back to what a vendor charges when no auction source knows the item", function()
		DB:StoreVendorPrice(THREAD, 100)
		local price, source, age = Price.Get(THREAD)
		assert.equal(100, price)
		assert.equal("merchant", source)
		assert.is_nil(age)
	end)

	it("prefers the auction house over any vendor price", function()
		shippedVendorPrices({ [THREAD] = 999 })
		DB:StoreVendorPrice(THREAD, 100)
		DB:StoreScannedPrice(THREAD, 50)
		assert.equal("scan", select(2, Price.Get(THREAD)))
	end)

	it("survives the library raising, rather than taking a tab draw down", function()
		standIn({
			GetPrice          = function() error("boom") end,
			GetVendorBuyPrice = function() return nil end,
		})
		assert.is_nil(Price.Get(ORE))
	end)

	it("ignores a zero or a non-number from the library", function()
		for _, bad in ipairs({ 0, -1, "lots" }) do
			standIn({
				GetPrice          = function() return bad, { source = "scan" } end,
				GetVendorBuyPrice = function() return nil end,
			})
			assert.is_nil(Price.Get(ORE))
		end
	end)

	it("labels an answer with no provenance as the own scan rather than nothing", function()
		standIn({
			GetPrice          = function() return 42 end,
			GetVendorBuyPrice = function() return nil end,
		})
		local price, source, age = Price.Get(ORE)
		assert.equal(42, price)
		assert.equal("scan", source)
		assert.is_nil(age)
	end)
end)

describe("Price.GetVendorBuy -- what a vendor CHARGES", function()
	it("rejects a non-numeric item", function()
		assert.is_nil(Price.GetVendorBuy("2320"))
	end)

	it("prefers a price this account SAW at a merchant over the shipped base price", function()
		shippedVendorPrices({ [THREAD] = 999 })
		DB:StoreVendorPrice(THREAD, 100)
		local price, source, age = Price.GetVendorBuy(THREAD)
		assert.equal(100, price)
		assert.equal("merchant", source)
		assert.is_nil(age)
	end)

	it("falls back to the shipped base price last", function()
		shippedVendorPrices({ [THREAD] = 999 })
		local price, source = Price.GetVendorBuy(THREAD)
		assert.equal(999, price)
		assert.equal("vendor-static", source)
	end)

	it("takes Auctionator's vendor cache first when that source is on", function()
		installAuctionator(nil, 42)
		DB:StoreVendorPrice(THREAD, 100)
		assert.equal("merchant", select(2, Price.GetVendorBuy(THREAD)))
		DB:SetPriceSetting("useAuctionator", true)
		local price, source = Price.GetVendorBuy(THREAD)
		assert.equal(42, price)
		assert.equal("auctionator-vendor", source)
	end)

	it("answers nothing for an item with no vendor record", function()
		shippedVendorPrices({})
		assert.is_nil(Price.GetVendorBuy(VIAL))
	end)

	it("ignores a zero price, because the library refuses to store one", function()
		shippedVendorPrices({ [VIAL] = 0, [4306] = -5 })
		assert.is_nil(Price.GetVendorBuy(VIAL))
		assert.is_nil(Price.GetVendorBuy(4306))
	end)

	it("still answers the static tier against an ItemDB that predates the price API", function()
		standIn({ GetVendorBasePrice = function(_, id) return id == VIAL and 25 or nil end })
		local price, source, age = Price.GetVendorBuy(VIAL)
		assert.equal(25, price)
		assert.equal("vendor-static", source)
		assert.is_nil(age)
		assert.is_nil(Price.GetVendorBuy(ORE))
		assert.equal("vendor-static", select(2, Price.Get(VIAL)))
	end)

	it("ignores a junk answer from that older tier", function()
		standIn({ GetVendorBasePrice = function() return "free" end })
		assert.is_nil(Price.GetVendorBuy(VIAL))
	end)

	it("degrades quietly against a LibItemDB with neither API", function()
		standIn({ GetLink = function() end })
		assert.is_nil(Price.GetVendorBuy(VIAL))
		assert.is_nil(Price.Get(VIAL))
	end)

	it("degrades quietly when ItemDB is not installed at all", function()
		standIn(nil)
		assert.is_nil(Price.GetVendorBuy(VIAL))
		assert.is_nil(Price.Get(VIAL))
	end)

	it("survives either tier raising", function()
		standIn({ GetVendorBasePrice = function() error("boom") end })
		assert.is_nil(Price.GetVendorBuy(VIAL))
		standIn({ GetPrice = function() return nil end, GetVendorBuyPrice = function() error("boom") end })
		assert.is_nil(Price.GetVendorBuy(VIAL))
	end)

	it("ignores a zero from the price API's vendor tier", function()
		standIn({ GetPrice = function() return nil end, GetVendorBuyPrice = function() return 0 end })
		assert.is_nil(Price.GetVendorBuy(VIAL))
	end)

	it("labels a vendor answer with no provenance as the static tier", function()
		standIn({ GetPrice = function() return nil end, GetVendorBuyPrice = function() return 7 end })
		assert.equal("vendor-static", select(2, Price.GetVendorBuy(VIAL)))
	end)
end)

describe("sale prices", function()
	it("GetSaleLive reports the scan's price and age", function()
		env.serverTime = 1000
		DB:StoreScannedPrice(ORE, 400)
		env.serverTime = 1100
		local price, source, age = Price.GetSaleLive(ORE)
		assert.equal(400, price)
		assert.equal("scan", source)
		assert.equal(100, age)
	end)

	it("GetSaleLive never falls back to a vendor price", function()
		shippedVendorPrices({ [THREAD] = 999 })
		DB:StoreVendorPrice(THREAD, 100)
		assert.is_nil(Price.GetSaleLive(THREAD))
	end)

	it("GetSaleHistorical is answered only by a source carrying a history", function()
		DB:StoreScannedPrice(ORE, 400)
		assert.is_nil(Price.GetSaleHistorical(ORE))
		installAuctionator(nil, nil, 321)
		DB:SetPriceSetting("useAuctionator", true)
		local price, source = Price.GetSaleHistorical(ORE)
		assert.equal(321, price)
		assert.equal("auctionator", source)
	end)

	it("GetSaleHistorical returns nothing when no history source knows the item", function()
		assert.is_nil(Price.GetSaleHistorical(ORE))
	end)

	it("both answer nothing against an ItemDB without the price API", function()
		standIn({ GetVendorBasePrice = function() return 25 end })
		assert.is_nil(Price.GetSaleLive(ORE))
		assert.is_nil(Price.GetSaleHistorical(ORE))
	end)

	it("both reject a non-numeric item", function()
		assert.is_nil(Price.GetSaleLive("x"))
		assert.is_nil(Price.GetSaleHistorical("x"))
	end)
end)

describe("craft cost", function()
	it("sums priced reagents across the quantity", function()
		DB:StoreVendorPrice(THREAD, 10)
		DB:StoreVendorPrice(ORE, 100)
		local total, priced, count, stale = Price.CraftCostForReagents({
			{ itemId = THREAD, need = 2 },
			{ itemId = ORE,    need = 3 },
		}, 4)
		assert.equal((10 * 2 + 100 * 3) * 4, total)
		assert.equal(2, priced)
		assert.equal(2, count)
		assert.is_false(stale)
	end)

	it("counts an unpriced reagent so the caller can flag a lower bound", function()
		DB:StoreVendorPrice(THREAD, 10)
		local total, priced, count = Price.CraftCostForReagents({
			{ itemId = THREAD, need = 1 },
			{ itemId = ORE,    need = 1 },
		})
		assert.equal(10, total)
		assert.equal(1, priced)
		assert.equal(2, count)
	end)

	it("leaves a soulbound reagent out of the completeness count", function()
		bindOnPickup(BOP)
		DB:StoreVendorPrice(THREAD, 10)
		local total, priced, count = Price.CraftCostForReagents({
			{ itemId = THREAD, need = 1 },
			{ itemId = BOP,    need = 1 },
		})
		assert.equal(10, total)
		assert.equal(1, priced)
		assert.equal(1, count)
	end)

	it("still adds a soulbound reagent's price when one exists", function()
		bindOnPickup(BOP)
		DB:StoreScannedPrice(BOP, 30)
		local total, priced, count = Price.CraftCostForReagents({ { itemId = BOP, need = 2 } })
		assert.equal(60, total)
		assert.equal(0, priced)
		assert.equal(0, count)
	end)

	it("flags a contributing price that has gone stale", function()
		env.serverTime = 1000
		DB:StoreScannedPrice(ORE, 100)
		env.serverTime = 1000 + 15 * 24 * 60 * 60
		local _, _, _, stale = Price.CraftCostForReagents({ { itemId = ORE, need = 1 } })
		assert.is_true(stale)
	end)

	it("skips malformed reagent rows", function()
		local total, _, count = Price.CraftCostForReagents({
			{ itemId = nil, need = 1 }, { itemId = ORE }, {},
		})
		assert.equal(0, total)
		assert.equal(0, count)
	end)

	it("returns zeroes for anything that isn't a reagent list", function()
		local total, priced, count, stale = Price.CraftCostForReagents("nope")
		assert.equal(0, total); assert.equal(0, priced)
		assert.equal(0, count); assert.is_false(stale)
	end)

	it("prices a recipe straight from LibProfessionDB", function()
		local lib = assert(env.professionDB(), "sibling ProfessionDB install required")
		local reagents = lib:GetReagents(171, 2330)
		assert.is_true(reagents ~= nil)

		local n = 0
		for itemId, need in pairs(reagents) do
			n = n + 1
			DB:StoreVendorPrice(itemId, 10 * need)
		end
		local total, priced, count = Price.CraftCost(171, 2330, 3)

		local expected = 0
		for _, need in pairs(reagents) do expected = expected + (10 * need) * need * 3 end
		assert.equal(expected, total)
		assert.equal(n, priced)
		assert.equal(n, count)
	end)

	it("leaves a soulbound reagent out of a LibProfessionDB recipe's count too", function()
		local lib = assert(env.professionDB(), "sibling ProfessionDB install required")
		local reagents = lib:GetReagents(171, 2330)
		local first
		for itemId in pairs(reagents) do first = first or itemId end
		bindOnPickup(first)
		local _, _, count = Price.CraftCost(171, 2330, 1)
		local n = 0
		for _ in pairs(reagents) do n = n + 1 end
		assert.equal(n - 1, count)
	end)

	it("flags a stale scanned price in a LibProfessionDB recipe", function()
		local lib = assert(env.professionDB(), "sibling ProfessionDB install required")
		local reagents = lib:GetReagents(171, 2330)
		env.serverTime = 1000
		for itemId in pairs(reagents) do DB:StoreScannedPrice(itemId, 5) end
		env.serverTime = 1000 + 15 * 24 * 60 * 60
		local _, _, _, stale = Price.CraftCost(171, 2330, 1)
		assert.is_true(stale)
	end)

	it("returns zeroes for a recipe the library has never heard of", function()
		local total, priced, count, stale = Price.CraftCost(99999, 99999, 1)
		assert.equal(0, total); assert.equal(0, priced)
		assert.equal(0, count); assert.is_false(stale)
	end)

	it("defaults the quantity to one", function()
		DB:StoreVendorPrice(THREAD, 10)
		assert.equal(10, (Price.CraftCostForReagents({ { itemId = THREAD, need = 1 } })))
	end)
end)

describe("a vendor-sold reagent's cost", function()
	it("REPRODUCES the report through Price.Get: a listing outranks the vendor", function()
		DB:StoreVendorPrice(THREAD, 10)
		DB:StoreScannedPrice(THREAD, 500)
		assert.equal(500, (Price.Get(THREAD)))
	end)

	it("is the vendor price even when the same item is listed on the AH", function()
		DB:StoreVendorPrice(THREAD, 10)
		DB:StoreScannedPrice(THREAD, 500)
		local p, src, age = Price.GetReagentCost(THREAD)
		assert.equal(10, p)
		assert.equal("merchant", src)
		assert.is_nil(age)
	end)

	it("is the vendor price when an Auctionator listing exists too", function()
		DB:StoreVendorPrice(THREAD, 10)
		installAuctionator(900, nil)
		DB:SetPriceSetting("useAuctionator", true)
		assert.equal(10, (Price.GetReagentCost(THREAD)))
	end)

	it("falls through to the AH ladder for a reagent no vendor sells", function()
		DB:StoreScannedPrice(ORE, 500)
		local p, src = Price.GetReagentCost(ORE)
		assert.equal(500, p)
		assert.equal("scan", src)
	end)

	it("is nil for a reagent nobody prices, and for a non-number", function()
		assert.is_nil(Price.GetReagentCost(ORE))
		assert.is_nil(Price.GetReagentCost("x"))
	end)

	it("drives the crafting total: a listed vial does not inflate the cost", function()
		DB:StoreVendorPrice(THREAD, 10)
		DB:StoreScannedPrice(THREAD, 50000)
		DB:StoreScannedPrice(ORE, 100)
		local total, priced, count, stale = Price.CraftCostForReagents({
			{ itemId = THREAD, need = 1 },
			{ itemId = ORE,    need = 2 },
		})
		assert.equal(10 + 200, total)
		assert.equal(2, priced); assert.equal(2, count)
		assert.is_false(stale)
	end)

	it("and a vendor price never reads as stale, however old the listing beside it", function()
		env.serverTime = 1000
		DB:StoreScannedPrice(THREAD, 500)
		DB:StoreVendorPrice(THREAD, 10)
		env.serverTime = 1000 + 30 * 24 * 60 * 60
		local _, _, _, stale = Price.CraftCostForReagents({ { itemId = THREAD, need = 1 } })
		assert.is_false(stale)
	end)

	it("drives Price.CraftCost the same way", function()
		local lib = assert(env.professionDB(), "sibling ProfessionDB install required")
		local reagents = lib:GetReagents(171, 2330)
		local vendorTotal = 0
		for itemId, need in pairs(reagents) do
			DB:StoreVendorPrice(itemId, 7)
			DB:StoreScannedPrice(itemId, 7000)
			vendorTotal = vendorTotal + 7 * need
		end
		assert.equal(vendorTotal, (Price.CraftCost(171, 2330, 1)))
	end)
end)

describe("Price.GetLastScanListing -- the last scan, after the AH closes", function()
	local SCROLL = 6271

	after_each(function() ns.AH = nil end)

	it("answers from the store for an item the last full scan saw", function()
		env.serverTime = 5000
		DB:StoreScannedPrice(SCROLL, 225, 5)
		DB:_PriceRecordScan(1)
		env.serverTime = 5600
		local copper, count, age = Price.GetLastScanListing(SCROLL)
		assert.equal(225, copper)
		assert.equal(5, count)
		assert.equal(600, age)
	end)

	it("is nil on an ItemDB without GetScanRecord, even when its store has the item", function()
		env.serverTime = 5003
		local store = { lastScanAt = 5003, ah = { [SCROLL] = { p = 225, at = 5003, n = 1 } } }
		standIn({ GetPrice = function() end, _PriceStore = function() return store end })
		assert.is_nil(Price.GetLastScanListing(SCROLL))
	end)

	it("is nil for an item an EARLIER scan saw and the last one did not", function()
		env.serverTime = 5000
		DB:StoreScannedPrice(SCROLL, 225, 1)
		DB:_PriceRecordScan(1)
		env.serverTime = 5000 + 3600
		DB:_PriceRecordScan(0)
		assert.is_nil(Price.GetLastScanListing(SCROLL))
	end)

	it("is nil before any full scan, and for a non-number", function()
		DB:StoreScannedPrice(SCROLL, 225, 1)
		assert.is_nil(Price.GetLastScanListing(SCROLL))
		assert.is_nil(Price.GetLastScanListing("6271"))
	end)

	it("prefers the live session while the AH is open, including 'nobody is selling it'", function()
		env.serverTime = 5000
		DB:StoreScannedPrice(SCROLL, 225, 1)
		DB:_PriceRecordScan(1)
		local live
		ns.AH = { IsOpen = function() return true end, GetListingsFor = function() return live end }
		live = { count = 3, lowestBuyout = 199 }
		local copper, count, age = Price.GetLastScanListing(SCROLL)
		assert.equal(199, copper); assert.equal(3, count); assert.equal(0, age)
		live = { count = 0 }
		assert.is_nil(Price.GetLastScanListing(SCROLL))
		live = nil
		assert.equal(225, (Price.GetLastScanListing(SCROLL)))
	end)

	it("uses the library's public GetScanRecord when it has one", function()
		standIn({ GetPrice = function() end, GetScanRecord = function(_, id)
			if id == SCROLL then return 300, 2, 60 end
		end })
		local copper, count, age = Price.GetLastScanListing(SCROLL)
		assert.equal(300, copper); assert.equal(2, count); assert.equal(60, age)
		assert.is_nil(Price.GetLastScanListing(ORE))
	end)

	it("is nil with no price library, or one whose GetScanRecord raises", function()
		standIn(nil)
		assert.is_nil(Price.GetLastScanListing(SCROLL))
		standIn({ GetPrice = function() end })
		assert.is_nil(Price.GetLastScanListing(SCROLL))
		standIn({ GetPrice = function() end, GetScanRecord = function() error("boom") end })
		assert.is_nil(Price.GetLastScanListing(SCROLL))
	end)
end)

describe("Money", function()
	it("is the library's formatter when the library has one -- one rule, one copy", function()
		_G.GetCoinTextureString = function(c) return "COIN:" .. c end
		DB.FormatMoney = function(_, c) return "LIB:" .. c end
		assert.equal("LIB:1234", Price.Money(1234))
	end)

	it("uses the client's coin string when there is no price library", function()
		standIn(nil)
		_G.GetCoinTextureString = function(c) return "COIN:" .. c end
		assert.equal("COIN:1234", Price.Money(1234))
	end)

	it("falls back to plain text", function()
		standIn(nil)
		assert.equal("1g 23s 45c", Price.Money(12345))
	end)

	it("returns empty for a non-number", function()
		assert.equal("", Price.Money(nil))
		assert.equal("", Price.Money("lots"))
	end)
end)
