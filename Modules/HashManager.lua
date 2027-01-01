local _, addon = ...

local HashManager = {}
addon.HashManager = HashManager

local function ensureHashes(gdb)
    if not gdb.hashes then gdb.hashes = {} end
    return gdb.hashes
end

local function setEntry(hashes, key, hash, updatedAt, hashV2)
    local existing = hashes[key]
    if existing
       and existing.hash == hash
       and existing.hashV2 == hashV2
       and existing.updatedAt == updatedAt then
        return false
    end
    hashes[key] = { hash = hash, hashV2 = hashV2, updatedAt = updatedAt }
    return true
end

local function mint(DS, data)
    if DS.MakeHashEntry then
        local e = DS:MakeHashEntry(data, nil)
        return e.hash, e.hashV2
    end
    return DS:ComputeHash(data), nil
end

local function lastScan(gdb, charKey, scope)
    local cs = gdb.lastScan and gdb.lastScan[charKey]
    return (cs and cs[scope]) or 0
end

function HashManager:ComputeCharCooldownHash(DS, gdb, charKey)
    return DS:ComputeHash(gdb.cooldowns and gdb.cooldowns[charKey] or {})
end

function HashManager:ComputeAccountCharsHash(DS, gdb, charKey)
    return DS:ComputeHash(gdb.altClaims and gdb.altClaims[charKey] or {})
end

local function gatheringSkills(gdb, charKey)
    local out = {}
    local s = gdb.skills and gdb.skills[charKey]
    if s then
        for profId, rec in pairs(s) do
            if type(rec) == "table"
               and not (addon.CRAFTING_PROFS and addon.CRAFTING_PROFS[profId]) then
                out[tostring(profId)] = { r = rec.skillRank or 0, m = rec.skillMax or 0 }
            end
        end
    end
    return out
end

local function allProfessionSkills(gdb, charKey)
    local out = {}
    local t = gdb.talents and gdb.talents[charKey]
    if type(t) == "table" then out.t = { a = t.a, ai = t.ai, o = t.o, oi = t.oi, g = t.g } end
    local s = gdb.skills and gdb.skills[charKey]
    if s then
        for profId, rec in pairs(s) do
            if type(rec) == "table" then
                local e = { r = rec.skillRank or 0, m = rec.skillMax or 0 }
                if type(rec.lines) == "table" then
                    local l
                    for line, lr in pairs(rec.lines) do
                        if type(lr) == "table" then
                            l = l or {}
                            l[tostring(line)] = { r = lr.skillRank or 0, m = lr.skillMax or 0 }
                        end
                    end
                    if l then e.l = l end
                end
                out[tostring(profId)] = e
            end
        end
    end
    return out
end

function HashManager:GetGatheringSkills(gdb, charKey)
    return gatheringSkills(gdb, charKey)
end

function HashManager:GetProfessionSnapshot(gdb, charKey)
    return allProfessionSkills(gdb, charKey)
end

local function craftersMap(gdb, profId)
    local map = {}
    if gdb.recipes and gdb.recipes[profId] then
        for recipeId, rd in pairs(gdb.recipes[profId]) do
            local crafters = {}
            if rd.crafters then
                for ck, v in pairs(rd.crafters) do
                    if v then crafters[ck] = true end
                end
            end
            if next(crafters) then
                map[tostring(recipeId)] = crafters
            end
        end
    end
    return map
end

function HashManager:ComputeCraftersHash(DS, gdb, profId)
    return DS:ComputeHash(craftersMap(gdb, profId))
end

function HashManager:GetProfessionPlayerSubhashes(DS, gdb, profId)
    local buckets = {}
    if gdb.recipes and gdb.recipes[profId] then
        for recipeId, rd in pairs(gdb.recipes[profId]) do
            if rd.crafters then
                for ck, v in pairs(rd.crafters) do
                    if v then
                        local b = buckets[ck]
                        if not b then b = {}; buckets[ck] = b end
                        b[tostring(recipeId)] = true
                    end
                end
            end
        end
    end
    local out = {}
    for ck, set in pairs(buckets) do
        out[ck] = { h = DS:ComputeHash(set), ts = lastScan(gdb, ck, profId) }
    end
    return out
end

local function rollupOver(hashes, prefix, DS)
    local leafNums = {}
    local prefLen  = #prefix
    for key, entry in pairs(hashes) do
        if key:sub(1, prefLen) == prefix then
            leafNums[key] = entry.hash
        end
    end
    return DS:ComputeStructuredHash(leafNums)
end

local function rollupOverV2(hashes, prefix, DS)
    if not DS.ComputeHashV2 then return nil end
    local leafNums = {}
    local prefLen  = #prefix
    local any = false
    for key, entry in pairs(hashes) do
        if key:sub(1, prefLen) == prefix then
            if entry.hashV2 == nil then return nil end
            leafNums[key] = entry.hashV2
            any = true
        end
    end
    if not any then return nil end
    return DS:ComputeStructuredHash(leafNums)
end

local function rollupTime(hashes, prefix)
    local maxT     = 0
    local prefLen  = #prefix
    for key, entry in pairs(hashes) do
        if key:sub(1, prefLen) == prefix then
            if (entry.updatedAt or 0) > maxT then maxT = entry.updatedAt end
        end
    end
    return maxT
end

local ROLLUP_OF = {
    ["cooldown:"]     = "guild:cooldowns",
    ["accountchars:"] = "guild:accountchars",
    ["skills:"]       = "guild:skills",
    ["professions:"]  = "guild:professions",
}

function HashManager:ComposeRollup(DS, gdb, prefix)
    assert(ROLLUP_OF[prefix], "ComposeRollup: unknown leaf prefix " .. tostring(prefix))
    return rollupOver(ensureHashes(gdb), prefix, DS)
end

function HashManager:RollupFamilies()
    return ROLLUP_OF
end
local function refreshRollup(hashes, prefix, DS)
    setEntry(hashes, ROLLUP_OF[prefix],
        rollupOver(hashes, prefix, DS),
        rollupTime(hashes, prefix),
        rollupOverV2(hashes, prefix, DS))
end

function HashManager:InvalidateCharCooldowns(DS, gdb, charKey, deferRollup)
    local hashes = ensureHashes(gdb)
    local hash, hashV2 = mint(DS, gdb.cooldowns and gdb.cooldowns[charKey] or {})
    local ts     = lastScan(gdb, charKey, "cooldowns")
    local wrote  = setEntry(hashes, "cooldown:" .. charKey, hash, ts, hashV2)
    if wrote and not deferRollup then refreshRollup(hashes, "cooldown:", DS) end
end

function HashManager:StoreDeliveredCooldownLeaf(DS, gdb, ownerKey, token, updatedAt, isAbs, tokenV2)
    local hashes = ensureHashes(gdb)
    local wrote  = setEntry(hashes, "cooldown:" .. ownerKey, token, updatedAt or 0, tokenV2)
    local entry = hashes["cooldown:" .. ownerKey]
    if entry then entry.abs = isAbs and true or nil end
    if wrote then refreshRollup(hashes, "cooldown:", DS) end
    return wrote
end

function HashManager:InvalidateAccountChars(DS, gdb, charKey, deferRollup)
    local hashes = ensureHashes(gdb)
    local hash, hashV2 = mint(DS, gdb.altClaims and gdb.altClaims[charKey] or {})
    local ts     = lastScan(gdb, charKey, "accountchars")
    local wrote  = setEntry(hashes, "accountchars:" .. charKey, hash, ts, hashV2)
    if wrote and not deferRollup then refreshRollup(hashes, "accountchars:", DS) end
end

function HashManager:StoreDeliveredAccountCharsLeaf(DS, gdb, ownerKey, token, updatedAt, tokenV2)
    local hashes = ensureHashes(gdb)
    local wrote  = setEntry(hashes, "accountchars:" .. ownerKey, token, updatedAt or 0, tokenV2)
    if wrote then refreshRollup(hashes, "accountchars:", DS) end
    return wrote
end

function HashManager:InvalidateCharSkills(DS, gdb, charKey, deferRollup)
    local hashes = ensureHashes(gdb)
    local hash, hashV2 = mint(DS, gatheringSkills(gdb, charKey))
    local ts     = lastScan(gdb, charKey, "skills")
    local wrote  = setEntry(hashes, "skills:" .. charKey, hash, ts, hashV2)
    if wrote and not deferRollup then refreshRollup(hashes, "skills:", DS) end
end

function HashManager:InvalidateCharProfessions(DS, gdb, charKey, deferRollup)
    local hashes = ensureHashes(gdb)
    local hash, hashV2 = mint(DS, allProfessionSkills(gdb, charKey))
    local ts     = lastScan(gdb, charKey, "professions")
    local wrote  = setEntry(hashes, "professions:" .. charKey, hash, ts, hashV2)
    if wrote and not deferRollup then refreshRollup(hashes, "professions:", DS) end
end

function HashManager:StoreDeliveredProfessionsLeaf(DS, gdb, ownerKey, token, updatedAt, tokenV2)
    local hashes = ensureHashes(gdb)
    local wrote  = setEntry(hashes, "professions:" .. ownerKey, token, updatedAt or 0, tokenV2)
    if wrote then refreshRollup(hashes, "professions:", DS) end
    return wrote
end

function HashManager:DropOrphanLeaf(DS, gdb, itemKey)
    local hashes = gdb.hashes
    if not hashes or not hashes[itemKey] then return false end
    hashes[itemKey] = nil
    if itemKey:sub(1, 9) == "cooldown:" then
        refreshRollup(hashes, "cooldown:", DS)
    elseif itemKey:sub(1, 12) == "professions:" then
        refreshRollup(hashes, "professions:", DS)
    elseif itemKey:sub(1, 7) == "skills:" then
        refreshRollup(hashes, "skills:", DS)
    elseif itemKey:sub(1, 13) == "accountchars:" then
        refreshRollup(hashes, "accountchars:", DS)
    end
    return true
end

function HashManager:InvalidateMembersSkills(DS, gdb, charKeys)
    for _, charKey in ipairs(charKeys) do
        self:InvalidateCharSkills(DS, gdb, charKey, true)
        self:InvalidateCharProfessions(DS, gdb, charKey, true)
    end
    local hashes = ensureHashes(gdb)
    refreshRollup(hashes, "skills:", DS)
    refreshRollup(hashes, "professions:", DS)
end

function HashManager:DropCharacterLeaves(DS, gdb, charKeys)
    local hashes = gdb.hashes
    if not hashes then return end
    for prefix in pairs(ROLLUP_OF) do
        local dropped = false
        for _, charKey in ipairs(charKeys) do
            local key = prefix .. charKey
            if hashes[key] then
                hashes[key] = nil
                dropped = true
            end
        end
        if dropped and DS then refreshRollup(hashes, prefix, DS) end
    end
end

function HashManager:InvalidateProfession(DS, gdb, profId)
    local hashes = ensureHashes(gdb)
    local key    = tostring(profId)

    local maxTs = 0
    if gdb.recipes and gdb.recipes[profId] then
        for _, rd in pairs(gdb.recipes[profId]) do
            for ck in pairs(rd.crafters or {}) do
                local ts = lastScan(gdb, ck, profId)
                if ts > maxTs then maxTs = ts end
            end
        end
    end

    local hash, hashV2 = mint(DS, craftersMap(gdb, profId))
    setEntry(hashes, "crafters:" .. key, hash, maxTs, hashV2)
end

function HashManager:QueueProfessions(DS, gdb, profIds, onDrained)
    local q = self._profQueue
    if not q or q.gdb ~= gdb or q.DS ~= DS then
        q = { DS = DS, gdb = gdb, pending = {}, order = {}, done = {} }
        self._profQueue = q
    end
    local added = {}
    for profId in pairs(profIds) do
        if not q.pending[profId] then
            q.pending[profId] = true
            added[#added + 1] = profId
        end
    end
    table.sort(added)
    for _, profId in ipairs(added) do q.order[#q.order + 1] = profId end
    if onDrained then q.done[#q.done + 1] = onDrained end
    if not self._drainFrame then
        self._drainFrame = CreateFrame("Frame")
        self._drainFrame:Hide()
        self._drainFrame:SetScript("OnUpdate", function() self:DrainProfessionQueue() end)
    end
    self._drainFrame:Show()
end

function HashManager:DrainProfessionQueue()
    local q = self._profQueue
    if not q then
        if self._drainFrame then self._drainFrame:Hide() end
        return
    end
    local profId = table.remove(q.order, 1)
    if profId then
        q.pending[profId] = nil
        self:InvalidateProfession(q.DS, q.gdb, profId)
    end
    if q.order[1] then return end
    self._profQueue = nil
    self._drainFrame:Hide()
    for _, fn in ipairs(q.done) do fn() end
end

function HashManager:RebuildOnFirstLoad(DS, gdb)
    local hashes = ensureHashes(gdb)

    local toRemove = {}
    for key in pairs(hashes) do
        if key:sub(1, 8) == "recipes:" or key:sub(1, 11) == "recipemeta:"
        or key == "guild:recipes" then
            toRemove[#toRemove + 1] = key
        end
    end
    for _, key in ipairs(toRemove) do
        hashes[key] = nil
    end

    if gdb.cooldowns then
        for charKey in pairs(gdb.cooldowns) do
            if not hashes["cooldown:" .. charKey] then
                self:InvalidateCharCooldowns(DS, gdb, charKey, true)
            end
        end
    end

    if gdb.altClaims then
        for charKey in pairs(gdb.altClaims) do
            if not hashes["accountchars:" .. charKey] then
                self:InvalidateAccountChars(DS, gdb, charKey, true)
            end
        end
    end

    if gdb.recipes then
        for profId in pairs(gdb.recipes) do
            local k = tostring(profId)
            if not hashes["crafters:" .. k] then
                self:InvalidateProfession(DS, gdb, profId)
            end
        end
    end

    if gdb.skills then
        for charKey in pairs(gdb.skills) do
            if not hashes["skills:" .. charKey] and next(gatheringSkills(gdb, charKey)) then
                self:InvalidateCharSkills(DS, gdb, charKey, true)
            end
        end
    end

    for key, entry in pairs(hashes) do
        if key:sub(1, 12) == "professions:" and type(entry) == "table"
           and (not entry.updatedAt or entry.updatedAt <= 0) then
            hashes[key] = nil
        end
    end
    if gdb.lastScan then
        for _, scopes in pairs(gdb.lastScan) do
            if type(scopes) == "table" and scopes.professions ~= nil
               and scopes.professions <= 0 then
                scopes.professions = nil
            end
        end
    end

    if gdb.skills then
        for charKey in pairs(gdb.skills) do
            local snapT = gdb.lastScan and gdb.lastScan[charKey]
                          and gdb.lastScan[charKey].professions
            if not hashes["professions:" .. charKey]
               and snapT and snapT > 0
               and next(allProfessionSkills(gdb, charKey)) then
                self:InvalidateCharProfessions(DS, gdb, charKey, true)
            end
        end
    end

    local orphans = {}
    for key in pairs(hashes) do
        if (key:sub(1, 9)  == "cooldown:"    or key:sub(1, 7)  == "skills:"
         or key:sub(1, 12) == "professions:" or key:sub(1, 13) == "accountchars:")
           and not self:HasContent(gdb, key) then
            orphans[#orphans + 1] = key
        end
    end
    for _, key in ipairs(orphans) do hashes[key] = nil end

    refreshRollup(hashes, "cooldown:", DS)
    refreshRollup(hashes, "accountchars:", DS)
    refreshRollup(hashes, "skills:", DS)
    refreshRollup(hashes, "professions:", DS)
end

local function copyEntries(hashes, prefix)
    local map = {}
    local prefLen = #prefix
    for key, entry in pairs(hashes) do
        if key:sub(1, prefLen) == prefix then
            map[key] = { hash = entry.hash, hashV2 = entry.hashV2, updatedAt = entry.updatedAt }
        end
    end
    return map
end

local BUCKET_COUNT = 64

local function textHash(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 2147483647 end
    return h
end

local function bucketOf(key)
    return textHash(key) % BUCKET_COUNT + 1
end

local function bucketsOver(map)
    local sums = {}
    for i = 1, BUCKET_COUNT do sums[i] = 0 end
    for key, entry in pairs(map) do
        local i = bucketOf(key)
        sums[i] = (sums[i] + textHash(key .. ":" .. tostring(entry.hashV2 or entry.hash))) % 2147483647
    end
    return sums
end

function HashManager:GetBuckets(gdb, parentItemKey)
    for prefix, rollup in pairs(ROLLUP_OF) do
        if rollup == parentItemKey then
            return bucketsOver(copyEntries(ensureHashes(gdb), prefix))
        end
    end
    return nil
end

function HashManager:FilterByBuckets(map, peerBuckets)
    if #peerBuckets ~= BUCKET_COUNT then return map, "all" end
    local sums, changed = bucketsOver(map), {}
    for i = 1, BUCKET_COUNT do
        if sums[i] ~= tonumber(peerBuckets[i]) then changed[#changed + 1] = i end
    end
    local wanted, out = {}, {}
    for _, i in ipairs(changed) do wanted[i] = true end
    for key, entry in pairs(map) do
        if wanted[bucketOf(key)] then out[key] = entry end
    end
    return out, table.concat(changed, ",")
end

function HashManager:GetCooldownLevelMap(gdb)
    return copyEntries(ensureHashes(gdb), "cooldown:")
end

function HashManager:GetAccountCharsLevelMap(gdb)
    return copyEntries(ensureHashes(gdb), "accountchars:")
end

function HashManager:GetSkillsLevelMap(gdb)
    return copyEntries(ensureHashes(gdb), "skills:")
end

function HashManager:GetProfessionsLevelMap(gdb)
    return copyEntries(ensureHashes(gdb), "professions:")
end

function HashManager:GetCraftersLevelMap(gdb)
    return copyEntries(ensureHashes(gdb), "crafters:")
end

function HashManager:GetL0BroadcastMap(gdb)
    local hashes = ensureHashes(gdb)
    local map    = {}
    for key, entry in pairs(hashes) do
        if key:sub(1, 9) == "crafters:" then
            map[key] = { hash = entry.hash, hashV2 = entry.hashV2, updatedAt = entry.updatedAt }
        end
    end
    for _, key in ipairs({ "guild:cooldowns", "guild:accountchars", "guild:professions" }) do
        local e = hashes[key]
        if e then map[key] = { hash = e.hash, hashV2 = e.hashV2, updatedAt = e.updatedAt } end
    end
    return map
end

function HashManager:PadMissingProfessionPlaceholders(DS, map)
    if not DS or not addon.CRAFTING_PROFS then return end
    local phHash, phHashV2 = mint(DS, {})
    local wanted = {}
    for profId in pairs(addon.CRAFTING_PROFS) do wanted[profId] = true end
    for profId in pairs(addon.FOREVER_RECIPE_GATHERING or {}) do
        if addon.IsRecipeProfession and addon.IsRecipeProfession(profId) then wanted[profId] = true end
    end
    for profId in pairs(wanted) do
        local available = (not addon.IsProfessionAvailable)
                       or addon.IsProfessionAvailable(profId)
        if available then
            local crKey = "crafters:" .. tostring(profId)
            if not map[crKey] then
                map[crKey] = { hash = phHash, hashV2 = phHashV2, updatedAt = 0 }
            end
        end
    end
end

function HashManager:HasContent(gdb, itemKey)
    if itemKey == "guild:cooldowns" then
        return gdb.cooldowns ~= nil and next(gdb.cooldowns) ~= nil
    end
    if itemKey == "guild:accountchars" then
        return gdb.altClaims ~= nil and next(gdb.altClaims) ~= nil
    end
    if itemKey == "guild:skills" then
        if gdb.skills then
            for ck in pairs(gdb.skills) do
                if next(gatheringSkills(gdb, ck)) then return true end
            end
        end
        return false
    end
    if itemKey == "guild:professions" then
        if gdb.skills then
            for ck in pairs(gdb.skills) do
                if next(allProfessionSkills(gdb, ck)) then return true end
            end
        end
        return false
    end
    if itemKey:sub(1, 6) == "guild:" then return false end

    if itemKey:sub(1, 9) == "cooldown:" then
        local owner  = itemKey:sub(10)
        local bucket = gdb.cooldowns and gdb.cooldowns[owner]
        return bucket ~= nil and next(bucket) ~= nil
    end

    if itemKey:sub(1, 13) == "accountchars:" then
        local owner = itemKey:sub(14)
        local claim = gdb.altClaims and gdb.altClaims[owner]
        return type(claim) == "table" and #claim > 0
    end

    if itemKey:sub(1, 12) == "professions:" then
        local owner = itemKey:sub(13)
        return next(allProfessionSkills(gdb, owner)) ~= nil
    end

    if itemKey:sub(1, 7) == "skills:" then
        local owner = itemKey:sub(8)
        return next(gatheringSkills(gdb, owner)) ~= nil
    end

    if itemKey:sub(1, 11) == "recipemeta:" then return false end

    if itemKey:sub(1, 9) == "crafters:" then
        local profId = tonumber(itemKey:sub(10))
        if not profId or not gdb.recipes or not gdb.recipes[profId] then return false end
        for _, rd in pairs(gdb.recipes[profId]) do
            if rd.crafters and next(rd.crafters) then return true end
        end
        return false
    end

    return false
end
