---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env  = require("env_togpm")
local libs = require("env.libs")

local IDB, PDB = "LibItemDB-1.0", "LibProfessionDB-1.0"
local ITEM_FILES = {
	"Sources.lua", "SourceNames.lua", "SourcesATT.lua", "SourceNamesATT.lua", "ItemLocations.lua",
	"ItemLocationsWorld.lua", "ItemPlaces.lua", "ItemPlacesLearned.lua", "RepLoot.lua", "Availability.lua",
}
local PROF_FILES = {
	"Alchemy.lua", "Blacksmithing.lua", "Cooking.lua", "Enchanting.lua", "Engineering.lua", "Firstaid.lua",
	"Fishing.lua", "Herbalism.lua", "Leatherworking.lua", "Mining.lua", "Skinning.lua", "Tailoring.lua",
	"Sources.lua", "VendorSources.lua", "RecipeItems.lua",
}
local PRIMAL_BAT_LEATHER, LEATHERWORKING = 19767, 165

local ns, DB, saved

local function run(lib, path)
	local chunk = assert(loadfile(libs.pathOf(lib, path)))
	chunk("data", {})
end

local function forEverDataFiles(lib, toc)
	local f = assert(io.open(libs.pathOf(lib, toc), "r"))
	local listed = {}
	for line in f:lines() do
		local file = line:match("^Data[\\/]Forever[\\/]_core[\\/]([^\\/%s]+%.lua)%s*$")
		if file then listed[file] = true end
	end
	f:close()
	return listed
end

local function runListed(lib, toc, files)
	local listed = forEverDataFiles(lib, toc)
	for _, file in ipairs(files) do
		assert(listed[file], file .. " is not in " .. toc .. "; update this spec's file list")
		run(lib, "Data/Forever/_core/" .. file)
	end
end

describe("Current release against ItemDB's and ProfessionDB's real WoW Forever data", function()
	setup(function()
		ns = env.initDb()
		env.install()
		assert(libs.available(IDB) and libs.available(PDB), "ItemDB and ProfessionDB must be installed beside this addon")
		saved = { idb = ns._itemDB, profDB = ns._profDB, recipeDB = ns.recipeDB, sourceDB = ns.sourceDB,
			fromLib = ns.recipeDBFromLib, build = _G.GetBuildInfo, libs = {}, minors = {} }
		for _, name in ipairs({ IDB, PDB }) do
			saved.libs[name], saved.minors[name] = LibStub.libs[name], LibStub.minors[name]
			libs.forget(name)
		end
		_G.GetBuildInfo = function() return "1.60.1", "70938", "Dec 1 2026", 16001 end
		libs.load(IDB)
		libs.load(PDB)
		runListed(IDB, "ItemDB_Camelot.toc", ITEM_FILES)
		runListed(PDB, "ProfessionDB_Camelot.toc", PROF_FILES)
		DB = LibStub(IDB)
		ns._itemDB, ns._profDB = DB, nil
		ns.recipeDB, ns.sourceDB = {}, {}
		env.loadModule("Data/RecipeDB.lua")
		env.loadModule("Data/SourceDB.lua")
	end)

	teardown(function()
		_G.GetBuildInfo = saved.build
		for _, name in ipairs({ IDB, PDB }) do
			LibStub.libs[name], LibStub.minors[name] = saved.libs[name], saved.minors[name]
		end
		ns._itemDB, ns._profDB, ns.recipeDBFromLib = saved.idb, saved.profDB, saved.fromLib
		env.setRecipeDB(saved.recipeDB)
		ns.sourceDB = saved.sourceDB
	end)

	local function eachRecipe(fn)
		local n = 0
		for profId, recipes in pairs(ns.recipeDB) do
			for recipeId, meta in pairs(recipes) do n = n + 1; fn(profId, recipeId, meta) end
		end
		assert.is_true(n > 1000, "only " .. n .. " recipes loaded")
		return n
	end

	it("is live on WoW Forever", function()
		assert.is_true(ns.IsForeverClient())
		assert.is_true(ns.RecipeGate:HasReleaseData())
		assert.is_false(DB:IsItemReleased(PRIMAL_BAT_LEATHER))
	end)

	it("hides every recipe that needs Primal Bat Leather from Zul'Gurub", function()
		local n = 0
		for recipeId, meta in pairs(ns.recipeDB[LEATHERWORKING]) do
			if meta.reagents and meta.reagents[PRIMAL_BAT_LEATHER] then
				n = n + 1
				assert.is_false(ns.RecipeGate:IsReleased(LEATHERWORKING, recipeId), "recipe " .. recipeId)
			end
		end
		assert.is_true(n >= 3, "only " .. n .. " recipes use it")
	end)

	it("hides some recipes and keeps most", function()
		local hidden = 0
		local n = eachRecipe(function(profId, recipeId)
			if not ns.RecipeGate:IsReleased(profId, recipeId) then hidden = hidden + 1 end
		end)
		assert.is_true(hidden >= 20 and hidden < n / 4, hidden .. " of " .. n .. " recipes hidden")
	end)

	it("never hides a recipe only because the item it makes also drops somewhere that is not out", function()
		local wrong = {}
		eachRecipe(function(profId, recipeId, meta)
			if ns.RecipeGate:IsReleased(profId, recipeId) then return end
			local made = meta.craftedItemId
			if not made or DB:IsItemReleased(made) ~= false or DB.relGateItem[made] then return end
			for reagentId in pairs(meta.reagents or {}) do
				if DB:IsItemReleased(reagentId) == false then return end
			end
			if meta.itemId and DB:IsItemReleased(meta.itemId) == false then return end
			local where = {}
			for _, s in ipairs(DB:GetSources(made)) do where[#where + 1] = tostring(s.instance) end
			wrong[#wrong + 1] = ("%d/%d makes %d (%s)"):format(profId, recipeId, made, table.concat(where, ", "))
		end)
		table.sort(wrong)
		assert.same({}, wrong)
	end)
end)
