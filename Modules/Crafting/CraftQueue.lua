local _, addon = ...
local Ace = addon.lib

local CraftQueue = {}
addon.CraftQueue = CraftQueue

CraftQueue._active = nil

local function queue()
    local d = Ace.db and Ace.db.char
    if not d then return {} end
    if not d.craftQueue then d.craftQueue = {} end
    return d.craftQueue
end

local function findIndex(q, profId, recipeId)
    for i, e in ipairs(q) do
        if e.profId == profId and e.recipeId == recipeId then return i end
    end
end

function CraftQueue:Get()   return queue() end
function CraftQueue:Count() return #queue() end
function CraftQueue:IsEmpty() return #queue() == 0 end

function CraftQueue:Add(profId, recipeId, qty)
    if not profId or not recipeId then return end
    qty = math.max(1, math.floor(qty or 1))
    local q = queue()
    local i = findIndex(q, profId, recipeId)
    if i then
        q[i].qty = q[i].qty + qty
    else
        q[#q + 1] = { profId = profId, recipeId = recipeId, qty = qty }
    end
    self:_Changed()
end

function CraftQueue:SetQty(index, qty)
    local q = queue()
    if not q[index] then return end
    qty = math.floor(qty or 0)
    if qty <= 0 then table.remove(q, index) else q[index].qty = qty end
    self:_Changed()
end

function CraftQueue:Remove(index)
    local q = queue()
    if q[index] then table.remove(q, index); self:_Changed() end
end

function CraftQueue:Clear()
    local q = queue()
    for i = #q, 1, -1 do q[i] = nil end
    self._active = nil
    self._craftAll = false
    self:_Changed()
end

function CraftQueue:Move(from, to)
    local q = queue()
    if not q[from] then return end
    to = math.max(1, math.min(#q, to))
    if from == to then return end
    local e = table.remove(q, from)
    table.insert(q, to, e)
    self:_Changed()
end

function CraftQueue:NextEligible()
    local Engine = addon.CraftingEngine
    local info = Engine and Engine:GetOpenInfo()
    if not info then return nil end
    local q = queue()
    for i, e in ipairs(q) do
        if e.profId == info.profId then
            local entry = Engine:GetRecipeEntry(e.recipeId)
            if entry and (entry.num or 0) > 0 then
                return i, entry
            end
        end
    end
    return nil
end

function CraftQueue:CanCraftNext()
    return self:NextEligible() ~= nil
end

function CraftQueue:CraftNext()
    local Engine = addon.CraftingEngine
    if not Engine then return end
    local i, entry = self:NextEligible()
    if not i then return end
    local e = queue()[i]
    local count = math.min(e.qty, entry.num or e.qty)
    if count < 1 then return end

    Engine:Craft(e.recipeId, entry.index, count)
end

function CraftQueue:CraftAll()
    if self:IsEmpty() then return end
    self._craftAll = true
    self:CraftNext()
    if not self._active then self._craftAll = false end
    self:_Changed()
end

function CraftQueue:IsCraftAllWaiting()
    return self._craftAll == true and self._active == nil
end

function CraftQueue:TrackCraft(recipeId, count)
    local Engine = addon.CraftingEngine
    local info   = Engine and Engine:GetOpenInfo()
    self._active = {
        recipeId  = recipeId,
        profId    = info and info.profId,
        remaining = math.max(1, math.floor(count or 1)),
    }
end

function CraftQueue:_OnCraftSuccess()
    local active = self._active
    if not active then return end

    active.remaining = active.remaining - 1

    local q = queue()
    local i = findIndex(q, active.profId, active.recipeId)
    if i then
        q[i].qty = q[i].qty - 1
        if q[i].qty <= 0 then table.remove(q, i) end
    end

    if active.remaining <= 0 then
        self._active = nil
        if self._craftAll then
            local function check()
                if not self._craftAll or self._active then return end
                if self:CanCraftNext() then
                    addon:Print(addon.L and addon.L["CraftAllNextNeedsClick"]
                        or "Batch finished. Click Continue to craft the next recipe in the queue.")
                else
                    self._craftAll = false
                end
                self:_Changed()
            end
            if C_Timer and C_Timer.After then C_Timer.After(0.1, check) else check() end
        end
    end
    self:_Changed()
end

local trackFrame = CreateFrame("Frame")
trackFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
trackFrame:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
trackFrame:RegisterEvent("UNIT_SPELLCAST_FAILED")
trackFrame:SetScript("OnEvent", function(_, event, unit)
    if unit ~= "player" then return end
    if not CraftQueue._active then return end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        CraftQueue:_OnCraftSuccess()
    else
        CraftQueue._active = nil
        CraftQueue._craftAll = false
        CraftQueue:_Changed()
    end
end)

function CraftQueue:_Changed()
    if addon.CraftingTab and addon.CraftingTab.OnQueueChanged then
        addon.CraftingTab:OnQueueChanged()
    end
end
