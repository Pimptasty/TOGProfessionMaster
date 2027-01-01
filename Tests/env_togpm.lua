---@diagnostic disable: duplicate-set-field

package.path = "./Tests/?.lua;" .. package.path

local wow    = require("env.wow")
local ace    = require("env.ace")
local libs   = require("env.libs")
local frames = require("env.frames")
local guild = require("env_guild")

local M = { wow = wow, guild = guild, ace = ace, libs = libs, frames = frames }

M.DEFAULTS = {
	playerName = "Testchar",
	realmName  = "Testrealm",
	faction    = "Horde",
	guildName  = "Testguild",
	serverTime = 1000,
}

local booted

local function installIdentity()
	_G.IsInGuild    = function() return M.guildName ~= nil end
	_G.GetGuildInfo = function()
		if not M.guildName then return nil end
		return M.guildName, guild.model.guildRankName, guild.model.guildRankIndex
	end
	_G.UnitName            = function() return M.playerName end
	_G.GetRealmName        = function() return M.realmName end
	_G.GetNormalizedRealmName = function() return M.realmName end
	_G.UnitFactionGroup    = function() return M.faction end
	_G.GetServerTime       = function() return M.serverTime end
end
M.installIdentity = installIdentity

local drawn = {}
---@type string|nil
local releaseFailure

local function releaseDrawn()
	if #drawn == 0 then return end
	local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
	local failed = {}
	for i = #drawn, 1, -1 do
		local c = drawn[i]
		drawn[i] = nil
		if AceGUI and not c._togpmEnvReleased then
			local ok, err = pcall(AceGUI.Release, AceGUI, c)
			if not ok then failed[#failed + 1] = tostring(err) end
		end
	end
	if #failed > 0 then
		releaseFailure = "env_togpm: releasing a drawn container raised: " .. table.concat(failed, " | ")
	end
end

wow.deferCollection(true)
local collectedFor

local function currentSpecFile()
	for level = 2, 60 do
		local info = debug.getinfo(level, "S")
		if not info then return nil end
		local src = info.source or ""
		if src:find("_spec%.lua$") then return src end
	end
	return nil
end

function M.install()
	releaseDrawn()
	for k, v in pairs(M.DEFAULTS) do rawset(M, k, v) end
	frames.reset()
	local AceTimer = LibStub and LibStub("AceTimer-3.0", true)
	local active = AceTimer and AceTimer.activeTimers
	if type(active) == "table" then
		for id in pairs(active) do active[id] = nil end
	end
	guild.resetState()
	guild.model.realm     = M.realmName
	guild.model.guildName = M.guildName
	guild.model.inGuild   = M.guildName ~= nil

	installIdentity()

	_G.floor               = math.floor
	_G.ceil                = math.ceil
	_G.abs                 = math.abs
	_G.date                = os.date

	_G.C_AddOns = _G.C_AddOns or {}
	_G.C_AddOns.LoadAddOn = function() end

	M.profiler = { enabled = true, addons = {}, application = {}, overall = {} }
	_G.Enum.AddOnProfilerMetric = {
		SessionAverageTime = 0, RecentAverageTime = 1, EncounterAverageTime = 2,
		LastTime = 3, PeakTime = 4, CountTimeOver1Ms = 5, CountTimeOver5Ms = 6,
		CountTimeOver10Ms = 7, CountTimeOver50Ms = 8, CountTimeOver100Ms = 9,
		CountTimeOver500Ms = 10, CountTimeOver1000Ms = 11,
	}
	_G.C_AddOnProfiler = {
		IsEnabled            = function() return M.profiler.enabled end,
		GetAddOnMetric       = function(name, metric) return (M.profiler.addons[name] or {})[metric] or 0 end,
		GetApplicationMetric = function(metric) return M.profiler.application[metric] or 0 end,
		GetOverallMetric     = function(metric) return M.profiler.overall[metric] or 0 end,
		GetTopKAddOnsForMetric = function(metric, k)
			local rows = {}
			for name, metrics in pairs(M.profiler.addons) do
				rows[#rows + 1] = { addOnName = name, metricValue = metrics[metric] or 0 }
			end
			table.sort(rows, function(a, b) return a.metricValue > b.metricValue end)
			while #rows > k do rows[#rows] = nil end
			return rows
		end,
	}

	if booted then
		M.setRecipeDB(nil)
		if booted.lib and booted.lib.db and booted.lib.db.ResetDB then
			booted.lib.db:ResetDB()
		end
	end

	local file = currentSpecFile()
	if file ~= collectedFor then
		collectedFor = file
		wow.collect()
	end

	if releaseFailure then
		local msg = releaseFailure
		releaseFailure = nil
		error(msg, 0)
	end
end

M.install()

M.ACE = {
	"AceLocale-3.0", "AceAddon-3.0", "AceEvent-3.0", "AceTimer-3.0",
	"AceSerializer-3.0", "AceHook-3.0", "AceConsole-3.0", "AceComm-3.0",
	"AceDB-3.0", "AceGUI-3.0",
}

M.LIBS = { "AceCommQueue-1.0", "DeltaSync-1.0", "LibAceGUIWidgets-1.0" }

M.CORE = {
	"Locale/_init.lua",
	"Locale/enUS.lua",
	"TOGProfessionMaster.lua",
	"Compat.lua",
	"Modules/LegacyImport.lua",
	"Modules/RecipeGate.lua",
}

M.FOLDER = "UltimateProfessionMaster"

M.VERSION = "v9.9.9-test"

function M.boot()
	if booted then return booted end
	M.install()
	wow.addonMetadata[M.FOLDER] = { Version = M.VERSION }

	ace.load(unpack(M.ACE))
	for _, name in ipairs(M.LIBS) do
		if not libs.available(name) then
			error("env_togpm: required library not installed: " .. libs.pathsOf(name)[1] ..
				"\nEvery TOG addon test env loads real libraries from the sibling AddOns" ..
				" folder — check the install rather than stubbing it.")
		end
		libs.load(name)
	end

	local ns = {}
	for _, path in ipairs(M.CORE) do
		wow.loadAddonFile(path, M.FOLDER, ns)
	end
	M.addonPrint = ns.Print
	M.libPrint, M.libPrintf = ns.lib.Print, ns.lib.Printf

	booted = ns
	return ns
end

function M.installFrames()
	M.install()
	return frames
end

function M.spellsExist(...)
	for i = 1, select("#", ...) do
		local id = (select(i, ...))
		wow.spells[id] = wow.spells[id] or { name = "Spell " .. tostring(id) }
	end
	return M
end

local ITEM_API_NAMESPACED = {
	GetItemInfo         = "GetItemInfo",
	GetItemInfoInstant  = "GetItemInfoInstant",
	GetItemIcon         = "GetItemIconByID",
	GetItemCount        = "GetItemCount",
	GetItemQualityColor = "GetItemQualityColor",
	GetItemCooldown     = "GetItemCooldown",
}

function M.itemAPI(bareName, fn)
	local namespaced = ITEM_API_NAMESPACED[bareName]
	assert(namespaced, "unknown item API: " .. tostring(bareName))
	_G[bareName] = fn
	_G.C_Item = _G.C_Item or {}
	_G.C_Item[namespaced] = fn
	return M
end

function M.aceGUI()
	M.boot()
	ace.load("AceGUI-3.0")
	return LibStub("AceGUI-3.0")
end

function M.tradeSkillSession(profName, recipes, opts)
	recipes = recipes or {}
	opts    = opts or {}
	local crafted = {}

	local skills = { { name = "Professions", isHeader = true } }
	for _, p in ipairs(opts.knows or { { name = profName or "Alchemy", rank = 300, max = 300 } }) do
		skills[#skills + 1] = p
	end
	_G.GetNumSkillLines = function() return #skills end
	_G.GetSkillLineInfo = function(i)
		local s = skills[i]
		if not s then return nil end
		return s.name, s.isHeader or false, true, s.rank or 0, 0, 0, s.max or 0
	end
	_G.ExpandSkillHeader = function(_index) end

	_G.GetTradeSkillLine        = function() return profName or "Alchemy", 300, 300 end
	_G.GetNumTradeSkills        = function() return #recipes end
	_G.GetTradeSkillInfo        = function(i)
		local r = recipes[i]
		if not r then return nil end
		return r.name, r.difficulty or "optimal", r.available or 1, r.isExpanded
	end
	_G.GetTradeSkillIcon        = function(i) return recipes[i] and (recipes[i].icon or 1) or nil end
	_G.GetTradeSkillItemLink    = function(i) return recipes[i] and recipes[i].link or nil end
	_G.GetTradeSkillNumReagents = function(i) return #((recipes[i] or {}).reagents or {}) end
	_G.GetTradeSkillReagentInfo = function(i, j)
		local r = ((recipes[i] or {}).reagents or {})[j]
		if not r then return nil end
		return r.name, r.texture or 1, r.need or 1, r.have or 0
	end
	_G.GetTradeSkillReagentItemLink = function(i, j)
		local r = ((recipes[i] or {}).reagents or {})[j]
		return r and r.link or nil
	end
	_G.DoTradeSkill = function(i, n) crafted[#crafted + 1] = { index = i, count = n or 1 } end
	_G.CloseTradeSkill = function() end

	_G.GetNumCrafts             = function() return #recipes end
	_G.GetCraftInfo             = function(i)
		local r = recipes[i]
		if not r then return nil end
		return r.name, r.subSpellName or "", r.difficulty or "optimal", r.available or 1
	end
	_G.GetCraftIcon             = function(i) return recipes[i] and (recipes[i].icon or 1) or nil end
	_G.GetCraftItemLink         = function(i) return recipes[i] and recipes[i].link or nil end
	_G.GetCraftNumReagents      = function(i) return #((recipes[i] or {}).reagents or {}) end
	_G.GetCraftReagentInfo      = function(i, j)
		local r = ((recipes[i] or {}).reagents or {})[j]
		if not r then return nil end
		return r.name, r.texture or 1, r.need or 1, r.have or 0
	end
	_G.GetCraftReagentItemLink  = function(i, j)
		local r = ((recipes[i] or {}).reagents or {})[j]
		return r and r.link or nil
	end
	_G.GetCraftDisplaySkillLine = function() return profName or "Enchanting" end
	_G.GetCraftedItemStatText   = function() return "" end
	_G.DoCraft = function(i) crafted[#crafted + 1] = { index = i, count = 1 } end

	local Engine = booted and booted.CraftingEngine
	if Engine and Engine.OnProfessionShow and not opts.closed then
		pcall(function() Engine:OnProfessionShow() end)
	end

	return crafted
end

function M.drawTab(tab, opts)
	opts = opts or {}
	local GUI = M.aceGUI()
	local container = GUI:Create(opts.widget or "SimpleGroup")
	container._togpmEnvReleased = nil
	container:SetCallback("OnRelease", function(w) w._togpmEnvReleased = true end)
	drawn[#drawn + 1] = container
	container:SetAutoAdjustHeight(false)
	container:SetLayout(opts.layout or "List")
	container:SetWidth(opts.width or 700)
	container:SetHeight(opts.height or 480)
	container.frame:ClearAllPoints()
	container.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	container.frame:SetParent(UIParent)
	container.frame:Show()
	tab:Draw(container)
	return container, GUI
end

function M.countWidgets(container)
	local n = 0
	local function walk(w)
		for _, child in ipairs(w.children or {}) do
			n = n + 1
			walk(child)
		end
	end
	walk(container)
	return n
end

local function forgetOwner(ns, owner)
	local registries = {
		ns.callbacks and ns.callbacks.events,
		ns.lib and ns.lib.callbacks and ns.lib.callbacks.events,
		guild.lib and guild.lib.callbacks and guild.lib.callbacks.events,
		type(ns._itemDB) == "table" and ns._itemDB.callbacks and ns._itemDB.callbacks.events,
	}
	local AceEvent = LibStub and LibStub("AceEvent-3.0", true)
	if AceEvent then
		registries[#registries + 1] = AceEvent.events and AceEvent.events.events
		registries[#registries + 1] = AceEvent.messages and AceEvent.messages.events
	end
	for i = 1, #registries do
		local events = registries[i]
		if type(events) == "table" then
			for _, byOwner in pairs(events) do
				if type(byOwner) == "table" then byOwner[owner] = nil end
			end
		end
	end
end

function M.loadModule(path)
	local ns = M.boot()
	local before = {}
	for k, v in pairs(ns) do
		if type(v) == "table" then before[k] = v end
	end
	local result = wow.loadAddonFile(path, M.FOLDER, ns)
	for k, old in pairs(before) do
		if ns[k] ~= old then forgetOwner(ns, old) end
	end
	return result
end

function M.loadCraftingTab()
	for _, path in ipairs({
		"Data/CooldownIds.lua",
		"Modules/HashManager.lua",
		"Scanner.lua",
		"Modules/Price.lua",
		"Modules/ReagentWatch.lua",
		"Modules/AHScanner.lua",
		"Modules/Crafting/CraftingEngine.lua",
		"Modules/Crafting/CraftQueue.lua",
		"GUI/SharedWidgets.lua",
		"GUI/MainWindow.lua",
		"GUI/CraftingTab.lua",
	}) do
		M.loadModule(path)
	end
	return M.boot().CraftingTab
end

local dbInit

function M.initDb()
	local ns = M.boot()
	if not dbInit then
		ns.lib:OnInitialize()
		dbInit = true
	end
	return ns
end

function M.deltaSync()
	M.boot()
	return LibStub("DeltaSync-1.0")
end

function M.roster(members, ready)
	local lib = guild.freshRoster()
	guild.setMembers(members or {})
	guild.model.realm     = M.realmName
	guild.model.guildName = M.guildName
	guild.model.inGuild   = M.guildName ~= nil
	installIdentity()

	guild.fire(lib, "PLAYER_LOGIN")
	if ready ~= false then
		for _ = 1, (lib.STABLE_THRESHOLD or 2) + 1 do
			guild.fire(lib, "GUILD_ROSTER_UPDATE")
		end
	end

	local ns = M.boot()
	ns.Scanner = ns.Scanner or {}
	ns.Scanner.GuildRoster = lib
	return lib
end

function M.noRoster()
	local ns = M.boot()
	if ns.Scanner then ns.Scanner.GuildRoster = nil end
end

local profDB

function M.professionDB()
	if profDB ~= nil then
		if profDB then
			LibStub.libs["LibProfessionDB-1.0"] = profDB
			LibStub.minors["LibProfessionDB-1.0"] = profDB.MINOR or LibStub.minors["LibProfessionDB-1.0"]
		end
		return profDB or nil
	end
	M.boot()
	if not libs.available("LibProfessionDB-1.0") then profDB = false; return nil end
	libs.load("LibProfessionDB-1.0")
	for _, file in ipairs({ "Data/Vanilla/_core/Alchemy.lua", "Data/Vanilla/enUS/Alchemy.lua" }) do
		local chunk = loadfile(libs.pathOf("LibProfessionDB-1.0", file))
		if not chunk then profDB = false; return nil end
		chunk("ProfessionDB", {})
	end
	profDB = LibStub("LibProfessionDB-1.0", true) or false
	return profDB or nil
end

function M.priceDB()
	M.boot()
	libs.forget("LibItemDB-1.0")
	libs.load("LibItemDB-1.0")
	local DB = assert(LibStub("LibItemDB-1.0", true),
		"the real LibItemDB did not load; refusing to test against a stub")
	local folder = libs.pathsOf("LibItemDB-1.0")[1]:gsub("[^/\\]+$", "")
	wow.loadAddonFile(folder .. "Price/Sources.lua", "ItemDB")
	wow.loadAddonFile(folder .. "Price/Scanner.lua", "ItemDB")
	assert(type(DB.GetPrice) == "function" and type(DB.StartTargetedScan) == "function",
		"ItemDB's Price/ files did not install on the library (MINOR 25+ expected)")
	_G.LibItemDB_PriceDB = {}
	_G.Auctionator, _G.AucAdvanced, _G.TSM_API = nil, nil, nil
	M.boot()._itemDB = DB
	return DB
end

function M.setRecipeDB(db)
	local ns = M.boot()
	ns.recipeDB          = db or {}
	ns._craftedItemMap   = nil
	ns._recipeItemIndex  = nil
	ns._recipeProfIndex  = nil
	ns._itemStatText   = nil
	ns._itemTTText     = nil
	return ns.recipeDB
end

function M.resetDb()
	local ns = M.initDb()
	ns.Print = M.addonPrint
	ns.lib.Print, ns.lib.Printf = M.libPrint, M.libPrintf
	local g  = ns.guildDb.global
	for key, value in pairs(g) do
		if type(value) == "table" then
			for k in pairs(value) do value[k] = nil end
		else
			g[key] = nil
		end
	end
	for _, key in ipairs({ "recipes", "skills", "cooldowns", "specializations", "talents",
	                       "altClaims", "accountChars", "lastScan",
	                       "hashes", "pendingPurge", "guildRegistry" }) do
		if type(g[key]) ~= "table" then g[key] = {} end
	end
	g.altGroups = {}
	return g
end

function M.newGdb()
	return {
		recipes         = {},
		skills          = {},
		cooldowns       = {},
		specializations = {},
		talents         = {},
		altGroups       = {},
		altClaims       = {},
		accountChars    = {},
		lastScan        = {},
		hashes          = {},
	}
end

return M
