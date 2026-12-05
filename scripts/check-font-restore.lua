-- A font replacer rewrites TenUI's named fonts; opening a TenUI window must restore them.
local fonts = {}
function CreateFont(name)
    local fo = {}
    function fo:SetFont(path, size, flags) self.path, self.size, self.flags = path, size, flags end
    function fo:GetFont() return self.path, self.size, self.flags end
    function fo:SetShadowOffset() end
    function fo:SetShadowColor() end
    fonts[name] = fo
    _G[name] = fo
    return fo
end
local stub = setmetatable({}, {__index = function() return function() end end})
CreateFrame = function() return stub end

local ns = {}
assert(loadfile("TenUI/Options/Skin.lua"))("TenUI", ns)
local UI = ns.UI

local label = assert(fonts.TenUI_FontLabel, "TenUI_FontLabel not created")
local own = label.path
assert(own:find("SourceSans3"), "unexpected TenUI label font " .. tostring(own))
local title = UI.MakeFont("TenUI_FontWizardTitle", UI.Theme.font.semibold, 22)

-- What a replacer such as NaowhUI does: keep the size, swap the face.
for _, fo in pairs(fonts) do fo:SetFont("Interface\\AddOns\\Other\\Replaced.ttf", fo.size, fo.flags) end

local hooks = {}
local window = setmetatable({HookScript = function(_, k, fn) hooks[k] = fn end}, {__index = function() return function() return stub end end})
pcall(UI.SkinWindow, window) -- only the OnShow hook matters; the art calls run on stubs
assert(hooks.OnShow, "SkinWindow did not hook OnShow")
hooks.OnShow(window)

assert(label.path == own and label.size == 14, "label font not restored: " .. tostring(label.path))
assert(title.path == UI.Theme.font.semibold and title.size == 22, "wizard title font not restored")
for name, fo in pairs(fonts) do assert(not fo.path:find("Replaced"), name .. " still replaced") end
print("PASS Fonts: TenUI windows restore their own font faces after a font replacer")
