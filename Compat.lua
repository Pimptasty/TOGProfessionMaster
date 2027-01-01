local _, addon = ...
local L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local build = select(4, GetBuildInfo())

addon.isVanilla = (build >= 11000 and build < 20000)
addon.isTBC     = (build >= 20000 and build < 30000)
addon.isWrath   = (build >= 30000 and build < 40000)
addon.isCata    = (build >= 40000 and build < 50000)
addon.isMoP     = (build >= 50000 and build < 60000)
addon.isRetail  = (build >= 100000)

if addon.isRetail then
    addon.SKILL_CAP = nil
else
    addon.SKILL_CAP =
        addon.isMoP     and 600 or
        addon.isCata    and 525 or
        addon.isWrath   and 450 or
        addon.isTBC     and 375 or
        300
end

function addon:GetRecipeSkillRank(charKey, profId, meta)
    local gdb = self:GetGuildDb()
    local rec = gdb and gdb.skills and gdb.skills[charKey] and gdb.skills[charKey][profId]
    if meta and meta.skillLine then
        if charKey == self:GetCharacterKey() then
            local T = C_TradeSkillUI
            local info = T and T.GetProfessionInfoBySkillLineID
                         and T.GetProfessionInfoBySkillLineID(meta.skillLine)
            if type(info) == "table" and (info.skillLevel or 0) > 0 then return info.skillLevel end
        end
        local line = rec and type(rec.lines) == "table" and rec.lines[meta.skillLine]
        local r = type(line) == "table" and line.skillRank or nil
        if r and r > 0 then return r end
        return nil
    end
    return rec and rec.skillRank or nil
end

addon.isClassic = addon.isVanilla

function addon:IsSoD()
    return (C_Engraving and C_Engraving.IsEngravingEnabled and C_Engraving.IsEngravingEnabled()) and true or false
end

if C_Container and C_Container.GetContainerItemInfo then
    function addon:GetContainerItemInfo(bag, slot)
        return C_Container.GetContainerItemInfo(bag, slot)
    end
    function addon:GetContainerNumSlots(bag)
        return C_Container.GetContainerNumSlots(bag)
    end
    function addon:GetContainerItemLink(bag, slot)
        return C_Container.GetContainerItemLink(bag, slot)
    end
    function addon:GetNumBagSlots()
        return NUM_BAG_SLOTS or 4
    end
else
    function addon:GetContainerItemInfo(bag, slot)
        ---@diagnostic disable-next-line: redundant-parameter
        local r = { GetContainerItemInfo(bag, slot) }
        local texture, count, locked, quality, readable = r[1], r[2], r[3], r[4], r[5]
        local lootable, link, filtered, noValue, itemId = r[6], r[7], r[8], r[9], r[10]
        if not texture then return nil end
        if not itemId and link then
            itemId = tonumber(link:match("item:(%d+)"))
        end
        return {
            iconFileID  = texture,
            stackCount  = count,
            isLocked    = locked,
            quality     = quality,
            isReadable  = readable,
            hasLoot     = lootable,
            hyperlink   = link,
            isFiltered  = filtered,
            hasNoValue  = noValue,
            itemID      = itemId,
        }
    end
    function addon:GetContainerNumSlots(bag)
        ---@diagnostic disable-next-line: redundant-parameter
        return GetContainerNumSlots(bag)
    end
    function addon:GetContainerItemLink(bag, slot)
        return GetContainerItemLink(bag, slot)
    end
    function addon:GetNumBagSlots()
        return NUM_BAG_SLOTS or 4
    end
end

function addon:ScanBagCounts()
    local counts = {}
    for bag = 0, self:GetNumBagSlots() do
        for slot = 1, self:GetContainerNumSlots(bag) do
            local info = self:GetContainerItemInfo(bag, slot)
            if info then
                local itemId = info.itemID or info.itemId
                if itemId then
                    counts[itemId] = (counts[itemId] or 0) + (info.stackCount or 1)
                end
            end
        end
    end
    return counts
end

local _IsAddOnLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded

function addon:IsAddOnLoaded(name)
    return _IsAddOnLoaded(name)
end

addon.Item = addon.Item or {}

local function itemAPI(namespaced, bare)
    return function(...)
        local fn = (C_Item and C_Item[namespaced]) or _G[bare]
        if not fn then return nil end
        return fn(...)
    end
end

addon.Item.GetInfo         = itemAPI("GetItemInfo",         "GetItemInfo")
addon.Item.GetInfoInstant  = itemAPI("GetItemInfoInstant",  "GetItemInfoInstant")
addon.Item.GetIcon         = itemAPI("GetItemIconByID",     "GetItemIcon")
addon.Item.GetCount        = itemAPI("GetItemCount",        "GetItemCount")
addon.Item.GetQualityColor = itemAPI("GetItemQualityColor", "GetItemQualityColor")
addon.Item.GetCooldown     = itemAPI("GetItemCooldown",     "GetItemCooldown")

addon.Spell = addon.Spell or {}

function addon.Spell.GetCooldown(spellId)
    local ns = C_Spell and C_Spell.GetSpellCooldown
    if ns then
        local info, duration, enabled, modRate = ns(spellId)
        if type(info) == "table" then
            local isSecret = _G.issecretvalue
            if isSecret and (isSecret(info.startTime) or isSecret(info.duration)) then
                return nil, nil, nil, nil, true
            end
            return info.startTime, info.duration, info.isEnabled, info.modRate
        end
        if info ~= nil then return info, duration, enabled, modRate end
    end
    local bare = _G.GetSpellCooldown
    if bare then return bare(spellId) end
    return nil
end

function addon.Spell.GetInfo(spellId)
    local ns = C_Spell and C_Spell.GetSpellInfo
    if ns then
        if not spellId then return nil end
        local info = ns(spellId)
        if type(info) ~= "table" then return nil end
        return info.name, nil, info.iconID, info.castTime, info.minRange, info.maxRange, info.spellID
    end
    local bare = _G.GetSpellInfo
    ---@diagnostic disable-next-line: redundant-parameter
    if bare then return bare(spellId) end
    return nil
end

function addon.Spell.GetTexture(spellId)
    local ns = C_Spell and C_Spell.GetSpellTexture
    if ns then
        if not spellId then return nil end
        return ns(spellId)
    end
    local bare = _G.GetSpellTexture
    if bare then return bare(spellId) end
    return nil
end

function addon.Spell.GetLink(spellId)
    local ns = C_Spell and C_Spell.GetSpellLink
    if ns then
        if not spellId then return nil end
        return ns(spellId)
    end
    local bare = _G.GetSpellLink
    if bare then return bare(spellId) end
    return nil
end

function addon:HasClassicTradeSkillAPI()
    return _G.GetTradeSkillLine ~= nil and _G.GetNumTradeSkills ~= nil
       and _G.GetTradeSkillInfo ~= nil
end

function addon:HasModernTradeSkillAPI()
    if self:HasClassicTradeSkillAPI() then return false end
    return C_TradeSkillUI ~= nil and C_TradeSkillUI.GetRecipeInfo ~= nil
end

function addon:GetModernOpenProfession()
    local T = C_TradeSkillUI
    if not T then return nil end
    local child = T.GetChildProfessionInfo and T.GetChildProfessionInfo()
    if child and child.professionID and child.professionID ~= 0
       and child.professionName and child.professionName ~= "" then
        return child
    end
    local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    if base and base.professionName and base.professionName ~= "" then return base end
    return nil
end

function addon:ModernRecipeListFiltered()
    local T = C_TradeSkillUI
    if not T then return false end
    local name = T.GetRecipeItemNameFilter and T.GetRecipeItemNameFilter()
    if type(name) == "string" and name ~= "" then return true end
    if T.GetShowLearned and not T.GetShowLearned() then return true end
    if T.GetOnlyShowMakeableRecipes and T.GetOnlyShowMakeableRecipes() then return true end
    if T.GetOnlyShowSkillUpRecipes and T.GetOnlyShowSkillUpRecipes() then return true end
    if T.GetOnlyShowFirstCraftRecipes and T.GetOnlyShowFirstCraftRecipes() then return true end
    if T.AreAnyInventorySlotsFiltered and T.AreAnyInventorySlotsFiltered() then return true end
    if T.AnyRecipeCategoriesFiltered and T.AnyRecipeCategoriesFiltered() then return true end
    local petJournal = _G.C_PetJournal
    local pj = petJournal and petJournal.GetNumPetSources
    if pj and T.IsAnyRecipeFromSource and T.IsRecipeSourceTypeFiltered then
        for i = 1, pj() or 0 do
            if T.IsAnyRecipeFromSource(i) and T.IsRecipeSourceTypeFiltered(i) then return true end
        end
    end
    return false
end

function addon:GetModernLearnedRecipeIDs()
    local T = C_TradeSkillUI
    local listFn = T and (T.GetAllRecipeIDs or T.GetFilteredRecipeIDs)
    local out = {}
    if not listFn then return out end
    if not T.GetAllRecipeIDs and self:ModernRecipeListFiltered() then return out end
    for _, id in ipairs(listFn() or {}) do
        local r = T.GetRecipeInfo(id)
        if r and r.learned and not r.isDummyRecipe and not r.isGatheringRecipe then
            out[#out + 1] = id
        end
    end
    return out
end

function addon.Spell.IsKnown(spellId, isPet)
    local sb = C_SpellBook and C_SpellBook.IsSpellInSpellBook
    local banks = Enum and Enum.SpellBookSpellBank
    if sb and banks then
        return sb(spellId, isPet and banks.Pet or banks.Player, false) and true or false
    end
    local bare = _G.IsSpellKnown
    if bare then return bare(spellId, isPet) and true or false end
    return false
end

function addon.GetProfessionSlots()
    local out = {}
    if not GetProfessions then return out end
    local n = select("#", GetProfessions())
    local slots = { GetProfessions() }
    for i = 1, n do
        if slots[i] then out[#out + 1] = slots[i] end
    end
    return out
end

local function otherGroup(active) return active == 1 and 2 or 1 end

local function tabSpec(SI, group)
    local bestName, bestId, bestPts = nil, nil, 0
    for i = 1, (GetNumTalentTabs(false, false) or 0) do
        local id, name, _, _, _, _, pts = SI.GetSpecializationInfo(i, false, false, nil, nil, group)
        pts = tonumber(pts) or 0
        if name and pts > bestPts then bestName, bestId, bestPts = name, id, pts end
    end
    return bestName, bestId
end

local function indexSpec(SI, group)
    local idx = SI.GetSpecialization(false, false, group)
    if not idx or idx <= 0 then return nil end
    if _G.IsInitialSpec and _G.IsInitialSpec(idx) then return nil end
    local id, name = SI.GetSpecializationInfo(idx, false, false)
    return name, id
end

local function traitSpec(configID)
    local T = C_Traits
    local info = configID and T.GetConfigInfo(configID)
    local treeID = info and info.treeIDs and info.treeIDs[1]
    if not treeID then return nil end
    local groups, ids = T.GetGroupDisplayInfoByTreeID(treeID) or {}, {}
    for _, g in ipairs(groups) do ids[#ids + 1] = g.groupID end
    if #ids == 0 then return nil end
    local spent = {}
    for _, c in ipairs(T.GetGroupCurrencyInfo(configID, ids) or {}) do
        local ci = c.currencyInfos and c.currencyInfos[1]
        if c.traitNodeGroupID and ci then spent[c.traitNodeGroupID] = tonumber(ci.spent) or 0 end
    end
    local bestName, bestId, bestPts = nil, nil, 0
    for _, g in ipairs(groups) do
        local pts = spent[g.groupID] or 0
        if g.displayName and pts > bestPts then bestName, bestId, bestPts = g.displayName, g.groupID, pts end
    end
    return bestName, bestId
end

local function activeGroupOf(SI, ...)
    local g = SI.GetActiveSpecGroup and tonumber(SI.GetActiveSpecGroup(...))
    if g == 1 or g == 2 then return g end
    return nil
end

local function withGroup(out, g)
    if out.a or out.o then out.g = g end
    return out
end

function addon.ReadPlayerTalentSpec()
    local SI = C_SpecializationInfo
    if not SI then return nil end
    if SI.IsInitialized and not SI.IsInitialized() then return nil end
    local out = {}

    if (addon.isMoP or addon.isRetail) and SI.GetSpecialization and SI.GetSpecializationInfo then
        local g = activeGroupOf(SI, false)
        local active = g or 1
        out.a, out.ai = indexSpec(SI, active)
        if addon.isMoP then
            if _G.GetNumSpecGroups and (_G.GetNumSpecGroups(false) or 1) > 1 then
                out.o, out.oi = indexSpec(SI, otherGroup(active))
            end
            return withGroup(out, g)
        end
        return out
    end

    if _G.GetNumTalentTabs and SI.GetSpecializationInfo then
        local g = activeGroupOf(SI, false, false)
        local active = g or 1
        out.a, out.ai = tabSpec(SI, active)
        if _G.GetNumTalentGroups and (_G.GetNumTalentGroups(false, false) or 1) > 1 then
            out.o, out.oi = tabSpec(SI, otherGroup(active))
        end
        return withGroup(out, g)
    end

    if C_Traits and C_Traits.GetConfigInfo and C_Traits.GetGroupDisplayInfoByTreeID
       and C_Traits.GetGroupCurrencyInfo and SI.GetCombatConfigIDForSpecGroup then
        local g = activeGroupOf(SI, false)
        local active = g or 1
        local activeConfig = C_ClassTalents and C_ClassTalents.GetActiveConfigID
                             and C_ClassTalents.GetActiveConfigID()
                             or SI.GetCombatConfigIDForSpecGroup(active)
        out.a, out.ai = traitSpec(activeConfig)
        if _G.GetNumSpecGroups and (_G.GetNumSpecGroups(false) or 1) > 1 then
            out.o, out.oi = traitSpec(SI.GetCombatConfigIDForSpecGroup(otherGroup(active)))
        end
        return withGroup(out, g)
    end

    return nil
end

addon.Tooltip = {}

function addon.Tooltip.Owner(frame)
    local _, y = frame:GetCenter()
    local anchor = (y and y > GetScreenHeight() / 2) and "ANCHOR_BOTTOMLEFT" or "ANCHOR_TOPLEFT"
    GameTooltip:SetOwner(frame, anchor)
end

addon.Tooltip.MAX_CRAFTERS_MIN     = 5
addon.Tooltip.MAX_CRAFTERS_MAX     = 25
addon.Tooltip.MAX_CRAFTERS_DEFAULT = 10

function addon.Tooltip.MaxCrafterNames()
    local T = addon.Tooltip
    local db = addon.lib and addon.lib.db
    local n = tonumber(db and db.profile and db.profile.tooltipMaxCrafters)
    if not n then return T.MAX_CRAFTERS_DEFAULT end
    n = math.floor(n + 0.5)
    if n < T.MAX_CRAFTERS_MIN then return T.MAX_CRAFTERS_MIN end
    if n > T.MAX_CRAFTERS_MAX then return T.MAX_CRAFTERS_MAX end
    return n
end

function addon.SearchFold(s)
    local W = addon.W
    if W and W.SearchFold then return W:SearchFold(s) end
    if s == nil then return "" end
    return tostring(s):lower()
end

addon.Bank = {}

local function altItemTotal(TOG, altName, alt, itemId)
    if TOG.GetAltItemTotal then
        return TOG:GetAltItemTotal(altName, itemId) or 0
    end
    local total = 0
    for _, entry in ipairs((alt and alt.items) or {}) do
        if entry.ID == itemId then
            total = total + (entry.Count or 0)
        end
    end
    return total
end

function addon.Bank.GetBanksWithItem(itemId)
    local TOG = _G["TOGBankClassic_Guild"]
    if not TOG then return {} end
    local banks = TOG:GetBanks()
    if not banks or #banks == 0 then return {} end
    local alts   = TOG.Info and TOG.Info.alts or {}
    local result = {}
    for _, bankName in ipairs(banks) do
        local altName = (TOG.NormalizeName and TOG:NormalizeName(bankName)) or bankName
        local total = altItemTotal(TOG, altName, alts[altName] or alts[bankName], itemId)
        if total > 0 then
            local state = TOG.GetAltStaleness and TOG:GetAltStaleness(altName) or nil
            table.insert(result, { name = bankName, count = total, state = state })
        end
    end
    table.sort(result, function(a, b) return a.name < b.name end)
    return result
end

local STATE_COLOR = {
    current = "ff00ff00", behind = "ffff0000", offered = "ffffff00",
    refused = "ffa0a0a0", v1 = "ffff0000", none = "ff808080",
}
local STATE_TEXT = {
    current = "Current", behind = "Behind", offered = "Update offered",
    refused = "Newer copy unreachable", v1 = "Old format", none = "No data",
}
local STATE_RANK = { behind = 1, v1 = 1, offered = 2, refused = 3, none = 4, current = 5 }

local function bankPalette()
    local B = _G["TOGBankClassic_UI_Browse"]
    return (B and B.STATE_COLOR) or STATE_COLOR, (B and B.STATE_TEXT) or STATE_TEXT
end

function addon.Bank.StateColor(state)
    local colors = bankPalette()
    return colors[state] or colors.none or STATE_COLOR.none
end

function addon.Bank.StateText(state)
    local _, texts = bankPalette()
    return texts[state] or STATE_TEXT[state] or tostring(state)
end

function addon.Bank.ItemState(itemId)
    if not itemId then return nil end
    local worst, worstRank
    for _, b in ipairs(addon.Bank.GetBanksWithItem(itemId)) do
        local rank = b.state and (STATE_RANK[b.state] or STATE_RANK.none)
        if rank and (not worstRank or rank < worstRank) then
            worst, worstRank = b.state, rank
        end
    end
    return worst
end

local BANK_LABEL = "|cFF88FF88[Bank]|r"
local DOT = "\226\128\162"

function addon.Bank.ButtonText(itemId, labelText)
    labelText = labelText or BANK_LABEL
    local state = addon.Bank.ItemState(itemId)
    if not state then return labelText end
    return "|c" .. addon.Bank.StateColor(state) .. DOT .. "|r " .. labelText
end

function addon.Bank.Decorate(btn, itemId, fontString, labelText)
    if not btn then return end
    local text = addon.Bank.ButtonText(itemId, labelText)
    if fontString then fontString:SetText(text) elseif btn.SetText then btn:SetText(text) end
    if not btn.frame then btn._bankItemId = itemId end
end

local function bankerStatusLines(itemId)
    if not itemId then return nil end
    local banks = addon.Bank.GetBanksWithItem(itemId)
    local any = false
    for _, b in ipairs(banks) do if b.state then any = true break end end
    if not any then return nil end
    local lines = {}
    for _, b in ipairs(banks) do
        local state = b.state or "none"
        local c = addon.Bank.StateColor(state)
        lines[#lines + 1] = {
            ("|c%s%s|r %s (%d)"):format(c, DOT, b.name, b.count),
            "|c" .. c .. addon.Bank.StateText(state) .. "|r",
        }
    end
    return lines
end

function addon.Bank.AddStatusLines(btn)
    local lines = bankerStatusLines(btn and btn._bankItemId)
    if not lines then return end
    GameTooltip:AddLine(" ")
    for _, l in ipairs(lines) do GameTooltip:AddDoubleLine(l[1], l[2]) end
end

function addon.Bank.StatusText(itemId)
    local lines = bankerStatusLines(itemId)
    if not lines then return nil end
    local out = {}
    for _, l in ipairs(lines) do out[#out + 1] = l[1] .. " - " .. l[2] end
    return table.concat(out, "\n")
end

function addon.Bank.GetStock(itemId)
    local total = 0
    for _, b in ipairs(addon.Bank.GetBanksWithItem(itemId)) do
        total = total + b.count
    end
    return total
end

function addon.Bank.IsBanker(charKey)
    if type(charKey) ~= "string" then return false end
    local TOG = _G["TOGBankClassic_Guild"]
    if not TOG or not TOG.IsBank then return false end
    return TOG:IsBank(charKey)
end

function addon.Bank.RequestAllowance(itemId, bankName, bankCount, totalStock)
    local TOG = _G["TOGBankClassic_Guild"]
    if TOG and TOG.RequestAllowance and TOG.GetNormalizedPlayer then
        local left, cap, open, pct = TOG:RequestAllowance(TOG:GetNormalizedPlayer(), bankName, itemId, bankCount)
        pct = pct or 100
        if pct >= 100 then return bankCount, 100, nil, bankCount end
        local why = TOG.RequestLimitText and TOG:RequestLimitText(left, cap, open, pct) or nil
        return left or 0, pct, why, bankCount
    end
    local opts = _G["TOGBankClassic_Options"]
    local pct  = (opts and opts.GetMaxRequestPercent and opts:GetMaxRequestPercent()) or 100
    return math.max(1, math.floor(totalStock * pct / 100)), pct, nil, totalStock
end

local ROW_ITEM, ROW_BANK, ROW_QTY = 1, 2, 3
local _bankDialog

local function bankLabel(b)
    return (b.name:match("^([^%-]+)") or b.name) .. " (" .. b.count .. ")"
end

local function buildBankDialog()
    local d
    d = addon.W:CreateFormDialog({
        name  = "TOGPMBankRequestDialog",
        title = L["BankDialogTitle"],
        hint  = " ",
        body  = " ",
        rows  = {
            { kind = "item", label = "",
              onEnter = function(button, link)
                  local IL = addon.ItemLink
                  if not IL then return end
                  addon.Tooltip.Owner(button)
                  IL.SetItem(GameTooltip, link)
                  GameTooltip:Show()
              end,
              onLeave = function()
                  local IL = addon.ItemLink
                  if IL then IL.EndHover(GameTooltip) end
                  GameTooltip:Hide()
              end,
              onClick = function(_, link)
                  local IL = addon.ItemLink
                  if IL then IL.Click(link) end
              end },
            { kind = "dropdown", label = L["BankDialogBanker"],
              items = function()
                  local out = {}
                  for _, b in ipairs(d.currentBanks or {}) do
                      out[#out + 1] = { text = bankLabel(b), value = b.name }
                  end
                  return out
              end,
              onChanged = function(value)
                  d.selectedBank = value
                  if d.applyLimit then d.applyLimit() end
              end },
            { label = L["BankDialogQty"], numeric = true, digitsOnly = true },
        },
        okText     = L["BankDialogSend"],
        cancelText = L["BankDialogCancel"],
        onAccept   = function() if d.send then d.send() end end,
    })
    d.itemRow  = d.fields[ROW_ITEM]
    d.bankBox  = d.fields[ROW_BANK]
    d.qtyBox   = d.fields[ROW_QTY]
    d.qtyBox:SetMaxLetters(5)
    d.sendBtn  = d.ok
    d.stockLbl = d.hint
    d.shopLbl  = d.body
    d:SetNote(ROW_QTY, " ")
    d.maxLbl   = d.notes[ROW_QTY]
    return d
end

local function upmTag()
    return "|c" .. (addon.BrandColor or "ffFF8000") .. "[UPM]|r "
end

function addon.Bank.ShowRequestDialog(itemId, itemName, itemLink, anchorBelow)
    local TOG = _G["TOGBankClassic_Guild"]
    if not (TOG and addon.W) then return end

    local banksWithItem = addon.Bank.GetBanksWithItem(itemId)
    if #banksWithItem == 0 then
        DEFAULT_CHAT_FRAME:AddMessage(upmTag() .. "No bankers currently have this item in stock.")
        return
    end
    if TOG.IsViewOnlyBank then
        local requestable = {}
        for _, b in ipairs(banksWithItem) do
            if not TOG:IsViewOnlyBank(b.name) then requestable[#requestable + 1] = b end
        end
        if #requestable == 0 then
            DEFAULT_CHAT_FRAME:AddMessage(
                upmTag() .. "Only view-only bankers hold this item, and they do not take requests.")
            return
        end
        banksWithItem = requestable
    end

    local totalStock = 0
    for _, b in ipairs(banksWithItem) do totalStock = totalStock + b.count end

    _bankDialog = _bankDialog or buildBankDialog()
    local d = _bankDialog
    d.currentItemId   = itemId
    d.currentItemName = itemName
    d.currentBanks    = banksWithItem
    d.selectedBank    = banksWithItem[1].name
    d.bankBox:SetValue(banksWithItem[1].name, bankLabel(banksWithItem[1]))

    local function applyLimit(keepQty)
        local bankCount = 0
        for _, b in ipairs(banksWithItem) do
            if b.name == d.selectedBank then bankCount = b.count end
        end
        local max, pct, why, base = addon.Bank.RequestAllowance(itemId, d.selectedBank, bankCount, totalStock)
        d.maxRequestable = max
        d.limitWhy       = why
        if not keepQty then d.qtyBox:SetText(tostring(math.min(1, max))) end
        if pct < 100 then
            d:SetHint(string.format("Bank stock: %d  |  Max requestable: %d (%d%%)", base, max, pct))
        else
            d:SetHint(string.format("Bank stock: %d", base))
        end
        d:SetNote(ROW_QTY, "/ max " .. max)
    end
    d.applyLimit = applyLimit

    d.currentItemLink = itemLink
    d.itemRow:SetItem(itemLink or ("|Hitem:%d|h[%s]|h"):format(itemId, itemName or addon:ItemDisplayName(itemId)),
        addon.Item.GetIcon(itemId))
    applyLimit()

    d.shopFields = TOG.ShopOrderFields and TOG:ShopOrderFields(itemId) or nil
    d:SetBody(d.shopFields and d.shopFields.prompt or nil)

    d.send = function()
        local reqTOG = _G["TOGBankClassic_Guild"]
        if not reqTOG then return end
        local qty = tonumber(d.qtyBox:GetText()) or 0
        applyLimit(true)
        if d.maxRequestable < 1 or qty > d.maxRequestable then
            DEFAULT_CHAT_FRAME:AddMessage(upmTag() .. "|cFFFF4444"
                .. (d.limitWhy or string.format("Maximum requestable quantity is %d.", d.maxRequestable)) .. "|r")
            return
        end
        if qty < 1 then
            DEFAULT_CHAT_FRAME:AddMessage(upmTag() .. "|cFFFF4444Quantity must be at least 1.|r")
            return
        end
        if not d.selectedBank or d.selectedBank == "" then
            DEFAULT_CHAT_FRAME:AddMessage(upmTag() .. "|cFFFF4444Please select a banker.|r")
            return
        end
        local reqName = d.currentItemName
            or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(d.currentItemId))
            or "Unknown"
        local request = {
            item      = reqName,
            itemID    = d.currentItemId,
            quantity  = qty,
            requester = reqTOG:GetNormalizedPlayer(),
            bank      = d.selectedBank,
            notes     = "",
        }
        for k, v in pairs(d.shopFields or {}) do
            if k ~= "prompt" then request[k] = v end
        end
        local ok, why = reqTOG:AddRequest(request)
        if ok then
            local dispBank = d.selectedBank:match("^([^%-]+)") or d.selectedBank
            DEFAULT_CHAT_FRAME:AddMessage(string.format(
                upmTag() .. "Bank request sent: %dx %s \226\134\146 %s", qty, reqName, dispBank))
            d:Hide()
        else
            DEFAULT_CHAT_FRAME:AddMessage(upmTag() .. "|cFFFF4444Request failed. "
                .. (why or "Check that TOGBankClassic is synced.") .. "|r")
        end
    end

    local mainWowFrame = addon.MainWindow
                      and addon.MainWindow.frame
                      and addon.MainWindow.frame.frame
    if type(anchorBelow) == "table" and anchorBelow.IsShown and anchorBelow:IsShown() then
        d:SetAnchor(anchorBelow, "TOPLEFT", "BOTTOMLEFT", 0, -4)
    elseif mainWowFrame and mainWowFrame:IsShown() then
        d:SetAnchor(mainWowFrame)
    else
        d:SetAnchor(nil)
        d:ClearAllPoints()
        d:SetPoint("CENTER")
    end

    d:Show()
    if addon.MainWindow then addon.MainWindow:AddEscapeChild(d) end
end

addon:DebugPrint(
    "Compat loaded. build:", build,
    "Vanilla:", tostring(addon.isVanilla),
    "TBC:",     tostring(addon.isTBC),
    "Wrath:",   tostring(addon.isWrath),
    "Cata:",    tostring(addon.isCata),
    "MoP:",     tostring(addon.isMoP),
    "Retail:",  tostring(addon.isRetail)
)
