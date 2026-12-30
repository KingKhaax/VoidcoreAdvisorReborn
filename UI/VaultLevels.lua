-- VoidcoreAdvisor Reborn: VaultLevels
-- A small window opened from the Great Vault window: the item level of the reward of each
-- PvE difficulty (Mythic+ key levels: end-of-run chest and weekly vault; raid difficulties: boss loot),
-- with the upgrade track in brackets. Everything is read from the game, nothing is typed by hand.
local _, VCA = ...
local L = VCA.L

local VL = {}
VCA.VaultLevels = VL

local FLAT = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1}
local GOLD = "e0a838"
local ROW_H = 20
local COL_LABEL = 14
-- Colours by item quality of each upgrade track (white, green, blue, epic purple, orange).
local COLORS = {ADV = "ffffff", VET = "1eff00", CHA = "0070dd", HERO = "a335ee", MYTH = "ff8000"}
local TRACKS = {VET = 12825, CHA = 12833, HERO = 12841, MYTH = 12849}
local ENGLISH = {ADV = "Adventurer", VET = "Veteran", CHA = "Champion", HERO = "Hero", MYTH = "Myth"}
local function ColorOf(key)
    local WV = VCA.WeeklyVault
    return (WV and WV.TrackColor and WV.TrackColor(key)) or COLORS[key] or "ffffff"
end

local function KeyOfBonus(b)
    for key, base in pairs(TRACKS) do
        if b >= base and b < base + 6 then
            return key, b - base + 1
        end
    end
end
local TRACK_BASES = {12825, 12833, 12841, 12849} -- Veteran, Champion, Hero, Myth (6 steps each)

local win, pool

local function SampleItemID()
    for slot = 1, 17 do
        local id = GetInventoryItemID("player", slot)
        if id then
            return id
        end
    end
end

local function MythicPlusLink(id, trackBonus)
    local bonuses = {}
    for _, b in ipairs(VCA.MythicPlusBonusIDs) do
        bonuses[#bonuses + 1] = b
    end
    bonuses[#bonuses + 1] = trackBonus
    return string.format("item:%d:::::::::::35:%d:%s", id, #bonuses, table.concat(bonuses, ":"))
end

-- The track of a Mythic+ reward from its item level: the one whose gear has exactly that level.
local trackByLevel = {}
local function TrackForLevel(ilvl)
    if not ilvl then
        return
    end
    if trackByLevel[ilvl] == nil then
        trackByLevel[ilvl] = false
        local id = SampleItemID()
        if id then
            for _, base in ipairs(TRACK_BASES) do
                for step = 0, 5 do
                    local link = MythicPlusLink(id, base + step)
                    if C_Item.GetDetailedItemLevelInfo(link) == ilvl then
                        trackByLevel[ilvl] = {KeyOfBonus(base + step)}
                    end
                end
            end
        end
    end
    local t = trackByLevel[ilvl]
    if t then
        return t[1], t[2]
    end
end

local function TrackName(key)
    return L["VAULT_LEVELS_TRACK_" .. key] or ENGLISH[key]
end

local function LevelText(ilvl, track, key)
    if not ilvl then
        return "|cff888888-|r"
    end
    local color = ColorOf(key)
    if track then
        return string.format("|cff%s%d (%s)|r", color, ilvl, track)
    end
    return "|cff" .. color .. ilvl .. "|r"
end

-- A reward given as an upgrade track step. The item level is read from the game (the gear that
-- has that track bonus); the number written here is only the fallback when the game gives none.
-- Track steps and levels: Method.gg, Midnight Season 2 (patch 12.1), checked against Wowhead.
local function Step(key, base, step, fallback)
    local id = base and SampleItemID()
    local link = id and MythicPlusLink(id, base + step - 1)
    local ilvl = link and C_Item.GetDetailedItemLevelInfo(link)
    if not ilvl or ilvl <= 0 then
        ilvl = fallback
    end
    return LevelText(ilvl, string.format("%s %d/6", TrackName(key), step), key)
end

local ADV, VET, CHA, HERO, MYTH = {"ADV"}, {"VET", 12825}, {"CHA", 12833}, {"HERO", 12841}, {"MYTH", 12849}
local function S(track, step, fallback)
    return Step(track[1], track[2], step, fallback)
end

local function VaultText(ilvl, reward)
    local key, step = KeyOfBonus(reward.bonusID)
    return LevelText(ilvl, string.format("%s %d/6", TrackName(key), step), key)
end

-- End-of-run chest by key level (Method.gg / Midnight Season 2): ilvl, track, step.
-- The ilvl is read from the game when it gives one.
local MP_CHEST = {
    [2] = {295, "CHA", 2}, [3] = {295, "CHA", 2}, [4] = {298, "CHA", 3}, [5] = {302, "CHA", 4},
    [6] = {305, "HERO", 1}, [7] = {305, "HERO", 1}, [8] = {308, "HERO", 2}, [9] = {308, "HERO", 2}, [10] = {311, "HERO", 3}
}

local function ChestText(level, apiIlvl)
    local ilvl, key, step = unpack(MP_CHEST[level] or {})
    if apiIlvl then
        local apiKey, apiStep = TrackForLevel(apiIlvl)
        if apiKey then
            return LevelText(apiIlvl, string.format("%s %d/6", TrackName(apiKey), apiStep), apiKey)
        end
        ilvl = apiIlvl
    end
    return LevelText(ilvl, key and string.format("%s %d/6", TrackName(key), step), key)
end

local function MythicPlusRows()
    local rows = {{label = GetDifficultyInfo(23) .. " 0", chest = S(CHA, 1, 292), vault = S(CHA, 4, 302)}}
    local keys = {}
    for level in pairs(VCA.MythicPlusVaultRewards or {}) do
        if level <= 10 then
            keys[#keys + 1] = level
        end
    end
    table.sort(keys)
    for _, level in ipairs(keys) do
        local weekly, chest
        if C_MythicPlus and C_MythicPlus.GetRewardLevelForDifficultyLevel then
            weekly, chest = C_MythicPlus.GetRewardLevelForDifficultyLevel(level)
        end
        if weekly == 0 then
            weekly = nil
        end
        if chest == 0 then
            chest = nil
        end
        rows[#rows + 1] = {
            label = string.format(level >= 10 and L["VAULT_LEVELS_KEY_PLUS"] or L["VAULT_LEVELS_KEY"], level),
            chest = ChestText(level, chest),
            vault = VaultText(weekly, VCA.MythicPlusVaultRewards[level])
        }
    end
    return rows
end

-- Lowest and highest piece a boss can drop, per difficulty (Method.gg / Boost Tavern, Midnight Season 2):
-- lowest ilvl, highest ilvl, track, lowest step, highest step.
local RAID_RANGE = {
    [17] = {279, 289, "VET", 1, 4},
    [14] = {292, 302, "CHA", 1, 4},
    [15] = {305, 315, "HERO", 1, 4},
    [16] = {318, 324, "MYTH", 1, 3}
}

local function RangeText(r)
    local color = ColorOf(r[3])
    return string.format("|cff%s%d-%d (%s %d-%d/6)|r", color, r[1], r[2], TrackName(r[3]), r[4], r[5])
end

local function RaidRows()
    local rows = {}
    local vault = {[17] = S(CHA, 1, 292), [14] = S(HERO, 1, 305), [15] = S(MYTH, 1, 318), [16] = S(MYTH, 6, 334)}
    for _, diffID in ipairs({17, 14, 15, 16}) do
        rows[#rows + 1] = {
            label = GetDifficultyInfo(diffID) or tostring(diffID),
            chest = RangeText(RAID_RANGE[diffID]),
            vault = vault[diffID]
        }
    end
    rows[#rows + 1] = {
        label = string.format(L["VAULT_LEVELS_LAST2"], GetDifficultyInfo(16) or ""),
        chest = LevelText(344, TrackName("MYTH") .. " 9/6", "MYTH"),
        vault = LevelText(344, TrackName("MYTH") .. " 9/6", "MYTH")
    }
    return rows
end

local function DelveRows()
    local chest = {S(ADV, 1, 266), S(ADV, 2, 269), S(ADV, 3, 272), S(ADV, 4, 276), S(VET, 1, 279), S(VET, 2, 282), S(CHA, 1, 292), S(CHA, 2, 295)}
    local vault = {S(VET, 1, 279), S(VET, 2, 282), S(VET, 3, 285), S(VET, 4, 289), S(CHA, 1, 292), S(CHA, 3, 298), S(CHA, 4, 302), S(HERO, 1, 305)}
    local rows = {}
    for tier = 1, 8 do
        rows[tier] = {
            label = string.format(tier == 8 and L["VAULT_LEVELS_TIER_PLUS"] or L["VAULT_LEVELS_TIER"], tier),
            chest = chest[tier],
            vault = vault[tier]
        }
    end
    return rows
end

local function PreyRows()
    return {
        {label = L["VAULT_LEVELS_NORMAL"], chest = S(ADV, 1, 266), vault = S(VET, 1, 279)},
        {label = L["VAULT_LEVELS_HARD"], chest = S(VET, 1, 279), vault = S(CHA, 1, 292)},
        {label = L["VAULT_LEVELS_NIGHTMARE"], chest = S(CHA, 1, 292), vault = S(HERO, 1, 305)}
    }
end

local function Text(parent, x, y, justify, font)
    local fs = pool.next(parent, font or "VCAFontHighlight")
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    fs:SetJustifyH(justify or "LEFT")
    return fs
end

local function NewPool()
    local list, used = {}, 0
    return {
        reset = function()
            for i = 1, used do
                list[i]:Hide()
            end
            used = 0
        end,
        next = function(parent, font)
            used = used + 1
            if not list[used] then
                list[used] = parent:CreateFontString(nil, "OVERLAY", font)
            end
            list[used]:SetFontObject(font)
            list[used]:SetWidth(0)
            list[used]:Show()
            return list[used]
        end
    }
end

local function Build()
    win = CreateFrame("Frame", "VCAVaultLevels", UIParent, "BackdropTemplate")
    win:SetFrameStrata("HIGH")
    win:SetFrameLevel(90)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetBackdrop(FLAT)
    win:SetBackdropColor(0.055, 0.055, 0.07, 0.97)
    win:SetBackdropBorderColor(0.88, 0.66, 0.22, 1)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    tinsert(UISpecialFrames, "VCAVaultLevels")
    win:Hide()

    win.title = win:CreateFontString(nil, "OVERLAY", "VCAFontNormalLarge")
    win.title:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -14)
    win.title:SetText("|cff" .. GOLD .. L["VAULT_LEVELS_TITLE"] .. "|r")

    win.close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    win.close:SetPoint("TOPRIGHT", win, "TOPRIGHT", 2, 2)

    pool = NewPool()
end

function VL.Refresh()
    if not win then
        return
    end
    pool.reset()

    -- Every text is created first and placed afterwards: each side gets columns as wide as its
    -- widest text, so nothing ever runs into the next column.
    local items = {}
    local function Put(side, col, y, text, font)
        local fs = Text(win, 0, y, "LEFT", font)
        fs:SetText(text)
        items[#items + 1] = {fs = fs, side = side, col = col, y = y}
        return fs
    end

    -- Draws one block (title row + rows) on a side; returns the y after it.
    local function Block(side, y, title, chestTitle, vaultTitle, rows)
        Put(side, 1, y, "|cff" .. GOLD .. title .. "|r", "VCAFontNormal")
        Put(side, 2, y, "|cff" .. GOLD .. chestTitle .. "|r", "VCAFontNormal")
        Put(side, 3, y, "|cff" .. GOLD .. vaultTitle .. "|r", "VCAFontNormal")
        y = y + ROW_H + 4
        for _, row in ipairs(rows) do
            Put(side, 1, y, row.label)
            Put(side, 2, y, row.chest)
            Put(side, 3, y, row.vault)
            y = y + ROW_H
        end
        return y + 12
    end

    local left = Block(1, 44, L["VAULT_LEVELS_MPLUS"], L["VAULT_LEVELS_CHEST"], L["VAULT_LEVELS_VAULT"], MythicPlusRows())
    left = Block(1, left, L["VAULT_LEVELS_RAID"], L["VAULT_LEVELS_DROP"], L["VAULT_LEVELS_VAULT"], RaidRows())
    local right = Block(2, 44, L["VAULT_LEVELS_DELVES"], L["VAULT_LEVELS_CHEST"], L["VAULT_LEVELS_VAULT"], DelveRows())
    right = Block(2, right, L["VAULT_LEVELS_PREY"], L["VAULT_LEVELS_CHEST"], L["VAULT_LEVELS_VAULT"], PreyRows())

    local wide = {{0, 0, 0}, {0, 0, 0}}
    for _, it in ipairs(items) do
        wide[it.side][it.col] = math.max(wide[it.side][it.col], it.fs:GetStringWidth())
    end
    local GAP = 28
    local sideW, sideX = {}, {0}
    for side = 1, 2 do
        sideW[side] = COL_LABEL + wide[side][1] + GAP + wide[side][2] + GAP + wide[side][3] + 24
    end
    sideX[2] = sideW[1]
    for _, it in ipairs(items) do
        local w = wide[it.side]
        local x = sideX[it.side] + COL_LABEL
        if it.col >= 2 then
            x = x + w[1] + GAP
        end
        if it.col == 3 then
            x = x + w[2] + GAP
        end
        it.fs:ClearAllPoints()
        it.fs:SetPoint("TOPLEFT", win, "TOPLEFT", x, -it.y)
    end

    local note = Text(win, sideX[2] + COL_LABEL, right - 4, "LEFT", "VCAFontNormalSmall")
    note:SetWidth(sideW[2] - COL_LABEL - 24)
    note:SetText("|cff9aa0aa" .. L["VAULT_LEVELS_NOTE"] .. "|r")
    right = right - 4 + note:GetStringHeight() + 8

    win:SetSize(sideW[1] + sideW[2], math.max(left, right) + 8)
end

function VL.Toggle()
    if not win then
        Build()
    end
    if win:IsShown() then
        win:Hide()
        return
    end
    VL.Refresh()
    win:Show()
end
