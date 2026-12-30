local _, VCA = ...

-- One look for every button of the addon: a vertical gradient with the top-left and bottom-right
-- corners cut. The body is three rectangles plus two corner triangles (Media\corner.tga).
local WHITE = "Interface\\Buttons\\WHITE8X8"
local CORNER = "Interface\\AddOns\\VoidcoreAdvisorReborn\\Media\\corner"
local CUT = 7

local function Clamp(v)
    return math.max(0, math.min(1, v))
end

local function Lerp(a, b, t)
    return a + (b - a) * t
end

local function Paint(tex, top, bottom, alpha)
    if tex.SetGradient and CreateColor then
        tex:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], alpha),
            CreateColor(top[1], top[2], top[3], alpha))
    else
        tex:SetVertexColor(top[1], top[2], top[3], alpha)
    end
end

-- Hides the art of UIPanelButtonTemplate so only the skin shows.
local function StripTemplate(btn)
    for _, key in ipairs({"Left", "Right", "Middle", "Center", "LeftDisabled", "RightDisabled", "MiddleDisabled"}) do
        local part = btn[key]
        if type(part) == "table" and part.Hide then
            part:Hide()
        end
    end
    for _, setter in ipairs({"SetNormalTexture", "SetPushedTexture", "SetDisabledTexture", "SetHighlightTexture"}) do
        if btn[setter] then
            pcall(btn[setter], btn, "")
        end
    end
end

-- opts: boost (multiplies the colors handed to SetBackdropColor), template (strip the Blizzard art).
-- Afterwards btn:SetSkinColor(r, g, b, a) sets the color; SetBackdropColor does the same, so the
-- buttons that used to paint a backdrop keep working. SetBackdropBorderColor does nothing.
function VCA.SkinButton(btn, r, g, b, opts)
    opts = opts or {}
    if opts.template then
        StripTemplate(btn)
        if btn.SetNormalFontObject then
            btn:SetNormalFontObject("VCAFontHighlight")
            btn:SetHighlightFontObject("VCAFontHighlight")
        end
    elseif btn.SetBackdrop then
        pcall(btn.SetBackdrop, btn, nil)
    end

    local mid = btn:CreateTexture(nil, "BACKGROUND")
    local left = btn:CreateTexture(nil, "BACKGROUND")
    local right = btn:CreateTexture(nil, "BACKGROUND")
    local tl = btn:CreateTexture(nil, "BACKGROUND")
    local br = btn:CreateTexture(nil, "BACKGROUND")
    -- the chosen bar style (game or LibSharedMedia texture) paints over the gradient
    local bar = btn:CreateTexture(nil, "ARTWORK")
    bar:SetAllPoints(btn)
    bar:Hide()
    local edge = btn:CreateTexture(nil, "BACKGROUND", nil, -8)
    edge:SetPoint("TOPLEFT", btn, "TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0, 0, 0, 0.9)
    edge:Hide()
    for _, t in ipairs({mid, left, right}) do
        t:SetTexture(WHITE)
    end
    tl:SetTexture(CORNER)
    br:SetTexture(CORNER)
    br:SetTexCoord(1, 0, 1, 0)

    local color = {r or 0.3, g or 0.3, b or 0.3}
    local alpha, boost = 1, opts.boost or 1
    local factor = 1 -- hover / pressed / disabled brightness

    local function Redraw()
        local h = tonumber(btn:GetHeight())
        if not h or h <= 0 then
            return
        end
        local cut = math.min(CUT, math.floor(h / 3))
        local cr, cg, cb = Clamp(color[1] * boost * factor), Clamp(color[2] * boost * factor),
            Clamp(color[3] * boost * factor)
        local top = {Clamp(cr * 1.25 + 0.04), Clamp(cg * 1.25 + 0.04), Clamp(cb * 1.25 + 0.04)}
        local bottom = {cr * 0.68, cg * 0.68, cb * 0.68}
        local function At(f)
            return {Lerp(top[1], bottom[1], f), Lerp(top[2], bottom[2], f), Lerp(top[3], bottom[3], f)}
        end
        mid:ClearAllPoints()
        mid:SetPoint("TOPLEFT", btn, "TOPLEFT", cut, 0)
        mid:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -cut, 0)
        left:ClearAllPoints()
        left:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, -cut)
        left:SetPoint("BOTTOMRIGHT", btn, "BOTTOMLEFT", cut, 0)
        right:ClearAllPoints()
        right:SetPoint("TOPLEFT", btn, "TOPRIGHT", -cut, 0)
        right:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, cut)
        tl:ClearAllPoints()
        tl:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        tl:SetSize(cut, cut)
        br:ClearAllPoints()
        br:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
        br:SetSize(cut, cut)
        Paint(mid, top, bottom, alpha)
        Paint(left, At(cut / h), bottom, alpha)
        Paint(right, top, At((h - cut) / h), alpha)
        local c1 = At(cut * 0.67 / h)
        tl:SetVertexColor(c1[1], c1[2], c1[3], alpha)
        local c2 = At(1 - cut * 0.33 / h)
        br:SetVertexColor(c2[1], c2[2], c2[3], alpha)
        local path = VCA.BarStyles and VCA.BarStyles.Current()
        for _, t in ipairs({mid, left, right, tl, br}) do
            t:SetShown(not path)
        end
        bar:SetShown(path and true or false)
        edge:SetShown(path and true or false)
        if path then
            bar:SetTexture(path)
            bar:SetVertexColor(Clamp(cr * 1.3 + 0.03), Clamp(cg * 1.3 + 0.03), Clamp(cb * 1.3 + 0.03), alpha)
        end
    end
    VCA.BarStyles.RegisterButton(btn, Redraw)

    function btn:SetSkinColor(nr, ng, nb, na)
        color[1], color[2], color[3] = nr, ng, nb
        alpha = na or 1
        Redraw()
    end
    btn.SetBackdropColor = btn.SetSkinColor
    btn.SetBackdropBorderColor = function() end

    local function Level()
        if btn.IsEnabled and btn:IsEnabled() == false then
            factor = 0.45
        elseif btn.vcaDown then
            factor = 0.75
        elseif btn.vcaOver then
            factor = 1.22
        else
            factor = 1
        end
        Redraw()
    end
    btn:HookScript("OnEnter", function()
        btn.vcaOver = true
        Level()
    end)
    btn:HookScript("OnLeave", function()
        btn.vcaOver, btn.vcaDown = false, false
        Level()
    end)
    btn:HookScript("OnMouseDown", function()
        btn.vcaDown = true
        Level()
    end)
    btn:HookScript("OnMouseUp", function()
        btn.vcaDown = false
        Level()
    end)
    btn:HookScript("OnEnable", Level)
    btn:HookScript("OnDisable", Level)
    -- The label always fits: it shrinks down to 60%, and past that it is cut with "..."
    local base
    local function Fit()
        local fs = btn.GetFontString and btn:GetFontString()
        local bw = tonumber(btn:GetWidth())
        if not fs or not bw or bw <= 0 then
            return
        end
        base = base or fs:GetTextScale()
        fs:SetTextScale(base)
        fs:SetWidth(0)
        fs:SetWordWrap(true)
        local avail = bw - 2 * (CUT + 6)
        local w = fs:GetStringWidth()
        if w > avail and w > 0 then
            local k = math.max(0.6, avail / w)
            fs:SetTextScale(base * k)
            if w * k > avail then
                fs:SetWordWrap(false)
                fs:SetWidth(avail / (base * k))
            end
        end
    end
    if btn.SetText then
        hooksecurefunc(btn, "SetText", Fit)
    end
    btn:HookScript("OnSizeChanged", function()
        Redraw()
        Fit()
    end)
    Redraw()
    return btn
end

-- A template button painted with the accent of the theme, or with a fixed color.
VCA.ButtonColors = {green = {0.22, 0.58, 0.15}, red = {0.62, 0.14, 0.15}}

function VCA.SkinTemplateButton(btn, kind)
    local fixed = VCA.ButtonColors[kind]
    VCA.SkinButton(btn, fixed and fixed[1], fixed and fixed[2], fixed and fixed[3], {template = true})
    if not fixed then
        VCA.OnTheme(function()
            local a = VCA.Theme.accent
            btn:SetSkinColor(a[1] * 0.6, a[2] * 0.6, a[3] * 0.6, 1)
        end)
    end
end
