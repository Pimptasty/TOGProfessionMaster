local _, addon = ...
local Ace = addon.lib
local L   = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local CA = {}
addon.CooldownAlerts = CA

CA._lastFiredAt = {}

local CHECK_INTERVAL = 30

function CA:GetKey(row)
    if not row or not row.charKey then return nil end
    if row.isTransmuteGroup then
        return row.charKey .. ":transmute"
    elseif row.isGroup and row.group and row.group.groupKey then
        return row.charKey .. ":group:" .. row.group.groupKey
    elseif row.spellId then
        return row.charKey .. ":spell:" .. row.spellId
    end
    return nil
end

function CA:BuildMetadata(row)
    if not row or not row.charKey then return nil end
    local meta = {
        charKey = row.charKey,
        label   = row.cdName or "",
    }
    if row.isTransmuteGroup then
        meta.groupKind = "transmute"
    elseif row.isGroup and row.group and row.group.groupKey then
        meta.groupKind = "group:" .. row.group.groupKey
    else
        meta.spellId = row.spellId
    end
    return meta
end

function CA:IsArmed(row)
    local key = self:GetKey(row)
    if not key then return false end
    return Ace.db.char.cooldownAlerts[key] ~= nil
end

local function GetEffectiveExpiry(meta)
    local gdb = addon:GetGuildDb()
    if not gdb or not gdb.cooldowns then return nil end
    local charCds = gdb.cooldowns[meta.charKey]
    if not charCds then return nil end

    local data = addon:GetCooldownData()
    if meta.groupKind == "transmute" then
        if not (data and data.transmutes) then return nil end
        local latest
        for spellId in pairs(data.transmutes) do
            local expiry = charCds[spellId]
            if expiry and (not latest or expiry > latest) then
                latest = expiry
            end
        end
        return latest
    elseif type(meta.groupKind) == "string" and meta.groupKind:sub(1, 6) == "group:" then
        if not (data and data.groupBySpell) then return nil end
        local targetGroupKey = meta.groupKind:sub(7)
        local latest
        for spellId, expiry in pairs(charCds) do
            local group = data.groupBySpell[spellId]
            if group and group.groupKey == targetGroupKey then
                if not latest or expiry > latest then latest = expiry end
            end
        end
        return latest
    else
        return charCds[meta.spellId]
    end
end

function CA:IsInProtectedZone()
    return IsInInstance and IsInInstance() or false
end

local function FireAlert(meta)
    if not meta then return end
    local shortName = meta.charKey:match("^(.-)%-") or meta.charKey
    local label     = meta.label and meta.label ~= "" and meta.label or L["Transmute"] or "Cooldown"
    addon:Print(string.format(L["AlertCooldownReady"], shortName, label))

    PlaySound(5274)
end

function CA:Check()
    local armed = Ace.db.char.cooldownAlerts
    if not armed or not next(armed) then return end

    for key, meta in pairs(armed) do
        if type(meta) ~= "table" or not meta.charKey
           or not addon:IsMyCharacter(meta.charKey) then
            armed[key] = nil
            self._lastFiredAt[key] = nil
        end
    end

    if not next(armed) then return end

    local suppress = Ace.db.profile.cooldownAlertSuppressProtected
                 and self:IsInProtectedZone()
    local reminderMin = tonumber(Ace.db.profile.cooldownAlertReminderMinutes) or 0
    local reminderSec = reminderMin > 0 and reminderMin * 60 or 0
    local now = GetServerTime()

    for key, meta in pairs(armed) do
        local expiry = GetEffectiveExpiry(meta)
        if expiry then
            if expiry <= now then
                local lastAt = self._lastFiredAt[key]
                local due    = (lastAt == nil)
                            or (reminderSec > 0 and (now - lastAt) >= reminderSec)
                if due and not suppress then
                    FireAlert(meta)
                    self._lastFiredAt[key] = now
                end
            else
                self._lastFiredAt[key] = nil
            end
        end
    end
end

function CA:Toggle(row)
    local key = self:GetKey(row)
    if not key then return false end
    if not addon:IsMyCharacter(row.charKey) then return false end

    local store = Ace.db.char.cooldownAlerts
    if store[key] then
        store[key] = nil
        self._lastFiredAt[key] = nil
        return false
    end

    local meta = self:BuildMetadata(row)
    store[key] = meta
    local suppress = Ace.db.profile.cooldownAlertSuppressProtected
                 and self:IsInProtectedZone()
    local expiry   = GetEffectiveExpiry(meta)
    local now      = GetServerTime()
    if expiry and expiry <= now and not suppress then
        FireAlert(meta)
        self._lastFiredAt[key] = now
    end
    return true
end

Ace:RegisterEvent("PLAYER_LOGIN", function()
    local armed = Ace.db.char.cooldownAlerts
    if not armed then return end
    local now = GetServerTime()
    for key, meta in pairs(armed) do
        if type(meta) == "table" then
            local expiry = GetEffectiveExpiry(meta)
            if expiry and expiry <= now then
                CA._lastFiredAt[key] = now
            end
        end
    end
end)

function CA:Start()
    if self._timerStarted then return end
    self._timerStarted = true
    Ace:ScheduleRepeatingTimer(function() CA:Check() end, CHECK_INTERVAL)
end

Ace:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    CA:Start()
end)
