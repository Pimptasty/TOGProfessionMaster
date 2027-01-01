local _, addon = ...
local Ace = addon.lib
local L   = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local RW = {}
addon.ReagentWatch = RW

local function ScanBagsOnly()
    return addon:ScanBagCounts()
end

local BANK_CONTAINER = -1
local FIRST_BANK_BAG = 5
local LAST_BANK_BAG  = 11

local function ScanPersonalBank()
    local counts = {}
    local function scanBag(bag)
        local slots = addon:GetContainerNumSlots(bag) or 0
        for slot = 1, slots do
            local info = addon:GetContainerItemInfo(bag, slot)
            if info then
                local itemId = info.itemID or info.itemId
                if itemId then
                    counts[itemId] = (counts[itemId] or 0) + (info.stackCount or 1)
                end
            end
        end
    end
    scanBag(BANK_CONTAINER)
    for bag = FIRST_BANK_BAG, LAST_BANK_BAG do scanBag(bag) end
    Ace.db.char.bankCounts = counts
end

local function ScanPersonalMail()
    local counts = {}
    local numItems = (GetInboxNumItems and GetInboxNumItems()) or 0
    local maxAttachments = ATTACHMENTS_MAX_RECEIVE or 16
    for i = 1, numItems do
        local _, _, _, _, _, codAmount, _, hasItem = GetInboxHeaderInfo(i)
        if hasItem and (codAmount or 0) == 0 then
            for j = 1, maxAttachments do
                local _, itemID, _, count = GetInboxItem(i, j)
                if itemID and count and count > 0 then
                    counts[itemID] = (counts[itemID] or 0) + count
                end
            end
        end
    end
    Ace.db.char.mailCounts = counts
end

local function ScanBags()
    local counts = ScanBagsOnly()
    local bank = Ace.db.char.bankCounts
    if bank then
        for id, n in pairs(bank) do counts[id] = (counts[id] or 0) + n end
    end
    local mail = Ace.db.char.mailCounts
    if mail then
        for id, n in pairs(mail) do counts[id] = (counts[id] or 0) + n end
    end
    return counts
end

RW._ScanPersonalBank = ScanPersonalBank
RW._ScanPersonalMail = ScanPersonalMail

function RW:GetBankCount(itemId)
    local bc = Ace.db and Ace.db.char and Ace.db.char.bankCounts
    return (bc and itemId and bc[itemId]) or 0
end

local alerted = {}

local function EntryReagents(spellId, entry)
    local out = {}
    for _, r in ipairs(entry.reagents or {}) do
        local id = (r.itemLink and tonumber(r.itemLink:match("item:(%d+)")))
                or (r.itemId and r.itemId > 0 and r.itemId or nil)
        if id then out[#out + 1] = { id = id, qty = r.count or 1 } end
    end
    if #out > 0 then return out end
    local data = addon:GetCooldownData()
    local rg = data.reagents[spellId] or data.transReagents[spellId]
    if rg then return { { id = rg.id, qty = rg.qty } } end
    return nil
end

local function EntryReady(reagents, qty, bags)
    for _, r in ipairs(reagents) do
        if (bags[r.id] or 0) < r.qty * qty then return false end
    end
    return true
end

local function CheckAlerts(bags)
    local bl = Ace.db.char.shoppingList

    for spellId in pairs(alerted) do
        if not bl[spellId] then alerted[spellId] = nil end
    end

    for spellId, entry in pairs(bl) do
        local qty      = (entry and entry.quantity) or 1
        local reagents = entry and EntryReagents(spellId, entry)
        if reagents then
            local ready = EntryReady(reagents, qty, bags)

            if ready and not alerted[spellId] then
                alerted[spellId] = true
                local craftName = entry.name or addon.Spell.GetInfo(spellId) or tostring(spellId)
                if #reagents == 1 then
                    local r = reagents[1]
                    local itemName = addon.Item.GetInfo(r.id) or tostring(r.id)
                    addon:Print(string.format(
                        L["AlertReadyFormat"],
                        craftName, qty, itemName, bags[r.id] or 0
                    ))
                else
                    addon:Print(string.format(
                        L["AlertReadyAllFormat"], craftName, qty, #reagents
                    ))
                end
            elseif not ready and alerted[spellId] then
                alerted[spellId] = nil
            end
        end
    end
end

Ace:RegisterEvent("BAG_UPDATE", function()
    local bags = ScanBags()

    addon.callbacks:Fire("REAGENT_WATCH_UPDATED")

    CheckAlerts(bags)
end)

Ace:RegisterEvent("BANKFRAME_CLOSED", function()
    ScanPersonalBank()
    addon.callbacks:Fire("REAGENT_WATCH_UPDATED")
    CheckAlerts(ScanBags())
end)

Ace:RegisterEvent("MAIL_CLOSED", function()
    ScanPersonalMail()
    addon.callbacks:Fire("REAGENT_WATCH_UPDATED")
    CheckAlerts(ScanBags())
end)

Ace:RegisterEvent("PLAYER_LOGIN", function()
    Ace.db.char.reagentWatch = nil

    local bags = ScanBags()
    local bl = Ace.db.char.shoppingList
    for spellId, entry in pairs(bl) do
        local qty      = (entry and entry.quantity) or 1
        local reagents = entry and EntryReagents(spellId, entry)
        if reagents and EntryReady(reagents, qty, bags) then
            alerted[spellId] = true
        end
    end
end)

function RW:ClearAlert(spellId)
    alerted[spellId] = nil
end

function RW:_ResetAlertLatch()
    for k in pairs(alerted) do alerted[k] = nil end
end
