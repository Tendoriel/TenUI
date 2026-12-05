local addonName, ns = ...

ns.Widgets = ns.Widgets or {}

local LibStub = LibStub
local LSM = LibStub and LibStub("LibSharedMedia-3.0", true) or nil

local DEFAULT_FONT = [[Fonts\FRIZQT__.TTF]]
local DEFAULT_STATUSBAR = [[Interface\TargetingFrame\UI-StatusBar]]

local FONT_DIR = [[Interface\AddOns\TenUI\Media\Fonts\]]
local BUNDLED_FONTS = {
    { name = "IBM Plex Mono",          path = FONT_DIR .. "IBMPlexMono-Regular.ttf" },
    { name = "IBM Plex Mono SemiBold", path = FONT_DIR .. "IBMPlexMono-SemiBold.ttf" },
    { name = "Inter SemiBold",         path = FONT_DIR .. "Inter-SemiBold.ttf" },
}

if LSM then
    for i = 1, #BUNDLED_FONTS do
        pcall(LSM.Register, LSM, "font", BUNDLED_FONTS[i].name, BUNDLED_FONTS[i].path)
    end
end

local function looksLikePath(s)
    if type(s) ~= "string" then return false end
    if s:find("\\", 1, true) then return true end
    if s:find("/", 1, true) then return true end
    return false
end

local emptyStyle = {}
function ns:GetGlobalStyle()
    local p = self.savedVarsReady and self:GetProfile()
    return p and p.globalStyle or emptyStyle
end

local function resolveFont(key, fallback)
    if not key or key == "" then return fallback end
    if looksLikePath(key) then return key end
    if ns.Controls and ns.Controls.ResolveFontPath then
        local ok, path = pcall(ns.Controls.ResolveFontPath, key)
        if ok and type(path) == "string" and path ~= "" then
            return path
        end
    end
    if LSM then
        local found = LSM:Fetch("font", key, true)
        if found then return found end
    end
    return fallback or key
end

local function resolveMedia(kind, key, fallback)
    local default = not key or key == "" or key == "default" or key == "GLOBAL"
    if kind == "statusbar" and (default or key == DEFAULT_STATUSBAR) then key = ns:GetGlobalStyle().texture or DEFAULT_STATUSBAR end
    if kind == "font" and (default or key == DEFAULT_FONT) then key = ns:GetGlobalStyle().font or key end
    if kind == "statusbar" and (key == "Blizzard" or key == "default") then return DEFAULT_STATUSBAR end
    if kind == "font" then
        return resolveFont(key, fallback)
    end
    if not key or key == "" then return fallback end
    if looksLikePath(key) then return key end
    if not LSM then return fallback or key end
    local found = LSM:Fetch(kind, key, true)
    return found or fallback or key
end

ns.Widgets.resolveMedia = resolveMedia
ns.Widgets.DEFAULT_FONT = DEFAULT_FONT
ns.Widgets.DEFAULT_STATUSBAR = DEFAULT_STATUSBAR
