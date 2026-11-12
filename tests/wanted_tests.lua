local VCAW = {GLOBAL_DB_NAME = "GDB", CHAR_DB_NAME = "CDB"}
local played = {}
_G.PlaySound = function(id) played[#played + 1] = id end
_G.GDB = {}
_G.CDB = {selectedItems = {["RAID:1:15"] = {[111] = true}, ["MYTHIC_PLUS:2:23"] = {[222] = true}}}
assert(loadfile("Core/WantedSound.lua"))("addon", VCAW)
local WS = VCAW.WantedSound

test("Wanted sound: an item selected in any source is wanted", function()
    assert(WS.IsSelected(111) and WS.IsSelected(222))
    assert(not WS.IsSelected(333))
end)
test("Wanted sound: plays the chosen sound only for a wanted item", function()
    played = {}
    WS.OnReward(333)
    assert(#played == 0)
    WS.OnReward(111)
    assert(played[1] == 44292, "default sound")
    _G.GDB.wantedSoundKey = "levelup"
    WS.OnReward(222)
    assert(played[2] == 888)
end)
test("Wanted sound: a custom id is used and a bad one is silent", function()
    played = {}
    _G.GDB.wantedSoundKey, _G.GDB.wantedSoundID = "custom", 12345
    WS.OnReward(111)
    assert(played[1] == 12345)
    _G.GDB.wantedSoundID = "abc"
    WS.OnReward(111)
    assert(#played == 1)
end)
test("Wanted sound: the switch turns it off", function()
    played = {}
    _G.GDB.wantedSoundKey, _G.GDB.wantedSound = "epic", false
    WS.OnReward(111)
    assert(#played == 0)
end)
