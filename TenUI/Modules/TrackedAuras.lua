local _, ns = ...
local unpack = unpack or table.unpack

local TrackedAuras = {}
ns.TrackedAuras = TrackedAuras

local groups = {}
local orderedDisplays = {}
local fixedBars
local independentBars = {}
local failures = {}
local groupKey = "tracked"
local maxTrackedIcons = 40
local unitFilters = { player = "HELPFUL", target = "HARMFUL|PLAYER" }
local cooldownDebuffs = setmetatable({}, { __mode = "k" })
local cooldownDebuffFailures = setmetatable({}, { __mode = "k" })
local cooldownBuffs = setmetatable({}, { __mode = "k" })
local cooldownBuffFailures = setmetatable({}, { __mode = "k" })
local iconAlignment
local timerFormatters = {}
local auraCountFormatter
local timerCurves = setmetatable({}, { __mode = "v" })
local lowTimeGlows = setmetatable({}, { __mode = "k" })
local lowTimeTicker

local function signature(value)
    if type(value) ~= "table" then return tostring(value) end
    local parts = {}
    for key, field in pairs(value) do
        parts[#parts + 1] = tostring(key) .. "=" .. signature(field)
    end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end

local function applyBorder(button, regions, color)
    if not regions then
        regions = {}
        for i, point in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local edge = button:CreateTexture(nil, "OVERLAY")
            if i <= 2 then
                edge:SetPoint(point .. "LEFT")
                edge:SetPoint(point .. "RIGHT")
                ns.Pixel.Edge(edge, button, true)
            else
                edge:SetPoint("TOP" .. point)
                edge:SetPoint("BOTTOM" .. point)
                ns.Pixel.Edge(edge, button, false)
            end
            regions[i] = edge
        end
    end
    for i = 1, #regions do
        local edge = regions[i]
        if color then edge:SetColorTexture(unpack(color)) end
        edge:SetShown(color ~= nil)
    end
    return regions
end

-- The native bar draws the ring only in the last one-stack interval.
-- No Lua callback receives the aura's application count.
function TrackedAuras:CreateStackGlow(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", -3, 3)
    bar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 3, -3)
    bar:SetFrameLevel(parent:GetFrameLevel() + 1)
    bar:EnableMouse(false)
    bar:SetStatusBarTexture([[Interface\Common\WhiteIconFrame]])
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local animation = bar:CreateAnimationGroup()
    animation:SetLooping("BOUNCE")
    local fade = animation:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(.25)
    fade:SetDuration(.55)
    bar:Hide()
    return { bar = bar, animation = animation, fade = fade }
end

-- Custom glows overflow the icon; the padded bar keeps them inside the clip.
local STACK_GLOW_PAD = 20

local function setStackBarPadding(state, pad)
    if state.pad == pad then return end
    local bar, parent = state.bar, state.bar:GetParent()
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", -pad, pad)
    bar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", pad, -pad)
    state.pad = pad
end

-- The clip follows the native fill, so a custom glow shows only at the cap
-- without Lua reading the (secret in combat) application count.
local function getStackClip(state)
    if state.clip then return state.clip end
    local fill = state.bar:GetStatusBarTexture()
    local clip = CreateFrame("Frame", nil, state.bar)
    clip:SetClipsChildren(true)
    clip:EnableMouse(false)
    clip:SetFrameLevel(state.bar:GetFrameLevel() + 1)
    clip:SetPoint("TOPLEFT", fill, "TOPLEFT")
    clip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    state.clip = clip
    return clip
end

function TrackedAuras:SetStackGlow(state, settings, button, custom)
    local bar = state.bar
    if not settings then
        bar:Hide()
        state.animation:Stop()
        if state.clip then state.clip:Hide() end
        if button and state.threshold then pcall(button.ClearApplicationBar, button) end
        state.threshold = nil
        return
    end
    local cap = math.max(2, math.min(999, math.floor(tonumber(settings.threshold) or 5)))
    if button and state.threshold ~= cap then
        pcall(button.SetApplicationBar, button, bar, {
            minApplications = cap - 1, maxApplications = cap,
            interpolation = Enum.StatusBarInterpolation.Immediate,
        })
    elseif not button then
        bar:SetMinMaxValues(cap - 1, cap)
        bar:SetValue(cap)
    end
    state.threshold = cap
    if custom then
        setStackBarPadding(state, STACK_GLOW_PAD)
        state.animation:Stop()
        bar:SetAlpha(1)
        bar:SetStatusBarColor(1, 1, 1, 0)
        bar:Show()
        state.mode = "custom"
        local clip = getStackClip(state)
        clip:Show()
        return clip
    end
    setStackBarPadding(state, 3)
    if state.clip then state.clip:Hide() end
    bar:SetStatusBarColor(unpack(settings.color or {1, .65, .12, 1}))
    local mode = settings.style or "pulse"
    if state.mode ~= mode or not bar:IsShown() then
        state.animation:Stop()
        bar:SetAlpha(1)
        state.fade:SetDuration(mode == "fast" and .22 or .55)
        bar:Show()
        if mode ~= "steady" then state.animation:Play() end
        state.mode = mode
    end
end

local function makeRegions(button, isBar, clipArt)
    local regions = {}
    local textParent = button
    if clipArt then regions.artClip = ns.Widgets.Icon.CreateArtClip(button) end
    local art = regions.artClip or button
    regions.icon = art:CreateTexture(nil, "ARTWORK")
    if clipArt then ns.Pixel.ConfigureTexture(regions.icon) end
    regions.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if isBar then
        local bar = CreateFrame("StatusBar", nil, button)
        regions.bar = bar
        regions.bg = bar:CreateTexture(nil, "BACKGROUND")
        regions.bg:SetAllPoints(bar)
        regions.name = bar:CreateFontString(nil, "OVERLAY")
        regions.name:SetJustifyH("LEFT")
        regions.timer = bar:CreateFontString(nil, "OVERLAY")
    else
        regions.icon:SetAllPoints(art)
        local cooldown = CreateFrame("Cooldown", nil, art, "CooldownFrameTemplate")
        cooldown:SetAllPoints(art)
        cooldown:SetReverse(true)
        cooldown:SetDrawBling(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:EnableMouse(false)
        regions.cooldown = cooldown
        textParent = CreateFrame("Frame", nil, button)
        textParent:SetAllPoints(button)
        textParent:SetFrameLevel(cooldown:GetFrameLevel() + 1)
        regions.timer = textParent:CreateFontString(nil, "OVERLAY")
    end
    regions.count = textParent:CreateFontString(nil, "OVERLAY")
    regions.effects = CreateFrame("Frame", nil, button)
    regions.effects:SetAllPoints(button)
    regions.effects:SetFrameLevel((regions.bar or textParent):GetFrameLevel() + 2)
    regions.effects:EnableMouse(false)
    -- Borders and glows live on effects (the stack glow reaches effects + 10); keep stacks and timer above them.
    if textParent ~= button then textParent:SetFrameLevel(regions.effects:GetFrameLevel() + 11) end
    regions.pandemic = regions.effects:CreateTexture(nil, "OVERLAY")
    if isBar then
        regions.pandemic:SetAllPoints(button)
    else
        regions.pandemic:SetPoint("TOPLEFT", button, "TOPLEFT", -5, 5)
        regions.pandemic:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 5, -5)
    end
    regions.pandemic:SetAtlas(isBar and "UI-CooldownManager-PandemicBorderBar" or "UI-CooldownManager-PandemicBorder")
    regions.pandemic:Hide()
    if button.AddPandemicActiveAnimation and regions.pandemic.CreateAnimationGroup then
        local animation = regions.pandemic:CreateAnimationGroup()
        animation:SetLooping("BOUNCE")
        local alpha = animation:CreateAnimation("Alpha")
        alpha:SetFromAlpha(1)
        alpha:SetToAlpha(0.3)
        alpha:SetDuration(0.5)
        regions.pandemicPulse = animation
    end
    return regions
end

local auraAnimations = {
    activeAura = { "AddAuraShownAnimation", "RemoveAuraShownAnimation" },
    lowTimeAura = { "AddAuraShownAnimation", "RemoveAuraShownAnimation" },
    pandemic = { "AddAuraShownAnimation", "RemoveAuraShownAnimation" },
    maxStacks = { "AddAuraShownAnimation", "RemoveAuraShownAnimation" },
    proc = { "AddAuraAssignedAnimation", "RemoveAuraAssignedAnimation" },
}

local function applyCustomGlow(button, regions, config, intent, name, color)
    local renderer = name and ns.Glow:GetStyleRenderer(name)
    local state = regions.glows and regions.glows[intent]
    if not state then
        if not renderer then return nil end
        local host = CreateFrame("Frame", nil, regions.effects)
        host:SetPoint("CENTER", button)
        host:SetFrameLevel(regions.effects:GetFrameLevel() + 1)
        host:EnableMouse(false)
        state = { host = host }
        regions.glows = regions.glows or {}
        regions.glows[intent] = state
    end
    local host = state.host
    local key = signature(color) .. "/" .. config.width .. "/" .. config.height
    if state.renderer == renderer and state.signature == key then
        if renderer then return host end
        return nil
    end
    local methods = auraAnimations[intent]
    if state.animation then
        button[methods[2]](button, state.animation)
        state.animation:Stop()
        state.animation = nil
    end
    if state.renderer and state.renderer ~= renderer then
        pcall(state.renderer.clear, host)
        state.renderer, state.signature = nil, nil
    end
    if not renderer then return nil end

    host:SetSize(config.width, config.height)
    color = color or { 1, 1, 1, 1 }
    local ok, animation = pcall(renderer.apply, host, intent, {
        colorR = color[1], colorG = color[2], colorB = color[3], colorA = color[4],
        width = config.width, height = config.height,
        auraTrigger = button[methods[1]] and intent or nil,
    })
    if not ok then
        pcall(renderer.clear, host)
        state.renderer, state.signature = nil, nil
        if ns.Debug and ns.Debug.Warn then ns.Debug:Warn("[TrackedAuras] %s glow: %s", name, tostring(animation)) end
        return nil
    end
    if animation then
        local bound, err = pcall(button[methods[1]], button, animation)
        if not bound then
            pcall(renderer.clear, host)
            state.renderer, state.signature = nil, nil
            if ns.Debug and ns.Debug.Warn then ns.Debug:Warn("[TrackedAuras] %s animation: %s", name, tostring(err)) end
            return nil
        end
        state.animation = animation
    end
    state.renderer, state.signature = renderer, key
    return host, animation
end

local function applyPandemicStyle(button, regions, config)
    local style = config.style
    local texture = regions.pandemic
    local enabled = style.pandemic == true
    local custom, customAnimation = applyCustomGlow(button, regions, config, "pandemic",
        enabled and style.pandemicGlowStyle, style.pandemicColor)
    local region = enabled and (custom or texture) or nil
    if region == texture then
        local color = style.pandemicColor
        if color then
            texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
        else
            texture:SetVertexColor(1, 1, 1, 1)
        end
    end
    if region ~= regions.pandemicRegion then
        if regions.pandemicRegion then
            button:RemovePandemicRegion(regions.pandemicRegion)
            regions.pandemicRegion:Hide()
        end
        if region then
            local ok = pcall(button.AddPandemicRegion, button, region)
            if not ok and custom then
                applyCustomGlow(button, regions, config, "pandemic")
                customAnimation = nil
                region = texture
                local color = style.pandemicColor or { 1, 1, 1, 1 }
                texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
                button:AddPandemicRegion(texture)
            elseif not ok then
                region = nil
            end
        end
        regions.pandemicRegion = region
    end

    local pulse = region == texture and style.pandemicStyle == "pulse"
    local animation = regions.pandemicPulse
    if pulse and animation and not regions.pandemicPulseBound then
        button:AddPandemicActiveAnimation(animation)
        regions.pandemicPulseBound = true
    elseif not pulse and regions.pandemicPulseBound then
        button:RemovePandemicActiveAnimation(animation)
        animation:Stop()
        regions.pandemicPulseBound = nil
        texture:SetAlpha(1)
    end
    return customAnimation
end

local function applyGainFlash(button, regions, config)
    if not button.AddAuraAssignedAnimation then return end
    local style = config.style
    local color = style.gainColor
    local target = applyCustomGlow(button, regions, config, "proc", color and style.gainGlowStyle, color)
    if color and not target then
        if not regions.gainFlash then
            local flash = regions.effects:CreateTexture(nil, "OVERLAY", nil, 2)
            flash:SetAllPoints(button)
            flash:SetColorTexture(1, 1, 1, 1)
            flash:SetBlendMode("ADD")
            regions.gainFlash = flash
        end
        target = regions.gainFlash
        target:SetVertexColor(color[1], color[2], color[3], color[4] or 0.8)
    end
    if target == regions.gainTarget then return end
    if regions.gainTarget then
        local previous = regions.gainAnimations[regions.gainTarget]
        button:RemoveAuraAssignedAnimation(previous)
        previous:Stop()
        regions.gainTarget:SetAlpha(0)
    end
    regions.gainTarget = target
    if not target then return end

    target:SetAlpha(0)
    regions.gainAnimations = regions.gainAnimations or {}
    local animation = regions.gainAnimations[target]
    if not animation then
        animation = target:CreateAnimationGroup()
        local fadeIn = animation:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0)
        fadeIn:SetToAlpha(1)
        fadeIn:SetDuration(0.12)
        fadeIn:SetOrder(1)
        local fadeOut = animation:CreateAnimation("Alpha")
        fadeOut:SetFromAlpha(1)
        fadeOut:SetToAlpha(0)
        fadeOut:SetDuration(0.65)
        fadeOut:SetOrder(2)
        regions.gainAnimations[target] = animation
    end
    button:AddAuraAssignedAnimation(animation)
end

local function updateLowTimeGlow(host, state)
    if not state.parent:IsVisible() then return end
    local duration = state.bar:GetTimerDuration()
    if not duration then
        host:SetAlpha(0)
        return
    end
    local alpha = duration:EvaluateRemainingDuration(state.curve).a
    host:SetAlpha(C_CurveUtil.EvaluateColorValueFromBoolean(duration:IsZero(), 0, alpha))
end

local function tickLowTimeGlows()
    for host, state in pairs(lowTimeGlows) do
        local ok, err = pcall(updateLowTimeGlow, host, state)
        if not ok then
            host:SetAlpha(0)
            lowTimeGlows[host] = nil
            if ns.Debug and ns.Debug.Warn then ns.Debug:Warn("[TrackedAuras] low-time glow: %s", tostring(err)) end
        end
    end
    if not next(lowTimeGlows) and lowTimeTicker then
        lowTimeTicker:Cancel()
        lowTimeTicker = nil
    end
end

local function applyLowTimeGlow(button, regions, config)
    local settings = config.style.lowTimeGlow
    if not button.SetDurationBar or not C_CurveUtil or not C_CurveUtil.EvaluateColorValueFromBoolean then return end
    local host, animation = applyCustomGlow(button, regions, config, "lowTimeAura",
        settings and settings.style, settings and settings.color)
    if not host then
        local previous = regions.glows and regions.glows.lowTimeAura
        if previous then
            lowTimeGlows[previous.host] = nil
            previous.host:SetAlpha(0)
        end
        if regions.glowTimer then
            button:ClearDurationBar()
            regions.glowTimer = nil
        end
        return
    end
    local bar = regions.bar
    if not bar then
        if not regions.glowTimer then
            regions.glowTimer = regions.hiddenGlowTimer
            button:SetDurationBar(regions.glowTimer, { direction = Enum.StatusBarTimerDirection.RemainingTime })
        end
        bar = regions.glowTimer
    end

    local key = "glow/" .. settings.threshold
    local curve = timerCurves[key]
    if not curve then
        curve = C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0, CreateColor(1, 1, 1, 0))
        curve:AddPoint(0.001, CreateColor(1, 1, 1, 1))
        curve:AddPoint(settings.threshold, CreateColor(1, 1, 1, 0))
        timerCurves[key] = curve
    end
    if not lowTimeGlows[host] then host:SetAlpha(0) end
    lowTimeGlows[host] = { bar = bar, curve = curve, parent = button:GetParent() }
    if not lowTimeTicker then lowTimeTicker = C_Timer.NewTicker(0.1, tickLowTimeGlows) end
    return animation
end

local function applyStyle(button, regions, config, restyle)
    local styleText = config.styleText
    local style = config.style
    local tooltipMode = style.tooltipMode
    if button.SetHideTooltipInCombat and regions.tooltipMode ~= tooltipMode then
        button:SetHideTooltipInCombat(tooltipMode == "outOfCombat")
        button:SetMouseMotionEnabled(tooltipMode ~= "off")
        button:SetMouseClickEnabled(false)
        regions.tooltipMode = tooltipMode
    end
    local custom, activeAnimation = applyCustomGlow(button, regions, config, "activeAura",
        style.activeBorder and style.activeGlowStyle, style.activeBorder)
    local borderColor = (not custom and style.activeBorder) or style.border
    if regions.artClip then ns.Widgets.Icon.FitArtClip(regions.artClip, button, borderColor) end
    regions.border = applyBorder(regions.artClip and regions.effects or button, regions.border, borderColor)
    local bar = regions.bar
    if bar then
        regions.icon:ClearAllPoints()
        local right = style.iconSide == "RIGHT"
        regions.icon:SetPoint(right and "RIGHT" or "LEFT", button)
        regions.icon:SetSize(config.height, config.height)
        local showIcon = style.showIcon and style.iconSide ~= "NONE"
        regions.icon:SetShown(showIcon)
        bar:ClearAllPoints()
        if showIcon and not right then
            bar:SetPoint("TOPLEFT", regions.icon, "TOPRIGHT", 2, 0)
        else
            bar:SetPoint("TOPLEFT", button)
        end
        if showIcon and right then bar:SetPoint("BOTTOMRIGHT",regions.icon,"BOTTOMLEFT",-2,0)
        else bar:SetPoint("BOTTOMRIGHT", button) end
        bar:SetStatusBarTexture(style.texture)
        bar:SetStatusBarColor(unpack(style.fill))
        bar:SetReverseFill(style.reverseFill == true)
        if style.spark and not regions.spark then
            regions.spark = bar:CreateTexture(nil,"OVERLAY")
            regions.spark:SetColorTexture(1,1,1,0.85)
            regions.spark:SetWidth(2)
        end
        if regions.spark then
            local edge = style.reverseFill and "LEFT" or "RIGHT"
            regions.spark:ClearAllPoints()
            regions.spark:SetPoint("TOP",bar:GetStatusBarTexture(),"TOP"..edge)
            regions.spark:SetPoint("BOTTOM",bar:GetStatusBarTexture(),"BOTTOM"..edge)
            regions.spark:SetShown(style.spark == true)
        end
        if button.SetDurationBar then
            button:SetDurationBar(bar,{direction = style.elapsed and Enum.StatusBarTimerDirection.ElapsedTime or Enum.StatusBarTimerDirection.RemainingTime})
        end
        regions.bg:SetColorTexture(unpack(style.background))
        regions.bg:SetShown(style.showBackground)
        styleText(regions.name, bar, style.name, "LEFT")
        regions.name:SetShown(style.showName)
    else
        ns.Widgets.Icon.ApplyCropTexCoord(regions.icon,config.width,config.height,(style.zoom or 8)/100)
        regions.cooldown:SetSwipeColor(0,0,0,style.swipeAlpha or 0.8)
        regions.cooldown:SetReverse(style.reverseSwipe ~= false)
        regions.cooldown:SetDrawSwipe(style.showSwipe)
        regions.cooldown:SetDrawEdge(style.showSwipe)
    end
    styleText(regions.timer, bar or button, style.timer, bar and "RIGHT" or "CENTER")
    styleText(regions.count, button, style.count, "BOTTOMRIGHT")
    regions.timer:SetShown(style.showTimer)
    regions.count:SetShown(style.showCount)
    local stackAnimation
    if regions.stackGlow and (style.stackGlow or regions.stackGlow.threshold) then
        local settings = style.stackGlow
        local name = settings and ns.Glow:GetStyleRenderer(settings.style) and settings.style or nil
        local clip = TrackedAuras:SetStackGlow(regions.stackGlow, settings, button, name ~= nil)
        local host
        host, stackAnimation = applyCustomGlow(button, regions, config, "maxStacks", name,
            settings and settings.color or { 1, .65, .12, 1 })
        if host and clip and host:GetParent() ~= clip then
            host:SetParent(clip)
            host:SetFrameLevel(clip:GetFrameLevel() + 1)
        end
    end
    local pandemicAnimation = applyPandemicStyle(button, regions, config)
    applyGainFlash(button, regions, config)
    local lowTimeAnimation = applyLowTimeGlow(button, regions, config)
    if restyle and (activeAnimation or pandemicAnimation or lowTimeAnimation or stackAnimation) then
        -- Refresh Blizzard's visibility so an already assigned aura uses the new style.
        if activeAnimation then activeAnimation:Play() end
        if pandemicAnimation then pandemicAnimation:Play() end
        if lowTimeAnimation then lowTimeAnimation:Play() end
        if stackAnimation then stackAnimation:Play() end
        button:SetIcon(regions.icon)
    end
end

local function createContainer(parent, unit)
    local container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
    container:SetUnit(unit)
    container:SetEnabled(true)
    return container
end

local function getTimerFormatter(decimals)
    if timerFormatters[decimals] == nil and C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
       and Enum.NumericRuleFormatRounding then
        local formatter = C_StringUtil.CreateNumericRuleFormatter()
        local rounding = Enum.NumericRuleFormatRounding
        local up = rounding.Up
        local points = {
            { threshold = decimals, format = "%d", step = 1, rounding = up },
            { threshold = 90, format = "%dm", step = 60, rounding = up, components = { { div = 60 } } },
            { threshold = 5401, format = "%dh", step = 3600, rounding = up, components = { { div = 3600 } } },
            { threshold = 129601, format = "%dd", step = 86400, rounding = up, components = { { div = 86400 } } },
        }
        if decimals > 0 then
            table.insert(points, 1, { threshold = 0, format = "%.1f", rounding = rounding.Nearest })
        end
        local ok = pcall(formatter.SetBreakpoints, formatter, points)
        timerFormatters[decimals] = ok and formatter or false
    end
    return timerFormatters[decimals] or nil
end

local function bindDurationText(button, regions, style)
    local colors = style and style.timerColors
    local decimals = style and style.timerDecimals or 0
    local colorKey = colors and signature(colors) or ""
    local key = colorKey .. "/" .. decimals
    if regions.timerKey == key then return end
    local formatter
    if not regions.bar or decimals > 0 then
        formatter = getTimerFormatter(decimals)
    end
    local options = formatter and { textFormatter = formatter } or nil
    if colors and CreateColor and C_CurveUtil and C_CurveUtil.CreateColorCurve
       and Enum.DurationTextBindingProperty then
        local curve = timerCurves[colorKey]
        if not curve then
            curve = C_CurveUtil.CreateColorCurve()
            curve:SetType(Enum.LuaCurveType.Step)
            curve:AddPoint(0, CreateColor(unpack(colors.low)))
            curve:AddPoint(colors.threshold, CreateColor(unpack(colors.normal)))
            timerCurves[colorKey] = curve
        end
        options = {
            textFormatter = formatter,
            textColor = { curve = curve, property = Enum.DurationTextBindingProperty.RemainingDuration },
        }
    end
    button:SetDurationText(regions.timer, options)
    regions.timerKey = key
end

local function bindRegions(button, regions, bindName, style)
    button:SetIcon(regions.icon)
    button:SetApplicationCount(regions.count)
    bindDurationText(button, regions, style)
    if regions.bar then
        if bindName then button:SetSpellName(regions.name) end
        -- applyStyle binds the timer direction for new and restyled frames.
    else
        button:SetDurationCooldown(regions.cooldown)
    end
end

local function groupLayout(config)
    return {
        elementWidth = config.layoutWidth or config.width,
        elementHeight = config.layoutHeight or config.height,
        elementSpacing = config.spacing,
        groupSpacing = config.spacing,
    }
end

local function withStyle(config, overrides)
    if not overrides then return config end
    local styled = {}
    for key, value in pairs(config) do styled[key] = value end
    styled.style = {}
    for key, value in pairs(config.style) do styled.style[key] = value end
    for key, value in pairs(overrides) do styled.style[key] = value end
    return styled
end

local function createGroup(frame, key, unit, group)
    local config = group.config
    frame:AddAuraGroup(key, unitFilters[unit], {
        maxFrameCount = group.limit,
        candidateFilters = { includeSpellIDs = group.ids },
        layout = groupLayout(config),
        initializeFrame = function(button)
            local current = group.config
            button:SetSize(current.width, current.height)
            if current.measure then
                button:SetMouseClickEnabled(false)
                button:SetMouseMotionEnabled(false)
                return
            end
            local regions = makeRegions(button, config.isBar, not config.isBar)
            if not config.isBar then
                regions.hiddenGlowTimer = CreateFrame("StatusBar", nil, button)
                regions.hiddenGlowTimer:SetAlpha(0)
            end
            group.buttons[button] = regions
            if not config.isBar and unit == "player" and button.SetApplicationBar then
                regions.stackGlow = TrackedAuras:CreateStackGlow(regions.effects)
            end
            applyStyle(button, regions, current)
            bindRegions(button, regions, true, current.style)
        end,
    })
end

local function getGroupDefinitions(config)
    local definitions, byKey = {}, {}
    local flip = config.reverseOrder
    local rankCounts
    if config.measure and config.order then
        rankCounts = {}
        for id in pairs(config.ids) do
            local rank = config.order[id]
            if rank then rankCounts[rank] = (rankCounts[rank] or 0) + 1 end
        end
    end
    for id in pairs(config.ids) do
        local rank = config.order and config.order[id]
        local override = config.overrides and config.overrides[id]
        local key = rank or signature(override)
        -- The invisible rail only needs the total extent. Keep separate
        -- one-frame groups for ranks with aliases so they still count once.
        local measureTogether = rank and rankCounts and rankCounts[rank] == 1
        if measureTogether then key = false end
        local group = byKey[key]
        if not group then
            if measureTogether then
                group = { ids = {}, styleKey = "", limit = 0 }
            else
                group = { ids = {}, rank = rank, styleKey = signature(override), override = override,
                    limit = rank and 1 or config.maxFrames or maxTrackedIcons }
            end
            byKey[key] = group
            definitions[#definitions + 1] = group
        end
        if measureTogether then group.limit = group.limit + 1 end
        group.ids[id] = true
    end
    table.sort(definitions, function(a, b)
        if a.rank and b.rank then
            if flip then return a.rank > b.rank end
            return a.rank < b.rank
        end
        if a.rank or b.rank then return a.rank ~= nil end
        return a.styleKey < b.styleKey
    end)
    return definitions
end

local function syncGroups(state, unit, config)
    local definitions = getGroupDefinitions(config)
    local frame = state.frame
    for index, definition in ipairs(definitions) do
        local key = index == 1 and groupKey or groupKey .. index
        local styled = config.measure and config or withStyle(config, definition.override)
        local group = state.auraGroups[index]
        local styleKey = config.styleSignature .. (config.measure and "" or definition.styleKey)
        local idKey = signature(definition.ids)
        if not group then
            group = { key = key, config = styled, ids = definition.ids, buttons = {}, enabled = true,
                limit = definition.limit }
            state.auraGroups[index] = group
            createGroup(frame, key, unit, group)
        else
            group.config, group.ids = styled, definition.ids
            if group.idKey ~= idKey then
                frame:SetAuraGroupCandidateFilters(key, { includeSpellIDs = group.ids })
            end
            if group.limit ~= definition.limit then
                frame:SetAuraGroupMaxFrameCount(key, definition.limit)
                group.limit = definition.limit
            end
            if group.styleKey ~= styleKey then
                frame:SetAuraGroupLayout(key, groupLayout(styled))
                for button, regions in pairs(group.buttons) do
                    button:SetSize(config.width, config.height)
                    applyStyle(button, regions, styled, true)
                    bindDurationText(button, regions, styled.style)
                end
            end
            if not group.enabled then
                frame:SetAuraGroupEnabled(key, true)
                group.enabled = true
            end
        end
        group.styleKey, group.idKey = styleKey, idKey
    end
    for index = #definitions + 1, #state.auraGroups do
        local group = state.auraGroups[index]
        if group.enabled then
            frame:SetAuraGroupEnabled(group.key, false)
            group.enabled = false
        end
    end
end

local function splitGroupPoint(unit, vertical)
    if vertical then return unit == "player" and "BOTTOM" or "TOP" end
    return unit == "player" and "RIGHT" or "LEFT"
end

local function positionGroup(frame, unit, config)
    local point, x, y = config.point, 0, 0
    local relative, relativePoint = config.parent, point
    if config.splitIcons then
        point = splitGroupPoint(unit, config.vertical)
        local gap = config.spacing * 0.5
        local displacement = unit == "player" and -gap or gap
        if config.alignment then
            relative = config.alignment
            if relativePoint == "LEFT" or relativePoint == "TOP" then
                relativePoint = config.vertical and "BOTTOM" or "RIGHT"
                displacement = displacement - gap - 1
            elseif relativePoint == "RIGHT" or relativePoint == "BOTTOM" then
                relativePoint = config.vertical and "TOP" or "LEFT"
                displacement = displacement + gap + 1
            end
        end
        if config.vertical then y = -displacement else x = displacement end
    elseif config.playerBars then
        relative, relativePoint = config.playerBars, "TOPLEFT"
        y = config.spacing
    end
    frame:ClearAllPoints()
    frame:SetPoint(point, relative, relativePoint, x, y)
end

local function setLayout(frame, unit, config)
    positionGroup(frame, unit, config)
    local point = config.point
    if config.splitIcons then
        point = splitGroupPoint(unit, config.vertical)
    elseif point == "CENTER" then
        -- The native container resizes around its external center anchor.
        point = config.vertical and "TOP" or "LEFT"
    end
    local axes = AnchorUtil.FlowLayoutAxis
    local direction = AnchorUtil.FlowDirection
    frame:SetFlowLayoutAxis(config.vertical and axes.Vertical or axes.Horizontal)
    frame:SetFlowLayoutAnchorPoint(point)
    local growUp = point == "BOTTOM" or point == "BOTTOMLEFT"
    frame:SetFlowLayoutGrowthDirection(point == "RIGHT" and direction.Left or direction.Right,
        growUp and direction.Up or direction.Down)
end

local function hideIconAlignment()
    if iconAlignment then
        for _, frame in pairs(iconAlignment.measures) do frame:Hide() end
    end
end

local function syncIconAlignment(config, units, key)
    local state = iconAlignment
    if state and state.key == key then
        for _, frame in pairs(state.measures) do frame:Show() end
        return state.anchor
    end
    local restricted = TrackedAuras:IsRestricted()
    local failure = failures.alignment
    if failure and failure.signature == key and (not failure.restricted or restricted) then return nil end
    if restricted and state then
        if state and state.key then
            for _, frame in pairs(state.measures) do frame:Show() end
            return state.anchor
        end
        return nil
    end

    -- Measure each group in the opposite direction to its visible row. The
    -- midpoint between the two far edges places the junction of the visible
    -- groups. Blizzard resolves those anchors without exposing aura counts.
    local ok, err = pcall(function()
        if not state then
            state = {
                anchor = CreateFrame("Frame", nil, config.parent, "DisableUntrustedLayoutScriptsTemplate"),
                measures = {},
                measureGroups = {},
            }
            iconAlignment = state
        end
        local vertical = config.vertical
        local axis, direction = AnchorUtil.FlowLayoutAxis, AnchorUtil.FlowDirection
        for _, unit in ipairs({ "player", "target" }) do
            local measure = state.measures[unit]
            if not measure then
                measure = createContainer(config.parent, unit)
                state.measures[unit] = measure
                measure:SetAlpha(0)
                measure:SetSize(1, 1)
                state.measureGroups[unit] = { frame = measure, auraGroups = {} }
            end
            local width = vertical and 1 or config.width + config.spacing
            local height = vertical and config.height + config.spacing or 1
            syncGroups(state.measureGroups[unit], unit, {
                ids = units[unit], order = config.order and config.order[unit],
                overrides = config.overrides and config.overrides[unit], measure = true,
                width = width, height = height, spacing = 0, styleSignature = width .. "/" .. height,
            })
            local player = unit == "player"
            local point = splitGroupPoint(player and "target" or "player", vertical)
            measure:ClearAllPoints()
            measure:SetPoint(point, config.parent, config.point)
            measure:SetFlowLayoutAxis(vertical and axis.Vertical or axis.Horizontal)
            measure:SetFlowLayoutAnchorPoint(point)
            measure:SetFlowLayoutGrowthDirection(player and direction.Right or direction.Left,
                player and direction.Down or direction.Up)
            -- One unit of outer padding gives empty groups the same baseline.
            if vertical then
                measure:SetFlowLayoutPadding(0, 0, player and 0 or 1, player and 1 or 0)
            else
                measure:SetFlowLayoutPadding(player and 0 or 1, player and 1 or 0, 0, 0)
            end
            measure:Show()
            measure:UpdateAllAuras()
        end
        local anchor = state.anchor
        anchor:ClearAllPoints()
        anchor:SetSize(1, 1)
        local start = vertical and "TOP" or "LEFT"
        local finish = vertical and "BOTTOM" or "RIGHT"
        anchor:SetPoint(start, state.measures.target, start)
        anchor:SetPoint(finish, state.measures.player, finish)
    end)
    if not ok then
        hideIconAlignment()
        iconAlignment = nil
        failures.alignment = { signature = key, restricted = restricted }
        if ns.Debug and ns.Debug.Warn then ns.Debug:Warn("[TrackedAuras] icon alignment: %s", tostring(err)) end
        return nil
    end
    state.key = key
    failures.alignment = nil
    return state.anchor
end

local function hideOrdered(kind)
    for key, state in pairs(orderedDisplays) do
        if not kind or kind == key then state.root:Hide() end
    end
end

local function orderedRuns(config, units, reverse)
    local entries = {}
    for _, unit in ipairs({ "player", "target" }) do
        for id in pairs(units[unit]) do
            local rank = config.order[unit][id]
            if rank then entries[#entries + 1] = { unit = unit, id = id, rank = rank } end
        end
    end
    table.sort(entries, function(a, b)
        if a.rank == b.rank then return a.unit == "player" and b.unit == "target" end
        if reverse then return a.rank > b.rank end
        return a.rank < b.rank
    end)
    local runs = {}
    for _, entry in ipairs(entries) do
        local run = runs[#runs]
        if not run or run.unit ~= entry.unit then
            run = { unit = entry.unit, ids = {} }
            runs[#runs + 1] = run
        end
        run.ids[entry.id] = true
    end
    return runs
end

local function syncOrderedRail(state, runs, config, anchor, anchorPoint, backward, measure, offset)
    local vertical = config.vertical
    local axis, direction = AnchorUtil.FlowLayoutAxis, AnchorUtil.FlowDirection
    local start, finish
    if config.isBar then start, finish = "BOTTOMLEFT", "TOPLEFT"
    elseif vertical then start, finish = "TOP", "BOTTOM"
    else start, finish = "LEFT", "RIGHT" end
    if backward then start, finish = finish, start end
    local dx = not vertical and (backward and -1 or 1) or 0
    local dy = vertical and ((config.isBar ~= backward) and 1 or -1) or 0
    local styleKey = measure and "measure" or signature(config.style)
    styleKey = styleKey .. "/" .. config.width .. "/" .. config.height .. "/" .. config.spacing
        .. "/" .. tostring(vertical)
    local slots, used = state.slots, { player = 0, target = 0 }

    for _, run in ipairs(runs) do
        local unit = run.unit
        used[unit] = used[unit] + 1
        local slot = slots[unit][used[unit]]
        if not slot then
            local frame = createContainer(state.root, unit)
            frame:SetSize(1, 1)
            if measure then frame:SetAlpha(0) end
            slot = { frame = frame, auraGroups = {} }
            slots[unit][used[unit]] = slot
        end
        local frame = slot.frame
        local entry = {}
        for key, value in pairs(config) do entry[key] = value end
        entry.ids, entry.order, entry.overrides = run.ids, config.order[unit], config.overrides[unit]
        entry.measure, entry.styleSignature = measure, styleKey
        entry.reverseOrder = config.point == "RIGHT" or config.point == "BOTTOM"
        entry.layoutWidth = config.width + (vertical and 0 or config.spacing)
        entry.layoutHeight = config.height + (vertical and config.spacing or 0)
        entry.spacing = 0

        -- Keep one pixel of extent for an empty run, and cancel it at the next anchor.
        frame:ClearAllPoints()
        frame:SetPoint(start, anchor, anchorPoint, dx * offset, dy * offset)
        frame:SetFlowLayoutAxis(vertical and axis.Vertical or axis.Horizontal)
        frame:SetFlowLayoutAnchorPoint(start)
        frame:SetFlowLayoutGrowthDirection(dx < 0 and direction.Left or direction.Right,
            dy > 0 and direction.Up or direction.Down)
        frame:SetFlowLayoutPadding(dx < 0 and 1 or 0, dx > 0 and 1 or 0,
            dy > 0 and 1 or 0, dy < 0 and 1 or 0)
        syncGroups(slot, unit, entry)
        frame:Show()
        frame:UpdateAllAuras()
        anchor, anchorPoint, offset = frame, finish, -1
    end
    for unit, unitSlots in pairs(slots) do
        for index = used[unit] + 1, #unitSlots do unitSlots[index].frame:Hide() end
    end
    return anchor, anchorPoint
end

local function syncOrdered(kind, config, units, key)
    local state = orderedDisplays[kind]
    if state and (state.key == key or state.key and TrackedAuras:IsRestricted()) then
        state.root:Show()
        return true
    end
    if state and state.failedKey == key then return false end
    if not state then
        local root = CreateFrame("Frame", nil, config.parent, "DisableUntrustedLayoutScriptsTemplate")
        state = { root = root, slots = { player = {}, target = {} } }
        orderedDisplays[kind] = state
    end
    local ok, err = pcall(function()
        local root = state.root
        root:SetAllPoints(config.parent)
        local reverse = config.point == "RIGHT" or config.point == "BOTTOM"
        local runs = orderedRuns(config, units, reverse)
        assert(#runs > 0, "Missing tracked rank")
        local anchor, point, offset = root, config.point, 0
        if point == "CENTER" then
            if not state.measure then
                state.measure = { root = root, slots = { player = {}, target = {} } }
                state.center = CreateFrame("Frame", nil, root, "DisableUntrustedLayoutScriptsTemplate")
            end
            -- Measure total occupied length in two containers. Anchors can consume
            -- Blizzard's layout geometry without reading the active aura count.
            local measureRuns = {}
            for _, unit in ipairs({ "player", "target" }) do
                if next(units[unit]) then measureRuns[#measureRuns + 1] = { unit = unit, ids = units[unit] } end
            end
            local edge, finish = syncOrderedRail(state.measure, measureRuns, config, root, "CENTER", true, true, 0)
            local center = state.center
            center:ClearAllPoints()
            center:SetSize(1, 1)
            local start = config.vertical and "TOP" or "LEFT"
            local opposite = config.vertical and "BOTTOM" or "RIGHT"
            center:SetPoint(opposite, root, "CENTER")
            center:SetPoint(start, edge, finish, config.vertical and 0 or 1, config.vertical and -1 or 0)
            anchor, point, offset = center, "CENTER", config.spacing / 2
        elseif state.measure then
            for _, unitSlots in pairs(state.measure.slots) do
                for _, slot in ipairs(unitSlots) do slot.frame:Hide() end
            end
        end
        syncOrderedRail(state, runs, config, anchor, point, reverse, false, offset)
        root:Show()
    end)
    if not ok then
        state.root:Hide()
        state.key, state.failedKey = nil, key
        if ns.Debug and ns.Debug.Warn then ns.Debug:Warn("[TrackedAuras] ordered %s: %s", kind, tostring(err)) end
        return false
    end
    state.key, state.failedKey = key, nil
    return true
end

function TrackedAuras:SyncCooldownAura(icon, unit, ids, showText, showSwipe, textStyle, activeSpellID, appearance)
    local overlays = unit == "player" and cooldownBuffs or cooldownDebuffs
    local failed = unit == "player" and cooldownBuffFailures or cooldownDebuffFailures
    local frame = icon.frame
    local state = overlays[frame]
    if not ids then
        if state then state.container:Hide() end
        return
    end
    local restricted = self:IsRestricted()
    local idSignature = signature(ids)
    if restricted and state then
        local sameSpell = activeSpellID ~= nil and state.activeSpellID == activeSpellID
        local shown = sameSpell or state.ids == idSignature
        if state.container:IsShown() ~= shown then state.container:SetShown(shown) end
        return
    end
    local styleSignature = signature(textStyle) .. tostring(showText) .. tostring(showSwipe) .. signature(appearance) .. tostring(icon.iconZoom) .. tostring(icon.swipeAlpha)
    local key = idSignature .. "/" .. styleSignature
    local failure = failed[frame]
    if failure and failure.signature == key and (not failure.restricted or restricted) then return end
    if state and state.ids == idSignature and state.style == styleSignature then
        state.activeSpellID = activeSpellID
        state.container:Show()
        return
    end
    local function style(visual)
        if not visual then return end
        local fs = visual.timer
        local styleOptions = textStyle or {}
        local font, size, flags = GameFontNormal:GetFont()
        if ns.Controls and ns.Controls.ResolveFontPath then
            font = ns.Controls.ResolveFontPath(styleOptions.font) or font
        end
        ns.Pixel.SetFont(fs, font, styleOptions.size or size, styleOptions.flags or flags)
        local point = styleOptions.anchor or "CENTER"
        if point == "ABOVE_ICON" then point = "TOP" elseif point == "BELOW_ICON" then point = "BOTTOM" end
        fs:ClearAllPoints()
        fs:SetPoint(point, visual.cooldown, point, styleOptions.x or 0, styleOptions.y or 0)
        fs:SetShown(showText)
        visual.cooldown:SetSwipeColor(0,0,0,icon.swipeAlpha or 0.8)
        visual.cooldown:SetDrawSwipe(showSwipe)
        visual.cooldown:SetDrawEdge(unit == "player" and showSwipe)
        if appearance then
            ns.Widgets.Icon.ApplyCropTexCoord(visual.icon, appearance.width, appearance.height, icon.iconZoom)
            if appearance.border or visual.border then
                visual.border = applyBorder(visual.effects, visual.border, appearance.border)
            end
        end
    end
    local ok, err = pcall(function()
        if not state then
            local container = createContainer(frame, unit)
            state = { container = container }
            overlays[frame] = state
            container:SetAllPoints(frame)
            local cooldown = frame.cooldown or frame
            container:SetFrameLevel(cooldown:GetFrameLevel() + (unit == "player" and 9 or 5))
            -- Keep the icon's hotkey and stack text above the aura that covers it.
            local textLayer = frame.stack and frame.stack:GetParent()
            if textLayer and textLayer ~= frame then textLayer:SetFrameLevel(math.max(textLayer:GetFrameLevel(), container:GetFrameLevel() + 2)) end
            container:AddAuraSlot("aura", unitFilters[unit], {
                candidateFilters = { includeSpellIDs = ids },
                initializeFrame = function(button)
                    button:SetAllPoints(container)
                    if button.SetMouseClickEnabled then button:SetMouseClickEnabled(false) end
                    if button.SetMouseMotionEnabled then button:SetMouseMotionEnabled(false) end
                    local bg = button:CreateTexture(nil, "BACKGROUND")
                    bg:SetAllPoints(button)
                    bg:SetColorTexture(0.05, 0.05, 0.05, 1)
                    local visual = makeRegions(button, false)
                    state.visual = visual
                    if unit == "target" then
                        visual.cooldown:SetSwipeTexture([[Interface\Buttons\WHITE8X8]])
                        visual.cooldown:SetSwipeColor(0, 0, 0, 0.8)
                    end
                    style(visual)
                    button:SetIcon(visual.icon)
                    bindDurationText(button, visual)
                    button:SetDurationCooldown(visual.cooldown)
                end,
            })
        else
            if state.ids ~= idSignature then
                state.container:SetAuraSlotCandidateFilters("aura", { includeSpellIDs = ids })
            end
            if state.style ~= styleSignature then style(state.visual) end
        end
        state.ids, state.style, state.activeSpellID = idSignature, styleSignature, activeSpellID
        state.container:Show()
    end)
    if not ok then
        if state then pcall(state.container.Hide, state.container) end
        overlays[frame] = nil
        failed[frame] = { signature = key, restricted = restricted }
        if ns.Debug and ns.Debug.Warn then ns.Debug:Warn("[TrackedAuras] cooldown aura: %s", tostring(err)) end
    else
        failed[frame] = nil
    end
end

function TrackedAuras:ReleaseCooldownOverlays(icon)
    local frame = icon.frame
    for _, overlays in ipairs({ cooldownDebuffs, cooldownBuffs }) do
        local state = overlays[frame]
        overlays[frame] = nil
        if state then pcall(state.container.Hide, state.container) end
    end
    cooldownDebuffFailures[frame], cooldownBuffFailures[frame] = nil, nil
end

function TrackedAuras:SetupPlayerAuraCount(icon, auraSpellID)
    local frame = icon.frame
    if not frame.stack then return end
    local state = icon._playerAuraCount
    local restricted = self:IsRestricted()
    if restricted and state then return end
    if icon._playerAuraCountFailed == restricted then return end
    local function styleCount(text)
        if not text then return end
        local point, _, relativePoint, x, y = frame.stack:GetPoint(1)
        point = point or "BOTTOMRIGHT"
        text:SetFont(frame.stack:GetFont())
        text:SetJustifyH("RIGHT")
        text:ClearAllPoints()
        text:SetPoint(point, state.container, relativePoint or point, x or -1, y or 1)
    end
    local ok, err = pcall(function()
        if not state then
            local container = createContainer(frame, "player")
            container:SetAllPoints(frame)
            container:SetFrameLevel(frame.cooldown:GetFrameLevel() + 6)
            state = { container = container }
            if not auraCountFormatter then
                local formatter = C_StringUtil.CreateNumericRuleFormatter()
                formatter:SetBreakpoints({ { threshold = 0, format = "%d", step = 1 } })
                auraCountFormatter = formatter
            end
            container:AddAuraSlot("count", unitFilters.player, {
                candidateFilters = { includeSpellIDs = { [auraSpellID] = true } },
                initializeFrame = function(button)
                    button:SetAllPoints(container)
                    button:SetMouseClickEnabled(false)
                    button:SetMouseMotionEnabled(false)
                    local text = button:CreateFontString(nil, "OVERLAY")
                    styleCount(text)
                    button:SetApplicationCount(text, { formatter = auraCountFormatter })
                    state.text = text
                end,
            })
        end
        styleCount(state.text)
    end)
    if ok then
        icon._playerAuraCount = state
        icon._playerAuraCountFailed = nil
    else
        if state then pcall(state.container.Hide, state.container) end
        icon._playerAuraCount = nil
        icon._playerAuraCountFailed = restricted
        if ns.Debug and ns.Debug.Warn then ns.Debug:Warn("[TrackedAuras] player aura count: %s", tostring(err)) end
    end
end

ns:RegisterEvent("PLAYER_TARGET_CHANGED", function()
    for _, key in ipairs({ "iconstarget", "barstarget" }) do
        local state = groups[key]
        if state and state.ready then state.frame:UpdateAllAuras() end
    end
    for _, state in pairs(orderedDisplays) do
        if state.key and state.root:IsShown() then
            for _, rail in ipairs({ state, state.measure }) do
                for _, slot in ipairs(rail.slots.target) do
                    if slot.frame:IsShown() then slot.frame:UpdateAllAuras() end
                end
            end
        end
    end
    local target = fixedBars and fixedBars.containers.target
    if target then target:UpdateAllAuras() end
    for _, state in pairs(independentBars) do
        if state.frame:IsShown() then state.containers.target:UpdateAllAuras() end
    end
    for _, state in pairs(cooldownDebuffs) do
        if state.container:IsShown() then state.container:UpdateAllAuras() end
    end
    local measure = iconAlignment and iconAlignment.measures.target
    if measure and measure:IsShown() then measure:UpdateAllAuras() end
end)

function TrackedAuras:IsRestricted()
    return InCombatLockdown()
        or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) == true
end

function TrackedAuras:Sync(kind, unit, config)
    local key = kind .. unit
    local state = groups[key]
    local show = config and next(config.ids) ~= nil
    if not show then
        if state then state.frame:Hide() end
        return true
    end
    if state and state.ready and state.signature == config.signature then
        state.frame:Show()
        return true
    end
    local restricted = self:IsRestricted()
    if restricted and state and state.ready then
        if state and state.ready then state.frame:Show() end
        return state and state.ready or false
    end
    local failure = failures[key]
    if failure and failure.signature == config.signature and (not failure.restricted or restricted) then
        return false
    end

    if not state or not state.ready then
        state = { auraGroups = {} }
        groups[key] = state
    end
    state.config = config
    local ok, err = pcall(function()
        if not state.ready then
            state.frame = createContainer(config.parent, unit)
            state.frame:Hide()
            state.frame:SetSize(1, 1)
        end
        local frame = state.frame
        syncGroups(state, unit, config)
        setLayout(frame, unit, config)
        frame:Show()
        frame:UpdateAllAuras()
    end)
    if not ok then
        if state.frame then pcall(state.frame.Hide, state.frame) end
        groups[key] = nil
        failures[key] = { signature = config.signature, reason = tostring(err), restricted = restricted }
        if ns.Debug and ns.Debug.Warn then
            ns.Debug:Warn("[TrackedAuras] %s/%s: %s", kind, unit, tostring(err))
        end
        return false
    end
    state.ready = true
    state.signature = config.signature
    failures[key] = nil
    return true
end

local function hideGroups(kind)
    for key, state in pairs(groups) do
        if state.frame and (not kind or key:sub(1, #kind) == kind) then
            state.frame:Hide()
        end
    end
end

function TrackedAuras:Hide(kind)
    hideGroups(kind)
    hideOrdered(kind)
    if not kind or kind == "icons" then hideIconAlignment() end
    if not kind or kind == "bars" then
        if fixedBars then fixedBars.frame:Hide() end
        for _, state in pairs(independentBars) do state.frame:Hide() end
    end
end

local function syncFixedBarPriority(row, entry, config)
    local measure = row.priority
    if not (next(entry.player) and next(entry.target)) then
        if measure then measure.frame:Hide() end
        return
    end
    if not measure then
        local frame = createContainer(row.frame, "player")
        frame:SetPoint("BOTTOMLEFT", row.frame)
        frame:SetAlpha(0)
        frame:SetSize(1, 1)
        frame:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
        frame:SetFlowLayoutAnchorPoint("LEFT")
        frame:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
        frame:SetFlowLayoutPadding(0, 1, 0, 0)
        measure = { frame = frame, auraGroups = {} }
        row.priority = measure
    end
    local width = config.width + config.clipMargin * 2
    syncGroups(measure, "player", {
        ids = entry.player, measure = true, width = width, height = 1, spacing = 0, maxFrames = 1,
        styleSignature = tostring(width),
    })
    measure.frame:Show()
    measure.frame:UpdateAllAuras()
    return measure.frame
end

local function positionFixedBarSlot(button, row, config, priority)
    button:ClearAllPoints()
    if priority then
        -- The native layout moves the lower-priority slot outside the clipped container while the buff is active.
        button:SetPoint("BOTTOMLEFT", priority, "BOTTOMRIGHT", -1, 0)
        button:SetSize(config.width, config.height)
    else
        button:SetAllPoints(row)
    end
end

local function updateFixedBar(state, index, entry, baseConfig, slotConfig)
    local config = baseConfig
    local row = state.rows[index]
    if not row then
        local frame = CreateFrame("Frame", nil, state.frame)
        row = { frame = frame, regions = makeRegions(frame, true), slots = {} }
        state.rows[index] = row
    end
    local frame, regions = row.frame, row.regions
    row.key = entry.key
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", state.frame, "BOTTOMLEFT", 0, (index - 1) * (config.height + config.spacing))
    frame:SetSize(config.width, config.height)
    frame:Show()
    applyStyle(frame, regions, withStyle(config, entry.appearance))
    regions.bar:SetShown(entry.showInactive ~= false)
    if entry.showInactive == false then regions.icon:Hide() end
    regions.bar:SetMinMaxValues(0, 1)
    regions.bar:SetValue(0)
    regions.icon:SetTexture(entry.icon)
    regions.icon:SetDesaturated(true)
    local styleOverrides = entry.styleOverrides or {}
    slotConfig = withStyle(slotConfig, styleOverrides)
    slotConfig.style.showName = entry.showInactive == false and slotConfig.showLabel
    if entry.showInactive == false then
        slotConfig.style.showBackground = config.style.showBackground
        slotConfig.style.border = config.style.border
    end
    if styleOverrides.showName ~= nil then
        slotConfig.style.showName = entry.showInactive == false and styleOverrides.showName
    end
    local priority = syncFixedBarPriority(row, entry, config)

    for _, unit in ipairs({ "target", "player" }) do
        local ids = entry[unit]
        local container = state.containers[unit]
        local key = tostring(index)
        local slot = row.slots[unit]
        local priorityFrame = unit == "target" and priority or nil
        if next(ids) then
            if not slot then
                container:AddAuraSlot(key, unitFilters[unit], {
                    candidateFilters = { includeSpellIDs = ids },
                    initializeFrame = function(button)
                        local visual = makeRegions(button, true)
                        row.slots[unit] = { button = button, regions = visual }
                        positionFixedBarSlot(button, frame, config, priorityFrame)
                        applyStyle(button, visual, slotConfig)
                        bindRegions(button, visual, true, slotConfig.style)
                    end,
                })
            else
                container:SetAuraSlotCandidateFilters(key, { includeSpellIDs = ids })
                container:SetAuraSlotEnabled(key, true)
                positionFixedBarSlot(slot.button, frame, config, priorityFrame)
                applyStyle(slot.button, slot.regions, slotConfig, true)
                bindDurationText(slot.button, slot.regions, slotConfig.style)
            end
        elseif slot then
            container:SetAuraSlotEnabled(key, false)
        end
    end
    -- The row supplies its label whether or not a native slot has an aura.
    local labelLayer = row.labelLayer
    if not labelLayer then
        labelLayer = CreateFrame("Frame", nil, frame)
        labelLayer:SetAllPoints(frame)
        labelLayer:SetFrameLevel(state.containers.player:GetFrameLevel() + 10)
        row.labelLayer = labelLayer
        row.label = labelLayer:CreateFontString(nil, "OVERLAY")
    end
    config.styleText(row.label, regions.bar, config.style.name, "LEFT")
    row.label:SetText(entry.name)
    row.label:SetAlpha(0.7)
    local showName = styleOverrides.showName
    if showName == nil then showName = slotConfig.showLabel end
    row.label:SetShown(showName and entry.showInactive ~= false)
end

function TrackedAuras:SyncFixedBars(config, rows, configSignature, independentKey)
    local state = independentKey and independentBars[independentKey] or (not independentKey and fixedBars)
    local failureKey = independentKey and ("independent/" .. independentKey) or "fixedBars"
    if not config or #rows == 0 then
        if state then state.frame:Hide() end
        return true
    end
    if state and state.signature == configSignature then
        if not state.frame:IsShown() then
            state.frame:Show()
            if not self:IsRestricted() then
                for _, container in pairs(state.containers) do container:UpdateAllAuras() end
            end
        end
        if not independentKey then hideGroups("bars") end
        return true
    end
    local restricted = self:IsRestricted()
    if restricted and state then
        if not state.ready then return false end
        state.frame:Show()
        if not independentKey then hideGroups("bars") end
        return true
    end
    local failure = failures[failureKey]
    if failure and failure.signature == configSignature and (not failure.restricted or restricted) then
        return false
    end

    local ok, err = pcall(function()
        if not state then
            local frame = CreateFrame("Frame", nil, config.parent)
            local targetClip = CreateFrame("Frame", nil, frame)
            targetClip:SetClipsChildren(true)
            state = { frame = frame, rows = {}, containers = {}, targetClip = targetClip }
            for i, unit in ipairs({ "target", "player" }) do
                local parent = unit == "target" and targetClip or frame
                local container = createContainer(parent, unit)
                container:SetAllPoints(parent)
                container:SetFrameLevel(frame:GetFrameLevel() + i * 3)
                state.containers[unit] = container
            end
        end
        state.frame:ClearAllPoints()
        if independentKey then
            state.frame:SetPoint("BOTTOMLEFT", config.parent, "BOTTOMLEFT", rows[1].x, rows[1].y)
            state.frame:SetSize(config.width, config.height)
        else
            state.frame:SetAllPoints(config.parent)
        end
        local baseConfig, slotConfig = {}, {}
        for key, value in pairs(config) do baseConfig[key], slotConfig[key] = value, value end
        baseConfig.style, slotConfig.style = {}, {}
        for key, value in pairs(config.style) do baseConfig.style[key], slotConfig.style[key] = value, value end
        baseConfig.style.pandemic, baseConfig.style.showName, baseConfig.style.showTimer = false, false, false
        baseConfig.style.activeBorder = nil
        baseConfig.style.gainColor = nil
        slotConfig.style.showBackground, slotConfig.style.showName, slotConfig.style.border = false, false, nil
        slotConfig.showLabel = config.style.showName
        local margin = math.max(24, config.width * 0.25, config.height * 0.25)
        baseConfig.clipMargin = margin
        state.targetClip:ClearAllPoints()
        state.targetClip:SetPoint("BOTTOMLEFT", state.frame, "BOTTOMLEFT", -margin, -margin)
        state.targetClip:SetSize(config.width + margin * 2, #rows * (config.height + config.spacing) + margin * 2)
        for index, entry in ipairs(rows) do updateFixedBar(state, index, entry, baseConfig, slotConfig) end
        for index = #rows + 1, #state.rows do
            local row = state.rows[index]
            row.frame:Hide()
            for unit in pairs(row.slots) do
                state.containers[unit]:SetAuraSlotEnabled(tostring(index), false)
            end
        end
        state.frame:Show()
        state.count = #rows
        for _, container in pairs(state.containers) do container:UpdateAllAuras() end
    end)
    if not ok then
        if state then state.frame:Hide() end
        if independentKey then independentBars[independentKey] = nil else fixedBars = nil end
        failures[failureKey] = { signature = configSignature, reason = tostring(err), restricted = restricted }
        if ns.Debug and ns.Debug.Warn then ns.Debug:Warn("[TrackedAuras] fixed bars: %s", tostring(err)) end
        return false
    end
    state.signature = configSignature
    state.ready = true
    failures[failureKey] = nil
    if independentKey then
        independentBars[independentKey] = state
    else
        fixedBars = state
        hideGroups("bars")
    end
    return true
end

function TrackedAuras:SyncIndependentBars(config, rows)
    local ready = true
    local active = {}
    for _, row in ipairs(rows or {}) do
        active[row.key] = true
        local key = table.concat({ tostring(config.parent), config.width, config.height,
            signature(config.style), signature(row) }, "/")
        if not self:SyncFixedBars(config, { row }, key, row.key) then ready = false end
    end
    for key, state in pairs(independentBars) do
        if not active[key] then state.frame:Hide() end
    end
    return ready
end

function TrackedAuras:SetFixedBarOverrides(overrides)
    local function apply(state)
        if not (state and state.ready and state.frame:IsShown()) then return end
        for index = 1, state.count or 0 do
            local row = state.rows[index]
            row.frame:SetShown(not overrides[row.key])
        end
    end
    apply(fixedBars)
    for _, state in pairs(independentBars) do apply(state) end
end

function TrackedAuras:GetFixedBarIndex(key)
    if not (fixedBars and fixedBars.ready and fixedBars.frame:IsShown()) then return nil end
    for index = 1, fixedBars.count or 0 do
        if fixedBars.rows[index].key == key then return index end
    end
end

function TrackedAuras:GetSourceStatus()
    local status = {}
    if failures.fixedBars then
        status[#status + 1] = "bars/fixed: " .. failures.fixedBars.reason
    elseif fixedBars and fixedBars.frame:IsShown() then
        status[#status + 1] = ("bars/fixed: %d rows installed"):format(fixedBars.count)
    end
    for _, kind in ipairs({ "icons", "bars" }) do
        local ordered = orderedDisplays[kind]
        if ordered and ordered.key and ordered.root:IsShown() then
            status[#status + 1] = kind .. ": shared buff/debuff order installed"
        end
        for _, unit in ipairs({ "player", "target" }) do
            local key = kind .. unit
            local failure = failures[key]
            local state = groups[key]
            if failure then
                status[#status + 1] = kind .. "/" .. unit .. " " .. failure.reason
            elseif state and state.ready then
                local ids = {}
                for id in pairs(state.config.ids) do ids[#ids + 1] = id end
                table.sort(ids)
                status[#status + 1] = ("%s/%s: %d registered [%s]"):format(kind, unit, #ids,
                    table.concat(ids, ", ", 1, math.min(#ids, 12)))
            else
                status[#status + 1] = kind .. "/" .. unit .. ": no filter installed"
            end
        end
    end
    return status
end

function TrackedAuras:SyncDisplay(kind, config, units, rows)
    if not config then
        self:Hide(kind)
        return not (next(units.player) or next(units.target))
    end
    local styleSignature = signature(config.style) .. "/" .. config.width .. "/" .. config.height
    local splitIcons = kind == "icons" and next(units.player) ~= nil and next(units.target) ~= nil
    local layoutSignature = table.concat({
        tostring(config.parent), config.point, config.width, config.height, config.spacing,
        tostring(config.vertical), tostring(splitIcons),
    }, "/")
    if rows then
        hideOrdered(kind)
        if #rows == 0 then
            self:Hide("bars")
            if fixedBars then fixedBars.signature = nil end
            return true
        end
        return self:SyncFixedBars(config, rows, layoutSignature .. "/" .. styleSignature .. "/" .. signature(rows))
    end
    if kind == "bars" and fixedBars then fixedBars.frame:Hide() end
    local bothUnits = next(units.player) and next(units.target)
    if config.order and bothUnits then
        local key = layoutSignature .. "/" .. styleSignature .. "/" .. signature(units)
            .. "/" .. signature(config.order) .. "/" .. signature(config.overrides)
        if syncOrdered(kind, config, units, key) then
            hideGroups(kind)
            if kind == "icons" then hideIconAlignment() end
            return true
        end
    end
    hideOrdered(kind)
    local alignment
    if splitIcons then
        alignment = syncIconAlignment(config, units, layoutSignature .. "/" .. signature(units)
            .. "/" .. signature(config.order) .. "/" .. signature(config.overrides))
    elseif kind == "icons" then
        hideIconAlignment()
    end
    local ready = true
    for _, unit in ipairs({ "player", "target" }) do
        local entry = {}
        for key, value in pairs(config) do entry[key] = value end
        entry.splitIcons = splitIcons
        entry.alignment = alignment
        entry.ids = units[unit]
        entry.overrides = config.overrides and config.overrides[unit]
        entry.order = config.order and config.order[unit]
        entry.reverseOrder = kind == "icons" and (splitIcons and unit == "player"
            or not splitIcons and (config.point == "RIGHT" or config.point == "BOTTOM"))
        entry.idSignature = signature(entry.ids)
        entry.styleSignature = styleSignature
        entry.signature = layoutSignature .. "/" .. styleSignature .. "/" .. entry.idSignature
            .. "/" .. signature(entry.overrides) .. "/" .. signature(entry.order) .. "/" .. tostring(alignment)
        if kind == "bars" and config.vertical and unit == "target" and next(units.player) then
            local player = groups.barsplayer
            entry.playerBars = player and player.ready and player.frame or nil
            entry.signature = entry.signature .. "/" .. tostring(entry.playerBars)
        end
        if not self:Sync(kind, unit, entry) then ready = false end
    end
    if not ready then self:Hide(kind) end
    return ready
end
