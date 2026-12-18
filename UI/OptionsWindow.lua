local _, ns = ...
local ipairs, pcall, rawget, tostring, type = ipairs, pcall, rawget, tostring, type
local format = string.format

local settingsWin, canvasHandle, capture
local FORM_ORDER = { "bear", "aquatic", "cat", "travel", "moonkin" }
local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }

local function rgba(c) return c[1], c[2], c[3], c[4] or 1 end
local function S() return ns.Style end

local function tr(ko, en)
    local active = ns.GetActiveLang and ns:GetActiveLang() or "koKR"
    return active == "koKR" and ko or en
end

local function finishCapture(key)
    if capture then capture:Hide() end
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
        capture:EnableKeyboard(true)
        if capture.SetPropagateKeyboardInput then capture:SetPropagateKeyboardInput(false) end
        local shade = capture:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints()
        shade:SetColorTexture(0, 0, 0, 0.80)
        capture.text = capture:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        capture.text:SetPoint("CENTER")
        capture.text:SetWidth(520)
        capture.text:SetTextColor(rgba(S().accent))
        capture:SetScript("OnKeyDown", function(_, key)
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

    local langOptions = function()
        local out = {}
        for i, v in ipairs(ns.LANGUAGE_OPTIONS or {}) do
            out[i] = { value = v[1], text = v[2] }
        end
        return out
    end

    local function toggleRow(key, need)
        return {
            kind = "toggle",
            key = key,
            text = function()
                local base = ns:L("opt_" .. key)
                return ns.FormLabel and ns.FormLabel(base, need) or base
            end,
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
            if capture then capture:Hide() end
        end,
        tabs = {
            {
                key = "forms",
                text = { "변신·단축키", "Forms & Key" },
                sections = {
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
                            { kind = "action", key = "clearKey",
                                enabled = function() return ns.IsDruid() and ns.GetBoundKey and ns.GetBoundKey() ~= nil end,
                                text = function() return ns:L("keyClear") end,
                                run = function() ns.SetKey(nil) end },
                            { kind = "choice", key = "combatForm",
                                enabled = function() return ns.IsDruid() end,
                                text = function() return ns:L("secCombat") end,
                                options = formOptions(ns.COMBAT_CHOICES or { "bear", "cat", "caster", "moonkin" }),
                                get = function() return ns.CombatKind and ns.CombatKind() or ns.db.combatForm end,
                                set = function(v) ns.db.combatForm = v; ns.SettingChanged() end },
                            toggleRow("combatReshift"),
                            toggleRow("useWheel"),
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
                key = "button",
                text = { "버튼·매크로·지원", "Button, Macro & Support" },
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("secButton") end,
                        rows = {
                            { kind = "choice", key = "language", list = true,
                                text = function() return ns:L("language") end,
                                options = langOptions,
                                get = function() return ns.db.language end,
                                set = function(code)
                                    ns.db.language = code
                                    _G["BINDING_NAME_" .. ns.BindingName()] = ns:L("bindingName")
                                    if ns.ApplyButton then ns.ApplyButton() end
                                    ns.RefreshOptions()
                                end },
                            { kind = "toggle", key = "showButton",
                                text = function() return ns:L("opt_showButton") end,
                                tip = function() return ns:L("moveHint") end,
                                get = function() return ns.db.showButton and true or false end,
                                set = function(v)
                                    ns.db.showButton = v and true or false
                                    ns.ApplyButton()
                                    ns.RefreshOptions()
                                end },
                            { kind = "number", key = "buttonSize",
                                text = function() return ns:L("buttonSize") end,
                                min = 24, max = 64, step = 4, bigStep = 8,
                                get = function() return ns.db.buttonSize or 40 end,
                                set = function(v)
                                    ns.db.buttonSize = v
                                    ns.ApplyButton()
                                end },
                            { kind = "action", key = "resetPos", tone = "steel",
                                text = function() return ns:L("resetPos") end,
                                run = function(w)
                                    ns.db.buttonPos = nil
                                    ns.db.cfgPoint = nil
                                    ns.ApplyButton()
                                    if w then w:ResetPlace() end
                                end },
                            { kind = "donate", key = "donate", run = function() ns.ShowDonatePopup() end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("secMacro") end,
                        rows = {
                            { kind = "note", key = "macroPreview", lines = 5,
                                text = function()
                                    return (ns.IsDruid() and ns.MacroPreview and ns.MacroPreview()) or ns:L("notDruid")
                                end },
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
            hint = { "채팅창에 /bzdf 또는 /드루이드 를 입력해도 열립니다.", "Type /bzdf in chat to open settings." },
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
