---@diagnostic disable: undefined-global

local _, addon = ...
local L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local DB = addon.GetItemDB and addon:GetItemDB()
if not (DB and type(DB.StartTargetedScan) == "function") then
    return
end

local AH = {}
addon.AH = AH

function AH.IsOpen()
    return DB:IsAuctionHouseOpen() == true
end

function AH.SearchFor(itemName)
    if type(itemName) ~= "string" or itemName == "" then return false end
    if not AH.IsOpen() then
        addon:Print(L["AHScannerOpenAH"])
        return false
    end
    return DB:AuctionHouseSearch(itemName) == true
end

function AH.GetListingsFor(itemId)
    return DB:GetScanListings(itemId)
end

if DB.RegisterCallback and addon.callbacks then
    DB.RegisterCallback(AH, "LibItemDB_AuctionHouse", function(_, isOpen)
        addon.callbacks:Fire("AH_OPEN_STATE_CHANGED", isOpen == true)
    end)
    DB.RegisterCallback(AH, "LibItemDB_ScanComplete", function(_, _kind, reason, results)
        addon.callbacks:Fire("AH_SCAN_COMPLETE", results or {}, reason)
    end)
end
