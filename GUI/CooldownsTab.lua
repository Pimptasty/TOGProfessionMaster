local _, addon = ...
local AceGUI = LibStub("AceGUI-3.0")
local L      = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local CooldownsTab = {}
addon.CooldownsTab = CooldownsTab

CooldownsTab._sortCol   = "time"
CooldownsTab._sortAsc   = true
CooldownsTab._readyOnly = false
CooldownsTab._filterProf = 0
CooldownsTab._filterProfs = nil
CooldownsTab._filterCd   = "all"
CooldownsTab._viewMode   = "guild"

local function fromVanilla() return true end
local function fromTBC()     return addon.isTBC   or addon.isWrath or addon.isCata or addon.isMoP end
local function fromWrath()   return addon.isWrath or addon.isCata  or addon.isMoP end
local function fromCata()    return addon.isCata  or addon.isMoP end
local function fromMoP()     return addon.isMoP end

local function spellIdMatcher(...)
    local set = {}
    for i = 1, select("#", ...) do set[(select(i, ...))] = true end
    return function(row) return set[row.spellId] == true end
end
local function groupKeyMatcher(key)
    return function(row) return row.isGroup and row.group and row.group.groupKey == key end
end

local COOLDOWN_BY_PROFESSION = {
    [171] = {
        { id = "transmute",       labelKey = "FilterTransmute",
          isAvailable = fromVanilla,
          match = function(row) return row.isTransmuteGroup == true end },
        { id = "alch_research",   labelKey = "FilterAlchResearch",
          isAvailable = fromWrath,
          match = spellIdMatcher(60893) },
    },
    [197] = {
        { id = "mooncloth",       labelKey = "FilterMooncloth",
          isAvailable = fromVanilla,
          match = spellIdMatcher(18560) },
        { id = "specialty_cloth", labelKey = "FilterSpecialtyCloth",
          isAvailable = fromTBC,
          match = spellIdMatcher(
              26751, 31373, 36686,
              56001, 56002, 56003
          ) },
        { id = "glacial_bag",     labelKey = "FilterGlacialBag",
          isAvailable = fromWrath,
          match = spellIdMatcher(56005) },
        { id = "dreamcloth",      labelKey = "FilterDreamcloth",
          isAvailable = fromCata,
          match = groupKeyMatcher("dreamcloth") },
        { id = "imperial_silk",   labelKey = "FilterImperialSilk",
          isAvailable = fromMoP,
          match = spellIdMatcher(125557) },
    },
    [333] = {
        { id = "magic_sphere",    labelKey = "FilterMagicSphere",
          isAvailable = fromTBC,
          match = spellIdMatcher(28027, 28028) },
        { id = "sha_crystal",     labelKey = "FilterShaCrystal",
          isAvailable = fromMoP,
          match = spellIdMatcher(116499) },
    },
    [755] = {
        { id = "brilliant_glass", labelKey = "FilterBrilliantGlass",
          isAvailable = fromTBC,
          match = spellIdMatcher(47280) },
        { id = "icy_prism",       labelKey = "FilterIcyPrism",
          isAvailable = fromWrath,
          match = spellIdMatcher(62242) },
        { id = "fire_prism",      labelKey = "FilterFirePrism",
          isAvailable = fromCata,
          match = spellIdMatcher(73478) },
        { id = "jc_daily",        labelKey = "FilterJcDaily",
          isAvailable = fromMoP,
          match = groupKeyMatcher("jc_daily") },
    },
    [773] = {
        { id = "inscription_research", labelKey = "FilterInscriptionResearch",
          isAvailable = fromWrath,
          match = groupKeyMatcher("inscription_research") },
        { id = "forged_documents", labelKey = "FilterForgedDocuments",
          isAvailable = fromCata,
          match = spellIdMatcher(86654, 89244) },
        { id = "scroll_of_wisdom", labelKey = "FilterScrollOfWisdom",
          isAvailable = fromMoP,
          match = spellIdMatcher(112996) },
    },
    [164] = {
        { id = "titansteel_bar",  labelKey = "FilterTitansteelBar",
          isAvailable = fromWrath,
          match = spellIdMatcher(55208) },
        { id = "bs_ingot",        labelKey = "FilterBsIngot",
          isAvailable = fromMoP,
          match = groupKeyMatcher("bs_ingot") },
    },
    [165] = {
        { id = "saltshaker",      labelKey = "FilterSaltShaker",
          isAvailable = fromVanilla,
          match = spellIdMatcher(15846) },
        { id = "magnificence",    labelKey = "FilterMagnificence",
          isAvailable = fromMoP,
          match = groupKeyMatcher("magnificence") },
    },
    [202] = {
        { id = "jards",           labelKey = "FilterJards",
          isAvailable = fromMoP,
          match = spellIdMatcher(139176) },
    },
}

local function ProfessionMatchesRow(profId, row)
    local entries = COOLDOWN_BY_PROFESSION[profId]
    if not entries then return false end
    for _, cd in ipairs(entries) do
        if cd.isAvailable() and cd.match(row) then return true end
    end
    return false
end

local COL = {
    char    = 140,
    icon    = 18,
    reagent = 110,
    ah      = 36,
    bank    = 50,
    mail    = 20,
    sent    = 64,
    time    = 80,
    alert   = 18,
}

CooldownsTab.WINDOW_SIZE = { minWidth = 720, minHeight = 500 }

local ROW_HEIGHT = 16

local function SecondsToString(secs)
    if secs <= 0 then return L["Ready"] end
    local d = math.floor(secs / 86400)
    local h = math.floor((secs % 86400) / 3600)
    local m = math.floor((secs % 3600) / 60)
    if d > 0 then
        if h > 0 then return string.format("%dd %dh", d, h) end
        return string.format("%dd", d)
    elseif h > 0 then
        if m > 0 and h < 24 then return string.format("%dh %dm", h, m) end
        return string.format("%dh", h)
    end
    return string.format("%dm", m)
end

local function CollectCooldownsByChar(viewMode)
    if viewMode == "mine" then
        local merged = {}
        addon:ForEachGuildBucket(function(bucket)
            for charKey, charCds in pairs(bucket.cooldowns or {}) do
                if addon:IsMyCharacter(charKey) then
                    if not merged[charKey] then merged[charKey] = {} end
                    for spellId, expiresAt in pairs(charCds) do
                        local existing = merged[charKey][spellId]
                        if not existing or expiresAt > existing then
                            merged[charKey][spellId] = expiresAt
                        end
                    end
                end
            end
        end)
        return merged
    end
    local gdb = addon:GetGuildDb()
    local all = gdb and gdb.cooldowns
    if not all then return {} end
    local scoped = {}
    local nInDb, nKept = 0, 0
    for charKey, charCds in pairs(all) do
        nInDb = nInDb + 1
        if addon:IsInCurrentGuildScope(charKey) then
            scoped[charKey] = charCds
            nKept = nKept + 1
        else
            addon:DebugPrint("CooldownsTab: guild scope FILTERED OUT cooldown owner:", charKey)
        end
    end
    addon:DebugPrint("CooldownsTab: guild view — cooldown owners in DB:", nInDb,
        "| passed guild scope:", nKept)
    return scoped
end

local function BuildRows(readyOnly, viewMode)
    local gdb = addon:GetGuildDb()
    if not gdb then return {} end

    if addon.RefreshTransmuteCatalogueFromRecipes then
        addon:RefreshTransmuteCatalogueFromRecipes()
    end

    local data = addon:GetCooldownData()
    local now  = GetServerTime()
    local rows = {}

    local transmuteGroups = {}

    for charKey, charCds in pairs(CollectCooldownsByChar(viewMode)) do
        local shortName = charKey:match("^(.-)%-") or charKey

        local emittedGroups = {}

        for spellId, expiresAt in pairs(charCds) do
            if addon:IsCooldownProfessionDropped(charKey, spellId) then
            else
            local remaining = expiresAt - now

            if data.transmutes[spellId] then
                if not transmuteGroups[charKey] then
                    transmuteGroups[charKey] = { shortName = shortName, spellIds = {}, expiresAt = now - 1 }
                end
                local tg = transmuteGroups[charKey]
                tg.spellIds[#tg.spellIds + 1] = spellId
                if expiresAt > now and expiresAt > tg.expiresAt then
                    tg.expiresAt = expiresAt
                end

            else
                local group = data.groupBySpell and data.groupBySpell[spellId]
                if group then
                    if not emittedGroups[group.groupKey] then
                        emittedGroups[group.groupKey] = true
                        local groupExpiry = expiresAt
                        for groupSpellId in pairs(group.spells) do
                            local ge = charCds[groupSpellId]
                            if ge and ge > groupExpiry then groupExpiry = ge end
                        end
                        local groupRemaining = groupExpiry - now
                        if not readyOnly or groupRemaining <= 0 then
                            table.insert(rows, {
                                charKey       = charKey,
                                shortName     = shortName,
                                spellId       = spellId,
                                cdName        = group.label,
                                reagentItemId = nil,
                                expiresAt     = groupExpiry,
                                isGroup       = true,
                                group         = group,
                            })
                        end
                    end
                elseif data.cooldowns[spellId] or spellId == data.saltShakerItem then
                    if spellId == data.saltShakerItem
                       and addon.Bank and addon.Bank.IsBanker
                       and addon.Bank.IsBanker(charKey) then
                    elseif not readyOnly or remaining <= 0 then
                        local cdName
                        if spellId == data.saltShakerItem then
                            cdName = addon.Item.GetInfo(spellId) or "Salt Shaker"
                        else
                            cdName = data.cooldowns[spellId] or addon.Spell.GetInfo(spellId)
                                     or addon.Item.GetInfo(spellId) or tostring(spellId)
                        end
                        local iconItemId    = data.iconOverrides and data.iconOverrides[spellId]
                        local outputName    = (data.outputOverrides and data.outputOverrides[spellId]) or cdName
                        local multi         = data.multiReagents and data.multiReagents[spellId]
                        if multi then
                            local entries = {}
                            for ri, r in ipairs(multi) do
                                entries[#entries + 1] = {
                                    spellId    = spellId,
                                    name       = cdName,
                                    reagentId  = r.id,
                                    reagentQty = r.qty,
                                    showName   = ri == 1,
                                    showTime   = ri == 1,
                                }
                            end
                            table.insert(rows, {
                                charKey          = charKey,
                                shortName        = shortName,
                                spellId          = spellId,
                                cdName           = cdName,
                                outputName       = outputName,
                                iconItemId       = iconItemId,
                                expiresAt        = expiresAt,
                                isGroup          = true,
                                transmuteEntries = entries,
                            })
                        else
                            local reagentItemId = data.reagents[spellId] and data.reagents[spellId].id
                            local reagentQty    = data.reagents[spellId] and data.reagents[spellId].qty or 1
                            table.insert(rows, {
                                charKey       = charKey,
                                shortName     = shortName,
                                spellId       = spellId,
                                cdName        = cdName,
                                outputName    = outputName,
                                reagentItemId = reagentItemId,
                                reagentQty    = reagentQty,
                                iconItemId    = iconItemId,
                                expiresAt     = expiresAt,
                                isGroup       = false,
                            })
                        end
                    end
                end
            end
            end
        end
    end

    for charKey, tg in pairs(transmuteGroups) do
        local remaining = tg.expiresAt - now
        if not readyOnly or remaining <= 0 then
            local entries = {}
            local seenSpellIds = {}

            local function emitTransmute(spellId, displayName, recipeId, reagents)
                if #reagents == 0 then
                    table.insert(entries, {
                        spellId = spellId, name = displayName, recipeId = recipeId,
                        showName = true, showTime = true,
                    })
                    return
                end
                for ri, r in ipairs(reagents) do
                    table.insert(entries, {
                        spellId    = spellId,
                        name       = displayName,
                        recipeId   = recipeId,
                        reagentId  = r.id,
                        reagentQty = r.qty,
                        showName   = ri == 1,
                        showTime   = ri == 1,
                    })
                end
            end

            local recipeBySpellId = {}
            local profRecipeDB    = addon.recipeDB and addon.recipeDB[171]
            local charKnownAlch   = (gdb.recipes and gdb.recipes[171]) or {}
            if profRecipeDB then
                for recipeId, meta in pairs(profRecipeDB) do
                    local rd = charKnownAlch[recipeId]
                    if rd and rd.crafters and rd.crafters[charKey]
                       and type(meta.name) == "string"
                       and meta.name:find("[Tt]ransmute") then
                        local spellId = meta.teaches or recipeId
                        recipeBySpellId[spellId] = {
                            recipeId = recipeId,
                            name     = meta.name,
                            reagents = meta.reagents,
                        }
                    end
                end
            end

            local function reagentsFor(spellId, hit)
                local reagents = {}
                if hit and type(hit.reagents) == "table" then
                    for itemId, count in pairs(hit.reagents) do
                        reagents[#reagents + 1] = { id = itemId, qty = count or 1 }
                    end
                end
                if #reagents == 0 and spellId
                   and data.transReagents and data.transReagents[spellId] then
                    local rg = data.transReagents[spellId]
                    reagents[1] = { id = rg.id, qty = rg.qty or 1 }
                end
                return reagents
            end

            for _, sid in ipairs(tg.spellIds) do
                seenSpellIds[sid] = true
                local hit = recipeBySpellId[sid]
                if hit then
                    emitTransmute(sid, hit.name, hit.recipeId, reagentsFor(sid, hit))
                end
            end

            for spellId, hit in pairs(recipeBySpellId) do
                if not seenSpellIds[spellId] then
                    seenSpellIds[spellId] = true
                    emitTransmute(spellId, hit.name, hit.recipeId, reagentsFor(spellId, hit))
                end
            end

            table.sort(entries, function(a, b)
                if a.name ~= b.name then return (a.name or "") < (b.name or "") end
                if a.showName ~= b.showName then return a.showName == true end
                return false
            end)
            table.insert(rows, {
                charKey           = charKey,
                shortName         = tg.shortName,
                spellId           = tg.spellIds[1],
                cdName            = L["Transmute"],
                reagentItemId     = nil,
                expiresAt         = tg.expiresAt,
                isGroup           = true,
                isTransmuteGroup  = true,
                transmuteEntries  = entries,
            })
        end
    end

    return rows
end

local function SortRows(rows, col, asc)
    local now = GetServerTime()
    table.sort(rows, function(a, b)
        local va, vb
        if col == "char" then
            va, vb = a.shortName:lower(), b.shortName:lower()
        elseif col == "cd" then
            va, vb = a.cdName:lower(), b.cdName:lower()
        else
            va, vb = a.expiresAt - now, b.expiresAt - now
            if va <= 0 then va = -math.huge end
            if vb <= 0 then vb = -math.huge end
        end
        if va == vb then
            local na, nb = (a.cdName or ""):lower(), (b.cdName or ""):lower()
            if na ~= nb then return na < nb end
            return (a.shortName or ""):lower() < (b.shortName or ""):lower()
        end
        if asc then return va < vb else return va > vb end
    end)
end

local function CdMail_CountItemInBags(itemId)
    local total, stacks = 0, {}
    for bag = 0, addon:GetNumBagSlots() do
        local numSlots = addon:GetContainerNumSlots(bag)
        for slot = 1, (numSlots or 0) do
            local info = addon:GetContainerItemInfo(bag, slot)
            if info and info.itemID == itemId and (info.stackCount or 0) > 0 then
                total = total + info.stackCount
                table.insert(stacks, { bag = bag, slot = slot, count = info.stackCount })
            end
        end
    end
    return total, stacks
end

local function CdMail_CalculateFulfillmentPlan(items, qtyNeeded, totalInBags)
    if not items or #items == 0 then
        return { canFulfill = false, reason = "No items found in bags.", stacksToAttach = {}, totalAttachable = 0 }
    end
    for i, item in ipairs(items) do item.originalIndex = i end
    table.sort(items, function(a, b)
        if a.count == b.count then return a.originalIndex < b.originalIndex end
        return a.count > b.count
    end)
    local accumulated, attachList = 0, {}
    for _, item in ipairs(items) do
        local remaining = qtyNeeded - accumulated
        if item.count <= remaining then
            accumulated = accumulated + item.count
            table.insert(attachList, { bag = item.bag, slot = item.slot,
                                       count = item.count, originalIndex = item.originalIndex })
        end
    end
    if accumulated == qtyNeeded then
        return { canFulfill = true, stacksToAttach = attachList, totalAttachable = accumulated }
    end
    if accumulated < qtyNeeded and totalInBags >= qtyNeeded then
        local bestAcc, bestList = accumulated, attachList
        for skipIdx = 1, math.min(5, #items) do
            local testAcc, testList = 0, {}
            for i, item in ipairs(items) do
                if i ~= skipIdx then
                    local rem = qtyNeeded - testAcc
                    if item.count <= rem then
                        testAcc = testAcc + item.count
                        table.insert(testList, { bag = item.bag, slot = item.slot,
                                                 count = item.count, originalIndex = item.originalIndex })
                    end
                end
            end
            if testAcc == qtyNeeded then
                return { canFulfill = true, stacksToAttach = testList, totalAttachable = testAcc }
            end
            if testAcc > bestAcc and testAcc < qtyNeeded then bestAcc, bestList = testAcc, testList end
        end
        accumulated, attachList = bestAcc, bestList
    end
    if accumulated < qtyNeeded and totalInBags >= qtyNeeded then
        local remaining = qtyNeeded - accumulated
        for _, item in ipairs(items) do
            if item.count >= remaining then
                local alreadyIn = false
                for _, a in ipairs(attachList) do
                    if a.originalIndex == item.originalIndex then alreadyIn = true; break end
                end
                if not alreadyIn then
                    return { canFulfill = true,
                             reason = string.format("Split %d from stack of %d.", remaining, item.count),
                             stacksToAttach = attachList,
                             splitStack = { bag = item.bag, slot = item.slot, count = item.count, amount = remaining },
                             totalAttachable = accumulated }
                end
            end
        end
    end
    return { canFulfill = false,
             reason = string.format("Need %d more.", qtyNeeded - totalInBags),
             stacksToAttach = {}, totalAttachable = totalInBags }
end

CooldownsTab._BuildRows                 = BuildRows
CooldownsTab._SortRows                  = SortRows
CooldownsTab._SecondsToString           = SecondsToString
CooldownsTab._CollectCooldownsByChar    = CollectCooldownsByChar
CooldownsTab._ProfessionMatchesRow      = ProfessionMatchesRow
CooldownsTab._CountItemInBags           = CdMail_CountItemInBags
CooldownsTab._CalculateFulfillmentPlan  = CdMail_CalculateFulfillmentPlan

local function CdMail_Say(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cFF88CCCCUPM:|r " .. msg)
end
local function CdMail_Complain(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cFFFF4444UPM:|r " .. msg)
end

local function CdMail_IsMailError(errorType, message)
    if type(GetGameMessageInfo) == "function" and errorType then
        local name = GetGameMessageInfo(errorType)
        if type(name) == "string" then
            return name:find("^ERR_MAIL_") ~= nil, name
        end
    end
    for k, v in pairs(_G) do
        if v == message and type(k) == "string" and k:find("^ERR_MAIL_") then
            return true, k
        end
    end
    return false
end
CooldownsTab._IsMailError = CdMail_IsMailError

local cdMail = {}
local function CdMail_Reset()
    cdMail.phase, cdMail.key, cdMail.expiresAt, cdMail.recipient = nil, nil, nil, nil
    cdMail.sendOk = nil
end
CooldownsTab._MailState = cdMail
CooldownsTab._MailReset = CdMail_Reset

function CooldownsTab.SentKey(charKey, row)
    local what = (row.isTransmuteGroup or row.isTransmute) and "transmute"
        or tostring(row.spellId or row.cdName or "")
    return tostring(charKey) .. "|" .. what
end

local SENT_EXPIRY_SLACK = 60

local function SentStore()
    local char = addon.lib.db.char
    char.supplySent = char.supplySent or {}
    return char.supplySent
end

local function CdMail_RecordSent(key, expiresAt)
    if not key then return end
    SentStore()[key] = { at = GetServerTime(), expiresAt = expiresAt }
end

function CooldownsTab:SentInfo(row)
    if not (row and row.charKey) then return nil end
    local key = CooldownsTab.SentKey(row.charKey, row)
    local store = SentStore()
    local rec = store[key]
    if not rec then return nil end
    local now, exp = GetServerTime(), tonumber(row.expiresAt) or 0
    if exp > now and exp > (tonumber(rec.expiresAt) or 0) + SENT_EXPIRY_SLACK then
        store[key] = nil
        return nil
    end
    return rec
end

local function SentAgo(at)
    local s = math.max(0, GetServerTime() - (at or 0))
    if s < 3600 then return string.format(L["SentAgoMinutes"], math.max(1, math.floor(s / 60))) end
    if s < 86400 then return string.format(L["SentAgoHours"], math.floor(s / 3600)) end
    return string.format(L["SentAgoDays"], math.floor(s / 86400))
end
CooldownsTab._SentAgo = SentAgo

local cdMailWatch
local function CdMail_WatchSend(recipient)
    if not cdMailWatch then
        cdMailWatch = CreateFrame("Frame")
        cdMailWatch:SetScript("OnEvent", function(self, event, errorType, message)
            if event == "UI_ERROR_MESSAGE" then
                local isMail, name = CdMail_IsMailError(errorType, message)
                if isMail and message and message ~= "" then
                    CdMail_Complain(string.format(L["MailMsgSendRefusedFormat"], self.recipient or "?", message)
                        .. " (" .. name .. ")")
                end
                return
            elseif event == "MAIL_FAILED" then
                CdMail_Complain(string.format(L["MailMsgSendFailedFormat"], self.recipient or "?"))
                if cdMail.phase == "sending" then cdMail.phase = "ready" end
                return
            elseif event == "ADDON_ACTION_FORBIDDEN" or event == "ADDON_ACTION_BLOCKED" then
                if cdMail.phase == "sending" and type(message) == "string" and message:find("SendMail") then
                    cdMail.phase = "ready"
                    if SendMailFrame_EnableSendMailButton then SendMailFrame_EnableSendMailButton() end
                    CdMail_Complain(L["MailMsgSendBlocked"])
                end
                return
            elseif event == "MAIL_SEND_SUCCESS" then
                if cdMail.key and cdMail.sendOk ~= false then
                    CdMail_RecordSent(cdMail.key, cdMail.expiresAt)
                    CdMail_Say(string.format(L["MailMsgSentFormat"], self.recipient or "?"))
                    if CooldownsTab._rowList then CooldownsTab._rowList:Refresh() end
                end
            end
            CdMail_Reset()
            self:UnregisterAllEvents()
        end)
    end
    cdMailWatch.recipient = recipient
    cdMailWatch:RegisterEvent("UI_ERROR_MESSAGE")
    cdMailWatch:RegisterEvent("MAIL_FAILED")
    cdMailWatch:RegisterEvent("MAIL_SEND_SUCCESS")
    cdMailWatch:RegisterEvent("MAIL_CLOSED")
    cdMailWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    cdMailWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
end
CooldownsTab._WatchSend = CdMail_WatchSend

local function CdMail_MailHasItems()
    for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
        if HasSendMailItem(i) then return true end
    end
    return false
end

local cdMailHooked = false
local function CdMail_OnSendMail()
    if not cdMail.key then return end
    local to = SendMailNameEditBox and SendMailNameEditBox:GetText() or nil
    cdMail.sendOk = (to == cdMail.recipient) and CdMail_MailHasItems()
end
local function CdMail_HookSend()
    if cdMailHooked or type(hooksecurefunc) ~= "function"
        or type(SendMailFrame_SendMail) ~= "function" then return end
    hooksecurefunc("SendMailFrame_SendMail", CdMail_OnSendMail)
    cdMailHooked = true
end
CooldownsTab._OnSendMail = CdMail_OnSendMail

local function CdMail_EmptyBagSlots(n)
    local out = {}
    for bag = 0, addon:GetNumBagSlots() do
        for slot = 1, (addon:GetContainerNumSlots(bag) or 0) do
            if #out >= n then return out end
            if not addon:GetContainerItemInfo(bag, slot) then
                out[#out + 1] = { bag = bag, slot = slot }
            end
        end
    end
    return out
end

local function CdMail_PlanSupplyMail(reagents)
    local plan = { ok = true, problems = {}, stacks = {}, splits = {}, lines = {} }
    local slotsUsed = 0
    for _, r in ipairs(reagents or {}) do
        local qty  = math.max(1, tonumber(r.qty) or 1)
        local name = addon.Item.GetInfo(r.id) or ("item:" .. tostring(r.id))
        local total, stacks = CdMail_CountItemInBags(r.id)
        if total == 0 then
            plan.problems[#plan.problems + 1] = string.format(L["MailMsgNoneInBags"], name)
        else
            local p = CdMail_CalculateFulfillmentPlan(stacks, qty, total)
            if not p.canFulfill then
                plan.problems[#plan.problems + 1] = name .. ": " .. (p.reason or L["MailMsgCannotFulfill"])
            else
                for _, s in ipairs(p.stacksToAttach) do
                    plan.stacks[#plan.stacks + 1] = { bag = s.bag, slot = s.slot, count = s.count, itemId = r.id }
                    slotsUsed = slotsUsed + 1
                end
                local s = p.splitStack
                if s then
                    plan.splits[#plan.splits + 1] = { bag = s.bag, slot = s.slot, count = s.count,
                                                      amount = s.amount, itemId = r.id, name = name }
                    slotsUsed = slotsUsed + 1
                end
                plan.lines[#plan.lines + 1] = { qty = qty, name = name }
            end
        end
    end
    local maxSlots = ATTACHMENTS_MAX_SEND or 12
    if slotsUsed > maxSlots then
        plan.problems[#plan.problems + 1] = string.format(L["MailMsgTooManyStacks"], slotsUsed, maxSlots)
    end
    if #plan.lines == 0 and #plan.problems == 0 then
        plan.problems[#plan.problems + 1] = L["MailMsgCannotFulfill"]
    end
    plan.ok = #plan.problems == 0
    return plan
end

local function CdMail_DescribeLines(lines)
    local parts = {}
    for _, l in ipairs(lines) do parts[#parts + 1] = string.format("%dx %s", l.qty, l.name) end
    return table.concat(parts, ", ")
end

local function CdMail_AttachSupplyMail(plan, playerName, cooldownName, outputName, tries)
    for _, s in ipairs(plan.splits) do
        local info = addon:GetContainerItemInfo(s.dstBag, s.dstSlot)
        if not (info and (info.itemID or info.itemId) == s.itemId) then
            if (tries or 0) < 5 then
                C_Timer.After(0.2, function()
                    CdMail_AttachSupplyMail(plan, playerName, cooldownName, outputName, (tries or 0) + 1)
                end)
            else
                CdMail_Complain(L["MailMsgSplitNotLanded"])
                CdMail_Reset()
            end
            return
        end
    end
    if not MailFrame or not MailFrame:IsShown() then
        CdMail_Complain(L["MailMsgOpenMailbox"])
        CdMail_Reset()
        return
    end
    if CdMail_MailHasItems() then
        CdMail_Complain(L["MailMsgHasItems"])
        CdMail_Reset()
        return
    end
    if MailFrameTab2 and MailFrameTab2.Click then MailFrameTab2:Click() end

    local attachSlot = 1
    local function attach(bag, slot)
        ClearCursor()
        C_Container.PickupContainerItem(bag, slot)
        ClickSendMailItemButton(attachSlot)
        if HasSendMailItem(attachSlot) then
            attachSlot = attachSlot + 1
            return true
        end
        ClearCursor()
        return false
    end
    local ok = true
    for _, s in ipairs(plan.splits) do
        if ok then ok = attach(s.dstBag, s.dstSlot) end
    end
    for _, s in ipairs(plan.stacks) do
        if ok then ok = attach(s.bag, s.slot) end
    end
    if not ok then
        for i = attachSlot - 1, 1, -1 do ClickSendMailItemButton(i, true) end
        CdMail_Complain(L["MailMsgCouldNotAttach"])
        CdMail_Reset()
        return
    end

    local baseName, realm = playerName:match("^([^%-]+)%-(.+)$")
    baseName = baseName or playerName
    local myRealm = GetNormalizedRealmName and GetNormalizedRealmName() or ""
    local recipient = (realm and realm ~= "" and realm ~= myRealm) and playerName or baseName
    if SendMailNameEditBox then SendMailNameEditBox:SetText(recipient) end
    if SendMailSubjectEditBox then
        SendMailSubjectEditBox:SetText(string.format(L["MailSubjectFormat"], cooldownName))
    end
    local bodyBox = MailEditBox or SendMailBodyEditBox
    if bodyBox then
        bodyBox:SetText(string.format(L["MailBodyFormat"], baseName, outputName, outputName))
    end
    cdMail.phase, cdMail.recipient = "ready", recipient
    CdMail_Say(L["MailMsgClickAgainToSend"])
    CdMail_Say(string.format(L["MailMsgAttachedListFormat"], CdMail_DescribeLines(plan.lines), recipient))
    CdMail_HookSend()
    CdMail_WatchSend(recipient)
end

local function CdMail_SendPrepared()
    if SendMailMailButton and SendMailMailButton.IsEnabled and not SendMailMailButton:IsEnabled() then
        CdMail_Complain(L["MailMsgSendNotReady"])
        return
    end
    if not (SendMailMailButton_OnClick and SendMailMailButton) then
        CdMail_Complain(L["MailMsgSendNotReady"])
        return
    end
    cdMail.phase = "sending"
    local ok, err = pcall(SendMailMailButton_OnClick, SendMailMailButton)
    if not ok then
        cdMail.phase = "ready"
        if SendMailFrame_EnableSendMailButton then SendMailFrame_EnableSendMailButton() end
        CdMail_Complain(L["MailMsgSendBlocked"] .. " (" .. tostring(err) .. ")")
    end
end

local function CdMail_PrepareSupplyMail(playerName, cooldownName, outputName, reagents, sent)
    sent = sent or {}
    if cdMail.phase == "building" then
        CdMail_Say(L["MailMsgStillPreparing"])
        return
    end
    if cdMail.phase == "sending" then
        CdMail_Say(L["MailMsgStillSending"])
        return
    end
    if not MailFrame or not MailFrame:IsShown() then
        CdMail_Complain(L["MailMsgOpenMailbox"])
        CdMail_Reset()
        return
    end
    if cdMail.phase == "ready" then
        if not CdMail_MailHasItems() then
            CdMail_Reset()
        elseif cdMail.key == sent.key then
            CdMail_SendPrepared()
            return
        end
    end
    if CdMail_MailHasItems() then
        CdMail_Complain(L["MailMsgHasItems"])
        return
    end
    local plan = CdMail_PlanSupplyMail(reagents)
    if not plan.ok then
        for _, msg in ipairs(plan.problems) do CdMail_Complain(msg) end
        return
    end
    cdMail.phase, cdMail.key, cdMail.expiresAt = "building", sent.key, sent.expiresAt
    if #plan.splits == 0 then
        CdMail_AttachSupplyMail(plan, playerName, cooldownName, outputName, 0)
        return
    end
    local empties = CdMail_EmptyBagSlots(#plan.splits)
    if #empties < #plan.splits then
        CdMail_Complain(string.format(L["MailMsgNeedEmptySlots"], #plan.splits))
        CdMail_Reset()
        return
    end
    local pieces = {}
    for i, s in ipairs(plan.splits) do
        local dst = empties[i]
        s.dstBag, s.dstSlot = dst.bag, dst.slot
        pieces[#pieces + 1] = string.format("%dx %s", s.amount, s.name)
        local at = (i - 1) * 0.25
        local function doSplit()
            ClearCursor()
            C_Container.SplitContainerItem(s.bag, s.slot, s.amount)
        end
        if i == 1 then doSplit() else C_Timer.After(at, doSplit) end
        C_Timer.After(at + 0.1, function()
            C_Container.PickupContainerItem(dst.bag, dst.slot)
        end)
    end
    C_Timer.After(#plan.splits * 0.25, function()
        CdMail_AttachSupplyMail(plan, playerName, cooldownName, outputName, 0)
    end)
    CdMail_Say(string.format(L["MailMsgSplittingFormat"], table.concat(pieces, ", ")))
end

CooldownsTab._EmptyBagSlots     = CdMail_EmptyBagSlots
CooldownsTab._PlanSupplyMail    = CdMail_PlanSupplyMail
CooldownsTab._PrepareSupplyMail = CdMail_PrepareSupplyMail

function CooldownsTab:Draw(container)
    container:SetLayout("Flow")

    local toolbar = AceGUI:Create("SimpleGroup")
    toolbar:SetLayout("Flow")
    toolbar:SetFullWidth(true)
    container:AddChild(toolbar)

    local readyBtn = AceGUI:Create("Button")
    readyBtn:SetText(self._readyOnly and L["ShowAll"] or L["ReadyOnly"])
    readyBtn:SetWidth(110)
    readyBtn:SetCallback("OnClick", function(widget)
        self._readyOnly = not self._readyOnly
        widget:SetText(self._readyOnly and L["ShowAll"] or L["ReadyOnly"])
        self:RedrawTable(container)
    end)
    readyBtn:SetCallback("OnEnter", function(widget)
        addon.Tooltip.Owner(widget.frame)
        GameTooltip:AddLine(rawget(L, "ReadyOnlyTooltip")
            or "Toggle: show only cooldowns that are Ready, or show every cooldown.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    readyBtn:SetCallback("OnLeave", function() GameTooltip:Hide() end)
    toolbar:AddChild(readyBtn)

    local profList  = { [0] = L["AllProfessions"] }
    local profOrder = { 0 }
    for profId, entries in pairs(COOLDOWN_BY_PROFESSION) do
        if addon.IsProfessionAvailable(profId) then
            local anyAvailable = false
            for _, cd in ipairs(entries) do
                if cd.isAvailable() then anyAvailable = true; break end
            end
            if anyAvailable then
                profList[profId] = addon.PROF_NAMES[profId] or ("Profession " .. profId)
                profOrder[#profOrder + 1] = profId
            end
        end
    end
    table.sort(profOrder, function(a, b)
        if a == 0 then return true end
        if b == 0 then return false end
        return (profList[a] or ""):lower() < (profList[b] or ""):lower()
    end)

    if not self._filterProfId then
        self._filterProfId = 0
    end

    local multiProfOrder = {}
    for _, profId in ipairs(profOrder) do
        if profId ~= 0 then
            multiProfOrder[#multiProfOrder + 1] = profId
        end
    end

    local profDropdownList = { [0] = L["AllProfessions"] }
    local profDropdownOrder = { 0 }
    for _, profId in ipairs(multiProfOrder) do
        profDropdownList[profId] = profList[profId]
        profDropdownOrder[#profDropdownOrder + 1] = profId
    end

    addon.GUI.ToolbarDropdown(self, "prof", toolbar, {
        label    = L["FilterColProfession"],
        width    = 135,
        items    = function() return addon.GUI.MenuItems(profDropdownList, profDropdownOrder) end,
        value    = self._filterProfId or 0,
        onChange = function(value)
            self._filterProfId = value
            self._filterCd = "all"
            self:RedrawTable(container)
        end,
        tipTitle = L["FilterColProfession"],
        tipBody  = "Pick a profession to filter cooldowns.",
    })

    if self._filterProfId and self._filterProfId ~= 0 then
        local cdList  = { ["all"] = L["AllCooldowns"] }
        local cdOrder = { "all" }
        for _, cd in ipairs(COOLDOWN_BY_PROFESSION[self._filterProfId] or {}) do
            if cd.isAvailable() then
                cdList[cd.id] = L[cd.labelKey] or cd.id
                cdOrder[#cdOrder + 1] = cd.id
            end
        end
        table.sort(cdOrder, function(a, b)
            if a == "all" then return true end
            if b == "all" then return false end
            return (cdList[a] or ""):lower() < (cdList[b] or ""):lower()
        end)

        if not cdList[self._filterCd] then self._filterCd = "all" end

        addon.GUI.ToolbarDropdown(self, "cd", toolbar, {
            label    = L["FilterColCooldown"],
            width    = 155,
            items    = function() return addon.GUI.MenuItems(cdList, cdOrder) end,
            value    = self._filterCd or "all",
            onChange = function(value)
                self._filterCd = value
                self:RedrawTable(container)
            end,
            tipTitle = L["FilterColCooldown"],
            tipBody  = L["FilterCooldownDesc"],
        })
    end

    addon.GUI.ToolbarDropdown(self, "view", toolbar, {
        label    = L["FilterColView"],
        width    = 115,
        items    = function() return addon.GUI.MenuItems(addon.UI.ScopeList()) end,
        value    = self._viewMode or addon.UI.SCOPE_DEFAULT,
        onChange = function(value)
            self._viewMode = value
            self:RedrawTable(container)
        end,
        tipTitle = L["FilterColView"],
        tipBody  = L["FilterViewDesc"],
    })

    local section = AceGUI:Create("SimpleGroup")
    section:SetLayout("Fill")
    section:SetFullWidth(true)
    section:SetFullHeight(true)
    container:AddChild(section)
    self._section   = section
    self._container = container
    if addon.W then
        addon.W:OnWidgetRelease(section, "togpm:cooldownsList", function()
            GameTooltip:Hide()
            self:DetachPopup()
            if self._section == section then self._section = nil end
            self._rows = nil
        end)
    end

    self:FillRows(section)
end

function CooldownsTab:DetachPopup()
    local popup = self._groupPopup
    if popup then
        popup:Hide()
        if popup._closeOnClick then popup._closeOnClick:Hide() end
        self._groupPopup = nil
    end
end

function CooldownsTab:RedrawTable(container)
    container:ReleaseChildren()
    self:Draw(container)
end

function CooldownsTab:FillRows(section)
    local rows = BuildRows(self._readyOnly, self._viewMode)

    local profId = self._filterProfId or 0
    local cdId   = self._filterCd   or "all"
    if profId ~= 0 then
        local kept = {}
        for _, row in ipairs(rows) do
            if ProfessionMatchesRow(profId, row) then
                kept[#kept + 1] = row
            end
        end
        rows = kept
    end

    if profId ~= 0 and cdId ~= "all" then
        local kept = {}
        local cdEntry
        for _, cd in ipairs(COOLDOWN_BY_PROFESSION[profId] or {}) do
            if cd.id == cdId then cdEntry = cd; break end
        end
        if cdEntry then
            for _, row in ipairs(rows) do
                if cdEntry.match(row) then
                    kept[#kept + 1] = row
                end
            end
        end
        rows = kept
    end

    if (self._viewMode or "guild") == "mine" then
        local kept = {}
        for _, row in ipairs(rows) do
            if addon:IsMyCharacter(row.charKey) then
                kept[#kept + 1] = row
            end
        end
        rows = kept
    end

    SortRows(rows, self._sortCol, self._sortAsc)
    self._rows = rows

    if #rows == 0 then
        if self._rowListHost then self._rowListHost:Hide() end
        local lbl = AceGUI:Create("Label")
        lbl:SetText(L["NoCooldownData"])
        lbl:SetFullWidth(true)
        section:AddChild(lbl)
        return
    end
    if not addon.W then return end

    local rl = addon.GUI.ParkList(self, "_rowList", section, function(host)
        return self:BuildRowList(host)
    end)
    local saved = addon.GUI.ListScroll.Get("cooldowns")
    rl:SetSort(self._sortCol, not self._sortAsc)
    rl:SetData(rows)
    rl:SetScrollOffset(saved)
end

local SPEC_SLOT_RESERVED = addon.isTBC or addon.isWrath
local SPEC_ICON_W = SPEC_SLOT_RESERVED and 14 or 0

local function getSpecBonus(row, gdb)
    if not SPEC_SLOT_RESERVED then return nil end
    if not gdb or not gdb.specializations then return nil end
    local charSpecs = gdb.specializations[row.charKey]
    if not charSpecs then return nil end
    local data = addon:GetCooldownData()
    local specBonuses = data and data.specBonuses
    if not specBonuses then return nil end
    for _, specSpellId in pairs(charSpecs) do
        local bonus = specBonuses[specSpellId]
        if bonus then
            if row.isTransmuteGroup and bonus.affectsAllTransmutes then
                return specSpellId, bonus.bonusType
            elseif row.spellId and bonus.spells and bonus.spells[row.spellId] then
                return specSpellId, bonus.bonusType
            end
        end
    end
    return nil
end

local function timeColor(remaining)
    if remaining <= 0 then return "|cff00ff00" end
    if remaining < 28800 then return "|cffffff00" end
    if remaining < 86400 then return "|cffff8800" end
    return "|cffff2200"
end

local function charCellText(row)
    local gdb = addon:GetGuildDb()
    local GuildRoster = addon.Scanner and addon.Scanner.GuildRoster
    local online = GuildRoster and GuildRoster:IsOnline(row.charKey) or false
    local displayName = addon:CharDisplayName(row.charKey)
    local isYou = addon:IsMyCharacter(row.charKey)
    if isYou then
        if row.charKey == addon:GetCharacterKey() then
            displayName = L["You"]
        else
            displayName = L["You"] .. " (" .. row.shortName .. ")"
        end
    elseif not online and gdb and gdb.altGroups and gdb.altGroups[row.charKey] then
        for _, altCk in ipairs(gdb.altGroups[row.charKey]) do
            if altCk ~= row.charKey and GuildRoster and GuildRoster:IsOnline(altCk) then
                displayName = addon:CharDisplayName(altCk) .. " (" .. row.shortName .. ")"
                online = true
                break
            end
        end
    end
    local color = isYou and (addon.ColorYou or addon.BrandColor or "ffDA8CFF")
        or (online and (addon.ColorOnline or "ffffffff") or (addon.ColorOffline or "ffaaaaaa"))
    return "|c" .. color .. displayName .. "|r" .. addon:CharGuildSuffix(row.charKey)
end
CooldownsTab._CharCellText = charCellText

local function rowIcon(row)
    if row.isTransmuteGroup then return "Interface\\Icons\\Trade_Alchemy" end
    if row.iconItemId then
        local t = select(10, addon.Item.GetInfo(row.iconItemId))
        if t then return t end
    end
    return row.spellId and addon.Spell.GetTexture(row.spellId) or nil
end

local itemAsked = {}
function CooldownsTab:WhenItemLoads(itemId)
    if not itemId or itemAsked[itemId] or not Item then return end
    itemAsked[itemId] = true
    Item:CreateFromItemID(itemId):ContinueOnItemLoad(function()
        if self._rowList then self._rowList:Refresh() end
    end)
end

local function whisperMenu(row, anchorFrame)
    local openWhisper = addon.UI.OpenWhisper
    if Menu and Menu.CreateContextMenu then
        Menu.CreateContextMenu(anchorFrame, function(_, root)
            root:CreateTitle(row.shortName)
            root:CreateButton(row.shortName, function() openWhisper(row.charKey) end)
        end)
    else
        openWhisper(row.charKey)
    end
end

function CooldownsTab:ShowCooldownTooltip(row, owner)
    if row.isGroup then
        addon.Tooltip.Owner(owner)
        if row.isTransmuteGroup then
            GameTooltip:AddLine(L["TooltipClickTransmutes"], 1, 1, 1, true)
        else
            GameTooltip:AddLine(string.format(L["TooltipClickDetailsFormat"],
                row.cdName or L["TooltipClickDetailsFallback"]), 1, 1, 1, true)
        end
        GameTooltip:Show()
    elseif row.spellId then
        addon.Tooltip.Owner(owner)
        if addon.Spell.GetInfo(row.spellId) then
            GameTooltip:SetHyperlink("spell:" .. row.spellId)
        else
            GameTooltip:SetHyperlink("item:" .. row.spellId)
        end
        addon.ItemLink.AppendRecipeBlocks(GameTooltip, nil, row.spellId)
        GameTooltip:Show()
    end
end

local function hideTip() GameTooltip:Hide() end

function CooldownsTab:BuildRowList(host)
    local CA = addon.CooldownAlerts
    local columns = {}
    if SPEC_SLOT_RESERVED then
        columns[#columns + 1] = { key = "_spec", width = SPEC_ICON_W, iconSize = 12,
            iconTexCoord = true, sortable = false,
            icon = function(row)
                local specSpellId = getSpecBonus(row, addon:GetGuildDb())
                return specSpellId and addon.Spell.GetTexture(specSpellId) or nil
            end,
            onCellEnter = function(row, _, _, cell)
                local specSpellId, bonusType = getSpecBonus(row, addon:GetGuildDb())
                if not specSpellId then return end
                addon.Tooltip.Owner(cell)
                GameTooltip:SetText(addon.Spell.GetInfo(specSpellId) or "", 1, 1, 1, 1, true)
                GameTooltip:AddLine(bonusType == "guaranteed" and L["SpecBonusGuaranteedDouble"]
                    or L["SpecBonusProcChance"], 0.7, 0.85, 1.0, true)
                GameTooltip:Show()
            end,
            onCellLeave = hideTip }
    end
    columns[#columns + 1] = { key = "char", header = L["ColCharacter"], width = COL.char,
        headerTip = "The guild member who has this cooldown. Right-click a row to whisper them.",
        format = function(_, row) return charCellText(row) end,
        onCellEnter = function(row, _, _, cell)
            addon.Tooltip.Owner(cell)
            GameTooltip:SetText(row.shortName, 1, 1, 1, 1, true)
            GameTooltip:AddLine(L["TooltipWhisperRightClick"], 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end,
        onCellLeave = hideTip }
    columns[#columns + 1] = { key = "_icon", width = COL.icon, iconSize = 12, iconTexCoord = true,
        sortable = false,
        icon = function(row)
            if row.iconItemId and not select(10, addon.Item.GetInfo(row.iconItemId)) then
                self:WhenItemLoads(row.iconItemId)
            end
            return rowIcon(row)
        end }
    columns[#columns + 1] = { key = "cd", header = L["ColCooldown"], button = true,
        headerTip = "The name of the profession cooldown spell.",
        text = function(row) return row.isGroup and ("[+] " .. row.cdName) or row.cdName end,
        onClick = function(row, _, _, button, cell)
            if row.isGroup and button == "LeftButton" then self:ShowGroupPopup(row, cell) end
        end,
        onCellEnter = function(row, _, _, cell) self:ShowCooldownTooltip(row, cell) end,
        onCellLeave = hideTip }
    columns[#columns + 1] = { key = "reagent", width = COL.reagent, sortable = false,
        format = function(_, row)
            local itemId = row.reagentItemId
            if not itemId then return "" end
            local name = addon.Item.GetInfo(itemId)
            if not name then
                self:WhenItemLoads(itemId)
                return ""
            end
            local enough = CdMail_CountItemInBags(itemId) >= (row.reagentQty or 1)
            return (enough and "|cffffffff" or "|cffa6a6a6") .. name .. "|r"
        end,
        onCellEnter = function(row, _, _, cell)
            if not row.reagentItemId then return end
            addon.Tooltip.Owner(cell)
            addon.ItemLink.SetItem(GameTooltip, nil, row.reagentItemId)
            GameTooltip:Show()
        end,
        onCellLeave = function()
            addon.ItemLink.EndHover(GameTooltip)
            GameTooltip:Hide()
        end,
        onCellClick = function(row, _, _, button)
            if button ~= "LeftButton" or not row.reagentItemId then return end
            addon.ItemLink.Click((select(2, addon.Item.GetInfo(row.reagentItemId))))
            return true
        end }
    columns[#columns + 1] = { key = "ahBtn", width = COL.ah, button = true, sortable = false,
        show = function(row)
            local listings = row.reagentItemId and addon.AH and addon.AH.GetListingsFor(row.reagentItemId)
            return listings and (listings.count or 0) > 0 or false
        end,
        text = function() return "|cFF88CCFF[AH]|r" end,
        tip  = function() return L["TooltipAHTitle"], L["TooltipAHDescReagent"] end,
        onClick = function(row)
            local name = addon.Item.GetInfo(row.reagentItemId)
            if name then addon.AH.SearchFor(name) end
        end }
    columns[#columns + 1] = { key = "bankBtn", width = COL.bank, button = true, sortable = false,
        show = function(row)
            return row.reagentItemId and addon:IsAddOnLoaded("TOGBankClassic")
                and addon.Bank.GetStock(row.reagentItemId) > 0 or false
        end,
        text = function(row) return addon.Bank.ButtonText(row.reagentItemId) end,
        tip  = function(row)
            local body = L["TooltipBankDescGeneric"]
            local status = addon.Bank.StatusText(row.reagentItemId)
            if status then body = body .. "\n\n" .. status end
            return L["TooltipBankTitle"], body
        end,
        onClick = function(row)
            local id = row.reagentItemId
            addon.Bank.ShowRequestDialog(id, addon.Item.GetInfo(id), (select(2, addon.Item.GetInfo(id))))
        end }
    columns[#columns + 1] = { key = "mailBtn", width = COL.mail, button = true, sortable = false,
        show = function(row) return row.reagentItemId ~= nil end,
        text = function() return "|TInterface\\Icons\\INV_Letter_15:12:12|t" end,
        tip  = function()
            return L["MailBtnTooltip"] or "Send Supply Mail",
                L["MailBtnTooltipDesc"] or "Open a mailbox, then click to attach reagents."
        end,
        onClick = function(row)
            local cdName = row.isTransmuteGroup and L["Transmute"] or row.cdName
            CdMail_PrepareSupplyMail(row.charKey, cdName, row.outputName or cdName,
                { { id = row.reagentItemId, qty = row.reagentQty or 1 } },
                { key = CooldownsTab.SentKey(row.charKey, row), expiresAt = row.expiresAt })
        end }
    columns[#columns + 1] = { key = "sent", header = L["ColMatsSent"], width = COL.sent, sortable = false,
        headerTip = L["ColMatsSentDesc"],
        format = function(_, row)
            local rec = self:SentInfo(row)
            return rec and ("|cff88ff88" .. SentAgo(rec.at) .. "|r") or ""
        end,
        onCellEnter = function(row, _, _, cell)
            local rec = self:SentInfo(row)
            if not rec then return end
            addon.Tooltip.Owner(cell)
            GameTooltip:SetText(L["ColMatsSent"], 1, 1, 1, 1, true)
            GameTooltip:AddLine(string.format(L["MatsSentTooltipFormat"], date("%Y-%m-%d %H:%M", rec.at)),
                nil, nil, nil, true)
            GameTooltip:Show()
        end,
        onCellLeave = hideTip }
    columns[#columns + 1] = { key = "time", header = L["ColTimeLeft"], width = COL.time, align = "RIGHT",
        headerTip = "How long until this cooldown is ready. Green = ready now.",
        format = function(_, row)
            local remaining = row.expiresAt - GetServerTime()
            return timeColor(remaining) .. SecondsToString(remaining) .. "|r"
        end }
    columns[#columns + 1] = { key = "alertBtn", width = COL.alert, button = true, sortable = false,
        justify = "CENTER",
        show = function(row) return CA ~= nil and addon:IsMyCharacter(row.charKey) end,
        text = function(row) return CA and CA:IsArmed(row) and "|cff00ffff!|r" or "|cff666666!|r" end,
        tip  = function(row)
            return CA and CA:IsArmed(row) and L["CooldownAlertDisable"] or L["CooldownAlertEnable"]
        end,
        onClick = function(row, _, rl)
            CA:Toggle(row)
            rl:Refresh()
        end }

    local rl = addon.W.RowList:New(host, {
        rowHeight      = ROW_HEIGHT,
        hoverHighlight = true,
        externalSort   = true,
        onSortChanged  = function(key, desc) self:OnSortChanged(key, desc) end,
        onScroll       = function(_, offset) addon.GUI.ListScroll.Set("cooldowns", offset) end,
        columns        = columns,
        onRowClick     = function(row, _, _, button, rowFrame)
            if button == "RightButton" then whisperMenu(row, rowFrame) end
        end,
    })
    addon.RegisterCallback(CooldownsTab, "REAGENT_WATCH_UPDATED", function()
        if self._rowList and self._rowListHost and self._rowListHost:IsShown() then
            self._rowList:Refresh()
        end
    end)
    return rl
end

function CooldownsTab:OnSortChanged(key, desc)
    self._sortCol = key or "time"
    self._sortAsc = not desc
    if self._rows then
        SortRows(self._rows, self._sortCol, self._sortAsc)
        if self._rowList then self._rowList:SetData(self._rows, true) end
    end
end

local POPUP_MAIL_ICON = "Interface\\Icons\\INV_Letter_15"

local function popupOutputName(e, spellName)
    local craftedId = e.recipeId and addon:GetRecipeCraftedItemId(171, e.recipeId)
    local craftedName = craftedId and addon.Item.GetInfo(craftedId)
    if craftedName and craftedName ~= "" then return craftedName end
    if e.name and e.name ~= "" then return e.name end
    if spellName and spellName ~= "" then return spellName end
    if e.recipeId then return addon.Item.GetInfo(e.recipeId) or spellName or "" end
    return spellName or ""
end

function CooldownsTab:PopupColumns(hasReagents, popup)
    local cols = {
        { key = "name", sortable = false,
          format = function(_, row)
              local e = row.e
              if e.showName == false then return "" end
              return e.name or (e.spellId and ("Spell " .. e.spellId)) or "?"
          end,
          onCellEnter = function(row, _, _, cell)
              local e = row.e
              if e.spellId then
                  addon.Tooltip.Owner(cell)
                  GameTooltip:SetHyperlink("spell:" .. e.spellId)
                  addon.ItemLink.AppendRecipeBlocks(GameTooltip, nil, e.spellId)
                  GameTooltip:Show()
              elseif e.recipeId then
                  addon.Tooltip.Owner(cell)
                  GameTooltip:SetHyperlink("item:" .. e.recipeId)
                  GameTooltip:Show()
              end
          end,
          onCellLeave = function() GameTooltip:Hide() end },
    }
    if not hasReagents then return cols end

    cols[#cols + 1] = { key = "reagent", width = 180, align = "RIGHT", sortable = false,
        format = function(_, row)
            local id = row.e.reagentId
            if not id then return "" end
            local name = addon.Item.GetInfo(id)
            if not name then
                if not row.loading and Item and Item.CreateFromItemID then
                    row.loading = true
                    local gen = popup._gen
                    local it = Item:CreateFromItemID(id)
                    it:ContinueOnItemLoad(function()
                        if popup._gen == gen and popup:IsShown() then popup._list:Refresh() end
                    end)
                end
                return ""
            end
            local enough = CdMail_CountItemInBags(id) >= (row.e.reagentQty or 1)
            return (enough and "|cffffffff" or "|cffa6a6a6") .. name .. "|r"
        end,
        onCellEnter = function(row, _, _, cell)
            if not row.e.reagentId then return end
            addon.Tooltip.Owner(cell)
            addon.ItemLink.SetItem(GameTooltip, nil, row.e.reagentId)
            GameTooltip:Show()
        end,
        onCellLeave = function() GameTooltip:Hide() end,
        onCellClick = function(row, _, _, button)
            if button == "LeftButton" and row.e.reagentId then
                addon.ItemLink.Click((select(2, addon.Item.GetInfo(row.e.reagentId))))
                return true
            end
        end }
    cols[#cols + 1] = { key = "ahBtn", width = 40, button = true, sortable = false,
        show = function(row)
            local id = row.e.reagentId
            local listings = id and addon.AH and addon.AH.GetListingsFor(id)
            return listings and (listings.count or 0) > 0 or false
        end,
        text = function() return "|cFF88CCFF[AH]|r" end,
        tip  = function() return L["TooltipAHTitle"], L["TooltipAHDescReagent"] end,
        onClick = function(row)
            local name = addon.Item.GetInfo(row.e.reagentId)
            if name then addon.AH.SearchFor(name) end
        end }
    cols[#cols + 1] = { key = "bankBtn", width = 58, button = true, sortable = false,
        show = function(row)
            local id = row.e.reagentId
            return id and addon.Bank and addon.Bank.GetStock(id) > 0 or false
        end,
        text = function(row) return addon.Bank.ButtonText(row.e.reagentId) end,
        tip  = function(row)
            local body = L["TooltipBankDescGeneric"]
            local status = addon.Bank.StatusText(row.e.reagentId)
            if status then body = body .. "\n\n" .. status end
            return L["TooltipBankTitle"], body
        end,
        onClick = function(row)
            local id = row.e.reagentId
            addon.Bank.ShowRequestDialog(id, addon.Item.GetInfo(id), (select(2, addon.Item.GetInfo(id))))
        end }
    cols[#cols + 1] = { key = "mail", width = 20, iconSize = 16, sortable = false,
        icon = function(row) return row.mail and POPUP_MAIL_ICON or nil end,
        onCellEnter = function(row, _, _, cell)
            if not row.mail then return end
            addon.Tooltip.Owner(cell)
            GameTooltip:SetText(L["MailBtnTooltip"], 1, 1, 1, 1, true)
            GameTooltip:AddLine(L["MailBtnTooltipDesc"], nil, nil, nil, true)
            GameTooltip:Show()
        end,
        onCellLeave = function() GameTooltip:Hide() end,
        onCellClick = function(row, _, _, button)
            if not row.mail or button ~= "LeftButton" then return end
            local e = row.e
            local spellName = (e.spellId and addon.Spell.GetInfo(e.spellId)) or e.name
            local group = row.group or {}
            CdMail_PrepareSupplyMail(row.charKey, spellName, popupOutputName(e, spellName), row.mail,
                { key = CooldownsTab.SentKey(row.charKey, { isTransmute = true }),
                  expiresAt = group.expiresAt })
            return true
        end }
    return cols
end

function CooldownsTab:ShowGroupPopup(row, sourceWidget)
    if self._groupPopup then
        local wasRow = self._groupPopup._sourceRow == row
        self._groupPopup:Hide()
        self._groupPopup = nil
        if wasRow then return end
    end

    local entries
    if row.transmuteEntries and #row.transmuteEntries > 0 then
        entries = row.transmuteEntries
    elseif row.group and row.group.spells then
        entries = {}
        for sid in pairs(row.group.spells) do
            entries[#entries + 1] = {
                spellId = sid,
                name    = addon.Spell.GetInfo(sid) or ("Spell " .. sid),
            }
        end
        table.sort(entries, function(a, b) return a.name < b.name end)
    end
    if not entries or #entries == 0 then return end

    local hasReagents = false
    for _, e in ipairs(entries) do
        if e.reagentId then hasReagents = true; break end
    end
    local charKey = row.charKey

    local groupReagents, mailEntry = {}, {}
    for _, e in ipairs(entries) do
        if e.reagentId then
            local key = e.spellId or e.name or e
            local list = groupReagents[key]
            if not list then
                list = {}
                groupReagents[key] = list
                mailEntry[e] = list
            end
            list[#list + 1] = { id = e.reagentId, qty = e.reagentQty or 1 }
        end
    end

    local pad    = 6
    local popupW = 500

    local popup = self._popupShell
    if not popup then
        popup = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate")
        popup:SetFrameStrata("FULLSCREEN_DIALOG")
        popup:SetBackdrop({
            bgFile   = [[Interface\Tooltips\UI-Tooltip-Background]],
            edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
            edgeSize = 12,
            insets   = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        popup:SetBackdropColor(0.06, 0.06, 0.06, 0.95)
        popup:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        popup:EnableMouse(true)
        popup:SetScript("OnMouseDown", function() end)
        popup._gen = 0

        local host = CreateFrame("Frame", nil, popup)
        host:SetPoint("TOPLEFT",  popup, "TOPLEFT",  pad, -pad)
        host:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -pad, -pad)
        host:SetHeight(1)
        popup._list = addon.W.RowList:New(host, {
            rowHeight       = 14,
            hoverHighlight  = true,
            fitContent      = true,
            columns         = self:PopupColumns(false, popup),
            onHeightChanged = function(_, h) popup:SetHeight(h + pad * 2) end,
        })
        popup._listHost = host

        local closeOnClick = CreateFrame("Frame", nil, UIParent)
        closeOnClick:SetAllPoints(UIParent)
        closeOnClick:SetFrameStrata("DIALOG")
        closeOnClick:EnableMouse(true)
        closeOnClick:SetScript("OnMouseDown", function()
            popup:Hide(); closeOnClick:Hide()
            if CooldownsTab._groupPopup == popup then CooldownsTab._groupPopup = nil end
        end)
        popup._closeOnClick = closeOnClick
        self._popupShell = popup
    end
    popup:Hide()
    popup._gen = popup._gen + 1
    local closeOnClick = popup._closeOnClick
    popup:SetParent(UIParent)
    closeOnClick:SetParent(UIParent)
    closeOnClick:ClearAllPoints()
    closeOnClick:SetAllPoints(UIParent)
    closeOnClick:Show()
    popup:SetWidth(popupW)
    local rows = {}
    for _, e in ipairs(entries) do
        rows[#rows + 1] = { e = e, charKey = charKey, mail = mailEntry[e], group = row }
    end
    popup._list:SetColumns(self:PopupColumns(hasReagents, popup))
    popup._list:SetData(rows)
    popup:SetHeight(popup._listHost:GetHeight() + pad * 2)
    popup:ClearAllPoints()
    local sourceFrame = sourceWidget and (sourceWidget.frame or sourceWidget)
    if sourceFrame and addon.W then
        addon.W:AnchorPopup(popup, sourceFrame)
    else
        popup:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    popup._sourceRow = row
    local mainFrame = addon.MainWindow and addon.MainWindow.frame and addon.MainWindow.frame.frame
    local base = (mainFrame and mainFrame.GetFrameLevel and mainFrame:GetFrameLevel()) or 0
    popup:SetFrameLevel(math.min(base + 100, 9000))

    local function refreshRows()
        if popup:IsShown() then popup._list:Refresh() end
    end
    popup:SetScript("OnHide", function() closeOnClick:Hide() end)
    popup:SetScript("OnShow", function()
        refreshRows()
        C_Timer.After(0.1, refreshRows)
    end)

    popup:Show()
    self._groupPopup = popup
    if addon.MainWindow then addon.MainWindow:AddEscapeChild(popup) end
end

addon.GUI.SetAHRefresh("cooldowns", function()
    if CooldownsTab._rowList then CooldownsTab._rowList:Refresh() end
end)
