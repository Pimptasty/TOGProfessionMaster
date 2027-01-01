local wow   = require("env.wow")
local guild = require("env.guild")

local M = { wow = wow, model = guild }

M.libPath = "../GuildRoster/LibGuildRoster-1.0.lua"

function M.setMembers(list)
	guild.setMembers(list)
	return M
end

function M.resetState()
	local CTL = _G.ChatThrottleLib
	if CTL and CTL.Init then
		CTL.Prio, CTL.avail, CTL.bQueueing, CTL.BlockedQueuesDelay = nil, nil, false, nil
		CTL:Init()
		CTL.avail = CTL.BURST
		CTL.HardThrottlingBeginTime = GetTime() - 60
	end
	guild.reset()
	_G.LibGuildRosterDB = nil
	return M
end

function M.freshLib(path, major)
	local AceComm = LibStub("AceComm-3.0", true)
	local events = AceComm and AceComm.callbacks and AceComm.callbacks.events
	if events then
		local stale = {}
		for _, handlers in pairs(events) do
			for obj in pairs(handlers) do
				if type(obj) == "table" and obj.owner == major then stale[obj] = true end
			end
		end
		for obj in pairs(stale) do AceComm.UnregisterAllComm(obj) end
	end
	local embeds = AceComm and AceComm.embeds
	if type(embeds) == "table" then
		local stale = {}
		for obj in pairs(embeds) do
			if type(obj) == "table" and rawget(obj, "owner") == major then stale[#stale + 1] = obj end
		end
		for i = 1, #stale do embeds[stale[i]] = nil end
	end
	local VC = LibStub("VersionCheck-1.0", true)
	local vcEvents = VC and VC.callbacks and VC.callbacks.events
	if vcEvents then
		for _, handlers in pairs(vcEvents) do
			local stale = {}
			for obj in pairs(handlers) do
				if type(obj) == "table" and type(rawget(obj, "RegisterWithVersionCheck")) == "function" then
					stale[#stale + 1] = obj
				end
			end
			for i = 1, #stale do handlers[stale[i]] = nil end
		end
	end
	LibStub.libs[major], LibStub.minors[major] = nil, nil
	local ns = wow.loadAddonFile(path, "GuildRoster")
	local lib = LibStub(major)
	return lib, ns
end

function M.freshRoster(flavour)
	if flavour == "mainline" then wow.useMainline() else wow.useClassicEra() end
	M.resetState()
	local lib = M.freshLib(M.libPath, "LibGuildRoster-1.0")
	M.lib = lib
	return lib
end

function M.fire(lib, event, ...)
	return lib.frame:Fire("OnEvent", event, ...)
end

return M
