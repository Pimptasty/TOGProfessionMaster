local _, addon = ...
local Ace = addon.lib
local L   = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local Scanner = {}
addon.Scanner = Scanner

local RESEND_HOLD        = 10
local RESEND_HOLD_MAX    = 180
local PENDING_HOLD_MAX   = 600
local BULK_BYTES_PER_SEC = 800
local PLAYER_PULL_WAIT   = 180
local PLAYER_PULL_RETRY  = 1800
local EXPIRY_JITTER      = 2
local PLAYER_LIST_TYPE   = "crafter-hashes"

function Scanner:PeerIsOffline(sender)
    local GR = self.GuildRoster
    return (GR and not GR:IsOnline(sender)) and true or false
end

local function asString(v) return type(v) == "string" and v or nil end

local function mergeReagents(existing, incoming)
    if type(incoming) ~= "table" then return nil end
    local byName = {}
    if type(existing) == "table" then
        for _, e in ipairs(existing) do
            if e.name then byName[e.name] = e end
        end
    end
    local merged = {}
    for i, inE in ipairs(incoming) do
        local entry = {
            name     = inE.name,
            count    = inE.count,
            itemId   = inE.itemId,
            itemLink = asString(inE.itemLink),
        }
        local prev = entry.name and byName[entry.name]
        if prev then
            if (not entry.itemId or entry.itemId == 0)
               and prev.itemId and prev.itemId > 0 then
                entry.itemId = prev.itemId
            end
            if not entry.itemLink and type(prev.itemLink) == "string"
               and prev.itemLink ~= "" then
                entry.itemLink = prev.itemLink
            end
        end
        merged[i] = entry
    end
    return merged
end

local function isBogusName(n)
    if type(n) ~= "string" or n == "" then return true end
    if n:match("^%?") then return true end
    return false
end

local function isObsoleteItemName(n)
    if type(n) ~= "string" or n == "" then return false end
    if n:find("%f[%w]TEST%f[%W]")       then return true end
    if n:find("%f[%w]QA%f[%W]")         then return true end
    if n:lower():find("%f[%w]deprecated%f[%W]") then return true end
    if n:lower():find("%f[%w]unused%f[%W]")     then return true end
    if n:lower():match("^zz")            then return true end
    if n:lower():find("[ph]", 1, true) then return true end
    if n:lower():match("%s+old$")        then return true end
    return false
end

local function extractNameFromLink(link)
    if type(link) ~= "string" then return nil end
    local name = link:match("%[(.-)%]")
    if name and name ~= "" and not isBogusName(name) then return name end
    return nil
end

local function cleanRecipeName(rawName, itemLink, recipeLink)
    if not isBogusName(rawName) then return rawName end
    return extractNameFromLink(itemLink)
        or extractNameFromLink(recipeLink)
        or rawName
end

Scanner._mergeReagents       = mergeReagents
Scanner._isBogusName         = isBogusName
Scanner._isObsoleteItemName  = isObsoleteItemName
Scanner._extractNameFromLink = extractNameFromLink
Scanner._cleanRecipeName     = cleanRecipeName

Scanner._pendingBroadcast = false
Scanner._lastBroadcastAt  = 0
Scanner._broadcastSeconds = 30

Scanner.DS         = nil
Scanner.GuildRoster = nil

local PROF_NAME_TO_ID = {
    ["Alchemy"]        = 171,
    ["Archaeology"]    = 794,
    ["Blacksmithing"]  = 164,
    ["Cooking"]        = 185,
    ["Enchanting"]     = 333,
    ["Engineering"]    = 202,
    ["First Aid"]      = 129,
    ["Fishing"]        = 356,
    ["Herbalism"]      = 182,
    ["Inscription"]    = 773,
    ["Jewelcrafting"]  = 755,
    ["Leatherworking"] = 165,
    ["Mining"]         = 186,
    ["Skinning"]       = 393,
    ["Tailoring"]      = 197,
}

local localProfNameToId

local function LocalizedProfessionId(name)
    if not localProfNameToId or next(localProfNameToId) == nil then
        localProfNameToId = {}
        local api = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
        if api then
            for _, id in pairs(PROF_NAME_TO_ID) do
                local ok, display = pcall(api, id)
                if ok and type(display) == "string" and display ~= "" then
                    localProfNameToId[display] = id
                end
            end
        end
    end
    return localProfNameToId[name]
end

function Scanner._ResetLocalizedProfessionNames() localProfNameToId = nil end

local function ProfessionIdFromName(name)
    if not name then return nil end
    return PROF_NAME_TO_ID[name] or LocalizedProfessionId(name)
end

function Scanner.ProfessionName(profId)
    local api = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
    if api then
        local ok, display = pcall(api, profId)
        if ok and type(display) == "string" and display ~= "" then return display end
    end
    for name, id in pairs(PROF_NAME_TO_ID) do
        if id == profId then return name end
    end
    return nil
end

function Scanner:SisterPullGate(sender, baseline)
    local reqHome    = baseline and baseline.parent
    local reqSisters = (type(baseline and baseline.keys) == "table") and baseline.keys or {}
    local myHome     = addon:GetGuildKey()
    local consentOk  = (myHome and reqHome
        and addon:IsSisterGuildKey(reqHome)
        and reqSisters[myHome] and true) or false
    local identityOk = true
    local GR = self.GuildRoster
    if consentOk and GR and GR.GetRoster and GR.IsInGuildScoped and GR:GetRoster(reqHome) then
        identityOk = GR:IsInGuildScoped(reqHome, sender) and true or false
    end
    return consentOk, identityOk
end

function Scanner:InitDeltaSync()
    local DSlib = LibStub("DeltaSync-1.0", true)
    if not (DSlib and DSlib.NewHost and (DSlib.MINOR or 0) >= 15) then
        addon:DebugPrint("Scanner: DeltaSync-1.0 v4 multi-host (MINOR>=15) not found — guild sync disabled")
        return
    end

    local GuildRoster = LibStub("LibGuildRoster-1.0", true)
    if not GuildRoster then
        addon:DebugPrint("Scanner: LibGuildRoster-1.0 not found — guild sync disabled")
        return
    end

    local DS
    DS = DSlib:NewHost({
        aceAddon  = addon.lib,
        namespace = "TOGPmv3",

        onSendFailed = function(info)
            Scanner._lastSendFailure = info
            Scanner._sendFailureCount = (Scanner._sendFailureCount or 0) + 1
            addon:DebugPrint("Scanner: send REFUSED — did NOT arrive:",
                info and info.prefix, info and info.distribution,
                info and info.target or "(broadcast)", info and info.bytes, "bytes")
            if addon.callbacks and Scanner._sendFailureCount <= 3 then
                addon.callbacks:Fire("SYNC_SENT", "guild", 0,
                    "|cffff4444REFUSED|r " .. tostring(info and info.channelType or "?")
                    .. " — message did not arrive")
            end
        end,

        onDataRequest = function(sender, baseline)
            addon:DebugPrint("Scanner: onDataRequest ENTRY from", sender,
                "type=", baseline and baseline.type or "nil",
                "parent=", baseline and baseline.parent or "nil",
                "keys=", baseline and baseline.keys and #baseline.keys or 0)
            if type(baseline) ~= "table" then
                addon:DebugPrint("Scanner: onDataRequest from", sender, "with no baseline (legacy?), ignoring")
                return
            end
            if baseline.type == "subhashes" and baseline.parent then
                local buckets = baseline.keys
                if type(buckets) ~= "table" or #buckets == 0 then buckets = nil end
                Scanner:BroadcastSubhashesToGuild(baseline.parent, buckets)
            elseif baseline.type == "leaf-data" and type(baseline.keys) == "table" then
                Scanner:ServeLeaves(baseline.keys)
            elseif baseline.type == "player-leaf" and type(baseline.keys) == "table" then
                Scanner:ServePlayers(baseline.parent, baseline.keys)
            elseif baseline.type == "sister-pull" then
                local reqHome = baseline.parent
                local consentOk, identityOk = Scanner:SisterPullGate(sender, baseline)
                if consentOk and identityOk then
                    local payload = Scanner:BuildFullGuildPayload()
                    if payload then DS:SendData(sender, payload, false) end
                else
                    addon:DebugPrint("Scanner: refused sister-pull from", sender,
                        "— gate failed (consent=", tostring(consentOk),
                        "identity=", tostring(identityOk), "reqHome=", tostring(reqHome), ")")
                end
            end
        end,

        onDataReceived = function(sender, data, bytes)
            addon:DebugPrint("Scanner: onDataReceived ENTRY from", sender,
                "bytes=", bytes or 0,
                "type=", data and data.type or "leaves",
                "charKey=", data and data.charKey or "nil")
            Scanner:OnGuildDataReceived(sender, data, bytes or 0)
        end,

    })

    self.DS         = DS
    self.GuildRoster = GuildRoster

    if DS.InitGuildMode then
        local realm = Ace.db and Ace.db.realm
        DS:InitGuildMode({
            enabled   = (realm and realm.guildMode) and true or false,
            onChanged = function(on)
                if Ace.db and Ace.db.realm then
                    Ace.db.realm.guildMode = on and true or false
                end
            end,
        })
        addon:DebugPrint("Scanner: guild-mode available; enabled =",
            (realm and realm.guildMode) and true or false)
    end

    Ace:ScheduleTimer(function()
        local gdb = addon:GetGuildDb()
        if gdb then addon.HashManager:RebuildOnFirstLoad(DS, gdb) end
    end, 1)

    DS:InitP2P({
        maxActiveSessions = 8,
        maxActiveSends    = 8,
        collectWindow     = 30,

        getMyHashes = function()
            local gdb = addon:GetGuildDb()
            if not gdb then return {} end
            local HM = addon.HashManager
            HM:RebuildOnFirstLoad(DS, gdb)
            local map = HM:GetL0BroadcastMap(gdb)
            HM:PadMissingProfessionPlaceholders(DS, map)
            return map
        end,

        hasContent = function(itemKey)
            local gdb = addon:GetGuildDb()
            if not gdb then return false end
            return addon.HashManager:HasContent(gdb, itemKey)
        end,

        hasMissingItems = function()
            local gdb = addon:GetGuildDb()
            if not gdb then return false end
            local me = GuildRoster:GetNormalizedPlayer()
            for _, name in ipairs(GuildRoster:GetOnlineMembers()) do
                if name ~= me and not (gdb.hashes and gdb.hashes["cooldown:" .. name]) then
                    return true
                end
            end
            return false
        end,

        onSyncAccepted = function(itemKey, sender)
            Scanner:RequestOffered(itemKey, sender)
        end,
    })

    self:ScheduleAddonUserRecount()

    addon:DebugPrint("Scanner: DeltaSync initialized for", DS.namespace)
end

function Scanner:ScheduleAddonUserRecount()
    local VC = LibStub and LibStub("VersionCheck-1.0", true)
    if not VC or type(VC.FireBatch) ~= "function" then
        addon:DebugPrint("Scanner: ScheduleAddonUserRecount — VersionCheck-1.0 not available")
        return
    end
    VC:FireBatch()
    Ace:ScheduleTimer(function()
        local hostEntry = VC.hosts and VC.hosts[addon.name]
        local responses = hostEntry and hostEntry.VersionResponses or {}
        local n = 1
        for _ in pairs(responses) do n = n + 1 end
        Scanner._broadcastSeconds = math.max(3, math.min(30, n))
        addon:DebugPrint("Scanner: broadcast debounce set to",
            Scanner._broadcastSeconds .. "s for", n, "addon user(s) online")
    end, 21)
end

local _chatFilterInstalled = false
local function InstallChatFilter()
    if _chatFilterInstalled or not ChatFrame_AddMessageEventFilter then return end
    _chatFilterInstalled = true
    ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", function(_self, _event, message)
        if type(message) ~= "string" then return false end
        local isSecret = _G.issecretvalue
        if isSecret and isSecret(message) then return false end
        if message:find("No player named ", 1, true) then
            if message:match("^No player named .+ is currently playing%.$") then
                return true
            end
        end
        if message:find("Player not found", 1, true) then
            return true
        end
        return false
    end)
end

local function timedLogin(label, fn)
    return function()
        local t0 = addon.Perf.now()
        fn()
        addon.Perf.markIfSlow(label, addon.Perf.now() - t0)
    end
end

function Scanner:Init()
    InstallChatFilter()

    local gdb = addon:GetGuildDb()
    if gdb then self:RebuildAltGroups(gdb) end

    local function tryRegister(event, fn)
        pcall(Ace.RegisterEvent, Ace, event, fn)
    end

    Ace:RegisterEvent("TRADE_SKILL_SHOW",   function() Scanner:OnTradeSkillEvent() end)
    tryRegister("TRADE_SKILL_UPDATE",      function() Scanner:OnTradeSkillEvent() end)
    tryRegister("TRADE_SKILL_LIST_UPDATE", function() Scanner:OnTradeSkillEvent() end)

    tryRegister("TRAINER_SHOW",   function() Scanner:CaptureTrainerSkills() end)
    tryRegister("TRAINER_UPDATE", function() Scanner:CaptureTrainerSkills() end)

    tryRegister("CRAFT_SHOW",   function() Scanner:OnCraftEvent() end)
    tryRegister("CRAFT_UPDATE", function() Scanner:OnCraftEvent() end)

    Ace:RegisterEvent("BAG_UPDATE_COOLDOWN", function() Scanner:OnBagCooldownEvent() end)

    Ace:RegisterEvent("SKILL_LINES_CHANGED", function() Scanner:ScanGatheringProfessions() end)

    for _, ev in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE",
                          "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
                          "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "TRAIT_CONFIG_UPDATED",
                          "ACTIVE_COMBAT_CONFIG_CHANGED", "SPELLS_CHANGED" }) do
        tryRegister(ev, function() Scanner:ScanTalentSpec() end)
    end

    Ace:RegisterEvent("TRAINER_SHOW",   function() Scanner:OnTrainerShow() end)
    Ace:RegisterEvent("TRAINER_UPDATE", function() Scanner:OnTrainerShow() end)

    tryRegister("NEW_RECIPE_LEARNED", function(_, recipeId)
        Scanner:OnRecipeLearned(recipeId)
    end)
    Ace:RegisterEvent("CHAT_MSG_SYSTEM", function(_, message)
        Scanner:OnLearnMessage(message)
    end)

    Ace:ScheduleTimer(timedLogin("Login +2s: cooldown / specialization / gathering scans + hash broadcast", function()
        Scanner:ScanCooldowns()
        Scanner:DetectSpecializations()
        Scanner:ScanGatheringProfessions()
        Scanner:ScheduleBroadcast()
        local DS = Scanner.DS
        if DS and type(DS.BroadcastItemHashes) == "function" then
            local p2p = DS.p2p
            if p2p and p2p.cb then
                local hashes = type(p2p.cb.getMyHashes) == "function" and p2p.cb.getMyHashes() or {}
                DS:BroadcastItemHashes(hashes, "BULK")
            end
        end
    end), 2)

    Ace:ScheduleRepeatingTimer(function()
        Scanner:ScheduleAddonUserRecount()
        Scanner._lastBroadcastHashes = nil
        Scanner._lastBroadcastAt     = 0
        Scanner:BroadcastHashes()
    end, 600)

    addon:DebugPrint("Scanner: Init complete")
end

hooksecurefunc(Ace, "OnEnable", function(_self)
    Scanner:Init()
end)

hooksecurefunc(Ace, "OnPlayerEnteringWorld", function(_self, _event, isInitialLogin, isReloadingUi)
    if isInitialLogin or isReloadingUi then
        local t0 = addon.Perf.now()
        Scanner:InitDeltaSync()
        Scanner:ScrubObsoleteRecipeNames()
        addon.Perf.markIfSlow("Login: DeltaSync init + first-load hash rebuild + name scrub",
            addon.Perf.now() - t0)
        local reagents = function() Scanner:BackfillReagentItemIds()   end
        local names    = function() Scanner:BackfillBogusRecipeNames() end
        Ace:ScheduleTimer(timedLogin("Login +3s: reagent item-id backfill",   reagents), 3)
        Ace:ScheduleTimer(timedLogin("Login +4s: recipe-name backfill",       names),    4)
        Ace:ScheduleTimer(timedLogin("Login +30s: reagent item-id backfill",  reagents), 30)
        Ace:ScheduleTimer(timedLogin("Login +30s: recipe-name backfill",      names),    30)
        Ace:ScheduleTimer(timedLogin("Login +120s: reagent item-id backfill", reagents), 120)
        Ace:ScheduleTimer(timedLogin("Login +120s: recipe-name backfill",     names),    120)
    end
end)

function addon:ForceSync()
    Scanner:ScanCooldowns()
    Scanner._lastBroadcastAt = 0
    Scanner._lastBroadcastHashes = nil
    Scanner:BroadcastHashes()
    addon:Print(L["SlashForceSyncSent"])
end

function addon:PrintStatus()
    local sep = "|cffaaaaaa----------------------------------------|r"
    addon:Print("|c" .. (addon.BrandColor or "ffFF8000") .. "Ultimate Profession Master — Status|r")
    addon:Print(sep)

    local DS = Scanner.DS
    if not DS then
        addon:Print("|cffff4444DeltaSync: NOT initialized|r")
        addon:Print("  └ Scanner.DS is nil — was PLAYER_ENTERING_WORLD missed?")
    else
        addon:Print("|cff00ff00DeltaSync: initialized|r  namespace=" .. tostring(DS.namespace))
        local stats = (DS.GetCommStats and DS:GetCommStats()) or {}
        addon:Print("  aceComm="     .. tostring(stats.useAceComm or false)
            .. "  registered=" .. tostring(stats.registered or false)
            .. "  p2p="        .. tostring(stats.p2pEnabled or false)
            .. "  guildRoster=" .. tostring(Scanner.GuildRoster ~= nil))

        if DS.prefixes then
            local pList = {}
            for k, v in pairs(DS.prefixes) do
                table.insert(pList, k .. "=" .. v)
            end
            table.sort(pList)
            addon:Print("  Prefixes: " .. table.concat(pList, "  "))
        end
    end

    addon:Print(sep)

    local guildKey = addon:GetGuildKey()
    addon:Print("Guild key: " .. (guildKey or "|cffff4444(not in a guild)|r"))

    local gdb = addon:GetGuildDb()
    if gdb then
        local memberCount, profCount, cdCount = 0, 0, 0
        for _ in pairs(gdb.skills     or {}) do memberCount = memberCount + 1 end
        for _ in pairs(gdb.recipes    or {}) do profCount   = profCount   + 1 end
        for _ in pairs(gdb.cooldowns  or {}) do cdCount     = cdCount     + 1 end
        addon:Print("  Stored members=" .. memberCount
            .. "  profession buckets=" .. profCount
            .. "  cooldown members=" .. cdCount)
        addon:Print("  Hash cache entries: " ..
            (function()
                local n = 0
                for _ in pairs(gdb.hashes or {}) do n = n + 1 end
                return n
            end)())
    else
        addon:Print("  |cffff4444No guild DB available|r")
    end

    addon:Print(sep)

    local GuildRoster = Scanner.GuildRoster
    if GuildRoster then
        local online = GuildRoster:GetOnlineMembers()
        addon:Print("Online guild members: " .. #online)
        for _, name in ipairs(online) do
            local inGdb = gdb and gdb.skills and gdb.skills[name]
            addon:Print("  " .. name .. (inGdb and "" or "  |cffff4444(no data)|r"))
        end
    end

    addon:Print(sep)

    if DS and DS.p2p then
        local p2p = DS.p2p
        local totalSends = 0
        for _, c in pairs(p2p.activeSends or {}) do totalSends = totalSends + c end
        addon:Print("P2P  active sessions=" .. (p2p.activeSessions or 0)
            .. "  active sends=" .. totalSends
            .. "  collecting=" .. tostring(p2p.isCollecting or false)
            .. "  catchUpCycles=" .. (p2p.catchUpCycles or 0))

        local sessions = p2p.sessions or {}
        local count = 0
        for _ in pairs(sessions) do count = count + 1 end
        if count > 0 then
            addon:Print("  Active sessions:")
            for sid, s in pairs(sessions) do
                addon:Print(("    [%s] %s → %s (%s)"):format(
                    s.state or "?", s.itemKey or "?", s.peer or "?", sid))
            end
        else
            addon:Print("  No active P2P sessions")
        end
    else
        addon:Print("P2P: not initialized")
    end

    addon:Print(sep)

    local lastBc  = Scanner._lastBroadcastAt or 0
    local elapsed = (GetServerTime() - lastBc)
    addon:Print("Last broadcast: "
        .. (lastBc > 0 and (elapsed .. "s ago") or "never")
        .. "  debounce=" .. Scanner._broadcastSeconds .. "s")

    local log = addon.guildDb and addon.guildDb.global.syncLog or {}
    local sends, recvs = 0, 0
    for _, e in ipairs(log) do
        if e.event == "send" then sends = sends + 1
        elseif e.event == "recv" then recvs = recvs + 1 end
    end
    addon:Print("Sync log: " .. #log .. " entries  sends=" .. sends .. "  recvs=" .. recvs)
    addon:Print(sep)
end

function addon:PrintDeltaSyncStatus()
    local sep = "|cffaaaaaa----------------------------------------|r"
    addon:Print("|c" .. (addon.BrandColor or "ffFF8000") .. "Ultimate Profession Master — DeltaSync|r")
    addon:Print(sep)

    local DSlib = LibStub and LibStub("DeltaSync-1.0", true)
    if not DSlib then
        addon:Print("|cffff4444Library: not found|r — the standalone DeltaSync addon isn't loaded.")
        return
    end

    local minor     = DSlib.MINOR or 0
    local multiHost  = (DSlib.NewHost ~= nil) and minor >= 15
    addon:Print("Library: |cff00ff00loaded|r  MINOR=" .. tostring(minor)
        .. "  multi-host=" ..
        (multiHost and "|cff00ff00yes (NewHost, MINOR>=15)|r"
                    or "|cffff4444NO — update the DeltaSync addon to v4.0.0+|r"))

    local DS = Scanner.DS
    if not DS then
        addon:Print("|cffff4444Host: not created|r (Scanner.DS is nil).")
        addon:Print("  \226\148\148 " .. (multiHost
            and "Was PLAYER_ENTERING_WORLD missed? Try /reload."
            or  "Guild sync is disabled until DeltaSync is updated to v4.0.0+."))
        return
    end

    addon:Print("Host: |cff00ff00created via NewHost|r  namespace=" .. tostring(DS.namespace))

    if DS.prefixes then
        local pList = {}
        for k, v in pairs(DS.prefixes) do pList[#pList + 1] = k .. "=" .. v end
        table.sort(pList)
        addon:Print("  Prefixes: " .. table.concat(pList, "  "))
    end

    addon:Print("  P2P: " .. (DS.p2p and "|cff00ff00loaded|r" or "|cffff4444not loaded|r")
        .. "  GuildRoster: " .. (Scanner.GuildRoster and "|cff00ff00loaded|r" or "|cffff4444missing|r"))

    if DS.sendsDelivered ~= nil or DS.sendFailures ~= nil then
        local refused = DS.sendFailures or 0
        addon:Print("  Sends: delivered=" .. tostring(DS.sendsDelivered or 0)
            .. "  refused=" .. (refused > 0 and ("|cffff4444" .. refused .. "|r") or "0")
            .. "  not-attempted=" .. tostring(DS.sendsNotAttempted or 0))
        local f = DS.lastSendFailure
        if f then
            addon:Print("    \226\148\148 last refusal: " .. tostring(f.prefix)
                .. " " .. tostring(f.distribution)
                .. " \226\134\146 " .. tostring(f.target or "(broadcast)")
                .. "  " .. tostring(f.bytes) .. " bytes")
        end
        if refused > 0 and not addon:GetGuildKey() then
            addon:Print("    \226\148\148 |cffffd100You are not in a guild|r \226\128\148 guild broadcasts"
                .. " are refused by the client; this is expected.")
        end
    else
        addon:Print("  Sends: |cffaaaaaano delivery accounting|r (DeltaSync < MINOR 17)")
    end

    if DS.DebugStatus then
        addon:Print(sep)
        addon:Print("|cffaaaaaaDeltaSync DebugStatus():|r")
        DS:DebugStatus()
    end

    addon:Print(sep)
    addon:Print("|cffaaaaaaIsolation check: run another DeltaSync addon's status (e.g. /fgids)"
        .. " \226\128\148 each host should show its OWN namespace and prefixes, and neither's"
        .. " sync should disturb the other.|r")
end

function Scanner:OnTradeSkillEvent()
    if UnitAffectingCombat("player") then return end
    if addon:HasModernTradeSkillAPI() then
        local T = C_TradeSkillUI
        if (T.IsTradeSkillLinked and T.IsTradeSkillLinked())
           or (T.IsNPCCrafting and T.IsNPCCrafting()) then return end
        self:ScanModernTradeSkillInto(addon:GetCharacterKey())
        self:ScanCooldowns()
        self:DetectSpecializations()
        self:ScheduleBroadcast()
        return
    end
    if not addon:HasClassicTradeSkillAPI() then return end

    local isLinked, linkedPlayer = IsTradeSkillLinked()
    if isLinked then
        if linkedPlayer and self.GuildRoster then
            local normKey = self.GuildRoster:NormalizeName(linkedPlayer)
            if normKey and self.GuildRoster:IsInGuild(normKey) then
                self:ScanTradeSkillInto(normKey, true)
            end
        end
        return
    end

    local charKey = addon:GetCharacterKey()
    self:ScanTradeSkillInto(charKey, false)
    self:ScanCooldowns()
    self:DetectSpecializations()
    self:ScheduleBroadcast()
end

function Scanner:OnCraftEvent()
    if UnitAffectingCombat("player") then return end

    local charKey = addon:GetCharacterKey()
    self:ScanCraftSkillInto(charKey)
    self:ScanCooldowns()
    self:ScheduleBroadcast()
end

function Scanner:RecordLearnedRecipe(profId, recipeId)
    local gdb = addon:GetGuildDb()
    if not (gdb and profId and recipeId) then return false end
    local charKey = addon:GetCharacterKey()
    if not gdb.recipes then gdb.recipes = {} end
    if not gdb.recipes[profId] then gdb.recipes[profId] = {} end
    local rd = gdb.recipes[profId][recipeId]
    if not rd then
        rd = { crafters = {} }
        gdb.recipes[profId][recipeId] = rd
    end
    if not rd.crafters then rd.crafters = {} end
    if rd.crafters[charKey] then return false end
    rd.crafters[charKey] = addon:GetCurrentGuildTag()

    if not gdb.lastScan then gdb.lastScan = {} end
    if not gdb.lastScan[charKey] then gdb.lastScan[charKey] = {} end
    gdb.lastScan[charKey][profId] = GetServerTime()
    if self.DS then
        addon.HashManager:InvalidateProfession(self.DS, gdb, profId)
    end
    addon:DebugPrint("Scanner: learned recipe", recipeId, "in profession", profId)
    self:RefreshAfterLocalScan(charKey)
    self:ScheduleBroadcast()
    return true
end

function Scanner:OnRecipeLearned(recipeId)
    if type(recipeId) ~= "number" or not addon.recipeDB then return false end
    for profId, recipes in pairs(addon.recipeDB) do
        if recipes[recipeId] then
            return self:RecordLearnedRecipe(profId, recipeId)
        end
    end
    return false
end

local learnRecipeFmt, learnRecipePattern
local function getLearnRecipePattern()
    local fmt = _G.ERR_LEARN_RECIPE_S
    if type(fmt) ~= "string" or not fmt:find("%s", 1, true) then return nil end
    if fmt ~= learnRecipeFmt then
        local escaped = fmt:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
        learnRecipePattern = "^" .. escaped:gsub("%%%%s", "(.+)", 1) .. "$"
        learnRecipeFmt = fmt
    end
    return learnRecipePattern
end

function Scanner:OnLearnMessage(message)
    if type(message) ~= "string" then return false end
    local isSecret = _G.issecretvalue
    if isSecret and isSecret(message) then return false end
    local pattern = getLearnRecipePattern()
    if not pattern then return false end
    local name = message:match(pattern)
    if not name then return false end
    name = extractNameFromLink(name) or name

    local gdb = addon:GetGuildDb()
    local mySkills = gdb and gdb.skills and gdb.skills[addon:GetCharacterKey()]
    if not (mySkills and addon.recipeDB) then return false end
    for profId in pairs(mySkills) do
        local recipes = addon.recipeDB[profId]
        if recipes then
            for recipeId, data in pairs(recipes) do
                if data.name == name then
                    return self:RecordLearnedRecipe(profId, recipeId)
                end
            end
        end
    end
    return false
end

function Scanner:OnTrainerShow()
    addon:DebugPrint("Scanner: TRAINER_SHOW/UPDATE fired (Scanner:OnTrainerShow)")
    if not GetNumTrainerServices then
        addon:DebugPrint("  GetNumTrainerServices unavailable on this client")
        return
    end
    local isTradeskillTrainer = _G.IsTradeskillTrainer
    if isTradeskillTrainer and not isTradeskillTrainer() then return end
    local gdb = addon:GetGuildDb()
    if not gdb then
        addon:DebugPrint("  GetGuildDb returned nil (not in a guild?)")
        return
    end
    if not gdb.trainerObservations then gdb.trainerObservations = {} end

    local charKey = addon:GetCharacterKey()
    local now     = GetServerTime and GetServerTime() or time()
    local n       = GetNumTrainerServices() or 0
    if n == 0 then return end
    local captured, updated, refreshed, skipped_header, skipped_no_spell = 0, 0, 0, 0, 0

    for i = 1, n do
        local name, _, svcType = GetTrainerServiceInfo(i)
        if not name or svcType == "header" then
            skipped_header = skipped_header + 1
        else
            local link = GetTrainerServiceItemLink and GetTrainerServiceItemLink(i)
            local spellId  = link and (tonumber(link:match("enchant:(%d+)"))
                                    or tonumber(link:match("Hspell:(%d+)"))
                                    or tonumber(link:match("spell:(%d+)")))
            local itemId   = link and tonumber(link:match("Hitem:(%d+)"))
            if not spellId and itemId and addon.recipeDB then
                for _, profRecipes in pairs(addon.recipeDB) do
                    for sid, data in pairs(profRecipes) do
                        if data.craftedItemId == itemId then
                            spellId = sid
                            break
                        end
                    end
                    if spellId then break end
                end
            end
            if not spellId and name and addon.recipeDB then
                for _, profRecipes in pairs(addon.recipeDB) do
                    for sid, data in pairs(profRecipes) do
                        if data.name == name then
                            spellId = sid
                            break
                        end
                    end
                    if spellId then break end
                end
            end
            if not spellId then
                skipped_no_spell = skipped_no_spell + 1
                if skipped_no_spell <= 3 then
                    local raw = tostring(link):gsub("|", "||")
                    addon:DebugPrint(("  [skip] svc %d name=%q type=%q itemId=%s link=%s"):format(
                        i, tostring(name), tostring(svcType), tostring(itemId), raw))
                end
            else
                local reqSkill = 0
                if GetTrainerServiceSkillReq then
                    local _, reqSkillRank = GetTrainerServiceSkillReq(i)
                    if type(reqSkillRank) == "number" then reqSkill = reqSkillRank end
                end
                local moneyCost = 0
                if GetTrainerServiceCost then
                    local c = GetTrainerServiceCost(i)
                    if type(c) == "number" then moneyCost = c end
                end
                local profId
                if GetTrainerServiceSkillLine then
                    local sl = GetTrainerServiceSkillLine(i)
                    if type(sl) == "number" then profId = sl end
                end
                local existing = gdb.trainerObservations[spellId]
                local entry = {
                    reqSkill   = reqSkill,
                    moneyCost  = moneyCost,
                    profId     = profId,
                    observedBy = charKey,
                    observedAt = now,
                }
                if not existing then
                    gdb.trainerObservations[spellId] = entry
                    captured = captured + 1
                elseif existing.reqSkill ~= reqSkill or existing.moneyCost ~= moneyCost then
                    gdb.trainerObservations[spellId] = entry
                    updated = updated + 1
                else
                    existing.observedAt = now
                    refreshed = refreshed + 1
                end
            end
        end
    end

    local total = 0
    for _ in pairs(gdb.trainerObservations) do total = total + 1 end
    addon:DebugPrint(("Scanner: trainerObs captured=%d updated=%d refreshed=%d"
        .. " skipped(header)=%d skipped(no-spell)=%d total=%d"):format(
        captured, updated, refreshed, skipped_header, skipped_no_spell, total))
end

function Scanner:OnBagCooldownEvent()
    if not addon.isVanilla then return end
    local data   = addon:GetCooldownData()
    local itemId = data and data.saltShakerItem
    if not itemId then return end

    local count = addon.Item.GetCount(itemId, true) or 0
    if not count or count == 0 then return end

    local gdb     = addon:GetGuildDb()
    local charKey = addon:GetCharacterKey()
    if not gdb or not charKey then return end

    local prevExpiry = gdb.cooldowns[charKey] and gdb.cooldowns[charKey][itemId]
    self:ScanCooldowns()
    local newExpiry = gdb.cooldowns[charKey] and gdb.cooldowns[charKey][itemId]

    if newExpiry ~= prevExpiry then
        self:ScheduleBroadcast()
    end

    local active = newExpiry and (newExpiry - GetServerTime()) > 0
    if not active and not self._saltRescanPending then
        self._saltRescanPending = true
        Ace:ScheduleTimer(function()
            self._saltRescanPending = false
            local g  = addon:GetGuildDb()
            local ck = addon:GetCharacterKey()
            if not g or not ck then return end
            if not g.cooldowns[ck] then g.cooldowns[ck] = {} end
            local before = g.cooldowns[ck][itemId]
            self:ScanSaltShaker(g.cooldowns[ck], GetServerTime(), itemId)
            if g.cooldowns[ck][itemId] ~= before then
                if self.DS then
                    addon.HashManager:InvalidateCharCooldowns(self.DS, g, ck)
                end
                self:ScheduleBroadcast()
                if addon.callbacks then
                    addon.callbacks:Fire("GUILD_DATA_UPDATED", ck, { cooldowns = true })
                end
            end
        end, 1)
    end
end

function Scanner:BuildSpellNameCache()
    local cache = {}
    if not (GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo) then
        if not self._noSpellbookNoted then
            self._noSpellbookNoted = true
            addon:DebugPrint("Scanner: this client has no classic spellbook API; the spell name cache is empty")
        end
        return cache
    end
    local numTabs = GetNumSpellTabs() or 0
    for tab = 1, numTabs do
        local _, _, offset, numSpells = GetSpellTabInfo(tab)
        for j = 1, numSpells do
            local idx = offset + j
            local _, spellId = GetSpellBookItemInfo(idx, "spell")
            if spellId then
                local spellName = addon.Spell.GetInfo(spellId)
                if spellName then
                    cache[spellName] = spellId
                end
            end
        end
    end
    return cache
end

function Scanner:ScanTradeSkillInto(charKey, _isLinked)
    local skillName, skillRank, skillMax = GetTradeSkillLine()
    if not skillName or skillName == "UNKNOWN" then return end

    local profId = self:ResolveProfessionId(skillName)
    if not profId then
        addon:DebugPrint("Scanner: unrecognised profession name:", skillName)
        return
    end

    local recipeIds = {}
    local total = GetNumTradeSkills()
    for i = 1, total do
        local _, tradeSkillType = GetTradeSkillInfo(i)
        if tradeSkillType == "optimal" or tradeSkillType == "medium"
        or tradeSkillType == "easy"    or tradeSkillType == "trivial" then
            local recipeId = self:ExtractTradeSkillId(i)
            if recipeId then recipeIds[recipeId] = true end
        end
    end

    local gdb = addon:GetGuildDb()
    if not gdb then return end
    local changed = self:MergeRecipesIntoGdb(gdb, charKey, profId, skillRank, skillMax, recipeIds)

    if not gdb.lastScan[charKey] then gdb.lastScan[charKey] = {} end
    gdb.lastScan[charKey][profId] = GetServerTime()

    local DS = self.DS
    if DS then
        addon.HashManager:InvalidateProfession(DS, gdb, profId)
    end

    local count = 0; for _ in pairs(recipeIds) do count = count + 1 end
    addon:DebugPrint("Scanner: scanned", skillName, "for", charKey, "—", count, "recipes")

    if changed then self:RefreshAfterLocalScan(charKey) end
end

function Scanner:ScanModernTradeSkillInto(charKey)
    local p = addon:GetModernOpenProfession()
    if not p then return end
    local skillName = p.parentProfessionName or p.professionName
    local profId = self:ResolveProfessionId(p.professionName)
        or (p.parentProfessionName and self:ResolveProfessionId(p.parentProfessionName))
    if not profId then
        addon:DebugPrint("Scanner: unrecognised profession name:", tostring(skillName))
        return
    end

    local T = C_TradeSkillUI
    if T.IsDataSourceChanging and T.IsDataSourceChanging() then return end

    local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    local baseLine = base and base.professionID
    local recipeIds, count, dropped = {}, 0, 0
    local coveredLines = addon.isRetail and {} or nil
    for _, id in ipairs(addon:GetModernLearnedRecipeIDs()) do
        local line, parent
        if baseLine and T.GetTradeSkillLineForRecipe then
            local l, _, pl = T.GetTradeSkillLineForRecipe(id)
            line, parent = l, pl
        end
        if line and (parent or line) ~= baseLine then
            dropped = dropped + 1
        else
            recipeIds[id] = true
            count = count + 1
            if coveredLines then
                local covered = self:RecipeSkillLine(profId, id)
                if covered then coveredLines[covered] = true end
            end
        end
    end
    if dropped > 0 then
        addon:DebugPrint("Scanner: dropped", dropped, "recipe(s) that belong to another profession than",
            tostring(p.parentProfessionName or p.professionName))
    end
    if count == 0 then return end

    local gdb = addon:GetGuildDb()
    if not gdb then return end
    local rank, max = p.skillLevel, p.maxSkillLevel
    if addon.isRetail then
        local prev = gdb.skills and gdb.skills[charKey] and gdb.skills[charKey][profId]
        if prev and prev.skillRank then rank, max = prev.skillRank, prev.skillMax end
    end
    local changed = self:MergeRecipesIntoGdb(gdb, charKey, profId, rank, max,
        recipeIds, coveredLines)
    if not gdb.lastScan[charKey] then gdb.lastScan[charKey] = {} end
    gdb.lastScan[charKey][profId] = GetServerTime()
    if self.DS then
        addon.HashManager:InvalidateProfession(self.DS, gdb, profId)
    end
    if addon.isRetail then self:RecordSkillLines(gdb, charKey, profId, p, baseLine) end
    addon:DebugPrint("Scanner: scanned", skillName, "for", charKey, "—", count, "recipes (C_TradeSkillUI)")
    if changed then self:RefreshAfterLocalScan(charKey) end
end

function Scanner:RecipeSkillLine(profId, recipeId)
    local profMeta = addon.recipeDB and addon.recipeDB[profId]
    local meta = profMeta and profMeta[recipeId]
    if type(meta) == "table" and meta.skillLine then return meta.skillLine end
    local T = C_TradeSkillUI
    if T and T.GetTradeSkillLineForRecipe then
        local line = T.GetTradeSkillLineForRecipe(recipeId)
        if line and line ~= profId then return line end
    end
    return nil
end

function Scanner:DecodeSkillLines(l)
    if type(l) ~= "table" then return nil end
    local out
    for lineStr, lr in pairs(l) do
        local line = tonumber(lineStr)
        if line and type(lr) == "table" then
            out = out or {}
            out[line] = { skillRank = tonumber(lr.r) or 0, skillMax = tonumber(lr.m) or 0 }
        end
    end
    return out
end

function Scanner:RecordSkillLines(gdb, charKey, profId, open, baseLine)
    local rec = gdb.skills and gdb.skills[charKey] and gdb.skills[charKey][profId]
    if not rec then return false end
    local T = C_TradeSkillUI
    local fresh, complete = {}, false
    local infos = T and T.GetChildProfessionInfos and T.GetChildProfessionInfos()
    if type(infos) == "table" then
        for _, info in ipairs(infos) do
            if type(info) == "table" and info.professionID and info.professionID ~= 0
               and info.professionID ~= profId
               and (info.parentProfessionID == nil or info.parentProfessionID == profId
                    or info.parentProfessionID == baseLine) then
                fresh[info.professionID] = { skillRank = info.skillLevel or 0,
                                             skillMax  = info.maxSkillLevel or 0 }
                complete = true
            end
        end
    end
    if not complete then
        if not (open and open.professionID and open.professionID ~= 0
                and open.professionID ~= profId and open.parentProfessionID) then
            return false
        end
        for line, lr in pairs(rec.lines or {}) do fresh[line] = lr end
        fresh[open.professionID] = { skillRank = open.skillLevel or 0,
                                     skillMax  = open.maxSkillLevel or 0 }
    end

    local old = rec.lines or {}
    local changed = false
    for line, lr in pairs(fresh) do
        local o = old[line]
        if not o or o.skillRank ~= lr.skillRank or o.skillMax ~= lr.skillMax then changed = true end
    end
    for line in pairs(old) do if not fresh[line] then changed = true end end
    if not changed then return false end
    rec.lines = fresh

    local ls = gdb.lastScan and gdb.lastScan[charKey]
    if ls and ls.professions and self.DS then
        ls.professions = math.max(GetServerTime(), ls.professions + 1)
        addon.HashManager:InvalidateCharProfessions(self.DS, gdb, charKey)
    end
    if addon.callbacks then
        addon.callbacks:Fire("GUILD_DATA_UPDATED", charKey, { skills = true })
    end
    return true
end

function Scanner:MergeRecipesIntoGdb(gdb, charKey, profId, skillRank, skillMax, recipeIds, coveredLines)
    if not gdb.recipes then gdb.recipes = {} end
    if not gdb.skills  then gdb.skills  = {} end

    skillRank = skillRank or 0
    if not gdb.skills[charKey] then gdb.skills[charKey] = {} end
    local prevRec = gdb.skills[charKey][profId]
    gdb.skills[charKey][profId] = { skillRank = skillRank, skillMax = skillMax or skillRank,
                                    lines = prevRec and prevRec.lines or nil }
    if not prevRec or prevRec.skillRank ~= skillRank
       or prevRec.skillMax ~= (skillMax or skillRank) then
        if addon.callbacks then
            addon.callbacks:Fire("GUILD_DATA_UPDATED", charKey, { skills = true })
        end
        if addon.API then addon.API:_FireCharacterChanged(charKey) end
    end

    local tag = addon:GetCurrentGuildTag()

    local oldSet, kept = {}, {}
    if not gdb.recipes[profId] then
        gdb.recipes[profId] = {}
    else
        for rid, rd in pairs(gdb.recipes[profId]) do
            if rd.crafters and rd.crafters[charKey] then
                local line = coveredLines and self:RecipeSkillLine(profId, rid)
                if not coveredLines or (line and coveredLines[line]) then
                    oldSet[rid] = true
                    rd.crafters[charKey] = nil
                else
                    kept[rid] = true
                end
            end
        end
    end

    local newSet = {}
    for recipeId in pairs(recipeIds) do
        local effectiveId = addon:CanonicalRecipeId(profId, recipeId)
        local rd = gdb.recipes[profId][effectiveId]
        if not rd then
            rd = { crafters = {} }
            gdb.recipes[profId][effectiveId] = rd
        end
        if not rd.crafters then rd.crafters = {} end
        rd.crafters[charKey] = tag
        newSet[effectiveId] = true
    end

    for rid in pairs(newSet) do if not oldSet[rid] and not kept[rid] then return true end end
    for rid in pairs(oldSet) do if not newSet[rid] then return true end end
    return false
end

function Scanner:RefreshAfterLocalScan(charKey)
    if addon.BrowserTab and addon.BrowserTab.InvalidateCache then
        addon.BrowserTab:InvalidateCache()
    end
    if addon.callbacks then
        addon.callbacks:Fire("GUILD_DATA_UPDATED", charKey, { recipes = true })
    end
end

function Scanner:ExtractTradeSkillId(index)
    local link = GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(index)
    if link then
        local id = tonumber(link:match("enchant:(%d+)"))
        if id then return id, true end
    end
    local itemLink = GetTradeSkillItemLink(index)
    if itemLink then
        local id = tonumber(itemLink:match("enchant:(%d+)"))
        if id then return id, true end
        id = tonumber(itemLink:match("item:(%d+)"))
        if id then return id, false end
    end
    return nil, nil
end

function Scanner:ScanCraftSkillInto(charKey)
    if not GetCraftDisplaySkillLine then return end

    local skillName, skillRank, skillMax = GetCraftDisplaySkillLine()
    if not skillName then return end

    local profId = self:ResolveProfessionId(skillName)
    if not profId then
        addon:DebugPrint("Scanner: unrecognised craft skill:", skillName)
        return
    end

    local recipeIds = {}
    local total = GetNumCrafts and GetNumCrafts() or 0
    for i = 1, total do
        local _, _, craftType = GetCraftInfo(i)
        if craftType == "optimal" or craftType == "medium"
        or craftType == "easy"    or craftType == "trivial" then
            local link    = GetCraftItemLink and GetCraftItemLink(i)
            local spellId = link and tonumber(link:match("enchant:(%d+)"))
            if spellId then recipeIds[spellId] = true end
        end
    end

    local gdb = addon:GetGuildDb()
    if not gdb then return end
    local changed = self:MergeRecipesIntoGdb(gdb, charKey, profId, skillRank, skillMax, recipeIds)

    if not gdb.lastScan[charKey] then gdb.lastScan[charKey] = {} end
    gdb.lastScan[charKey][profId] = GetServerTime()

    local DS = self.DS
    if DS then
        addon.HashManager:InvalidateProfession(DS, gdb, profId)
    end

    local count = 0; for _ in pairs(recipeIds) do count = count + 1 end
    addon:DebugPrint("Scanner: scanned craft", skillName, "for", charKey, "—", count, "recipes")

    if changed then self:RefreshAfterLocalScan(charKey) end
end

function Scanner:ResolveProfessionId(name)
    if not name then return nil end

    if GetProfessions and GetProfessionInfo then
        for _, idx in ipairs(addon.GetProfessionSlots()) do
            local pName, _, _, _, _, _, skillLine = GetProfessionInfo(idx)
            if pName == name then
                return skillLine
            end
        end
    end

    return ProfessionIdFromName(name)
end

function Scanner:CaptureTrainerSkills()
    if not (GetNumTrainerServices and GetTrainerServiceInfo and GetTrainerServiceSkillReq) then return end
    local store = Ace.db and Ace.db.global and Ace.db.global.trainerSkill
    if not store then return end

    local byProf = {}
    local function nameMap(profId)
        if byProf[profId] then return byProf[profId] end
        local map = {}
        for recipeId, meta in pairs(addon.recipeDB and addon.recipeDB[profId] or {}) do
            local n = addon.Spell.GetInfo(recipeId) or (type(meta) == "table" and meta.name)
            if n then
                if map[n] == nil then map[n] = recipeId else map[n] = false end
            end
        end
        byProf[profId] = map
        return map
    end

    for i = 1, GetNumTrainerServices() or 0 do
        local name, serviceType = GetTrainerServiceInfo(i)
        local skill, rank = GetTrainerServiceSkillReq(i)
        if name and serviceType ~= "header" and skill and type(rank) == "number" and rank > 0 then
            local profId = self:ResolveProfessionId(skill)
            local recipeId = profId and nameMap(profId)[name]
            if recipeId then store[recipeId] = rank end
        end
    end
end

function addon.TrainerSkill(recipeId)
    local store = recipeId and Ace.db and Ace.db.global and Ace.db.global.trainerSkill
    return store and store[recipeId] or nil
end

local function GetCooldownLeft(start, duration)
    if start <= GetTime() then
        return (start + duration) - GetTime()
    end
    local luaTime     = time()
    local startupTime = luaTime - GetTime()
    local cdTime      = (2 ^ 32) / 1000 - start
    local cdStartTime = startupTime - cdTime
    return (cdStartTime + duration) - luaTime
end

local SPEC_SPELLS = {
    [171] = { 28672, 28675, 28677 },
    [202] = { 20219, 20222 },
    [197] = { 26797, 26798, 26801 },
    [165] = { 10656, 10658, 10660 },
    [164] = { 17039, 17040, 17041, 9788, 9787 },
}

function Scanner:DetectSpecializations()
    local charKey = addon:GetCharacterKey()
    local gdb     = addon:GetGuildDb()
    if not gdb then return end
    if not gdb.specializations then gdb.specializations = {} end

    local specs = {}
    for profId, spellList in pairs(SPEC_SPELLS) do
        for _, spellId in ipairs(spellList) do
            if addon.Spell.IsKnown(spellId, false) then
                specs[profId] = spellId
                break
            end
        end
    end
    gdb.specializations[charKey] = specs
end

local function enumerateHeldProfessions()
    local held     = {}
    local reliable = false

    if GetProfessions then
        local anySlot = false
        for _, idx in ipairs(addon.GetProfessionSlots()) do
            local _n, _i, rank, max, _, _, skillLine = GetProfessionInfo(idx)
            if skillLine then
                held[skillLine] = { rank = rank or 0, max = max or 0 }
                anySlot = true
            end
        end
        if anySlot then reliable = true end
    end

    if not reliable and GetNumSkillLines and GetSkillLineInfo then
        for i = 1, (GetNumSkillLines() or 0) do
            local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
            if name and not isHeader then
                local profId = ProfessionIdFromName(name)
                if profId then held[profId] = { rank = rank or 0, max = maxRank or 0 } end
            end
        end
        local loc = (GetLocale and GetLocale()) or "enUS"
        if next(held) and loc:sub(1, 2) == "en" then reliable = true end
    end

    return held, reliable
end

function Scanner:ScanGatheringProfessions()
    if not GetProfessions and not (GetNumSkillLines and GetSkillLineInfo) then return end
    if self._scanningGather then return end
    self._scanningGather = true

    if _G.ExpandSkillHeader then _G.ExpandSkillHeader(0) end

    local charKey = addon:GetCharacterKey()
    local gdb     = addon:GetGuildDb()
    if gdb and charKey then
        if not gdb.skills[charKey] then gdb.skills[charKey] = {} end
        local stored  = gdb.skills[charKey]
        local changed = false

        local held, reliable = enumerateHeldProfessions()

        for profId, info in pairs(held) do
            local prev = stored[profId]
            if not prev or prev.skillRank ~= info.rank or prev.skillMax ~= info.max then
                stored[profId] = { skillRank = info.rank, skillMax = info.max,
                                   lines = prev and prev.lines or nil }
                changed = true
                addon:DebugPrint("Scanner: recorded profession", profId,
                    "(", info.rank .. "/" .. info.max, ")")
            end
        end

        local dropped = false
        if reliable then
            local candidates     = {}
            local prevCandidates = self._dropCandidates or {}
            local pendingConfirm = false
            for profId in pairs(stored) do
                if not held[profId] then
                    candidates[profId] = true
                    if prevCandidates[profId] then
                        stored[profId] = nil
                        changed = true
                        dropped = true
                        addon:DebugPrint("Scanner: profession gone (confirmed), dropping", profId)
                    else
                        pendingConfirm = true
                        addon:DebugPrint("Scanner: profession missing (1st read), awaiting confirm", profId)
                    end
                end
            end
            self._dropCandidates = candidates
            if pendingConfirm and not self._dropConfirmTimer then
                self._dropConfirmTimer = Ace:ScheduleTimer(function()
                    Scanner._dropConfirmTimer = nil
                    Scanner:ScanGatheringProfessions()
                end, 3)
            end
        end

        if changed then
            if not gdb.lastScan[charKey] then gdb.lastScan[charKey] = {} end
            local now = GetServerTime()
            gdb.lastScan[charKey].skills = now
            if reliable then gdb.lastScan[charKey].professions = now end

            local DS = self.DS
            local pruned = false
            if dropped then
                pruned = self:ReconcileCraftersAgainstSkills(gdb, charKey)
            end
            if DS then addon.HashManager:InvalidateCharSkills(DS, gdb, charKey) end
            if DS and reliable then
                addon.HashManager:InvalidateCharProfessions(DS, gdb, charKey)
            end
            self:ScheduleBroadcast()
            if addon.callbacks then
                local scopes = { skills = true }
                if pruned then scopes.recipes = true end
                addon.callbacks:Fire("GUILD_DATA_UPDATED", charKey, scopes)
            end
            if addon.API then addon.API:_FireCharacterChanged(charKey) end
            addon:DebugPrint("Scanner: professions updated for", charKey,
                "(reliable=", tostring(reliable), " dropped=", tostring(dropped), ")")
        end
    end

    self._scanningGather = false
end

function Scanner:ScanTalentSpec()
    local gdb, charKey = addon:GetGuildDb(), addon:GetCharacterKey()
    if not gdb or not charKey then return end
    local ok, spec = pcall(addon.ReadPlayerTalentSpec)
    if not ok then
        addon:DebugPrint("Scanner: talent read failed:", tostring(spec))
        return
    end
    if type(spec) ~= "table" then return end
    if not gdb.talents then gdb.talents = {} end
    local prev = gdb.talents[charKey]
    if type(prev) == "table" and prev.a == spec.a and prev.ai == spec.ai
       and prev.o == spec.o and prev.oi == spec.oi and prev.g == spec.g then
        return
    end
    gdb.talents[charKey] = spec
    addon:DebugPrint("Scanner: talent spec", tostring(spec.a), "/", tostring(spec.o))

    local ls = gdb.lastScan and gdb.lastScan[charKey]
    if ls and ls.professions and self.DS then
        ls.professions = math.max(GetServerTime(), ls.professions + 1)
        addon.HashManager:InvalidateCharProfessions(self.DS, gdb, charKey)
        self:ScheduleBroadcast()
    end
    if addon.callbacks then
        addon.callbacks:Fire("GUILD_DATA_UPDATED", charKey, { talents = true })
    end
    if addon.API then addon.API:_FireCharacterChanged(charKey) end
end

function Scanner:ReconcileCraftersAgainstSkills(gdb, ownerKey)
    if not gdb or not gdb.recipes or not ownerKey then return false end
    if not (gdb.lastScan and gdb.lastScan[ownerKey]
            and gdb.lastScan[ownerKey].professions) then
        return false
    end
    local snap = gdb.skills and gdb.skills[ownerKey]
    local pruned = {}
    local changed = false
    for profId, profRecipes in pairs(gdb.recipes) do
        if not (snap and snap[profId]) then
            for _, rd in pairs(profRecipes) do
                if rd.crafters and rd.crafters[ownerKey] then
                    rd.crafters[ownerKey] = nil
                    pruned[profId] = true
                    changed = true
                end
            end
        end
    end
    if changed and self.DS then
        addon.HashManager:QueueProfessions(self.DS, gdb, pruned)
    end
    return changed
end

local function steadyExpiry(held, expiresAt)
    expiresAt = math.floor(expiresAt)
    if held and math.abs(held - expiresAt) <= EXPIRY_JITTER then return held end
    return expiresAt
end

function Scanner:ScanCooldowns()
    local charKey = addon:GetCharacterKey()
    local gdb     = addon:GetGuildDb()
    if not gdb then return end
    local now     = GetServerTime()

    addon:RefreshTransmuteCatalogueFromRecipes()
    local data    = addon:GetCooldownData()

    if not gdb.cooldowns[charKey] then gdb.cooldowns[charKey] = {} end
    local stored = gdb.cooldowns[charKey]

    local beforeScan = {}
    for spellId, expiresAt in pairs(stored) do beforeScan[spellId] = expiresAt end

    local transmuteExpiry, activeTransmuteId = nil, nil
    for spellId in pairs(data.transmutes) do
        local start, duration, _, _, secret = addon.Spell.GetCooldown(spellId)
        if secret then return end
        if start and start > 0 and duration and duration > 1.5 then
            local remaining = (start + duration) - GetTime()
            if remaining > 0 and remaining < 691200 then
                transmuteExpiry   = math.floor(now + remaining)
                activeTransmuteId = spellId
                break
            end
        end
    end

    local knownTransmutes = {}
    local alchemyRecipes  = gdb.recipes and gdb.recipes[171]
    if alchemyRecipes then
        for _, rd in pairs(alchemyRecipes) do
            if rd.crafters and rd.crafters[charKey]
            and rd.spellId and data.transmutes[rd.spellId] then
                knownTransmutes[rd.spellId] = true
            end
        end
    end
    if activeTransmuteId then
        knownTransmutes[activeTransmuteId] = true
    end

    for spellId in pairs(data.transmutes) do
        if knownTransmutes[spellId] or addon.Spell.IsKnown(spellId, false) then
            if transmuteExpiry then
                stored[spellId] = steadyExpiry(stored[spellId], transmuteExpiry)
            elseif not stored[spellId] or (stored[spellId] - now) > 691200 then
                stored[spellId] = now - 1
            end
        end
    end

    for spellId in pairs(data.cooldowns) do
        local start, duration, _, _, secret = addon.Spell.GetCooldown(spellId)
        if secret then
        elseif start and start > 0 and duration and duration > 1.5 then
            local remaining = GetCooldownLeft(start, duration)
            if remaining > 0 and remaining < 2592000 then
                stored[spellId] = steadyExpiry(stored[spellId], now + remaining)
            end
        else
            if not stored[spellId] or (stored[spellId] - now) > 2592000 then
                if addon.Spell.IsKnown(spellId, false) then
                    stored[spellId] = now - 1
                end
            end
        end
    end

    if addon.isVanilla then
        self:ScanSaltShaker(stored, now, data.saltShakerItem)
    end

    gdb.syncTimes[charKey] = now

    if not gdb.lastScan[charKey] then gdb.lastScan[charKey] = {} end
    gdb.lastScan[charKey].cooldowns = now

    local DS = self.DS
    if DS then
        addon.HashManager:InvalidateCharCooldowns(DS, gdb, charKey)
    end

    local cooldownsChanged = false
    for spellId, expiresAt in pairs(stored) do
        if beforeScan[spellId] ~= expiresAt then cooldownsChanged = true; break end
    end
    if not cooldownsChanged then
        for spellId in pairs(beforeScan) do
            if stored[spellId] == nil then cooldownsChanged = true; break end
        end
    end
    if cooldownsChanged and addon.callbacks then
        addon.callbacks:Fire("GUILD_DATA_UPDATED", charKey, { cooldowns = true })
    end

    addon:DebugPrint("Scanner: cooldown scan complete for", charKey,
        cooldownsChanged and "(changed → UI refresh)" or "(no change)")
end

function Scanner:BackfillReagentItemIds()
    if not ((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant) then
        addon:Print("|cffff4444Backfill: GetItemInfoInstant unavailable|r")
        return
    end
    local gdb = addon:GetGuildDb()
    if not gdb or not gdb.recipes then
        addon:Print("|cffff4444Backfill: no guild DB available|r")
        return
    end

    local checked, fixed, missed = 0, 0, 0
    for _, profRecipes in pairs(gdb.recipes) do
        for _, rd in pairs(profRecipes) do
            if type(rd.reagents) == "table" then
                for _, rg in ipairs(rd.reagents) do
                    if not rg.itemId or rg.itemId == 0 then
                        checked = checked + 1
                        if type(rg.itemLink) == "string" then
                            rg.itemId = tonumber(rg.itemLink:match("item:(%d+)"))
                        end
                        if (not rg.itemId or rg.itemId == 0) and rg.name then
                            rg.itemId = (addon.Item.GetInfoInstant(rg.name))
                        end
                        if (not rg.itemId or rg.itemId == 0) and rg.name then
                            local _, link = addon.Item.GetInfo(rg.name)
                            if type(link) == "string" then
                                rg.itemId = tonumber(link:match("item:(%d+)"))
                                if not rg.itemLink or rg.itemLink == "" then
                                    rg.itemLink = link
                                end
                            end
                        end
                        if rg.itemId and rg.itemId > 0 then
                            fixed = fixed + 1
                        else
                            missed = missed + 1
                        end
                    end
                end
            end
        end
    end
    if checked > 0 then
        addon:Print(("Backfill: checked=%d fixed=%d missed=%d"):format(checked, fixed, missed))
    end
end

function Scanner:ScrubObsoleteRecipeNames()
    local gdb = addon:GetGuildDb()
    if not gdb or not gdb.recipes then return end
    local scrubbed = 0
    for _, profRecipes in pairs(gdb.recipes) do
        for _, rd in pairs(profRecipes) do
            if isObsoleteItemName(rd.name) then
                rd.name     = nil
                rd.icon     = nil
                rd.itemLink = nil
                scrubbed    = scrubbed + 1
            end
        end
    end
    if scrubbed > 0 then
        addon:Print(("Scrubbed %d obsolete recipe names (TEST/ZZOLD/DEPRECATED/[PH]) from cache"):format(scrubbed))
    end
end

function Scanner:BackfillBogusRecipeNames()
    local gdb = addon:GetGuildDb()
    if not gdb or not gdb.recipes then return end
    local checked, fixed = 0, 0
    for _, profRecipes in pairs(gdb.recipes) do
        for recipeId, rd in pairs(profRecipes) do
            local needsName = isBogusName(rd.name)
            if needsName then
                checked = checked + 1
                local clean = cleanRecipeName(rd.name, rd.itemLink, rd.recipeLink)
                if not isBogusName(clean) then
                    rd.name = clean
                end
            end
            if isBogusName(rd.name) and rd.isSpell ~= true and type(recipeId) == "number" then
                local nm, link, _, _, _, _, _, _, _, icon = addon.Item.GetInfo(recipeId)
                if nm and not isObsoleteItemName(nm) then
                    rd.name     = rd.name     and not isBogusName(rd.name)     and rd.name     or nm
                    rd.icon     = rd.icon     or icon
                    rd.itemLink = rd.itemLink or link
                end
            end
            if isBogusName(rd.name) and type(recipeId) == "number" then
                local sid = rd.spellId or recipeId
                local nm, _, icon = addon.Spell.GetInfo(sid)
                if nm then
                    rd.name    = nm
                    rd.icon    = rd.icon or icon
                    rd.isSpell = true
                    rd.spellId = rd.spellId or sid
                end
            end
            if needsName and not isBogusName(rd.name) then
                fixed = fixed + 1
            end
        end
    end
    if checked > 0 then
        addon:Print(("Recipe-name backfill: checked=%d fixed=%d"):format(checked, fixed))
    end
end

function Scanner:ScanSaltShaker(stored, now, itemId)
    if not itemId then return end
    local start, duration
    if C_Container and C_Container.GetItemCooldown then
        start, duration = C_Container.GetItemCooldown(itemId)
    end
    if not start or start == 0 then
        start, duration = addon.Item.GetCooldown(itemId)
    end

    if start and start > 0 and duration and duration > 1.5 then
        local remaining = GetCooldownLeft(start, duration)
        if remaining > 0 and remaining < 345600 then
            stored[itemId] = steadyExpiry(stored[itemId], now + remaining)
            addon:DebugPrint("Scanner: salt shaker on cooldown,", remaining, "s remaining")
            return
        end
    end
    addon:DebugPrint("Scanner: salt shaker NOT on cooldown — start=",
        tostring(start), "duration=", tostring(duration),
        "hasC_Container=", tostring(C_Container and C_Container.GetItemCooldown ~= nil),
        "hasC_Item=", tostring(C_Item and C_Item.GetItemCooldown ~= nil),
        "hasGlobal=", tostring(GetItemCooldown ~= nil))

    if not stored[itemId] or (stored[itemId] - now) > 691200 then
        local count = addon.Item.GetCount(itemId, true) or 0
        if count and count > 0 then
            stored[itemId] = now - 1
        end
    end
end

function Scanner:ScheduleBroadcast()
    if self._pendingBroadcast then return end
    self._pendingBroadcast = true
    Ace:ScheduleTimer(function()
        self._pendingBroadcast = false
        self:BroadcastHashes()
    end, 0.5)
end

function Scanner:BroadcastHashes()
    local DS = self.DS
    if not DS then return end
    if not addon:GetGuildKey() then return end

    local now = GetServerTime()
    if (now - self._lastBroadcastAt) < self._broadcastSeconds then
        addon:DebugPrint("Scanner: broadcast suppressed (debounce)")
        return
    end

    local gdb = addon:GetGuildDb()
    if not gdb then return end

    local current = addon.HashManager:GetL0BroadcastMap(gdb)
    addon.HashManager:PadMissingProfessionPlaceholders(DS, current)
    local last    = self._lastBroadcastHashes or {}
    local delta   = {}
    local count   = 0
    for k, v in pairs(current) do
        local prev = last[k]
        if not prev or prev.hash ~= v.hash or prev.updatedAt ~= v.updatedAt then
            delta[k] = v
            count = count + 1
        end
    end
    if count == 0 then
        addon:DebugPrint("Scanner: no hash changes — broadcast skipped")
        return
    end

    local _ok, offerBytes = DS:BroadcastItemHashes(delta, "BULK")
    self._lastBroadcastHashes = current
    self._lastBroadcastAt = now
    addon:DebugPrint("Scanner: broadcast", count, "leaf hashes")
    if addon.callbacks then
        addon.callbacks:Fire("SYNC_SENT", "guild", tonumber(offerBytes) or 0, "offer: " .. count .. " hashes")
    end
end

function Scanner:_ProfSuffix(profId)
    local name = profId and addon.PROF_NAMES and addon.PROF_NAMES[profId]
    return name and (" (" .. name .. ")") or ""
end

function Scanner:_NoteGuildSend(store, key, hash, bytes, pending)
    self[store] = self[store] or {}
    local onWire = math.floor((tonumber(bytes) or 0) / BULK_BYTES_PER_SEC)
    local record = {
        hash    = hash,
        at      = GetServerTime(),
        hold    = math.min(RESEND_HOLD + onWire, RESEND_HOLD_MAX),
        pending = pending and true or nil,
    }
    self[store][key] = record
    return record
end

function Scanner:_SentRecently(store, key, hash)
    local last = self[store] and self[store][key]
    if not (last and last.hash == hash) then return false end
    local age = GetServerTime() - last.at
    if last.pending then return age < PENDING_HOLD_MAX end
    return age < last.hold
end

function Scanner:_GuildSendTracker(store, key)
    local DS = self.DS
    if not (DS and DS.BROADCAST_DATA_ONCOMPLETE) then return nil end
    local box = {}
    box.onComplete = function(info)
        local record = box.record
        if not record then
            box.early = info
            return
        end
        local held = self[store]
        if not (held and held[key] == record) then return end
        if info and info.verdict == "delivered" then
            record.pending = nil
            record.at      = GetServerTime()
            record.hold    = RESEND_HOLD
        else
            held[key] = nil
        end
    end
    return box
end

function Scanner:_BroadcastTracked(payload, store, key, hash)
    local box = self:_GuildSendTracker(store, key)
    local ok, sentBytes = self.DS:BroadcastData(payload, "GUILD", "BULK", box and box.onComplete)
    local record = self:_NoteGuildSend(store, key, hash, sentBytes, box ~= nil)
    if box then
        box.record = record
        if box.early then box.onComplete(box.early) end
    end
    return ok, sentBytes
end

function Scanner:BroadcastLeafToGuild(itemKey, players)
    local DS = self.DS
    if not DS then return end
    if not addon:GetGuildKey() then return end

    local sendKey = itemKey
    if players then
        local names = {}
        for ck in pairs(players) do names[#names + 1] = ck end
        table.sort(names)
        sendKey = itemKey .. "|" .. table.concat(names, ",")
    else
        local held  = addon:GetGuildDb()
        local entry = held and held.hashes and held.hashes[itemKey]
        if entry and self:_SentRecently("_lastLeafBroadcast", sendKey, entry.hash) then
            addon:DebugPrint("Scanner: leaf serve coalesced (same version):", sendKey)
            return
        end
    end
    local payload = self:BuildLeafPayload(itemKey, players)
    if not payload then
        addon:DebugPrint("Scanner: BroadcastLeafToGuild — no content for", itemKey)
        if not players and self.DS then
            local gdb = addon:GetGuildDb()
            if gdb and addon.HashManager:DropOrphanLeaf(self.DS, gdb, itemKey) then
                addon:DebugPrint("Scanner:   → dropped ORPHAN hash (advertised, no data):", itemKey)
            end
        end
        return
    end
    local leaf     = payload.leaves[itemKey]
    local sendHash = players and DS:ComputeHash(leaf.data) or leaf.hash
    if self:_SentRecently("_lastLeafBroadcast", sendKey, sendHash) then
        addon:DebugPrint("Scanner: leaf serve coalesced (same version):", sendKey)
        return
    end
    payload.scoped = players and 1 or nil
    local _ok, sentBytes = self:_BroadcastTracked(payload, "_lastLeafBroadcast", sendKey, sendHash)
    if DS.p2p and not players then
        DS.p2p:OnItemCompleted(itemKey, addon:GetCharacterKey())
    end
    addon:DebugPrint("Scanner: broadcast leaf", itemKey, players and "(scoped)" or "")
    if addon.callbacks then
        local detail = itemKey .. self:_ProfSuffix(tonumber(itemKey:match("^crafters:(%d+)")))
        if players then
            local names = {}
            for ck in pairs(players) do names[#names + 1] = ck end
            table.sort(names)
            detail = detail .. " {" .. table.concat(names, ", ") .. "}"
        end
        addon.callbacks:Fire("SYNC_SENT", "guild", tonumber(sentBytes) or 0, detail)
    end
end

function Scanner:BroadcastSubhashesToGuild(parentItemKey, peerBuckets)
    local DS = self.DS
    if not DS then return end
    if not addon:GetGuildKey() then return end
    local gdb = addon:GetGuildDb()
    if not gdb then return end
    local HM = addon.HashManager

    local curRollup = gdb.hashes and gdb.hashes[parentItemKey] and gdb.hashes[parentItemKey].hash
    if self:_SentRecently("_lastSubhashBroadcast", parentItemKey, curRollup) then
        addon:DebugPrint("Scanner: subhash serve coalesced (unchanged):", parentItemKey)
        return
    end

    local subhashes
    if parentItemKey == "guild:cooldowns" then
        subhashes = HM:GetCooldownLevelMap(gdb)
    elseif parentItemKey == "guild:accountchars" then
        subhashes = HM:GetAccountCharsLevelMap(gdb)
    elseif parentItemKey == "guild:skills" then
        subhashes = HM:GetSkillsLevelMap(gdb)
    elseif parentItemKey == "guild:professions" then
        subhashes = HM:GetProfessionsLevelMap(gdb)
    else
        addon:DebugPrint("Scanner: BroadcastSubhashesToGuild — unknown parent", parentItemKey)
        return
    end

    local sendKey = parentItemKey
    if type(peerBuckets) == "table" then
        local scope
        subhashes, scope = HM:FilterByBuckets(subhashes, peerBuckets)
        sendKey = parentItemKey .. "|" .. scope
        if self:_SentRecently("_lastSubhashBroadcast", sendKey, curRollup) then
            addon:DebugPrint("Scanner: subhash serve coalesced (same buckets):", parentItemKey)
            return
        end
    end

    local payload = {
        charKey   = addon:GetCharacterKey(),
        guildKey  = addon:GetGuildKey(),
        timestamp = GetServerTime(),
        type      = "subhashes",
        parent    = parentItemKey,
        subhashes = subhashes,
    }
    local _ok, sentBytes = self:_BroadcastTracked(payload, "_lastSubhashBroadcast", sendKey, curRollup)
    addon:DebugPrint("Scanner: broadcast subhashes for", parentItemKey)
    if addon.callbacks then
        addon.callbacks:Fire("SYNC_SENT", "guild", tonumber(sentBytes) or 0, "subhashes: " .. parentItemKey)
    end
end

function Scanner:BroadcastPlayerSubhashes(profId)
    local DS = self.DS
    if not DS then return end
    if not addon:GetGuildKey() then return end
    local gdb = addon:GetGuildDb()
    if not gdb then return end
    local players = addon.HashManager:GetProfessionPlayerSubhashes(DS, gdb, profId)
    local nPlayers = 0
    for _ in pairs(players) do nPlayers = nPlayers + 1 end
    if nPlayers == 0 then
        addon:DebugPrint("Scanner: BroadcastPlayerSubhashes — no crafters for prof", profId)
        return false
    end
    local entry   = gdb.hashes and gdb.hashes["crafters:" .. tostring(profId)]
    local sendKey = "players:" .. tostring(profId)
    if self:_SentRecently("_lastSubhashBroadcast", sendKey, entry and entry.hash) then
        return true
    end
    local payload = {
        charKey   = addon:GetCharacterKey(),
        guildKey  = addon:GetGuildKey(),
        timestamp = GetServerTime(),
        type      = PLAYER_LIST_TYPE,
        profId    = profId,
        players   = players,
    }
    local _ok, sentBytes = self:_BroadcastTracked(payload, "_lastSubhashBroadcast", sendKey, entry and entry.hash)
    addon:DebugPrint("Scanner: broadcast", PLAYER_LIST_TYPE, "for prof", profId, "(", nPlayers, "players )")
    if addon.callbacks then
        addon.callbacks:Fire("SYNC_SENT", "guild", tonumber(sentBytes) or 0,
            PLAYER_LIST_TYPE .. ": " .. profId .. self:_ProfSuffix(profId) .. " (" .. nPlayers .. " players)")
    end
    return true
end

function Scanner:ServeCrafters(itemKey)
    local profId = tonumber(itemKey:match("^crafters:(%d+)$"))
    if not (profId and self:BroadcastPlayerSubhashes(profId)) then
        self:BroadcastLeafToGuild(itemKey)
    end
end

function Scanner:RequestOffered(itemKey, sender)
    local DS = self.DS
    addon:DebugPrint("Scanner: RequestOffered itemKey=", itemKey, "sender=", sender)
    if self:PeerIsOffline(sender) then
        addon:DebugPrint("Scanner:   -> skip RequestData -- peer offline:", sender)
        return
    end
    if itemKey == "guild:cooldowns" or itemKey == "guild:accountchars"
       or itemKey == "guild:skills" or itemKey == "guild:professions" then
        local gdb = addon:GetGuildDb()
        DS:RequestData(sender, {
            type   = "subhashes",
            parent = itemKey,
            keys   = gdb and addon.HashManager:GetBuckets(gdb, itemKey) or nil,
        })
    elseif itemKey:sub(1, 9) == "crafters:" then
        DS:RequestData(sender, { type = "leaf-data", keys = { itemKey, perPlayer = 1 } })
    elseif itemKey:sub(1, 11) == "recipemeta:"
        or itemKey:sub(1, 9)  == "cooldown:"
        or itemKey:sub(1, 13) == "accountchars:" then
        DS:RequestData(sender, { type = "leaf-data", keys = { itemKey } })
    else
        addon:DebugPrint("Scanner:   -> unrecognized itemKey shape, no QUERY sent")
    end
end

function Scanner:ServeLeaves(keys)
    local gdb    = addon:GetGuildDb()
    local hashes = (gdb and gdb.hashes) or {}
    local stamps = type(keys.stamps) == "table" and keys.stamps or {}
    for _, itemKey in ipairs(keys) do
        if type(itemKey) == "string" then
            if itemKey:sub(1, 9) == "cooldown:" then
                local mine = hashes[itemKey]
                if ((mine and mine.updatedAt) or 0) > (tonumber(stamps[itemKey]) or -1) then
                    self:BroadcastLeafToGuild(itemKey)
                end
            elseif keys.perPlayer and itemKey:sub(1, 9) == "crafters:" then
                self:ServeCrafters(itemKey)
            else
                self:BroadcastLeafToGuild(itemKey)
            end
        end
    end
end

function Scanner:ServePlayers(profKey, players)
    if type(profKey) ~= "string" or not profKey:match("^crafters:%d+$") then return end
    for _, ck in ipairs(players) do
        if type(ck) == "string" then
            self:BroadcastLeafToGuild(profKey, { [ck] = true })
        end
    end
end

function Scanner:_PullIsHeld(pull, now)
    if not pull then return false end
    return (now - pull.at) < (pull.arrived and PLAYER_PULL_RETRY or PLAYER_PULL_WAIT)
end

function Scanner:_NotePlayersArrived(profId, crafters)
    local pulls = self._playerPulls and self._playerPulls[profId]
    if not pulls or type(crafters) ~= "table" then return end
    for _, ckSet in pairs(crafters) do
        if type(ckSet) == "table" then
            for ck in pairs(ckSet) do
                for _, pull in pairs(pulls[ck] or {}) do pull.arrived = true end
            end
        end
    end
end

function Scanner:ForgetPlayerPulls()
    self._playerPulls = nil
end

function Scanner:ForgetPullsForNewProfessions(charKey, held, current)
    for profId, pulls in pairs(self._playerPulls or {}) do
        if current[profId] and not (held and held[profId]) then pulls[charKey] = nil end
    end
end

function Scanner:BuildLeafPayload(itemKey, players)
    local gdb = addon:GetGuildDb()
    if not gdb then return nil end
    local now = GetServerTime()

    local payload = {
        charKey   = addon:GetCharacterKey(),
        guildKey  = addon:GetGuildKey(),
        timestamp = now,
        leaves    = {},
    }
    local lastScanOut = {}
    local entry = gdb.hashes and gdb.hashes[itemKey] or nil

    if itemKey:sub(1, 9) == "cooldown:" then
        local owner  = itemKey:sub(10)
        local bucket = gdb.cooldowns and gdb.cooldowns[owner]
        if not bucket or not next(bucket) then return nil end
        local cdAbs = {}
        for spellId, expiresAt in pairs(bucket) do
            if type(expiresAt) == "number" then cdAbs[spellId] = expiresAt end
        end
        payload.leaves[itemKey] = {
            data      = cdAbs,
            hash      = entry and entry.hash      or 0,
            hashV2    = entry and entry.hashV2,
            updatedAt = entry and entry.updatedAt or 0,
            abs       = 1,
        }
        local ls = gdb.lastScan and gdb.lastScan[owner]
        if ls and ls.cooldowns then
            lastScanOut[owner] = { cooldowns = ls.cooldowns }
        end

    elseif itemKey:sub(1, 13) == "accountchars:" then
        local owner = itemKey:sub(14)
        local group = gdb.altClaims and gdb.altClaims[owner]
        if not group or #group == 0 then return nil end
        payload.leaves[itemKey] = {
            data      = group,
            hash      = entry and entry.hash      or 0,
            hashV2    = entry and entry.hashV2,
            updatedAt = entry and entry.updatedAt or 0,
        }
        local ls = gdb.lastScan and gdb.lastScan[owner]
        if ls and ls.accountchars then
            lastScanOut[owner] = { accountchars = ls.accountchars }
        end

    elseif itemKey:sub(1, 12) == "professions:" then
        local owner = itemKey:sub(13)
        local snapshot = addon.HashManager:GetProfessionSnapshot(gdb, owner)
        if not next(snapshot) then return nil end
        payload.leaves[itemKey] = {
            data      = snapshot,
            hash      = entry and entry.hash      or 0,
            hashV2    = entry and entry.hashV2,
            updatedAt = entry and entry.updatedAt or 0,
        }
        local ls = gdb.lastScan and gdb.lastScan[owner]
        if ls and ls.professions then
            lastScanOut[owner] = { professions = ls.professions }
        end

    elseif itemKey:sub(1, 7) == "skills:" then
        local owner = itemKey:sub(8)
        local skills = addon.HashManager:GetGatheringSkills(gdb, owner)
        if not next(skills) then return nil end
        payload.leaves[itemKey] = {
            data      = skills,
            hash      = entry and entry.hash      or 0,
            hashV2    = entry and entry.hashV2,
            updatedAt = entry and entry.updatedAt or 0,
        }
        local ls = gdb.lastScan and gdb.lastScan[owner]
        if ls and ls.skills then
            lastScanOut[owner] = { skills = ls.skills }
        end

    elseif itemKey:sub(1, 9) == "crafters:" then
        local profId = tonumber(itemKey:sub(10))
        if not profId or not gdb.recipes or not gdb.recipes[profId] then return nil end
        local crafters = {}
        local hasCrafters = false
        for recipeId, rd in pairs(gdb.recipes[profId]) do
            if rd.crafters and next(rd.crafters) then
                local set = {}
                for ck, v in pairs(rd.crafters) do
                    if v and (not players or players[ck]) then set[ck] = v end
                end
                if next(set) then
                    crafters[recipeId] = set
                    hasCrafters = true
                end
            end
        end
        if not hasCrafters then return nil end
        payload.leaves[itemKey] = {
            data      = crafters,
            hash      = entry and entry.hash      or 0,
            hashV2    = entry and entry.hashV2,
            updatedAt = entry and entry.updatedAt or 0,
        }
        if gdb.skills then
            local skillsOut = {}
            for ck, charSkills in pairs(gdb.skills) do
                local s = charSkills[profId]
                if s and (not players or players[ck]) then
                    skillsOut[ck] = { skillRank = s.skillRank, skillMax = s.skillMax }
                end
            end
            if next(skillsOut) then payload.skills = { [profId] = skillsOut } end
        end
        if gdb.specializations then
            local specsOut = {}
            for ck, charSpecs in pairs(gdb.specializations) do
                local sid = charSpecs[profId]
                if sid and (not players or players[ck]) then specsOut[ck] = sid end
            end
            if next(specsOut) then payload.specializations = { [profId] = specsOut } end
        end
        if gdb.lastScan then
            for _, rd in pairs(gdb.recipes[profId]) do
                for ck in pairs(rd.crafters or {}) do
                    local ls = gdb.lastScan[ck]
                    if ls and ls[profId] and (not players or players[ck]) then
                        if not lastScanOut[ck] then lastScanOut[ck] = {} end
                        lastScanOut[ck][profId] = ls[profId]
                    end
                end
            end
        end

    else
        return nil
    end

    if next(lastScanOut) then payload.lastScan = lastScanOut end
    return payload
end

function Scanner:BuildFullGuildPayload()
    local gdb = addon:GetGuildDb()
    if not gdb then return nil end
    if not addon:GetGuildKey() then return nil end
    if #addon:GetSisterGuilds() == 0 then return nil end

    local myTag = addon:GetCurrentGuildTag()
    local out = {
        charKey   = addon:GetCharacterKey(),
        guildKey  = addon:GetGuildKey(),
        timestamp = GetServerTime(),
        leaves    = {},
    }
    local skillsOut, specsOut, lastScanOut = {}, {}, {}

    for profId, profRecipes in pairs(gdb.recipes or {}) do
        local crafters, ourCks, has = {}, {}, false
        for recipeId, rd in pairs(profRecipes) do
            if rd.crafters then
                local set = {}
                for ck, t in pairs(rd.crafters) do
                    if t == myTag then set[ck] = true; ourCks[ck] = true; has = true end
                end
                if next(set) then crafters[recipeId] = set end
            end
        end
        if has then
            local key   = "crafters:" .. profId
            local entry = gdb.hashes and gdb.hashes[key]
            out.leaves[key] = {
                data      = crafters,
                hash      = entry and entry.hash      or 0,
                updatedAt = entry and entry.updatedAt or 0,
            }
            if gdb.skills then
                local s = {}
                for ck in pairs(ourCks) do
                    local cs = gdb.skills[ck] and gdb.skills[ck][profId]
                    if cs then s[ck] = { skillRank = cs.skillRank, skillMax = cs.skillMax } end
                end
                if next(s) then skillsOut[profId] = s end
            end
            if gdb.specializations then
                local sp = {}
                for ck in pairs(ourCks) do
                    local sid = gdb.specializations[ck] and gdb.specializations[ck][profId]
                    if sid then sp[ck] = sid end
                end
                if next(sp) then specsOut[profId] = sp end
            end
            if gdb.lastScan then
                for ck in pairs(ourCks) do
                    local ls = gdb.lastScan[ck]
                    if ls and ls[profId] then
                        lastScanOut[ck] = lastScanOut[ck] or {}
                        lastScanOut[ck][profId] = ls[profId]
                    end
                end
            end
        end
    end

    if not next(out.leaves) then return nil end
    if next(skillsOut)   then out.skills          = skillsOut   end
    if next(specsOut)    then out.specializations = specsOut    end
    if next(lastScanOut) then out.lastScan        = lastScanOut end
    return out
end

function Scanner:RequestSisterData(peer)
    local DS = self.DS
    if not DS or not DS.RequestData or not peer or peer == "" then return end
    DS:RequestData(peer, {
        type   = "sister-pull",
        parent = addon:GetGuildKey(),
        keys   = addon:GetSisterGuildKeySet(),
    })
    addon:DebugPrint("Scanner: requested sister data from", peer)
end

local altGroupsView = setmetatable({}, { __mode = "k" })
local ALT_GROUPS_MT = {
    __index = function(t, k)
        if k ~= "altGroups" then return nil end
        local v = altGroupsView[t]
        if not v then v = {}; altGroupsView[t] = v end
        return v
    end,
    __newindex = function(t, k, v)
        if k == "altGroups" then altGroupsView[t] = v else rawset(t, k, v) end
    end,
}

function Scanner:DetachAltGroupsFromSV(gdb)
    if type(gdb) ~= "table" then return false end
    local mt = getmetatable(gdb)
    if mt == ALT_GROUPS_MT then return true end
    if mt ~= nil then return false end
    local persisted = rawget(gdb, "altGroups")
    rawset(gdb, "altGroups", nil)
    setmetatable(gdb, ALT_GROUPS_MT)
    if type(persisted) == "table" then altGroupsView[gdb] = persisted end
    return true
end

function Scanner:RebuildAltGroups(gdb)
    self:DetachAltGroupsFromSV(gdb)
    local view = {}
    for _, group in pairs(gdb.altClaims or {}) do
        if type(group) == "table" then
            for _, member in ipairs(group) do
                view[member] = group
            end
        end
    end
    gdb.altGroups = view
end

function Scanner:MergeCraftersIntoGdb(gdb, profId, crafters, senderKey, senderClaimsOwnScan, originTag)
    if type(crafters) ~= "table" then return false end
    if not gdb.recipes[profId] then gdb.recipes[profId] = {} end
    local profRecipes = gdb.recipes[profId]

    local changed = false

    local localProfDB = addon.recipeDB and addon.recipeDB[profId]

    local tag = originTag or addon:GetCurrentGuildTag()

    local allowedTags = addon:GetAllowedGuildTagSet()

    if senderClaimsOwnScan and senderKey then
        for _, rd in pairs(profRecipes) do
            if rd.crafters and rd.crafters[senderKey] ~= nil then
                rd.crafters[senderKey] = nil
                changed = true
            end
        end
    end

    for recipeId, ckSet in pairs(crafters) do
        if type(ckSet) == "table" then
            local effectiveId = addon:CanonicalRecipeId(profId, recipeId)
            if not localProfDB or localProfDB[effectiveId] then
                local existing = profRecipes[effectiveId]
                if not existing then
                    existing = { crafters = {} }
                    profRecipes[effectiveId] = existing
                end
                if not existing.crafters then existing.crafters = {} end
                for ck, v in pairs(ckSet) do
                    if v and type(ck) == "string" then
                        local effTag
                        if type(v) == "string" then
                            effTag = v
                        else
                            local cur = existing.crafters[ck]
                            if cur and cur ~= addon.PersonalTag and cur ~= tag then
                                effTag = cur
                            else
                                effTag = tag
                            end
                        end
                        local ckSnap   = gdb.skills and gdb.skills[ck]
                        local ckHasSnap = gdb.lastScan and gdb.lastScan[ck]
                                          and gdb.lastScan[ck].professions
                        local ckDropped = ckHasSnap and not (ckSnap and ckSnap[profId])
                        if not ckDropped and allowedTags[effTag]
                           and existing.crafters[ck] ~= effTag then
                            existing.crafters[ck] = effTag
                            changed = true
                        end
                    end
                end
            end
        end
    end
    return changed
end

function Scanner:OnGuildDataReceived(sender, data, bytes)
    addon:DebugPrint("Scanner: OnGuildDataReceived ENTRY sender=", sender, "bytes=", bytes or 0)
    if not data or type(data) ~= "table" then
        addon:DebugPrint("Scanner: BAIL — malformed data from", sender)
        return
    end

    local senderKey = data.charKey
    if not senderKey or type(senderKey) ~= "string" then
        addon:DebugPrint("Scanner: BAIL — no charKey in payload from", sender)
        return
    end

    local DS         = self.DS
    local GuildRoster = self.GuildRoster
    if GuildRoster then
        senderKey = GuildRoster:NormalizeName(senderKey) or senderKey
    end

    if senderKey == addon:GetCharacterKey() then
        addon:DebugPrint("Scanner: BAIL — own echo from", sender, "(senderKey=", senderKey, ")")
        return
    end

    if not addon:GetGuildKey() then
        addon:DebugPrint("Scanner: BAIL — no guild key (not in a guild?) sender=", sender)
        return
    end
    local gdb = addon:GetGuildDb()
    if not gdb then
        addon:DebugPrint("Scanner: BAIL — no gdb sender=", sender)
        return
    end

    if data.guildKey and data.guildKey ~= addon:GetGuildKey()
       and not addon:IsSisterGuildKey(data.guildKey) then
        addon:DebugPrint("Scanner: BAIL — cross-guild data from unlisted guild",
            data.guildKey, "sender=", sender)
        return
    end

    local now = GetServerTime()

    local senderTag = data.guildKey and addon:GuildTagFromKey(data.guildKey) or nil

    local function hashesDiffer(mine, theirs)
        if mine.hashV2 ~= nil and theirs.hashV2 ~= nil then
            return mine.hashV2 ~= theirs.hashV2
        end
        return mine.hash ~= theirs.hash
    end

    if data.type == "subhashes" and type(data.subhashes) == "table" then
        local localHashes = gdb.hashes or {}
        local toRequest = {}
        local stamps    = nil
        for itemKey, peerEntry in pairs(data.subhashes) do
            if type(itemKey) == "string" and type(peerEntry) == "table" and peerEntry.hash then
                local mine    = localHashes[itemKey]
                local differs = not mine or hashesDiffer(mine, peerEntry)
                if itemKey:match("^%a+:(.+)$") == addon:GetCharacterKey() then
                    differs = false
                end
                if differs and itemKey:sub(1, 9) == "cooldown:" then
                    local cdOwner  = itemKey:sub(10)
                    local haveData = gdb.cooldowns and gdb.cooldowns[cdOwner]
                                     and next(gdb.cooldowns[cdOwner]) ~= nil
                    local peerTs   = tonumber(peerEntry.updatedAt) or 0
                    if haveData and mine and mine.abs and peerTs <= (mine.updatedAt or 0) then
                        differs = false
                    end
                    if differs then
                        stamps = stamps or {}
                        stamps[itemKey] = (haveData and mine and mine.abs and mine.updatedAt) or -1
                    end
                end
                if differs and itemKey:sub(1, 12) == "professions:" then
                    local peerTs = tonumber(peerEntry.updatedAt) or 0
                    if peerTs <= 0 or (mine and peerTs <= (mine.updatedAt or 0)) then
                        differs = false
                    end
                end
                if differs and itemKey:sub(1, 13) == "accountchars:" then
                    local peerTs = tonumber(peerEntry.updatedAt) or 0
                    if mine and peerTs <= (mine.updatedAt or 0) then
                        differs = false
                    end
                end
                if differs and itemKey:sub(1, 7) == "skills:" then
                    local sOwner = itemKey:sub(8)
                    if gdb.lastScan[sOwner] and gdb.lastScan[sOwner].professions then
                        differs = false
                    end
                end
                if differs then
                    toRequest[#toRequest + 1] = itemKey
                end
            end
        end
        if #toRequest > 0 and DS and DS.RequestData then
            if Scanner:PeerIsOffline(sender) then
                addon:DebugPrint("Scanner:   -> skip leaf-data RequestData -- peer offline:", sender)
            else
                toRequest.stamps = stamps
                DS:RequestData(sender, { type = "leaf-data", keys = toRequest })
            end
        end
        if DS and DS.p2p and data.parent then
            DS.p2p:OnItemCompleted(data.parent, sender)
        end
        if addon.callbacks then
            addon.callbacks:Fire("SYNC_RECV", sender, bytes or 0,
                "subhashes: " .. tostring(data.parent) .. " (" .. #toRequest .. " differ)")
        end
        addon:DebugPrint("Scanner: received", #toRequest, "differing subhashes for",
            data.parent, "from", sender)
        return
    end

    if data.type == PLAYER_LIST_TYPE and tonumber(data.profId) and type(data.players) == "table" then
        local profId = tonumber(data.profId)
        local mine   = addon.HashManager:GetProfessionPlayerSubhashes(DS, gdb, profId)
        local diffs  = {}
        self._playerPulls = self._playerPulls or {}
        local pulls = self._playerPulls[profId] or {}
        self._playerPulls[profId] = pulls
        for ck, peerEntry in pairs(data.players) do
            if type(ck) == "string" and type(peerEntry) == "table" and peerEntry.h then
                local localHash = mine[ck] and mine[ck].h
                if localHash ~= peerEntry.h then
                    local pair  = tostring(localHash) .. "|" .. tostring(peerEntry.h)
                    local tried = pulls[ck] and pulls[ck][pair]
                    if not self:_PullIsHeld(tried, now) then
                        diffs[#diffs + 1] = { ck = ck, ts = tonumber(peerEntry.ts) or 0, pair = pair }
                    end
                end
            end
        end
        table.sort(diffs, function(a, b) return a.ts > b.ts end)
        local players = {}
        for _, d in ipairs(diffs) do players[#players + 1] = d.ck end
        if #players > 0 and DS and DS.RequestData then
            if Scanner:PeerIsOffline(sender) then
                addon:DebugPrint("Scanner:   -> skip player-leaf RequestData -- peer offline:", sender)
            else
                for _, d in ipairs(diffs) do
                    pulls[d.ck] = pulls[d.ck] or {}
                    pulls[d.ck][d.pair] = { at = now }
                end
                DS:RequestData(sender, {
                    type   = "player-leaf",
                    parent = "crafters:" .. tostring(profId),
                    keys   = players,
                })
            end
        end
        if DS and DS.p2p then
            DS.p2p:OnItemCompleted("crafters:" .. tostring(profId), sender)
        end
        if addon.callbacks then
            addon.callbacks:Fire("SYNC_RECV", sender, bytes or 0,
                PLAYER_LIST_TYPE .. ": " .. profId .. self:_ProfSuffix(profId) .. " (" .. #players .. " differ)")
        end
        addon:DebugPrint("Scanner: received", PLAYER_LIST_TYPE, "for prof", profId, "--",
            #players, "differing players from", sender)
        return
    end

    if type(data.leaves) ~= "table" then
        addon:DebugPrint("Scanner: payload from", sender, "has neither subhashes nor leaves")
        return
    end

    local mergeT0 = addon.Perf.now()

    if type(data.lastScan) == "table" then
        for ck, scopes in pairs(data.lastScan) do
            if type(ck) == "string" and type(scopes) == "table" then
                if not gdb.lastScan[ck] then gdb.lastScan[ck] = {} end
                for scope, ts in pairs(scopes) do
                    if type(ts) == "number" then
                        local existing = gdb.lastScan[ck][scope] or 0
                        if ts > existing then gdb.lastScan[ck][scope] = ts end
                    end
                end
            end
        end
    end

    local touchedAltGroups = false
    local touchedProfessions = {}
    local changedCooldowns = false
    local changedCrafters  = false
    local changedAlts      = false
    local changedSkills    = false
    local reconcileOwners  = nil
    local changedChars     = {}
    local ownKey = addon:GetCharacterKey()

    for itemKey, leafEntry in pairs(data.leaves) do
        if type(itemKey) == "string" and type(leafEntry) == "table" then
            local leafData = leafEntry.data
            if data.guildKey == addon:GetGuildKey() and itemKey:sub(1, 9) ~= "crafters:" then
                self:_NoteGuildSend("_lastLeafBroadcast", itemKey, leafEntry.hash, bytes)
            end

            if itemKey:sub(1, 9) == "cooldown:" then
                local owner = itemKey:sub(10)
                if leafEntry.abs and type(leafData) == "table" then
                    if owner ~= ownKey then
                        local token       = leafEntry.hash
                        local deliveredTs = tonumber(leafEntry.updatedAt) or 0
                        local storedHash  = gdb.hashes and gdb.hashes["cooldown:" .. owner]
                        local adopt = false
                        local held  = gdb.cooldowns[owner]
                        if not storedHash or not (held and next(held)) then
                            adopt = true
                        elseif not storedHash.abs then
                            adopt = true
                        elseif hashesDiffer(storedHash, leafEntry)
                               and deliveredTs > (storedHash.updatedAt or 0) then
                            adopt = true
                        end
                        if adopt then
                            local newBucket = {}
                            for spellId, expiresAt in pairs(leafData) do
                                if type(expiresAt) == "number"
                                   and expiresAt > 0 and expiresAt < now + 2592000 then
                                    newBucket[spellId] = expiresAt
                                end
                            end
                            if next(newBucket) then
                                gdb.cooldowns[owner] = newBucket
                                if DS then
                                    addon.HashManager:StoreDeliveredCooldownLeaf(
                                        DS, gdb, owner, token, deliveredTs, true,
                                        leafEntry.hashV2)
                                end
                                changedCooldowns = true
                            end
                        end
                    end
                elseif owner ~= ownKey then
                    addon:DebugPrint("Scanner: ignored non-abs cooldown leaf", itemKey, "from", sender)
                end
                if DS and DS.p2p then DS.p2p:OnItemCompleted(itemKey, sender) end

            elseif itemKey:sub(1, 13) == "accountchars:" then
                local owner = itemKey:sub(14)
                if owner ~= ownKey and type(leafData) == "table" then
                    local token       = leafEntry.hash or 0
                    local deliveredTs = tonumber(leafEntry.updatedAt) or 0
                    local storedHash  = gdb.hashes and gdb.hashes["accountchars:" .. owner]
                    local adopt = false
                    if not storedHash then
                        adopt = true
                    elseif hashesDiffer(storedHash, { hash = token, hashV2 = leafEntry.hashV2 })
                           and deliveredTs > (storedHash.updatedAt or 0) then
                        adopt = true
                    end
                    if adopt then
                        if not gdb.altClaims then gdb.altClaims = {} end
                        local arr = {}
                        for _, ck in ipairs(leafData) do
                            if type(ck) == "string" then arr[#arr + 1] = ck end
                        end
                        table.sort(arr)
                        local prev = gdb.altClaims[owner]
                        local same = prev and #prev == #arr
                        if same then
                            for i = 1, #arr do
                                if prev[i] ~= arr[i] then same = false; break end
                            end
                        end
                        gdb.altClaims[owner] = arr
                        if DS then
                            addon.HashManager:StoreDeliveredAccountCharsLeaf(
                                DS, gdb, owner, token, deliveredTs, leafEntry.hashV2)
                        end
                        if not same then changedAlts = true end
                        touchedAltGroups = true
                    end
                end
                if DS and DS.p2p then DS.p2p:OnItemCompleted(itemKey, sender) end

            elseif itemKey:sub(1, 12) == "professions:" then
                local owner = itemKey:sub(13)
                if owner ~= ownKey and type(leafData) == "table" then
                    local deliveredTs = tonumber(leafEntry.updatedAt) or 0
                    local storedHash  = gdb.hashes and gdb.hashes["professions:" .. owner]
                    local adopt = false
                    if deliveredTs <= 0 then
                        adopt = false
                    elseif not storedHash then
                        adopt = true
                    elseif hashesDiffer(storedHash, leafEntry)
                           and deliveredTs > (storedHash.updatedAt or 0) then
                        adopt = true
                    end
                    if adopt then
                        local newset = {}
                        for profIdStr, rec in pairs(leafData) do
                            local profId = tonumber(profIdStr)
                            if profId and type(rec) == "table" then
                                newset[profId] = {
                                    skillRank = tonumber(rec.r) or 0,
                                    skillMax  = tonumber(rec.m) or 0,
                                    lines     = Scanner:DecodeSkillLines(rec.l),
                                }
                            end
                        end
                        self:ForgetPullsForNewProfessions(owner, gdb.skills[owner], newset)
                        gdb.skills[owner] = newset
                        local t = leafData.t
                        if type(t) == "table" then
                            if not gdb.talents then gdb.talents = {} end
                            local g = tonumber(t.g)
                            if g ~= 1 and g ~= 2 then g = nil end
                            local spec = {
                                a  = type(t.a) == "string" and t.a or nil,
                                ai = tonumber(t.ai),
                                o  = type(t.o) == "string" and t.o or nil,
                                oi = tonumber(t.oi),
                                g  = g,
                            }
                            local held = gdb.talents[owner]
                            if not spec.g and type(held) == "table" and held.g
                               and held.a == spec.a and held.o == spec.o then
                                spec.g = held.g
                            end
                            gdb.talents[owner] = spec
                        end
                        changedChars[owner] = true
                        if not gdb.lastScan[owner] then gdb.lastScan[owner] = {} end
                        gdb.lastScan[owner].professions = deliveredTs
                        changedSkills = true
                        reconcileOwners = reconcileOwners or {}
                        reconcileOwners[owner] = true
                        if DS then
                            addon.HashManager:StoreDeliveredProfessionsLeaf(
                                DS, gdb, owner, leafEntry.hash, deliveredTs, leafEntry.hashV2)
                        end
                    end
                end
                if DS and DS.p2p then DS.p2p:OnItemCompleted(itemKey, sender) end

            elseif itemKey:sub(1, 7) == "skills:" then
                local owner = itemKey:sub(8)
                local haveSnapshot = gdb.lastScan[owner]
                                     and gdb.lastScan[owner].professions
                if not haveSnapshot and type(leafData) == "table" then
                    if not gdb.skills[owner] then gdb.skills[owner] = {} end
                    for profIdStr, rec in pairs(leafData) do
                        local profId = tonumber(profIdStr)
                        if profId and type(rec) == "table" then
                            local incomingRank = tonumber(rec.r) or 0
                            local incomingMax  = tonumber(rec.m) or 0
                            local existing = gdb.skills[owner][profId]
                            if not existing or incomingRank > (existing.skillRank or 0) then
                                gdb.skills[owner][profId] = {
                                    skillRank = incomingRank,
                                    skillMax  = incomingMax,
                                    lines     = existing and existing.lines or nil,
                                }
                                changedSkills = true
                                changedChars[owner] = true
                            end
                        end
                    end
                    if DS then addon.HashManager:InvalidateCharSkills(DS, gdb, owner) end
                end
                if DS and DS.p2p then DS.p2p:OnItemCompleted(itemKey, sender) end

            elseif itemKey:sub(1, 9) == "crafters:" then
                local profId = tonumber(itemKey:sub(10))
                if profId then
                    local senderClaimsOwnScan =
                        type(data.skills) == "table"
                        and type(data.skills[profId]) == "table"
                        and data.skills[profId][senderKey] ~= nil
                    if self:MergeCraftersIntoGdb(gdb, profId, leafData,
                        senderKey, senderClaimsOwnScan, senderTag) then
                        changedCrafters = true
                    end
                    self:_NotePlayersArrived(profId, leafData)
                    if type(data.skills) == "table"
                       and type(data.skills[profId]) == "table" then
                        for ck, sk in pairs(data.skills[profId]) do
                            if type(sk) == "table" and type(ck) == "string" then
                                if not gdb.skills[ck] then gdb.skills[ck] = {} end
                                local existing = gdb.skills[ck][profId]
                                local incomingRank = tonumber(sk.skillRank) or 0
                                local incomingMax  = tonumber(sk.skillMax) or incomingRank
                                if existing then
                                    if incomingRank > (existing.skillRank or 0) then
                                        gdb.skills[ck][profId] = {
                                            skillRank = incomingRank,
                                            skillMax  = incomingMax,
                                            lines     = existing.lines,
                                        }
                                        changedCrafters = true
                                        changedChars[ck] = true
                                    end
                                elseif not (gdb.lastScan[ck] and gdb.lastScan[ck].professions) then
                                    gdb.skills[ck][profId] = {
                                        skillRank = incomingRank,
                                        skillMax  = incomingMax,
                                    }
                                    changedCrafters = true
                                    changedChars[ck] = true
                                end
                            end
                        end
                    end
                    if type(data.specializations) == "table"
                       and type(data.specializations[profId]) == "table" then
                        if not gdb.specializations then gdb.specializations = {} end
                        for ck, sid in pairs(data.specializations[profId]) do
                            if type(ck) == "string" and type(sid) == "number" then
                                if not gdb.specializations[ck] then gdb.specializations[ck] = {} end
                                if gdb.specializations[ck][profId] ~= sid then
                                    gdb.specializations[ck][profId] = sid
                                    changedCrafters = true
                                end
                            end
                        end
                    end
                    touchedProfessions[profId] = true
                end
                if DS and DS.p2p and not data.scoped then DS.p2p:OnItemCompleted(itemKey, sender) end
            end
        end
    end

    if touchedAltGroups then self:RebuildAltGroups(gdb) end

    if reconcileOwners then
        for owner in pairs(reconcileOwners) do
            if self:ReconcileCraftersAgainstSkills(gdb, owner) then
                changedCrafters = true
            end
        end
    end

    if DS and next(touchedProfessions) then
        addon.HashManager:QueueProfessions(DS, gdb, touchedProfessions)
    end

    if type(data.timestamp) == "number" then
        gdb.syncTimes[senderKey] = data.timestamp
    end

    addon:DebugPrint("Scanner: merged leaves from", sender, "(", bytes or 0, "bytes)")

    if addon.callbacks then
        local leafKeys = {}
        for k in pairs(data.leaves) do
            if type(k) == "string" then
                leafKeys[#leafKeys + 1] = k .. self:_ProfSuffix(tonumber(k:match("^crafters:(%d+)")))
            end
        end
        table.sort(leafKeys)
        local changed = changedCooldowns or changedCrafters or changedAlts or changedSkills
        addon.callbacks:Fire("SYNC_RECV", sender, bytes or 0,
            (changed and "" or "[no-op] ") ..
            "leaves: " .. table.concat(leafKeys, ", "))
        if changed then
            local scopes = {}
            if changedCooldowns then scopes.cooldowns = true end
            if changedCrafters  then scopes.recipes   = true end
            if changedAlts      then scopes.altgroups = true end
            if changedSkills    then scopes.skills    = true end
            addon.callbacks:Fire("GUILD_DATA_UPDATED", senderKey, scopes)
        end
    end
    if addon.API then
        for ck in pairs(changedChars) do addon.API:_FireCharacterChanged(ck) end
    end

    local leafN = 0
    for _ in pairs(data.leaves) do leafN = leafN + 1 end
    addon.Perf.markIfSlow("Sync merge from " .. tostring(sender), addon.Perf.now() - mergeT0,
        ("%d leaves, %d bytes"):format(leafN, bytes or 0))
end
