-- VoidcoreAdvisor Reborn: UpdateCheck
-- Players running the addon tell each other their version over the addon channel (guild, group, raid).
-- When someone has a newer one, the chat says so once per session, with the version to download.
local _, VCA = ...
local L = VCA.L

local Update = {}
VCA.UpdateCheck = Update

local PREFIX = "VCAReborn"
local RESEND = 60 -- seconds between two broadcasts on the same channel

local function Parts(v)
    local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.(%d+)$")
    if a then
        return tonumber(a), tonumber(b), tonumber(c)
    end
end

-- True when version a (x.y.z) is newer than version b; false when either is not a version.
function Update.IsNewer(a, b)
    local a1, a2, a3 = Parts(a)
    local b1, b2, b3 = Parts(b)
    if not (a1 and b1) then
        return false
    end
    if a1 ~= b1 then
        return a1 > b1
    end
    if a2 ~= b2 then
        return a2 > b2
    end
    return a3 > b3
end

local announced = false
local function Announce(latest)
    if announced then
        return
    end
    announced = true
    print(VCA.Theme.title .. "VoidcoreAdvisor Reborn:|r " .. string.format(L["UPDATE_AVAILABLE"], VCA.VERSION, latest))
end

-- A version reported by another player: remember the newest one seen and tell the player.
local function Seen(version)
    local gdb = _G[VCA.GLOBAL_DB_NAME]
    if not (gdb and Update.IsNewer(version, VCA.VERSION)) then
        return
    end
    if Update.IsNewer(version, gdb.latestVersionSeen) or not gdb.latestVersionSeen then
        gdb.latestVersionSeen = version
    end
    Announce(gdb.latestVersionSeen)
end

local lastSent = {}
local function Broadcast(channel)
    local now = GetTime()
    if lastSent[channel] and now - lastSent[channel] < RESEND then
        return
    end
    lastSent[channel] = now
    C_ChatInfo.SendAddonMessage(PREFIX, VCA.VERSION, channel)
end

local function BroadcastGroup()
    if IsInRaid() then
        Broadcast("RAID")
    elseif IsInGroup() then
        Broadcast("PARTY")
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, prefix, text, channel)
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then
            return
        end
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        self:RegisterEvent("CHAT_MSG_ADDON")
        self:RegisterEvent("GROUP_ROSTER_UPDATE")
        local gdb = _G[VCA.GLOBAL_DB_NAME]
        if gdb and gdb.latestVersionSeen then
            if Update.IsNewer(gdb.latestVersionSeen, VCA.VERSION) then
                -- A newer version was seen in an earlier session and the player has not updated yet.
                C_Timer.After(20, function()
                    Announce(gdb.latestVersionSeen)
                end)
            else
                gdb.latestVersionSeen = nil
            end
        end
        C_Timer.After(10, function()
            if IsInGuild() then
                Broadcast("GUILD")
            end
            BroadcastGroup()
        end)
    elseif event == "GROUP_ROSTER_UPDATE" then
        BroadcastGroup()
    elseif event == "CHAT_MSG_ADDON" and prefix == PREFIX and Parts(text) then
        Seen(text)
        -- The sender runs an older version: answer once, so that they find out too.
        if Update.IsNewer(VCA.VERSION, text) and (channel == "GUILD" or channel == "PARTY" or channel == "RAID") then
            Broadcast(channel)
        end
    end
end)
