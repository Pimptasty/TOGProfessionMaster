local _, addon = ...

local API = { VERSION = 1, MINOR = 2 }
addon.API = API
TOGPM     = TOGPM or {}
TOGPM.API = API

API.callbacks = LibStub("CallbackHandler-1.0"):New(API)

local SECONDARY = { [185] = true, [129] = true, [356] = true, [794] = true }

local function gdb()
    return addon.guildDb and addon:GetGuildDb() or nil
end

function API.GetCharacterKey()
    return addon:GetCharacterKey()
end

function API.GetCharacters()
    local db, seen, out = gdb(), {}, {}
    if not db then return out end
    for _, tbl in ipairs({ db.skills or {}, db.talents or {} }) do
        for ck, v in pairs(tbl) do
            if not seen[ck] and type(v) == "table" and next(v) ~= nil then
                seen[ck] = true
                out[#out + 1] = ck
            end
        end
    end
    table.sort(out)
    return out
end

function API.GetProfessions(charKey)
    local db, out = gdb(), {}
    local s = db and db.skills and db.skills[charKey]
    if type(s) ~= "table" then return out end
    for profId, rec in pairs(s) do
        if type(profId) == "number" and type(rec) == "table" then
            out[#out + 1] = {
                profId    = profId,
                name      = addon.Scanner and addon.Scanner.ProfessionName(profId) or nil,
                skillRank = rec.skillRank or 0,
                skillMax  = rec.skillMax or 0,
                isPrimary = not SECONDARY[profId],
            }
        end
    end
    table.sort(out, function(x, y)
        if x.isPrimary ~= y.isPrimary then return x.isPrimary end
        return x.profId < y.profId
    end)
    return out
end

function API.GetSpec(charKey)
    local db = gdb()
    local t = db and db.talents and db.talents[charKey]
    if type(t) ~= "table" then return nil end
    return { active = t.a, activeId = t.ai, other = t.o, otherId = t.oi, activeGroup = t.g }
end

function API.HasData(charKey)
    local db = gdb()
    if not db then return false end
    local s = db.skills and db.skills[charKey]
    if type(s) == "table" and next(s) ~= nil then return true end
    return type(db.talents and db.talents[charKey]) == "table"
end

function API.ShowMember(charKey, anchor)
    if type(charKey) ~= "string" or charKey == "" then return false, "no_record" end
    if #API.GetProfessions(charKey) == 0 then return false, "no_record" end
    local MW, GT = addon.MainWindow, addon.GuildTab
    if not (MW and GT and GT.FocusMember) then return false, "no_ui" end
    GT:FocusMember(charKey)
    MW:Open("guild")
    if not MW.frame then return false, "no_ui" end
    if anchor ~= nil then MW:DockBeside(anchor) end
    return true
end

function API:_FireCharacterChanged(charKey)
    if charKey then self.callbacks:Fire("CharacterChanged", charKey) end
end
