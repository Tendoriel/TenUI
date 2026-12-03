local addonName, ns = ...

local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local GameTooltip = GameTooltip
local IsShiftKeyDown = IsShiftKeyDown
local GetCursorPosition = GetCursorPosition
local IsMouseButtonDown = IsMouseButtonDown
local UIParent = UIParent
local pairs = pairs
local type = type
local tonumber = tonumber
local math = math
local math_max = math.max
local math_min = math.min
local math_abs = math.abs
local math_floor = math.floor

local SHIFT_AXIS_THRESH = 3

local EditMode = {}
ns.EditMode = EditMode

local editModeActive = false

local overlays = {}

local OVERLAY_BG            = { 0, 0, 0, 0.55 }
local OVERLAY_EDGE         = { 1, 1, 1, 0.30 }
local OVERLAY_EDGE_SELECTED = { 0.31, 0.76, 0.97, 0.95 }
local OVERLAY_BG_SELECTED   = { 0.06, 0.18, 0.24, 0.65 }
local LABEL_COLOR          = { 1, 1, 1 }

local selectedOverlay = nil

local NUDGE_SIZE          = 14
local NUDGE_GAP           = 3
local NUDGE_REPEAT_DELAY  = 0.35
local NUDGE_REPEAT_PERIOD = 0.10
local NUDGE_COARSE        = 10
local NUDGE_FINE          = 1
local NUDGE_BG            = { 0.05, 0.05, 0.05, 0.85 }
local NUDGE_BG_HOVER      = { 0.31, 0.76, 0.97, 0.95 }
local NUDGE_ARROW_COLOR   = { 1, 1, 1, 0.9 }

local function out(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff4fc3f7TenUI|r: " .. tostring(msg))
end

local function makeBorder(parent, edgeColor)
    local r, g, b, a = edgeColor[1], edgeColor[2], edgeColor[3], edgeColor[4]
    local function side()
        local t = parent:CreateTexture(nil, "BORDER")
        t:SetColorTexture(r, g, b, a)
        return t
    end
    local top, bottom, left, right = side(), side(), side(), side()
    top:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    ns.Pixel.Edge(top, parent, true)
    bottom:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    ns.Pixel.Edge(bottom, parent, true)
    left:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
    ns.Pixel.Edge(left, parent, false)
    right:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    ns.Pixel.Edge(right, parent, false)
    return { top, bottom, left, right }
end

local function setBorderColor(sides, c)
    if not sides then return end
    for i = 1, #sides do
        sides[i]:SetColorTexture(c[1], c[2], c[3], c[4])
    end
end

local function anchorParent()
    return ns.anchorParent or UIParent
end

local function cursorCenterRelative()
    local scale = anchorParent():GetEffectiveScale()
    if not scale or scale == 0 then scale = 1 end
    local mx, my = GetCursorPosition()
    mx = mx / scale
    my = my / scale
    local pcx, pcy = anchorParent():GetCenter()
    if not pcx or not pcy then return nil end
    return mx - pcx, my - pcy, scale
end

local function snapAnchorLive(self, anchor, rawCX, rawCY)
    local p = anchorParent()
    local w = self._dragHalfW * 2
    local h = self._dragHalfH * 2
    local sx, sy, gx, gy = ns.Anchors:GetSnapPoint(rawCX, rawCY, w, h, anchor.anchorName)

    local pw = p:GetWidth()  or UIParent:GetWidth()  or 1920
    local ph = p:GetHeight() or UIParent:GetHeight() or 1080
    local halfScreenW = pw * 0.5
    local halfScreenH = ph * 0.5
    sx = math_max(-halfScreenW + self._dragHalfW, math_min(halfScreenW - self._dragHalfW, sx))
    sy = math_max(-halfScreenH + self._dragHalfH, math_min(halfScreenH - self._dragHalfH, sy))

    anchor:ClearAllPoints()
    anchor:SetPoint("CENTER", p, "CENTER", sx, sy)

    self:ClearAllPoints()
    self:SetAllPoints(anchor)

    ns.Anchors:UpdateSnapGuides(gx, gy)
end

local function overlay_OnUpdate(self)
    local anchor = self.anchor
    if not anchor or not self._dragging then return end

    local cx, cy = cursorCenterRelative()
    if not cx then return end

    local rawCX = cx + self._dragOffX
    local rawCY = cy + self._dragOffY

    if IsShiftKeyDown() then
        if not self._shiftAxis then
            local adx = math_abs(rawCX - self._dragStartCX)
            local ady = math_abs(rawCY - self._dragStartCY)
            if adx > SHIFT_AXIS_THRESH or ady > SHIFT_AXIS_THRESH then
                self._shiftAxis = (adx >= ady) and "X" or "Y"
            end
        end
        if self._shiftAxis == "X" then
            rawCY = self._dragStartCY
        elseif self._shiftAxis == "Y" then
            rawCX = self._dragStartCX
        end
    else
        self._shiftAxis = nil
    end

    snapAnchorLive(self, anchor, rawCX, rawCY)

    if not IsMouseButtonDown("LeftButton") then
        local stop = self:GetScript("OnDragStop")
        if stop then stop(self) end
    end
end

local session, previous, toolbar
local movableReminders = { "ClassReminders", "CombatAlerts", "StealthTracking", "TalentReminder" }
local previousLocks = {}
local function capture()
    local p = ns:GetProfile()
    local scope = p.specScopes and p.specScopes[ns:GetSpecScopeKey()]
    local positions = {}
    for _, key in ipairs(movableReminders) do
        local mod = ns[key]
        local frame = mod and (mod.frame or mod.banner)
        local opts = frame and frame._tenuiDragOptions and frame._tenuiDragOptions()
        if opts then positions[key] = { opts.point, opts.x, opts.y } end
    end
    return { profile = p, spec = ns:GetSpecScopeKey(), positions = positions, base = CopyTable(p.anchors or {}),
        scoped = scope and scope.anchors and CopyTable(scope.anchors) }
end

function EditMode:RecordMove()
    if editModeActive then previous = capture() end
end

local function restore(snapshot)
    if not snapshot or snapshot.profile ~= ns:GetProfile() or snapshot.spec ~= ns:GetSpecScopeKey() or InCombatLockdown() then return end
    snapshot.profile.anchors = CopyTable(snapshot.base)
    local scope = snapshot.profile.specScopes and snapshot.profile.specScopes[snapshot.spec]
    if scope then scope.anchors = snapshot.scoped and CopyTable(snapshot.scoped) end
    ns.Anchors:ApplyProfile()
    for key, pos in pairs(snapshot.positions) do
        local mod = ns[key]
        local frame = mod.frame or mod.banner
        local opts = frame and frame._tenuiDragOptions and frame._tenuiDragOptions()
        if opts then
            opts.point, opts.x, opts.y = pos[1], pos[2], pos[3]
            mod:ApplyOptions()
        end
    end
    if ns.Options:GetCurrentPage() == "layout" then ns.Options:RebuildPage("layout") end
end

local function updateToolbar()
    if not editModeActive then
        if toolbar then toolbar:Hide() end
        return
    end
    if not session or session.profile ~= ns:GetProfile() or session.spec ~= ns:GetSpecScopeKey() then
        session, previous = capture(), nil
    end
    if not toolbar then
        toolbar = CreateFrame("Frame", nil, UIParent)
        toolbar:SetPoint("TOP", 0, -42)
        toolbar:SetSize(484, 28)
        toolbar:SetFrameStrata("FULLSCREEN_DIALOG")
        ns.UI.SkinPanel(toolbar)
        local function button(label, width, x, callback)
            local b = ns.UI.CreateCompactButton(toolbar, label, callback, width)
            b:SetPoint("LEFT", x, 0)
            return b
        end
        local function snap() return ns.Options.GetSnapSettings() end
        toolbar.grid = button("Grid", 84, 6, function() snap().showGrid = not snap().showGrid ns.Anchors:RefreshGridOverlay() updateToolbar() end)
        toolbar.snap = button("Snap", 84, 94, function() snap().enabled = not snap().enabled updateToolbar() end)
        toolbar.step = button("32 px", 62, 182, function()
            local step = snap().gridSize or 32
            snap().gridSize = step < 32 and 32 or step < 64 and 64 or step < 128 and 128 or 16
            ns.Anchors:RefreshGridOverlay()
            updateToolbar()
        end)
        button("Undo", 54, 248, function() restore(previous) previous = nil end)
        button("Cancel", 66, 306, function() restore(session) ns:LockAnchors() end)
        button("Save & Lock", 100, 377, function() ns:LockAnchors() end)
    end
    local settings = ns.Options.GetSnapSettings()
    toolbar.grid.label:SetText(settings.showGrid and "Grid: on" or "Grid: off")
    toolbar.snap.label:SetText(settings.enabled and "Snap: on" or "Snap: off")
    toolbar.step.label:SetText((settings.gridSize or 32) .. " px")
    toolbar:Show()
end

local function overlay_OnDragStart(self)
    if InCombatLockdown() then return end
    if ns:AreAnchorsLocked() then return end
    local anchor = self.anchor
    if not anchor then return end

    previous = capture()
    self._dragging = true
    self._wasDrag = true
    self._shiftAxis = nil

    local cx, cy = cursorCenterRelative()
    if not cx then
        self._dragging = false
        return
    end

    local pcx, pcy = anchorParent():GetCenter()
    local fcx, fcy = anchor:GetCenter()
    local centerX, centerY
    if fcx and fcy and pcx and pcy then
        local scale = anchor:GetEffectiveScale() / anchorParent():GetEffectiveScale()
        centerX = fcx * scale - pcx
        centerY = fcy * scale - pcy
    else
        local p, _, rp, x, y = anchor:GetPoint(1)
        if p == "CENTER" and (rp == "CENTER" or rp == nil) then
            centerX = x or 0
            centerY = y or 0
        else
            centerX = 0
            centerY = 0
        end
    end

    self._dragOffX = centerX - cx
    self._dragOffY = centerY - cy
    self._dragStartCX = centerX
    self._dragStartCY = centerY

    self._dragHalfW = (anchor:GetWidth() or 200) * 0.5
    self._dragHalfH = (anchor:GetHeight() or 32) * 0.5

    snapAnchorLive(self, anchor, centerX, centerY)

    self:SetScript("OnUpdate", overlay_OnUpdate)
end

local function overlay_OnDragStop(self)
    self:SetScript("OnUpdate", nil)
    if ns.Anchors and ns.Anchors.HideSnapGuides then
        ns.Anchors:HideSnapGuides()
    end
    local anchor = self.anchor
    self._dragging = false
    self._shiftAxis = nil
    if not anchor then
        return
    end

    local livePoint, _, liveRel, liveX, liveY = anchor:GetPoint(1)

    self:ClearAllPoints()
    self:SetAllPoints(anchor)

    if ns.Anchors and ns.Anchors.PushTrace then
        ns.Anchors:PushTrace(anchor.anchorName, "DRAGSTOP", {
            point = livePoint, rel = liveRel,
            x = liveX, y = liveY,
        })
    end
    if ns.Debug and ns.Debug.Log then
        ns.Debug:Log("[Anchor] DRAGSTOP name=%s live=%s,%s,%.2f,%.2f",
            anchor.anchorName,
            tostring(livePoint), tostring(liveRel),
            liveX or 0, liveY or 0)
    end
    ns.Anchors:SavePosition(anchor)
    do
        local savedEntry = ns.Anchors:ResolveEntry(anchor.anchorName)
        if savedEntry then
            ns:Fire("ANCHOR_MOVED", anchor.anchorName, savedEntry.x or 0, savedEntry.y or 0)
        elseif liveX then
            ns:Fire("ANCHOR_MOVED", anchor.anchorName, math_floor((liveX or 0) + 0.5), math_floor((liveY or 0) + 0.5))
        end
    end
end

local function nudgeAnchor(anchorName, dx, dy)
    if not anchorName then return end
    if ns:AreAnchorsLocked() then return end
    if not (ns.Anchors and ns.Anchors.SetPositionDirect) then return end
    local entry = ns.Anchors:ResolveEntry(anchorName)
    local cx = (entry and tonumber(entry.x)) or 0
    local cy = (entry and tonumber(entry.y)) or 0
    previous = capture()
    if entry and entry.attachTo then
        local editable = ns.Anchors:GetEditableEntry(anchorName)
        editable.attachX = (entry.attachX or 0) + dx
        editable.attachY = (entry.attachY or -2) + dy
        ns.Anchors:Reapply(anchorName)
    else
        ns.Anchors:SetPositionDirect(anchorName, cx + dx, cy + dy)
    end
    if ns.Auras and type(ns.Auras.RequestRefresh) == "function" then
        pcall(ns.Auras.RequestRefresh, ns.Auras)
    end
    local savedEntry = ns.Anchors:ResolveEntry(anchorName)
    local nx, ny
    if savedEntry then
        nx, ny = savedEntry.x or (cx + dx), savedEntry.y or (cy + dy)
    else
        nx, ny = cx + dx, cy + dy
    end
    ns:Fire("ANCHOR_MOVED", anchorName, nx, ny)
end

local function nudge_step(self)
    local overlay = self:GetParent()
    local anchor = overlay and overlay.anchor
    if not anchor then return end
    local mult = IsShiftKeyDown() and NUDGE_COARSE or NUDGE_FINE
    nudgeAnchor(anchor.anchorName, self.dx * mult, self.dy * mult)
end

local function nudge_OnUpdate(self, elapsed)
    self._held = (self._held or 0) + elapsed
    if self._held < NUDGE_REPEAT_DELAY then return end
    self._accum = (self._accum or 0) + elapsed
    while self._accum >= NUDGE_REPEAT_PERIOD do
        self._accum = self._accum - NUDGE_REPEAT_PERIOD
        nudge_step(self)
    end
end

local function nudge_OnMouseDown(self)
    if ns:AreAnchorsLocked() then return end
    nudge_step(self)
    self._held = 0
    self._accum = 0
    self:SetScript("OnUpdate", nudge_OnUpdate)
    self.bg:SetColorTexture(NUDGE_BG_HOVER[1], NUDGE_BG_HOVER[2], NUDGE_BG_HOVER[3], NUDGE_BG_HOVER[4])
end

local function nudge_OnMouseUp(self)
    self:SetScript("OnUpdate", nil)
    self._held = nil
    self._accum = nil
    self.bg:SetColorTexture(NUDGE_BG[1], NUDGE_BG[2], NUDGE_BG[3], NUDGE_BG[4])
end

local function overlayFocused(overlay)
    if not overlay then return false end
    if overlay._selected then return true end
    if overlay:IsMouseOver() then return true end
    if overlay.nudges then
        for _, b in pairs(overlay.nudges) do
            if b:IsShown() and b:IsMouseOver() then return true end
        end
    end
    return false
end

local function showNudges(overlay)
    if not overlay or not overlay.nudges then return end
    if not overlay._selected then return end
    for _, b in pairs(overlay.nudges) do
        b:Show()
    end
end

local function hideNudges(overlay)
    if not overlay or not overlay.nudges then return end
    for _, b in pairs(overlay.nudges) do
        b:SetScript("OnUpdate", nil)
        b._held = nil
        b._accum = nil
        b.bg:SetColorTexture(NUDGE_BG[1], NUDGE_BG[2], NUDGE_BG[3], NUDGE_BG[4])
        b:Hide()
    end
end

local function applySelectedVisual(overlay)
    if not overlay then return end
    setBorderColor(overlay.border, OVERLAY_EDGE_SELECTED)
    if overlay.bg then
        overlay.bg:SetColorTexture(OVERLAY_BG_SELECTED[1], OVERLAY_BG_SELECTED[2],
            OVERLAY_BG_SELECTED[3], OVERLAY_BG_SELECTED[4])
    end
end

local function applyDeselectedVisual(overlay)
    if not overlay then return end
    setBorderColor(overlay.border, OVERLAY_EDGE)
    if overlay.bg then
        overlay.bg:SetColorTexture(OVERLAY_BG[1], OVERLAY_BG[2], OVERLAY_BG[3], OVERLAY_BG[4])
    end
end

local function deselectOverlay(overlay)
    if not overlay then return end
    overlay._selected = false
    overlay:SetFrameLevel(overlay.baseFrameLevel)
    if selectedOverlay == overlay then selectedOverlay = nil end
    applyDeselectedVisual(overlay)
    if not overlayFocused(overlay) then
        overlay._hover = false
        hideNudges(overlay)
    end
end

local function clearSelection()
    if selectedOverlay then
        deselectOverlay(selectedOverlay)
    end
    selectedOverlay = nil
end

local function selectOverlay(overlay)
    if not overlay then return end
    if selectedOverlay and selectedOverlay ~= overlay then
        deselectOverlay(selectedOverlay)
    end
    selectedOverlay = overlay
    overlay._selected = true
    local highest = overlay.baseFrameLevel
    for _, candidate in pairs(overlays) do highest = math_max(highest, candidate.baseFrameLevel) end
    overlay:SetFrameLevel(highest + 1)
    applySelectedVisual(overlay)
    showNudges(overlay)
end

local function cycleOverlay(self, delta)
    if self._dragging or delta == 0 then return end
    local candidates = {}
    for _, overlay in pairs(overlays) do
        if overlay:IsVisible() and overlay:IsMouseOver() then
            candidates[#candidates + 1] = overlay
        end
    end
    if #candidates < 2 then return end
    table.sort(candidates, function(a, b)
        return a.anchor.anchorName < b.anchor.anchorName
    end)
    local current = selectedOverlay or self
    for index, overlay in ipairs(candidates) do
        if overlay == current then
            local step = delta < 0 and 1 or -1
            selectOverlay(candidates[(index - 1 + step) % #candidates + 1])
            return
        end
    end
    selectOverlay(candidates[delta < 0 and 1 or #candidates])
end

local function nudge_OnEnter(self)
    local overlay = self:GetParent()
    if overlay then overlay._hover = true end
    showNudges(overlay)
    self.bg:SetColorTexture(NUDGE_BG_HOVER[1], NUDGE_BG_HOVER[2], NUDGE_BG_HOVER[3], NUDGE_BG_HOVER[4])
end

local function nudge_OnLeave(self)
    self:SetScript("OnUpdate", nil)
    self._held = nil
    self._accum = nil
    self.bg:SetColorTexture(NUDGE_BG[1], NUDGE_BG[2], NUDGE_BG[3], NUDGE_BG[4])
    local overlay = self:GetParent()
    if overlay and not overlayFocused(overlay) then
        overlay._hover = false
        hideNudges(overlay)
    end
end

local function overlay_OnMouseDown(self, button)
    if button ~= "LeftButton" then return end
    self._wasDrag = false
end

local function overlay_OnMouseUp(self, button)
    if button == "RightButton" and not ns:AreAnchorsLocked() then
        ns.Options:Open()
        ns.Options:OpenLayoutForAnchor(self.anchor.anchorName)
        return
    end
    if button ~= "LeftButton" then return end
    if self._wasDrag or self._dragging then
        self._wasDrag = false
        return
    end
    if ns:AreAnchorsLocked() then return end
    if self._selected then
        deselectOverlay(self)
    else
        selectOverlay(self)
    end
end

local NUDGE_DEFS = {
    { key = "up",    dx =  0, dy =  1, point = "BOTTOM", rel = "TOP",    ox =  0, oy =  NUDGE_GAP },
    { key = "down",  dx =  0, dy = -1, point = "TOP",    rel = "BOTTOM", ox =  0, oy = -NUDGE_GAP },
    { key = "left",  dx = -1, dy =  0, point = "RIGHT",  rel = "LEFT",   ox = -NUDGE_GAP, oy =  0 },
    { key = "right", dx =  1, dy =  0, point = "LEFT",   rel = "RIGHT",  ox =  NUDGE_GAP, oy =  0 },
}

local function makeNudgeButton(overlay, def)
    local b = CreateFrame("Button", nil, overlay)
    b:SetSize(NUDGE_SIZE, NUDGE_SIZE)
    b:SetPoint(def.point, overlay, def.rel, def.ox, def.oy)
    b:SetFrameLevel(overlay:GetFrameLevel() + 2)
    b.dx = def.dx
    b.dy = def.dy

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(b)
    bg:SetColorTexture(NUDGE_BG[1], NUDGE_BG[2], NUDGE_BG[3], NUDGE_BG[4])
    b.bg = bg

    local arrow = b:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\Buttons\\Arrow-Up-Up")
    arrow:SetVertexColor(NUDGE_ARROW_COLOR[1], NUDGE_ARROW_COLOR[2], NUDGE_ARROW_COLOR[3], NUDGE_ARROW_COLOR[4])
    arrow:SetSize(NUDGE_SIZE - 2, NUDGE_SIZE - 2)
    arrow:SetPoint("CENTER", b, "CENTER", 0, -1)
    if def.key == "up" then
        arrow:SetRotation(0)
    elseif def.key == "down" then
        arrow:SetRotation(math.pi)
    elseif def.key == "left" then
        arrow:SetRotation(math.pi * 0.5)
    else
        arrow:SetRotation(math.pi * 1.5)
    end
    b.arrow = arrow

    b:EnableMouse(true)
    b:SetScript("OnMouseDown", nudge_OnMouseDown)
    b:SetScript("OnMouseUp", nudge_OnMouseUp)
    b:SetScript("OnEnter", nudge_OnEnter)
    b:SetScript("OnLeave", nudge_OnLeave)
    b:Hide()
    return b
end

local function overlayLabel(anchor)
    local label = anchor.def and anchor.def.label or anchor.anchorName
    local entry = ns.Anchors:ResolveEntry(anchor.anchorName)
    if entry and entry.attachTo then return label .. " > " .. entry.attachTo end
    return label
end

local function overlay_OnEnter(self)
    self._hover = true
    local anchor = self.anchor
    if not anchor then return end
    local label = overlayLabel(anchor)
    local entry = ns.Anchors:ResolveEntry(anchor.anchorName)
    local parent = entry and overlays[entry.attachTo]
    if parent then
        self.highlightedParent = parent
        setBorderColor(parent.border, {0.35, 0.9, 1, 1})
    end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(label)
    GameTooltip:AddLine("Drag to move", 1, 1, 1)
    GameTooltip:AddLine("Click to select (pins the edge arrows)", 1, 1, 1)
    GameTooltip:AddLine("Edge arrows nudge 1px (Shift = 10px)", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Size is set in Options > Layout", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function overlay_OnLeave(self)
    local parent = self.highlightedParent
    if parent then
        setBorderColor(parent.border, parent._selected and OVERLAY_EDGE_SELECTED or OVERLAY_EDGE)
        self.highlightedParent = nil
    end
    GameTooltip:Hide()
    if not overlayFocused(self) then
        self._hover = false
        hideNudges(self)
    end
end

local function createOverlay(anchor)
    local overlayParent = anchor:GetParent() or anchor
    local f = CreateFrame("Frame", "TenUIAnchorOverlay_" .. anchor.anchorName, overlayParent)
    f:SetAllPoints(anchor)
    f:SetFrameStrata("HIGH")
    f.baseFrameLevel = (anchor:GetFrameLevel() or 0) + 5
    f:SetFrameLevel(f.baseFrameLevel)
    f.anchor = anchor

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetColorTexture(OVERLAY_BG[1], OVERLAY_BG[2], OVERLAY_BG[3], OVERLAY_BG[4])
    f.bg = bg

    f.border = makeBorder(f, OVERLAY_EDGE)

    local label = f:CreateFontString(nil, "OVERLAY")
    ns.Pixel.SetFont(label, "Fonts\\FRIZQT__.TTF", 11, "")
    label:SetPoint("CENTER", f, "CENTER", 0, 0)
    label:SetTextColor(LABEL_COLOR[1], LABEL_COLOR[2], LABEL_COLOR[3], 1)
    label:SetText(overlayLabel(anchor))
    f.label = label

    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", cycleOverlay)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", overlay_OnDragStart)
    f:SetScript("OnDragStop", overlay_OnDragStop)
    f:SetScript("OnMouseDown", overlay_OnMouseDown)
    f:SetScript("OnMouseUp", overlay_OnMouseUp)
    f:SetScript("OnEnter", overlay_OnEnter)
    f:SetScript("OnLeave", overlay_OnLeave)

    f.nudges = {}
    for i = 1, #NUDGE_DEFS do
        local def = NUDGE_DEFS[i]
        f.nudges[def.key] = makeNudgeButton(f, def)
    end

    f:Hide()
    return f
end

local function ensureOverlay(anchor)
    local f = overlays[anchor.anchorName]
    if not f then
        f = createOverlay(anchor)
        overlays[anchor.anchorName] = f
        local runtime = anchor.runtime
        if runtime then runtime.overlay = f end
    end
    return f
end

local function requestAurasPreviewRefresh()
    if ns.Auras and type(ns.Auras.RequestRefresh) == "function" then
        pcall(ns.Auras.RequestRefresh, ns.Auras)
    end
end

local function syncAurasBarPreviewAuto()
    if ns.Auras and type(ns.Auras.SetBarPreviewAuto) == "function" then
        pcall(ns.Auras.SetBarPreviewAuto, ns.Auras, editModeActive == true)
    end
end

local function applyAnchorState(name, anchor)
    if editModeActive and not (ns.Visibility and ns.Visibility:IsNever(name)) then
        anchor:SetMovable(true)
        anchor:EnableMouse(false)
        local o = ensureOverlay(anchor)
        if not o._dragging then
            o:SetAllPoints(anchor)
        end
        if o.label and anchor.def then
            o.label:SetText(overlayLabel(anchor))
        end
        o:EnableMouse(true)
        o:Show()
        if o._selected then
            showNudges(o)
        else
            o._hover = false
            hideNudges(o)
        end
    else
        anchor:EnableMouse(false)
        anchor:SetMovable(false)
        local o = overlays[name]
        if o then
            if o._selected and editModeActive then clearSelection() end
            o:EnableMouse(false)
            o._hover = false
            o._selected = false
            applyDeselectedVisual(o)
            hideNudges(o)
            o:Hide()
        end
    end
end

function EditMode:RefreshAnchorVisibility(name)
    local anchor = ns:GetAnchor(name)
    if anchor and anchor.frame then applyAnchorState(name, anchor.frame) end
end

local function applyState()
    syncAurasBarPreviewAuto()
    requestAurasPreviewRefresh()
    if not editModeActive then
        clearSelection()
    end
    if not editModeActive and ns.Anchors and ns.Anchors.HideSnapGuides then
        ns.Anchors:HideSnapGuides()
    end
    if ns.Anchors and ns.Anchors.SetGridEditModeActive then
        ns.Anchors:SetGridEditModeActive(editModeActive)
    end
    if not editModeActive and ns.CastBar and ns.CastBar.icon
       and ns.CastBar._state == "idle" then
        ns.CastBar.icon:Hide()
    end
    for name, anchor in ns.Anchors:Iterate() do
        applyAnchorState(name, anchor)
    end
    for _, key in ipairs(movableReminders) do
        local mod = ns[key]
        if editModeActive and previousLocks[key] == nil and mod and (mod._handlers or mod._enterCB) and mod.profileRef then
            local frame = mod.frame or mod.banner
            local opts = frame and frame._tenuiDragOptions and frame._tenuiDragOptions()
            if not opts then
                local name = key:sub(1, 1):lower() .. key:sub(2)
                opts = mod.profileRef[name]
            end
            if opts and opts.enabled ~= false then
                previousLocks[key] = frame and frame._locked == false or false
                mod:SetUnlocked(true)
            end
        elseif not editModeActive and previousLocks[key] ~= nil then
            mod:SetUnlocked(previousLocks[key] and not InCombatLockdown())
            previousLocks[key] = nil
        end
    end
    updateToolbar()
    ns:Fire("EDIT_MODE_CHANGED", editModeActive)
end

function EditMode:Enable()
    if InCombatLockdown() then
        return false
    end
    editModeActive = true
    applyState()
    return true
end

function EditMode:Disable()
    editModeActive = false
    applyState()
end

function EditMode:IsActive()
    return editModeActive
end

function EditMode:Refresh()
    applyState()
end

function EditMode:RefreshOne(anchor)
    if not anchor then return end
    local o = overlays[anchor.anchorName]
    if not o then return end
    if o._dragging then return end
    o:SetAllPoints(anchor)
    if o.label and anchor.def then
        o.label:SetText(overlayLabel(anchor))
    end
end

ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
    ns._lockBeforeCombat = (ns.db and ns.db.locked) and true or false
    if editModeActive then
        editModeActive = false
        applyState()
        out("anchors locked for combat")
    end
end)

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if ns._lockBeforeCombat == false then
        editModeActive = true
        applyState()
    end
    ns._lockBeforeCombat = nil
end)

local function syncFromDb()
    if not ns.db then return end
    if ns.db.locked then
        session, previous = nil, nil
        editModeActive = false
    else
        if InCombatLockdown() then
            editModeActive = false
            ns._lockBeforeCombat = false
        else
            editModeActive = true
        end
    end
    applyState()
end

ns:RegisterMessage("SAVEDVARS_READY", function()
    syncFromDb()
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
    syncFromDb()
end)

ns:RegisterMessage("PROFILE_CHANGED", function()
    syncFromDb()
end)

ns:RegisterMessage("LOCK_STATE_CHANGED", function(_, locked)
    syncFromDb()
end)
