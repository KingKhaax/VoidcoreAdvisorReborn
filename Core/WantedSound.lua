-- VoidcoreAdvisor: WantedSound
-- Plays a sound when a Nebulous Voidcore roll gives you an item you had selected as wanted.
local _, VCA = ...

VCA.WantedSound = {}
local WS = VCA.WantedSound

-- key, SoundKit id, label key of the locale files. "custom" uses the id the player typed.
WS.LIST = {
    {key = "epic", id = 44292, label = "SOUND_EPIC"},
    {key = "legendary", id = 63971, label = "SOUND_LEGENDARY"},
    {key = "levelup", id = 888, label = "SOUND_LEVELUP"},
    {key = "quest", id = 878, label = "SOUND_QUEST"},
    {key = "raidwarning", id = 8959, label = "SOUND_RAIDWARNING"},
    {key = "ready", id = 8960, label = "SOUND_READY"},
    {key = "alarm", id = 12867, label = "SOUND_ALARM"},
    {key = "ping", id = 3175, label = "SOUND_PING"},
    {key = "custom", label = "SOUND_CUSTOM"}
}

local function GDB()
    return _G[VCA.GLOBAL_DB_NAME] or {}
end

-- The SoundKit id of the chosen sound, or nil when it is not a valid number.
function WS.CurrentID()
    local gdb = GDB()
    local key = gdb.wantedSoundKey or "epic"
    if key == "custom" then
        local id = tonumber(gdb.wantedSoundID)
        return id and id > 0 and id or nil
    end
    for _, entry in ipairs(WS.LIST) do
        if entry.key == key then
            return entry.id
        end
    end
    return WS.LIST[1].id
end

function WS.Play()
    local id = WS.CurrentID()
    if id and PlaySound then
        pcall(PlaySound, id, "Master")
    end
end

-- True when the item is in any of the character's saved selections.
function WS.IsSelected(itemID)
    local db = _G[VCA.CHAR_DB_NAME]
    if not (db and db.selectedItems and itemID) then
        return false
    end
    for _, set in pairs(db.selectedItems) do
        if type(set) == "table" then
            for k, v in pairs(set) do
                local id = v == true and tonumber(k) or tonumber(v)
                if id == itemID then
                    return true
                end
            end
        end
    end
    return false
end

function WS.OnReward(itemID)
    if GDB().wantedSound == false then
        return
    end
    if WS.IsSelected(itemID) then
        WS.Play()
    end
end
