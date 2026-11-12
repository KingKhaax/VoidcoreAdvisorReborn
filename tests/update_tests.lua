-- Tests of the "new version available" notice.
local sent, printed, handler, frame = {}, {}, nil, nil
local DB = {}
local VCAU = {
    VERSION = "2.11.11",
    GLOBAL_DB_NAME = "GU",
    Theme = {title = ""},
    L = {UPDATE_AVAILABLE = "have %s get %s"}
}
_G.GU = DB
_G.CreateFrame = function()
    local f = {}
    frame = f
    function f:RegisterEvent() end
    function f:UnregisterEvent() end
    function f:SetScript(_, fn) handler = fn end
    return f
end
_G.C_ChatInfo = {RegisterAddonMessagePrefix = function() end, SendAddonMessage = function(_, text, ch) sent[#sent + 1] = ch .. ":" .. text end}
_G.C_Timer = {After = function() end}
_G.IsInGuild, _G.IsInGroup, _G.IsInRaid, _G.GetTime = function() return false end, function() return false end,
    function() return false end, function() return 100 end
local realPrint = print
_G.print = function(s) printed[#printed + 1] = s end
assert(loadfile("Core/UpdateCheck.lua"))("addon", VCAU)
_G.print = realPrint
local U = VCAU.UpdateCheck
handler(frame, "PLAYER_LOGIN")

test("Update: versions compare as numbers, not as text", function()
    assert(U.IsNewer("2.11.12", "2.11.11"))
    assert(U.IsNewer("2.11.10", "2.11.9"))
    assert(U.IsNewer("2.12.0", "2.11.99"))
    assert(not U.IsNewer("2.11.11", "2.11.11"))
    assert(not U.IsNewer("2.11.9", "2.11.10"))
    assert(not U.IsNewer("abc", "2.11.11") and not U.IsNewer("2.11.12", nil))
end)
test("Update: an older or equal version says nothing", function()
    _G.print = function(s) printed[#printed + 1] = s end
    handler(frame, "CHAT_MSG_ADDON", "VCAReborn", "2.11.10", "GUILD")
    handler(frame, "CHAT_MSG_ADDON", "VCAReborn", "2.11.11", "GUILD")
    _G.print = realPrint
    assert(#printed == 0)
end)
test("Update: a newer version is announced once, with both versions", function()
    _G.print = function(s) printed[#printed + 1] = s end
    handler(frame, "CHAT_MSG_ADDON", "VCAReborn", "2.11.12", "PARTY")
    handler(frame, "CHAT_MSG_ADDON", "VCAReborn", "2.11.13", "PARTY")
    _G.print = realPrint
    assert(#printed == 1 and printed[1]:find("have 2.11.11 get 2.11.12", 1, true), printed[1])
    assert(DB.latestVersionSeen == "2.11.13")
end)
test("Update: garbage messages are ignored", function()
    local before = #printed
    _G.print = function(s) printed[#printed + 1] = s end
    handler(frame, "CHAT_MSG_ADDON", "VCAReborn", "9.9.9|cffff0000hi", "GUILD")
    handler(frame, "CHAT_MSG_ADDON", "Other", "9.9.9", "GUILD")
    _G.print = realPrint
    assert(#printed == before)
end)
