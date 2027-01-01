local _, addon = ...
local AceGUI = LibStub("AceGUI-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local ProfitTab = {}
addon.AHProfitTab = ProfitTab

ProfitTab.WINDOW_SIZE = { minWidth = 920, minHeight = 540 }
ProfitTab._sortCol = ProfitTab._sortCol or "profit"
if ProfitTab._sortAsc == nil then ProfitTab._sortAsc = false end

local ROW_H  = 16
local ICON_W = 14

local COL = {
    icon       = ICON_W + 6,
    profession = 78,
    crafters   = 112,
    source     = 92,
    cost       = 112,
    sell       = 112,
    profit     = 112,
}

local BRAND = "|c" .. (addon.BrandColor or "ffFF8000")
local RESET = "|r"

local SELECT_ALL_KEY = "__togpm_select_all__"
local CLEAR_ALL_KEY  = "__togpm_clear_all__"

local SUBTABS = {
    { value = "live", text = L["ProfitSubtabLive"] },
    { value = "history", text = L["ProfitSubtabHistory"] },
}

ProfitTab._subTab = ProfitTab._subTab or "live"
ProfitTab._filters = ProfitTab._filters or {}

local function priceSources()
    local DB = addon.GetItemDB and addon:GetItemDB()
    if DB and type(DB.GetPriceSources) == "function" then
        local ok, list = pcall(DB.GetPriceSources, DB)
        if ok and type(list) == "table" then return list end
    end
    return {}
end

local function librarySourceOrder()
    local out = {}
    for _, src in ipairs(priceSources()) do out[#out + 1] = src.id end
    return out
end

local function enabledSourcesForMode(mode)
    local out = {}
    for _, src in ipairs(priceSources()) do
        if src.detected and src.enabled then
            local usable = mode ~= "history"
            if not usable then
                for _, stat in ipairs(src.statistics or {}) do
                    if stat == "historical" then usable = true break end
                end
            end
            if usable then out[src.id] = true end
        end
    end
    return out
end

local function countKeys(t) return addon.UI.Count(t) end

function ProfitTab:GetFilter(mode)
    mode = mode == "history" and "history" or "live"
    local f = self._filters[mode]
    if not f then
        f = {
            professions = nil,
            crafters = nil,
            search = "",
            positiveOnly = false,
            sources = nil,
        }
        self._filters[mode] = f
    end
    return f
end

function ProfitTab:SyncProfessionSelection(filter, options)
    local valid = {}
    for _, p in ipairs(options.professions or {}) do valid[p] = true end

    if filter.professions == nil and filter.profession ~= nil then
        if filter.profession and filter.profession ~= "all" and valid[filter.profession] then
            filter.professions = { [filter.profession] = true }
        else
            filter.professions = {}
        end
        filter.profession = nil
    end

    filter.professions = filter.professions or {}
    for p in pairs(filter.professions) do
        if not valid[p] then
            filter.professions[p] = nil
        end
    end

    if not filter._professionsInitialized then
        filter._professionsInitialized = true
        local any = false
        for _, p in ipairs(options.professions or {}) do
            if filter.professions[p] then
                any = true
                break
            end
        end
        if not any then
            local enchantingName = addon.PROF_NAMES and addon.PROF_NAMES[333]
            for _, p in ipairs(options.professions or {}) do
                if p ~= enchantingName then
                    filter.professions[p] = true
                end
            end
        end
    end
end

function ProfitTab:SyncCrafterSelection(filter, options)
    local valid = {}
    for _, c in ipairs(options.crafters or {}) do valid[c] = true end

    if filter.crafters == nil and filter.crafter ~= nil then
        if filter.crafter and filter.crafter ~= "all" and valid[filter.crafter] then
            filter.crafters = { [filter.crafter] = true }
        else
            filter.crafters = {}
        end
        filter.crafter = nil
    end

    filter.crafters = filter.crafters or {}
    for c in pairs(filter.crafters) do
        if not valid[c] then
            filter.crafters[c] = nil
        end
    end

    local any = false
    for _, c in ipairs(options.crafters or {}) do
        if filter.crafters[c] then
            any = true
            break
        end
    end

    if not any then
        for _, c in ipairs(options.crafters or {}) do
            filter.crafters[c] = true
        end
    end
end

function ProfitTab:BuildFilterOptions(rows)
    local profSet, crafterSet, sourceSet = {}, {}, {}
    for _, row in ipairs(rows or {}) do
        if row.profession and row.profession ~= "" then
            profSet[row.profession] = true
        end
        if row.craftersList then
            for _, short in ipairs(row.craftersList) do
                if short and short ~= "" then
                    crafterSet[short] = true
                end
            end
        end
        if row.source and row.source ~= "" then
            sourceSet[row.source] = true
        end
    end

    local profOrder, crafterOrder, sourceOrder = {}, {}, {}
    for p in pairs(profSet) do profOrder[#profOrder + 1] = p end
    for c in pairs(crafterSet) do crafterOrder[#crafterOrder + 1] = c end
    table.sort(profOrder)
    table.sort(crafterOrder)

    local enabled = enabledSourcesForMode(self._mode)
    for src in pairs(enabled) do sourceSet[src] = true end
    for _, src in ipairs(librarySourceOrder()) do
        if sourceSet[src] then sourceOrder[#sourceOrder + 1] = src end
    end
    for src in pairs(sourceSet) do
        local known = false
        for _, s in ipairs(sourceOrder) do
            if s == src then known = true break end
        end
        if not known then sourceOrder[#sourceOrder + 1] = src end
    end

    return {
        professions = profOrder,
        crafters = crafterOrder,
        sources = sourceOrder,
        enabledSources = enabled,
    }
end

function ProfitTab:SyncSourceSelection(filter, options)
    filter.sources = filter.sources or {}

    local FOLD = {
        ["togpm-ah"]            = "scan",
        ["auctionator-history"] = "auctionator",
        ["auctioneer-live"]     = "auctioneer",
        ["auctioneer-cached"]   = "auctioneer",
        ["auctioneer-app"]      = "auctioneer",
        ["tsm-live"]            = "tsm",
        ["tsm-history"]         = "tsm",
    }
    for old, new in pairs(FOLD) do
        local v = filter.sources[old]
        if v ~= nil then
            if v then
                filter.sources[new] = true
            elseif filter.sources[new] == nil then
                filter.sources[new] = false
            end
            filter.sources[old] = nil
        end
    end

    local enabled = options.enabledSources or {}
    for src, isEnabled in pairs(enabled) do
        if isEnabled and filter.sources[src] == nil then
            filter.sources[src] = true
        end
    end
    local any = false
    for _, src in ipairs(options.sources or {}) do
        if filter.sources[src] then
            any = true
            break
        end
    end
    if not any then
        for _, src in ipairs(options.sources or {}) do
            if enabled[src] then
                filter.sources[src] = true
            end
        end
        any = false
        for _, src in ipairs(options.sources or {}) do
            if filter.sources[src] then
                any = true
                break
            end
        end
        if not any then
            for _, src in ipairs(options.sources or {}) do
                filter.sources[src] = true
            end
        end
    end
end

function ProfitTab:ApplyFilters(rows)
    local filter = self:GetFilter(self._mode)
    local out = {}
    local search = addon.SearchFold(filter.search)
    for _, row in ipairs(rows or {}) do
        local ok = true
        if filter.professions then
            ok = filter.professions[row.profession] and true or false
        end
        if ok and filter.crafterFilter and filter.crafterFilter ~= "All" then
            local hit = false
            if row._crafterSet then
                if row._crafterSet[filter.crafterFilter] then
                    hit = true
                end
            end
            ok = hit
        end
        if ok and filter.positiveOnly then
            ok = (tonumber(row.profit) or 0) > 0
        end
        if ok and filter.sourceFilter and filter.sourceFilter ~= "All" then
            if row.source then
                ok = (filter.sourceFilter == row.source)
            else
                ok = false
            end
        end
        if ok and search ~= "" then
            local srcLabel
            if row.source and addon.Price and addon.Price.GetSourceLabel then
                srcLabel = addon.Price.GetSourceLabel(row.source)
            else
                srcLabel = row.source or "No price"
            end
            local hay = table.concat({
                tostring(row.recipe or ""),
                tostring(row.profession or ""),
                tostring(row.crafters or ""),
                tostring(srcLabel or ""),
            }, " ")
            ok = addon.SearchFold(hay):find(search, 1, true) ~= nil
        end
        if ok then
            out[#out + 1] = row
        end
    end
    return out
end

function ProfitTab:RedrawCurrentTable()
    if self._tableContainer then
        self:DrawTable(self._tableContainer, self._mode or "live")
    end
end

function ProfitTab:GoToCrafting(row)
    if not (row and row.recipeId) then return end
    local mw = addon.MainWindow
    local CT = addon.CraftingTab
    if not (mw and mw.tabs and CT and CT.RequestSelect) then return end

    local profile = addon.lib and addon.lib.db and addon.lib.db.profile
    if profile and profile.hideCraftingTab then
        addon:Print(L["ProfitCraftTabHidden"])
        return
    end

    CT:RequestSelect(row.profId, row.recipeId)
    mw:SelectTab("crafting")
end

function ProfitTab:SetCountText(text)
    local mw = addon.MainWindow
    if mw and mw.activeTab == "ahprofit" and mw.SetStatusSuffix then
        mw:SetStatusSuffix(text)
    end
end

function ProfitTab:RefreshRowsInPlace(resetToTop)
    if not self._baseRows then
        self:RedrawCurrentTable()
        return
    end

    self._rows = self:ApplyFilters(self._baseRows)
    self:SortRows(self._rows)
    if self._list then self._list:SetData(self._rows, not resetToTop) end

    self:SetCountText(BRAND .. ("Rows: %d"):format(#self._rows) .. RESET)
end

local function charShort(charKey) return addon.UI.ShortName(charKey) end

local function moneyText(copper)
    if not addon.Price or type(copper) ~= "number" then return "" end
    return addon.Price.Money(copper)
end

local function colorProfit(copper)
    if type(copper) ~= "number" then return "" end
    if copper >= 0 then
        return "|cff40c040+" .. moneyText(copper) .. RESET
    end
    return "|cffff4040-" .. moneyText(math.abs(copper)) .. RESET
end

local function knownByMyChars(rd)
    if not (rd and rd.crafters) then return nil end
    local out, seen = {}, {}
    for charKey in pairs(rd.crafters) do
        if addon:IsMyCharacter(charKey) then
            local short = charShort(charKey)
            if not seen[short] then
                seen[short] = true
                out[#out + 1] = short
            end
        end
    end
    if #out == 0 then return nil end
    table.sort(out)
    return out
end

local function itemIdFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

local function addCandidateItemId(out, seen, value)
    local id = tonumber(value)
    if id and id > 0 and not seen[id] then
        seen[id] = true
        out[#out + 1] = id
    end
end

ProfitTab._charShort            = charShort
ProfitTab._moneyText            = moneyText
ProfitTab._colorProfit          = colorProfit
ProfitTab._knownByMyChars       = knownByMyChars
ProfitTab._itemIdFromLink       = itemIdFromLink
ProfitTab._addCandidateItemId   = addCandidateItemId
ProfitTab._enabledSourcesForMode = enabledSourcesForMode
ProfitTab._countKeys            = countKeys

function ProfitTab:BuildRows(mode)
    local gdb = addon:GetGuildDb()
    if not (gdb and gdb.recipes and addon.recipeDB and addon.Price) then return {} end

    local rows = {}
    for profId, profRecipes in pairs(gdb.recipes) do
        local metaProf = addon.recipeDB[profId]
        if metaProf then
            for recipeId, rd in pairs(profRecipes) do
                local mine = knownByMyChars(rd)
                if mine then
                    local meta = metaProf[recipeId]
                    local candidateIds, seenIds = {}, {}
                    local craftedItemId = tonumber(meta and meta.craftedItemId)
                    local recipeItemId = tonumber(meta and meta.itemId)
                    local scannedItemId = itemIdFromLink(rd and rd.itemLink)

                    addCandidateItemId(candidateIds, seenIds, craftedItemId)
                    if scannedItemId and scannedItemId ~= recipeItemId then
                        addCandidateItemId(candidateIds, seenIds, scannedItemId)
                    end
                    if not craftedItemId then
                        addCandidateItemId(candidateIds, seenIds, recipeItemId)
                    end

                    local itemId = candidateIds[1]
                    if itemId then
                        local sell, sellSrc, sellAge
                        local resolvedItemId = itemId

                        for i = 1, #candidateIds do
                            local probeId = candidateIds[i]
                            local psell, psrc, page
                            if mode == "history" then
                                psell, psrc = addon.Price.GetSaleHistorical(probeId)
                                if not psell then
                                    psell, psrc, page = addon.Price.GetSaleLive(probeId)
                                end
                            else
                                psell, psrc, page = addon.Price.GetSaleLive(probeId)
                                if not psell then
                                    psell, psrc = addon.Price.GetSaleHistorical(probeId)
                                end
                            end
                            if psell then
                                sell, sellSrc, sellAge = psell, psrc, page
                                resolvedItemId = probeId
                                break
                            end
                        end

                        local totalCost, priced, count = addon.Price.CraftCost(profId, recipeId, 1)
                        local cost = (count > 0 and priced == count) and totalCost or nil
                        local profit = (type(sell) == "number" and type(cost) == "number") and (sell - cost) or nil
                        local _, itemLink = addon.Item.GetInfo(resolvedItemId)
                        local displayItemId = craftedItemId or resolvedItemId
                        local icon = (displayItemId and addon.Item.GetIcon(displayItemId))
                                  or (resolvedItemId and addon.Item.GetIcon(resolvedItemId))
                                  or addon.Spell.GetTexture(recipeId)
                        rows[#rows + 1] = {
                            itemId = resolvedItemId,
                            displayItemId = displayItemId,
                            recipeId = recipeId,
                            icon = icon,
                            itemLink = itemLink,
                            recipe = (meta and meta.name)
                                or (itemLink and itemLink:match("%[(.-)%]"))
                                or ("#" .. tostring(recipeId)),
                            profId = profId,
                            profession = addon.PROF_NAMES[profId] or tostring(profId),
                            craftersList = mine,
                            _crafterSet = (function()
                                local set = {}
                                for _, c in ipairs(mine) do set[c] = true end
                                return set
                            end)(),
                            crafters = table.concat(mine, ", "),
                            source = sellSrc,
                            age = sellAge,
                            cost = cost,
                            sell = sell,
                            profit = profit,
                        }
                    end
                end
            end
        end
    end

    return rows
end

function ProfitTab:BuildToolbar(parent, mode, options)
    local filter = self:GetFilter(mode)
    self:SyncProfessionSelection(filter, options)
    self:SyncCrafterSelection(filter, options)
    self:SyncSourceSelection(filter, options)

    local toolbar = AceGUI:Create("SimpleGroup")
    toolbar:SetLayout("Flow")
    toolbar:SetFullWidth(true)
    parent:AddChild(toolbar)

    local key = function(name) return name .. ":" .. tostring(mode) end

    local profItems = {
        { value = SELECT_ALL_KEY, text = "Select All", action = true },
        { value = CLEAR_ALL_KEY,  text = "Clear All",  action = true },
    }
    for _, p in ipairs(options.professions or {}) do
        profItems[#profItems + 1] = { value = p, text = p }
    end
    local function profOn(p) return (filter.professions and filter.professions[p]) and true or false end

    addon.GUI.ToolbarDropdown(self, key("prof"), toolbar, {
        label     = "Professions",
        width     = 170,
        multi     = true,
        items     = function() return profItems end,
        isChecked = profOn,
        onToggle  = function(p, checked)
            local sel = filter.professions or {}
            if checked then sel[p] = true else sel[p] = nil end
            filter.professions = sel
            self:RefreshRowsInPlace(true)
        end,
        onAction  = function(action)
            local sel = {}
            if action == SELECT_ALL_KEY then
                for _, p in ipairs(options.professions or {}) do sel[p] = true end
            end
            filter.professions = sel
            self:RefreshRowsInPlace(true)
        end,
        text      = function()
            local names = {}
            for _, p in ipairs(options.professions or {}) do
                if profOn(p) then names[#names + 1] = p end
            end
            return table.concat(names, ", ")
        end,
        tipTitle  = "Professions",
        tipBody   = "Filter recipes by profession. Tick multiple professions -- the menu stays open."
            .. " Use Select All / Clear All at the top.",
    })

    local crafterList = { ["All"] = "All Crafters" }
    local crafterOrder = { "All" }
    for _, c in ipairs(options.crafters or {}) do
        crafterList[c] = c
        crafterOrder[#crafterOrder + 1] = c
    end
    addon.GUI.ToolbarDropdown(self, key("crafter"), toolbar, {
        label    = "Crafters",
        width    = 170,
        items    = function() return addon.GUI.MenuItems(crafterList, crafterOrder) end,
        value    = filter.crafterFilter or "All",
        onChange = function(value)
            filter.crafterFilter = value
            self:RefreshRowsInPlace(true)
        end,
        tipTitle = "Crafters",
        tipBody  = "Pick a crafter to filter recipes.",
    })

    addon.GUI.ToolbarSearch(toolbar, {
        width     = 210,
        aligned   = true,
        text      = filter.search or "",
        onChanged = function(text)
            filter.search = text or ""
            self:RefreshRowsInPlace(true)
        end,
        tipTitle  = L["SearchPlaceholder"],
        tipBody   = L["CraftSearchDesc"],
    })

    addon.GUI.ToolbarCheckbox(self, key("positive"), toolbar, {
        aligned  = true,
        width    = 110,
        label    = "+ Profit only",
        get      = function() return filter.positiveOnly and true or false end,
        set      = function(val)
            filter.positiveOnly = val and true or false
            self:RedrawCurrentTable()
        end,
        tipTitle = "+ Profit only",
        tipBody  = "Show only rows where profit is greater than zero.",
    })

    local sourceList = { ["All"] = "All Sources" }
    local sourceOrder = { "All" }
    for _, src in ipairs(options.sources or {}) do
        sourceList[src] = (addon.Price and addon.Price.GetSourceLabel and addon.Price.GetSourceLabel(src)) or src
        sourceOrder[#sourceOrder + 1] = src
    end
    addon.GUI.ToolbarDropdown(self, key("source"), toolbar, {
        label    = "Sources",
        width    = 190,
        items    = function() return addon.GUI.MenuItems(sourceList, sourceOrder) end,
        value    = filter.sourceFilter or "All",
        onChange = function(value)
            filter.sourceFilter = value
            self:RefreshRowsInPlace(true)
        end,
        tipTitle = "Sources",
        tipBody  = "Pick a pricing source to filter recipes.",
    })
end

function ProfitTab:OnSortChanged(key, desc)
    self._sortCol = key or "profit"
    self._sortAsc = not desc
    if self._rows then
        self:SortRows(self._rows)
        if self._list then self._list:SetData(self._rows, true) end
    end
end

function ProfitTab:SortRows(rows)
    if type(rows) ~= "table" then return end

    local col = self._sortCol or "profit"
    local asc = self._sortAsc == true

    local function sortValue(row)
        if not row then return nil end
        if col == "recipe" then
            return (row.recipe or ""):lower(), row.recipe or ""
        elseif col == "profession" then
            return (row.profession or ""):lower(), row.profession or ""
        elseif col == "crafters" then
            return (row.crafters or ""):lower(), row.crafters or ""
        elseif col == "source" then
            local text
            if row.source and addon.Price and addon.Price.GetSourceLabel then
                text = addon.Price.GetSourceLabel(row.source) or ""
            else
                text = row.source or "No price"
            end
            return text:lower(), text
        elseif col == "cost" then
            return tonumber(row.cost) or 0, tostring(row.recipe or "")
        elseif col == "sell" then
            return tonumber(row.sell) or 0, tostring(row.recipe or "")
        end
        return tonumber(row.profit) or 0, tostring(row.recipe or "")
    end

    local sorted = {}
    for i = 1, #rows do
        local row = rows[i]
        if row then sorted[#sorted + 1] = row end
    end

    local function before(left, right)
        local lk, lt = sortValue(left)
        local rk, rt = sortValue(right)

        if lk == nil and rk == nil then return false end
        if lk == nil then return not asc end
        if rk == nil then return asc end

        if lk ~= rk then
            return asc and (lk < rk) or (lk > rk)
        end
        if lt ~= rt then
            return asc and (lt < rt) or (lt > rt)
        end
        return false
    end

    for i = 2, #sorted do
        local item = sorted[i]
        local j = i - 1
        while j >= 1 and before(item, sorted[j]) do
            sorted[j + 1] = sorted[j]
            j = j - 1
        end
        sorted[j + 1] = item
    end

    for i = 1, #sorted do
        rows[i] = sorted[i]
    end
    for i = #sorted + 1, #rows do
        rows[i] = nil
    end
end

local function rowIcon(row)
    return (row.displayItemId and addon.Item.GetIcon(row.displayItemId))
        or (row.itemId and addon.Item.GetIcon(row.itemId))
        or row.icon
        or (row.recipeId and addon.Spell.GetTexture(row.recipeId))
        or 134400
end

local function sourceText(source)
    if source and addon.Price and addon.Price.ColorizeSource then
        return addon.Price.ColorizeSource(source)
    end
    return source or "|cff888888No price|r"
end

function ProfitTab:ShowRowTooltip(row, owner)
    addon.Tooltip.Owner(owner)

    if row.itemLink then
        addon.ItemLink.SetItem(GameTooltip, row.itemLink)
    elseif row.displayItemId then
        GameTooltip:SetItemByID(row.displayItemId)
    elseif row.itemId then
        GameTooltip:SetItemByID(row.itemId)
    else
        GameTooltip:SetText(row.recipe, 1, 1, 1, 1, true)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Profit Planner:", 1, 0.82, 0, true)
    GameTooltip:AddLine("Profession: " .. row.profession, 0.9, 0.9, 0.9, true)
    GameTooltip:AddLine("Crafters: " .. row.crafters, 0.9, 0.9, 0.9, true)
    GameTooltip:AddLine("Price Source: " .. sourceText(row.source), 1, 1, 1, true)
    if row.source and row.age and row.age > 14 * 24 * 60 * 60 then
        GameTooltip:AddLine("Price is stale (>14 days old)", 1, 0.82, 0, true)
    end

    addon.ItemLink.AppendRecipeBlocks(GameTooltip, row.profId, row.recipeId, row.itemId)

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click to open in the Crafting tab", 0.4, 0.8, 1, true)
    GameTooltip:AddLine("Shift-click to link in chat", 0.6, 0.6, 0.6, true)

    GameTooltip:Show()
end

local function headerTip(text) return text .. " Click to sort." end

function ProfitTab:BuildList(host)
    return addon.W.RowList:New(host, {
        rowHeight      = ROW_H,
        hoverHighlight = true,
        externalSort   = true,
        onSortChanged  = function(key, desc) self:OnSortChanged(key, desc) end,
        onScroll       = function(_, offset) addon.GUI.ListScroll.Set(self._scrollKey, offset) end,
        columns = {
            { key = "_icon", width = COL.icon, iconSize = ICON_W, iconTexCoord = true,
              sortable = false, icon = rowIcon },
            { key = "recipe", header = "Recipe", headerTip = headerTip("Crafted item.") },
            { key = "profession", header = "Profession", width = COL.profession,
              headerTip = headerTip("Profession that crafts this recipe."),
              format = function(v) return "|cffaaaaaa" .. (v or "") .. RESET end },
            { key = "crafters", header = "Your Crafters", width = COL.crafters,
              headerTip = headerTip("Your characters that know this recipe."),
              format = function(v) return "|cffffffff" .. (v or "") .. RESET end },
            { key = "source", header = "Price Source", width = COL.source,
              headerTip = headerTip("Provider used for sale price."),
              format = function(v) return sourceText(v) end },
            { key = "cost", header = "Craft Cost", width = COL.cost, align = "RIGHT",
              headerTip = headerTip("Material cost for one craft."),
              format = function(v) return moneyText(v) end },
            { key = "sell", header = "Sell Price", width = COL.sell, align = "RIGHT",
              headerTip = headerTip("Current or historical sell price for one item."),
              format = function(v) return moneyText(v) end },
            { key = "profit", header = "Profit", width = COL.profit, align = "RIGHT",
              headerTip = headerTip("Sell minus craft cost."),
              format = function(v) return colorProfit(v) end },
        },
        onRowEnter = function(row, _, _, rowFrame) self:ShowRowTooltip(row, rowFrame) end,
        onRowLeave = function() GameTooltip:Hide() end,
        onRowClick = function(row, _, _, button)
            if button ~= "LeftButton" then return end
            if addon.ItemLink.Click(row.itemLink) then return end
            ProfitTab:GoToCrafting(row)
        end,
    })
end

function ProfitTab:DrawTable(container, mode)
    container:ReleaseChildren()
    container:SetLayout("Flow")
    self._tableContainer = container
    self._mode = mode

    local baseRows = self:BuildRows(mode)
    self._baseRows = baseRows
    local filterOptions = self:BuildFilterOptions(baseRows)
    self:BuildToolbar(container, mode, filterOptions)

    self:SetCountText(BRAND .. "Loading..." .. RESET)

    self._rows = self:ApplyFilters(baseRows)
    self:SortRows(self._rows)

    if addon.W then
        local group = AceGUI:Create("SimpleGroup")
        group:SetFullWidth(true)
        group:SetFullHeight(true)
        group:SetLayout("Fill")
        container:AddChild(group)
        addon.W:OnWidgetRelease(group, "togpm:profitList", function()
            GameTooltip:Hide()
            self._rows, self._baseRows = nil, nil
        end)

        local list = addon.GUI.ParkList(self, "_list", group, function(host)
            return self:BuildList(host)
        end)
        local key = (mode == "history") and "ahprofit_history" or "ahprofit_live"
        local saved = addon.GUI.ListScroll.Get(key)
        self._scrollKey = key
        list:SetSort(self._sortCol, not self._sortAsc)
        list:SetData(self._rows)
        list:SetScrollOffset(saved)
    end

    self:SetCountText(BRAND .. ("Rows: %d"):format(#self._rows) .. RESET)
end

function ProfitTab:Draw(container)
    container:SetLayout("Fill")

    local db = addon.lib and addon.lib.db and addon.lib.db.char
    local savedSubTab = db and db.profitSubTab or "live"
    self._subTab = savedSubTab

    local tabs = AceGUI:Create("TabGroup")
    tabs:SetFullWidth(true)
    tabs:SetFullHeight(true)
    tabs:SetLayout("Flow")
    tabs:SetTabs(SUBTABS)
    tabs:SetCallback("OnGroupSelected", function(widget, _, group)
        self._subTab = group
        if db then
            db.profitSubTab = group
        end
        widget:ReleaseChildren()
        self:DrawTable(widget, group == "history" and "history" or "live")
    end)

    container:AddChild(tabs)
    tabs:SelectTab(self._subTab)
end
