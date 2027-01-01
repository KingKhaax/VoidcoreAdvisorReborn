-- VoidcoreAdvisor Reborn: RollHistory
-- What each boss gave you on a bonus roll: icon, exact tooltip, item level after the name, date and time.
-- Filled by Data.LogBonusRoll (per character); the season switches are saved account-wide.
local _, VCA = ...
local L = VCA.L

local RH = {}
VCA.RollHistory = RH

local FLAT = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1}
local ROWS, ROW_H, WIDTH = 9, 44, 560
local DEFAULT_SEASON = 2 -- rolls logged before the season was recorded
local win, rows, Refresh
local offset = 0
local seasonBtns = {}

local function SeasonOn(season)
    local db = _G[VCA.GLOBAL_DB_NAME]
    local t = db and db.rollHistSeasons
    return not t or t[season] ~= false
end

local function Rolls()
    local db = _G[VCA.CHAR_DB_NAME]
    local out = {}
    for _, e in ipairs(db and db.bonusRollLog or {}) do
        if not e.manual and e.itemLink then
            out[#out + 1] = e
        end
    end
    return out
end

local function Seasons()
    local set = {[2] = true, [3] = true}
    for _, e in ipairs(Rolls()) do
        set[e.season or DEFAULT_SEASON] = true
    end
    local list = {}
    for n in pairs(set) do
        list[#list + 1] = n
    end
    table.sort(list)
    return list
end

-- Newest first, only the seasons that are switched on.
local function List()
    local out = {}
    for _, e in ipairs(Rolls()) do
        if SeasonOn(e.season or DEFAULT_SEASON) then
            out[#out + 1] = e
        end
    end
    table.sort(out, function(a, b)
        return (a.timestamp or 0) > (b.timestamp or 0)
    end)
    return out
end

local DIFF_COLORS = {[17] = "ff1eff00", [14] = "ff0070dd", [15] = "ffa335ee", [16] = "ffff8000"}

local function Difficulty(e)
    if e.sourceType == VCA.ContentType.MYTHIC_PLUS then
        return nil
    end
    return e.difficultyID or (VCA.Detection and VCA.Detection.RaidDifficultyFromLink(e.itemLink))
end

-- The boss of a roll.  Raid rolls are often saved without it, so it is found from the item: the
-- encounter of that raid and difficulty whose loot holds it.
local function BossName(e)
    local name
    if e.sourceType == VCA.ContentType.RAID and e.sourceID then
        name = EJ_GetEncounterInfo and EJ_GetEncounterInfo(e.sourceID)
    elseif e.sourceID then
        name = EJ_GetInstanceInfo and EJ_GetInstanceInfo(e.sourceID)
        if name and e.keyLevel then
            -- +10 or higher gives a Mythic piece (orange); lower keys give a Heroic one (purple).
            local color = e.keyLevel >= 10 and DIFF_COLORS[16] or DIFF_COLORS[15]
            return name .. " |c" .. color .. "(+" .. e.keyLevel .. ")|r"
        end
    else
        local diff = Difficulty(e)
        local raids = VCA.SeasonData and VCA.SeasonData.raids
        for encounterID, data in pairs(raids or {}) do
            if diff and e.itemID and (not e.raidInstanceID or data.instanceID == e.raidInstanceID) then
                for _, id in ipairs(data[diff] or {}) do
                    if id == e.itemID then
                        name = EJ_GetEncounterInfo and EJ_GetEncounterInfo(encounterID)
                        break
                    end
                end
            end
            if name then
                break
            end
        end
        if not name and e.raidInstanceID and EJ_GetInstanceInfo then
            name = EJ_GetInstanceInfo(e.raidInstanceID)
        end
    end
    name = name or "-"
    local diff = Difficulty(e)
    local diffName = diff and GetDifficultyInfo and GetDifficultyInfo(diff)
    if diffName then
        name = name .. " |c" .. (DIFF_COLORS[diff] or "ffffffff") .. "(" .. diffName .. ")|r"
    end
    return name
end

local function LayoutSeasons()
    local prev
    local seasons = Seasons()
    for i = #seasons, 1, -1 do
        local n = seasons[i]
        local b = seasonBtns[n]
        if not b then
            b = CreateFrame("Button", nil, win, "BackdropTemplate")
            b:SetHeight(24)
            b:SetBackdrop(FLAT)
            b.text = b:CreateFontString(nil, "OVERLAY", "VCAFontNormalSmall")
            b.text:SetPoint("CENTER")
            b.season = n
            b:SetScript("OnClick", function(self)
                local db = _G[VCA.GLOBAL_DB_NAME]
                db.rollHistSeasons = db.rollHistSeasons or {}
                db.rollHistSeasons[self.season] = not SeasonOn(self.season)
                offset = 0
                Refresh()
            end)
            seasonBtns[n] = b
        end
        b.text:SetText(string.format(L["VAULT_HIST_SEASON"], n))
        b:SetWidth(b.text:GetStringWidth() + 20)
        b:ClearAllPoints()
        if prev then
            b:SetPoint("RIGHT", prev, "LEFT", -6, 0)
        else
            b:SetPoint("TOPRIGHT", win, "TOPRIGHT", -44, -10)
        end
        local on = SeasonOn(n)
        b:SetBackdropColor(on and 0.16 or 0.09, on and 0.13 or 0.09, on and 0.06 or 0.11, 1)
        b:SetBackdropBorderColor(on and 0.88 or 0.2, on and 0.66 or 0.2, on and 0.22 or 0.23, 1)
        b.text:SetTextColor(on and 1 or 0.5, on and 0.84 or 0.5, on and 0.4 or 0.55)
        b:Show()
        prev = b
    end
end

function Refresh()
    LayoutSeasons()
    local list = List()
    offset = math.min(offset, math.max(0, #list - ROWS))
    win.empty:SetShown(#list == 0)
    for i = 1, ROWS do
        local r, e = rows[i], list[i + offset]
        r:SetShown(e ~= nil)
        if e then
            r.entry = e
            r.icon:SetTexture(select(5, C_Item.GetItemInfoInstant(e.itemLink)) or 134400)
            local name = C_Item.GetItemInfo(e.itemLink)
            local quality = select(3, C_Item.GetItemInfo(e.itemLink)) or 1
            local hex = select(4, C_Item.GetItemQualityColor(quality))
            local ilvl = e.itemLevel or (C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(e.itemLink))
            r.name:SetText("|c" .. (hex or "ffffffff") .. (name or e.itemLink) .. "|r" .. VCA.SlotSuffix(e.itemLink) ..
                (ilvl and (" |cffffd100(" .. ilvl .. ")|r") or ""))
            r.nameHit:SetWidth(math.min(r.name:GetStringWidth(), WIDTH - 32 - 144) + 2)
            r.boss:SetText("|cffffffff" .. BossName(e) .. "|r")
            r.date:SetText("|cff8d8d98" .. date("%d/%m/%Y", e.timestamp or 0) .. "|r\n|cffcfe3f5" ..
                date("%H:%M", e.timestamp or 0) .. "|r")
        end
    end
end

local function Build()
    win = CreateFrame("Frame", "VCARollHistory", UIParent, "BackdropTemplate")
    win:SetSize(WIDTH, 52 + ROWS * ROW_H + 14)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetBackdrop(FLAT)
    win:SetBackdropColor(0.055, 0.055, 0.065, 0.98)
    win:SetBackdropBorderColor(0.2, 0.2, 0.23, 1)
    tinsert(UISpecialFrames, "VCARollHistory")
    win.title = win:CreateFontString(nil, "OVERLAY", "VCAFontNormalLarge")
    win.title:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -14)
    win.title:SetText("|cffffffff" .. L["ROLL_HIST_TITLE"] .. "|r")
    local close = CreateFrame("Button", nil, win, "BackdropTemplate")
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -10, -10)
    close:SetBackdrop(FLAT)
    close:SetBackdropColor(0.09, 0.09, 0.11, 1)
    close:SetBackdropBorderColor(0.2, 0.2, 0.23, 1)
    local x = close:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
    x:SetPoint("CENTER")
    x:SetText("x")
    close:SetScript("OnClick", function()
        win:Hide()
    end)
    win.empty = win:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
    win.empty:SetPoint("CENTER", win, "CENTER", 0, -10)
    win.empty:SetWidth(WIDTH - 60)
    win.empty:SetText("|cff8d8d98" .. L["ROLL_HIST_EMPTY"] .. "|r")
    rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, win, "BackdropTemplate")
        r:SetSize(WIDTH - 32, ROW_H - 4)
        r:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -48 - (i - 1) * ROW_H)
        r:SetBackdrop(FLAT)
        r:SetBackdropColor(0.09, 0.1, 0.13, 1)
        r:SetBackdropBorderColor(0.16, 0.17, 0.2, 1)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(32, 32)
        r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        r.date = r:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
        r.date:SetPoint("LEFT", r.icon, "RIGHT", 10, 0)
        r.date:SetWidth(80)
        r.date:SetJustifyH("LEFT")
        r.name = r:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
        r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 136, -6)
        r.name:SetPoint("RIGHT", r, "RIGHT", -8, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.boss = r:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
        r.boss:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 136, 6)
        r.boss:SetPoint("RIGHT", r, "RIGHT", -8, 0)
        r.boss:SetJustifyH("LEFT")
        r.boss:SetWordWrap(false)
        -- The tooltip only shows over the icon or the name of the item.
        local function Hit(point, x, y)
            local h = CreateFrame("Button", nil, r)
            h:SetPoint(point, r, point, x, y)
            h:SetScript("OnEnter", function()
                r:SetBackdropBorderColor(0.88, 0.66, 0.22, 1)
                GameTooltip:SetOwner(h, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(r.entry.itemLink)
                GameTooltip:Show()
            end)
            h:SetScript("OnLeave", function()
                r:SetBackdropBorderColor(0.16, 0.17, 0.2, 1)
                GameTooltip:Hide()
            end)
            return h
        end
        local iconHit = Hit("LEFT", 6, 0)
        iconHit:SetSize(32, 32)
        r.nameHit = Hit("TOPLEFT", 136, -5)
        r.nameHit:SetHeight(18)
        rows[i] = r
    end
    win:EnableMouseWheel(true)
    win:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, offset - delta)
        Refresh()
    end)
    win:SetScript("OnShow", Refresh)
    win:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    win:SetScript("OnEvent", function(self)
        if self:IsShown() then
            Refresh()
        end
    end)
end

function RH.Toggle()
    if not win then
        Build()
    end
    if win:IsShown() then
        win:Hide()
    else
        offset = 0
        win:Show()
    end
end
