local _, addon = ...
local Ace    = addon.lib
local AceGUI = LibStub("AceGUI-3.0")
local L      = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local MainWindow = {}
addon.MainWindow = MainWindow

local GUIDE_STOP_TEXTURE    = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local GUIDE_STOP_IDLE_ALPHA = 0.4

function addon.AceGUIFrameScripts(widget, scripts)
    if not (widget and widget.frame and scripts and addon.W) then return end
    addon.W:WidgetFrameScripts(widget, scripts)
end

MainWindow.frame     = nil
MainWindow.tabs      = nil
MainWindow.activeTab = "browser"

local RESIZABLE_PROFILE = "browse"

local function getTabDefs()
    local defs = {
        { value = "browser",   text = L["TabProfessions"]    },
        { value = "cooldowns", text = L["TabCooldowns"]      },
        { value = "missing",   text = L["TabMissingRecipes"] },
        { value = "guild",     text = L["TabGuild"]          },
    }
    if not (Ace.db and Ace.db.profile and Ace.db.profile.hideCraftingTab) then
        defs[#defs + 1] = { value = "crafting", text = L["TabCrafting"] }
    end
    defs[#defs + 1] = { value = "ahprofit", text = L["TabProfitPlanner"] }
    return defs
end

function MainWindow:AddEscapeChild(frame)
    if not (frame and self.frame and addon.W) then return end
    addon.W:EscapeLayer(self.frame, { frame })
end

function MainWindow:ArmEscape()
    if not (self.frame and addon.W) then return end
    local children = {}
    local ct = addon.CooldownsTab
    if ct and ct._groupPopup then children[#children + 1] = ct._groupPopup end
    local bd = _G["TOGPMBankRequestDialog"]
    if bd then children[#children + 1] = bd end
    addon.W:EscapeLayer(self.frame, children)
end

function MainWindow:Open(tabKey)
    if self.frame then
        if tabKey then self:SelectTab(tabKey) end
        self.frame.frame:Raise()
        return
    end

    local f = AceGUI:Create("Frame")
    f:SetTitle(L["WindowTitle"])
    f:SetStatusText(addon.Version)
    f:SetLayout("Fill")
    local frames = Ace.db.char.frames
    frames.mainWindow = frames.mainWindow or { width = 720, height = 500 }
    local saved = frames.mainWindow
    if saved.browserWidth or saved.browserHeight then
        saved.profiles = saved.profiles or {}
        saved.profiles[RESIZABLE_PROFILE] = saved.profiles[RESIZABLE_PROFILE] or {
            width = saved.browserWidth, height = saved.browserHeight,
        }
        saved.browserWidth, saved.browserHeight = nil, nil
    end
    if addon.W then
        addon.W:PersistWindow(f, saved, { width = 720, height = 500 })
    else
        f:SetStatusTable(saved)
    end
    self._priorClamp = f.frame:IsClampedToScreen()
    f.frame:SetClampedToScreen(true)

    local origSizeChanged = f.frame:GetScript("OnSizeChanged")
    local _resizeTimer
    local libSavesResize = (select(2, LibStub:GetLibrary("LibAceGUIWidgets-1.0", true)) or 0) >= 52
    addon.AceGUIFrameScripts(f, {
        OnSizeChanged = function(frame, w, h, ...)
            if origSizeChanged then origSizeChanged(frame, w, h, ...) end
            if not libSavesResize and w and h and w > 0 and h > 0 then
                saved.profiles = type(saved.profiles) == "table" and saved.profiles or {}
                saved.profiles[RESIZABLE_PROFILE] = { width = w, height = h }
            end
            if _resizeTimer then _resizeTimer:Cancel() end
            _resizeTimer = C_Timer.NewTimer(0.15, function()
                _resizeTimer = nil
                if addon.callbacks then
                    addon.callbacks:Fire("WINDOW_RESIZED", w, h)
                end
            end)
        end,
    })

    f:SetCallback("OnClose", function(widget)
        self:_ReleaseFrame(widget)
    end)

    local brand   = "|c" .. (addon.BrandColor  or "ffFF8000")
    local cYou    = "|c" .. (addon.ColorYou    or addon.BrandColor or "ffFF8000")
    local cOnline = "|c" .. (addon.ColorOnline  or "ffffffff")
    local cOffline= "|c" .. (addon.ColorOffline or "ff888888")
    local nameColorLegend = brand .. "Name colors:|r " ..
        cYou     .. "You|r (your characters) \194\183 " ..
        cOnline  .. "Online|r \194\183 " ..
        cOffline .. "Offline|r"

    local srcCol = addon.PriceSourceColors or {}
    local srcLbl = addon.PriceSourceLabels or {}
    local function srcTag(id, fallbackColor, fallbackLabel)
        return "|c" .. (srcCol[id] or fallbackColor) .. "[" .. (srcLbl[id] or fallbackLabel) .. "]|r "
    end
    local sourceLegend = brand .. "Price sources:|r "
        .. srcTag("scan",        addon.BrandColor or "ffFF8000", "ItemDB Scan")
        .. srcTag("auctionator", "ff6da9ff", "Auctionator")
        .. srcTag("auctioneer",  "ff8fcf7f", "Auctioneer")
        .. srcTag("tsm",         "fff0c44f", "TSM")
        .. "(set in ItemDB: " .. brand .. "/itemdb|r)"

    -- luacheck: push ignore 631
    local TAB_HELP = {
        browser = {
            title = "Profession Browser",
            lines = {
                nameColorLegend,
                " ",
                "Recipes known by guild members. Click any recipe to open its details on the right.",
                " ",
                brand .. "Filters:|r Profession dropdown, name search, and " .. brand .. "Guild|r vs " .. brand .. "Mine|r view toggle.",
                " ",
                brand .. "Shopping list (top):|r Click a row to expand its reagents. " .. brand .. "−|r / qty / " .. brand .. "+|r adjust, " .. brand .. "×|r removes, " .. brand .. "!|r (gold = armed) pings you when a crafter for that recipe logs in. Reagent rows show the scaled count with [Bank] when TOGBankClassic has stock.",
                " ",
                brand .. "Recipe area:|r Recipes column shows icon + name. Crafters column is a truncated list (" .. brand .. "You|r first). [Bank] appears when the crafted item itself is in TOGBankClassic stock.",
                " ",
                brand .. "Detail area (right):|r Name hover = item tooltip, shift-click = link in chat. Shopping-list controls mirror the top. Reagents support the same hover/shift-click + per-reagent [Bank]. Full crafters list at the bottom — right-click a name to whisper.",
                " ",
                brand .. "Everywhere else:|r A [UPM] line is appended to every item tooltip in the game (bags, AH, chat links, comparison tooltips) listing guild crafters.",
            },
        },
        cooldowns = {
            title = "Cooldowns Tracker",
            lines = {
                nameColorLegend,
                " ",
                "Profession cooldowns for every guild member running the addon.",
                " ",
                brand .. "Columns:|r " .. brand .. "Character|r (right-click to whisper), " .. brand .. "Cooldown|r (hover for spell tooltip, click group rows like transmutes to expand), " .. brand .. "Reagent|r (hover for item tooltip), " .. brand .. "Time Left|r (|cff00ff00green|r = ready, |cffffff00yellow|r = <2h, |cffaaaaaagrey|r = on cooldown).",
                " ",
                brand .. "Row actions:|r [Bank] requests the reagent from TOGBankClassic. Mail icon (visible when a mailbox is open) attaches the reagents and pre-fills the recipient.",
                " ",
                brand .. "Controls:|r Click any column header to sort (click again to reverse). " .. brand .. "Ready Only|r toggle hides cooldowns that aren't ready yet.",
            },
        },
        missing = {
            title = "Missing Recipes",
            lines = {
                "Recipes the selected character has not yet learned for a profession \226\128\148 useful for AH hunting.",
                " ",
                brand .. "Filters:|r " .. brand .. "Character|r (your current toon and any tracked alts), " .. brand .. "Profession|r (only professions that character has learned), name search.",
                " ",
                brand .. "Trainer toggle:|r By default trainer-only recipes are hidden (can't be bought). Tick " .. brand .. "Include trainer-only|r to also see those.",
                " ",
                brand .. "Row actions:|r Hover the recipe name for an item tooltip, shift-click to link in chat. " .. brand .. "[Bank]|r requests the scroll from the guild bank when it has one; " .. brand .. "[AH]|r (after a Scan AH) jumps to its auction listing.",
                " ",
                brand .. "Sources:|r Each row tags how the recipe is obtained: " .. brand .. "Vendor|r, " .. brand .. "Drop|r, " .. brand .. "Quest|r, " .. brand .. "Crafted|r, " .. brand .. "Container|r, " .. brand .. "Fishing|r, or " .. brand .. "Trainer|r when shown.",
            },
        },
        crafting = {
            title = "Crafting",
            lines = {
                nameColorLegend,
                " ",
                "Craft your known recipes, queue batches, and compare cost vs sale value.",
                " ",
                brand .. "Cost rows:|r Reagent and output prices carry a source badge (e.g. [SCAN], [AUC], [TSM]); a vendor-sold reagent is costed at the vendor price.",
                " ",
                sourceLegend,
            },
        },
        ahprofit = {
            title = L["TabProfitPlanner"],
            lines = {
                nameColorLegend,
                " ",
                "Profit ranking across recipes your own characters can craft.",
                " ",
                brand .. "Live AH Profit:|r Uses the best current sale price from every price source you have turned on in ItemDB (Auctionator, Auctioneer, TSM, the ItemDB scan).",
                " ",
                brand .. "Historical Profit:|r Uses only sources that keep a history (Auctionator's 14-day mean, Auctioneer's cached stat, TSM's historical figure).",
                " ",
                sourceLegend,
            },
        },
        guild = {
            title = L["GuildHelpTitle"],
            lines = {
                nameColorLegend,
                " ",
                L["GuildHelpIntro"],
                " ",
                L["GuildHelpExpand"],
                " ",
                L["GuildHelpFilter"],
                " ",
                L["GuildHelpSpecs"],
                " ",
                L["GuildHelpCoverage"],
            },
        },

    }
    -- luacheck: pop

    local function helpFor()
        return TAB_HELP[MainWindow.activeTab or "browser"] or TAB_HELP.browser
    end
    local function helpTitle()
        return "|c" .. (addon.BrandColor or "ffFF8000") .. helpFor().title .. "|r"
    end
    local function helpBody()
        local out = {}
        for _, line in ipairs(helpFor().lines) do
            out[#out + 1] = (line == " ") and " " or ("|cffe6e6e6" .. line .. "|r")
        end
        return out
    end

    if addon.W then
        local specs = {
            { key = "help", texture = "Interface\\Common\\help-i",
              tipTitle = helpTitle, tipBody = helpBody, tipMinWidth = 280 },
            { key = "gear", texture = "Interface\\Icons\\Trade_Engineering",
              texCoord = { 0.08, 0.92, 0.08, 0.92 },
              tipTitle = "|c" .. (addon.BrandColor or "ffFF8000") .. L["TooltipSettingsTitle"] .. "|r",
              tipBody = L["TooltipSettingsDesc"],
              onClick = function() if addon.OpenSettings then addon:OpenSettings() end end },
        }
        local MR = addon.MissingRecipesTab
        local guide = MR and MR.CanGuide and MR:CanGuide()
        if guide then
            specs[#specs + 1] = { key = "stop", texture = GUIDE_STOP_TEXTURE,
                alpha = MR:IsGuiding() and 1 or GUIDE_STOP_IDLE_ALPHA,
                tipTitle = L["GuideStopTitle"],
                tipBody = function()
                    return MR:IsGuiding() and L["GuideStopDesc"] or L["GuideStopIdle"]
                end,
                onClick = function()
                    MR:StopGuide()
                    MainWindow:ShowGuideState()
                end }
        end
        local icons = addon.W:DressBottomRow(f, specs)
        self._helpIcon = icons and icons.help
        self._gearIcon = icons and icons.gear
        self._stopIcon = guide and icons and icons.stop or nil
        self._stopShown = nil
        self:ShowGuideState()
    end

    local tg = AceGUI:Create("TabGroup")
    tg:SetTabs(getTabDefs())
    tg:SetLayout("Flow")
    tg:SetFullWidth(true)
    tg:SetFullHeight(true)
    tg:SetAutoAdjustHeight(false)

    tg:SetCallback("OnGroupSelected", function(widget, _event, group)
        self.activeTab = group
        if group == "crafting" and addon.CraftingTab then
            addon.CraftingTab._autoOpenOnUserNav = true
            if addon.CraftingTab.OpenBeforeDraw then addon.CraftingTab:OpenBeforeDraw() end
        end
        local _, setLastTab = addon.GUI.PersistentChoice("char", "lastMainTab")
        setLastTab(group)
        self:ApplyTabSize(group)
        widget:ReleaseChildren()
        self:DrawTab(group, widget)
        if addon.CraftingTab and addon.CraftingTab.SyncTabOverlay then addon.CraftingTab:SyncTabOverlay() end
    end)

    f:AddChild(tg)

    self.frame = f
    self.tabs  = tg

    self:ApplyScale()
    self:ApplyOpacity()
    self:ArmEscape()
    local getLastTab = addon.GUI.PersistentChoice("char", "lastMainTab")
    local initialTab = tabKey or getLastTab() or self.activeTab or "browser"
    local valid = false
    for _, def in ipairs(getTabDefs()) do
        if def.value == initialTab then valid = true; break end
    end
    if not valid then initialTab = "browser" end
    self:ApplyTabSize(initialTab)
    tg:SelectTab(initialTab)
    if addon.CraftingTab and addon.CraftingTab.AttachTabOverlay then addon.CraftingTab:AttachTabOverlay() end
end

function MainWindow:ApplyScale()
    if not (self.frame and self.frame.frame and addon.W) then return end
    addon.W:SetWindowScale(self.frame, tonumber(Ace.db.profile.windowScale) or 1)
end

function MainWindow:GetOpacity()
    local a = tonumber(Ace.db.profile.windowOpacity) or 1
    if a < 0.2 then a = 0.2 elseif a > 1 then a = 1 end
    return a
end

function MainWindow:ApplyOpacity()
    if not (self.frame and addon.W) then return end
    addon.W:SetWindowOpacity(self.frame, self:GetOpacity())
end

local _TAB_SIZE_LOOKUP = {
    browser   = function() return addon.BrowserTab        and addon.BrowserTab.WINDOW_SIZE        end,
    cooldowns = function() return addon.CooldownsTab      and addon.CooldownsTab.WINDOW_SIZE      end,
    missing   = function() return addon.MissingRecipesTab and addon.MissingRecipesTab.WINDOW_SIZE end,
    guild     = function() return addon.GuildTab          and addon.GuildTab.WINDOW_SIZE          end,
    crafting  = function() return addon.CraftingTab       and addon.CraftingTab.WINDOW_SIZE       end,
    ahprofit  = function() return addon.AHProfitTab       and addon.AHProfitTab.WINDOW_SIZE       end,
}

local function sharedFloor()
    local w, h = 600, 350
    for _, lookup in pairs(_TAB_SIZE_LOOKUP) do
        local spec = lookup()
        if spec then
            w = math.max(w, spec.minWidth or spec.width or 0)
            h = math.max(h, spec.minHeight or spec.height or 0)
        end
    end
    return w, h
end
MainWindow._SharedSizeFloor = sharedFloor

function MainWindow:ApplyTabSize(tabKey)
    if not (self.frame and self.frame.frame) then return end
    local lookup = _TAB_SIZE_LOOKUP[tabKey]
    local spec = lookup and lookup()
    if not (spec and addon.W) then return end

    local minW, minH = sharedFloor()
    addon.W:SetWindowProfile(self.frame, RESIZABLE_PROFILE, {
        width = minW, height = minH, resizable = true,
        minWidth = minW, minHeight = minH,
    })
end

local GUIDE_POLL = 0.25
local guideWatch = CreateFrame("Frame")
guideWatch:Hide()
guideWatch:SetScript("OnUpdate", function(f, elapsed)
    f.t = (f.t or 0) + (elapsed or 0)
    if f.t < GUIDE_POLL then return end
    f.t = 0
    MainWindow:ShowGuideState()
end)
MainWindow._guideWatch = guideWatch

function MainWindow:ShowGuideState()
    local icon, MR = self._stopIcon, addon.MissingRecipesTab
    if not (icon and MR) then
        guideWatch:Hide()
        return
    end
    guideWatch:Show()
    local guiding = MR:IsGuiding()
    if self._stopShown ~= guiding then
        icon:SetAlpha(guiding and 1 or GUIDE_STOP_IDLE_ALPHA)
        self._stopShown = guiding
    end
end

function MainWindow:_ReleaseFrame(widget)
    if widget and AceGUI:IsReleasing(widget) then return end
    if widget and addon.W then addon.W:UndressBottomRow(widget) end
    if widget and widget.frame then
        widget.frame:SetClampedToScreen(self._priorClamp and true or false)
    end
    self._priorClamp = nil
    self._helpIcon, self._gearIcon, self._stopIcon = nil, nil, nil
    self:ShowGuideState()
    self.frame = nil
    self.tabs  = nil
    if widget then AceGUI:Release(widget) end
    local CT = addon.CraftingTab
    if CT and CT.SyncCraftButton then CT:SyncCraftButton() end
    local Engine = addon.CraftingEngine
    if Engine and Engine.OnMainWindowClosed then Engine:OnMainWindowClosed() end
end

function MainWindow:Close()
    if self.frame then
        self:_ReleaseFrame(self.frame)
    end
end

function MainWindow:Toggle(tabKey)
    if self.frame then
        self:Close()
    else
        self:Open(tabKey)
    end
end

function MainWindow:DockBeside(anchor)
    local f = self.frame and self.frame.frame
    if not (f and type(anchor) == "table" and type(anchor.GetRight) == "function"
            and type(anchor.GetTop) == "function"
            and type(anchor.GetEffectiveScale) == "function") then
        return false
    end
    local right, top = anchor:GetRight(), anchor:GetTop()
    if not (right and top) then return false end
    local k = anchor:GetEffectiveScale() / f:GetEffectiveScale()
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right * k, top * k)
    return true
end

function MainWindow:SelectTab(key)
    if self.tabs then
        self.tabs:SelectTab(key)
    end
end

function MainWindow:SetStatusText(text)
    if self.frame and self.frame.SetStatusText then
        self.frame:SetStatusText(text or "")
    end
end

function MainWindow:StatusBase()
    local base = (addon.Version or "")
    if addon.debug then
        base = base .. "    |cff888888[redraws: " .. (self._redrawCount or 0) .. "]|r"
    end
    return base
end

function MainWindow:SetStatusSuffix(suffix)
    local base = self:StatusBase()
    if suffix and suffix ~= "" then
        self:SetStatusText(base .. "    " .. suffix)
    else
        self:SetStatusText(base)
    end
end

function MainWindow:DrawTab(group, container)
    self:SetStatusText(self:StatusBase())

    local t0 = addon.Perf.now()
    if group == "browser" then
        if addon.BrowserTab then
            addon.BrowserTab:Draw(container)
        end
    elseif group == "cooldowns" then
        if addon.CooldownsTab then
            addon.CooldownsTab:Draw(container)
        end
    elseif group == "missing" then
        if addon.MissingRecipesTab then
            addon.MissingRecipesTab:Draw(container)
        end
    elseif group == "guild" then
        if addon.GuildTab then
            addon.GuildTab:Draw(container)
        end
    elseif group == "crafting" then
        if addon.CraftingTab then
            addon.CraftingTab:Draw(container)
        end
    elseif group == "ahprofit" then
        if addon.AHProfitTab then
            addon.AHProfitTab:Draw(container)
        end
    end
    addon.Perf.mark("Tab draw: " .. tostring(group), addon.Perf.now() - t0)
    self:ApplyOpacity()
end

function MainWindow:Refresh()
    if not self.frame or not self.tabs then
        addon:DebugPrint("MainWindow:Refresh ABORT — frame=",
            self.frame and "set" or "nil", "tabs=", self.tabs and "set" or "nil")
        return
    end

    local W = addon.W
    local rootFrame = self.frame and self.frame.frame
    if W and rootFrame and W:IsMenuOpenFor(rootFrame) then
        addon:DebugPrint("MainWindow:Refresh DEFERRED — a menu is open; redraw when it closes")
        W:OnMenuClosed(rootFrame, function() self:QueueRefresh() end)
        return
    end
    local typing = W and rootFrame and W:IsInputFocusedIn(rootFrame)
    if typing and (self._refreshDeferrals or 0) < 8 then
        self._refreshDeferrals = (self._refreshDeferrals or 0) + 1
        addon:DebugPrint("MainWindow:Refresh DEFERRED — search field focused",
            "(", self._refreshDeferrals, "/8); re-try in 0.25s")
        if self._refreshTimer then self._refreshTimer:Cancel() end
        self._refreshTimer = C_Timer.NewTimer(0.25, function()
            self._refreshTimer = nil
            self:Refresh()
        end)
        return
    end
    self._refreshDeferrals = 0

    if self.activeTab == "guild" and addon.GuildTab and addon.GuildTab.RefreshInPlace
        and addon.GuildTab:RefreshInPlace() then
        addon:DebugPrint("MainWindow:Refresh — Guild tab updated in place")
        return
    end

    self._redrawCount = (self._redrawCount or 0) + 1
    addon:DebugPrint("MainWindow:Refresh — ReleaseChildren + DrawTab(", self.activeTab, ")")
    self.tabs:ReleaseChildren()
    self:DrawTab(self.activeTab, self.tabs)
end

function MainWindow:QueueRefresh()
    addon:DebugPrint("MainWindow:QueueRefresh — scheduling Refresh in 0.05s")
    if self._refreshTimer then
        self._refreshTimer:Cancel()
    end
    self._refreshTimer = C_Timer.NewTimer(0.05, function()
        self._refreshTimer = nil
        addon:DebugPrint("MainWindow:QueueRefresh — timer fired -> Refresh()")
        self:Refresh()
    end)
end

function addon:OpenBrowser()
    MainWindow:Toggle()
end

local TAB_SCOPES = {
    browser   = { recipes = true, altgroups = true, roster = true },
    cooldowns = { cooldowns = true, roster = true },
    missing   = { recipes = true, altgroups = true, roster = true, skills = true },
    guild     = { skills = true, recipes = true, altgroups = true, roster = true },
    crafting  = { recipes = true, skills = true },
    ahprofit  = { recipes = true },
}

local function activeTabCaresAbout(activeTab, scopes)
    if type(scopes) ~= "table" then return true end
    if not next(scopes) then return true end
    local interests = TAB_SCOPES[activeTab]
    if not interests then return true end
    for scope in pairs(scopes) do
        if interests[scope] then return true end
    end
    return false
end

hooksecurefunc(Ace, "OnEnable", function(_self)
    addon.RegisterCallback(MainWindow, "GUILD_DATA_UPDATED", function(_event, _charKey, scopes)
        if not activeTabCaresAbout(MainWindow.activeTab, scopes) then
            addon:DebugPrint("MainWindow: GUILD_DATA_UPDATED skipped — tab",
                MainWindow.activeTab, "renders none of the changed scope")
            return
        end
        MainWindow:QueueRefresh()
    end)
end)
