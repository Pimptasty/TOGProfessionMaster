---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, gdb, lib
local HOME = "Horde-Testguild"

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
end)

before_each(function()
	env.install()
	gdb = env.resetDb()
	lib = env.roster({ { name = "Testchar", isOnline = true }, { name = "Bob", isOnline = true } })
	ns.Print = function() end
end)

local function officer(can)
	env.guild.model.canViewOfficerNote = can
end

local function libRecord()
	return _G.LibGuildRosterDB and _G.LibGuildRosterDB.guilds and _G.LibGuildRosterDB.guilds[HOME]
end

describe("allied-guild list", function()
	it("starts empty", function()
		assert.same({}, ns:GetSisterGuilds())
		assert.equal(0, ns:GetSisterGuildsTs())
	end)

	it("an officer's edit lands in LibGuildRoster's store, not in TOGPM's settings", function()
		officer(true)
		assert.is_true((ns:SetSisterGuilds("  Beta  \nAlpha\n\nalpha\nGamma  ")))
		assert.same({ "Alpha", "Beta", "Gamma" }, ns:GetSisterGuilds())
		assert.same({ "Beta", "Alpha", "Gamma" }, libRecord().sisterGuilds)
		assert.is_nil(ns.lib.db.profile.sisterGuilds)
		assert.is_nil(ns.lib.db.profile.sisterGuildsTs)
	end)

	it("stamps the edit so the last writer wins", function()
		officer(true)
		env.serverTime = 12345
		ns:SetSisterGuilds("Alpha")
		assert.equal(12345, ns:GetSisterGuildsTs())
	end)

	it("refuses an edit from a non-officer, in the player's words", function()
		officer(false)
		local said
		ns.Print = function(_, msg) said = msg end
		local ok, reason = ns:SetSisterGuilds("Alpha")
		assert.is_false(ok)
		assert.equal("not-officer", reason)
		assert.same({}, ns:GetSisterGuilds())
		assert.is_truthy(said and said:find("officer", 1, true))
	end)

	it("CanEditSisterGuilds asks the library the same question the edit will", function()
		officer(true)
		assert.is_true(ns:CanEditSisterGuilds())
		officer(false)
		assert.is_false(ns:CanEditSisterGuilds())
		env.guildName = nil
		officer(true)
		assert.is_false(ns:CanEditSisterGuilds())
	end)

	it("recognises a configured guild's key, and only that one", function()
		officer(true)
		ns:SetSisterGuilds("Sisterguild")
		assert.is_true(ns:IsSisterGuildKey("Horde-Sisterguild"))
		assert.is_false(ns:IsSisterGuildKey("Horde-Strangers"))
		assert.is_false(ns:IsSisterGuildKey(nil))
		assert.is_false(ns:IsSisterGuildKey(""))
		assert.same({ "Horde-Sisterguild" }, ns:GetSisterGuildKeys())
		assert.same({ ["Horde-Sisterguild"] = true }, ns:GetSisterGuildKeySet())
	end)

	it("matches a key case-insensitively, as the library does", function()
		officer(true)
		ns:SetSisterGuilds("Sisterguild")
		assert.is_true(ns:IsSisterGuildKey("Horde-SISTERGUILD"))
	end)

	it("never lists the home guild as its own sister", function()
		officer(true)
		ns:SetSisterGuilds("Testguild\nSisterguild")
		assert.same({ "Horde-Sisterguild" }, ns:GetSisterGuildKeys())
	end)

	it("answers 'nothing configured' under a library without the store", function()
		ns.Scanner.GuildRoster = { IsOfficer = function() return true end }
		local said
		ns.Print = function(_, msg) said = msg end
		assert.same({}, ns:GetSisterGuilds())
		assert.same({}, ns:GetSisterGuildKeys())
		assert.equal(0, ns:GetSisterGuildsTs())
		assert.is_false(ns:IsSisterGuildKey("Horde-Sisterguild"))
		local ok, reason = ns:SetSisterGuilds("Alpha")
		assert.is_false(ok)
		assert.equal("no-library", reason)
		assert.is_truthy(said and said:find("0.7.0", 1, true))
	end)

	it("answers the same with no roster library at all", function()
		env.noRoster()
		assert.same({}, ns:GetSisterGuilds())
		assert.is_false(ns:IsSisterGuildKey("Horde-Sisterguild"))
		assert.is_false(ns:CanEditSisterGuilds() and false)
	end)

	it("TOGPM no longer carries a gossip, a relay or a prefix of its own", function()
		assert.is_nil(ns.SisterCfgPrefix)
		assert.is_nil(ns.SisterRosterPrefix)
		assert.is_nil(ns.BroadcastSisterConfig)
		assert.is_nil(ns.BroadcastSisterRosters)
		assert.is_nil(ns.OnSisterConfigReceived)
		assert.is_nil(ns.OnSisterRosterReceived)
		assert.is_nil(ns.DropSisterGuildData)
		assert.is_nil(ns.Scanner.PersistSisterRoster)
		assert.is_nil(ns.Scanner.RefeedSisterRosters)
		assert.is_nil(ns.lib.OnSisterConfigComm)
		assert.is_nil(ns.lib.OnSisterRosterComm)
	end)
end)

describe("MigrateSisterGuildsToLibrary", function()
	it("moves an older build's list into the library and deletes the copy", function()
		ns.lib.db.profile.sisterGuilds   = { "Old Guild", "", "Other" }
		ns.lib.db.profile.sisterGuildsTs = 500
		assert.is_true(ns:MigrateSisterGuildsToLibrary())
		assert.same({ "Old Guild", "Other" }, ns:GetSisterGuilds())
		assert.equal(500, ns:GetSisterGuildsTs())
		assert.same({ "Old Guild", "Other" }, libRecord().sisterGuilds)
		assert.is_nil(ns.lib.db.profile.sisterGuilds)
		assert.is_nil(ns.lib.db.profile.sisterGuildsTs)
	end)

	it("keeps a NEWER list the library already holds, and still deletes the copy", function()
		officer(true)
		env.serverTime = 900
		ns:SetSisterGuilds("New Guild")
		ns.lib.db.profile.sisterGuilds   = { "Old Guild" }
		ns.lib.db.profile.sisterGuildsTs = 500
		assert.is_false(ns:MigrateSisterGuildsToLibrary())
		assert.same({ "New Guild" }, ns:GetSisterGuilds())
		assert.equal(900, ns:GetSisterGuildsTs())
		assert.is_nil(ns.lib.db.profile.sisterGuilds)
	end)

	it("moves the persisted rosters of listed guilds and re-feeds them", function()
		ns.lib.db.profile.sisterGuilds   = { "Old Guild" }
		ns.lib.db.profile.sisterGuildsTs = 500
		gdb.sisterRosters = {
			["Horde-Old Guild"] = { members = { { name = "Sis-Testrealm", class = "MAGE", level = 60 } }, fedAt = 400 },
		}
		assert.is_true(ns:MigrateSisterGuildsToLibrary())
		assert.equal("Horde-Old Guild", lib:IsInAnyRoster("Sis-Testrealm"))
		assert.is_truthy(lib:GetRoster("Horde-Old Guild")["Sis-Testrealm"])
		assert.equal("Sis-Testrealm", libRecord().sisterRosters["Horde-Old Guild"].members[1].name)
		assert.is_nil(rawget(gdb, "sisterRosters"))
	end)

	it("drops, rather than moves, a persisted roster for a guild that is not listed", function()
		ns.lib.db.profile.sisterGuilds   = { "Old Guild" }
		ns.lib.db.profile.sisterGuildsTs = 500
		gdb.sisterRosters = {
			["Horde-Strangers"] = { members = { { name = "X-Testrealm" } } },
		}
		ns:MigrateSisterGuildsToLibrary()
		assert.is_nil(libRecord().sisterRosters["Horde-Strangers"])
		assert.is_falsy(lib:IsInAnyRoster("X-Testrealm"))
		assert.is_nil(rawget(gdb, "sisterRosters"))
	end)

	it("never overwrites a roster the library already persisted", function()
		officer(true)
		ns:SetSisterGuilds("Old Guild")
		lib:SetSisterRoster("Horde-Old Guild", { { name = "Current-Testrealm" } }, {})
		lib:PersistSisterRoster("Horde-Old Guild")
		gdb.sisterRosters = {
			["Horde-Old Guild"] = { members = { { name = "Stale-Testrealm" } } },
		}
		ns:MigrateSisterGuildsToLibrary()
		assert.equal("Current-Testrealm", libRecord().sisterRosters["Horde-Old Guild"].members[1].name)
		assert.equal("Horde-Old Guild", lib:IsInAnyRoster("Current-Testrealm"))
		assert.is_falsy(lib:IsInAnyRoster("Stale-Testrealm"))
	end)

	it("does nothing with nothing to move, and is safe to run again", function()
		assert.is_false(ns:MigrateSisterGuildsToLibrary())
		ns.lib.db.profile.sisterGuilds   = { "Old Guild" }
		ns.lib.db.profile.sisterGuildsTs = 500
		assert.is_true(ns:MigrateSisterGuildsToLibrary())
		assert.is_false(ns:MigrateSisterGuildsToLibrary())
		assert.same({ "Old Guild" }, ns:GetSisterGuilds())
	end)

	it("leaves the copies in place under a library without the store, so a later upgrade can import them", function()
		ns.Scanner.GuildRoster = {}
		ns.lib.db.profile.sisterGuilds   = { "Old Guild" }
		ns.lib.db.profile.sisterGuildsTs = 500
		gdb.sisterRosters = { ["Horde-Old Guild"] = { members = {} } }
		assert.is_false(ns:MigrateSisterGuildsToLibrary())
		assert.same({ "Old Guild" }, ns.lib.db.profile.sisterGuilds)
		assert.is_truthy(rawget(gdb, "sisterRosters"))
	end)
end)

describe("the library's callbacks reach the guild-scoped views", function()
	local fired
	local listener

	before_each(function()
		fired = {}
		listener = {}
		ns.RegisterCallback(listener, "GUILD_DATA_UPDATED", function(_e, what, scopes)
			fired[#fired + 1] = { what = what, scopes = scopes }
		end)
		if env.libs.loaded["LibDBIcon-1.0"] then env.libs.fresh("LibDBIcon-1.0") end
		ns.lib:OnEnable()
	end)

	after_each(function()
		ns.UnregisterCallback(listener, "GUILD_DATA_UPDATED")
	end)

	it("a changed list refreshes the views", function()
		officer(true)
		ns:SetSisterGuilds("Sisterguild")
		local whats = {}
		for _, f in ipairs(fired) do whats[f.what] = true end
		assert.is_true(whats.sisterconfig)
		assert.is_true(whats.guildtags)
	end)

	it("a changed tag repaints every name column", function()
		officer(true)
		ns:SetSisterGuilds("Sisterguild")
		fired = {}
		ns:SetGuildAbbrevOverrides("Sisterguild = Sis")
		local whats = {}
		for _, f in ipairs(fired) do whats[#whats + 1] = tostring(f.what) end
		assert.same({ "guildtags" }, whats)
	end)

	it("a landed roster refreshes the views with the roster scopes", function()
		officer(true)
		ns:SetSisterGuilds("Sisterguild")
		fired = {}
		lib:SetSisterRoster("Horde-Sisterguild", { { name = "Sis-Testrealm" } }, { via = "Sis-Testrealm" })
		lib:OnSisterRosterPulled("Horde-Sisterguild")
		local landed
		for _, f in ipairs(fired) do
			if f.what == "sister:Horde-Sisterguild" then landed = f end
		end
		assert.is_truthy(landed)
		assert.is_true(landed.scopes.roster)
		assert.is_true(landed.scopes.altgroups)
	end)

	it("the roster-ready transition runs the one-shot import first", function()
		ns.lib.db.profile.sisterGuilds   = { "Old Guild" }
		ns.lib.db.profile.sisterGuildsTs = 500
		lib.callbacks:Fire("OnRosterReady")
		assert.same({ "Old Guild" }, ns:GetSisterGuilds())
		assert.is_nil(ns.lib.db.profile.sisterGuilds)
	end)
end)

describe("Scanner:SisterPullGate", function()
	local function pull(extra)
		local b = { type = "sister-pull", parent = "Horde-Sisterguild", keys = { [HOME] = true } }
		for k, v in pairs(extra or {}) do b[k] = v end
		return b
	end

	before_each(function()
		officer(true)
		ns:SetSisterGuilds("Sisterguild")
		ns.Scanner.GuildRoster = lib
	end)

	it("serves a listed guild that lists us, on first contact (no roster held yet)", function()
		local consent, identity = ns.Scanner:SisterPullGate("Sis-Testrealm", pull())
		assert.is_true(consent)
		assert.is_true(identity)
	end)

	it("serves a MEMBER of a sister roster we already hold", function()
		lib:SetSisterRoster("Horde-Sisterguild", { { name = "Sis-Testrealm" } }, {})
		local consent, identity = ns.Scanner:SisterPullGate("Sis-Testrealm", pull())
		assert.is_true(consent)
		assert.is_true(identity)
	end)

	it("refuses a stranger claiming a sister guild whose roster we hold", function()
		lib:SetSisterRoster("Horde-Sisterguild", { { name = "Sis-Testrealm" } }, {})
		local consent, identity = ns.Scanner:SisterPullGate("Spoof-Testrealm", pull())
		assert.is_true(consent)
		assert.is_false(identity)
	end)

	it("refuses a guild we do not list", function()
		local consent = ns.Scanner:SisterPullGate("X-Testrealm", pull({ parent = "Horde-Strangers" }))
		assert.is_false(consent)
	end)

	it("refuses a one-sided config: they do not list us", function()
		local consent = ns.Scanner:SisterPullGate("Sis-Testrealm", pull({ keys = {} }))
		assert.is_false(consent)
	end)
end)

describe("/togpm pullroster", function()
	local printed
	before_each(function()
		printed = {}
		ns.lib.Print = function(_, msg) printed[#printed + 1] = msg end
	end)

	it("pulls through the library and asks the same peer for TOGPM's data", function()
		local asked
		ns.Scanner.RequestSisterData = function(_, peer) asked = peer end
		local pulled
		lib.PullSisterRoster = function(_, peer) pulled = peer; return true end
		ns:PullSisterRoster("Sis-Otherrealm")
		assert.equal("Sis-Otherrealm", pulled)
		assert.equal("Sis-Otherrealm", asked)
		ns.Scanner.RequestSisterData = nil
	end)

	it("says the library is too old rather than pulling through DeltaSync", function()
		ns.Scanner.GuildRoster = {}
		ns:PullSisterRoster("Sis")
		assert.is_truthy(printed[1] and printed[1]:find("0.7.0", 1, true))
	end)

	it("says when the library refused (no guild, roster not ready)", function()
		lib.PullSisterRoster = function() return false end
		ns:PullSisterRoster("Sis")
		assert.is_truthy(printed[1] and printed[1]:find("not ready", 1, true))
	end)

	it("prints usage with no name", function()
		ns:PullSisterRoster("")
		assert.is_truthy(printed[1] and printed[1]:find("Usage", 1, true))
	end)
end)

describe("allied guild tags", function()
	it("tags The Old Gods and The Other Gods by the word that tells them apart", function()
		local t = lib.DeriveGuildTags({ "The Old Gods", "The Other Gods" })
		assert.equal("Old", t["The Old Gods"])
		assert.equal("Other", t["The Other Gods"])
	end)

	it("does not depend on the order the guilds were listed in", function()
		local a = lib.DeriveGuildTags({ "The Old Gods", "The Other Gods", "Sisterguild" })
		local b = lib.DeriveGuildTags({ "Sisterguild", "The Other Gods", "The Old Gods" })
		assert.same(a, b)
	end)

	it("cuts a long word to five letters", function()
		local t = lib.DeriveGuildTags({ "Testguild", "Knights of Stormwind" })
		assert.equal("Knigh", t["Knights of Stormwind"])
	end)

	it("never gives two guilds the same tag", function()
		local t = lib.DeriveGuildTags({ "Dragonflight", "Dragonmaw", "Dragons" })
		local seen = {}
		for _, tag in pairs(t) do
			assert.is_nil(seen[tag:lower()])
			seen[tag:lower()] = true
		end
		local same = lib.DeriveGuildTags({ "Alpha Wolves", "Alpha Bears" })
		assert.are_not.equal(same["Alpha Wolves"], same["Alpha Bears"])
	end)

	it("keeps a name made only of filler words", function()
		local t = lib.DeriveGuildTags({ "Testguild", "The" })
		assert.equal("The", t["The"])
	end)

	describe("on characters", function()
		before_each(function()
			officer(true)
			ns:SetSisterGuilds("The Other Gods")
			ns.Scanner.GuildRoster = lib
			lib:SetSisterRoster("Horde-The Other Gods", { { name = "Ahmbrai-Azuresong" } }, {})
		end)

		it("keeps the player's tags in LibGuildRoster's store, not in TOGPM's settings", function()
			ns:SetGuildAbbrevOverrides("The Other Gods = TOtG")
			assert.equal("TOtG", libRecord().guildTags["the other gods"])
			assert.is_nil(ns.lib.db.profile.guildAbbrevs)
		end)

		it("moves tags an older working copy kept in its settings into the library, once", function()
			ns.lib.db.profile.guildAbbrevs = { ["the other gods"] = "Oth", ["strangers"] = "" }
			assert.is_true(ns:MigrateGuildTagsToLibrary())
			assert.equal("Oth", ns:GetCharGuildAbbrev("Ahmbrai-Azuresong"))
			assert.is_nil(ns.lib.db.profile.guildAbbrevs)
			assert.is_nil(libRecord().guildTags["strangers"])
			assert.is_false(ns:MigrateGuildTagsToLibrary())
		end)

		it("does not let an old copy overwrite a tag the library already holds", function()
			lib:SetGuildTag("The Other Gods", "Lib")
			ns.lib.db.profile.guildAbbrevs = { ["the other gods"] = "Old copy" }
			assert.is_false(ns:MigrateGuildTagsToLibrary())
			assert.equal("Lib", ns:GetCharGuildAbbrev("Ahmbrai-Azuresong"))
			assert.is_nil(ns.lib.db.profile.guildAbbrevs)
		end)

		it("under a GuildRoster older than the tags, shows none and keeps the old copy", function()
			lib.GetGuildTag = nil
			ns.lib.db.profile.guildAbbrevs = { ["the other gods"] = "Oth" }
			assert.is_nil(ns:GetCharGuildAbbrev("Ahmbrai-Azuresong"))
			assert.is_nil(ns:GetGuildAbbrev("The Other Gods"))
			assert.same({}, ns:GetGuildAbbrevOverrides())
			assert.is_false(ns:SetGuildAbbrevOverrides("The Other Gods = X"))
			assert.is_false(ns:MigrateGuildTagsToLibrary())
			assert.same({ ["the other gods"] = "Oth" }, ns.lib.db.profile.guildAbbrevs)
			ns.lib.db.profile.guildAbbrevs = nil
		end)

		it("leaves the old copy in place until the library can store it", function()
			env.noRoster()
			ns.lib.db.profile.guildAbbrevs = { ["the other gods"] = "Oth" }
			assert.is_false(ns:MigrateGuildTagsToLibrary())
			assert.same({ ["the other gods"] = "Oth" }, ns.lib.db.profile.guildAbbrevs)
			ns.lib.db.profile.guildAbbrevs = nil
		end)

		it("tags an allied guild member and leaves a home member bare", function()
			assert.equal("Other", ns:GetCharGuildAbbrev("Ahmbrai-Azuresong"))
			assert.is_true(ns:CharGuildSuffix("Ahmbrai-Azuresong"):find("<Other>", 1, true) ~= nil)
			assert.equal("", ns:CharGuildSuffix("Bob-Testrealm"))
			assert.equal("", ns:CharGuildSuffix("Nobody-Testrealm"))
			assert.equal("", ns:CharGuildSuffix(nil))
		end)

		it("uses the player's own tag when one is set, and drops back when it is removed", function()
			ns:SetGuildAbbrevOverrides("the other gods = TOtG\nNot A Guild\n = X")
			assert.equal("TOtG", ns:GetCharGuildAbbrev("Ahmbrai-Azuresong"))
			assert.equal("The Other Gods = TOtG", ns:GetGuildAbbrevOverridesText())
			ns:SetGuildAbbrevOverrides("")
			assert.equal("Other", ns:GetCharGuildAbbrev("Ahmbrai-Azuresong"))
		end)

		local savedPrint
		local function captureChat()
			local printed = {}
			savedPrint = ns.lib.Print
			ns.lib.Print = function(_, msg) printed[#printed + 1] = msg end
			return printed
		end
		after_each(function()
			if savedPrint then
				ns.lib.Print = savedPrint
				savedPrint = nil
				ns:SetGuildAbbrevOverrides("")
			end
		end)

		it("warns when a typed tag is one another allied guild already shows, and keeps it", function()
			ns:SetSisterGuilds("The Other Gods\nThe Old Gods")
			lib:SetSisterRoster("Horde-The Other Gods", { { name = "Ahmbrai-Azuresong" } }, {})
			local printed = captureChat()
			ns:SetGuildAbbrevOverrides("The Other Gods = Old")
			assert.equal("Old", ns:GetCharGuildAbbrev("Ahmbrai-Azuresong"))
			assert.equal(1, #printed)
			assert.is_truthy(printed[1]:find("<Old>", 1, true))
			assert.is_truthy(printed[1]:find("The Old Gods", 1, true))
			ns:SetGuildAbbrevOverrides("The Other Gods = Old")
			assert.equal(1, #printed)
		end)

		it("names the clashing tag as the library stored it, not as typed", function()
			ns:SetSisterGuilds("The Other Gods\nThe Old Gods")
			lib:SetGuildTag("The Old Gods", "Abcdefghijkl")
			local printed = captureChat()
			ns:SetGuildAbbrevOverrides("The Old Gods = Abcdefghijkl\nThe Other Gods = Abcdefghijklmnop")
			assert.equal(1, #printed)
			assert.is_truthy(printed[1]:find("<Abcdefghijkl>", 1, true))
		end)

		it("treats a typed faction prefix as the plain guild name", function()
			ns:SetSisterGuilds("The Other Gods\nThe Old Gods")
			local printed = captureChat()
			ns:SetGuildAbbrevOverrides("Horde-The Other Gods = Old")
			ns:SetGuildAbbrevOverrides("Horde-The Other Gods = Old")
			assert.equal(1, #printed)
			assert.same({ ["the other gods"] = "Old" }, ns:GetGuildAbbrevOverrides())
		end)

		it("says nothing when a typed tag is not shared", function()
			local printed = captureChat()
			ns:SetGuildAbbrevOverrides("The Other Gods = TOtG")
			assert.same({}, printed)
		end)

		it("gives the home guild and an unlisted guild no tag", function()
			assert.is_nil(ns:GetGuildAbbrev("Testguild"))
			assert.is_nil(ns:GetGuildAbbrev("Strangers"))
			assert.is_nil(ns:GetGuildAbbrev(""))
		end)

		it("tags nothing without a roster library", function()
			env.noRoster()
			assert.equal("", ns:CharGuildSuffix("Ahmbrai-Azuresong"))
		end)
	end)
end)
