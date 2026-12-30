local _, VCA = ...

-- The look of bars and buttons: the addon's own gradient, a texture of the game, or any
-- "statusbar" texture that other addons register with LibSharedMedia-3.0. One choice for all of the addon.
local BS = {}
VCA.BarStyles = BS

local DEFAULT = "default"
local BUILTIN = {
    {name = "Blizzard", path = "Interface\\TargetingFrame\\UI-StatusBar"},
    {name = "Blizzard Raid", path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill"},
    {name = "Blizzard Skills", path = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar"},
    {name = "Flat", path = "Interface\\Buttons\\WHITE8X8"}
}

local buttons = setmetatable({}, {__mode = "k"})
local bars = setmetatable({}, {__mode = "k"})

local function LSM()
    return LibStub and LibStub("LibSharedMedia-3.0", true) or nil
end

function BS.Name()
    local db = _G[VCA.GLOBAL_DB_NAME]
    return db and db.barStyle or DEFAULT
end

function BS.PathOf(name)
    if not name or name == DEFAULT then
        return nil
    end
    for _, b in ipairs(BUILTIN) do
        if b.name == name then
            return b.path
        end
    end
    local lsm = LSM()
    if lsm and lsm.Fetch then
        local path = lsm:Fetch("statusbar", name, true)
        if type(path) == "string" then
            return path
        end
    end
end

function BS.Current()
    return BS.PathOf(BS.Name())
end

-- default first, then the game's, then everything LibSharedMedia has, each group in order.
function BS.List()
    local list, seen = {DEFAULT}, {}
    for _, b in ipairs(BUILTIN) do
        list[#list + 1] = b.name
        seen[b.name] = true
    end
    local lsm = LSM()
    local all = lsm and lsm.List and lsm:List("statusbar")
    if type(all) == "table" then
        local names = {}
        for i = 1, #all do
            local n = all[i]
            if type(n) == "string" and not seen[n] then
                seen[n] = true
                names[#names + 1] = n
            end
        end
        table.sort(names, function(a, b)
            return a:lower() < b:lower()
        end)
        for _, n in ipairs(names) do
            list[#list + 1] = n
        end
    end
    return list
end

function BS.RegisterButton(btn, redraw)
    buttons[btn] = redraw
end

-- A StatusBar that follows the choice (its own texture comes back with "default").
function BS.Track(bar)
    local tex = bar:GetStatusBarTexture()
    bars[bar] = tex and tex:GetTexture() or "Interface\\Buttons\\WHITE8X8"
    local path = BS.Current()
    if path then
        bar:SetStatusBarTexture(path)
    end
end

function BS.Apply()
    local path = BS.Current()
    for btn, redraw in pairs(buttons) do
        redraw(btn)
    end
    for bar, original in pairs(bars) do
        bar:SetStatusBarTexture(path or original)
    end
end
