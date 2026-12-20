local _, ns = ...
local initDB = ns.InitDB
local points = { CENTER=true, TOP=true, BOTTOM=true, LEFT=true, RIGHT=true,
    TOPLEFT=true, TOPRIGHT=true, BOTTOMLEFT=true, BOTTOMRIGHT=true }
local function finite(value)
    return type(value) == "number" and math.abs(value) < math.huge
end

function ns:InitDB()
    local source = BayzUI_DruidFormsV2
    if type(source) == "table" and source.version == 2 then
        local db = type(BayzUI_DruidFormsDB) == "table" and BayzUI_DruidFormsDB or {}
        if not db.importedFormsV2 then
            for key, default in pairs(self.DEFAULTS) do
                local value = source[key]

                if type(value) == type(default)
                    and not ((key == "shiftForm" or key == "ctrlForm") and value == "caster") then
                    db[key] = value
                end
            end
            for from, to in pairs({buttonPos="buttonPos", place="cfgPoint"}) do
                local pos = source[from]
                if pos == nil then
                    db[to] = nil
                elseif type(pos) == "table" and points[pos[1]] and points[pos[2]]
                    and finite(pos[3]) and finite(pos[4]) then
                    db[to] = {pos[1], pos[2], pos[3], pos[4]}
                end
            end
            db.importedFormsV2 = true
            BayzUI_DruidFormsDB = db
        end
    end
    initDB(self)
end

local keys = {"bear", "cat", "aquatic", "travel", "moonkin", "caster"}
local buttons = {}
local condition = { aquatic = "[swimming] ", travel = "[outdoors] " }
local function updateRollbackButtons()
    if ns.InCombat and ns.InCombat() then
        if ns.RunAfterCombat then ns.RunAfterCombat("rollbackButtons", updateRollbackButtons) end
        return
    end
    for _, key in ipairs(keys) do
        local name = "BayzUIDruidForms_" .. key
        local button = buttons[key]
        if not button then
            button = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
            button:SetSize(1, 1)
            button:SetPoint("TOPLEFT")
            button:EnableMouse(false)
            button:RegisterForClicks("AnyDown", "AnyUp")
            button:SetAttribute("type1", "macro")
            buttons[key] = button
        end
        local text = ""
        local form = ns.forms[key]
        if key == "caster" then
            text = "/dismount [mounted]\n/cancelform [form]"
        elseif form and type(form.name) == "string" and not ns.IsSecret(form.name)
            and not form.name:find("[\r\n;%[%]]") then
            text = "/cast " .. (condition[key] or "") .. "!" .. form.name
        end
        button:SetAttribute("macrotext1", text)
        _G["BINDING_NAME_CLICK " .. name .. ":LeftButton"] = ns:L("form_" .. key)
    end
end

local scan = ns.ScanForms
function ns.ScanForms(...)
    scan(...)
    updateRollbackButtons()
end
