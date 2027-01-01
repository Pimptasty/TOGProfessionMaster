local _, addon = ...
local Ace    = addon.lib
local AceGUI = LibStub("AceGUI-3.0")
local L      = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local MissingRecipesTab = {}
addon.MissingRecipesTab = MissingRecipesTab

MissingRecipesTab.WINDOW_SIZE = { minWidth = 720, minHeight = 500 }

local SRC_LABELS = addon.ItemLink.SOURCE_LABELS
local SRC_ORDER  = addon.ItemLink.SOURCE_ORDER

MissingRecipesTab._scope           = nil
MissingRecipesTab._charKey         = nil
MissingRecipesTab._profId          = 0
MissingRecipesTab._searchText      = ""
MissingRecipesTab._includeTrainer  = false
MissingRecipesTab._canLearnOnly    = false
MissingRecipesTab._showAll         = false
MissingRecipesTab._vendorOnly      = false
MissingRecipesTab._sortCol         = "skill"
MissingRecipesTab._sortAsc         = true
MissingRecipesTab._container       = nil
MissingRecipesTab._listSection     = nil

local function HasNonTrainerSource(srcEntry)
    if not srcEntry then return false end
    for k in pairs(srcEntry) do
        if k ~= "trainer" then return true end
    end
    return false
end

local function FormatSources(srcEntry, includeTrainer, borrowed)
    if not srcEntry then return L["MissingSrcUnknown"] end
    local parts, seen = {}, {}
    for _, key in ipairs(SRC_ORDER) do
        if srcEntry[key] and (key ~= "trainer" or includeTrainer) then
            table.insert(parts, L[SRC_LABELS[key]] or key)
            seen[key] = true
        end
    end
    for k in pairs(srcEntry) do
        if not seen[k] and SRC_LABELS[k] == nil and (k ~= "trainer" or includeTrainer) then
            table.insert(parts, L["MissingSrcOther"])
            break
        end
    end
    if #parts == 0 then return L["MissingSrcUnknown"] end
    local text = table.concat(parts, ", ")
    if borrowed then text = text .. " (" .. addon.UnconfirmedText() .. ")" end
    return text
end

local function CharShortName(charKey) return addon.UI.ShortName(charKey) end

local function GetCharactersWithProfessions()
    local list, seen = {}, {}
    local gdb = addon:GetGuildDb()
    if gdb and gdb.skills then
        for charKey, profMap in pairs(gdb.skills) do
            if not seen[charKey]
               and addon:IsMyCharacter(charKey)
               and profMap and next(profMap) then
                table.insert(list, charKey)
                seen[charKey] = true
            end
        end
    end
    local myKey = addon:GetCharacterKey()
    if not seen[myKey] then table.insert(list, myKey) end

    table.sort(list, function(a, b)
        if a == myKey then return true end
        if b == myKey then return false end
        return a < b
    end)
    return list
end

local function GetProfessionsForCharacter(charKey)
    local gdb = addon:GetGuildDb()
    local charSkills = gdb and gdb.skills and gdb.skills[charKey]
    if not charSkills then return {} end
    local out = {}
    for profId in pairs(charSkills) do
        if addon.recipeDB and addon.recipeDB[profId]
           and addon.IsProfessionAvailable(profId) then
            table.insert(out, profId)
        end
    end
    table.sort(out, function(a, b)
        return (addon.PROF_NAMES[a] or tostring(a)) < (addon.PROF_NAMES[b] or tostring(b))
    end)
    return out
end

local function GetGuildProfessions()
    local gdb = addon:GetGuildDb()
    if not gdb then return {} end
    local seen = {}
    if gdb.skills then
        for _, profMap in pairs(gdb.skills) do
            for profId in pairs(profMap) do seen[profId] = true end
        end
    end
    if gdb.recipes then
        for profId, recps in pairs(gdb.recipes) do
            if next(recps) ~= nil then seen[profId] = true end
        end
    end
    local out = {}
    for profId in pairs(seen) do
        if addon.recipeDB and addon.recipeDB[profId]
           and addon.IsProfessionAvailable(profId) then
            table.insert(out, profId)
        end
    end
    table.sort(out, function(a, b)
        return (addon.PROF_NAMES[a] or tostring(a)) < (addon.PROF_NAMES[b] or tostring(b))
    end)
    return out
end

local ROW_HEIGHT = 16

local SPEC_PARENT = {
    [17039] = 9787,
    [17040] = 9787,
    [17041] = 9787,
}

local CAP_STEP = 75
local MAX_CAP  = 600

local function RankBookGrantedCap(requiredSkill)
    if type(requiredSkill) ~= "number" or requiredSkill <= 0 then return nil end
    local tier = CAP_STEP
    while tier < requiredSkill and tier < MAX_CAP do tier = tier + CAP_STEP end
    local granted = tier + CAP_STEP
    if granted > MAX_CAP then granted = MAX_CAP end
    return granted
end
MissingRecipesTab._RankBookGrantedCap = RankBookGrantedCap

local function MakeEntry(profId, spellId, data, includeTrainer, known)
    local srcEntry = addon.sourceDB and addon.sourceDB[profId] and addon.sourceDB[profId][spellId]
    return {
        spellId       = spellId,
        profId        = profId,
        itemId        = data.itemId,
        craftedItemId = data.craftedItemId,
        teaches       = data.teaches,
        requiredSkill = data.requiredSkill,
        tiers         = data.difficulty,
        effect        = addon:GetCraftedItemStatText(data.craftedItemId) or data.effect,
        known         = known or false,
        sources       = srcEntry,
        unconfirmed   = addon.RecipeGate:IsUnconfirmed(spellId) or nil,
        sourcesText   = FormatSources(srcEntry, includeTrainer,
                            addon.IsBorrowedValue(spellId, "sources")),
    }
end

local function BuildMissingList(charKey, profId, includeTrainer, canLearnOnly, showAll, scope)
    local guildScope = (scope == "guild")
    if not profId or profId == 0 then return {} end
    if not guildScope and not charKey then return {} end
    if guildScope then canLearnOnly = false end
    local recipes = addon.recipeDB and addon.recipeDB[profId]
    if not recipes then return {} end

    local sources     = (addon.sourceDB and addon.sourceDB[profId]) or {}

    local knownSpells = {}
    local gdb         = addon:GetGuildDb()
    local profRecipes = gdb and gdb.recipes and gdb.recipes[profId]
    if profRecipes then
        local function markKnown(id)
            if id ~= nil then
                local n = tonumber(id)
                if n then knownSpells[n] = true end
            end
        end
        for recipeKey, rd in pairs(profRecipes) do
            local isKnown
            if guildScope then
                isKnown = false
                if rd and rd.crafters then
                    for ck in pairs(rd.crafters) do
                        if addon:IsInCurrentGuildScope(ck) then isKnown = true; break end
                    end
                end
            else
                isKnown = rd and rd.crafters and rd.crafters[charKey]
            end
            if isKnown then
                markKnown(recipeKey)
                markKnown(addon.GetSpellIdForCraftedItem and addon:GetSpellIdForCraftedItem(profId, recipeKey))
                markKnown(rd.spellId)
                markKnown(rd.teaches)
                markKnown(rd.itemId)
                markKnown(rd.craftedItemId)
                local meta = addon.recipeDB and addon.recipeDB[profId]
                                            and addon.recipeDB[profId][recipeKey]
                if meta and meta.teaches then
                    markKnown(meta.teaches)
                end
                if meta and meta.craftedItemId then
                    markKnown(meta.craftedItemId)
                end
            end
        end
    end
    local function knownByChar(recipeId)
        return knownSpells[recipeId] == true
    end

    local skillRank, skillMax = 0, 0
    if gdb and gdb.skills and gdb.skills[charKey] and gdb.skills[charKey][profId] then
        skillRank = gdb.skills[charKey][profId].skillRank or 0
        skillMax  = gdb.skills[charKey][profId].skillMax  or 0
    end

    local out = {}

    for spellId, data in pairs(recipes) do
        local skip = not addon.RecipeGate:IsValidOnClient(profId, spellId, data)

        if not skip and addon.ItemLink and addon.ItemLink.TeachingItem then
            local _, isRankBook = addon.ItemLink.TeachingItem(profId, spellId)
            if isRankBook then
                local grantedCap = RankBookGrantedCap(data.requiredSkill)
                if grantedCap and skillMax >= grantedCap then
                    skip = true
                end
            end
        end

        if not skip and (not showAll)
           and (knownByChar(spellId)
                or (data.teaches and knownByChar(data.teaches))
                or (data.craftedItemId and knownByChar(data.craftedItemId))) then
            skip = true
        end

        if not skip and not guildScope and (not showAll) and data.requiredSpec then
            local charSpecs = gdb and gdb.specializations and gdb.specializations[charKey]
            local mySpec    = charSpecs and charSpecs[profId]
            if mySpec then
                local req = data.requiredSpec
                if req ~= mySpec and req ~= SPEC_PARENT[mySpec] then
                    skip = true
                end
            end
        end

        if not skip and canLearnOnly then
            local gate = addon.RecipeLearnSkill(data)
            local rank = skillRank
            if data.skillLine then rank = addon:GetRecipeSkillRank(charKey, profId, data) end
            if gate and rank and gate > rank then
                skip = true
            end
        end

        if not skip then
            local srcEntry = sources[spellId]
            local isTrainerOnly = srcEntry and not HasNonTrainerSource(srcEntry)
            if isTrainerOnly and not includeTrainer then
            else
                table.insert(out, MakeEntry(profId, spellId, data, includeTrainer,
                    knownByChar(spellId)
                    or (data.teaches and knownByChar(data.teaches))
                    or (data.craftedItemId and knownByChar(data.craftedItemId))
                    or false))
            end
        end
    end

    table.sort(out, function(a, b)
        local ar, br = a.requiredSkill, b.requiredSkill
        if ar ~= br then
            if ar == nil then return false end
            if br == nil then return true end
            return ar < br
        end
        return a.spellId < b.spellId
    end)
    return out
end

local SHARE_PREFIX       = "UPMMR1:"
local SHARE_MAX_CHARS    = 50
local SHARE_MAX_RECIPES  = 3000
local ALL_CHARS          = "*all"
MissingRecipesTab.SHARE_PREFIX      = SHARE_PREFIX
MissingRecipesTab.SHARE_MAX_CHARS   = SHARE_MAX_CHARS
MissingRecipesTab.SHARE_MAX_RECIPES = SHARE_MAX_RECIPES
MissingRecipesTab.ALL_CHARS         = ALL_CHARS

local function SharedStore()
    local db = Ace and Ace.db
    if not db then return {} end
    db.global.missingShared = db.global.missingShared or {}
    return db.global.missingShared
end

local function GetSharedCharacters()
    local out = {}
    for ck, rec in pairs(SharedStore()) do
        if type(rec) == "table" and not addon:IsMyCharacter(ck) then out[#out + 1] = ck end
    end
    table.sort(out)
    return out
end

local function IsShared(charKey)
    return charKey ~= nil and charKey ~= ALL_CHARS and not addon:IsMyCharacter(charKey)
        and type(SharedStore()[charKey]) == "table"
end

local function ProfessionOfRecipe(spellId)
    for profId, recipes in pairs(addon.recipeDB or {}) do
        local data = recipes[spellId]
        if data and addon.IsProfessionAvailable(profId)
           and addon.RecipeGate:IsValidOnClient(profId, spellId, data) then
            return profId
        end
    end
    return nil
end

local function GetSharedProfessions(charKey)
    local rec, seen, out = SharedStore()[charKey], {}, {}
    for _, profId in pairs((rec and rec.spells) or {}) do
        if not seen[profId] and addon.recipeDB and addon.recipeDB[profId]
           and addon.IsProfessionAvailable(profId) then
            seen[profId] = true
            out[#out + 1] = profId
        end
    end
    table.sort(out, function(a, b)
        return (addon.PROF_NAMES[a] or tostring(a)) < (addon.PROF_NAMES[b] or tostring(b))
    end)
    return out
end

local function SharedMissingList(charKey, profId)
    local rec = SharedStore()[charKey]
    local recipes = addon.recipeDB and addon.recipeDB[profId]
    if not (rec and rec.spells and recipes) then return {} end
    local out = {}
    for spellId, pid in pairs(rec.spells) do
        local data = recipes[spellId]
        if pid == profId and data then
            out[#out + 1] = MakeEntry(profId, spellId, data, false, false)
        end
    end
    table.sort(out, function(a, b) return a.spellId < b.spellId end)
    return out
end

local function OwnMissingScrolls(charKey)
    local out = {}
    for _, profId in ipairs(GetProfessionsForCharacter(charKey)) do
        for _, e in ipairs(BuildMissingList(charKey, profId, false, false, false, "personal")) do
            if e.itemId then out[e.spellId] = profId end
        end
    end
    return out
end

local function ShareableCharacters()
    local out = {}
    for _, ck in ipairs(GetCharactersWithProfessions()) do
        if #GetProfessionsForCharacter(ck) > 0 then out[ck] = OwnMissingScrolls(ck) end
    end
    for _, ck in ipairs(GetSharedCharacters()) do
        out[ck] = SharedStore()[ck].spells or {}
    end
    return out
end

function MissingRecipesTab.ExportMissing()
    local chars, keys = ShareableCharacters(), {}
    for ck in pairs(chars) do keys[#keys + 1] = ck end
    if #keys == 0 then return nil end
    table.sort(keys)
    local parts = {}
    for _, ck in ipairs(keys) do
        local ids = {}
        for sid in pairs(chars[ck]) do ids[#ids + 1] = sid end
        table.sort(ids)
        parts[#parts + 1] = ck .. "=" .. table.concat(ids, ",")
    end
    return SHARE_PREFIX .. table.concat(parts, ";")
end

function MissingRecipesTab.ImportMissing(text)
    if type(text) ~= "string" then return nil end
    local at = text:find(SHARE_PREFIX, 1, true)
    if not at then return nil end
    local body = text:sub(at + #SHARE_PREFIX):gsub("%s", "")
    local store = SharedStore()
    local added, updated, skipped, seen = 0, 0, 0, 0
    for part in body:gmatch("[^;]+") do
        if seen >= SHARE_MAX_CHARS then break end
        local who, ids = part:match("^([^=:;,|]+)=([%d,]*)$")
        if who and #who <= 64 and who:find("-", 1, true) then
            seen = seen + 1
            if not addon:IsMyCharacter(who) then
                local spells, n = {}, 0
                for idText in ids:gmatch("%d+") do
                    if n >= SHARE_MAX_RECIPES then break end
                    local sid = tonumber(idText)
                    local profId = sid and sid > 0 and ProfessionOfRecipe(sid)
                    if profId then
                        if not spells[sid] then spells[sid] = profId; n = n + 1 end
                    else
                        skipped = skipped + 1
                    end
                end
                local old = store[who]
                local same = type(old) == "table" and type(old.spells) == "table"
                if same then
                    for sid, pid in pairs(spells) do
                        if old.spells[sid] ~= pid then same = false; break end
                    end
                    for sid in pairs(old.spells) do
                        if not spells[sid] then same = false; break end
                    end
                end
                if not same then
                    if type(old) == "table" then updated = updated + 1 else added = added + 1 end
                    store[who] = { spells = spells, at = time() }
                end
            end
        end
    end
    if seen == 0 then return nil end
    return added, updated, skipped
end

function MissingRecipesTab.ForgetShared(charKey)
    if IsShared(charKey) then SharedStore()[charKey] = nil end
end

local function CombinedMissingList(profId, includeTrainer)
    local byId, out = {}, {}
    local function add(e, ck)
        if not e.itemId then return end
        local row = byId[e.spellId]
        if not row then
            row = e
            row.forChars = {}
            byId[e.spellId] = row
            out[#out + 1] = row
        end
        row.forChars[#row.forChars + 1] = CharShortName(ck)
    end
    for _, ck in ipairs(GetCharactersWithProfessions()) do
        if addon.recipeDB and addon.recipeDB[profId] then
            for _, e in ipairs(BuildMissingList(ck, profId, includeTrainer, false, false, "personal")) do
                add(e, ck)
            end
        end
    end
    for _, ck in ipairs(GetSharedCharacters()) do
        for _, e in ipairs(SharedMissingList(ck, profId)) do add(e, ck) end
    end
    for _, row in ipairs(out) do table.sort(row.forChars) end
    table.sort(out, function(a, b) return a.spellId < b.spellId end)
    return out
end

local function ProfessionsFor(charKey)
    if charKey == ALL_CHARS then
        local seen, out = {}, {}
        local function take(list)
            for _, pid in ipairs(list) do
                if not seen[pid] then seen[pid] = true; out[#out + 1] = pid end
            end
        end
        for _, ck in ipairs(GetCharactersWithProfessions()) do take(GetProfessionsForCharacter(ck)) end
        for _, ck in ipairs(GetSharedCharacters()) do take(GetSharedProfessions(ck)) end
        table.sort(out, function(a, b)
            return (addon.PROF_NAMES[a] or tostring(a)) < (addon.PROF_NAMES[b] or tostring(b))
        end)
        return out
    end
    if IsShared(charKey) then return GetSharedProfessions(charKey) end
    return GetProfessionsForCharacter(charKey)
end

function MissingRecipesTab:BuildFor(profId)
    local rows
    if self._scope ~= "guild" and self._charKey == ALL_CHARS then
        rows = CombinedMissingList(profId, self._includeTrainer)
    elseif self._scope ~= "guild" and IsShared(self._charKey) then
        rows = SharedMissingList(self._charKey, profId)
    else
        rows = BuildMissingList(self._charKey, profId, self._includeTrainer,
                                self._canLearnOnly, self._showAll, self._scope)
    end
    return addon.RecipeGate:FilterReleased(rows, "spellId", profId)
end

function MissingRecipesTab:OpenShareDialog()
    addon.GUI.ShareDialog(self, "_shareWin", {
        title     = L["MissingShareTitle"],
        help      = L["MissingShareHelp"],
        getText   = MissingRecipesTab.ExportMissing,
        copyHint  = L["ShoppingShareCopyHint"],
        emptyHint = L["MissingShareEmpty"],
        onImport  = function(text) self:RunShareImport(text) end,
    })
end

function MissingRecipesTab:RunShareImport(text)
    local added, updated, skipped = MissingRecipesTab.ImportMissing(text)
    local status
    if not added then
        status = "|cffff4444" .. L["MissingShareBad"] .. "|r"
    elseif added + updated == 0 then
        status = L["MissingShareNothing"]
    else
        status = L["MissingShareDone"]:format(added, updated)
        self:Refresh()
    end
    if skipped and skipped > 0 then
        status = status .. " " .. L["ShoppingShareSkipped"]:format(skipped)
    end
    if self._shareWin then self._shareWin:SetStatusText(status) end
end

MissingRecipesTab._BuildMissingList             = BuildMissingList
MissingRecipesTab._FormatSources                = FormatSources
MissingRecipesTab._HasNonTrainerSource          = HasNonTrainerSource
MissingRecipesTab._CharShortName                = CharShortName
MissingRecipesTab._GetCharactersWithProfessions = GetCharactersWithProfessions
MissingRecipesTab._GetProfessionsForCharacter   = GetProfessionsForCharacter
MissingRecipesTab._GetGuildProfessions          = GetGuildProfessions

function MissingRecipesTab:Draw(container)
    container:SetLayout("Fill")
    self._container = container

    if not self._scope then
        local getScope = addon.GUI.PersistentChoice("char", "missingScope",   "personal")
        local getChar  = addon.GUI.PersistentChoice("char", "missingCharKey", nil)
        local getProf  = addon.GUI.PersistentChoice("char", "missingProfId",  0)
        self._scope   = getScope()
        self._charKey = getChar()
        self._profId  = getProf()
    end

    local subDefs = {
        { value = "personal", text = L["MissingSubtabPersonal"] },
        { value = "guild",    text = L["MissingSubtabGuild"]    },
    }

    local tg = AceGUI:Create("TabGroup")
    tg:SetTabs(subDefs)
    tg:SetLayout("Fill")
    tg:SetFullWidth(true)
    tg:SetFullHeight(true)
    tg:SetAutoAdjustHeight(false)

    tg:SetCallback("OnGroupSelected", function(widget, _e, value)
        self._scope = value
        local _, setScope = addon.GUI.PersistentChoice("char", "missingScope")
        setScope(value)
        widget:ReleaseChildren()
        self:DrawScope(widget)
    end)

    container:AddChild(tg)
    tg:SelectTab(self._scope)
end

function MissingRecipesTab:DrawScope(container)
    container:SetLayout("Flow")
    local guildScope = (self._scope == "guild")

    local _, setChar = addon.GUI.PersistentChoice("char", "missingCharKey")
    local _, setProf = addon.GUI.PersistentChoice("char", "missingProfId")

    local chars = {}
    if guildScope then
        self._charKey = nil
    else
        if not self._charKey then
            self._charKey = addon:GetCharacterKey()
        end
        chars = GetCharactersWithProfessions()
        local shared = GetSharedCharacters()
        for _, ck in ipairs(shared) do chars[#chars + 1] = ck end
        local stillValid = (self._charKey == ALL_CHARS and #shared > 0)
        for _, ck in ipairs(chars) do
            if ck == self._charKey then stillValid = true; break end
        end
        if not stillValid and #chars > 0 then
            self._charKey = chars[1]
        end
        if #chars == 0 then
            local lbl = AceGUI:Create("Label")
            lbl:SetText(L["MissingNoCharacters"])
            lbl:SetFullWidth(true)
            container:AddChild(lbl)
            return
        end
    end

    local toolbar = AceGUI:Create("SimpleGroup")
    toolbar:SetLayout("Flow")
    toolbar:SetFullWidth(true)
    container:AddChild(toolbar)

    if not guildScope then
        local charList, charOrder = {}, {}
        local myKey = addon:GetCharacterKey()
        if #GetSharedCharacters() > 0 then
            charList[ALL_CHARS] = L["MissingAllCharacters"]
            table.insert(charOrder, ALL_CHARS)
        end
        for _, ck in ipairs(chars) do
            local short = CharShortName(ck)
            local label = short
            if ck == myKey then
                label = short .. " |cffaaaaaa(" .. L["You"] .. ")|r"
            elseif IsShared(ck) then
                label = short .. " |cffaaaaaa(" .. L["MissingSharedTag"] .. ")|r"
            end
            charList[ck] = label
            table.insert(charOrder, ck)
        end
        addon.GUI.ToolbarDropdown(self, "char", toolbar, {
            label    = L["MissingCharacterLabel"],
            width    = 180,
            items    = function() return addon.GUI.MenuItems(charList, charOrder) end,
            value    = self._charKey,
            onChange = function(value)
                self._charKey = value
                setChar(value)
                self._profId  = 0
                setProf(0)
                self:Refresh()
            end,
            tipTitle = L["MissingCharTooltipTitle"],
            tipBody  = L["MissingCharTooltipDesc"],
        })

        local sp1 = AceGUI:Create("Label"); sp1:SetWidth(8); toolbar:AddChild(sp1)
    end

    if not guildScope then
        addon.GUI.ToolbarButton(toolbar, {
            width    = 100,
            text     = L["ShoppingShareButton"],
            onClick  = function() self:OpenShareDialog() end,
            tipTitle = L["MissingShareTitle"],
            tipBody  = L["MissingShareTipBody"],
        })
        if IsShared(self._charKey) then
            addon.GUI.ToolbarButton(toolbar, {
                width    = 80,
                text     = L["MissingForget"],
                onClick  = function()
                    MissingRecipesTab.ForgetShared(self._charKey)
                    self._charKey = nil
                    setChar(nil)
                    self:Refresh()
                end,
                tipTitle = L["MissingForget"],
                tipBody  = L["MissingForgetDesc"],
            })
        end
        local spS = AceGUI:Create("Label"); spS:SetWidth(8); toolbar:AddChild(spS)
    end

    local profIds = guildScope and GetGuildProfessions()
                                or ProfessionsFor(self._charKey)
    if #profIds == 0 then
        local lblProf = AceGUI:Create("Label")
        lblProf:SetText(guildScope and L["MissingGuildNoData"] or L["MissingNoProfessions"])
        lblProf:SetFullWidth(true)
        container:AddChild(lblProf)
        return
    end

    local profList, profOrder = {}, {}
    profList["all"] = L["MissingAllProfessions"]
    table.insert(profOrder, "all")
    for _, pid in ipairs(profIds) do
        profList[pid] = addon.PROF_NAMES[pid] or ("Profession " .. pid)
        table.insert(profOrder, pid)
    end
    if (self._profId == 0 or not profList[self._profId]) and #profIds > 0 then
        self._profId = profIds[1]
    end

    addon.GUI.ToolbarDropdown(self, "prof", toolbar, {
        label    = L["MissingProfessionLabel"],
        width    = 180,
        items    = function() return addon.GUI.MenuItems(profList, profOrder) end,
        value    = self._profId,
        onChange = function(value)
            self._profId = value
            setProf(value)
            self:RefreshList()
        end,
        tipTitle = L["MissingProfTooltipTitle"],
        tipBody  = L["MissingProfTooltipDesc"],
    })

    local sp2 = AceGUI:Create("Label"); sp2:SetWidth(8); toolbar:AddChild(sp2)

    addon.GUI.ToolbarSearch(toolbar, {
        width     = 200,
        aligned   = true,
        debounce  = 0.2,
        text      = self._searchText,
        onChanged = function(text)
            self._searchText = text
            self:RefreshList()
        end,
        tipTitle  = L["MissingSearchTooltipTitle"],
        tipBody   = L["MissingSearchTooltipDesc"],
    })

    local sp3 = AceGUI:Create("Label"); sp3:SetWidth(8); toolbar:AddChild(sp3)

    local function filterBox(key, flag, width, label, desc)
        addon.GUI.ToolbarCheckbox(self, key, toolbar, {
            aligned  = true,
            width    = width,
            label    = L[label],
            get      = function() return self[flag] end,
            set      = function(value)
                self[flag] = value and true or false
                self:RefreshList()
            end,
            tipTitle = L[label],
            tipBody  = L[desc],
        })
    end

    local ownChar = guildScope or not (self._charKey == ALL_CHARS or IsShared(self._charKey))
    if ownChar or self._charKey == ALL_CHARS then
        filterBox("trainer", "_includeTrainer", 160, "MissingIncludeTrainer", "MissingIncludeTrainerDesc")
    end
    if not guildScope and ownChar then
        filterBox("canLearn", "_canLearnOnly", 140, "MissingCanLearnOnly", "MissingCanLearnOnlyDesc")
    end
    if ownChar then
        filterBox("showAll", "_showAll", 110, "MissingShowAll", "MissingShowAllDesc")
    end
    filterBox("vendorOnly", "_vendorOnly", 120, "MissingVendorOnly", "MissingVendorOnlyDesc")
    addon.GUI.ToolbarReleasedOnly(self, toolbar, function() self:RefreshList() end)

    local section = AceGUI:Create("SimpleGroup")
    section:SetLayout("Fill")
    section:SetFullWidth(true)
    section:SetFullHeight(true)
    container:AddChild(section)
    self._listSection = section
    if addon.W then
        addon.W:OnWidgetRelease(section, "togpm:missingList", function()
            GameTooltip:Hide()
            if self._listSection == section then self._listSection = nil end
            self._list = nil
        end)
    end

    self:FillList()
end

function MissingRecipesTab:Refresh()
    if not self._container then return end
    self._container:ReleaseChildren()
    self._listSection = nil
    self:Draw(self._container)
end

function MissingRecipesTab:RefreshList()
    if not self._listSection then return end
    self._listSection:ReleaseChildren()
    self:FillList()
end

function MissingRecipesTab:RowDisplay(entry)
    local d = entry._display
    if d then return d end
    local idb = addon.GetItemDB and addon:GetItemDB()
    local itemId = entry.itemId
    local displayName, itemName, itemLink, icon
    if itemId then
        itemName = idb and idb:GetName(itemId)
        itemLink = idb and idb:GetLink(itemId)
        displayName = itemName
                      or entry.name
                      or addon.Spell.GetInfo(entry.spellId)
                      or ("|cffaaaaaaspell:" .. tostring(entry.spellId) .. "|r")
        icon = addon.Item.GetIcon(itemId)
               or addon.Spell.GetTexture(entry.spellId)
    else
        displayName = addon.Spell.GetInfo(entry.spellId)
                      or entry.name
                      or ("|cffaaaaaaspell:" .. entry.spellId .. "|r")
        icon = (entry.craftedItemId and addon.Item.GetIcon(entry.craftedItemId))
               or addon.Spell.GetTexture(entry.spellId)
    end

    local color
    local q = idb and entry.craftedItemId and idb:GetQuality(entry.craftedItemId)
    if q and q > 1 then
        local r, g, b = addon.Item.GetQualityColor(q)
        if r and g and b then
            color = string.format("ff%02x%02x%02x", r * 255, g * 255, b * 255)
        end
    elseif not entry.craftedItemId and itemLink then
        color = itemLink:match("|c(%x%x%x%x%x%x%x%x)|H")
    end
    local nmText = color and ("|c" .. color .. displayName .. "|r") or displayName
    if entry.unconfirmed then
        nmText = nmText .. addon.ItemLink.UnconfirmedRowSuffix(true)
    end
    if self._showAll and entry.known then
        nmText = "|TInterface\\Buttons\\UI-CheckBox-Check:0|t " .. nmText
    end
    if self._profId == "all" and entry.profName then
        nmText = "|cff888888[" .. entry.profName .. "]|r " .. nmText
    end
    if entry.forChars and #entry.forChars > 0 then
        nmText = nmText .. " |cff888888" .. L["ShoppingWantedBy"]:format(table.concat(entry.forChars, ", ")) .. "|r"
    end

    d = { name = nmText, icon = icon or 134400, itemName = itemName, itemLink = itemLink }
    entry._display = d
    return d
end

function MissingRecipesTab:ShowRowTooltip(entry, owner)
    local itemId, spellId = entry.itemId, entry.spellId
    if not (itemId or spellId) then return end
    local tip = GameTooltip
    addon.Tooltip.Owner(owner)
    local useItem = false
    if itemId then
        useItem = addon.Item.GetInfo(itemId) ~= nil
    end
    if useItem then
        tip:SetItemByID(itemId)
    elseif spellId and tip.SetSpellByID then
        tip:SetSpellByID(spellId)
    else
        local name = (spellId and addon.Spell.GetInfo(spellId))
                     or addon:ItemDisplayName(itemId)
                     or "?"
        tip:SetText(name, 1, 1, 1, 1, true)
    end
    local showIds = Ace and Ace.db and Ace.db.profile
                    and Ace.db.profile.tooltipShowIds
    if showIds then
        local brandColor = addon.BrandColor or "ffFF8000"
        local idParts = {}
        if itemId  then table.insert(idParts, "itemId="  .. tostring(itemId))  end
        if spellId then table.insert(idParts, "spellId=" .. tostring(spellId)) end
        if #idParts > 0 then
            tip:AddLine(" ")
            tip:AddLine("|c" .. brandColor .. "[UPM]|r " ..
                        "|c" .. brandColor .. table.concat(idParts, "  ") .. "|r",
                        1, 1, 1, true)
        end
    end
    local profId = entry.profId or (type(self._profId) == "number" and self._profId or nil)
    addon.ItemLink.AppendRecipeBlocks(tip, profId, spellId, entry.craftedItemId)
    addon.ItemLink.AppendUnconfirmed(tip, entry.unconfirmed)

    local copper, listings, age = self:AHPrice(entry)
    if copper then
        local idb = addon.GetItemDB and addon:GetItemDB()
        local when
        if (age or 0) < 60 or not (idb and idb.FormatPriceAge) then
            when = L["MissingAHJustNow"]
        else
            when = L["MissingAHAgoFormat"]:format(idb:FormatPriceAge(age))
        end
        tip:AddLine(" ")
        tip:AddLine(L["MissingAHSeenFormat"]:format(when, addon.Price.Money(copper), listings or 1),
                    0.53, 0.8, 1, true)
    end

    tip:AddLine(" ")
    tip:AddLine(L["MissingRowTooltipShift"], 0.7, 0.7, 0.7, true)
    tip:Show()
    if useItem then addon.ItemLink.BeginHover(tip) end
end

function MissingRecipesTab:ClickRow(entry, button)
    if button ~= "LeftButton" then return end
    local link
    if entry.itemId then
        link = select(2, addon.Item.GetInfo(entry.itemId))
    elseif entry.spellId then
        link = addon.Spell.GetLink(entry.spellId)
    end
    addon.ItemLink.Click(link)
end

local whereCache = setmetatable({}, { __mode = "k" })

local function whereRowsFor(idb, itemId, faction)
    local byIdb = whereCache[idb]
    if not byIdb then byIdb = {}; whereCache[idb] = byIdb end
    local key = itemId .. ":" .. (faction or "")
    local rows = byIdb[key]
    if not rows then
        rows = idb:BuildWhereRows(itemId, faction) or {}
        byIdb[key] = rows
    end
    return rows
end

local function trainerIds(entry)
    if entry.itemId then return nil end
    local list = entry.sources and entry.sources.trainer
    if type(list) ~= "table" then return nil end
    local ids = {}
    for _, rec in ipairs(list) do
        local id = type(rec) == "table" and tonumber(rec.id) or nil
        if id then ids[#ids + 1] = id end
    end
    return ids[1] and ids or nil
end
MissingRecipesTab._trainerIds = trainerIds

function MissingRecipesTab:HasWhere(entry)
    local npcs = trainerIds(entry)
    if not (entry.itemId or npcs) then return false end
    local d = self:RowDisplay(entry)
    if d.hasWhere == nil then
        local idb = addon.GetItemDB and addon:GetItemDB()
        local ok
        if npcs then
            ok = idb and idb.OpenNpcWhereWindow and idb.BuildNpcWhereRows and true or false
        else
            ok = idb and idb.OpenWhereWindow and idb.BuildWhereRows and true or false
        end
        local faction = ok and idb.GetWhereOwnFactionOnly and idb:GetWhereOwnFactionOnly()
            and UnitFactionGroup and UnitFactionGroup("player") or nil
        if ok and npcs then
            d.whereRows = idb:BuildNpcWhereRows(npcs, faction) or {}
        elseif ok then
            d.whereRows = whereRowsFor(idb, entry.itemId, faction)
        else
            d.whereRows = {}
        end
        d.hasWhere = #d.whereRows > 0
    end
    return d.hasWhere
end

function MissingRecipesTab:WhereIsTrainers(entry)
    return trainerIds(entry) ~= nil
end

local function standingWith(factionID)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, data = pcall(C_Reputation.GetFactionDataByID, factionID)
        if ok and type(data) == "table" then return tonumber(data.reaction) end
    end
    if GetFactionInfoByID then
        local ok, _, _, standingID = pcall(GetFactionInfoByID, factionID)
        if ok then return tonumber(standingID) end
    end
    return nil
end

local function reputationReached(idb, itemId)
    if not (idb and idb.GetRequiredReputation) then return true end
    local ok, factionID, minStanding = pcall(idb.GetRequiredReputation, idb, itemId)
    if not (ok and factionID and type(minStanding) == "number") then return true end
    return (standingWith(factionID) or 0) >= minStanding
end

function MissingRecipesTab:SoldByVendor(entry)
    if not entry.itemId then return false end
    local idb = addon.GetItemDB and addon:GetItemDB()
    if not reputationReached(idb, entry.itemId) then return false end
    if idb and idb.BuildWhereRows then
        local function hasVendor(rows)
            for _, r in ipairs(rows) do
                if r.kind == "Vendor" then return true end
            end
            return false
        end
        local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
        if hasVendor(whereRowsFor(idb, entry.itemId, faction)) then return true end
        if faction and hasVendor(whereRowsFor(idb, entry.itemId, nil)) then return false end
    end
    return type(entry.sources) == "table" and entry.sources.vendor ~= nil
end

local function questbook()
    local ace = LibStub and LibStub("AceAddon-3.0", true)
    return ace and ace:GetAddon("Questbook", true) or nil
end

function MissingRecipesTab:CanGuide()
    local qb = questbook()
    local idb = addon.GetItemDB and addon:GetItemDB()
    return qb and type(qb.TrackPlace) == "function"
        and idb and idb.WhereTrack and true or false
end

function MissingRecipesTab:IsGuiding()
    local qb = questbook()
    if not qb then return false end
    if type(qb.IsTracking) ~= "function" then return true end
    return qb:IsTracking() == true
end

function MissingRecipesTab:PickGuideRow(rows)
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local best, bestScore
    for _, r in ipairs(rows or {}) do
        if r.uiMapID and r.points and r.points[1] then
            local score = (r.uiMapID == here and 2000 or 0) + (r.kind == "Vendor" and 1000 or 0)
                + (r.chance or 0)
            if not bestScore or score > bestScore then best, bestScore = r, score end
        end
    end
    return best
end

function MissingRecipesTab:HasGuide(entry)
    if not (self:CanGuide() and self:HasWhere(entry)) then return false end
    return self:PickGuideRow(self:RowDisplay(entry).whereRows) ~= nil
end

MissingRecipesTab._guided = nil

local function bagCount(itemId)
    local get = addon.Item and addon.Item.GetCount
    return get and tonumber(get(itemId)) or 0
end

local guideBagWatch
local function watchGuidedBags(on)
    if on and not guideBagWatch then
        guideBagWatch = CreateFrame("Frame")
        guideBagWatch:SetScript("OnEvent", function() MissingRecipesTab:OnGuidedBagsChanged() end)
    end
    if not guideBagWatch then return end
    if on then
        guideBagWatch:RegisterEvent("BAG_UPDATE_DELAYED")
    else
        guideBagWatch:UnregisterEvent("BAG_UPDATE_DELAYED")
    end
end

function MissingRecipesTab:OnGuidedBagsChanged()
    local g = self._guided
    if not g then return watchGuidedBags(false) end
    if not self:IsGuiding() then
        self._guided = nil
        return watchGuidedBags(false)
    end
    if bagCount(g.itemId) <= g.count then return end
    self._guided = nil
    watchGuidedBags(false)
    local idb = addon.GetItemDB and addon:GetItemDB()
    if idb and idb.WhereStopTracking and idb:WhereStopTracking() then
        addon:Print(L["GuideArrived"])
        if addon.MainWindow and addon.MainWindow.ShowGuideState then
            addon.MainWindow:ShowGuideState()
        end
    end
end

function MissingRecipesTab:Guide(entry)
    local idb = addon.GetItemDB and addon:GetItemDB()
    local row = self:HasWhere(entry) and self:PickGuideRow(self:RowDisplay(entry).whereRows)
    if not (idb and idb.WhereTrack and row) then return false end
    if idb:WhereTrack(row) then
        local where = (row.name ~= "" and row.name or row.kind)
        if row.zone and row.zone ~= "" then where = where .. ", " .. row.zone end
        addon:Print((entry.itemId and L["GuideStartedFormat"] or L["GuideStartedTrainerFormat"]):format(where))
        if entry.itemId then
            self._guided = { itemId = entry.itemId, count = bagCount(entry.itemId) }
            watchGuidedBags(true)
        end
        return true
    end
    addon:Print(L["GuideFailed"])
    return false
end

local function shopperAPI()
    local api = _G.PersonalShopperAPI
    if type(api) == "table" and type(api.AddToShoppingList) == "function" then return api end
    return nil
end

function MissingRecipesTab:CanShopList(entry)
    return entry ~= nil and entry.itemId ~= nil and shopperAPI() ~= nil
end

function MissingRecipesTab:AddToShoppingList(entry)
    local api = shopperAPI()
    if not (api and entry and entry.itemId) then return false end
    local d = self:RowDisplay(entry)
    local label = d.itemLink or d.itemName or addon:ItemDisplayName(entry.itemId)
    local profName = entry.profId and addon.PROF_NAMES[entry.profId]
    local category = profName and L["ShopListRecipesFormat"]:format(profName) or nil
    local ok, err = api.AddToShoppingList(entry.itemId, 1, category)
    if ok then
        addon:Print(L["ShopListAddedFormat"]:format(label))
    else
        addon:Print(L["ShopListFailedFormat"]:format(label, tostring(err or "?")))
    end
    return ok and true or false
end

function MissingRecipesTab:StopGuide()
    self._guided = nil
    watchGuidedBags(false)
    local idb = addon.GetItemDB and addon:GetItemDB()
    if idb and idb.WhereStopTracking and idb:WhereStopTracking() then
        addon:Print(L["GuideStopped"])
        return true
    end
    return false
end

local WHERE_KIND_SRC = {
    Drop = "drop", Boss = "drop", Vendor = "vendor", Quest = "quest",
    Crafted = "crafted", Chest = "container", Mining = "container",
    Herbalism = "container", Fishing = "fishing",
}

function MissingRecipesTab:SourcesText(entry)
    if entry.sources or not entry.itemId then return entry.sourcesText or "" end
    local d = self:RowDisplay(entry)
    if d.sourcesText == nil then
        d.sourcesText = entry.sourcesText or ""
        if self:HasWhere(entry) then
            local set = {}
            for _, r in ipairs(d.whereRows) do
                set[WHERE_KIND_SRC[r.kind] or "other"] = true
            end
            local parts = {}
            for _, key in ipairs(SRC_ORDER) do
                if set[key] then parts[#parts + 1] = L[SRC_LABELS[key]] or key end
            end
            if set.other then parts[#parts + 1] = L["MissingSrcOther"] end
            if #parts > 0 then d.sourcesText = table.concat(parts, ", ") end
        end
    end
    return d.sourcesText
end

function MissingRecipesTab:OpenWhere(entry)
    local idb = addon.GetItemDB and addon:GetItemDB()
    if not idb then return end
    local npcs = trainerIds(entry)
    if npcs and idb.OpenNpcWhereWindow then
        local name = addon.Spell.GetInfo(entry.spellId) or entry.name
        idb:OpenNpcWhereWindow(npcs, name and L["WhereTrainerTitleFormat"]:format(name) or nil, "Trainer")
    elseif idb.OpenWhereWindow and entry.itemId then
        idb:OpenWhereWindow(entry.itemId)
    end
end

function MissingRecipesTab:AHPrice(entry)
    if not (entry.itemId and addon.Price and addon.Price.GetLastScanListing) then return nil end
    return addon.Price.GetLastScanListing(entry.itemId)
end

local function headerTip(desc)
    return desc and (desc .. " " .. (L["CraftSortHint"] or "Click to sort.")) or nil
end

function MissingRecipesTab:BuildRowList(host)
    return addon.W.RowList:New(host, {
        rowHeight      = ROW_HEIGHT,
        hoverHighlight = true,
        externalSort   = true,
        onSortChanged  = function(key, desc) self:OnSortChanged(key, desc) end,
        onScroll       = function(_, offset) addon.GUI.ListScroll.Set("missing", offset) end,
        columns = {
            { key = "_icon", width = 22, iconSize = 14, iconTexCoord = true, sortable = false,
              icon = function(e) return self:RowDisplay(e).icon end },
            { key = "recipe", header = L["MissingColRecipe"],
              headerTip = headerTip(L["MissingHdrCountDesc"]),
              format = function(_, e) return self:RowDisplay(e).name end },
            { key = "skill", header = L["MissingColSkill"], width = 104,
              headerTip = headerTip(L["MissingHdrSkillDesc"]),
              format = function(_, e) return addon.FormatSkillTiers(e.tiers, e.requiredSkill, e.spellId) end },
            { key = "source", header = L["MissingColSource"], autoFit = true, minWidth = 60, gapBefore = 12,
              headerTip = headerTip(L["MissingHdrSourceDesc"]),
              format = function(_, e) return "|cffbfbfbf" .. self:SourcesText(e) .. "|r" end },
            { key = "ahPrice", header = L["MissingColAH"], width = 90, align = "RIGHT", gapBefore = 8,
              headerTip = headerTip(L["MissingHdrAHDesc"]),
              format = function(_, e)
                  local copper = self:AHPrice(e)
                  return copper and addon.Price.Money(copper) or ""
              end },
            { key = "bankBtn", width = 60, button = true, sortable = false,
              show = function(e) return e.itemId and addon.Bank and addon.Bank.GetStock(e.itemId) > 0 end,
              text = function(e) return addon.Bank.ButtonText(e.itemId) end,
              tip  = function(e)
                  local body = L["TooltipBankDescScroll"]
                  local status = addon.Bank.StatusText(e.itemId)
                  if status then body = body .. "\n\n" .. status end
                  return L["TooltipBankTitle"], body
              end,
              onClick = function(e)
                  local d = self:RowDisplay(e)
                  addon.Bank.ShowRequestDialog(e.itemId, d.itemName or addon:ItemDisplayName(e.itemId), d.itemLink)
              end },
            { key = "ahBtn", width = 36, button = true, sortable = false,
              show = function(e)
                  local listings = e.itemId and addon.AH and addon.AH.GetListingsFor(e.itemId)
                  return listings and (listings.count or 0) > 0 and self:RowDisplay(e).itemName ~= nil
              end,
              text = function() return "|cFF88CCFF[AH]|r" end,
              tip  = function() return L["TooltipAHTitle"], L["TooltipAHDescScroll"] end,
              onClick = function(e) addon.AH.SearchFor(self:RowDisplay(e).itemName) end },
            { key = "whereBtn", width = 52, button = true, sortable = false,
              show = function(e) return self:HasWhere(e) end,
              text = function() return "|cFF88FF88" .. L["WhereBtn"] .. "|r" end,
              tip  = function(e)
                  return L["TooltipWhereTitle"],
                      self:WhereIsTrainers(e) and L["TooltipWhereDescTrainer"] or L["TooltipWhereDescScroll"]
              end,
              onClick = function(e) self:OpenWhere(e) end },
            { key = "guideBtn", width = 52, button = true, sortable = false,
              show = function(e) return self:HasGuide(e) end,
              text = function() return "|cFFFFD100" .. L["GuideBtn"] .. "|r" end,
              tip  = function(e)
                  return L["TooltipGuideTitle"],
                      self:WhereIsTrainers(e) and L["TooltipGuideDescTrainer"] or L["TooltipGuideDesc"]
              end,
              onClick = function(e) self:Guide(e) end },
            { key = "listBtn", width = 44, button = true, sortable = false,
              show = function(e) return self:CanShopList(e) end,
              text = function() return "|cFFFFFFFF" .. L["ShopListBtn"] .. "|r" end,
              tip  = function() return L["TooltipShopListTitle"], L["TooltipShopListDesc"] end,
              onClick = function(e) self:AddToShoppingList(e) end },
        },
        onRowEnter = function(e, _, _, rowFrame) self:ShowRowTooltip(e, rowFrame) end,
        onRowLeave = function()
            addon.ItemLink.EndHover(GameTooltip)
            GameTooltip:Hide()
        end,
        onRowClick = function(e, _, _, button) self:ClickRow(e, button) end,
    })
end

local SOURCE_SLICE_MS = 4

function MissingRecipesTab:SourceLookupPending(entry)
    return entry.itemId ~= nil and not entry.sources
        and self:RowDisplay(entry).sourcesText == nil
end

function MissingRecipesTab:WarmSourceKeys(list)
    local now   = addon.Perf.now
    local start = now()
    for _, e in ipairs(list) do
        if self:SourceLookupPending(e) then
            if now() - start > SOURCE_SLICE_MS then return false end
            self:SourcesText(e)
        end
    end
    return true
end

function MissingRecipesTab:ScheduleSourceResort(list)
    if self._sourceResortList == list then return end
    self._sourceResortList = list
    C_Timer.After(0, function()
        if self._sourceResortList ~= list then return end
        self._sourceResortList = nil
        if self._list ~= list or self._sortCol ~= "source" then return end
        if not self:WarmSourceKeys(list) then
            self:ScheduleSourceResort(list)
            return
        end
        self:SortList(list)
        if self._rowList then self._rowList:SetData(list, true) end
    end)
end

function MissingRecipesTab:OnSortChanged(key, desc)
    self._sortCol = key or "skill"
    self._sortAsc = not desc
    if self._list then
        self:SortList(self._list)
        if self._rowList then self._rowList:SetData(self._list, true) end
    end
end

function MissingRecipesTab:SortList(list)
    local col = self._sortCol
    if not col or type(list) ~= "table" then return end
    local asc = self._sortAsc == true

    if col == "source" and not self:WarmSourceKeys(list) then
        self:ScheduleSourceResort(list)
    end

    local key
    if col == "ahPrice" then
        key = {}
        for _, e in ipairs(list) do key[e] = self:AHPrice(e) or false end
    elseif col == "recipe" or col == "source" then
        key = {}
        local idb = addon.GetItemDB and addon:GetItemDB()
        for _, e in ipairs(list) do
            if col == "recipe" then
                local n = (e.itemId and idb and idb:GetName(e.itemId))
                          or (e.itemId and addon.Item.GetInfo(e.itemId))
                          or addon.Spell.GetInfo(e.spellId)
                          or e.name or ""
                key[e] = tostring(n):lower()
            elseif self:SourceLookupPending(e) then
                key[e] = (e.sourcesText or ""):lower()
            else
                key[e] = self:SourcesText(e):lower()
            end
        end
    end

    local function cmp(x, y)
        if asc then return x < y else return x > y end
    end
    local function skillOf(e)
        return addon.LearnSkillFrom(e.requiredSkill, e.tiers)
    end
    local groupByProf = (self._profId == "all")
    table.sort(list, function(a, b)
        if groupByProf and a.profName ~= b.profName then
            return (a.profName or "") < (b.profName or "")
        end
        if col == "skill" then
            local ar, br = skillOf(a), skillOf(b)
            if ar ~= br then
                if ar == nil then return false end
                if br == nil then return true end
                return cmp(ar, br)
            end
        elseif col == "ahPrice" then
            local ka, kb = key[a], key[b]
            if ka ~= kb then
                if not ka then return false end
                if not kb then return true end
                return cmp(ka, kb)
            end
        else
            local ka, kb = key[a], key[b]
            if ka ~= kb then return cmp(ka, kb) end
        end
        return (a.spellId or 0) < (b.spellId or 0)
    end)
end

function MissingRecipesTab:FillList()
    local section = self._listSection
    if not section then return end
    if self._rowListHost then self._rowListHost:Hide() end
    self:SetCountText(nil)

    if not self._profId or self._profId == 0 then
        local lbl = AceGUI:Create("Label")
        lbl:SetText(L["MissingPickProfession"])
        lbl:SetFullWidth(true)
        section:AddChild(lbl)
        return
    end

    local fullList
    local unreleased = 0
    if self._profId == "all" then
        local guildScope = (self._scope == "guild")
        local profIds = guildScope and GetGuildProfessions()
                                    or ProfessionsFor(self._charKey)
        fullList = {}
        for _, pid in ipairs(profIds) do
            if addon.recipeDB and addon.recipeDB[pid] then
                local sub, hidden = self:BuildFor(pid)
                local pname = addon.PROF_NAMES[pid] or tostring(pid)
                unreleased = unreleased + hidden
                for _, e in ipairs(sub) do
                    e.profId   = pid
                    e.profName = pname
                    fullList[#fullList + 1] = e
                end
            end
        end
    else
        if not (addon.recipeDB and addon.recipeDB[self._profId]) then
            local lbl = AceGUI:Create("Label")
            lbl:SetText(L["MissingNoData"])
            lbl:SetFullWidth(true)
            section:AddChild(lbl)
            return
        end
        fullList, unreleased = self:BuildFor(self._profId)
    end

    local list = fullList
    local filter = addon.SearchFold(self._searchText)
    if filter ~= "" then
        list = {}
        for _, entry in ipairs(fullList) do
            local name = (entry.itemId and addon.Item.GetInfo(entry.itemId))
                         or addon.Spell.GetInfo(entry.spellId)
            local nameHit = type(name) == "string" and addon.SearchFold(name):find(filter, 1, true)
            local effHit = entry.effect and addon.SearchFold(entry.effect):find(filter, 1, true)
            if nameHit or effHit then
                list[#list + 1] = entry
            end
        end
    end

    if self._vendorOnly then
        local kept = {}
        for _, entry in ipairs(list) do
            if self:SoldByVendor(entry) then kept[#kept + 1] = entry end
        end
        list = kept
    end

    self:SortList(list)
    self._list = list

    local brand = addon.BrandColor or "ffFF8000"

    if #list == 0 then
        local empty = AceGUI:Create("InteractiveLabel")
        local msg = (self._scope == "guild") and L["MissingGuildNoneFound"] or L["MissingNoneFound"]
        local allHidden = #fullList == 0 and unreleased > 0
        empty:SetText(allHidden and L["AllUnreleased"] or "|c" .. brand .. msg .. "|r")
        empty:SetFullWidth(true)
        section:AddChild(empty)
        return
    end

    local noun
    if self._showAll then
        noun = (#list == 1) and L["MissingCountAllSingular"] or L["MissingCountAllPlural"]
    else
        noun = (#list == 1) and L["MissingCountSingular"] or L["MissingCountPlural"]
    end
    self:SetCountText("|c" .. brand .. string.format(L["MissingCountFormat"], #list, noun) .. "|r")

    if not addon.W then return end
    local rl = addon.GUI.ParkList(self, "_rowList", section, function(host)
        return self:BuildRowList(host)
    end)
    local saved = addon.GUI.ListScroll.Get("missing")
    rl:SetSort(self._sortCol, not self._sortAsc)
    rl:SetData(list)
    rl:SetScrollOffset(saved)
end

function MissingRecipesTab:SetCountText(text)
    local mw = addon.MainWindow
    if mw and mw.activeTab == "missing" and mw.SetStatusSuffix then
        mw:SetStatusSuffix(text)
    end
end

addon.GUI.SetAHRefresh("missing", function()
    if MissingRecipesTab._rowList then MissingRecipesTab._rowList:Refresh() end
end)
