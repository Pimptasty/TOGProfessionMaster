---@diagnostic disable: duplicate-set-field
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns
local NICKS = { ["Bob-Testrealm"] = "Bobby", ["Copy-Testrealm"] = "copy", ["Raise-Testrealm"] = true }

local function ugr(api)
	_G.UGR = { API = api }
end

local function fullApi()
	local registered = {}
	return {
		VERSION = 1,
		GetNickname = function(name)
			if NICKS[name] == true then error("boom") end
			return NICKS[name]
		end,
		IsNameCopy = function(name, nick)
			return (name:match("^(.-)%-") or name):lower() == nick:lower()
		end,
		RegisterNicknameCallback = function(owner, fn)
			registered[owner] = fn
			return true
		end,
		_registered = registered,
	}
end

setup(function()
	ns = env.initDb()
end)

before_each(function()
	env.install()
	env.resetDb()
	ns.lib.db.profile.ugrNicknames = true
	ugr(fullApi())
end)

after_each(function()
	_G.UGR = nil
	ns.lib.db.profile.ugrNicknames = nil
end)

describe("UGR nickname display", function()
	it("shows Nickname (Character) when the setting is on", function()
		assert.equal("Bobby (Bob)", ns:CharDisplayName("Bob-Testrealm"))
	end)

	it("shows the plain name with the setting off", function()
		ns.lib.db.profile.ugrNicknames = false
		assert.equal("Bob", ns:CharDisplayName("Bob-Testrealm"))
		ns.lib.db.profile.ugrNicknames = nil
		assert.equal("Bob", ns:CharDisplayName("Bob-Testrealm"))
	end)

	it("shows the plain name without UGR or with an older UGR", function()
		_G.UGR = nil
		assert.equal("Bob", ns:CharDisplayName("Bob-Testrealm"))
		assert.is_nil(ns:UGRNicknameAPI())
		ugr({ VERSION = 0, GetNickname = function() return "Bobby" end })
		assert.equal("Bob", ns:CharDisplayName("Bob-Testrealm"))
		_G.UGR = "not a table"
		assert.equal("Bob", ns:CharDisplayName("Bob-Testrealm"))
	end)

	it("skips a nickname UGR calls a copy of the name", function()
		assert.equal("Copy", ns:CharDisplayName("Copy-Testrealm"))
	end)

	it("skips a full, first or last name copy itself when UGR has no IsNameCopy", function()
		local api = fullApi()
		api.IsNameCopy = nil
		ugr(api)
		NICKS["Ann Lee-Testrealm"] = "LEE"
		NICKS["Ann Lee2-Testrealm"] = "ann"
		NICKS["Ann Lee3-Testrealm"] = "ann lee3"
		NICKS["Ann Lee4-Testrealm"] = "Annie"
		assert.equal("Ann Lee", ns:CharDisplayName("Ann Lee-Testrealm"))
		assert.equal("Ann Lee2", ns:CharDisplayName("Ann Lee2-Testrealm"))
		assert.equal("Ann Lee3", ns:CharDisplayName("Ann Lee3-Testrealm"))
		assert.equal("Annie (Ann Lee4)", ns:CharDisplayName("Ann Lee4-Testrealm"))
	end)

	it("shows the plain name when UGR raises, answers nothing, or answers a blank or escaped nickname", function()
		assert.equal("Raise", ns:CharDisplayName("Raise-Testrealm"))
		assert.equal("Nobody", ns:CharDisplayName("Nobody-Testrealm"))
		NICKS["Blank-Testrealm"] = "   "
		NICKS["Pipe-Testrealm"] = "|cffff0000x"
		assert.equal("Blank", ns:CharDisplayName("Blank-Testrealm"))
		assert.equal("Pipe", ns:CharDisplayName("Pipe-Testrealm"))
		assert.equal("?", ns:CharDisplayName(nil))
	end)

	it("trims the nickname", function()
		NICKS["Trim-Testrealm"] = "  Tee  "
		assert.equal("Tee (Trim)", ns:CharDisplayName("Trim-Testrealm"))
	end)

	it("a UGR nickname change repaints the views only while the setting is on", function()
		local fired = {}
		local prev = ns.callbacks
		finally(function() ns.callbacks = prev end)
		ns.callbacks = { Fire = function(_, event, what) fired[#fired + 1] = event .. ":" .. tostring(what) end }
		local api = fullApi()
		ugr(api)
		assert.is_true(ns:WatchUGRNicknames())
		local cb = api._registered[ns]
		assert.is_function(cb)
		cb("Bob-Testrealm")
		assert.same({ "GUILD_DATA_UPDATED:nicknames" }, fired)
		cb(nil)
		assert.same({ "GUILD_DATA_UPDATED:nicknames", "GUILD_DATA_UPDATED:nicknames" }, fired)
		ns.lib.db.profile.ugrNicknames = false
		cb("Bob-Testrealm")
		cb(nil)
		assert.equal(2, #fired)
	end)

	it("watching does nothing without UGR's callback API", function()
		ugr({ VERSION = 1, GetNickname = function() return nil end })
		assert.is_false(ns:WatchUGRNicknames())
		_G.UGR = nil
		assert.is_false(ns:WatchUGRNicknames())
	end)
end)
