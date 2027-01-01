local _, addon = ...

local External = {}
addon.External = External

function External:GetUGRHelper()
    local u = rawget(_G, "UGRHelper")
    local api = type(u) == "table" and u.API
    if type(api) ~= "table" or type(api.VERSION) ~= "number" or api.VERSION < 1 then return nil end
    if type(api.GetCharacters) ~= "function" or type(api.GetProfessions) ~= "function"
       or type(api.GetCharacter) ~= "function" then
        return nil
    end
    return api
end

local function heldProfessions(api, charKey)
    local held
    for _, prof in ipairs(api.GetProfessions(charKey) or {}) do
        if type(prof) == "table" and type(prof.profId) == "number" and type(prof.skillRank) == "number" then
            held = held or {}
            held[prof.profId] = prof
        end
    end
    return held
end

local function writeMember(gdb, charKey, held, fetchedAt)
    local Scanner = addon.Scanner
    local touched = {}
    local prev = gdb.skills[charKey] or {}
    local snapshot = {}
    for profId, prof in pairs(held) do
        snapshot[profId] = { skillRank = prof.skillRank, skillMax = prof.skillMax or prof.skillRank,
                             lines = prev[profId] and prev[profId].lines or nil }
    end
    for profId in pairs(prev) do
        if not snapshot[profId] then touched[profId] = true end
    end
    gdb.skills[charKey] = snapshot
    local ls = gdb.lastScan[charKey] or {}
    gdb.lastScan[charKey] = ls
    ls.professions, ls.skills = fetchedAt, fetchedAt

    for profId, prof in pairs(held) do
        local profDB = addon.recipeDB and addon.recipeDB[profId]
        if profDB and type(prof.spells) == "table" then
            local set, any = {}, false
            for _, spellId in ipairs(prof.spells) do
                if type(spellId) == "number" and profDB[spellId] then
                    set[spellId] = true
                    any = true
                end
            end
            if any then
                Scanner:MergeRecipesIntoGdb(gdb, charKey, profId, prof.skillRank, prof.skillMax, set)
                ls[profId] = fetchedAt
                touched[profId] = true
            end
        end
    end
    Scanner:ReconcileCraftersAgainstSkills(gdb, charKey)
    return touched
end

function External:Import()
    local api = self:GetUGRHelper()
    if not api or not addon:GetGuildKey() then return 0 end
    local gdb = addon:GetGuildDb()
    if not gdb then return 0 end
    gdb.lastScan = gdb.lastScan or {}
    gdb.skills = gdb.skills or {}
    gdb.recipes = gdb.recipes or {}
    local Scanner = addon.Scanner
    local me = addon:GetCharacterKey()
    local written, touched, members = 0, {}, {}

    for _, charKey in ipairs(api.GetCharacters() or {}) do
        local info = type(charKey) == "string" and charKey ~= me and api.GetCharacter(charKey)
        local fetchedAt = type(info) == "table" and info.updated_at
        local ls = type(fetchedAt) == "number" and gdb.lastScan[charKey]
        local held = type(fetchedAt) == "number" and fetchedAt > (ls and ls.professions or 0)
                     and heldProfessions(api, charKey)
        if held then
            for profId in pairs(writeMember(gdb, charKey, held, fetchedAt)) do touched[profId] = true end
            members[#members + 1] = charKey
            written = written + 1
        end
    end

    if written > 0 then
        addon:DebugPrint("External: wrote", written, "member(s) from UGRHelper")
        local DS = Scanner.DS
        if DS then
            addon.HashManager:InvalidateMembersSkills(DS, gdb, members)
            addon.HashManager:QueueProfessions(DS, gdb, touched, function() Scanner:ScheduleBroadcast() end)
        end
        if addon.BrowserTab and addon.BrowserTab.InvalidateCache then addon.BrowserTab:InvalidateCache() end
        if addon.callbacks then addon.callbacks:Fire("GUILD_DATA_UPDATED", nil, { recipes = true }) end
    end
    return written
end
