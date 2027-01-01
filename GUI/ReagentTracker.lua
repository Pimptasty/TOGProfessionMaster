local _, addon = ...
local Ace = addon.lib
local L   = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local RT = {}
addon.ReagentTracker = RT

local WIN_W   = 320
local ROW_H   = 16
local ICON_SZ = 13
local HDR_H   = 20
local COUNT_W = 90
local BANK_W  = 58
local BG_ALPHA = 0.5

function RT:GetPlayerBagCount(itemId)
    local total = 0
    for bag = 0, addon:GetNumBagSlots() do
        for slot = 1, addon:GetContainerNumSlots(bag) do
            local info = addon:GetContainerItemInfo(bag, slot)
            if info then
                local id = info.itemID or info.itemId
                if id == itemId then
                    total = total + (info.stackCount or 1)
                end
            end
        end
    end
    local bank = Ace.db.char.bankCounts
    if bank and bank[itemId] then total = total + bank[itemId] end
    local mail = Ace.db.char.mailCounts
    if mail and mail[itemId] then total = total + mail[itemId] end
    return total
end

function RT:BuildReagentList()
    local sl   = Ace.db.char.shoppingList
    local byId = {}
    for _, entry in pairs(sl) do
        local qty = entry.quantity or 1
        for _, r in ipairs(entry.reagents or {}) do
            local rId = r.itemLink and tonumber(r.itemLink:match("item:(%d+)"))
                     or (r.itemId and r.itemId > 0 and r.itemId or nil)
            if rId then
                if not byId[rId] then
                    byId[rId] = { id = rId, name = r.name or "", itemLink = r.itemLink, need = 0 }
                end
                byId[rId].need = byId[rId].need + (r.count or 1) * qty
            end
        end
    end
    local list = {}
    for _, v in pairs(byId) do table.insert(list, v) end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function RT:CountText(entry)
    local have, need, bank = entry.have or 0, entry.need or 0, entry.bank or 0
    local total = have + bank
    local col
    if have >= need then       col = "|cff00ff00"
    elseif total >= need then  col = "|cffffff00"
    elseif total > 0 then      col = "|cffff8800"
    else                       col = "|cffff4444"
    end
    local bankText = bank > 0 and (" |cff88ccff+" .. bank .. "|r") or ""
    return col .. have .. "|r/" .. need .. bankText
end

function RT:IconFor(entry)
    return (select(10, addon.Item.GetInfo(entry.id)))
end

function RT:BuildList()
    local host = CreateFrame("Frame", nil, self.frame)
    host:SetPoint("TOPLEFT",  self.frame, "TOPLEFT",  0, -HDR_H)
    host:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", 0, -HDR_H)
    host:SetHeight(ROW_H)
    self._host = host

    self._list = addon.W.RowList:New(host, {
        rowHeight      = ROW_H,
        hoverHighlight = true,
        fitContent     = true,
        onHeightChanged = function(_, h)
            local _, wMinor = LibStub("LibAceGUIWidgets-1.0", true)
            self._listH = h
            host:SetHeight(h + (((wMinor or 0) < 44) and 1 or 0))
            if self.frame then self.frame:SetHeight(HDR_H + h + 6) end
        end,
        columns = {
            { key = "icon", width = ICON_SZ + 4, iconSize = ICON_SZ, iconTexCoord = true,
              sortable = false,
              icon = function(e) return RT:IconFor(e) end },
            { key = "name", sortable = false,
              format = function(value, e)
                  local hex = e.itemLink and e.itemLink:match("|c(ff%x%x%x%x%x%x)|H") or "ffffffff"
                  return "|c" .. hex .. (value or "") .. "|r"
              end },
            { key = "bankBtn", width = BANK_W, button = true, sortable = false,
              show = function(e) return (e.bank or 0) > 0 end,
              text = function(e) return addon.Bank.ButtonText(e.id) end,
              tip  = function(e)
                  local body = L["TooltipBankDescGeneric"]
                  local status = addon.Bank.StatusText(e.id)
                  if status then body = body .. "\n\n" .. status end
                  return L["TooltipBankTitle"], body
              end,
              onClick = function(e) addon.Bank.ShowRequestDialog(e.id, e.name, e.itemLink) end },
            { key = "count", width = COUNT_W, align = "RIGHT", sortable = false,
              format = function(_, e) return RT:CountText(e) end },
        },
        onRowEnter = function(e, _, _, rowFrame)
            if not e.itemLink then return end
            addon.Tooltip.Owner(rowFrame)
            addon.ItemLink.SetItem(GameTooltip, e.itemLink)
            GameTooltip:Show()
        end,
        onRowLeave = function()
            addon.ItemLink.EndHover(GameTooltip)
            GameTooltip:Hide()
        end,
        onRowClick = function(e, _, _, button)
            if button == "LeftButton" then addon.ItemLink.Click(e.itemLink) end
        end,
    })
end

function RT:Refresh()
    if not self.frame or not self.frame:IsShown() then return end

    if self:State().collapsed then
        self._emptyLbl:Hide()
        self._host:Hide()
        self.frame:SetHeight(HDR_H)
        return
    end

    local list = self:BuildReagentList()
    for _, item in ipairs(list) do
        item.have = self:GetPlayerBagCount(item.id)
        item.bank = addon.Bank and addon.Bank.GetStock(item.id) or 0
        item.count = item.have
    end

    if #list == 0 then
        self._emptyLbl:Show()
        self._host:Hide()
        self.frame:SetHeight(HDR_H + ROW_H + 8)
        return
    end
    self._emptyLbl:Hide()
    self._host:Show()
    self._list:SetData(list, true)
    self.frame:SetHeight(HDR_H + (self._listH or ROW_H) + 6)
end

function RT:State()
    local char = Ace.db.char
    char.frames = char.frames or {}
    local st = char.frames.reagentTracker
    if not st then st = {}; char.frames.reagentTracker = st end
    return st
end

function RT:PinTop()
    local f = self.frame
    local left, top = f and f:GetLeft(), f and f:GetTop()
    if not (left and top) then return end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    local st = self:State()
    st.point, st.relPoint, st.x, st.y = "TOPLEFT", "BOTTOMLEFT", left, top
end

function RT:GetScale()
    local s = tonumber(Ace.db.profile.trackerScale) or 1
    if s < 0.5 then s = 0.5 elseif s > 1.5 then s = 1.5 end
    return s
end

function RT:GetOpacity()
    local a = tonumber(Ace.db.profile.trackerOpacity) or 1
    if a < 0 then a = 0 elseif a > 1 then a = 1 end
    return a
end

function RT:ApplyScale()
    local f = self.frame
    if not f then return end
    local new = self:GetScale()
    local old = f:GetScale()
    if old == new then return end
    local left, top = f:GetLeft(), f:GetTop()
    f:SetScale(new)
    if left and top then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / new, top * old / new)
        self:PinTop()
    end
end

function RT:ApplyOpacity()
    if self._bg then self._bg:SetColorTexture(0, 0, 0, BG_ALPHA * self:GetOpacity()) end
end

function RT:Build()
    local f = CreateFrame("Frame", "TOGPMReagentTracker", UIParent)
    f:SetWidth(WIN_W)
    f:SetHeight(200)
    f:SetMovable(true)
    if f.SetDontSavePosition then f:SetDontSavePosition(true) end
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetFrameStrata("HIGH")
    f:SetScale(self:GetScale())
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    self._bg = bg
    self:ApplyOpacity()
    f:SetScript("OnDragStart", function(fr) fr:StartMoving() end)
    f:SetScript("OnDragStop", function(fr)
        fr:StopMovingOrSizing()
        self:PinTop()
    end)

    local saved = self:State()
    if saved.point then
        f:SetPoint(saved.point, UIParent, saved.relPoint, saved.x, saved.y)
    else
        f:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
    end

    self.frame = f
    if saved.point ~= "TOPLEFT" then self:PinTop() end

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -3)
    title:SetText("|c" .. (addon.BrandColor or "ffFF8000") .. "Reagent Tracker|r")

    local closeBtn = CreateFrame("Button", nil, f)
    closeBtn:SetSize(16, 16)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    local closeLbl = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    closeLbl:SetAllPoints()
    closeLbl:SetJustifyH("CENTER")
    closeLbl:SetText("|cFFFF4444x|r")
    closeBtn:SetScript("OnClick", function() self:Close() end)

    local minBtn = CreateFrame("Button", nil, f)
    minBtn:SetSize(16, 16)
    minBtn:SetPoint("RIGHT", closeBtn, "LEFT", -2, 0)
    local minLbl = minBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    minLbl:SetAllPoints()
    minLbl:SetJustifyH("CENTER")
    minBtn:SetScript("OnClick", function() self:ToggleCollapsed() end)
    self._minLbl = minLbl
    self:PaintMinButton()

    local emptyLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    emptyLbl:SetPoint("TOPLEFT",  f, "TOPLEFT",  4, -HDR_H)
    emptyLbl:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -HDR_H)
    emptyLbl:SetText("|cffaaaaaa(shopping list is empty)|r")
    emptyLbl:SetJustifyH("LEFT")
    emptyLbl:Hide()
    self._emptyLbl = emptyLbl

    self:BuildList()
end

function RT:Open()
    if not self.frame then self:Build() end
    self:State().shown = true
    self.frame:Show()
    self:Refresh()
end

function RT:Close()
    self:State().shown = nil
    if self.frame then self.frame:Hide() end
end

function RT:PaintMinButton()
    if self._minLbl then
        self._minLbl:SetText("|cffffffff" .. (self:State().collapsed and "+" or "-") .. "|r")
    end
end

function RT:ToggleCollapsed()
    if self.frame and self.frame:GetPoint() ~= "TOPLEFT" then self:PinTop() end
    local st = self:State()
    st.collapsed = (not st.collapsed) or nil
    self:PaintMinButton()
    self:Refresh()
end

function RT:Restore()
    if self:State().shown and not (self.frame and self.frame:IsShown()) then
        self:Open()
    end
end

function RT:Toggle()
    if self.frame and self.frame:IsShown() then
        self:Close()
    else
        self:Open()
    end
end

function RT:QueueRefresh()
    if self._refreshTimer then self._refreshTimer:Cancel() end
    self._refreshTimer = C_Timer.NewTimer(0.1, function()
        self._refreshTimer = nil
        self:Refresh()
    end)
end

local _bagWatcher = CreateFrame("Frame")
_bagWatcher:RegisterEvent("BAG_UPDATE")
_bagWatcher:RegisterEvent("BANKFRAME_CLOSED")
_bagWatcher:RegisterEvent("MAIL_CLOSED")
_bagWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
_bagWatcher:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
        if Ace.db then RT:Restore() end
        return
    end
    RT:QueueRefresh()
end)

function addon:OpenReagents()
    RT:Toggle()
end
