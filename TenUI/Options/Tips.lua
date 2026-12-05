local _, ns = ...
local UI = ns.UI

-- One-line descriptions keyed by control label. Labels not listed still get the action hint.
local TIPS = {
    -- General
    ["Enable TenUI"] = "Show or hide the whole TenUI HUD. Your settings are kept.",
    ["Global Scale"] = "Scale every TenUI frame at once.",
    ["Show Minimap Button"] = "Show the TenUI button on the minimap.",
    ["Default font"] = "Font for every module set to Global default.",
    ["Default bar texture"] = "Bar texture for every module set to Global default.",
    ["Default outline"] = "Text outline for every module set to Global default.",
    ["Enable Tooltip IDs"] = "Add item, spell and icon IDs to game tooltips.",
    ["Only while Shift is held"] = "Show the IDs only while Shift is held down.",
    ["Enable Glow Effects"] = "Master switch for every TenUI glow.",

    -- Cooldowns
    ["Replace with active player buff"] = "While the spell's buff is on you, the icon shows the buff timer instead of the cooldown.",
    ["Show your debuff time on the current target"] = "Show how long your debuff from this spell lasts on your target.",
    ["Proc Glow Enabled"] = "Glow when the spell procs.",
    ["Proc Glow Style"] = "Glow effect used for procs.",
    ["Ready Glow Enabled"] = "Glow when the spell comes off cooldown.",
    ["Ready Glow Style"] = "Glow effect used when the spell is ready.",
    ["Only in Combat"] = "Only glow while you are in combat.",
    ["Max Stacks Glow Enabled"] = "Glow when every charge is available.",
    ["Max Stacks Glow Style"] = "Glow effect used at full charges.",
    ["Show Cooldown Text"] = "Show the remaining cooldown as a number.",
    ["Tint out-of-range abilities"] = "Tint the icon when your target is out of range.",
    ["Tint abilities with insufficient resources"] = "Tint the icon when you lack the resource to cast it.",
    ["Hide Until Learned"] = "Hide the icon until you learn the spell.",
    ["Combat Only"] = "Show this only in combat.",
    ["Click consumables to use them outside combat"] = "Click a potion or item icon to use it. Out of combat only.",
    ["Show Item Count"] = "Show how many of the item you carry.",
    ["Hide If Missing"] = "Hide the icon when you have none of the item.",
    ["Show Tooltip On Hover"] = "Show the spell or item tooltip when you hover the icon.",
    ["Enable 2nd Row"] = "Split this group into two rows.",
    ["Flash cooldown icon on action button press"] = "Flash the icon when you press its action bar key.",
    ["Show GCD Swipe"] = "Show the global cooldown swipe on icons.",
    ["Selected Bar"] = "The bar the settings below apply to.",

    -- Tracked auras
    ["Show Known Spells Only"] = "Hide auras from talents you have not taken.",
    ["Duplicate aura shown in"] = "When an aura is tracked as both icon and bar, choose where it shows.",
    ["Show Duration Swipe"] = "Darken the icon as the aura runs out.",
    ["Show Icon on Bars"] = "Show the spell icon at the start of each bar.",
    ["Keep inactive bars visible"] = "Keep empty bars on screen while the aura is not active.",
    ["Timer decimals below (0 = off)"] = "Show tenths of a second when fewer seconds than this remain.",
    ["Tracked aura tooltips"] = "Show the spell tooltip when you hover a tracked aura.",
    ["Show Blizzard's Pandemic warning"] = "Mark the aura when refreshing it now keeps the most duration.",
    ["Show stacks"] = "Show the stack count on the icon.",
    ["Active aura highlight"] = "Highlight the icon while the aura is active.",
    ["Color expiring aura timers"] = "Recolor the timer when the aura is about to expire.",
    ["Low time (seconds)"] = "Seconds left at which the timer changes color.",
    ["Display in"] = "Show this aura as an icon or as a bar.",
    ["Visibility"] = "When this aura is allowed to show.",
    ["Independent position"] = "Detach this aura from its group so it can be moved on its own in Edit Mode.",
    ["Custom color for this aura"] = "Use its own color instead of the group color.",
    ["Copy appearance from"] = "Copy every style setting from another tracked aura.",
    ["Glow when aura appears"] = "Glow when the aura is applied.",
    ["Glow at maximum stacks"] = "Glow while the aura is at full stacks.",
    ["Maximum stacks"] = "Stack count that counts as full. Works in combat.",
    ["Stack animation"] = "How full stacks look: a built-in pulse or outline, or any glow effect.",
    ["Glow below a time threshold"] = "Glow when less time is left than the threshold.",
    ["Glow threshold (seconds)"] = "Seconds left at which the glow starts.",
    ["Timer color threshold (seconds)"] = "Seconds left at which the timer changes color.",

    -- Layout
    ["Attach to"] = "Frame this one is pinned to. It moves with that frame.",
    ["Attach to edge"] = "Side of the parent frame to attach to.",
    ["Attachment offset"] = "Gap between this frame and the one it is attached to.",
    ["Match width of Essential Cooldowns"] = "Use the width of the Essential Cooldowns row.",
    ["Show action keybinds"] = "Show the action bar keybind on each icon.",
    ["Icon zoom (%)"] = "Crop the icon edges. Higher shows less of the border art.",
    ["Swipe opacity (%)"] = "How dark the cooldown swipe is.",
    ["Reverse cooldown swipe"] = "The swipe fills instead of emptying.",
    ["Growth"] = "Direction new icons are added in.",
    ["Desaturate on cooldown"] = "Show the icon in gray while it is on cooldown.",
    ["Show assisted rotation hint"] = "Highlight the spell Blizzard's Assisted Combat suggests next.",
    ["Use Masque skin"] = "Let the Masque addon skin these icons.",
    ["Copy visuals from"] = "Copy size, font and border settings from another group.",
    ["Orientation"] = "Lay out icons in a row or a column.",
    ["Tracked bar icon"] = "Where the icon sits on tracked bars.",
    ["Timer direction"] = "Whether bars drain or fill as time passes.",
    ["Active bar order outside combat"] = "How active bars are sorted out of combat.",
    ["Show spark at fill edge"] = "Bright line at the edge of the bar fill.",
    ["State"] = "When this frame is shown.",
    ["Alpha"] = "Opacity of the frame.",
    ["Only Show in Instances"] = "Hide outside dungeons, raids and other instances.",
    ["Hide in Housing"] = "Hide inside player housing.",
    ["Hide when Mounted"] = "Hide while you are mounted.",
    ["Enable Snapping"] = "Frames snap to nearby edges while you drag them in Edit Mode.",
    ["Snap Distance (px)"] = "How close a frame has to get before it snaps.",
    ["Snap Gap (px)"] = "Space left between snapped frames.",
    ["Show Snap Lines"] = "Show guide lines while a frame snaps.",
    ["Show Alignment Grid (Edit Mode)"] = "Show a grid while Edit Mode is on.",

    -- Resources
    ["Smooth bar animation"] = "Slide the bar between values instead of jumping.",
    ["Power bar number format"] = "How the resource number is written.",
    ["Hide resources out of combat"] = "Hide the resource bars out of combat.",
    ["Show cast prediction (green gain, red spend)"] = "While casting, show the resource the cast will give (green) or cost (red).",
    ["Fill the space of an unavailable secondary bar"] = "If your spec has no secondary resource, the primary bar takes its space.",
    ["Primary Power Type Override"] = "Choose which power the primary bar shows.",
    ["Recolor at Threshold"] = "Change the bar color past a set percentage.",
    ["Threshold Direction"] = "Recolor above or below the threshold.",
    ["Threshold Lines (ability cost)"] = "Draw a tick at the cost of your key abilities.",
    ["Show Cost Number on Lines"] = "Write the cost next to each tick.",
    ["Show mana in Cat and Bear Form"] = "Druid: keep the mana bar in Cat and Bear Form.",
    ["Enable Secondary Resource"] = "Show combo points, runes, Holy Power and other class resources.",
    ["Sunfury: show Arcane Soul countdown in GCDs"] = "Count Arcane Soul down in global cooldowns instead of seconds.",
    ["Show Ebon Might bar"] = "Augmentation: show the Ebon Might duration bar.",
    ["Point Colors"] = "Color of each point.",
    ["Pip Spacing"] = "Gap between points.",

    -- Cast bar
    ["Preview scenario"] = "Cast type the preview plays.",
    ["Auto Icon Size (match bar height)"] = "Size the spell icon to the bar height.",
    ["Show elapsed / total cast time"] = "Timer reads 1.2 / 2.5 instead of the time left.",
    ["Show channel tick marks"] = "Mark each tick of channeled spells.",
    ["Show Instant Casts"] = "Briefly show the bar for instant casts.",
    ["Interruptible (Cast)"] = "Bar color for casts that can be interrupted.",
    ["Non-Interruptible"] = "Bar color for casts that cannot be interrupted.",
    ["Empower"] = "Bar color for hold-to-charge spells.",
    ["Hold Time (s)"] = "How long the bar stays after the cast ends.",

    -- Dragon riding
    ["Enable Dragon Riding HUD"] = "Show speed and charges while skyriding.",
    ["Thrill Color Change"] = "Recolor the speed bar during Thrill of the Skies.",
    ["Thrill Marker (tick)"] = "Mark the speed at which Thrill of the Skies starts.",

    -- QoL
    ["Enable Combat Alerts"] = "Show a text alert when you enter or leave combat.",
    ["Hold Duration (s)"] = "How long the alert stays fully visible.",
    ["Unlock to move"] = "Show a handle to drag this frame. Turn off when done.",
    ["Enable Talent Reminder"] = "Warn when your talents do not match the build saved for this content.",
    ["Show build name on Ready Check"] = "Print your loadout name when a ready check starts.",
    ["Check expected build on Ready Check"] = "Compare your talents to the saved build on ready check.",
    ["Check expected build on dungeon/raid entry"] = "Compare your talents to the saved build when you enter.",
    ["Show mismatch warning popup"] = "Show a popup, not only a chat line, when the build is wrong.",

    -- Profiles
    ["Source Profile"] = "Profile to copy settings from.",
    ["Saved specialization"] = "Specialization that loads this profile.",
    ["Export full profile"] = "Include every section in the export string.",
    ["Use current settings for omitted sections when creating a profile"] = "Sections missing from an imported string take your current settings.",
}

local HINTS = {
    toggle = "Click to turn on or off.",
    slider = "Drag, type a value, or use the arrows.",
    dropdown = "Click to choose.",
    color = "Click to pick a color.",
    swatchRow = "Click a swatch to pick its color.",
    edit = "Type, then press Enter.",
}

local T = UI.Theme.color

local function showTip(row)
    GameTooltip:SetOwner(row, "ANCHOR_NONE")
    GameTooltip:SetPoint("BOTTOMLEFT", row, "TOPLEFT", 0, 2)
    GameTooltip:SetText(row.tipTitle, T.textBright[1], T.textBright[2], T.textBright[3])
    local tip = row.tip or TIPS[row.tipTitle]
    if tip then GameTooltip:AddLine(tip, T.textDim[1], T.textDim[2], T.textDim[3], true) end
    local hint = HINTS[row.layoutKind]
    if row.resetHint then hint = (hint and hint .. " " or "") .. "Right-click the label to reset." end
    if hint then GameTooltip:AddLine(hint, T.textFaint[1], T.textFaint[2], T.textFaint[3], true) end
    GameTooltip:Show()
end

-- TenUI look for GameTooltip while one of our windows owns it; every other tooltip keeps Blizzard's.
local ROOTS = { TenUIOptionsFrame = true, TenUISetupWizard = true, TenUIDropListPopup = true }
local skin, swapped = nil, {}

local function ownedByTenUI(owner)
    while owner do
        local name = owner.GetName and owner:GetName()
        if name and ROOTS[name] then return true end
        owner = owner.GetParent and owner:GetParent()
    end
end

local function unskin(tt)
    if not tt.tenSkinned then return end
    tt.tenSkinned = nil
    skin.bg:Hide()
    skin.edge.SetShown(false)
    if tt.NineSlice then tt.NineSlice:SetAlpha(1) end
    for fs, font in pairs(swapped) do
        fs:SetFontObject(font)
        swapped[fs] = nil
    end
end

GameTooltip:HookScript("OnShow", function(tt)
    if not ownedByTenUI(tt:GetOwner()) then return end
    if not skin then
        skin = { bg = UI.Rect(tt, "BACKGROUND", { .035, .027, .075, .97 }), edge = UI.Border(tt, T.lineSoft) }
        skin.bg:SetAllPoints()
    end
    tt.tenSkinned = true
    skin.bg:Show()
    skin.edge.SetShown(true)
    if tt.NineSlice then tt.NineSlice:SetAlpha(0) end
    for i = 1, tt:NumLines() do
        local fs = _G["GameTooltipTextLeft" .. i]
        if fs and not swapped[fs] then
            swapped[fs] = fs:GetFontObject() or GameTooltipText
            fs:SetFontObject(i == 1 and UI.Fonts.label or UI.Fonts.small)
        end
    end
    tt:Show() -- re-measure with the TenUI fonts
end)
GameTooltip:HookScript("OnTooltipCleared", unskin)
GameTooltip:HookScript("OnHide", unskin)

local function hideTip(row)
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end

-- Every labeled settings row gets the same compact native tooltip.
for _, name in ipairs({ "CreateCheckBox", "CreateSlider", "CreateDropdownLikeList",
    "CreateColorSwatch", "CreateColorSwatchRow", "CreateEditBox" }) do
    local make = UI[name]
    UI[name] = function(parent, labelText, ...)
        local row = make(parent, labelText, ...)
        if row and not row.tipTitle and type(labelText) == "string" and strtrim(labelText) ~= "" then
            row.tipTitle = strtrim(labelText)
            row:EnableMouse(true)
            row:HookScript("OnEnter", showTip)
            row:HookScript("OnLeave", hideTip)
        end
        return row
    end
end
UI.CreateToggle = UI.CreateCheckBox
