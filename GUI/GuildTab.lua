local _, addon = ...
local AceGUI = LibStub("AceGUI-3.0")
local L      = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local GuildTab = {}
addon.GuildTab = GuildTab

GuildTab.WINDOW_SIZE = { minWidth = 720, minHeight = 500 }

local NAME_W  = 320
local COUNT_W = 80

local SPEC_PARENT = {
    [17039] = 9787,
    [17040] = 9787,
    [17041] = 9787,
}

local function countSet(t) return addon.UI.Count(t) end

local ALWAYS_SHOW_PROFS = {}
do
    local function add(p)
        if (not addon.IsProfessionAvailable) or addon.IsProfessionAvailable(p) then
            ALWAYS_SHOW_PROFS[#ALWAYS_SHOW_PROFS + 1] = p
        end
    end
    for p in pairs(addon.CRAFTING_PROFS or {}) do add(p) end
    add(182); add(393); add(356)
    if addon.isCata or addon.isMoP or addon.isRetail then add(794) end
end

local ALL_SPECS = {}
do
    if addon.isVanilla or addon.isTBC or addon.isWrath then
        ALL_SPECS[202] = { 20219, 20222 }
        ALL_SPECS[165] = { 10656, 10658, 10660 }
        ALL_SPECS[164] = { 9788, 9787, 17039, 17040, 17041 }
    end
    if addon.isTBC or addon.isWrath then
        ALL_SPECS[171] = { 28672, 28675, 28677 }
        ALL_SPECS[197] = { 26797, 26798, 26801 }
    end
end

---@type { text: string, rawText: string|nil, minSkill: integer|nil, maxSkill: integer|nil, member: string|nil }
GuildTab._filter = { text = "", rawText = nil, minSkill = nil, maxSkill = nil, member = nil }

local function rgb(hex)
    hex = hex or "ffffffff"
    return { tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255,
             tonumber(hex:sub(7, 8), 16) / 255 }
end

function GuildTab:IsFiltering()
    local f = self._filter
    return f.text ~= "" or f.minSkill ~= nil or f.maxSkill ~= nil
end

function GuildTab:SkillCap()
    if addon.SKILL_CAP then return addon.SKILL_CAP end
    local best = 0
    local gdb = addon:GetGuildDb()
    for _, profs in pairs(gdb and gdb.skills or {}) do
        for _, sk in pairs(profs) do
            local m = tonumber(sk.skillMax)
            if m and m > best then best = m end
        end
    end
    return best > 0 and best or 100
end

local function memberSkill(charKey, profId)
    local gdb = addon:GetGuildDb()
    local sk = gdb and gdb.skills and gdb.skills[charKey] and gdb.skills[charKey][profId]
    local rank = sk and tonumber(sk.skillRank)
    if rank and rank > 0 then return rank end
    return nil
end

local function textHit(label, text)
    return label ~= nil and addon.SearchFold(label):find(text, 1, true) ~= nil
end

function GuildTab:NameMatches(charKey)
    local text = self._filter.text
    if text == "" then return true end
    if self._filter.member then return charKey == self._filter.member end
    local function hit(ck) return textHit(ck:match("^(.-)%-") or ck, text) end
    if hit(charKey) then return true end
    if addon:IsMyCharacter(charKey) and textHit(L["You"], text) then return true end
    local gdb  = addon:GetGuildDb()
    local alts = gdb and gdb.altGroups and gdb.altGroups[charKey]
    for _, altCk in ipairs(alts or {}) do
        if hit(altCk) then return true end
    end
    return false
end

function GuildTab:MemberPasses(charKey, profId)
    local f = self._filter
    if f.minSkill or f.maxSkill then
        local rank = memberSkill(charKey, profId)
        if not rank then return false end
        if f.minSkill and rank < f.minSkill then return false end
        if f.maxSkill and rank > f.maxSkill then return false end
    end
    return true
end

function GuildTab:BuildCounts()
    local gdb = addon:GetGuildDb()

    local members = {}
    local function addMember(profId, charKey)
        if not self:MemberPasses(charKey, profId) then return end
        local set = members[profId]
        if not set then set = {}; members[profId] = set end
        set[charKey] = true
    end

    local inferred = {}
    local function noteInferred(profId, charKey, spec)
        local m = inferred[profId]
        if not m then m = {}; inferred[profId] = m end
        if not m[charKey] or SPEC_PARENT[spec] then m[charKey] = spec end
    end

    local scopeMemo = {}
    local function inScope(charKey)
        local v = scopeMemo[charKey]
        if v == nil then
            v = addon:IsInCurrentGuildScope(charKey) and true or false
            scopeMemo[charKey] = v
        end
        return v
    end
    if gdb then
        if gdb.skills then
            for charKey, profs in pairs(gdb.skills) do
                if inScope(charKey) then
                    for profId in pairs(profs) do addMember(profId, charKey) end
                end
            end
        end
        if gdb.recipes then
            for profId, recps in pairs(gdb.recipes) do
                local profMeta = addon.recipeDB and addon.recipeDB[profId]
                for recipeId, rd in pairs(recps) do
                    if rd.crafters then
                        local meta = profMeta and profMeta[recipeId]
                        local req  = meta and meta.requiredSpec
                        for charKey in pairs(rd.crafters) do
                            if inScope(charKey) then
                                addMember(profId, charKey)
                                if req then noteInferred(profId, charKey, req) end
                            end
                        end
                    end
                end
            end
        end
    end

    for _, profId in ipairs(ALWAYS_SHOW_PROFS) do
        if not members[profId] then members[profId] = {} end
    end

    local specs    = gdb and gdb.specializations
    local out      = {}
    local allChars = {}
    for profId, set in pairs(members) do
        local total  = 0
        local bySpec = {}
        local noSpec = {}
        for charKey in pairs(set) do
            total = total + 1
            allChars[charKey] = true
            local specSpell = specs and specs[charKey] and specs[charKey][profId]
            if not specSpell then
                specSpell = inferred[profId] and inferred[profId][charKey]
            end
            if specSpell then
                local b = bySpec[specSpell]
                if not b then b = {}; bySpec[specSpell] = b end
                b[charKey] = true
            else
                noSpec[charKey] = true
            end
        end

        local specList = {}
        for specSpell, memberSet in pairs(bySpec) do
            specList[#specList + 1] = {
                key       = specSpell,
                name      = addon.Spell.GetInfo(specSpell) or ("Spell " .. specSpell),
                count     = countSet(memberSet),
                memberSet = memberSet,
            }
        end
        local canon = ALL_SPECS[profId]
        if canon then
            local present = {}
            for _, e in ipairs(specList) do present[e.key] = true end
            for _, specSpell in ipairs(canon) do
                if not present[specSpell] then
                    specList[#specList + 1] = {
                        key       = specSpell,
                        name      = addon.Spell.GetInfo(specSpell) or ("Spell " .. specSpell),
                        count     = 0,
                        memberSet = {},
                    }
                end
            end
        end
        table.sort(specList, function(a, b) return a.name < b.name end)
        local noSpecCount = countSet(noSpec)
        if #specList > 0 and noSpecCount > 0 then
            specList[#specList + 1] = {
                key       = "unspec",
                name      = L["GuildUnspecialized"],
                count     = noSpecCount,
                memberSet = noSpec,
            }
        end

        out[#out + 1] = {
            profId    = profId,
            name      = addon.PROF_NAMES[profId] or ("Profession " .. profId),
            total     = total,
            specs     = specList,
            memberSet = set,
        }
    end
    table.sort(out, function(a, b) return a.name < b.name end)

    local totalChars = 0
    for _ in pairs(allChars) do totalChars = totalChars + 1 end
    return out, totalChars
end

function GuildTab:BuildMemberList(memberSet, profId)
    local GuildRoster = addon.Scanner and addon.Scanner.GuildRoster
    local gdb         = addon:GetGuildDb()
    local myKey       = addon:GetCharacterKey()
    local objs = {}
    for ck in pairs(memberSet) do
        local shortName = ck:match("^(.-)%-") or ck
        local isYou     = addon:IsMyCharacter(ck)
        local online, displayName
        if isYou then
            online      = true
            displayName = (ck == myKey) and L["You"]
                          or (L["You"] .. " (" .. shortName .. ")")
        else
            online      = (GuildRoster and GuildRoster:IsOnline(ck)) or false
            displayName = addon:CharDisplayName(ck)
            if not online and gdb and gdb.altGroups and gdb.altGroups[ck] then
                for _, altCk in ipairs(gdb.altGroups[ck]) do
                    if altCk ~= ck and GuildRoster and GuildRoster:IsOnline(altCk) then
                        displayName = addon:CharDisplayName(altCk) .. " (" .. shortName .. ")"
                        online = true
                        break
                    end
                end
            end
            displayName = displayName .. addon:CharGuildSuffix(ck)
        end
        local skillText = ""
        local sk = profId and gdb and gdb.skills and gdb.skills[ck] and gdb.skills[ck][profId]
        if sk and sk.skillRank and sk.skillRank > 0 then
            local cap = math.max(sk.skillRank, addon.SKILL_CAP or sk.skillMax or sk.skillRank)
            skillText = " |cff888888(" .. sk.skillRank .. "/" .. cap .. ")|r"
        end
        objs[#objs + 1] = { name = displayName, online = online, isYou = isYou, skillText = skillText,
                            charKey = ck }
    end
    table.sort(objs, function(a, b)
        if a.online ~= b.online then return a.online end
        return a.name < b.name
    end)
    return objs
end

function GuildTab:Update()
    local data, totalChars = self:BuildCounts()

    if addon.MainWindow and addon.MainWindow.SetStatusText then
        addon.MainWindow:SetStatusText("|c" .. (addon.BrandColor or "ffFF8000")
            .. string.format(L["GuildTabChars"], totalChars) .. "|r")
    end

    local tree = self:BuildTree(data)
    if #tree == 0 and self:IsFiltering() then
        tree[1] = { key = "nomatch", label = L["GuildNoMatches"], color = rgb("ff888888") }
    end
    self:SetTree(tree)
    return data
end

function GuildTab:DrawFilterBar(parent)
    local bar = AceGUI:Create("SimpleGroup")
    bar:SetFullWidth(true)
    bar:SetLayout("Flow")
    parent:AddChild(bar)

    local f = self._filter
    local token = {}
    self._drawToken = token
    if addon.W then
        addon.W:OnWidgetRelease(bar, "togpm:guildFilter", function()
            if self._drawToken == token then self._drawToken = nil end
        end)
    end
    addon.GUI.ToolbarSearch(bar, {
        width       = 260,
        aligned     = true,
        text        = f.rawText or "",
        placeholder = L["GuildSearchPlaceholder"],
        tipTitle    = L["GuildSearchPlaceholder"],
        tipBody     = L["GuildSearchTip"],
        debounce    = 0.2,
        onChanged   = function(text)
            if (text or "") ~= (f.rawText or "") then f.member = nil end
            f.rawText = text or ""
            f.text = addon.SearchFold(strtrim(f.rawText))
            if self._drawToken == token then self:Update() end
        end,
    })

    local cap = self:SkillCap()
    local function skillStepper(key, label, field, default)
        return addon.GUI.ToolbarStepper(self, key, bar, {
            label    = label,
            width    = 130,
            min      = 1,
            max      = cap,
            value    = f[field] or default,
            tipTitle = label,
            tipBody  = string.format(L["GuildSkillTip"], cap),
            onChange = function(v)
                f[field] = (v ~= default) and v or nil
                if self._drawToken == token then self:Update() end
            end,
        })
    end
    local _, minRec = skillStepper("minSkill", L["GuildMinSkill"], "minSkill", 1)
    local _, maxRec = skillStepper("maxSkill", L["GuildMaxSkill"], "maxSkill", cap)
    local minStep = minRec and minRec.stepper
    if minStep and f.minSkill == nil and minStep:GetValue() ~= 1
       and not (minStep.edit and minStep.edit:HasFocus()) then
        minStep:SetValue(1)
    end
    local step = maxRec and maxRec.stepper
    if step and f.maxSkill == nil and step:GetValue() ~= cap
       and not (step.edit and step.edit:HasFocus()) then
        step:SetValue(cap)
    end
end

function GuildTab:FillContent(scroll)
    local data = self:Update()
    self._drawnEmpty = (#data == 0 and not self:IsFiltering())

    if self._drawnEmpty then
        local empty = AceGUI:Create("Label")
        empty:SetFullWidth(true)
        empty:SetText(L["GuildTabEmpty"])
        scroll:AddChild(empty)
        return
    end

    local hdr = AceGUI:Create("SimpleGroup")
    hdr:SetFullWidth(true)
    hdr:SetLayout("Flow")
    scroll:AddChild(hdr)
    local nameW, countW = self:ColumnWidths()
    addon.GUI.MakeColumnHeader({
        parent = hdr, width = nameW, label = L["GuildColProfession"],
        tooltipTitle = L["GuildColProfession"], tooltipDesc = L["GuildColProfessionDesc"],
    })
    addon.GUI.MakeColumnHeader({
        parent = hdr, width = countW, label = L["GuildColCount"], justify = "CENTER",
        tooltipTitle = L["GuildColCount"], tooltipDesc = L["GuildColCountDesc"],
    })
end

function GuildTab:BuildTree(data)
    local filtering = self:IsFiltering()
    local cOnline  = rgb(addon.ColorOnline  or "ffffffff")
    local cOffline = rgb(addon.ColorOffline or "ff888888")
    local cYou     = rgb(addon.ColorYou     or addon.BrandColor or "ffFF8000")
    local DIM, DIMMER, SPEC = rgb("ff888888"), rgb("ff666666"), rgb("ffaaaaaa")

    local function members(memberSet, profId)
        local out = {}
        for _, m in ipairs(self:BuildMemberList(memberSet, profId)) do
            local charKey = m.charKey
            out[#out + 1] = {
                label   = m.name .. (m.skillText or ""),
                color   = m.isYou and cYou or (m.online and cOnline or cOffline),
                onClick = charKey and function() self:OpenInProfessions(charKey, profId) end,
                tooltip = charKey and { L["GuildMemberClickTip"], L["GuildMemberClickDesc"] },
            }
        end
        return out
    end

    local text = self._filter.text
    local labelText = not self._filter.member
    local function nameSubset(memberSet)
        if text == "" then return memberSet, countSet(memberSet) end
        local kept, n = {}, 0
        for ck in pairs(memberSet or {}) do
            if self:NameMatches(ck) then kept[ck] = true; n = n + 1 end
        end
        return kept, n
    end

    local tree = {}
    for _, prof in ipairs(data) do
        local profHit = text == "" or (labelText and textHit(prof.name, text))
        local total = prof.total
        local node = { key = prof.profId, label = prof.name }
        if prof.total == 0 then
            node.color = DIM
        elseif #prof.specs > 0 then
            node.children = {}
            local kept = 0
            for _, spec in ipairs(prof.specs) do
                local set, count = spec.memberSet or {}, spec.count
                if not (profHit or (labelText and textHit(spec.name, text))) then
                    set, count = nameSubset(set)
                end
                local s = { key = spec.key, label = spec.name, valueText = tostring(count) }
                if count > 0 then
                    s.color, s.children = SPEC, members(set, prof.profId)
                else
                    s.color = DIMMER
                end
                if count > 0 or not filtering then
                    node.children[#node.children + 1] = s
                end
                kept = kept + count
            end
            if not profHit then total = kept end
        elseif prof.memberSet then
            local set = prof.memberSet
            if not profHit then set, total = nameSubset(set) end
            node.children = members(set, prof.profId)
        end
        node.valueText = tostring(total)
        if total > 0 or not filtering then
            tree[#tree + 1] = node
        end
    end
    return tree
end

function GuildTab:SetTree(tree)
    if not self._list then return end
    self._tree = tree
    self._list:SetData(tree)
    local searching = self._filter.text ~= ""
    if searching and not self._expandedBySearch then
        self._list:SetAllExpanded(true)
    elseif not searching and self._expandedBySearch then
        self._list:SetAllExpanded(false)
    end
    self._expandedBySearch = searching
end

function GuildTab:NeedsRelayoutHook()
    local minor = LibStub.minors and LibStub.minors["LibAceGUIWidgets-1.0"]
    return not (minor and minor >= 42)
end

function GuildTab:ColumnWidths()
    local W = addon.W
    if W and W.ScaledSize then
        return W:ScaledSize(NAME_W), W:ScaledSize(COUNT_W)
    end
    return NAME_W, COUNT_W
end

function GuildTab:Draw(container)
    self._container = container
    local W = addon.W
    if W and W.OnScaleChanged and not self._scaleHooked then
        self._scaleHooked = true
        W:OnScaleChanged(GuildTab, function()
            local mw = addon.MainWindow
            if mw and mw.activeTab == "guild" and mw.frame then mw:Refresh() end
        end)
    end
    container:SetLayout("Flow")

    local top = AceGUI:Create("SimpleGroup")
    top:SetFullWidth(true)
    top:SetLayout("List")
    container:AddChild(top)

    local host = AceGUI:Create("SimpleGroup")
    host:SetFullWidth(true)
    host:SetFullHeight(true)
    host:SetLayout("Fill")
    container:AddChild(host)

    if addon.W then
        if not self._list then
            local list = addon.W:CreateExpandableList(host.content, {
                indent      = 14,
                valueColumn = { offset = NAME_W, width = COUNT_W, justify = "CENTER" },
            })
            self._list = list
            if self:NeedsRelayoutHook() and list.box and list.box.scroll and list._relayout then
                list.box.scroll:HookScript("OnSizeChanged", function() list._relayout() end)
            end
        end
        local frame = self._list.frame
        frame:SetParent(host.content)
        frame:ClearAllPoints()
        frame:SetAllPoints(host.content)
        frame:Show()
        addon.W:AttachRawFrames(host, frame)
    end

    self:DrawFilterBar(top)
    self:FillContent(top)
    container:DoLayout()
end

function GuildTab:RefreshInPlace()
    local list = self._list
    if not (list and list.frame and list.frame:IsShown()) then return false end
    if list.frame:GetParent() == UIParent then return false end
    local data = self:Update()
    local empty = (#data == 0 and not self:IsFiltering())
    return empty == (self._drawnEmpty == true)
end

function GuildTab:FocusMember(charKey)
    local f = self._filter
    f.member   = charKey
    f.rawText  = charKey:match("^(.-)%-") or charKey
    f.text     = addon.SearchFold(f.rawText)
    f.minSkill, f.maxSkill = nil, nil
end

function GuildTab:OpenInProfessions(charKey, profId)
    if not (addon.BrowserTab and addon.MainWindow) then return end
    addon.BrowserTab:FocusCrafter(charKey, profId)
    addon.MainWindow:SelectTab("browser")
end

function GuildTab:Refresh()
    if not self._container then return end
    self._container:ReleaseChildren()
    self:Draw(self._container)
end
