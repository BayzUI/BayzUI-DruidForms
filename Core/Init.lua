local ADDON_NAME, ns = ...
local type, pairs, tostring, pcall = type, pairs, tostring, pcall

_G.BayzUI_DruidForms = ns

ns.ADDON_NAME = ADDON_NAME or "BayzUI-DruidForms"
ns.TITLE = "BayzUI - Druid Forms"
ns.MEDIA_PATH = "Interface\\AddOns\\BayzUI-DruidForms\\Media\\"
ns.DONATE_URL = "https://buymeacoffee.com/qqhrqqhr2"
ns.BUTTON_NAME = "BayzUIDruidFormsButton"

ns.Style = {
    bgPrimary   = { 0.071, 0.094, 0.122, 0.97 },
    bgSecondary = { 0.114, 0.157, 0.192, 0.96 },
    bgInput     = { 0.047, 0.067, 0.086, 0.96 },
    bgHover     = { 0.160, 0.210, 0.260, 1.00 },
    bgAccent    = { 0.230, 0.150, 0.080, 0.96 },
    bgAccentHot = { 0.300, 0.190, 0.100, 1.00 },
    border      = { 0.204, 0.298, 0.357, 1.00 },
    textBody    = { 0.929, 0.957, 0.969, 1.00 },
    textMuted   = { 0.655, 0.725, 0.773, 1.00 },
    accent      = { 0.961, 0.604, 0.290, 1.00 },
    accentHex   = "F59A4A",
    warning     = { 0.906, 0.486, 0.439, 1.00 },
    disabled    = { 0.388, 0.447, 0.482, 1.00 },
}

ns.DEFAULTS = {
    language           = "auto",
    combatForm         = "bear",
    combatReshift      = false,
    shiftMode          = "safe",
    useAquatic         = true,
    outdoorForm        = "travel",
    indoorCat          = true,
    combatPrep         = false,
    catProwl           = false,
    useWheel           = true,
    wheelRadius        = 96,
    wheelDeadzone      = 36,
    wheelHoldDelay     = 200,
    wheelOpacity       = 90,
    wheelShowMana      = true,
    useModifiers       = true,
    shiftForm          = "bear",
    ctrlForm           = "cat",
    preferredMount     = 0,
    showButton         = true,
    buttonSize         = 40,
    buttonAlpha        = 100,
    lockButton         = false,
    showTickBar        = false,
    buttonPos          = nil,
    showManaBar        = true,
    manaBarOnlyShifted = true,
    manaBarHideFull    = false,
    manaBarShowShifts  = true,
    manaBarWidth       = 180,
    manaBarHeight      = 18,
    manaBarAlpha       = 95,
    manaBarLock        = false,
    manaBarPos         = nil,
    showFormBar        = false,
    formBarOrientation = "horizontal",
    formBarSize        = 36,
    formBarAlpha       = 100,
    formBarLock        = false,
    formBarShowCancel  = true,
    formBarShowMount   = false,
    formBarShowLabels  = true,
    formBarPos         = nil,
}

function ns.IsSecret(value)
    if type(_G.issecretvalue) ~= "function" then return false end
    local ok, secret = pcall(_G.issecretvalue, value)
    return ok and secret and true or false
end

function ns.InCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

local afterCombat = {}
function ns.RunAfterCombat(key, fn)
    if not ns.InCombat() then
        fn()
        return
    end
    afterCombat[key] = fn
end

function ns.Print(msg)
    print("|cff" .. ns.Style.accentHex .. "BayzUI - Druid Forms:|r " .. tostring(msg or ""))
end

function ns.GetVersion()
    local getter = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    if type(getter) == "function" then
        local ok, ver = pcall(getter, ns.ADDON_NAME, "Version")
        if ok and type(ver) == "string" and ver ~= "" and not ver:find("^@") then
            return ver
        end
    end
    return ""
end

function ns.IsDruid()
    local ok, _, classFile = pcall(UnitClass, "player")
    return ok and classFile == "DRUID"
end

function ns.FitText(fs, text, maxWidth, baseSize, minSize)
    if not fs then return end
    text = text or ""
    fs:SetWordWrap(false)
    if fs.SetTextScale then fs:SetTextScale(1) end
    local font, rawSize, flags = fs:GetFont()
    if not font then
        fs:SetText(text)
        return
    end
    local function applySize(size)
        if fs.SetTextScale and rawSize and rawSize > 0 then
            fs:SetTextScale(size / rawSize)
        else
            fs:SetFont(font, size, flags)
        end
    end
    applySize(baseSize)
    fs:SetText(text)
    local size = baseSize
    while fs:GetStringWidth() > maxWidth and size > minSize do
        size = size - 0.5
        applySize(size)
    end
    if fs:GetStringWidth() > maxWidth then
        local original = text
        while #text > 0 and fs:GetStringWidth() > maxWidth do
            local cut = #text
            while cut > 1 and string.byte(text, cut) >= 128 and string.byte(text, cut) < 192 do
                cut = cut - 1
            end
            text = text:sub(1, cut - 1)
            fs:SetText(text .. "...")
            if text == original then break end
        end
    end
end

local VALID_POINTS = {
    CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true,
    TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true,
}

function ns.IsValidPos(pos)
    return type(pos) == "table"
        and VALID_POINTS[pos[1]] == true
        and VALID_POINTS[pos[2]] == true
        and type(pos[3]) == "number" and math.abs(pos[3]) < math.huge
        and type(pos[4]) == "number" and math.abs(pos[4]) < math.huge
end

-- First install only: accounts that already have saved settings keep theirs (db.firstLayout marks the new ones).
function ns.FirstLayout(db)
    db.buttonPos = { "BOTTOM", "BOTTOM", -365, 134 }
end

function ns:InitDB()
    if type(_G.BayzUI_DruidFormsDB) ~= "table" then
        _G.BayzUI_DruidFormsDB = { firstLayout = 1 }
        ns.FirstLayout(_G.BayzUI_DruidFormsDB)
    end
    local db = _G.BayzUI_DruidFormsDB

    if db.outdoorForm == nil and db.useTravel ~= nil then
        db.outdoorForm = db.useTravel and "travel" or "cat"
    end
    db.useTravel = nil
    for key, value in pairs(self.DEFAULTS) do
        if db[key] == nil then db[key] = value end
    end
    db.buttonSize = math.max(24, math.min(64, tonumber(db.buttonSize) or 40))
    db.buttonAlpha = math.max(30, math.min(100, tonumber(db.buttonAlpha) or 100))
    db.wheelRadius = math.max(64, math.min(160, tonumber(db.wheelRadius) or 96))
    db.wheelDeadzone = math.max(16, math.min(64, tonumber(db.wheelDeadzone) or 36))
    db.wheelHoldDelay = math.max(100, math.min(500, tonumber(db.wheelHoldDelay) or 200))
    db.wheelOpacity = math.max(50, math.min(100, tonumber(db.wheelOpacity) or 90))
    db.wheelShowMana = db.wheelShowMana ~= false
    db.preferredMount = math.max(0, math.floor(tonumber(db.preferredMount) or 0))
    db.lockButton = db.lockButton and true or false
    db.showTickBar = db.showTickBar and true or false

    db.showManaBar = db.showManaBar ~= false
    db.manaBarOnlyShifted = db.manaBarOnlyShifted ~= false
    db.manaBarHideFull = db.manaBarHideFull and true or false
    db.manaBarShowShifts = db.manaBarShowShifts ~= false
    db.manaBarWidth = math.max(120, math.min(300, tonumber(db.manaBarWidth) or 180))
    db.manaBarHeight = math.max(14, math.min(28, tonumber(db.manaBarHeight) or 18))
    db.manaBarAlpha = math.max(30, math.min(100, tonumber(db.manaBarAlpha) or 95))
    db.manaBarLock = db.manaBarLock and true or false

    db.showFormBar = db.showFormBar and true or false
    db.formBarSize = math.max(24, math.min(56, tonumber(db.formBarSize) or 36))
    db.formBarAlpha = math.max(30, math.min(100, tonumber(db.formBarAlpha) or 100))
    db.formBarLock = db.formBarLock and true or false
    db.formBarShowCancel = db.formBarShowCancel ~= false
    db.formBarShowMount = db.formBarShowMount and true or false
    db.formBarShowLabels = db.formBarShowLabels ~= false

    if db.buttonPos ~= nil and not ns.IsValidPos(db.buttonPos) then db.buttonPos = nil end
    if db.manaBarPos ~= nil and not ns.IsValidPos(db.manaBarPos) then db.manaBarPos = nil end
    if db.formBarPos ~= nil and not ns.IsValidPos(db.formBarPos) then db.formBarPos = nil end

    local CHOICES = {
        combatForm = { bear = true, cat = true, caster = true, moonkin = true },
        outdoorForm = { travel = true, mount = true, cat = true },
        shiftForm = { bear = true, cat = true, travel = true, aquatic = true, moonkin = true, mount = true },
        shiftMode = { safe = true, powershift = true, toggle = true },
        formBarOrientation = { horizontal = true, vertical = true },
    }
    CHOICES.ctrlForm = CHOICES.shiftForm
    for key, allowed in pairs(CHOICES) do
        if not allowed[db[key]] then db[key] = self.DEFAULTS[key] end
    end
    self.db = db
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_REGEN_ENABLED")
boot:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == ns.ADDON_NAME then ns:InitDB() end
    elseif event == "PLAYER_LOGIN" then
        if not ns.db then ns:InitDB() end
        if ns.Start then ns.Start() end
        if ns.RegisterBlizzardOptions then ns:RegisterBlizzardOptions() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        for key, fn in pairs(afterCombat) do
            afterCombat[key] = nil
            pcall(fn)
        end
    end
end)
