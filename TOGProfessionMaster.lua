local folderName, addon = ...
local addonName = "TOGProfessionMaster"
local L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

TOGPM        = TOGPM or {}
TOGPM.addon  = addon
addon.name   = addonName
addon.folder = folderName

addon.BrandColor       = "ffFF8000"
addon.ColorYou         = addon.BrandColor
addon.ColorCrafter     = "ffaaaaaa"
addon.ColorOnline      = "ffffffff"
addon.ColorOffline     = "ff888888"

addon.PriceSourceLabels = {
    ["scan"]               = "ItemDB Scan",
    ["auctionator"]        = "Auctionator",
    ["auctioneer"]         = "Auctioneer",
    ["tsm"]                = "TSM",
    ["auctionator-vendor"] = "Auctionator Vendor",
    ["merchant"]           = "Merchant",
    ["vendor-static"]      = "Static Vendor",
    ["vendor-sell-client"] = "Vendor",
    ["vendor-sell-static"] = "Vendor",
}
addon.PriceSourceColors = {
    ["scan"]               = addon.BrandColor,
    ["auctionator"]        = "ff6da9ff",
    ["auctioneer"]         = "ff8fcf7f",
    ["tsm"]                = "fff0c44f",
    ["auctionator-vendor"] = "ff4f8fe8",
    ["merchant"]           = "ff9a9a9a",
    ["vendor-static"]      = "ff777777",
    ["vendor-sell-client"] = "ff9a9a9a",
    ["vendor-sell-static"] = "ff777777",
}

local _GetAddOnMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
addon.Version = _GetAddOnMetadata(folderName, "Version") or "dev"

addon.recipeDB = addon.recipeDB or {}
addon.sourceDB = addon.sourceDB or {}

local Ace = LibStub("AceAddon-3.0"):NewAddon(
    addonName,
    "AceConsole-3.0",
    "AceEvent-3.0",
    "AceTimer-3.0",
    "AceComm-3.0",
    "AceSerializer-3.0",
    "AceHook-3.0"
)
addon.lib = Ace

LibStub("AceCommQueue-1.0"):Embed(Ace)

function Ace:Print(...)
    local out, first = DEFAULT_CHAT_FRAME, 1
    local frame = ...
    if type(frame) == "table" and frame.AddMessage then out, first = frame, 2 end
    local parts = { "|c" .. (addon.BrandColor or "ffFF8000") .. "UPM|r:" }
    for i = first, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    out:AddMessage(table.concat(parts, " "))
end

function Ace:Printf(...)
    local frame = ...
    if type(frame) == "table" and frame.AddMessage then
        return self:Print(frame, string.format(select(2, ...)))
    end
    return self:Print(string.format(...))
end

addon.callbacks = LibStub("CallbackHandler-1.0"):New(addon)

addon.W_MINOR = 36
do
    local W, minor = LibStub("LibAceGUIWidgets-1.0", true)
    addon.W = (W and (minor or 0) >= addon.W_MINOR) and W or nil
    addon.W_LOADED_MINOR = addon.W and minor or 0
end

local Perf = { marks = {}, MAX = 40, scrapeMs = 0, scrapeN = 0, SLOW_MS = 50, STALL_MS = 500 }
addon.Perf = Perf

function Perf.now()
    if GetTimePreciseSec then return GetTimePreciseSec() * 1000 end
    if debugprofilestop then return debugprofilestop() end
    return (GetTime and GetTime() or 0) * 1000
end

function Perf.mark(label, ms, detail)
    local m = Perf.marks
    m[#m + 1] = { label = label, ms = ms, detail = detail, at = GetTime and GetTime() or 0,
                  clock = date("%H:%M:%S") }
    if #m > Perf.MAX then table.remove(m, 1) end
    addon:DebugPrint(("perf: %s -- %.0f ms%s"):format(label, ms, detail and (" (" .. detail .. ")") or ""))
end

function Perf.markIfSlow(label, ms, detail)
    if ms > Perf.SLOW_MS then Perf.mark(label, ms, detail) end
end

function Perf.WatchStalls()
    if Perf.stallTicker then return end
    local profiler = C_AddOnProfiler
    local metric   = Enum and Enum.AddOnProfilerMetric
    if not (profiler and metric and profiler.IsEnabled and profiler.IsEnabled()
            and C_Timer and C_Timer.NewTicker) then
        return
    end
    local over   = metric.CountTimeOver500Ms
    local peakOf = metric.PeakTime
    local lastCount, lastPeak, seen, first = 0, 0, {}, true
    Perf.stallTicker = C_Timer.NewTicker(1, function()
        local count = profiler.GetOverallMetric(over)
        if count == lastCount then return end
        local peak = profiler.GetOverallMetric(peakOf)
        local who = {}
        for _, r in ipairs(profiler.GetTopKAddOnsForMetric(over, 25) or {}) do
            local prev = seen[r.addOnName] or 0
            if r.metricValue > prev then
                who[#who + 1] = ("%s x%d (its peak %.0f ms)"):format(
                    r.addOnName, r.metricValue - prev, profiler.GetAddOnMetric(r.addOnName, peakOf))
                seen[r.addOnName] = r.metricValue
            end
        end
        Perf.mark(("Client stall: %d frame(s) over %d ms"):format(count - lastCount, Perf.STALL_MS),
            peak > lastPeak and peak or Perf.STALL_MS,
            (first and "accrued before the watch began, i.e. the login load -- " or "")
            .. (who[1] and table.concat(who, ", ") or "no single addon's count moved"))
        lastCount, lastPeak, first = count, peak, false
    end)
end

local Warmer = { _queue = {}, budgetMs = 4 }
addon.Warmer = Warmer

local warmFrame = CreateFrame("Frame")
warmFrame:Hide()
warmFrame:SetScript("OnUpdate", function()
    local q = Warmer._queue
    local start   = Perf.now()
    local resumed = 0
    while q[1] do
        local co = q[1]
        local ok, err = coroutine.resume(co)
        resumed = resumed + 1
        if not ok then
            addon:DebugPrint("Warmer: task error:", err)
            table.remove(q, 1)
        elseif coroutine.status(co) == "dead" then
            table.remove(q, 1)
        end
        if Perf.now() - start > Warmer.budgetMs then break end
    end
    if not q[1] then warmFrame:Hide() end
    local spent = Perf.now() - start
    if spent > Perf.SLOW_MS then
        Perf.mark("Background warm tick ran long", spent,
            ("%d resumes against a %d ms budget"):format(resumed, Warmer.budgetMs))
    end
end)

function Warmer:Queue(fn)
    self._queue[#self._queue + 1] = coroutine.create(fn)
    warmFrame:Show()
end

function Warmer:Yield()
    if coroutine.running() then coroutine.yield() end
end

function Warmer:Clear()
    wipe(self._queue)
end

local CURRENT_SCHEMA_VERSION = 7

local GUILD_DB_DEFAULTS = {
    global = {

        recipes = {},

        cooldowns       = {},
        skills          = {},
        specializations = {},
        talents         = {},
        factions        = {},
        syncTimes       = {},

        accountChars    = {},
        altClaims       = {},

        guildRegistry = {
            personal = { name = "Personal Alts", reserved = true },
        },

        pendingPurge = {},

        hashes   = {},
        lastScan = {},

        trainerObservations = {},

        syncLog = {},

    },
}

local SETTINGS_DEFAULTS = {
    profile = {
        minimapButton     = true,
        minimapPos        = 220,
        mailReadyOnly     = false,
        debug             = false,
        persistProfFilter = false,
        savedProfFilter   = 0,
        craftingHandsOff  = true,
        hideCraftingTab   = false,
        crafterAlert                  = true,
        crafterAlertSuppressAudio     = false,
        crafterAlertSuppressVisual    = false,
        crafterAlertSuppressAV        = false,
        crafterAlertSuppressLogin     = true,
        crafterAlertSound             = 878,
        crafterAlertVisual            = "flashGold",
        cooldownAlertSuppressProtected = true,
        cooldownAlertReminderMinutes   = 0,

        tooltipShowCrafters = true,
        tooltipMaxCrafters  = 10,
        tooltipShowIds      = false,

        tooltipVendorBuy  = true,
        tooltipVendorSell = true,

        tooltipRecipeDifficulty = true,
        tooltipRecipeSources    = true,
        tooltipRecipeUnlearned  = true,

        tooltipRecipeDetails = "always",

        tbcAnniversaryPhase = 4,
        releasedOnly = true,

        uiLanguageOverride = "auto",

    },
    global = {
        missingShared = {},
        trainerSkill = {},
    },
    realm = {
        guildMode = false,
    },
    char = {
        shoppingList    = {},

        shoppingAlerts  = {},

        cooldownAlerts  = {},

        bankCounts      = {},

        mailCounts      = {},

        frames          = {},

        craftSelProf    = nil,
        craftQueue      = {},

        profitSubTab    = "live",

        lastMainTab     = "browser",
    },
}

local SLASH_COMMANDS = {
    [""]             = "OpenBrowser",
    ["reagents"]     = "OpenReagents",
    ["minimap"]      = "ShowMinimapButton",
    ["purge"]        = "OpenPurge",
    ["sync"]         = "ForceSync",
    ["status"]       = "PrintStatus",
    ["dsstatus"]     = "PrintDeltaSyncStatus",
    ["perf"]         = "PrintPerf",
    ["versioncheck"] = "PrintVersionCheck",
    ["debug"]        = "ToggleDebug",
    ["craft"]        = "ToggleCraftingTakeover",
    ["spellcache"]   = "DumpSpellCache",
    ["itemgaps"]     = "ReportItemDBGaps",
    ["dumprecipe"]   = "DumpRecipe",
    ["dumphashes"]   = "DumpHashes",
    ["dumpcooldowns"] = "DumpCooldowns",
    ["transmutedebug"] = "DumpTransmuteDiag",
    ["dumpprice"]   = "DumpPrice",
    ["forcebroadcast"] = "ForceBroadcast",
    ["backfill"]     = "RunBackfill",
    ["myalts"]       = "DumpMyAlts",
    ["pullroster"]   = "PullSisterRoster",
    ["xgdiag"]       = "PrintCrossGuildDiagnostics",
    ["whyvisible"]   = "ExplainVisibility",
    ["commtest"]     = "RunCommTest",
    ["opendebug"]    = "DumpOpenDebug",
    ["settings"]     = "OpenSettings",
    ["help"]         = "PrintHelp",
}

addon._SLASH_COMMANDS = SLASH_COMMANDS

function addon:ApplyLocaleOverride()
    local db = addon.lib and addon.lib.db
    local override = db and db.profile and db.profile.uiLanguageOverride or "auto"

    if override == "auto" and not self._localeOverrideApplied then return end

    local AceLocale = LibStub("AceLocale-3.0", true)
    if not AceLocale then return end
    local localeTbl = AceLocale:GetLocale("TOGProfessionMaster", true)
    if not localeTbl then return end

    local Locales = self.Locales or {}
    local enUS    = Locales.enUS or {}
    local target
    if override == "auto" then
        target = Locales[GetLocale()] or enUS
    else
        target = Locales[override]
        if not target then
            addon:DebugPrint("ApplyLocaleOverride: unknown locale", override, "— ignoring")
            return
        end
    end
    self._localeOverrideApplied = (override ~= "auto")

    for k in pairs(localeTbl) do localeTbl[k] = nil end
    for k, v in pairs(enUS) do localeTbl[k] = v end
    for k, v in pairs(target) do localeTbl[k] = v end

    if addon.RebuildLocalizedTables then addon:RebuildLocalizedTables() end
end

function Ace:OnInitialize()
    if addon.LegacyImport then
        addon._legacyOutcome, addon._legacyReason = addon.LegacyImport.Run()
    end
    self.db       = LibStub("AceDB-3.0"):New("UPM_Settings", SETTINGS_DEFAULTS, true)
    addon.guildDb = LibStub("AceDB-3.0"):New("UPM_GuildDB", GUILD_DB_DEFAULTS, true)

    addon:MigrateGuildDb()

    addon:RemapItemKeysToSpellIds()

    addon:RemoveBogusCooldowns()

    if self.db.profile.crafterAlertSuppressAV then
        self.db.profile.crafterAlertSuppressAudio  = true
        self.db.profile.crafterAlertSuppressVisual = true
        self.db.profile.crafterAlertSuppressAV     = false
    end

    addon:MigratePriceSettingsToItemDB()

    addon:MigrateVendorPriceToggles()
    local function migrateProfile() addon:MigrateVendorPriceToggles() end
    self.db.RegisterCallback(addon, "OnProfileChanged", migrateProfile)
    self.db.RegisterCallback(addon, "OnProfileCopied",  migrateProfile)

    addon:ApplyLocaleOverride()

    addon.debug = self.db.profile.debug

    self.Version = addon.Version

    local VC = LibStub("VersionCheck-1.0", true)
    if VC then
        VC:Enable(self)
    end

    local ACQ = LibStub("AceCommQueue-1.0", true)
    if ACQ and ACQ.RegisterSlashCommand then
        ACQ:RegisterSlashCommand("/acq")
    end

    addon:DebugPrint("OnInitialize complete. Version:", addon.Version)
end

function Ace:OnEnable()
    self:RegisterChatCommand("togpm", "OnSlashCommand")
    self:RegisterChatCommand("upm", "OnSlashCommand")

    local legacyMessage = addon.LegacyImport
        and addon.LegacyImport.Message(addon._legacyOutcome, addon._legacyReason)
    if legacyMessage then self:Print(legacyMessage) end

    if addon.debug then addon:EnsureTooltipWidthHook() end

    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnPlayerEnteringWorld")
    self:RegisterEvent("PLAYER_LOGOUT",         "OnPlayerLogout")

    local GuildRoster = LibStub("LibGuildRoster-1.0", true)
    if GuildRoster and GuildRoster.RegisterCallback then
        GuildRoster.RegisterCallback(addon, "OnMemberOnline", function(_, name)
            addon:OnCrafterCameOnline(name)
        end)

        GuildRoster.RegisterCallback(addon, "OnRosterReady", function()
            addon:MigrateSisterGuildsToLibrary()
            addon:MigrateGuildTagsToLibrary()
            addon:OnRosterScopeChanged("ready")
            if addon.External then addon.External:Import() end
            self:ScheduleTimer(function() addon:RunPendingPurge() end, 60)
        end)

        GuildRoster.RegisterCallback(addon, "OnMemberLeft", function()
            addon:OnRosterScopeChanged("left")
        end)
        GuildRoster.RegisterCallback(addon, "OnMemberJoined", function()
            addon:OnRosterScopeChanged("joined")
        end)

        GuildRoster.RegisterCallback(addon, "OnSisterConfigChanged", function(_, names, ts, source)
            addon:OnSisterConfigChanged(names, ts, source)
        end)
        GuildRoster.RegisterCallback(addon, "OnSisterRosterUpdated", function(_, guildKey, source)
            addon:OnSisterRosterUpdated(guildKey, source)
        end)
        GuildRoster.RegisterCallback(addon, "OnGuildTagsChanged", function()
            addon:OnGuildTagsChanged()
        end)
    end

    addon:WatchUGRNicknames()

    addon:DebugPrint("OnEnable complete.")
end

function Ace:OnPlayerEnteringWorld(_event, isInitialLogin, isReloadingUi)
    addon:DebugPrint("PLAYER_ENTERING_WORLD", "login:", isInitialLogin, "reload:", isReloadingUi)

    Perf.WatchStalls()

    local myKey = addon:GetCharacterKey()
    local ac = addon.guildDb.global.accountChars
    ac[myKey] = true
    local staleName = UnitName("player")
    if staleName and ac[staleName .. "-"] then
        ac[staleName .. "-"] = nil
    end
    local realmNow = GetNormalizedRealmName and GetNormalizedRealmName()
    if staleName and realmNow and realmNow ~= "" then
        local legacyKey = staleName .. "-" .. realmNow
        if legacyKey ~= myKey and ac[legacyKey] then
            ac[legacyKey] = nil
            local gdbNow = addon:GetGuildDb()
            if gdbNow then
                gdbNow.pendingPurge = gdbNow.pendingPurge or {}
                gdbNow.pendingPurge[legacyKey] = true
            end
        end
    end

    if addon:GetGuildKey() then
        local gdb = addon:GetGuildDb()
        if gdb then
            local groupArr = {}
            for ck in pairs(addon.guildDb.global.accountChars) do
                if type(ck) == "string" then groupArr[#groupArr + 1] = ck end
            end
            table.sort(groupArr)
            if not gdb.altClaims then gdb.altClaims = {} end
            gdb.altClaims[myKey] = groupArr
            if not gdb.lastScan[myKey] then gdb.lastScan[myKey] = {} end
            gdb.lastScan[myKey].accountchars = GetServerTime()
            local DS = addon.Scanner and addon.Scanner.DS
            if DS then addon.HashManager:InvalidateAccountChars(DS, gdb, myKey) end
        end
    end

    addon.loginInitialized = false
    C_Timer.After(10, function() addon.loginInitialized = true end)

end

local PROF_LOCALE_KEYS = {
    [171] = "ProfAlchemy",        [164] = "ProfBlacksmithing",  [185] = "ProfCooking",
    [333] = "ProfEnchanting",     [202] = "ProfEngineering",    [129] = "ProfFirstAid",
    [165] = "ProfLeatherworking", [186] = "ProfMining",         [197] = "ProfTailoring",
    [182] = "ProfHerbalism",      [393] = "ProfSkinning",       [755] = "ProfJewelcrafting",
    [773] = "ProfInscription",    [356] = "ProfFishing",        [374] = "ProfSmelting",
    [794] = "ProfArchaeology",
}

addon.PROF_NAMES = {}
function addon:RebuildLocalizedTables()
    for profId, lkey in pairs(PROF_LOCALE_KEYS) do
        addon.PROF_NAMES[profId] = L[lkey]
    end
end
addon:RebuildLocalizedTables()

addon.PROF_AVAILABILITY = {
    [755] = function() return addon.isTBC   or addon.isWrath or addon.isCata or addon.isMoP or addon.isRetail end,
    [773] = function() return addon.isWrath or addon.isCata  or addon.isMoP or addon.isRetail end,
    [794] = function() return addon.isCata  or addon.isMoP or addon.isRetail end,
    [129] = function() return not addon.isRetail end,
}

function addon.IsProfessionAvailable(profId)
    local check = addon.PROF_AVAILABILITY[profId]
    if not check then return true end
    return check() == true
end

addon.CRAFTING_PROFS = {
    [171] = true,
    [164] = true,
    [185] = true,
    [333] = true,
    [202] = true,
    [129] = true,
    [165] = true,
    [186] = true,
    [197] = true,
    [755] = true,
    [773] = true,
}

addon.FOREVER_RECIPE_GATHERING = { [182] = true, [393] = true, [356] = true }

local function isForeverClient()
    local lib = LibStub and LibStub("LibProfessionDB-1.0", true)
    return lib ~= nil and lib.IsGameVersion ~= nil and lib:IsGameVersion("Forever")
end
addon.IsForeverClient = isForeverClient

function addon.IsRecipeProfession(profId)
    if addon.CRAFTING_PROFS[profId] then return true end
    return addon.FOREVER_RECIPE_GATHERING[profId] == true and isForeverClient()
end

function addon:OnCrafterCameOnline(charKey)
    if not Ace.db.profile.crafterAlert then return end
    local alerts = Ace.db.char.shoppingAlerts
    if not next(alerts) then return end

    local gdb = addon:GetGuildDb()
    if not gdb or not gdb.recipes then return end

    local alerted  = false
    local shortKey = charKey:match("^(.-)%-") or charKey

    for recipeId in pairs(alerts) do
        for profId, profRecipes in pairs(gdb.recipes) do
            local rd = profRecipes[recipeId]
            if rd and rd.crafters then
                for crafterKey in pairs(rd.crafters) do
                    local match = (crafterKey == charKey)
                    if not match and gdb.altGroups and gdb.altGroups[crafterKey] then
                        for _, altCk in ipairs(gdb.altGroups[crafterKey]) do
                            if altCk == charKey then match = true; break end
                        end
                    end
                    if match then
                        local profName    = addon.PROF_NAMES[profId] or ""
                        local label       = profName ~= "" and (profName .. ": " .. (rd.name or "")) or (rd.name or "")
                        local crafterShort = crafterKey:match("^(.-)%-") or crafterKey
                        if crafterKey == charKey then
                            addon:Print(string.format(L["AlertCrafterOnline"], shortKey, label))
                        else
                            addon:Print(string.format(L["AlertCrafterOnlineAlt"], shortKey, crafterShort, label))
                        end
                        alerted = true
                        break
                    end
                end
            end
            if alerted then break end
        end
    end

    if alerted then
        local suppressLogin = Ace.db.profile.crafterAlertSuppressLogin
                          and not addon.loginInitialized

        local playAudio  = not suppressLogin and not Ace.db.profile.crafterAlertSuppressAudio
        local playVisual = not suppressLogin and not Ace.db.profile.crafterAlertSuppressVisual

        if playAudio then
            PlaySound(Ace.db.profile.crafterAlertSound or 878)
        end

        if playVisual then
            addon:FireCrafterAlertVisual(Ace.db.profile.crafterAlertVisual or "flashGold",
                L["AlertCrafterOnlineBanner"])
        end
    end
end

local VISUAL_FLASH_COLORS = {
    flashGold = "ffffd100",
    flashRed  = "ffff2626",
    flashBlue = "ff408cff",
}
function addon:FireCrafterAlertVisual(style, message)
    if style == "taskbar" then
        if FlashClientIcon then FlashClientIcon() end
        return
    end
    if style == "raidWarning" then
        if RaidNotice_AddMessage and RaidWarningFrame then
            local ci = (ChatTypeInfo and ChatTypeInfo["RAID_WARNING"]) or { r = 1, g = 0.5, b = 0 }
            RaidNotice_AddMessage(RaidWarningFrame, message or "Guild crafter online", ci)
        end
        return
    end
    if style == "errorText" then
        if UIErrorsFrame and UIErrorsFrame.AddMessage then
            UIErrorsFrame:AddMessage(message or "Guild crafter online", 1, 0.82, 0)
        end
        return
    end
    if not addon.W then return end
    addon.W:FlashScreen({
        color   = VISUAL_FLASH_COLORS[style] or VISUAL_FLASH_COLORS.flashGold,
        times   = 3,
        seconds = 0.5,
    })
end

function Ace:OnPlayerLogout()
    addon:DebugPrint("PLAYER_LOGOUT")
end

function Ace:OnSlashCommand(input)
    local trimmed = strtrim(input or "")
    local cmd, args = trimmed:match("^(%S*)%s*(.*)$")
    cmd = (cmd or ""):lower()
    local handler = SLASH_COMMANDS[cmd]
    if handler and addon[handler] then
        addon[handler](addon, args)
    elseif handler and Ace[handler] then
        Ace[handler](Ace, args)
    else
        Ace:PrintHelp()
    end
end

function addon:OpenBrowser()    addon:DebugPrint("OpenBrowser — UI not yet loaded") end
function addon:OpenReagents()   addon:DebugPrint("OpenReagents — UI not yet loaded") end
function addon:ShowMinimapButton() addon:DebugPrint("ShowMinimapButton — UI not yet loaded") end
function addon:OpenPurge()      addon:DebugPrint("OpenPurge — UI not yet loaded") end
function addon:ForceSync()      addon:DebugPrint("ForceSync — sync not yet loaded") end

function addon:PullSisterRoster(args)
    local peer = strtrim(args or "")
    if peer == "" then
        Ace:Print("Usage: /upm pullroster <Name> (an online member of an allied guild)")
        return
    end
    local GR = addon.Scanner and addon.Scanner.GuildRoster
    if not (GR and GR.PullSisterRoster) then
        Ace:Print("|cffff4444Cross-guild sync unavailable|r (LibGuildRoster 0.7.0+ is required).")
        return
    end
    if not GR:PullSisterRoster(peer) then
        Ace:Print("|cffff4444Cross-guild sync unavailable|r (roster not ready, or no guild).")
        return
    end
    Ace:Print("Requesting roster + profession data from " .. peer .. " ...")
    if addon.Scanner and addon.Scanner.RequestSisterData then
        addon.Scanner:RequestSisterData(peer)
    end
end

function addon:DumpRecipe(args)
    local name = strtrim(args or "")
    if name == "" then
        Ace:Print("Usage: /upm dumprecipe <recipe name>")
        return
    end
    local gdb = addon:GetGuildDb()
    if not gdb then Ace:Print("|cffff4444No guild DB|r"); return end

    local found = 0
    if addon.recipeDB then
        for profId, profMeta in pairs(addon.recipeDB) do
            for recipeId, meta in pairs(profMeta) do
                if meta.name == name then
                    found = found + 1
                    Ace:Print(("|cffda8cff[prof %d]|r recipeId=%s teaches=%s craftedItemId=%s"):format(
                        profId, tostring(recipeId), tostring(meta.teaches), tostring(meta.craftedItemId)))
                    Ace:Print(("  requiredSkill=%s"):format(tostring(meta.requiredSkill)))
                    if meta.reagents then
                        local n = 0; for _ in pairs(meta.reagents) do n = n + 1 end
                        Ace:Print(("  reagents (%d):"):format(n))
                        for itemId, count in pairs(meta.reagents) do
                            Ace:Print(("    [item %s] count=%s"):format(tostring(itemId), tostring(count)))
                        end
                    end
                    local rd = gdb.recipes and gdb.recipes[profId] and gdb.recipes[profId][recipeId]
                    local crafters = {}
                    if rd and rd.crafters then
                        for ck, tag in pairs(rd.crafters) do
                            crafters[#crafters + 1] = ck .. "(" .. tostring(tag) .. ")"
                        end
                    end
                    Ace:Print(("  crafters: %s"):format(table.concat(crafters, ", ")))
                end
            end
        end
    end
    if found == 0 then
        Ace:Print(("|cffff4444No recipe named '%s' found in addon.recipeDB|r"):format(name))
    end
end

function addon:RunBackfill()
    Ace:Print("|cffaaaaaav0.7.0: metadata lives in addon.recipeDB; nothing to backfill.|r")
end

function addon:DumpMyAlts()
    Ace:Print("|c" .. (addon.BrandColor or "ffFF8000") .. "[UPM] My Characters diagnostic|r")
    local ac = addon.guildDb and addon.guildDb.global and addon.guildDb.global.accountChars
    if not ac then
        Ace:Print("  global.accountChars: |cffff4444nil|r (db not loaded)")
        return
    end
    local keys = {}
    for k, v in pairs(ac) do keys[#keys + 1] = tostring(k) .. " = " .. tostring(v) end
    table.sort(keys)
    Ace:Print(("  global.accountChars (%d entries):"):format(#keys))
    for _, line in ipairs(keys) do Ace:Print("    " .. line) end

    Ace:Print("  IsMyCharacter() result for every known charKey:")
    local seen = {}
    addon:ForEachGuildBucket(function(bucket)
        for ck in pairs(bucket.skills or {})      do seen[ck] = true end
        for ck in pairs(bucket.cooldowns or {})   do seen[ck] = true end
        for ck in pairs(bucket.guildData or {})   do seen[ck] = true end
    end)
    local sorted = {}
    for ck in pairs(seen) do sorted[#sorted + 1] = ck end
    table.sort(sorted)
    local n_mine, n_others = 0, 0
    for _, ck in ipairs(sorted) do
        local is_mine = addon:IsMyCharacter(ck)
        if is_mine then n_mine = n_mine + 1
        else            n_others = n_others + 1 end
        local marker = is_mine and "|cff00ff00MINE|r" or "|cff888888other|r"
        Ace:Print(string.format("    %s  %s", marker, ck))
    end
    Ace:Print(string.format("  Totals: |cff00ff00%d mine|r, |cff888888%d other|r",
        n_mine, n_others))
end

function addon:DumpHashes()
    local gdb = addon:GetGuildDb()
    if not gdb or not gdb.hashes then
        Ace:Print("|cffff4444No guild DB or hash cache|r")
        return
    end
    local keys = {}
    for k in pairs(gdb.hashes) do keys[#keys + 1] = k end
    table.sort(keys)
    Ace:Print(("|cffda8cffHash leaves (%d):|r"):format(#keys))
    for _, k in ipairs(keys) do
        local e = gdb.hashes[k]
        Ace:Print(("  %s = hash:%s updatedAt:%s"):format(k,
            tostring(e.hash), tostring(e.updatedAt)))
    end
end

function addon:DumpCooldowns(args)
    local charKey = strtrim(args or "")
    local gdb = addon:GetGuildDb()
    if not gdb then Ace:Print("|cffff4444No guild DB|r"); return end
    if charKey == "" then
        Ace:Print("|cffda8cffCooldown buckets:|r")
        for ck, bucket in pairs(gdb.cooldowns or {}) do
            local n = 0
            for _ in pairs(bucket) do n = n + 1 end
            Ace:Print(("  %s — %d entries"):format(ck, n))
        end
        return
    end
    local bucket = gdb.cooldowns and gdb.cooldowns[charKey]
    if not bucket then
        Ace:Print(("|cffff4444No cooldown data for %s|r"):format(charKey))
        return
    end
    local now = GetServerTime()
    Ace:Print(("|cffda8cff%s cooldowns:|r"):format(charKey))
    for spellId, expiresAt in pairs(bucket) do
        local remaining = expiresAt - now
        local name = addon.Spell.GetInfo(spellId) or "?"
        Ace:Print(("  [%s] %s expiresAt=%d remaining=%ds"):format(
            tostring(spellId), name, expiresAt, remaining))
    end
end

function addon:DumpTransmuteDiag()
    if addon.RefreshTransmuteCatalogueFromRecipes then
        local added = addon:RefreshTransmuteCatalogueFromRecipes()
        if added > 0 then
            Ace:Print(("|cff88ff88Augmented catalogue with %d new transmute IDs from recipe DB|r"):format(added))
        end
    end

    local data = addon:GetCooldownData()
    if not data or not data.transmutes then
        Ace:Print("|cffff4444No cooldown data — addon.isVanilla/etc. not set?|r")
        return
    end
    local charKey = addon:GetCharacterKey()
    local gdb     = addon:GetGuildDb()

    Ace:Print("|cffda8cffTransmute diagnostic for|r " .. tostring(charKey))

    local apiActive = {}
    local total = 0
    for spellId, name in pairs(data.transmutes) do
        total = total + 1
        local start, duration, _, _, secret = addon.Spell.GetCooldown(spellId)
        if secret then
            Ace:Print("  [API] cooldowns are hidden from addons right now (combat) -- try again out of combat")
            return
        end
        if start and start > 0 and duration and duration > 1.5 then
            local remaining = (start + duration) - GetTime()
            apiActive[spellId] = { name = name, start = start, duration = duration, remaining = remaining }
        end
    end
    Ace:Print(("  [API] %d transmute IDs in catalogue; on-cooldown: %d"):format(
        total, (function() local n = 0; for _ in pairs(apiActive) do n = n + 1 end; return n end)()))
    for spellId, info in pairs(apiActive) do
        Ace:Print(("    %d (%s) start=%.1f duration=%.0f remaining=%.0fs"):format(
            spellId, info.name, info.start, info.duration, info.remaining))
    end

    local recipeKnown = {}
    if gdb and gdb.recipes and gdb.recipes[171] then
        for _, rd in pairs(gdb.recipes[171]) do
            if rd.crafters and rd.crafters[charKey]
               and rd.spellId and data.transmutes[rd.spellId] then
                recipeKnown[rd.spellId] = rd.name
            end
        end
    end
    Ace:Print(("  [Recipes] gdb.recipes[171] crafters[%s] entries matching transmutes: %d"):format(
        charKey, (function() local n = 0; for _ in pairs(recipeKnown) do n = n + 1 end; return n end)()))
    for spellId, name in pairs(recipeKnown) do
        Ace:Print(("    %d (%s)"):format(spellId, name))
    end

    local isSpellKnownTrue = 0
    for spellId in pairs(data.transmutes) do
        if addon.Spell.IsKnown(spellId, false) then
            isSpellKnownTrue = isSpellKnownTrue + 1
        end
    end
    Ace:Print(("  [IsSpellKnown] returns true for %d / %d transmute IDs"):format(
        isSpellKnownTrue, total))

    local stored = {}
    if gdb and gdb.cooldowns and gdb.cooldowns[charKey] then
        for spellId, expiresAt in pairs(gdb.cooldowns[charKey]) do
            if data.transmutes[spellId] then
                stored[spellId] = expiresAt
            end
        end
    end
    local now = GetServerTime()
    Ace:Print(("  [gdb.cooldowns[%s]] transmute entries stored: %d"):format(
        charKey, (function() local n = 0; for _ in pairs(stored) do n = n + 1 end; return n end)()))
    for spellId, expiresAt in pairs(stored) do
        local remaining = expiresAt - now
        local label = remaining > 0 and (("%ds remaining"):format(remaining)) or "Ready"
        Ace:Print(("    %d (%s) expiresAt=%d %s"):format(
            spellId, data.transmutes[spellId] or "?", expiresAt, label))
    end

    local profCount, withSpellId, transmuteByName = 0, 0, {}
    if gdb and gdb.recipes and gdb.recipes[171] then
        for _, rd in pairs(gdb.recipes[171]) do
            if rd.crafters and rd.crafters[charKey] then
                profCount = profCount + 1
                if rd.spellId then withSpellId = withSpellId + 1 end
                if type(rd.name) == "string" and rd.name:find("[Tt]ransmute") then
                    transmuteByName[rd.name] = rd.spellId or "(nil spellId)"
                end
            end
        end
    end
    Ace:Print(("  [gdb.recipes[171] total for %s] %d recipes, %d with spellId"):format(
        charKey, profCount, withSpellId))
    Ace:Print("  [recipes whose name contains 'Transmute']:")
    for name, spellId in pairs(transmuteByName) do
        Ace:Print(("    %s -> spellId=%s%s"):format(
            name, tostring(spellId),
            (type(spellId) == "number" and data.transmutes[spellId]) and " (in catalogue)" or ""))
    end

    Ace:Print("  [Spellbook 'Transmute*' entries]:")
    local sbHits = 0
    local numTabs = (GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo)
                    and GetNumSpellTabs() or 0
    for tab = 1, numTabs do
        local _, _, offset, numSpells = GetSpellTabInfo(tab)
        for j = 1, (numSpells or 0) do
            local idx = offset + j
            local _, sId = GetSpellBookItemInfo(idx, "spell")
            if sId then
                local sName = addon.Spell.GetInfo(sId)
                if sName and sName:find("[Tt]ransmute") then
                    sbHits = sbHits + 1
                    Ace:Print(("    %s -> spellId=%d%s"):format(
                        sName, sId,
                        data.transmutes[sId] and " (in catalogue)" or " (NOT in catalogue)"))
                end
            end
        end
    end
    if sbHits == 0 then
        Ace:Print("    (no 'Transmute*' spells in the spellbook)")
    end
end

function addon:ForceBroadcast()
    if not addon.Scanner then
        Ace:Print("|cffff4444Scanner not available yet|r")
        return
    end
    addon.Scanner._lastBroadcastAt = 0
    addon.Scanner._lastBroadcastHashes = nil
    addon.Scanner:BroadcastHashes()
    Ace:Print(L["SlashForceBroadcastSent"])
end

local ttWidthLastItem = nil

local function ttWidthReport()
    if not addon.debug then return end
    local tip = _G.GameTooltip
    if not tip or not tip.IsShown or not tip:IsShown() then return end

    local okItem, _, itemLink = pcall(tip.GetItem, tip)
    if not okItem or type(itemLink) ~= "string" or itemLink == "" then return end

    if ttWidthLastItem == itemLink then return end
    ttWidthLastItem = itemLink

    local name = tip:GetName()
    if not name then return end

    Ace:Print(("|cffFF8000ttwidth|r frame=%.1f  lines=%d"):format(
        tip:GetWidth() or 0, tip:NumLines() or 0))

    local frameW = tip:GetWidth() or 0
    local widest, widestText = 0, "(none)"
    for i = 1, (tip:NumLines() or 0) do
        local lfs = _G[name .. "TextLeft" .. i]
        local rfs = _G[name .. "TextRight" .. i]
        local lw  = (lfs and lfs.GetStringWidth and lfs:IsShown() and lfs:GetStringWidth()) or 0
        local rw  = (rfs and rfs.GetStringWidth and rfs:IsShown() and rfs:GetStringWidth()) or 0
        local lt  = lfs and lfs:GetText() or nil
        local rt  = rfs and rfs:GetText() or nil
        if rt == "" then rt, rw = nil, 0 end

        local cost  = lw + rw
        local wraps = cost > frameW

        if lt and lt ~= "" then
            if not wraps and cost > widest then
                widest = cost
                widestText = rt and (lt .. "  ⟷  " .. rt) or lt
            end
            if rt then
                Ace:Print(("  %2d %6.1f+%-6.1f %s %s | %s"):format(
                    i, lw, rw, wraps and "|cff808080wraps|r" or "     ", lt, rt))
            else
                Ace:Print(("  %2d %6.1f        %s %s"):format(
                    i, lw, wraps and "|cff808080wraps|r" or "     ", lt))
            end
        end
    end
    Ace:Print(("|cffFF8000SETS THE WIDTH|r %.1f of %.1f frame (rest is padding/gap)  %s"):format(
        widest, frameW, widestText))
end

function addon:EnsureTooltipWidthHook()
    if addon._ttWidthHooked then return end
    if not (_G.GameTooltip and hooksecurefunc) then return end
    addon._ttWidthHooked = true
    hooksecurefunc(_G.GameTooltip, "Show", function()
        if addon.debug and C_Timer and C_Timer.After then
            C_Timer.After(0, ttWidthReport)
        end
    end)
end

function addon:DumpSpellCache()
    local cache = addon.Scanner:BuildSpellNameCache()
    local count = 0
    for _ in pairs(cache) do
        count = count + 1
    end
    Ace:Print("Spellbook cache: " .. count .. " entries")
    if count == 0 then
        Ace:Print("|cffff4444No entries — spellbook may be empty or API unavailable|r")
    else
        local i = 0
        for name, id in pairs(cache) do
            i = i + 1
            if i > 10 then
                Ace:Print("  ... (" .. (count - 10) .. " more)")
                break
            end
            Ace:Print("  [" .. id .. "] " .. name)
        end
    end
end

function addon:DumpPrice(args)
    local raw = strtrim(args or "")
    local itemId = tonumber(raw)
    if not itemId and raw ~= "" then
        itemId = tonumber(raw:match("item:(%d+)"))
    end
    if not itemId then
        Ace:Print("Usage: /upm dumpprice <itemId|itemLink>")
        return
    end

    if not addon.Price then
        Ace:Print("|cffff4444Price module not loaded|r")
        return
    end

    local itemName = addon.Item.GetInfo(itemId) or ("item:" .. tostring(itemId))
    Ace:Print(("|cffda8cffPrice diagnostic|r for %s (%d)"):format(tostring(itemName), itemId))

    local function line(label, p, src, age)
        Ace:Print(("  %s: %s  src=%s%s"):format(label,
            p and addon.Price.Money(p) or "nil", tostring(src),
            age and ("  age=" .. tostring(age)) or ""))
    end
    line("Get (worth)",       addon.Price.Get(itemId))
    line("GetReagentCost",    addon.Price.GetReagentCost(itemId))
    line("GetVendorBuy",      addon.Price.GetVendorBuy(itemId))
    line("GetVendorSell",     addon.Price.GetVendorSell(itemId))
    line("GetSaleLive",       addon.Price.GetSaleLive(itemId))
    line("GetSaleHistorical", addon.Price.GetSaleHistorical(itemId))
    local DB = self:GetItemDB()
    if not (DB and DB.GetPrice) then
        Ace:Print("  ItemDB carries no price API (older than MINOR 25): AH sources answer nothing.")
    else
        Ace:Print("  Sources and toggles: /itemdb   Per-source answers: /itemdb price " .. itemId)
    end
end

function addon:MigrateVendorPriceToggles()
    local profile = Ace and Ace.db and Ace.db.profile
    if not profile then return end
    if profile.tooltipVendorPrices == false then
        profile.tooltipVendorBuy  = false
        profile.tooltipVendorSell = false
    end
    profile.tooltipVendorPrices = nil
end

function addon:MigratePriceSettingsToItemDB()
    local profile = Ace and Ace.db and Ace.db.profile
    if not profile then return 0 end
    local DB = self:GetItemDB()
    local canWrite = DB and DB.SetPriceSetting and DB.GetPriceSetting
    local global = Ace.db.global
    local stamped = global and global.priceSettingsMigrated == true
    local MAP = {
        useTOGPMAH               = "useOwnScan",
        autoScanAH               = "autoScan",
        ahScanDelay              = "scanDelay",
        useAuctionator           = "useAuctionator",
        useAuctionatorHistorical = "useAuctionatorHistorical",
        useAuctioneer            = "useAuctioneer",
        useAuctioneerCached      = "useAuctioneerCached",
        useTSM                   = "useTSM",
        useTSMAppHelper          = "useTSMAppHelper",
    }
    local written = 0
    local ORDER = { "useTOGPMAH", "autoScanAH", "ahScanDelay",
                    "useAuctionator", "useAuctionatorHistorical",
                    "useAuctioneer", "useAuctioneerCached",
                    "useTSM", "useTSMAppHelper" }
    for _, oldKey in ipairs(ORDER) do
        local value = profile[oldKey]
        if value ~= nil then
            if canWrite then
                if not stamped then
                    local newKey = MAP[oldKey]
                    local ok, current = pcall(DB.GetPriceSetting, DB, newKey)
                    if oldKey == "useTSMAppHelper" and value == false then ok = false end
                    if ok and current ~= value then
                        local okSet, accepted = pcall(DB.SetPriceSetting, DB, newKey, value)
                        if okSet and accepted then written = written + 1 end
                    end
                end
                profile[oldKey] = nil
            end
        end
    end
    if canWrite and global then global.priceSettingsMigrated = true end
    local fr = Ace.db.factionrealm
    if fr then fr.ahPrices, fr.vendorPrices = nil, nil end
    return written
end

function addon:ReportItemDBGaps(args)
    local DB = self:GetItemDB()
    if not (DB and DB:IsReady()) then
        Ace:Print("LibItemDB not ready (is the ItemDB addon enabled?).")
        return
    end
    local rdb = self.recipeDB
    if not rdb then Ace:Print("No recipe data loaded.") return end

    local onlyProf = tonumber(strtrim(args or ""))
    local total, unknown, nostat, shown = 0, 0, 0, 0
    local CAP = 60
    Ace:Print("|cffFF8000LibItemDB gaps|r — crafted items with no stat data:")
    for pid, recipes in pairs(rdb) do
        if recipes and (not onlyProf or pid == onlyProf) then
            for _, m in pairs(recipes) do
                local cid = m.craftedItemId
                if cid then
                    total = total + 1
                    local known = DB:HasItem(cid)
                    local stats = known and DB:GetStats(cid)
                    if not known then
                        unknown = unknown + 1
                        if shown < CAP then
                            shown = shown + 1
                            Ace:Print(("  prof %d  item %d  \226\128\148 not in ItemDB"):format(pid, cid))
                        end
                    elseif not (stats and next(stats)) then
                        nostat = nostat + 1
                        if shown < CAP then
                            shown = shown + 1
                            Ace:Print(("  prof %d  item %d  %s \226\128\148 no stats")
                                :format(pid, cid, DB:GetName(cid) or "?"))
                        end
                    end
                end
            end
        end
    end
    Ace:Print(("Scanned %d crafted items: %d not in ItemDB, %d with no stats%s."):format(
        total, unknown, nostat, (shown >= CAP) and (" (showing first " .. CAP .. ")") or ""))
    if shown >= CAP then
        Ace:Print("Tip: scope with /upm itemgaps <profId> to list the rest.")
    end
end

function addon:ToggleDebug(args)
    local arg = strtrim(args or ""):lower()
    if arg == "on" then
        addon.debug = true
    elseif arg == "off" then
        addon.debug = false
    else
        addon.debug = not addon.debug
    end
    Ace.db.profile.debug = addon.debug
    Ace:Print(string.format(L["SlashDebugToggleFormat"],
        addon.debug and L["SlashDebugEnabled"] or L["SlashDebugDisabled"]))
    if addon.debug then
        addon:EnsureTooltipWidthHook()
        Ace:Print("Tooltip widths will be reported on hover (one report per item).")
    end
end

function addon:ToggleCraftingTakeover(args)
    local Engine = addon.CraftingEngine
    if not Engine then
        Ace:Print("Crafting engine not loaded.")
        return
    end
    local arg = strtrim(args or ""):lower()
    local on
    if arg == "on" then
        on = true
    elseif arg == "off" then
        on = false
    else
        on = not Engine:IsTakeoverEnabled()
    end
    Engine:SetTakeoverEnabled(on)
    Ace:Print("Crafting window takeover: " .. (on and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
end

function addon:PrintVersionCheck()
    local VC = LibStub and LibStub:GetLibrary("VersionCheck-1.0", true)
    if not VC then
        Ace:Print("|cffff4444VersionCheck-1.0 library not available|r")
        return
    end
    local hostEntry = VC.hosts and VC.hosts[addonName]
    if not hostEntry then
        Ace:Print("|cffff4444" .. addonName .. " not registered with VersionCheck-1.0|r")
        return
    end
    VC:FireBatch()
    Ace:Print("Version check broadcast sent — waiting 21 seconds for responses...")
    C_Timer.After(21, function()
        local myVersion = addon.Version or "dev"
        local myPlayer  = addon:GetCharacterKey()
        local responses = hostEntry.VersionResponses or {}
        local list = {}
        for sender, version in pairs(responses) do
            table.insert(list, { name = sender, version = tostring(version) })
        end
        table.sort(list, function(a, b)
            local cmp = VC:CompareVersion(b.version, a.version)
            if cmp ~= 0 then return cmp > 0 end
            return a.name < b.name
        end)
        Ace:Print("Version check: " .. #list .. " guild member(s) responded")
        Ace:Print("  " .. myPlayer .. ": " .. myVersion .. " (you)")
        for _, entry in ipairs(list) do
            Ace:Print("  " .. entry.name .. ": " .. entry.version)
        end
        if #list == 0 then
            Ace:Print("  No responses received.")
        end
    end)
end

function Ace:PrintHelp()
    self:Print(L["SlashHelpHeader"])
    self:Print("  /togpm still works the same as /upm for every command below")
    self:Print("  /upm              \226\128\148 " .. L["SlashHelpOpen"])
    self:Print("  /upm reagents     \226\128\148 " .. L["SlashHelpReagents"])
    self:Print("  /upm minimap      \226\128\148 " .. L["SlashHelpMinimap"])
    self:Print("  /upm purge        \226\128\148 " .. L["SlashHelpPurge"])
    self:Print("  /upm settings     \226\128\148 " .. L["SlashHelpSettings"])
    self:Print("  /upm sync         \226\128\148 " .. L["SlashHelpSync"])
    self:Print("  /upm status       \226\128\148 " .. L["SlashHelpStatus"])
    self:Print("  /upm dsstatus     \226\128\148 DeltaSync multi-host health check"
        .. " (namespace / MINOR / prefixes / P2P)")
    self:Print("  /upm versioncheck \226\128\148 " .. L["SlashHelpVersionCheck"])
    self:Print("  /upm dumpprice <itemId|itemLink> \226\128\148 Dump full price diagnostics for an item")
    self:Print("  /upm commtest [name] \226\128\148 Probe which addon-message channels the server relays")
    self:Print("  /upm whyvisible <name> \226\128\148 Explain why a character is still shown (or hidden)")
    self:Print("  /upm perf         \226\128\148 Timings of the last opens, draws, builds and syncs;"
        .. " every addon's worst frame; the saved data's size")
    self:Print("  /upm opendebug    \226\128\148 Every attempt this session to open a profession"
        .. " from the Crafting tab, with what blocked it")
    self:Print("  /upm debug        \226\128\148 " .. L["SlashHelpDebug"])
    self:Print("  /upm help         \226\128\148 " .. L["SlashHelpHelp"])
end

function Ace:DumpOpenDebug()
    local E = addon.CraftingEngine
    if E and E.DumpOpenLog then E:DumpOpenLog() else self:Print("Crafting engine not loaded.") end
end

function Ace:PrintPerf()
    local P = addon.Perf
    self:Print("Perf -- timed sections this session (newest last):")
    if #P.marks == 0 then
        self:Print("  (nothing timed yet -- open the window, then run this again)")
    end
    for _, m in ipairs(P.marks) do
        self:Print(("  %s  %6.0f ms  %s%s"):format(m.clock or "--:--:--", m.ms, m.label,
            m.detail and ("  " .. m.detail) or ""))
    end
    if P.scrapeN > 0 then
        self:Print(("  item tooltip scrapes this session: %d, %.0f ms total, %.2f ms each")
            :format(P.scrapeN, P.scrapeMs, P.scrapeMs / P.scrapeN))
    end

    local profiler = C_AddOnProfiler
    local metric   = Enum and Enum.AddOnProfilerMetric
    if profiler and metric and profiler.IsEnabled and profiler.IsEnabled() then
        self:Print("Perf -- the client's addon profiler, worst single frame since login (ms):")
        self:Print(("  whole client %.0f | all addons together %.0f (frames over 500 / 1000 ms: %d / %d) | %s %.0f "
                 .. "(its frames over 100 / 500 / 1000 ms: %d / %d / %d)"):format(
            profiler.GetApplicationMetric(metric.PeakTime),
            profiler.GetOverallMetric(metric.PeakTime),
            profiler.GetOverallMetric(metric.CountTimeOver500Ms),
            profiler.GetOverallMetric(metric.CountTimeOver1000Ms),
            folderName, profiler.GetAddOnMetric(folderName, metric.PeakTime),
            profiler.GetAddOnMetric(folderName, metric.CountTimeOver100Ms),
            profiler.GetAddOnMetric(folderName, metric.CountTimeOver500Ms),
            profiler.GetAddOnMetric(folderName, metric.CountTimeOver1000Ms)))
        for _, r in ipairs(profiler.GetTopKAddOnsForMetric(metric.PeakTime, 5) or {}) do
            self:Print(("  %6.0f ms  %s  (frames over 500 / 1000 ms: %d / %d)"):format(
                r.metricValue, r.addOnName,
                profiler.GetAddOnMetric(r.addOnName, metric.CountTimeOver500Ms),
                profiler.GetAddOnMetric(r.addOnName, metric.CountTimeOver1000Ms)))
        end
        self:Print("  (the client blames a frame on the addon that CREATED the frame it ran on, so a shared "
            .. "library's line -- Ace3 -- carries every Ace addon's events, timers and comm, this one's included; "
            .. "the line above for " .. folderName .. " covers only its own frames. The login stages therefore "
            .. "time themselves and appear in the marks.)")
        self:Print(P.stallTicker
            and ("  stall watch: on -- a frame over %d ms by any addon leaves a 'Client stall' mark "
                 .. "with the clock time"):format(P.STALL_MS)
            or  "  stall watch: not running (no C_Timer, or PLAYER_ENTERING_WORLD has not fired)")
    else
        self:Print("Perf -- this client has no addon profiler (C_AddOnProfiler); only the marks above are available")
    end

    local gdb = addon:GetGuildDb()
    if not gdb then return end
    local function n(t) local c = 0; for _ in pairs(t or {}) do c = c + 1 end; return c end
    local function entries(t)
        local c = 0
        for _, sub in pairs(t or {}) do
            if type(sub) == "table" then for _ in pairs(sub) do c = c + 1 end else c = c + 1 end
        end
        return c
    end
    local pairsN, recipesN = 0, 0
    for _, prof in pairs(gdb.recipes or {}) do
        for _, rd in pairs(prof) do
            recipesN = recipesN + 1
            pairsN = pairsN + n(rd.crafters)
        end
    end
    self:Print("Perf -- saved data (entries; each is roughly one line of the SavedVariables file):")
    self:Print(("  recipes: %d recipes, %d recipe-crafter pairs"):format(recipesN, pairsN))
    self:Print(("  skills %d | cooldowns %d | hashes %d | lastScan %d | syncLog %d")
        :format(entries(gdb.skills), entries(gdb.cooldowns), n(gdb.hashes), entries(gdb.lastScan), n(gdb.syncLog)))
    self:Print(("  altClaims %d entries | altGroups %d entries (%s)")
        :format(entries(gdb.altClaims), entries(gdb.altGroups),
                rawget(gdb, "altGroups") and "WRITTEN to disk" or "derived, not written"))
    self:Print("  prices: ItemDB's store (/itemdb) -- nothing price-related is saved by this addon")
end

function addon:Print(...)
    Ace:Print(...)
end

function addon:DebugPrint(...)
    if not addon.debug then return end
    local t = date("%H:%M:%S")
    Ace:Print("|cffaaaaff[DEBUG " .. t .. "]|r", ...)
end

function addon.IsBorrowedValue(recipeId, field)
    if not recipeId then return nil end
    local pdb = addon.GetProfessionDB and addon:GetProfessionDB()
    if not (pdb and pdb.IsBorrowed) then return nil end
    return pdb:IsBorrowed(recipeId, field)
end

function addon.UnconfirmedText()
    return L["Unconfirmed"] or "unconfirmed"
end

function addon.IsUnanchoredDifficulty(tiers, requiredSkill, recipeId)
    if type(tiers) ~= "table" or tiers[1] ~= 1 then return false end
    if requiredSkill == nil then return true end
    return addon.IsBorrowedValue(recipeId, "requiredSkill") ~= nil
end

function addon.LearnSkillFrom(requiredSkill, tiers)
    if requiredSkill then return requiredSkill end
    if type(tiers) ~= "table" or addon.IsUnanchoredDifficulty(tiers, nil) then return nil end
    return tiers[1]
end

function addon.RecipeLearnSkill(meta)
    if not meta then return nil end
    return addon.LearnSkillFrom(meta.requiredSkill, meta.difficulty)
end

function addon:GetCharacterKey(name, realm)
    if not name and not realm then
        local GR = LibStub and LibStub("LibGuildRoster-1.0", true)
        if GR and GR.RegionalNames and GR:RegionalNames() and GR.GetNormalizedPlayer then
            local key = GR:GetNormalizedPlayer()
            if key then return key end
        end
    end
    local r = realm or (GetNormalizedRealmName and GetNormalizedRealmName()) or ""
    return (name or UnitName("player")) .. "-" .. r
end

function addon:GetGuildKey()
    local guildName = GetGuildInfo("player")
    if not guildName or guildName == "" then return nil end
    local faction = UnitFactionGroup("player") or "Neutral"
    return faction .. "-" .. guildName
end

function addon:NormalizeGuildKey(key)
    local faction, _, guild = key:match("^([^%-]+)%-([%a%d]+)%-(.+)$")
    if faction then
        return faction .. "-" .. guild
    end
    return key
end

addon.NoGuildBucketKey = "__noguild"

function addon:GetGuildDb()
    return addon.guildDb.global
end

addon.PersonalTag = "personal"

local FNV_OFFSET = 2166136261
local FNV_PRIME  = 16777619
local bit_band, bit_bxor = bit.band, bit.bxor

local function fnv1aHash6(str)
    local h = FNV_OFFSET
    for i = 1, #str do
        h = bit_bxor(h, str:byte(i))
        h = bit_band(h * FNV_PRIME, 0xFFFFFFFF)
    end
    return string.format("%06x", bit_band(h, 0xFFFFFF))
end

local tagCache = {}

function addon:GetGuildTagFor(guildKey, faction, guildName)
    if not guildKey or guildKey == "" then return addon.PersonalTag end
    local tag = tagCache[guildKey]
    if not tag then
        tag = fnv1aHash6(guildKey)
        tagCache[guildKey] = tag
    end
    local gdb = self:GetGuildDb()
    if not gdb.guildRegistry then gdb.guildRegistry = {} end
    if not gdb.guildRegistry[tag] then
        gdb.guildRegistry[tag] = {
            name    = guildName,
            faction = faction,
            key     = guildKey,
        }
    end
    return tag
end

function addon:GetCurrentGuildTag()
    local guildKey = self:GetGuildKey()
    if not guildKey then return addon.PersonalTag end
    local guildName = GetGuildInfo("player")
    local faction   = UnitFactionGroup("player") or "Neutral"
    return self:GetGuildTagFor(guildKey, faction, guildName)
end

function addon:GuildTagFromKey(guildKey)
    if not guildKey or guildKey == "" then return addon.PersonalTag end
    local faction, name = guildKey:match("^([^%-]+)%-(.+)$")
    return self:GetGuildTagFor(guildKey, faction, name)
end

local function sisterLib(self)
    local GR = self.Scanner and self.Scanner.GuildRoster
    if GR and GR.GetSisterGuildNames then return GR end
    return nil
end

function addon:CanEditSisterGuilds()
    if not (IsInGuild and IsInGuild()) then return false end
    local GR = self.Scanner and self.Scanner.GuildRoster
    if GR and GR.IsOfficer then return GR:IsOfficer() and true or false end
    if IsGuildLeader and IsGuildLeader() then return true end
    if CanEditOfficerNote and CanEditOfficerNote() then return true end
    return false
end

function addon:GetSisterGuilds()
    local GR = sisterLib(self)
    return (GR and GR:GetSisterGuildNames()) or {}
end

function addon:SetSisterGuilds(text)
    local GR = sisterLib(self)
    if not (GR and GR.SetSisterGuildNames) then
        self:Print(L["SettingsSisterGuildsLibraryTooOld"])
        return false, "no-library"
    end
    local ok, reason = GR:SetSisterGuildNames(text)
    if not ok and reason == "not-officer" then
        self:Print(L["SettingsSisterGuildsOfficerOnly"])
    end
    return ok, reason
end

function addon:GetSisterGuildsTs()
    local GR = sisterLib(self)
    return (GR and GR.GetSisterGuildsTs and GR:GetSisterGuildsTs()) or 0
end

function addon:OnSisterConfigChanged(names, ts, source)
    self:DebugPrint("Cross-guild: allied-guild list changed (", source, ", ts", ts, ",",
        type(names) == "table" and #names or 0, "guild(s))")
    local AceRegistry = LibStub("AceConfigRegistry-3.0", true)
    if AceRegistry then AceRegistry:NotifyChange("TOGProfessionMaster") end
    if self.callbacks then self.callbacks:Fire("GUILD_DATA_UPDATED", "sisterconfig") end
end

function addon:OnSisterRosterUpdated(guildKey, source)
    self:DebugPrint("Cross-guild: sister roster updated:", guildKey, "(", source, ")")
    if self.callbacks then
        self.callbacks:Fire("GUILD_DATA_UPDATED", "sister:" .. tostring(guildKey),
            { altgroups = true, roster = true })
    end
end

function addon:MigrateSisterGuildsToLibrary()
    local GR = sisterLib(self)
    if not (GR and GR.GetSisterDb) then return false end
    local db = GR:GetSisterDb()
    if not db then return false end
    local moved = false

    local profile = Ace.db and Ace.db.profile
    local legacy  = profile and profile.sisterGuilds
    if type(legacy) == "table" then
        local legacyTs = tonumber(profile.sisterGuildsTs) or 0
        if #legacy > 0 and legacyTs > (tonumber(db.sisterGuildsTs) or 0) then
            local names = {}
            for _, name in ipairs(legacy) do
                if type(name) == "string" and name ~= "" then names[#names + 1] = name end
            end
            db.sisterGuilds   = names
            db.sisterGuildsTs = legacyTs
            moved = true
            self:DebugPrint("Cross-guild: imported", #names, "allied guild(s) into LibGuildRoster (ts", legacyTs, ")")
        end
        profile.sisterGuilds   = nil
        profile.sisterGuildsTs = nil
    end

    local gdb = self:GetGuildDb()
    local rosters = gdb and rawget(gdb, "sisterRosters")
    if type(rosters) == "table" then
        for key, entry in pairs(rosters) do
            if type(entry) == "table" and type(entry.members) == "table"
               and GR:IsSisterGuildKey(key) and db.sisterRosters[key] == nil then
                db.sisterRosters[key] = entry
                moved = true
            end
        end
        gdb.sisterRosters = nil
    end

    if moved and GR.RefeedSisterRosters then GR:RefeedSisterRosters() end
    return moved
end

function addon:GetSisterGuildKeys()
    local GR = sisterLib(self)
    return (GR and GR.GetSisterGuildKeys and GR:GetSisterGuildKeys()) or {}
end

function addon:GetSisterGuildKeySet()
    local set = {}
    for _, key in ipairs(self:GetSisterGuildKeys()) do set[key] = true end
    return set
end

function addon:IsSisterGuildKey(guildKey)
    if not guildKey or guildKey == "" then return false end
    local GR = sisterLib(self)
    return (GR and GR.IsSisterGuildKey and GR:IsSisterGuildKey(guildKey)) or false
end

local function tagLib(self)
    local GR = self.Scanner and self.Scanner.GuildRoster
    if GR and GR.GetGuildTag then return GR end
    return nil
end

function addon:GetGuildAbbrevOverrides()
    local GR = tagLib(self)
    return (GR and GR:GetGuildTagOverrides()) or {}
end

function addon:SetGuildAbbrevOverrides(text)
    local GR = tagLib(self)
    if not GR then return false end
    local map = {}
    for line in (tostring(text or "") .. "\n"):gmatch("(.-)\r?\n") do
        local name, tag = line:match("^%s*(.-)%s*=%s*(.-)%s*$")
        if name and name ~= "" and tag and tag ~= "" then
            for _, faction in ipairs({ "alliance-", "horde-", "neutral-" }) do
                if name:lower():sub(1, #faction) == faction then
                    name = name:sub(#faction + 1)
                    break
                end
            end
            map[name:lower()] = tag
        end
    end
    local before = GR:GetGuildTagOverrides()
    for name in pairs(before) do
        if not map[name] then GR:SetGuildTag(name, nil) end
    end
    for name, tag in pairs(map) do
        local _, clash = GR:SetGuildTag(name, tag)
        local stored = GR:GetGuildTagOverrides()[name]
        if clash and stored ~= before[name] then
            Ace:Print(string.format(L["GuildTagClash"], stored or tag, clash))
        end
    end
    return true
end

function addon:GetGuildAbbrevOverridesText()
    local overrides = self:GetGuildAbbrevOverrides()
    local names = {}
    for name in pairs(overrides) do names[#names + 1] = name end
    table.sort(names)
    local lines = {}
    for _, name in ipairs(names) do
        local shown = name
        for _, s in ipairs(self:GetSisterGuilds() or {}) do
            if s:lower() == name then shown = s; break end
        end
        lines[#lines + 1] = shown .. " = " .. overrides[name]
    end
    return table.concat(lines, "\n")
end

function addon:GetGuildAbbrev(guildName)
    if type(guildName) ~= "string" or guildName == "" then return nil end
    local GR = tagLib(self)
    return GR and GR:GetGuildTag(guildName) or nil
end

function addon:GetCharGuildAbbrev(charKey)
    if not charKey then return nil end
    local GR = tagLib(self)
    return GR and GR:GetCharGuildTag(charKey) or nil
end

function addon:MigrateGuildTagsToLibrary()
    local profile = Ace.db and Ace.db.profile
    local legacy = profile and profile.guildAbbrevs
    if type(legacy) ~= "table" then return false end
    local GR = tagLib(self)
    if not (GR and GR.GetSisterDb and GR:GetSisterDb()) then return false end
    local have = GR:GetGuildTagOverrides()
    local moved = false
    for name, tag in pairs(legacy) do
        if type(name) == "string" and type(tag) == "string" and tag ~= ""
           and have[name:lower()] == nil then
            GR:SetGuildTag(name, tag)
            moved = true
        end
    end
    profile.guildAbbrevs = nil
    return moved
end

function addon:OnGuildTagsChanged()
    local AceRegistry = LibStub("AceConfigRegistry-3.0", true)
    if AceRegistry then AceRegistry:NotifyChange("TOGProfessionMaster") end
    if self.callbacks then self.callbacks:Fire("GUILD_DATA_UPDATED", "guildtags") end
end

function addon.GuildTagSuffix(tag)
    if not tag then return "" end
    return " |cff9d9d9d<" .. tag .. ">|r"
end

function addon:CharGuildSuffix(charKey)
    return addon.GuildTagSuffix(self:GetCharGuildAbbrev(charKey))
end

function addon:UGRNicknameAPI()
    local ugr = rawget(_G, "UGR")
    local api = type(ugr) == "table" and ugr.API
    if type(api) ~= "table" or type(api.VERSION) ~= "number" or api.VERSION < 1 then return nil end
    if type(api.GetNickname) ~= "function" then return nil end
    return api
end

function addon:CharNickname(charKey)
    if type(charKey) ~= "string" then return nil end
    local profile = Ace.db and Ace.db.profile
    if not (profile and profile.ugrNicknames == true) then return nil end
    local api = self:UGRNicknameAPI()
    if not api then return nil end
    local ok, nick = pcall(api.GetNickname, charKey)
    if not ok or type(nick) ~= "string" then return nil end
    nick = nick:match("^%s*(.-)%s*$")
    if nick == "" or nick:find("|", 1, true) then return nil end
    if type(api.IsNameCopy) == "function" then
        local okCopy, copy = pcall(api.IsNameCopy, charKey, nick)
        if okCopy and copy then return nil end
    else
        local short = (charKey:match("^(.-)%-") or charKey):lower()
        local lower = nick:lower()
        if lower == short or lower == short:match("^(%S+)") or lower == short:match("(%S+)$") then return nil end
    end
    return nick
end

function addon:CharDisplayName(charKey)
    local short = type(charKey) == "string" and (charKey:match("^(.-)%-") or charKey) or "?"
    local nick = self:CharNickname(charKey)
    if not nick then return short end
    return nick .. " (" .. short .. ")"
end

function addon:OnNicknamesChanged()
    if self.BrowserTab and self.BrowserTab.InvalidateCache then self.BrowserTab:InvalidateCache() end
    if self.callbacks then self.callbacks:Fire("GUILD_DATA_UPDATED", "nicknames") end
end

function addon:WatchUGRNicknames()
    local api = self:UGRNicknameAPI()
    if not (api and type(api.RegisterNicknameCallback) == "function") then return false end
    local ok, registered = pcall(api.RegisterNicknameCallback, self, function()
        local profile = Ace.db and Ace.db.profile
        if profile and profile.ugrNicknames == true then self:OnNicknamesChanged() end
    end)
    return ok and registered == true
end

function addon:GetAllowedGuildTagSet()
    local set = { [addon.PersonalTag] = true }
    if self:GetGuildKey() then set[self:GetCurrentGuildTag()] = true end
    for _, key in ipairs(self:GetSisterGuildKeys()) do
        set[self:GuildTagFromKey(key)] = true
    end
    return set
end

function addon:IsInCurrentGuildScope(charKey)
    if not charKey then return false end
    if charKey == self:GetCharacterKey() then return true end
    if not self:GetGuildKey() then return self:IsMyCharacter(charKey) end
    local GR = self.Scanner and self.Scanner.GuildRoster
    if not GR then return true end
    if GR.IsReady and not GR:IsReady() then return true end
    if GR:IsInGuild(charKey) then return true end
    if GR.IsInAnyRoster and GR:IsInAnyRoster(charKey) then return true end
    return false
end

function addon:IsCooldownProfessionDropped(charKey, spellId)
    if not charKey or not spellId then return false end
    if not self:IsMyCharacter(charKey) then return false end
    local gdb = self:GetGuildDb()
    if not (gdb and gdb.lastScan and gdb.lastScan[charKey]
            and gdb.lastScan[charKey].professions) then
        return false
    end
    local data   = self.GetCooldownData and self:GetCooldownData()
    local profId = data and data.professionOf and data.professionOf[spellId]
    if not profId then return false end
    local skills = gdb.skills and gdb.skills[charKey]
    return not (skills and skills[profId])
end

function addon:IsVisibleCrafter(charKey, crafterTag)
    if not charKey then return false end
    if self:IsMyCharacter(charKey) then return self:IsInCurrentGuildScope(charKey) end

    local myTag = self:GetCurrentGuildTag()

    if crafterTag ~= myTag then
        if crafterTag ~= addon.PersonalTag then
            local GR = self.Scanner and self.Scanner.GuildRoster
            if GR and GR.IsInAnyRoster then
                if GR:IsInAnyRoster(charKey) then return true end
                if GR.IsReady and not GR:IsReady() then return true end
            end
        end
        self:FlagForPurge(charKey)
        return false
    end

    if crafterTag == addon.PersonalTag then
        self:FlagForPurge(charKey)
        return false
    end

    local GC = self.Scanner and self.Scanner.GuildRoster

    if not GC or (GC.IsReady and not GC:IsReady()) then return true end

    if GC:IsInGuild(charKey) then return true end

    if self:IsAltOfInRosterCharacter(charKey) then return true end

    self:FlagForPurge(charKey)
    return false
end

function addon:IsAltOfInRosterCharacter(charKey)
    local gdb = self:GetGuildDb()
    local group = gdb and gdb.altGroups and gdb.altGroups[charKey]
    if type(group) ~= "table" then return false end
    local GC = self.Scanner and self.Scanner.GuildRoster
    if not GC then return false end
    for _, altCk in ipairs(group) do
        if altCk ~= charKey and GC:IsInGuild(altCk) then return true end
    end
    return false
end

function addon:ExplainVisibility(args)
    local name = strtrim(args or "")
    if name == "" then
        Ace:Print("Usage: /upm whyvisible <Name> or <Name-Realm>")
        return
    end
    if not name:find("-", 1, true) then
        local myRealm = (self:GetCharacterKey() or ""):match("%-(.+)$")
        name = name .. "-" .. (myRealm or "")
    end

    local gdb   = self:GetGuildDb()
    local GR    = self.Scanner and self.Scanner.GuildRoster
    local myTag = self:GetCurrentGuildTag()

    Ace:Print(("|cffFF8000whyvisible|r %s (guild scope: %s)"):format(
        name, tostring(self:GetGuildKey() or "none")))

    local function line(label, value)
        Ace:Print(("  %s: %s"):format(label, tostring(value)))
    end

    line("own character", self:IsMyCharacter(name))
    if not GR then
        line("LibGuildRoster", "ABSENT — nothing is ever hidden (this alone explains it)")
    else
        local ready = not GR.IsReady or GR:IsReady()
        line("roster ready", ready and "yes" or "NO — cold start, nothing is hidden yet")
        line("in current guild roster", GR.IsInGuild and GR:IsInGuild(name) or false)
        if GR.IsInAnyRoster then
            line("in a SISTER roster", GR:IsInAnyRoster(name) or false)
        end
    end
    line("alt of an in-roster character", self:IsAltOfInRosterCharacter(name))
    line("current guild tag", myTag)

    local tags = {}
    if gdb and gdb.recipes then
        for _, recipes in pairs(gdb.recipes) do
            for _, r in pairs(recipes) do
                local t = r.crafters and r.crafters[name]
                if type(t) == "string" then tags[t] = true end
            end
        end
    end
    local tagList = {}
    for t in pairs(tags) do tagList[#tagList + 1] = t end
    line("crafter tags stored for them", (#tagList > 0) and table.concat(tagList, ", ") or "none")

    line("=> IsVisibleCrafter (current-guild tag)", self:IsVisibleCrafter(name, myTag))
    line("=> IsInCurrentGuildScope", self:IsInCurrentGuildScope(name))
    Ace:Print("  (a 'false' IsVisibleCrafter also queues them for the timed purge sweep)")
end

function addon:OnRosterScopeChanged(reason)
    if self._rosterScopeTimer then return end
    self._rosterScopeTimer = C_Timer.NewTimer(2, function()
        addon._rosterScopeTimer = nil
        addon:DebugPrint("Roster scope changed (" .. tostring(reason) .. ") — re-scoping views")
        if addon.callbacks then
            addon.callbacks:Fire("GUILD_DATA_UPDATED", "roster:" .. tostring(reason),
                { roster = true })
        end
    end)
end

function addon:FlagForPurge(charKey)
    if not charKey then return end
    local gdb = self:GetGuildDb()
    if not gdb.pendingPurge then gdb.pendingPurge = {} end
    gdb.pendingPurge[charKey] = true
end

function addon:RunPendingPurge()
    local gdb = self:GetGuildDb()
    if not gdb.pendingPurge or not next(gdb.pendingPurge) then return 0 end

    local GC = self.Scanner and self.Scanner.GuildRoster
    if not GC or (GC.IsReady and not GC:IsReady()) then
        addon:DebugPrint("Purge skipped — roster not ready/confirmable")
        return 0
    end

    local gone, isGone = {}, {}
    for charKey in pairs(gdb.pendingPurge) do
        local stillPresent = self:IsMyCharacter(charKey)
            or (GC.IsInAnyRoster and GC:IsInAnyRoster(charKey))
            or GC:IsInGuild(charKey)
            or self:IsAltOfInRosterCharacter(charKey)
        if not stillPresent then
            gone[#gone + 1] = charKey
            isGone[charKey] = true
        end
    end
    local count = #gone

    if count > 0 then
        for _, profRecipes in pairs(gdb.recipes or {}) do
            for _, rd in pairs(profRecipes) do
                for crafterKey in pairs(rd.crafters or {}) do
                    if isGone[crafterKey] then rd.crafters[crafterKey] = nil end
                end
            end
        end
        for _, groups in ipairs({ gdb.altClaims or {}, gdb.altGroups or {} }) do
            for _, alts in pairs(groups) do
                if type(alts) == "table" then
                    for i = #alts, 1, -1 do
                        if isGone[alts[i]] then table.remove(alts, i) end
                    end
                end
            end
        end
        for _, field in ipairs({ "cooldowns", "skills", "specializations", "talents", "factions",
                                 "syncTimes", "altGroups", "altClaims", "lastScan" }) do
            local bucket = gdb[field]
            if bucket then
                for _, charKey in ipairs(gone) do bucket[charKey] = nil end
            end
        end
        addon.HashManager:DropCharacterLeaves(self.Scanner.DS, gdb, gone)
    end

    if gdb.guildRegistry and gdb.recipes then
        local stillReferenced = {}
        for _, profRecipes in pairs(gdb.recipes) do
            for _, rd in pairs(profRecipes) do
                for _, tag in pairs(rd.crafters or {}) do
                    stillReferenced[tag] = true
                end
            end
        end
        for tag, entry in pairs(gdb.guildRegistry) do
            if not entry.reserved and not stillReferenced[tag] then
                gdb.guildRegistry[tag] = nil
            end
        end
    end

    gdb.pendingPurge = {}
    addon:DebugPrint("Purge swept", count, "charKey(s) from the DB")
    return count
end

function addon:GetRecipeMeta(profId, recipeId)
    local prof = self.recipeDB and self.recipeDB[profId]
    return prof and prof[recipeId]
end

function addon:GetRecipeName(profId, recipeId)
    local m = self:GetRecipeMeta(profId, recipeId)
    if m and m.name then return m.name end
    if type(recipeId) == "number" then
        local n = addon.Spell.GetInfo(recipeId) or addon.Item.GetInfo(recipeId)
        if n then return n end
    end
    return tostring(recipeId)
end

function addon:GetRecipeIcon(profId, recipeId)
    local m = self:GetRecipeMeta(profId, recipeId)
    if m and m.craftedItemId then
        local t = addon.Item.GetIcon(m.craftedItemId)
        if t then return t end
    end
    if type(recipeId) == "number" then
        do
            local t = addon.Spell.GetTexture(recipeId)
            if t then return t end
        end
        local t = addon.Item.GetIcon(recipeId)
        if t then return t end
    end
    return 134400
end

local function reagentPlaceholder(itemId) return "Item #" .. itemId end

function addon:ResolveReagentName(r)
    if not r then return "" end
    local id = r.itemId
    if r.name and r.name ~= "" and not (id and r.name == reagentPlaceholder(id)) then
        return r.name
    end
    if not id then return r.name or "" end
    local name, link = addon.Item.GetInfo(id)
    if not name then
        local db = self:GetItemDB()
        if db and db.GetName then name = db:GetName(id) end
        if not link and db and db.GetLink then link = db:GetLink(id) end
    end
    if name then
        r.name = name
        if not r.itemLink and link then r.itemLink = link end
        return name
    end
    r.name = reagentPlaceholder(id)
    return r.name
end

function addon:ItemDisplayName(itemId)
    if not itemId then return nil end
    local name = addon.Item.GetInfo(itemId)
    if not name then
        local db = self:GetItemDB()
        name = db and db.GetName and db:GetName(itemId)
    end
    return name or reagentPlaceholder(itemId)
end

function addon:GetRecipeReagents(profId, recipeId)
    local m = self:GetRecipeMeta(profId, recipeId)
    if not m or not m.reagents then return nil end
    local arr = {}
    for itemId, count in pairs(m.reagents) do
        local r = { itemId = itemId, count = count }
        self:ResolveReagentName(r)
        arr[#arr + 1] = r
    end
    return arr
end

local schematicOutput = {}

function addon:GetRecipeCraftedItemId(profId, recipeId)
    local m = self:GetRecipeMeta(profId, recipeId)
    if not m then return nil end
    if m.craftedItemId then return m.craftedItemId end
    if not m.skillLine then return nil end
    local cached = schematicOutput[recipeId]
    if cached ~= nil then return cached or nil end
    local T = C_TradeSkillUI
    local id
    if T and T.GetRecipeSchematic then
        local ok, s = pcall(T.GetRecipeSchematic, recipeId, false)
        id = ok and type(s) == "table" and s.outputItemID or nil
        if id == 0 then id = nil end
    end
    schematicOutput[recipeId] = id or false
    return id
end

function addon:GetItemDB()
    if self._itemDB == nil then
        self._itemDB = (LibStub and LibStub("LibItemDB-1.0", true)) or false
    end
    return self._itemDB or nil
end

function addon:GetProfessionDB()
    if self._profDB == nil then
        self._profDB = (LibStub and LibStub("LibProfessionDB-1.0", true)) or false
    end
    return self._profDB or nil
end

local EFFECT_CUSTOM_LABEL = {
    CRIT_PCT = "Crit", SPELL_CRIT_PCT = "Spell Crit", HEALTH = "Health", MANA = "Mana",
}
function addon:GetCraftedItemStatText(itemId)
    if not itemId then return nil end
    self._itemStatText = self._itemStatText or {}
    local cached = self._itemStatText[itemId]
    if cached ~= nil then return cached or nil end

    local DB = self:GetItemDB()
    local stats = (DB and DB:IsReady() and DB:GetStats(itemId)) or nil
    if not stats then
        self._itemStatText[itemId] = false
        return nil
    end
    local parts = {}
    for k, v in pairs(stats) do
        local label = _G[k] or EFFECT_CUSTOM_LABEL[k] or k
        local num
        if type(v) == "number" and v ~= math.floor(v) then
            num = ("%.1f"):format(v)
        else
            num = tostring(v)
        end
        parts[#parts + 1] = ("+%s %s"):format(num, label)
    end
    table.sort(parts)
    local s = (#parts > 0) and table.concat(parts, ", ") or false
    self._itemStatText[itemId] = s
    return s or nil
end

local _ttScraper
local function tooltipDataLines(itemId, parts)
    local data = C_TooltipInfo.GetItemByID(itemId)
    if type(data) ~= "table" or type(data.lines) ~= "table" then return end
    for _, line in ipairs(data.lines) do
        local txt = type(line) == "table" and line.leftText
        if type(txt) == "string" and txt ~= "" then parts[#parts + 1] = txt:lower() end
    end
end

local function scrapedTooltipLines(itemId, parts)
    if not _ttScraper then
        _ttScraper = CreateFrame("GameTooltip", "TOGPMSearchScraper", UIParent, "GameTooltipTemplate")
    end
    if not _ttScraper.SetItemByID then return false end
    _ttScraper:SetOwner(UIParent, "ANCHOR_NONE")
    _ttScraper:ClearLines()
    _ttScraper:SetItemByID(itemId)
    for i = 1, _ttScraper:NumLines() do
        local fs  = _G["TOGPMSearchScraperTextLeft" .. i]
        local txt = fs and fs:GetText()
        if txt and txt ~= "" then parts[#parts + 1] = txt:lower() end
    end
    return true
end

function addon:GetItemTooltipSearchText(itemId)
    if not itemId then return nil end
    self._itemTTText = self._itemTTText or {}
    local cached = self._itemTTText[itemId]
    if cached ~= nil then return cached or nil end
    if not addon.Item.GetInfo(itemId) then return nil end
    local t0 = Perf.now()
    local parts = {}
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        tooltipDataLines(itemId, parts)
    elseif not scrapedTooltipLines(itemId, parts) then
        return nil
    end
    Perf.scrapeMs = Perf.scrapeMs + (Perf.now() - t0)
    Perf.scrapeN  = Perf.scrapeN + 1
    local s = (#parts > 0) and table.concat(parts, " ") or false
    self._itemTTText[itemId] = s
    return s or nil
end

function addon:GetRecipeEffect(profId, recipeId)
    local m = self:GetRecipeMeta(profId, recipeId)
    if not m then return nil end
    local e = self:GetCraftedItemStatText(m.craftedItemId)
    if e then return e end
    return (m.effect and m.effect ~= "" and m.effect) or nil
end

function addon:GetSpellIdForCraftedItem(profId, craftedItemId)
    if not profId or not craftedItemId then return nil end
    self._craftedItemMap = self._craftedItemMap or {}
    local profMap = self._craftedItemMap[profId]
    if not profMap then
        profMap = {}
        local profMeta = self.recipeDB and self.recipeDB[profId]
        if profMeta then
            for spellId, meta in pairs(profMeta) do
                if meta.craftedItemId then
                    profMap[meta.craftedItemId] = spellId
                end
            end
        end
        self._craftedItemMap[profId] = profMap
    end
    return profMap[craftedItemId]
end

function addon:CanonicalRecipeId(profId, recipeId)
    if not (profId and recipeId) then return recipeId end
    local profMeta = self.recipeDB and self.recipeDB[profId]
    if not profMeta or profMeta[recipeId] then return recipeId end
    return self:GetSpellIdForCraftedItem(profId, recipeId) or recipeId
end

function addon:RemoveBogusCooldowns()
    local gdb = self:GetGuildDb()
    if not gdb or not gdb.cooldowns then return 0 end
    local data = self.GetCooldownData and self:GetCooldownData()
    if not data then return 0 end
    local valid = function(sid)
        return data.cooldowns[sid]
            or data.transmutes[sid]
            or (data.groupBySpell and data.groupBySpell[sid])
            or sid == data.saltShakerItem
    end
    local stripped = 0
    for _, cds in pairs(gdb.cooldowns) do
        if type(cds) == "table" then
            local toRemove = {}
            for sid in pairs(cds) do
                if not valid(sid) then toRemove[#toRemove + 1] = sid end
            end
            for _, sid in ipairs(toRemove) do
                cds[sid] = nil
                stripped = stripped + 1
            end
        end
    end
    if stripped > 0 then
        addon:DebugPrint("RemoveBogusCooldowns: stripped", stripped, "non-whitelisted cooldown entries")
    end
    return stripped
end

function addon:RemapItemKeysToSpellIds()
    local gdb = self:GetGuildDb()
    if not gdb or not gdb.recipes then return 0 end
    local moved = 0
    for profId, profRecipes in pairs(gdb.recipes) do
        local profMeta = self.recipeDB and self.recipeDB[profId]
        if profMeta then
            local keys = {}
            for k in pairs(profRecipes) do keys[#keys + 1] = k end
            for _, key in ipairs(keys) do
                if not profMeta[key] then
                    local spellId = self:GetSpellIdForCraftedItem(profId, key)
                    if spellId and profMeta[spellId] then
                        local rd = profRecipes[key]
                        local target = profRecipes[spellId]
                        if not target then
                            profRecipes[spellId] = rd
                        else
                            if not target.crafters then target.crafters = {} end
                            for ck, tag in pairs(rd.crafters or {}) do
                                target.crafters[ck] = tag
                            end
                        end
                        profRecipes[key] = nil
                        moved = moved + 1
                    end
                end
            end
        end
    end
    if moved > 0 then
        addon:DebugPrint("RemapItemKeysToSpellIds: moved", moved, "item-keyed entries to spell-keyed slots")
    end
    return moved
end

function addon:MigrateGuildDb()
    local gdb = addon.guildDb and addon.guildDb.global
    if not gdb then return end

    local needsMigration = (not gdb.schemaVersion)
                       or (gdb.schemaVersion < CURRENT_SCHEMA_VERSION)
                       or (gdb.guilds ~= nil)
    if not needsMigration then return end

    addon:DebugPrint("Migrating GuildDB to schema v" .. CURRENT_SCHEMA_VERSION)

    local mergedCooldowns = {}
    if type(gdb.cooldowns) == "table" then
        for charKey, expiries in pairs(gdb.cooldowns) do
            if type(expiries) == "table" then mergedCooldowns[charKey] = expiries end
        end
    end
    if gdb.guilds then
        for _, bucket in pairs(gdb.guilds) do
            for charKey, expiries in pairs(bucket.cooldowns or {}) do
                if type(expiries) == "table" then mergedCooldowns[charKey] = expiries end
            end
        end
    end

    local altClaims = {}
    if gdb.guilds then
        for _, bucket in pairs(gdb.guilds) do
            for broadcasterKey, arr in pairs(bucket.accountChars or {}) do
                if type(arr) == "table" then altClaims[broadcasterKey] = arr end
            end
        end
    end
    if type(gdb.accountChars) == "table" then
        for ck, v in pairs(gdb.accountChars) do
            if type(v) == "table" then
                altClaims[ck] = v
                gdb.accountChars[ck] = true
            end
        end
    end

    gdb.guilds              = nil
    gdb.recipes             = {}
    gdb.skills              = {}
    gdb.specializations     = {}
    gdb.factions            = {}
    gdb.syncTimes           = {}
    gdb.altGroups           = {}
    gdb.guildRegistry       = { [addon.PersonalTag] = { name = "Personal Alts", reserved = true } }
    gdb.pendingPurge        = {}
    gdb.hashes              = {}
    gdb.lastScan            = {}
    gdb.trainerObservations = gdb.trainerObservations or {}
    gdb.cooldowns           = mergedCooldowns
    gdb.accountChars        = gdb.accountChars or {}
    gdb.altClaims           = altClaims
    gdb.syncLog             = gdb.syncLog or {}
    gdb.schemaVersion       = CURRENT_SCHEMA_VERSION

    addon:DebugPrint("Migration complete. Recovered cooldown entries:",
        (function() local n = 0; for _ in pairs(mergedCooldowns) do n = n + 1 end; return n end)(),
        "altClaim entries:",
        (function() local n = 0; for _ in pairs(altClaims) do n = n + 1 end; return n end)())
end

function addon:IsMyCharacter(charKey)
    return addon.guildDb.global.accountChars[charKey] == true
end

function addon:ForEachGuildBucket(callback)
    if not self.guildDb or not self.guildDb.global then return end
    callback(self.guildDb.global)
end

function addon:FindBucketForChar(charKey, field)
    if not charKey or not field then return nil end
    local g = self.guildDb and self.guildDb.global
    if g and g[field] and g[field][charKey] then return g end
    return nil
end
