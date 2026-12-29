-- Ammo Swap
-- Ammo sets for hunters: a standard set and special sets for bosses, dungeons,
-- PvP or anything else, picked with a key, a click or automatically.
--
-- How it works:
--   Each set lists up to three kinds of ammo, best first. The first one you
--   have, and that fits your weapon, is used.
--   Every set has a secure button that does "/equip", like a macro. Addons can't
--   swap gear by themselves in combat, but a key press can. If the game refuses
--   anyway, the swap is done when the fight ends.
--   Ammo is only changed when the set, the situation or your supply changes, so
--   ammo you put on yourself is left alone.

local ADDON, ns = ...

local AMMO, RANGED = INVSLOT_AMMO or 0, INVSLOT_RANGED or 18
local NUM_SETS, NUM_ITEMS = 5, 3
local BUTTON_PREFIX = "AmmoSwapButton"
local RETRY_DELAY, MAX_TRIES = 0.5, 12
local ARROW, BULLET = 2, 3                               -- projectile subclasses
local AMMO_FOR_WEAPON = { [2] = ARROW, [18] = ARROW, [3] = BULLET }  -- bow, crossbow, gun
ns.NUM_SETS, ns.NUM_ITEMS, ns.BUTTON_PREFIX = NUM_SETS, NUM_ITEMS, BUTTON_PREFIX

-- When a set is used by itself. Checked in this order.
ns.AUTO = { "pvp", "boss", "dungeon" }
ns.AUTO_NAME = {
    none = "Only when picked", pvp = "In battlegrounds",
    boss = "Targeting a boss", dungeon = "In dungeons, raids",
}

local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local EquipByName = (C_Item and C_Item.EquipItemByName) or EquipItemByName

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffabd473AmmoSwap:|r " .. msg)
end

local function DB()
    AmmoSwapDB = AmmoSwapDB or {}
    local db = AmmoSwapDB
    if db.auto == nil then db.auto = true end
    if not db.sets then
        db.sets = {
            { name = "Standard", auto = "none", items = {} },
            { name = "Bosses", auto = "boss", items = {} },
            { name = "Dungeons", auto = "dungeon", items = {} },
            { name = "PvP", auto = "pvp", items = {} },
            { name = "Extra", auto = "none", items = {} },
        }
    end
    db.chosen = db.chosen or 1
    local _, class = UnitClass("player")
    db.bar = db.bar or { hide = class ~= "HUNTER" }
    db.minimap = db.minimap or { hide = class ~= "HUNTER" }
    return db
end

local function ItemName(id)
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    return name or ("item " .. id)
end

---------------------------------------------------------------------------
-- Which ammo
---------------------------------------------------------------------------

local function Worn()
    return GetInventoryItemID("player", AMMO)
end
ns.Worn = Worn

local function Fits(id)
    local weapon = GetInventoryItemID("player", RANGED)
    local need = weapon and AMMO_FOR_WEAPON[select(7, GetInstant(weapon)) or 0]
    return not need or select(7, GetInstant(id)) == need
end

-- First ammo in the set that you have and that fits your weapon.
local function Best(index)
    local set = DB().sets[index]
    for i = 1, NUM_ITEMS do
        local id = set.items[i]
        if id and (GetCount(id) or 0) > 0 and Fits(id) then return id end
    end
end
ns.Best, ns.Fits = Best, Fits

function ns.IsEmpty(index) return next(DB().sets[index].items) == nil end

---------------------------------------------------------------------------
-- Situations
---------------------------------------------------------------------------

-- Many dungeon bosses are plain elites with a normal level, and the game hides
-- who they are from addons. Those are only noticed when the fight starts.
local fighting = false  -- between ENCOUNTER_START and ENCOUNTER_END

local function IsBoss(unit)
    return UnitIsBossMob(unit) or UnitClassification(unit) == "worldboss" or UnitLevel(unit) == -1
end

local function Applies(auto)
    local _, kind = IsInInstance()
    if auto == "pvp" then return kind == "pvp" or kind == "arena" end
    if auto == "dungeon" then return kind == "party" or kind == "raid" end
    if auto == "boss" then
        return fighting or (UnitExists("target") and UnitCanAttack("player", "target")
            and not UnitIsDead("target") and IsBoss("target"))
    end
    return false
end

-- The set that should be used by itself right now, if any.
local function Situation()
    local db = DB()
    if not db.auto then return nil end
    for _, auto in ipairs(ns.AUTO) do
        if Applies(auto) then
            for index, set in ipairs(db.sets) do
                if set.auto == auto and Best(index) then return index end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Swapping
---------------------------------------------------------------------------

local ready = false
local situation            -- set index from the last look, nil if none
local current              -- set in use
local settled              -- ammo we've already put on, or given up on
local tries, retryQueued = 0, false
local buttons = {}
local loaded = {}          -- ammo each button equips; can't change in combat
ns.buttons = buttons
local Evaluate

function ns.Current() return current or DB().chosen end

local function Changed()
    if ns.OnChanged then ns.OnChanged() end
end

local function Retry()
    if retryQueued then return end
    retryQueued = true
    C_Timer.After(RETRY_DELAY, function()
        retryQueued = false
        Evaluate()
    end)
end

-- Point the secure buttons at the right ammo. Not allowed in combat.
local function RefreshButtons()
    if InCombatLockdown() then return end  -- done again when the fight ends
    for index, b in ipairs(buttons) do
        local id = Best(index)
        loaded[index] = id
        b:SetAttribute("macrotext1", id and ("/equip item:" .. id) or "")
    end
    if ns.LayoutBar then ns.LayoutBar() end
end

function Evaluate()
    if not ready then return end
    if InCombatLockdown() or UnitIsDeadOrGhost("player") then return Changed() end

    local now = Situation()
    if now ~= situation or not current then
        situation = now
        current = now or DB().chosen
        settled, tries = nil, 0
    end

    local want = Best(current)
    if want and want ~= settled then
        if Worn() == want then
            settled = want
        elseif tries >= MAX_TRIES then
            settled = want
            Print("couldn't equip " .. ItemName(want) .. ".")
        else
            if not CursorHasItem() then  -- you may be moving something
                tries = tries + 1
                EquipByName(want)
            end
            Retry()
        end
    end
    Changed()
end

local function Check()
    RefreshButtons()
    Evaluate()
end
ns.Check = Check

-- A set was picked by key or click. The button's /equip has already run.
local function Pick(index)
    local db = DB()
    if not Best(index) then
        Print(ns.IsEmpty(index) and (db.sets[index].name .. " is empty. Add ammo to it with /ammo.")
            or ("you have none of the ammo in " .. db.sets[index].name .. " that fits your weapon."))
        return
    end
    current = index
    -- During a boss or dungeon the pick only lasts until that's over.
    if not situation then db.chosen = index end
    settled, tries = nil, 0
    Changed()
    C_Timer.After(0.4, function()
        if InCombatLockdown() and current == index and Best(index) and Worn() ~= Best(index) then
            Print(db.sets[index].name .. " will be equipped when the fight ends.")
        end
        Evaluate()
    end)
end
ns.Pick = Pick

local function HowToPick(index)
    local key = ns.GetKey(index)
    return (key and "Press " .. GetBindingText(key) or "Click the bar") .. " for " .. DB().sets[index].name
end

-- A boss fight started. We can't swap in combat, but a key press can.
-- Setting the situation here means a pick only lasts for this fight.
local function FightStarted()
    fighting = true
    local index = Situation()
    if not index or DB().sets[index].auto ~= "boss" then return end
    situation = index
    if Worn() ~= Best(index) and ns.Remind then
        ns.Remind("Boss! " .. HowToPick(index))
    end
end

---------------------------------------------------------------------------
-- Out of ammo
---------------------------------------------------------------------------

local out, outQueued = false, false

local function IsOut()
    local _, class = UnitClass("player")
    local weapon = GetInventoryItemID("player", RANGED)
    if class ~= "HUNTER" or not weapon or not AMMO_FOR_WEAPON[select(7, GetInstant(weapon)) or 0] then
        return false
    end
    local worn = Worn()
    return not worn or (GetCount(worn) or 0) == 0
end

-- What you can do about it. In combat a button still equips what it was given
-- before the fight, so only suggest sets whose ammo you haven't run out of.
local function OutHint()
    local onBar
    for index in ipairs(buttons) do
        local id = loaded[index]
        if id and (GetCount(id) or 0) > 0 and Fits(id) then
            if ns.GetKey(index) then return HowToPick(index) end
            onBar = onBar or index
        end
    end
    if onBar and not DB().bar.hide then return HowToPick(onBar) end
    for index in ipairs(buttons) do
        local id = Best(index)
        if id then return "Right-click " .. ItemName(id) .. " in your bags" end
    end
    return "Nothing left in your sets"
end

function ns.ShowOutAlert() ns.Alert("OUT OF AMMO!", OutHint()) end

-- The slot can be empty for a moment during a swap, so look a little later.
local function CheckOut()
    if outQueued then return end
    outQueued = true
    C_Timer.After(0.3, function()
        outQueued = false
        if not ready or UnitIsDeadOrGhost("player") then return end
        local was = out
        out = IsOut()
        if not out then
            if was then ns.HideAlert() end
        elseif not InCombatLockdown() and Best(ns.Current()) then
            out = false  -- being swapped right now
        elseif not was then
            ns.ShowOutAlert()
        end
    end)
end

---------------------------------------------------------------------------
-- Secure buttons (shown as the bar, see UI.lua)
---------------------------------------------------------------------------

ns.bar = CreateFrame("Frame", "AmmoSwapBar", UIParent)
for index = 1, NUM_SETS do
    local b = CreateFrame("Button", BUTTON_PREFIX .. index, ns.bar, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type1", "macro")
    b:SetScript("PostClick", function(_, mouse, down)
        if down then return end  -- clicks arrive for both press and release
        if mouse == "RightButton" then ns.ToggleWindow() elseif mouse == "LeftButton" then Pick(index) end
    end)
    buttons[index] = b
end

-- Keys are set in our own window. Listing them in the game's Keybindings page
-- (Bindings.xml and BINDING_NAME_ globals) taints that page, and its
-- push-to-talk row then fails with ADDON_ACTION_FORBIDDEN.
local function Command(index) return "CLICK " .. BUTTON_PREFIX .. index .. ":LeftButton" end

function ns.GetKey(index) return (GetBindingKey(Command(index))) end

-- key = nil removes the set's key.
function ns.SetKey(index, key)
    if InCombatLockdown() then return Print("keys can't be changed in combat.") end
    local command = Command(index)
    local old = key and GetBindingAction(key) or ""
    for _, k in ipairs({ GetBindingKey(command) }) do SetBinding(k) end
    if key then
        if not SetBindingClick(key, BUTTON_PREFIX .. index, "LeftButton") then
            Print("couldn't use " .. key .. ".")
        elseif old ~= "" and old ~= command then
            Print(key .. " was used for " .. (_G["BINDING_NAME_" .. old] or old) .. ". It now picks "
                .. DB().sets[index].name .. ".")
        end
    end
    SaveBindings(GetCurrentBindingSet())
    Changed()
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------

ns.DB, ns.Print, ns.ItemName = DB, Print, ItemName

local function SettingsChanged()
    situation, current, settled, tries = nil, nil, nil, 0
    Check()
end

-- item = nil empties the slot. Returns false if it isn't ammo.
function ns.SetItem(index, slot, item)
    local items = DB().sets[index].items
    local id
    if item then
        local itemID, _, _, loc = GetInstant(item)
        id = itemID
        if loc ~= "INVTYPE_AMMO" then
            Print("only arrows and bullets go in a set.")
            return false
        end
        for i = 1, NUM_ITEMS do
            if items[i] == id then items[i] = nil end
        end
    end
    items[slot] = id
    SettingsChanged()
    return true
end

function ns.SetName(index, name)
    name = (name or ""):match("^%s*(.-)%s*$")
    if name ~= "" then DB().sets[index].name = name end
    Changed()
end

function ns.CycleAuto(index)
    local set, order = DB().sets[index], { "none", unpack(ns.AUTO) }
    for i, auto in ipairs(order) do
        if auto == set.auto then set.auto = order[i % #order + 1] break end
    end
    SettingsChanged()
end

function ns.SetAuto(on)
    DB().auto = on and true or false
    SettingsChanged()
end

function ns.Status()
    local worn = Worn()
    local text = "Using " .. DB().sets[ns.Current()].name
    if worn then text = text .. ": " .. ItemName(worn) .. " x" .. (GetCount(worn) or 0) end
    if situation and situation == current then text = text .. " (automatic)" end
    return text
end

SLASH_AMMOSWAP1 = "/ammo"
SLASH_AMMOSWAP2 = "/ammoswap"
SlashCmdList.AMMOSWAP = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "" then
        ns.ToggleWindow()
    elseif cmd == "bar" then
        ns.SetBarShown(DB().bar.hide)
    elseif cmd == "minimap" then
        ns.SetMinimapShown(DB().minimap.hide)
    elseif cmd == "auto" then
        ns.SetAuto(not DB().auto)
        Print("automatic switching is " .. (DB().auto and "on." or "off."))
    elseif cmd == "alert" then
        ns.ShowOutAlert()
    elseif cmd == "status" then
        Print(ns.Status())
        Print(("ammo slot: %s, weapon: %s, wanted: %s"):format(tostring(Worn()),
            tostring(GetInventoryItemID("player", RANGED)), tostring(Best(ns.Current()))))
        if UnitExists("target") then
            Print(("target: boss %s, type %s, level %s"):format(IsBoss("target") and "yes" or "no",
                tostring(UnitClassification("target")), tostring(UnitLevel("target"))))
        end
    else
        for index, set in ipairs(DB().sets) do
            if cmd == tostring(index) or cmd == set.name:lower() then return Pick(index) end
        end
        Print("/ammo - open the settings window")
        Print("/ammo <set name or number> - use a set")
        Print("/ammo auto | bar | minimap | status")
        Print("/ammo alert - see what running out of ammo looks like")
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
for _, event in ipairs({
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
    "PLAYER_TARGET_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_ALIVE", "PLAYER_UNGHOST", "UPDATE_BINDINGS", "ENCOUNTER_START", "ENCOUNTER_END",
}) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        DB()
        if ns.OnLogin then ns.OnLogin() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(1.5, function()  -- let bags and equipment load
            ready = true
            fighting = C_InstanceEncounter.IsEncounterInProgress()
            Check()
            CheckOut()
        end)
    elseif event == "PLAYER_REGEN_DISABLED" then
        out = false  -- say it again if you start a fight without ammo
        CheckOut()
        Changed()
    elseif event == "UPDATE_BINDINGS" then
        Changed()
    elseif event == "ENCOUNTER_START" then
        FightStarted()
    elseif event == "ENCOUNTER_END" then
        fighting = false
        Evaluate()
    elseif event == "PLAYER_TARGET_CHANGED" then
        Evaluate()
    elseif ready then
        if event == "PLAYER_REGEN_ENABLED" then tries = 0 end
        Check()
        CheckOut()
    end
end)
