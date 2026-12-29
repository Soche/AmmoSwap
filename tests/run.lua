-- Runs the addon against a small fake game client: lua5.1 tests/run.lua
local keyButtons = {}
local now, timers, chat, W, handler = 0, {}, {}, nil, nil
local ROUGH, JAGGED, SWIFT, SHOT, BOW, GUN, ROCK = 2512, 11285, 274387, 2516, 900, 901, 950
local INFO = { [ROUGH]={"INVTYPE_AMMO",6,2},[JAGGED]={"INVTYPE_AMMO",6,2},[SWIFT]={"INVTYPE_AMMO",6,2},[SHOT]={"INVTYPE_AMMO",6,3},
  [BOW]={"INVTYPE_RANGED",2,2},[GUN]={"INVTYPE_RANGEDRIGHT",2,3},[ROCK]={"",7,0} }
tinsert, UISpecialFrames, SlashCmdList = table.insert, {}, {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat+1] = m end }
C_Timer = { After = function(d, f) timers[#timers+1] = { now + d, f } end }
GetTime = function() return now end
SOUNDKIT, PlaySound = { RAID_WARNING = 8959 }, function(id) assert(id) end
local SECURE = { SetAttribute=1, Show=1, Hide=1, SetShown=1, SetPoint=1, ClearAllPoints=1, SetWidth=1, SetSize=1, StartMoving=1 }
local function Obj(secure) return setmetatable({ s = {}, a = {} }, { __index = function(_, k)
  if secure and SECURE[k] and W and W.combat then error("blocked in combat: " .. k, 2) end
  if k == "SetScript" then return function(o, e, f) o.s[e] = f if e == "OnEvent" then handler = f end end end
  if k == "SetAttribute" then return function(o, n, v) o.a[n] = v end end
  if k == "CreateTexture" or k == "CreateFontString" then return function() return Obj() end end
  if k == "SetText" then return function(o, t) o.text = t end end
  if k == "GetText" then return function(o) return o.text end end
  if k == "GetWidth" then return function() return 140 end end
  if k == "GetName" then return function() return "f" end end
  if k == "HasFocus" then return function() return false end end
  if k == "IsShown" then return function(o) return o.shown end end
  if k == "SetShown" then return function(o, v) assert(type(v) == "boolean"); o.shown = v if v and o.s.OnShow then o.s.OnShow(o) end end end
  if k == "Hide" then return function(o) o.shown = false end end
  if type(k) == "string" and k:match("^%u") then return function() end end
end }) end
CreateFrame = function(_, name, _, tpl) local o = Obj(name == "AmmoSwapBar" or (tpl or ""):match("Secure")); if name then _G[name] = o end if tpl == "UIPanelButtonTemplate" then keyButtons[#keyButtons+1] = o end return o end
UIParent, Minimap, GameTooltip, GameTooltip_Hide = Obj(), Obj(), Obj(), function() end
local keys, saved, mods = {}, 0, {}
GetBindingKey = function(c) local r = {} for k, v in pairs(keys) do if v == c then r[#r+1] = k end end return unpack(r) end
GetBindingText, GetBindingAction = function(k) return k end, function(k) return keys[k] or "" end
SetBinding = function(k, c) assert(not W.combat); keys[k] = c return true end
SetBindingClick = function(k, b, m) assert(not W.combat); keys[k] = "CLICK " .. b .. ":" .. m return true end
SaveBindings, GetCurrentBindingSet = function(s) assert(s == 1); saved = saved + 1 end, function() return 1 end
IsShiftKeyDown, IsControlKeyDown, IsAltKeyDown = function() return mods.s end, function() return mods.c end, function() return mods.a end

InCombatLockdown = function() return W.combat end
UnitIsDeadOrGhost = function() return W.dead end
UnitClass = function() return W.class, W.class end
UnitExists = function() return W.target ~= nil end
UnitCanAttack = function() return true end
UnitIsDead = function() return W.target.dead end
UnitClassification = function() return W.target.boss and "worldboss" or "normal" end
C_InstanceEncounter = { IsEncounterInProgress = function() return false end }
UnitIsBossMob = function() return W.target.mob or false end
UnitLevel = function() return W.target.level or 60 end
IsInInstance = function() return W.inst ~= nil, W.inst or "none" end
CursorHasItem = function() return W.dragging end
GetInventoryItemID = function(_, s) if s == 0 then return W.worn elseif s == 18 then return W.weapon end end
local equips = 0
local function land(id) if (W.bags[id] or 0) > 0 and not W.refuse then equips = equips + 1; C_Timer.After(0.1, function() W.worn = id end) end end
C_Item = { GetItemInfoInstant = function(i) i = tonumber(i) or tonumber(tostring(i):match("item:(%d+)")); local x = INFO[i]; return i, "", "", x[1], 1, x[2], x[3] end,
  GetItemCount = function(i) return W.bags[i] or 0 end, GetItemIconByID = function() return 1 end, GetItemNameByID = function(i) return "Item" .. i end,
  EquipItemByName = function(i) if W.combat then error("addon equip in combat") end land(i) end }
local function run(t) local stop = now + t while true do local best
  for i, x in ipairs(timers) do if x[1] <= stop and (not best or x[1] < timers[best][1]) then best = i end end
  if not best then break end local x = table.remove(timers, best); now = x[1]; x[2]() end now = stop end
local function ev(e) handler(nil, e); run(8) end
local ns
local function load_() timers, ns = {}, {} for _, f in ipairs({ "AmmoSwap.lua", "UI.lua" }) do assert(loadfile(f))("AmmoSwap", ns) end ev("PLAYER_LOGIN"); ev("PLAYER_ENTERING_WORLD") end
local function fresh() AmmoSwapDB = nil; chat = {}; W = { class = "HUNTER", weapon = BOW, worn = ROUGH, bags = { [ROUGH]=1000, [JAGGED]=1000, [SWIFT]=400, [SHOT]=100 } }
  load_(); ns.SetItem(1, 1, JAGGED); ns.SetItem(1, 2, ROUGH); ns.SetItem(2, 1, SWIFT); ns.SetItem(4, 1, ROUGH); run(8) equips = 0 end
-- press a key or click: the secure macro runs, then PostClick
local function press(i, blocked) local b = _G["AmmoSwapButton" .. i]; b.s.PostClick(b, "LeftButton", true)
  local id = (b.a.macrotext1 or ""):match("^/equip item:(%d+)$"); if id and not blocked then land(tonumber(id)) end
  b.s.PostClick(b, "LeftButton", false); run(3) end
local pass, fail = 0, 0
local function ok(what, c) if c then pass = pass + 1 else fail = fail + 1 print("FAIL " .. what, W.worn, chat[#chat]) end end
local function worn(what, id) ok(what, W.worn == id) end

fresh(); worn("standard set goes on", JAGGED); ok("bar shown", AmmoSwapBar.shown); ok("empty set hidden", not AmmoSwapButton3.shown and AmmoSwapButton2.shown)
press(2); worn("pick bosses", SWIFT); ok("one equip", equips == 1); ok("remembered", AmmoSwapDB.chosen == 2); press(1); worn("back", JAGGED)
load_(); worn("after reload", JAGGED)
-- combat
W.combat = true; press(2); worn("in combat by key", SWIFT); ok("quiet", #chat == 0); press(1, true); worn("refused in combat", SWIFT); ok("says so", (chat[1] or ""):match("when the fight ends")); W.combat = false; ev("PLAYER_REGEN_ENABLED"); worn("after the fight", JAGGED)
fresh(); W.combat = true; W.bags[JAGGED] = 0; ev("BAG_UPDATE_DELAYED"); W.combat = false; ev("PLAYER_REGEN_ENABLED"); worn("ran out: next in set", ROUGH); W.bags[JAGGED] = 200; ev("BAG_UPDATE_DELAYED"); worn("restocked", JAGGED)
-- automatic
fresh(); W.target = { boss = true }; ev("PLAYER_TARGET_CHANGED"); worn("boss targeted", SWIFT); W.combat = true; W.target = nil; ev("PLAYER_TARGET_CHANGED"); worn("stays in the fight", SWIFT); W.combat = false; ev("PLAYER_REGEN_ENABLED"); worn("standard after", JAGGED); ok("choice kept", AmmoSwapDB.chosen == 1)
W.target = { level = -1 }; ev("PLAYER_TARGET_CHANGED"); worn("skull level", SWIFT); press(1); worn("override", JAGGED); ev("BAG_UPDATE_DELAYED"); worn("override holds", JAGGED); W.target = nil; ev("PLAYER_TARGET_CHANGED"); W.target = { boss = true }; ev("PLAYER_TARGET_CHANGED"); worn("next boss again", SWIFT)
W.target = { boss = true, dead = true }; ev("PLAYER_TARGET_CHANGED"); worn("dead boss", JAGGED); W.inst = "pvp"; W.target = nil; ev("PLAYER_ENTERING_WORLD"); worn("battleground", ROUGH); W.inst = "party"; ev("PLAYER_ENTERING_WORLD"); worn("dungeon set empty", JAGGED)
ns.SetItem(3, 1, SWIFT); run(8); worn("dungeon", SWIFT); ns.SetAuto(false); run(8); worn("auto off", JAGGED)
fresh(); W.target = { boss = true }; ev("PLAYER_TARGET_CHANGED"); press(4); worn("other pick at a boss", ROUGH); W.target = nil; ev("PLAYER_TARGET_CHANGED"); worn("only lasts for the boss", JAGGED)
fresh(); ns.SetItem(3, 1, ROUGH); W.inst = "party"; ev("PLAYER_ENTERING_WORLD"); worn("dungeon ammo", ROUGH); W.target = { level = 20 }; ev("PLAYER_TARGET_CHANGED"); worn("dungeon trash", ROUGH)
W.target = { mob = true, level = 20 }; ev("PLAYER_TARGET_CHANGED"); worn("dungeon boss with a normal level", SWIFT); SlashCmdList.AMMOSWAP("status"); ok("status names the boss", chat[#chat]:match("boss yes")); W.target.dead = true; ev("PLAYER_REGEN_ENABLED"); worn("dungeon ammo after the boss", ROUGH)
-- boss fight that's only noticed when it starts
fresh(); ns.SetItem(3, 1, ROUGH); W.inst = "party"; ev("PLAYER_ENTERING_WORLD"); keys["SHIFT-S"] = "CLICK AmmoSwapButton2:LeftButton"
local said; local remind = ns.Remind; ns.Remind = function(m) said = m; remind(m) end
W.combat = true; W.target = { level = 20 }; ev("ENCOUNTER_START"); ok("reminds with the key", said == "Boss! Press SHIFT-S for Bosses"); worn("no swap by itself", ROUGH)
press(2); worn("key in the boss fight", SWIFT); W.combat = false; ev("PLAYER_REGEN_ENABLED"); worn("fight not over yet", SWIFT); ev("ENCOUNTER_END"); worn("dungeon ammo back", ROUGH); ok("choice untouched", AmmoSwapDB.chosen == 1)
said = nil; press(2); W.combat = true; ev("ENCOUNTER_START"); ok("quiet if already on", said == nil); ev("ENCOUNTER_END"); worn("still in combat", SWIFT); W.combat = false; ev("PLAYER_REGEN_ENABLED"); worn("back after an early pick", ROUGH)
ns.SetAuto(false); run(8); W.combat = true; ev("ENCOUNTER_START"); ok("quiet with auto off", said == nil); ev("ENCOUNTER_END"); W.combat = false; ns.SetAuto(true); ns.SetItem(2, 1, nil); W.combat = true; ev("ENCOUNTER_START"); ok("quiet with no boss ammo", said == nil); ev("ENCOUNTER_END"); W.combat = false; keys = {}
-- out of ammo
local alerts, hint, shown = 0, nil, false; local function watch() alerts, hint, shown = 0, nil, false
  local a, h = ns.Alert, ns.HideAlert; ns.Alert = function(t, m) alerts, hint, shown = alerts + 1, m, true; a(t, m) end; ns.HideAlert = function() shown = false; h() end end
fresh(); watch(); keys.F = "CLICK AmmoSwapButton1:LeftButton"; keys.G = "CLICK AmmoSwapButton2:LeftButton"
W.combat = true; ev("PLAYER_REGEN_DISABLED"); ok("quiet with ammo", alerts == 0); W.bags[JAGGED] = 0; W.worn = nil; ev("BAG_UPDATE_DELAYED"); ev("PLAYER_EQUIPMENT_CHANGED")
ok("one alert, skips the empty set's key", alerts == 1 and hint == "Press G for Bosses"); press(2); ev("PLAYER_EQUIPMENT_CHANGED"); worn("key fixes it", SWIFT); ok("alert goes away", not shown)
W.bags[SWIFT] = 0; ev("BAG_UPDATE_DELAYED"); ok("again, slot still filled in, now the bar", alerts == 2 and hint == "Click the bar for PvP"); keys = {}
fresh(); watch(); ns.SetItem(4, 1, nil); ns.SetItem(2, 1, nil); run(8); W.combat = true; W.bags[JAGGED] = 0; W.worn = nil; ev("BAG_UPDATE_DELAYED"); ok("next in the same set: bags", hint == "Right-click Item" .. ROUGH .. " in your bags")
W.bags[ROUGH] = 0; W.combat = false; ev("PLAYER_REGEN_ENABLED"); W.combat = true; ev("PLAYER_REGEN_DISABLED"); ok("starting a fight without", alerts == 2 and hint == "Nothing left in your sets")
fresh(); watch(); W.bags[JAGGED] = 0; W.worn = nil; ev("BAG_UPDATE_DELAYED"); worn("swapped out of combat", ROUGH); ok("so no alert", alerts == 0)
fresh(); watch(); W.weapon = nil; W.worn = nil; W.combat = true; ev("PLAYER_REGEN_DISABLED"); ok("no weapon, no alert", alerts == 0); W.class, W.weapon = "WARRIOR", BOW; ev("PLAYER_REGEN_DISABLED"); ok("hunters only", alerts == 0); SlashCmdList.AMMOSWAP("alert"); ok("preview", alerts == 1)
-- left alone
fresh(); W.worn = ROUGH; ev("BAG_UPDATE_DELAYED"); ev("PLAYER_EQUIPMENT_CHANGED"); worn("manual ammo left alone", ROUGH)
-- weapon type
fresh(); ns.SetItem(1, 3, SHOT); W.weapon = GUN; ev("PLAYER_EQUIPMENT_CHANGED"); worn("gun gets bullets", SHOT); press(2); worn("arrows don't fit a gun", SHOT); ok("explains", chat[#chat]:match("fits your weapon"))
fresh(); press(5); ok("empty set explained", chat[#chat]:match("is empty")); worn("nothing changed", JAGGED); ok("not ammo", ns.SetItem(1, 1, ROCK) == false); ns.SetItem(1, 3, JAGGED); ok("no duplicates", AmmoSwapDB.sets[1].items[1] == nil and AmmoSwapDB.sets[1].items[3] == JAGGED)
fresh(); W.refuse = true; press(2, true); run(20); ok("gives up", #timers == 0 and chat[#chat]:match("couldn't equip"))
fresh(); W.dead = true; press(2, true); worn("dead", JAGGED); W.dead = false; ev("PLAYER_UNGHOST"); worn("alive", SWIFT)
fresh(); W.dragging = true; press(2, true); worn("dragging: hands off", JAGGED); W.dragging = false; run(3); worn("then swaps", SWIFT)
-- UI and commands
ns.ToggleWindow(); ns.ToggleWindow(); ns.ToggleWindow(); ns.SetName(2, " Raid boss "); ok("renamed", AmmoSwapDB.sets[2].name == "Raid boss")
-- keys
local kb = {} for _, b in ipairs(keyButtons) do if b.s.OnKeyDown then kb[#kb+1] = b end end
local K1, K2 = "CLICK AmmoSwapButton1:LeftButton", "CLICK AmmoSwapButton2:LeftButton"
ok("a key button per set", #kb == 5); kb[2].s.OnKeyDown(kb[2], "F"); ok("not listening", next(keys) == nil)
kb[2].s.OnClick(kb[2], "LeftButton"); ok("asks for a key", kb[2].text == "Press a key"); mods.s, mods.a = true, true; kb[2].s.OnKeyDown(kb[2], "LSHIFT"); ok("waits past modifiers", next(keys) == nil)
kb[2].s.OnKeyDown(kb[2], "F"); mods = {}; ok("key with modifiers", keys["ALT-SHIFT-F"] == K2 and saved == 1); ok("key shown", kb[2].text == "ALT-SHIFT-F")
kb[2].s.OnClick(kb[2], "LeftButton"); kb[2].s.OnKeyDown(kb[2], "ESCAPE"); ok("escape cancels", keys["ALT-SHIFT-F"] == K2 and keys.ESCAPE == nil)
keys.G = "JUMP"; kb[2].s.OnClick(kb[2], "LeftButton"); kb[2].s.OnKeyDown(kb[2], "G"); ok("replaces the old key", keys.G == K2 and keys["ALT-SHIFT-F"] == nil); ok("says what it replaced", chat[#chat]:match("JUMP"))
kb[1].s.OnClick(kb[1], "LeftButton"); kb[1].s.OnClick(kb[1], "Button4"); ok("mouse button", keys.BUTTON4 == K1); kb[1].s.OnClick(kb[1], "LeftButton"); kb[1].s.OnMouseWheel(kb[1], 1); ok("mouse wheel", keys.MOUSEWHEELUP == K1 and keys.BUTTON4 == nil)
W.combat = true; kb[1].s.OnClick(kb[1], "RightButton"); ok("not in combat", keys.MOUSEWHEELUP == K1); W.combat = false; kb[1].s.OnClick(kb[1], "RightButton"); ok("right-click removes", keys.MOUSEWHEELUP == nil)
local tainted for k in pairs(_G) do if type(k) == "string" and k:match("^BINDING_") then tainted = k end end ok("no binding globals", not tainted)
SlashCmdList.AMMOSWAP("standard"); run(3); worn("/ammo name", JAGGED); SlashCmdList.AMMOSWAP("raid boss"); run(3); worn("/ammo name with space", SWIFT); SlashCmdList.AMMOSWAP("1"); run(3); worn("/ammo number", JAGGED)
for _, c in ipairs({ "", "status", "minimap", "auto", "auto", "help" }) do SlashCmdList.AMMOSWAP(c) end
W.combat = true; SlashCmdList.AMMOSWAP("bar"); SlashCmdList.AMMOSWAP("2"); run(3); worn("/ammo in combat waits", JAGGED); W.combat = false; ev("PLAYER_REGEN_ENABLED"); worn("then swaps after", SWIFT); ok("bar hidden after combat", not AmmoSwapBar.shown)
for _ = 1, 4 do ns.CycleAuto(5) end ok("auto cycles round", AmmoSwapDB.sets[5].auto == "none")
AmmoSwapButton1.s.OnEnter(AmmoSwapButton1); AmmoSwapButton1.s.PostClick(AmmoSwapButton1, "RightButton", false); AmmoSwap_OnAddonCompartmentEnter(nil, Obj())
AmmoSwapDB = nil; W = { class = "WARRIOR", bags = {} }; load_(); ok("hidden on other classes", not AmmoSwapBar.shown and AmmoSwapDB.minimap.hide)
run(30); ok("no runaway timers", #timers == 0)
print(pass .. " passed, " .. fail .. " failed"); os.exit(fail == 0 and 0 or 1)
