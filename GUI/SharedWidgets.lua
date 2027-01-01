local _, addon = ...
local Ace    = addon.lib
local AceGUI = LibStub("AceGUI-3.0")
local L      = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

addon.GUI = addon.GUI or {}
addon.UI  = addon.UI or {}
local UI = addon.UI

function UI.Brand(text)
    return "|c" .. (addon.BrandColor or "ffFF8000") .. tostring(text or "") .. "|r"
end

function UI.Count(t)
    local n = 0
    if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
    return n
end

function UI.ShortName(charKey)
    return (charKey and charKey:match("^([^%-]+)")) or charKey or "?"
end

UI.SCOPE_DEFAULT = "guild"

function UI.ScopeList(extra)
    local items = { guild = L["ViewGuild"], mine = L["ViewMine"] }
    local order = { "guild", "mine" }
    for _, mode in ipairs(extra or {}) do
        if mode.key and mode.label then
            items[mode.key] = mode.label
            order[#order + 1] = mode.key
        end
    end
    return items, order
end

function UI.OpenWhisper(target)
    if ChatEdit_GetActiveWindow then
        local box = ChatEdit_GetActiveWindow()
        if box then
            box:SetText("/w " .. target .. " ")
            box:SetFocus()
            box:SetCursorPosition(#box:GetText())
            return
        end
    end
    ChatFrame_OpenChat("/w " .. target .. " ", DEFAULT_CHAT_FRAME)
end

addon.ItemLink = addon.ItemLink or {}
local ItemLink = addon.ItemLink

function ItemLink.Click(link)
    if not link then return false end
    if IsModifiedClick and not (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")
            or IsModifiedClick("EXPANDITEM")) then
        return false
    end
    if HandleModifiedItemClick then
        return HandleModifiedItemClick(link) and true or false
    end
    if not IsShiftKeyDown or not IsShiftKeyDown() then return false end
    if ChatFrameUtil and ChatFrameUtil.InsertLink then
        return ChatFrameUtil.InsertLink(link) and true or false
    end
    if ChatEdit_InsertLink then
        return ChatEdit_InsertLink(link) and true or false
    end
    local box = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if box then box:Insert(link); return true end
    return false
end

function ItemLink.WantsCompare()
    if IsModifiedClick and IsModifiedClick("COMPAREITEMS") then return true end
    if GetCVarBool and GetCVarBool("alwaysCompareItems") then return true end
    return false
end

function ItemLink.SyncCompare(tip)
    if not tip then return false end
    if ItemLink.WantsCompare() then
        if GameTooltip_ShowCompareItem then
            ---@diagnostic disable-next-line: redundant-parameter
            GameTooltip_ShowCompareItem(tip)
            return true
        end
        return false
    end
    ---@diagnostic disable-next-line: redundant-parameter
    if GameTooltip_HideShoppingTooltips then GameTooltip_HideShoppingTooltips(tip) end
    return false
end

function ItemLink.RecipeTooltipSource(profId, recipeId)
    if not recipeId then return nil end

    local itemId, isRankBook = ItemLink.TeachingItem(profId, recipeId)
    if isRankBook then return nil end
    if itemId then return "item", itemId end

    local pdb = addon.GetProfessionDB and addon:GetProfessionDB()
    if pdb and pdb.GetSyntheticRecipeScroll then
        local rec = pdb:GetSyntheticRecipeScroll(recipeId)
        if rec then return "synthetic", rec end
    end
    return nil
end

function ItemLink.ScrollHeader(profId, recipeId, recipeName, profName)
    if not recipeName then return nil, nil end

    local pdb  = addon.GetProfessionDB and addon:GetProfessionDB()
    local rec  = (pdb and pdb.GetSyntheticRecipeScroll and recipeId)
                 and pdb:GetSyntheticRecipeScroll(recipeId) or nil
    local prefix = rec and rec.prefix
    if not prefix and pdb and pdb.GetRecipeScrollPrefix and profId then
        prefix = pdb:GetRecipeScrollPrefix(profId)
    end

    local title
    if prefix then
        title = prefix .. recipeName
    elseif profName and profName ~= "" then
        title = profName .. ": " .. recipeName
    else
        title = recipeName
    end

    local meta  = addon.GetRecipeMeta and profId and addon:GetRecipeMeta(profId, recipeId)
    local skill = meta and meta.requiredSkill
    local requires
    if skill and skill > 1 and profName and profName ~= "" then
        if addon.IsBorrowedValue and addon.IsBorrowedValue(recipeId, "requiredSkill") then
            requires = ("Requires %s (%d, %s)"):format(profName, skill, addon.UnconfirmedText())
        else
            requires = ("Requires %s (%d)"):format(profName, skill)
        end
    end

    local metRequirement = true
    if skill and skill > 1 then
        local charKey = addon.GetCharacterKey and addon:GetCharacterKey()
        local rank    = charKey and addon.GetRecipeSkillRank
                        and addon:GetRecipeSkillRank(charKey, profId, meta)
        if rank then metRequirement = rank >= skill end
    end

    return title, requires, rec and rec.useText or nil, metRequirement
end

local function hexForQuality(quality)
    local Item = addon.Item
    if not (Item and quality) then return nil end
    local _, _, _, hex = Item.GetQualityColor(quality)
    if type(hex) ~= "string" then return nil end
    hex = hex:gsub("^|c", ""):lower()
    if hex:match("^%x%x%x%x%x%x%x%x$") then return hex end
    return nil
end

local function linkHex(link)
    if type(link) ~= "string" then return nil end
    local hex = link:match("|c(ff%x%x%x%x%x%x)|H")
    if hex then return hex end
    local q = tonumber(link:match("|cnIQ(%d+):"))
    return q and hexForQuality(q) or nil
end

function ItemLink.QualityHex(itemLink, itemId)
    local hex = linkHex(itemLink)
    if hex then return hex end
    if type(itemId) ~= "number" then return nil end

    local idb = addon.GetItemDB and addon:GetItemDB()
    if idb and idb.GetLink then
        hex = linkHex(idb:GetLink(itemId))
        if hex then return hex end
    end

    local Item = addon.Item
    if Item then
        local _, _, quality = Item.GetInfo(itemId)
        if quality then return hexForQuality(quality) end
    end
    return nil
end

ItemLink.SOURCE_LABELS = {
    vendor    = "MissingSrcVendor",
    drop      = "MissingSrcDrop",
    quest     = "MissingSrcQuest",
    crafted   = "MissingSrcCrafted",
    container = "MissingSrcContainer",
    fishing   = "MissingSrcFishing",
    trainer   = "MissingSrcTrainer",
}
ItemLink.SOURCE_ORDER = { "vendor", "drop", "quest", "crafted", "container", "fishing", "trainer" }

function ItemLink.FormatVendorCost(cost)
    if type(cost) ~= "table" then return nil end
    local parts = {}
    for _, p in ipairs(cost) do
        if type(p) == "table" then
            if p.currencyID and p.amount then
                local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
                             and C_CurrencyInfo.GetCurrencyInfo(p.currencyID)
                local name = type(info) == "table" and info.name or nil
                parts[#parts + 1] = p.amount .. " " .. ((name and name ~= "") and name
                                    or ("currency " .. p.currencyID))
            elseif p.itemID and p.amount then
                local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(p.itemID)
                parts[#parts + 1] = p.amount .. " x " .. (name or ("item " .. p.itemID))
            elseif p.copper then
                parts[#parts + 1] = GetCoinTextureString and GetCoinTextureString(p.copper)
                                    or (p.copper .. "c")
            end
        end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " + ")
end

local function vendorCostLines(vendors, label)
    if type(vendors) ~= "table" then return nil end
    local myFaction = UnitFactionGroup and UnitFactionGroup("player") or nil
    local out
    for _, v in ipairs(vendors) do
        local cost = type(v) == "table" and ItemLink.FormatVendorCost(v.cost) or nil
        if cost and not (v.faction and myFaction and v.faction ~= myFaction) then
            out = out or {}
            out[#out + 1] = label .. ": " .. (v.name or ("#" .. tostring(v.id))) .. " (" .. cost .. ")"
        end
    end
    return out
end

function ItemLink.RecipeDetails(profId, recipeId)
    if not profId or not recipeId then return nil, nil, false end

    local difficulty
    local meta = addon.GetRecipeMeta and addon:GetRecipeMeta(profId, recipeId)
    if meta and (meta.difficulty or meta.requiredSkill) and addon.FormatSkillTiers then
        local tiers = addon.FormatSkillTiers(meta.difficulty, meta.requiredSkill, recipeId)
        if tiers and tiers ~= "-" then difficulty = tiers end
    end

    local sources
    local entry = addon.sourceDB and addon.sourceDB[profId] and addon.sourceDB[profId][recipeId]
    if entry then
        for _, kind in ipairs(ItemLink.SOURCE_ORDER) do
            local npcs = entry[kind]
            if npcs and next(npcs) ~= nil then
                local key   = ItemLink.SOURCE_LABELS[kind]
                local label = (key and L[key]) or kind
                sources = sources or {}
                local priced = kind == "vendor" and vendorCostLines(npcs, label) or nil
                if priced then
                    for _, line in ipairs(priced) do sources[#sources + 1] = line end
                else
                    sources[#sources + 1] = label
                end
            end
        end
    end

    local sourcesBorrowed = sources ~= nil and addon.IsBorrowedValue ~= nil
                            and addon.IsBorrowedValue(recipeId, "sources") ~= nil

    return difficulty, sources, sourcesBorrowed
end

function ItemLink.UnconfirmedRowSuffix(unconfirmed)
    if not unconfirmed then return "" end
    return " (" .. addon.UnconfirmedText() .. ")"
end

function ItemLink.AppendUnconfirmed(tooltip, unconfirmed)
    if not unconfirmed or not tooltip or not tooltip.AddLine then return false end
    tooltip:AddLine(L["UnconfirmedRecipe"], 1, 0.5, 0.25, true)
    return true
end

function ItemLink.UnlearnedBy(profId, recipeId)
    if not profId or not recipeId then return nil end
    local gdb = addon.GetGuildDb and addon:GetGuildDb()
    if not gdb or not gdb.skills then return nil end

    local rd       = gdb.recipes and gdb.recipes[profId] and gdb.recipes[profId][recipeId]
    local crafters = (rd and rd.crafters) or {}

    local out
    for charKey, profs in pairs(gdb.skills) do
        if profs[profId] and not crafters[charKey]
           and addon.IsMyCharacter and addon:IsMyCharacter(charKey) then
            local spec
            local specId = gdb.specializations and gdb.specializations[charKey]
                           and gdb.specializations[charKey][profId]
            if specId then spec = (addon.Spell.GetInfo(specId)) end
            out = out or {}
            out[#out + 1] = {
                name  = charKey:match("^(.-)%-") or charKey,
                skill = profs[profId].skillRank,
                spec  = spec,
            }
        end
    end
    if out then table.sort(out, function(a, b) return a.name < b.name end) end
    return out
end

local function BlockLine(tooltip, text, r, g, b)
    tooltip:AddLine(text, r, g, b, true)
end

function ItemLink.AppendRecipeDetails(tooltip, profId, recipeId)
    if not tooltip or not tooltip.AddLine then return false end

    local mode = Ace and Ace.db and Ace.db.profile and Ace.db.profile.tooltipRecipeDetails
    if mode == "never" then return false end

    if tooltip._togpmRecipeBlock then return false end

    local profile = Ace and Ace.db and Ace.db.profile
    local function enabled(key) return not (profile and profile[key] == false) end
    local difficulty, sources, sourcesBorrowed = ItemLink.RecipeDetails(profId, recipeId)
    if not enabled("tooltipRecipeDifficulty") then difficulty = nil end
    if not enabled("tooltipRecipeSources")    then sources    = nil end
    local unlearned = enabled("tooltipRecipeUnlearned") and ItemLink.UnlearnedBy(profId, recipeId) or nil
    if not difficulty and not sources and not unlearned then
        return false
    end
    tooltip._togpmRecipeBlock = recipeId

    local brand = addon.BrandColor or "ffFF8000"
    if not tooltip._togpmBranded then
        BlockLine(tooltip, "|n|c" .. brand .. "UPM|r")
        tooltip._togpmBranded = true
    end

    if difficulty then
        BlockLine(tooltip, L["TooltipDifficulty"])
        BlockLine(tooltip, "  " .. difficulty, 1, 1, 1)
    end

    if sources then
        if sourcesBorrowed then
            BlockLine(tooltip, L["TooltipSources"] .. " (" .. addon.UnconfirmedText() .. ")")
        else
            BlockLine(tooltip, L["TooltipSources"])
        end
        for _, label in ipairs(sources) do
            BlockLine(tooltip, "  " .. label, 1, 1, 1)
        end
    end

    if unlearned then
        BlockLine(tooltip, L["TooltipUnlearned"], 1, 0.13, 0.13)
        for _, c in ipairs(unlearned) do
            local detail = c.skill and L["TooltipSkill"]:format(c.skill) or nil
            if detail and c.spec then detail = detail .. ", " .. c.spec
            elseif c.spec         then detail = c.spec end
            BlockLine(tooltip, "  " .. c.name .. (detail and (" (" .. detail .. ")") or ""), 1, 1, 1)
        end
    end

    return true
end

function ItemLink.AppendVendorPrices(tooltip, itemId)
    if not tooltip or not tooltip.AddLine or type(itemId) ~= "number" then return false end

    local profile  = Ace and Ace.db and Ace.db.profile
    local showBuy  = not (profile and profile.tooltipVendorBuy  == false)
    local showSell = not (profile and profile.tooltipVendorSell == false)
    if not showBuy and not showSell then return false end

    if tooltip._togpmVendorBlock == itemId then return false end

    local money = addon.Price and addon.Price.Money
    if not money then return false end

    local buy  = showBuy and addon.Price.GetVendorBuy and addon.Price.GetVendorBuy(itemId) or nil
    local sell = showSell and addon.Price.GetVendorSell and addon.Price.GetVendorSell(itemId) or nil
    if type(sell) ~= "number" or sell <= 0 then sell = nil end
    if type(buy)  ~= "number" or buy  <= 0 then buy  = nil end
    local gameSell = tooltip._togpmGameSell
    if gameSell == itemId or gameSell == true then sell = nil end
    if not buy and not sell then return false end

    tooltip._togpmVendorBlock = itemId

    local brand = addon.BrandColor or "ffFF8000"
    if not tooltip._togpmBranded then
        BlockLine(tooltip, "|n|c" .. brand .. "UPM|r")
        tooltip._togpmBranded = true
    end

    if buy then
        BlockLine(tooltip, L["TooltipVendorBuyPrice"])
        BlockLine(tooltip, "  " .. money(buy), 1, 1, 1)
    end
    if sell then
        BlockLine(tooltip, L["TooltipVendorPrice"])
        BlockLine(tooltip, "  " .. money(sell), 1, 1, 1)
    end
    return true
end

function ItemLink.AppendRecipeBlocks(tooltip, profId, recipeId, craftedItemId)
    if not tooltip or not tooltip.AddLine or not recipeId then return end

    profId = profId or ItemLink.ProfessionForRecipe(recipeId)
    if not craftedItemId then
        local meta = addon.GetRecipeMeta and profId and addon:GetRecipeMeta(profId, recipeId)
        craftedItemId = meta and meta.craftedItemId
    end

    ItemLink.AppendIntegrations(tooltip, recipeId, craftedItemId)
    ItemLink.AppendRecipeDetails(tooltip, profId, recipeId)
end

function ItemLink.ProfessionForRecipe(recipeId)
    if not recipeId then return nil end
    if not addon._recipeProfIndex then
        local index = {}
        addon._recipeProfIndex = index
        for profId, recipes in pairs(addon.recipeDB or {}) do
            for spellId in pairs(recipes) do
                if index[spellId] == nil then index[spellId] = profId end
            end
        end
    end
    return addon._recipeProfIndex[recipeId]
end

function ItemLink.WithWrappedLines(tooltip, fn)
    if type(tooltip) ~= "table" or type(fn) ~= "function" then return false end

    local hadAddLine = rawget(tooltip, "AddLine")
    local hadSetText = rawget(tooltip, "SetText")
    local realAddLine = tooltip.AddLine
    local realSetText = tooltip.SetText

    if type(realAddLine) == "function" then
        tooltip.AddLine = function(self, text, r, g, b)
            ---@diagnostic disable-next-line: redundant-parameter
            return realAddLine(self, text, r, g, b, true)
        end
    end
    if type(realSetText) == "function" then
        tooltip.SetText = function(self, text, r, g, b, a)
            ---@diagnostic disable-next-line: redundant-parameter
            return realSetText(self, text, r, g, b, a, true)
        end
    end

    local ok = pcall(fn, tooltip)

    tooltip.AddLine = hadAddLine
    tooltip.SetText = hadSetText

    return ok
end

function ItemLink.AppendIntegrations(tooltip, spellId, craftedItemId)
    if not tooltip or not tooltip.AddLine then return end
    local brand = addon.BrandColor or "ffFF8000"

    if type(spellId) == "number" then
        local idb = addon.GetItemDB and addon:GetItemDB()
        if idb and idb.AttachExternalRecipeInfo then
            ItemLink.WithWrappedLines(tooltip, function(tt)
                idb:AttachExternalRecipeInfo(tt, spellId)
            end)
        end
    end

    do
        local idb = addon.GetItemDB and addon:GetItemDB()
        if idb and idb.ApplyExternalTooltipHooks then
            ItemLink.WithWrappedLines(tooltip, function(tt)
                idb:ApplyExternalTooltipHooks(tt, "OnTooltipSetSpell")
            end)
        end
    end

    if type(craftedItemId) ~= "number" then return end

    local tbi = _G["TOGBankClassic_TooltipBankerInfo"]
    if tbi and tbi.AppendTo then
        ItemLink.WithWrappedLines(tooltip, function(tt)
            tbi:AppendTo(tt, craftedItemId)
        end)

    elseif addon.Bank and addon.Bank.GetBanksWithItem then
        local banks = addon.Bank.GetBanksWithItem(craftedItemId)
        if banks and #banks > 0 then
            tooltip:AddLine(" ")
            tooltip:AddLine("TOGBankClassic", 1, 0.82, 0, true)
            tooltip:AddLine("Bankers:", 0.4, 0.8, 1, true)
            for _, bank in ipairs(banks) do
                tooltip:AddDoubleLine(bank.name, tostring(bank.count), 1, 1, 1, 1, 1, 1)
            end
        end
    end

    local idb = addon.GetItemDB and addon:GetItemDB()
    if not (idb and idb.GetExternalPrices and idb.GetLink) then return end

    local link = idb:GetLink(craftedItemId)
    if type(link) ~= "string" then return end

    local byProvider = idb:GetExternalPrices(link)
    if not byProvider then return end

    local providers = {}
    for name in pairs(byProvider) do providers[#providers + 1] = name end
    table.sort(providers)

    local money = _G.GetCoinTextureString
    for _, name in ipairs(providers) do
        tooltip:AddLine(" ")
        tooltip:AddLine("|c" .. brand .. name .. "|r", nil, nil, nil, true)
        for _, row in ipairs(byProvider[name]) do
            local shown = row.formatted
                or (money and row.value and money(row.value))
                or tostring(row.value)

            local label = tostring(row.label or "")
            if #label > 40 then
                tooltip:AddLine(label, 0.4, 0.8, 1, true)
                tooltip:AddLine("  " .. shown, 1, 1, 1, true)
            else
                tooltip:AddDoubleLine(label, shown, 0.4, 0.8, 1, 1, 1, 1)
            end
        end
    end
end

local hovered = nil
local modifierWatcher = nil

local function ensureModifierWatcher()
    if modifierWatcher then return modifierWatcher end
    modifierWatcher = CreateFrame("Frame")
    modifierWatcher:RegisterEvent("MODIFIER_STATE_CHANGED")
    modifierWatcher:SetScript("OnEvent", function()
        if not (hovered and hovered.tip and hovered.tip:IsShown()) then return end
        if hovered.rebuild then
            hovered.rebuild()
            return
        end
        ItemLink.SyncCompare(hovered.tip)
    end)
    return modifierWatcher
end

function ItemLink.BeginHover(tip, rebuild)
    if not tip then return end
    ensureModifierWatcher()
    hovered = { tip = tip, rebuild = rebuild }
    if not rebuild then ItemLink.SyncCompare(tip) end
end

function ItemLink.EndHover(tip)
    if tip and GameTooltip_HideShoppingTooltips then
        ---@diagnostic disable-next-line: redundant-parameter
        GameTooltip_HideShoppingTooltips(tip)
    end
    hovered = nil
end

function ItemLink._Hovered() return hovered end

function ItemLink.SetItem(tip, link, itemId)
    if not tip then return false end
    if link then
        tip:SetHyperlink(link)
    elseif itemId and tip.SetItemByID then
        tip:SetItemByID(itemId)
    elseif itemId then
        tip:SetHyperlink("item:" .. itemId)
    else
        return false
    end
    ItemLink.BeginHover(tip)
    return true
end

function ItemLink.TeachingItem(profId, recipeId)
    if not recipeId then return nil, false end

    local pdb = addon.GetProfessionDB and addon:GetProfessionDB()
    if pdb and pdb.GetRecipeItem then
        local itemId, isRankBook = pdb:GetRecipeItem(recipeId)
        if itemId then return itemId, isRankBook and true or false end
    end

    local meta = addon.GetRecipeMeta and profId and addon:GetRecipeMeta(profId, recipeId)
    if meta and meta.itemId and meta.itemId > 0 then return meta.itemId, false end

    return nil, false
end

local function _GetScrollStore()
    local db = addon.lib and addon.lib.db
    if not (db and db.char) then return nil end
    db.char.frames = db.char.frames or {}
    db.char.frames.scrollTabs = db.char.frames.scrollTabs or {}
    return db.char.frames.scrollTabs
end

local wheelLists = setmetatable({}, { __mode = "k" })

function addon.GUI.WheelRows()
    local p = addon.lib and addon.lib.db and addon.lib.db.profile
    local n = p and tonumber(p.listScrollRows) or 1
    return math.max(1, math.floor(n))
end

function addon.GUI.ScrollSpeed(rl)
    if rl and rl.SetWheelRows then
        wheelLists[rl] = true
        rl:SetWheelRows(addon.GUI.WheelRows())
    end
    return rl
end

function addon.GUI.ApplyScrollSpeed()
    local n = addon.GUI.WheelRows()
    for rl in pairs(wheelLists) do rl:SetWheelRows(n) end
end

function addon.GUI.ParkList(owner, field, group, build)
    local hostField = field .. "Host"
    local host = owner[hostField]
    if not host then
        host = CreateFrame("Frame", nil, UIParent)
        owner[hostField] = host
        owner[field] = addon.GUI.ScrollSpeed(build(host))
    end
    host:SetParent(group.content)
    host:ClearAllPoints()
    host:SetAllPoints(group.content)
    host:Show()
    if addon.W then addon.W:AttachRawFrames(group, host) end
    return owner[field]
end

addon.GUI.ListScroll = {}

function addon.GUI.ListScroll.Get(key)
    local store = _GetScrollStore()
    local rec = store and key and store[key]
    return (rec and rec.rowOffset) or 0
end

function addon.GUI.ListScroll.Set(key, offset)
    local store = _GetScrollStore()
    if not (store and key) then return end
    store[key] = store[key] or {}
    store[key].rowOffset = offset
end

function addon.GUI.PersistentChoice(scope, key, default)
    scope = scope or "char"
    local function bucket()
        local root = addon.lib and addon.lib.db
        return root and root[scope]
    end
    local function get()
        local d = bucket()
        local v = d and d[key]
        if v == nil then return default end
        return v
    end
    local function set(v)
        local d = bucket()
        if d then d[key] = v end
    end
    return get, set
end

local _ahRefresh = {}

function addon.GUI.SetAHRefresh(tabName, fn)
    _ahRefresh[tabName] = fn
end

local function refreshActiveTab()
    local mw = addon.MainWindow
    if not (mw and mw.frame) then return end
    local fn = _ahRefresh[mw.activeTab]
    if fn then fn() end
end
addon.RegisterCallback(addon.GUI, "AH_OPEN_STATE_CHANGED", refreshActiveTab)
addon.RegisterCallback(addon.GUI, "AH_SCAN_COMPLETE", refreshActiveTab)

function addon.GUI.AttachTooltip(widget, title, desc)
    if not (widget and addon.W) then return end
    addon.W:AttachWidgetTooltip(widget, title, desc, { owner = addon.Tooltip.Owner })
end

local TOOLBAR_H     = 44
local TOOLBAR_CTL_H = 24

local anchorReported = { loop = false, fail = false }
addon.GUI._anchorReported = anchorReported

local function describeFrame(f)
    local w = f and f.obj
    if w and w.type then return w.type end
    return (f and f.GetName and f:GetName()) or tostring(f)
end

local function reportAnchorLoop(parent, slot)
    if anchorReported.loop or not (parent and parent.content and slot and slot.frame) then return end
    local target = slot.frame
    local queued, queue, via = { [parent.content] = true }, { parent.content }, {}
    local head = 1
    while queue[head] and head <= 200 do
        local f = queue[head]
        head = head + 1
        if f == target then
            local path, cur = {}, f
            while cur do
                table.insert(path, 1, describeFrame(cur))
                cur = via[cur]
            end
            anchorReported.loop = true
            addon:Print("Toolbar anchor loop: " .. table.concat(path, " -> ")
                .. ". Please report this line.")
            return
        end
        if f.GetNumPoints then
            for i = 1, f:GetNumPoints() do
                local _, rel = f:GetPoint(i)
                if type(rel) == "table" and not queued[rel] then
                    queued[rel] = true
                    via[rel] = f
                    queue[#queue + 1] = rel
                end
            end
        end
    end
end

local function describePoints(label, f)
    local parts = {}
    for i = 1, f:GetNumPoints() do
        local point, rel, relPoint = f:GetPoint(i)
        parts[#parts + 1] = tostring(point) .. "->"
            .. (rel and describeFrame(rel) or "nil/screen") .. ":" .. tostring(relPoint)
    end
    return label .. " [" .. table.concat(parts, ", ") .. "] parent "
        .. describeFrame(f:GetParent())
end

local function reportAnchorFailure(parent, widget)
    if anchorReported.fail then return end
    anchorReported.fail = true
    local first = parent.children[1]
    addon:Print("Toolbar anchor error (no anchor set in AceGUI's layout): "
        .. describePoints(describeFrame(widget.frame), widget.frame) .. "; "
        .. describePoints("first " .. describeFrame(first.frame), first.frame) .. "; "
        .. describePoints("toolbar", parent.content) .. ". Please report this line.")
end

local function unplacedOnPurpose(parent, widget)
    if parent.LayoutFunc == AceGUI:GetLayout("Fill") then
        return parent.children[1] ~= widget
    end
    if parent.LayoutFunc ~= AceGUI:GetLayout("Flow") then return false end
    for _, child in ipairs(parent.children) do
        if child == widget then return false end
        if child.height == "fill" then return true end
    end
end

local function addToToolbar(parent, widget)
    reportAnchorLoop(parent, widget)
    parent:AddChild(widget)
    if not parent.LayoutPaused and widget.frame:GetNumPoints() == 0
        and not unplacedOnPurpose(parent, widget) then
        reportAnchorFailure(parent, widget)
    end
end

local function toolbarSlot(parent, width, height)
    local slot = AceGUI:Create("SimpleGroup")
    slot:SetLayout("Fill")
    slot:SetAutoAdjustHeight(false)
    slot:SetWidth(width)
    slot:SetHeight(height)
    addToToolbar(parent, slot)
    return slot
end

local function toolbarRecord(owner, key)
    owner._toolbar = owner._toolbar or {}
    local rec = owner._toolbar[key]
    if not rec then
        local holder = CreateFrame("Frame", nil, UIParent)
        holder:Hide()
        local label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", holder, "TOPLEFT", 4, -2)
        label:SetJustifyH("LEFT")
        rec = { holder = holder, label = label }
        owner._toolbar[key] = rec
    end
    return rec
end

local function parkInSlot(rec, slot)
    local holder = rec.holder
    holder:SetParent(slot.content)
    holder:ClearAllPoints()
    holder:SetAllPoints(slot.content)
    holder:Show()
    if addon.W then addon.W:AttachRawFrames(slot, holder) end
end

local function runHandler(fn, ...)
    if not fn then return end
    local ok, err = pcall(fn, ...)
    if not ok then
        local get = _G.geterrorhandler
        local handler = get and get()
        if handler then handler(err) end
    end
end

local function setSlotLabel(rec, text)
    if text and text ~= "" then
        rec.label:SetText(UI.Brand(text))
        rec.label:Show()
    else
        rec.label:SetText("")
        rec.label:Hide()
    end
end

function addon.GUI.ToolbarDropdown(owner, key, parent, opts)
    local W = addon.W
    local labelled = opts.label ~= nil and opts.label ~= ""
    local slot = toolbarSlot(parent, opts.width or 180,
        (labelled or opts.aligned) and TOOLBAR_H or TOOLBAR_CTL_H)
    if not W then return slot end
    local rec = toolbarRecord(owner, key)
    rec.opts = opts
    if not rec.box then
        rec.box = W:CreateDropdownBox(rec.holder, {
            height = 22,
            items  = function() return rec.menu() end,
        })
        rec.box:SetPoint("BOTTOMLEFT",  rec.holder, "BOTTOMLEFT",  0, 1)
        rec.box:SetPoint("BOTTOMRIGHT", rec.holder, "BOTTOMRIGHT", 0, 1)
        rec.menu = function()
            local o = rec.opts
            local out = {}
            for _, it in ipairs(o.items() or {}) do
                local v = it.value
                if o.multi and it.action then
                    out[#out + 1] = { text = it.text, keepOpen = false, onClick = function()
                        runHandler(rec.opts.onAction, v)
                        rec.Sync()
                    end }
                elseif o.multi then
                    out[#out + 1] = { text = it.text, keepOpen = true,
                        checked = function() return rec.opts.isChecked(v) end,
                        onClick = function()
                            local cur = rec.opts
                            runHandler(cur.onToggle, v, not cur.isChecked(v))
                            rec.Sync()
                        end }
                else
                    out[#out + 1] = { text = it.text, checked = (v == o.value), onClick = function()
                        local cur = rec.opts
                        if v == cur.value then return end
                        cur.value = v
                        rec.Sync()
                        runHandler(cur.onChange, v)
                    end }
                end
            end
            return out
        end
        rec.Sync = function()
            local o = rec.opts
            local text = o.text and o.text()
            if text == nil and not o.multi then
                for _, it in ipairs(o.items() or {}) do
                    if it.value == o.value then text = it.text break end
                end
            end
            rec.box.label:SetText(text or "")
        end
    end
    W:AttachTooltip(rec.box, opts.tipTitle, opts.tipBody, { owner = addon.Tooltip.Owner })
    setSlotLabel(rec, labelled and opts.label or nil)
    rec.Sync()
    parkInSlot(rec, slot)
    return slot, rec
end

function addon.GUI.MenuItems(labels, order)
    local out = {}
    for _, k in ipairs(order or {}) do
        if labels[k] ~= nil then out[#out + 1] = { value = k, text = labels[k] } end
    end
    return out
end

function addon.GUI.ToolbarSearch(parent, opts)
    local search = AceGUI:Create("LAGW-SearchBox")
    search:SetWidth(opts.width or 200)
    search:SetText(opts.text or "")
    if opts.placeholder then search:SetPlaceholder(opts.placeholder) end
    local timer
    search:SetCallback("OnTextChanged", function(_, _, text)
        if addon.MainWindow then addon.MainWindow._refreshDeferrals = 0 end
        if not opts.onChanged then return end
        if not opts.debounce then
            opts.onChanged(text)
            return
        end
        if timer then timer:Cancel() end
        timer = C_Timer.NewTimer(opts.debounce, function()
            timer = nil
            opts.onChanged(text)
        end)
    end)
    if opts.tipTitle then addon.GUI.AttachTooltip(search, opts.tipTitle, opts.tipBody) end
    if not opts.aligned then
        addToToolbar(parent, search)
        return search, search
    end
    local slot = AceGUI:Create("SimpleGroup")
    slot:SetLayout("List")
    slot:SetAutoAdjustHeight(false)
    slot:SetWidth(opts.width or 200)
    slot:SetHeight(TOOLBAR_H)
    local spacer = AceGUI:Create("SimpleGroup")
    spacer:SetAutoAdjustHeight(false)
    spacer:SetFullWidth(true)
    spacer:SetHeight(TOOLBAR_H - TOOLBAR_CTL_H)
    slot:AddChild(spacer)
    slot:AddChild(search)
    addToToolbar(parent, slot)
    return slot, search
end

function addon.GUI.ToolbarButton(parent, opts)
    local width = opts.width or 110
    local slot = AceGUI:Create("SimpleGroup")
    slot:SetLayout("List")
    slot:SetAutoAdjustHeight(false)
    slot:SetWidth(width)
    slot:SetHeight(TOOLBAR_H)
    local spacer = AceGUI:Create("SimpleGroup")
    spacer:SetAutoAdjustHeight(false)
    spacer:SetFullWidth(true)
    spacer:SetHeight(TOOLBAR_H - TOOLBAR_CTL_H)
    slot:AddChild(spacer)
    local btn = AceGUI:Create("Button")
    btn:SetText(opts.text or "")
    btn:SetWidth(width)
    btn:SetHeight(TOOLBAR_CTL_H)
    btn:SetCallback("OnClick", function() runHandler(opts.onClick) end)
    if opts.tipTitle then addon.GUI.AttachTooltip(btn, opts.tipTitle, opts.tipBody) end
    slot:AddChild(btn)
    addToToolbar(parent, slot)
    return slot, btn
end

function addon.GUI.ShareDialog(owner, key, opts)
    local win = owner[key]
    if not win then
        win = AceGUI:Create("Frame")
        win:SetTitle(opts.title)
        win:SetLayout("List")
        win:SetWidth(480)
        win:SetHeight(320)
        win:SetCallback("OnClose", function(w) w:Hide() end)
        local help = AceGUI:Create("Label")
        help:SetFullWidth(true)
        help:SetText(opts.help)
        win:AddChild(help)
        local eb = AceGUI:Create("MultiLineEditBox")
        eb:SetLabel(" ")
        eb:SetFullWidth(true)
        eb:SetNumLines(7)
        local btn = eb.button
        if btn then
            local oldText, oldWidth = btn:GetText(), btn:GetWidth()
            btn:SetText(L["ShoppingShareImport"])
            btn:SetWidth(math.max(oldWidth or 0, 90))
            if addon.W then
                addon.W:OnWidgetRelease(eb, "togpm:shareImportBtn", function(w)
                    w.button:SetText(oldText)
                    w.button:SetWidth(oldWidth)
                end)
            end
        end
        eb:SetCallback("OnEnterPressed", function(_, _, text) opts.onImport(text) end)
        win:AddChild(eb)
        win._eb = eb
        owner[key] = win
    end
    local text = opts.getText()
    win._eb:SetText(text or "")
    win:SetStatusText(text and opts.copyHint or opts.emptyHint)
    win:Show()
    win._eb:SetFocus()
    if text then win._eb:HighlightText() end
    return win
end

function addon.GUI.ToolbarCheckbox(owner, key, parent, opts)
    local W = addon.W
    local slot = toolbarSlot(parent, opts.width or 150, opts.aligned and TOOLBAR_H or TOOLBAR_CTL_H + 2)
    if not W then return slot end
    local rec = toolbarRecord(owner, key)
    rec.opts = opts
    if not rec.check then
        rec.check = W:CreateCheckbox(rec.holder, {
            size = 24,
            get  = function() return rec.opts.get() end,
            set  = function(on) rec.opts.set(on) end,
        })
        rec.check:SetPoint("BOTTOMLEFT", rec.holder, "BOTTOMLEFT", 0, 0)
    end
    rec.check.label:SetText(opts.label or "")
    W:AttachTooltip(rec.check, opts.tipTitle, opts.tipBody, { owner = addon.Tooltip.Owner })
    setSlotLabel(rec, nil)
    rec.check:Refresh()
    parkInSlot(rec, slot)
    return slot, rec
end

function addon.GUI.ToolbarReleasedOnly(owner, parent, onChange)
    if not addon.RecipeGate:HasReleaseData() then return nil end
    return addon.GUI.ToolbarCheckbox(owner, "releasedOnly", parent, {
        aligned  = true,
        width    = 150,
        label    = L["CurrentRelease"],
        get      = function() return addon.RecipeGate:ReleasedOnly() end,
        set      = function(on)
            addon.RecipeGate:SetReleasedOnly(on)
            onChange()
        end,
        tipTitle = L["CurrentRelease"],
        tipBody  = L["CurrentReleaseDesc"],
    })
end

function addon.GUI.ToolbarStepper(owner, key, parent, opts)
    local W = addon.W
    local slot = toolbarSlot(parent, opts.width or 120, TOOLBAR_H)
    if not W then return slot end
    local rec = toolbarRecord(owner, key)
    rec.opts = opts
    if not rec.stepper then
        rec.stepper = W:CreateStepper(rec.holder, {
            min = opts.min, max = opts.max, step = opts.step, value = opts.value,
            tipTitle = opts.tipTitle,
            onValueChanged = function(v) runHandler(rec.opts.onChange, v) end,
        })
        rec.stepper:SetPoint("BOTTOMLEFT", rec.holder, "BOTTOMLEFT", 4, 1)
    else
        rec.stepper:SetBounds(opts.min, opts.max)
    end
    if opts.tipBody then
        W:AttachTooltip(rec.stepper.edit, opts.tipTitle, opts.tipBody, { owner = addon.Tooltip.Owner })
    end
    setSlotLabel(rec, opts.label)
    parkInSlot(rec, slot)
    return slot, rec
end

function addon.GUI.MakeColumnHeader(opts)
    assert(opts and opts.parent and opts.label and opts.width,
           "MakeColumnHeader: missing required option (parent / label / width)")

    local lbl = AceGUI:Create("InteractiveLabel")
    lbl:SetText(UI.Brand(opts.label))
    lbl:SetWidth(opts.width)
    if lbl.label and lbl.label.SetWordWrap then
        lbl.label:SetWordWrap(false)
        if addon.W then
            addon.W:OnWidgetRelease(lbl, "togpm:headerNoWrap", function(w)
                if w.label then w.label:SetWordWrap(true) end
            end)
        end
    end
    if opts.justify then lbl:SetJustifyH(opts.justify) end

    if opts.tooltipTitle or opts.tooltipDesc then
        addon.GUI.AttachTooltip(lbl, opts.tooltipTitle, opts.tooltipDesc)
    end

    opts.parent:AddChild(lbl)
    return lbl
end

UI.AttachTooltip = addon.GUI.AttachTooltip

local _ = L
