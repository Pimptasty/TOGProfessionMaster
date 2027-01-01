local _, addon = ...
local L = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local LegacyImport = {}
addon.LegacyImport = LegacyImport

LegacyImport.LEGACY_FOLDER = "TOGProfessionMaster"
LegacyImport.IMPORTED_MARK = "importedIntoUltimateProfessionMaster"
LegacyImport.PAIRS = {
    { old = "TOGPM_Settings", new = "UPM_Settings" },
    { old = "TOGPM_GuildDB",  new = "UPM_GuildDB" },
}

local function copyTable(source, seen)
    if type(source) ~= "table" then return source end
    seen = seen or {}
    if seen[source] then return seen[source] end
    local copy = {}
    seen[source] = copy
    for k, v in pairs(source) do
        copy[copyTable(k, seen)] = copyTable(v, seen)
    end
    return copy
end
LegacyImport.CopyTable = copyTable

local function isList(t)
    local n = #t
    if n == 0 then return false end
    local count = 0
    for _ in pairs(t) do count = count + 1 end
    return count == n
end

local function mergeMissing(dest, source)
    for k, v in pairs(source) do
        local mine = dest[k]
        if mine == nil then
            dest[k] = copyTable(v)
        elseif type(mine) == "table" and type(v) == "table" then
            if isList(mine) or isList(v) then
                if #v > #mine then dest[k] = copyTable(v) end
            else
                mergeMissing(mine, v)
            end
        end
    end
    return dest
end
LegacyImport.MergeMissing = mergeMissing

local function loadLegacyFolder()
    local addons = _G.C_AddOns
    local isLoaded = (addons and addons.IsAddOnLoaded) or _G.IsAddOnLoaded
    if isLoaded and isLoaded(LegacyImport.LEGACY_FOLDER) then return true end
    local load = (addons and addons.LoadAddOn) or _G.LoadAddOn
    if not load then return false, "MISSING" end
    local ok, reason = load(LegacyImport.LEGACY_FOLDER)
    return ok and true or false, reason
end

local function anyOldTable()
    for _, pair in ipairs(LegacyImport.PAIRS) do
        if type(_G[pair.old]) == "table" then return true end
    end
    return false
end

local function importPair(pair, stamp)
    local old = _G[pair.old]
    if type(old) ~= "table" then return "none" end
    if old[LegacyImport.IMPORTED_MARK] then return "kept" end
    old[LegacyImport.IMPORTED_MARK] = stamp
    local current = _G[pair.new]
    if type(current) == "table" then
        mergeMissing(current, old)
        current[LegacyImport.IMPORTED_MARK] = stamp
    else
        _G[pair.new] = copyTable(old)
    end
    return "imported"
end

---@return string outcome "imported" (copied this login), "kept" (copied on an earlier login) or "none" (no old data)
---@return string? reason why the old folder could not be loaded, when it could not
function LegacyImport.Run()
    local loaded, reason = true, nil
    if not anyOldTable() then
        loaded, reason = loadLegacyFolder()
    end
    if not anyOldTable() then
        return "none", (not loaded) and reason or nil
    end
    local stamp = time()
    local outcome = "kept"
    for _, pair in ipairs(LegacyImport.PAIRS) do
        local result = importPair(pair, stamp)
        if result == "imported" then outcome = "imported" end
    end
    return outcome
end

---@param outcome string?
---@param reason string?
---@return string? message what to tell the player, or nil when there is nothing to say
function LegacyImport.Message(outcome, reason)
    if outcome == "imported" then
        return L["LegacyImported"]
    end
    if outcome == "none" and reason and reason ~= "MISSING" then
        return L["LegacyLoadFailed"]:format(tostring(reason))
    end
    return nil
end
