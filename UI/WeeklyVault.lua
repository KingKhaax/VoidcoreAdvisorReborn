-- VoidcoreAdvisor Reborn: WeeklyVault
-- A cleaner window for the weekly Great Vault. Blizzard's frame keeps doing the work (data,
-- selection, claim and the confirmation); it is only made invisible while this window is drawn
-- over it, and every click is passed to it. Turn it off in the settings to get the original back.
local _, VCA = ...
local L = VCA.L

local WV = {}
VCA.WeeklyVault = WV

-- Same size as Blizzard's own window (1165 x 657, or 737 with the Voidcore option).
local FRAME_OUT = 26 -- the gold frame is drawn around the window, never over its content
local WIDTH = 1165
local LABEL_W = 170
local FLAT = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1}

local GOLD = {0.88, 0.66, 0.22}

-- Color of each specialization.
local SPEC_COLORS = {
    [250] = {0.86, 0.17, 0.25}, [251] = {0.36, 0.72, 1.00}, [252] = {0.45, 0.85, 0.30},
    [577] = {0.55, 0.88, 0.25}, [581] = {1.00, 0.48, 0.12}, [1480] = {0.60, 0.32, 1.00},
    [102] = {0.45, 0.52, 1.00}, [103] = {1.00, 0.42, 0.10}, [104] = {0.80, 0.50, 0.20}, [105] = {0.37, 0.88, 0.54},
    [1467] = {1.00, 0.35, 0.22}, [1468] = {0.31, 0.88, 0.63}, [1473] = {0.91, 0.72, 0.29},
    [253] = {0.91, 0.64, 0.23}, [254] = {0.25, 0.78, 0.69}, [255] = {0.56, 0.81, 0.29},
    [62] = {0.69, 0.42, 1.00}, [63] = {1.00, 0.42, 0.16}, [64] = {0.35, 0.78, 1.00},
    [268] = {0.95, 0.69, 0.20}, [270] = {0.20, 0.94, 0.63}, [269] = {0.37, 0.88, 0.82},
    [65] = {1.00, 0.89, 0.48}, [66] = {0.42, 0.66, 1.00}, [70] = {1.00, 0.54, 0.23},
    [256] = {0.85, 0.89, 1.00}, [257] = {1.00, 0.91, 0.63}, [258] = {0.61, 0.42, 1.00},
    [259] = {0.35, 0.84, 0.42}, [260] = {0.29, 0.64, 1.00}, [261] = {0.64, 0.36, 1.00},
    [262] = {0.29, 0.61, 1.00}, [263] = {0.25, 0.82, 1.00}, [264] = {0.25, 0.88, 0.75},
    [265] = {0.50, 0.82, 0.29}, [266] = {0.69, 0.42, 1.00}, [267] = {1.00, 0.42, 0.16},
    [71] = {0.84, 0.69, 0.48}, [72] = {0.91, 0.33, 0.23}, [73] = {0.35, 0.61, 0.84}
}
WV.SPEC_COLORS = SPEC_COLORS

local function GDB()
    return _G[VCA.GLOBAL_DB_NAME] or {}
end

-- The season of the game the chests are claimed in (it is stored with each reward of the history).
-- Raise it when a new season starts.
WV.SEASON = 2

local function Opt(key, default)
    local v = GDB()[key]
    if v == nil then
        return default
    end
    return v
end

-- Colour of each upgrade track; the player can change them in the settings.
local TRACK_DEFAULTS = {ADV = "ffffff", VET = "1eff00", CHA = "0070dd", HERO = "a335ee", MYTH = "ff8000"}
WV.TRACK_KEYS = {"ADV", "VET", "CHA", "HERO", "MYTH"}

function WV.TrackColor(key)
    local custom = GDB().vaultTrackColors
    return custom and custom[key] or TRACK_DEFAULTS[key]
end

function WV.TrackDefault(key)
    return TRACK_DEFAULTS[key]
end

-- A default track colour in, the colour the player chose for it out.
function WV.Recolor(hex)
    for key, default in pairs(TRACK_DEFAULTS) do
        if default == hex then
            return WV.TrackColor(key)
        end
    end
    return hex
end

function WV.IsEnabled()
    return Opt("vaultEnabled", true) ~= false
end

function WV.GetScale()
    return math.max(60, math.min(140, tonumber(Opt("vaultScale", 100)) or 100))
end

-- Accent color: gold, the class, or the specialization (follows the one you are playing).
function WV.Accent()
    local mode = Opt("vaultColor", "spec")
    if mode == "default" then
        return GOLD
    end
    if mode == "spec" and GetSpecialization and GetSpecializationInfo then
        -- the loot specialization, like the icon of the window; "current" (0) is the one you play
        local id = GetLootSpecialization and GetLootSpecialization() or 0
        if id == 0 then
            local index = GetSpecialization()
            id = index and GetSpecializationInfo(index)
        end
        if type(id) == "number" and SPEC_COLORS[id] then
            return SPEC_COLORS[id]
        end
    end
    local _, classFile = UnitClass("player")
    local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if c then
        return {c.r, c.g, c.b}
    end
    return GOLD
end

local function Mix(a, b, t)
    return {a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t}
end

local BASE, WHITE, GREY = {0.075, 0.075, 0.09}, {1, 1, 1}, {0.45, 0.45, 0.48}

local function Palette()
    local a = WV.Accent()
    return {
        accent = a,
        soft = Mix(BASE, a, 0.14),
        line = Mix({0.125, 0.125, 0.15}, a, 0.38),
        text = Mix(a, WHITE, 0.3),
        dim = Mix(a, GREY, 0.55)
    }
end

local function Hex(c)
    return string.format("|cff%02x%02x%02x", c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
end

-- ── Data ─────────────────────────────────────────────────────────────────────

local function BlizzardFrame()
    return WeeklyRewardsFrame
end

local function ItemLevelOf(f)
    local link
    if f.hasRewards and f.ItemFrame and f.ItemFrame.displayedItemDBID then
        link = C_WeeklyRewards.GetItemHyperlink(f.ItemFrame.displayedItemDBID)
    elseif f.info and f.info.id then
        link = C_WeeklyRewards.GetExampleRewardItemHyperlinks(f.info.id)
    end
    if link then
        return C_Item.GetDetailedItemLevelInfo(link), link
    end
end

-- Upgrade track of a reward (Veteran, Champion, Hero, Myth...) and its color. The track names
-- are the ones of the game language; the color comes from the name.
local TRACK_COLORS = {
    {"9d9d9d", {"explorer", "explorador", "entdecker", "explorateur", "esploratore", "исследователь", "탐험가", "探索者"}},
    {"ffffff", {"adventurer", "aventurero", "abenteurer", "aventurier", "avventuriero", "aventureiro", "искатель", "모험가", "冒险者", "冒險者"}},
    {"1eff00", {"veteran", "veterano", "veteran", "vétéran", "ветеран", "노련가", "老兵", "精兵"}},
    {"0070dd", {"champion", "campeón", "campeon", "campione", "campeão", "campeao", "чемпион", "챔피언", "勇士"}},
    {"a335ee", {"hero", "heroico", "heroica", "héroe", "heroe", "held", "héros", "heros", "eroe", "herói", "heroi", "герой", "영웅", "英雄"}},
    {"ff8000", {"myth", "mito", "mythos", "mythe", "миф", "신화", "神话", "神話"}}
}

local function TrackInfo(link)
    if not (link and C_Item.GetItemUpgradeInfo) then
        return
    end
    local info = C_Item.GetItemUpgradeInfo(link)
    if type(info) ~= "table" or not info.trackString then
        return
    end
    local name = info.trackString
    local lower = name:lower()
    local color = "ffffff"
    for _, entry in ipairs(TRACK_COLORS) do
        for _, word in ipairs(entry[2]) do
            if lower:find(word, 1, true) then
                color = entry[1]
            end
        end
    end
    local text = name
    if info.currentLevel and info.maxLevel and info.maxLevel > 0 then
        text = string.format("%s %d/%d", name, info.currentLevel, info.maxLevel)
    end
    return text, color
end

-- Color of the character's item level: the upgrade track of the weakest equipped piece
-- (all Myth = orange, all Hero = purple...; one lower piece keeps the lower color).
local function TierOfText(text)
    local lower = text:lower()
    local tier
    for i, entry in ipairs(TRACK_COLORS) do
        for _, word in ipairs(entry[2]) do
            if lower:find(word, 1, true) then
                tier = i
            end
        end
    end
    return tier
end

-- Track tier of an equipped piece: from the upgrade info, or from the "Upgrade Level: Hero 3/6"
-- line of its tooltip. nil when the game gives nothing (the piece is then ignored).
local scanTip
local function ScanLines(slot)
    local lines = {}
    local data = C_TooltipInfo and C_TooltipInfo.GetInventoryItem and C_TooltipInfo.GetInventoryItem("player", slot)
    if data and data.lines then
        for _, line in ipairs(data.lines) do
            if line.leftText then
                lines[#lines + 1] = line.leftText
            end
        end
    end
    if #lines == 0 then
        scanTip = scanTip or CreateFrame("GameTooltip", "VCAGearScanTip", UIParent, "GameTooltipTemplate")
        scanTip:SetOwner(UIParent, "ANCHOR_NONE")
        scanTip:SetInventoryItem("player", slot)
        for i = 1, scanTip:NumLines() do
            local fs = _G["VCAGearScanTipTextLeft" .. i]
            if fs and fs:GetText() then
                lines[#lines + 1] = fs:GetText()
            end
        end
        scanTip:Hide()
    end
    return lines
end

-- Track tier of an equipped piece and its text ("Hero 3/6"): from the upgrade info, or from the
-- "Upgrade Level: Hero 3/6" line of its tooltip. Pieces without a track count as the lowest tier.
local function EquippedTier(slot)
    local link = GetInventoryItemLink("player", slot)
    if not link then
        return
    end
    local info = C_Item.GetItemUpgradeInfo and C_Item.GetItemUpgradeInfo(link)
    if type(info) == "table" and info.trackString then
        local text = info.trackString
        if info.currentLevel and info.maxLevel and info.maxLevel > 0 then
            text = string.format("%s %d/%d", text, info.currentLevel, info.maxLevel)
        end
        return TierOfText(info.trackString) or 1, text
    end
    for _, text in ipairs(ScanLines(slot)) do
        if text:find("%d+%s*/%s*%d+") then
            local tier = TierOfText(text)
            if tier then
                return tier, (text:gsub("^[^:]*:%s*", ""))
            end
        end
    end
    return 1
end

-- Color of the item level: the best tier that at least 3 of every 4 equipped pieces reach
-- (16 pieces: 12 of them), so one or two weak pieces do not paint everything.
local function GearTrackColor()
    local tiers = {}
    for slot = 1, 17 do
        if slot ~= 4 then
            local tier = EquippedTier(slot)
            if tier then
                tiers[#tiers + 1] = tier
            end
        end
    end
    if #tiers == 0 then
        return "ffffff"
    end
    table.sort(tiers, function(x, y)
        return x > y
    end)
    return TRACK_COLORS[tiers[math.ceil(#tiers * 0.75)]][1]
end

-- Tooltip of the item level: every piece with its track, so the color is easy to follow.
function WV.ShowGearTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("ilvl", 1, 1, 1)
    for slot = 1, 17 do
        if slot ~= 4 then
            local link = GetInventoryItemLink("player", slot)
            if link then
                local tier, text = EquippedTier(slot)
                local name = C_Item.GetItemInfo(link) or link
                local color = tier and TRACK_COLORS[tier][1] or "9d9d9d"
                GameTooltip:AddDoubleLine("|cff" .. color .. name .. "|r", "|cff" .. color .. (text or "-") .. "|r", 1, 1, 1, 1, 1, 1)
            end
        end
    end
    GameTooltip:Show()
end

local function TrackText(f)
    local info, T = f.info, Enum.WeeklyRewardChestThresholdType
    if info.type == T.Raid then
        return DifficultyUtil.GetDifficultyName(info.level)
    elseif info.type == T.Activities then
        if f.IsCompletedAtHeroicLevel and f:IsCompletedAtHeroicLevel() then
            return WEEKLY_REWARDS_HEROIC
        end
        return string.format(WEEKLY_REWARDS_MYTHIC, info.level)
    elseif info.type == T.RankedPvP then
        return PVPUtil.GetTierName(info.level)
    elseif info.type == T.World then
        return string.format(GREAT_VAULT_WORLD_TIER, info.level)
    end
end

-- Text of what is missing to unlock a piece (the same strings the original tooltip uses).
local function RequirementText(info)
    local T = Enum.WeeklyRewardChestThresholdType
    local left = (info.threshold or 0) - (info.progress or 0)
    local str
    if info.type == T.Raid then
        str = (info.progress or 0) == 0 and GREAT_VAULT_REWARDS_RAID_INCOMPLETE or GREAT_VAULT_REWARDS_RAID_INPROGRESS
    elseif info.type == T.Activities then
        if info.index == 2 then
            str = GREAT_VAULT_REWARDS_MYTHIC_COMPLETED_FIRST
        elseif info.index == 3 then
            str = GREAT_VAULT_REWARDS_MYTHIC_COMPLETED_SECOND
        else
            str = GREAT_VAULT_REWARDS_MYTHIC_INCOMPLETE
        end
    elseif info.type == T.World then
        if info.index == 2 then
            str = GREAT_VAULT_REWARDS_WORLD_COMPLETED_FIRST
        elseif info.index == 3 then
            str = GREAT_VAULT_REWARDS_WORLD_COMPLETED_SECOND
        else
            str = GREAT_VAULT_REWARDS_WORLD_INCOMPLETE
        end
    end
    if not str then
        return
    end
    -- only the first sentence; the game's |4singular:plural; markers stay, the label resolves them
    local text = str:format(left):gsub("|n", " ")
    return text:match("^(.-[%.。])%s") or text:match("^(.-[%.。])$") or text
end

local EQUIP_SLOTS = {
    INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3}, INVTYPE_CHEST = {5}, INVTYPE_ROBE = {5},
    INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7}, INVTYPE_FEET = {8}, INVTYPE_WRIST = {9}, INVTYPE_HAND = {10},
    INVTYPE_FINGER = {11, 12}, INVTYPE_TRINKET = {13, 14}, INVTYPE_CLOAK = {15}, INVTYPE_WEAPON = {16, 17},
    INVTYPE_2HWEAPON = {16}, INVTYPE_WEAPONMAINHAND = {16}, INVTYPE_RANGED = {16}, INVTYPE_RANGEDRIGHT = {16},
    INVTYPE_SHIELD = {17}, INVTYPE_WEAPONOFFHAND = {17}, INVTYPE_HOLDABLE = {17}
}

-- Item level gained over what you wear in that place (the lower of two rings/trinkets).
local function UpgradeDelta(link, ilvl)
    local loc = select(4, C_Item.GetItemInfoInstant(link))
    local slots = loc and EQUIP_SLOTS[loc]
    if not (slots and ilvl) then
        return
    end
    local worst
    for _, sl in ipairs(slots) do
        local eq = GetInventoryItemLink("player", sl)
        local v = eq and C_Item.GetDetailedItemLevelInfo(eq) or 0
        worst = worst and math.min(worst, v) or v
    end
    return ilvl - worst
end

-- A chest waiting from last week reports level 0 (this week's counters were reset), so the real
-- level is read back from the item level of the reward: the weekly item level of each Mythic+ key,
-- of each Delves tier and of each raid difficulty is different.
local WORLD_TIER_BY_ILVL = {[279] = 1, [282] = 2, [285] = 3, [289] = 4, [292] = 5, [298] = 6, [302] = 7, [305] = 8}
local RAID_DIFF_BY_ILVL = {[292] = 17, [305] = 14, [318] = 15, [334] = 16, [344] = 16}
local MYTHIC_STATIC = {[305] = {2, 3}, [308] = {4, 5}, [311] = {6, 6}, [315] = {7, 9}, [318] = {10, 10}}

local function MythicKeysOf(ilvl)
    local lo, hi
    if C_MythicPlus and C_MythicPlus.GetRewardLevelForDifficultyLevel then
        for key = 2, 12 do
            if (C_MythicPlus.GetRewardLevelForDifficultyLevel(key)) == ilvl then
                lo, hi = lo or key, key
            end
        end
    end
    local st = MYTHIC_STATIC[ilvl]
    if not lo and st then
        lo, hi = st[1], st[2]
    end
    return lo, hi
end

local function InferLevelText(kind, ilvl)
    local T = Enum.WeeklyRewardChestThresholdType
    if kind == T.Activities then
        local lo, hi = MythicKeysOf(ilvl)
        if not lo then
            return
        end
        if lo >= 10 then
            return string.format(L["VAULT_LEVELS_KEY_PLUS"], 10)
        end
        return (L["VAULT_LEVELS_KEY"]:gsub("%%d", lo == hi and tostring(lo) or (lo .. "-" .. hi)))
    elseif kind == T.World then
        local tier = WORLD_TIER_BY_ILVL[ilvl]
        if tier then
            return string.format(tier == 8 and L["VAULT_LEVELS_TIER_PLUS"] or L["VAULT_LEVELS_TIER"], tier)
        end
    elseif kind == T.Raid then
        local diff = RAID_DIFF_BY_ILVL[ilvl]
        if diff then
            return GetDifficultyInfo(diff)
        end
    end
end

local function SlotFromFrame(f)
    local s = {frame = f, state = "locked", big = LOCKED or "Locked", small = ""}
    if not (f and f.info) then
        return s
    end
    if f.unlocked or f.hasRewards then
        local ok, ilvl, link = pcall(ItemLevelOf, f)
        local okU, trackText, trackColor = pcall(TrackInfo, link)
        if okU then
            s.track, s.trackColor = trackText, trackColor
        end
        local okT, track = pcall(TrackText, f)
        s.state = "open"
        -- before the vault is opened the game only knows an example reward of that level: show
        -- level and track, never a specific item (that one is not what you will get)
        s.link = f.hasRewards and link or nil
        s.tier = f.hasRewards and link and (select(16, C_Item.GetItemInfo(link)) or 0) > 0 or false
        s.ilvl = ok and ilvl or nil
        s.canPick = f.hasRewards
        s.big = (ok and ilvl) and tostring(ilvl) or (okT and track) or "?"
        s.small = (ok and ilvl and okT and track) or ""
        if ok and ilvl and f.hasRewards and (f.info.level or 0) == 0 then
            s.small = InferLevelText(f.info.type, ilvl) or s.small
        end
    else
        local prog = f.Progress and f.Progress:GetText()
        s.small = prog or string.format("%d/%d", f.info.progress or 0, f.info.threshold or 0)
        s.need = (f.info.threshold or 0) - (f.info.progress or 0)
        local okR, req = pcall(RequirementText, f.info)
        s.req = okR and req or nil
    end
    s.selected = BlizzardFrame().selectedActivity == f
    return s
end

-- Label under the name of a row, next to how many you did this week.
local function RowSub(kind)
    local T = Enum.WeeklyRewardChestThresholdType
    if kind == T.Raid then
        return L["VAULT_SUB_RAID"]
    elseif kind == T.Activities then
        return L["VAULT_SUB_DUNGEONS"]
    elseif kind == T.World then
        return L["VAULT_SUB_WORLD"]
    end
    return L["VAULT_SUB_OTHER"]
end

-- What the best content of a row gives, shown under "N missing for piece X".
local function BestHint(kind)
    local T = Enum.WeeklyRewardChestThresholdType
    if kind == T.Activities then
        local ilvl = C_MythicPlus and C_MythicPlus.GetRewardLevelForDifficultyLevel and C_MythicPlus.GetRewardLevelForDifficultyLevel(10)
        return string.format(L["VAULT_HINT_BEST"], (ilvl and ilvl > 0) and ilvl or 318, string.format(L["VAULT_LEVELS_KEY_PLUS"], 10))
    elseif kind == T.Raid then
        return string.format(L["VAULT_HINT_BEST"], 334, GetDifficultyInfo(16) or "")
    elseif kind == T.World then
        return string.format(L["VAULT_HINT_BEST"], 305, string.format(L["VAULT_LEVELS_TIER_PLUS"], 8))
    end
end

local function GameModel()
    local W = BlizzardFrame()
    local T = Enum.WeeklyRewardChestThresholdType
    local model = {rows = {}, vouchers = {}}
    for _, def in ipairs({{T.Raid, "RaidFrame"}, {T.Activities, "MythicFrame"}, {T.RankedPvP, "PVPFrame"},
                          {T.World, "WorldFrame"}}) do
        local tf = W[def[2]]
        if tf and tf:IsShown() then
            local row = {name = tf.Name and tf.Name:GetText() or "", slots = {}}
            local progress, cap = 0, 0
            for i = 1, 3 do
                local f = W:GetActivityFrame(def[1], i)
                row.slots[i] = SlotFromFrame(f)
                progress = math.max(progress, f and f.info and f.info.progress or 0)
                cap = math.max(cap, f and f.info and f.info.threshold or 0)
            end
            if C_WeeklyRewards.CanClaimRewards() then
                for _, sl in ipairs(row.slots) do
                    if sl.state == "locked" then
                        sl.big = L["VAULT_NO_ITEM"]
                        sl.req = nil
                    end
                end
            end
            row.sub, row.progress, row.cap, row.kind = RowSub(def[1]), progress, cap, def[1]
            model.rows[#model.rows + 1] = row
        end
    end
    local rewards = W.ConcessionsFrame and W.ConcessionsFrame.Rewards
    if rewards then
        for _, f in ipairs({rewards:GetChildren()}) do
            local r = f.info and f.info.rewards and f.info.rewards[f.displayedRewardIndex or 1]
            if f:IsShown() and r then
                local name, icon
                if r.type == Enum.CachedRewardType.Currency then
                    local ci = C_CurrencyInfo.GetCurrencyInfo(r.id)
                    name, icon = ci and ci.name, ci and ci.iconFileID
                elseif r.type == Enum.CachedRewardType.Item then
                    name = C_Item.GetItemInfo(r.id)
                    icon = select(5, C_Item.GetItemInfoInstant(r.id))
                end
                model.vouchers[#model.vouchers + 1] = {
                    frame = f,
                    currencyID = r.type == Enum.CachedRewardType.Currency and r.id or nil,
                    itemID = r.type == Enum.CachedRewardType.Item and r.id or nil,
                    name = name or "",
                    icon = icon,
                    quantity = r.quantity or 1,
                    state = f.unlocked and "open" or "locked",
                    selected = W.selectedActivity == f
                }
            end
        end
    end
    local best, bestSlot = 0, nil
    for _, row in ipairs(model.rows) do
        for _, sl in ipairs(row.slots) do
            if sl.link then
                local okD, delta = pcall(UpgradeDelta, sl.link, sl.ilvl)
                sl.delta = okD and delta or nil
                if sl.delta and sl.delta > best then
                    best, bestSlot = sl.delta, sl
                end
            end
        end
    end
    if bestSlot then
        bestSlot.best = true
    end
    model.canClaim = C_WeeklyRewards.CanClaimRewards()
    model.readOnly = W.IsReadOnly and W:IsReadOnly()
    model.hasAvailable = C_WeeklyRewards.HasAvailableRewards()
    -- Rewards generated in an earlier week (not claimed back then): the game says so on its own frame.
    model.old = model.hasAvailable and C_WeeklyRewards.AreRewardsForCurrentRewardPeriod and
        C_WeeklyRewards.AreRewardsForCurrentRewardPeriod() == false or false
    return model
end

local SAMPLE_SELECTED, SAMPLE_PENDING, SAMPLE_OLD, SAMPLE_ITEMS

-- Preview of an opened vault: random pieces that make sense for each row. Raid piece from the
-- season's raid loot, dungeon pieces from the season's dungeon loot (both for your loot
-- specialization), world pieces from what you wear that does not come from those pools. Level and
-- track are typical values of each row; the "+N" over your gear is computed for real.
local function SampleSpecID()
    local id = GetLootSpecialization and GetLootSpecialization() or 0
    if id == 0 then
        local i = GetSpecialization and GetSpecialization()
        id = i and GetSpecializationInfo(i) or 0
    end
    return id
end

local function RandomOf(list)
    return list[math.random(#list)]
end

local function GearIDs(ids, taken)
    local out = {}
    for _, id in ipairs(ids or {}) do
        if not taken[id] and VCA.GearFilter and VCA.GearFilter.IsGear(id) and not VCA.GearFilter.IsToken(id) then
            out[#out + 1] = id
        end
    end
    return out
end

-- Texts of the preview in the game language: the level names come from the game's own strings and
-- the track names from the addon's translations.
local TRACK_KEYS = {Adventurer = "ADV", Veteran = "VET", Champion = "CHA", Hero = "HERO", Myth = "MYTH"}
local function LocalTrack(text)
    return text and (text:gsub("^(%a+)", function(word)
        local key = TRACK_KEYS[word]
        return key and L["VAULT_LEVELS_TRACK_" .. key] or word
    end))
end
local function LocalLevel(text)
    local kind, n = text:match("^(%a+)%s*(%d*)$")
    if kind == "Heroic" then
        return WEEKLY_REWARDS_HEROIC or text
    elseif kind == "Mythic" and n ~= "" then
        return string.format(WEEKLY_REWARDS_MYTHIC or "Mythic %d", tonumber(n))
    elseif kind == "Tier" and n ~= "" then
        return string.format(GREAT_VAULT_WORLD_TIER or "Tier %d", tonumber(n))
    end
    return text
end

local function PickSampleItems()
    local data = VCA.SeasonData
    local spec = SampleSpecID()
    if not (data and data.raids and data.dungeons and spec ~= 0) then
        return
    end
    local taken, pool = {}, {}
    local raidIDs, dungeonIDs = {}, {}
    for _, enc in pairs(data.raids) do
        local list = enc.bySpec and enc.bySpec[15] and enc.bySpec[15][spec]
        for _, id in ipairs(GearIDs(list, taken)) do
            raidIDs[#raidIDs + 1] = id
        end
    end
    local dungeons = {}
    for _, d in pairs(data.dungeons) do
        local ids = GearIDs(d.bySpec and d.bySpec[spec], taken)
        for _, id in ipairs(ids) do
            pool[id] = true
        end
        if #ids > 0 then
            dungeons[#dungeons + 1] = ids
        end
    end
    for _, id in ipairs(raidIDs) do
        pool[id] = true
    end
    if #raidIDs == 0 or #dungeons < 2 then
        return
    end
    -- the item link carries the season's Mythic+ bonus IDs and the track bonus, so the game draws it
    -- at the real item level and quality (the same way the addon's own tooltips are built)
    local function link(id, trackBonus)
        local fields = {"item", id, "", "", "", "", "", "", "", "", "", "", "35", 4}
        for _, b in ipairs(VCA.MythicPlusBonusIDs) do
            fields[#fields + 1] = b
        end
        fields[#fields + 1] = trackBonus
        fields[14] = #fields - 14
        return table.concat(fields, ":")
    end
    local function item(id, small, track, bonus, color)
        taken[id] = true
        return {link = link(id, bonus), small = LocalLevel(small), track = LocalTrack(track), trackColor = color}
    end
    local k10, k7 = VCA.MythicPlusVaultRewards[10], VCA.MythicPlusVaultRewards[7]
    local out = {item(RandomOf(raidIDs), "Heroic", "Hero 2/6", 12842, "a335ee")}
    local d1 = math.random(#dungeons)
    local d2 = math.random(#dungeons - 1)
    if d2 >= d1 then
        d2 = d2 + 1
    end
    out[2] = item(RandomOf(dungeons[d1]), "Mythic 10", k10.track, k10.bonusID, "ff8000")
    out[3] = item(RandomOf(dungeons[d2]), "Mythic 7", k7.track, k7.bonusID, "a335ee")
    local worn = {}
    for _, inv in ipairs({1, 3, 5, 6, 7, 8, 9, 10, 15}) do
        local l = GetInventoryItemLink("player", inv)
        local id = l and C_Item.GetItemInfoInstant(l)
        if id and not pool[id] then
            worn[#worn + 1] = id
        end
    end
    if #worn < 3 then
        return
    end
    for i = #worn, 2, -1 do
        local j = math.random(i)
        worn[i], worn[j] = worn[j], worn[i]
    end
    for i = 1, 3 do
        out[3 + i] = item(worn[i], "Tier 8", "Hero 1/6", 12841, "a335ee")
    end
    for _, it in ipairs(out) do
        C_Item.RequestLoadItemDataByID(it.link)
    end
    return out
end

local infoFrame = CreateFrame("Frame")
infoFrame:SetScript("OnEvent", function()
    WV.Update()
end)

local function SampleModel()
    local locked = LOCKED or "Locked"
    local function open(big, small, track, color)
        return {state = "open", big = tostring(big), small = LocalLevel(small), canPick = true, track = LocalTrack(track), trackColor = color}
    end
    local function lock(small, need)
        return {state = "locked", big = locked, small = small, need = need}
    end
    local ci = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(VCA.VOIDCORE_CURRENCY_ID)
    local model = {
        rows = {
            {name = RAIDS or "Raids", sub = L["VAULT_SUB_RAID"], progress = 0, cap = 6, slots = {lock("0/2"), lock("0/4"), lock("0/6")}},
            {name = DUNGEONS or "Dungeons", sub = L["VAULT_SUB_DUNGEONS"], progress = 11, cap = 8, slots = {open(318, "Mythic 10", "Hero 2/6", "a335ee"), open(315, "Mythic 7", "Champion 4/6", "0070dd"), lock("7/8", 1)}},
            {name = WORLD or "World", sub = L["VAULT_SUB_WORLD"], progress = 5, cap = 8, slots = {open(305, "Tier 8", "Veteran 6/6", "1eff00"), open(305, "Tier 8", "Champion 1/6", "0070dd"), open(305, "Tier 8", "Myth 1/6", "ff8000")}}
        },
        vouchers = {{
            name = ci and ci.name or "",
            currencyID = VCA.VOIDCORE_CURRENCY_ID,
            icon = ci and ci.iconFileID,
            quantity = 1,
            state = "open"
        }},
        canClaim = not SAMPLE_PENDING,
        readOnly = SAMPLE_PENDING and true or false,
        hasAvailable = SAMPLE_PENDING and true or false,
        old = SAMPLE_OLD and true or false,
        sample = true
    }
    if SAMPLE_ITEMS then
        local r, d, w = model.rows[1], model.rows[2], model.rows[3]
        r.progress = 2
        r.slots = {open(0, "Heroic"), lock("2/4", 2), lock("2/6", 4)}
        local bestDelta, bestSlot = 0, nil
        local targets = {r.slots[1], d.slots[1], d.slots[2], w.slots[1], w.slots[2], w.slots[3]}
        for i, sl in ipairs(targets) do
            local it = SAMPLE_ITEMS[i]
            sl.link, sl.small = it.link, it.small
            sl.ilvl = C_Item.GetDetailedItemLevelInfo(it.link)
            sl.big = tostring(sl.ilvl or "?")
            sl.track, sl.trackColor = it.track, it.trackColor
            sl.tier = (select(16, C_Item.GetItemInfo(it.link)) or 0) > 0
            local ok, delta = pcall(UpgradeDelta, sl.link, sl.ilvl)
            sl.delta = ok and delta or nil
            if sl.delta and sl.delta > bestDelta then
                bestDelta, bestSlot = sl.delta, sl
            end
        end
        if bestSlot then
            bestSlot.best = true
        end
        -- the preview always shows the tier-set tag on one random piece, to see how it looks
        local anyTier = false
        for _, sl in ipairs(targets) do
            anyTier = anyTier or sl.tier
        end
        if not anyTier then
            targets[math.random(#targets)].tier = true
        end
        for _, row in ipairs(model.rows) do
            for _, sl in ipairs(row.slots) do
                if sl.state == "locked" then
                    sl.big = L["VAULT_NO_ITEM"]
                end
            end
        end
    end
    for i, row in ipairs(model.rows) do
        for j, s in ipairs(row.slots) do
            s.key = i .. ":" .. j
            s.selected = SAMPLE_SELECTED == s.key
        end
    end
    model.vouchers[1].key = "v"
    model.vouchers[1].selected = SAMPLE_SELECTED == "v"
    return model
end

-- ── Window ───────────────────────────────────────────────────────────────────

local win, blocker, rowsUI, voucherUI, built
local current -- model being shown

local function Backdrop(f, bg, border)
    f:SetBackdrop(FLAT)
    f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    f:SetBackdropBorderColor(border[1], border[2], border[3], 1)
end

-- Every claimed reward is kept (piece or currency) for the history list of the settings.
local function RecordClaim()
    local e
    for _, row in ipairs(rowsUI or {}) do
        for _, slot in ipairs(row.slots) do
            local d = slot.data
            if d and d.selected and d.link then
                e = {kind = "item", link = d.link, ilvl = d.ilvl, track = d.track, trackColor = d.trackColor}
            end
        end
    end
    if not e then
        for _, v in ipairs(voucherUI or {}) do
            local d = v.data
            if d and d.selected then
                e = {kind = "currency", currencyID = d.currencyID, itemID = d.itemID, quantity = d.quantity, name = d.name, icon = d.icon}
            end
        end
    end
    if not e then
        return
    end
    e.t = time()
    e.season = WV.SEASON
    e.char = UnitName("player")
    e.guid = UnitGUID("player")
    e.class = select(2, UnitClass("player"))
    local list = GDB().vaultHistory
    if not list then
        list = {}
        GDB().vaultHistory = list
    end
    table.insert(list, 1, e)
    while #list > 80 do
        table.remove(list)
    end
end
if C_WeeklyRewards and C_WeeklyRewards.ClaimReward then
    hooksecurefunc(C_WeeklyRewards, "ClaimReward", function()
        pcall(RecordClaim)
    end)
end

local function CreateGlow(parent)
    local g = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    g:SetPoint("TOPLEFT", parent, "TOPLEFT", -4, 4)
    g:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 4, -4)
    g:SetFrameLevel(math.max(0, parent:GetFrameLevel() - 1))
    g:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 3})
    g:Hide()
    return g
end

-- The tooltip of Blizzard's own frame, drawn next to ours: its frame is moved onto ours while it shows.
local function ShowGameTooltip(slot)
    local f = slot.data and slot.data.frame
    if not f then
        if slot.data and slot.data.name then
            GameTooltip:SetOwner(slot, "ANCHOR_RIGHT")
            GameTooltip:SetText(slot.data.name)
            GameTooltip:Show()
        end
        return
    end
    local handler = f:GetScript("OnEnter")
    if not handler then
        return
    end
    slot.movedFrame = f
    slot.movedPoints = {}
    for i = 1, f:GetNumPoints() do
        slot.movedPoints[i] = {f:GetPoint(i)}
    end
    f:ClearAllPoints()
    f:SetPoint("CENTER", slot, "CENTER")
    pcall(handler, f)
end

local function HideGameTooltip(slot)
    local f = slot.movedFrame
    if f then
        local leave = f:GetScript("OnLeave")
        if leave then
            pcall(leave, f)
        end
        f:ClearAllPoints()
        for _, p in ipairs(slot.movedPoints) do
            f:SetPoint(p[1], p[2], p[3], p[4], p[5])
        end
        slot.movedFrame = nil
    end
    GameTooltip:Hide()
end

-- Hovering an icon shows the real item (or currency) tooltip, with the comparison with the
-- equipped piece when the game would show it.
local hoveredIcon
local function ShowIconTooltip(owner, data)
    hoveredIcon = {owner, data}
    HideGameTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local ok
    if data.link then
        ok = GameTooltip:SetHyperlink(data.link)
    elseif data.currencyID then
        ok = GameTooltip:SetCurrencyByID(data.currencyID)
    elseif data.itemID then
        ok = GameTooltip:SetItemByID(data.itemID)
    end
    if ok == false then
        GameTooltip:Hide()
        return
    end
    VCA.FixPrimaryStatColors(GameTooltip)
    GameTooltip:Show()
    if (data.link or data.itemID) and GameTooltip_ShowCompareItem
        and (IsModifiedClick("COMPAREITEMS") or (C_CVar and C_CVar.GetCVarBool("alwaysCompareItems"))) then
        pcall(GameTooltip_ShowCompareItem, GameTooltip)
    end
end

-- Holding or releasing Shift while over an icon turns the comparison on or off.
local modWatcher = CreateFrame("Frame")
modWatcher:RegisterEvent("MODIFIER_STATE_CHANGED")
modWatcher:SetScript("OnEvent", function()
    if hoveredIcon and hoveredIcon[1]:IsMouseOver() then
        ShowIconTooltip(hoveredIcon[1], hoveredIcon[2])
    end
end)

local function HideIconTooltip(owner)
    hoveredIcon = nil
    GameTooltip:Hide()
    if ShoppingTooltip1 then
        ShoppingTooltip1:Hide()
        ShoppingTooltip2:Hide()
    end
end

local function NewIcon(slot, size)
    local btn = CreateFrame("Button", nil, slot)
    btn:SetSize(size, size)
    btn.tex = btn:CreateTexture(nil, "ARTWORK")
    btn.tex:SetAllPoints(btn)
    btn.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.border = btn:CreateTexture(nil, "OVERLAY")
    btn.border:SetPoint("TOPLEFT", btn, "TOPLEFT", -2, 2)
    btn.border:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, -2)
    btn.border:SetColorTexture(1, 1, 1, 0.12)
    btn.border:SetDrawLayer("BACKGROUND")
    btn:SetScript("OnClick", function()
        local d = slot.data
        local link = d and (d.link or (d.itemID and select(2, C_Item.GetItemInfo(d.itemID))))
        if d and d.currencyID and C_CurrencyInfo.GetCurrencyLink then
            link = C_CurrencyInfo.GetCurrencyLink(d.currencyID, d.quantity or 1)
        end
        if link and not link:find("|H", 1, true) and not (d and d.currencyID) then
            link = select(2, C_Item.GetItemInfo(link)) or link
        end
        if link and IsModifiedClick("CHATLINK") then
            ChatEdit_InsertLink(link)
        elseif link and d.link and IsModifiedClick("DRESSUP") and (DressUpLink or DressUpItemLink) then
            (DressUpLink or DressUpItemLink)(link)
        else
            slot:GetScript("OnClick")(slot)
        end
    end)
    btn:SetScript("OnEnter", function()
        slot.hover = true
        WV.PaintSlot(slot)
        if slot.data then
            ShowIconTooltip(btn, slot.data)
        end
    end)
    btn:SetScript("OnLeave", function()
        slot.hover = false
        WV.PaintSlot(slot)
        HideIconTooltip(btn)
    end)
    return btn
end

function WV.PaintIcon(slot, texture, shown)
    if slot.iconBtn then
        slot.iconBtn.tex:SetTexture(texture)
        slot.iconBtn:SetShown(shown and texture ~= nil)
    end
end

local function Choose(slot)
    local d = slot.data
    if not d or d.state ~= "open" then
        return
    end
    if current and current.sample then
        local key = d.key or (slot.kind == "voucher" and "v" or nil)
        if SAMPLE_SELECTED == key then
            SAMPLE_SELECTED = nil
        else
            SAMPLE_SELECTED = key
        end
        WV.Update()
        return
    end
    -- while the confirmation is open the choice cannot be changed
    if _G.VCAVaultConfirm and _G.VCAVaultConfirm:IsShown() then
        return
    end
    local W = BlizzardFrame()
    if W and d.frame then
        W:SelectActivity(d.frame)
    end
end

local function NewSlot(parent, kind)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b.kind = kind
    b.glow = CreateGlow(b)
    b.small = b:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
    b.big = b:CreateFontString(nil, "OVERLAY", "VCAFontNormalLarge")
    b.track = b:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
    b.track:SetTextScale(1)
    b.delta = b:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
    b.delta:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 5, 10)
    b.delta:SetJustifyH("LEFT")
    -- like the original vault: a green tick left of the level text and a green line at the bottom of an unlocked slot
    b.done = b:CreateTexture(nil, "OVERLAY")
    b.done:SetSize(16, 16)
    b.done:SetAtlas("activities-icon-checkmark")
    b.done:Hide()
    b.doneLine = b:CreateTexture(nil, "OVERLAY")
    b.doneLine:SetHeight(3)
    b.doneLine:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 1, 1)
    b.doneLine:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    b.doneLine:SetColorTexture(0.31, 0.88, 0.42, 1)
    b.doneLine:Hide()
    b.diff = b:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
    b.name = b:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(true)
    b.name:SetMaxLines(2)
    -- the chosen slot: gold corner brackets and a gold border (the green tick already means "unlocked")
    b.corners = {}
    local cf = CreateFrame("Frame", nil, b)
    cf:SetAllPoints(b)
    local pop = cf:CreateAnimationGroup()
    local fade = pop:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(0.3)
    local grow = pop:CreateAnimation("Scale")
    grow:SetScaleFrom(1.5, 1.5)
    grow:SetScaleTo(1, 1)
    grow:SetOrigin("CENTER", 0, 0)
    grow:SetDuration(0.4)
    grow:SetSmoothing("OUT")
    b.cornerPop = pop
    -- a light that runs round the border while the slot is chosen
    local runner = CreateFrame("Frame", nil, cf)
    runner:SetAllPoints(cf)
    local pool = {}
    for n = 1, 16 do
        local t = runner:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetColorTexture(1, 0.95, 0.7, 1)
        t:Hide()
        pool[n] = t
    end
    local LEN, TAIL, PERIOD = 90, 0.55, 1.8
    local function Segment(n, edge, from, to, alpha)
        local t = pool[n]
        local a, c = math.max(from, edge.s), math.min(to, edge.s + edge.len)
        if c <= a then
            t:Hide()
            return
        end
        local u0, u1 = a - edge.s, c - edge.s
        t:ClearAllPoints()
        t:SetAlpha(alpha)
        if edge.side == 1 then
            t:SetPoint("TOPLEFT", runner, "TOPLEFT", u0, 0)
            t:SetSize(u1 - u0, 2)
        elseif edge.side == 2 then
            t:SetPoint("TOPRIGHT", runner, "TOPRIGHT", 0, -u0)
            t:SetSize(2, u1 - u0)
        elseif edge.side == 3 then
            t:SetPoint("BOTTOMRIGHT", runner, "BOTTOMRIGHT", -u0, 0)
            t:SetSize(u1 - u0, 2)
        else
            t:SetPoint("BOTTOMLEFT", runner, "BOTTOMLEFT", 0, u0)
            t:SetSize(2, u1 - u0)
        end
        t:Show()
    end
    local phase = 0
    runner:SetScript("OnUpdate", function(_, elapsed)
        local w, h = b:GetWidth(), b:GetHeight()
        local P = 2 * (w + h)
        phase = (phase + elapsed / PERIOD) % 1
        local head = phase * P
        local edges = {
            {side = 1, s = 0, len = w}, {side = 2, s = w, len = h},
            {side = 3, s = w + h, len = w}, {side = 4, s = 2 * w + h, len = h},
        }
        local n = 0
        for _, shift in ipairs({0, -P}) do
            for _, e in ipairs(edges) do
                Segment(n + 1, e, head - LEN + shift, head - LEN * TAIL + shift, 0.45)
                Segment(n + 2, e, head - LEN * TAIL + shift, head + shift, 1)
                n = n + 2
            end
        end
    end)
    runner:Hide()
    b.runner = runner
    for _, c in ipairs({{"TOPLEFT", 1, -1}, {"TOPRIGHT", -1, -1}, {"BOTTOMLEFT", 1, 1}, {"BOTTOMRIGHT", -1, 1}}) do
        for axis = 1, 2 do
            local t = cf:CreateTexture(nil, "OVERLAY", nil, 7)
            t:SetColorTexture(1, 0.82, 0.29, 1)
            if axis == 1 then
                t:SetSize(16, 3)
            else
                t:SetSize(3, 16)
            end
            t:SetPoint(c[1], cf, c[1], c[2] * -2, c[3] * -2)
            t:Hide()
            b.corners[#b.corners + 1] = t
        end
    end
    b:SetScript("OnClick", Choose)
    b:SetScript("OnEnter", function(self)
        self.hover = true
        WV.PaintSlot(self)
        ShowGameTooltip(self)
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        WV.PaintSlot(self)
        HideGameTooltip(self)
    end)
    return b
end

-- An opened piece reads like in the original vault: icon on the left, then requirement
-- label, item name in its quality color, item level and upgrade track in a column.
function WV.LayoutSlot(b, withItem)
    b.small:ClearAllPoints()
    b.big:ClearAllPoints()
    b.track:ClearAllPoints()
    b.name:SetShown(withItem)
    b.small:SetWidth(b:GetWidth() - 16)
    b.small:SetMaxLines(1)
    b.track:SetWidth(b:GetWidth() - 24)
    b.track:SetWordWrap(not withItem)
    b.track:SetMaxLines(withItem and 1 or 3)
    if withItem then
        b.small:SetPoint("TOP", b, "TOP", 0, -6)
        b.small:SetJustifyH("CENTER")
        b.iconBtn:ClearAllPoints()
        b.iconBtn:SetSize(40, 40)
        b.iconBtn:SetPoint("TOP", b, "TOP", 0, -56)
        b.name:ClearAllPoints()
        b.name:SetTextScale(0.9)
        b.name:SetPoint("BOTTOM", b.iconBtn, "TOP", 0, 7)
        b.name:SetWidth(b:GetWidth() - 24)
        b.name:SetJustifyH("CENTER")
        b.track:SetPoint("BOTTOM", b, "BOTTOM", 0, 11)
        b.track:SetJustifyH("CENTER")
    else
        b.small:SetPoint("TOP", b, "TOP", 0, -14)
        b.small:SetJustifyH("CENTER")
        b.big:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.track:SetPoint("BOTTOM", b, "BOTTOM", 0, 14)
        b.track:SetJustifyH("CENTER")
    end
    b.big:SetShown(not withItem)
end

local wasSelected = {}

-- a small gold-rimmed star on the corner of the item icon marks a tier set piece
local function TierBadge(icon)
    local f = CreateFrame("Frame", nil, icon, "BackdropTemplate")
    f:SetSize(18, 18)
    f:SetFrameLevel(icon:GetFrameLevel() + 4)
    f:SetPoint("CENTER", icon, "BOTTOMLEFT", 1, 1)
    f:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    f:SetBackdropColor(0.12, 0.09, 0.02, 0.96)
    f:SetBackdropBorderColor(1, 0.82, 0.29, 1)
    local star = f:CreateTexture(nil, "OVERLAY")
    star:SetSize(13, 13)
    star:SetPoint("CENTER")
    star:SetAtlas("auctionhouse-icon-favorite")
    f:EnableMouse(true)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["VAULT_TIER_BADGE"], 1, 0.82, 0.29)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    f:Hide()
    return f
end

function WV.PaintSlot(b)
    local d, p = b.data, Palette()
    if not d then
        return
    end
    local open = d.state == "open"
    local tcol = d.trackColor and WV.Recolor(d.trackColor)
    local bg = open and p.soft or BASE
    local border = open and p.line or {0.14, 0.14, 0.17}
    if d.selected then
        border = {0.62, 0.5, 0.18}
    elseif b.hover then
        border = p.accent
    end
    Backdrop(b, bg, border)
    b.glow:SetBackdropBorderColor(p.accent[1], p.accent[2], p.accent[3], 0.3)
    b.glow:SetShown(b.hover and not d.selected)
    if b.tierBadge then
        b.tierBadge:SetShown(open and d.tier and true or false)
    end
    -- "only upgrades": a piece that is not better than the one you wear fades
    b:SetAlpha(Opt("vaultOnlyUp", false) and open and d.link and d.delta and d.delta <= 0 and 0.4 or 1)
    b.done:SetShown(open and b.kind == "slot")
    b.doneLine:SetShown(open and b.kind == "slot")
    local sel = d.selected and true or false
    for _, t in ipairs(b.corners) do
        t:SetShown(sel)
    end
    if sel and not wasSelected[b] then
        b.cornerPop:Stop()
        b.cornerPop:Play()
    end
    b.runner:SetShown(sel)
    wasSelected[b] = sel
    if b.kind == "slot" then
        b.small:SetText((open and Hex(p.dim) or "|cff9a9aa6") .. (d.small or "") .. "|r")
        b.big:SetText((open and (tcol and ("|cff" .. tcol) or Hex(p.text)) or "|cff7d7d89") .. (d.big or "") .. ((open and d.track and d.track:match("%d+/%d+")) and (" (" .. d.track:match("%d+/%d+") .. ")") or "") .. "|r")
        b.track:SetText(open and d.track and ("|cff" .. (tcol or "ffffff") .. d.track .. "|r") or (not open and d.req and ("|cff8d8d98" .. d.req .. "|r")) or "")
        b.delta:SetText("")
        local icon = (open and d.link and select(5, C_Item.GetItemInfoInstant(d.link))) or nil
        WV.PaintIcon(b, icon, icon ~= nil)
        WV.LayoutSlot(b, icon ~= nil)
        -- before the vault opens: "289 (Heroic)" on one line, like the original
        b.diff:ClearAllPoints()
        if open and not icon and d.small and d.small ~= "" then
            b.small:SetText("")
            b.diff:SetText(Hex(p.dim) .. "- " .. d.small .. "|r")
            b.diff:SetPoint("LEFT", b.big, "RIGHT", 6, -2)
            b.big:ClearAllPoints()
            b.big:SetPoint("CENTER", b, "CENTER", -(b.diff:GetStringWidth() + 6) / 2, 0)
        else
            b.diff:SetText("")
        end
        if icon then
            local name, _, quality = C_Item.GetItemInfo(d.link)
            local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            if not name and C_Item.RequestLoadItemDataByID then
                C_Item.RequestLoadItemDataByID(d.link)
            end
            b.name:SetText((qc and qc.hex or "|cffffffff") .. (name or "…") .. "|r" .. VCA.SlotSuffix(d.link))
            b.big:SetText("")
            b.track:SetText(Hex(p.dim) .. "ilvl:|r " .. (tcol and ("|cff" .. tcol) or Hex(p.text)) .. (d.big or "") .. "|r" .. (d.track and ("   |cff" .. (tcol or "ffffff") .. d.track .. "|r") or ""))
            local c = qc or {r = 1, g = 1, b = 1}
            b.iconBtn.border:SetColorTexture(c.r, c.g, c.b, 0.9)
            if d.delta then
                local txt = d.delta > 0 and ("|cff4fe06a+" .. d.delta .. " ilvl|r") or d.delta < 0 and ("|cffe05a4f" .. d.delta .. " ilvl|r") or "|cff8d8d98=|r"
                if d.best then
                    txt = txt .. "  |cffffd24a" .. L["VAULT_BEST"] .. "|r"
                end
                b.delta:SetText(txt)
            end
        end
    end
    -- the tick sits left of the level text ("Tier 8", "Mythic +7-9"), or left of the number before the claim
    if b.kind == "slot" and open then
        b.done:ClearAllPoints()
        if b.name:IsShown() then
            b.done:SetPoint("RIGHT", b.small, "CENTER", -(b.small:GetStringWidth() / 2) - 4, 0)
        else
            b.done:SetPoint("RIGHT", b.big, "LEFT", -8, 0)
        end
    end
end

local function PlaceSlot(b, x, y, w, h)
    b:ClearAllPoints()
    b:SetSize(w, h)
    b:SetPoint("TOPLEFT", win, "TOPLEFT", x, y)
end

local function EnsureRows(n)
    for i = #rowsUI + 1, n do
        local r = {slots = {}}
        r.label = win:CreateFontString(nil, "OVERLAY", "VCAFontNormal")
        r.label:SetJustifyH("LEFT")
        r.label:SetTextScale(1.15)
        r.sub = win:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
        r.sub:SetJustifyH("LEFT")
        r.sub:SetTextScale(1)
        r.label:SetMaxLines(1)
        r.next = win:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
        r.next:SetJustifyH("LEFT")
        r.next:SetWordWrap(true)
        r.barBg = win:CreateTexture(nil, "ARTWORK")
        r.barBg:SetColorTexture(0.12, 0.12, 0.14, 1)
        r.barBg:SetHeight(4)
        r.bar = win:CreateTexture(nil, "OVERLAY")
        r.bar:SetHeight(4)
        for j = 1, 3 do
            local s = NewSlot(win, "slot")
            s.small:SetPoint("TOP", s, "TOP", 0, -14)
            s.small:SetTextScale(1)
            s.big:SetPoint("CENTER", s, "CENTER", 0, 0)
            s.track:SetPoint("BOTTOM", s, "BOTTOM", 0, 14)
            s.big:SetTextScale(1.25)
            s.iconBtn = NewIcon(s, 44)
            s.iconBtn:SetPoint("LEFT", s, "LEFT", 18, 0)
            s.tierBadge = TierBadge(s.iconBtn)
            r.slots[j] = s
        end
        rowsUI[i] = r
    end
end

local function EnsureVouchers(n)
    for i = #voucherUI + 1, n do
        local v = NewSlot(win, "voucher")
        v.iconBtn = NewIcon(v, 42)
        v.iconBtn:SetPoint("LEFT", v, "LEFT", 14, 0)
        v.icon = v.iconBtn.tex
        v.name = v:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
        v.name:SetPoint("LEFT", v.icon, "RIGHT", 12, 0)
        v.name:SetJustifyH("LEFT")
        v.name:SetMaxLines(1)
        v.name:SetTextScale(1.1)
        v.count = v:CreateFontString(nil, "OVERLAY", "VCAFontNormalLarge")
        v.count:SetPoint("RIGHT", v, "RIGHT", -20, 0)
        v.count:SetTextScale(1.2)
        voucherUI[i] = v
    end
end

local function PaintVoucher(v)
    WV.PaintSlot(v)
    local d, p = v.data, Palette()
    local open = d.state == "open"
    v.icon:SetTexture(d.icon or 134400)
    v.icon:SetDesaturated(not open)
    v.name:SetText((open and "|cffffffff" or "|cff9a9aa6") .. d.name .. "|r")
    v.count:SetText((open and Hex(p.text) or "|cff7d7d89") .. "x" .. d.quantity .. "|r")
end

local function ClaimText(model)
    local text = WEEKLY_REWARDS_SELECT_REWARD or "Select"
    for _, r in ipairs(model.rows) do
        for _, sl in ipairs(r.slots) do
            if sl.selected and sl.link then
                local name = C_Item.GetItemInfo(sl.link)
                local icon = select(5, C_Item.GetItemInfoInstant(sl.link))
                local col = sl.trackColor and WV.Recolor(sl.trackColor) or "ffd24a"
                return "|cffcfe3f5" .. text .. "|r\n|T" .. (icon or 134400) .. ":16|t |cffffffff" .. (name or "") .. "|r" .. VCA.SlotSuffix(sl.link)
                    .. (sl.ilvl and (" |cff" .. col .. "(" .. sl.ilvl .. ")|r") or "")
            end
        end
    end
    for _, v in ipairs(model.vouchers) do
        if v.selected then
            return "|cffcfe3f5" .. text .. "|r\n|T" .. (v.icon or 134400) .. ":16|t |cffffffffx" .. v.quantity .. "|r"
        end
    end
    return text
end

local function DoUpdate()
    if not built or not win:IsShown() or not current then
        return
    end
    local model = current.sample and SampleModel() or GameModel()
    model.sample = current.sample
    current = model
    local p = Palette()
    local a = p.accent

    Backdrop(win, {0.055, 0.055, 0.065, 0.98}, {0.15, 0.15, 0.17})
    win.title:SetText("|cffffffff" .. L["VAULT_TITLE"] .. "|r")
    WV.UpdateCharacter()
    win.iconGlow:SetVertexColor(a[1], a[2], a[3], 0.55)
    win.headLine:SetColorTexture(0.11, 0.11, 0.13, 1)

    EnsureRows(#model.rows)
    local W = BlizzardFrame()
    local H = (not model.sample and W and W:GetHeight()) or 737
    local nRows = math.max(#model.rows, 1)
    local hasVouchers = #model.vouchers > 0
    local showButton = model.sample or (model.canClaim and not model.readOnly)
    local footerH = (showButton and 38 or 22) + 22
    local vcBlock = hasVouchers and (20 + 64 + 12) or 0
    local noteH = model.old and 26 or 0
    local avail = H - 96 - footerH - vcBlock - 10 - noteH
    local ROW_H = math.min(150, avail / nRows)
    local SLOT_H = ROW_H - 16
    local slotW = (WIDTH - 24 - LABEL_W - 24 - 24) / 3
    win.oldNote:SetShown(model.old and true or false)
    local y = -96 - noteH - math.floor(math.max(0, avail - nRows * ROW_H) / 2)
    for i, ui in ipairs(rowsUI) do
        local row = model.rows[i]
        ui.label:SetShown(row ~= nil)
        ui.sub:SetShown(row ~= nil)
        ui.barBg:SetShown(row ~= nil)
        ui.next:SetShown(row ~= nil)
        ui.bar:SetShown(row ~= nil)
        for _, s in ipairs(ui.slots) do
            s:SetShown(row ~= nil)
        end
        if row then
            ui.label:SetWidth(LABEL_W - 16)
            ui.next:ClearAllPoints()
            ui.next:SetPoint("TOPLEFT", ui.barBg, "BOTTOMLEFT", 0, -5)
            ui.next:SetWidth(LABEL_W - 16)
            local hint = ""
            for j, sl in ipairs(row.slots) do
                if sl.state == "locked" and sl.need and sl.need > 0 and not model.canClaim then
                    hint = Hex(a) .. string.format(L["VAULT_NEXT"], sl.need, j) .. "|r"
                    break
                end
            end
            if hint ~= "" and row.kind then
                local best = BestHint(row.kind)
                if best then
                    hint = hint .. "\n|cff8d8d98" .. best .. "|r"
                end
            end
            ui.next:SetText(hint)
            ui.label:ClearAllPoints()
            ui.label:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 20, y - SLOT_H / 2 + 2)
            ui.label:SetText("|cffffffff" .. row.name .. "|r")
            ui.sub:ClearAllPoints()
            ui.sub:SetPoint("TOPLEFT", win, "TOPLEFT", 20, y - SLOT_H / 2 - 2)
            ui.sub:SetWidth(LABEL_W - 16)
            local done = row.cap > 0 and row.progress >= row.cap
            local count = string.format("%d/%d", row.progress, row.cap)
            ui.sub:SetText((done and "|cff4fe06a" or Hex(p.text)) .. count .. "|r |cff8d8d98" .. (row.sub or "") .. "|r")
            ui.barBg:ClearAllPoints()
            ui.barBg:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", 0, -6)
            ui.barBg:SetWidth(LABEL_W - 16)
            ui.bar:ClearAllPoints()
            ui.bar:SetPoint("TOPLEFT", ui.barBg, "TOPLEFT", 0, 0)
            local frac = row.cap > 0 and math.min(1, row.progress / row.cap) or 0
            ui.bar:SetWidth(math.max(0.001, (LABEL_W - 16) * frac))
            local bc = done and {0.31, 0.88, 0.42} or a
            ui.bar:SetColorTexture(bc[1], bc[2], bc[3], 1)
            ui.bar:SetShown(frac > 0)
            for j, s in ipairs(ui.slots) do
                s.data = row.slots[j]
                PlaceSlot(s, 24 + LABEL_W + (j - 1) * (slotW + 12), y, slotW, SLOT_H)
                WV.PaintSlot(s)
            end
            y = y - ROW_H
        end
    end

    EnsureVouchers(#model.vouchers)
    win.orLine:SetShown(hasVouchers)
    win.orText:SetShown(hasVouchers)
    if hasVouchers then
        win.orText:SetText("|cff6d6d78" .. (WEEKLY_REWARDS_OR or "or") .. "|r")
        win.orText:ClearAllPoints()
        win.orText:SetPoint("CENTER", win, "TOP", 0, y - 4)
        win.orLine:ClearAllPoints()
        win.orLine:SetPoint("LEFT", win, "TOPLEFT", 20, y - 4)
        win.orLine:SetPoint("RIGHT", win, "TOPRIGHT", -20, y - 4)
        win.orLine:SetHeight(1)
        win.orLine:SetColorTexture(0.11, 0.11, 0.13, 1)
        y = y - 20
    end
    local n = #model.vouchers
    local vw = (WIDTH - 48 - (n - 1) * 12) / math.max(n, 1)
    for i, v in ipairs(voucherUI) do
        local d = model.vouchers[i]
        v:SetShown(d ~= nil)
        if d then
            v.data = d
            PlaceSlot(v, 24 + (i - 1) * (vw + 12), y, vw, 64)
            v.name:SetWidth(vw - 150)
            PaintVoucher(v)
        end
    end
    if hasVouchers then
        y = y - 64 - 12
    end

    -- Footer: the claim button, or a hint when the vault cannot be claimed from here
    local btn = win.claim
    local pending = model.hasAvailable and model.readOnly
    win.dim:SetShown(pending and true or false)
    if pending then
        win.pending.title:SetText(a and (Hex(p.text) .. L["VAULT_PENDING_TITLE"] .. "|r") or "")
        win.pending.text:SetText("|cffd8d8e0" .. L["VAULT_PENDING_TEXT"] .. "|r")
        Backdrop(win.pending, {0.06, 0.06, 0.075, 0.99}, a)
        win.pending.glow:SetBackdropBorderColor(a[1], a[2], a[3], 0.35)
        win.pending.glow:Show()
        win.pending:SetHeight(win.pending.text:GetStringHeight() + win.pending.title:GetStringHeight() + 58 + 16 + 10 + 8 + 22)
    end
    btn:SetShown(showButton and true or false)
    win.hint:SetShown(not showButton and not pending)
    if showButton then
        local picked = false
        for _, r in ipairs(model.rows) do
            for _, s in ipairs(r.slots) do
                picked = picked or s.selected
            end
        end
        for _, v in ipairs(model.vouchers) do
            picked = picked or v.selected
        end
        btn:SetText(ClaimText(model))
        -- the button grows with its text (a long item name must not run out of it)
        -- measured on an unconstrained string: the button's own text wraps at its current width, so it grew one click at a time
        win.measure = win.measure or win:CreateFontString(nil, "OVERLAY", "VCAFontNormal")
        win.measure:Hide()
        win.measure:SetWordWrap(false)
        win.measure:SetWidth(0)
        local widest = 0
        for line in (btn:GetText() or ""):gmatch("[^\n]+") do
            win.measure:SetText(line)
            widest = math.max(widest, win.measure:GetStringWidth())
        end
        btn:SetWidth(math.min(WIDTH - 80, math.max(220, widest + 56)))
        btn:SetEnabled(picked)
        win.ring:SetShown(not picked)
        if not win.chimed then
            win.chimed = true
            if Opt("vaultSound", true) ~= false then
                PlaySoundFile("Interface\\AddOns\\VoidcoreAdvisorReborn\\Media\\pending_chime.ogg", "Master")
            end
        end
        btn:SetSkinColor(a[1] * 0.62, a[2] * 0.62, a[3] * 0.62, 1)
        btn:SetPoint("TOP", win, "TOP", 0, y - 4)
        y = y - 4 - 46
    else
        win.ring:Hide()
        win.hint:ClearAllPoints()
        win.hint:SetPoint("TOP", win, "TOP", 0, y - 6)
        local msg
        if model.hasAvailable and model.readOnly then
            msg = WEEKLY_REWARDS_RETURN_TO_CLAIM
        end
        win.hint:SetText("|cff8d8d98" .. (msg or "") .. "|r")
        y = y - 26
    end
    win:SetSize(WIDTH, H)
    local fit = math.min(UIParent:GetWidth() / (WIDTH + 2 * FRAME_OUT + 20), UIParent:GetHeight() / (H + 2 * FRAME_OUT + 20))
    win:SetScale(math.min(WV.GetScale() / 100, fit))
    WV.SyncBlizzard()
end

-- The vault icon (the chest of the settings tab), shared by the window, the notice and the tab.
function WV.CreateEmblem(parent, size)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(size, size)
    local tex = box:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(box)
    tex:SetTexture("Interface\\Icons\\INV_Misc_Treasurechest04b")
    tex:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    return box
end

-- Top right of the window: who is looking at the vault.
function WV.UpdateCharacter()
    local _, classFile = UnitClass("player")
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    local hex = color and color.colorStr or "ffffffff"
    local ilvl = GetAverageItemLevel and select(2, GetAverageItemLevel())
    local curName, curIcon
    local index = GetSpecialization and GetSpecialization()
    if index then
        local _, n, _, i = GetSpecializationInfo(index)
        curName, curIcon = n, i
    end
    -- the loot specialization decides what the vault gives you ("current" is 0)
    local lootName, lootIcon
    local lootSpec = GetLootSpecialization and GetLootSpecialization() or 0
    if lootSpec > 0 and GetSpecializationInfoByID then
        local _, n, _, i = GetSpecializationInfoByID(lootSpec)
        lootName, lootIcon = n, i
    end
    if not lootName then
        lootName, lootIcon = curName, curIcon
    end
    local function Line(label, name, icon)
        return "|cff8d8d98" .. label .. ":|r |T" .. (icon or 134400) .. ":18:18:0:0:64:64:5:59:5:59|t |c" .. hex .. (name or "") .. "|r"
    end
    win.specCur:SetText(Line(L["VAULT_SPEC_CURRENT"], curName, curIcon))
    win.specLoot:SetText(Line(L["VAULT_SPEC_LOOT"], lootName, lootIcon))
    local text = ""
    if type(ilvl) == "number" then
        text = "|cff8d8d98ilvl|r |cff" .. GearTrackColor() .. math.floor(ilvl + 0.5) .. "|r"
    end
    win.charName:SetText(text)
    -- long names (Mistweaver's "Master of Harmony" style, or long translations) shrink the
    -- two lines together so they never run into the title on the left
    win.specCur:SetTextScale(1)
    win.specLoot:SetTextScale(1)
    local need = math.max(win.specCur:GetStringWidth(), win.specLoot:GetStringWidth())
    local avail = WIDTH - 56 - win.charName:GetStringWidth() * 1.1 - 28 - 330
    local k = (need > avail and need > 0) and math.max(0.6, avail / need) or 1
    win.specCur:SetTextScale(k)
    win.specLoot:SetTextScale(k)
end

local function Build()
    if built then
        return
    end
    built = true
    rowsUI, voucherUI = {}, {}
    win = CreateFrame("Frame", "VCAWeeklyVault", UIParent, "BackdropTemplate")
    win:SetFrameStrata("HIGH")
    win:SetFrameLevel(50)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then
            self:StartMoving()
        end
    end)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GDB().vaultPos = {point, relPoint, x, y}
        WV.SyncBlizzard()
    end)
    tinsert(UISpecialFrames, "VCAWeeklyVault")
    win:Hide()

    -- The emblem of the original vault frame: only its central octagon (a gold door with a
    -- keyhole), without the side wings, over a soft glow in the color of the window.
    win.iconGlow = win:CreateTexture(nil, "BACKGROUND")
    win.iconGlow:SetSize(64, 64)
    win.iconGlow:SetTexture("Interface\\GLUES\\Models\\UI_Draenei\\GenericGlow64")
    win.iconGlow:SetBlendMode("ADD")
    win.icon = WV.CreateEmblem(win, 48)
    win.icon:SetPoint("LEFT", win, "TOPLEFT", 28, -39)
    win.iconGlow:SetPoint("CENTER", win.icon, "CENTER", 0, 0)
    win.title = win:CreateFontString(nil, "OVERLAY", "VCAFontNormalLarge")
    win.title:SetPoint("LEFT", win.icon, "RIGHT", 12, 0)
    win.title:SetTextScale(1.25)

    win.headLine = win:CreateTexture(nil, "BORDER")
    win.headLine:SetPoint("TOPLEFT", win, "TOPLEFT", 1, -78)
    win.headLine:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -78)
    win.headLine:SetHeight(1)

    -- The original window's own frame and top ornament (atlases of Blizzard_WeeklyRewards).
    win.frame = CreateFrame("Frame", nil, win)
    win.frame:SetAllPoints(win)
    win.frame:SetFrameLevel(win:GetFrameLevel() + 40)
    local rim = win.frame:CreateTexture(nil, "OVERLAY", nil, 4)
    rim:SetPoint("TOPLEFT", win.frame, "TOPLEFT", -FRAME_OUT, FRAME_OUT)
    rim:SetPoint("BOTTOMRIGHT", win.frame, "BOTTOMRIGHT", FRAME_OUT, -FRAME_OUT)
    rim:SetAtlas("evergreen-weeklyrewards-frame")
    local decor = win.frame:CreateTexture(nil, "OVERLAY", nil, 5)
    decor:SetAtlas("evergreen-weeklyrewards-frame-topdecor", true)
    decor:SetPoint("CENTER", win.frame, "TOP", 0, FRAME_OUT - 14)

    -- A small flat close button with a cross made of two lines.
    win.close = CreateFrame("Button", nil, win, "BackdropTemplate")
    win.close:SetSize(26, 26)
    win.close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -14, -14)
    Backdrop(win.close, {0.09, 0.09, 0.11}, {0.2, 0.2, 0.23})
    win.close.lines = {}
    for i, rot in ipairs({math.pi / 4, -math.pi / 4}) do
        local line = win.close:CreateTexture(nil, "OVERLAY")
        line:SetSize(14, 2)
        line:SetPoint("CENTER", win.close, "CENTER", 0, 0)
        line:SetRotation(rot)
        line:SetColorTexture(0.7, 0.7, 0.74, 1)
        win.close.lines[i] = line
    end
    win.close:SetScript("OnEnter", function(self)
        Backdrop(self, {0.30, 0.08, 0.08}, {0.9, 0.25, 0.25})
        for _, l in ipairs(self.lines) do
            l:SetColorTexture(1, 0.85, 0.85, 1)
        end
    end)
    win.close:SetScript("OnLeave", function(self)
        Backdrop(self, {0.09, 0.09, 0.11}, {0.2, 0.2, 0.23})
        for _, l in ipairs(self.lines) do
            l:SetColorTexture(0.7, 0.7, 0.74, 1)
        end
    end)
    win.close:SetScript("OnClick", function()
        if current and current.sample then
            WV.HidePreview()
        elseif BlizzardFrame() then
            HideUIPanel(BlizzardFrame())
        end
    end)

    -- Opens the list of rewards by difficulty: a small scroll icon right of the title.
    local GOLD_IDLE, GOLD_HOT = {0.88, 0.66, 0.22, 0.85}, {1, 0.84, 0.4, 1}
    win.levels = CreateFrame("Button", nil, win, "BackdropTemplate")
    win.levels:SetSize(26, 26)
    win.levels:SetPoint("LEFT", win.title, "RIGHT", 14, 0)
    Backdrop(win.levels, {0.09, 0.09, 0.11}, {0.2, 0.2, 0.23})
    win.levels.page = CreateFrame("Frame", nil, win.levels, "BackdropTemplate")
    win.levels.page:SetSize(12, 15)
    win.levels.page:SetPoint("CENTER")
    win.levels.page:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    win.levels.marks = {}
    for i = 1, 3 do
        local t = win.levels.page:CreateTexture(nil, "OVERLAY")
        t:SetSize(i == 3 and 4 or 6, 1)
        t:SetPoint("TOPLEFT", win.levels.page, "TOPLEFT", 3, -2 - i * 3)
        win.levels.marks[i] = t
    end
    local function Paint(self, hot)
        local c = hot and GOLD_HOT or GOLD_IDLE
        self.page:SetBackdropBorderColor(unpack(c))
        for _, t in ipairs(self.marks) do
            t:SetColorTexture(unpack(c))
        end
        if hot then
            Backdrop(self, {0.16, 0.13, 0.06}, {0.88, 0.66, 0.22})
        else
            Backdrop(self, {0.09, 0.09, 0.11}, {0.2, 0.2, 0.23})
        end
    end
    Paint(win.levels, false)
    win.levels:SetScript("OnEnter", function(self)
        Paint(self, true)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["VAULT_LEVELS_TITLE"], 1, 1, 1)
        GameTooltip:Show()
    end)
    win.levels:SetScript("OnLeave", function(self)
        Paint(self, false)
        GameTooltip:Hide()
    end)
    win.levels:SetScript("OnClick", function()
        VCA.VaultLevels.Toggle()
    end)

    -- "Only upgrades": fades the pieces that are not better than the one you wear.
    win.filter = CreateFrame("Button", nil, win, "BackdropTemplate")
    win.filter:SetHeight(26)
    win.filter:SetPoint("LEFT", win.levels, "RIGHT", 8, 0)
    win.filter.text = win.filter:CreateFontString(nil, "OVERLAY", "VCAFontNormalSmall")
    win.filter.text:SetPoint("CENTER")
    win.filter.text:SetText(L["VAULT_FILTER"])
    win.filter:SetWidth(win.filter.text:GetStringWidth() + 22)
    local function PaintFilter(self, hot)
        local on = Opt("vaultOnlyUp", false)
        if on or hot then
            Backdrop(self, {0.16, 0.13, 0.06}, {0.88, 0.66, 0.22})
        else
            Backdrop(self, {0.09, 0.09, 0.11}, {0.2, 0.2, 0.23})
        end
        self.text:SetTextColor(on and 1 or 0.88, on and 0.84 or 0.66, on and 0.4 or 0.22)
    end
    PaintFilter(win.filter, false)
    win.filter:SetScript("OnEnter", function(self)
        PaintFilter(self, true)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["VAULT_FILTER"], 1, 1, 1)
        GameTooltip:AddLine(L["VAULT_FILTER_TIP"], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    win.filter:SetScript("OnLeave", function(self)
        PaintFilter(self, false)
        GameTooltip:Hide()
    end)
    win.filter:SetScript("OnClick", function(self)
        GDB().vaultOnlyUp = not Opt("vaultOnlyUp", false)
        PaintFilter(self, true)
        WV.Update()
    end)

    -- History of what you took from the vault each week: opens a box over everything.
    win.history = CreateFrame("Button", nil, win, "BackdropTemplate")
    win.history:SetHeight(26)
    win.history:SetPoint("LEFT", win.filter, "RIGHT", 8, 0)
    win.history.text = win.history:CreateFontString(nil, "OVERLAY", "VCAFontNormalSmall")
    win.history.text:SetPoint("CENTER")
    win.history.text:SetText(L["VAULT_HIST_SHORT"])
    win.history.text:SetTextColor(0.88, 0.66, 0.22)
    win.history:SetWidth(win.history.text:GetStringWidth() + 22)
    local function PaintHistory(self, hot)
        if hot or (_G.VCAVaultHistory and _G.VCAVaultHistory:IsShown()) then
            Backdrop(self, {0.16, 0.13, 0.06}, {0.88, 0.66, 0.22})
        else
            Backdrop(self, {0.09, 0.09, 0.11}, {0.2, 0.2, 0.23})
        end
    end
    PaintHistory(win.history, false)
    win.history:SetScript("OnEnter", function(self)
        PaintHistory(self, true)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["VAULT_HISTORY_TITLE"], 1, 1, 1)
        GameTooltip:Show()
    end)
    win.history:SetScript("OnLeave", function(self)
        PaintHistory(self, false)
        GameTooltip:Hide()
    end)
    win.history:SetScript("OnClick", function(self)
        VCA.VaultHistory.Toggle()
        PaintHistory(self, true)
    end)

    -- Your character at the top right: spec icon, name and title in the class color, current
    -- item level.
    win.charName = win:CreateFontString(nil, "OVERLAY", "VCAFontNormal")
    win.charName:SetJustifyH("RIGHT")
    win.charName:SetTextScale(1.1)
    win.charName:SetPoint("RIGHT", win, "TOPRIGHT", -56, -29)
    win.specCur = win:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
    win.specCur:SetJustifyH("CENTER")
    win.specCur:SetPoint("RIGHT", win.charName, "LEFT", -28, 0)
    win.specLoot = win:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
    win.specLoot:SetJustifyH("CENTER")
    win.specLoot:SetPoint("TOP", win.specCur, "BOTTOM", 0, -4)
    win.charHit = CreateFrame("Frame", nil, win)
    win.charHit:SetAllPoints(win.charName)
    win.charHit:EnableMouse(true)
    win.charHit:SetScript("OnEnter", WV.ShowGearTooltip)
    win.charHit:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- A chest from another week is waiting: a box in the middle of the window says so.
    win.dim = CreateFrame("Frame", nil, win)
    win.dim:SetAllPoints(win)
    win.dim:SetFrameLevel(win:GetFrameLevel() + 20)
    win.dim:EnableMouse(true)
    win.dim.shade = win.dim:CreateTexture(nil, "BACKGROUND")
    win.dim.shade:SetAllPoints()
    win.dim.shade:SetColorTexture(0, 0, 0, 0.6)
    win.dim:Hide()
    win.pending = CreateFrame("Frame", nil, win.dim, "BackdropTemplate")
    win.pending:SetSize(470, 190)
    win.pending:SetPoint("CENTER", win, "CENTER", 0, 0)
    win.pending:SetFrameLevel(win.dim:GetFrameLevel() + 5)
    win.pending.glow = CreateGlow(win.pending)
    win.pending.emblem = WV.CreateEmblem(win.pending, 58)
    win.pending.emblem:SetPoint("TOP", win.pending, "TOP", 0, -16)
    win.pending.title = win.pending:CreateFontString(nil, "OVERLAY", "VCAFontNormalLarge")
    win.pending.title:SetPoint("TOP", win.pending.emblem, "BOTTOM", 0, -10)
    win.pending.title:SetWidth(430)
    win.pending.text = win.pending:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
    win.pending.text:SetPoint("TOP", win.pending.title, "BOTTOM", 0, -8)
    win.pending.text:SetWidth(420)
    win.pending.text:SetSpacing(3)
    win.orLine = win:CreateTexture(nil, "BORDER")
    win.orText = win:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
    win.oldNote = win:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
    win.oldNote:SetPoint("TOP", win, "TOP", 0, -102)
    win.oldNote:SetWidth(WIDTH - 48)
    win.oldNote:SetText("|cffffb84d" .. L["VAULT_OLD_NOTE"] .. "|r")
    win.oldNote:Hide()
    win.hint = win:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")

    win.claim = CreateFrame("Button", nil, win)
    win.claim:SetSize(380, 46)
    win.claim:SetNormalFontObject("VCAFontNormal")
    win.claim:SetHighlightFontObject("VCAFontHighlight")
    VCA.SkinButton(win.claim, 0.5, 0.4, 0.15)
    local function Claim()
        local W = BlizzardFrame()
        if W and W.SelectReward and W.selectedActivity then
            -- "Only my notice": do what the game's own confirmation does when accepted (claim by id, close the vault)
            local claimID = Opt("vaultOwnConfirm", true) ~= false and Opt("vaultConfirm", true) ~= false
                and W.selectedActivity.info and W.selectedActivity.info.claimID
            if claimID then
                PlaySound(SOUNDKIT.UI_WEEKLY_REWARD_CONFIRMED_REWARD)
                C_WeeklyRewards.ClaimReward(claimID)
                HideUIPanel(W)
            else
                W:SelectReward()
            end
        end
    end
    -- Our own confirmation window: it lays itself out, so nothing depends on the game's popup sizing.
    local function ConfirmButton(parent, text, r, g, bl)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(188, 30)
        b:SetNormalFontObject("VCAFontHighlight")
        b:SetDisabledFontObject("VCAFontHighlight")
        b:SetHighlightFontObject("VCAFontHighlight")
        VCA.SkinButton(b, r, g, bl, {boost = 2})
        b:SetText(text)
        return b
    end
    local function BuildConfirm()
        local f = CreateFrame("Frame", "VCAVaultConfirm", UIParent, "BackdropTemplate")
        f:SetWidth(420)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local point, _, relPoint, x, y = self:GetPoint()
            GDB().vaultConfirmPos = {point, relPoint, x, y}
        end)
        f:SetClampedToScreen(true)
        Backdrop(f, {0.05, 0.05, 0.06, 0.98}, {0.28, 0.28, 0.32})
        f.msg = f:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
        f.msg:SetWidth(388)
        f.msg:SetPoint("TOP", f, "TOP", 0, -18)
        f.item = f:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
        f.item:SetWidth(388)
        f.warn = f:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
        f.warn:SetWidth(388)
        f.extra = CreateFrame("Frame", nil, f)
        f.extra.label = f.extra:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
        f.extra.label:SetPoint("LEFT", f.extra, "LEFT", 0, 0)
        f.extra.label:SetTextColor(0.2, 1, 0.2)
        f.extra.icons = {}
        f.yes = ConfirmButton(f, YES, 0.12, 0.45, 0.18)
        f.no = ConfirmButton(f, NO, 0.55, 0.13, 0.13)
        f.no:SetScript("OnClick", function()
            f:Hide()
        end)
        f.yes:SetScript("OnClick", function()
            f:Hide()
            if not f.preview then
                Claim()
            end
        end)
        f:SetScript("OnHide", function(self)
            if self.ticker then
                self.ticker:Cancel()
                self.ticker = nil
            end
        end)
        tinsert(UISpecialFrames, "VCAVaultConfirm")
        f:Hide()
        return f
    end
    function WV.PlaceConfirm()
        local f = _G.VCAVaultConfirm
        if not f then
            return
        end
        f:ClearAllPoints()
        local pos = GDB().vaultConfirmPos
        if pos then
            f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        else
            f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        end
    end
    local function ShowConfirm(msg, itemText, warn, links, preview)
        local f = _G.VCAVaultConfirm or BuildConfirm()
        f.preview = preview
        WV.PlaceConfirm()
        f.msg:SetText(msg)
        f.item:SetText(itemText)
        f.item:ClearAllPoints()
        f.item:SetPoint("TOP", f.msg, "BOTTOM", 0, -12)
        local h = 18 + f.msg:GetStringHeight() + 12 + f.item:GetStringHeight()
        local last = f.item
        f.warn:SetShown(warn ~= nil)
        if warn then
            f.warn:SetText(warn)
            f.warn:ClearAllPoints()
            f.warn:SetPoint("TOP", last, "BOTTOM", 0, -10)
            h = h + 10 + f.warn:GetStringHeight()
            last = f.warn
        end
        f.extra:SetShown(#links > 0)
        if #links > 0 then
            local e = f.extra
            e.label:SetText(L["VAULT_EXTRA"])
            local labelW = e.label:GetStringWidth()
            for n, link in ipairs(links) do
                local ic = e.icons[n]
                if not ic then
                    ic = CreateFrame("Button", nil, e)
                    ic:SetSize(30, 30)
                    ic.bd = ic:CreateTexture(nil, "BACKGROUND")
                    ic.bd:SetAllPoints()
                    ic.bd:SetColorTexture(0.75, 0.75, 0.8, 1)
                    ic.tex = ic:CreateTexture(nil, "ARTWORK")
                    ic.tex:SetPoint("TOPLEFT", 1, -1)
                    ic.tex:SetPoint("BOTTOMRIGHT", -1, 1)
                    ic:SetScript("OnEnter", function(btn)
                        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
                        GameTooltip:SetHyperlink(btn.link)
                        GameTooltip:Show()
                    end)
                    ic:SetScript("OnLeave", function()
                        GameTooltip:Hide()
                    end)
                    e.icons[n] = ic
                end
                ic.link = link
                ic.tex:SetTexture(select(5, C_Item.GetItemInfoInstant(link)) or 134400)
                ic:ClearAllPoints()
                ic:SetPoint("LEFT", e, "LEFT", labelW + 10 + (n - 1) * 34, 0)
                ic:Show()
            end
            for n = #links + 1, #e.icons do
                e.icons[n]:Hide()
            end
            e:SetSize(labelW + 10 + #links * 34, 30)
            e:ClearAllPoints()
            e:SetPoint("TOP", last, "BOTTOM", 0, -12)
            h = h + 12 + 30
            last = e
        end
        -- two equal square-cut buttons, flush with the side margins
        f.yes:ClearAllPoints()
        f.yes:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 16)
        f.yes:SetWidth(188)
        f.no:ClearAllPoints()
        f.no:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 16)
        f.no:SetWidth(188)
        f:SetHeight(h + 16 + 30 + 16)
        -- "Yes" wakes up after a 3 second countdown, so the choice is never made by a quick click
        local left = 3
        if f.ticker then
            f.ticker:Cancel()
        end
        if preview then
            f.yes:SetText(YES)
            f.yes:Enable()
            f:Show()
            return
        end
        f.yes:Disable()
        f.yes:SetText(tostring(left))
        f.ticker = C_Timer.NewTicker(1, function(ticker)
            left = left - 1
            if left > 0 then
                f.yes:SetText(tostring(left))
            else
                f.yes:SetText(YES)
                f.yes:Enable()
                ticker:Cancel()
            end
        end, 3)
        f:Show()
    end
    -- a sample notice, so it can be dragged to a place of the player's liking from the settings
    function WV.ConfirmPreviewBuilt()
        local text = WEEKLY_REWARDS_SELECT_REWARD or "Select"
        ShowConfirm((string.format(L["VAULT_CONFIRM_ASK"], ""):gsub("%s+$", "")),
            "|cffcfe3f5" .. text .. "|r\n|T134400:16|t |cffffffff" .. L["VAULT_TITLE"] .. "|r |cffa335ee(315)|r",
            "|cffff5555" .. string.format(L["VAULT_CONFIRM_WORSE"], 3) .. "|r", {"item:6948"}, true)
    end
    win.claim:SetScript("OnClick", function()
        if current and current.sample then
            return
        end
        if Opt("vaultConfirm", true) ~= false then
            local msg = (string.format(L["VAULT_CONFIRM_ASK"], ""):gsub("%s+$", ""))
            local warn
            for _, row in ipairs(rowsUI) do
                for _, slot in ipairs(row.slots) do
                    local d = slot.data
                    if d and d.selected and d.delta and d.delta < 0 then
                        warn = "|cffff5555" .. string.format(L["VAULT_CONFIRM_WORSE"], -d.delta) .. "|r"
                    end
                end
            end
            local links = {}
            local W = BlizzardFrame()
            local sel = W and W.selectedActivity
            if sel and sel.info and sel.info.rewards and sel.GetDisplayedItemDBID then
                local main = sel:GetDisplayedItemDBID()
                for _, r in ipairs(sel.info.rewards) do
                    if r.itemDBID and r.itemDBID ~= main then
                        local link = C_WeeklyRewards.GetItemHyperlink(r.itemDBID)
                        if link then
                            links[#links + 1] = link
                        end
                    end
                end
            end
            ShowConfirm(msg, win.claim:GetText() or "", warn, links)
        else
            Claim()
        end
    end)

    -- A ring that spreads from the claim button until a piece is chosen.
    win.ring = CreateFrame("Frame", nil, win, "BackdropTemplate")
    win.ring:SetFrameLevel(win.claim:GetFrameLevel() + 2)
    win.ring:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    win.ring:Hide()
    local phase = 0
    win.ring:SetScript("OnUpdate", function(self, dt)
        phase = (phase + dt / 1.4) % 1
        local g = 2 + 16 * phase
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", win.claim, "TOPLEFT", -g, g)
        self:SetPoint("BOTTOMRIGHT", win.claim, "BOTTOMRIGHT", g, -g)
        local a = Palette().accent
        self:SetBackdropBorderColor(a[1], a[2], a[3], 0.75 * (1 - phase))
    end)

    local age = 0
    win:SetScript("OnUpdate", function(_, dt)
        age = age + dt
        if age >= 0.5 then
            age = 0
            WV.Update()
        end
    end)
    win:SetScript("OnHide", function()
        win.chimed = nil
        local W = BlizzardFrame()
        if current and not current.sample and W and W:IsShown() then
            HideUIPanel(W)
        end
        for _, ui in ipairs(rowsUI) do
            for _, s in ipairs(ui.slots) do
                if s.movedFrame then
                    HideGameTooltip(s)
                end
            end
        end
    end)
end

-- Saved place (Shift + drag), or the center of Blizzard's frame / of the screen.
-- Blizzard's invisible frame (and our click blocker) follow our window: same place and scale,
-- so no leftover invisible area keeps blocking clicks when the window is moved or resized.
function WV.SyncBlizzard()
    local W = BlizzardFrame()
    if not (W and built and current and not current.sample) then
        return
    end
    W:ClearAllPoints()
    W:SetScale(win:GetScale())
    W:SetPoint("CENTER", win, "CENTER", 0, 0)
    -- the retirement warning of the original vault hangs under our frame
    local dlg = WeeklyRewardExpirationWarningDialog
    if dlg then
        dlg:ClearAllPoints()
        dlg:SetPoint("TOP", win, "BOTTOM", 0, -FRAME_OUT - 4)
    end
end

local function RestoreBlizzard(W)
    W:ClearAllPoints()
    W:SetScale(1)
    W:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local dlg = WeeklyRewardExpirationWarningDialog
    if dlg then
        dlg:ClearAllPoints()
        dlg:SetPoint("TOP", W, "BOTTOM", 0, 5)
    end
end

local failed
function WV.Update()
    local ok, err = pcall(DoUpdate)
    if ok or failed then
        return
    end
    -- Something unexpected (another addon changed Blizzard's frame): report once and give the
    -- player Blizzard's own window back instead of a half-drawn one.
    failed = true
    if geterrorhandler then
        geterrorhandler()(err)
    end
    local W = BlizzardFrame()
    if W and built and current and not current.sample then
        current = nil
        win:Hide()
        if blocker then
            blocker:Hide()
        end
        RestoreBlizzard(W)
        W:SetAlpha(1)
        W.vcaFallback = true
    end
end

local function PlaceWindow(anchor)
    win:ClearAllPoints()
    local pos = GDB().vaultPos
    if type(pos) == "table" and pos[1] then
        win:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    WV.SyncBlizzard()
end

function WV.ResetPosition()
    GDB().vaultPos = nil
    if built and win:IsShown() then
        PlaceWindow(current and current.sample and UIParent or BlizzardFrame() or UIParent)
    end
end

-- A quick opening: the window grows and fades in, the chest pops, then the slots appear one by one.
local introWin, introPop
local slotIntro = {}

local function PlayOpen()
    if not introWin then
        local g = win:CreateAnimationGroup()
        local a = g:CreateAnimation("Alpha")
        a:SetFromAlpha(0)
        a:SetToAlpha(1)
        a:SetDuration(0.22)
        local sc = g:CreateAnimation("Scale")
        sc:SetScaleFrom(0.93, 0.93)
        sc:SetScaleTo(1, 1)
        sc:SetDuration(0.22)
        sc:SetSmoothing("OUT")
        introWin = g
        local pop = win.icon:CreateAnimationGroup()
        local ps = pop:CreateAnimation("Scale")
        ps:SetScaleFrom(0.4, 0.4)
        ps:SetScaleTo(1, 1)
        ps:SetDuration(0.3)
        ps:SetStartDelay(0.05)
        ps:SetSmoothing("OUT")
        introPop = pop
    end
    introWin:Stop()
    introWin:Play()
    introPop:Stop()
    introPop:Play()
    for i, row in ipairs(rowsUI) do
        for j, slot in ipairs(row.slots) do
            if slot:IsShown() then
                local entry = slotIntro[slot]
                if not entry then
                    local g = slot:CreateAnimationGroup()
                    local an = g:CreateAnimation("Alpha")
                    an:SetFromAlpha(0)
                    an:SetToAlpha(1)
                    an:SetDuration(0.18)
                    g:SetScript("OnPlay", function()
                        slot:SetAlpha(0)
                    end)
                    g:SetScript("OnFinished", function()
                        WV.PaintSlot(slot)
                    end)
                    entry = {group = g, alpha = an}
                    slotIntro[slot] = entry
                end
                entry.group:Stop()
                entry.alpha:SetStartDelay(0.12 + (i - 1) * 0.07 + (j - 1) * 0.04)
                slot:SetAlpha(1)
                entry.group:Play()
            end
        end
    end
end

-- A banner stays on screen while a vault is waiting to be chosen, and goes away when a reward is
-- taken (or when the option is turned off). A line in the chat says it once on login.
local function CreateToast()
    local t = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    t:SetSize(290, 56)
    t:SetPoint("TOP", UIParent, "TOP", 0, -120)
    t:SetFrameStrata("DIALOG")
    Backdrop(t, {0.07, 0.07, 0.09, 0.96}, {0.17, 0.17, 0.21})
    t.bar = t:CreateTexture(nil, "OVERLAY")
    t.bar:SetColorTexture(0.88, 0.66, 0.22, 1)
    t.bar:SetWidth(4)
    t.bar:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0)
    t.bar:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 0, 0)
    -- the chest icon with a ring that pulses outwards
    t.icon = CreateFrame("Frame", nil, t, "BackdropTemplate")
    t.icon:SetSize(34, 34)
    t.icon:SetPoint("LEFT", t, "LEFT", 16, 0)
    t.icon:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    t.icon:SetBackdropBorderColor(0.88, 0.66, 0.22, 1)
    t.icon.tex = t.icon:CreateTexture(nil, "ARTWORK")
    t.icon.tex:SetPoint("TOPLEFT", 2, -2)
    t.icon.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    t.icon.tex:SetTexture("Interface\\Icons\\INV_Misc_Treasurechest04b")
    t.icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t.ring = CreateFrame("Frame", nil, t, "BackdropTemplate")
    t.ring:SetSize(34, 34)
    t.ring:SetPoint("CENTER", t.icon, "CENTER")
    t.ring:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    t.ring:SetBackdropBorderColor(0.88, 0.66, 0.22, 1)
    local g = t.ring:CreateAnimationGroup()
    g:SetLooping("REPEAT")
    local sc = g:CreateAnimation("Scale")
    sc:SetScaleFrom(0.8, 0.8)
    sc:SetScaleTo(1.6, 1.6)
    sc:SetDuration(1.8)
    local al = g:CreateAnimation("Alpha")
    al:SetFromAlpha(0.9)
    al:SetToAlpha(0)
    al:SetDuration(1.8)
    t.pulse = g
    t:SetScript("OnShow", function(self)
        self.pulse:Play()
    end)
    t:SetScript("OnHide", function(self)
        self.pulse:Stop()
    end)
    t.title = t:CreateFontString(nil, "OVERLAY", "VCAFontNormalLarge")
    t.title:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 12, 0)
    t.title:SetJustifyH("LEFT")
    t.title:SetText("|cffffffff" .. L["VAULT_REMIND_TITLE"] .. "|r")
    t.sub = t:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
    t.sub:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 12, 0)
    t.sub:SetJustifyH("LEFT")
    t.sub:SetText("|cff9a9aa6" .. L["VAULT_REMIND_SUB"] .. "|r")
    t:SetWidth(math.max(250, 16 + 34 + 12 + math.max(t.title:GetStringWidth(), t.sub:GetStringWidth()) + 24))
    return t
end

WV.REMIND_MINUTES = {3, 5, 10}
local sessionStart = GetTime()
local expiryTimer

-- "all" = until a reward is taken, 3/5/10 = only the first minutes of each session, "off" = never.
function WV.RemindMode()
    local mode = GDB().vaultRemindMode
    if mode == nil then
        mode = Opt("vaultRemind", true) == false and "off" or "all"
    end
    return mode
end

function WV.UpdateToast()
    local mode = WV.RemindMode()
    local waiting = mode ~= "off" and not IsInInstance() and C_WeeklyRewards and C_WeeklyRewards.HasAvailableRewards
        and C_WeeklyRewards.HasAvailableRewards()
    if waiting and type(mode) == "number" then
        local left = mode * 60 - (GetTime() - sessionStart)
        if left <= 0 then
            waiting = false
        elseif not expiryTimer then
            expiryTimer = true
            C_Timer.After(left + 0.5, function()
                expiryTimer = nil
                WV.UpdateToast()
            end)
        end
    end
    if waiting then
        WV.toast = WV.toast or CreateToast()
        WV.toast:Show()
    elseif WV.toast then
        WV.toast:Hide()
    end
    return waiting
end

local remind = CreateFrame("Frame")
remind:RegisterEvent("PLAYER_ENTERING_WORLD")
remind:RegisterEvent("WEEKLY_REWARDS_UPDATE")
remind:RegisterEvent("WEEKLY_REWARDS_ITEM_CHANGED")
remind:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_ENTERING_WORLD" then
        -- hidden inside instances (dungeons, raids, arenas, battlegrounds); back in the open world it returns
        if not self.greeted then
            self.greeted = true
            C_Timer.After(8, function()
                if WV.UpdateToast() then
                    print(VCA.Theme.title .. "VoidcoreAdvisor Reborn:|r " .. L["VAULT_REMIND_MSG"])
                end
            end)
        else
            C_Timer.After(2, WV.UpdateToast)
        end
    elseif WV.toast or C_WeeklyRewards then
        C_Timer.After(1, WV.UpdateToast)
    end
end)

function WV.ConfirmPreview()
    Build()
    WV.ConfirmPreviewBuilt()
end

function WV.ResetConfirmPos()
    GDB().vaultConfirmPos = nil
    WV.PlaceConfirm()
end

function WV.ShowPreview(pendingDemo, oldDemo)
    Build()
    SAMPLE_SELECTED = nil
    SAMPLE_PENDING = pendingDemo and true or false
    SAMPLE_OLD = oldDemo and true or false
    SAMPLE_ITEMS = PickSampleItems()
    infoFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    current = {sample = true}
    PlaceWindow(UIParent)
    if blocker then
        blocker:Hide()
    end
    win:Show()
    WV.Update()
    PlayOpen()
end

function WV.HidePreview()
    if built and current and current.sample then
        infoFrame:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
        win:Hide()
        current = nil
    end
end

function WV.IsPreview()
    return built and win:IsShown() and current and current.sample or false
end

-- ── Hooks into Blizzard's frame ──────────────────────────────────────────────

local function ShowOver(W)
    if W.vcaFallback then
        W:SetAlpha(1)
        return
    end
    Build()
    if current and current.sample then
        win:Hide()
    end
    current = {}
    W:SetAlpha(0)
    if not blocker then
        blocker = CreateFrame("Frame", nil, UIParent)
        blocker:SetFrameStrata("HIGH")
        blocker:SetFrameLevel(40)
        blocker:EnableMouse(true)
    end
    blocker:ClearAllPoints()
    blocker:SetAllPoints(W)
    blocker:Show()
    PlaceWindow(W)
    win:Show()
    WV.Update()
    -- only the chest of the weekly reset (Wednesday, Tuesday in America): the one with rewards waiting
    if C_WeeklyRewards and C_WeeklyRewards.HasAvailableRewards and C_WeeklyRewards.HasAvailableRewards() then
        PlayOpen()
    end
end

local function Hook(W)
    if W.vcaHooked then
        return
    end
    W.vcaHooked = true
    W:HookScript("OnShow", function(self)
        if WV.IsEnabled() then
            ShowOver(self)
        else
            self:SetAlpha(1)
        end
    end)
    W:HookScript("OnHide", function()
        if built and current and not current.sample then
            win:Hide()
            blocker:Hide()
            current = nil
            RestoreBlizzard(W)
        end
    end)
    hooksecurefunc(W, "Refresh", function()
        WV.Update()
    end)
    hooksecurefunc(W, "UpdateSelection", function()
        WV.Update()
    end)
    if W:IsShown() and WV.IsEnabled() then
        ShowOver(W)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
events:RegisterEvent("PLAYER_LOOT_SPEC_UPDATED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, arg)
    if event == "PLAYER_SPECIALIZATION_CHANGED" or event == "PLAYER_LOOT_SPEC_UPDATED" then
        WV.Update()
    elseif WeeklyRewardsFrame then
        Hook(WeeklyRewardsFrame)
    elseif event == "ADDON_LOADED" and arg == "Blizzard_WeeklyRewards" and WeeklyRewardsFrame then
        Hook(WeeklyRewardsFrame)
    end
end)
