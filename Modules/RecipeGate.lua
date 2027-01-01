local _, addon = ...

local RecipeGate = {}
addon.RecipeGate = RecipeGate

local SOD_RECIPE_ID_MIN = 200000

local ERA_UNTAGGED_ID_MIN = 25000

local ERA_BLACKLIST = {
	[185] = {
		[30047] = true,
	},
	[129] = {
		[27032] = true,
		[27033] = true,
	},
}

function RecipeGate:Client()
	if     addon.isVanilla then return 1, 300
	elseif addon.isTBC     then return 2, 375
	elseif addon.isWrath   then return 3, 450
	elseif addon.isCata    then return 4, 525
	elseif addon.isMoP     then return 5, 600
	end
	return 5, 600
end

local function tbcPhaseLimit()
	local Ace = addon.lib
	if addon.isTBC and Ace and Ace.db and Ace.db.profile then
		return Ace.db.profile.tbcAnniversaryPhase or 4
	end
	return nil
end

local function hiddenState(recipeId)
	local pdb = addon.GetProfessionDB and addon:GetProfessionDB()
	if not (pdb and pdb.IsHiddenRecipe and pdb:IsHiddenRecipe(recipeId)) then return nil end
	if pdb.IsBorrowed and pdb:IsBorrowed(recipeId, "hidden") then return "borrowed" end
	return "hidden"
end

local function isNeverImplemented(recipeId)
	return hiddenState(recipeId) == "hidden"
end

function RecipeGate:IsUnconfirmed(recipeId)
	return hiddenState(recipeId) == "borrowed"
end

function RecipeGate:IsValidOnClient(profId, recipeId, meta)
	if not meta then return false, "nometa" end

	local clientExp = self:Client()
	local isEra = (clientExp == 1) and not addon:IsSoD()
		and not (addon.IsForeverClient and addon.IsForeverClient())

	if isEra and recipeId >= SOD_RECIPE_ID_MIN then
		return false, "sod"
	end
	if meta.minExpansion and meta.minExpansion > clientExp then
		return false, "minExpansion"
	end
	if isEra and not addon.Spell.GetInfo(recipeId) then
		return false, "nospell"
	end
	if isEra then
		local byProf = ERA_BLACKLIST[profId]
		if byProf and byProf[recipeId] then return false, "blacklist" end
	end
	if isEra and (not meta.minExpansion) and recipeId > ERA_UNTAGGED_ID_MIN then
		local spellExists = addon.Spell.GetInfo(recipeId) ~= nil
		local itemExists  =
			(meta.itemId        and addon.Item.GetInfoInstant(meta.itemId)) or
			(meta.craftedItemId and addon.Item.GetInfoInstant(meta.craftedItemId))
		if not (spellExists and itemExists) then return false, "untagged" end
	end
	local phaseLimit = tbcPhaseLimit()
	if phaseLimit and meta.phase and meta.phase > phaseLimit then
		return false, "phase"
	end
	if meta.season then
		return false, "season"
	end
	if isNeverImplemented(recipeId) then
		return false, "nyi"
	end
	return true, nil
end

local release = {}

local function releaseCache(idb)
	if release.idb ~= idb or release.recipeDB ~= addon.recipeDB then
		release = { idb = idb, recipeDB = addon.recipeDB, items = {}, recipes = {} }
	end
	return release
end

local function recipesMaking(cache, itemId)
	if not cache.makers then
		cache.makers = {}
		for profId, recipes in pairs(addon.recipeDB or {}) do
			for recipeId, meta in pairs(recipes) do
				local made = meta.craftedItemId
				if made and type(meta.reagents) == "table" and next(meta.reagents)
				   and RecipeGate:IsValidOnClient(profId, recipeId, meta) then
					local list = cache.makers[made] or {}
					list[#list + 1] = meta.reagents
					cache.makers[made] = list
				end
			end
		end
	end
	return cache.makers[itemId]
end

local function isItemReleased(cache, itemId, visiting)
	local top = visiting == nil
	if top and cache.items[itemId] ~= nil then return cache.items[itemId] end
	visiting = visiting or {}
	if visiting[itemId] then return true end
	visiting[itemId] = true

	local answer = cache.idb:IsItemReleased(itemId)
	if answer == nil then
		local sources = cache.idb.GetSources and cache.idb:GetSources(itemId)
		local makers  = not (sources and next(sources)) and recipesMaking(cache, itemId)
		answer = true
		if makers then
			answer = false
			for _, reagents in ipairs(makers) do
				local usable = true
				for reagentId in pairs(reagents) do
					if not isItemReleased(cache, reagentId, visiting) then usable = false; break end
				end
				if usable then answer = true; break end
			end
		end
	end

	visiting[itemId] = nil
	if top then cache.items[itemId] = answer end
	return answer
end

local function releaseDB()
	local idb = addon.GetItemDB and addon:GetItemDB()
	if idb and idb.HasReleaseData and idb.IsItemReleased and idb:HasReleaseData() then return idb end
	return nil
end

function RecipeGate:HasReleaseData()
	return releaseDB() ~= nil
end

function RecipeGate:ReleasedOnly()
	local db = addon.lib and addon.lib.db
	return self:HasReleaseData() and db ~= nil and db.profile.releasedOnly ~= false
end

function RecipeGate:SetReleasedOnly(on)
	addon.lib.db.profile.releasedOnly = on and true or false
end

function RecipeGate:IsReleased(profId, recipeId)
	local idb  = releaseDB()
	local prof = addon.recipeDB and addon.recipeDB[profId]
	local meta = prof and prof[recipeId]
	if not (idb and meta) then return true end

	local cache = releaseCache(idb)
	local memo  = cache.recipes[profId]
	if not memo then memo = {}; cache.recipes[profId] = memo end
	if memo[recipeId] ~= nil then return memo[recipeId] end

	local answer = true
	for reagentId in pairs(meta.reagents or {}) do
		if not isItemReleased(cache, reagentId) then answer = false; break end
	end
	if answer and meta.craftedItemId and idb:IsItemReleased(meta.craftedItemId) == false then
		answer = false
	end
	if answer and meta.itemId and idb:IsItemReleased(meta.itemId) == false then
		local sources = addon.sourceDB and addon.sourceDB[profId] and addon.sourceDB[profId][recipeId]
		answer = (sources and sources.trainer) and true or false
	end
	memo[recipeId] = answer
	return answer
end

local function knownRecipes(profId)
	local gdb   = addon.GetGuildDb and addon:GetGuildDb()
	local metas = addon.recipeDB and addon.recipeDB[profId] or {}
	local ids, crafted = {}, {}
	for key, entry in pairs(gdb and gdb.recipes and gdb.recipes[profId] or {}) do
		if entry.crafters and next(entry.crafters) then
			ids[key] = true
			if entry.spellId then
				ids[entry.spellId] = true
			elseif not metas[key] then
				crafted[key] = true
			end
		end
	end
	return function(id)
		local meta = metas[id]
		return ids[id] or (meta and meta.craftedItemId and crafted[meta.craftedItemId]) or false
	end
end

function RecipeGate:FilterReleased(rows, idField, profId)
	if not self:ReleasedOnly() then return rows, 0 end
	local known, out = {}, {}
	for _, row in ipairs(rows) do
		local prof, id = row.profId or profId, row[idField]
		known[prof] = known[prof] or knownRecipes(prof)
		if known[prof](id) or self:IsReleased(prof, id) then
			out[#out + 1] = row
		end
	end
	return out, #rows - #out
end
