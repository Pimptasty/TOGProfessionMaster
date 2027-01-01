local _, addon = ...
local Ace = addon.lib

local Engine = {}
addon.CraftingEngine = Engine

local HAS_CRAFT_WINDOW = addon.isVanilla or addon.isTBC

function Engine:UsesModernAPI()
    return addon:HasModernTradeSkillAPI()
end

function Engine:HasTradeSkillAPI()
    return addon:HasClassicTradeSkillAPI() or self:UsesModernAPI()
end

local function tradeFrameName()
    return _G.TradeSkillFrame and "TradeSkillFrame" or "ProfessionsFrame"
end

local MODERN_DIFFICULTY = { [0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial" }

Engine._tradeOpen     = false
Engine._craftOpen     = false
Engine._sessionOpen   = false
Engine._isCraftWindow = false
Engine._autoOpened    = false
Engine._showingDefault = false
Engine._toggleBtn     = nil
Engine._suppressUpdate = false
Engine._closePending  = false
Engine._forceTakeoverOnce = false
Engine._hookedFrames  = {}
Engine._tabDriven     = false
Engine._suppressHooked = {}
Engine._tsmFrame      = nil
Engine._tsmHooked     = false
Engine._tsmSuppressFailed = false

function Engine:IsTakeoverEnabled()
    local p = Ace.db and Ace.db.profile
    return (p and p.craftingTakeover) == true
end

function Engine:IsHandsOff()
    local p = Ace.db and Ace.db.profile
    if not p or p.craftingHandsOff == nil then return true end
    return p.craftingHandsOff == true
end

function Engine:SetTakeoverEnabled(on)
    if Ace.db and Ace.db.profile then
        Ace.db.profile.craftingTakeover = on and true or false
    end
end

function Engine:ShouldTakeoverOnShow()
    local p = Ace.db and Ace.db.profile
    if p and p.craftingRememberLast then
        local last = Ace.db.char and Ace.db.char.craftingLastUI
        if last == "togpm"    then return true  end
        if last == "blizzard" then return false end
    end
    return self:IsTakeoverEnabled()
end

function Engine:_RecordLastUI(which)
    if Ace.db and Ace.db.char then Ace.db.char.craftingLastUI = which end
end

function Engine:GetOpenInfo()
    if not self._sessionOpen then return nil end

    local name, rank, max
    if self:UsesModernAPI() then
        local p = addon:GetModernOpenProfession()
        if not p then return nil end
        local Scanner = addon.Scanner
        local profId = (Scanner and (Scanner:ResolveProfessionId(p.professionName)
            or (p.parentProfessionName and Scanner:ResolveProfessionId(p.parentProfessionName))))
            or p.parentProfessionID or p.professionID
        return {
            name          = p.parentProfessionName or p.professionName,
            rank          = p.skillLevel or 0,
            max           = p.maxSkillLevel or 0,
            profId        = profId,
            isCraftWindow = false,
        }
    elseif self._isCraftWindow then
        if GetCraftDisplaySkillLine then name, rank, max = GetCraftDisplaySkillLine() end
    else
        if GetTradeSkillLine then name, rank, max = GetTradeSkillLine() end
    end
    if not name or name == "" or name == "UNKNOWN" then return nil end

    local profId = addon.Scanner and addon.Scanner:ResolveProfessionId(name) or nil
    return {
        name          = name,
        rank          = rank or 0,
        max           = max or 0,
        profId        = profId,
        isCraftWindow = self._isCraftWindow,
    }
end

function Engine:IsOpen()
    return self._sessionOpen
end

local NO_CRAFT_WINDOW = { [356] = true, [182] = true, [393] = true }

function Engine:GetKnownProfessions()
    local out, seen = {}, {}

    local function tryAdd(name, rank, max, profId)
        if not name or name == "" then return end
        profId = profId or (addon.Scanner and addon.Scanner:ResolveProfessionId(name))
        if not profId or NO_CRAFT_WINDOW[profId] or seen[profId] then return end
        seen[profId] = true
        local castName = name
        if profId == 186 then
            castName = addon.Spell.GetInfo(2656) or name
        end
        out[#out + 1] = {
            name = name, castName = castName, profId = profId,
            rank = rank or 0, max = max or 0,
        }
    end

    if GetProfessions then
        for _, idx in ipairs(addon.GetProfessionSlots()) do
            local name, _icon, rank, max, _, _, skillLine = GetProfessionInfo(idx)
            tryAdd(name, rank, max, skillLine)
        end
    end

    if #out == 0 and GetNumSkillLines then
        for i = 1, GetNumSkillLines() do
            local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
            if name and not isHeader then
                tryAdd(name, rank, maxRank, nil)
            end
        end
    end

    return out
end

function Engine:CanOpenFromCode()
    return self:HasTradeSkillAPI() and true or false
end

local OPEN_LOG_MAX = 20
Engine._openLog = Engine._openLog or {}
local LOAD_T = GetTime and GetTime() or 0

local function profName(p) return p and (p.parentProfessionName or p.professionName) or "-" end

function Engine:_LogOpenAttempt(how, skillLine)
    local now = GetTime and GetTime() or 0
    local log = self._openLog
    local sameFrame = 0
    for _, r in ipairs(log) do if r.t == now then sameFrame = sameFrame + 1 end end
    local T = C_TradeSkillUI
    local baseInfo  = T and T.GetBaseProfessionInfo and T.GetBaseProfessionInfo() or nil
    local childInfo = T and T.GetChildProfessionInfo and T.GetChildProfessionInfo() or nil
    local rec = {
        t         = now,
        how       = how or "?",
        skillLine = skillLine,
        combat    = (InCombatLockdown and InCombatLockdown()) and true or false,
        button    = _G.GetMouseButtonClicked and _G.GetMouseButtonClicked() or nil,
        mouseDown = (_G.IsMouseButtonDown and _G.IsMouseButtonDown()) and true or false,
        loaded    = (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Blizzard_Professions"))
                    and true or false,
        frameUp   = (_G.ProfessionsFrame and _G.ProfessionsFrame:IsShown()) and true or false,
        openNow   = profName(addon:GetModernOpenProfession()),
        baseId    = baseInfo and baseInfo.professionID or nil,
        childId   = childInfo and childInfo.professionID or nil,
        session   = self._sessionOpen and true or false,
        mounted   = (_G.IsMounted and _G.IsMounted()) and true or false,
        casting   = (_G.UnitCastingInfo and _G.UnitCastingInfo("player")) and true or false,
        channel   = (_G.UnitChannelInfo and _G.UnitChannelInfo("player")) and true or false,
        taxi      = (_G.UnitOnTaxi and _G.UnitOnTaxi("player")) and true or false,
        cloaked   = self._cloaked and true or false,
        sameFrame = sameFrame,
        sinceLoad = now - LOAD_T,
        first     = (self._openCount or 0) == 0,
        stack     = _G.debugstack and _G.debugstack(3, 8, 0) or nil,
    }
    self._openCount = (self._openCount or 0) + 1
    log[#log + 1] = rec
    while #log > OPEN_LOG_MAX do table.remove(log, 1) end
    local db = addon.lib and addon.lib.db and addon.lib.db.global
    if db then
        rec.at = time and time() or nil
        db.openLog = db.openLog or {}
        local saved = db.openLog
        saved[#saved + 1] = rec
        while #saved > OPEN_LOG_MAX do table.remove(saved, 1) end
    end
    return rec
end

function Engine:_FormatOpenAttempt(r)
    return ("%.3f %s line=%s base=%s child=%s open=%s first=%s load+%.0fs same=%d combat=%s btn=%s down=%s"
        .. " profUI=%s frame=%s session=%s mount=%s cast=%s chan=%s taxi=%s cloak=%s -> %s%s"):format(
        r.t, r.how, tostring(r.skillLine), tostring(r.baseId), tostring(r.childId), tostring(r.openNow),
        tostring(r.first), r.sinceLoad or -1, r.sameFrame,
        tostring(r.combat), tostring(r.button), tostring(r.mouseDown),
        tostring(r.loaded), tostring(r.frameUp), tostring(r.session),
        tostring(r.mounted), tostring(r.casting), tostring(r.channel), tostring(r.taxi), tostring(r.cloaked),
        tostring(r.result), r.blocked and (" BLOCKED(" .. r.blocked .. ")") or "")
end

local EVENT_LOG_MAX = 40
Engine._eventLog = Engine._eventLog or {}

function Engine:_LogEvent(event)
    local T = C_TradeSkillUI
    local log = self._eventLog
    log[#log + 1] = {
        t        = GetTime and GetTime() or 0,
        event    = event,
        openNow  = profName(addon:GetModernOpenProfession()),
        changing = (T and T.IsDataSourceChanging and T.IsDataSourceChanging()) and true or false,
        frameUp  = (_G.ProfessionsFrame and _G.ProfessionsFrame:IsShown()) and true or false,
        drawn    = self._drawnProf,
        tabOwned = self._tabDriven and true or false,
    }
    while #log > EVENT_LOG_MAX do table.remove(log, 1) end
    local e = log[#log]
    addon:DebugPrint(("Crafting event: %s open=%s changing=%s frame=%s drawn=%s tabOwned=%s"):format(
        e.event, tostring(e.openNow), tostring(e.changing), tostring(e.frameUp),
        tostring(e.drawn), tostring(e.tabOwned)))
end

function Engine:DumpOpenLog()
    if #self._openLog == 0 then
        addon:Print("No profession-open attempts recorded this session.")
    end
    for _, r in ipairs(self._openLog) do
        addon:Print(self:_FormatOpenAttempt(r))
        if r.stack then
            for line in r.stack:gmatch("[^\n]+") do addon:Print("    " .. line) end
        end
    end
    for _, e in ipairs(self._eventLog) do
        addon:Print(("%.3f %s open=%s changing=%s frame=%s drawn=%s tabOwned=%s"):format(
            e.t, e.event, tostring(e.openNow), tostring(e.changing), tostring(e.frameUp),
            tostring(e.drawn), tostring(e.tabOwned)))
    end
end

function Engine:_WatchProfessionCasts()
    if self._castWatch or not self:UsesModernAPI() then return end
    self._castWatch = true
    if C_SpellBook and C_SpellBook.CastSpellBookItem and hooksecurefunc then
        hooksecurefunc(C_SpellBook, "CastSpellBookItem", function(slot)
            local info = C_SpellBook.GetSpellBookItemInfo
                and C_SpellBook.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)
            Engine:_LogEvent("CastSpellBookItem " .. tostring(info and info.name or slot))
        end)
    end
end

local blockWatch = CreateFrame("Frame")
pcall(blockWatch.RegisterEvent, blockWatch, "ADDON_ACTION_BLOCKED")
pcall(blockWatch.RegisterEvent, blockWatch, "ADDON_ACTION_FORBIDDEN")
blockWatch:SetScript("OnEvent", function(_, event, who, func)
    if not (Engine._opening or tostring(func):find("OpenTradeSkill", 1, true)
            or tostring(func):find("CastSpell", 1, true)) then return end
    if who ~= addon.folder then
        if Engine._opening then
            addon:Print(("Profession open: %s for %s was blamed on %s."):format(event, tostring(func), tostring(who)))
        end
        return
    end
    local r = Engine._opening
    if not r then
        local last = Engine._openLog[#Engine._openLog]
        if last and GetTime and (GetTime() - last.t) <= 1 then r = last end
    end
    if r then r.blocked = event:gsub("ADDON_ACTION_", "") end
    addon:Print("Profession open was blocked -- please send the output of /upm opendebug. "
        .. (r and Engine:_FormatOpenAttempt(r) or ("no matching attempt for " .. tostring(func))))
end)

function Engine:ClaimNextShow()
    self._forceTakeoverOnce = true
    self._tabDriven = true
    self:EnsureTSMHook()
    self:EnsureSuppressHook()
end

local OWN_OPEN_WINDOW = 2

function Engine:_OwnOpenIsRecent()
    return self._ownOpenAt ~= nil and GetTime ~= nil and (GetTime() - self._ownOpenAt) <= OWN_OPEN_WINDOW
end

function Engine:OpenProfession(name, how)
    if not name then return end
    if not self:CanOpenFromCode() then return false end
    local skillLine
    if self:UsesModernAPI() then
        if not C_TradeSkillUI.OpenTradeSkill then return false end
        for _, p in ipairs(self:GetKnownProfessions()) do
            if p.castName == name or p.name == name then skillLine = p.profId break end
        end
        if not skillLine then return false end
    end
    if (InCombatLockdown and InCombatLockdown())
       or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        addon:Print(addon.L and addon.L["CraftCantOpenInCombat"] or "Can't open a profession in combat.")
        return false
    end
    self:ClaimNextShow()
    self._ownOpenAt = GetTime and GetTime() or nil
    if skillLine then
        local rec = self:_LogOpenAttempt(how, skillLine)
        if _G.ProfessionsFrame_LoadUI then
            pcall(_G.ProfessionsFrame_LoadUI)
        elseif C_AddOns and C_AddOns.LoadAddOn then
            pcall(C_AddOns.LoadAddOn, "Blizzard_Professions")
        end
        local wasShown = _G.ProfessionsFrame and _G.ProfessionsFrame:IsShown()
        self._opening = rec
        local ok, opened = pcall(C_TradeSkillUI.OpenTradeSkill, skillLine)
        if ok and opened and not wasShown and not rec.blocked then
            local T = C_TradeSkillUI
            local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
            if base and base.professionID ~= skillLine then
                rec.retried = true
                ok, opened = pcall(T.OpenTradeSkill, skillLine)
            end
        end
        self._opening = nil
        rec.result = (ok and tostring(opened) or ("error: " .. tostring(opened)))
            .. (rec.retried and " (asked twice)" or "")
        addon:DebugPrint("Crafting: " .. self:_FormatOpenAttempt(rec))
        if ok and opened and not rec.blocked then return true end
        self._forceTakeoverOnce, self._tabDriven = false, false
        return false, rec.blocked and "blocked" or nil
    end
    if CastSpellByName then CastSpellByName(name) end
    return true
end

Engine.DIFFICULTY_COLOR = {
    optimal = "ffff8040",
    medium  = "ffffff00",
    easy    = "ff40c040",
    trivial = "ff808080",
}

local TIER_HEX = { "ffff8040", "ffffff00", "ff40c040", "ff808080" }

function addon.FormatSkillTiers(tiers, requiredSkill, recipeId)
    if addon.IsUnanchoredDifficulty(tiers, requiredSkill, recipeId) then
        local seen = addon.TrainerSkill and addon.TrainerSkill(recipeId)
        local parts = { "|c" .. TIER_HEX[1] .. (seen and tostring(seen) or "?") .. "|r" }
        for i = 2, 4 do
            local v = tiers[i]
            if v and v > 1 then parts[#parts + 1] = "|c" .. TIER_HEX[i] .. tostring(v) .. "|r" end
        end
        return (#parts > 1 or seen) and table.concat(parts, " ") or "-"
    end
    if not tiers then
        if not requiredSkill then return "-" end
        local s = "|c" .. TIER_HEX[1] .. requiredSkill .. "|r"
        if addon.IsBorrowedValue and addon.IsBorrowedValue(recipeId, "requiredSkill") then
            s = s .. " (" .. addon.UnconfirmedText() .. ")"
        end
        return s
    end
    local parts = {}
    for i = 1, 4 do
        local v = tiers[i]
        if v then parts[#parts + 1] = "|c" .. TIER_HEX[i] .. tostring(v) .. "|r" end
    end
    return (#parts > 0) and table.concat(parts, " ") or "-"
end

local function recipeMeta(profId, rid)
    if not (profId and rid and addon.recipeDB and addon.recipeDB[profId]) then return nil end
    return addon.recipeDB[profId][addon:CanonicalRecipeId(profId, rid)]
end

local function linkColour(link)
    return link and link:match("|c(%x%x%x%x%x%x%x%x)") or nil
end

local function matsCraftable(numReagents, reagentInfo, index, fallback)
    local n = numReagents and numReagents(index) or 0
    if n == 0 then return fallback or 0 end
    local num = math.huge
    for j = 1, n do
        local _, _, need, have = reagentInfo(index, j)
        if need and need > 0 then
            num = math.min(num, math.floor((have or 0) / need))
        end
    end
    return (num == math.huge) and (fallback or 0) or num
end

local function craftWindowCraftable(index, numAvailable)
    return matsCraftable(GetCraftNumReagents, GetCraftReagentInfo, index, numAvailable)
end

local function tradeSkillCraftable(index, numAvailable)
    if numAvailable and numAvailable > 0 then return numAvailable end
    return matsCraftable(GetTradeSkillNumReagents, GetTradeSkillReagentInfo, index, numAvailable or 0)
end

function Engine:_ModernRecipeList(profId)
    local T = C_TradeSkillUI
    local groups, order = {}, {}
    for _, id in ipairs(addon:GetModernLearnedRecipeIDs()) do
        local r = T.GetRecipeInfo(id)
        if r then
            local cat = r.categoryID or 0
            if not groups[cat] then
                groups[cat] = {}
                order[#order + 1] = cat
            end
            local out = T.GetRecipeOutputItemData and T.GetRecipeOutputItemData(id)
            local link = out and out.hyperlink or nil
            local meta = recipeMeta(profId, id)
            local num = T.GetCraftableCount and T.GetCraftableCount(id) or nil
            if num == nil then
                num = math.huge
                for _, rg in ipairs(self:GetReagents(id)) do
                    if rg.need > 0 then num = math.min(num, math.floor(rg.have / rg.need)) end
                end
                if num == math.huge then num = 0 end
            end
            local g = groups[cat]
            g[#g + 1] = {
                kind = "recipe", index = id, name = r.name,
                difficulty = MODERN_DIFFICULTY[r.relativeDifficulty] or "trivial",
                num = num, recipeId = id,
                icon = r.icon, link = link, color = linkColour(link),
                requiredSkill = meta and meta.requiredSkill or nil,
                tiers = meta and meta.difficulty or nil,
                effect = meta and (addon:GetCraftedItemStatText(meta.craftedItemId) or meta.effect) or nil,
            }
        end
    end
    local list = {}
    for _, cat in ipairs(order) do
        local ci = T.GetCategoryInfo and cat ~= 0 and T.GetCategoryInfo(cat)
        if ci and ci.name and ci.name ~= "" then
            list[#list + 1] = { kind = "header", name = ci.name }
        end
        for _, e in ipairs(groups[cat]) do list[#list + 1] = e end
    end
    return list
end

function Engine:GetRecipeList()
    if not self._sessionOpen then return {} end
    local out = {}
    local profId = (self:GetOpenInfo() or {}).profId
    if self:UsesModernAPI() then return self:_ModernRecipeList(profId) end
    self._suppressUpdate = true

    if self._isCraftWindow then
        local n = GetNumCrafts and GetNumCrafts() or 0
        for i = 1, n do
            local name, _, ctype, numAvailable = GetCraftInfo(i)
            if name and name ~= "" then
                if ctype == "header" then
                    out[#out + 1] = { kind = "header", name = name }
                else
                    local link = GetCraftItemLink and GetCraftItemLink(i)
                    local rid  = link and tonumber(link:match("enchant:(%d+)")) or nil
                    local meta = recipeMeta(profId, rid)
                    out[#out + 1] = {
                        kind = "recipe", index = i, name = name,
                        difficulty = ctype, num = craftWindowCraftable(i, numAvailable), recipeId = rid,
                        icon = GetCraftIcon and GetCraftIcon(i) or nil,
                        link = link, color = linkColour(link),
                        requiredSkill = meta and meta.requiredSkill or nil,
                        tiers = meta and meta.difficulty or nil,
                        effect = meta and (addon:GetCraftedItemStatText(meta.craftedItemId) or meta.effect) or nil,
                    }
                end
            end
        end
    else
        if ExpandTradeSkillSubClass then
            for i = (GetNumTradeSkills() or 0), 1, -1 do
                local _, ttype, _, isExpanded = GetTradeSkillInfo(i)
                if ttype == "header" and not isExpanded then
                    ExpandTradeSkillSubClass(i)
                end
            end
        end
        local n = GetNumTradeSkills() or 0
        for i = 1, n do
            local name, ttype, numAvailable = GetTradeSkillInfo(i)
            if name and name ~= "" then
                if ttype == "header" or ttype == "subheader" then
                    out[#out + 1] = { kind = "header", name = name }
                else
                    local rid  = addon.Scanner and addon.Scanner:ExtractTradeSkillId(i) or nil
                    local link = GetTradeSkillItemLink and GetTradeSkillItemLink(i)
                    local meta = recipeMeta(profId, rid)
                    out[#out + 1] = {
                        kind = "recipe", index = i, name = name,
                        difficulty = ttype, num = tradeSkillCraftable(i, numAvailable), recipeId = rid,
                        icon = GetTradeSkillIcon and GetTradeSkillIcon(i) or nil,
                        link = link, color = linkColour(link),
                        requiredSkill = meta and meta.requiredSkill or nil,
                        tiers = meta and meta.difficulty or nil,
                        effect = meta and (addon:GetCraftedItemStatText(meta.craftedItemId) or meta.effect) or nil,
                    }
                end
            end
        end
    end

    self._suppressUpdate = false
    return out
end

function Engine:GetReagents(index)
    if not index then return {} end
    local out = {}
    if self:UsesModernAPI() then
        local ok, s = pcall(C_TradeSkillUI.GetRecipeSchematic, index, false)
        if not (ok and s and s.reagentSlotSchematics) then return out end
        for _, slot in ipairs(s.reagentSlotSchematics) do
            local rg = slot.reagents and slot.reagents[1]
            local itemId = rg and rg.itemID
            if itemId and slot.required ~= false
               and (slot.dataSlotType == nil or slot.dataSlotType == 1) then
                local name, link = addon.Item.GetInfo(itemId)
                out[#out + 1] = {
                    name = name, texture = addon.Item.GetIcon(itemId),
                    need = slot.quantityRequired or 0,
                    have = addon.Item.GetCount(itemId) or 0,
                    link = link, itemId = itemId,
                }
            end
        end
        return out
    end
    if self._isCraftWindow then
        local n = GetCraftNumReagents and GetCraftNumReagents(index) or 0
        for j = 1, n do
            local name, tex, need, have = GetCraftReagentInfo(index, j)
            local link = GetCraftReagentItemLink and GetCraftReagentItemLink(index, j)
            out[#out + 1] = { name = name, texture = tex, need = need or 0, have = have or 0,
                link = link, itemId = link and tonumber(link:match("item:(%d+)")) or nil }
        end
    else
        local n = GetTradeSkillNumReagents and GetTradeSkillNumReagents(index) or 0
        for j = 1, n do
            local name, tex, need, have = GetTradeSkillReagentInfo(index, j)
            local link = GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(index, j)
            out[#out + 1] = { name = name, texture = tex, need = need or 0, have = have or 0,
                link = link, itemId = link and tonumber(link:match("item:(%d+)")) or nil }
        end
    end
    return out
end

local function requirementPairs(...)
    local out = {}
    for i = 1, select("#", ...), 2 do
        local name, met = select(i, ...)
        if name and name ~= "" then
            out[#out + 1] = { name = name, met = met and true or false }
        end
    end
    return out
end

function Engine:GetRequirements(index)
    if not (index and self._sessionOpen) then return {} end
    if self:UsesModernAPI() then
        local out = {}
        local get = C_TradeSkillUI.GetRecipeRequirements
        for _, r in ipairs(get and get(index) or {}) do
            if r.name and r.name ~= "" then
                out[#out + 1] = { name = r.name, met = r.met and true or false }
            end
        end
        return out
    end
    if self._isCraftWindow then
        if not GetCraftSpellFocus then return {} end
        return requirementPairs(GetCraftSpellFocus(index))
    end
    if not GetTradeSkillTools then return {} end
    return requirementPairs(GetTradeSkillTools(index))
end

function Engine:ResolveIndex(recipeId)
    if not recipeId then return nil end
    for _, e in ipairs(self:GetRecipeList()) do
        if e.kind == "recipe" and e.recipeId == recipeId then
            return e.index
        end
    end
    return nil
end

function Engine:GetRecipeEntry(recipeId)
    if not recipeId then return nil end
    for _, e in ipairs(self:GetRecipeList()) do
        if e.kind == "recipe" and e.recipeId == recipeId then
            return e
        end
    end
    return nil
end

function Engine:Craft(recipeId, index, qty)
    if not self._sessionOpen then return end
    local liveIndex = self:ResolveIndex(recipeId) or index
    if not liveIndex then return end
    qty = math.max(1, qty or 1)
    if self._isCraftWindow then
        self:ShowDefaultUI()
        local now = GetTime and GetTime() or 0
        if now - (self._enchantNoticeAt or 0) > 8 then
            self._enchantNoticeAt = now
            addon:Print(addon.L and addon.L["CraftEnchantViaBlizzard"]
                or "Enchants are applied from Blizzard's Craft window — opened it; click Create there.")
        end
        return
    end
    if addon.CraftQueue and addon.CraftQueue.TrackCraft then
        addon.CraftQueue:TrackCraft(recipeId, qty)
    end
    if self:UsesModernAPI() then
        if C_TradeSkillUI.CraftRecipe then C_TradeSkillUI.CraftRecipe(liveIndex, qty) end
        return
    end
    if DoTradeSkill then DoTradeSkill(liveIndex, qty) end
end

local eventFrame = CreateFrame("Frame")

function Engine:AssumeCraftUILoadResponsibility()
    if not HAS_CRAFT_WINDOW or self._craftUILoadAssumed then return end
    self._craftUILoadAssumed = true

    local loadIt = (C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
    if loadIt and not addon:IsAddOnLoaded("Blizzard_CraftUI") then
        pcall(loadIt, "Blizzard_CraftUI")
    end

    if _G.CraftFrame and _G.CraftFrame.UnregisterEvent then
        _G.CraftFrame:UnregisterEvent("CRAFT_SHOW")
    end
end

function Engine:Init()
    if not self:IsHandsOff() then
        UIParent:UnregisterEvent("TRADE_SKILL_SHOW")
        if HAS_CRAFT_WINDOW then
            UIParent:UnregisterEvent("CRAFT_SHOW")
            self:AssumeCraftUILoadResponsibility()
        end
    end

    local function tryRegister(event) pcall(eventFrame.RegisterEvent, eventFrame, event) end
    eventFrame:RegisterEvent("TRADE_SKILL_SHOW")
    tryRegister("TRADE_SKILL_UPDATE")
    tryRegister("TRADE_SKILL_LIST_UPDATE")
    tryRegister("TRADE_SKILL_DATA_SOURCE_CHANGED")
    eventFrame:RegisterEvent("TRADE_SKILL_CLOSE")
    if HAS_CRAFT_WINDOW then
        tryRegister("CRAFT_SHOW")
        tryRegister("CRAFT_UPDATE")
        tryRegister("CRAFT_CLOSE")
    end
    eventFrame:SetScript("OnEvent", function(_, event) Engine:OnEvent(event) end)

    addon:DebugPrint("CraftingEngine: init (craft window:", tostring(HAS_CRAFT_WINDOW), ")")
end

function Engine:OnEvent(event)
    if self:UsesModernAPI() then
        self:_WatchProfessionCasts()
        self:EnsureSuppressHook()
        self:_LogEvent(event)
    end
    if event:find("^TRADE_SKILL_") and not self:HasTradeSkillAPI() then return end
    if event == "TRADE_SKILL_SHOW" then
        self._closePending = false
        self._tradeOpen = true
        if HAS_CRAFT_WINDOW and CloseCraft then CloseCraft() end
        self._isCraftWindow = false
        self:OnProfessionShow()

    elseif event == "CRAFT_SHOW" then
        self._closePending = false
        self._craftOpen = true
        if CloseTradeSkill then CloseTradeSkill() end
        self._isCraftWindow = true
        if self:IsPetTrainingSession() then
            self:HandOffPetTraining()
            return
        end
        self:OnProfessionShow()

    elseif event == "TRADE_SKILL_CLOSE" then
        self._tradeOpen = false
        self:ScheduleClose()

    elseif event == "CRAFT_CLOSE" then
        self._craftOpen = false
        self:ScheduleClose()

    elseif self:UsesModernAPI() and self._sessionOpen
           and (event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED") then
        local T = C_TradeSkillUI
        if T.IsDataSourceChanging and T.IsDataSourceChanging() then return end
        local now = profName(addon:GetModernOpenProfession())
        if now ~= self._drawnProf then
            self:FireUpdate()
        elseif not self._suppressUpdate then
            self:FireLiveUpdate()
        end

    elseif event == "TRADE_SKILL_UPDATE" or event == "TRADE_SKILL_LIST_UPDATE"
           or event == "CRAFT_UPDATE" then
        if self._sessionOpen and not self._suppressUpdate then self:FireLiveUpdate() end
    end
end

function Engine:ScheduleClose()
    self._closePending = true
    local function check()
        if self._closePending and not self._tradeOpen and not self._craftOpen then
            self._closePending = false
            self:OnProfessionClose()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, check)
    else
        check()
    end
end

function Engine:IsPetTrainingSession()
    if not self._isCraftWindow or not GetCraftDisplaySkillLine then return false end
    local name = GetCraftDisplaySkillLine()
    return name == nil or name == ""
end

function Engine:HandOffPetTraining()
    self._sessionOpen  = true
    self._tabDriven    = false
    self._autoOpened   = false
    self._showingDefault = true
    if not self:IsHandsOff() and UIParent_OnEvent then
        UIParent_OnEvent(UIParent, "CRAFT_SHOW")
    end
    self:FireUpdate()
end

function Engine:OnProfessionShow()
    self._sessionOpen = true

    if self:IsHandsOff() then
        local force = self._forceTakeoverOnce
        self._forceTakeoverOnce = false
        if force then
            self:ShowOurUI()
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function() self:ShowOurUI() end)
                C_Timer.After(0.1, function() self:HideForeignWindows() end)
            end
        else
            self:EnsureToggleHook()
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function() self:EnsureToggleHook() end)
            end
            self:FireUpdate()
        end
        return
    end

    self:EnsureToggleHook()

    local force = self._forceTakeoverOnce
    self._forceTakeoverOnce = false

    if not force and ((not self:ShouldTakeoverOnShow()) or self._showingDefault) then
        self:ShowDefaultUI()
        self:FireUpdate()
        return
    end

    self._tabDriven = true
    self:EnsureTSMHook()
    self:EnsureSuppressHook()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.1, function() self:HideForeignWindows() end)
    end

    self._autoOpened = true
    local ok = true
    if addon.MainWindow then
        ok = pcall(function() addon.MainWindow:Open("crafting") end)
    end
    if not ok then
        addon:DebugPrint("CraftingEngine: takeover failed — falling back to Blizzard UI")
        self._autoOpened = false
        self:ShowDefaultUI()
        return
    end
    self:_RecordLastUI("togpm")
    self:FireUpdate()
end

function Engine:OnProfessionClose()
    local wasAuto = self._autoOpened

    self._sessionOpen   = false
    self._isCraftWindow = false
    self._showingDefault = false
    self._autoOpened    = false
    self._forceTakeoverOnce = false
    self._tabDriven     = false
    self._tsmFrame      = nil
    self:HideToggleButton()
    self:_UncloakProfessionsFrame()

    if wasAuto and addon.MainWindow and addon.MainWindow.frame
       and addon.MainWindow.activeTab == "crafting" then
        addon.MainWindow:Close()
    end

    self:FireUpdate()
end

function Engine:ShowDefaultUI()
    if not self._sessionOpen then return end
    self._showingDefault = true
    self._tabDriven = false
    self:_RecordLastUI("blizzard")

    if self:UsesModernAPI() and self:_UncloakProfessionsFrame() then
        self:ShowToggleButton(_G.ProfessionsFrame)
        return
    end

    if self._autoOpened and addon.MainWindow and addon.MainWindow.frame
       and addon.MainWindow.activeTab == "crafting" then
        addon.MainWindow:Close()
        self._autoOpened = false
    end

    if UIParent_OnEvent then
        if self._isCraftWindow then
            UIParent_OnEvent(UIParent, "CRAFT_SHOW")
        else
            UIParent_OnEvent(UIParent, "TRADE_SKILL_SHOW")
        end
    end

    local frame = self._isCraftWindow and _G.CraftFrame or _G[tradeFrameName()]
    self:ShowToggleButton(frame)
end

function Engine:ShowOurUI()
    if not self._sessionOpen then return end
    self._showingDefault = false
    self._tabDriven = true
    self:EnsureTSMHook()
    self:_RecordLastUI("togpm")

    if self:UsesModernAPI() then
        self:_CloakProfessionsFrame()
    else
        self:_HideFrameSafely(self._isCraftWindow and _G.CraftFrame or _G[tradeFrameName()], true)
    end
    self:EnsureSuppressHook()
    self:HideForeignWindows()
    self:HideToggleButton()

    self._autoOpened = true
    if addon.MainWindow then addon.MainWindow:Open("crafting") end
    self:FireUpdate()
end

function Engine:_HideFrameSafely(frame, panel)
    if not (frame and frame.IsShown and frame:IsShown()) then return false end
    local prevOnHide = frame.GetScript and frame:GetScript("OnHide")
    if prevOnHide then frame:SetScript("OnHide", nil) end
    if panel and HideUIPanel then HideUIPanel(frame) else frame:Hide() end
    if prevOnHide then frame:SetScript("OnHide", prevOnHide) end
    return true
end

local function muteMouse(frame, saved)
    if frame.IsMouseEnabled then
        saved[#saved + 1] = { f = frame, mouse = frame:IsMouseEnabled(),
            wheel = frame.IsMouseWheelEnabled and frame:IsMouseWheelEnabled() }
        frame:EnableMouse(false)
        if frame.EnableMouseWheel then frame:EnableMouseWheel(false) end
    end
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do muteMouse(child, saved) end
    end
end

local function restoreMouse(saved)
    for _, s in ipairs(saved or {}) do
        s.f:EnableMouse(s.mouse and true or false)
        if s.f.EnableMouseWheel then s.f:EnableMouseWheel(s.wheel and true or false) end
    end
end

local uncloakButton, bindOwner
local function ensureUncloakButton()
    if uncloakButton then return end
    uncloakButton = CreateFrame("Button", "TOGPMShowProfessionsButton", UIParent)
    uncloakButton:Hide()
    uncloakButton:SetScript("OnClick", function() Engine:ShowDefaultUI() end)
    bindOwner = CreateFrame("Frame")
end

function Engine:IsCloaked()
    return self._cloaked and true or false
end

local function inCombatLockdown()
    return InCombatLockdown and InCombatLockdown() and true or false
end

local regenFrame
function Engine:_RestoreAfterCombat()
    restoreMouse(self._pendingMouseRestore)
    self._pendingMouseRestore = nil
    if self._pendingBindingClear and bindOwner and ClearOverrideBindings then
        ClearOverrideBindings(bindOwner)
    end
    self._pendingBindingClear = nil
    if regenFrame then regenFrame:UnregisterEvent("PLAYER_REGEN_ENABLED") end
    self:_LogEvent("ProfessionsFrame mouse restored after combat")
end

function Engine:_DeferUntilCombatEnds(mouse, clearBindings)
    if mouse then
        local pending = self._pendingMouseRestore or {}
        for _, s in ipairs(mouse) do pending[#pending + 1] = s end
        self._pendingMouseRestore = pending
    end
    if clearBindings then self._pendingBindingClear = true end
    if not regenFrame then
        regenFrame = CreateFrame("Frame")
        regenFrame:SetScript("OnEvent", function() Engine:_RestoreAfterCombat() end)
    end
    regenFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
end

function Engine:_CloakProfessionsFrame()
    local f = _G.ProfessionsFrame
    if not (f and f:IsShown()) or self._cloaked then return false end
    if inCombatLockdown() then return false end
    if self._pendingMouseRestore then self:_RestoreAfterCombat() end
    self._cloakSaved = { alpha = f:GetAlpha(), mouse = {} }
    f:SetAlpha(0)
    muteMouse(f, self._cloakSaved.mouse)
    self._cloaked = true
    if SetOverrideBindingClick and GetBindingKey then
        ensureUncloakButton()
        self._pendingBindingClear = nil
        for _, key in ipairs({ GetBindingKey("TOGGLEPROFESSIONBOOK") }) do
            SetOverrideBindingClick(bindOwner, false, key, "TOGPMShowProfessionsButton")
        end
    end
    self:_LogEvent("ProfessionsFrame cloaked")
    return true
end

function Engine:_UncloakProfessionsFrame()
    if not self._cloaked then return false end
    self._cloaked = false
    local f, saved = _G.ProfessionsFrame, self._cloakSaved
    self._cloakSaved = nil
    local combat = inCombatLockdown()
    if f then
        f:SetAlpha(saved and saved.alpha or 1)
        if combat then
            self:_DeferUntilCombatEnds(saved and saved.mouse, false)
        else
            restoreMouse(saved and saved.mouse)
        end
    end
    if bindOwner and ClearOverrideBindings then
        if combat then
            self:_DeferUntilCombatEnds(nil, true)
        else
            ClearOverrideBindings(bindOwner)
        end
    end
    self:_LogEvent(combat and "ProfessionsFrame uncloaked in combat: mouse restore deferred"
        or "ProfessionsFrame uncloaked")
    return true
end

function Engine:OnMainWindowClosed()
    if not self._cloaked then return end
    local f = _G.ProfessionsFrame
    self:_UncloakProfessionsFrame()
    if f and f:IsShown() and HideUIPanel and not inCombatLockdown() then HideUIPanel(f) end
end

function Engine:_SessionStillLive()
    if not self._sessionOpen then return false end
    if self._isCraftWindow then
        return (GetCraftDisplaySkillLine and GetCraftDisplaySkillLine()) ~= nil
    end
    if self:UsesModernAPI() then return addon:GetModernOpenProfession() ~= nil end
    return (GetTradeSkillLine and GetTradeSkillLine()) ~= nil
end

function Engine:HideForeignWindows()
    if not (self._tabDriven and self._sessionOpen) then return end

    self:_HideFrameSafely(_G.TradeSkillFrame, true)
    self:_CloakProfessionsFrame()
    if HAS_CRAFT_WINDOW then self:_HideFrameSafely(_G.CraftFrame, true) end

    if self._tsmFrame and not self._tsmSuppressFailed then
        if self:_HideFrameSafely(self._tsmFrame, false) and not self:_SessionStillLive() then
            self._tsmSuppressFailed = true
            addon:DebugPrint("CraftingEngine: hiding TSM's crafting window closed the session — suppression disabled")
        end
    end
end

function Engine:EnsureSuppressHook()
    for _, name in ipairs({ "TradeSkillFrame", "CraftFrame", "ProfessionsFrame" }) do
        local frame = _G[name]
        if frame and not self._suppressHooked[frame] then
            self._suppressHooked[frame] = true
            frame:HookScript("OnShow", function()
                if name == "ProfessionsFrame" then Engine:_LogEvent("ProfessionsFrame OnShow") end
                if not Engine._tabDriven then return end
                if name == "ProfessionsFrame" then
                    if Engine:_OwnOpenIsRecent() then
                        Engine:_CloakProfessionsFrame()
                    else
                        Engine._tabDriven = false
                        Engine:_LogEvent("ProfessionsFrame shown by the player: claim released")
                    end
                    return
                end
                if C_Timer and C_Timer.After then
                    C_Timer.After(0, function() Engine:HideForeignWindows() end)
                else
                    Engine:HideForeignWindows()
                end
            end)
        end
    end
end

function Engine:EnsureTSMHook()
    if self._tsmHooked then return end
    if not (TSM_API and TSM_API.RegisterUICallback) then return end
    local ok = pcall(TSM_API.RegisterUICallback, "CRAFTING", "TOGProfessionMaster:CraftingTab",
        function(shown, frame)
            Engine._tsmFrame = shown and frame or nil
            if not shown then return end
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function() Engine:HideForeignWindows() end)
            end
        end)
    self._tsmHooked = ok and true or false
    if not ok then addon:DebugPrint("CraftingEngine: TSM_API.RegisterUICallback failed") end
end

function Engine:ShowToggleButton(frame)
    if not frame then return end
    local b = self._toggleBtn
    if not b then
        b = CreateFrame("Button", "TOGPMCraftBackButton", frame, "UIPanelButtonTemplate")
        b:SetSize(72, 18)
        b:SetText("|c" .. (addon.BrandColor or "ffFF8000") .. "UPM|r")
        b:SetScript("OnClick", function() Engine:ShowOurUI() end)
        self._toggleBtn = b
    end
    b:SetParent(frame)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", frame, "TOPLEFT", 72, -14)
    b:SetFrameStrata("HIGH")
    b:Show()
end

function Engine:HideToggleButton()
    if self._toggleBtn then self._toggleBtn:Hide() end
end

function Engine:EnsureToggleHook()
    for _, name in ipairs({ "TradeSkillFrame", "CraftFrame", "ProfessionsFrame" }) do
        local frame = _G[name]
        if frame and not self._hookedFrames[frame] then
            self._hookedFrames[frame] = true
            frame:HookScript("OnShow", function() Engine:ShowToggleButton(frame) end)
            if frame:IsShown() then self:ShowToggleButton(frame) end
        end
    end
end

function Engine:FireUpdate()
    if self:UsesModernAPI() then
        self._drawnProf = profName(addon:GetModernOpenProfession())
    end
    if addon.CraftingTab and addon.CraftingTab.OnSessionChanged then
        addon.CraftingTab:OnSessionChanged()
    end
end

function Engine:FireLiveUpdate()
    if addon.CraftingTab and addon.CraftingTab.OnLiveRefresh then
        addon.CraftingTab:OnLiveRefresh()
    end
end

hooksecurefunc(Ace, "OnEnable", function(_self)
    Engine:Init()
end)
