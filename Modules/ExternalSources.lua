-- Ultimate Profession Master -- external recipe data sources.
--
-- Pulls guild members' known recipes from another addon that already holds
-- them, so a member who never ran UPM still shows as a crafter. The first
-- source is Ultimate Guild Roster Helper (UGRHelper.API, VERSION >= 1), which
-- serves what its desktop App downloaded from Blizzard's armory (WoW Forever).
-- Asked for by the operator on inbox thread 99b717fa (2026-12-01): "it should
-- build in the framework to be able to pull it in as a data source".
--
-- Imported data is ordinary guild data and rides the NORMAL sync. The operator,
-- 2026-12-01: "in a guild, there may only be ONE person that imports the data.
-- we need to be able to share it with everyone in the guild using UPM. so i
-- need you to just add that data to the normal sync we already have". So a
-- member is written exactly as their own client's scans would write them (see
-- writeMember): their full profession list becomes their authoritative
-- profession snapshot, each profession's recipes go through
-- Scanner:MergeRecipesIntoGdb, and the crafters, skills and professions
-- hashes are minted and a broadcast scheduled. Every guildmate running UPM then
-- receives it through the normal sync; nobody else needs the source or a new
-- UPM version.
--
-- A changed profession is detected on import (the operator: "when someone's
-- tradeskills change, they can only ever have 2. we should be able to detect
-- this on the import"): a profession missing from the armory's list is dropped
-- from the snapshot and its recipes are pruned, here and -- through the
-- professions:<member> leaf -- on every guildmate.
--
-- What decides whether a member is written:
--   * Never the logged-in character.
--   * Only when the source's fetch time is newer than the profession snapshot
--     held for them (lastScan[member].professions), whoever wrote it -- their
--     own UPM or an earlier import. Newest wins, so the same data is not
--     rewritten every login, a guildmate who received it and also has the
--     source does not write it again, and a member's own newer UPM scan stands.
--   * A member the source does not list, lists without a fetch time, or lists
--     with no professions, is not touched; absence means no data.
--
-- Recipe ids: UPM reads ONLY each profession row's `spells` array -- spell ids,
-- the same key addon.recipeDB uses, written by the UGRH App. No translation
-- happens here (operator, 2026-12-01: "ask UGRH app if it can get those IDs,
-- and if so, that's the ideal solution. then there is no translation
-- involved."). The row's `recipes` array holds the armory's own recipe ids,
-- which are not spell ids (UGRH DATA_CONTRACT.md:99-100), and is ignored. A
-- row without `spells`, or none this client's recipe DB knows, writes nothing
-- (an empty set would strip the member's recipes). The App writes `spells`
-- from app 0.1.3 (thread 99b717fa, reply 66c0a25e); `spells` may be shorter
-- than `recipes` and is not index-paired with it.

local _, addon = ...

local External = {}
addon.External = External

--- The UGRHelper API when it is loaded and new enough, else nil.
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

-- The member's full profession list from the source, or nil when it holds
-- none: an empty list is "no data", never "dropped every profession".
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

--- Write one member as their own client's profession scan would: the full
--- profession list replaces gdb.skills[member] (the authoritative snapshot,
--- lastScan.professions = the fetch time), each profession's known spells
--- replace their crafter rows, and a profession they no longer hold has its
--- recipes pruned (ReconcileCraftersAgainstSkills). The snapshot is minted as
--- the professions:<member> leaf, so every guildmate adopts it and prunes the
--- same profession on their side -- the dropped-profession path a UPM user's
--- own scan already takes. Returns the profIds whose crafters changed.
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
            -- None known to this client: keep what is held rather than strip it.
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

--- Write every member the source holds a newer fetch for than UPM's own
--- profession snapshot. Returns the number of members written.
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
            for profId in pairs(touched) do addon.HashManager:InvalidateProfession(DS, gdb, profId) end
            for _, charKey in ipairs(members) do
                addon.HashManager:InvalidateCharSkills(DS, gdb, charKey)
                addon.HashManager:InvalidateCharProfessions(DS, gdb, charKey)
            end
            Scanner:ScheduleBroadcast()
        end
        if addon.BrowserTab and addon.BrowserTab.InvalidateCache then addon.BrowserTab:InvalidateCache() end
        if addon.callbacks then addon.callbacks:Fire("GUILD_DATA_UPDATED", nil, { recipes = true }) end
    end
    return written
end
