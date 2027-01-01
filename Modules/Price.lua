---@diagnostic disable: undefined-global

local _, addon = ...

local Price = {}
addon.Price = Price

local AH_STALE_AFTER = 14 * 24 * 60 * 60

local BIND_ON_PICKUP = 1

local function isBoPItem(itemId)
    if type(itemId) ~= "number" then return false end
    local bindType = select(14, addon.Item.GetInfo(itemId))
    return bindType == BIND_ON_PICKUP
end

local function priceDB()
    local DB = addon.GetItemDB and addon:GetItemDB()
    if DB and type(DB.GetPrice) == "function" then return DB end
    return nil
end

function Price.GetSourceLabel(source)
    if not source then return "Unknown" end
    return (addon.PriceSourceLabels and addon.PriceSourceLabels[source]) or source
end

function Price.GetSourceColor(source)
    if not source then return "ffaaaaaa" end
    return (addon.PriceSourceColors and addon.PriceSourceColors[source]) or "ffaaaaaa"
end

function Price.ColorizeSource(source)
    local label = Price.GetSourceLabel(source)
    local color = Price.GetSourceColor(source)
    return "|c" .. color .. label .. "|r"
end

local function libraryPrice(itemId, statistic)
    local DB = priceDB()
    if not DB then return nil end
    local ok, copper, why = pcall(DB.GetPrice, DB, itemId, statistic)
    if ok and type(copper) == "number" and copper > 0 then
        return copper, why and why.source or "scan", why and why.age or nil
    end
    return nil
end

function Price.Get(itemId)
    if type(itemId) ~= "number" then return nil end
    local p, src, age = libraryPrice(itemId, "best")
    if p then return p, src, age end
    return Price.GetVendorBuy(itemId)
end

function Price.GetVendorBuy(itemId)
    if type(itemId) ~= "number" then return nil end
    local DB = priceDB()
    if DB then
        local ok, copper, why = pcall(DB.GetVendorBuyPrice, DB, itemId)
        if ok and type(copper) == "number" and copper > 0 then
            return copper, why and why.source or "vendor-static", nil
        end
        return nil
    end
    local itemDB = addon.GetItemDB and addon:GetItemDB()
    if itemDB and itemDB.GetVendorBasePrice then
        local ok, price = pcall(itemDB.GetVendorBasePrice, itemDB, itemId)
        if ok and type(price) == "number" and price > 0 then
            return price, "vendor-static", nil
        end
    end
    return nil
end

function Price.GetVendorSell(itemId)
    if type(itemId) ~= "number" then return nil end

    local sell = select(11, addon.Item.GetInfo(itemId))
    if type(sell) == "number" and sell > 0 then return sell, "vendor-sell-client" end

    local itemDB = addon.GetItemDB and addon:GetItemDB()
    if itemDB and itemDB.GetVendorSellPrice then
        local ok, price = pcall(itemDB.GetVendorSellPrice, itemDB, itemId)
        if ok and type(price) == "number" and price > 0 then
            return price, "vendor-sell-static"
        end
    end

    return nil
end

function Price.GetSaleLive(itemId)
    if type(itemId) ~= "number" then return nil end
    return libraryPrice(itemId, "best")
end

function Price.GetSaleHistorical(itemId)
    if type(itemId) ~= "number" then return nil end
    local p, src = libraryPrice(itemId, "historical")
    return p, src
end

function Price.GetLastScanListing(itemId)
    if type(itemId) ~= "number" then return nil end
    if addon.AH and addon.AH.IsOpen() then
        local live = addon.AH.GetListingsFor(itemId)
        if live then
            if (live.count or 0) > 0 and type(live.lowestBuyout) == "number" then
                return live.lowestBuyout, live.count, 0
            end
            return nil
        end
    end
    local DB = priceDB()
    if not (DB and type(DB.GetScanRecord) == "function") then return nil end
    local ok, copper, count, age = pcall(DB.GetScanRecord, DB, itemId)
    if ok and type(copper) == "number" and copper > 0 then return copper, count, age end
    return nil
end

function Price.GetReagentCost(itemId)
    if type(itemId) ~= "number" then return nil end
    local v, vSrc = Price.GetVendorBuy(itemId)
    if v then return v, vSrc, nil end
    return Price.Get(itemId)
end

function Price.CraftCost(profId, recipeId, qty)
    qty = qty or 1
    local lib = LibStub and LibStub("LibProfessionDB-1.0", true)
    local reagents = lib and lib:GetReagents(profId, recipeId)
    if type(reagents) ~= "table" then return 0, 0, 0, false end

    local total, priced, count, stale = 0, 0, 0, false
    for itemId, need in pairs(reagents) do
        local countable = not isBoPItem(itemId)
        if countable then
            count = count + 1
        end
        local p, _, age = Price.GetReagentCost(itemId)
        if p then
            if countable then
                priced = priced + 1
            end
            total = total + p * need * qty
            if age and age > AH_STALE_AFTER then stale = true end
        end
    end
    return total, priced, count, stale
end

function Price.CraftCostForReagents(reagents, qty)
    qty = qty or 1
    if type(reagents) ~= "table" then return 0, 0, 0, false end
    local total, priced, count, stale = 0, 0, 0, false
    for _, r in ipairs(reagents) do
        if r.itemId and r.need then
            local countable = not isBoPItem(r.itemId)
            if countable then
                count = count + 1
            end
            local p, _, age = Price.GetReagentCost(r.itemId)
            if p then
                if countable then
                    priced = priced + 1
                end
                total = total + p * r.need * qty
                if age and age > AH_STALE_AFTER then stale = true end
            end
        end
    end
    return total, priced, count, stale
end

function Price.Money(copper)
    if type(copper) ~= "number" then return "" end
    local DB = priceDB()
    if DB and DB.FormatMoney then return DB:FormatMoney(copper) end
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    return ("%dg %ds %dc"):format(g, s, c)
end
