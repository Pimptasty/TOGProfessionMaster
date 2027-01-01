---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path

local function code(path)
	local f = assert(io.open(path, "r"), "missing source file: " .. path)
	local body = f:read("*a")
	f:close()
	body = body:gsub("%-%-%[%[.-%]%]", " ")
	body = body:gsub("%-%-[^\n]*", " ")
	return body
end

local SOURCES = {
	{ path = "Tooltip.lua",                 min = 2 },
	{ path = "Compat.lua",                  min = 2 },
	{ path = "GUI/SharedWidgets.lua",       min = 8 },
	{ path = "GUI/BrowserTab.lua",          min = 12 },
	{ path = "GUI/CooldownsTab.lua",        min = 8 },
	{ path = "GUI/MissingRecipesTab.lua",   min = 5 },
	{ path = "GUI/CraftingTab.lua",         min = 3 },
	{ path = "GUI/AHProfitTab.lua",         min = 6 },
	{ path = "GUI/ReagentTracker.lua",      min = 0 },
	{ path = "GUI/MainWindow.lua",          min = 0 },
	{ path = "GUI/MinimapButton.lua",       min = 4 },
	{ path = "Modules/AHScanner.lua",       min = 0 },
}

local TOCS = {
	"UltimateProfessionMaster.toc",
	"UltimateProfessionMaster_TBC.toc",
	"UltimateProfessionMaster_Wrath.toc",
	"UltimateProfessionMaster_Cata.toc",
	"UltimateProfessionMaster_Mists.toc",
}

local function shippedLuaFiles()
	local seen, out = {}, {}
	for _, toc in ipairs(TOCS) do
		local f = assert(io.open(toc, "r"), "missing TOC: " .. toc)
		local body = f:read("*a")
		f:close()
		for line in body:gmatch("[^\r\n]+") do
			line = line:match("^%s*(.-)%s*$")
			if line ~= "" and not line:match("^#") and line:lower():match("%.lua$") then
				local rel = line:gsub("\\", "/")
				if not rel:lower():match("^libs/") and not seen[rel] then
					seen[rel] = true
					out[#out + 1] = rel
				end
			end
		end
	end
	table.sort(out)
	assert(#out > 20, "read only " .. #out .. " shipped .lua files from the TOCs")
	return out
end

local TOOLTIP_RECEIVER = {
	GameTooltip = true, tooltip = true, tip = true,
	ItemRefTooltip = true,
	ShoppingTooltip1 = true, ShoppingTooltip2 = true, ShoppingTooltip3 = true,
}

local function argCount(args)
	if args:match("^%(%s*%)$") then return 0 end
	local depth, count, i = 0, 1, 1
	local inStr, quote = false, nil
	while i <= #args do
		local c = args:sub(i, i)
		if inStr then
			if c == "\\" then i = i + 1
			elseif c == quote then inStr = false end
		elseif c == '"' or c == "'" then
			inStr, quote = true, c
		elseif c == "(" or c == "{" or c == "[" then depth = depth + 1
		elseif c == ")" or c == "}" or c == "]" then depth = depth - 1
		elseif c == "," and depth == 1 then count = count + 1
		end
		i = i + 1
	end
	return count
end

local WRAP_ARITY = { AddLine = 5, SetText = 6 }

local DOUBLELINE_EXEMPT = {
	["GUI/BrowserTab.lua"]    = 1,
	["GUI/SharedWidgets.lua"] = 2,
	["Compat.lua"]            = 1,
}

local TITLE_EXEMPT = {
	["GUI/BrowserTab.lua"] = 1,
}

local function tooltipCalls(body)
	local out = {}
	local flat = body:gsub("%s+", " ")
	for _, method in ipairs({ "AddLine", "AddDoubleLine", "SetText" }) do
		local pat = "([%w_]+)[:%.]" .. method .. "%s*(%b())"
		for recv, args in flat:gmatch(pat) do
			if method ~= "SetText" or TOOLTIP_RECEIVER[recv] then
				out[#out + 1] = { method = method, recv = recv, args = args }
			end
		end
	end
	return out
end

local function isBlankSpacer(args)
	return args:match('^%(%s*"%s*"%s*%)$') ~= nil
		or args:match('^%(%s*" "%s*%)$') ~= nil
end

describe("every tooltip line this addon appends opts into the wrap preset", function()
	it("enumerates the sources", function()
		assert.equal(12, #SOURCES)
		for _, src in ipairs(SOURCES) do
			assert.is_truthy(#code(src.path) > 0, "empty source: " .. src.path)
		end
	end)

	it("sweeps EVERY shipped file that touches a tooltip, not a hand-kept list", function()
		local listed = {}
		for _, src in ipairs(SOURCES) do listed[src.path] = true end

		local missing = {}
		for _, path in ipairs(shippedLuaFiles()) do
			if not listed[path] then
				local n = #tooltipCalls(code(path))
				if n > 0 then
					missing[#missing + 1] = ("%s has %d tooltip call(s)"):format(path, n)
				end
			end
		end
		table.sort(missing)
		assert.equal("", table.concat(missing, " | "),
			"these shipped files append tooltip lines and are outside the sweep — "
			.. "add each to SOURCES with a floor, then fix whatever it reports")
	end)

	it("still finds the calls, PER FILE", function()
		local short = {}
		for _, src in ipairs(SOURCES) do
			local n = #tooltipCalls(code(src.path))
			if n < src.min then
				short[#short + 1] = ("%s found %d, floor %d"):format(src.path, n, src.min)
			end
		end
		assert.equal("", table.concat(short, " | "),
			"the matcher lost calls in these files — it broke, the addon did not")
	end)

	it("passes the wrap flag, in the wrap POSITION, on every line that can", function()
		local offenders, unwrapped = {}, {}
		for _, src in ipairs(SOURCES) do
			for _, call in ipairs(tooltipCalls(code(src.path))) do
				if call.method ~= "AddDoubleLine" and not isBlankSpacer(call.args) then
					local need = WRAP_ARITY[call.method]
					local tail = call.args:find("true%s*%)$") ~= nil
					             or call.args:find("[^%w_]1%s*%)$") ~= nil
					local ok = tail and argCount(call.args) == need
					if not ok then
						local shown = call.args
						if #shown > 80 then shown = shown:sub(1, 80) .. "…" end
						local entry = ("%s %s%s (arity %d, needs %d)"):format(
							src.path, call.method, shown, argCount(call.args), need)
						unwrapped[src.path] = (unwrapped[src.path] or 0) + 1
						if unwrapped[src.path] > (TITLE_EXEMPT[src.path] or 0) then
							offenders[#offenders + 1] = entry
						end
					end
				end
			end
		end
		table.sort(offenders)
		assert.equal("", table.concat(offenders, "\n"),
			"these lines do not wrap — either no flag, or the flag is not in the "
			.. "wrap slot because the colour arguments before it are missing")

		local stale = {}
		for path, allowed in pairs(TITLE_EXEMPT) do
			if (unwrapped[path] or 0) ~= allowed then
				stale[#stale + 1] = ("%s has %d unwrapped, TITLE_EXEMPT says %d")
					:format(path, unwrapped[path] or 0, allowed)
			end
		end
		table.sort(stale)
		assert.equal("", table.concat(stale, " | "),
			"TITLE_EXEMPT no longer matches the source — either the title started "
			.. "wrapping (the frame collapses to the preset) or a second line stopped")
	end)

	it("has exactly the enumerated AddDoubleLine exceptions, and no more", function()
		local counts = {}
		for _, src in ipairs(SOURCES) do
			for _, call in ipairs(tooltipCalls(code(src.path))) do
				if call.method == "AddDoubleLine" then
					counts[src.path] = (counts[src.path] or 0) + 1
				end
			end
		end
		local paths = {}
		for path in pairs(counts) do paths[path] = true end
		for path in pairs(DOUBLELINE_EXEMPT) do paths[path] = true end

		local unexpected = {}
		for path in pairs(paths) do
			local n       = counts[path] or 0
			local allowed = DOUBLELINE_EXEMPT[path] or 0
			if n ~= allowed then
				unexpected[#unexpected + 1] = ("%s has %d AddDoubleLine, expected %d")
					:format(path, n, allowed)
			end
		end
		table.sort(unexpected)
		assert.equal("", table.concat(unexpected, " | "),
			"AddDoubleLine has no wrap parameter -- a new one is a line that cannot "
			.. "opt into the preset, and needs a reason recorded in DOUBLELINE_EXEMPT; "
			.. "an entry whose count has DROPPED is a stale exemption and must be "
			.. "removed or lowered")
	end)
end)
