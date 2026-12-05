local addonName, ns = ...

ns.UI = ns.UI or {}
local UI = ns.UI

local CreateFrame = CreateFrame
local type        = type
local pairs       = pairs
local unpack      = unpack
local tostring    = tostring

local MEDIA = "Interface\\AddOns\\TenUI\\Media\\UI\\"
local FONTS = "Interface\\AddOns\\TenUI\\Media\\Fonts\\"

local Theme = {
    color = {
        bg          = { 0.020, 0.031, 0.063, 0.96 },
        bgOverlay   = { 0.023, 0.015, 0.061, 0.42 },
        panel       = { 0.075, 0.055, 0.169, 0.92 },
        panelLight  = { 0.047, 0.063, 0.118, 0.95 },
        input       = { 0.027, 0.020, 0.071, 0.92 },
        line        = { 0.663, 0.706, 0.820, 0.55 },
        lineSoft    = { 0.38, 0.38, 0.54, 0.65 },
        lineFaint   = { 0.26, 0.26, 0.36, 0.22 },
        text        = { 0.865, 0.875, 0.933, 1.0 },
        textBright  = { 0.92, 0.94, 1.0, 1.0 },
        textDim     = { 0.72, 0.74, 0.83, 1.0 },
        textFaint   = { 0.57, 0.58, 0.68, 1.0 },
        accent      = { 0.220, 0.784, 1.0, 1.0 },
        accentDim   = { 0.220, 0.784, 1.0, 0.45 },
        violet      = { 0.549, 0.271, 1.0, 1.0 },
        violetDim   = { 0.549, 0.271, 1.0, 0.40 },
        danger      = { 1.0, 0.35, 0.38, 1.0 },
        hover       = { 1.0, 1.0, 1.0, 0.05 },
        selected    = { 0.549, 0.271, 1.0, 0.18 },
        section     = { 0.092, 0.083, 0.16, 0.92 },
    },
    spacing = {
        pad        = 10,
        gap        = 8,
        rowGap     = 6,
        previewH   = 96,
        controlH   = 24,
        rowW       = 340,
        sectionGap = 14,
    },
    texture = {
        nebula   = MEDIA .. "midnight_duality.tga",
        panel    = MEDIA .. "panel_bg.tga",
        pixel    = MEDIA .. "pixel.tga",
        edgeGlow = MEDIA .. "edge_glow.tga",
        glowSoft = MEDIA .. "glow_soft.tga",
        logo     = MEDIA .. "logo_tenui.tga",
        minimap  = MEDIA .. "minimap_icon.tga",
    },
    font = {
        regular  = FONTS .. "SourceSans3-Regular.ttf",
        medium   = FONTS .. "SourceSans3-Medium.ttf",
        semibold = FONTS .. "Inter-SemiBold.ttf",
        fallback = "Fonts\\FRIZQT__.TTF",
    },
}

UI.Theme = Theme

local fontSpecs = {}

local function applyFont(fo, path, size, flags)
    local ok = pcall(fo.SetFont, fo, path, size, flags or "")
    if not ok or not fo:GetFont() then
        fo:SetFont(Theme.font.fallback, size, flags or "")
    end
end

local function makeFontObject(name, path, size, flags)
    local fo = _G[name] or CreateFont(name)
    applyFont(fo, path, size, flags)
    fontSpecs[#fontSpecs + 1] = { fo, path, size, flags }
    -- A soft drop shadow keeps small text legible over the window art.
    fo:SetShadowOffset(1, -1)
    fo:SetShadowColor(0, 0, 0, .85)
    return fo
end
UI.MakeFont = makeFontObject

-- Font replacers (e.g. NaowhUI) rewrite every named font object, ours included;
-- restore TenUI's faces whenever one of its windows opens.
function UI.ReapplyFonts()
    for _, s in ipairs(fontSpecs) do applyFont(s[1], s[2], s[3], s[4]) end
end

UI.Fonts = {
    header  = makeFontObject("TenUI_FontHeader",  Theme.font.semibold, 15),
    title   = makeFontObject("TenUI_FontTitle",   Theme.font.semibold, 13),
    section = makeFontObject("TenUI_FontSection", Theme.font.semibold, 11),
    label   = makeFontObject("TenUI_FontLabel",   Theme.font.medium,   14),
    nav     = makeFontObject("TenUI_FontNav",     Theme.font.medium,   14),
    value   = makeFontObject("TenUI_FontValue",   Theme.font.regular,  14),
    small   = makeFontObject("TenUI_FontSmall",   Theme.font.regular,  13),
}

local BARFX = "Interface\\AddOns\\TenUI\\Media\\BarFX\\"

local BARFX_FORCES = {
    "Void", "Shadow", "Fire", "Ice", "Light", "Nature",
    "Unholy", "Frost", "Chaos", "Cosmic",
}

UI.BarFXForces = BARFX_FORCES

do
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true) or nil
    if LSM then
        for i = 1, #BARFX_FORCES do
            local force = BARFX_FORCES[i]
            pcall(LSM.Register, LSM, "statusbar", "TenUI " .. force, BARFX .. force:lower() .. ".tga")
        end
    end
end

function UI.Rect(parent, layer, color)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(unpack(color or Theme.color.panel))
    return t
end

function UI.Text(parent, fontObj, color, text)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(fontObj or UI.Fonts.label)
    fs:SetTextColor(unpack(color or Theme.color.text))
    if text then fs:SetText(tostring(text)) end
    return fs
end

function UI.Border(frame, color, layer)
    color = color or Theme.color.line
    local edges = {}
    local function side()
        local t = frame:CreateTexture(nil, layer or "BORDER")
        t:SetColorTexture(unpack(color))
        edges[#edges + 1] = t
        return t
    end
    local top = side()
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    top:SetHeight(1)
    local bot = side()
    bot:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    bot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    bot:SetHeight(1)
    local lft = side()
    lft:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -1)
    lft:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 1)
    lft:SetWidth(1)
    local rgt = side()
    rgt:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -1)
    rgt:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 1)
    rgt:SetWidth(1)
    local api = { edges = edges }
    function api.SetColor(r, g, b, a)
        for i = 1, #edges do
            edges[i]:SetColorTexture(r, g, b, a or 1)
        end
    end
    function api.SetShown(shown)
        for i = 1, #edges do
            edges[i]:SetShown(shown)
        end
    end
    return api
end

function UI.GlowLine(parent, layer, color)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(Theme.texture.edgeGlow)
    local c = color or Theme.color.violet
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    return t
end

function UI.Glow(parent, layer, color)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(Theme.texture.glowSoft)
    local c = color or Theme.color.violet
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    return t
end

local function cornerAccents(frame, size, color)
    local plate = (size or 12) >= 12 and "corner_void_orb" or "card_corner_inlay"
    local length = (size or 12) * (plate == "corner_void_orb" and 2.1 or 1.4)
    for _, point in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local left, top = point:find("LEFT"), point:find("TOP")
        local t = frame:CreateTexture(nil, "OVERLAY", nil, 5)
        t:SetTexture(MEDIA .. plate .. ".tga")
        t:SetSize(length, length)
        t:SetTexCoord(left and 0 or 1, left and 1 or 0, top and 0 or 1, top and 1 or 0)
        t:SetPoint(point, frame, point, left and -2 or 2, top and 2 or -2)
    end
end

UI.CornerAccents = cornerAccents

function UI.SkinPanel(frame, opts)
    opts = opts or {}
    local bg = UI.Rect(frame, "BACKGROUND", opts.color or Theme.color.panel)
    bg:SetAllPoints(frame)
    local border
    if opts.border ~= false then
        border = UI.Border(frame, opts.borderColor or Theme.color.lineSoft)
    end
    return { bg = bg, border = border }
end

function UI.SkinPreview(frame)
    UI.SkinPanel(frame, { color = { .045, .032, .10, .62 } })
    frame:SetHeight(Theme.spacing.previewH)
end

-- Only the upper 1024 x 728 texels contain artwork; the TGA canvas is 1024².
local ART_HEIGHT = 728 / 1024

local function windowTrim(frame)
    -- Draw outside the content rectangle. The rails stretch while the mitres
    -- and keystones retain their proportions at every options-window scale.
    local trim = CreateFrame("Frame", nil, frame)
    trim:SetPoint("TOPLEFT", -8, 8)
    trim:SetPoint("BOTTOMRIGHT", 8, -8)
    trim:SetFrameLevel(frame:GetFrameLevel() + 12)
    trim:EnableMouse(false)
    for i, color in ipairs({ {0.08,0.07,0.13,1}, {0.59,0.59,0.69,1},
        {0.32,0.31,0.41,1}, {0.22,0.20,0.30,1}, {0.13,0.12,0.21,1},
        {0.48,0.44,0.58,1}, {0.09,0.08,0.15,1} }) do
        local rail = CreateFrame("Frame", nil, trim)
        rail:SetPoint("TOPLEFT", i-1, 1-i)
        rail:SetPoint("BOTTOMRIGHT", 1-i, i-1)
        UI.Border(rail, color)
    end
    local bezel = CreateFrame("Frame", nil, trim)
    bezel:SetAllPoints()
    bezel:SetFrameLevel(trim:GetFrameLevel() + 2)
    bezel:EnableMouse(false)
    local function ornament(asset, point, width, height, left, top, x, y)
        local tex = bezel:CreateTexture(nil, "OVERLAY", nil, 5)
        tex:SetTexture(MEDIA .. asset .. ".tga")
        tex:SetSize(width, height)
        tex:SetTexCoord(left and 0 or 1, left and 1 or 0, top and 0 or 1, top and 1 or 0)
        tex:SetPoint(point, trim, point, x or 0, y or 0)
    end
    for _, point in ipairs({"TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT"}) do
        ornament("window_mitre", point, 51, 51, point:find("LEFT"), point:find("TOP"))
    end
    ornament("window_keystone", "LEFT", 19, 38, true, true, -2, 0)
    ornament("window_keystone", "RIGHT", 19, 38, false, true, 2, 0)
    ornament("window_lintel", "BOTTOM", 51, 12, true, false, 0, -2)
    return trim
end

function UI.SkinWindow(frame, opts)
    opts = opts or {}
    frame:HookScript("OnShow", UI.ReapplyFonts)
    local bounds = opts.corners == false and frame or windowTrim(frame)
    -- Art and backing share the outermost rail's anchors, including fractional
    -- UI scales. No screen pixels can show through the bevel or the mitres.
    local backing = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    backing:SetColorTexture(.042, .031, .072, 1)
    backing:SetAllPoints(bounds)
    local artwork = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    artwork:SetTexture(Theme.texture.nebula)
    artwork:SetAllPoints(bounds)
    artwork:SetVertexColor(1, 1, 1, opts.nebulaAlpha or 1)
    local function fitArtwork()
        local w, h = bounds:GetSize()
        if w <= 0 or h <= 0 then return end
        local u = math.min(1, w / h * ART_HEIGHT)
        local v = math.min(ART_HEIGHT, h / w)
        artwork:SetTexCoord((1-u)/2, (1+u)/2, (ART_HEIGHT-v)/2, (ART_HEIGHT+v)/2)
    end
    bounds:HookScript("OnSizeChanged", fitArtwork)
    fitArtwork()
    local overlay = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
    overlay:SetColorTexture(unpack(Theme.color.bgOverlay))
    overlay:SetAllPoints(bounds)
    local border = UI.Border(frame, Theme.color.line, "OVERLAY")
    return { nebula=artwork, overlay=overlay, backing=backing, bounds=bounds, border=border }
end

-- Darkens a region over the window art for legibility, fading from left to right alpha.
function UI.Scrim(region, left, right)
    local t = region:CreateTexture(nil, "BACKGROUND", nil, -8)
    t:SetAllPoints(region)
    t:SetColorTexture(1, 1, 1, 1)
    t:SetGradient("HORIZONTAL", CreateColor(.016, .012, .043, left), CreateColor(.016, .012, .043, right or left))
    return t
end

local function makeCrossIcon(btn, size, color)
    size = size or 9
    local a = btn:CreateTexture(nil, "ARTWORK")
    a:SetColorTexture(unpack(color or Theme.color.textDim))
    a:SetSize(size, 1.2)
    a:SetPoint("CENTER")
    a:SetRotation(math.rad(45))
    local b = btn:CreateTexture(nil, "ARTWORK")
    b:SetColorTexture(unpack(color or Theme.color.textDim))
    b:SetSize(size, 1.2)
    b:SetPoint("CENTER")
    b:SetRotation(math.rad(-45))
    return a, b
end

function UI.CreateCloseButton(parent, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(20, 20)
    local t1, t2 = makeCrossIcon(btn, 9, Theme.color.textDim)
    btn:SetScript("OnEnter", function()
        t1:SetColorTexture(unpack(Theme.color.danger))
        t2:SetColorTexture(unpack(Theme.color.danger))
    end)
    btn:SetScript("OnLeave", function()
        t1:SetColorTexture(unpack(Theme.color.textDim))
        t2:SetColorTexture(unpack(Theme.color.textDim))
    end)
    btn:SetScript("OnClick", function()
        if type(onClick) == "function" then pcall(onClick) end
    end)
    return btn
end

local function makeChevronIcon(btn, dir, size, color)
    size = size or 7
    local c = color or Theme.color.textDim
    local rot = dir == "up" and 1 or -1
    local a = btn:CreateTexture(nil, "ARTWORK")
    a:SetColorTexture(unpack(c))
    a:SetSize(size, 1.2)
    a:SetPoint("CENTER", btn, "CENTER", -size * 0.36, 0)
    a:SetRotation(math.rad(38 * rot))
    local b = btn:CreateTexture(nil, "ARTWORK")
    b:SetColorTexture(unpack(c))
    b:SetSize(size, 1.2)
    b:SetPoint("CENTER", btn, "CENTER", size * 0.36, 0)
    b:SetRotation(math.rad(-38 * rot))
    return a, b
end

function UI.CreateGlyphButton(parent, kind, onClick, opts)
    opts = opts or {}
    local btn = CreateFrame("Button", nil, parent)
    local size = opts.size or 16
    btn:SetSize(size, size)
    local bg = UI.Rect(btn, "BACKGROUND", { 0, 0, 0, 0 })
    bg:SetAllPoints(btn)
    local baseColor = opts.color or Theme.color.textDim
    local hoverColor = opts.hoverColor or (kind == "x" and Theme.color.danger or Theme.color.textBright)
    local t1, t2
    if kind == "x" then
        t1, t2 = makeCrossIcon(btn, opts.glyphSize or 7, baseColor)
    else
        t1, t2 = makeChevronIcon(btn, kind, opts.glyphSize or 7, baseColor)
    end
    btn:SetScript("OnEnter", function()
        bg:SetColorTexture(unpack(Theme.color.hover))
        t1:SetColorTexture(unpack(hoverColor))
        t2:SetColorTexture(unpack(hoverColor))
    end)
    btn:SetScript("OnLeave", function()
        bg:SetColorTexture(0, 0, 0, 0)
        t1:SetColorTexture(unpack(baseColor))
        t2:SetColorTexture(unpack(baseColor))
    end)
    btn:SetScript("OnClick", function()
        if type(onClick) == "function" then pcall(onClick) end
    end)
    function btn.SetEnabledVisual(self, enabled)
        if enabled then
            self:Enable()
            self:SetAlpha(1)
        else
            self:Disable()
            self:SetAlpha(0.3)
            bg:SetColorTexture(0, 0, 0, 0)
            t1:SetColorTexture(unpack(baseColor))
            t2:SetColorTexture(unpack(baseColor))
        end
    end
    return btn
end

function UI.CreateHeader(parent, opts)
    opts = opts or {}
    local h = CreateFrame("Frame", nil, parent)
    h:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    h:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    h:SetHeight(opts.height or 40)
    local bg = UI.Rect(h, "BACKGROUND", { 0.016, 0.024, 0.051, 0.48 })
    bg:SetAllPoints(h)
    local logo = h:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(Theme.texture.logo)
    logo:SetSize(110, 27.5)
    logo:SetPoint("LEFT", h, "LEFT", 12, 0)
    local divider = h:CreateTexture(nil, "OVERLAY")
    divider:SetColorTexture(.36, .32, .55, .85)
    divider:SetHeight(1)
    -- The eclipse orb sits on the stem of the art's top ornament, under its diamond.
    local clasp = h:CreateTexture(nil, "OVERLAY", nil, 1)
    clasp:SetTexture(MEDIA .. "divider_clash_eclipse.tga")
    clasp:SetSize(512, 32)
    clasp:SetPoint("CENTER", divider, "CENTER")
    divider:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, -4)
    divider:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, -4)
    h.logo = logo
    h.bg = bg
    return h
end

function UI.CreateFooter(parent, text, opts)
    opts = opts or {}
    local fbar = CreateFrame("Frame", nil, parent)
    fbar:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
    fbar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    fbar:SetHeight(opts.height or 28)
    local bg = UI.Rect(fbar, "BACKGROUND", { 0.016, 0.024, 0.051, 0.48 })
    bg:SetAllPoints(fbar)
    local line = fbar:CreateTexture(nil, "BORDER")
    line:SetColorTexture(unpack(Theme.color.lineFaint))
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", fbar, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", fbar, "TOPRIGHT", 0, 0)
    local fs = UI.Text(fbar, UI.Fonts.small, Theme.color.textFaint, text)
    fs:SetPoint("CENTER", fbar, "CENTER", 0, 0)
    fbar.text = fs
    return fbar
end

function UI.CreateNavigationHeading(parent, text)
    local heading = CreateFrame("Frame", nil, parent)
    heading:SetHeight(24)
    local label = UI.Text(heading, UI.Fonts.section, {0.80, 0.72, 0.99, 1}, text)
    label:SetPoint("LEFT", 9, 0)
    local rule = UI.Rect(heading, "ARTWORK", {0.59, 0.53, 0.72, .60})
    rule:SetHeight(1)
    rule:SetPoint("LEFT", label, "RIGHT", 7, 0)
    rule:SetPoint("RIGHT", -8, 0)
    return heading
end

-- Call after creating one row of peer controls; anchor chains reflow when sized.
function UI.SizePeers(buttons, height, minimumWidth)
    local width = minimumWidth or 0
    for _, button in ipairs(buttons) do width = math.max(width, button:GetWidth()) end
    for _, button in ipairs(buttons) do button:SetSize(math.ceil(width), height or Theme.spacing.controlH) end
    return math.ceil(width)
end

function UI.CreateSidebarItem(parent, label, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(160, 26)
    local bg = UI.Rect(btn, "BACKGROUND", { 0, 0, 0, 0 })
    bg:SetAllPoints(btn)
    local edge = btn:CreateTexture(nil, "BORDER")
    edge:SetTexture(MEDIA .. "bracket_alleria_chevron.tga")
    edge:SetVertexColor(.82, .80, 1)
    edge:SetWidth(10)
    edge:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, -2)
    edge:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 2)
    edge:Hide()
    local marker = UI.Rect(btn, "ARTWORK", Theme.color.violet)
    marker:SetSize(4, 4)
    marker:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
    marker:SetRotation(math.pi / 4)
    marker:Hide()
    local fs = UI.Text(btn, UI.Fonts.nav, Theme.color.textDim, label)
    -- Keeps "Cooldown Manager" whole down to ~0.8 screen pixels per UI unit, where glyph rounding widens text most.
    fs:SetPoint("LEFT", btn, "LEFT", 18, 0)
    fs:SetPoint("RIGHT", marker, "LEFT", -5, 0)
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    btn.label = fs
    btn._selected = false
    function btn.SetSelected(self, sel)
        self._selected = sel and true or false
        if self._selected then
            edge:Show()
            marker:Show()
            bg:SetColorTexture(unpack(Theme.color.selected))
            fs:SetTextColor(unpack(Theme.color.textBright))
        else
            edge:Hide()
            marker:Hide()
            bg:SetColorTexture(0, 0, 0, 0)
            fs:SetTextColor(unpack(Theme.color.textDim))
        end
    end
    btn:SetScript("OnEnter", function(self)
        if not self._selected then
            bg:SetColorTexture(unpack(Theme.color.hover))
            fs:SetTextColor(unpack(Theme.color.text))
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if not self._selected then
            bg:SetColorTexture(0, 0, 0, 0)
            fs:SetTextColor(unpack(Theme.color.textDim))
        end
    end)
    btn:SetScript("OnClick", function()
        if type(onClick) == "function" then pcall(onClick) end
    end)
    return btn
end

function UI.CreateTabButton(parent, label, onClick)
    local btn = CreateFrame("Button", nil, parent)
    local fs = UI.Text(btn, UI.Fonts.label, Theme.color.textDim, label)
    local fill = UI.Rect(btn, "BACKGROUND", Theme.color.input)
    fill:SetAllPoints()
    local border = UI.Border(btn, Theme.color.lineSoft)
    fs:SetPoint("CENTER", btn, "CENTER", 0, 1)
    btn:SetSize(math.max(fs:GetStringWidth() + 20, 50), 26)
    local underline = btn:CreateTexture(nil, "ARTWORK")
    underline:SetColorTexture(unpack(Theme.color.accent))
    underline:SetHeight(2)
    underline:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 4, 0)
    underline:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -4, 0)
    underline:Hide()
    btn.label = fs
    btn._selected = false
    function btn.SetSelected(self, sel)
        self._selected = sel and true or false
        if self._selected then
            fill:SetColorTexture(unpack(Theme.color.selected))
            border.SetColor(unpack(Theme.color.violetDim))
            underline:Show()
            fs:SetTextColor(unpack(Theme.color.textBright))
        else
            fill:SetColorTexture(unpack(Theme.color.input))
            border.SetColor(unpack(Theme.color.lineSoft))
            underline:Hide()
            fs:SetTextColor(unpack(Theme.color.textDim))
        end
    end
    btn:SetScript("OnEnter", function(self)
        if not self._selected then fs:SetTextColor(unpack(Theme.color.text)) end
    end)
    btn:SetScript("OnLeave", function(self)
        if not self._selected then fs:SetTextColor(unpack(Theme.color.textDim)) end
    end)
    btn:SetScript("OnClick", function()
        if type(onClick) == "function" then pcall(onClick) end
    end)
    return btn
end

function UI.CreateScrollSection(parent)
    local container = CreateFrame("Frame", nil, parent)

    local sf = CreateFrame("ScrollFrame", nil, container)
    sf:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -12, 0)

    local sc = CreateFrame("Frame", nil, sf)
    sc:SetWidth(1)
    sc:SetHeight(1)
    sf:SetScrollChild(sc)
    sf:SetScript("OnSizeChanged", function(_, w)
        if w and w > 0 then sc:SetWidth(w) end
    end)

    local bar = CreateFrame("Slider", nil, container)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(6)
    bar:SetPoint("TOPRIGHT", container, "TOPRIGHT", -2, 0)
    bar:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -2, 0)
    local track = UI.Rect(bar, "BACKGROUND", { 1, 1, 1, 0.05 })
    track:SetPoint("TOPLEFT", bar, "TOPLEFT", 1, 0)
    track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -1, 0)
    bar:SetThumbTexture(Theme.texture.pixel)
    local thumb = bar:GetThumbTexture()
    thumb:SetSize(4, 40)
    thumb:SetVertexColor(Theme.color.violet[1], Theme.color.violet[2], Theme.color.violet[3], 0.55)
    bar:SetMinMaxValues(0, 0)
    bar:SetValue(0)
    bar:SetValueStep(1)
    bar:Hide()

    local syncing = false
    bar:SetScript("OnValueChanged", function(_, v)
        if syncing then return end
        syncing = true
        sf:SetVerticalScroll(v)
        syncing = false
    end)
    sf:SetScript("OnVerticalScroll", function(_, off)
        if syncing then return end
        syncing = true
        bar:SetValue(off)
        syncing = false
    end)
    sf:SetScript("OnScrollRangeChanged", function(_, _, yrange)
        yrange = yrange or 0
        if yrange > 1 then
            bar:SetMinMaxValues(0, yrange)
            local visible = sf:GetHeight() or 1
            local total = visible + yrange
            local frac = visible / total
            thumb:SetHeight(math.max(20, (bar:GetHeight() or 100) * frac))
            bar:Show()
        else
            bar:SetMinMaxValues(0, 0)
            bar:SetValue(0)
            bar:Hide()
        end
    end)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(_, delta)
        local cur = sf:GetVerticalScroll() or 0
        local _, maxV = bar:GetMinMaxValues()
        local target = cur - delta * 44
        if target < 0 then target = 0 end
        if target > (maxV or 0) then target = maxV or 0 end
        sf:SetVerticalScroll(target)
    end)

    container.scrollFrame = sf
    container.scrollChild = sc
    container.scrollBar = bar
    return container, sc
end

function UI.AttachTooltip(frame, title, body)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local t = type(title) == "function" and title() or title
        if t then
            GameTooltip:SetText(tostring(t), Theme.color.text[1], Theme.color.text[2], Theme.color.text[3], 1, true)
        end
        local b = type(body) == "function" and body() or body
        if b then
            GameTooltip:AddLine(tostring(b), Theme.color.textDim[1], Theme.color.textDim[2], Theme.color.textDim[3], true)
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end
