-- Ammo Swap: the bar, settings window, minimap button and addon compartment entry.

local ADDON, ns = ...
local ICON = "Interface\\Icons\\INV_Misc_Ammo_Arrow_02"
local EMPTY = "Interface\\Paperdoll\\UI-PaperDoll-Slot-Ammo"
local SIZE, GAP, LOW = 36, 4, 200

local GetIconByID = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount

---------------------------------------------------------------------------
-- Bar. Its buttons are secure, so it can't be moved, shown or hidden in combat.
---------------------------------------------------------------------------

local bar = ns.bar

local function StopMoving()
    bar:StopMovingOrSizing()
    local point, _, relPoint, x, y = bar:GetPoint(1)
    ns.DB().bar.pos = { point, relPoint, x, y }
end

local function BarTooltip(b)
    local index = b.index
    local id = ns.Best(index)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:SetText(ns.DB().sets[index].name)
    GameTooltip:AddLine(id and (ns.ItemName(id) .. " x" .. GetCount(id)) or "None that you can use.", 1, 1, 1)
    GameTooltip:AddLine("Right-click: settings. Shift-drag: move.", 0, 1, 0)
    GameTooltip:Show()
end

local function CreateBar()
    bar:SetSize(SIZE, SIZE)
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    for index, b in ipairs(ns.buttons) do
        b.index = index
        b:SetSize(SIZE, SIZE)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.glow = b:CreateTexture(nil, "OVERLAY")
        b.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        b.glow:SetBlendMode("ADD")
        b.glow:SetAllPoints()
        b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        b.count:SetPoint("BOTTOMRIGHT", -2, 2)
        b.key = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
        b.key:SetPoint("TOPRIGHT", -2, -2)
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function()
            if IsShiftKeyDown() and not InCombatLockdown() then bar:StartMoving() end
        end)
        b:SetScript("OnDragStop", StopMoving)
        b:SetScript("OnEnter", BarTooltip)
        b:SetScript("OnLeave", GameTooltip_Hide)
    end
    local pos = ns.DB().bar.pos
    bar:ClearAllPoints()
    if pos then
        bar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        bar:SetPoint("CENTER", 0, -160)
    end
end

-- Show the sets that have ammo in them. Only called out of combat.
function ns.LayoutBar()
    local shown = 0
    for index, b in ipairs(ns.buttons) do
        local empty = ns.IsEmpty(index)
        b:SetShown(not empty)
        if not empty then
            b:ClearAllPoints()
            b:SetPoint("LEFT", shown * (SIZE + GAP), 0)
            shown = shown + 1
        end
    end
    bar:SetWidth(math.max(shown, 1) * (SIZE + GAP) - GAP)
    bar:SetShown(shown > 0 and not ns.DB().bar.hide)
end

local function UpdateBar()
    for index, b in ipairs(ns.buttons) do
        if b.icon then
            local id = ns.Best(index)
            local show = id or select(2, next(ns.DB().sets[index].items))
            b.icon:SetTexture(show and GetIconByID(show) or EMPTY)
            b.icon:SetDesaturated(not id)
            local count = id and GetCount(id) or 0
            b.count:SetText(count)
            if count < LOW then b.count:SetTextColor(1, 0.3, 0.3) else b.count:SetTextColor(1, 1, 1) end
            -- Bright: on now. Dim: picked, waiting for the fight to end.
            b.glow:SetShown(index == ns.Current())
            b.glow:SetAlpha(id and id == ns.Worn() and 1 or 0.35)
            local key = ns.GetKey(index)
            b.key:SetText(key and GetBindingText(key, "KEY_", true) or "")
        end
    end
end

-- Big text in the middle of the screen for a few seconds.
local reminder

function ns.Remind(text)
    if not reminder then
        reminder = CreateFrame("Frame", nil, UIParent)
        reminder:SetSize(600, 40)
        reminder:SetPoint("CENTER", 0, 180)
        reminder:SetFrameStrata("HIGH")
        reminder.text = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        reminder.text:SetPoint("CENTER")
    end
    reminder.text:SetText(text)
    reminder:Show()
    local shownAt = GetTime()
    reminder.shownAt = shownAt
    C_Timer.After(6, function() if reminder.shownAt == shownAt then reminder:Hide() end end)
end

-- Bigger, red and with a sound, for when you can't shoot.
local alert

function ns.Alert(text, hint)
    if not alert then
        alert = CreateFrame("Frame", nil, UIParent)
        alert:SetSize(800, 90)
        alert:SetPoint("CENTER", 0, 260)
        alert:SetFrameStrata("HIGH")
        alert.text = alert:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        alert.text:SetFont(STANDARD_TEXT_FONT, 48, "THICKOUTLINE")
        alert.text:SetTextColor(1, 0.1, 0.1)
        alert.text:SetPoint("TOP")
        alert.hint = alert:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        alert.hint:SetPoint("TOP", alert.text, "BOTTOM", 0, -6)
    end
    alert.text:SetText(text)
    alert.hint:SetText(hint)
    alert:Show()
    PlaySound(SOUNDKIT.RAID_WARNING, "Master")
    local shownAt = GetTime()
    alert.shownAt = shownAt
    C_Timer.After(10, function() if alert.shownAt == shownAt then alert:Hide() end end)
end

function ns.HideAlert()
    if alert then alert:Hide() end
end

---------------------------------------------------------------------------
-- Settings window
---------------------------------------------------------------------------

local window, rows = nil, {}

local function Drop(b)
    local kind, id = GetCursorInfo()
    if kind ~= "item" then return end
    ClearCursor()
    ns.SetItem(b.index, b.slot, id)
end

local function CreateItemButton(row, index, slot)
    local b = CreateFrame("Button", nil, row)
    b:SetSize(34, 34)
    b.index, b.slot = index, slot
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnReceiveDrag", Drop)
    b:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then ns.SetItem(index, slot, nil) else Drop(self) end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.id then
            GameTooltip:SetHyperlink("item:" .. self.id)
            if not ns.Fits(self.id) then
                GameTooltip:AddLine("Doesn't fit your current weapon, so it's skipped.", 1, 0.3, 0.3)
            end
        else
            GameTooltip:SetText(slot == 1 and "First choice" or "Used if the ones before it run out")
        end
        GameTooltip:AddLine("Drag arrows or bullets here. Right-click to clear.", 0, 1, 0)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local listening  -- the key button waiting for a key press
local UpdateWindow

local function Listen(b)
    if listening then
        listening:EnableKeyboard(false)
        listening:EnableMouseWheel(false)
        listening:UnlockHighlight()
    end
    listening = b
    if b then
        b:EnableKeyboard(true)
        b:EnableMouseWheel(true)
        b:LockHighlight()
    end
    UpdateWindow()
end

local MODIFIER = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true }

local function KeyPressed(b, key)
    if listening ~= b or MODIFIER[key] then return end
    Listen(nil)
    if key == "ESCAPE" then return end
    if IsShiftKeyDown() then key = "SHIFT-" .. key end
    if IsControlKeyDown() then key = "CTRL-" .. key end
    if IsAltKeyDown() then key = "ALT-" .. key end
    ns.SetKey(b.index, key)
end

local function CreateKeyButton(row, index)
    local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    b:SetSize(100, 22)
    b.index = index
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self, mouse)
        local number = mouse == "MiddleButton" and "3" or mouse:match("^Button(%d+)$")
        if mouse == "RightButton" then
            Listen(nil)
            ns.SetKey(index, nil)
        elseif mouse == "LeftButton" then
            Listen(listening ~= self and self or nil)
        elseif number then
            KeyPressed(self, "BUTTON" .. number)
        end
    end)
    b:SetScript("OnKeyDown", KeyPressed)
    b:SetScript("OnMouseWheel", function(self, delta)
        KeyPressed(self, delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
    end)
    b:EnableKeyboard(false)
    b:EnableMouseWheel(false)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Key for this set")
        GameTooltip:AddLine("Click, then press a key. Escape cancels. Right-click to remove the key.", 0, 1, 0, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local function CreateRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(526, 40)
    row.name = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    row.name:SetSize(110, 20)
    row.name:SetPoint("LEFT", 8, 0)
    row.name:SetAutoFocus(false)
    row.name:SetMaxLetters(16)
    row.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    row.name:SetScript("OnEscapePressed", function(self)
        self:SetText(ns.DB().sets[index].name)
        self:ClearFocus()
    end)
    row.name:SetScript("OnEditFocusLost", function(self) ns.SetName(index, self:GetText()) end)
    row.items = {}
    for slot = 1, ns.NUM_ITEMS do
        row.items[slot] = CreateItemButton(row, index, slot)
        row.items[slot]:SetPoint("LEFT", 130 + (slot - 1) * 40, 0)
    end
    row.auto = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.auto:SetSize(150, 22)
    row.auto:SetPoint("LEFT", 262, 0)
    row.auto:SetScript("OnClick", function() ns.CycleAuto(index) end)
    row.key = CreateKeyButton(row, index)
    row.key:SetPoint("LEFT", 420, 0)
    return row
end

function UpdateWindow()
    if not window or not window:IsShown() then return end
    local db = ns.DB()
    window.auto:SetChecked(db.auto)
    window.bar:SetChecked(not db.bar.hide)
    window.minimap:SetChecked(not db.minimap.hide)
    for index, row in ipairs(rows) do
        local set = db.sets[index]
        if not row.name:HasFocus() then row.name:SetText(set.name) end
        row.auto:SetText(ns.AUTO_NAME[set.auto])
        row.auto:SetAlpha(db.auto and 1 or 0.5)
        local key = ns.GetKey(index)
        row.key:SetText(listening == row.key and "Press a key" or key and GetBindingText(key) or "Set key")
        for slot, b in ipairs(row.items) do
            b.id = set.items[slot]
            local have = not b.id or GetCount(b.id) > 0
            b.icon:SetTexture(b.id and GetIconByID(b.id) or EMPTY)
            b.icon:SetDesaturated(not have)
            b.icon:SetAlpha(have and 1 or 0.5)
        end
    end
    window.status:SetText(ns.Status())
end

function ns.OnChanged()
    UpdateBar()
    UpdateWindow()
end

local function CreateCheck(parent, label, x, onClick)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(24, 24)
    c:SetPoint("TOPLEFT", x, -30)
    local text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", c, "RIGHT", 2, 0)
    text:SetText(label)
    c:SetScript("OnClick", function(self) onClick(self:GetChecked()) end)
    return c
end

local function CreateWindow()
    local f = CreateFrame("Frame", "AmmoSwapFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(556, 326)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())  -- close with Escape

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOP", 0, -5)
    title:SetText("Ammo Swap")

    f.auto = CreateCheck(f, "Switch automatically", 12, ns.SetAuto)
    f.bar = CreateCheck(f, "Bar", 200, function(on) ns.SetBarShown(on) end)
    f.minimap = CreateCheck(f, "Minimap button", 280, function(on) ns.SetMinimapShown(on) end)

    for index = 1, ns.NUM_SETS do
        rows[index] = CreateRow(f, index)
        rows[index]:SetPoint("TOPLEFT", 14, -62 - (index - 1) * 42)
    end

    local help = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    help:SetPoint("BOTTOMLEFT", 16, 30)
    help:SetText("Click \"Set key\" and press a key to switch to that set with it.")
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.status:SetPoint("BOTTOMLEFT", 16, 14)

    f:SetScript("OnShow", UpdateWindow)
    f:SetScript("OnHide", function() Listen(nil) end)
    return f
end

function ns.ToggleWindow()
    window = window or CreateWindow()
    window:SetShown(not window:IsShown())
end

function ns.SetBarShown(shown)
    ns.DB().bar.hide = not shown
    if InCombatLockdown() then ns.Print("the bar changes when the fight ends.") end
    ns.Check()
end

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------

local minimapButton

local function PositionMinimapButton()
    local angle = math.rad(ns.DB().minimap.angle)
    local x, y = math.cos(angle), math.sin(angle)
    local radius = Minimap:GetWidth() / 2 + 5
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        local edge = math.max(math.abs(x), math.abs(y))
        x, y = x / edge, y / edge
    end
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", x * radius, y * radius)
end

local function DragMinimapButton()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    ns.DB().minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
    PositionMinimapButton()
end

local function ShowTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("Ammo Swap")
    GameTooltip:AddLine(ns.Status())
    GameTooltip:AddLine("Left-click: settings", 1, 1, 1)
    GameTooltip:AddLine("Right-click: show/hide the bar", 1, 1, 1)
    GameTooltip:Show()
end

local function HandleClick(mouse)
    if mouse == "RightButton" then ns.SetBarShown(ns.DB().bar.hide) else ns.ToggleWindow() end
end

local function CreateMinimapButton()
    local b = CreateFrame("Button", "AmmoSwapMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    b:SetScript("OnClick", function(_, mouse) HandleClick(mouse) end)
    b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragMinimapButton) end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", ShowTooltip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

function ns.SetMinimapShown(shown)
    ns.DB().minimap.hide = not shown
    minimapButton:SetShown(shown and true or false)
    UpdateWindow()
end

function ns.OnLogin()
    local db = ns.DB()
    db.minimap.angle = db.minimap.angle or 170
    minimapButton = CreateMinimapButton()
    PositionMinimapButton()
    minimapButton:SetShown(not db.minimap.hide)
    CreateBar()
end

function AmmoSwap_OnAddonCompartmentClick(_, mouse) HandleClick(mouse) end
function AmmoSwap_OnAddonCompartmentEnter(_, button) ShowTooltip(button) end
function AmmoSwap_OnAddonCompartmentLeave() GameTooltip:Hide() end
