local _, addon = ...
local Ace = addon.lib
local L   = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

local LDB = LibStub("LibDataBroker-1.1", true)
if not LDB then
    addon:DebugPrint("MinimapButton: LibDataBroker-1.1 not found — minimap button disabled")
    return
end

local dataObj = LDB:GetDataObjectByName("TOGProfessionMaster") or LDB:NewDataObject("TOGProfessionMaster", {
    type  = "launcher",
    label = "Ultimate Profession Master",
    icon  = "Interface\\AddOns\\" .. (addon.folder or "UltimateProfessionMaster") .. "\\icons\\UPM_MMB_Icon",
    iconCoords = { 3 / 64, 61 / 64, 2 / 64, 60 / 64 },

    OnClick = function(_self, button)
        if button == "LeftButton" then
            if IsShiftKeyDown() then
                addon:OpenSettings()
            else
                addon:OpenBrowser()
            end
        elseif button == "RightButton" then
            addon:OpenReagents()
        end
    end,

    OnTooltipShow = function(tt)
        tt:AddLine("|c" .. (addon.BrandColor or "ffFF8000") .. "Ultimate Profession Master|r", nil, nil, nil, true)
        tt:AddLine(" ")
        tt:AddLine(L["MinimapTooltipLeftClick"], nil, nil, nil, true)
        tt:AddLine(L["MinimapTooltipRightClick"], nil, nil, nil, true)
        tt:AddLine(L["MinimapTooltipShiftLeft"], nil, nil, nil, true)
    end,
})

local function SetupMinimapButton()
    local icon = LibStub("LibDBIcon-1.0", true)
    if not icon then
        addon:DebugPrint("MinimapButton: LibDBIcon-1.0 not found")
        return
    end

    if type(Ace.db.profile.minimap) ~= "table" then
        Ace.db.profile.minimap = {}
    end
    local md = Ace.db.profile.minimap
    if type(md.minimapPos) ~= "number" then
        md.minimapPos = Ace.db.profile.minimapPos or 220
    end
    md.hide = not Ace.db.profile.minimapButton

    icon:Register("TOGProfessionMaster", dataObj, md)
    addon:DebugPrint("MinimapButton: registered (pos:", md.minimapPos, "hide:", md.hide, ")")
end

function addon:ShowMinimapButton()
    Ace.db.profile.minimapButton = true
    local icon = LibStub("LibDBIcon-1.0", true)
    if icon then
        icon:Show("TOGProfessionMaster")
    end
    self:Print(L["MinimapButtonShown"])
end

hooksecurefunc(Ace, "OnEnable", function(_self)
    SetupMinimapButton()
end)
