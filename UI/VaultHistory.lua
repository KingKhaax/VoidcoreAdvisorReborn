-- VoidcoreAdvisor Reborn: VaultHistory
-- A list of what you took from the Great Vault each week: piece or currency, with its icon and the
-- exact tooltip of the item. It is filled by WeeklyVault.lua when a reward is claimed.
local _, VCA = ...
local L = VCA.L

local VH = {}
VCA.VaultHistory = VH

local FLAT = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1}
local ROWS, ROW_H, WIDTH = 9, 44, 560
local win, rows
local offset = 0

-- Only what the character you are playing took (older entries have no GUID: they match by name).
local DEFAULT_SEASON = 2 -- entries from before the season was recorded
local function SeasonOn(season)
    local db = _G[VCA.GLOBAL_DB_NAME]
    local t = db and db.vaultHistSeasons
    return not t or t[season] ~= false
end

-- The seasons that get a switch: 2 and 3 always, plus any other that has an entry.
local function Seasons()
    local db = _G[VCA.GLOBAL_DB_NAME]
    local set = {[2] = true, [3] = true}
    for _, e in ipairs(db and db.vaultHistory or {}) do
        set[e.season or DEFAULT_SEASON] = true
    end
    local list = {}
    for n in pairs(set) do
        list[#list + 1] = n
    end
    table.sort(list)
    return list
end

local function List()
    local db = _G[VCA.GLOBAL_DB_NAME]
    local all = db and db.vaultHistory or {}
    local guid, name = UnitGUID("player"), UnitName("player")
    local mine = {}
    for _, e in ipairs(all) do
        if ((e.guid and e.guid == guid) or (not e.guid and e.char == name)) and SeasonOn(e.season or DEFAULT_SEASON) then
            mine[#mine + 1] = e
        end
    end
    return mine
end

local function Icon(e)
    if e.kind == "item" then
        return select(5, C_Item.GetItemInfoInstant(e.link)) or 134400
    end
    if e.currencyID then
        local ci = C_CurrencyInfo.GetCurrencyInfo(e.currencyID)
        if ci and ci.iconFileID then
            return ci.iconFileID
        end
    elseif e.itemID then
        local icon = select(5, C_Item.GetItemInfoInstant(e.itemID))
        if icon then
            return icon
        end
    end
    return e.icon or 134400
end

local function Tooltip(self)
    local e = self.entry
    if not e then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if e.kind == "item" then
        GameTooltip:SetHyperlink(e.link)
    elseif e.currencyID then
        GameTooltip:SetCurrencyByID(e.currencyID)
    elseif e.itemID then
        GameTooltip:SetItemByID(e.itemID)
    end
    GameTooltip:Show()
end

local seasonBtns = {}
local Refresh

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
                db.vaultHistSeasons = db.vaultHistSeasons or {}
                db.vaultHistSeasons[self.season] = not SeasonOn(self.season)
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
    local maxOffset = math.max(0, #list - ROWS)
    offset = math.min(offset, maxOffset)
    win.empty:SetShown(#list == 0)
    for i = 1, ROWS do
        local r, e = rows[i], list[i + offset]
        r:SetShown(e ~= nil)
        if e then
            r.entry = e
            r.icon:SetTexture(Icon(e))
            local color = e.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.class]
            r.date:SetText("|cff8d8d98" .. date("%d/%m/%Y", e.t) .. "|r\n|c" .. (color and color.colorStr or "ffffffff") .. (e.char or "") .. "|r")
            if e.kind == "item" then
                local name, link = C_Item.GetItemInfo(e.link)
                local quality = select(3, C_Item.GetItemInfo(e.link)) or 1
                local _, _, _, hex = C_Item.GetItemQualityColor(quality)
                r.name:SetText("|c" .. (hex or "ffffffff") .. (name or e.link) .. "|r" .. VCA.SlotSuffix(e.link))
                local col = e.trackColor and VCA.WeeklyVault.Recolor(e.trackColor) or "ffffff"
                r.info:SetText("|cff8d8d98" .. L["VAULT_HIST_PIECE"] .. "|r  |cff" .. col .. "ilvl " .. (e.ilvl or "?") ..
                    (e.track and ("  " .. e.track) or "") .. "|r")
            else
                r.name:SetText("|cffffffff" .. (e.name or "") .. "|r")
                r.info:SetText("|cff8d8d98" .. L["VAULT_HIST_CURRENCY"] .. "|r  |cffffffffx" .. (e.quantity or 1) .. "|r")
            end
        end
    end
end

local function Build()
    win = CreateFrame("Frame", "VCAVaultHistory", UIParent, "BackdropTemplate")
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
    tinsert(UISpecialFrames, "VCAVaultHistory")
    win.title = win:CreateFontString(nil, "OVERLAY", "VCAFontNormalLarge")
    win.title:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -14)
    win.title:SetText("|cffffffff" .. L["VAULT_HISTORY_TITLE"] .. "|r")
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
    win.empty:SetText("|cff8d8d98" .. L["VAULT_HISTORY_EMPTY"] .. "|r")
    rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, win, "BackdropTemplate")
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
        r.date:SetWidth(100)
        r.date:SetJustifyH("LEFT")
        r.name = r:CreateFontString(nil, "OVERLAY", "VCAFontHighlight")
        r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 156, -6)
        r.name:SetPoint("RIGHT", r, "RIGHT", -8, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.info = r:CreateFontString(nil, "OVERLAY", "VCAFontHighlightSmall")
        r.info:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 156, 6)
        r.info:SetJustifyH("LEFT")
        r:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(0.88, 0.66, 0.22, 1)
            Tooltip(self)
        end)
        r:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(0.16, 0.17, 0.2, 1)
            GameTooltip:Hide()
        end)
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

function VH.Toggle()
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
