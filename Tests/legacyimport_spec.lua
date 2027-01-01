---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local FLAVOURS = { "", "_TBC", "_Wrath", "_Cata", "_Mists", "_Mainline", "_Camelot" }

local function read(path)
	local f = assert(io.open(path, "r"), "missing file: " .. path)
	local body = f:read("*a")
	f:close()
	return body
end

describe("LegacyImport", function()
	local ns, LI, savedAddOns, loadCalls

	local function clear()
		_G.TOGPM_Settings, _G.TOGPM_GuildDB = nil, nil
		_G.UPM_Settings, _G.UPM_GuildDB = nil, nil
	end

	local function addOns(isLoaded, onLoad)
		loadCalls = {}
		_G.C_AddOns = setmetatable({
			IsAddOnLoaded = function() return isLoaded end,
			LoadAddOn = function(name)
				loadCalls[#loadCalls + 1] = name
				if onLoad then return onLoad() end
				return false, "DISABLED"
			end,
		}, { __index = savedAddOns })
	end

	setup(function()
		ns = env.boot()
		LI = ns.LegacyImport
	end)

	before_each(function()
		savedAddOns = _G.C_AddOns
		clear()
	end)

	after_each(function()
		_G.C_AddOns = savedAddOns
		clear()
	end)

	it("is loaded and names the old folder and both saved tables", function()
		assert.is_table(LI)
		assert.equal("TOGProfessionMaster", LI.LEGACY_FOLDER)
		assert.same({
			{ old = "TOGPM_Settings", new = "UPM_Settings" },
			{ old = "TOGPM_GuildDB",  new = "UPM_GuildDB" },
		}, LI.PAIRS)
	end)

	it("copies both old tables into the new names and stamps the old ones", function()
		addOns(true)
		_G.TOGPM_Settings = { profiles = { Default = { debug = true } } }
		_G.TOGPM_GuildDB  = { global = { skills = { ["Bob-Realm"] = { [171] = { 300, 300 } } } } }
		local outcome = LI.Run()
		assert.equal("imported", outcome)
		assert.same({ Default = { debug = true } }, _G.UPM_Settings.profiles)
		assert.same({ 300, 300 }, _G.UPM_GuildDB.global.skills["Bob-Realm"][171])
		assert.is_number(_G.TOGPM_Settings[LI.IMPORTED_MARK])
		assert.is_number(_G.TOGPM_GuildDB[LI.IMPORTED_MARK])
		assert.are_not.equal(_G.TOGPM_GuildDB.global, _G.UPM_GuildDB.global)
		assert.equal(0, #loadCalls)
	end)

	it("copies rather than shares, so the old table stays a backup", function()
		addOns(true)
		_G.TOGPM_Settings = { profiles = { Default = { debug = true } } }
		LI.Run()
		_G.UPM_Settings.profiles.Default.debug = false
		assert.is_true(_G.TOGPM_Settings.profiles.Default.debug)
	end)

	it("does nothing on a later login once the old tables are stamped", function()
		addOns(true)
		_G.TOGPM_Settings = { profiles = { Default = { debug = true } } }
		assert.equal("imported", LI.Run())
		_G.UPM_Settings.profiles.Default.debug = false
		assert.equal("kept", LI.Run())
		assert.is_false(_G.UPM_Settings.profiles.Default.debug)
	end)

	it("merges into a new table that already exists: its own values win, gaps are filled", function()
		addOns(true)
		_G.UPM_Settings  = { profiles = { Default = { debug = false } } }
		_G.TOGPM_Settings = { profiles = { Default = { debug = true, minimap = { hide = true } } } }
		assert.equal("imported", LI.Run())
		assert.is_false(_G.UPM_Settings.profiles.Default.debug)
		assert.same({ hide = true }, _G.UPM_Settings.profiles.Default.minimap)
		assert.is_number(_G.UPM_Settings[LI.IMPORTED_MARK])
	end)

	it("keeps the longer of two lists whole instead of mixing entries", function()
		local dest = { list = { "a" } }
		LI.MergeMissing(dest, { list = { "x", "y" } })
		assert.same({ "x", "y" }, dest.list)
		local keep = { list = { "a", "b", "c" } }
		LI.MergeMissing(keep, { list = { "x" } })
		assert.same({ "a", "b", "c" }, keep.list)
	end)

	it("imports one table when only one old table exists", function()
		addOns(true)
		_G.TOGPM_GuildDB = { global = { hashes = {} } }
		assert.equal("imported", LI.Run())
		assert.is_table(_G.UPM_GuildDB)
		assert.is_nil(_G.UPM_Settings)
	end)

	it("loads the old folder when its data is not there yet", function()
		addOns(false, function()
			_G.TOGPM_Settings = { profiles = {} }
			return true
		end)
		assert.equal("imported", LI.Run())
		assert.same({ "TOGProfessionMaster" }, loadCalls)
		assert.is_table(_G.UPM_Settings)
	end)

	it("reports why the old folder would not load", function()
		addOns(false)
		local outcome, reason = LI.Run()
		assert.equal("none", outcome)
		assert.equal("DISABLED", reason)
	end)

	it("does not try to load an old folder that is already loaded but empty", function()
		addOns(true)
		local outcome, reason = LI.Run()
		assert.equal("none", outcome)
		assert.is_nil(reason)
		assert.equal(0, #loadCalls)
	end)

	it("tells the player when data came across or the old folder failed, and nothing otherwise", function()
		assert.is_string(LI.Message("imported"))
		local failed = LI.Message("none", "DISABLED")
		assert.is_truthy(failed:find("DISABLED", 1, true))
		assert.is_nil(LI.Message("none", "MISSING"))
		assert.is_nil(LI.Message("none"))
		assert.is_nil(LI.Message("kept"))
	end)

	it("copies a table that refers to itself without looping", function()
		local t = { name = "x" }
		t.self = t
		local c = LI.CopyTable(t)
		assert.equal(c, c.self)
		assert.are_not.equal(t, c)
	end)
end)

describe("the renamed folder's packaging", function()
	it("every addon TOC saves under the new names and loads the old folder first", function()
		for _, suffix in ipairs(FLAVOURS) do
			local toc = read("UltimateProfessionMaster" .. suffix .. ".toc")
			assert.is_truthy(toc:find("## SavedVariables: UPM_Settings UPM_GuildDB", 1, true), suffix)
			assert.is_truthy(toc:find("## OptionalDeps: TOGProfessionMaster,", 1, true), suffix)
			assert.is_truthy(toc:find("Interface\\AddOns\\UltimateProfessionMaster\\icons", 1, true), suffix)
			assert.is_truthy(toc:find("\nModules\\LegacyImport.lua\n", 1, true), suffix)
			assert.is_nil(toc:find("TOGPM_", 1, true), suffix)
		end
	end)

	it("the old-settings folder has a TOC for every flavour, declaring the old names and no addon code", function()
		for _, suffix in ipairs(FLAVOURS) do
			local toc = read("TOGProfessionMaster/TOGProfessionMaster" .. suffix .. ".toc")
			assert.is_truthy(toc:find("## SavedVariables: TOGPM_Settings TOGPM_GuildDB", 1, true), suffix)
			assert.is_nil(toc:find("LoadOnDemand", 1, true), suffix)
			local files = {}
			for line in toc:gmatch("[^\r\n]+") do
				if not line:find("^#") then files[#files + 1] = line end
			end
			assert.same({ "Legacy.lua" }, files, suffix)
		end
	end)

	it("each old-settings TOC carries the same Interface line as the matching addon TOC", function()
		for _, suffix in ipairs(FLAVOURS) do
			local new = read("UltimateProfessionMaster" .. suffix .. ".toc"):match("## Interface:%s*([^\r\n]+)")
			local old = read("TOGProfessionMaster/TOGProfessionMaster" .. suffix .. ".toc"):match("## Interface:%s*([^\r\n]+)")
			assert.equal(new, old, suffix)
		end
	end)

	it(".pkgmeta packages the new folder and ships the old-settings folder beside it", function()
		local meta = read(".pkgmeta")
		assert.is_truthy(meta:find("package-as: UltimateProfessionMaster\n", 1, true))
		local move = "move-folders:\n  UltimateProfessionMaster/TOGProfessionMaster: TOGProfessionMaster\n"
		assert.is_truthy(meta:find(move, 1, true))
	end)
end)
