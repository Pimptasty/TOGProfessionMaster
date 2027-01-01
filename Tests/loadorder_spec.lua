---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path

local TOCS = {
	"UltimateProfessionMaster.toc",
	"UltimateProfessionMaster_TBC.toc",
	"UltimateProfessionMaster_Wrath.toc",
	"UltimateProfessionMaster_Cata.toc",
	"UltimateProfessionMaster_Mists.toc",
	"UltimateProfessionMaster_Mainline.toc",
}

local function read(path)
	local f = assert(io.open(path, "r"), "missing file: " .. path)
	local body = f:read("*a")
	f:close()
	return body
end

local function code(path)
	local body = read(path)
	body = body:gsub("%-%-%[%[.-%]%]", " ")
	body = body:gsub("%-%-[^\n]*", " ")
	return body
end

local function tocFiles(path)
	local out = {}
	for line in read(path):gmatch("[^\r\n]+") do
		line = line:match("^%s*(.-)%s*$")
		if line ~= "" and not line:match("^#") and line:lower():match("%.lua$") then
			out[#out + 1] = line:gsub("\\", "/"):lower()
		end
	end
	return out
end

local function indexOf(list, name)
	for i = 1, #list do
		if list[i] == name then return i end
	end
	return nil
end

describe("no GUI file captures a shared helper at file scope", function()
	local function guiFiles()
		local out = {}
		local p = io.popen('ls GUI/*.lua 2>/dev/null || dir /b GUI\\*.lua 2>nul')
		if p then
			for line in p:lines() do
				line = line:match("^%s*(.-)%s*$")
				if line ~= "" then
					out[#out + 1] = line:match("GUI/") and line or ("GUI/" .. line)
				end
			end
			p:close()
		end
		return out
	end

	it("finds the GUI sources to check", function()
		assert.is_true(#guiFiles() >= 8,
			"expected to enumerate the GUI sources; got " .. #guiFiles())
	end)

	it("uses a call-time wrapper, never `local X = addon.UI.Y`", function()
		local offenders = {}
		for _, path in ipairs(guiFiles()) do
			for line in code(path):gmatch("[^\r\n]+") do
				local name = line:match("^local%s+([%w_]+)%s*=%s*addon%.UI%.[%w_]+%s*$")
				if name then
					offenders[#offenders + 1] = path .. " -> local " .. name
				end
			end
		end
		table.sort(offenders)
		assert.equal("", table.concat(offenders, " | "),
			"file-scope capture of addon.UI.* makes SharedWidgets' TOC position "
			.. "load-bearing; wrap it instead: local function f(x) return addon.UI.F(x) end")
	end)
end)

describe("every TOC loads SharedWidgets before the tabs that use it", function()
	local CONSUMERS = {
		"gui/browsertab.lua",
		"gui/cooldownstab.lua",
		"gui/missingrecipestab.lua",
		"gui/craftingtab.lua",
		"gui/ahprofittab.lua",
		"gui/guildtab.lua",
		"gui/settings.lua",
	}

	for _, toc in ipairs(TOCS) do
		it(toc .. " puts SharedWidgets first", function()
			local files = tocFiles(toc)
			local shared = indexOf(files, "gui/sharedwidgets.lua")
			assert.is_not_nil(shared, toc .. " does not load GUI/SharedWidgets.lua at all")

			local late = {}
			for _, consumer in ipairs(CONSUMERS) do
				local at = indexOf(files, consumer)
				if at and at < shared then late[#late + 1] = consumer end
			end
			table.sort(late)
			assert.equal("", table.concat(late, " | "),
				toc .. " loads these before GUI/SharedWidgets.lua")
		end)
	end

	it("the sweep — every file reading addon.UI is in the CONSUMERS list", function()
		local missing = {}
		local files = tocFiles(TOCS[1])
		for _, path in ipairs(files) do
			if path:match("^gui/") and path ~= "gui/sharedwidgets.lua" then
				local body = code(path)
				if body:match("addon%.UI%.") then
					local listed = false
					for _, c in ipairs(CONSUMERS) do
						if c == path then listed = true break end
					end
					if not listed then missing[#missing + 1] = path end
				end
			end
		end
		table.sort(missing)
		assert.equal("", table.concat(missing, " | "),
			"these read addon.UI but are not in the CONSUMERS ordering check")
	end)
end)

describe("every TOC declares the same dependencies", function()
	local function header(path, key)
		for line in read(path):gmatch("[^\r\n]+") do
			local v = line:match("^##%s*" .. key .. ":%s*(.-)%s*$")
			if v then return v end
		end
		return nil
	end

	for _, key in ipairs({ "Dependencies", "OptionalDeps" }) do
		it("agrees on ## " .. key .. " in every non-Forever TOC", function()
			local base = header(TOCS[1], key)
			assert.is_truthy(base, key .. " missing from " .. TOCS[1])
			for i = 2, #TOCS do
				assert.equal(base, header(TOCS[i], key), TOCS[i] .. " differs on ## " .. key)
			end
		end)
	end

	it("hard-requires every addon the code resolves through LibStub without a fallback", function()
		local deps = header(TOCS[1], "Dependencies")
		for _, name in ipairs({ "Ace3", "DeltaSync", "GuildRoster", "ProfessionDB", "ItemDB",
		                        "AceCommQueue-1.0", "VersionCheck-1.0" }) do
			assert.is_truthy(deps:find(name, 1, true), name .. " is not in ## Dependencies")
		end
	end)
end)

local CAMELOT = "UltimateProfessionMaster_Camelot.toc"
local FOREVER_EMBEDS = {
	"libs/libdatabroker-1.1/libdatabroker-1.1.lua",
	"libs/libdbicon-1.0/libdbicon-1.0.lua",
}

describe("the WoW Forever TOC", function()
	local function header(path, key)
		for line in read(path):gmatch("[^\r\n]+") do
			local v = line:match("^##%s*" .. key .. ":%s*(.-)%s*$")
			if v then return v end
		end
		return nil
	end

	local function depSet(s)
		local out = {}
		for name in (s or ""):gmatch("[^,%s]+") do out[name] = true end
		return out
	end

	it("loads the embedded libraries first, LibDataBroker before LibDBIcon", function()
		local files = tocFiles(CAMELOT)
		for i, lib in ipairs(FOREVER_EMBEDS) do
			assert.equal(lib, files[i])
		end
	end)

	it("then loads exactly what the base TOC loads, in the same order", function()
		local files, base = tocFiles(CAMELOT), tocFiles(TOCS[1])
		local rest = {}
		for i = #FOREVER_EMBEDS + 1, #files do rest[#rest + 1] = files[i] end
		assert.same(base, rest)
	end)

	it("ships both embedded files", function()
		for _, lib in ipairs(FOREVER_EMBEDS) do
			local f = io.open(lib:gsub("^libs/", "Libs/"), "r")
			assert.is_truthy(f, "missing " .. lib)
			if f then f:close() end
		end
	end)

	it("lists LibDBIcon only as optional, and otherwise depends on what the base does", function()
		local base = depSet(header(TOCS[1], "Dependencies"))
		base["LibDBIcon-1.0"] = nil
		assert.same(base, depSet(header(CAMELOT, "Dependencies")))
		assert.is_true(depSet(header(CAMELOT, "OptionalDeps"))["LibDBIcon-1.0"] == true)
	end)

	it("carry no packager embed marker", function()
		for _, lib in ipairs(FOREVER_EMBEDS) do
			assert.is_nil(read(lib:gsub("^libs/", "Libs/")):find("@curseforge-project-slug", 1, true),
				lib .. " carries the packager's embed marker; remove it")
		end
	end)

	it("is the only TOC that embeds them", function()
		for _, toc in ipairs(TOCS) do
			for _, lib in ipairs(FOREVER_EMBEDS) do
				assert.is_nil(indexOf(tocFiles(toc), lib), toc .. " loads " .. lib)
			end
		end
	end)
end)
