local _, ns = ...
local type, ipairs, tonumber, pcall = type, ipairs, tonumber, pcall
local floor, max, min = math.floor, math.max, math.min
local format = string.format

local formBar, visualEvents
local buttons = {}
local FORM_BAR_ORDER = { "bear", "cat", "travel", "aquatic", "moonkin" }
local MAX_BUTTONS = 7
local PAD = 4
local GAP = 4

local function getDirectBinding(kind)
    if type(GetBindingKey) ~= "function" then return "" end
    local key = GetBindingKey("CLICK BayzUIDruidForms_" .. kind .. ":LeftButton")
    if not key or key == "" then return "" end
    return ns.ShortKey and ns.ShortKey(key) or key
end

local function collectKinds()
    local db = ns.db or {}
    local list = {}
    for _, kind in ipairs(FORM_BAR_ORDER) do
        if ns.Available and ns.Available(kind) then
            list[#list + 1] = kind
        end
    end
    if db.formBarShowMount and ns.Available and ns.Available("mount") then
        list[#list + 1] = "mount"
    end
    if db.formBarShowCancel and #list > 0 then
        list[#list + 1] = "caster"
    end
    return list
end

local function spellIDFor(kind)
    if kind and ns.forms and ns.forms[kind] then return ns.forms[kind].spellID end
    return nil
end

local function updateButtonVisual(btn, state, alpha)
    if not btn or not btn.kind then return end
    local kind = btn.kind
    local isActive = (kind == state)
    local hasMana = ns.HasManaForForm and ns.HasManaForForm(kind)
    local oom = (hasMana == false)

    if oom then
        btn.icon:SetVertexColor(0.42, 0.62, 1.00, 1)
    else
        btn.icon:SetVertexColor(1, 1, 1, 1)
    end
    btn.icon:SetAlpha(alpha)

    if isActive then
        btn:SetBackdropBorderColor(0.337, 0.784, 0.588, max(0.90, alpha))
        if btn.activeStrip then
            btn.activeStrip:SetColorTexture(0.337, 0.784, 0.588, 0.96)
            btn.activeStrip:Show()
        end
    elseif oom then
        btn:SetBackdropBorderColor(0.280, 0.520, 0.900, max(0.85, alpha))
        if btn.activeStrip then btn.activeStrip:Hide() end
    else
        local bd = ns.Style.border
        btn:SetBackdropBorderColor(bd[1], bd[2], bd[3], (bd[4] or 1) * alpha)
        if btn.activeStrip then btn.activeStrip:Hide() end
    end

    if btn.cooldown and ns.ApplySpellCooldown then
        ns.ApplySpellCooldown(btn.cooldown, spellIDFor(kind))
    end
end

local function updateAllVisuals()
    if not formBar or not (ns.db and ns.db.showFormBar) then return end
    local state = ns.CurrentState and ns.CurrentState() or "caster"
    local alpha = max(0.30, min(1.00, (tonumber(ns.db.formBarAlpha) or 100) / 100))
    for i = 1, #buttons do
        local btn = buttons[i]
        if btn and btn.kind and btn.activeSlot then
            updateButtonVisual(btn, state, alpha)
        end
    end
end
ns.RefreshFormBarVisuals = updateAllVisuals

local function beginBarDrag()
    if not formBar or ns.InCombat() then return end
    if ns.db and ns.db.formBarLock then return end
    if not (IsControlKeyDown and IsControlKeyDown()) then return end
    formBar.moving = true
    formBar:StartMoving()
end

local function finishBarDrag(sourceBtn)
    if not formBar or not formBar.moving then return end
    formBar.moving = false
    if not ns.InCombat() then
        formBar:StopMovingOrSizing()
        local point, _, relPoint, x, y = formBar:GetPoint(1)
        if point and relPoint and type(x) == "number" and type(y) == "number" then
            local pos = { point, relPoint, floor(x + 0.5), floor(y + 0.5) }
            if ns.IsValidPos and ns.IsValidPos(pos) then
                ns.db.formBarPos = pos
            end
        end
    else
        ns.RunAfterCombat("dragStop_formBar", function()
            if formBar then
                pcall(formBar.StopMovingOrSizing, formBar)
                if ns.RefreshFormBar then ns.RefreshFormBar() end
            end
        end)
    end
    if sourceBtn then
        sourceBtn.justMoved = true
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(0.2, function() sourceBtn.justMoved = false end)
        else
            sourceBtn.justMoved = false
        end
    end
end

local function createFormButton(index)
    local btn = CreateFrame("Button", "BayzUIDruidFormsFormBarBtn" .. index, formBar, "SecureActionButtonTemplate,BackdropTemplate")
    btn:SetSize(36, 36)
    btn:RegisterForClicks("LeftButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetAttribute("type", "macro")
    ns.UIKit:ApplyBackdrop(btn, 1, 0)
    btn:SetBackdropColor(0.095, 0.130, 0.168, 0.94)
    btn:SetBackdropBorderColor(ns.Style.border[1], ns.Style.border[2], ns.Style.border[3], 1)

    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetPoint("TOPLEFT", 2, -2)
    btn.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local okCd, cd = pcall(CreateFrame, "Cooldown", nil, btn, "CooldownFrameTemplate")
    if okCd and cd then
        cd:SetAllPoints(btn.icon)
        if cd.SetDrawEdge then pcall(cd.SetDrawEdge, cd, false) end
        if cd.SetDrawBling then pcall(cd.SetDrawBling, cd, false) end
        btn.cooldown = cd
    end

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(btn.icon)
    hl:SetColorTexture(1, 1, 1, 0.16)

    btn.activeStrip = btn:CreateTexture(nil, "OVERLAY")
    btn.activeStrip:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    btn.activeStrip:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -1, -1)
    btn.activeStrip:SetHeight(2)
    btn.activeStrip:SetColorTexture(0.337, 0.784, 0.588, 0.96)
    btn.activeStrip:Hide()

    btn.hotkey = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
    btn.hotkey:SetPoint("TOPRIGHT", -2, -2)
    if ns.ApplyOutline then ns.ApplyOutline(btn.hotkey) end

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("BOTTOM", btn, "BOTTOM", 0, 2)
    btn.label:SetJustifyH("CENTER")
    btn.label:SetTextColor(0.95, 0.97, 0.99, 1)
    if ns.ApplyOutline then ns.ApplyOutline(btn.label) end

    btn:SetScript("OnDragStart", function() beginBarDrag() end)
    btn:SetScript("OnDragStop", function(self) finishBarDrag(self) end)
    btn:SetScript("PreClick", function(self)
        if self.justMoved and not ns.InCombat() then
            self:SetAttribute("type", nil)
        end
    end)
    btn:SetScript("PostClick", function(self)
        if self.justMoved and not ns.InCombat() then
            self:SetAttribute("type", "macro")
        end
    end)
    btn:SetScript("OnEnter", function(self)
        if not self.kind then return end
        local kind = self.kind
        local form = ns.forms and ns.forms[kind]
        local title = (form and form.name) or ns:L("form_" .. kind)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title, ns.Style.accent[1], ns.Style.accent[2], ns.Style.accent[3])
        local state = ns.CurrentState and ns.CurrentState() or "caster"
        if state == kind then
            GameTooltip:AddLine(ns:L("formBarTipActive"), 0.34, 0.82, 0.60, true)
        end
        if kind ~= "caster" and kind ~= "mount" then
            local hasMana, cost = true, nil
            if ns.HasManaForForm then hasMana, cost = ns.HasManaForForm(kind) end
            if type(cost) == "number" and cost > 0 then
                if hasMana == false then
                    GameTooltip:AddLine(format(ns:L("formBarTipNoMana"), cost), 0.50, 0.74, 1.00, true)
                else
                    GameTooltip:AddLine(format(ns:L("formBarTipCost"), cost), 0.62, 0.84, 1.00, true)
                end
            end
            local sm = (ns.db and ns.db.shiftMode) or "safe"
            GameTooltip:AddLine(format(ns:L("tipShiftMode"), ns:L("shiftMode_" .. sm)), 0.78, 0.84, 0.90, true)
        end
        GameTooltip:AddLine(ns:L("formBarTipDrag"), 0.66, 0.73, 0.78, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    btn:Hide()
    buttons[index] = btn
    return btn
end

local function ensureFormBar()
    if formBar then return formBar end
    local f = CreateFrame("Frame", "BayzUIDruidFormsFormBar", UIParent, "BackdropTemplate")
    f:SetSize(44, 44)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(false)
    ns.UIKit:ApplyBackdrop(f, 1, 0)
    f:SetBackdropColor(0.055, 0.078, 0.108, 0.90)
    f:SetBackdropBorderColor(ns.Style.border[1], ns.Style.border[2], ns.Style.border[3], 0.92)

    local accent = f:CreateTexture(nil, "ARTWORK")
    accent:SetColorTexture(ns.Style.accent[1], ns.Style.accent[2], ns.Style.accent[3], 0.90)
    f.accent = accent

    for i = 1, MAX_BUTTONS do
        createFormButton(i)
    end
    f:Hide()
    formBar = f
    return f
end

local function rebuildFormBar()
    if not ns.IsDruid() or not ns.db then return end
    if ns.InCombat() then
        ns.RunAfterCombat("formbar", rebuildFormBar)
        return
    end
    local db = ns.db
    if not db.showFormBar then
        if formBar then
            formBar:Hide()
            for i = 1, #buttons do
                buttons[i].activeSlot = false
                buttons[i]:Hide()
            end
        end
        return
    end

    ensureFormBar()
    local kinds = collectKinds()
    local count = #kinds
    if count == 0 then
        formBar:Hide()
        for i = 1, #buttons do
            buttons[i].activeSlot = false
            buttons[i]:Hide()
        end
        return
    end

    local sz = max(24, min(56, tonumber(db.formBarSize) or 36))
    local alpha = max(0.30, min(1.00, (tonumber(db.formBarAlpha) or 100) / 100))
    local vertical = (db.formBarOrientation == "vertical")
    local showLabels = db.formBarShowLabels ~= false
    local textAlpha = max(0.80, alpha)

    local barW, barH
    if vertical then
        barW = sz + PAD * 2
        barH = count * sz + (count - 1) * GAP + PAD * 2
        formBar.accent:ClearAllPoints()
        formBar.accent:SetPoint("TOPLEFT", formBar, "TOPLEFT", 1, -1)
        formBar.accent:SetPoint("BOTTOMLEFT", formBar, "BOTTOMLEFT", 1, 1)
        formBar.accent:SetWidth(2)
    else
        barW = count * sz + (count - 1) * GAP + PAD * 2
        barH = sz + PAD * 2
        formBar.accent:ClearAllPoints()
        formBar.accent:SetPoint("TOPLEFT", formBar, "TOPLEFT", 1, -1)
        formBar.accent:SetPoint("TOPRIGHT", formBar, "TOPRIGHT", -1, -1)
        formBar.accent:SetHeight(2)
    end

    formBar:SetSize(barW, barH)
    formBar:ClearAllPoints()
    if ns.IsValidPos and ns.IsValidPos(db.formBarPos) then
        local p = db.formBarPos
        formBar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        formBar:SetPoint("CENTER", UIParent, "CENTER", 0, -280)
    end
    formBar:SetBackdropColor(0.055, 0.078, 0.108, 0.90 * alpha)
    formBar:SetBackdropBorderColor(ns.Style.border[1], ns.Style.border[2], ns.Style.border[3], 0.92 * alpha)
    formBar.accent:SetAlpha(max(0.75, alpha))

    local state = ns.CurrentState and ns.CurrentState() or "caster"
    for i = 1, MAX_BUTTONS do
        local btn = buttons[i]
        local kind = kinds[i]
        if kind then
            btn.kind = kind
            btn.activeSlot = true
            btn:SetSize(sz, sz)
            btn:ClearAllPoints()
            if vertical then
                btn:SetPoint("TOPLEFT", formBar, "TOPLEFT", PAD, -(PAD + (i - 1) * (sz + GAP)))
            else
                btn:SetPoint("TOPLEFT", formBar, "TOPLEFT", PAD + (i - 1) * (sz + GAP), -PAD)
            end
            local macro = ns.BuildDirectFormMacro and ns.BuildDirectFormMacro(kind) or ""
            btn:SetAttribute("type", "macro")
            btn:SetAttribute("macrotext", macro)
            btn.icon:SetTexture(ns.IconOf and ns.IconOf(kind) or "Interface\\Icons\\INV_Misc_QuestionMark")
            btn:SetBackdropColor(0.095, 0.130, 0.168, 0.94 * alpha)

            if showLabels then
                local shortText = ns:L("short_" .. kind)
                if ns.FitText then
                    ns.FitText(btn.label, shortText, max(16, sz - 4), sz >= 36 and 10 or 8.5, 7.5)
                else
                    btn.label:SetText(shortText)
                end
                btn.label:SetAlpha(textAlpha)
                btn.label:Show()
            else
                btn.label:Hide()
            end

            local bindStr = getDirectBinding(kind)
            btn.hotkey:SetText(bindStr)
            btn.hotkey:SetAlpha(textAlpha)
            btn.hotkey:SetShown(bindStr ~= "")

            updateButtonVisual(btn, state, alpha)
            btn:Show()
        else
            btn.kind = nil
            btn.activeSlot = false
            btn:SetAttribute("macrotext", "")
            btn:Hide()
        end
    end
    formBar:Show()
end

function ns.RefreshFormBar()
    rebuildFormBar()
end

function ns.ResetFormBarPos()
    if ns.db then ns.db.formBarPos = nil end
    rebuildFormBar()
end

function ns.GetFormBarCount()
    local n = 0
    for i = 1, #buttons do
        if buttons[i] and buttons[i].activeSlot then n = n + 1 end
    end
    return n
end

function ns.InitFormBar()
    if not ns.IsDruid() then return end
    if not visualEvents then
        local ev = CreateFrame("Frame")
        for _, name in ipairs({
            "UPDATE_SHAPESHIFT_FORM", "SPELL_UPDATE_COOLDOWN",
            "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_REGEN_DISABLED",
        }) do
            pcall(ev.RegisterEvent, ev, name)
        end
        for _, name in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT" }) do
            if type(ev.RegisterUnitEvent) == "function" then
                pcall(ev.RegisterUnitEvent, ev, name, "player")
            else
                pcall(ev.RegisterEvent, ev, name)
            end
        end
        ev:SetScript("OnEvent", function(_, event, unit, powerToken)
            if event == "PLAYER_REGEN_DISABLED" then
                if formBar and formBar.moving then
                    formBar.moving = false
                    ns.RunAfterCombat("dragStop_formBar", function()
                        if formBar then
                            pcall(formBar.StopMovingOrSizing, formBar)
                            rebuildFormBar()
                        end
                    end)
                end
                return
            end
            if not (ns.db and ns.db.showFormBar) then return end
            if event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" then
                if ns.IsSecret(unit) or unit ~= "player" then return end
                if powerToken ~= nil and not ns.IsSecret(powerToken) and powerToken ~= "MANA" then return end
            end
            updateAllVisuals()
        end)
        visualEvents = ev
    end
    if ns.db and ns.db.showFormBar then
        rebuildFormBar()
    end
end
