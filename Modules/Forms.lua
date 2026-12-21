local _, ns = ...
local type, ipairs, pairs, pcall, tostring = type, ipairs, pairs, pcall, tostring

ns.forms = {}
ns.kindAt = {}
ns.formCount = 0
ns.mount = nil
ns.collectedMounts = {}
ns.prowl = nil
local button, keyButton, header, tickBar
local wheelArea, wheelView, wheelWatcher
local iconOnUpdate
local mountCacheDirty = true
local refreshPending, refreshNeedsMount = false, false

local function applyOutline(fs)
    if not fs then return end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.Text) == "function" then
        pcall(look.Text, fs, "outline")
        return
    end
    if fs.GetFont and fs.SetFont then
        local path, height = fs:GetFont()
        if path and height then pcall(fs.SetFont, fs, path, height, "OUTLINE") end
    end
    if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 1) end
    if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
end
ns.ApplyOutline = applyOutline

local function wheelRadius()
    local v = ns.db and tonumber(ns.db.wheelRadius) or 96
    return math.max(64, math.min(160, v))
end

local function wheelDead()
    local v = ns.db and tonumber(ns.db.wheelDeadzone) or 36
    return math.max(16, math.min(64, v))
end

local function wheelHoldSec()
    local ms = ns.db and tonumber(ns.db.wheelHoldDelay) or 200
    return math.max(0.1, math.min(0.5, ms / 1000))
end

local function wheelBgAlpha()
    local pct = ns.db and tonumber(ns.db.wheelOpacity) or 90
    return math.max(0.50, math.min(1.00, pct / 100))
end

function ns.InvalidateMountCache()
    mountCacheDirty = true
end

local CASTER_ICON = "Interface\\Icons\\ClassIcon_Druid"
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local KINDS = {
    { key = "bear", ids = { [5487] = true, [9634] = true },
      words = { "곰", "bear", "bär", "ours", "oso", "медвед", "熊" } },
    { key = "aquatic", ids = { [1066] = true },
      words = { "수중", "aquatic", "wasser", "aquatique", "acuática", "водн", "水栖", "水棲" } },
    { key = "cat", ids = { [768] = true },
      words = { "표범", "cat", "katze", "félin", "felina", "кош", "猎豹", "獵豹" } },
    { key = "travel", ids = { [783] = true },
      words = { "여행", "치타", "날쌘", "travel", "reise", "voyage", "viaje", "поход", "旅行" } },
    { key = "moonkin", ids = { [24858] = true },
      words = { "달빛야수", "moonkin", "mondkin", "sélénien", "lechúcico", "лунного", "枭兽", "梟獸" } },
}
local PROWL_IDS = { 9913, 6783, 5215 }

local LEARN_AT = { bear = 10, aquatic = 16, cat = 20, travel = 30, moonkin = "talent", prowl = 20 }

ns.OPTION_FORM = { useAquatic = "aquatic", catProwl = "prowl" }

ns.COMBAT_CHOICES = { "bear", "cat", "caster", "moonkin" }
ns.OUTDOOR_CHOICES = { "travel", "mount", "cat" }
ns.MOD_CHOICES = { "bear", "cat", "travel", "aquatic", "moonkin", "mount" }
ns.MODIFIERS = { "shift", "ctrl", "alt" }
ns.SHIFT_MODES = { "safe", "powershift", "toggle" }

local ENERGY_POWER = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3
local MANA_POWER = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
ns.ENERGY_POWER = ENERGY_POWER
ns.MANA_POWER = MANA_POWER

local function safePower(powerType)
    if type(UnitPower) ~= "function" then return nil end
    local ok, val = pcall(UnitPower, "player", powerType)
    if not ok or ns.IsSecret(val) or type(val) ~= "number" then return nil end
    return val
end
ns.SafePower = safePower

local function safePowerMax(powerType)
    if type(UnitPowerMax) ~= "function" then return nil end
    local ok, val = pcall(UnitPowerMax, "player", powerType)
    if not ok or ns.IsSecret(val) or type(val) ~= "number" then return nil end
    return val
end
ns.SafePowerMax = safePowerMax

local function readSpellManaCost(spellID)
    if type(spellID) ~= "number" then return nil end
    local costs
    if C_Spell and type(C_Spell.GetSpellPowerCost) == "function" then
        local ok, res = pcall(C_Spell.GetSpellPowerCost, spellID)
        if ok and type(res) == "table" then costs = res end
    end
    if not costs and type(_G.GetSpellPowerCost) == "function" then
        local ok, res = pcall(_G.GetSpellPowerCost, spellID)
        if ok and type(res) == "table" then costs = res end
    end
    if type(costs) ~= "table" then return nil end
    for i = 1, #costs do
        local entry = costs[i]
        if type(entry) == "table" then
            local pType = entry.type
            local pName = entry.name
            if (not ns.IsSecret(pType) and pType == MANA_POWER)
                or (not ns.IsSecret(pName) and pName == "MANA") then
                local cost = entry.cost
                if ns.IsSecret(cost) or type(cost) ~= "number" then
                    cost = entry.minCost
                end
                if not ns.IsSecret(cost) and type(cost) == "number" and cost > 0 then
                    return cost
                end
            end
        end
    end
    return nil
end

function ns.GetFormManaCost(kind)
    if kind == "caster" or kind == "mount" or kind == nil then return 0 end
    local entry = (kind == "prowl") and ns.prowl or (ns.forms and ns.forms[kind])
    if not entry or type(entry.spellID) ~= "number" then return nil end
    return readSpellManaCost(entry.spellID)
end

function ns.HasManaForForm(kind)
    if kind == "caster" or kind == "mount" or kind == "prowl" or kind == nil then
        return true, 0, nil
    end
    local cost = ns.GetFormManaCost(kind)
    if type(cost) == "number" and cost > 0 then
        local cur = safePower(MANA_POWER)
        if type(cur) == "number" then
            return cur >= cost, cost, cur
        end
    end
    local entry = ns.forms and ns.forms[kind]
    if entry and type(entry.spellID) == "number" then
        if C_Spell and type(C_Spell.IsSpellUsable) == "function" then
            local ok, _, noMana = pcall(C_Spell.IsSpellUsable, entry.spellID)
            if ok and not ns.IsSecret(noMana) and noMana == true then
                return false, cost, nil
            end
        elseif type(_G.IsUsableSpell) == "function" then
            local ok, _, noMana = pcall(_G.IsUsableSpell, entry.spellID)
            if ok and not ns.IsSecret(noMana) and noMana == true then
                return false, cost, nil
            end
        end
    end
    return true, cost, nil
end

local SHIFT_COST_ORDER = { "cat", "bear", "travel", "aquatic", "moonkin" }
function ns.GetPrimaryShiftCost()
    local state = ns.CurrentState and ns.CurrentState() or "caster"
    if state and ns.forms and ns.forms[state] then
        local c = ns.GetFormManaCost(state)
        if type(c) == "number" and c > 0 then return c, state end
    end
    for i = 1, #SHIFT_COST_ORDER do
        local kind = SHIFT_COST_ORDER[i]
        if ns.forms and ns.forms[kind] then
            local c = ns.GetFormManaCost(kind)
            if type(c) == "number" and c > 0 then return c, kind end
        end
    end
    return nil, nil
end

function ns.ApplySpellCooldown(cd, spellID)
    if not cd then return end
    if type(spellID) ~= "number" then
        if cd._bzLastStart ~= 0 or cd._bzLastDur ~= 0 then
            cd._bzLastStart, cd._bzLastDur, cd._bzLastSpell = 0, 0, nil
            if cd.Clear then pcall(cd.Clear, cd) else pcall(cd.SetCooldown, cd, 0, 0) end
        end
        return
    end
    if cd.SetDrawBling then pcall(cd.SetDrawBling, cd, false) end
    local start, duration, enabled
    if C_Spell and type(C_Spell.GetSpellCooldown) == "function" then
        local ok, info = pcall(C_Spell.GetSpellCooldown, spellID)
        if ok and type(info) == "table" then
            start, duration, enabled = info.startTime, info.duration, info.isEnabled
        end
    elseif type(_G.GetSpellCooldown) == "function" then
        local ok, s, d, e = pcall(_G.GetSpellCooldown, spellID)
        if ok then start, duration, enabled = s, d, e end
    end
    if ns.IsSecret(start) or ns.IsSecret(duration) then
        if cd._bzLastSpell ~= spellID then
            cd._bzLastSpell = spellID
            cd._bzLastStart, cd._bzLastDur = nil, nil
            if C_Spell and type(C_Spell.GetSpellCooldownDuration) == "function"
                and type(cd.SetCooldownFromDurationObject) == "function" then
                local ok, obj = pcall(C_Spell.GetSpellCooldownDuration, spellID)
                if ok and obj then
                    pcall(cd.SetCooldownFromDurationObject, cd, obj)
                    return
                end
            end
            pcall(cd.SetCooldown, cd, start, duration)
        end
        return
    end
    if type(start) == "number" and type(duration) == "number" and start > 0 and duration > 0
        and enabled ~= 0 and enabled ~= false then
        if cd._bzLastStart ~= start or cd._bzLastDur ~= duration then
            cd._bzLastStart, cd._bzLastDur, cd._bzLastSpell = start, duration, spellID
            if type(_G.CooldownFrame_Set) == "function" then
                pcall(_G.CooldownFrame_Set, cd, start, duration, true)
            else
                pcall(cd.SetCooldown, cd, start, duration)
            end
        end
    else
        if cd._bzLastStart ~= 0 or cd._bzLastDur ~= 0 then
            cd._bzLastStart, cd._bzLastDur, cd._bzLastSpell = 0, 0, spellID
            if cd.Clear then pcall(cd.Clear, cd) else pcall(cd.SetCooldown, cd, 0, 0) end
        end
    end
end

function ns.Available(kind)
    if kind == "caster" then return true end
    if kind == "mount" then return ns.mount ~= nil end
    if kind == "prowl" then return ns.prowl ~= nil end
    return ns.forms[kind] ~= nil
end

function ns.FormLabel(text, kind)
    if not kind or ns.Available(kind) then return text end
    if kind == "mount" then return text .. " " .. ns:L("noMount") end
    local at = LEARN_AT[kind]
    if not at then return text end
    if at == "talent" then return text .. " " .. ns:L("learnTalent") end
    return text .. " " .. string.format(ns:L("learnLevel"), at)
end

local function spellInfo(spellID)
    if C_Spell and type(C_Spell.GetSpellInfo) == "function" then
        local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
        if ok and type(info) == "table" and type(info.name) == "string" then return info.name, info.iconID end
    end
    if type(GetSpellInfo) == "function" then
        local ok, name, _, icon = pcall(GetSpellInfo, spellID)
        if ok and type(name) == "string" then return name, icon end
    end
    return nil
end

local function tryKnown(fn, spellID)
    if type(fn) ~= "function" then return false end
    local ok, known = pcall(fn, spellID)
    return ok and known == true
end

local function knownSpell(spellID)
    return tryKnown(_G.IsPlayerSpell, spellID)
        or tryKnown(C_SpellBook and C_SpellBook.IsSpellKnown, spellID)
        or tryKnown(_G.IsSpellKnown, spellID)
end

local function classify(spellID, name)
    for _, kind in ipairs(KINDS) do
        if kind.ids[spellID] then return kind.key end
    end
    local lower = (name or ""):lower()
    for _, kind in ipairs(KINDS) do
        for _, word in ipairs(kind.words) do
            if lower:find(word, 1, true) then return kind.key end
        end
    end
    return nil
end

local function scanProwl()
    ns.prowl = nil
    for _, spellID in ipairs(PROWL_IDS) do
        if knownSpell(spellID) then
            local name, icon = spellInfo(spellID)
            if name then ns.prowl = { name = name, icon = icon, spellID = spellID } end
            return
        end
    end
end

local function mountUsable(journal, mountID, isUsable)
    if type(journal.GetMountUsabilityByID) == "function" then
        local ok, usable = pcall(journal.GetMountUsabilityByID, mountID, false)
        if ok and type(usable) == "boolean" then return usable end
    end
    return isUsable == true
end

local function caster()
    if type(IsMounted) == "function" and IsMounted() then return false end
    if type(GetShapeshiftForm) == "function" and (GetShapeshiftForm() or 0) ~= 0 then return false end
    if type(IsSwimming) == "function" and IsSwimming() then return false end
    if type(IsFalling) == "function" and IsFalling() then return false end
    if type(UnitOnTaxi) == "function" and UnitOnTaxi("player") then return false end
    if type(UnitIsDeadOrGhost) == "function" and UnitIsDeadOrGhost("player") then return false end
    return true
end
ns.CanAskMountUsability = caster

local MOUNT_RETRIES = 5

local function inAirOrWater()
    return (type(IsFalling) == "function" and IsFalling()) or (type(IsSwimming) == "function" and IsSwimming())
end

local function retryLater()
    if ns.mountRetryTimer or not (C_Timer and type(C_Timer.After) == "function") then return end
    ns.mountRetryTimer = true
    C_Timer.After(1, function()
        ns.mountRetryTimer = nil
        if ns.RetryMountScan then ns.RetryMountScan() end
    end)
end

local function sortCollectedMounts(a, b)
    if a.favorite ~= b.favorite then return a.favorite end
    return (a.name or "") < (b.name or "")
end

local function scanMount(force)
    local prefId = ns.db and tonumber(ns.db.preferredMount) or 0
    if not force and not mountCacheDirty and ns.mount ~= nil then
        if prefId == 0 or ns.mount.id == prefId then return end
    end
    ns.mountScanWaiting = nil
    local journal = C_MountJournal
    if not (journal and type(journal.GetMountIDs) == "function" and type(journal.GetMountInfoByID) == "function") then
        ns.mount = nil
        wipe(ns.collectedMounts)
        mountCacheDirty = false
        return
    end
    local ok, ids = pcall(journal.GetMountIDs)
    if not ok or type(ids) ~= "table" then return end
    local found, preferredFound
    local collectedList = ns.collectedMounts
    wipe(collectedList)
    for _, mountID in ipairs(ids) do
        local okInfo, name, spellID, icon, _, isUsable, _, isFavorite, _, _, hidden, collected =
            pcall(journal.GetMountInfoByID, mountID)
        if okInfo and collected and not hidden and type(spellID) == "number" then
            local castName = spellInfo(spellID) or name
            if type(castName) == "string" and not ns.IsSecret(castName) then
                local fav = isFavorite and true or false
                collectedList[#collectedList + 1] = { id = mountID, name = castName, icon = icon, favorite = fav }
                if mountUsable(journal, mountID, isUsable) then
                    if prefId > 0 and mountID == prefId then
                        preferredFound = { name = castName, icon = icon, favorite = fav, id = mountID }
                    end
                    if not found or (fav and not found.favorite) then
                        found = { name = castName, icon = icon, favorite = fav, id = mountID }
                    end
                end
            end
        end
    end
    table.sort(collectedList, sortCollectedMounts)
    found = preferredFound or found
    if found then
        ns.mount, ns.mountRetries = found, 0
        mountCacheDirty = false
        return
    end

    if not caster() then
        ns.mountScanWaiting = true
        ns.mountRetries = 0
        if inAirOrWater() then retryLater() end
        return
    end
    ns.mountRetries = (ns.mountRetries or 0) + 1
    if ns.mountRetries > MOUNT_RETRIES then
        ns.mount = nil
        mountCacheDirty = false
        return
    end
    ns.mountScanWaiting = true
    retryLater()
end

function ns.RetryMountScan(anyState)
    if not ns.mountScanWaiting then return end
    if not anyState and not caster() then
        if inAirOrWater() then retryLater() end
        return
    end
    local before = ns.mount and ns.mount.id
    scanMount(true)
    if (ns.mount and ns.mount.id) ~= before and ns.Refresh then ns.Refresh() end
end

function ns.ScanForms(forceMount)
    wipe(ns.forms)
    wipe(ns.kindAt)
    ns.formCount = 0
    scanProwl()
    if forceMount or mountCacheDirty or ns.mount == nil then
        scanMount(forceMount)
    end
    if type(GetNumShapeshiftForms) ~= "function" then return end
    local okCount, count = pcall(GetNumShapeshiftForms)
    count = okCount and tonumber(count) or 0
    ns.formCount = count
    for index = 1, count do
        local ok, icon, _, _, spellID = pcall(GetShapeshiftFormInfo, index)
        local kind
        if ok and type(spellID) == "number" then
            local name = spellInfo(spellID)
            kind = name and classify(spellID, name)
            if kind and not ns.forms[kind] then
                ns.forms[kind] = { index = index, name = name, icon = icon, spellID = spellID }
            else
                kind = nil
            end
        end
        ns.kindAt[index] = kind or "other"
    end
end

function ns.CurrentState()
    if type(IsMounted) == "function" and IsMounted() then return "mount" end
    local index = type(GetShapeshiftForm) == "function" and GetShapeshiftForm() or 0
    if not index or index == 0 then return "caster" end
    return ns.kindAt[index] or "other"
end

local function isForm(state) return state ~= "caster" and state ~= "mount" end

function ns.CombatKind()
    local kind = ns.db.combatForm
    if kind ~= "caster" and not ns.forms[kind] then
        kind = ns.forms.bear and "bear" or (ns.forms.cat and "cat" or "caster")
    end
    return kind
end

local function placeKinds(noMount)
    local f, db = ns.forms, ns.db
    local land = (f.travel and "travel") or (f.cat and "cat") or (f.bear and "bear")
    local outdoor = land
    if db.outdoorForm == "mount" and ns.mount and not noMount then
        outdoor = "mount"
    elseif db.outdoorForm == "cat" then
        outdoor = (f.cat and "cat") or (f.bear and "bear")
    end
    local water = (db.useAquatic and f.aquatic and "aquatic") or (outdoor ~= "mount" and outdoor) or land
    local indoor = db.indoorCat and ((f.cat and "cat") or (f.bear and "bear")) or nil
    return water, outdoor, indoor
end

local function cases(state, noMount)
    local f, db = ns.forms, ns.db
    local list = {}
    local function add(cond, target, mode)
        list[#list + 1] = { cond = cond, target = target, mode = mode or "keep" }
    end
    local swimForm = db.useAquatic and f.aquatic ~= nil
    if swimForm then add("swimming", "aquatic") end
    local combat = ns.CombatKind()
    local doReshift = (db.combatReshift or db.shiftMode == "powershift") and combat == state
    add("combat", combat, doReshift and "reshift" or "keep")
    if state == "mount" then

        add(nil, db.combatPrep and combat or nil)
    elseif db.combatPrep and (state == "travel" or state == "aquatic") then
        add(nil, combat)
    elseif db.catProwl and state == "cat" and ns.prowl then
        add("stealth", nil)
        add(nil, "prowl")
    else
        local water, outdoor, indoor = placeKinds(noMount)
        if not swimForm and water then add("swimming", water, "toggle") end
        add("outdoors", outdoor, "toggle")
        add(nil, indoor, "toggle")
    end
    return list
end

local function castToken(kind)
    if kind == "mount" then return ns.mount.name end
    if kind == "prowl" then return "!" .. ns.prowl.name end
    return "!" .. ns.forms[kind].name
end

local function actionOf(state, case)
    local a = { dismount = state == "mount" or nil }
    local target = case.target
    if target == nil then return a end
    if target == "caster" then
        a.cancel = isForm(state) or nil
        return a
    end
    if target == "prowl" then
        a.cast, a.target = castToken("prowl"), "prowl"
        return a
    end
    if target == state then
        if case.mode == "toggle" then
            if state == "mount" then a.dismount = true else a.cancel = true end
        elseif case.mode == "reshift" then
            a.cancel, a.cast, a.target = true, castToken(target), target
        end
        return a
    end
    if isForm(state) then a.cancel = true end
    a.cast, a.target = castToken(target), target
    return a
end

local function modifierCase(kind)
    if kind == "mount" then return { target = kind, mode = "toggle" } end
    if kind == "caster" then return { target = kind, mode = "keep" } end
    local sm = ns.db and ns.db.shiftMode or "safe"
    if sm == "powershift" then return { target = kind, mode = "reshift" } end
    if sm == "toggle" then return { target = kind, mode = "toggle" } end
    return { target = kind, mode = "keep" }
end

local function isSafeMacroName(name)
    return type(name) == "string" and name ~= ""
        and not ns.IsSecret(name)
        and not name:find("[\r\n;%[%]]")
end

function ns.BuildDirectFormMacro(kind)
    if kind == "caster" then
        return "/dismount [mounted]\n/cancelform [form]"
    end
    if kind == "mount" then
        local m = ns.mount
        if not (m and isSafeMacroName(m.name)) then return "" end
        return "/cancelform [form]\n/cast [nomounted] " .. m.name .. "\n/dismount [mounted]"
    end
    local form = ns.forms and ns.forms[kind]
    if not (form and isSafeMacroName(form.name)) then return "" end
    local idx = tonumber(form.index) or 0
    local sm = ns.db and ns.db.shiftMode or "safe"
    if sm == "powershift" then
        return "/dismount [mounted]\n/cancelform [form]\n/cast !" .. form.name
    elseif sm == "toggle" then
        if idx > 0 then
            return "/dismount [mounted]\n/cancelform [form,noform:" .. idx .. "]\n/cast " .. form.name
        end
        return "/dismount [mounted]\n/cast " .. form.name
    else
        if idx > 0 then
            return "/dismount [mounted]\n/cancelform [form,noform:" .. idx .. "]\n/cast !" .. form.name
        end
        return "/dismount [mounted]\n/cast !" .. form.name
    end
end

local NOT = { swimming = "noswimming", combat = "nocombat", stealth = "nostealth", outdoors = "indoors" }

local function assemble(list, actions)
    local n = #list

    local exact, earlier = {}, {}
    for i, case in ipairs(list) do
        local atoms, seen = {}, {}
        local function push(atom)
            if not seen[atom] then seen[atom] = true atoms[#atoms + 1] = atom end
        end
        if case.cond then push(case.cond) end
        for _, cond in ipairs(earlier) do push(NOT[cond]) end
        exact[i] = atoms
        if case.cond then earlier[#earlier + 1] = case.cond end
    end
    local lines = {}

    local function line(cmd, flag)
        local any = false
        for i = 1, n do if flag(i) then any = true break end end
        if not any then return end
        local k = n + 1
        while k > 1 and flag(k - 1) do k = k - 1 end
        local parts = {}
        for i = 1, k - 1 do
            if flag(i) then parts[#parts + 1] = "[" .. table.concat(exact[i], ",") .. "]" end
        end
        if k <= n and k > 1 then
            local atoms, seen = {}, {}
            for i = 1, k - 1 do
                local neg = list[i].cond and NOT[list[i].cond]
                if neg and not seen[neg] then seen[neg] = true atoms[#atoms + 1] = neg end
            end
            parts[#parts + 1] = "[" .. table.concat(atoms, ",") .. "]"
        end
        local conds = (k == 1) and "" or table.concat(parts)
        lines[#lines + 1] = cmd .. (conds ~= "" and (" " .. conds) or "")
    end
    line("/dismount", function(i) return actions[i].dismount end)
    line("/cancelform", function(i) return actions[i].cancel end)

    local lastCast = 0
    for i = 1, n do if actions[i].cast then lastCast = i end end
    line("/stopmacro", function(i) return not actions[i].cast and i < lastCast end)
    local clauses = {}
    for i = 1, n do
        local token = actions[i].cast
        if token then
            local cond = list[i].cond and ("[" .. list[i].cond .. "]") or ""
            local last = clauses[#clauses]
            if last and last.token == token then

                last.cond = (cond == "") and "" or (last.cond .. cond)
            else
                clauses[#clauses + 1] = { cond = cond, token = token }
            end
        end
    end
    if #clauses > 0 then
        local parts = {}
        for _, c in ipairs(clauses) do
            parts[#parts + 1] = (c.cond ~= "" and (c.cond .. " ") or "") .. c.token
        end
        lines[#lines + 1] = "/cast " .. table.concat(parts, "; ")
    end
    return table.concat(lines, "\n")
end

function ns.BuildMacro(state, noMount)
    state = state or ns.CurrentState()
    if noMount == nil then noMount = ns.mountBlocked end
    local list, actions = cases(state, noMount), {}
    for i, case in ipairs(list) do actions[i] = actionOf(state, case) end
    return assemble(list, actions)
end

local function actionMacro(a)
    local lines = {}
    if a.dismount then lines[#lines + 1] = "/dismount" end
    if a.cancel then lines[#lines + 1] = "/cancelform" end
    if a.cast then lines[#lines + 1] = "/cast " .. a.cast end
    return table.concat(lines, "\n")
end

function ns.ModifierMacros(state)
    state = state or ns.CurrentState()
    local db, mods = ns.db, {}
    if not db.useModifiers then return mods end
    for _, mod in ipairs({ "shift", "ctrl" }) do
        local kind = db[mod .. "Form"]
        if kind and ns.Available(kind) then mods[mod] = actionMacro(actionOf(state, modifierCase(kind))) end
    end
    mods.alt = state == "mount" and "/dismount" or (isForm(state) and "/cancelform" or "")
    return mods
end

local WHEEL_ORDER = { "bear", "cat", "travel", "mount", "aquatic", "moonkin", "caster" }
local WHEEL_MAX = #WHEEL_ORDER
local WHEEL_RADIUS = 96
local WHEEL_DEAD = 36
local WHEEL_AREA = 2400

function ns.WheelItems()
    local list = {}
    for _, kind in ipairs(WHEEL_ORDER) do
        if ns.Available(kind) then list[#list + 1] = kind end
    end
    return list
end

function ns.WheelSector(dx, dy, n, dead)
    if n < 2 or dx * dx + dy * dy < dead * dead then return 0 end
    local a = math.atan2(dx, dy)
    if a < 0 then a = a + 2 * math.pi end
    return math.floor(a / (2 * math.pi) * n + 0.5) % n + 1
end

local WHEEL_SNIPPET = [[
    if not owner:GetAttribute("wheelon") then return end
    local area = owner:GetFrameRef("wheel")
    if down then
        -- a repeated press while held keeps the middle where it opened
        if area:IsShown() then return false end
        if owner:GetAttribute("keymods") and IsModifierKeyDown() then return false end
        owner:SetAttribute("wlong", nil)
        area:SetAttribute("moved", nil)
        area:ClearAllPoints()
        area:SetPoint("CENTER", "$cursor")
        area:Show()
        return false
    end
    if not area:IsShown() then return end
    local x, y = area:GetMousePosition()
    area:Hide()
    local long = owner:GetAttribute("wlong") or area:GetAttribute("moved")
    if not x then
        if long then return false end
        return
    end
    local size, dead = owner:GetAttribute("wsize"), owner:GetAttribute("wdead")
    local n = owner:GetAttribute("wn") or 0
    local dx, dy = (x - 0.5) * size, (y - 0.5) * size
    if n < 2 or dx * dx + dy * dy < dead * dead then
        if long then return false end
        return
    end
    local a = math.atan2(dx, dy)
    if a < 0 then a = a + 2 * math.pi end
    return "w" .. (math.floor(a / (2 * math.pi) * n + 0.5) % n + 1)
]]

function ns.MacroPreview()
    local text = { ns.BuildMacro() }
    local mods = ns.ModifierMacros()
    for _, mod in ipairs(ns.MODIFIERS) do
        if mods[mod] and mods[mod] ~= "" then
            text[#text + 1] = "\n" .. mod:sub(1, 1):upper() .. mod:sub(2) .. ":\n" .. mods[mod]
        end
    end
    return table.concat(text, "\n")
end

local function rgba(c) return c[1], c[2], c[3], c[4] or 1 end
local function rgb(c) return c[1], c[2], c[3] end

local function keyDownMode()
    if C_CVar and type(C_CVar.GetCVarBool) == "function" then
        local ok, value = pcall(C_CVar.GetCVarBool, "ActionButtonUseKeyDown")
        if ok then return value and true or false end
    end
    return type(GetCVarBool) == "function" and GetCVarBool("ActionButtonUseKeyDown") and true or false
end

function ns.BindingName()
    return "CLICK " .. ns.BUTTON_NAME .. ":LeftButton"
end

function ns.GetBoundKey()
    if type(GetBindingKey) ~= "function" then return nil end
    return (GetBindingKey(ns.BindingName()))
end

local function shortKey(key)
    if not key then return "" end
    key = key:gsub("SHIFT%-", "S"):gsub("CTRL%-", "C"):gsub("ALT%-", "A")
    key = key:gsub("MOUSEWHEELUP", "MwU"):gsub("MOUSEWHEELDOWN", "MwD"):gsub("BUTTON", "M")
    key = key:gsub("NUMPAD", "N")
    return key
end
ns.ShortKey = shortKey

local MACRO_LIMIT = 255
local chainSets = {}

local function chainName(tag, index)
    return ns.BUTTON_NAME .. "Part" .. tag .. "_" .. index
end

local function chainButton(tag, index)
    local set = chainSets[tag]
    if not set then
        set = {}
        chainSets[tag] = set
    end
    local b = set[index]
    if not b then
        b = CreateFrame("Button", chainName(tag, index), UIParent, "SecureActionButtonTemplate")
        b:SetSize(1, 1)
        b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("type", "macro")

        b:SetAttribute("useOnKeyDown", false)
        set[index] = b
    end
    return b
end

local function clearChain(tag, from)
    local set = chainSets[tag]
    if not set then return end
    for index = from, #set do set[index]:SetAttribute("macrotext", "") end
end

local function splitMacro(macro, tag)
    if #macro <= MACRO_LIMIT then
        clearChain(tag, 1)
        return macro
    end
    local lines = {}
    for line in macro:gmatch("[^\n]+") do lines[#lines + 1] = line end
    local parts, current = {}, {}
    local size = 0
    local reserve = #("/click " .. chainName(tag, 99)) + 1
    for _, line in ipairs(lines) do
        if size > 0 and size + 1 + #line > MACRO_LIMIT - reserve then
            parts[#parts + 1] = current
            current, size = {}, 0
        end
        current[#current + 1] = line
        size = size + (size > 0 and 1 or 0) + #line
    end
    if #current > 0 then parts[#parts + 1] = current end
    for index = #parts - 1, 1, -1 do
        table.insert(parts[index], "/click " .. chainName(tag, index))
    end
    for index = 2, #parts do
        chainButton(tag, index - 1):SetAttribute("macrotext", table.concat(parts[index], "\n"))
    end
    clearChain(tag, #parts)
    return table.concat(parts[1] or {}, "\n")
end

local function stateList()
    local list = { { id = "m", cond = "[mounted]", state = "mount" } }
    for index = 1, ns.formCount do
        list[#list + 1] = { id = tostring(index), cond = "[form:" .. index .. "]", state = ns.kindAt[index] or "other" }
    end
    list[#list + 1] = { id = "0", state = "caster" }
    return list
end

local function driverText(list)
    local parts = {}
    for _, s in ipairs(list) do parts[#parts + 1] = (s.cond and (s.cond .. " ") or "") .. s.id end
    return table.concat(parts, "; ")
end

local STATE_SNIPPET = [[
    local key, bar = self:GetFrameRef("key"), self:GetFrameRef("bar")
    local keyMods = self:GetAttribute("keymods")
    local main = (self:GetAttribute("nomount") and self:GetAttribute("pm-" .. newstate)) or self:GetAttribute("p-" .. newstate)
    key:SetAttribute("macrotext", main)
    bar:SetAttribute("*macrotext1", main)
    local m = self:GetAttribute("shift-" .. newstate)
    bar:SetAttribute("shift-macrotext1", m)
    key:SetAttribute("shift-macrotext1", keyMods and m or nil)
    m = self:GetAttribute("ctrl-" .. newstate)
    bar:SetAttribute("ctrl-macrotext1", m)
    key:SetAttribute("ctrl-macrotext1", keyMods and m or nil)
    m = self:GetAttribute("alt-" .. newstate)
    bar:SetAttribute("alt-macrotext1", m)
    key:SetAttribute("alt-macrotext1", keyMods and m or nil)
    for i = 1, (self:GetAttribute("wn") or 0) do
        key:SetAttribute("*macrotext-w" .. i, self:GetAttribute("w" .. i .. "-" .. newstate))
    end
]]

local function applyState(id)
    local keyMods = header:GetAttribute("keymods")
    local main = (header:GetAttribute("nomount") and header:GetAttribute("pm-" .. id)) or header:GetAttribute("p-" .. id)
    keyButton:SetAttribute("macrotext", main)
    button:SetAttribute("*macrotext1", main)
    for _, mod in ipairs(ns.MODIFIERS) do
        local m = header:GetAttribute(mod .. "-" .. id)
        button:SetAttribute(mod .. "-macrotext1", m)
        keyButton:SetAttribute(mod .. "-macrotext1", (keyMods and m) or nil)
    end
    for i = 1, (header:GetAttribute("wn") or 0) do
        keyButton:SetAttribute("*macrotext-w" .. i, header:GetAttribute("w" .. i .. "-" .. id))
    end
end

local function currentStateId(driver)
    if type(SecureCmdOptionParse) == "function" then
        local ok, id = pcall(SecureCmdOptionParse, driver)
        if ok and type(id) == "string" and id ~= "" then return id end
    end
    if type(IsMounted) == "function" and IsMounted() then return "m" end
    return tostring(type(GetShapeshiftForm) == "function" and GetShapeshiftForm() or 0)
end

local previewCatcher, previewActive = nil, false
local refreshWheelPreviewIfOpen

function ns.ApplyButton()
    if not button then return end
    ns.RunAfterCombat("button", function()
        local db = ns.db

        local boundKey = ns.GetBoundKey()
        local keyMods = not (boundKey and boundKey:find("%-"))

        local wheelKinds = ns.WheelItems()
        local useWheel = db.useWheel and #wheelKinds >= 2
        if useWheel then
            keyButton:RegisterForClicks("AnyDown", "AnyUp")
            keyButton:SetAttribute("useOnKeyDown", false)
        else
            keyButton:RegisterForClicks(keyDownMode() and "AnyDown" or "AnyUp")
            keyButton:SetAttribute("useOnKeyDown", nil)
            wheelArea:Hide()
        end
        keyButton:SetAttribute("type", "macro")

        button:SetAttribute("*type1", "macro")
        header:SetFrameRef("key", keyButton)
        header:SetFrameRef("bar", button)
        header:SetAttribute("keymods", keyMods)
        header:SetAttribute("_onstate-df", STATE_SNIPPET)
        local states = stateList()

        local mountVariant = db.outdoorForm == "mount" and ns.mount ~= nil
        header:SetAttribute("nomount", mountVariant and ns.mountBlocked or nil)
        for _, s in ipairs(states) do
            header:SetAttribute("pm-" .. s.id, mountVariant and splitMacro(ns.BuildMacro(s.state, true), s.id .. "m") or nil)
            header:SetAttribute("p-" .. s.id, splitMacro(ns.BuildMacro(s.state, false), s.id))
            local mods = ns.ModifierMacros(s.state)
            for _, mod in ipairs(ns.MODIFIERS) do header:SetAttribute(mod .. "-" .. s.id, mods[mod]) end
        end

        local dead = wheelDead()
        header:SetAttribute("wheelon", useWheel)
        header:SetAttribute("wn", useWheel and #wheelKinds or 0)
        header:SetAttribute("wsize", WHEEL_AREA)
        header:SetAttribute("wdead", dead)
        if ns.UpdateWheelDeadzoneStrips then ns.UpdateWheelDeadzoneStrips(dead) end
        for i = 1, WHEEL_MAX do
            local kind = useWheel and wheelKinds[i] or nil
            keyButton:SetAttribute("*type-w" .. i, kind and "macro" or nil)
            if not kind then keyButton:SetAttribute("*macrotext-w" .. i, nil) end
            for _, s in ipairs(states) do
                header:SetAttribute("w" .. i .. "-" .. s.id,
                    kind and actionMacro(actionOf(s.state, modifierCase(kind))) or nil)
            end
        end
        if ns.RefreshWheelView then ns.RefreshWheelView(useWheel and wheelKinds or {}) end
        if previewActive then refreshWheelPreviewIfOpen() end
        local driver = driverText(states)
        ns.driver = driver
        RegisterStateDriver(header, "df", driver)

        applyState(currentStateId(driver))
        button:SetSize(db.buttonSize, db.buttonSize)
        button:ClearAllPoints()
        local pos = db.buttonPos
        if ns.IsValidPos and ns.IsValidPos(pos) then
            button:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        else
            button:SetPoint("CENTER", UIParent, "CENTER", 0, -230)
        end
        local alpha = math.max(30, math.min(100, tonumber(db.buttonAlpha) or 100)) / 100
        if db.showButton then
            button:SetAlpha(1)
            local bg = ns.Style.bgSecondary
            local bd = ns.Style.border
            button:SetBackdropColor(bg[1], bg[2], bg[3], (bg[4] or 0.96) * alpha)
            button:SetBackdropBorderColor(bd[1], bd[2], bd[3], (bd[4] or 1) * alpha)
            if button.icon then button.icon:SetAlpha(alpha) end
            local textAlpha = math.max(0.78, alpha)
            if button.hotkey then button.hotkey:SetAlpha(textAlpha) end
            if button.combat then button.combat:SetAlpha(textAlpha) end
            if tickBar then tickBar:SetAlpha(math.max(0.85, alpha)) end
        else
            button:SetAlpha(0)
        end
        button:EnableMouse(db.showButton and true or false)

        button:SetScript("OnUpdate", db.showButton and iconOnUpdate or nil)
        button._dirtyBorder = true
        if db.showButton and iconOnUpdate then iconOnUpdate(button, 1) end
        button.hotkey:SetText(shortKey(ns.GetBoundKey()))
        button.combat:SetText(ns:L("short_" .. ns.CombatKind()))
        if ns.UpdateTickBarLayout then ns.UpdateTickBarLayout() end
        if ns.RefreshFormBar then ns.RefreshFormBar() end
        if ns.RefreshManaBar then ns.RefreshManaBar() end
        if ns.RefreshQuickMenu then ns.RefreshQuickMenu() end
    end)
end

ns.moving = false
ns.mountBlocked = false
local mountHere = true

local function readMountHere()
    local m, journal = ns.mount, C_MountJournal
    if not (m and m.id and journal and type(journal.GetMountUsabilityByID) == "function") then return true end
    if (type(IsMounted) == "function" and IsMounted())
        or (type(GetShapeshiftForm) == "function" and (GetShapeshiftForm() or 0) ~= 0) then
        return mountHere
    end
    local ok, usable = pcall(journal.GetMountUsabilityByID, m.id, false)
    if ok and type(usable) == "boolean" then return usable end
    return true
end

function ns.UpdateMountBlock()
    if not header or ns.InCombat() then return end
    mountHere = readMountHere()
    local blocked = ns.moving or not mountHere
    if blocked == ns.mountBlocked then return end
    ns.mountBlocked = blocked

    if not header:GetAttribute("pm-0") then return end
    header:SetAttribute("nomount", blocked or nil)
    applyState(currentStateId(ns.driver or ""))
end

local function condNow(cond)
    if cond == nil then return true end
    if cond == "swimming" then return (IsSwimming and IsSwimming()) and true or false end
    if cond == "combat" then
        return ns.InCombat() or ((UnitAffectingCombat and UnitAffectingCombat("player")) and true or false)
    end
    if cond == "stealth" then return (IsStealthed and IsStealthed()) and true or false end
    if cond == "outdoors" then return (IsOutdoors and IsOutdoors()) and true or false end
    return false
end

local function iconOf(kind)
    if kind == nil or kind == "caster" or kind == "other" then return CASTER_ICON end
    if kind == "mount" then return ns.mount and ns.mount.icon or FALLBACK_ICON end
    if kind == "prowl" then return ns.prowl and ns.prowl.icon or FALLBACK_ICON end
    local form = ns.forms[kind]
    return form and form.icon or FALLBACK_ICON
end
ns.IconOf = iconOf

local function spellIDOf(kind)
    if kind == "prowl" then return ns.prowl and ns.prowl.spellID or nil end
    if kind and ns.forms and ns.forms[kind] then return ns.forms[kind].spellID end
    return nil
end

local function resolveActionTarget(state, target, mode)
    if target == nil then
        return (state == "mount") and "caster" or state
    end
    if target == "caster" then
        return isForm(state) and "caster" or state
    end
    if target == "prowl" then
        return "prowl"
    end
    if target == state then
        if mode == "toggle" then return "caster" end
        if mode == "reshift" then return target end
        return state
    end
    return target
end

-- Zero-allocation target predictor matching cases() + actionOf() priority identically.
local function predictTarget()
    local f = ns.forms
    if not next(f) then return nil, FALLBACK_ICON end
    local db = ns.db
    local state = ns.CurrentState()
    local kind
    if db.useModifiers then
        if IsAltKeyDown and IsAltKeyDown() then return "caster", CASTER_ICON end
        local modKind = ((IsShiftKeyDown and IsShiftKeyDown()) and db.shiftForm)
            or ((IsControlKeyDown and IsControlKeyDown()) and db.ctrlForm) or nil
        if modKind and ns.Available(modKind) then
            local mMode = (modKind == "mount") and "toggle"
                or ((db.shiftMode == "powershift") and "reshift" or ((db.shiftMode == "toggle") and "toggle" or "keep"))
            kind = resolveActionTarget(state, modKind, mMode)
            return kind, iconOf(kind)
        end
    end
    local swimForm = db.useAquatic and f.aquatic ~= nil
    if swimForm and condNow("swimming") then
        kind = resolveActionTarget(state, "aquatic", "keep")
        return kind, iconOf(kind)
    end
    local combat = ns.CombatKind()
    if condNow("combat") then
        local doReshift = (db.combatReshift or db.shiftMode == "powershift") and combat == state
        kind = resolveActionTarget(state, combat, doReshift and "reshift" or "keep")
        return kind, iconOf(kind)
    end
    if state == "mount" then
        kind = resolveActionTarget(state, db.combatPrep and combat or nil, "keep")
        return kind, iconOf(kind)
    elseif db.combatPrep and (state == "travel" or state == "aquatic") then
        kind = resolveActionTarget(state, combat, "keep")
        return kind, iconOf(kind)
    elseif db.catProwl and state == "cat" and ns.prowl then
        if condNow("stealth") then
            kind = resolveActionTarget(state, nil, "keep")
            return kind, iconOf(kind)
        end
        return "prowl", iconOf("prowl")
    end
    local water, outdoor, indoor = placeKinds(ns.mountBlocked)
    if not swimForm and water and condNow("swimming") then
        kind = resolveActionTarget(state, water, "toggle")
        return kind, iconOf(kind)
    end
    if condNow("outdoors") then
        kind = resolveActionTarget(state, outdoor, "toggle")
        return kind, iconOf(kind)
    end
    kind = resolveActionTarget(state, indoor, "toggle")
    return kind, iconOf(kind)
end

local function predictIcon()
    local _, tex = predictTarget()
    return tex
end

local function kindLabel(kind)
    return kind and ns:L("form_" .. kind) or ns:L("form_none")
end

local WHEEL_ICON = 40
local WHEEL_ICON_HOT = 46
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local WHEEL_SHADOW     = { 0.015, 0.022, 0.032, 0.56 }
local WHEEL_RIM_IDLE   = { 0.280, 0.380, 0.470, 0.92 }
local WHEEL_RIM_HOT    = { 0.961, 0.604, 0.290, 0.92 }
local WHEEL_OUTER_BG   = { 0.068, 0.092, 0.125, 0.90 }
local WHEEL_TRACK_LINE = { 0.240, 0.340, 0.430, 0.52 }
local WHEEL_INNER_BG   = { 0.047, 0.066, 0.092, 0.95 }
local HUB_RIM_CANCEL   = { 0.460, 0.560, 0.650, 0.95 }
local HUB_RIM_HOT      = { 0.961, 0.604, 0.290, 0.98 }
local HUB_BG           = { 0.075, 0.102, 0.138, 0.97 }
local SLOT_RIM_IDLE    = { 0.260, 0.360, 0.460, 0.95 }
local SLOT_RIM_ACTIVE  = { 0.337, 0.784, 0.588, 1.00 }
local SLOT_RIM_HOT     = { 0.961, 0.604, 0.290, 1.00 }
local SLOT_RIM_OOM     = { 0.300, 0.540, 0.920, 0.95 }
local SLOT_BG          = { 0.030, 0.045, 0.065, 1.00 }
local SLOT_GLOW_HOT    = { 0.961, 0.604, 0.290, 0.36 }
local SLOT_GLOW_ACTIVE = { 0.337, 0.784, 0.588, 0.26 }
local PILL_BG_IDLE     = { 0.045, 0.065, 0.095, 0.90 }
local PILL_BG_HOT      = { 0.140, 0.100, 0.055, 0.96 }
local PILL_RIM_IDLE    = { 0.220, 0.310, 0.400, 0.85 }
local PILL_RIM_ACTIVE  = { 0.337, 0.784, 0.588, 0.95 }
local PILL_RIM_HOT     = { 0.961, 0.604, 0.290, 1.00 }
local PILL_RIM_OOM     = { 0.280, 0.500, 0.860, 0.92 }

local function setCircleColor(tex, c, alphaMult)
    if not tex or not c then return end
    tex:SetColorTexture(c[1], c[2], c[3], (c[4] or 1) * (alphaMult or 1))
end

local function roundTexture(parent, layer, size, sublevel)
    local t = parent:CreateTexture(nil, layer, nil, sublevel or 0)
    t:SetSize(size, size)
    if parent.CreateMaskTexture and t.AddMaskTexture then
        local mask = parent:CreateMaskTexture()
        mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(t)
        t:AddMaskTexture(mask)
    end
    return t
end

local function paintWheelSlot(v, i, isHovered)
    local item = v.items[i]
    local kind = v.kinds[i]
    if not item or not kind then return end
    local isActive = (kind == v.activeState)
    local showMana = (not ns.db) or (ns.db.wheelShowMana ~= false)
    local oom = showMana and (item.hasMana == false)
    local iconSz = isHovered and WHEEL_ICON_HOT or WHEEL_ICON

    item.icon:SetSize(iconSz, iconSz)
    item.slotBg:SetSize(iconSz + 2, iconSz + 2)
    item.slotRim:SetSize(iconSz + 6, iconSz + 6)
    item.glow:SetSize(iconSz + 20, iconSz + 20)

    if isHovered then
        setCircleColor(item.glow, SLOT_GLOW_HOT)
        item.glow:Show()
        setCircleColor(item.slotRim, oom and SLOT_RIM_OOM or SLOT_RIM_HOT)
    elseif isActive then
        setCircleColor(item.glow, SLOT_GLOW_ACTIVE)
        item.glow:Show()
        setCircleColor(item.slotRim, SLOT_RIM_ACTIVE)
    else
        item.glow:Hide()
        setCircleColor(item.slotRim, oom and SLOT_RIM_OOM or SLOT_RIM_IDLE)
    end

    if oom then
        item.icon:SetVertexColor(0.42, 0.62, 1.00, 1)
        item.icon:SetAlpha(isHovered and 1.00 or 0.88)
    else
        item.icon:SetVertexColor(1, 1, 1, 1)
        item.icon:SetAlpha(isHovered and 1.00 or (isActive and 0.98 or 0.90))
    end

    if item.activeDot then
        item.activeDot:SetShown(isActive)
    end

    if item.labelRim and item.labelBg then
        if isHovered then
            setCircleColor(item.labelRim, oom and PILL_RIM_OOM or PILL_RIM_HOT)
            setCircleColor(item.labelBg, PILL_BG_HOT)
            item.label:SetTextColor(oom and 0.62 or 1.00, oom and 0.82 or 0.86, oom and 1.00 or 0.52, 1)
        elseif isActive then
            setCircleColor(item.labelRim, PILL_RIM_ACTIVE)
            setCircleColor(item.labelBg, PILL_BG_IDLE)
            item.label:SetTextColor(0.76, 0.98, 0.87, 1)
        elseif oom then
            setCircleColor(item.labelRim, PILL_RIM_OOM)
            setCircleColor(item.labelBg, PILL_BG_IDLE)
            item.label:SetTextColor(0.58, 0.78, 1.00, 1)
        else
            setCircleColor(item.labelRim, PILL_RIM_IDLE)
            setCircleColor(item.labelBg, PILL_BG_IDLE)
            item.label:SetTextColor(0.90, 0.94, 0.97, 1)
        end
    end
end

local function paintWheelHub(v, sel)
    local dead = wheelDead()
    local hubTextW = math.max(32, dead * 2 - 14)
    local showMana = (not ns.db) or (ns.db.wheelShowMana ~= false)
    local kind = (sel and sel >= 1) and v.kinds[sel] or nil

    if kind then
        local item = v.items[sel]
        setCircleColor(v.rim, WHEEL_RIM_HOT)
        setCircleColor(v.hubRim, HUB_RIM_HOT)
        if v.hubPip and item and item.sx and item.cy then
            v.hubPip:ClearAllPoints()
            v.hubPip:SetPoint("CENTER", v, "CENTER", item.sx * (dead + 1), item.cy * (dead + 1))
            v.hubPip:Show()
        end
        if v.hubMark then v.hubMark:Hide() end
        v.hubTitle:ClearAllPoints()
        v.hubTitle:SetPoint("CENTER", v, "CENTER", 0, dead >= 28 and 7 or 0)
        v.hubTitle:SetTextColor(1.00, 0.84, 0.48, 1)
        ns.FitText(v.hubTitle, ns:L("form_" .. kind), hubTextW, 12, 8.5)
        if v.hubSub then
            if dead >= 28 then
                local subText = ""
                local sr, sg, sb = 0.48, 0.76, 1.00
                if showMana and item and item.hasMana == false then
                    if type(item.manaCost) == "number" and item.manaCost > 0 then
                        subText = string.format(ns:L("wheelNeedMana"), item.manaCost)
                    else
                        subText = ns:L("wheelNoMana")
                    end
                    sr, sg, sb = 0.50, 0.74, 1.00
                elseif kind == v.activeState then
                    if ns.db and ns.db.shiftMode == "powershift" and kind ~= "caster" and kind ~= "mount" then
                        subText = ns:L("wheelPowershift")
                        sr, sg, sb = 0.961, 0.604, 0.290
                    else
                        subText = ns:L("wheelActive")
                        sr, sg, sb = 0.337, 0.820, 0.600
                    end
                elseif showMana and type(v.manaPct) == "number" then
                    subText = string.format(ns:L("wheelManaPct"), v.manaPct)
                    sr, sg, sb = 0.45, 0.76, 1.00
                end
                v.hubSub:ClearAllPoints()
                v.hubSub:SetPoint("CENTER", v, "CENTER", 0, -10)
                v.hubSub:SetTextColor(sr, sg, sb, 1)
                ns.FitText(v.hubSub, subText, hubTextW, 10, 8)
                v.hubSub:SetShown(subText ~= "")
            else
                v.hubSub:Hide()
            end
        end
    else
        setCircleColor(v.rim, WHEEL_RIM_IDLE)
        setCircleColor(v.hubRim, HUB_RIM_CANCEL)
        if v.hubPip then v.hubPip:Hide() end
        if dead < 28 then
            if v.hubMark then v.hubMark:Hide() end
            if v.hubSub then v.hubSub:Hide() end
            v.hubTitle:ClearAllPoints()
            v.hubTitle:SetPoint("CENTER", v, "CENTER", 0, 0)
            v.hubTitle:SetTextColor(0.76, 0.83, 0.90, 1)
            ns.FitText(v.hubTitle, "×", hubTextW, 14, 10)
        else
            if v.hubMark then
                v.hubMark:ClearAllPoints()
                v.hubMark:SetPoint("CENTER", v, "CENTER", 0, 14)
                v.hubMark:SetText("×")
                v.hubMark:SetTextColor(0.64, 0.73, 0.82, 1)
                v.hubMark:Show()
            end
            v.hubTitle:ClearAllPoints()
            v.hubTitle:SetPoint("CENTER", v, "CENTER", 0, -1)
            v.hubTitle:SetTextColor(0.84, 0.89, 0.94, 1)
            ns.FitText(v.hubTitle, ns:L("wheelCancel"), hubTextW, 10.5, 8)
            if v.hubSub then
                local subText = ""
                local sr, sg, sb = 0.45, 0.76, 1.00
                if showMana and type(v.manaPct) == "number" then
                    subText = string.format(ns:L("wheelManaPct"), v.manaPct)
                elseif v.activeState and v.activeState ~= "caster" then
                    subText = ns:L("form_" .. v.activeState)
                    sr, sg, sb = 0.337, 0.820, 0.600
                end
                v.hubSub:ClearAllPoints()
                v.hubSub:SetPoint("CENTER", v, "CENTER", 0, -15)
                v.hubSub:SetTextColor(sr, sg, sb, 1)
                ns.FitText(v.hubSub, subText, hubTextW, 9.5, 8)
                v.hubSub:SetShown(subText ~= "")
            end
        end
    end
end

local function refreshWheelStates(v)
    if not v then return end
    v.activeState = ns.CurrentState and ns.CurrentState() or "caster"
    local curM, maxM = safePower(MANA_POWER), safePowerMax(MANA_POWER)
    if type(curM) == "number" and type(maxM) == "number" and maxM > 0 then
        v.manaPct = math.floor(math.max(0, math.min(100, (curM / maxM) * 100)) + 0.5)
    else
        v.manaPct = nil
    end
    for i = 1, #v.kinds do
        local item = v.items[i]
        local kind = v.kinds[i]
        if item and kind then
            local hasMana, cost = ns.HasManaForForm(kind)
            item.hasMana = hasMana
            item.manaCost = cost
            paintWheelSlot(v, i, i == v.sel)
        end
    end
    paintWheelHub(v, v.sel or 0)
end

local function buildWheelView()
    local radius = wheelRadius()
    local dead = wheelDead()
    local size = (radius + 54) * 2
    local bgAlpha = wheelBgAlpha()
    local v = CreateFrame("Frame", nil, UIParent)
    v:SetSize(size, size)
    v:SetFrameStrata("FULLSCREEN_DIALOG")
    v:EnableMouse(false)
    v:Hide()

    v.shadow = roundTexture(v, "BACKGROUND", size + 14, -7)
    v.shadow:SetPoint("CENTER")
    setCircleColor(v.shadow, WHEEL_SHADOW, bgAlpha)

    v.rim = roundTexture(v, "BACKGROUND", size, -5)
    v.rim:SetPoint("CENTER")
    setCircleColor(v.rim, WHEEL_RIM_IDLE)

    v.outerBg = roundTexture(v, "BACKGROUND", size - 3, -3)
    v.outerBg:SetPoint("CENTER")
    setCircleColor(v.outerBg, WHEEL_OUTER_BG, bgAlpha)

    v.trackLine = roundTexture(v, "BORDER", radius * 2 + 2, -2)
    v.trackLine:SetPoint("CENTER")
    setCircleColor(v.trackLine, WHEEL_TRACK_LINE)

    v.innerBg = roundTexture(v, "BORDER", math.max(16, radius * 2 - 2), -1)
    v.innerBg:SetPoint("CENTER")
    setCircleColor(v.innerBg, WHEEL_INNER_BG, bgAlpha)

    v.hubRim = roundTexture(v, "ARTWORK", dead * 2 + 3, 0)
    v.hubRim:SetPoint("CENTER")
    setCircleColor(v.hubRim, HUB_RIM_CANCEL)

    v.hubBg = roundTexture(v, "ARTWORK", math.max(12, dead * 2 - 1), 1)
    v.hubBg:SetPoint("CENTER")
    setCircleColor(v.hubBg, HUB_BG)

    v.hubPip = roundTexture(v, "OVERLAY", 8, 5)
    v.hubPip:SetColorTexture(0.961, 0.604, 0.290, 1.00)
    v.hubPip:Hide()

    v.hubMark = v:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    applyOutline(v.hubMark)
    v.hubMark:SetJustifyH("CENTER")

    v.hubTitle = v:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    applyOutline(v.hubTitle)
    v.hubTitle:SetJustifyH("CENTER")

    v.hubSub = v:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    applyOutline(v.hubSub)
    v.hubSub:SetJustifyH("CENTER")

    v.items = {}
    for i = 1, WHEEL_MAX do
        local item = {}
        item.glow = roundTexture(v, "ARTWORK", WHEEL_ICON + 20, 2)
        setCircleColor(item.glow, SLOT_GLOW_HOT)
        item.glow:Hide()

        item.slotRim = roundTexture(v, "ARTWORK", WHEEL_ICON + 6, 3)
        setCircleColor(item.slotRim, SLOT_RIM_IDLE)

        item.slotBg = roundTexture(v, "ARTWORK", WHEEL_ICON + 2, 4)
        setCircleColor(item.slotBg, SLOT_BG)

        item.icon = roundTexture(v, "ARTWORK", WHEEL_ICON, 5)
        item.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        item.activeDot = roundTexture(v, "OVERLAY", 8, 4)
        item.activeDot:SetColorTexture(0.337, 0.860, 0.620, 1.00)
        item.activeDot:Hide()

        item.labelRim = v:CreateTexture(nil, "OVERLAY", nil, 1)
        setCircleColor(item.labelRim, PILL_RIM_IDLE)
        item.labelRim:Hide()

        item.labelBg = v:CreateTexture(nil, "OVERLAY", nil, 2)
        setCircleColor(item.labelBg, PILL_BG_IDLE)
        item.labelBg:Hide()

        item.label = v:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        applyOutline(item.label)
        item.label:SetJustifyH("CENTER")
        v.items[i] = item
    end
    v.kinds = {}
    return v
end

local function setWheelHover(sel, force)
    local v = wheelView
    if not v then return end
    if not force and v.sel == sel then return end
    v.sel = sel
    for i = 1, #v.kinds do
        paintWheelSlot(v, i, i == sel)
    end
    paintWheelHub(v, sel or 0)
end

local previewElapsed = 0
local function previewOnUpdate(_, dt)
    if not previewActive or not wheelView or not wheelView:IsShown() then return end
    local v = wheelView
    local cx, cy = v:GetCenter()
    if not (cx and cy) or #v.kinds < 2 then return end
    local scale = UIParent:GetEffectiveScale() or 1
    local mx, my = GetCursorPosition()
    if type(mx) == "number" and type(my) == "number" then
        local dx, dy = mx / scale - cx, my / scale - cy
        setWheelHover(ns.WheelSector(dx, dy, #v.kinds, wheelDead()))
    end
    previewElapsed = previewElapsed + (dt or 0)
    if previewElapsed >= 0.2 then
        previewElapsed = 0
        refreshWheelStates(v)
    end
end

refreshWheelPreviewIfOpen = function()
    if not previewActive or not wheelView then return end
    local kinds = ns.WheelItems()
    if #kinds < 2 then kinds = { "bear", "cat", "travel", "aquatic", "caster" } end
    ns.RefreshWheelView(kinds)
    wheelView:ClearAllPoints()
    wheelView:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    wheelView:SetAlpha(1)
    wheelView:Show()
    refreshWheelStates(wheelView)
    setWheelHover(0, true)
end

function ns.HideWheelPreview()
    if not previewActive then return false end
    previewActive = false
    if previewCatcher then
        previewCatcher:SetScript("OnUpdate", nil)
        previewCatcher:Hide()
    end
    if wheelView and not (wheelArea and wheelArea:IsShown()) then
        wheelView:Hide()
    end
    if ns.RefreshOptions then ns.RefreshOptions() end
    return true
end

function ns.IsWheelPreviewOpen()
    return previewActive
end

function ns.ToggleWheelPreview()
    if previewActive then
        ns.HideWheelPreview()
        return false
    end
    if ns.InCombat() then
        ns.Print(ns:L("combatLater"))
        return false
    end
    if not wheelView then
        wheelView = buildWheelView()
    end
    if not previewCatcher then
        local c = CreateFrame("Frame", "BayzUIDruidFormsWheelPreview", UIParent)
        c:SetAllPoints(UIParent)
        c:SetFrameStrata("FULLSCREEN")
        c:EnableMouse(true)
        c:Hide()
        c:SetScript("OnMouseDown", function() ns.HideWheelPreview() end)
        c:SetScript("OnHide", function()
            c:SetScript("OnUpdate", nil)
            if previewActive then
                previewActive = false
                if wheelView and not (wheelArea and wheelArea:IsShown()) then wheelView:Hide() end
                if ns.RefreshOptions then ns.RefreshOptions() end
            end
        end)
        local ev = CreateFrame("Frame")
        pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_DISABLED")
        ev:SetScript("OnEvent", function() ns.HideWheelPreview() end)
        if UISpecialFrames then
            local found = false
            for i = 1, #UISpecialFrames do
                if UISpecialFrames[i] == "BayzUIDruidFormsWheelPreview" then found = true break end
            end
            if not found then UISpecialFrames[#UISpecialFrames + 1] = "BayzUIDruidFormsWheelPreview" end
        end
        previewCatcher = c
    end
    previewActive = true
    previewElapsed = 0
    refreshWheelPreviewIfOpen()
    previewCatcher:SetScript("OnUpdate", previewOnUpdate)
    previewCatcher:Show()
    wheelView:SetFrameStrata("FULLSCREEN_DIALOG")
    wheelView:Raise()
    if ns.RefreshOptions then ns.RefreshOptions() end
    return true
end

function ns.RefreshWheelView(kinds)
    if not wheelView then return end
    local v = wheelView
    local radius = wheelRadius()
    local dead = wheelDead()
    local size = (radius + 54) * 2
    local bgAlpha = wheelBgAlpha()
    v:SetSize(size, size)
    if v.shadow then v.shadow:SetSize(size + 14, size + 14); setCircleColor(v.shadow, WHEEL_SHADOW, bgAlpha) end
    if v.rim then v.rim:SetSize(size, size) end
    if v.outerBg then v.outerBg:SetSize(size - 3, size - 3); setCircleColor(v.outerBg, WHEEL_OUTER_BG, bgAlpha) end
    if v.trackLine then v.trackLine:SetSize(radius * 2 + 2, radius * 2 + 2) end
    if v.innerBg then v.innerBg:SetSize(math.max(16, radius * 2 - 2), math.max(16, radius * 2 - 2)); setCircleColor(v.innerBg, WHEEL_INNER_BG, bgAlpha) end
    if v.hubRim then v.hubRim:SetSize(dead * 2 + 3, dead * 2 + 3) end
    if v.hubBg then v.hubBg:SetSize(math.max(12, dead * 2 - 1), math.max(12, dead * 2 - 1)) end

    v.kinds = kinds
    local n = #kinds
    for i, item in ipairs(v.items) do
        local kind = kinds[i]
        local shown = kind ~= nil
        item.icon:SetShown(shown)
        item.slotRim:SetShown(shown)
        item.slotBg:SetShown(shown)
        item.label:SetShown(shown)
        if item.labelRim then item.labelRim:SetShown(shown) end
        if item.labelBg then item.labelBg:SetShown(shown) end
        item.glow:Hide()
        if item.activeDot then item.activeDot:Hide() end
        if kind then
            local angle = (i - 1) / n * 2 * math.pi
            local sx, cy = math.sin(angle), math.cos(angle)
            item.sx, item.cy = sx, cy
            local ix, iy = sx * radius, cy * radius
            item.icon:ClearAllPoints()
            item.icon:SetPoint("CENTER", v, "CENTER", ix, iy)
            item.slotBg:ClearAllPoints()
            item.slotBg:SetPoint("CENTER", item.icon, "CENTER")
            item.slotRim:ClearAllPoints()
            item.slotRim:SetPoint("CENTER", item.icon, "CENTER")
            item.glow:ClearAllPoints()
            item.glow:SetPoint("CENTER", item.icon, "CENTER")
            if item.activeDot then
                item.activeDot:ClearAllPoints()
                item.activeDot:SetPoint("CENTER", item.slotRim, "TOPRIGHT", -5, -5)
            end
            item.icon:SetTexture(iconOf(kind))
            item.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

            local text = ns:L("form_" .. kind)
            ns.FitText(item.label, text, 82, 11, 8.5)
            local tw = math.ceil(item.label:GetStringWidth() or 32)
            local pillW = math.min(92, math.max(38, tw + 14))
            local pillH = 18

            local nudgeX = sx * 4
            item.labelRim:ClearAllPoints()
            if cy > 0.65 then
                item.labelRim:SetPoint("BOTTOM", item.icon, "TOP", 0, 7)
            else
                item.labelRim:SetPoint("TOP", item.icon, "BOTTOM", nudgeX, -7)
            end
            item.labelRim:SetSize(pillW, pillH)
            item.labelBg:ClearAllPoints()
            item.labelBg:SetPoint("TOPLEFT", item.labelRim, "TOPLEFT", 1, -1)
            item.labelBg:SetPoint("BOTTOMRIGHT", item.labelRim, "BOTTOMRIGHT", -1, 1)
            item.label:ClearAllPoints()
            item.label:SetPoint("CENTER", item.labelRim, "CENTER", 0, 0)
        end
    end
    v.sel = nil
    refreshWheelStates(v)
end

local function stopWheelWatch()
    if wheelWatcher then
        wheelWatcher:SetScript("OnUpdate", nil)
    end
    if wheelView then
        wheelView.since = nil
        wheelView.stateTick = nil
        if wheelView:IsShown() and not previewActive then
            wheelView:Hide()
        end
    end
end

local function watchWheel(_, dt)
    local v = wheelView
    if not wheelArea or not wheelArea:IsShown() then
        stopWheelWatch()
        return
    end
    local now = GetTime()
    if not v.since then
        v.since = now
        v.stateTick = 0
        v.long, v.movedOut = false, false
        local cx, cy = wheelArea:GetCenter()
        v.cx, v.cy = cx, cy
        if cx and cy then
            v:ClearAllPoints()
            v:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx, cy)
        end
        v.sel = nil
    end
    if not (v.cx and v.cy) or #v.kinds < 2 then return end
    if now - v.since < wheelHoldSec() then return end

    if not v.long and not ns.InCombat() then
        v.long = true
        header:SetAttribute("wlong", true)
    end
    local justShown = not v:IsShown()
    if justShown then
        v:Show()
        refreshWheelStates(v)
    end
    local dead = wheelDead()
    local scale = UIParent:GetEffectiveScale() or 1
    local mx, my = GetCursorPosition()
    local dx, dy = mx / scale - v.cx, my / scale - v.cy
    if dx * dx + dy * dy >= dead * dead then v.movedOut = true end
    setWheelHover(ns.WheelSector(dx, dy, #v.kinds, dead), justShown)
    v.stateTick = (v.stateTick or 0) + (dt or 0)
    if v.stateTick >= 0.15 then
        v.stateTick = 0
        refreshWheelStates(v)
    end
end

local function updateWheelDeadzoneStrips(d)
    if not (wheelArea and wheelArea.strips) or ns.InCombat() then return end
    d = d or wheelDead()
    local s = wheelArea.strips
    s[1]:ClearAllPoints(); s[1]:SetPoint("TOPLEFT", wheelArea, "TOPLEFT", 0, 0); s[1]:SetPoint("BOTTOMRIGHT", wheelArea, "BOTTOM", -d, 0)
    s[2]:ClearAllPoints(); s[2]:SetPoint("TOPRIGHT", wheelArea, "TOPRIGHT", 0, 0); s[2]:SetPoint("BOTTOMLEFT", wheelArea, "BOTTOM", d, 0)
    s[3]:ClearAllPoints(); s[3]:SetPoint("TOPLEFT", wheelArea, "TOP", -d, 0); s[3]:SetPoint("BOTTOMRIGHT", wheelArea, "CENTER", d, d)
    s[4]:ClearAllPoints(); s[4]:SetPoint("TOPLEFT", wheelArea, "CENTER", -d, -d); s[4]:SetPoint("BOTTOMRIGHT", wheelArea, "BOTTOM", d, 0)
end
ns.UpdateWheelDeadzoneStrips = updateWheelDeadzoneStrips

local function createWheel()
    if wheelArea then return end
    wheelArea = CreateFrame("Frame", "BayzUIDruidFormsWheelArea", UIParent, "SecureFrameTemplate")
    wheelArea:SetSize(WHEEL_AREA, WHEEL_AREA)
    wheelArea:SetPoint("CENTER")
    wheelArea:EnableMouse(false)
    wheelArea:Hide()
    header:SetFrameRef("wheel", wheelArea)

    wheelArea.strips = {}
    for i = 1, 4 do
        local strip = CreateFrame("Frame", nil, wheelArea, "SecureHandlerEnterLeaveTemplate")
        strip:EnableMouse(true)
        if strip.SetMouseClickEnabled then strip:SetMouseClickEnabled(false) end
        strip:SetFrameRef("area", wheelArea)
        strip:SetAttribute("_onenter", [[ self:GetFrameRef("area"):SetAttribute("moved", true) ]])
        wheelArea.strips[i] = strip
    end
    updateWheelDeadzoneStrips(wheelDead())
    if type(SecureHandlerWrapScript) == "function" then
        pcall(SecureHandlerWrapScript, keyButton, "OnClick", header, WHEEL_SNIPPET)
    end
    if not wheelView then wheelView = buildWheelView() end
    wheelWatcher = CreateFrame("Frame")
    local function onWheelShow()
        wheelWatcher:SetScript("OnUpdate", watchWheel)
    end
    local function onWheelHide()
        stopWheelWatch()
    end
    if wheelArea.HookScript then
        wheelArea:HookScript("OnShow", onWheelShow)
        wheelArea:HookScript("OnHide", onWheelHide)
    else
        wheelArea:SetScript("OnShow", onWheelShow)
        wheelArea:SetScript("OnHide", onWheelHide)
    end
end

local function createButtons()
    if button then return end

    keyButton = CreateFrame("Button", ns.BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
    keyButton:SetSize(1, 1)
    keyButton:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)

    header = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    createWheel()

    button = CreateFrame("Button", "BayzUIDruidFormsBar", UIParent, "SecureActionButtonTemplate,BackdropTemplate")
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    ns.UIKit:ApplyBackdrop(button, 1, 0)
    button:SetBackdropColor(rgba(ns.Style.bgSecondary))
    button:SetBackdropBorderColor(rgba(ns.Style.border))
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 2, -2)
    button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local okCd, cd = pcall(CreateFrame, "Cooldown", nil, button, "CooldownFrameTemplate")
    if okCd and cd then
        cd:SetAllPoints(button.icon)
        if cd.SetDrawEdge then pcall(cd.SetDrawEdge, cd, false) end
        if cd.SetDrawBling then pcall(cd.SetDrawBling, cd, false) end
        button.cooldown = cd
    end

    local hl = button:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(button.icon)
    hl:SetColorTexture(1, 1, 1, 0.16)

    button.activeStrip = button:CreateTexture(nil, "OVERLAY")
    button.activeStrip:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    button.activeStrip:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -1)
    button.activeStrip:SetHeight(2)
    button.activeStrip:SetColorTexture(0.337, 0.784, 0.588, 0.95)
    button.activeStrip:Hide()

    button.hotkey = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
    button.hotkey:SetPoint("TOPRIGHT", -3, -3)
    applyOutline(button.hotkey)

    button.combat = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    button.combat:SetPoint("BOTTOMLEFT", 3, 3)
    applyOutline(button.combat)
    button.combat:SetTextColor(rgba(ns.Style.accent))

    button:SetScript("OnDragStart", function(self)
        if ns.InCombat() or (ns.db and ns.db.lockButton) or not IsControlKeyDown() then return end
        self.moving = true
        self:StartMoving()
    end)
    button:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self.moving = false
        if not ns.InCombat() then
            self:StopMovingOrSizing()
            local point, _, relPoint, x, y = self:GetPoint(1)
            if point and relPoint and type(x) == "number" and type(y) == "number" then
                local pos = { point, relPoint, math.floor(x + 0.5), math.floor(y + 0.5) }
                if ns.IsValidPos(pos) then ns.db.buttonPos = pos end
            end
        else
            ns.RunAfterCombat("dragStop_smartBtn", function()
                if button then
                    pcall(button.StopMovingOrSizing, button)
                    ns.ApplyButton()
                end
            end)
        end
        self.justMoved = true
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(0.2, function() self.justMoved = false end)
        else
            self.justMoved = false
        end
    end)
    button:SetScript("PreClick", function(self)
        if self.justMoved and not ns.InCombat() then self:SetAttribute("*type1", nil) end
    end)
    button:SetScript("PostClick", function(self, mouse)
        if self.justMoved and not ns.InCombat() then self:SetAttribute("*type1", "macro") end
        if mouse == "RightButton" and ns.ToggleQuickMenu then ns.ToggleQuickMenu(self) end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.TITLE, rgb(ns.Style.accent))
        local key = ns.GetBoundKey()
        local br, bg, bb = rgb(ns.Style.textBody)
        local ar, ag, ab = rgb(ns.Style.accent)
        GameTooltip:AddLine(key and string.format(ns:L("tipKey"), key) or ns:L("tipNoKey"), br, bg, bb, true)
        GameTooltip:AddLine(string.format(ns:L("tipCombat"), ns:L("form_" .. ns.CombatKind())), br, bg, bb, true)
        local sm = (ns.db and ns.db.shiftMode) or "safe"
        GameTooltip:AddLine(string.format(ns:L("tipShiftMode"), ns:L("shiftMode_" .. sm)), 0.72, 0.86, 0.96, true)
        local water, outdoor, indoor = placeKinds(ns.mountBlocked)
        GameTooltip:AddLine(string.format(ns:L("tipPlace"), kindLabel(water), kindLabel(outdoor), kindLabel(indoor)),
            0.75, 0.80, 0.85, true)
        local state = ns.CurrentState()
        if state ~= "caster" and state ~= "mount" then
            local curM, maxM = safePower(MANA_POWER), safePowerMax(MANA_POWER)
            if type(curM) == "number" and type(maxM) == "number" and maxM > 0 then
                local pct = math.floor(math.max(0, math.min(100, (curM / maxM) * 100)) + 0.5)
                GameTooltip:AddLine(string.format(ns:L("tipCasterMana"), curM, maxM, pct), 0.42, 0.74, 1.00, true)
            end
        end
        GameTooltip:AddLine(ns:L("tipMouse"), ar, ag, ab, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local dragCombatGuard = CreateFrame("Frame")
    pcall(dragCombatGuard.RegisterEvent, dragCombatGuard, "PLAYER_REGEN_DISABLED")
    dragCombatGuard:SetScript("OnEvent", function()
        if button and button.moving then
            button.moving = false
            ns.RunAfterCombat("dragStop_smartBtn", function()
                if button then
                    pcall(button.StopMovingOrSizing, button)
                    ns.ApplyButton()
                end
            end)
        end
    end)

    local elapsed = 0
    local lastIconTex, lastBorderMode, lastOom
    iconOnUpdate = function(self, dt)
        elapsed = elapsed + dt
        if elapsed < 0.15 then return end
        elapsed = 0
        local targetKind, tex = predictTarget()
        if tex ~= lastIconTex then
            lastIconTex = tex
            self.icon:SetTexture(tex)
        end
        local hasMana = ns.HasManaForForm(targetKind)
        local oom = (hasMana == false)
        if oom ~= lastOom then
            lastOom = oom
            if oom then
                self.icon:SetVertexColor(0.42, 0.62, 1.00, 1)
            else
                self.icon:SetVertexColor(1, 1, 1, 1)
            end
        end
        if self.cooldown then
            ns.ApplySpellCooldown(self.cooldown, spellIDOf(targetKind))
        end
        local state = ns.CurrentState()
        local inCombat = ns.InCombat()
        local borderMode = oom and "oom" or (inCombat and "combat" or (isForm(state) and "active" or "idle"))
        if self._dirtyBorder or borderMode ~= lastBorderMode then
            self._dirtyBorder = nil
            lastBorderMode = borderMode
            local alpha = math.max(30, math.min(100, tonumber(ns.db and ns.db.buttonAlpha) or 100)) / 100
            if borderMode == "oom" then
                self:SetBackdropBorderColor(0.30, 0.56, 0.94, math.max(0.85, alpha))
                if self.activeStrip then self.activeStrip:Hide() end
            elseif borderMode == "combat" then
                self:SetBackdropBorderColor(0.961, 0.604, 0.290, math.max(0.88, alpha))
                if self.activeStrip then
                    self.activeStrip:SetColorTexture(0.961, 0.604, 0.290, 0.95)
                    self.activeStrip:Show()
                end
            elseif borderMode == "active" then
                self:SetBackdropBorderColor(0.337, 0.784, 0.588, math.max(0.88, alpha))
                if self.activeStrip then
                    self.activeStrip:SetColorTexture(0.337, 0.784, 0.588, 0.95)
                    self.activeStrip:Show()
                end
            else
                local bd = ns.Style.border
                self:SetBackdropBorderColor(bd[1], bd[2], bd[3], (bd[4] or 1) * alpha)
                if self.activeStrip then self.activeStrip:Hide() end
            end
        end
    end
    button:SetScript("OnUpdate", iconOnUpdate)
end

-- Feral Energy (2s) & 5-Second-Rule Mana Regen Tick Mini-Bar (zero allocations in OnUpdate)
local ENERGY_TICK_SEC = 2.0
local FSR_DURATION_SEC = 5.0
local MANA_TICK_SEC = 2.0

local tickMode = nil
local lastEnergy = nil
local energyTickStart = 0
local lastMana = nil
local fsrEnd = 0
local manaTickStart = 0
local lastTickPhase = nil

function ns.ComputeTickProgress(mode, now, eStart, fsrUntil, mStart, curMana, maxMana)
    now = now or 0
    if mode == "energy" then
        local elapsed = now - (eStart or now)
        local frac = (elapsed % ENERGY_TICK_SEC) / ENERGY_TICK_SEC
        if frac < 0 then frac = frac + 1 end
        return true, frac, "energy"
    elseif mode == "mana" then
        if fsrUntil and now < fsrUntil then
            local left = fsrUntil - now
            local frac = left / FSR_DURATION_SEC
            if frac < 0 then frac = 0 elseif frac > 1 then frac = 1 end
            return true, frac, "fsr"
        end
        if type(curMana) == "number" and type(maxMana) == "number" and maxMana > 0 and curMana < maxMana then
            local elapsed = now - (mStart or now)
            local frac = (elapsed % MANA_TICK_SEC) / MANA_TICK_SEC
            if frac < 0 then frac = frac + 1 end
            return true, frac, "mana"
        end
        return false, 0, nil
    end
    return false, 0, nil
end

local function paintTickFill(fill, r, g, b, a)
    if not fill then return end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.FILL) == "string" and look.FILL ~= "" then
        if fill.__bzFillTex ~= look.FILL then
            fill:SetTexture(look.FILL)
            fill.__bzFillTex = look.FILL
        end
        fill:SetVertexColor(r, g, b, a or 0.95)
    else
        fill:SetColorTexture(r, g, b, a or 0.95)
    end
end

local function tickBarOnUpdate(self)
    local now = GetTime and GetTime() or 0
    local curM, maxM
    if tickMode == "mana" then
        curM = safePower(MANA_POWER)
        maxM = safePowerMax(MANA_POWER)
    end
    local active, frac, phase = ns.ComputeTickProgress(tickMode, now, energyTickStart, fsrEnd, manaTickStart, curM, maxM)
    if not active then
        self:SetScript("OnUpdate", nil)
        self:Hide()
        return
    end
    if phase ~= lastTickPhase then
        lastTickPhase = phase
        if phase == "energy" then
            paintTickFill(self.fill, 1.00, 0.85, 0.22, 0.95)
        elseif phase == "fsr" then
            paintTickFill(self.fill, 0.58, 0.45, 0.96, 0.95)
        else
            paintTickFill(self.fill, 0.24, 0.62, 1.00, 0.95)
        end
    end
    local w = self.innerW or 38
    local fillW = w * frac
    if fillW < 1 then fillW = 1 end
    self.fill:SetWidth(fillW)
    self.spark:ClearAllPoints()
    self.spark:SetPoint("LEFT", self.fill, "RIGHT", -1, 0)
end

local function syncTickMode()
    if not tickBar then return end
    local db = ns.db
    if not (db and db.showButton and db.showTickBar) then
        tickMode = nil
        tickBar:SetScript("OnUpdate", nil)
        tickBar:Hide()
        return
    end
    local state = ns.CurrentState()
    local now = GetTime and GetTime() or 0
    if state == "cat" then
        tickMode = "energy"
        local curE = safePower(ENERGY_POWER)
        if curE ~= nil then lastEnergy = curE end
        if energyTickStart == 0 then energyTickStart = now end
    elseif state == "caster" or state == "moonkin" then
        tickMode = "mana"
        local curM = safePower(MANA_POWER)
        if curM ~= nil then lastMana = curM end
        if manaTickStart == 0 then manaTickStart = now end
    else
        tickMode = nil
    end
    local curM, maxM
    if tickMode == "mana" then
        curM = safePower(MANA_POWER)
        maxM = safePowerMax(MANA_POWER)
    end
    local active = ns.ComputeTickProgress(tickMode, now, energyTickStart, fsrEnd, manaTickStart, curM, maxM)
    if active then
        tickBar:Show()
        tickBar:SetScript("OnUpdate", tickBarOnUpdate)
        tickBarOnUpdate(tickBar)
    else
        tickBar:SetScript("OnUpdate", nil)
        tickBar:Hide()
    end
end

local function createTickBar()
    if tickBar or not button then return end
    tickBar = CreateFrame("Frame", "BayzUIDruidFormsTickBar", button, "BackdropTemplate")
    tickBar:SetHeight(6)
    tickBar:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -2)
    tickBar:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -2)
    tickBar:EnableMouse(false)
    ns.UIKit:ApplyBackdrop(tickBar, 1, 0)
    tickBar:SetBackdropColor(0.04, 0.06, 0.08, 0.92)
    tickBar:SetBackdropBorderColor(rgba(ns.Style.border))

    local fill = tickBar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", tickBar, "TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", tickBar, "BOTTOMLEFT", 1, 1)
    fill:SetWidth(1)
    paintTickFill(fill, 1.00, 0.85, 0.22, 0.95)
    tickBar.fill = fill

    local spark = tickBar:CreateTexture(nil, "OVERLAY")
    spark:SetSize(2, 4)
    spark:SetColorTexture(1, 1, 1, 0.90)
    spark:SetPoint("LEFT", fill, "RIGHT", -1, 0)
    tickBar.spark = spark
    tickBar.innerW = math.max(10, (ns.db and ns.db.buttonSize or 40) - 2)
    tickBar:Hide()

    local ev = CreateFrame("Frame")
    for _, evName in ipairs({ "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD" }) do
        pcall(ev.RegisterEvent, ev, evName)
    end
    for _, evName in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT" }) do
        if type(ev.RegisterUnitEvent) == "function" then
            pcall(ev.RegisterUnitEvent, ev, evName, "player")
        else
            pcall(ev.RegisterEvent, ev, evName)
        end
    end
    ev:SetScript("OnEvent", function(_, event, unit, powerToken)
        local db = ns.db
        if not (db and db.showButton and db.showTickBar) then return end
        if event == "UPDATE_SHAPESHIFT_FORM" or event == "PLAYER_ENTERING_WORLD" then
            syncTickMode()
            return
        end
        if ns.IsSecret(unit) or unit ~= "player" then return end
        local now = GetTime and GetTime() or 0
        if not ns.IsSecret(powerToken) and (powerToken == "ENERGY" or tickMode == "energy") then
            local curE = safePower(ENERGY_POWER)
            if curE ~= nil then
                if lastEnergy ~= nil and curE > lastEnergy then
                    local diff = curE - lastEnergy
                    if diff >= 15 and diff <= 25 then
                        energyTickStart = now
                    end
                end
                lastEnergy = curE
            end
        end
        if not ns.IsSecret(powerToken) and (powerToken == "MANA" or tickMode == "mana") then
            local curM = safePower(MANA_POWER)
            if curM ~= nil then
                if lastMana ~= nil then
                    if curM < lastMana then
                        fsrEnd = now + FSR_DURATION_SEC
                        syncTickMode()
                    elseif curM > lastMana and now >= fsrEnd then
                        manaTickStart = now
                    end
                end
                lastMana = curM
            end
        end
    end)
    tickBar.eventFrame = ev
end

function ns.UpdateTickBarLayout()
    if not button then return end
    if not tickBar and ns.db and ns.db.showTickBar then
        createTickBar()
    end
    if tickBar then
        local alpha = math.max(30, math.min(100, tonumber(ns.db and ns.db.buttonAlpha) or 100)) / 100
        tickBar:SetAlpha(math.max(0.85, alpha))
        tickBar.innerW = math.max(10, (ns.db and ns.db.buttonSize or 40) - 2)
        syncTickMode()
    end
end

function ns.ChoiceRows()
    local modsOff = not ns.db.useModifiers
    return {
        { header = "secCombat" },
        { radio = "combatForm", choices = ns.COMBAT_CHOICES },
        { check = "combatReshift" },
        { radio = "shiftMode", prefix = "secShiftMode", choices = ns.SHIFT_MODES, labelPrefix = "short_shift_", alwaysAvail = true },
        { header = "secPlace" },
        { check = "useAquatic", need = "aquatic" },
        { radio = "outdoorForm", prefix = "outdoorPrefix", choices = ns.OUTDOOR_CHOICES },
        { check = "indoorCat" },
        { check = "combatPrep" },
        { check = "catProwl", need = "prowl" },
        { header = "secWheel" },
        { check = "useWheel" },
        { header = "secMods" },
        { check = "useModifiers" },
        { radio = "shiftForm", prefix = "modShift", choices = ns.MOD_CHOICES, off = modsOff },
        { radio = "ctrlForm", prefix = "modCtrl", choices = ns.MOD_CHOICES, off = modsOff },
    }
end

function ns.SettingChanged()
    ns.ApplyButton()
    if ns.RefreshFormBar then ns.RefreshFormBar() end
    if ns.RefreshManaBar then ns.RefreshManaBar() end
    if ns.RefreshOptions then ns.RefreshOptions() end
    if ns.RefreshQuickMenu then ns.RefreshQuickMenu() end
end

function ns.BuildChoiceWidgets(parent, fonts, boxSize)
    local widgets = {}
    for i, row in ipairs(ns.ChoiceRows()) do
        local w = {}
        if row.header then
            w.fs = parent:CreateFontString(nil, "OVERLAY", fonts.header)
            w.fs:SetJustifyH("LEFT")
        elseif row.check then
            local key = row.check
            w.choice = ns.UIKit:CreateChoice(parent, "check", fonts.text, boxSize)
            w.choice:SetScript("OnClick", function()
                ns.db[key] = not ns.db[key]
                ns.SettingChanged()
            end)
        else
            local key = row.radio
            if row.prefix then
                w.prefix = parent:CreateFontString(nil, "OVERLAY", fonts.text)
                w.prefix:SetJustifyH("LEFT")
            end
            w.choices = {}
            for j, kind in ipairs(row.choices) do
                local c = ns.UIKit:CreateChoice(parent, "radio", fonts.text, boxSize)
                c:SetScript("OnClick", function()
                    ns.db[key] = kind
                    ns.SettingChanged()
                end)
                w.choices[j] = c
            end
        end
        widgets[i] = w
    end
    return widgets
end

function ns.LayoutChoiceWidgets(parent, widgets, x, y, width, opts)
    local db, S = ns.db, ns.Style
    local top = y
    for i, row in ipairs(ns.ChoiceRows()) do
        local w = widgets[i]
        if row.header then
            if y ~= top then y = y - opts.sectionGap end
            w.fs:ClearAllPoints()
            w.fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x + (opts.headerX or 0), y)
            w.fs:SetText(ns:L(row.header))
            w.fs:SetTextColor(rgba(S.accent))
            if opts.line then
                if not w.line then
                    w.line = parent:CreateTexture(nil, "ARTWORK")
                    w.line:SetColorTexture(S.border[1], S.border[2], S.border[3], 0.85)
                    w.line:SetHeight(1)
                end
                w.line:ClearAllPoints()
                w.line:SetPoint("TOPLEFT", parent, "TOPLEFT", x + (opts.headerX or 0), y - 20)
                w.line:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + (opts.headerX or 0) + width, y - 20)
            end
            y = y - opts.headerH
        elseif row.check then
            local enabled = not row.off and (not row.need or ns.Available(row.need))
            w.choice:Set(ns.FormLabel(ns:L("opt_" .. row.check), row.need), db[row.check] and true or false, enabled)
            local _, h = w.choice:Layout(width)
            w.choice:ClearAllPoints()
            w.choice:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
            y = y - h - opts.gapY
        else
            local selected = row.radio == "combatForm" and ns.CombatKind() or db[row.radio]
            local lPrefix = row.labelPrefix or "form_"
            for j, kind in ipairs(row.choices) do
                local text = row.alwaysAvail and ns:L(lPrefix .. kind) or ns.FormLabel(ns:L(lPrefix .. kind), kind)
                local avail = row.alwaysAvail and true or ns.Available(kind)
                w.choices[j]:Set(text, selected == kind, not row.off and avail)
            end
            if w.prefix then
                w.prefix:SetText(ns:L(row.prefix))
                w.prefix:SetTextColor(rgba(row.off and S.disabled or S.textBody))
            end
            local h = ns.UIKit:FlowChoices(parent, w.prefix, w.choices, x, y, width, opts.gapX, opts.gapY)
            y = y - h - opts.gapY
        end
    end
    return top - y
end

local menu
local MENU_W = 270
local MENU_FONTS = { header = "GameFontNormalSmall", text = "GameFontHighlightSmall" }

local function buildMenu()
    menu = CreateFrame("Frame", "BayzUIDruidFormsMenu", UIParent, "BackdropTemplate")
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    ns.UIKit:ApplyBackdrop(menu, 1, 1)
    menu:SetBackdropColor(ns.Style.bgPrimary[1], ns.Style.bgPrimary[2], ns.Style.bgPrimary[3], 0.98)
    menu:SetBackdropBorderColor(rgba(ns.Style.accent))
    if ns.Skin then ns.Skin.Card(menu) end
    menu:SetWidth(MENU_W)
    local topAccent = menu:CreateTexture(nil, "ARTWORK")
    topAccent:SetPoint("TOPLEFT", menu, "TOPLEFT", 1, -1)
    topAccent:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -1, -1)
    topAccent:SetHeight(2)
    topAccent:SetColorTexture(rgba(ns.Style.accent))
    menu.topAccent = topAccent
    menu.headerLabel = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    menu.headerLabel:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -8)
    menu.headerLabel:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -10, -8)
    menu.headerLabel:SetJustifyH("LEFT")
    menu.headerLabel:SetWordWrap(false)
    menu.headerLabel:SetTextColor(rgba(ns.Style.accent))
    menu.headerLabel:SetText(ns.TITLE)
    applyOutline(menu.headerLabel)
    local headerLine = menu:CreateTexture(nil, "ARTWORK")
    headerLine:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -26)
    headerLine:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -8, -26)
    headerLine:SetHeight(1)
    headerLine:SetColorTexture(ns.Style.border[1], ns.Style.border[2], ns.Style.border[3], 0.65)
    menu.headerLine = headerLine
    menu.widgets = ns.BuildChoiceWidgets(menu, MENU_FONTS, 14)
    menu.more = menu:CreateFontString(nil, "OVERLAY", MENU_FONTS.header)
    menu.actions = {}
    for i, action in ipairs({ "setKey", "options" }) do
        local b = CreateFrame("Button", nil, menu)
        b:SetHeight(18)
        b.action = action
        b.hl = b:CreateTexture(nil, "BACKGROUND")
        b.hl:SetAllPoints()
        b.hl:SetColorTexture(ns.Style.accent[1], ns.Style.accent[2], ns.Style.accent[3], 0.16)
        b.hl:Hide()
        b.text = b:CreateFontString(nil, "OVERLAY", MENU_FONTS.text)
        b.text:SetPoint("LEFT", 6, 0)
        b.text:SetTextColor(rgba(ns.Style.textBody))
        b:SetScript("OnEnter", function(self)
            self.hl:SetColorTexture(ns.Style.accent[1], ns.Style.accent[2], ns.Style.accent[3], 0.16)
            self.hl:Show()
        end)
        b:SetScript("OnLeave", function(self)
            self.text:ClearAllPoints()
            self.text:SetPoint("LEFT", 6, 0)
            self.hl:Hide()
        end)
        b:SetScript("OnMouseDown", function(self)
            self.text:ClearAllPoints()
            self.text:SetPoint("LEFT", 7, -1)
            self.hl:SetColorTexture(ns.Style.accent[1], ns.Style.accent[2], ns.Style.accent[3], 0.28)
            self.hl:Show()
        end)
        b:SetScript("OnMouseUp", function(self)
            self.text:ClearAllPoints()
            self.text:SetPoint("LEFT", 6, 0)
            self.hl:SetColorTexture(ns.Style.accent[1], ns.Style.accent[2], ns.Style.accent[3], 0.16)
        end)
        b:SetScript("OnClick", function(self)
            menu:Hide()
            ns:OpenOptions()
            if self.action == "setKey" and ns.StartKeyCapture then ns.StartKeyCapture() end
        end)
        menu.actions[i] = b
    end
    menu.note = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    menu.note:SetPoint("BOTTOMLEFT", 10, 6)
    menu.note:SetWidth(MENU_W - 20)
    menu.note:SetJustifyH("LEFT")
    menu.note:SetTextColor(rgba(ns.Style.warning))
    if UISpecialFrames then tinsert(UISpecialFrames, "BayzUIDruidFormsMenu") end
    local menuWatch = CreateFrame("Frame")
    menuWatch:SetScript("OnEvent", function()
        if not (menu and menu:IsShown()) then return end
        if menu:IsMouseOver() or (button and button:IsMouseOver()) then return end
        menu:Hide()
    end)
    menu:SetScript("OnShow", function()
        pcall(menuWatch.RegisterEvent, menuWatch, "GLOBAL_MOUSE_DOWN")
    end)
    menu:SetScript("OnHide", function()
        pcall(menuWatch.UnregisterEvent, menuWatch, "GLOBAL_MOUSE_DOWN")
    end)
    menu:Hide()
end

function ns.RefreshQuickMenu()
    if not menu or not menu:IsShown() then return end
    if menu.headerLabel then menu.headerLabel:SetText(ns.TITLE) end
    local x, y = 12, -32
    local used = ns.LayoutChoiceWidgets(menu, menu.widgets, x, y, MENU_W - 24,
        { gapX = 8, gapY = 3, headerH = 16, sectionGap = 6, headerX = -4 })
    y = y - used - 6
    menu.more:ClearAllPoints()
    menu.more:SetPoint("TOPLEFT", x - 4, y)
    menu.more:SetText(ns:L("secMore"))
    menu.more:SetTextColor(rgba(ns.Style.accent))
    y = y - 16
    for _, b in ipairs(menu.actions) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", x - 6, y)
        b:SetPoint("TOPRIGHT", -6, y)
        b.text:SetText(ns:L("menu_" .. b.action))
        y = y - 18
    end
    local inCombat = ns.InCombat()
    menu.note:SetText(inCombat and ns:L("menuCombat") or "")
    menu:SetHeight(-y + 6 + (inCombat and 18 or 0))
end

function ns.ToggleQuickMenu(anchor)
    if not menu then buildMenu() end
    if menu:IsShown() then menu:Hide() return end
    menu:ClearAllPoints()

    local left, top, bottom = anchor:GetLeft(), anchor:GetTop(), anchor:GetBottom()
    local ratio = (anchor:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local uiH = UIParent:GetHeight() or 768
    if not (left and top and bottom) then
        menu:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    elseif (top + bottom) / 2 * ratio < uiH / 2 then
        menu:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * ratio, top * ratio + 4)
    else
        menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * ratio, bottom * ratio - 4)
    end
    menu:Show()
    ns.RefreshQuickMenu()
end

function ns.SetKey(key)
    ns.RunAfterCombat("binding", function()
        local name = ns.BindingName()
        local old = { GetBindingKey(name) }
        for _, oldKey in ipairs(old) do SetBinding(oldKey) end
        if key then SetBindingClick(key, ns.BUTTON_NAME, "LeftButton") end
        local set = type(GetCurrentBindingSet) == "function" and GetCurrentBindingSet() or 2
        pcall(SaveBindings, set)
        ns.ApplyButton()
        if ns.RefreshOptions then ns.RefreshOptions() end
    end)
end

function ns.Refresh(forceMount)
    if not ns.IsDruid() then return end
    ns.RunAfterCombat("scan", function()
        ns.ScanForms(forceMount)
        ns.ApplyButton()
        if ns.RefreshOptions then ns.RefreshOptions() end
    end)
end

function ns.ScheduleRefresh(forceMount)
    if forceMount then refreshNeedsMount = true end
    if refreshPending then return end
    if C_Timer and type(C_Timer.After) == "function" then
        refreshPending = true
        C_Timer.After(0.25, function()
            local needMount = refreshNeedsMount
            refreshPending, refreshNeedsMount = false, false
            if needMount then ns.InvalidateMountCache() end
            ns.Refresh(needMount)
        end)
    else
        local needMount = refreshNeedsMount
        refreshNeedsMount = false
        if needMount then ns.InvalidateMountCache() end
        ns.Refresh(needMount)
    end
end

local function registerDevAPI()
    local api = rawget(_G, "BayzUI_DevAPI")
    if type(api) ~= "table" then
        api = {}
        rawset(_G, "BayzUI_DevAPI", api)
    end
    if type(api.addons) ~= "table" then api.addons = {} end
    api.addons[ns.ADDON_NAME or "BayzUI-DruidForms"] = {
        api = 1,
        Windows = function()
            return {
                "BayzUIDruidFormsBar", "BayzUIDruidFormsConfig", "BayzUIDruidFormsMenu",
                "BayzUIDruidFormsWheelArea", "BayzUIDruidFormsManaBar", "BayzUIDruidFormsFormBar",
            }
        end,
        Slash = function() return { "BAYZUIDRUIDFORMS" } end,
        State = function()
            local macro = ns.db and ns.BuildMacro() or ""
            local learned = {}
            for k in pairs(ns.forms or {}) do learned[#learned + 1] = k end
            table.sort(learned)
            return {
                isDruid = ns.IsDruid(),
                formCount = ns.formCount or 0,
                learnedForms = learned,
                state = ns.CurrentState(),
                shiftMode = ns.db and ns.db.shiftMode or "safe",
                boundKey = ns.GetBoundKey(),
                buttonShown = ns.db and ns.db.showButton and true or false,
                buttonAlpha = ns.db and ns.db.buttonAlpha or 100,
                locked = ns.db and ns.db.lockButton and true or false,
                wheelEnabled = ns.db and ns.db.useWheel and true or false,
                wheelItems = #(ns.WheelItems()),
                wheelRadius = wheelRadius(),
                wheelDeadzone = wheelDead(),
                wheelHoldMs = ns.db and ns.db.wheelHoldDelay or 200,
                wheelOpacity = ns.db and ns.db.wheelOpacity or 90,
                mount = ns.mount and ns.mount.name or nil,
                mountBlocked = ns.mountBlocked and true or false,
                tickBarEnabled = ns.db and ns.db.showTickBar and true or false,
                manaBarEnabled = ns.db and ns.db.showManaBar and true or false,
                formBarEnabled = ns.db and ns.db.showFormBar and true or false,
                macroLength = #macro,
                inCombat = ns.InCombat(),
            }
        end,
    }
end
ns.RegisterDevAPI = registerDevAPI

function ns.Start()
    registerDevAPI()
    _G.BINDING_HEADER_BAYZUIDRUIDFORMS = ns.TITLE
    _G["BINDING_NAME_" .. ns.BindingName()] = ns:L("bindingName")
    if not ns.IsDruid() then return end

    ns.ScanForms(false)
    if ns.InitManaBar then ns.InitManaBar() end

    ns.RunAfterCombat("initSecure", function()
        createButtons()
        if ns.db and ns.db.showTickBar then createTickBar() end
        if ns.InitFormBar then ns.InitFormBar() end
        ns.Refresh(true)
    end)

    local events = CreateFrame("Frame")
    for _, event in ipairs({ "SPELLS_CHANGED", "UPDATE_SHAPESHIFT_FORMS", "LEARNED_SPELL_IN_TAB",
        "PLAYER_LEVEL_UP", "UPDATE_BINDINGS", "CVAR_UPDATE", "NEW_MOUNT_ADDED", "COMPANION_LEARNED" }) do
        pcall(events.RegisterEvent, events, event)
    end

    local MOUNT_EVENTS = { PLAYER_STARTED_MOVING = true, PLAYER_STOPPED_MOVING = true,
        MOUNT_JOURNAL_USABILITY_CHANGED = true, ZONE_CHANGED_NEW_AREA = true, ZONE_CHANGED = true,
        UPDATE_SHAPESHIFT_FORM = true, PLAYER_MOUNT_DISPLAY_CHANGED = true, PLAYER_REGEN_ENABLED = true,
        PLAYER_ALIVE = true, PLAYER_UNGHOST = true }
    for event in pairs(MOUNT_EVENTS) do pcall(events.RegisterEvent, events, event) end
    ns.moving = (type(IsPlayerMoving) == "function" and IsPlayerMoving()) and true or false
    events:SetScript("OnEvent", function(_, event, arg1)
        if MOUNT_EVENTS[event] then
            if event == "PLAYER_STARTED_MOVING" then
                ns.moving = true
            elseif event == "PLAYER_STOPPED_MOVING" then
                ns.moving = false
            end

            if event == "MOUNT_JOURNAL_USABILITY_CHANGED" and not ns.mount then
                ns.mountRetries = 0
                ns.mountScanWaiting = true
                ns.RetryMountScan(true)
            else
                ns.RetryMountScan()
            end
            ns.UpdateMountBlock()
            if ns.RefreshManaBar then ns.RefreshManaBar() end
            if ns.RefreshFormBarVisuals then ns.RefreshFormBarVisuals() end
        elseif event == "CVAR_UPDATE" then
            if not ns.IsSecret(arg1) and arg1 == "ActionButtonUseKeyDown" then
                ns.ApplyButton()
            end
        elseif event == "UPDATE_BINDINGS" then
            ns.ApplyButton()
        elseif event == "NEW_MOUNT_ADDED" or event == "COMPANION_LEARNED" then
            ns.ScheduleRefresh(true)
        else
            ns.ScheduleRefresh(false)
        end
    end)
    ns.UpdateMountBlock()

    if C_MountJournal and type(C_MountJournal.SetIsFavorite) == "function" and hooksecurefunc then
        pcall(hooksecurefunc, C_MountJournal, "SetIsFavorite", function()
            ns.ScheduleRefresh(true)
        end)
    end
end
