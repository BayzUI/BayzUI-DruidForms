local _, ns = ...
local ipairs, pcall, rawget, tostring, type = ipairs, pcall, rawget, tostring, type
local format = string.format

local settingsWin, canvasHandle, capture, macroCopyWin
local FORM_ORDER = { "bear", "aquatic", "cat", "travel", "moonkin" }
local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }

local function rgba(c) return c[1], c[2], c[3], c[4] or 1 end
local function S() return ns.Style end

local function tr(ko, en)
    local active = ns.GetActiveLang and ns:GetActiveLang() or "koKR"
    return active == "koKR" and ko or en
end

local function cancelCapture()
    if not capture then return end
    if capture.EnableKeyboard then pcall(capture.EnableKeyboard, capture, false) end
    if capture.SetPropagateKeyboardInput then pcall(capture.SetPropagateKeyboardInput, capture, true) end
    if capture:IsShown() then capture:Hide() end
end
ns.CancelKeyCapture = cancelCapture

local function finishCapture(key)
    cancelCapture()
    if key then
        local action = type(GetBindingAction) == "function" and GetBindingAction(key) or ""
        if action ~= "" and action ~= ns.BindingName() then
            ns.Print(format(ns:L("keyReplaced"), key, _G["BINDING_NAME_" .. action] or action))
        end
        if ns.db and ns.db.useModifiers and not key:find("%-") and type(GetBindingAction) == "function" then
            local taken = {}
            for _, mod in ipairs({ "SHIFT", "CTRL" }) do
                local combo = mod .. "-" .. key
                local other = GetBindingAction(combo) or ""
                if other ~= "" and other ~= ns.BindingName() then
                    taken[#taken + 1] = combo .. " (" .. (_G["BINDING_NAME_" .. other] or other) .. ")"
                end
            end
            if #taken > 0 then
                ns.Print(format(ns:L("keyModTaken"), table.concat(taken, ", ")))
            end
        end
        ns.SetKey(key)
    end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

local function startCapture()
    if ns.InCombat() then
        ns.Print(ns:L("combatLater"))
        return
    end
    local host = settingsWin and settingsWin:Frame()
    if not host then return end
    if not capture or capture:GetParent() ~= host then
        capture = CreateFrame("Frame", nil, host)
        capture:SetAllPoints(host)
        capture:SetFrameLevel(host:GetFrameLevel() + 50)
        capture:EnableMouse(true)
        local shade = capture:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints()
        shade:SetColorTexture(0, 0, 0, 0.80)
        capture.text = capture:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        capture.text:SetPoint("CENTER")
        capture.text:SetWidth(520)
        capture.text:SetTextColor(rgba(S().accent))
        pcall(capture.RegisterEvent, capture, "PLAYER_REGEN_DISABLED")
        capture:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_REGEN_DISABLED" then
                cancelCapture()
            end
        end)
        capture:SetScript("OnHide", function(self)
            if self.EnableKeyboard then pcall(self.EnableKeyboard, self, false) end
            if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, true) end
        end)
        capture:SetScript("OnKeyDown", function(_, key)
            if ns.InCombat() then cancelCapture() return end
            if MODIFIER_KEYS[key] then return end
            if key == "ESCAPE" then finishCapture(nil) return end
            local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
                .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
            finishCapture(combo)
        end)
        capture:SetScript("OnMouseDown", function(_, mouse)
            local map = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
            if map[mouse] then finishCapture(map[mouse]) end
        end)
        capture:SetScript("OnMouseWheel", function(_, delta)
            finishCapture(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
        end)
        capture:EnableMouseWheel(true)
    end
    capture:EnableKeyboard(true)
    if capture.SetPropagateKeyboardInput then pcall(capture.SetPropagateKeyboardInput, capture, false) end
    capture.text:SetText(ns:L("pressKey"))
    capture:Show()
end

function ns.ShowDonatePopup()
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.OpenDonate) == "function" then
        lib.OpenDonate({
            url = ns.DONATE_URL,
            icon = ns.MEDIA_PATH .. "Icon",
            text = tr,
        })
    end
end

local function openMacroCopyPopup(text)
    if not macroCopyWin then
        local f = CreateFrame("Frame", "BayzUIDruidFormsMacroCopy", UIParent, "BackdropTemplate")
        f:SetSize(460, 260)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:SetClampedToScreen(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        ns.UIKit:ApplyBackdrop(f, 1, 1)
        f:SetBackdropColor(0.071, 0.094, 0.122, 0.98)
        f:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
        local look = rawget(_G, "BayzUILook")
        if type(look) == "table" then
            if type(look.Panel) == "function" then pcall(look.Panel, f, "window") end
            if type(look.WindowRim) == "function" then pcall(look.WindowRim, f, S().accent) end
        elseif ns.Skin then
            ns.Skin.Window(f)
        end
        f:Hide()
        if UISpecialFrames then
            local exists = false
            for i = 1, #UISpecialFrames do
                if UISpecialFrames[i] == "BayzUIDruidFormsMacroCopy" then exists = true break end
            end
            if not exists then UISpecialFrames[#UISpecialFrames + 1] = "BayzUIDruidFormsMacroCopy" end
        end
        local pad = ns.GamePad or rawget(_G, "BayzUI_GamePad")
        if type(pad) == "table" then
            if type(pad.KeepOnScreen) == "function" then pcall(pad.KeepOnScreen, f) end
            if type(pad.RegisterWindow) == "function" then pcall(pad.RegisterWindow, f, { close = function() f:Hide() end }) end
        end

        local top = CreateFrame("Frame", nil, f, "BackdropTemplate")
        top:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
        top:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
        top:SetHeight(36)
        top:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
        top:SetBackdropColor(0.114, 0.157, 0.192, 0.98)
        top:EnableMouse(true)
        top:RegisterForDrag("LeftButton")
        top:SetScript("OnDragStart", function() f:StartMoving() end)
        top:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
        local title = top:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("LEFT", 14, 0)
        title:SetTextColor(rgba(S().accent))
        f.title = title

        local close = CreateFrame("Button", nil, top, "BackdropTemplate")
        close:SetSize(22, 22)
        close:SetPoint("RIGHT", top, "RIGHT", -8, 0)
        ns.UIKit:ApplyBackdrop(close)
        close.label = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        close.label:SetPoint("CENTER")
        close.label:SetText("X")
        if ns.Skin then ns.Skin.Button(close, "red") end
        if type(look) == "table" and type(look.ControlIcon) == "function" then
            pcall(look.ControlIcon, close, "close", 14, close.label, true)
        end
        close:SetScript("OnClick", function() f:Hide() end)

        local prompt = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        prompt:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -44)
        prompt:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -44)
        prompt:SetJustifyH("LEFT")
        prompt:SetTextColor(0.76, 0.82, 0.88)
        f.prompt = prompt

        local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
        box:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -64)
        box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 14)
        ns.UIKit:ApplyBackdrop(box)
        box:SetBackdropColor(0.047, 0.067, 0.086, 0.96)
        box:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)

        local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 6, -6)
        scroll:SetPoint("BOTTOMRIGHT", -26, 6)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFontObject(rawget(_G, "ChatFontNormal") or "GameFontHighlightSmall")
        edit:SetWidth(392)
        edit:SetTextColor(1, 1, 1)
        edit:SetScript("OnEscapePressed", function() f:Hide() end)
        edit:SetScript("OnTextChanged", function(self, userInput)
            if userInput and f._snap then
                self:SetText(f._snap)
                self:HighlightText()
            end
        end)
        scroll:SetScrollChild(edit)
        f.edit = edit
        f:SetScript("OnHide", function() edit:ClearFocus() end)
        macroCopyWin = f
    end
    macroCopyWin.title:SetText(ns:L("macroPopupTitle"))
    macroCopyWin.prompt:SetText(ns:L("macroPopupPrompt"))
    macroCopyWin._snap = text or ""
    macroCopyWin.edit:SetText(macroCopyWin._snap)
    macroCopyWin:Show()
    macroCopyWin:Raise()
    macroCopyWin.edit:SetFocus()
    macroCopyWin.edit:HighlightText()
end

local function syncAndCopyMacro(w)
    if ns.ApplyButton then ns.ApplyButton() end
    local text = (ns.IsDruid() and ns.MacroPreview and ns.MacroPreview()) or ns:L("notDruid")
    if w and w.Notice then
        w:Notice(ns:L(ns.InCombat() and "macroSyncDeferred" or "macroSynced"))
    end
    if ns.IsDruid() and text and text ~= "" then
        openMacroCopyPopup(text)
    end
end

local function liveStatusText()
    local state = ns.CurrentState and ns.CurrentState() or "caster"
    local stateName = ns:L("form_" .. state)
    local key = ns.GetBoundKey and ns.GetBoundKey()
    local keyStr = key and key or ns:L("keyNone")
    local formsN = ns.formCount or 0
    local mountStr
    if ns.mountBlocked then
        mountStr = "|cffE0635C" .. ns:L("kpiMountBlocked") .. "|r"
    elseif ns.mount and ns.mount.name then
        mountStr = "|cff56C896" .. format(ns:L("kpiMountOk"), ns.mount.name) .. "|r"
    else
        mountStr = "|cff8A9BA8" .. ns:L("kpiMountNone") .. "|r"
    end
    local sm = (ns.db and ns.db.shiftMode) or "safe"
    local modeStr = "|cff6BD9FA" .. format(ns:L("kpiShiftMode"), ns:L("short_shift_" .. sm)) .. "|r"
    local wheelN = ns.WheelItems and #ns.WheelItems() or 0
    local wheelStr = (ns.db and ns.db.useWheel)
        and ("|cff56C896" .. format(ns:L("kpiWheelOn"), wheelN) .. "|r")
        or ("|cff8A9BA8" .. ns:L("kpiWheelOff") .. "|r")
    local manaStr = (ns.db and ns.db.showManaBar)
        and ("|cff56C896" .. ns:L("kpiManaOn") .. "|r")
        or ("|cff8A9BA8" .. ns:L("kpiManaOff") .. "|r")
    local barStr = (ns.db and ns.db.showFormBar)
        and ("|cff56C896" .. ns:L("kpiBarOn") .. "|r")
        or ("|cff8A9BA8" .. ns:L("kpiBarOff") .. "|r")
    local rawMacro = (ns.IsDruid() and ns.BuildMacro and ns.BuildMacro()) or ""
    local mLen = #rawMacro
    local macroStr = (mLen > 255)
        and ("|cffF8A51C" .. format(ns:L("kpiMacro"), mLen) .. " (" .. ns:L("kpiMacroSplit") .. ")|r")
        or ("|cff56C896" .. format(ns:L("kpiMacro"), mLen) .. "|r")
    local combatStr = ns.InCombat()
        and ("|cffE0635C" .. ns:L("kpiCombat") .. "|r")
        or ("|cff56C896" .. ns:L("kpiSafe") .. "|r")
    return "|cffF8A51C" .. format(ns:L("kpiState"), stateName) .. "|r  ·  "
        .. format(ns:L("kpiKey"), keyStr) .. "  ·  "
        .. format(ns:L("kpiForms"), formsN) .. "  ·  " .. mountStr .. "\n"
        .. modeStr .. "  ·  " .. wheelStr .. "  ·  " .. manaStr .. "  ·  "
        .. barStr .. "  ·  " .. macroStr .. "  ·  " .. combatStr
end

local function ensureWindow()
    if settingsWin then return settingsWin end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) ~= "table" or type(lib.New) ~= "function" then return nil end

    local function formOptions(list)
        return function()
            local out = {}
            for _, kind in ipairs(list or {}) do
                if ns.Available == nil or ns.Available(kind) or kind == ns.db.combatForm or kind == ns.db.outdoorForm then
                    out[#out + 1] = {
                        value = kind,
                        text = ns.FormLabel and ns.FormLabel(ns:L("form_" .. kind), kind) or ns:L("form_" .. kind),
                    }
                end
            end
            if #out == 0 then
                for _, kind in ipairs(list or {}) do
                    out[#out + 1] = { value = kind, text = ns:L("form_" .. kind) }
                end
            end
            return out
        end
    end

    local shiftModeOptions = function()
        return {
            { value = "safe", text = ns:L("shiftMode_safe") },
            { value = "powershift", text = ns:L("shiftMode_powershift") },
            { value = "toggle", text = ns:L("shiftMode_toggle") },
        }
    end

    local orientOptions = function()
        return {
            { value = "horizontal", text = ns:L("orient_horizontal") },
            { value = "vertical", text = ns:L("orient_vertical") },
        }
    end

    local mountOptions = function()
        local out = { { value = 0, text = ns:L("mountAuto") } }
        for _, m in ipairs(ns.collectedMounts or {}) do
            local label = m.favorite and ("★ " .. m.name) or m.name
            out[#out + 1] = { value = m.id, text = label }
        end
        return out
    end

    local langOptions = function()
        local out = {}
        for i, v in ipairs(ns.LANGUAGE_OPTIONS or {}) do
            out[i] = { value = v[1], text = v[2] }
        end
        return out
    end

    local function toggleRow(key, need, tipKey)
        return {
            kind = "toggle",
            key = key,
            text = function()
                local base = ns:L("opt_" .. key)
                return ns.FormLabel and ns.FormLabel(base, need) or base
            end,
            tip = tipKey and function() return ns:L(tipKey) end or nil,
            enabled = function()
                if not ns.IsDruid() then return false end
                if need and ns.Available and not ns.Available(need) then return false end
                return true
            end,
            get = function() return ns.db[key] and true or false end,
            set = function(v)
                ns.db[key] = v and true or false
                ns.SettingChanged()
            end,
        }
    end

    settingsWin = lib.New({
        name = "BayzUIDruidFormsConfig",
        title = ns.TITLE,
        subtitle = function() return ns:L("settingsSub") end,
        icon = ns.MEDIA_PATH .. "Icon",
        accent = S().accent,
        text = tr,
        place = function() return ns.db and ns.db.cfgPoint end,
        onMove = function(p, rp, x, y)
            if ns.db then ns.db.cfgPoint = { p, rp, x, y } end
        end,
        onHide = function()
            cancelCapture()
        end,
        tabs = {
            {
                key = "forms",
                text = function() return ns:L("tabForms") end,
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("secStatus") end,
                        rows = {
                            { kind = "note", key = "liveStatus", lines = 2, text = liveStatusText },
                        },
                    },
                    {
                        column = 1,
                        text = function() return ns:L("secKey") .. " · " .. ns:L("secCombat") end,
                        rows = {
                            { kind = "note", key = "learnedNote", lines = 1, text = function()
                                if not ns.IsDruid() then return ns:L("notDruid") end
                                local names = {}
                                for _, kind in ipairs(FORM_ORDER) do
                                    if ns.forms and ns.forms[kind] then names[#names + 1] = ns.forms[kind].name end
                                end
                                return #names > 0 and (ns:L("learned") .. " " .. table.concat(names, ", ")) or ns:L("noForms")
                            end },
                            { kind = "action", key = "setKey", tone = "green",
                                enabled = function() return ns.IsDruid() end,
                                text = function()
                                    local key = ns.GetBoundKey and ns.GetBoundKey()
                                    return key and format(ns:L("keyIs"), key) or ns:L("keyNone")
                                end,
                                run = function() startCapture() end },
                            { kind = "action", key = "clearKey", tone = "steel",
                                enabled = function() return ns.IsDruid() and ns.GetBoundKey and ns.GetBoundKey() ~= nil end,
                                text = function() return ns:L("keyClear") end,
                                run = function(w)
                                    ns.SetKey(nil)
                                    if w and w.Notice then
                                        w:Notice(ns:L(ns.InCombat() and "clearKeyDeferred" or "clearKeyDone"))
                                    end
                                end },
                            { kind = "choice", key = "combatForm",
                                enabled = function() return ns.IsDruid() end,
                                text = function() return ns:L("secCombat") end,
                                options = formOptions(ns.COMBAT_CHOICES or { "bear", "cat", "caster", "moonkin" }),
                                get = function() return ns.CombatKind and ns.CombatKind() or ns.db.combatForm end,
                                set = function(v) ns.db.combatForm = v; ns.SettingChanged() end },
                            { kind = "choice", key = "shiftMode",
                                enabled = function() return ns.IsDruid() end,
                                text = function() return ns:L("shiftMode") end,
                                tip = function() return ns:L("tip_shiftMode") end,
                                options = shiftModeOptions,
                                get = function() return ns.db.shiftMode or "safe" end,
                                set = function(v) ns.db.shiftMode = v; ns.SettingChanged() end },
                            toggleRow("combatReshift"),
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("secPlace") .. " · " .. ns:L("secMods") end,
                        rows = {
                            toggleRow("useAquatic", "aquatic"),
                            { kind = "choice", key = "outdoorForm",
                                enabled = function() return ns.IsDruid() end,
                                text = function() return ns:L("outdoorPrefix") end,
                                options = formOptions(ns.OUTDOOR_CHOICES or { "travel", "mount", "cat" }),
                                get = function() return ns.db.outdoorForm end,
                                set = function(v) ns.db.outdoorForm = v; ns.SettingChanged() end },
                            { kind = "choice", key = "preferredMount", list = true,
                                enabled = function() return ns.IsDruid() and #(ns.collectedMounts or {}) > 0 end,
                                text = function() return ns:L("preferredMount") end,
                                options = mountOptions,
                                get = function() return ns.db.preferredMount or 0 end,
                                set = function(v)
                                    ns.db.preferredMount = tonumber(v) or 0
                                    if ns.InvalidateMountCache then ns.InvalidateMountCache() end
                                    ns.Refresh(true)
                                end },
                            toggleRow("indoorCat"),
                            toggleRow("combatPrep"),
                            toggleRow("catProwl", "prowl"),
                            toggleRow("useModifiers"),
                            { kind = "choice", key = "shiftForm", list = true,
                                enabled = function() return ns.IsDruid() and ns.db.useModifiers and true or false end,
                                text = function() return ns:L("modShift") end,
                                options = formOptions(ns.MOD_CHOICES or { "bear", "cat", "travel", "aquatic", "moonkin", "mount" }),
                                get = function() return ns.db.shiftForm end,
                                set = function(v) ns.db.shiftForm = v; ns.SettingChanged() end },
                            { kind = "choice", key = "ctrlForm", list = true,
                                enabled = function() return ns.IsDruid() and ns.db.useModifiers and true or false end,
                                text = function() return ns:L("modCtrl") end,
                                options = formOptions(ns.MOD_CHOICES or { "bear", "cat", "travel", "aquatic", "moonkin", "mount" }),
                                get = function() return ns.db.ctrlForm end,
                                set = function(v) ns.db.ctrlForm = v; ns.SettingChanged() end },
                        },
                    },
                },
            },
            {
                key = "wheel",
                text = function() return ns:L("tabWheelOnly") end,
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("secWheelTuning") end,
                        rows = {
                            toggleRow("useWheel", nil, "tip_useWheel"),
                            { kind = "number", key = "wheelRadius",
                                text = function() return ns:L("wheelRadius") end,
                                enabled = function() return ns.IsDruid() and ns.db.useWheel and true or false end,
                                min = 64, max = 160, step = 8, bigStep = 16,
                                get = function() return ns.db.wheelRadius or 96 end,
                                set = function(v)
                                    ns.db.wheelRadius = v
                                    ns.ApplyButton()
                                end },
                            { kind = "number", key = "wheelDeadzone",
                                text = function() return ns:L("wheelDeadzone") end,
                                enabled = function() return ns.IsDruid() and ns.db.useWheel and true or false end,
                                min = 16, max = 64, step = 4, bigStep = 8,
                                get = function() return ns.db.wheelDeadzone or 36 end,
                                set = function(v)
                                    ns.db.wheelDeadzone = v
                                    ns.ApplyButton()
                                end },
                            { kind = "number", key = "wheelHoldDelay",
                                text = function() return ns:L("wheelHoldDelay") end,
                                enabled = function() return ns.IsDruid() and ns.db.useWheel and true or false end,
                                min = 100, max = 500, step = 25, bigStep = 50,
                                get = function() return ns.db.wheelHoldDelay or 200 end,
                                set = function(v)
                                    ns.db.wheelHoldDelay = v
                                end },
                            { kind = "number", key = "wheelOpacity",
                                text = function() return ns:L("wheelOpacity") end,
                                enabled = function() return ns.IsDruid() and ns.db.useWheel and true or false end,
                                min = 50, max = 100, step = 5, bigStep = 10,
                                get = function() return ns.db.wheelOpacity or 90 end,
                                set = function(v)
                                    ns.db.wheelOpacity = v
                                    ns.ApplyButton()
                                end },
                            { kind = "toggle", key = "wheelShowMana",
                                text = function() return ns:L("opt_wheelShowMana") end,
                                tip = function() return ns:L("tip_wheelShowMana") end,
                                enabled = function() return ns.IsDruid() and ns.db.useWheel and true or false end,
                                get = function() return ns.db.wheelShowMana ~= false end,
                                set = function(v)
                                    ns.db.wheelShowMana = v and true or false
                                    ns.ApplyButton()
                                end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("secWheelPreview") end,
                        rows = {
                            { kind = "action", key = "previewWheel", tone = "green",
                                enabled = function() return ns.IsDruid() and ns.ToggleWheelPreview ~= nil end,
                                text = function()
                                    local open = ns.IsWheelPreviewOpen and ns.IsWheelPreviewOpen()
                                    return ns:L(open and "btnHideWheelPreview" or "btnPreviewWheel")
                                end,
                                tip = function() return ns:L("tipPreviewWheel") end,
                                run = function()
                                    if ns.ToggleWheelPreview then ns.ToggleWheelPreview() end
                                end },
                            { kind = "note", key = "wheelPreviewNote", lines = 2,
                                text = function() return ns:L("wheelPreviewHint") end },
                            { kind = "note", key = "wheelLegendNote", lines = 2,
                                text = function() return ns:L("wheelLegend") end },
                        },
                    },
                },
            },
            {
                key = "hud",
                text = function() return ns:L("tabHud") end,
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("secButton") end,
                        rows = {
                            { kind = "toggle", key = "showButton",
                                text = function() return ns:L("opt_showButton") end,
                                tip = function() return ns:L("moveHint") end,
                                get = function() return ns.db.showButton and true or false end,
                                set = function(v)
                                    ns.db.showButton = v and true or false
                                    ns.ApplyButton()
                                    ns.RefreshOptions()
                                end },
                            { kind = "toggle", key = "showTickBar",
                                text = function() return ns:L("opt_showTickBar") end,
                                tip = function() return ns:L("tip_showTickBar") end,
                                enabled = function() return ns.IsDruid() and ns.db.showButton and true or false end,
                                get = function() return ns.db.showTickBar and true or false end,
                                set = function(v)
                                    ns.db.showTickBar = v and true or false
                                    if ns.UpdateTickBarLayout then ns.UpdateTickBarLayout() end
                                    ns.RefreshOptions()
                                end },
                            { kind = "number", key = "buttonSize",
                                text = function() return ns:L("buttonSize") end,
                                enabled = function() return ns.db.showButton and true or false end,
                                min = 24, max = 64, step = 4, bigStep = 8,
                                get = function() return ns.db.buttonSize or 40 end,
                                set = function(v)
                                    ns.db.buttonSize = v
                                    ns.ApplyButton()
                                end },
                            { kind = "number", key = "buttonAlpha",
                                text = function() return ns:L("buttonAlpha") end,
                                enabled = function() return ns.db.showButton and true or false end,
                                min = 30, max = 100, step = 5, bigStep = 10,
                                get = function() return ns.db.buttonAlpha or 100 end,
                                set = function(v)
                                    ns.db.buttonAlpha = v
                                    ns.ApplyButton()
                                end },
                            { kind = "toggle", key = "lockButton",
                                text = function() return ns:L("opt_lockButton") end,
                                enabled = function() return ns.db.showButton and true or false end,
                                get = function() return ns.db.lockButton and true or false end,
                                set = function(v)
                                    ns.db.lockButton = v and true or false
                                    ns.RefreshOptions()
                                end },
                            { kind = "action", key = "resetPos", tone = "steel",
                                text = function() return ns:L("resetAllPos") end,
                                run = function(w)
                                    ns.db.buttonPos = nil
                                    ns.db.formBarPos = nil
                                    ns.db.manaBarPos = nil
                                    ns.db.cfgPoint = nil
                                    if ns.db.firstLayout then ns.FirstLayout(ns.db) end
                                    ns.ApplyButton()
                                    if ns.ResetFormBarPos then ns.ResetFormBarPos() end
                                    if ns.ResetManaBarPos then ns.ResetManaBarPos() end
                                    if w then
                                        w:ResetPlace()
                                        if w.Notice then w:Notice(ns:L(ns.InCombat() and "resetPosDeferred" or "resetPosDone")) end
                                    end
                                end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("secFormBar") end,
                        rows = {
                            { kind = "toggle", key = "showFormBar",
                                enabled = function() return ns.IsDruid() end,
                                text = function() return ns:L("opt_showFormBar") end,
                                tip = function() return ns:L("tip_showFormBar") end,
                                get = function() return ns.db.showFormBar and true or false end,
                                set = function(v)
                                    ns.db.showFormBar = v and true or false
                                    if ns.RefreshFormBar then ns.RefreshFormBar() end
                                    ns.RefreshOptions()
                                end },
                            { kind = "choice", key = "formBarOrientation",
                                enabled = function() return ns.IsDruid() and ns.db.showFormBar and true or false end,
                                text = function() return ns:L("formBarOrientation") end,
                                options = orientOptions,
                                get = function() return ns.db.formBarOrientation or "horizontal" end,
                                set = function(v)
                                    ns.db.formBarOrientation = v
                                    if ns.RefreshFormBar then ns.RefreshFormBar() end
                                end },
                            { kind = "number", key = "formBarSize",
                                enabled = function() return ns.IsDruid() and ns.db.showFormBar and true or false end,
                                text = function() return ns:L("formBarSize") end,
                                min = 24, max = 56, step = 2, bigStep = 6,
                                get = function() return ns.db.formBarSize or 36 end,
                                set = function(v)
                                    ns.db.formBarSize = v
                                    if ns.RefreshFormBar then ns.RefreshFormBar() end
                                end },
                            { kind = "number", key = "formBarAlpha",
                                enabled = function() return ns.IsDruid() and ns.db.showFormBar and true or false end,
                                text = function() return ns:L("formBarAlpha") end,
                                min = 30, max = 100, step = 5, bigStep = 10,
                                get = function() return ns.db.formBarAlpha or 100 end,
                                set = function(v)
                                    ns.db.formBarAlpha = v
                                    if ns.RefreshFormBar then ns.RefreshFormBar() end
                                end },
                            { kind = "toggle", key = "formBarShowCancel",
                                enabled = function() return ns.IsDruid() and ns.db.showFormBar and true or false end,
                                text = function() return ns:L("opt_formBarShowCancel") end,
                                get = function() return ns.db.formBarShowCancel ~= false end,
                                set = function(v)
                                    ns.db.formBarShowCancel = v and true or false
                                    if ns.RefreshFormBar then ns.RefreshFormBar() end
                                end },
                            { kind = "toggle", key = "formBarShowMount",
                                enabled = function() return ns.IsDruid() and ns.db.showFormBar and true or false end,
                                text = function() return ns:L("opt_formBarShowMount") end,
                                get = function() return ns.db.formBarShowMount and true or false end,
                                set = function(v)
                                    ns.db.formBarShowMount = v and true or false
                                    if ns.RefreshFormBar then ns.RefreshFormBar() end
                                end },
                            { kind = "toggle", key = "formBarShowLabels",
                                enabled = function() return ns.IsDruid() and ns.db.showFormBar and true or false end,
                                text = function() return ns:L("opt_formBarShowLabels") end,
                                get = function() return ns.db.formBarShowLabels ~= false end,
                                set = function(v)
                                    ns.db.formBarShowLabels = v and true or false
                                    if ns.RefreshFormBar then ns.RefreshFormBar() end
                                end },
                            { kind = "toggle", key = "formBarLock",
                                enabled = function() return ns.IsDruid() and ns.db.showFormBar and true or false end,
                                text = function() return ns:L("opt_formBarLock") end,
                                get = function() return ns.db.formBarLock and true or false end,
                                set = function(v)
                                    ns.db.formBarLock = v and true or false
                                end },
                        },
                    },
                },
            },
            {
                key = "mana",
                text = function() return ns:L("tabManaMacro") end,
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("secManaBar") end,
                        rows = {
                            { kind = "toggle", key = "showManaBar",
                                enabled = function() return ns.IsDruid() end,
                                text = function() return ns:L("opt_showManaBar") end,
                                tip = function() return ns:L("tip_showManaBar") end,
                                get = function() return ns.db.showManaBar ~= false end,
                                set = function(v)
                                    ns.db.showManaBar = v and true or false
                                    if ns.RefreshManaBar then ns.RefreshManaBar() end
                                    ns.RefreshOptions()
                                end },
                            { kind = "toggle", key = "manaBarOnlyShifted",
                                enabled = function() return ns.IsDruid() and ns.db.showManaBar ~= false end,
                                text = function() return ns:L("opt_manaBarOnlyShifted") end,
                                get = function() return ns.db.manaBarOnlyShifted ~= false end,
                                set = function(v)
                                    ns.db.manaBarOnlyShifted = v and true or false
                                    if ns.RefreshManaBar then ns.RefreshManaBar() end
                                end },
                            { kind = "toggle", key = "manaBarHideFull",
                                enabled = function() return ns.IsDruid() and ns.db.showManaBar ~= false end,
                                text = function() return ns:L("opt_manaBarHideFull") end,
                                get = function() return ns.db.manaBarHideFull and true or false end,
                                set = function(v)
                                    ns.db.manaBarHideFull = v and true or false
                                    if ns.RefreshManaBar then ns.RefreshManaBar() end
                                end },
                            { kind = "toggle", key = "manaBarShowShifts",
                                enabled = function() return ns.IsDruid() and ns.db.showManaBar ~= false end,
                                text = function() return ns:L("opt_manaBarShowShifts") end,
                                get = function() return ns.db.manaBarShowShifts ~= false end,
                                set = function(v)
                                    ns.db.manaBarShowShifts = v and true or false
                                    if ns.RefreshManaBar then ns.RefreshManaBar() end
                                end },
                            { kind = "number", key = "manaBarWidth",
                                enabled = function() return ns.IsDruid() and ns.db.showManaBar ~= false end,
                                text = function() return ns:L("manaBarWidth") end,
                                min = 120, max = 300, step = 10, bigStep = 20,
                                get = function() return ns.db.manaBarWidth or 180 end,
                                set = function(v)
                                    ns.db.manaBarWidth = v
                                    if ns.RefreshManaBar then ns.RefreshManaBar() end
                                end },
                            { kind = "number", key = "manaBarHeight",
                                enabled = function() return ns.IsDruid() and ns.db.showManaBar ~= false end,
                                text = function() return ns:L("manaBarHeight") end,
                                min = 14, max = 28, step = 2, bigStep = 4,
                                get = function() return ns.db.manaBarHeight or 18 end,
                                set = function(v)
                                    ns.db.manaBarHeight = v
                                    if ns.RefreshManaBar then ns.RefreshManaBar() end
                                end },
                            { kind = "number", key = "manaBarAlpha",
                                enabled = function() return ns.IsDruid() and ns.db.showManaBar ~= false end,
                                text = function() return ns:L("manaBarAlpha") end,
                                min = 30, max = 100, step = 5, bigStep = 10,
                                get = function() return ns.db.manaBarAlpha or 95 end,
                                set = function(v)
                                    ns.db.manaBarAlpha = v
                                    if ns.RefreshManaBar then ns.RefreshManaBar() end
                                end },
                            { kind = "toggle", key = "manaBarLock",
                                enabled = function() return ns.IsDruid() and ns.db.showManaBar ~= false end,
                                text = function() return ns:L("opt_manaBarLock") end,
                                get = function() return ns.db.manaBarLock and true or false end,
                                set = function(v)
                                    ns.db.manaBarLock = v and true or false
                                    if ns.RefreshManaBar then ns.RefreshManaBar() end
                                end },
                            { kind = "action", key = "resetManaPos", tone = "steel",
                                enabled = function() return ns.IsDruid() end,
                                text = function() return ns:L("resetManaPos") end,
                                run = function(w)
                                    if ns.ResetManaBarPos then ns.ResetManaBarPos() end
                                    if w and w.Notice then w:Notice(ns:L("resetManaPosDone")) end
                                end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("secMacroLang") end,
                        rows = {
                            { kind = "choice", key = "language", list = true,
                                text = function() return ns:L("language") end,
                                options = langOptions,
                                get = function() return ns.db.language end,
                                set = function(code)
                                    ns.db.language = code
                                    _G["BINDING_NAME_" .. ns.BindingName()] = ns:L("bindingName")
                                    if ns.ApplyButton then ns.ApplyButton() end
                                    if ns.RefreshFormBar then ns.RefreshFormBar() end
                                    if ns.RefreshManaBar then ns.RefreshManaBar() end
                                    ns.RefreshOptions()
                                end },
                            { kind = "action", key = "copyMacroBtn", tone = "green",
                                enabled = function() return ns.IsDruid() end,
                                text = function() return ns:L("btnCopyMacro") end,
                                tip = function() return ns:L("tipCopyMacro") end,
                                run = function(w) syncAndCopyMacro(w) end },
                            { kind = "note", key = "macroPreview", lines = 4,
                                text = function()
                                    return (ns.IsDruid() and ns.MacroPreview and ns.MacroPreview()) or ns:L("notDruid")
                                end },
                            { kind = "donate", key = "donate", run = function() ns.ShowDonatePopup() end },
                        },
                    },
                },
            },
        },
    })
    return settingsWin
end

function ns.RefreshOptions()
    if settingsWin then settingsWin:Refresh() end
    if canvasHandle and canvasHandle.Refresh then canvasHandle.Refresh() end
end

function ns:OpenOptions()
    if not self.db then return end
    local w = ensureWindow()
    if w then w:Open("forms") end
end

function ns.StartKeyCapture()
    local w = ensureWindow()
    if w then
        w:Open("forms")
        startCapture()
    end
end

function ns:ToggleOptions()
    if not self.db then return end
    local w = ensureWindow()
    if w then w:Toggle() end
end

function ns:RegisterBlizzardOptions()
    if canvasHandle then return end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.RegisterCanvas) == "function" then
        canvasHandle = lib.RegisterCanvas({
            name = ns.TITLE,
            frameName = "BayzUIDruidFormsOptionsPanel",
            icon = ns.MEDIA_PATH .. "Icon",
            accent = S().accent,
            command = "/bzdf",
            text = tr,
            desc = function() return ns:L("panelDesc") end,
            openText = function() return ns:L("panelOpen") end,
            onOpen = function() ns:ToggleOptions() end,
            hint = function() return ns:L("panelHint") end,
        })
    end
end

SLASH_BAYZUIDRUIDFORMS1 = "/bzdf"
SLASH_BAYZUIDRUIDFORMS2 = "/드루이드"
SLASH_BAYZUIDRUIDFORMS3 = "/bayzuidruidforms"
SlashCmdList.BAYZUIDRUIDFORMS = function(msg)
    if not ns.db then return end
    local cmd = type(msg) == "string" and msg:lower():match("^%s*(.-)%s*$") or ""
    if cmd == "donate" or cmd == "후원" then
        ns.ShowDonatePopup()
    else
        ns:ToggleOptions()
    end
end
