---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns

setup(function()
	ns = env.initDb()
	env.priceDB()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
	env.loadModule("Modules/SyncLog.lua")
	env.loadModule("Modules/Price.lua")
	env.loadModule("Modules/ReagentWatch.lua")
	env.loadModule("Modules/AHScanner.lua")
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
	env.loadModule("Modules/Crafting/CraftQueue.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("GUI/MainWindow.lua")
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true } })
	ns.Print = function() end
end)

local function pathTo(target)
	---@type table<any, table|false>
	local seen = { [target] = false }
	local queue, head = {}, 1
	local function push(obj, from, label)
		local t = type(obj)
		if (t == "table" or t == "function" or t == "userdata") and seen[obj] == nil then
			seen[obj] = { from = from, label = label }
			queue[#queue + 1] = obj
		end
		if obj == target and seen[target] == false then
			seen[target] = { from = from, label = label }
		end
	end
	push(_G, nil, "_G")
	push(debug.getregistry(), nil, "registry")
	while head <= #queue and not seen[target] do
		local obj = queue[head]; head = head + 1
		local t = type(obj)
		if t == "table" then
			local mt = getmetatable(obj)
			local mode = type(mt) == "table" and rawget(mt, "__mode") or nil
			if mt then push(mt, obj, "<metatable>") end
			local weakK = mode and tostring(mode):find("k")
			local weakV = mode and tostring(mode):find("v")
			for k, v in next, obj do
				if not weakK then push(k, obj, "<key>") end
				if not weakV then push(v, obj, "." .. tostring(k)) end
			end
		elseif t == "function" then
			local i = 1
			while true do
				local name, v = debug.getupvalue(obj, i)
				if not name then break end
				push(v, obj, "<upvalue " .. name .. ">")
				i = i + 1
			end
			local fenv = getfenv(obj)
			if fenv ~= _G then push(fenv, obj, "<env>") end
		end
	end
	if not seen[target] then return nil end
	local parts, node = {}, target
	while node and seen[node] do
		table.insert(parts, 1, seen[node].label)
		node = seen[node].from
	end
	return table.concat(parts, " -> ")
end

local function survivesReload(path, field, draw)
	env.loadModule(path)
	local held = setmetatable({}, { __mode = "v" })
	held[1] = ns[field]
	assert.is_table(held[1], "the module did not publish ns." .. field)
	if draw then env.drawTab(held[1]) end
	env.loadModule(path)
	assert.are_not.equal(held[1], ns[field], "the reload did not replace ns." .. field)
	env.installFrames()
	collectgarbage("collect")
	collectgarbage("collect")
	if held[1] == nil then return false end
	return true, pathTo(held[1]) or "(no path found from _G or the registry)"
end

local function replacedSurvivors(path)
	env.loadModule(path)
	local before = {}
	for k, v in pairs(ns) do
		if type(v) == "table" then before[k] = v end
	end
	env.installFrames()
	env.loadModule(path)
	local held = setmetatable({}, { __mode = "v" })
	local keys = {}
	for k, old in pairs(before) do
		if ns[k] ~= old then
			keys[#keys + 1] = k
			held[k] = old
		end
		before[k] = nil
	end
	env.installFrames()
	collectgarbage("collect")
	collectgarbage("collect")
	local out = {}
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, k in ipairs(keys) do
		if held[k] ~= nil then
			out[#out + 1] = "ns." .. tostring(k) .. " held by: "
				.. (pathTo(held[k]) or "(no path found from _G or the registry)")
		end
	end
	return out, #keys
end

describe("a reloaded module lets every table it replaced go", function()
	for _, path in ipairs({
		"Scanner.lua",
		"Modules/HashManager.lua",
		"Modules/ReagentWatch.lua",
		"Modules/SyncLog.lua",
		"Modules/CommTest.lua",
		"Modules/AHScanner.lua",
		"Modules/Price.lua",
		"Modules/CooldownAlerts.lua",
		"Modules/Crafting/CraftingEngine.lua",
		"Modules/Crafting/CraftQueue.lua",
		"GUI/MinimapButton.lua",
		"GUI/MainWindow.lua",
		"GUI/SharedWidgets.lua",
		"GUI/ReagentTracker.lua",
		"GUI/Settings.lua",
		"Tooltip.lua",
	}) do
		it(path, function()
			local alive, replaced = replacedSurvivors(path)
			assert.equal("", table.concat(alive, " | "),
				path .. ": " .. #alive .. " of " .. replaced .. " replaced table(s) survived a reload")
		end)
	end
end)

describe("a reloaded tab lets its previous copy go", function()
	for _, case in ipairs({
		{ "GUI/BrowserTab.lua",        "BrowserTab" },
		{ "GUI/CooldownsTab.lua",      "CooldownsTab" },
		{ "GUI/MissingRecipesTab.lua", "MissingRecipesTab" },
		{ "GUI/GuildTab.lua",          "GuildTab" },
		{ "GUI/AHProfitTab.lua",       "AHProfitTab" },
		{ "GUI/CraftingTab.lua",       "CraftingTab" },
	}) do
		it(case[2] .. ", after drawing", function()
			local alive, path = survivesReload(case[1], case[2], true)
			assert.is_false(alive, case[2] .. " is still alive after a reload, held by: " .. tostring(path))
		end)
	end
end)
