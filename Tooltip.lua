local _, addon = ...
local Ace = addon.lib
local L   = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local function ItemIdFromLink(link)
    if not link then return nil end
    return tonumber(link:match("item:(%d+)"))
end

local function TooltipLink(tooltip)
    if tooltip.GetItem then
        local _, link = tooltip:GetItem()
        return link
    end
    local util = _G.TooltipUtil
    if util and util.GetDisplayedItem then
        ---@diagnostic disable-next-line: redundant-parameter
        local _, link = util.GetDisplayedItem(tooltip)
        return link
    end
    return nil
end

local function ItemIdFromTooltip(tooltip)
    local link = TooltipLink(tooltip)
    return link and ItemIdFromLink(link)
end

local function IsBOP(itemID)
    local _, _, _, _, _, _, _, _, _, _, _, _, _, bindType = addon.Item.GetInfo(itemID)
    return bindType == 1
end

local function RecipesForItem(itemID)
    if not addon._recipeItemIndex then
        local index = {}
        addon._recipeItemIndex = index
        local function add(itemId, profId, recipeId, crafted)
            if type(itemId) ~= "number" or itemId <= 0 then return end
            local list = index[itemId]
            if not list then list = {}; index[itemId] = list end
            list[#list + 1] = { profId = profId, recipeId = recipeId, crafted = crafted }
        end
        for profId, profRecipes in pairs(addon.recipeDB or {}) do
            for recipeId, meta in pairs(profRecipes) do
                add(meta.craftedItemId, profId, recipeId, true)
                local scrollId = addon.ItemLink and addon.ItemLink.TeachingItem
                                 and addon.ItemLink.TeachingItem(profId, recipeId)
                if scrollId ~= meta.craftedItemId then add(scrollId, profId, recipeId, false) end
            end
        end
        local function less(x, y)
            if type(x) == "number" and type(y) == "number" then return x < y end
            return tostring(x) < tostring(y)
        end
        for _, list in pairs(index) do
            table.sort(list, function(a, b)
                if a.profId ~= b.profId then return less(a.profId, b.profId) end
                return less(a.recipeId, b.recipeId)
            end)
        end
    end
    return addon._recipeItemIndex[itemID]
end
addon.Tooltip._RecipesForItem = RecipesForItem

local function ResolveRecipesForItem(itemID)
    local hits = {}
    for _, hit in ipairs(RecipesForItem(itemID) or {}) do
        if hit.crafted then hits[#hits + 1] = hit end
    end
    return hits
end

local function FindCrafters(itemID)
    local gdb = addon:GetGuildDb()
    if not gdb or not gdb.recipes then return nil end

    local GuildRoster = addon.Scanner and addon.Scanner.GuildRoster
    local roster     = {}
    local seen       = {}

    for _, hit in ipairs(ResolveRecipesForItem(itemID)) do
        local profId   = hit.profId
        local recipeId = hit.recipeId
        local profRow  = gdb.recipes[profId]
        local rd       = profRow and profRow[recipeId]
        if rd and rd.crafters then
            for charKey, tag in pairs(rd.crafters) do
                if not seen[charKey] and addon:IsVisibleCrafter(charKey, tag) then
                    seen[charKey] = true
                    local name      = addon:CharDisplayName(charKey) .. addon:CharGuildSuffix(charKey)
                    local skillData = gdb.skills and gdb.skills[charKey] and gdb.skills[charKey][profId]
                    local online    = GuildRoster and GuildRoster:IsOnline(charKey) or false
                    if not online and gdb.altGroups and gdb.altGroups[charKey] then
                        for _, altCk in ipairs(gdb.altGroups[charKey]) do
                            if altCk ~= charKey and GuildRoster and GuildRoster:IsOnline(altCk) then
                                online = true
                                break
                            end
                        end
                    end
                    roster[#roster + 1] = {
                        name       = name,
                        profession = addon.PROF_NAMES[profId] or tostring(profId),
                        skillLevel = skillData and skillData.skillRank or 0,
                        maxLevel   = skillData and skillData.skillMax  or 0,
                        online     = online,
                    }
                end
            end
        end
    end

    if #roster == 0 then return nil end

    table.sort(roster, function(a, b)
        if a.online ~= b.online then return a.online end
        return a.name < b.name
    end)
    return roster
end

local HEADER_COLOR  = "|c" .. (addon.BrandColor  or "ffFF8000")
local ONLINE_COLOR  = "|c" .. (addon.ColorOnline  or "ffffffff")
local OFFLINE_COLOR = "|c" .. (addon.ColorOffline or "ff888888")
local RESET_COLOR   = "|r"

local function AddIdsLine(tooltip, idParts, prefix)
    tooltip:AddLine(prefix .. HEADER_COLOR .. "[UPM]" .. RESET_COLOR
        .. " " .. HEADER_COLOR .. table.concat(idParts, "  ") .. RESET_COLOR,
        1, 1, 1, true)
    tooltip._togpmBranded = true
end

local function AppendCraftersAndIds(tooltip, itemID)
    local currentLink = TooltipLink(tooltip)
    if not currentLink or ItemIdFromLink(currentLink) ~= itemID then return end

    local profile      = Ace.db and Ace.db.profile
    local showCrafters = not (profile and profile.tooltipShowCrafters == false)
    local showIds      = (profile and profile.tooltipShowIds == true) or false
    if not showCrafters and not showIds then return end

    local crafters = nil
    if showCrafters and not IsBOP(itemID) then
        crafters = FindCrafters(itemID)
    end
    if crafters then
        local limit = addon.Tooltip.MaxCrafterNames()
        local parts = {}
        for i, c in ipairs(crafters) do
            if i > limit then break end
            local col = c.online and ONLINE_COLOR or OFFLINE_COLOR
            parts[#parts + 1] = col .. c.name .. RESET_COLOR
        end
        local text = table.concat(parts, ", ")
        if #crafters > limit then
            text = text .. " " .. HEADER_COLOR .. L["TooltipCraftersAndMore"] .. RESET_COLOR
        end
        tooltip:AddLine("|n" .. HEADER_COLOR .. "[UPM]" .. RESET_COLOR .. " " .. text, 1, 1, 1, true)
        tooltip._togpmBranded = true
    end

    if showIds then
        local idParts = { "itemId=" .. itemID }
        local diag = "recipe-not-found"
        local crafterCount = 0
        local hit = ResolveRecipesForItem(itemID)[1]
        if hit then
            local meta = addon.recipeDB[hit.profId][hit.recipeId]
            if meta.teaches then table.insert(idParts, "spellId=" .. meta.teaches) end
            local found = crafters or FindCrafters(itemID)
            crafterCount = found and #found or 0
            diag = (crafterCount > 0) and ("crafters=" .. crafterCount) or "recipe-no-crafters"
        end
        if not showCrafters then
            diag = "crafters-disabled"
        elseif crafterCount > 0 and not crafters and IsBOP(itemID) then
            diag = "bop-skipped (crafters=" .. crafterCount .. ")"
        end
        table.insert(idParts, diag)
        AddIdsLine(tooltip, idParts, crafters and "" or "|n")
    end
end

local function RecipeDetailsMode()
    local mode = Ace.db and Ace.db.profile and Ace.db.profile.tooltipRecipeDetails
    return mode or "auto"
end

local function ShouldRenderOnGameTooltip()
    local mode = RecipeDetailsMode()
    if mode == "never"  then return false end
    if mode == "always" then return true  end
    return not (addon.IsAddOnLoaded and addon:IsAddOnLoaded("RecipeMaster"))
end
addon.Tooltip._ShouldRenderOnGameTooltip = ShouldRenderOnGameTooltip

local function AppendRecipeDetailsForItem(tooltip, itemID)
    if not ShouldRenderOnGameTooltip() then return end

    local hits = RecipesForItem(itemID)
    if not hits then return end

    local currentLink = TooltipLink(tooltip)
    if not currentLink or ItemIdFromLink(currentLink) ~= itemID then return end

    local hit = hits[1]
    addon.ItemLink.AppendRecipeDetails(tooltip, hit.profId, hit.recipeId)
end

local function AppendCraftersNow(tooltip, itemID)
    AppendCraftersAndIds(tooltip, itemID)
    AppendRecipeDetailsForItem(tooltip, itemID)
    if addon.ItemLink and addon.ItemLink.AppendVendorPrices then
        addon.ItemLink.AppendVendorPrices(tooltip, itemID)
    end
end

local function AppendCrafters(tooltip, itemID)
    if tooltip._togpmAppended == itemID then return end
    if tooltip._togpmAppended ~= nil then
        tooltip._togpmRecipeBlock = nil
        tooltip._togpmVendorBlock = nil
        tooltip._togpmBranded     = nil
        if tooltip._togpmGameSell ~= itemID then tooltip._togpmGameSell = nil end
    end
    tooltip._togpmAppended = itemID
    AppendCraftersNow(tooltip, itemID)
end

addon.Tooltip.AppendCrafters = AppendCraftersAndIds

local function AppendBrandIdsLine(tooltip, itemID, spellID)
    if not (Ace.db and Ace.db.profile and Ace.db.profile.tooltipShowIds == true) then return end
    local idParts = {}
    if itemID  then table.insert(idParts, "itemId="  .. tostring(itemID))  end
    if spellID then table.insert(idParts, "spellId=" .. tostring(spellID)) end
    if #idParts == 0 then return end
    AddIdsLine(tooltip, idParts, "|n")
end
addon.Tooltip.AppendBrandIds = AppendBrandIdsLine

local function OnTooltipSetItem(tooltip)
    local itemID = ItemIdFromTooltip(tooltip)
    if itemID then AppendCrafters(tooltip, itemID) end
end

local function OnTooltipCleared(tooltip)
    tooltip._togpmAppended    = nil
    tooltip._togpmRecipeBlock = nil
    tooltip._togpmVendorBlock = nil
    tooltip._togpmGameSell    = nil
    tooltip._togpmBranded     = nil
end
addon.Tooltip._OnTooltipCleared = OnTooltipCleared

local function OnTooltipAddMoney(tooltip)
    tooltip._togpmGameSell = ItemIdFromTooltip(tooltip) or true
end
addon.Tooltip._OnTooltipAddMoney = OnTooltipAddMoney

local function DataHasSellPrice(data)
    local lineType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice
    if not lineType or type(data) ~= "table" or type(data.lines) ~= "table" then return false end
    for _, line in ipairs(data.lines) do
        if type(line) == "table" and line.type == lineType then return true end
    end
    return false
end
addon.Tooltip._DataHasSellPrice = DataHasSellPrice

local function OnItemPostCall(tooltip, data)
    addon:DebugPrint("Tooltip: modern PostCall fired, data.id =", tostring(data and data.id))
    local id = data and data.id
    if DataHasSellPrice(data) then
        tooltip._togpmGameSell = id or true
    elseif tooltip._togpmGameSell ~= id then
        tooltip._togpmGameSell = nil
    end
    if id then AppendCrafters(tooltip, id) end
end
addon.Tooltip._OnItemPostCall = OnItemPostCall

Ace:RegisterEvent("PLAYER_LOGIN", function()
    local hasModern = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
                  and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
    addon:DebugPrint("Tooltip: PLAYER_LOGIN hooking; modern path available =",
        tostring(hasModern),
        "TooltipDataProcessor =", tostring(TooltipDataProcessor),
        "Enum.TooltipDataType.Item =", tostring(Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item))

    if hasModern then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemPostCall)
        addon:DebugPrint("Tooltip: registered modern TooltipDataProcessor handler")
    end

    local frames = { GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2, ShoppingTooltip3 }
    local count = 0
    for _, tt in ipairs(frames) do
        if tt then
            if tt:HasScript("OnTooltipSetItem") then
                tt:HookScript("OnTooltipSetItem", OnTooltipSetItem)
                count = count + 1
            end
            if tt:HasScript("OnTooltipCleared") then
                tt:HookScript("OnTooltipCleared", OnTooltipCleared)
            end
            if tt:HasScript("OnTooltipAddMoney") then
                tt:HookScript("OnTooltipAddMoney", OnTooltipAddMoney)
            end
        end
    end
    addon:DebugPrint("Tooltip: registered legacy OnTooltipSetItem hook on", count, "tooltip frames")

    local function RegisterShowHookFallback()
        local fallbackFrames = { GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2, ShoppingTooltip3 }
        local fallbackCount = 0
        for _, tt in ipairs(fallbackFrames) do
            if tt and tt.Show then
                hooksecurefunc(tt, "Show", function(self)
                    if self._togpmReshowing then return end
                    local link = TooltipLink(self)
                    if not link then return end
                    local itemID = ItemIdFromLink(link)
                    if not itemID then return end
                    if self._togpmAppended == itemID then return end
                    addon:DebugPrint("Tooltip: fallback Show-hook fired for itemID =", itemID)
                    AppendCrafters(self, itemID)
                    self._togpmReshowing = true
                    self:Show()
                    self._togpmReshowing = nil
                end)
                fallbackCount = fallbackCount + 1
            end
        end
        addon:DebugPrint("Tooltip: registered Show-hook fallback on", fallbackCount, "tooltip frames (delayed)")
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(2, RegisterShowHookFallback)
    else
        RegisterShowHookFallback()
    end
end)
