local _, addon = ...
local AceGUI = LibStub("AceGUI-3.0")
local L      = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local CraftingTab = {}
addon.CraftingTab = CraftingTab

CraftingTab.WINDOW_SIZE = { minWidth = 820, minHeight = 540 }

local ROW_HEIGHT = 16
local SKILL_W    = 104
local COUNT_W    = 48

local DETAIL_H    = 120
local QUEUE_W     = 250
local QROW_H      = 18
local Q_TITLE_H   = 24
local Q_FOOTER_H  = 32
local Q_PAD       = 8
local GAP         = 8
local PANEL_GAP   = 4

CraftingTab._search   = ""
CraftingTab._haveOnly = false
CraftingTab._selIndex = nil
CraftingTab._selId    = nil
CraftingTab._qty      = 1
CraftingTab._sortCol  = nil
CraftingTab._sortAsc  = true

local function Brand(text) return addon.UI.Brand(text) end
local function Color(hex, text) return "|c" .. hex .. text .. "|r" end
local function PriceSourceTag(src)
    if not (src and addon.Price and addon.Price.GetSourceColor) then return "" end
    local short = {
        ["scan"] = "SCAN",
        ["auctionator"] = "AUC",
        ["auctioneer"] = "AUCN",
        ["tsm"] = "TSM",
        ["auctionator-vendor"] = "AUC-V",
        ["merchant"] = "VEND",
        ["vendor-static"] = "VEND",
        ["vendor-sell-client"] = "SELL",
        ["vendor-sell-static"] = "SELL",
    }
    local col = addon.Price.GetSourceColor(src)
    return " " .. "|c" .. col .. "[" .. (short[src] or src) .. "]|r"
end

local Ace = addon.lib
local _craftGetProf, _craftSetProf = addon.GUI.PersistentChoice("char", "craftSelProf", nil)
local function savedProf() return _craftGetProf() end
local function setSavedProf(name) _craftSetProf(name) end

local function findProf(professions, name)
    for _, p in ipairs(professions) do
        if p.name == name then return p end
    end
end

local function findProfById(professions, profId)
    if not profId then return nil end
    for _, p in ipairs(professions) do
        if p.profId == profId then return p end
    end
end

local function activeProfession(professions, info)
    if info then return info.name end
    local saved = savedProf()
    for _, p in ipairs(professions) do
        if p.name == saved then return saved end
    end
    return professions[1] and professions[1].name or nil
end

function CraftingTab:TabOpenEntry()
    local Engine = addon.CraftingEngine
    if not (Engine and Engine.UsesModernAPI and Engine:UsesModernAPI()) then return nil end
    if self._pendingSelect or Engine:GetOpenInfo() then return nil end
    if (InCombatLockdown and InCombatLockdown())
       or (UnitAffectingCombat and UnitAffectingCombat("player")) then return nil end
    local professions = Engine:GetKnownProfessions()
    local active = activeProfession(professions, nil)
    return active and findProf(professions, active) or nil
end

function CraftingTab:OpenBeforeDraw()
    if self._secureTabClick then
        self._secureTabClick = nil
        self._autoOpenOnUserNav = nil
        return
    end
    local entry = self:TabOpenEntry()
    if not entry then return end
    self._autoOpenOnUserNav = nil
    local _, why = addon.CraftingEngine:OpenProfession(entry.castName or entry.name, "tab-early")
    self._earlyBlocked = (why == "blocked")
end

function CraftingTab:CraftingTabFrame()
    local tg = addon.MainWindow and addon.MainWindow.tabs
    for _, tab in ipairs(tg and tg.tabs or {}) do
        if tab.value == "crafting" and tab:IsShown() then return tab end
    end
    return nil
end

local function tabOverlayWanted()
    local mw = addon.MainWindow
    local Engine = addon.CraftingEngine
    local tab = CraftingTab:CraftingTabFrame()
    if not (tab and mw and mw.frame and mw.activeTab ~= "crafting"
            and Engine and Engine.UsesModernAPI and Engine:UsesModernAPI()) then
        return false
    end
    local btn = CraftingTab._tabOverlay
    if btn and not CraftingTab:LibraryFitsOverlay() then btn:SetSize(tab:GetWidth(), tab:GetHeight()) end
    return true
end

function CraftingTab:LibraryFitsOverlay()
    local minors = LibStub and LibStub.minors
    return ((minors and minors["LibAceGUIWidgets-1.0"]) or 0) >= 60
end

function CraftingTab:TabOverlayPreClick(btn)
    self._tabSecureEntry = nil
    if InCombatLockdown and InCombatLockdown() then return end
    local entry = self:TabOpenEntry()
    if entry then
        btn:SetAttribute("type", "spell")
        btn:SetAttribute("spell", entry.castName or entry.name)
        local Engine = addon.CraftingEngine
        Engine:ClaimNextShow()
        Engine._ownOpenAt = GetTime and GetTime() or nil
    else
        btn:SetAttribute("type", nil)
        btn:SetAttribute("spell", nil)
    end
    self._tabSecureEntry = entry
end

function CraftingTab:TabOverlayPostClick(btn)
    local entry = self._tabSecureEntry
    self._tabSecureEntry = nil
    if not (InCombatLockdown and InCombatLockdown()) then
        btn:SetAttribute("type", nil)
        btn:SetAttribute("spell", nil)
    end
    if entry then
        local Engine = addon.CraftingEngine
        local rec = Engine:_LogOpenAttempt("tab-secure", entry.profId)
        rec.result = "secure cast " .. tostring(entry.castName or entry.name)
        addon:DebugPrint("Crafting: " .. Engine:_FormatOpenAttempt(rec))
        self._secureTabClick = true
    end
    local tg = addon.MainWindow and addon.MainWindow.tabs
    if tg then
        if PlaySound then PlaySound(841) end
        tg:SelectTab("crafting")
    end
    self._secureTabClick = nil
end

local function forwardTabHover(lock)
    return function()
        local tab = CraftingTab:CraftingTabFrame()
        if not tab then return end
        if lock then tab:LockHighlight() else tab:UnlockHighlight() end
    end
end

function CraftingTab:AdoptTabOverlay(btn)
    if not self:LibraryFitsOverlay() then btn:SetAlpha(0) end
    btn:SetScript("OnEnter", forwardTabHover(true))
    btn:SetScript("OnLeave", forwardTabHover(false))
    self._tabOverlay = btn
    btn:Sync()
    return btn
end

function CraftingTab:AttachTabOverlay()
    local Engine = addon.CraftingEngine
    if not (Engine and Engine.UsesModernAPI and Engine:UsesModernAPI()) then return nil end
    if not (addon.W and addon.W.CreateSecureOverlayButton) then return nil end
    local tab = self:CraftingTabFrame()
    if not tab then return nil end
    if self._tabOverlayPending then return nil end
    local btn = addon.W:CreateSecureOverlayButton(tab, {
        name      = "TOGPMCraftingTabButton",
        clicks    = "up",
        invisible = true,
        fit       = true,
        width     = tab:GetWidth(),
        height    = tab:GetHeight(),
        point     = "TOPRIGHT",
        x         = 0,
        y         = 0,
        isWanted  = tabOverlayWanted,
        preClick  = function(b) CraftingTab:TabOverlayPreClick(b) end,
        postClick = function(b) CraftingTab:TabOverlayPostClick(b) end,
        onCreate  = function(b)
            CraftingTab._tabOverlayPending = nil
            CraftingTab:AdoptTabOverlay(b)
        end,
    })
    if not btn then
        self._tabOverlayPending = true
        return nil
    end
    return self:AdoptTabOverlay(btn)
end

function CraftingTab:SyncTabOverlay()
    if self._tabOverlay then self._tabOverlay:Sync() end
end

function CraftingTab:Draw(container)
    container:SetLayout("Flow")
    self._container = container

    local Engine = addon.CraftingEngine
    local professions = Engine and Engine:GetKnownProfessions() or {}
    local info = Engine and Engine:GetOpenInfo() or nil

    local toolbar = AceGUI:Create("SimpleGroup")
    toolbar:SetLayout("Flow")
    toolbar:SetFullWidth(true)
    container:AddChild(toolbar)

    if #professions == 0 then
        local lbl = AceGUI:Create("Label")
        lbl:SetFullWidth(true)
        lbl:SetText(Brand(L["CraftNoProfessions"]))
        container:AddChild(lbl)
        return
    end

    local active = activeProfession(professions, info)

    local pend      = self._pendingSelect
    local pendEntry = pend and findProfById(professions, pend.profId) or nil
    if pend and pend.profId and not pendEntry then
        self._pendingSelect = nil
        if not self._pendingNotified then
            self._pendingNotified = true
            addon:Print(L["ProfitCraftNotKnownHere"])
        end
    elseif pendEntry then
        active = pendEntry.name
        setSavedProf(pendEntry.name)
    end

    local allowAuto = self._autoOpenOnUserNav
    self._autoOpenOnUserNav = nil
    local inCombat  = (InCombatLockdown and InCombatLockdown())
                      or (UnitAffectingCombat and UnitAffectingCombat("player"))

    if allowAuto and pendEntry and info and info.profId ~= pendEntry.profId and not inCombat then
        if Engine then Engine:OpenProfession(pendEntry.castName or pendEntry.name, "jump") end
    end

    local profItems = {}
    for _, p in ipairs(professions) do
        profItems[#profItems + 1] = { value = p.name, text = ("%s (%d/%d)"):format(p.name, p.rank, p.max) }
    end
    addon.GUI.ToolbarDropdown(self, "prof", toolbar, {
        width    = 230,
        items    = function() return profItems end,
        value    = active,
        onChange = function(name)
            setSavedProf(name)
            if not (info and info.name == name) then
                if Ace.db and Ace.db.profile and Ace.db.profile.clearQueueOnProfSwitch
                   and addon.CraftQueue then
                    addon.CraftQueue:Clear()
                end
                local p = findProf(professions, name)
                if Engine then Engine:OpenProfession(p and p.castName or name, "dropdown") end
            end
        end,
        tipTitle = L["CraftColRecipe"],
        tipBody  = L["CraftProfessionDesc"],
    })

    if not info then
        local activeEntry = active and findProf(professions, active) or nil
        if Engine and not Engine:HasTradeSkillAPI() then
            local note = AceGUI:Create("Label")
            note:SetFullWidth(true)
            note:SetText("\n" .. Color("ffffffff", L["CraftUnsupportedClient"]))
            container:AddChild(note)
            return
        end
        local blocked = self._earlyBlocked
        self._earlyBlocked = nil
        if allowAuto and Engine and activeEntry and not inCombat then
            local _, why = Engine:OpenProfession(activeEntry.castName or active, "tab")
            blocked = (why == "blocked")
        end

        local prompt = AceGUI:Create("Label")
        prompt:SetFullWidth(true)
        prompt:SetText("\n" .. Color("ffffffff",
            L[blocked and "CraftOpenBlocked" or "CraftOpenToView"]:format(active or "")))
        container:AddChild(prompt)
        if Engine and Engine:UsesModernAPI() then return end

        local openBtn = AceGUI:Create("Button")
        openBtn:SetWidth(220)
        openBtn:SetText(L["CraftOpenButton"]:format(active or ""))
        openBtn:SetCallback("OnClick", function()
            if activeEntry then Engine:OpenProfession(activeEntry.castName or active, "button") end
        end)
        container:AddChild(openBtn)
        return
    end

    addon.GUI.ToolbarSearch(toolbar, {
        width     = 165,
        text      = self._search or "",
        onChanged = function(text)
            self._search = text or ""
            self:FillList()
        end,
        tipTitle  = L["SearchPlaceholder"],
        tipBody   = L["CraftSearchDesc"],
    })

    addon.GUI.ToolbarCheckbox(self, "haveOnly", toolbar, {
        width    = 130,
        label    = L["CraftHaveMaterials"],
        get      = function() return self._haveOnly and true or false end,
        set      = function(val)
            self._haveOnly = val and true or false
            self:FillList()
        end,
        tipTitle = L["CraftHaveMaterials"],
        tipBody  = L["CraftHaveMaterialsDesc"],
    })

    local blizBtn = AceGUI:Create("Button")
    blizBtn:SetText(L["CraftBlizzardUI"])
    blizBtn:SetWidth(80)
    blizBtn:SetCallback("OnClick", function()
        if Engine then Engine:ShowDefaultUI() end
    end)
    toolbar:AddChild(blizBtn)

    if not addon.W then return end

    local host = self:EnsureDock()
    local cc = container.content or container.frame
    host:SetParent(cc)
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", toolbar.frame, "BOTTOMLEFT", 0, -4)
    host:SetPoint("BOTTOMRIGHT", cc, "BOTTOMRIGHT", 0, 0)
    host:Show()
    addon.W:AttachRawFrames(toolbar, host)
    if self._dpCraft then self._dpCraft:SetPanel(self._detailPanel) end
    self._listLive = true
    addon.W:OnWidgetRelease(toolbar, "togpm:craftList", function()
        self._listLive = nil
        self._rows = nil
        GameTooltip:Hide()
    end)

    local saved = addon.GUI.ListScroll.Get("crafting")
    self._list:SetSort(self._sortCol, not self._sortAsc)
    self:FillList(saved)
    self:RefreshDetail()
    self:RefreshQueue()
end

function CraftingTab:EnsureDock()
    local dock = self._dock
    if not dock then
        local host = CreateFrame("Frame", nil, UIParent)
        self._dockHost = host
        dock = addon.W:NewDockLayout(host, { right = QUEUE_W + GAP, bottom = "auto", minCenter = 200 })
        self._dock = dock
        self._list = addon.GUI.ScrollSpeed(self:BuildList(dock.center))
    end
    if not self._detailPanel then
        self:BuildDetailPanel(dock.bottom)
        self._detailPanel:SetPoint("TOPLEFT", dock.bottom, "TOPLEFT", 0, -PANEL_GAP)
        self._detailPanel:SetPoint("BOTTOMRIGHT", dock.bottom, "BOTTOMRIGHT", 0, PANEL_GAP)
    end
    if not self._queuePanel then
        self:BuildQueuePanel(dock.right)
        self._queuePanel:SetPoint("TOPLEFT", dock.right, "TOPLEFT", GAP, 0)
        self._queuePanel:SetPoint("BOTTOMRIGHT", dock.right, "BOTTOMRIGHT", 0, 0)
    end
    self._detailPanel:Show()
    self._queuePanel:Show()
    self:ApplyDetailHeight()
    return self._dockHost
end

function CraftingTab:ApplyDetailHeight()
    if self._dock then
        self._dock:SetBottomHeight((self._detailH or DETAIL_H) + 2 * PANEL_GAP)
    end
end

function CraftingTab:OnSortChanged(key, desc)
    self._sortCol = key
    self._sortAsc = not desc
    self:FillList()
end

function CraftingTab:SyncListSelection()
    local list, idx = self._list, self._selIndex
    if not list then return end
    if idx then
        list:SetSelected(function(e) return e.kind == "recipe" and e.index == idx end)
    else
        list:SetSelected(nil)
    end
end

function CraftingTab:BuildList(parent)
    local diffMap = function()
        return (addon.CraftingEngine and addon.CraftingEngine.DIFFICULTY_COLOR) or {}
    end
    return addon.W.RowList:New(parent, {
        rowHeight      = ROW_HEIGHT,
        hoverHighlight = true,
        externalSort   = true,
        sortCycle      = "three",
        isHeader       = function(e) return e.kind == "header" and e.name end,
        onSortChanged  = function(key, desc) self:OnSortChanged(key, desc) end,
        onScroll       = function(_, offset) addon.GUI.ListScroll.Set("crafting", offset) end,
        columns = {
            { key = "_icon", width = 14, iconSize = 14, iconTexCoord = true, sortable = false,
              icon = function(e) return e.icon or 134400 end },
            { key = "name", header = L["CraftColRecipe"], headerTip = L["CraftSortHint"],
              format = function(v, e)
                  local selected = e.index ~= nil and e.index == self._selIndex
                  return Color(selected and "ffffffff" or (diffMap()[e.difficulty] or "ffffffff"), v or "")
              end },
            { key = "skill", header = L["CraftColSkill"], width = SKILL_W, headerTip = L["CraftSortHint"],
              format = function(_, e) return addon.FormatSkillTiers(e.tiers, e.requiredSkill, e.recipeId) end },
            { key = "craft", header = L["CraftColCount"], width = COUNT_W, align = "RIGHT",
              headerTip = L["CraftSortHint"],
              format = function(_, e)
                  if e.num and e.num > 0 then return Color("ff40c040", tostring(e.num)) end
                  return Color("ff808080", "0")
              end },
        },
        onRowClick = function(e, _, _, button)
            if button ~= "LeftButton" or e.kind ~= "recipe" then return end
            if addon.ItemLink.Click(e.link) then return end
            self._selIndex = e.index
            self._selId    = e.recipeId
            self._qty      = 1
            self:SyncListSelection()
            self:RefreshDetail()
        end,
    })
end

function CraftingTab:ShowItemTooltip(anchorFrame, index, link, recipeId)
    addon.Tooltip.Owner(anchorFrame)
    local Engine = addon.CraftingEngine
    local info = Engine and Engine:GetOpenInfo()
    if link and GameTooltip.SetHyperlink then
        addon.ItemLink.SetItem(GameTooltip, link)
    elseif info and info.isCraftWindow and GameTooltip.SetCraftItem then
        GameTooltip:SetCraftItem(index)
    elseif Engine and Engine:UsesModernAPI() then
        if GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(index) end
    elseif GameTooltip.SetTradeSkillItem then
        GameTooltip:SetTradeSkillItem(index)
    end
    addon.ItemLink.AppendRecipeBlocks(GameTooltip, info and info.profId, recipeId)
    GameTooltip:Show()
end

local function passesFilter(self, e)
    if self._haveOnly and (e.num or 0) <= 0 then return false end
    if self._search and self._search ~= "" then
        local hay = e.name:lower()
        if e.effect then hay = hay .. " " .. e.effect:lower() end
        local cid = e.link and tonumber(e.link:match("item:(%d+)"))
        local tt  = cid and addon:GetItemTooltipSearchText(cid)
        if tt then hay = hay .. " " .. tt end
        hay = addon.SearchFold(hay)
        for term in addon.SearchFold(self._search):gmatch("%S+") do
            if not hay:find(term, 1, true) then return false end
        end
    end
    return true
end

local function comparator(col, asc)
    return function(a, b)
        local av, bv
        if col == "skill" then av, bv = a.requiredSkill or 0, b.requiredSkill or 0
        elseif col == "craft" then av, bv = a.num or 0, b.num or 0
        else av, bv = a.name:lower(), b.name:lower() end
        if av == bv then return a.name:lower() < b.name:lower() end
        if asc then return av < bv else return av > bv end
    end
end

CraftingTab._passesFilter      = passesFilter
CraftingTab._comparator        = comparator
CraftingTab._findProf          = findProf
CraftingTab._findProfById      = findProfById
CraftingTab._activeProfession  = activeProfession
CraftingTab._PriceSourceTag    = PriceSourceTag

function CraftingTab:FillList(restoreOffset)
    local list = self._list
    if not (list and self._listLive) then return end

    local Engine  = addon.CraftingEngine
    local entries = Engine and Engine:GetRecipeList() or {}
    local rows

    if self._sortCol then
        rows = {}
        for _, e in ipairs(entries) do
            if e.kind == "recipe" and passesFilter(self, e) then rows[#rows + 1] = e end
        end
        table.sort(rows, comparator(self._sortCol, self._sortAsc))
    else
        rows = {}
        local pendingHeader = nil
        for _, e in ipairs(entries) do
            if e.kind == "header" then
                pendingHeader = e.name
            elseif e.kind == "recipe" and passesFilter(self, e) then
                if pendingHeader then
                    rows[#rows + 1] = { kind = "header", name = pendingHeader }
                    pendingHeader = nil
                end
                rows[#rows + 1] = e
            end
        end
    end
    self._rows = rows

    list:SetData(rows, true)
    if restoreOffset then list:SetScrollOffset(restoreOffset) end
    self:SyncListSelection()

    self:TrySelectPending()
end

function CraftingTab:RequestSelect(profId, recipeId)
    if not recipeId then return end
    self._pendingSelect   = { profId = profId, recipeId = recipeId }
    self._pendingNotified  = nil
    self._search   = ""
    self._haveOnly = false
    if C_Timer and C_Timer.After then
        local token = self._pendingSelect
        C_Timer.After(3, function()
            if self._pendingSelect == token then self._pendingSelect = nil end
        end)
    end
end

function CraftingTab:TrySelectPending()
    local pend = self._pendingSelect
    if not (pend and self._rows and self._listLive) then return end

    local Engine = addon.CraftingEngine
    local info = Engine and Engine:GetOpenInfo() or nil
    if not info then return end
    if pend.profId and info.profId and pend.profId ~= info.profId then return end

    for _, e in ipairs(self._rows) do
        if e.kind == "recipe"
           and (e.recipeId == pend.recipeId
                or addon:CanonicalRecipeId(info.profId, e.recipeId) == pend.recipeId) then
            self._selIndex      = e.index
            self._selId         = e.recipeId
            self._qty           = 1
            self._pendingSelect = nil
            self:SyncListSelection()
            self._list:ScrollToEntry(e, { context = 2, ifNeeded = true })
            self:RefreshDetail()
            return
        end
    end

    if #self._rows > 0 then
        self._pendingSelect = nil
        if not self._pendingNotified then
            self._pendingNotified = true
            addon:Print(L["ProfitCraftNotKnownHere"])
        end
    end
end

local DCTRL_W    = 230
local DREAG_H    = 13
local DREAG_TOP  = 24
local DCTRL_BOT  = 114
local DREQ_GAP   = 4
local DREQ_POLL  = 0.5
local DREAG_COST_W = 132

local function rawTip(frame, getTitle, getDesc)
    frame:SetScript("OnEnter", function()
        addon.Tooltip.Owner(frame)
        GameTooltip:SetText(getTitle(), 1, 1, 1, 1, true)
        local d = getDesc and getDesc()
        if d then GameTooltip:AddLine(d, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function headerTip(fs, right, width, title, desc)
    local hit = CreateFrame("Frame", nil, fs:GetParent())
    hit:SetPoint(right and "TOPRIGHT" or "TOPLEFT", fs, right and "TOPRIGHT" or "TOPLEFT", 0, 2)
    hit:SetSize(width or math.max(20, (fs:GetStringWidth() or 60) + 4), 16)
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", function()
        addon.Tooltip.Owner(hit)
        GameTooltip:SetText(title, 1, 1, 1, 1, true)
        if desc then GameTooltip:AddLine(desc, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return hit
end

function CraftingTab:SetQty(n)
    self._qty = math.max(1, math.floor(n or 1))
    if self._dpStepper then self._dpStepper:SetValue(self._qty) end
end

local function ReagentLink(r)
    return r.link or r.itemLink
end

function CraftingTab:BuildReagentList(host)
    return addon.W.RowList:New(host, {
        rowHeight  = DREAG_H,
        fitContent = true,
        headerFont = "GameFontNormalSmall",
        columns = {
            { key = "_icon", width = 14, iconSize = 12, iconTexCoord = true, sortable = false,
              icon = function(e) return e.r.texture or 134400 end },
            { key = "name", header = L["CraftReagents"], headerTip = L["CraftReagentsDesc"], sortable = false,
              format = function(_, e)
                  local name = addon:ResolveReagentName(e.r)
                  return Color("ffa0a0a0", e.need .. "x ") .. (name ~= "" and name or "?")
              end },
            { key = "cost", width = DREAG_COST_W, align = "RIGHT", sortable = false,
              header = L["CraftColCostHdr"], headerTip = L["CraftColCostHdrDesc"],
              format = function(_, e) return e.costText end },
            { key = "bankBtn", width = 54, button = true, sortable = false, gapBefore = 4,
              show = function(e)
                  local id = e.r.itemId
                  return id and addon.Bank and addon.Bank.GetStock and addon.Bank.GetStock(id) > 0
              end,
              text = function(e) return addon.Bank.ButtonText(e.r.itemId) end,
              tip  = function(e)
                  local body = L["CraftBankReagentDesc"]
                  local status = addon.Bank.StatusText(e.r.itemId)
                  if status then body = body .. "\n\n" .. status end
                  return L["TooltipBankTitle"], body
              end,
              onClick = function(e)
                  if addon.Bank.ShowRequestDialog then
                      addon.Bank.ShowRequestDialog(e.r.itemId, addon:ResolveReagentName(e.r), ReagentLink(e.r))
                  end
              end },
            { key = "ahBtn", width = 30, button = true, sortable = false,
              show = function(e)
                  local id = e.r.itemId
                  local listings = id and addon.AH and addon.AH.GetListingsFor and addon.AH.GetListingsFor(id)
                  return listings and (listings.count or 0) > 0 or false
              end,
              text = function() return "|cFF88CCFF[AH]|r" end,
              tip  = function() return L["TooltipAHTitle"], L["CraftAHReagentDesc"] end,
              onClick = function(e)
                  if addon.AH.SearchFor then addon.AH.SearchFor(addon:ResolveReagentName(e.r)) end
              end },
            { key = "cnt", width = 60, align = "RIGHT", sortable = false, gapBefore = 2,
              format = function(_, e) return e.cntText end },
        },
        onRowEnter = function(e, _, _, rowFrame)
            local link = ReagentLink(e.r)
            if not link then return end
            addon.Tooltip.Owner(rowFrame)
            addon.ItemLink.SetItem(GameTooltip, link)
            GameTooltip:Show()
        end,
        onRowLeave = function()
            addon.ItemLink.EndHover(GameTooltip)
            GameTooltip:Hide()
        end,
        onRowClick = function(e, _, _, button)
            if button == "LeftButton" then addon.ItemLink.Click(ReagentLink(e.r)) end
        end,
    })
end

local function controlsWidth()
    local W = addon.W
    return (W and W.ScaledSize) and W:ScaledSize(DCTRL_W) or DCTRL_W
end

function CraftingTab:ApplyControlsWidth()
    local w, panel = controlsWidth(), self._detailPanel
    if not panel then return end
    if self._dpCost then
        self._dpCost:ClearAllPoints()
        self._dpCost:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -(w + 16), -8)
    end
    local host = self._dpReagHost
    if host then
        host:ClearAllPoints()
        host:SetPoint("TOPLEFT",  panel, "TOPLEFT",  10,         -DREAG_TOP)
        host:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -(w + 14),  -DREAG_TOP)
    end
    self:SyncCraftButton()
end

function CraftingTab:BuildDetailPanel(parent)
    local panel = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if panel.SetBackdrop then
        panel:SetBackdrop({
            bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        panel:SetBackdropColor(0, 0, 0, 0.4)
    end
    self._detailPanel = panel

    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hint:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -12)
    hint:SetText(L["CraftSelectRecipe"])
    self._dpHint = hint

    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -6)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    self._dpIcon = icon

    local nameBtn = CreateFrame("Button", nil, panel)
    nameBtn:SetPoint("LEFT", icon, "RIGHT", 5, 0)
    nameBtn:SetPoint("TOP", panel, "TOP", 0, -5)
    nameBtn:SetSize(240, 16)
    local nameFS = nameBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    nameFS:SetPoint("LEFT")
    nameFS:SetJustifyH("LEFT")
    nameBtn._fs = nameFS
    nameBtn:SetScript("OnEnter", function()
        local sel = CraftingTab._dpSel
        if sel then CraftingTab:ShowItemTooltip(nameBtn, sel.index, sel.link, sel.recipeId) end
    end)
    nameBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    nameBtn:SetScript("OnClick", function()
        local sel = CraftingTab._dpSel
        if sel then addon.ItemLink.Click(sel.link) end
    end)
    self._dpNameBtn = nameBtn

    local miss = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    miss:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -(DCTRL_W + 16), -26)
    miss:SetJustifyH("RIGHT")
    miss:SetText(Color("ffff4040", L["CraftMissingMaterials"]))
    self._dpMiss = miss
    headerTip(miss, true, nil, L["CraftMissingMaterials"], L["CraftMissingMaterialsDesc"])

    local cost = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cost:SetJustifyH("RIGHT")
    self._dpCost = cost
    headerTip(cost, true, 110, L["CraftCostLabel"], L["CraftCostDesc"])

    local host = CreateFrame("Frame", nil, panel)
    host:SetHeight(1)
    self._dpReagHost = host
    self:ApplyControlsWidth()
    local W = addon.W
    if W and W.OnScaleChanged and not self._ctrlScaleHooked then
        self._ctrlScaleHooked = true
        W:OnScaleChanged(self, function(_, _, owner) owner:ApplyControlsWidth() end)
    end
    self._dpReagList = addon.GUI.ScrollSpeed(self:BuildReagentList(host))
    self._dpMiss:ClearAllPoints()
    self._dpMiss:SetPoint("RIGHT", host, "TOPRIGHT", -20,
        -((self._dpReagList.headerHeight or 20) / 2))

    local req = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    req:SetPoint("TOPLEFT",  host, "BOTTOMLEFT",  0, -DREQ_GAP)
    req:SetPoint("TOPRIGHT", host, "BOTTOMRIGHT", 0, -DREQ_GAP)
    req:SetJustifyH("LEFT")
    req:Hide()
    self._dpReq = req
    local elapsed = 0
    panel:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < DREQ_POLL then return end
        elapsed = 0
        if CraftingTab._dpSel and req:IsShown() then CraftingTab:RefreshRequirements() end
    end)

    local CR, CW = 12, DCTRL_W - 12

    self._dpCraftRight, self._dpCraftY, self._dpCraftW = CR, -34, CW
    self._dpCraft = nil
    self:EnsureCraftButton()

    local queueBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    queueBtn:SetSize(CW, 24)
    queueBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -CR, -90)
    queueBtn:SetText(L["CraftQueueButton"])
    queueBtn:SetScript("OnClick", function()
        local sel = CraftingTab._dpSel
        local info = addon.CraftingEngine and addon.CraftingEngine:GetOpenInfo()
        if sel and info and addon.CraftQueue then
            addon.CraftQueue:Add(info.profId, sel.recipeId, CraftingTab._qty or 1)
        end
    end)
    rawTip(queueBtn, function() return L["CraftQueueButton"] end, function() return L["CraftQueueDesc"] end)
    self._dpQueue = queueBtn

    local craftMaxBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    craftMaxBtn:SetSize(CW, 24)
    craftMaxBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -CR, -62)
    craftMaxBtn:SetText(L["CraftMaxButton"])
    craftMaxBtn:SetScript("OnClick", function()
        local sel  = CraftingTab._dpSel
        local info = addon.CraftingEngine and addon.CraftingEngine:GetOpenInfo()
        if sel and info and addon.CraftQueue then
            local maxQ = math.max(1, sel.num or 1)
            CraftingTab:SetQty(maxQ)
            addon.CraftQueue:Add(info.profId, sel.recipeId, maxQ)
            addon.CraftQueue:CraftNext()
        end
    end)
    rawTip(craftMaxBtn, function() return L["CraftMaxButton"] end, function() return L["CraftMaxButtonDesc"] end)
    self._dpCraftMax = craftMaxBtn

    local craftPlain = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    craftPlain:SetSize(CW, 24)
    craftPlain:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -CR, -34)
    craftPlain:SetText(L["CraftButton"])
    craftPlain:SetScript("OnClick", function()
        local sel = CraftingTab._dpSel
        if sel and addon.CraftingEngine then
            addon.CraftingEngine:Craft(sel.recipeId, sel.index, CraftingTab._qty or 1)
        end
    end)
    rawTip(craftPlain, function() return L["CraftButton"] end, function() return L["CraftButtonDesc"] end)
    self._dpCraftPlain = craftPlain

    local maxBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    maxBtn:SetSize(46, 22)
    maxBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -CR, -6)
    maxBtn:SetText(L["CraftMax"])
    maxBtn:SetScript("OnClick", function()
        local sel = CraftingTab._dpSel
        CraftingTab:SetQty(sel and sel.num or 1)
    end)
    rawTip(maxBtn, function() return L["CraftMax"] end, function() return L["CraftMaxDesc"] end)
    self._dpMax = maxBtn

    local stepper = addon.W:CreateStepper(panel, {
        min = 1, value = self._qty or 1, width = CW - 46 - 4 - 54,
        tipTitle = L["CraftQuantity"],
        onValueChanged = function(v) CraftingTab._qty = v end,
    })
    stepper:SetPoint("TOPLEFT", panel, "TOPRIGHT", -CR - CW, -6)
    self._dpStepper = stepper
end

function CraftingTab:HasSecureCraft()
    return addon.W and addon.W.CreateSecureOverlayButton and true or false
end

local function craftButtonWanted()
    local mw = addon.MainWindow
    return CraftingTab._dpSel ~= nil and CraftingTab._craftIsSecure == true
        and mw ~= nil and mw.frame ~= nil and mw.activeTab == "crafting"
end

function CraftingTab:EnsureCraftButton()
    if self._dpCraft then return self._dpCraft end
    if not (self._detailPanel and self:HasSecureCraft()) then return nil end
    if self._dpCraftPending then return nil end
    local craftBtn = addon.W:CreateSecureOverlayButton(self._detailPanel, {
        name     = "TOGPMCraftButton",
        text     = L["CraftEnchantButton"],
        width    = self._dpCraftW or 218,
        height   = 24,
        tipTitle = L["CraftButton"],
        tipBody  = L["CraftButtonDesc"],
        point    = "TOPRIGHT",
        x        = -(self._dpCraftRight or 12),
        y        = self._dpCraftY or -34,
        isWanted = craftButtonWanted,
        onCreate = function()
            CraftingTab._dpCraftPending = nil
            CraftingTab._dpCraft = nil
            if CraftingTab:EnsureCraftButton() and CraftingTab._dpSel then CraftingTab:RefreshDetail() end
        end,
    })
    if not craftBtn then
        self._dpCraftPending = true
        return nil
    end
    return self:AdoptCraftButton(craftBtn)
end

function CraftingTab:AdoptCraftButton(craftBtn)
    craftBtn:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    self._dpCraft = craftBtn
    return craftBtn
end

function CraftingTab:RefreshRequirements()
    local fs = self._dpReq
    local parts = {}
    for _, r in ipairs(addon.CraftingEngine:GetRequirements(self._selIndex)) do
        parts[#parts + 1] = r.met and r.name or Color("ffff4040", r.name)
    end
    if #parts == 0 then
        fs:SetText("")
        fs:Hide()
        return 0
    end
    fs:SetText(Color("ffaaaaaa", L["CraftRequires"] .. ": ") .. table.concat(parts, ", "))
    fs:Show()
    return DREQ_GAP + math.max(fs:GetStringHeight() or 0, DREAG_H)
end

function CraftingTab:RefreshDetail()
    local panel = self._detailPanel
    if not panel then return end
    local Engine = addon.CraftingEngine

    local sel
    if self._selIndex and Engine then
        for _, e in ipairs(Engine:GetRecipeList()) do
            if e.kind == "recipe" and e.index == self._selIndex then sel = e; break end
        end
        if not sel then self._selIndex = nil end
    end
    self._dpSel = sel

    local widgets = { self._dpIcon, self._dpNameBtn, self._dpReagHost,
                      self._dpStepper, self._dpMax,
                      self._dpQueue, self._dpCraftMax, self._dpCraftPlain }
    if not sel then
        self._dpHint:Show()
        self._dpMiss:Hide()
        self._dpReq:Hide()
        if self._dpCost then self._dpCost:Hide() end
        for _, w in ipairs(widgets) do w:Hide() end
        self:SyncPlainCraftEnabled(InCombatLockdown and InCombatLockdown())
        self:SyncCraftButton()
        self._detailH = 56
        self:ApplyDetailHeight()
        return
    end
    self._dpHint:Hide()
    for _, w in ipairs(widgets) do w:Show() end

    self._dpIcon:SetTexture(sel.icon or 134400)
    self._dpNameBtn._fs:SetText(Color(sel.color or (addon.BrandColor or "ffFF8000"), sel.name))
    if self._dpStepper:GetValue() ~= (self._qty or 1) then
        self._dpStepper:SetValue(self._qty or 1)
    else
        self._dpStepper:Refresh()
    end
    local canCraft = (sel.num or 0) > 0
    local craft = self:EnsureCraftButton()
    if craft and not (InCombatLockdown and InCombatLockdown()) then
        craft:SetEnabled(canCraft)
    end
    self:SyncPlainCraftEnabled(InCombatLockdown and InCombatLockdown())

    self._craftIsSecure = (Engine._isCraftWindow and sel.name and sel.name ~= ""
        and self:HasSecureCraft()) and true or false
    if craft and self._craftIsSecure and not (InCombatLockdown and InCombatLockdown()) then
        craft:SetAttribute("type", "macro")
        craft:SetAttribute("macrotext", "/cast " .. sel.name)
    end

    local isEnchant = Engine._isCraftWindow and true or false
    self._dpCraftY = isEnchant and -6 or -34
    local plain = self._dpCraftPlain
    plain:ClearAllPoints()
    plain:SetPoint("TOPRIGHT", self._detailPanel, "TOPRIGHT", -(self._dpCraftRight or 12), self._dpCraftY)
    plain:SetText(isEnchant and L["CraftEnchantButton"] or L["CraftButton"])
    if isEnchant then
        self._dpStepper:Hide(); self._dpMax:Hide()
        self._dpCraftMax:Hide(); self._dpQueue:Hide()
        if self._craftIsSecure then plain:Hide() end
    end
    self:SyncCraftButton()

    local reagents = Engine:GetReagents(self._selIndex)
    local missing, rows = false, {}
    for _, r in ipairs(reagents) do
        local need = r.need or 0
        local bags = (r.itemId and addon.Item.GetCount(r.itemId)) or r.have or 0
        local bankq = (r.itemId and addon.ReagentWatch and addon.ReagentWatch:GetBankCount(r.itemId)) or 0
        local enough = (bags + bankq) >= need
        if not enough then missing = true end

        local costText = ""
        if addon.Price and r.itemId then
            local p, src = addon.Price.GetReagentCost(r.itemId)
            costText = p and (addon.Price.Money(p * (r.need or 1)) .. PriceSourceTag(src))
                or Color("ff888888", "—")
        end

        rows[#rows + 1] = {
            r = r, need = need, enough = enough, costText = costText,
            cntText = Color(enough and "ff40c040" or "ffff4040", ("%d/%d"):format(bags, bankq)),
        }
    end
    self._dpReagList:SetData(rows)
    if missing then self._dpMiss:Show() else self._dpMiss:Hide() end

    if self._dpCost then
        local Pr = addon.Price
        if Pr then
            local label = Color("ffaaaaaa", L["CraftCostLabel"] .. ": ")
            local total, priced, count, stale = Pr.CraftCostForReagents(reagents, 1)
            local fullyPriced = (priced == count and count > 0)
            local segs = {}
            if priced == 0 or count == 0 then
                segs[#segs + 1] = label .. Color("ff888888", L["CraftCostNone"])
            else
                local money = Pr.Money(total)
                local marks = (priced < count and " *" or "") .. (stale and " ~" or "")
                if marks ~= "" then money = money .. Color("ffffd100", marks) end
                segs[#segs + 1] = label .. money
            end

            local craftedId = sel.link and tonumber(sel.link:match("item:(%d+)"))
            local ah, ahSrc
            if craftedId and Pr.GetSaleLive then
                ah, ahSrc = Pr.GetSaleLive(craftedId)
            end
            if ah then
                segs[#segs + 1] = Color("ffaaaaaa", L["CraftAHPriceLabel"] .. ": ")
                    .. Pr.Money(ah) .. PriceSourceTag(ahSrc)
                if fullyPriced then
                    local profit = ah - total
                    local col  = profit >= 0 and "ff40c040" or "ffff4040"
                    local sign = profit >= 0 and "+" or "-"
                    segs[#segs + 1] = Color("ffaaaaaa", L["CraftProfitLabel"] .. ": ")
                        .. Color(col, sign .. Pr.Money(math.abs(profit)))
                end
            end

            self._dpCost:SetText(table.concat(segs, "   "))
            self._dpCost:Show()
        else
            self._dpCost:Hide()
        end
    end

    local reagentsBottom = DREAG_TOP + (self._dpReagHost:GetHeight() or 0) + self:RefreshRequirements()
    local ctrlBottom = isEnchant and 30 or DCTRL_BOT
    self._detailH = math.max(math.max(reagentsBottom, ctrlBottom) + 10, 96)
    self:ApplyDetailHeight()
end

function CraftingTab:BuildQueuePanel(parent)
    local panel = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if panel.SetBackdrop then
        panel:SetBackdrop({
            bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        panel:SetBackdropColor(0, 0, 0, 0.4)
    end
    self._queuePanel = panel

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", Q_PAD, -6)
    self._queueTitle = title
    headerTip(title, false, 120, L["CraftQueueHeaderTitle"], L["CraftQueueHeaderDesc"])

    local QBW = math.floor((QUEUE_W - 2 * Q_PAD - 2 * 4) / 3)

    local craftNext = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    craftNext:SetSize(QBW, 24)
    craftNext:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", Q_PAD, Q_PAD)
    craftNext:SetText(L["CraftCraftNext"])
    craftNext:SetScript("OnClick", function() if addon.CraftQueue then addon.CraftQueue:CraftNext() end end)
    self._craftNextBtn = craftNext

    local clearAll = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    clearAll:SetSize(QBW, 24)
    clearAll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -Q_PAD, Q_PAD)
    clearAll:SetText(L["CraftClearAll"])
    clearAll:SetScript("OnClick", function() if addon.CraftQueue then addon.CraftQueue:Clear() end end)
    self._clearAllBtn = clearAll

    local craftAll = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    craftAll:SetHeight(24)
    craftAll:SetPoint("BOTTOMLEFT",  craftNext, "BOTTOMRIGHT", 4, 0)
    craftAll:SetPoint("BOTTOMRIGHT", clearAll,  "BOTTOMLEFT", -4, 0)
    craftAll:SetText(L["CraftCraftAll"])
    craftAll:SetScript("OnClick", function() if addon.CraftQueue then addon.CraftQueue:CraftAll() end end)
    self._craftAllBtn = craftAll

    local listHost = CreateFrame("Frame", nil, panel)
    listHost:SetPoint("TOPLEFT", panel, "TOPLEFT", Q_PAD, -Q_TITLE_H)
    listHost:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -Q_PAD, Q_FOOTER_H)
    self._queueList = addon.W.RowList:New(listHost, {
        rowHeight      = QROW_H,
        hoverHighlight = true,
        reorderable    = true,
        onReorder      = function(from, to)
            if addon.CraftQueue then addon.CraftQueue:Move(from, to) end
        end,
        columns = {
            { key = "icon", width = 14, iconSize = 14, iconTexCoord = true, sortable = false,
              icon = function(r) return r.icon or 134400 end },
            { key = "name", format = function(v, r)
                  return Color(r.craftable and "ffffffff" or "ff888888", v or "")
              end },
            { key = "qty", width = 34, align = "RIGHT",
              format = function(v) return Color("ffe6e6e6", "x" .. tostring(v or 0)) end },
            { key = "remove", width = 16, button = true, sortable = false,
              text = function() return "|cffff5555x|r" end,
              onClick = function(_, idx, _, mouseButton)
                  if mouseButton ~= "LeftButton" then return end
                  if addon.CraftQueue then addon.CraftQueue:Remove(idx) end
              end },
        },
    })
    addon.GUI.ScrollSpeed(self._queueList)
end

function CraftingTab:QueueEntryDisplay(e)
    local Engine = addon.CraftingEngine
    local live = Engine and Engine:GetRecipeEntry(e.recipeId)
    if live then return live.name, live.icon end
    local meta = addon.recipeDB and addon.recipeDB[e.profId] and addon.recipeDB[e.profId][e.recipeId]
    local name = (meta and meta.name)
              or addon.Spell.GetInfo(e.recipeId)
              or ("#" .. tostring(e.recipeId))
    local icon = (meta and meta.icon)
              or (meta and meta.craftedItemId and addon.Item.GetIcon(meta.craftedItemId))
              or addon.Spell.GetTexture(e.recipeId)
    return name, icon
end

function CraftingTab:RefreshQueue()
    local panel = self._queuePanel
    if not panel then return end

    local q = addon.CraftQueue and addon.CraftQueue:Get() or {}
    self._queueTitle:SetText(Brand(L["CraftQueueTitle"]:format(#q)))

    local Engine = addon.CraftingEngine
    local info   = Engine and Engine:GetOpenInfo()

    local rows = {}
    for i, e in ipairs(q) do
        local name, icon = self:QueueEntryDisplay(e)
        local craftable = false
        if info and e.profId == info.profId then
            local live = Engine:GetRecipeEntry(e.recipeId)
            craftable = live and (live.num or 0) > 0 or false
        end
        rows[i] = { name = name, icon = icon, qty = e.qty, craftable = craftable }
    end
    if self._queueList then self._queueList:SetData(rows, true) end

    self:SyncPlainCraftEnabled(InCombatLockdown and InCombatLockdown())
end

function CraftingTab:SyncCraftButton()
    local btn = self._dpCraft
    if not btn then return end
    btn:SetOverlayPoint("TOPRIGHT", -(self._dpCraftRight or 12), self._dpCraftY or -34)
end

function CraftingTab:SyncPlainCraftEnabled(inCombat)
    local sel = self._dpSel
    local on = sel ~= nil and (sel.num or 0) > 0 and not inCombat
    if self._dpCraftPlain then self._dpCraftPlain:SetEnabled(on) end
    if self._dpCraftMax then self._dpCraftMax:SetEnabled(on) end
    local queueOn = (addon.CraftQueue and addon.CraftQueue:CanCraftNext() and not inCombat) and true or false
    if self._craftNextBtn then self._craftNextBtn:SetEnabled(queueOn) end
    if self._craftAllBtn then
        self._craftAllBtn:SetEnabled(queueOn)
        local CQ = addon.CraftQueue
        if CQ and CQ:IsCraftAllWaiting() then
            self._craftAllBtn:SetText(L["CraftCraftAllContinue"]:format(CQ:Count()))
        else
            self._craftAllBtn:SetText(L["CraftCraftAll"])
        end
    end
end

local regenFrame = CreateFrame("Frame")
regenFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
regenFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
regenFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and CraftingTab._dpSel and CraftingTab._detailPanel then
        return CraftingTab:RefreshDetail()
    end
    CraftingTab:SyncPlainCraftEnabled(event == "PLAYER_REGEN_DISABLED")
end)
CraftingTab._regenFrame = regenFrame

function CraftingTab:OnQueueChanged()
    local mw = addon.MainWindow
    if mw and mw.frame and mw.activeTab == "crafting" and self._queuePanel then
        self:RefreshQueue()
    end
end

function CraftingTab:OnLiveRefresh()
    local mw = addon.MainWindow
    if not (mw and mw.frame and mw.activeTab == "crafting" and self._listLive) then return end
    self:FillList()
    self:RefreshDetail()
    self:RefreshQueue()
end

function CraftingTab:OnSessionChanged()
    local mw = addon.MainWindow
    if mw and mw.frame and mw.tabs and mw.activeTab == "crafting" then
        mw.tabs:ReleaseChildren()
        mw:DrawTab("crafting", mw.tabs)
    end
end

addon.GUI.SetAHRefresh("crafting", function()
    CraftingTab:OnLiveRefresh()
end)
