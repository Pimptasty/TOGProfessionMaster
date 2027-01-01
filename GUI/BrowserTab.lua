local _, addon = ...
local Ace    = addon.lib
local AceGUI = LibStub("AceGUI-3.0")
local L      = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local BrowserTab = {}
addon.BrowserTab = BrowserTab

local ROW_HEIGHT = 14

local function ResolveRecipeLink(entry)
    if not entry then return nil end
    if type(entry.itemLink)   == "string" and entry.itemLink:find("|Hitem:")   then return entry.itemLink   end
    if type(entry.recipeLink) == "string" and entry.recipeLink:find("|Hitem:") then return entry.recipeLink end
    if type(entry.craftedItemId) == "number" then
        local _, link = addon.Item.GetInfo(entry.craftedItemId)
        if link then return link end
    end
    local spellId = entry.spellId or entry.id
    if type(spellId) == "number" then
        local link = addon.Spell.GetLink(spellId)
        if link then return link end
    end
    if spellId then
        return "|cff71d5ff|Hspell:" .. spellId .. "|h[" .. (entry.name or ("#" .. spellId)) .. "]|h|r"
    end
    return nil
end

local function SetSpellTooltip(tooltip, spellId)
    if type(spellId) ~= "number" then return false end
    if tooltip.SetSpellByID then
        tooltip:SetSpellByID(spellId)
    else
        tooltip:SetHyperlink("spell:" .. spellId)
    end
    return true
end

BrowserTab._ResolveRecipeLink = ResolveRecipeLink
BrowserTab._SetSpellTooltip   = SetSpellTooltip

local function AppendBrandTooltipLines(entry)
    if not entry then return end
    if entry.effect and entry.effect ~= "" then
        GameTooltip:AddLine(entry.effect, 0.4, 1, 0.4, true)
    end
    local craftedId = entry.craftedItemId
    if type(craftedId) == "number" and addon.Tooltip.AppendCrafters then
        addon.Tooltip.AppendCrafters(GameTooltip, craftedId)
    end
    if addon.Tooltip.AppendBrandIds then
        local spellID = entry.spellId or entry.id
        addon.Tooltip.AppendBrandIds(GameTooltip, craftedId, spellID)
    end
    addon.ItemLink.AppendRecipeDetails(GameTooltip, entry.profId, entry.id)
    addon.ItemLink.AppendUnconfirmed(GameTooltip, entry.unconfirmed)
end
BrowserTab._AppendBrandTooltipLines = AppendBrandTooltipLines

local DP_W    = 268
local DP_PAD  = 6
local DP_GAP  = 4
local DP_ROW  = 14
local DP_ICON = 18

BrowserTab.MIN_ROW_WIDTH = 600

BrowserTab.WINDOW_SIZE = { minWidth = BrowserTab.MIN_ROW_WIDTH + 80, minHeight = 350 }

local function ResolveReagentItemId(r)
    if not r then return nil end
    if r.itemId and r.itemId > 0 then return r.itemId end
    if type(r.itemLink) == "string" then
        local id = tonumber(r.itemLink:match("item:(%d+)"))
        if id then r.itemId = id; return id end
    end
    if r.name then
        local id = addon.Item.GetInfoInstant(r.name)
        if id then r.itemId = id; return id end
    end
    return nil
end

local function ResolveReagentItemLink(r)
    if type(r.itemLink) == "string" and r.itemLink ~= "" then return r.itemLink end
    local id = ResolveReagentItemId(r)
    if id then
        local _, link = addon.Item.GetInfo(id)
        if link then r.itemLink = link; return link end
    end
    return nil
end

local _itemScraper
local function GetItemScraper()
    if not _itemScraper then
        _itemScraper = CreateFrame("GameTooltip", "TOGPMItemScraper", nil, "GameTooltipTemplate")
        _itemScraper:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    return _itemScraper
end

BrowserTab._selectedProfId    = 0
BrowserTab._selectedProfs     = nil
BrowserTab._selectedTiers     = nil
BrowserTab._searchText        = ""
BrowserTab._viewMode          = "guild"
BrowserTab._showAllRecipes    = false
BrowserTab._listSection       = nil
BrowserTab._container         = nil
BrowserTab._rowList           = nil
BrowserTab._recipes           = nil
BrowserTab._detailOuter       = nil
BrowserTab._selectedEntry     = nil
BrowserTab._slSection         = nil

local function GetGuildDb()
    return addon:GetGuildDb()
end

local function GetProfDropdownEntries()
    local entries = { { profId = 0, name = L["AllProfessions"] } }
    local crafting = {}
    for profId in pairs(addon.PROF_NAMES) do
        if addon.IsRecipeProfession(profId) and addon.IsProfessionAvailable(profId) then
            crafting[#crafting + 1] = profId
        end
    end
    table.sort(crafting, function(a, b)
        return (addon.PROF_NAMES[a] or "") < (addon.PROF_NAMES[b] or "")
    end)
    for _, profId in ipairs(crafting) do
        entries[#entries + 1] = { profId = profId, name = addon.PROF_NAMES[profId] }
    end
    return entries
end

local function CollectRecipesForView(_viewMode)
    local gdb = GetGuildDb()
    return gdb and gdb.recipes or {}
end

local function FilterList(full, searchText)
    local filter = addon.SearchFold(searchText)
    if filter == "" then return full end
    local terms = {}
    for t in filter:gmatch("%S+") do terms[#terms + 1] = t end
    if #terms == 0 then return full end
    local out = {}
    for _, row in ipairs(full) do
        local hay  = row.searchText or ""
        local keep = true
        for _, term in ipairs(terms) do
            if not hay:find(term, 1, true) then keep = false; break end
        end
        if keep then out[#out + 1] = row end
    end
    return out
end

local TIER_SELECT_ALL = "__tier_select_all__"
local TIER_CLEAR_ALL  = "__tier_clear_all__"
local SKILL_TIER_BANDS = {
    { key = "apprentice",  labelKey = "TierApprentice",  min = 1,   cap = 75  },
    { key = "journeyman",  labelKey = "TierJourneyman",  min = 76,  cap = 150 },
    { key = "expert",      labelKey = "TierExpert",      min = 151, cap = 225 },
    { key = "artisan",     labelKey = "TierArtisan",     min = 226, cap = 300 },
    { key = "master",      labelKey = "TierMaster",      min = 301, cap = 375 },
    { key = "grandmaster", labelKey = "TierGrandMaster", min = 376, cap = 450 },
    { key = "illustrious", labelKey = "TierIllustrious", min = 451, cap = 525 },
    { key = "zenmaster",   labelKey = "TierZenMaster",   min = 526, cap = 600 },
}

local function TierBandLabel(band)
    return ("%s (%d-%d)"):format(L[band.labelKey] or band.labelKey, band.min, band.cap)
end

local function TierFilterApplies()
    return not addon.isRetail
end

local function TierBandKey(reqSkill)
    if not reqSkill or reqSkill < 1 then return nil end
    for _, band in ipairs(SKILL_TIER_BANDS) do
        if reqSkill <= band.cap then return band.key end
    end
    return SKILL_TIER_BANDS[#SKILL_TIER_BANDS].key
end

local function FilterTiers(full, tiers)
    if not tiers then return full end
    local out = {}
    for _, row in ipairs(full) do
        if not row.reqSkill or tiers[TierBandKey(row.reqSkill)] then
            out[#out + 1] = row
        end
    end
    return out
end

local function listCacheKey(profId, viewMode, showAll)
    local pk
    if type(profId) == "table" then
        local ids = {}
        for k in pairs(profId) do ids[#ids + 1] = tostring(k) end
        table.sort(ids)
        pk = "{" .. table.concat(ids, ",") .. "}"
    else
        pk = tostring(profId)
    end
    return pk .. "|" .. tostring(viewMode or "guild") .. "|" .. (showAll and "1" or "0")
end

local _NIL_TAG = {}
local function crafterOrder(a, b)
    if a.online ~= b.online then return a.online end
    return a.name < b.name
end
local function nameOrder(a, b) return a.name < b.name end

local function BuildFullList(profId, viewMode, opts)
    if profId == nil or (type(profId) == "table" and next(profId) == nil) then return {} end
    local gdb = GetGuildDb()
    if not gdb then return {} end
    local recipes = CollectRecipesForView(viewMode)

    local myKey   = addon:GetCharacterKey()
    local showAll = opts and opts.showAll or false
    local list    = {}
    local _yieldN = 0

    local _mineMemo, _scopeMemo, _visMemo = {}, {}, {}
    local function craftIsMine(ck)
        local v = _mineMemo[ck]
        if v == nil then v = addon:IsMyCharacter(ck) and true or false; _mineMemo[ck] = v end
        return v
    end
    local function craftInScope(ck)
        local v = _scopeMemo[ck]
        if v == nil then v = addon:IsInCurrentGuildScope(ck) and true or false; _scopeMemo[ck] = v end
        return v
    end
    local function craftIsVisible(ck, tag)
        local byTag = _visMemo[tag == nil and _NIL_TAG or tag]
        if not byTag then byTag = {}; _visMemo[tag == nil and _NIL_TAG or tag] = byTag end
        local v = byTag[ck]
        if v == nil then v = addon:IsVisibleCrafter(ck, tag) and true or false; byTag[ck] = v end
        return v
    end

    local _shownName, _shownOnline, _shownKey, _shownSearch = {}, {}, {}, {}
    local GuildRoster = addon.Scanner and addon.Scanner.GuildRoster
    local function crafterDisplay(ck)
        local displayName = _shownName[ck]
        if displayName ~= nil then return displayName, _shownOnline[ck], _shownKey[ck], _shownSearch[ck] end
        local shortName = ck:match("^(.-)%-") or ck
        local online    = GuildRoster and GuildRoster:IsOnline(ck) or false
        local whisperKey = ck
        displayName = addon:CharDisplayName(ck)
        if not online and gdb.altGroups and gdb.altGroups[ck] then
            for _, altCk in ipairs(gdb.altGroups[ck]) do
                if altCk ~= ck and GuildRoster and GuildRoster:IsOnline(altCk) then
                    displayName = addon:CharDisplayName(altCk) .. " (" .. shortName .. ")"
                    online = true
                    whisperKey = altCk
                    break
                end
            end
        end
        local tag = addon:GetCharGuildAbbrev(ck)
        local search = tag and (displayName .. " <" .. tag .. ">") or displayName
        displayName = displayName .. addon.GuildTagSuffix(tag)
        _shownName[ck], _shownOnline[ck], _shownKey[ck], _shownSearch[ck] = displayName, online, whisperKey, search
        return displayName, online, whisperKey, search
    end

    local function passesClientGate(thisProfId, recipeId)
        local meta = addon.recipeDB and addon.recipeDB[thisProfId]
                                    and addon.recipeDB[thisProfId][recipeId]
        return (addon.RecipeGate:IsValidOnClient(thisProfId, recipeId, meta))
    end

    local function buildCrafterList(profRecipeData, thisViewMode)
        if not profRecipeData or not profRecipeData.crafters then return nil end
        local crafterObjs = {}
        local youSelf, youAlts = nil, {}
        for ck, tag in pairs(profRecipeData.crafters) do
            if craftIsMine(ck)
               and (thisViewMode == "mine" or craftInScope(ck)) then
                if ck == myKey then
                    youSelf = { name = L["You"], online = true, isYou = true,
                                search = L["You"] .. " " .. (ck:match("^(.-)%-") or ck) }
                else
                    local altShort = ck:match("^(.-)%-") or ck
                    table.insert(youAlts, {
                        name   = L["You"] .. " (" .. altShort .. ")",
                        online = true,
                        isYou  = true,
                    })
                end
            elseif thisViewMode ~= "mine" and craftIsVisible(ck, tag) then
                local displayName, online, whisperKey, search = crafterDisplay(ck)
                crafterObjs[#crafterObjs + 1] = { name = displayName, online = online, charKey = whisperKey,
                                                  search = search }
            end
        end
        table.sort(crafterObjs, crafterOrder)
        table.sort(youAlts, nameOrder)
        for i = #youAlts, 1, -1 do
            table.insert(crafterObjs, 1, youAlts[i])
        end
        if youSelf then
            table.insert(crafterObjs, 1, youSelf)
        end
        return crafterObjs
    end

    local function processProf(thisProfId, profRecipes)
        local profName   = addon.PROF_NAMES[thisProfId] or ""
        local profIconId = addon.ProfessionIcons and addon.ProfessionIcons[thisProfId]
                        or (addon.ProfessionIconFallback or 134400)
        local profMetaDB = addon.recipeDB and addon.recipeDB[thisProfId]

        local recipeIdSet = {}
        if showAll or viewMode == "missing" then
            if profMetaDB then
                for rId in pairs(profMetaDB) do recipeIdSet[rId] = true end
            end
        end
        if profRecipes then
            for rId in pairs(profRecipes) do recipeIdSet[rId] = true end
        end

        for recipeId in pairs(recipeIdSet) do
            _yieldN = _yieldN + 1
            if _yieldN % 25 == 0 then addon.Warmer:Yield() end
            local rd = profRecipes and profRecipes[recipeId]

            if profMetaDB and profMetaDB[recipeId]
               and passesClientGate(thisProfId, recipeId) then
                local name          = addon:GetRecipeName(thisProfId, recipeId)
                local craftedItemId = addon:GetRecipeCraftedItemId(thisProfId, recipeId)
                local effect = addon:GetCraftedItemStatText(craftedItemId)
                if not effect or effect == "" then effect = profMetaDB[recipeId].effect end

                local crafters = rd and buildCrafterList(rd, viewMode) or {}
                local hasAny   = (#crafters > 0)

                local viewKeep
                if viewMode == "mine" then
                    viewKeep = false
                    if rd and rd.crafters then
                        for ck in pairs(rd.crafters) do
                            if craftIsMine(ck) then viewKeep = true; break end
                        end
                    end
                elseif viewMode == "missing" then
                    viewKeep = (not hasAny)
                else
                    viewKeep = showAll or hasAny
                end

                if viewKeep then
                    local parts = { (name or ""):lower() }
                    if effect and effect ~= "" then parts[#parts + 1] = effect:lower() end
                    local tt = craftedItemId and addon:GetItemTooltipSearchText(craftedItemId)
                    if tt then parts[#parts + 1] = tt end
                    for _, c in ipairs(crafters) do
                        local s = c.search or c.name
                        if s then parts[#parts + 1] = s:lower() end
                    end
                    local hay = addon.SearchFold(table.concat(parts, " "))
                    local itemLink = craftedItemId and select(2, addon.Item.GetInfo(craftedItemId))
                    local meta      = profMetaDB[recipeId]
                    local reqSkill  = addon.RecipeLearnSkill(meta)
                    table.insert(list, {
                        id            = recipeId,
                        profId        = thisProfId,
                        spellId       = recipeId,
                        isSpell       = true,
                        name          = name,
                        reqSkill      = reqSkill,
                        effect        = effect,
                        profName      = profName,
                        profIconId    = profIconId,
                        icon          = addon:GetRecipeIcon(thisProfId, recipeId),
                        craftedItemId = craftedItemId,
                        itemLink      = itemLink,
                        reagents      = addon:GetRecipeReagents(thisProfId, recipeId),
                        crafters      = crafters,
                        greyed        = (not hasAny),
                        unconfirmed   = addon.RecipeGate:IsUnconfirmed(recipeId) or nil,
                        searchText    = hay,
                    })
                end
            end
        end
    end

    if type(profId) == "table" then
        for pid in pairs(profId) do
            processProf(pid, recipes[pid])
        end
    elseif profId == 0 then
        local profIds = {}
        for pid in pairs(recipes) do profIds[pid] = true end
        if (showAll or viewMode == "missing") and addon.recipeDB then
            for pid in pairs(addon.recipeDB) do profIds[pid] = true end
        end
        for pid in pairs(profIds) do
            processProf(pid, recipes[pid])
        end
    else
        processProf(profId, recipes[profId])
    end

    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

BrowserTab._BuildFullList          = BuildFullList
BrowserTab._FilterList             = FilterList
BrowserTab._FilterTiers            = FilterTiers
BrowserTab._TierBandKey            = TierBandKey
BrowserTab._TierBandLabel          = TierBandLabel
BrowserTab._listCacheKey           = listCacheKey
BrowserTab._CollectRecipesForView  = CollectRecipesForView
BrowserTab._GetProfDropdownEntries = GetProfDropdownEntries
BrowserTab._ResolveReagentItemId   = ResolveReagentItemId
BrowserTab._ResolveReagentItemLink = ResolveReagentItemLink
BrowserTab._SKILL_TIER_BANDS       = SKILL_TIER_BANDS

local function RefitOnScale(_, _, tab) tab:RefitShoppingList() end

function BrowserTab:AddTierFilter(toolbar)
    local spTier = AceGUI:Create("Label"); spTier:SetWidth(8); toolbar:AddChild(spTier)

    local _, clientMaxSkill = addon.RecipeGate:Client()

    if not self._tiersHydrated then
        self._tiersHydrated = true
        local getTiers = addon.GUI.PersistentChoice("profile", "browserTierFilter")
        local saved = getTiers()
        if saved and saved.__none then
            self._selectedTiers = {}
        elseif saved and next(saved) then
            local restored = {}
            for k, v in pairs(saved) do if v then restored[k] = true end end
            self._selectedTiers = next(restored) and restored or nil
        end
    end

    local availBands = {}
    for _, band in ipairs(SKILL_TIER_BANDS) do
        if band.cap <= clientMaxSkill then availBands[#availBands + 1] = band end
    end

    local tierItems = {}
    for _, band in ipairs(availBands) do
        tierItems[#tierItems + 1] = { value = band.key, text = TierBandLabel(band) }
    end
    tierItems[#tierItems + 1] = { value = TIER_SELECT_ALL, text = L["FilterSelectAll"], action = true }
    tierItems[#tierItems + 1] = { value = TIER_CLEAR_ALL,  text = L["FilterClearAll"],  action = true }

    local function tierOn(key)
        return (self._selectedTiers == nil) or (self._selectedTiers[key] == true)
    end
    local function tierChanged()
        self:PersistTierFilter()
        self:RefreshList()
    end

    addon.GUI.ToolbarDropdown(self, "tier", toolbar, {
        label     = L["BrowserSkillTier"],
        width     = 180,
        multi     = true,
        items     = function() return tierItems end,
        isChecked = tierOn,
        onToggle  = function(key, checked)
            local sel = {}
            for _, band in ipairs(availBands) do
                if tierOn(band.key) then sel[band.key] = true end
            end
            if checked then sel[key] = true else sel[key] = nil end
            local all = true
            for _, band in ipairs(availBands) do
                if not sel[band.key] then all = false; break end
            end
            if all then self._selectedTiers = nil else self._selectedTiers = sel end
            tierChanged()
        end,
        onAction  = function(key)
            self._selectedTiers = (key == TIER_CLEAR_ALL) and {} or nil
            tierChanged()
        end,
        text      = function()
            local names = {}
            for _, band in ipairs(availBands) do
                if tierOn(band.key) then names[#names + 1] = TierBandLabel(band) end
            end
            return table.concat(names, ", ")
        end,
        tipTitle  = L["BrowserSkillTierTip"],
        tipBody   = L["BrowserSkillTierDesc"],
    })
end

function BrowserTab:Draw(container)
    addon:DebugPrint("BrowserTab:Draw — prof=", self._selectedProfId,
        "view=", self._viewMode, "cacheKeys=", self._listCache and "(table)" or "nil")
    self._container = container
    local W = addon.W
    if W and W.OnScaleChanged and not self._scaleHooked then
        self._scaleHooked = true
        W:OnScaleChanged(self, RefitOnScale)
    end
    container:SetLayout("Flow")

    self._slSection = nil
    local slData = Ace.db.char.shoppingList
    local slCount = 0
    for _ in pairs(slData) do slCount = slCount + 1 end
    local hasSL = slCount > 0

    local toolbar = AceGUI:Create("SimpleGroup")
    toolbar:SetLayout("Flow")
    toolbar:SetFullWidth(true)
    container:AddChild(toolbar)

    local profEntries = GetProfDropdownEntries()
    if not self._selectedProfId then
        local getProfFilter = addon.GUI.PersistentChoice("profile", "savedProfFilter", 0)
        self._selectedProfId = (Ace.db.profile.persistProfFilter and getProfFilter()) or 0
    end

    local profItems = {}
    for _, p in ipairs(profEntries) do
        profItems[#profItems + 1] = { value = p.profId, text = p.name }
    end

    addon.GUI.ToolbarDropdown(self, "prof", toolbar, {
        label    = L["PanelProfessions"],
        width    = 180,
        items    = function() return profItems end,
        value    = self._selectedProfId,
        onChange = function(value)
            self._selectedProfId = value
            if Ace.db.profile.persistProfFilter then
                local _, setProfFilter = addon.GUI.PersistentChoice("profile", "savedProfFilter")
                setProfFilter(value)
            end
            self:RefreshList()
        end,
        tipTitle = "Profession Filter",
        tipBody  = "Pick a profession to filter the recipe list.",
    })

    if TierFilterApplies() then self:AddTierFilter(toolbar) end

    local sp = AceGUI:Create("Label")
    sp:SetWidth(8)
    toolbar:AddChild(sp)

    addon.GUI.ToolbarSearch(toolbar, {
        width     = 220,
        aligned   = true,
        debounce  = 0.2,
        text      = self._searchText,
        onChanged = function(text)
            self._searchText = text
            self:RefreshList()
        end,
        tipTitle  = L["SearchPlaceholder"],
        tipBody   = L["CraftSearchDesc"],
    })

    local sp2 = AceGUI:Create("Label")
    sp2:SetWidth(8)
    toolbar:AddChild(sp2)

    local viewLabels, viewOrder = addon.UI.ScopeList(self._showAllRecipes and {
        { key = "missing", label = L["ViewMissing"] or "Show Missing" },
    } or nil)
    if self._viewMode == "missing" and not self._showAllRecipes then
        self._viewMode = "guild"
    end
    local function redraw()
        C_Timer.After(0, function()
            if self:IsShowing() then
                self._container:ReleaseChildren()
                self:Draw(self._container)
            end
        end)
    end
    addon.GUI.ToolbarDropdown(self, "view", toolbar, {
        aligned  = true,
        width    = 150,
        items    = function() return addon.GUI.MenuItems(viewLabels, viewOrder) end,
        value    = self._viewMode,
        onChange = function(value)
            self._viewMode       = value
            self._selectedProfs  = nil
            self._selectedProfId = 0
            self._selectedEntry  = nil
            redraw()
        end,
    })

    local sp3 = AceGUI:Create("Label"); sp3:SetWidth(8); toolbar:AddChild(sp3)

    addon.GUI.ToolbarCheckbox(self, "showAll", toolbar, {
        aligned  = true,
        width    = 170,
        label    = L["BrowserShowAllRecipes"] or "Show all recipes",
        get      = function() return self._showAllRecipes end,
        set      = function(value)
            self._showAllRecipes = value
            if not value and self._viewMode == "missing" then
                self._viewMode = "guild"
            end
            redraw()
        end,
        tipTitle = L["BrowserShowAllRecipes"] or "Show all recipes",
        tipBody  = L["BrowserShowAllRecipesDesc"]
            or ("Include every recipe in the shipped database, even ones nobody in the guild knows. "
                .. "Missing recipes render greyed out so officers can spot which skills the guild "
                .. "still needs to cover."),
    })

    addon.GUI.ToolbarReleasedOnly(self, toolbar, function() self:RefreshList() end)

    addon.GUI.ToolbarButton(toolbar, {
        width    = 100,
        text     = L["ShoppingShareButton"],
        onClick  = function() self:OpenShareDialog() end,
        tipTitle = L["ShoppingShareTitle"],
        tipBody  = L["ShoppingShareTipBody"],
    })

    if hasSL then
        local slSection = AceGUI:Create("InlineGroup")
        slSection:SetTitle("")
        slSection:SetLayout("List")
        slSection:SetFullWidth(true)
        slSection:SetAutoAdjustHeight(false)
        BrowserTab._LiftSectionBorder(slSection)
        container:AddChild(slSection)
        self._slSection = slSection
        if addon.W then
            addon.W:OnWidgetRelease(slSection, "togpm:shoppingList", function()
                if self._slSection == slSection then self._slSection = nil end
            end)
        end
        self:FillShoppingListSection(slSection)
    end

    local section = AceGUI:Create("SimpleGroup")
    section:SetLayout("Fill")
    section:SetFullWidth(true)
    section:SetFullHeight(true)
    container:AddChild(section)
    self._listSection = section
    if addon.W then
        addon.W:OnWidgetRelease(section, "togpm:browserList", function()
            GameTooltip:Hide()
            if self._listSection == section then self._listSection = nil end
        end)
    end

    self:EnsureDetailPanel(section.content)
    local rp = self._detailOuter
    rp:SetParent(section.content)
    rp:SetWidth(DP_W)
    rp:ClearAllPoints()
    rp:SetPoint("TOPRIGHT",    section.content, "TOPRIGHT",    0, 0)
    rp:SetPoint("BOTTOMRIGHT", section.content, "BOTTOMRIGHT", 0, 0)
    rp:Show()
    if addon.W then addon.W:AttachRawFrames(section, rp) end

    if self._selectedEntry then
        self:DrawDetail(self._selectedEntry)
    else
        self:ClearDetail()
    end

    self:FillList()
end

local SL_MAX_SHARE = 0.4
local SL_MIN_ROWS  = 4
local SL_SLACK     = 7
BrowserTab.SL_SLACK = SL_SLACK
local SL_CHROME    = 23
BrowserTab.SL_CHROME = SL_CHROME

local function LiftSectionBorder(group)
    local border = group.content and group.content:GetParent()
    if not (border and border ~= group.frame) then return end
    border:SetPoint("TOPLEFT", group.frame, "TOPLEFT", 0, 0)
    if addon.W then
        addon.W:OnWidgetRelease(group, "togpm:slBorder", function()
            border:SetPoint("TOPLEFT", group.frame, "TOPLEFT", 0, -17)
        end)
    end
end
BrowserTab._LiftSectionBorder = LiftSectionBorder

function BrowserTab:ShoppingListMaxHeight()
    local frame = self._container and self._container.frame
    local h = frame and frame.GetHeight and frame:GetHeight() or 0
    if h and h > 0 then
        return math.max(ROW_HEIGHT * SL_MIN_ROWS, math.floor(h * SL_MAX_SHARE))
    end
    return ROW_HEIGHT * 10
end

function BrowserTab:BuildShoppingRows()
    self._slExpanded = self._slExpanded or {}
    local recipes = {}
    for sid, entry in pairs(Ace.db.char.shoppingList) do
        recipes[#recipes + 1] = { sid = sid, entry = entry }
    end
    table.sort(recipes, function(a, b)
        local na = (a.entry and a.entry.name) or tostring(a.sid)
        local nb = (b.entry and b.entry.name) or tostring(b.sid)
        return na < nb
    end)
    local rows = {}
    for _, rec in ipairs(recipes) do
        local ent      = rec.entry
        local qty      = (ent and ent.quantity) or 1
        local reagents = (ent and ent.reagents) or {}
        local row = { kind = "recipe", sid = rec.sid, ent = ent, qty = qty }
        rows[#rows + 1] = row
        if #reagents > 0 then
            row._exp = self._slExpanded[rec.sid] and true or false
            if row._exp then
                for _, r in ipairs(reagents) do
                    rows[#rows + 1] = { kind = "reagent", sid = rec.sid, r = r, qty = qty, _indent = 1 }
                end
            end
        end
    end
    return rows
end

function BrowserTab:ShoppingStep(sid, ent, delta)
    local bl = Ace.db.char.shoppingList
    if delta == nil then
        bl[sid] = nil
        self._slExpanded[sid] = nil
        Ace.db.char.shoppingAlerts[sid] = nil
    elseif delta < 0 then
        local cur = (bl[sid] and bl[sid].quantity) or 1
        if cur <= 1 then
            bl[sid] = nil
            self._slExpanded[sid] = nil
        else
            bl[sid].quantity = cur - 1
        end
    else
        local name = (ent and ent.name) or tostring(sid)
        if bl[sid] then
            bl[sid].quantity = (bl[sid].quantity or 1) + 1
            if ent then
                bl[sid].name     = ent.name     or bl[sid].name
                bl[sid].icon     = ent.icon     or bl[sid].icon
                bl[sid].itemLink = ent.itemLink or bl[sid].itemLink
                bl[sid].reagents = ent.reagents or bl[sid].reagents
            end
        else
            bl[sid] = { name = name, quantity = 1,
                        icon = ent and ent.icon, itemLink = ent and ent.itemLink,
                        reagents = ent and ent.reagents }
        end
    end
    if self._selectedEntry and self._selectedEntry.id == sid then
        self:DrawDetail(self._selectedEntry)
    end
    self:RefreshShoppingList()
end

local function reagentStock(r)
    local id   = ResolveReagentItemId(r)
    local ah   = id and addon.AH and addon.AH.GetListingsFor(id)
    return id,
           id and addon.Bank and addon.Bank.GetStock(id) > 0,
           ah and (ah.count or 0) > 0 and r.name and r.name ~= ""
end

local function isRecipe(e)  return e.kind == "recipe"  end

local function recipeButton(key, glyph, onClick, tip)
    return { key = key, width = 14, button = true, sortable = false,
             show = isRecipe, text = function() return glyph end,
             tip = tip, onClick = onClick }
end

function BrowserTab:BuildShoppingList(host)
    return addon.W.RowList:New(host, {
        rowHeight      = ROW_HEIGHT,
        hoverHighlight = true,
        columns = {
            { key = "_exp", expander = true, width = 14, sortable = false,
              onToggle = function(e, open)
                  self._slExpanded[e.sid] = open or nil
                  self:RefreshShoppingList()
              end },
            { key = "_icon", width = 16, iconSize = 14, iconTexCoord = true, sortable = false,
              icon = function(e)
                  if e.kind == "recipe" then return e.ent and e.ent.icon end
                  local id = e.r.itemId
                  return id and id > 0 and select(10, addon.Item.GetInfo(id)) or nil
              end },
            { key = "name",
              format = function(_, e)
                  if e.kind == "reagent" then return addon:ResolveReagentName(e.r) end
                  return BrowserTab.ShoppingRecipeName(e.ent, e.sid)
              end },
            { key = "count", width = 44, align = "RIGHT", sortable = false,
              format = function(_, e)
                  if e.kind ~= "reagent" then return "" end
                  return "|cffffffff x" .. ((e.r.count or 1) * e.qty) .. "|r"
              end },
            { key = "bankBtn", width = 62, button = true, sortable = false, gapBefore = 4,
              show = function(e)
                  return e.kind == "reagent" and select(2, reagentStock(e.r))
              end,
              text = function(e) return addon.Bank.ButtonText(ResolveReagentItemId(e.r)) end,
              tip  = function(e)
                  local body = L["TooltipBankDescGeneric"]
                  local status = addon.Bank.StatusText(ResolveReagentItemId(e.r))
                  if status then body = body .. "\n\n" .. status end
                  return L["TooltipBankTitle"], body
              end,
              onClick = function(e)
                  addon.Bank.ShowRequestDialog(ResolveReagentItemId(e.r), e.r.name or "",
                      ResolveReagentItemLink(e.r))
              end },
            { key = "ahBtn", width = 36, button = true, sortable = false,
              show = function(e)
                  return e.kind == "reagent" and select(3, reagentStock(e.r))
              end,
              text = function() return "|cFF88CCFF[AH]|r" end,
              tip  = function() return L["TooltipAHTitle"], L["TooltipAHDescReagent"] end,
              onClick = function(e) addon.AH.SearchFor(e.r.name) end },
            { key = "alert", width = 14, button = true, sortable = false, show = isRecipe,
              text = function(e)
                  return Ace.db.char.shoppingAlerts[e.sid] and "|cffFFD700!|r" or "|cff666666!|r"
              end,
              tip = function(e)
                  return Ace.db.char.shoppingAlerts[e.sid] and L["ShoppingAlertDisable"]
                      or L["ShoppingAlertEnable"]
              end,
              onClick = function(e)
                  local alerts = Ace.db.char.shoppingAlerts
                  alerts[e.sid] = (not alerts[e.sid]) or nil
                  if self._slList then self._slList:Refresh() end
              end },
            recipeButton("minus", "|cFFFFD100-|r", function(e) self:ShoppingStep(e.sid, e.ent, -1) end),
            { key = "qty", width = 22, align = "RIGHT", sortable = false,
              format = function(_, e) return e.kind == "recipe" and tostring(e.qty) or "" end },
            recipeButton("plus", "|cFFFFD100+|r", function(e) self:ShoppingStep(e.sid, e.ent, 1) end),
            recipeButton("remove", "|cFFFF4444x|r", function(e) self:ShoppingStep(e.sid, e.ent, nil) end),
        },
        onRowEnter = function(e, _, _, rowFrame) self:ShowShoppingTooltip(e, rowFrame) end,
        onRowLeave = function()
            addon.ItemLink.EndHover(GameTooltip)
            GameTooltip:Hide()
        end,
        onRowClick = function(e, _, _, button)
            if button ~= "LeftButton" or e._exp == nil then return end
            self._slExpanded[e.sid] = (not e._exp) or nil
            self:RefreshShoppingList()
        end,
    })
end

function BrowserTab:ShowShoppingTooltip(e, owner)
    if e.kind == "reagent" then
        addon.Tooltip.Owner(owner)
        if addon.ItemLink.SetItem(GameTooltip, ResolveReagentItemLink(e.r), ResolveReagentItemId(e.r)) then
            GameTooltip:Show()
        end
        return
    end
    local link = e.ent and (e.ent.itemLink or e.ent.recipeLink)
    local shown = false
    if link then
        addon.Tooltip.Owner(owner)
        GameTooltip:SetHyperlink(link)
        shown = true
    elseif type(e.sid) == "number" then
        addon.Tooltip.Owner(owner)
        shown = SetSpellTooltip(GameTooltip, e.sid) and true or false
    end
    if not shown then return end
    local ent = e.ent
    if ent and ent.wantedBy and next(ent.wantedBy) then
        local me = addon:GetCharacterKey()
        local lines = {}
        local own = (ent.quantity or 1) - BrowserTab.ShoppingOthersWant(ent, me)
        if own > 0 then lines[#lines + 1] = { (me:match("^[^%-]+")) or me, own } end
        for who, q in pairs(ent.wantedBy) do
            if who ~= me then lines[#lines + 1] = { (who:match("^[^%-]+")) or who, q } end
        end
        table.sort(lines, function(a, b) return a[1] < b[1] end)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(addon.UI.Brand(L["ShoppingWantedByTip"]), 1, 1, 1, true)
        for _, l in ipairs(lines) do
            GameTooltip:AddLine(l[1] .. "  x" .. l[2], 1, 1, 1, true)
        end
    end
    GameTooltip:Show()
end

local SHARE_PREFIX    = "UPMSL1:"
local SHARE_MAX_ITEMS = 500
local SHARE_MAX_QTY   = 999
BrowserTab.SHARE_PREFIX    = SHARE_PREFIX
BrowserTab.SHARE_MAX_QTY   = SHARE_MAX_QTY
BrowserTab.SHARE_MAX_ITEMS = SHARE_MAX_ITEMS

local function cleanCount(v, max)
    v = tonumber(v)
    if not v or v ~= v then return nil end
    v = math.floor(v)
    if v < 1 then return nil end
    return math.min(v, max)
end

function BrowserTab.ShoppingEntryFor(sid)
    for profId, recipes in pairs(addon.recipeDB or {}) do
        local meta = recipes[sid]
        if meta and addon.RecipeGate:IsValidOnClient(profId, sid, meta) then
            local crafted = addon:GetRecipeCraftedItemId(profId, sid)
            return {
                name          = addon:GetRecipeName(profId, sid) or tostring(sid),
                icon          = addon:GetRecipeIcon(profId, sid),
                craftedItemId = crafted,
                itemLink      = crafted and select(2, addon.Item.GetInfo(crafted)) or nil,
                reagents      = addon:GetRecipeReagents(profId, sid),
            }
        end
    end
    return nil
end

function BrowserTab.ShoppingOthersWant(ent, me)
    local n = 0
    for who, q in pairs((ent and ent.wantedBy) or {}) do
        if who ~= me then n = n + (tonumber(q) or 0) end
    end
    return n
end

function BrowserTab.ShoppingWantedBy(ent)
    local names = {}
    if not (ent and ent.wantedBy) then return names end
    local me = addon:GetCharacterKey()
    for who in pairs(ent.wantedBy) do
        if who ~= me then names[#names + 1] = (who:match("^[^%-]+")) or who end
    end
    table.sort(names)
    return names
end

function BrowserTab.ShoppingRecipeName(ent, sid)
    local name = (ent and ent.name) or tostring(sid)
    local hex  = addon.ItemLink and addon.ItemLink.QualityHex
        and addon.ItemLink.QualityHex(ent and ent.itemLink, ent and ent.craftedItemId)
    local text = hex and ("|c" .. hex .. name .. "|r") or name
    local others = BrowserTab.ShoppingWantedBy(ent)
    if #others > 0 then
        text = text .. " |cff888888" .. L["ShoppingWantedBy"]:format(table.concat(others, ", ")) .. "|r"
    end
    return text
end

function BrowserTab.ExportShoppingList()
    local me = addon:GetCharacterKey()
    local sids = {}
    for sid in pairs(Ace.db.char.shoppingList) do
        if type(sid) == "number" then sids[#sids + 1] = sid end
    end
    table.sort(sids)
    local items = {}
    for _, sid in ipairs(sids) do
        local ent = Ace.db.char.shoppingList[sid]
        local who = {}
        for k, q in pairs(ent.wantedBy or {}) do
            if k ~= me then who[#who + 1] = k .. "=" .. q end
        end
        local own = (ent.quantity or 1) - BrowserTab.ShoppingOthersWant(ent, me)
        if own > 0 then who[#who + 1] = me .. "=" .. own end
        if #who > 0 then
            table.sort(who)
            items[#items + 1] = sid .. ":" .. table.concat(who, ",")
        end
    end
    if #items == 0 then return nil end
    return SHARE_PREFIX .. table.concat(items, ";")
end

function BrowserTab.ImportShoppingList(text)
    if type(text) ~= "string" then return nil end
    local at = text:find(SHARE_PREFIX, 1, true)
    if not at then return nil end
    local body = text:sub(at + #SHARE_PREFIX):gsub("%s", "")
    local me = addon:GetCharacterKey()
    local bl = Ace.db.char.shoppingList
    local added, updated, skipped, seen = 0, 0, 0, 0
    for item in body:gmatch("[^;]+") do
        if seen >= SHARE_MAX_ITEMS then break end
        local sidText, people = item:match("^(%d+):(.+)$")
        local sid = cleanCount(sidText, 2 ^ 31)
        local w, mine = {}, nil
        if sid then
            for pair in people:gmatch("[^,]+") do
                local who, q = pair:match("^([^=:|]+)=(%d+)$")
                q = cleanCount(q, SHARE_MAX_QTY)
                if who and q and #who <= 64 then
                    if who == me then mine = q else w[who] = q end
                end
            end
        end
        local any = mine or next(w)
        if any then seen = seen + 1 end
        local ent   = sid and bl[sid]
        local fresh = any and not ent and BrowserTab.ShoppingEntryFor(sid)
        if any and not ent and not fresh then
            skipped = skipped + 1
        elseif any then
            local isNew = ent == nil
            if isNew then
                ent = fresh
                ent.quantity = 0
            end
            if next(w) then ent.wantedBy = ent.wantedBy or {} end
            local qty     = isNew and 0 or (ent.quantity or 1)
            local changed = false
            for who, q in pairs(w) do
                if ent.wantedBy[who] ~= q then
                    qty = qty + q - (ent.wantedBy[who] or 0)
                    ent.wantedBy[who] = q
                    changed = true
                end
            end
            if mine then
                local own = qty - BrowserTab.ShoppingOthersWant(ent, me)
                if own < mine then
                    qty = qty + mine - math.max(own, 0)
                    changed = true
                end
            end
            ent.quantity = math.max(1, math.min(qty, SHARE_MAX_QTY))
            if isNew then
                bl[sid] = ent
                added = added + 1
            elseif changed then
                updated = updated + 1
            end
        end
    end
    if seen == 0 then return nil end
    return added, updated, skipped
end

function BrowserTab:OpenShareDialog()
    addon.GUI.ShareDialog(self, "_shareWin", {
        title     = L["ShoppingShareTitle"],
        help      = L["ShoppingShareHelp"],
        getText   = BrowserTab.ExportShoppingList,
        copyHint  = L["ShoppingShareCopyHint"],
        emptyHint = L["ShoppingShareEmpty"],
        onImport  = function(text) self:RunShareImport(text) end,
    })
end

function BrowserTab:RunShareImport(text)
    local win = self._shareWin
    local added, updated, skipped = BrowserTab.ImportShoppingList(text)
    local status
    if not added then
        status = "|cffff4444" .. L["ShoppingShareBad"] .. "|r"
    elseif added + updated == 0 then
        status = L["ShoppingShareNothing"]
    else
        status = L["ShoppingShareDone"]:format(added, updated)
        if addon.ReagentTracker then addon.ReagentTracker:QueueRefresh() end
        self:RefreshShoppingList()
    end
    if skipped and skipped > 0 then
        status = status .. " " .. L["ShoppingShareSkipped"]:format(skipped)
    end
    if win then win:SetStatusText(status) end
end

function BrowserTab:FillShoppingListSection(container)
    if not addon.W then return end
    local rows = self:BuildShoppingRows()
    local rl = addon.GUI.ParkList(self, "_slList", container, function(host)
        return self:BuildShoppingList(host)
    end)
    local W       = addon.W
    local rowH    = (W.ScaledSize and W:ScaledSize(ROW_HEIGHT)) or rl.rowHeight or ROW_HEIGHT
    local maxRows = math.max(1, math.floor(self:ShoppingListMaxHeight() / rowH))
    local shown   = math.max(1, math.min(#rows, maxRows))
    container:SetHeight(shown * rowH + SL_CHROME + SL_SLACK)
    rl:SetData(rows, true)
end

function BrowserTab:IsShowing()
    local mw = addon.MainWindow
    return (mw and mw.frame and mw.activeTab == "browser" and self._container) and true or false
end

function BrowserTab:RefitShoppingList()
    if not (self:IsShowing() and self._slSection) then return end
    self:FillShoppingListSection(self._slSection)
    self._container:DoLayout()
end

function BrowserTab:RefreshShoppingList()
    if not self:IsShowing() then return end
    if addon.ReagentTracker then addon.ReagentTracker:QueueRefresh() end

    if self._slSection then
        local bl    = Ace.db.char.shoppingList
        local hasSL = next(bl) ~= nil

        if hasSL then
            self:FillShoppingListSection(self._slSection)
            if self._container then self._container:DoLayout() end
        else
            self._slSection.frame:Hide()
            self._slSection = nil
            C_Timer.After(0, function()
                if self:IsShowing() then
                    self._container:ReleaseChildren()
                    self:Draw(self._container)
                end
            end)
        end
    else
        C_Timer.After(0, function()
            if self:IsShowing() then
                self._container:ReleaseChildren()
                self:Draw(self._container)
            end
        end)
    end
end

function BrowserTab:PersistTierFilter()
    local _, setTiers = addon.GUI.PersistentChoice("profile", "browserTierFilter")
    if self._selectedTiers == nil then
        setTiers(nil)
    elseif next(self._selectedTiers) == nil then
        setTiers({ __none = true })
    else
        local saved = {}
        for k in pairs(self._selectedTiers) do saved[k] = true end
        setTiers(saved)
    end
end

function BrowserTab:RefreshList()
    local section = self._listSection
    if not section then return end
    addon.GUI.ListScroll.Set("browser", 0)
    section:ReleaseChildren()
    self:FillList()
end

BrowserTab._listCache = BrowserTab._listCache or {}

function BrowserTab:GetFullList(profId, viewMode, showAll)
    local key    = listCacheKey(profId, viewMode, showAll)
    local cached = self._listCache[key]
    if cached then return cached end
    local P = addon.Perf
    local t0, scrape0, n0 = P.now(), P.scrapeMs, P.scrapeN
    local full = BuildFullList(profId, viewMode, { showAll = showAll })
    P.mark("Professions list build (synchronous, cache miss)", P.now() - t0,
        ("%d rows, key %s; %d tooltip scrapes = %.0f ms of it"):format(
            #full, tostring(key), P.scrapeN - n0, P.scrapeMs - scrape0))
    self._listCache[key] = full
    return full
end

function BrowserTab:InvalidateCache()
    self._listCache = {}
end

function BrowserTab:Warm()
    local gdb = GetGuildDb()
    if not gdb then return end

    if self._warmInFlight then
        self._warmDirty = true
        addon:DebugPrint("BrowserTab:Warm — build in flight; marked dirty")
        return
    end
    self._warmInFlight = true
    self._warmDirty    = false
    addon:DebugPrint("BrowserTab:Warm — starting build")

    addon.Warmer:Clear()
    self._listCache = self._listCache or {}
    local cache = self._listCache
    local viewMode, showAll = "guild", false

    local function queue(profId)
        addon.Warmer:Queue(function()
            cache[listCacheKey(profId, viewMode, showAll)] =
                BuildFullList(profId, viewMode, { showAll = showAll })
            if addon.MainWindow and addon.MainWindow.QueueRefresh
               and addon.MainWindow.activeTab == "browser"
               and self._selectedProfId == profId
               and self._viewMode == viewMode
               and (self._showAllRecipes and true or false) == showAll then
                addon.MainWindow:QueueRefresh()
            end
        end)
    end

    local queued = {}
    queue(0); queued[0] = true
    local getProfFilter = addon.GUI.PersistentChoice("profile", "savedProfFilter", 0)
    local saved = Ace.db.profile.persistProfFilter and getProfFilter()
    if saved and saved ~= 0 and not queued[saved] then queue(saved); queued[saved] = true end
    for profId in pairs(gdb.recipes or {}) do
        if not queued[profId] then queue(profId); queued[profId] = true end
    end

    addon.Warmer:Queue(function()
        self._warmInFlight = false
        if self._warmDirty then
            addon:DebugPrint("BrowserTab:Warm — build complete (dirty -> re-warm)")
            self._warmDirty = false
            self:Warm()
        else
            addon:DebugPrint("BrowserTab:Warm — build complete")
        end
    end)
end

function BrowserTab:FocusCrafter(charKey, profId)
    local shortName = charKey:match("^(.-)%-") or charKey
    self._crafter        = { key = charKey, text = shortName }
    self._searchText     = shortName
    self._selectedProfs  = nil
    self._selectedProfId = (profId and addon.IsRecipeProfession(profId)
                            and addon.IsProfessionAvailable(profId)) and profId or 0
    self._viewMode       = "guild"
    self._selectedEntry  = nil
    self._selectedTiers, self._tiersHydrated = nil, true
end

function BrowserTab:FocusedCrafter()
    local c = self._crafter
    if c and c.text == self._searchText then return c.key end
    self._crafter = nil
    return nil
end

function BrowserTab:FilterByCrafter(full, charKey)
    local recipes = (GetGuildDb() or {}).recipes or {}
    local out = {}
    for _, row in ipairs(full) do
        local r = recipes[row.profId] and recipes[row.profId][row.id]
        if r and r.crafters and r.crafters[charKey] then out[#out + 1] = row end
    end
    return out
end

function BrowserTab:FillList()
    local section = self._listSection
    if not section then return end
    if self._rowListHost then self._rowListHost:Hide() end
    self._recipes = nil

    if not self._selectedProfId then
        local lbl = AceGUI:Create("Label")
        lbl:SetText(L["SelectProfHint"])
        lbl:SetFullWidth(true)
        section:AddChild(lbl)
        return
    end

    local full    = self:GetFullList(self._selectedProfId, self._viewMode, self._showAllRecipes)
    local crafter = self:FocusedCrafter()
    local recipes = FilterTiers(crafter and self:FilterByCrafter(full, crafter)
                                or FilterList(full, self._searchText), self._selectedTiers)
    local unreleased
    recipes, unreleased = addon.RecipeGate:FilterReleased(recipes, "id")
    local _crafters = 0
    for _, e in ipairs(full) do _crafters = _crafters + (e.crafters and #e.crafters or 0) end
    addon:DebugPrint("BrowserTab:FillList — prof=", self._selectedProfId,
        "fullList=", #full, "afterSearch=", #recipes, "totalCrafters=", _crafters)
    if #recipes == 0 then
        local lbl = AceGUI:Create("Label")
        lbl:SetText(unreleased > 0 and L["AllUnreleased"]
            or self._searchText ~= "" and L["NoMatchingRecipes"] or L["NoDataYet"])
        lbl:SetFullWidth(true)
        section:AddChild(lbl)
        return
    end

    self._recipes = recipes

    if addon.W then
        local rl = addon.GUI.ParkList(self, "_rowList", section, function(host)
            return self:BuildRowList(host)
        end)
        local host = self._rowListHost
        host:ClearAllPoints()
        host:SetPoint("TOPLEFT",     section.content,   "TOPLEFT",    0,       0)
        host:SetPoint("BOTTOMRIGHT", self._detailOuter, "BOTTOMLEFT", -DP_GAP, 0)
        local saved = addon.GUI.ListScroll.Get("browser")
        rl:SetData(recipes)
        rl:SetScrollOffset(saved)
        self:SyncListSelection()
    end

    if _G["TOGBankClassic_Guild"] and not _G["TOGBankClassic_Guild"].Info
       and not self._bankRefreshPending then
        self._bankRefreshPending = true
        local watcher = CreateFrame("Frame")
        watcher:RegisterEvent("GUILD_RANKS_UPDATE")
        watcher:SetScript("OnEvent", function(f)
            f:UnregisterEvent("GUILD_RANKS_UPDATE")
            f:SetScript("OnEvent", nil)
            C_Timer.After(0.5, function()
                self._bankRefreshPending = nil
                if self._rowList then self._rowList:Refresh() end
                if self._selectedEntry then self:DrawDetail(self._selectedEntry) end
                if self._slSection then self:FillShoppingListSection(self._slSection) end
            end)
        end)
    end
end

local function fitCrafterText(crafters, width, measure, colOnline, colOffline, colYou)
    local total = crafters and #crafters or 0
    if total == 0 then return "" end
    local names = {}
    for ci = 1, total do
        local c   = crafters[ci]
        local col = c.isYou and colYou or (c.online and colOnline or colOffline)
        names[ci] = col .. c.name .. "|r"
    end
    local function suffix(n)
        return (n < total) and (" |cffaaaaaa+" .. (total - n) .. "|r") or ""
    end
    if not (measure and width and width > 1) then
        local n = math.min(2, total)
        return table.concat(names, ", ", 1, n) .. suffix(n)
    end
    local shown = names[1]
    local best  = shown .. suffix(1)
    for n = 2, total do
        shown = shown .. ", " .. names[n]
        local candidate = shown .. suffix(n)
        if measure(candidate) > width then break end
        best = candidate
    end
    return best
end
BrowserTab._fitCrafterText = fitCrafterText

function BrowserTab:BuildRowList(host)
    return addon.W.RowList:New(host, {
        rowHeight      = ROW_HEIGHT,
        hoverHighlight = true,
        onScroll       = function(_, offset) addon.GUI.ListScroll.Set("browser", offset) end,
        columns = {
            { key = "_icon", width = 18, iconSize = 14, iconTexCoord = true, sortable = false,
              icon = function(e) return e.icon end },
            { key = "name", header = "Recipes", width = 160, sortable = false,
              headerTip = L["TooltipRecipeDesc"],
              format = function(_, e)
                  local hex = addon.ItemLink and addon.ItemLink.QualityHex
                      and addon.ItemLink.QualityHex(e.itemLink, e.craftedItemId)
                  local name = hex and ("|c" .. hex .. e.name .. "|r") or e.name
                  if e.unconfirmed then name = name .. addon.ItemLink.UnconfirmedRowSuffix(true) end
                  return name
              end },
            { key = "crafters", header = L["CraftersColHeader"], sortable = false,
              headerTip = L["TooltipCraftersDesc"],
              format = function(_, e, width, measure)
                  return fitCrafterText(e.crafters, width, measure,
                      "|c" .. (addon.ColorOnline  or "ffffffff"),
                      "|c" .. (addon.ColorOffline or "ffaaaaaa"),
                      "|c" .. (addon.ColorYou     or addon.BrandColor or "ffDA8CFF"))
              end },
            { key = "bankBtn", width = 60, button = true, sortable = false,
              show = function(e)
                  return e.craftedItemId and addon.Bank and addon.Bank.GetStock(e.craftedItemId) > 0
              end,
              text = function(e) return addon.Bank.ButtonText(e.craftedItemId) end,
              tip  = function(e)
                  local body = L["TooltipBankDescGeneric"]
                  local status = addon.Bank.StatusText(e.craftedItemId)
                  if status then body = body .. "\n\n" .. status end
                  return L["TooltipBankTitle"], body
              end,
              onClick = function(e)
                  addon.Bank.ShowRequestDialog(e.craftedItemId, e.name or "", e.itemLink)
              end },
        },
        onRowEnter = function(e, _, _, rowFrame) self:ShowRowTooltip(e, rowFrame) end,
        onRowLeave = function()
            addon.ItemLink.EndHover(GameTooltip)
            GameTooltip:Hide()
        end,
        onRowClick = function(e, _, _, button) self:ClickRow(e, button) end,
    })
end

function BrowserTab:ClickRow(entry, button)
    if button ~= "LeftButton" or not entry then return end
    if addon.ItemLink.Click(ResolveRecipeLink(entry)) then return end
    self:DrawDetail(entry)
end

function BrowserTab:SyncListSelection()
    local rl = self._rowList
    if not rl then return end
    local sel = self._selectedEntry
    rl:SetSelected(sel and function(e) return e.id == sel.id end or nil)
end

function BrowserTab:ShowRowTooltip(entry, owner)
    if not entry then return end
    local function renderRowTooltip() self:ShowRowTooltip(entry, owner) end
    addon.Tooltip.Owner(owner)

    local craftedLink = (type(entry.itemLink) == "string"
                         and entry.itemLink:find("|Hitem:")) and entry.itemLink or nil

    if craftedLink and addon.ItemLink.WantsCompare() then
        addon.ItemLink.SetItem(GameTooltip, craftedLink)
        AppendBrandTooltipLines(entry)
        GameTooltip:Show()
        addon.ItemLink.BeginHover(GameTooltip, renderRowTooltip)
        return
    end

    local kind, teachingId = addon.ItemLink.RecipeTooltipSource(entry.profId, entry.id)
    if kind == "item" then
        local idb = addon:GetItemDB()
        local scrollLink = idb and idb.GetLink and idb:GetLink(teachingId)
        if scrollLink then
            GameTooltip:SetHyperlink(scrollLink)
            AppendBrandTooltipLines(entry)
            GameTooltip:Show()
            addon.ItemLink.BeginHover(GameTooltip, renderRowTooltip)
            return
        end
    end

    if entry.recipeLink and entry.recipeLink:find("|Hitem:") then
        GameTooltip:SetHyperlink(entry.recipeLink)
        addon.ItemLink.BeginHover(GameTooltip, renderRowTooltip)
    elseif entry.reagents and #entry.reagents > 0 then
        local parts = {}
        for _, r in ipairs(entry.reagents) do
            table.insert(parts, addon:ResolveReagentName(r) .. " (" .. r.count .. ")")
        end
        local reagentLine = (SPELL_REAGENTS or "Reagents:") .. " " .. table.concat(parts, ", ")
        local header, requires, useText, metReq = addon.ItemLink.ScrollHeader(
            entry.profId, entry.id, entry.name, entry.profName)
        GameTooltip:ClearLines()
        GameTooltip:AddLine("|cffffff00" .. (header or entry.name) .. "|r")
        if requires then
            if metReq == false then
                GameTooltip:AddLine(requires, 1, 0.13, 0.13, true)
            else
                GameTooltip:AddLine(requires, 1, 1, 1, true)
            end
        end
        local knownByMe = false
        for _, crafter in ipairs(entry.crafters or {}) do
            if crafter.isYou then knownByMe = true break end
        end
        if knownByMe then
            GameTooltip:AddLine(_G.ITEM_SPELL_KNOWN or "Already known", 1, 0.13, 0.13, true)
        end
        if useText then
            local usePrefix = _G.ITEM_SPELL_TRIGGER_ONUSE
            GameTooltip:AddLine(
                usePrefix and (usePrefix .. " " .. useText) or useText,
                1, 1, 1, true)
        end
        GameTooltip:AddLine(reagentLine, 1, 1, 1, true)
        if type(entry.itemLink) == "string" and entry.itemLink:find("|Hitem:") then
            local scraper = GetItemScraper()
            scraper:ClearLines()
            scraper:SetHyperlink(entry.itemLink)
            local n = scraper:NumLines()
            if n > 1 then
                GameTooltip:AddLine(" ")
                for li = 1, n do
                    local lt = _G["TOGPMItemScraperTextLeft"  .. li]
                    local rt = _G["TOGPMItemScraperTextRight" .. li]
                    local lStr = (lt and lt:GetText()) or ""
                    local rStr = (rt and rt:GetText()) or ""
                    if requires and lStr == requires then
                        lStr, rStr = "", ""
                    end
                    if lStr ~= "" or rStr ~= "" then
                        local lr, lg, lb = 1, 1, 1
                        local rr, rg, rb = 1, 1, 1
                        if lt then lr, lg, lb = lt:GetTextColor() end
                        if rt then rr, rg, rb = rt:GetTextColor() end
                        if rStr ~= "" then
                            GameTooltip:AddDoubleLine(lStr, rStr, lr, lg, lb, rr, rg, rb)
                        else
                            GameTooltip:AddLine(lStr, lr, lg, lb, true)
                        end
                    end
                end
            end
        end
        AppendBrandTooltipLines(entry)
        addon.ItemLink.AppendIntegrations(
            GameTooltip, entry.spellId or entry.id, entry.craftedItemId)
        GameTooltip:Show()
        addon.ItemLink.BeginHover(GameTooltip, renderRowTooltip)
        return
    end

    local hasItem = false
    if type(entry.itemLink) == "string" and entry.itemLink:find("|Hitem:") then
        addon.ItemLink.SetItem(GameTooltip, entry.itemLink)
        hasItem = true
    elseif not SetSpellTooltip(GameTooltip, entry.spellId or entry.id) then
        GameTooltip:SetText(entry.name or "", 1, 1, 1, 1, true)
    end
    AppendBrandTooltipLines(entry)
    if not hasItem then
        addon.ItemLink.AppendIntegrations(
            GameTooltip, entry.spellId or entry.id, entry.craftedItemId)
    end
    GameTooltip:Show()
end

function BrowserTab:EnsureDetailPanel(parent)
    if self._detailOuter then return end

    local rp = CreateFrame("Frame", nil, parent)
    rp:SetWidth(DP_W)
    self._detailOuter = rp

    if rp.SetBackdrop then
        rp:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = false, tileSize = 1, edgeSize = 8,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        rp:SetBackdropColor(0, 0, 0, 0.22)
        rp:SetBackdropBorderColor(0.25, 0.25, 0.25, 0.9)
    end

    local ph = rp:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ph:SetPoint("CENTER", rp, "CENTER", 0, 0)
    ph:SetText("|cffaaaaaa>> Select a recipe|r")
    ph:SetJustifyH("CENTER")
    self._dpPH = ph

    local content = CreateFrame("Frame", nil, rp)
    content:SetPoint("TOPLEFT",     rp, "TOPLEFT",     DP_PAD, -DP_PAD)
    content:SetPoint("BOTTOMRIGHT", rp, "BOTTOMRIGHT", -DP_PAD, DP_PAD)
    content:Hide()
    self._dpBody = content

    local hdrBtn = CreateFrame("Button", nil, content)
    hdrBtn:SetPoint("TOPLEFT",  content, "TOPLEFT",  0, 0)
    hdrBtn:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, 0)
    hdrBtn:SetHeight(DP_ICON)
    hdrBtn:RegisterForClicks("AnyUp")
    self._dpHdrBtn = hdrBtn

    local dpIcon = hdrBtn:CreateTexture(nil, "ARTWORK")
    dpIcon:SetSize(DP_ICON, DP_ICON)
    dpIcon:SetPoint("TOPLEFT", hdrBtn, "TOPLEFT", 0, 0)
    dpIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    self._dpIcon = dpIcon

    local dpName = hdrBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dpName:SetPoint("TOPLEFT",  dpIcon, "TOPRIGHT", 4, -2)
    dpName:SetPoint("TOPRIGHT", hdrBtn, "TOPRIGHT", 0, -2)
    dpName:SetWordWrap(true)
    dpName:SetJustifyH("LEFT")
    self._dpName = dpName

    local shopRow = CreateFrame("Frame", nil, content)
    shopRow:SetHeight(DP_ROW)
    shopRow:SetPoint("TOPLEFT",  content, "TOPLEFT",  0, -(DP_ICON + 4))
    shopRow:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(DP_ICON + 4))
    self._dpShopRow = shopRow

    local shopLbl = shopRow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    shopLbl:SetPoint("LEFT", shopRow, "LEFT", 0, 0)
    shopLbl:SetText("|c" .. (addon.BrandColor or "ffFF8000") .. "Shopping List:|r")

    local dpRemove = CreateFrame("Button", nil, shopRow)
    dpRemove:SetSize(14, 14)
    dpRemove:SetPoint("RIGHT", shopRow, "RIGHT", 0, 0)
    local dpRemoveT = dpRemove:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dpRemoveT:SetAllPoints(); dpRemoveT:SetJustifyH("CENTER"); dpRemoveT:SetText("|cFFFF4444x|r")
    self._dpRemove = dpRemove

    local dpPlus = CreateFrame("Button", nil, shopRow)
    dpPlus:SetSize(14, 14)
    dpPlus:SetPoint("RIGHT", dpRemove, "LEFT", -4, 0)
    local dpPlusT = dpPlus:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dpPlusT:SetAllPoints(); dpPlusT:SetJustifyH("CENTER"); dpPlusT:SetText("|cFFFFD100+|r")
    self._dpPlus = dpPlus

    local dpQty = shopRow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dpQty:SetPoint("RIGHT", dpPlus, "LEFT", -4, 0)
    dpQty:SetWidth(20)
    dpQty:SetJustifyH("CENTER")
    self._dpQty = dpQty

    local dpMinus = CreateFrame("Button", nil, shopRow)
    dpMinus:SetSize(14, 14)
    dpMinus:SetPoint("RIGHT", dpQty, "LEFT", -4, 0)
    local dpMinusT = dpMinus:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dpMinusT:SetAllPoints(); dpMinusT:SetJustifyH("CENTER"); dpMinusT:SetText("|cFFFFD100-|r")
    self._dpMinus = dpMinus

    local host = CreateFrame("Frame", nil, content)
    host:SetPoint("TOPLEFT",     shopRow, "BOTTOMLEFT", 0, -4)
    host:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 0)
    self._dpListHost = host
    self._dpList = addon.GUI.ScrollSpeed(self:BuildDetailList(host))
end

local function detailMultiplier(entryId)
    local sl = Ace.db.char.shoppingList[entryId]
    return math.max(1, (sl and sl.quantity) or 0)
end

BrowserTab.DETAIL_SPAN_MINOR = 46
function BrowserTab:BuildDetailList(host)
    local colorOnline  = function() return "|c" .. (addon.ColorOnline  or "ffffffff") end
    local colorOffline = function() return "|c" .. (addon.ColorOffline or "ffaaaaaa") end
    local colorYou     = function() return "|c" .. (addon.ColorYou or addon.BrandColor or "ffDA8CFF") end
    local function isReagent(e) return e.kind == "reagent" end
    local columns = {
            { key = "_icon", width = 14, iconSize = 12, iconTexCoord = true, sortable = false,
              icon = function(e)
                  if not isReagent(e) then return nil end
                  local id = ResolveReagentItemId(e.r)
                  return id and id > 0 and select(10, addon.Item.GetInfo(id)) or nil
              end },
            { key = "name", sortable = false, span = true,
              format = function(_, e)
                  if e.kind == "reagent" then return addon:ResolveReagentName(e.r) end
                  if e.kind == "none" then return "|cffaaaaaa" .. L["NoDataYet"] .. "|r" end
                  if e.kind ~= "crafter" then return "" end
                  local c = e.c
                  local col = c.isYou and colorYou() or (c.online and colorOnline() or colorOffline())
                  return col .. c.name .. "|r"
              end },
            { key = "bankBtn", width = 56, button = true, sortable = false, gapBefore = 4, collapse = true,
              show = function(e) return isReagent(e) and select(2, reagentStock(e.r)) end,
              text = function(e) return addon.Bank.ButtonText(ResolveReagentItemId(e.r)) end,
              tip  = function(e)
                  local body = L["TooltipBankDescGeneric"]
                  local status = addon.Bank.StatusText(ResolveReagentItemId(e.r))
                  if status then body = body .. "\n\n" .. status end
                  return L["TooltipBankTitle"], body
              end,
              onClick = function(e)
                  addon.Bank.ShowRequestDialog(ResolveReagentItemId(e.r), e.r.name or "",
                      ResolveReagentItemLink(e.r))
              end },
            { key = "ahBtn", width = 32, button = true, sortable = false, collapse = true,
              show = function(e) return isReagent(e) and select(3, reagentStock(e.r)) end,
              text = function() return "|cFF88CCFF[AH]|r" end,
              tip  = function() return L["TooltipAHTitle"], L["TooltipAHDescReagent"] end,
              onClick = function(e) addon.AH.SearchFor(e.r.name) end },
            { key = "count", width = 40, align = "RIGHT", sortable = false,
              format = function(_, e)
                  if not isReagent(e) then return "" end
                  return "|cffffffff\195\151" .. (e.r.count or 1) * detailMultiplier(e.entryId) .. "|r"
              end },
    }
    if (addon.W_LOADED_MINOR or 0) < BrowserTab.DETAIL_SPAN_MINOR then
        table.insert(columns, 3, table.remove(columns))
    end
    return addon.W.RowList:New(host, {
        rowHeight      = DP_ROW,
        hoverHighlight = true,
        headerFont     = "GameFontNormalSmall",
        columns        = columns,
        onRowEnter = function(e, _, _, rowFrame)
            if isReagent(e) then
                local link, id = ResolveReagentItemLink(e.r), ResolveReagentItemId(e.r)
                if link or id then
                    addon.Tooltip.Owner(rowFrame)
                    if addon.ItemLink.SetItem(GameTooltip, link, id) then GameTooltip:Show() end
                end
            elseif e.kind == "crafter" and not e.c.isYou then
                addon.Tooltip.Owner(rowFrame)
                GameTooltip:SetText(e.c.name, 1, 1, 1, 1, true)
                GameTooltip:AddLine(L["TooltipWhisperRightClick"], 0.7, 0.7, 0.7, true)
                GameTooltip:Show()
            end
        end,
        onRowLeave = function()
            addon.ItemLink.EndHover(GameTooltip)
            GameTooltip:Hide()
        end,
        onRowClick = function(e, _, _, button, rowFrame)
            if isReagent(e) then
                if button == "LeftButton" then
                    addon.ItemLink.Click(ResolveReagentItemLink(e.r))
                end
            elseif e.kind == "crafter" and not e.c.isYou and button == "RightButton" then
                local charKey, shortName = e.c.charKey or e.c.name, e.c.name
                local openWhisper = addon.UI.OpenWhisper
                if Menu and Menu.CreateContextMenu then
                    Menu.CreateContextMenu(rowFrame, function(_, root)
                        root:CreateTitle(shortName)
                        root:CreateButton(shortName, function() openWhisper(charKey) end)
                    end)
                else
                    openWhisper(charKey)
                end
            end
        end,
    })
end

function BrowserTab:DetailRows(entry)
    local rows = {}
    local reagents = entry.reagents or {}
    if #reagents > 0 then
        rows[#rows + 1] = { _header = L["CraftReagents"] }
        for _, r in ipairs(reagents) do
            rows[#rows + 1] = { kind = "reagent", r = r, entryId = entry.id }
        end
    end
    rows[#rows + 1] = { _header = L["DetailKnownBy"] }
    local crafters = entry.crafters or {}
    if #crafters == 0 then
        rows[#rows + 1] = { kind = "none" }
    end
    for _, c in ipairs(crafters) do
        rows[#rows + 1] = { kind = "crafter", c = c }
    end
    return rows
end

function BrowserTab:DrawDetail(entry)
    self:EnsureDetailPanel(
        self._container and self._container.content or UIParent)
    self._selectedEntry = entry
    self:SyncListSelection()

    self._dpPH:Hide()
    self._dpBody:Show()

    self._dpIcon:SetTexture(entry.icon)
    local titleColor = type(entry.itemLink) == "string" and entry.itemLink:match("|c(ff%x%x%x%x%x%x)|H") or "ffffd100"
    local suffix = entry.unconfirmed and addon.ItemLink.UnconfirmedRowSuffix(true) or ""
    self._dpName:SetText("|c" .. titleColor .. entry.name .. "|r" .. suffix)

    self._dpHdrBtn:SetScript("OnEnter", function()
        addon.Tooltip.Owner(self._dpHdrBtn)
        local link = ResolveRecipeLink(entry)
        local sid  = link and tonumber(link:match("|Hspell:(%d+)"))
        if link and link:find("|Hitem:") then
            GameTooltip:SetHyperlink(link)
        elseif not SetSpellTooltip(GameTooltip, sid or entry.spellId or entry.id) then
            GameTooltip:SetText(entry.name or "", 1, 1, 1, 1, true)
        end
        AppendBrandTooltipLines(entry)
        GameTooltip:Show()
    end)
    self._dpHdrBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self._dpHdrBtn:SetScript("OnClick", function(_, btn)
        if btn == "LeftButton" then
            addon.ItemLink.Click(ResolveRecipeLink(entry))
        end
    end)

    local function RefreshQty()
        local qty = (Ace.db.char.shoppingList[entry.id]
                    and Ace.db.char.shoppingList[entry.id].quantity) or 0
        self._dpQty:SetText(tostring(qty))
        if self._dpList and self._selectedEntry and self._selectedEntry.id == entry.id then
            self._dpList:Refresh()
        end
    end
    RefreshQty()

    self._dpMinus:SetScript("OnClick", function()
        local sl = Ace.db.char.shoppingList
        if sl[entry.id] then
            sl[entry.id].quantity = sl[entry.id].quantity - 1
            if sl[entry.id].quantity <= 0 then sl[entry.id] = nil end
        end
        RefreshQty()
        self:RefreshShoppingList()
    end)
    self._dpPlus:SetScript("OnClick", function()
        local sl = Ace.db.char.shoppingList
        if sl[entry.id] then
            sl[entry.id].quantity    = sl[entry.id].quantity + 1
            sl[entry.id].name        = entry.name
            sl[entry.id].icon        = entry.icon
            sl[entry.id].itemLink    = entry.itemLink
            sl[entry.id].reagents    = entry.reagents
        else
            sl[entry.id] = { name = entry.name, quantity = 1,
                             icon = entry.icon, itemLink = entry.itemLink,
                             reagents = entry.reagents }
        end
        RefreshQty()
        self:RefreshShoppingList()
    end)
    self._dpRemove:SetScript("OnClick", function()
        Ace.db.char.shoppingList[entry.id] = nil
        RefreshQty()
        self:RefreshShoppingList()
    end)

    self._dpList:SetData(self:DetailRows(entry))
end

function BrowserTab:ClearDetail()
    if not self._detailOuter then return end
    if self._dpBody then self._dpBody:Hide() end
    if self._dpPH  then self._dpPH:Show() end
    self._selectedEntry = nil
    self:SyncListSelection()
end

addon.GUI.SetAHRefresh("browser", function()
    if BrowserTab._slSection then
        BrowserTab:FillShoppingListSection(BrowserTab._slSection)
    end
    if BrowserTab._selectedEntry then
        BrowserTab:DrawDetail(BrowserTab._selectedEntry)
    end
end)

do
    local rewarmTimer
    local burstStart
    local DEBOUNCE = 5
    local MAX_WAIT = 10
    local function fireWarm()
        rewarmTimer = nil
        burstStart  = nil
        BrowserTab:Warm()
    end
    local function scheduleRewarm()
        burstStart = burstStart or GetTime()
        if rewarmTimer then rewarmTimer:Cancel() end
        if GetTime() - burstStart >= MAX_WAIT then
            fireWarm()
        else
            rewarmTimer = C_Timer.NewTimer(DEBOUNCE, fireWarm)
        end
    end
    C_Timer.After(8, function() BrowserTab:Warm() end)
    addon.RegisterCallback(BrowserTab, "GUILD_DATA_UPDATED", function(_event, _charKey, scopes)
        if type(scopes) == "table" and next(scopes)
           and not (scopes.recipes or scopes.altgroups or scopes.roster) then
            return
        end
        scheduleRewarm()
    end)

    local rosterRefreshTimer
    local function browserVisible()
        local mw = addon.MainWindow
        return mw and mw.activeTab == "browser"
            and mw.frame and mw.frame.frame and mw.frame.frame:IsShown()
    end
    local function scheduleRosterRefresh()
        if rosterRefreshTimer or not browserVisible() then return end
        rosterRefreshTimer = C_Timer.NewTimer(2, function()
            rosterRefreshTimer = nil
            if not browserVisible() then return end
            BrowserTab:InvalidateCache()
            if addon.MainWindow.QueueRefresh then addon.MainWindow:QueueRefresh() end
        end)
    end
    local rosterHooked = false
    local function hookRoster()
        if rosterHooked then return true end
        local GR = addon.Scanner and addon.Scanner.GuildRoster
        if not (GR and GR.RegisterCallback) then return false end
        rosterHooked = true
        GR.RegisterCallback(BrowserTab, "OnMemberOnline",  scheduleRosterRefresh)
        GR.RegisterCallback(BrowserTab, "OnMemberOffline", scheduleRosterRefresh)
        return true
    end
    if not hookRoster() then
        C_Timer.After(8, hookRoster)
    end
end
