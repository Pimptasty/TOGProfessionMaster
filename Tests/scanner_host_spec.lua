---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, S, gdb, lib
local ME    = "Testchar-Testrealm"
local OWNER = "Bob-Testrealm"
local NOW   = 1000000

local hostCfg, p2pCfg, modeCfg
local saved = {}

local function stub(name, fn)
	if saved[name] == nil then saved[name] = S[name] or false end
	S[name] = fn
end

local function wrap(method, sink)
	local real = lib[method]
	saved["lib." .. method] = real
	lib[method] = function(self, cfg, ...)
		sink(cfg)
		return real(self, cfg, ...)
	end
end

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	S = env.loadModule("Scanner.lua").Scanner
end)

before_each(function()
	env.install()
	env.serverTime = NOW
	gdb = env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true }, { name = "Bob", isOnline = true } })
	lib = LibStub("DeltaSync-1.0")
	hostCfg, p2pCfg, modeCfg = nil, nil, nil
	wrap("NewHost", function(cfg) hostCfg = cfg end)
	wrap("InitP2P", function(cfg) p2pCfg = cfg end)
	wrap("InitGuildMode", function(cfg) modeCfg = cfg end)
	S.DS = nil
	S._sendFailureCount, S._lastSendFailure = nil, nil
	S:InitDeltaSync()
end)

after_each(function()
	for name, fn in pairs(saved) do
		local method = name:match("^lib%.(.+)$")
		if method then lib[method] = fn else S[name] = fn or nil end
	end
	saved = {}
	S.DS = nil
end)

describe("InitDeltaSync", function()
	it("creates an isolated host on the addon's own namespace", function()
		assert.equal("TOGPmv3", hostCfg.namespace)
		assert.equal(ns.lib, hostCfg.aceAddon)
		assert.equal("TOGPmv3", S.DS.namespace)
		assert.is_table(p2pCfg)
	end)

	it("leaves guild sync off with a DeltaSync older than the multi-host release", function()
		S.DS = nil
		local minor = lib.MINOR
		lib.MINOR = 14
		S:InitDeltaSync()
		lib.MINOR = minor
		assert.is_nil(S.DS)
		S:InitDeltaSync()
		assert.is_table(S.DS)
	end)

	it("leaves guild sync off without the guild roster library", function()
		S.DS = nil
		local roster = LibStub.libs["LibGuildRoster-1.0"]
		LibStub.libs["LibGuildRoster-1.0"] = nil
		S:InitDeltaSync()
		LibStub.libs["LibGuildRoster-1.0"] = roster
		assert.is_nil(S.DS)
		S:InitDeltaSync()
		assert.is_table(S.DS)
	end)
end)

describe("the host's send-failure report", function()
	local logged
	local listener = {}

	before_each(function()
		logged = {}
		ns.RegisterCallback(listener, "SYNC_SENT", function(_, channel, bytes, text)
			logged[#logged + 1] = { channel = channel, bytes = bytes, text = text }
		end)
	end)

	after_each(function()
		ns.UnregisterCallback(listener, "SYNC_SENT")
	end)

	it("keeps the last refusal and logs only the first three", function()
		for i = 1, 5 do
			hostCfg.onSendFailed({ prefix = "TOGPm", distribution = "GUILD", channelType = "GUILD", bytes = i })
		end
		assert.equal(5, S._sendFailureCount)
		assert.equal(5, S._lastSendFailure.bytes)
		assert.equal(3, #logged)
		assert.equal("guild", logged[1].channel)
		assert.is_truthy(logged[1].text:find("REFUSED", 1, true))
		assert.is_truthy(logged[1].text:find("GUILD", 1, true))
	end)

	it("copes with a refusal that carries no details", function()
		hostCfg.onSendFailed(nil)
		assert.equal(1, S._sendFailureCount)
		assert.is_truthy(logged[1].text:find("?", 1, true))
	end)
end)

describe("the host's request routing", function()
	local calls

	before_each(function()
		calls = {}
		stub("BroadcastSubhashesToGuild", function(_, parent, buckets)
			calls[#calls + 1] = { "subhashes", parent, buckets }
		end)
		stub("ServeLeaves", function(_, keys) calls[#calls + 1] = { "leaves", keys } end)
		stub("ServePlayers", function(_, parent, keys) calls[#calls + 1] = { "players", parent, keys } end)
	end)

	it("ignores a request with no baseline", function()
		hostCfg.onDataRequest("Bob", nil)
		hostCfg.onDataRequest("Bob", "legacy")
		assert.equal(0, #calls)
	end)

	it("answers a roll-up request with its sub-hashes, all of them when no bucket is named", function()
		hostCfg.onDataRequest("Bob", { type = "subhashes", parent = "guild:cooldowns", keys = { 2, 5 } })
		hostCfg.onDataRequest("Bob", { type = "subhashes", parent = "guild:cooldowns", keys = {} })
		hostCfg.onDataRequest("Bob", { type = "subhashes", parent = "guild:cooldowns" })
		hostCfg.onDataRequest("Bob", { type = "subhashes" })
		assert.same({
			{ "subhashes", "guild:cooldowns", { 2, 5 } },
			{ "subhashes", "guild:cooldowns", nil },
			{ "subhashes", "guild:cooldowns", nil },
		}, calls)
	end)

	it("serves requested leaves and requested players", function()
		hostCfg.onDataRequest("Bob", { type = "leaf-data", keys = { "cooldown:" .. OWNER } })
		hostCfg.onDataRequest("Bob", { type = "player-leaf", parent = "crafters:171", keys = { OWNER } })
		hostCfg.onDataRequest("Bob", { type = "leaf-data" })
		hostCfg.onDataRequest("Bob", { type = "player-leaf", parent = "crafters:171" })
		assert.same({
			{ "leaves", { "cooldown:" .. OWNER } },
			{ "players", "crafters:171", { OWNER } },
		}, calls)
	end)

	describe("an allied guild's pull", function()
		local sent, gate, payload

		before_each(function()
			sent, gate, payload = {}, { true, true }, { leaves = { x = 1 } }
			stub("SisterPullGate", function() return gate[1], gate[2] end)
			stub("BuildFullGuildPayload", function() return payload end)
			S.DS.SendData = function(_, to, data, flag) sent[#sent + 1] = { to = to, data = data, flag = flag } end
		end)

		it("whispers our guild's data back when both guilds list each other", function()
			hostCfg.onDataRequest("Ally-Otherrealm", { type = "sister-pull", parent = "Horde-Other" })
			assert.same({ { to = "Ally-Otherrealm", data = payload, flag = false } }, sent)
		end)

		it("sends nothing when the gate refuses either side", function()
			gate = { false, true }
			hostCfg.onDataRequest("Ally-Otherrealm", { type = "sister-pull" })
			gate = { true, false }
			hostCfg.onDataRequest("Ally-Otherrealm", { type = "sister-pull" })
			assert.equal(0, #sent)
		end)

		it("sends nothing when there is nothing of ours to share", function()
			payload = nil
			hostCfg.onDataRequest("Ally-Otherrealm", { type = "sister-pull" })
			assert.equal(0, #sent)
		end)
	end)
end)

describe("the host's data delivery", function()
	it("hands what arrives to the merge, with zero bytes when none are given", function()
		local got = {}
		stub("OnGuildDataReceived", function(_, sender, data, bytes)
			got[#got + 1] = { sender, data, bytes }
		end)
		local payload = { charKey = OWNER }
		hostCfg.onDataReceived("Bob", payload, 120)
		hostCfg.onDataReceived("Bob", nil)
		assert.same({ { "Bob", payload, 120 }, { "Bob", nil, 0 } }, got)
	end)
end)

describe("guild-only sync mode", function()
	it("starts with the saved setting and saves a change", function()
		assert.is_false(modeCfg.enabled)
		modeCfg.onChanged(true)
		assert.is_true(ns.lib.db.realm.guildMode)
		modeCfg.onChanged(nil)
		assert.is_false(ns.lib.db.realm.guildMode)
	end)

	it("comes back on at the next login when it was left on", function()
		ns.lib.db.realm.guildMode = true
		S:InitDeltaSync()
		assert.is_true(modeCfg.enabled)
		ns.lib.db.realm.guildMode = false
	end)
end)

describe("the P2P probes", function()
	it("reports content only for leaves the guild database holds", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		assert.equal(ns.HashManager:HasContent(gdb, "cooldown:" .. OWNER), p2pCfg.hasContent("cooldown:" .. OWNER))
		assert.is_true(p2pCfg.hasContent("cooldown:" .. OWNER))
		assert.is_false(p2pCfg.hasContent("cooldown:Nobody-Testrealm"))
	end)

	it("reports nothing held and nothing missing without a guild database", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		local realGetGuildDb = ns.GetGuildDb
		ns.GetGuildDb = function() return nil end
		local content, missing = p2pCfg.hasContent("cooldown:" .. OWNER), p2pCfg.hasMissingItems()
		ns.GetGuildDb = realGetGuildDb
		assert.is_false(content)
		assert.is_false(missing)
		assert.is_true(p2pCfg.hasContent("cooldown:" .. OWNER))
		assert.is_true(p2pCfg.hasMissingItems())
	end)

	it("reports missing items while an online guildmate has no cooldown entry", function()
		assert.is_true(p2pCfg.hasMissingItems())
		gdb.hashes["cooldown:" .. OWNER] = { hash = 1, updatedAt = 1 }
		assert.is_false(p2pCfg.hasMissingItems())
	end)

	it("never counts the player as missing", function()
		env.roster({ { name = "Testchar", isOnline = true } })
		S:InitDeltaSync()
		assert.is_nil(gdb.hashes["cooldown:" .. ME])
		assert.is_false(p2pCfg.hasMissingItems())
	end)

	it("asks the peer for an accepted offer", function()
		local asked
		stub("RequestOffered", function(_, key, peer) asked = { key, peer } end)
		p2pCfg.onSyncAccepted("crafters:171", "Bob")
		assert.same({ "crafters:171", "Bob" }, asked)
	end)
end)

describe("the status readouts", function()
	local lines, realPrint

	local function said(text)
		for _, line in ipairs(lines) do
			if line:find(text, 1, true) then return true end
		end
		return false
	end

	before_each(function()
		lines = {}
		realPrint = ns.Print
		ns.Print = function(_, msg) lines[#lines + 1] = tostring(msg) end
	end)

	after_each(function()
		ns.Print = realPrint
	end)

	describe("/togpm status", function()
		it("names the host, its prefixes in order, and what it holds", function()
			gdb.skills[OWNER] = { [171] = { skillRank = 1, skillMax = 75 } }
			ns:PrintStatus()
			assert.is_true(said("namespace=TOGPmv3"))
			assert.is_true(said("guildRoster=true"))
			local prefixes
			for _, line in ipairs(lines) do
				if line:find("Prefixes: ", 1, true) then prefixes = line end
			end
			local listed = {}
			for pair in prefixes:gmatch("(%S+=%S+)") do listed[#listed + 1] = pair end
			local sorted = { unpack(listed) }
			table.sort(sorted)
			assert.is_true(#listed > 0)
			assert.same(sorted, listed)
			assert.is_true(said("Stored members=1"))
		end)

		it("says so when there is no guild database", function()
			local realGetGuildDb = ns.GetGuildDb
			ns.GetGuildDb = function() return nil end
			ns:PrintStatus()
			ns.GetGuildDb = realGetGuildDb
			assert.is_true(said("No guild DB available"))
		end)

		it("lists in-flight P2P sessions, and says when there are none", function()
			local p2p = S.DS.p2p
			local realSessions, realSends = p2p.sessions, p2p.activeSends
			p2p.sessions, p2p.activeSends = {}, { Bob = 2, Carol = 1 }
			ns:PrintStatus()
			assert.is_true(said("active sends=3"))
			assert.is_true(said("No active P2P sessions"))
			lines = {}
			p2p.sessions = { s1 = { state = "WAIT", itemKey = "crafters:171", peer = "Bob" }, s2 = {} }
			ns:PrintStatus()
			p2p.sessions, p2p.activeSends = realSessions, realSends
			assert.is_true(said("Active sessions:"))
			assert.is_true(said("[WAIT] crafters:171"))
			assert.is_true(said("Bob (s1)"))
			assert.is_true(said("[?] ? "))
		end)

		it("counts the sync log's sends and receives", function()
			local log = ns.guildDb.global
			local realLog = log.syncLog
			log.syncLog = { { event = "send" }, { event = "recv" }, { event = "recv" }, { event = "other" } }
			ns:PrintStatus()
			log.syncLog = realLog
			assert.is_true(said("Sync log: 4 entries  sends=1  recvs=2"))
		end)
	end)

	describe("/togpm dsstatus", function()
		it("stops at the library when DeltaSync is not loaded", function()
			local DSlib = LibStub.libs["DeltaSync-1.0"]
			LibStub.libs["DeltaSync-1.0"] = nil
			ns:PrintDeltaSyncStatus()
			LibStub.libs["DeltaSync-1.0"] = DSlib
			assert.is_true(said("Library: not found"))
			assert.is_false(said("Host:"))
		end)

		it("reports the host, its prefixes, its sends and the last refusal", function()
			local DS = S.DS
			DS.sendsDelivered, DS.sendFailures, DS.sendsNotAttempted = 4, 2, 1
			DS.lastSendFailure = { prefix = "TOGPmv3d", distribution = "GUILD", bytes = 9 }
			ns:PrintDeltaSyncStatus()
			assert.is_true(said("created via NewHost|r  namespace=TOGPmv3"))
			assert.is_true(said("Prefixes: "))
			assert.is_true(said("P2P: |cff00ff00loaded|r  GuildRoster: |cff00ff00loaded|r"))
			assert.is_true(said("delivered=4  refused=|cffff44442|r  not-attempted=1"))
			assert.is_true(said("last refusal: TOGPmv3d GUILD"))
			assert.is_true(said("(broadcast)  9 bytes"))
			assert.is_false(said("You are not in a guild"))
			assert.is_true(said("Isolation check"))
		end)

		it("explains refused sends while guildless", function()
			local DS = S.DS
			DS.sendsDelivered, DS.sendFailures, DS.lastSendFailure = 0, 3, nil
			local realGuildKey = ns.GetGuildKey
			ns.GetGuildKey = function() return nil end
			ns:PrintDeltaSyncStatus()
			ns.GetGuildKey = realGuildKey
			assert.is_true(said("You are not in a guild"))
			assert.is_false(said("last refusal"))
		end)

		it("reports a zero refusal count plainly", function()
			local DS = S.DS
			DS.sendsDelivered, DS.sendFailures = 5, 0
			ns:PrintDeltaSyncStatus()
			assert.is_true(said("delivered=5  refused=0"))
		end)

		it("says when the library keeps no delivery count", function()
			local DS = S.DS
			DS.sendsDelivered, DS.sendFailures = nil, nil
			ns:PrintDeltaSyncStatus()
			assert.is_true(said("no delivery accounting"))
		end)

		it("hands on to the library's own dump when it has one", function()
			local dumped = 0
			S.DS.DebugStatus = function() dumped = dumped + 1 end
			ns:PrintDeltaSyncStatus()
			S.DS.DebugStatus = nil
			assert.equal(1, dumped)
			assert.is_true(said("DeltaSync DebugStatus():"))
		end)
	end)
end)

describe("a guild leaf send through the real host", function()
	local LEAF = "cooldown:" .. OWNER

	before_each(function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		gdb.hashes[LEAF] = { hash = 111, updatedAt = 50, abs = true }
		S._lastLeafBroadcast = nil
	end)

	it("starts the normal hold from the moment DeltaSync reports it delivered", function()
		assert.is_true(S.DS.BROADCAST_DATA_ONCOMPLETE)
		S:BroadcastLeafToGuild(LEAF)
		local record = S._lastLeafBroadcast[LEAF]
		assert.equal(111, record.hash)
		assert.equal(10, record.hold)
		assert.is_false(record.pending == true)
		env.serverTime = NOW + 9
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(record, S._lastLeafBroadcast[LEAF])
		env.serverTime = NOW + 10
		S:BroadcastLeafToGuild(LEAF)
		assert.is_false(record == S._lastLeafBroadcast[LEAF])
	end)
end)

describe("the ten-minute catch-up broadcast", function()
	it("recounts the addon's users and sends the whole hash list, ignoring the last send", function()
		local recounts, sent = 0, {}
		stub("ScheduleAddonUserRecount", function() recounts = recounts + 1 end)
		stub("BroadcastHashes", function()
			sent[#sent + 1] = { hashes = S._lastBroadcastHashes, at = S._lastBroadcastAt }
		end)
		S:Init()
		env.wow.advanceTime(599)
		local before = #sent
		S._lastBroadcastHashes, S._lastBroadcastAt = { x = 1 }, NOW
		env.wow.advanceTime(1)
		assert.equal(before + 1, #sent)
		assert.is_nil(sent[#sent].hashes)
		assert.equal(0, sent[#sent].at)
		assert.is_true(recounts >= 1)
	end)
end)

describe("ScheduleAddonUserRecount", function()
	before_each(function()
		env.wow.flushTimers()
	end)

	local function answeredBy(count, dropHost)
		local VC = LibStub("VersionCheck-1.0")
		VC.hosts = VC.hosts or {}
		local realEntry, realSeconds = VC.hosts[ns.name], S._broadcastSeconds
		S:ScheduleAddonUserRecount()
		local responses = {}
		for i = 1, count do responses["Member" .. i] = "0.0.1" end
		if dropHost then
			VC.hosts[ns.name] = nil
		else
			VC.hosts[ns.name] = VC.hosts[ns.name] or {}
			VC.hosts[ns.name].VersionResponses = responses
		end
		env.wow.flushTimers()
		local seconds = S._broadcastSeconds
		VC.hosts[ns.name] = realEntry
		S._broadcastSeconds = realSeconds
		return seconds
	end

	it("sets the broadcast wait from how many guildmates answered the version check", function()
		assert.equal(5, answeredBy(4))
	end)

	it("keeps the wait between 3 and 30 seconds", function()
		assert.equal(30, answeredBy(60))
		assert.equal(3, answeredBy(0))
		assert.equal(3, answeredBy(0, true))
	end)

	it("does nothing without the version check library", function()
		local VC = LibStub.libs["VersionCheck-1.0"]
		LibStub.libs["VersionCheck-1.0"] = nil
		local realSeconds = S._broadcastSeconds
		S._broadcastSeconds = 17
		S:ScheduleAddonUserRecount()
		env.wow.flushTimers()
		local seconds = S._broadcastSeconds
		LibStub.libs["VersionCheck-1.0"] = VC
		S._broadcastSeconds = realSeconds
		assert.equal(17, seconds)
	end)
end)
