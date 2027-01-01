---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ALCHEMY, TAILORING = 171, 197
local TRANSMUTE  = 17187
local MOONCLOTH  = 18560
local GRINDSTONE = 2158

local ns

local function installLib(sources, names)
	local lib = {
		sources = sources or {},
		names   = names or {},
	}
	function lib:GetRecipeSourceKinds(spellID)
		local raw = self.sources[spellID]
		if not raw then return nil end
		local out, any = {}, false
		for kind, ids in pairs(raw) do
			if type(ids) == "table" and #ids > 0 then out[kind], any = true, true end
		end
		if not any then return nil end
		return out
	end
	function lib:GetRecipeSources(spellID)
		local raw = self.sources[spellID]
		if not raw then return nil end
		local out, any = {}, false
		for kind, ids in pairs(raw) do
			if type(ids) == "table" and #ids > 0 then
				local list = {}
				for i = 1, #ids do list[i] = { id = ids[i], name = self.names[ids[i]] } end
				list.total = raw[kind .. "Total"] or #ids
				out[kind], any = list, true
			end
		end
		if not any then return nil end
		return out
	end
	local LibStub = _G.LibStub
	LibStub.libs["LibProfessionDB-1.0"]   = lib
	LibStub.minors["LibProfessionDB-1.0"] = 10
	return lib
end

local function forgetLib()
	local LibStub = _G.LibStub
	LibStub.libs["LibProfessionDB-1.0"]   = nil
	LibStub.minors["LibProfessionDB-1.0"] = nil
end

local function loadShim()
	assert(loadfile("Data/SourceDB.lua"))("TOGProfessionMaster", ns)
	return ns
end

local function realLibWith(sources, names)
	env.libs.forget("LibProfessionDB-1.0")
	env.libs.load("LibProfessionDB-1.0")
	local lib = assert(LibStub("LibProfessionDB-1.0", true),
		"the real LibProfessionDB did not load; this spec must not silently fall back to a stub")
	lib.sources, lib.sourceNames = {}, {}
	lib:LoadSources(sources)
	if names then lib:LoadSourceNames(names) end
	return lib
end

before_each(function()
	ns = env.initDb()
	ns.sourceDB        = {}
	ns.sourceDBFromLib = nil
	ns.recipeDB = {
		[ALCHEMY]  = { [TRANSMUTE] = {}, [GRINDSTONE] = {} },
		[TAILORING] = { [MOONCLOTH] = {} },
	}
end)

describe("SourceDB shim", function()
	it("answers the [profId][recipeId] shape both consumers already use", function()
		installLib({ [TRANSMUTE] = { trainer = { 1385 } } })
		loadShim()
		local entry = ns.sourceDB[ALCHEMY][TRANSMUTE]
		assert.is_table(entry)
		assert.is_table(entry.trainer)
		assert.equal(1385, entry.trainer[1].id)
	end)

	it("returns nil for a recipe with no source, not an empty table", function()
		installLib({})
		loadShim()
		assert.is_nil(ns.sourceDB[ALCHEMY][TRANSMUTE])
	end)

	it("returns nil on the SECOND read of a recipe with no source, never false", function()
		installLib({})
		loadShim()
		local view = ns.sourceDB[ALCHEMY]
		assert.is_nil(view[TRANSMUTE])
		assert.is_nil(view[TRANSMUTE])
	end)

	it("does NOT leak another profession's recipe through a profession view", function()
		installLib({ [MOONCLOTH] = { trainer = { 1385 } } })
		loadShim()
		assert.is_table(ns.sourceDB[TAILORING][MOONCLOTH])
		assert.is_nil(ns.sourceDB[ALCHEMY][MOONCLOTH])
	end)

	it("survives a profession that has no recipes at all", function()
		installLib({ [TRANSMUTE] = { trainer = { 1385 } } })
		loadShim()
		assert.has_no.errors(function() return ns.sourceDB[999][TRANSMUTE] end)
	end)

	it("caches a profession view rather than rebuilding it per lookup", function()
		installLib({ [TRANSMUTE] = { trainer = { 1385 } } })
		loadShim()
		assert.equal(ns.sourceDB[ALCHEMY], ns.sourceDB[ALCHEMY])
	end)

	it("exposes the full detail — ids and names — via GetRecipeSourceDetail", function()
		installLib({ [TRANSMUTE] = { trainer = { 1385 } } }, { [1385] = "Brawn" })
		loadShim()
		local detail = ns:GetRecipeSourceDetail(TRANSMUTE)
		assert.equal(1385, detail.trainer[1].id)
		assert.equal("Brawn", detail.trainer[1].name)
	end)

	it("passes the TRUE total through, not the truncated length", function()
		installLib({ [GRINDSTONE] = { drop = { 30, 36, 40 }, dropTotal = 951 } })
		loadShim()
		local detail = ns:GetRecipeSourceDetail(GRINDSTONE)
		assert.equal(3, #detail.drop)
		assert.equal(951, detail.drop.total)
	end)

	it("answers nil from GetRecipeSourceDetail for a nil or unknown recipe", function()
		installLib({})
		loadShim()
		assert.is_nil(ns:GetRecipeSourceDetail(nil))
		assert.is_nil(ns:GetRecipeSourceDetail(TRANSMUTE))
	end)

	it("marks that the data came from the library", function()
		installLib({})
		loadShim()
		assert.is_true(ns.sourceDBFromLib)
	end)
end)

describe("SourceDB shim without the library", function()
	before_each(forgetLib)

	it("leaves sourceDB a plain empty table instead of raising", function()
		assert.has_no.errors(loadShim)
		assert.is_table(ns.sourceDB)
		assert.is_nil(ns.sourceDBFromLib)
		assert.is_nil(ns.sourceDB[ALCHEMY])
	end)

	it("degrades the same way against a ProfessionDB older than MINOR 10", function()
		local LibStub = _G.LibStub
		LibStub.libs["LibProfessionDB-1.0"]   = { GetRecipes = function() return {} end }
		LibStub.minors["LibProfessionDB-1.0"] = 9
		assert.has_no.errors(loadShim)
		assert.is_nil(ns.sourceDBFromLib)
	end)
end)

describe("the SEAM: what the shim yields is what consumers can eat", function()
	local ALCH_RECIPES = { [TRANSMUTE] = {}, [GRINDSTONE] = {} }

	before_each(function()
		ns.recipeDB = { [ALCHEMY] = ALCH_RECIPES }
		env.loadModule("GUI/SharedWidgets.lua")
	end)

	it("gives every present kind a NON-EMPTY TABLE, never a boolean", function()
		realLibWith({ [TRANSMUTE] = { t = { 1385 }, d = { 30, 36 } } })
		loadShim()
		local entry = ns.sourceDB[ALCHEMY][TRANSMUTE]
		assert.is_table(entry)
		for kind, value in pairs(entry) do
			assert.is_table(value, ("kind %q must be a table, got %s"):format(kind, type(value)))
			assert.is_not_nil(next(value), ("kind %q must be non-empty"):format(kind))
		end
	end)

	it("survives the exact call RecipeDetails makes, without raising", function()
		realLibWith({ [TRANSMUTE] = { t = { 1385 } } })
		loadShim()
		assert.has_no.errors(function()
			ns.ItemLink.RecipeDetails(ALCHEMY, TRANSMUTE)
		end)
	end)

	it("produces source LABELS through the real consumer", function()
		realLibWith({ [TRANSMUTE] = { t = { 1385 }, v = { 42 } } })
		loadShim()
		local _, sources = ns.ItemLink.RecipeDetails(ALCHEMY, TRANSMUTE)
		assert.is_table(sources)
		assert.is_true(#sources >= 2, "expected both kinds to yield a label")
	end)

	it("yields no labels for a recipe the library has no sources for", function()
		realLibWith({})
		loadShim()
		local _, sources = ns.ItemLink.RecipeDetails(ALCHEMY, TRANSMUTE)
		assert.is_nil(sources)
	end)

	it("still answers on the SECOND read, when the cache is serving it", function()
		realLibWith({ [TRANSMUTE] = { t = { 1385 } } })
		loadShim()
		ns.ItemLink.RecipeDetails(ALCHEMY, TRANSMUTE)
		assert.has_no.errors(function()
			ns.ItemLink.RecipeDetails(ALCHEMY, TRANSMUTE)
		end)
	end)
end)
