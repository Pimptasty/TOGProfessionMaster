local _, addon = ...
local Ace         = addon.lib
local AceConfig   = LibStub("AceConfig-3.0",       true)
local AceDialog   = LibStub("AceConfigDialog-3.0", true)
local AceRegistry = LibStub("AceConfigRegistry-3.0", true)
local AceGUI      = LibStub("AceGUI-3.0")
local L           = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

if not AceConfig or not AceDialog then
    addon:DebugPrint("Settings: AceConfig-3.0 or AceConfigDialog-3.0 not found — settings panel disabled")
    return
end

local function og(s) return addon.UI.Brand(s) end

local ALERT_SOUNDS = {
    [878]  = "Chime (default)",
    [8960] = "Ready Check",
    [8959] = "Raid Warning",
    [5274] = "Auction Bell",
    [3081] = "Whisper",
    [3175] = "Map Ping",
}
local ALERT_SOUND_SORTING = { 878, 8960, 8959, 5274, 3081, 3175 }

local ALERT_VISUALS = {
    flashGold   = "Screen flash \226\128\148 gold",
    flashRed    = "Screen flash \226\128\148 red",
    flashBlue   = "Screen flash \226\128\148 blue",
    raidWarning = "Raid-warning banner",
    errorText   = "Error text (top center)",
    taskbar     = "Taskbar flash (alt-tabbed)",
}
local ALERT_VISUAL_SORTING = { "flashGold", "flashRed", "flashBlue", "raidWarning", "errorText", "taskbar" }

local function countPairs(t) return addon.UI.Count(t) end

local function ToolTipToggle(key, label, order, recipePart)
    return {
        name     = L[label],
        desc     = L[label .. "Desc"],
        type     = "toggle",
        order    = order,
        width    = "full",
        disabled = recipePart and function()
            return Ace.db.profile.tooltipRecipeDetails == "never"
        end or nil,
        get      = function() return Ace.db.profile[key] ~= false end,
        set      = function(_, val) Ace.db.profile[key] = val and true or false end,
    }
end

local function BuildCrossGuildDiagnostics()
    local lines = {}
    local GR  = addon.Scanner and addon.Scanner.GuildRoster
    local DS  = addon.Scanner and addon.Scanner.DS
    local gdb = addon:GetGuildDb()

    lines[#lines + 1] = og("Dependencies")
    if DS then
        lines[#lines + 1] = "  DeltaSync: loaded"
    else
        lines[#lines + 1] = "  DeltaSync: |cffff4040not loaded|r"
    end
    if GR then
        local store = GR.GetSisterGuildNames and "|cff00ff00yes|r" or "|cffff4040no (0.7.0+ needed)|r"
        local up    = (GR.IsSisterSyncAvailable and GR:IsSisterSyncAvailable())
            and "|cff00ff00up|r" or "|cffff4040down|r"
        lines[#lines + 1] = "  LibGuildRoster: loaded  (sister-guild store: " .. store ..
            ", sister sync: " .. up .. ")"
    else
        lines[#lines + 1] = "  LibGuildRoster: |cffff4040not loaded|r"
    end

    lines[#lines + 1] = " "
    lines[#lines + 1] = og("Known rosters")
    if GR and GR.GetKnownRosters then
        local homeKey = GR.GetHomeGuildKey and GR:GetHomeGuildKey() or nil
        local known   = GR:GetKnownRosters() or {}
        if #known == 0 then
            lines[#lines + 1] = "  |cffaaaaaa(none yet)|r"
        else
            for _, k in ipairs(known) do
                local n   = countPairs(GR.GetRoster and GR:GetRoster(k))
                local tag = (k == homeKey) and " |cff00ccff(home)|r" or " |cffffd100(sister)|r"
                lines[#lines + 1] = string.format("  %s%s  \226\128\148  %d members", k, tag, n)
            end
        end
    else
        lines[#lines + 1] = "  |cffaaaaaa(roster library unavailable)|r"
    end

    lines[#lines + 1] = " "
    lines[#lines + 1] = og("Configured allied guilds")
    local sisters = addon:GetSisterGuilds() or {}
    if #sisters == 0 then
        lines[#lines + 1] = "  |cffaaaaaa(none configured \226\128\148 add one above)|r"
    else
        for _, name in ipairs(sisters) do
            lines[#lines + 1] = "  " .. name
        end
    end

    lines[#lines + 1] = " "
    lines[#lines + 1] = og("Crafter data by guild")
    if gdb then
        local byTag = {}
        for _, profRecipes in pairs(gdb.recipes or {}) do
            for _, rd in pairs(profRecipes) do
                if rd.crafters then
                    for ck, tag in pairs(rd.crafters) do
                        byTag[tag] = byTag[tag] or {}
                        byTag[tag][ck] = true
                    end
                end
            end
        end
        local reg   = gdb.guildRegistry or {}
        local myTag = addon:GetCurrentGuildTag()
        local any   = false
        for tag, cks in pairs(byTag) do
            any = true
            local info  = reg[tag]
            local nm    = (info and info.name) or ("tag " .. tostring(tag))
            local total = countPairs(cks)
            if tag == myTag or tag == addon.PersonalTag or not (GR and GR.IsInAnyRoster) then
                lines[#lines + 1] = string.format("  %s  \226\128\148  %d crafters", nm, total)
            else
                local inRoster, orphans = 0, {}
                for ck in pairs(cks) do
                    if GR:IsInAnyRoster(ck) then
                        inRoster = inRoster + 1
                    elseif #orphans < 6 then
                        orphans[#orphans + 1] = ck
                    end
                end
                lines[#lines + 1] = string.format(
                    "  %s  \226\128\148  %d crafters (%d in roster, |cffff6060%d orphaned|r)",
                    nm, total, inRoster, total - inRoster)
                if #orphans > 0 then
                    lines[#lines + 1] = "    e.g. " .. table.concat(orphans, ", ")
                end
            end
        end
        if not any then lines[#lines + 1] = "  |cffaaaaaa(no crafter data)|r" end
    end

    local sdb = GR and GR.GetSisterDb and GR:GetSisterDb()
    if sdb and type(sdb.sisterRosters) == "table" and next(sdb.sisterRosters) then
        lines[#lines + 1] = " "
        lines[#lines + 1] = og("Persisted allied rosters (LibGuildRoster, survive /reload)")
        for key, entry in pairs(sdb.sisterRosters) do
            local mc  = (type(entry) == "table" and type(entry.members) == "table") and #entry.members or 0
            local fed = (type(entry) == "table" and entry.fedAt) and date("%H:%M:%S", entry.fedAt) or "?"
            lines[#lines + 1] = string.format("  %s  \226\128\148  %d members (fed %s)", key, mc, fed)
        end
    end

    return table.concat(lines, "\n")
end

function addon:PrintCrossGuildDiagnostics()
    print("|c" .. (addon.BrandColor or "ffFF8000") .. "UPM cross-guild diagnostics|r")
    for line in (BuildCrossGuildDiagnostics() .. "\n"):gmatch("(.-)\n") do
        print(line)
    end
end

local OPTIONS = {
    name    = "Ultimate Profession Master",
    handler = addon,
    type    = "group",
    childGroups = "tab",
    args = {

        general = {
            name  = L["SettingsTabGeneral"],
            type  = "group",
            order = 1,
            args = {

        displayHeader = {
            name  = L["SettingsDisplayHeader"],
            type  = "header",
            order = 1,
        },

        minimapButton = {
            name  = L["SettingsMinimapBtn"],
            desc  = L["SettingsMinimapBtnDesc"],
            type  = "toggle",
            order = 2,
            get   = function() return Ace.db.profile.minimapButton end,
            set   = function(_, val)
                Ace.db.profile.minimapButton = val
                local icon = LibStub("LibDBIcon-1.0", true)
                if icon then
                    if val then icon:Show("TOGProfessionMaster")
                    else        icon:Hide("TOGProfessionMaster") end
                end
                if not val then addon:Print(L["MinimapHidden"]) end
            end,
        },

        persistProfFilter = {
            name  = L["SettingsPersistProfFilter"],
            desc  = L["SettingsPersistProfFilterDesc"],
            type  = "toggle",
            order = 3,
            get   = function() return Ace.db.profile.persistProfFilter end,
            set   = function(_, val)
                Ace.db.profile.persistProfFilter = val
                if not val then
                    local _, setProfFilter = addon.GUI.PersistentChoice("profile", "savedProfFilter")
                    setProfFilter(0)
                end
            end,
        },

        ugrNicknames = {
            name     = L["SettingsUGRNicknames"],
            desc     = L["SettingsUGRNicknamesDesc"],
            type     = "toggle",
            width    = "full",
            order    = 3.5,
            disabled = function() return not addon:UGRNicknameAPI() end,
            get      = function() return Ace.db.profile.ugrNicknames == true end,
            set      = function(_, val)
                Ace.db.profile.ugrNicknames = val and true or false
                addon:OnNicknamesChanged()
            end,
        },

        ugrNicknamesWhyOff = {
            name   = function()
                local loaded = type(rawget(_G, "UGR")) == "table"
                return loaded and L["SettingsUGRNicknamesOutdated"] or L["SettingsUGRNicknamesMissing"]
            end,
            type   = "description",
            order  = 3.6,
            hidden = function() return addon:UGRNicknameAPI() ~= nil end,
        },

        uiLanguageOverride = {
            name   = L["SettingsUILangOverride"],
            desc   = L["SettingsUILangOverrideDesc"],
            type   = "select",
            order  = 4,
            values = {
                auto  = L["SettingsUILangAuto"],
                enUS  = "English (US)",
                enGB  = "English (UK)",
                deDE  = "Deutsch",
                esES  = "Español (España)",
                esMX  = "Español (México)",
                frFR  = "Français",
                itIT  = "Italiano",
                nlNL  = "Nederlands",
                ptBR  = "Português (Brasil)",
                ruRU  = "Русский",
                koKR  = "한국어",
                zhCN  = "简体中文",
                zhTW  = "繁體中文",
                thTH  = "Thai",
                filPH = "Filipino",
            },
            sorting = { "auto", "enUS", "enGB", "deDE", "esES", "esMX", "frFR",
                        "itIT", "nlNL", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "thTH", "filPH" },
            get = function() return Ace.db.profile.uiLanguageOverride or "auto" end,
            set = function(_, val)
                Ace.db.profile.uiLanguageOverride = val
                addon:ApplyLocaleOverride()
                addon:Print(L["SettingsUILangReloadHint"])
            end,
        },

        windowScale = {
            name      = L["SettingsWindowScale"],
            desc      = L["SettingsWindowScaleDesc"],
            type      = "range",
            order     = 4.5,
            min       = 0.5,
            max       = 1.5,
            step      = 0.05,
            isPercent = true,
            get       = function() return tonumber(Ace.db.profile.windowScale) or 1 end,
            set       = function(_, val)
                Ace.db.profile.windowScale = val
                if addon.MainWindow and addon.MainWindow.ApplyScale then
                    addon.MainWindow:ApplyScale()
                end
            end,
        },

        windowOpacity = {
            name      = L["SettingsWindowOpacity"],
            desc      = L["SettingsWindowOpacityDesc"],
            type      = "range",
            order     = 4.6,
            min       = 0.2,
            max       = 1,
            step      = 0.05,
            isPercent = true,
            get       = function() return addon.MainWindow:GetOpacity() end,
            set       = function(_, val)
                Ace.db.profile.windowOpacity = val
                addon.MainWindow:ApplyOpacity()
            end,
        },

        listScrollRows = {
            name  = L["SettingsListScrollRows"],
            desc  = L["SettingsListScrollRowsDesc"],
            type  = "range",
            order = 4.65,
            min   = 1,
            max   = 10,
            step  = 1,
            get   = function() return addon.GUI.WheelRows() end,
            set   = function(_, val)
                Ace.db.profile.listScrollRows = val
                addon.GUI.ApplyScrollSpeed()
            end,
        },

        trackerScale = {
            name      = L["SettingsTrackerScale"],
            desc      = L["SettingsTrackerScaleDesc"],
            type      = "range",
            order     = 4.7,
            min       = 0.5,
            max       = 1.5,
            step      = 0.05,
            isPercent = true,
            get       = function() return addon.ReagentTracker:GetScale() end,
            set       = function(_, val)
                Ace.db.profile.trackerScale = val
                addon.ReagentTracker:ApplyScale()
            end,
        },
        trackerOpacity = {
            name      = L["SettingsTrackerOpacity"],
            desc      = L["SettingsTrackerOpacityDesc"],
            type      = "range",
            order     = 4.8,
            min       = 0,
            max       = 1,
            step      = 0.05,
            isPercent = true,
            get       = function() return addon.ReagentTracker:GetOpacity() end,
            set       = function(_, val)
                Ace.db.profile.trackerOpacity = val
                addon.ReagentTracker:ApplyOpacity()
            end,
        },

        syncHeader = {
            name  = L["SettingsSyncHeader"],
            type  = "header",
            order = 5,
        },

        guildMode = {
            name  = L["SettingsGuildMode"],
            desc  = L["SettingsGuildModeDesc"],
            type  = "toggle",
            width = "full",
            order = 5.1,
            hidden = function()
                local DS = addon.Scanner and addon.Scanner.DS
                return not (DS and DS.InitGuildMode)
            end,
            get = function()
                local DS = addon.Scanner and addon.Scanner.DS
                if DS and DS.IsGuildMode then return DS:IsGuildMode() end
                return Ace.db and Ace.db.realm and Ace.db.realm.guildMode or false
            end,
            set = function(_, val)
                val = val and true or false
                local DS = addon.Scanner and addon.Scanner.DS
                if DS and DS.SetGuildMode then DS:SetGuildMode(val) end
                if Ace.db and Ace.db.realm then Ace.db.realm.guildMode = val end
            end,
        },

        cooldownsHeader = {
            name  = L["SettingsCooldownsHeader"],
            type  = "header",
            order = 10,
        },

        mailReadyOnly = {
            name  = L["SettingsMailReadyOnly"],
            desc  = L["SettingsMailReadyOnlyDesc"],
            type  = "toggle",
            order = 11,
            get   = function() return Ace.db.profile.mailReadyOnly end,
            set   = function(_, val) Ace.db.profile.mailReadyOnly = val end,
        },

        craftingHeader = {
            name  = L["SettingsCraftingHeader"],
            type  = "header",
            order = 12,
        },

        craftingHandsOff = {
            name  = L["SettingsCraftingHandsOff"],
            desc  = L["SettingsCraftingHandsOffDesc"],
            type  = "toggle",
            width = "full",
            order = 12.01,
            get   = function() return Ace.db.profile.craftingHandsOff ~= false end,
            set   = function(_, val)
                Ace.db.profile.craftingHandsOff = val and true or false
                addon:Print(L["SettingsCraftingReloadHint"])
            end,
        },

        hideCraftingTab = {
            name  = L["SettingsHideCraftingTab"],
            desc  = L["SettingsHideCraftingTabDesc"],
            type  = "toggle",
            width = "full",
            order = 12.02,
            get   = function() return Ace.db.profile.hideCraftingTab == true end,
            set   = function(_, val)
                Ace.db.profile.hideCraftingTab = val and true or false
                addon:Print(L["SettingsCraftingReloadHint"])
            end,
        },

        craftingTakeover = {
            name  = L["SettingsCraftingTakeover"],
            desc  = L["SettingsCraftingTakeoverDesc"],
            type  = "toggle",
            width = "full",
            order = 12.04,
            disabled = function() return Ace.db.profile.craftingHandsOff ~= false end,
            get   = function() return Ace.db.profile.craftingTakeover == true end,
            set   = function(_, val) Ace.db.profile.craftingTakeover = val and true or false end,
        },

        craftingRememberLast = {
            name  = L["SettingsCraftingRememberLast"],
            desc  = L["SettingsCraftingRememberLastDesc"],
            type  = "toggle",
            width = "full",
            order = 12.06,
            disabled = function() return Ace.db.profile.craftingHandsOff ~= false end,
            get   = function() return Ace.db.profile.craftingRememberLast == true end,
            set   = function(_, val) Ace.db.profile.craftingRememberLast = val and true or false end,
        },

        clearQueueOnProfSwitch = {
            name  = L["SettingsClearQueueOnProfSwitch"],
            desc  = L["SettingsClearQueueOnProfSwitchDesc"],
            type  = "toggle",
            width = "full",
            order = 12.1,
            get   = function() return Ace.db.profile.clearQueueOnProfSwitch == true end,
            set   = function(_, val) Ace.db.profile.clearQueueOnProfSwitch = val and true or false end,
        },

        alertsHeader = {
            name  = L["SettingsAlertsHeader"],
            type  = "header",
            order = 15,
        },

        crafterAlert = {
            name  = L["SettingsCrafterAlert"],
            desc  = L["SettingsCrafterAlertDesc"],
            type  = "toggle",
            order = 16,
            get   = function() return Ace.db.profile.crafterAlert end,
            set   = function(_, val) Ace.db.profile.crafterAlert = val end,
        },

        crafterAlertSuppressAudio = {
            name  = L["SettingsCrafterAlertSuppressAudio"],
            desc  = L["SettingsCrafterAlertSuppressAudioDesc"],
            type  = "toggle",
            order = 17,
            get   = function() return Ace.db.profile.crafterAlertSuppressAudio end,
            set   = function(_, val) Ace.db.profile.crafterAlertSuppressAudio = val end,
        },

        crafterAlertSuppressVisual = {
            name  = L["SettingsCrafterAlertSuppressVisual"],
            desc  = L["SettingsCrafterAlertSuppressVisualDesc"],
            type  = "toggle",
            order = 17.5,
            get   = function() return Ace.db.profile.crafterAlertSuppressVisual end,
            set   = function(_, val) Ace.db.profile.crafterAlertSuppressVisual = val end,
        },

        crafterAlertSound = {
            name     = L["SettingsCrafterAlertSound"],
            desc     = L["SettingsCrafterAlertSoundDesc"],
            type     = "select",
            order    = 17.25,
            values   = ALERT_SOUNDS,
            sorting  = ALERT_SOUND_SORTING,
            disabled = function() return Ace.db.profile.crafterAlertSuppressAudio end,
            get      = function() return Ace.db.profile.crafterAlertSound or 878 end,
            set      = function(_, val)
                Ace.db.profile.crafterAlertSound = val
                PlaySound(val)
            end,
        },

        crafterAlertVisual = {
            name     = L["SettingsCrafterAlertVisual"],
            desc     = L["SettingsCrafterAlertVisualDesc"],
            type     = "select",
            order    = 17.75,
            values   = ALERT_VISUALS,
            sorting  = ALERT_VISUAL_SORTING,
            disabled = function() return Ace.db.profile.crafterAlertSuppressVisual end,
            get      = function() return Ace.db.profile.crafterAlertVisual or "flashGold" end,
            set      = function(_, val)
                Ace.db.profile.crafterAlertVisual = val
                if addon.FireCrafterAlertVisual then
                    addon:FireCrafterAlertVisual(val, L["AlertCrafterOnlineBanner"])
                end
            end,
        },

        crafterAlertSuppressLogin = {
            name  = L["SettingsCrafterAlertSuppressLogin"],
            desc  = L["SettingsCrafterAlertSuppressLoginDesc"],
            type  = "toggle",
            order = 18,
            get   = function() return Ace.db.profile.crafterAlertSuppressLogin end,
            set   = function(_, val) Ace.db.profile.crafterAlertSuppressLogin = val end,
        },

        cooldownAlertSuppressProtected = {
            name  = L["SettingsCooldownAlertSuppressProtected"],
            desc  = L["SettingsCooldownAlertSuppressProtectedDesc"],
            type  = "toggle",
            order = 19,
            get   = function() return Ace.db.profile.cooldownAlertSuppressProtected end,
            set   = function(_, val) Ace.db.profile.cooldownAlertSuppressProtected = val end,
        },

        cooldownAlertReminderMinutes = {
            name  = L["SettingsCooldownReminderInterval"],
            desc  = L["SettingsCooldownReminderIntervalDesc"],
            type  = "input",
            order = 19.5,
            get   = function()
                local m = tonumber(Ace.db.profile.cooldownAlertReminderMinutes) or 0
                if m <= 0 then return "" end
                return tostring(m)
            end,
            validate = function(_, val)
                local trimmed = strtrim(val or "")
                if trimmed == "" or trimmed:lower() == "off" then return true end
                local n = tonumber(trimmed)
                if not n or n ~= math.floor(n) then
                    return L["SettingsCooldownReminderInvalid"]
                end
                if n < 0 or n > 1440 then
                    return L["SettingsCooldownReminderInvalid"]
                end
                return true
            end,
            set   = function(_, val)
                local trimmed = strtrim(val or "")
                if trimmed == "" or trimmed:lower() == "off" then
                    Ace.db.profile.cooldownAlertReminderMinutes = 0
                    return
                end
                local n = tonumber(trimmed)
                if n then
                    n = math.floor(n)
                    if n < 0     then n = 0     end
                    if n > 1440  then n = 1440  end
                    Ace.db.profile.cooldownAlertReminderMinutes = n
                end
            end,
        },

        ahHeader = {
            name  = L["SettingsAHHeader"],
            type  = "header",
            order = 19.7,
        },

        ahPriceSources = {
            name  = L["SettingsAHPriceSources"],
            desc  = L["SettingsAHPriceSourcesDesc"],
            type  = "execute",
            width = "double",
            order = 19.72,
            disabled = function()
                local DB = addon:GetItemDB()
                return not (DB and DB.OpenPriceWindow)
            end,
            func  = function()
                local DB = addon:GetItemDB()
                if DB and DB.OpenPriceWindow then DB:OpenPriceWindow() end
            end,
        },

        tooltipHeader = {
            name  = L["SettingsTooltipHeader"],
            type  = "header",
            order = 19.505,
        },
        tooltipShowCrafters = {
            name  = L["SettingsTooltipShowCrafters"],
            desc  = L["SettingsTooltipShowCraftersDesc"],
            type  = "toggle",
            order = 19.51,
            width = "full",
            get   = function() return Ace.db.profile.tooltipShowCrafters ~= false end,
            set   = function(_, val) Ace.db.profile.tooltipShowCrafters = val and true or false end,
        },
        tooltipMaxCrafters = {
            name     = L["SettingsTooltipMaxCrafters"],
            desc     = L["SettingsTooltipMaxCraftersDesc"],
            type     = "range",
            order    = 19.515,
            width    = "double",
            min      = addon.Tooltip.MAX_CRAFTERS_MIN,
            max      = addon.Tooltip.MAX_CRAFTERS_MAX,
            step     = 1,
            disabled = function() return Ace.db.profile.tooltipShowCrafters == false end,
            get      = function() return addon.Tooltip.MaxCrafterNames() end,
            set      = function(_, val) Ace.db.profile.tooltipMaxCrafters = val end,
        },
        tooltipShowIds = {
            name  = L["SettingsTooltipShowIds"],
            desc  = L["SettingsTooltipShowIdsDesc"],
            type  = "toggle",
            order = 19.52,
            width = "full",
            get   = function() return Ace.db.profile.tooltipShowIds == true end,
            set   = function(_, val) Ace.db.profile.tooltipShowIds = val and true or false end,
        },
        tooltipRecipeDetails = {
            name   = L["SettingsTooltipRecipeDetails"],
            desc   = L["SettingsTooltipRecipeDetailsDesc"],
            type   = "select",
            order  = 19.53,
            width  = "full",
            values = function()
                return {
                    auto   = L["SettingsTooltipRecipeDetailsAuto"],
                    always = L["SettingsTooltipRecipeDetailsAlways"],
                    never  = L["SettingsTooltipRecipeDetailsNever"],
                }
            end,
            sorting = { "auto", "always", "never" },
            get   = function() return Ace.db.profile.tooltipRecipeDetails or "auto" end,
            set   = function(_, val) Ace.db.profile.tooltipRecipeDetails = val end,
        },
        tooltipRecipeDifficulty = ToolTipToggle("tooltipRecipeDifficulty", "SettingsTooltipDifficulty", 19.531, true),
        tooltipRecipeSources    = ToolTipToggle("tooltipRecipeSources",    "SettingsTooltipSources",    19.532, true),
        tooltipRecipeUnlearned  = ToolTipToggle("tooltipRecipeUnlearned",  "SettingsTooltipUnlearned",  19.533, true),
        tooltipVendorBuy        = ToolTipToggle("tooltipVendorBuy",        "SettingsTooltipVendorBuy",  19.54),
        tooltipVendorSell       = ToolTipToggle("tooltipVendorSell",       "SettingsTooltipVendorSell", 19.55),

        phaseHeader = {
            name   = L["SettingsTBCPhaseHeader"],
            type   = "header",
            order  = 19.85,
            hidden = function() return not addon.isTBC end,
        },

        tbcAnniversaryPhase = {
            name   = L["SettingsTBCPhase"],
            desc   = L["SettingsTBCPhaseDesc"],
            type   = "select",
            order  = 19.86,
            hidden = function() return not addon.isTBC end,
            values = {
                [1] = L["SettingsTBCPhase1"],
                [2] = L["SettingsTBCPhase2"],
                [3] = L["SettingsTBCPhase3"],
                [4] = L["SettingsTBCPhase4"],
            },
            sorting = { 1, 2, 3, 4 },
            get = function() return Ace.db.profile.tbcAnniversaryPhase or 4 end,
            set = function(_, val)
                Ace.db.profile.tbcAnniversaryPhase = val
                if addon.MainWindow and addon.MainWindow.activeTab == "missing"
                   and addon.MissingRecipesTab and addon.MissingRecipesTab.RefreshList then
                    addon.MissingRecipesTab:RefreshList()
                end
            end,
        },

        debugHeader = {
            name  = L["SettingsDevHeader"],
            type  = "header",
            order = 20,
        },

        debug = {
            name  = L["SettingsDebug"],
            desc  = L["SettingsDebugDesc"],
            type  = "toggle",
            order = 21,
            get   = function() return Ace.db.profile.debug end,
            set   = function(_, val)
                Ace.db.profile.debug = val
                addon.debug = val
            end,
        },

        dataHeader = {
            name  = L["SettingsDataHeader"],
            type  = "header",
            order = 30,
        },

        syncNow = {
            name  = L["SettingsSyncNow"],
            desc  = L["SettingsSyncNowDesc"],
            type  = "execute",
            order = 31,
            func  = function() addon:ForceSync() end,
        },

        purgeGuildData = {
            name  = L["SettingsPurgeGuild"],
            desc  = L["SettingsPurgeGuildDesc"],
            type  = "execute",
            order = 32,
            confirm     = true,
            confirmText = L["SettingsPurgeGuildConfirm"],
            func  = function()
                local gdb = addon:GetGuildDb()
                if gdb then
                    gdb.recipes         = {}
                    gdb.skills          = {}
                    gdb.guildData       = {}
                    gdb.cooldowns       = {}
                    gdb.syncTimes       = {}
                    gdb.specializations = {}
                    gdb.talents         = {}
                    gdb.factions        = {}
                    gdb.hashes          = {}
                    gdb.lastScan        = {}
                    if addon.Scanner and addon.Scanner.ForgetPlayerPulls then
                        addon.Scanner:ForgetPlayerPulls()
                    end
                    Ace.db.char.shoppingList   = {}
                    Ace.db.char.shoppingAlerts = {}
                    Ace.db.char.cooldownAlerts = {}
                end
                addon:Print(L["MsgGuildDataPurged"])
                if addon.BrowserTab and addon.BrowserTab.InvalidateCache then
                    addon.BrowserTab:InvalidateCache()
                end
                addon:DebugPrint("Purge(guild): cleared gdb + invalidated browser cache; activeTab=",
                    addon.MainWindow and addon.MainWindow.activeTab or "?")
                if addon.MainWindow then addon.MainWindow:QueueRefresh() end
            end,
        },

        purgeMyData = {
            name  = L["SettingsPurgeMine"],
            desc  = L["SettingsPurgeMineDesc"],
            type  = "execute",
            order = 33,
            confirm     = true,
            confirmText = L["SettingsPurgeMineConfirm"],
            func  = function()
                local charKey = addon:GetCharacterKey()
                local gdb     = addon:GetGuildDb()
                if gdb then
                    if gdb.recipes then
                        for _, profRecipes in pairs(gdb.recipes) do
                            for _, rd in pairs(profRecipes) do
                                if rd.crafters then rd.crafters[charKey] = nil end
                            end
                        end
                    end
                    if gdb.skills  then gdb.skills[charKey]          = nil end
                    gdb.guildData[charKey]       = nil
                    gdb.cooldowns[charKey]        = nil
                    gdb.syncTimes[charKey]        = nil
                    gdb.specializations[charKey]  = nil
                    if gdb.talents then gdb.talents[charKey] = nil end
                    gdb.factions[charKey]         = nil
                    addon.HashManager:DropCharacterLeaves(addon.Scanner and addon.Scanner.DS, gdb, { charKey })
                end
                addon:Print(L["MsgOwnDataPurged"])
                if addon.BrowserTab and addon.BrowserTab.InvalidateCache then
                    addon.BrowserTab:InvalidateCache()
                end
                if addon.MainWindow then addon.MainWindow:QueueRefresh() end
            end,
        },

        syncLogHeader = {
            name  = L["SettingsSyncLogHeader"],
            type  = "header",
            order = 40,
        },

        syncLogBtn = {
            name  = L["SettingsViewLog"],
            desc  = L["SettingsViewLogDesc"],
            type  = "execute",
            order = 41,
            func  = function() addon:OpenSyncLog() end,
        },

        clearLogBtn = {
            name  = L["SettingsClearLog"],
            type  = "execute",
            order = 42,
            confirm     = true,
            confirmText = L["SettingsClearLogConfirm"],
            func  = function()
                if addon.SyncLog then addon.SyncLog:Clear() end
            end,
        },

            },
        },

        crossguild = {
            name  = L["SettingsTabCrossGuild"],
            type  = "group",
            order = 2,
            args = {

        crossGuildDesc = {
            name     = L["SettingsCrossGuildDesc"],
            type     = "description",
            fontSize = "medium",
            order    = 44,
        },

        sisterGuildsReadOnly = {
            name     = L["SettingsSisterGuildsReadOnly"],
            type     = "description",
            order    = 44.5,
            hidden   = function() return addon:CanEditSisterGuilds() end,
        },

        sisterGuilds = {
            name      = L["SettingsSisterGuilds"],
            desc      = L["SettingsSisterGuildsDesc"],
            type      = "input",
            multiline = 5,
            width     = "full",
            order     = 45,
            disabled  = function() return not addon:CanEditSisterGuilds() end,
            get = function() return table.concat(addon:GetSisterGuilds(), "\n") end,
            set = function(_, val)
                addon:SetSisterGuilds(val)
                if AceRegistry then AceRegistry:NotifyChange("TOGProfessionMaster") end
            end,
        },

        syncConfigBtn = {
            name  = L["SettingsCrossGuildSyncNow"],
            desc  = L["SettingsCrossGuildSyncNowDesc"],
            type  = "execute",
            order = 46,
            func  = function()
                local GR = addon.Scanner and addon.Scanner.GuildRoster
                if GR and GR.BroadcastSisterConfig then GR:BroadcastSisterConfig() end
                if GR and GR.BroadcastSisterRosters then GR:BroadcastSisterRosters() end
            end,
        },

        guildAbbrevs = {
            name      = L["SettingsGuildAbbrevs"],
            desc      = L["SettingsGuildAbbrevsDesc"],
            type      = "input",
            multiline = 3,
            width     = "full",
            order     = 47,
            disabled  = function()
                local GR = addon.Scanner and addon.Scanner.GuildRoster
                return not (GR and GR.GetGuildTag)
            end,
            get = function() return addon:GetGuildAbbrevOverridesText() end,
            set = function(_, val) addon:SetGuildAbbrevOverrides(val) end,
        },

        guildAbbrevsNow = {
            name = function()
                local parts = {}
                for _, s in ipairs(addon:GetSisterGuilds() or {}) do
                    parts[#parts + 1] = s .. "  <" .. (addon:GetGuildAbbrev(s) or "?") .. ">"
                end
                if #parts == 0 then return "" end
                return L["SettingsGuildAbbrevsNow"] .. "\n" .. table.concat(parts, "\n")
            end,
            type  = "description",
            order = 48,
        },

        diagHeader = {
            name  = L["SettingsCrossGuildDiagHeader"],
            type  = "header",
            order = 50,
        },

        diagText = {
            name     = function() return BuildCrossGuildDiagnostics() end,
            type     = "description",
            fontSize = "medium",
            order    = 51,
        },

        diagRefresh = {
            name  = L["SettingsCrossGuildDiagRefresh"],
            desc  = L["SettingsCrossGuildDiagRefreshDesc"],
            type  = "execute",
            order = 52,
            func  = function()
                if AceRegistry then AceRegistry:NotifyChange("TOGProfessionMaster") end
            end,
        },

        pullHeader = {
            name  = L["SettingsCrossGuildPullHeader"],
            type  = "header",
            order = 60,
        },

        pullInput = {
            name  = L["SettingsCrossGuildPull"],
            desc  = L["SettingsCrossGuildPullDesc"],
            type  = "input",
            width = "full",
            order = 61,
            get   = function() return "" end,
            set   = function(_, val)
                local peer = strtrim(val or "")
                if peer ~= "" then addon:PullSisterRoster(peer) end
                if AceRegistry then AceRegistry:NotifyChange("TOGProfessionMaster") end
            end,
        },

            },
        },
    },
}

hooksecurefunc(Ace, "OnInitialize", function(_self)
    AceConfig:RegisterOptionsTable("TOGProfessionMaster", OPTIONS)
    AceDialog:AddToBlizOptions("TOGProfessionMaster", "Ultimate Profession Master")

    Ace.db.char.frames = Ace.db.char.frames or {}
    local frames = Ace.db.char.frames
    if type(frames.settings) ~= "table" then frames.settings = {} end
    frames.settings.status   = frames.settings.status   or {}
    frames.settings.children = frames.settings.children or {}
    frames.settings.groups   = frames.settings.groups   or {}
    AceDialog.Status = AceDialog.Status or {}
    AceDialog.Status["TOGProfessionMaster"] = frames.settings
end)

local function RelayoutTree(widget)
    if type(widget) ~= "table" then return end
    if type(widget.children) == "table" then
        for _, child in ipairs(widget.children) do RelayoutTree(child) end
    end
    if type(widget.DoLayout) == "function" then pcall(widget.DoLayout, widget) end
end

function addon:OpenSettings()
    local frame = AceDialog.OpenFrames and AceDialog.OpenFrames["TOGProfessionMaster"]
    if frame and frame:IsShown() then
        AceDialog:Close("TOGProfessionMaster")
    else
        AceDialog:Open("TOGProfessionMaster")
        if C_Timer and C_Timer.After then
            for _, delay in ipairs({ 0, 0.2 }) do
                C_Timer.After(delay, function()
                    local f = AceDialog.OpenFrames and AceDialog.OpenFrames["TOGProfessionMaster"]
                    if f and f.frame and f.frame:IsShown() then RelayoutTree(f) end
                end)
            end
        end
    end
end

local syncLogWin
local syncLogRefreshTimer
local syncLogLiveHooked
local syncLogListener = {}
local syncLogPaused = false
local syncLogPausedCount = 0

function addon:UpdateSyncLogTitle()
    if not syncLogWin then return end
    local title = L["SyncLogTitle"]
    if syncLogPaused then
        title = title .. string.format(L["SyncLogPausedNote"], syncLogPausedCount)
    end
    syncLogWin:SetTitle(title)
end

function addon:SetSyncLogPaused(paused)
    syncLogPaused = paused and true or false
    if not syncLogPaused then
        syncLogPausedCount = 0
        addon:RefreshSyncLog()
    end
    if syncLogWin and syncLogWin._pauseBtn then
        syncLogWin._pauseBtn:SetText(
            syncLogPaused and L["SyncLogResume"] or L["SyncLogPause"])
    end
    addon:UpdateSyncLogTitle()
end

function addon:OpenSyncLog()
    if syncLogWin then
        syncLogWin:Show()
        addon:RefreshSyncLog()
        return
    end

    Ace.db.char.frames = Ace.db.char.frames or {}
    local st = Ace.db.char.frames.syncLog or {}
    Ace.db.char.frames.syncLog = st
    if not st.width  then st.width  = 560 end
    if not st.height then st.height = 420 end

    local win = AceGUI:Create("Frame")
    win:SetTitle(L["SyncLogTitle"])
    win:SetLayout("Fill")
    win:SetStatusTable(st)
    win:SetCallback("OnClose", function(w) w:Hide() end)
    syncLogWin = win

    local eb = AceGUI:Create("MultiLineEditBox")
    if eb then
        eb:SetLabel(" ")
        eb:DisableButton(true)
        eb:SetFullWidth(true)
        eb:SetFullHeight(true)
        win:AddChild(eb)
        win._editbox = eb

        if eb.editBox and eb.frame then
            local fp, fsz, ff = eb.editBox:GetFont()
            local li = 0
            if eb.editBox.GetTextInsets then li = (eb.editBox:GetTextInsets()) or 0 end
            local meas = eb.frame:CreateFontString(nil, "OVERLAY")
            meas:SetFont(fp, fsz, ff); meas:Hide()
            local function wof(s) meas:SetText(s); return meas:GetStringWidth() end
            local TS = "2026-07-01 10:27:50"
            local cols = {
                { "Time",   0 },
                { "Event",  wof(("%s  "):format(TS)) },
                { "Size",   wof(("%s  %-7s  "):format(TS, "send")) },
                { "Peer",   wof(("%s  %-7s  %9s  "):format(TS, "send", "0 B")) + 10 },
                { "Detail", wof(("%s  %-7s  %9s  %-18s  "):format(TS, "send", "0 B", "guild")) + 10 },
            }
            win._hdrFS = win._hdrFS or {}
            for i, c in ipairs(cols) do
                local h = win._hdrFS[i] or eb.frame:CreateFontString(nil, "OVERLAY")
                h:SetFont(fp, fsz, ff)
                h:SetText(c[1])
                h:ClearAllPoints()
                h:SetPoint("BOTTOMLEFT", eb.editBox, "TOPLEFT", li + c[2], 3)
                win._hdrFS[i] = h
            end
        end

        local edit = eb.editBox
        if edit then
            edit:HookScript("OnTextChanged", function(box, userInput)
                if userInput then
                    box:SetText(syncLogWin and syncLogWin._syncLogText or "")
                    box:ClearFocus()
                end
            end)
        end
    end

    if not win._pauseBtn and win.frame then
        local btn = CreateFrame("Button", nil, win.frame, "UIPanelButtonTemplate")
        btn:SetSize(72, 20)
        btn:SetText(L["SyncLogPause"])
        btn:SetScript("OnClick", function()
            addon:SetSyncLogPaused(not syncLogPaused)
        end)
        local anchor = (win._editbox and win._editbox.frame) or win.frame
        btn:ClearAllPoints()
        btn:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -2, 4)
        btn:SetFrameLevel(win.frame:GetFrameLevel() + 10)
        win._pauseBtn = btn
    end

    if not syncLogLiveHooked then
        syncLogLiveHooked = true
        addon.RegisterCallback(syncLogListener, "SYNC_LOG_UPDATED", function()
            if not (syncLogWin and syncLogWin.frame and syncLogWin.frame:IsShown()) then return end
            if syncLogPaused then
                syncLogPausedCount = syncLogPausedCount + 1
                addon:UpdateSyncLogTitle()
                return
            end
            if syncLogRefreshTimer then return end
            syncLogRefreshTimer = C_Timer.NewTimer(0.3, function()
                syncLogRefreshTimer = nil
                addon:RefreshSyncLog()
            end)
        end)
    end

    addon:SetSyncLogPaused(syncLogPaused)
    addon:RefreshSyncLog()
end

function addon:RefreshSyncLog()
    if not (syncLogWin and syncLogWin._editbox) then return end

    local SL = addon.SyncLog
    local text
    if not SL then
        text = L["SyncLogModuleMissing"]
    else
        local entries = SL:GetEntries()
        if #entries == 0 then
            text = L["SyncLogNoEntries"]
        else
            local lines = {}
            for _, e in ipairs(entries) do
                local nbytes  = tonumber(e.bytes) or 0
                local sizeStr = nbytes > 0 and (nbytes .. " B") or "-"
                local detail  = e.detail or (type(e.bytes) == "string" and e.bytes) or ""
                lines[#lines + 1] = string.format("%s  %-7s  %9s  %-18s  %s",
                    date("%Y-%m-%d %H:%M:%S", e.ts), e.event, sizeStr, e.peer, detail)
            end
            text = table.concat(lines, "\n")
        end
    end

    if syncLogWin._syncLogText ~= text then
        syncLogWin._syncLogText = text
        syncLogWin._editbox:SetText(text)
    end
end
