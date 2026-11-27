
repeat task.wait() until game:IsLoaded()
local LynxG = _G
local LynxGenv = (getgenv and getgenv()) or _G
local xGetNamecall = getnamecallmethod
local xSetNamecall = setnamecallmethod
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local Workspace         = game:GetService("Workspace")
local Lighting          = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")
local LocalPlayer       = Players.LocalPlayer
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/habibrodriguez7-art/MainLib/refs/heads/main/vd.lua"))()
local function GetRoot()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function Notify(title, desc)
    Library:MakeNotify({ Title = title, Description = desc, Delay = 3 })
end
local function getMapFolders()
    local t = {}
    local m = workspace:FindFirstChild("Map")
    if m then table.insert(t, m) end
    return t
end
local MapCache = { map = nil, t = 0, gens = {}, gates = {}, hooks = {}, finish = {} }
local FINISH_EXACT = { ["finish line"] = true, ["escape"] = true, ["exittrigger"] = true, ["escapetrigger"] = true }
local function isFinishName(n)
    local ln = string.lower(n)
    return ln:find("fininshline", 1, true) or ln:find("finishline", 1, true) or FINISH_EXACT[ln]
end
local MAP_SCAN_CHUNK = 1500
local mapCacheConns = {}
local mapCacheGen = 0
local function mapCacheKind(d)
    local n = d.Name
    if n == "Generator" or n == "Gate" or n == "Hook" then
        if d:IsA("Model") then
            return (n == "Generator" and "gens") or (n == "Gate" and "gates") or "hooks"
        end
    elseif isFinishName(n) and d:IsA("BasePart") then
        return "finish"
    end
    return nil
end
local function mapCacheAdd(d)
    local kind = mapCacheKind(d)
    if kind and not table.find(MapCache[kind], d) then table.insert(MapCache[kind], d) end
end
local function mapCacheRemove(d)
    local kind = mapCacheKind(d)
    if not kind then return end
    local list = MapCache[kind]
    local i = table.find(list, d)
    if i then table.remove(list, i) end
end
local function getMapCache(_maxAge)
    local map = workspace:FindFirstChild("Map")
    if map ~= MapCache.map then
        for _, c in ipairs(mapCacheConns) do pcall(function() c:Disconnect() end) end
        mapCacheConns = {}
        mapCacheGen = mapCacheGen + 1
        local myGen = mapCacheGen
        MapCache.map, MapCache.t = map, tick()
        MapCache.gens, MapCache.gates, MapCache.hooks, MapCache.finish = {}, {}, {}, {}
        if map then
            table.insert(mapCacheConns, map.DescendantAdded:Connect(function(d)
                local n = d.Name
                if n == "Generator" or n == "Gate" or n == "Hook" or isFinishName(n) then
                    task.defer(mapCacheAdd, d)
                end
            end))
            table.insert(mapCacheConns, map.DescendantRemoving:Connect(mapCacheRemove))
            task.spawn(function()
                local stack, n = { map }, 0
                local budgetT = os.clock()
                while #stack > 0 do
                    if myGen ~= mapCacheGen then return end
                    local node = stack[#stack]
                    stack[#stack] = nil
                    for _, d in ipairs(node:GetChildren()) do
                        mapCacheAdd(d)
                        local nm = d.Name
                        if nm ~= "Generator" and nm ~= "Hook" and nm ~= "Gate" then stack[#stack + 1] = d end
                        n = n + 1
                        if n % MAP_SCAN_CHUNK == 0 or (n % 50 == 0 and os.clock() - budgetT > 0.002) then
                            task.wait()
                            budgetT = os.clock()
                            if myGen ~= mapCacheGen then return end
                        end
                    end
                end
            end)
        end
    end
    return MapCache
end
local TeamHUDManager = { Refs = {} }
TeamHUDManager.UpdateVisibility = function()
    local tName = LocalPlayer.Team and LocalPlayer.Team.Name or ""
    local lowerT = string.lower(tName)
    local isSurv = (lowerT == "survivor" or lowerT == "survivors")
    local isKill = (lowerT == "killer")
    for i = #TeamHUDManager.Refs, 1, -1 do
        local item = TeamHUDManager.Refs[i]
        if not item.ref or not item.ref.container or not item.ref.container.Parent then
            table.remove(TeamHUDManager.Refs, i)
        else
            if item.team == "Survivor" then
                item.ref.container.Visible = isSurv
            elseif item.team == "Killer" then
                item.ref.container.Visible = isKill
            elseif item.team == "Both" then
                item.ref.container.Visible = true
            else
                item.ref.container.Visible = true
            end
        end
    end
end
TeamHUDManager.Register = function(ref, team)
    if ref then
        table.insert(TeamHUDManager.Refs, {ref = ref, team = team})
        TeamHUDManager.UpdateVisibility()
    end
end
if _G.HUDTeamConn then _G.HUDTeamConn:Disconnect() end
_G.HUDTeamConn = LocalPlayer:GetPropertyChangedSignal("Team"):Connect(TeamHUDManager.UpdateVisibility)
local Win = Library:Window({ Title = "Lynx", Footer = "Violence District - Premium" })
local LynxToggles = {}
local hasFilterGc = type(filtergc) == "function"
local hasGetGc = type(getgc) == "function"
local xIsLClosure = type(islclosure) == "function" and islclosure or function(f) return debug.info(f, "s") ~= "[C]" end
local gcFilterOK = { keys = false, name = false, upv = false }
do
    local probe, decoy = { __lynx_gc_probe_k = true }, { __lynx_gc_decoy_k = true }
    local function __lynx_gc_probe_fn() return probe end
    local function __lynx_gc_decoy_fn() return decoy end
    local function listHas(r, target)
        if r == target then return true end
        if type(r) == "table" then
            for _, v in ipairs(r) do if v == target then return true end end
        end
        return false
    end
    local function works(r, target, bad)
        return listHas(r, target) and not listHas(r, bad)
    end
    if hasFilterGc then
        local ok, r
        if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
            gcFilterOK.keysMs = math.huge
        else
            local t0 = os.clock()
            ok, r = pcall(filtergc, "table", { Keys = { "__lynx_gc_probe_k" } }, false)
            gcFilterOK.keysMs = (os.clock() - t0) * 1000
            gcFilterOK.keys = ok and works(r, probe, decoy)
        end
        ok, r = pcall(filtergc, "function", { Name = "__lynx_gc_probe_fn", IgnoreExecutor = false }, false)
        gcFilterOK.name = ok and works(r, __lynx_gc_probe_fn, __lynx_gc_decoy_fn)
        ok, r = pcall(filtergc, "function", { Upvalues = { probe }, IgnoreExecutor = false }, false)
        gcFilterOK.upv = ok and works(r, __lynx_gc_probe_fn, __lynx_gc_decoy_fn)
    end
end
local heapWalkState = {}
local function heapWalkAllowed(sig)
    if not hasGetGc then return false end
    local now = os.clock()
    local st = heapWalkState[sig]
    if st and now < st.nextAt then return false end
    if not st then
        st = { wait = 5 }
        heapWalkState[sig] = st
    end
    st.nextAt = now + st.wait
    st.wait = math.min(st.wait * 2, 60)
    return true
end
local function heapWalkFound(sig)
    local st = heapWalkState[sig]
    if st then st.wait = 5 end
end
local gcTableCheap = not (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
    and not (gcFilterOK.keys and (gcFilterOK.keysMs or 0) > 80)
local heapCache, heapCacheT = nil, -math.huge
local function getHeap()
    if not hasGetGc then return nil end
    local now = os.clock()
    if heapCache and now - heapCacheT < 3 then return heapCache end
    local ok, all = pcall(getgc, true)
    if (os.clock() - now) > 0.15 then gcTableCheap = false end
    if not ok or type(all) ~= "table" then return nil end
    heapCache, heapCacheT = all, now
    task.delay(3.5, function()
        if heapCacheT == now then heapCache = nil end
    end)
    return all
end
local function tableHasKeys(t, keys)
    for _, k in ipairs(keys) do
        if rawget(t, k) == nil then return false end
    end
    return true
end
local function makeScanGate()
    local st = { wait = 3, nextAt = 0, key = nil }
    return function(key)
        local now = os.clock()
        if st.key ~= key then st.key, st.wait, st.nextAt = key, 3, 0 end
        if now < st.nextAt then return false end
        st.nextAt = now + st.wait
        st.wait = math.min(st.wait * 2, 60)
        return true
    end
end
local function gcFindTable(keys, pred)
    if not gcTableCheap then return nil end
    if gcFilterOK.keys then
        local t0 = os.clock()
        local ok, list = pcall(filtergc, "table", { Keys = keys }, false)
        if os.clock() - t0 > 0.15 then gcTableCheap = false end
        if ok and type(list) == "table" then
            for _, t in ipairs(list) do
                if type(t) == "table" and rawget(t, keys[1]) ~= nil and (not pred or pred(t)) then return t end
            end
        end
        return nil
    end
    local sig = table.concat(keys, ",")
    if not heapWalkAllowed(sig) then return nil end
    local all = getHeap()
    if type(all) ~= "table" then return nil end
    for _, t in ipairs(all) do
        if type(t) == "table" then
            local hit = true
            for _, k in ipairs(keys) do
                if rawget(t, k) == nil then hit = false break end
            end
            if hit and (not pred or pred(t)) then
                heapWalkFound(sig)
                return t
            end
        end
    end
    return nil
end
local function gcFunctionsNamed(name)
    if gcFilterOK.name then
        local ok, list = pcall(filtergc, "function", { Name = name }, false)
        return (ok and type(list) == "table") and list or {}
    end
    local found = {}
    local sig = "fns:" .. name
    if not heapWalkAllowed(sig) then return found end
    local all = getHeap()
    if type(all) ~= "table" then return found end
    for _, f in ipairs(all) do
        if type(f) == "function" and xIsLClosure(f) and not (isexecutorclosure and isexecutorclosure(f)) then
            local okN, n = pcall(debug.info, f, "n")
            if okN and n == name then found[#found + 1] = f end
        end
    end
    if #found > 0 then heapWalkFound(sig) end
    return found
end
local function gcFindFunction(name, script)
    local function owned(f)
        local okEnv, env = pcall(getfenv, f)
        return okEnv and env and rawget(env, "script") == script
    end
    if gcFilterOK.name then
        local ok, list = pcall(filtergc, "function", { Name = name }, false)
        if ok and type(list) == "table" then
            for _, f in ipairs(list) do
                if owned(f) then return f end
            end
        end
        return nil
    end
    local sig = "fn:" .. name .. ":" .. tostring(script)
    if not heapWalkAllowed(sig) then return nil end
    local all = getHeap()
    if type(all) ~= "table" then return nil end
    for _, f in ipairs(all) do
        if type(f) == "function" and xIsLClosure(f) and not (isexecutorclosure and isexecutorclosure(f)) then
            local okN, n = pcall(debug.info, f, "n")
            if okN and n == name and owned(f) then
                heapWalkFound(sig)
                return f
            end
        end
    end
    return nil
end
local function gcFindUsers(upv, script)
    local found = {}
    local function owned(f)
        local okEnv, env = pcall(getfenv, f)
        return okEnv and env and rawget(env, "script") == script
    end
    if gcFilterOK.upv then
        local ok, list = pcall(filtergc, "function", { Upvalues = { upv } }, false)
        if ok and type(list) == "table" then
            for _, f in ipairs(list) do
                if owned(f) then found[#found + 1] = f end
            end
        end
        return found
    end
    if not hasGetGc then return found end
    local all = getHeap()
    if type(all) ~= "table" then return found end
    for _, f in ipairs(all) do
        if type(f) == "function" and xIsLClosure(f) and not (isexecutorclosure and isexecutorclosure(f)) and owned(f) then
            local okUp, ups = pcall(debug.getupvalues, f)
            if okUp then
                for _, v in pairs(ups) do
                    if v == upv then found[#found + 1] = f break end
                end
            end
        end
    end
    return found
end
local CtrlReg = LynxGenv.LynxCtrlReg
if type(CtrlReg) ~= "table" then
    CtrlReg = {
        parry = setmetatable({}, { __mode = "k" }),
        move = setmetatable({}, { __mode = "k" }),
        act = setmetatable({}, { __mode = "k" }),
        hooked = {},
    }
    LynxGenv.LynxCtrlReg = CtrlReg
end
local function regFind(kind, pred)
    for t in pairs(CtrlReg[kind]) do
        if pred(t) then return t end
    end
    return nil
end
local function wrapClassMethods(cls, names, kind, accept)
    for _, name in ipairs(names) do
        local orig = rawget(cls, name)
        if type(orig) == "function" then
            rawset(cls, name, function(self, ...)
                if type(self) == "table" and accept(self) then CtrlReg[kind][self] = true end
                return orig(self, ...)
            end)
        end
    end
end
local function hookParryClass()
    if CtrlReg.hooked.parry then return true end
    local ok = pcall(function()
        local m = ReplicatedStorage:FindFirstChild("Modules")
        m = m and m:FindFirstChild("Items")
        m = m and m:FindFirstChild("ParryingDagger")
        m = m and m:FindFirstChild("ParryClient")
        if not m then return end
        local PC = require(m)
        if type(PC) ~= "table" then return end
        local function accept(t) return rawget(t, "daggerFolder") ~= nil end
        wrapClassMethods(PC, { "_bindCharacter", "_refreshVisual", "CanUse", "_isEquipped", "Parry",
            "_startCooldown", "_startPermanentCooldown", "_clearCooldown" }, "parry", accept)
        CtrlReg.hooked.parry = true
    end)
    return ok and CtrlReg.hooked.parry == true
end
local function hookActionsModule()
    if CtrlReg.hooked.act then return true end
    pcall(function()
        local SA = require(ReplicatedStorage.Modules.Survivors.SurvivorActions)
        if type(SA) ~= "table" then return end
        for name, fn in pairs(SA) do
            if type(fn) == "function" then
                rawset(SA, name, function(a, ...)
                    if type(a) == "table" and rawget(a, "character") ~= nil and rawget(a, "state") ~= nil then
                        CtrlReg.act[a] = true
                    end
                    return fn(a, ...)
                end)
            end
        end
        CtrlReg.hooked.act = true
    end)
    return CtrlReg.hooked.act == true
end
local moveHookT = -math.huge
local function hookMoveClass()
    if CtrlReg.hooked.move then return true end
    if os.clock() - moveHookT < 5 then return false end
    moveHookT = os.clock()
    local MOVE_METHODS = { "_checkConditions", "_syncSprint", "_setCrouching", "_movementLocked" }
    local function accept(t) return rawget(t, "character") ~= nil and (rawget(t, "changeatt") ~= nil or rawget(t, "runevent") ~= nil) end
    for _, f in ipairs(gcFunctionsNamed("_checkConditions")) do
        local okE, env = pcall(getfenv, f)
        local scr = okE and env and rawget(env, "script")
        if typeof(scr) == "Instance" and scr:IsA("ModuleScript") then
            local okR, cls = pcall(require, scr)
            if okR and type(cls) == "table" and rawget(cls, "_checkConditions") == f then
                wrapClassMethods(cls, MOVE_METHODS, "move", accept)
                CtrlReg.hooked.move = true
                return true
            end
        end
    end
    if type(hookfunction) == "function" then
        local done = false
        for _, f in ipairs(gcFunctionsNamed("_checkConditions")) do
            pcall(function()
                local old
                old = hookfunction(f, function(self, ...)
                    if type(self) == "table" and accept(self) then CtrlReg.move[self] = true end
                    return old(self, ...)
                end)
                done = true
            end)
        end
        if done then CtrlReg.hooked.move = true end
    end
    return CtrlReg.hooked.move == true
end
task.spawn(function()
    for _ = 1, 600 do
        local p, a, m = hookParryClass(), hookActionsModule(), hookMoveClass()
        if p and a and m then break end
        task.wait(5)
    end
end)
_G.LynxSkillCheckGui = function()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end
    local pc, con = pg:FindFirstChild("SkillCheckPromptGui"), pg:FindFirstChild("SkillCheckPromptGui-con")
    local function shown(g)
        local chk = g and g:FindFirstChild("Check")
        return chk ~= nil and chk.Visible
    end
    if shown(con) then return con end
    if shown(pc) then return pc end
    if LocalPlayer:GetAttribute("platform") == "Console" and con then return con end
    return pc or con
end
task.wait()
local SurTab = Win:AddTab({ Name = "Survivor", Icon = "user" })
do
    local invisEnabled = false
    local invisColor = Color3.fromRGB(255, 136, 0)
    local character = nil
    local humanoid = nil
    local root = nil
    local updateRemote = nil
    local highlight = nil
    local updateLoopConn = nil
    local originalTransparencies = {}
    local LIE_ROT       = CFrame.Angles(math.rad(90), 0, 0)
    local LIE_ROOT_DROP = CFrame.new(0, -0.98, 0)
    local HEAD_ROT      = CFrame.new()
    local NECK_DROP     = Vector3.new(0, 0, 0.2)
    local LIMB_ROT      = CFrame.new()
    local LIMB_DROP     = Vector3.new(0, 0, 1.5)
    local invisHeight = -2
    local invisSelfNormal = true
    local invisWalkH = 1.5
    local liePose = nil
    local function jointsOf(char)
        local torso = char and char:FindFirstChild("Torso")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local rj = hrp and hrp:FindFirstChild("RootJoint")
        if not (torso and rj) then return nil end
        local neck, rHip = torso:FindFirstChild("Neck"), torso:FindFirstChild("Right Hip")
        local lHip, rShoulder = torso:FindFirstChild("Left Hip"), torso:FindFirstChild("Right Shoulder")
        if not (neck and rHip and lHip and rShoulder) then return nil end
        return { neck, rj, rHip, lHip, rShoulder }
    end
    local function neutralC0(j)
        local a = j:GetAttribute("PortraitNeutralC0")
        return typeof(a) == "CFrame" and a or j.C0
    end
    local function buildLiePose(char)
        local js = jointsOf(char)
        if not js then return nil end
        local function rotAt(cf, rot, drop)
            return CFrame.new(cf.Position + drop) * rot * cf.Rotation
        end
        return {
            rotAt(neutralC0(js[1]), HEAD_ROT, NECK_DROP),
            LIE_ROOT_DROP * LIE_ROT * neutralC0(js[2]),
            rotAt(neutralC0(js[3]), LIMB_ROT, LIMB_DROP),
            rotAt(neutralC0(js[4]), LIMB_ROT, LIMB_DROP),
            rotAt(neutralC0(js[5]), LIMB_ROT, LIMB_DROP),
        }, js
    end
    local holdConns = {}
    local holdRefs = nil
    local LIFT_SPEED = 7
    local liftToken = 0
    local function liftTo(hum, hrp, targetY, onDone)
        liftToken = liftToken + 1
        local myToken = liftToken
        pcall(function() hrp.CanCollide = false end)
        pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, false) end)
        local conn
        local function finish()
            if conn then conn:Disconnect() conn = nil end
            if myToken ~= liftToken then return end
            pcall(function()
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.CanCollide = true
                hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
            end)
            if onDone then pcall(onDone) end
        end
        local started = os.clock()
        conn = RunService.Heartbeat:Connect(function(dt)
            if myToken ~= liftToken or not hrp.Parent or os.clock() - started > 8 then
                finish()
                return
            end
            local p = hrp.Position
            local ny = math.min(targetY, p.Y + LIFT_SPEED * math.min(dt, 0.05))
            hrp.CFrame = hrp.CFrame.Rotation + Vector3.new(p.X, ny, p.Z)
            hrp.AssemblyLinearVelocity = Vector3.zero
            if ny >= targetY - 0.01 then finish() end
        end)
    end
    local function stopHold(immediate)
        local r = holdRefs
        if not immediate and r and r.releasing and r.hrp.Parent then return end
        if not immediate and r and not r.releasing and r.hrp.Parent and r.getH and r.getH() < 2.9 then
            r.releasing = true
            r.releaseStart = os.clock()
            LynxG.LynxInvisReleasing = true
            return
        end
        if r and r.releasing then LynxG.LynxInvisReleasing = nil end
        for _, c in ipairs(holdConns) do c:Disconnect() end
        holdConns = {}
        pcall(function() RunService:UnbindFromRenderStep("LynxInvisCamera") end)
        LynxG.LynxInvisH = nil
        local refs = holdRefs
        holdRefs = nil
        if not refs then return end
        local hum, hrp = refs.hum, refs.hrp
        pcall(function()
            if refs.rj and refs.rj.Parent and refs.rjC1 then refs.rj.C1 = refs.rjC1 end
            hum.CameraOffset = refs.camOffset0 or Vector3.zero
            if refs.camScript and refs.camScript.Parent then
                refs.camScript:SetAttribute("CameraHeight", refs.camHeight0)
            end
        end)
        pcall(function()
            hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            hum.HipHeight = 0
        end)
        if hrp.Parent then
            pcall(function()
                local p = hrp.Position
                local params = RaycastParams.new()
                params.FilterType = Enum.RaycastFilterType.Exclude
                params.FilterDescendantsInstances = { hum.Parent }
                params.CollisionGroup = hrp.CollisionGroup
                params.RespectCanCollide = true
                local fy = nil
                if refs.floorY then
                    local hit = workspace:Raycast(Vector3.new(p.X, refs.floorY + 3, p.Z), Vector3.new(0, -8, 0), params)
                    fy = hit and hit.Position.Y
                end
                if not fy then
                    local top = math.max(p.Y, refs.floorY or p.Y) + 6
                    local hit = workspace:Raycast(Vector3.new(p.X, top, p.Z), Vector3.new(0, -300, 0), params)
                    fy = hit and hit.Position.Y
                end
                local wantY = fy and (fy + 3.2) or (refs.floorY and refs.floorY + 3.2)
                if wantY and wantY - p.Y > 0.6 then
                    liftTo(hum, hrp, wantY)
                elseif wantY then
                    hrp.CFrame = hrp.CFrame + Vector3.new(0, wantY - p.Y, 0)
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    hrp.CanCollide = true
                else
                    hrp.Anchored = true
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    hrp.CanCollide = true
                    task.delay(1, function() if hrp.Parent then hrp.Anchored = false end end)
                end
            end)
        end
    end
    local MOVE_LEVELS = { 1.0, 1.5, 2.2 }
    local RISE_SPEED, FALL_SPEED = 6, 18
    local IDLE_SINK_DELAY = 0.08
    local function startHold(hum, hrp)
        local prev = holdRefs
        if prev and prev.hum == hum and prev.hrp == hrp and hrp.Parent then
            prev.releasing = false
            prev.releaseStart = nil
            LynxG.LynxInvisReleasing = nil
            return
        end
        liftToken = liftToken + 1
        stopHold(true)
        local waitStart = os.clock()
        while LynxG.LynxInvisReleasing and os.clock() - waitStart < 4 do task.wait(0.05) end
        LynxG.LynxInvisReleasing = nil
        local refs = { hum = hum, hrp = hrp, floorY = nil, lastPos = hrp.Position }
        holdRefs = refs
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { hum.Parent }
        rp.CollisionGroup = hrp.CollisionGroup
        rp.RespectCanCollide = true
        local op = OverlapParams.new()
        op.FilterType = Enum.RaycastFilterType.Exclude
        op.FilterDescendantsInstances = { hum.Parent }
        op.CollisionGroup = hrp.CollisionGroup
        op.RespectCanCollide = true
        local box = Vector3.new(math.max(1.2, hrp.Size.X * 0.8), hrp.Size.Y * 0.9, math.max(1.2, hrp.Size.Z * 0.8))
        local curH = nil
        refs.getH = function() return curH or 3 end
        local idleSince = os.clock()
        local function freeDist(p, rot, h, dir)
            local cf = CFrame.new(p.X, refs.floorY + h, p.Z) * rot
            if #workspace:GetPartBoundsInBox(cf, box, op) > 0 then return -1 end
            local hit = workspace:Blockcast(cf, box, dir, rp)
            if hit then return hit.Distance, hit.Normal end
            return math.huge
        end
        local footprint = nil
        local function groundTop(p, rot, dir)
            if not footprint then
                local hx, hz = box.X / 2 + 0.15, box.Z / 2 + 0.15
                footprint = {
                    Vector3.zero, Vector3.new(hx, 0, hz), Vector3.new(-hx, 0, hz),
                    Vector3.new(hx, 0, -hz), Vector3.new(-hx, 0, -hz),
                }
            end
            local top = refs.floorY
            local startY = refs.floorY + 5
            for k = 0, 1 do
                local base = k == 0 and p or p + dir
                for _, o in ipairs(footprint) do
                    local q = base + rot:VectorToWorldSpace(o)
                    local hit = workspace:Raycast(Vector3.new(q.X, startY, q.Z), Vector3.new(0, -12, 0), rp)
                    if hit and hit.Position.Y > top then top = hit.Position.Y end
                end
            end
            return top - refs.floorY
        end
        local SNAP_MOVE_H, SNAP_RADIUS, SNAP_TTL = 3, 12, 90
        local snapSpots = {}
        local function nearSnapSpot(p)
            local now = os.clock()
            for i = #snapSpots, 1, -1 do
                local s = snapSpots[i]
                if now - s.t > SNAP_TTL then
                    table.remove(snapSpots, i)
                elseif (Vector3.new(p.X, 0, p.Z) - s.pos).Magnitude < SNAP_RADIUS then
                    return true
                end
            end
            return false
        end
        local function addSnapSpot(p)
            LynxG.LynxInvisSnapCount = (LynxG.LynxInvisSnapCount or 0) + 1
            table.insert(snapSpots, { pos = Vector3.new(p.X, 0, p.Z), t = os.clock() })
            if #snapSpots > 24 then table.remove(snapSpots, 1) end
        end
        local function moveHeight(p, dir)
            local rot = hrp.CFrame.Rotation
            local minH = LynxG.LynxInvisMoveMin or (nearSnapSpot(p) and math.max(SNAP_MOVE_H, invisWalkH)) or invisWalkH
            local base = math.max(minH, groundTop(p, rot, dir) + box.Y / 2 + 0.1)
            local normalH = math.max(3, base + 1)
            local d3, n3 = freeDist(p, rot, normalH, dir)
            local ref = math.min(d3, dir.Magnitude)
            local wall = d3 < 0 or (d3 < dir.Magnitude and n3 ~= nil and math.abs(n3.Y) < 0.35)
            for _, extra in ipairs(MOVE_LEVELS) do
                local h = base + (extra - MOVE_LEVELS[1])
                if freeDist(p, rot, h, dir) >= ref - 0.05 then return h, wall, normalH end
            end
            return normalH, wall, normalH
        end
        local FLOOR_PROBES = {
            Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1),
        }
        local function findFloor(p)
            if refs.floorY then
                local hit = workspace:Raycast(Vector3.new(p.X, refs.floorY + 3, p.Z), Vector3.new(0, -8, 0), rp)
                if hit then return hit.Position.Y end
            end
            local hit = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -500, 0), rp)
            if refs.floorY and (not hit or hit.Position.Y < refs.floorY - 4) then
                local best = nil
                for _, o in ipairs(FLOOR_PROBES) do
                    local h2 = workspace:Raycast(Vector3.new(p.X + o.X, refs.floorY + 3, p.Z + o.Z), Vector3.new(0, -8, 0), rp)
                    if h2 and (not best or h2.Position.Y > best) then best = h2.Position.Y end
                end
                if best then return best end
            end
            return hit and hit.Position.Y
        end
        local MAX_DEPTH = 10
        local function sinkTarget(p)
            local now = os.clock()
            local sc = refs.sinkCache
            local xz = Vector3.new(p.X, 0, p.Z)
            if not (sc and sc.floorY == refs.floorY and sc.depth == invisHeight
                and (xz - sc.xz).Magnitude < 1 and now - sc.t < 0.5) then
                local target = math.max(invisHeight, -MAX_DEPTH)
                if LynxG.LynxInvisNoPartSink then
                    local top = workspace:Raycast(Vector3.new(p.X, refs.floorY + 0.5, p.Z), Vector3.new(0, -1, 0), rp)
                    local part = top and top.Instance
                    if part and not part:IsA("Terrain") then
                        target = math.max(target, invisWalkH)
                    end
                end
                sc = { floorY = refs.floorY, depth = invisHeight, xz = xz, t = now, target = target }
                refs.sinkCache = sc
            end
            return sc.target
        end
        local SKIN = 0.06
        local stuckFrames = 0
        local function resolveMove(from, to)
            local delta = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
            if delta.Magnitude < 0.001 then return to end
            local start = Vector3.new(from.X, to.Y, from.Z)
            local rot = hrp.CFrame.Rotation
            if #workspace:GetPartBoundsInBox(CFrame.new(start) * rot, box, op) > 0 then
                stuckFrames = stuckFrames + 1
                if stuckFrames > 30 then return to end
                return start
            end
            stuckFrames = 0
            for _ = 1, 3 do
                local hit = workspace:Blockcast(CFrame.new(start) * rot, box, delta, rp)
                if not hit then return start + delta end
                local move = delta.Unit * math.clamp(hit.Distance - SKIN, 0, delta.Magnitude)
                start = start + move
                local rem = delta - move
                local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
                if n.Magnitude < 0.001 then break end
                n = n.Unit
                delta = rem - n * math.min(0, rem:Dot(n))
                if delta.Magnitude < 0.001 then break end
            end
            return start
        end
        local function apply(scan, dt)
            if not (hum.Parent and hrp.Parent) then return end
            if not (invisEnabled or refs.releasing) then return end
            local p = hrp.Position
            local last = refs.prevPos or refs.lastPos
            if last and (p - last).Magnitude > 12 then
                refs.floorY, refs.prevPos, refs.sinkCache, refs.freezeAt = nil, nil, nil, nil
                curH = nil
                refs.settleUntil = os.clock() + 0.75
            end
            local acting = hum.Parent:GetAttribute("overridelookscript") == true
                or os.clock() < (refs.settleUntil or 0)
            local ci = refs.ci
            if not (ci and ci.Parent) then
                ci = hum.Parent:FindFirstChild("CheckInterractable")
                refs.ci = ci
            end
            local interacting = ci ~= nil and (ci:GetAttribute("isRepairing") == true
                or ci:GetAttribute("isExiting") == true or ci:GetAttribute("isHealing") == true
                or ci:GetAttribute("isUnhooking") == true)
            if interacting then
                acting = true
                if not refs.poseOff then
                    refs.poseOff = true
                    LynxG.LynxInvisPose = nil
                end
            elseif refs.poseOff then
                refs.poseOff = false
                if invisEnabled and liePose then LynxG.LynxInvisPose = liePose end
            end
            local mustRise = acting and not refs.busy and refs.floorY ~= nil and not hrp.Anchored
                and (p.Y - refs.floorY) < 2.9
            refs.forceRise = mustRise
            if mustRise then acting = false end
            if acting then refs.busyLast = os.clock() end
            local airborne = refs.busy and hum.FloorMaterial == Enum.Material.Air
                and os.clock() - (refs.busyLast or 0) < 3
            if airborne or acting then
                if scan then
                    if not refs.floorY or p.Y > refs.floorY + 0.5 or p.Y < refs.floorY - (MAX_DEPTH + 2) then
                        local fh = workspace:Raycast(p, Vector3.new(0, -6, 0), rp)
                        refs.floorY = fh and fh.Position.Y or nil
                    end
                    refs.lastPos = p
                    if not refs.busy then
                        refs.busy = true
                        refs.freezeAt = nil
                        pcall(function()
                            hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
                            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
                        end)
                    end
                    if hum.HipHeight ~= 0 then hum.HipHeight = 0 end
                    if not hrp.CanCollide then hrp.CanCollide = true end
                    curH = refs.floorY and (p.Y - refs.floorY) or nil
                    LynxG.LynxInvisH = curH
                end
                refs.prevPos = nil
                return
            elseif refs.busy then
                refs.busy = false
                idleSince = os.clock()
                pcall(function()
                    hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
                    hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
                end)
            end
            if refs.prevPos then
                local j = Vector3.new(p.X - refs.prevPos.X, 0, p.Z - refs.prevPos.Z).Magnitude
                if j > 1.5 then addSnapSpot(p) end
            end
            if scan then
                if (p - refs.lastPos).Magnitude > 25 then refs.floorY = nil; refs.prevPos = nil end
                local f = findFloor(p)
                if f then
                    refs.floorY = f
                end
                local rel = refs.floorY and (p.Y - refs.floorY)
                if not refs.floorY or rel < -(MAX_DEPTH + 2) or rel > 15 then
                    refs.floorY, refs.prevPos, refs.sinkCache = nil, nil, nil
                    curH = nil
                    refs.lastPos = p
                    if not hrp.CanCollide then hrp.CanCollide = true end
                    if hum.HipHeight ~= 0 then hum.HipHeight = 0 end
                    return
                end
            end
            refs.lastPos = p
            if not refs.floorY then return end
            if hrp.Anchored then
                if scan then curH = p.Y - refs.floorY; LynxG.LynxInvisH = curH end
                refs.prevPos = nil
                return
            end
            if scan then
                local v = hrp.AssemblyLinearVelocity
                local flatVel = Vector3.new(v.X, 0, v.Z)
                local md = hum.MoveDirection
                local dir = Vector3.new(md.X, 0, md.Z)
                local speed = flatVel.Magnitude
                local target
                local input = dir.Magnitude > 0.05
                local moving = input or speed > 4
                if not input and speed <= 4 and speed > 0 then
                    hrp.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
                    speed = 0
                end
                if moving then
                    idleSince = os.clock()
                    if dir.Magnitude <= 0.05 then dir = flatVel end
                    target = moveHeight(p, dir.Unit * math.max(0.8, speed * 0.15))
                elseif os.clock() - idleSince > IDLE_SINK_DELAY then
                    target = LynxG.LynxInvisDepth and -LynxG.LynxInvisDepth or sinkTarget(p)
                else
                    target = curH or invisHeight
                end
                if os.clock() < (LynxG.LynxInvisForceUp or 0) then target = math.max(target, 3) end
                if refs.releasing or refs.forceRise then target = math.max(target, 3) end
                local step = dt or 1 / 60
                if not curH then curH = p.Y - refs.floorY end
                if target > curH then
                    curH = math.min(target, curH + (LynxG.LynxInvisRise or RISE_SPEED) * step)
                else
                    curH = math.max(target, curH - (LynxG.LynxInvisFall or FALL_SPEED) * step)
                end
                LynxG.LynxInvisH = curH
                if refs.releasing and (curH >= 2.95 or (os.clock() - refs.releaseStart > 6 and curH >= 2.4)) then
                    stopHold(true)
                    return
                end
                if moving and curH < box.Y / 2 + 0.1 then
                    refs.freezeAt = refs.freezeAt or Vector3.new(p.X, 0, p.Z)
                else
                    refs.freezeAt = nil
                end
                if hrp.CanCollide then hrp.CanCollide = false end
            end
            local h = curH or invisHeight
            local hh = h - 3
            if hum.HipHeight ~= hh then hum.HipHeight = hh end
            local ty = refs.floorY + h
            local fz = refs.freezeAt
            if fz then
                hrp.CFrame = hrp.CFrame.Rotation + Vector3.new(fz.X, ty, fz.Z)
                hrp.AssemblyLinearVelocity = Vector3.zero
                refs.prevPos = Vector3.new(fz.X, ty, fz.Z)
                return
            end
            local want = Vector3.new(p.X, ty, p.Z)
            if refs.prevPos and not LynxG.LynxInvisNoResolve then
                local res = resolveMove(refs.prevPos, want)
                if (res - want).Magnitude > 0.001 then want = res end
            end
            if (want - p).Magnitude > 0.01 then
                hrp.CFrame = hrp.CFrame.Rotation + want
            end
            refs.prevPos = want
            local v = hrp.AssemblyLinearVelocity
            if v.Y ~= 0 then hrp.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z) end
        end
        pcall(function()
            hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        end)
        apply(true)
        table.insert(holdConns, RunService.Stepped:Connect(function(_, dt) apply(true, dt) end))
        table.insert(holdConns, RunService.Heartbeat:Connect(function() apply(false) end))
        refs.camOffset0 = hum.CameraOffset
        local char = hum.Parent
        local rj = hrp:FindFirstChild("RootJoint")
        refs.rj, refs.rjC1 = rj, rj and rj.C1
        RunService:BindToRenderStep("LynxInvisCamera", Enum.RenderPriority.Camera.Value - 2, function()
            if not ((invisEnabled or refs.releasing) and holdRefs == refs and hum.Parent and refs.floorY) then return end
            local h = curH or invisHeight
            local camLift = math.max(0, 3 - h)
            local visLift = invisSelfNormal and camLift or 0
            if rj and rj.Parent then
                rj.C1 = refs.rjC1 * CFrame.new(-(rj.C0.Rotation:Inverse() * Vector3.new(0, visLift, 0)))
            end
            local off = Vector3.new(0, camLift, 0)
            if hum.CameraOffset ~= off then hum.CameraOffset = off end
            local sc = refs.camScript
            if not (sc and sc.Parent) then
                sc = char:FindFirstChild("SmoothCamera")
                if sc then
                    refs.camScript = sc
                    refs.camHeight0 = sc:GetAttribute("CameraHeight")
                end
            end
            if sc then
                sc:SetAttribute("CameraHeight", (refs.camHeight0 or 0) + hum.HipHeight - (camLift - visLift))
            end
        end)
    end
    local function setupCharacter()
        character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
        humanoid = character:WaitForChild("Humanoid")
        root = character:WaitForChild("HumanoidRootPart")
    end
    local function createHighlight()
        if highlight then pcall(function() highlight:Destroy() end) end
        highlight = Instance.new("Highlight")
        highlight.Name = "LynxInvisibilityFX"
        highlight.FillColor = invisColor
        highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
        highlight.FillTransparency = 0.5
        highlight.OutlineTransparency = 0
        highlight.Parent = character
    end
    local function getUpdateRemote()
        if not updateRemote then
            updateRemote = ReplicatedStorage.Remotes.Game:FindFirstChild("UpdateCharacterLook")
        end
        return updateRemote
    end
    local function camLook()
        local cam = workspace.CurrentCamera
        return cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
    end
    local function sendLiePose()
        local remote = getUpdateRemote()
        if not (remote and liePose) then return end
        pcall(function()
            remote:FireServer(liePose[1], liePose[2], liePose[3], liePose[4], liePose[5], camLook(), nil, false)
        end)
    end
    local function sendRealPose()
        local remote = getUpdateRemote()
        local js = jointsOf(LocalPlayer.Character)
        if not (remote and js) then return end
        pcall(function()
            remote:FireServer(neutralC0(js[1]), neutralC0(js[2]), neutralC0(js[3]), neutralC0(js[4]),
                neutralC0(js[5]), camLook(), nil, false)
        end)
    end
    local originalsChar = nil
    local invisGen = 0
    local invisKilled = false
    local invisSpawnT = os.clock()
    local function enableInvis()
        if invisKilled then return end
        invisEnabled = true
        invisGen = invisGen + 1
        local myGen = invisGen
        setupCharacter()
        if myGen ~= invisGen or not invisEnabled then return end
        if not character or not root then return end
        local justSpawned = os.clock() - invisSpawnT < 8
        if justSpawned and not (holdRefs and holdRefs.hrp == root) then
            local t0 = os.clock()
            while humanoid.FloorMaterial == Enum.Material.Air and os.clock() - t0 < 10 do
                task.wait(0.1)
                if myGen ~= invisGen or not invisEnabled or not root.Parent then return end
            end
        end
        if originalsChar ~= character then
            originalTransparencies = {}
            originalsChar = character
        end
        for _, v in ipairs(character:GetDescendants()) do
            if v:IsA("BasePart") then
                if originalTransparencies[v] == nil then originalTransparencies[v] = v.Transparency end
                if v.Name == "HRP_Clone" or v.Name == "HumanoidRootPart" or v.Name == "Hurtbox" then
                    v.Transparency = 1
                else
                    v.Transparency = 0.5
                end
            elseif v:IsA("TextLabel") or v:IsA("TextButton") or v:IsA("TextBox") then
                v.Visible = false
            elseif v:IsA("Decal") then
                if originalTransparencies[v] == nil then originalTransparencies[v] = v.Transparency end
                v.Transparency = 1
            elseif v:IsA("SurfaceGui") then
                v.Enabled = false
            end
        end
        createHighlight()
        local pose, js = buildLiePose(character)
        if not pose then return end
        liePose = pose
        LynxG.LynxInvisPose = pose
        startHold(humanoid, root)
        sendLiePose()
        if updateLoopConn then
            pcall(function() task.cancel(updateLoopConn) end)
            updateLoopConn = nil
        end
        local myChar = character
        updateLoopConn = task.spawn(function()
            while invisEnabled and myChar and myChar.Parent do
                sendLiePose()
                task.wait(0.25)
            end
        end)
    end
    local function disableInvis()
        invisEnabled = false
        invisGen = invisGen + 1
        liePose = nil
        LynxG.LynxInvisPose = nil
        stopHold()
        if updateLoopConn then
            pcall(function() task.cancel(updateLoopConn) end)
            updateLoopConn = nil
        end
        if character and character.Parent then
            for _, v in ipairs(character:GetDescendants()) do
                if v:IsA("BasePart") then
                    if v.Name == "HumanoidRootPart" or v.Name == "HRP_Clone" or v.Name == "Hurtbox" then
                        v.Transparency = 1
                    elseif originalTransparencies[v] ~= nil then
                        v.Transparency = originalTransparencies[v]
                    end
                elseif v:IsA("TextLabel") or v:IsA("TextButton") or v:IsA("TextBox") then
                    v.Visible = true
                elseif v:IsA("Decal") then
                    if originalTransparencies[v] ~= nil then
                        v.Transparency = originalTransparencies[v]
                    end
                elseif v:IsA("SurfaceGui") then
                    v.Enabled = true
                end
            end
            sendRealPose()
        end
        if highlight then
            pcall(function() highlight:Destroy() end)
            highlight = nil
        end
        originalTransparencies = {}
        originalsChar = nil
    end
    if type(_G.LynxInvisKill) == "function" then pcall(_G.LynxInvisKill) end
    _G.LynxInvisKill = function()
        invisKilled = true
        if invisEnabled then disableInvis() end
    end
    if _G.LynxInvisCharConn then _G.LynxInvisCharConn:Disconnect() end
    _G.LynxInvisCharConn = LocalPlayer.CharacterAdded:Connect(function()
        invisSpawnT = os.clock()
        if invisEnabled then
            enableInvis()
        end
    end)
    local s = SurTab:AddSection("Invisible [BETA]")
    local invHotkey, invHotkeyStr = Enum.KeyCode.X, "X"
    local invBtnRef, invBtnToggleVal, invToggleRef = nil, false, nil
    s:AddToggle({
        Title    = "Enable Invisible Shortcut",
        Default  = false,
        Callback = function(val)
            invBtnToggleVal = val
            if val then
                if not invBtnRef then
                    invBtnRef = Library.FeatureHUDManager:AddButton("Invisible", function()
                        if invToggleRef then invToggleRef:SetValue(not invisEnabled) end
                    end, invHotkeyStr)
                    TeamHUDManager.Register(invBtnRef, "Both")
                end
            elseif invBtnRef then
                Library.FeatureHUDManager:RemoveButton(invBtnRef)
                invBtnRef = nil
            end
        end,
    })
    invToggleRef = s:AddToggle({
        Title    = "Invisible",
        Default  = false,
        Callback = function(state)
            Notify("Invisible", "invisibility: " .. (state and "enabled" or "disabled"))
            task.spawn(function()
                if state then enableInvis() else disableInvis() end
            end)
        end,
    })
    local invisColors = {
        Orange = Color3.fromRGB(255, 136, 0),
        Purple = Color3.fromRGB(176, 110, 243),
        Red    = Color3.fromRGB(255, 60, 60),
        Blue   = Color3.fromRGB(70, 140, 255),
        Green  = Color3.fromRGB(70, 220, 120),
        White  = Color3.fromRGB(255, 255, 255),
    }
    s:AddDropdown({
        Title    = "Invisible Color",
        Options  = {"Orange", "Purple", "Red", "Blue", "Green", "White"},
        Default  = "Orange",
        Callback = function(v)
            if not invisColors[v] then return end
            invisColor = invisColors[v]
            if highlight and highlight.Parent then
                highlight.FillColor = invisColor
            end
        end,
    })
    s:AddInput({
        Title    = "Invisible Depth (0-10 studs)",
        Default  = "2",
        Callback = function(v)
            local n = tonumber(v)
            if n then invisHeight = -math.clamp(n, 0, 10) end
        end,
    })
    s:AddInput({
        Title    = "Invisible Walk Height (1-3)",
        Default  = "1.5",
        Callback = function(v)
            local n = tonumber(v)
            if n then invisWalkH = math.clamp(n, 1, 3) end
        end,
    })
    s:AddToggle({
        Title    = "Show Normal Body (Own Screen)",
        Default  = true,
        Callback = function(v) invisSelfNormal = v end,
    })
    s:AddHotkey({
        Title    = "Hotkey Invisible (PC)",
        Default  = "X",
        Callback = function(k, kStr)
            invHotkey, invHotkeyStr = k, kStr
            if invBtnRef and invBtnRef.UpdateHotkey then invBtnRef:UpdateHotkey(kStr) end
        end,
    })
    UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if invBtnToggleVal and input.KeyCode == invHotkey and invToggleRef then
            invToggleRef:SetValue(not invisEnabled)
        end
    end)
    _G.setInvisibility = function()
        if invToggleRef then invToggleRef:SetValue(not invisEnabled) end
    end
end
task.wait()
do
    local parryEnabled      = false
    local parryRange        = 20
    local CONTACT_RANGE     = 11
    local showRing          = false
    local ringColor         = Color3.fromRGB(255, 50, 50)
    local killerConns       = {}
    local parryConns        = {}
    local isParryResolving  = false
    local isParryOnCooldown = false
    local parryCooldownEnd  = 0
    local CollectionService = game:GetService("CollectionService")
    local TweenService      = game:GetService("TweenService")
    local visualRing = Instance.new("Part")
    visualRing.Name        = "LynxParryRing"
    visualRing.Anchored    = true
    visualRing.CanCollide  = false
    visualRing.CanQuery    = false
    visualRing.CastShadow  = false
    visualRing.Transparency = 1
    visualRing.Size        = Vector3.new(parryRange * 2, 0.1, parryRange * 2)
    visualRing.Parent      = workspace
    local ringGui = Instance.new("SurfaceGui")
    ringGui.Name = "RingGui"
    ringGui.Face = Enum.NormalId.Top
    ringGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    ringGui.PixelsPerStud = 20
    ringGui.Parent = visualRing
    local ringFrame = Instance.new("Frame")
    ringFrame.Size = UDim2.fromScale(1, 1)
    ringFrame.BackgroundTransparency = 1
    ringFrame.Parent = ringGui
    local ringCorner = Instance.new("UICorner")
    ringCorner.CornerRadius = UDim.new(0.5, 0)
    ringCorner.Parent = ringFrame
    local ringStroke = Instance.new("UIStroke")
    ringStroke.Color = ringColor
    ringStroke.Thickness = 6
    ringStroke.Transparency = 1
    ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    ringStroke.Parent = ringFrame
    local ringConn = nil
    local cachedParryClient = nil
    local lastParryScan = 0
    local function isLiveParryClient(v)
        local char = LocalPlayer.Character
        if not (v and char and rawget(v, "character") == char) then return false end
        local tool = rawget(v, "tool")
        if tool == nil then return false end
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        return tool:IsDescendantOf(char) or (bp ~= nil and tool.Parent == bp)
    end
    local liteParry = nil
    local liteResultConn = nil
    local gcMissTool = nil
    local function getDaggerTool(char)
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        return (char and char:FindFirstChild("Parrying Dagger")) or (bp and bp:FindFirstChild("Parrying Dagger"))
    end
    local PARRY_GRAY, PARRY_READY = Color3.fromRGB(77, 77, 77), Color3.fromRGB(255, 255, 255)
    local TweenServiceP = game:GetService("TweenService")
    local function liteParryGradients()
        local list = {}
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return list end
        local pcGui = pg:FindFirstChild("Survivor") or pg:FindFirstChild("Survivor-con")
        local gen = pcGui and pcGui:FindFirstChild("Gen", true)
        local itemFrame = gen and gen:FindFirstChild("ItemFrame")
        local gui = itemFrame and itemFrame:FindFirstChild("Gui")
        local bar = gui and gui:FindFirstChild("Bar")
        local g = bar and bar:FindFirstChild("UIGradient")
        if g then list[#list + 1] = g end
        local mob = pg:FindFirstChild("Survivor-mob")
        local controls = mob and mob:FindFirstChild("Controls")
        local gm = controls and controls:FindFirstChild("Gui-mob")
        local mbar = gm and gm:FindFirstChild("Bar")
        local mg = mbar and mbar:FindFirstChild("UIGradient")
        if mg then list[#list + 1] = mg end
        return list
    end
    local function liteSetIconsColor(color)
        for _, g in ipairs(liteParryGradients()) do
            local holder = g.Parent and g.Parent.Parent
            if holder then
                local icon = holder:FindFirstChild("icon")
                if icon and icon:IsA("GuiObject") then pcall(function() icon.ImageColor3 = color end) end
                local outer = holder.Parent
                local gui = outer and outer:FindFirstChild("Gui")
                if gui and gui:IsA("GuiObject") then pcall(function() gui.ImageColor3 = color end) end
            end
        end
    end
    local function liteRefreshVisual(p)
        p.isParryOnCooldown = p.permanent or tick() < p.cdUntil
        local busy = p.isSilenced or p.isParryOnCooldown or p.isParryResolving
        liteSetIconsColor(busy and PARRY_GRAY or PARRY_READY)
    end
    local function liteSetBar(offsetY, tweenTime)
        for _, g in ipairs(liteParryGradients()) do
            g.Offset = Vector2.new(0, offsetY)
            if tweenTime then
                TweenServiceP:Create(g, TweenInfo.new(tweenTime, Enum.EasingStyle.Linear), {
                    Offset = Vector2.new(0, 0.25)
                }):Play()
            end
        end
    end
    local function getLiteParryClient()
        local char = LocalPlayer.Character
        local tool = getDaggerTool(char)
        if not (char and tool) then return nil end
        local folder = ReplicatedStorage:FindFirstChild("Remotes")
        local items = folder and folder:FindFirstChild("Items")
        local dagger = items and items:FindFirstChild("Parrying Dagger")
        local parryEvent = dagger and dagger:FindFirstChild("parry")
        local parryResult = dagger and dagger:FindFirstChild("parryResult")
        local mech = folder and folder:FindFirstChild("Mechanics")
        local slow = mech and mech:FindFirstChild("Slow")
        local humanoid = char:FindFirstChildOfClass("Humanoid")
        local rootPart = char:FindFirstChild("HumanoidRootPart")
        if not (parryEvent and humanoid and rootPart) then return nil end
        local pc = liteParry
        if not pc then
            pc = {
                _lite = true, cooldownToken = 0, lockDuration = 0.8,
                isParryOnCooldown = false, isParryResolving = false, isSilenced = false,
                cdUntil = 0, permanent = false,
            }
            pc._refreshVisual = liteRefreshVisual
            pc._freeFromParry = function(self)
                if self.parryTrack and self.parryTrack.IsPlaying then self.parryTrack:Stop(0.15) end
                if self.slow then pcall(function() self.slow:Fire(1, 0) end) end
            end
            liteParry = pc
        end
        if pc.character ~= char then
            pc.character, pc.parryTrack = char, nil
            pc.isParryResolving, pc.permanent, pc.cdUntil = false, false, 0
            pc.cooldownToken = pc.cooldownToken + 1
        end
        pc.tool, pc.humanoid, pc.rootPart = tool, humanoid, rootPart
        pc.parryEvent, pc.slow = parryEvent, slow
        pc.isSilenced = CollectionService:HasTag(char, "Silenced")
        pc.isParryOnCooldown = pc.permanent or tick() < pc.cdUntil
        if not pc.parryTrack then
            local animId = tostring(tool:GetAttribute("useanim") or "")
            local num = string.match(animId, "%d+")
            local animator = humanoid:FindFirstChildOfClass("Animator")
            if num and animator then
                pcall(function()
                    local a = Instance.new("Animation")
                    a.AnimationId = "rbxassetid://" .. num
                    pc.parryTrack = animator:LoadAnimation(a)
                    pc.parryTrack.Priority = Enum.AnimationPriority.Action
                end)
            end
        end
        if parryResult and not liteResultConn then
            liteResultConn = parryResult.OnClientEvent:Connect(function(_, cooldown, permanent, clear, character)
                local p = liteParry
                if not p or character ~= p.character then return end
                if clear == true then
                    p.permanent, p.cdUntil, p.isParryResolving = false, 0, false
                    p.cooldownToken = p.cooldownToken + 1
                    liteSetBar(0.25)
                    liteRefreshVisual(p)
                    return
                end
                if not (p.isParryResolving or p.permanent) then return end
                p.cooldownToken = p.cooldownToken + 1
                p.isParryResolving = false
                if permanent == true then
                    p.permanent = true
                    liteSetBar(0.75)
                    liteRefreshVisual(p)
                    return
                end
                p.permanent = false
                local cd = tonumber(cooldown)
                if cd and cd > 0 then
                    p.cdUntil = tick() + cd
                    liteSetBar(0.75, cd)
                    local token = p.cooldownToken
                    task.delay(cd, function()
                        if liteParry == p and p.cooldownToken == token then liteRefreshVisual(p) end
                    end)
                end
                liteRefreshVisual(p)
            end)
        end
        return pc
    end
    local parryBackupConn = nil
    local function ensureParryBackup()
        if parryBackupConn then return end
        local items = ReplicatedStorage:FindFirstChild("Remotes")
        items = items and items:FindFirstChild("Items")
        local dagger = items and items:FindFirstChild("Parrying Dagger")
        local result = dagger and dagger:FindFirstChild("parryResult")
        if not result then return end
        parryBackupConn = result.OnClientEvent:Connect(function(_, cooldown, permanent, clear, character)
            local pc = cachedParryClient
            if not pc or rawget(pc, "_lite") or rawget(pc, "character") ~= character then return end
            local tool, ch = rawget(pc, "tool"), rawget(pc, "character")
            if tool and ch and tool:IsDescendantOf(ch) then return end
            if clear == true then
                if type(pc._clearCooldown) == "function" then pcall(pc._clearCooldown, pc) end
                return
            end
            if not (pc.isParryResolving or pc.isParryLocked) then return end
            if permanent == true then
                if type(pc._startPermanentCooldown) == "function" then pcall(pc._startPermanentCooldown, pc) end
                return
            end
            local cd = tonumber(cooldown)
            if cd and cd > 0 and type(pc._startCooldown) == "function" then
                pcall(pc._startCooldown, pc, cd)
                return
            end
            pc.isParryResolving = false
            pcall(pc._refreshVisual, pc)
        end)
    end
    local function getParryClient(force)
        if isLiveParryClient(cachedParryClient) and not cachedParryClient._lite then return cachedParryClient end
        local char = LocalPlayer.Character
        local tool = getDaggerTool(char)
        if not tool then
            cachedParryClient = nil
            return nil
        end
        local lp = liteParry
        if lp and lp.character == char and (lp.permanent or lp.isParryResolving or tick() < (lp.cdUntil or 0)) then
            cachedParryClient = getLiteParryClient()
            return cachedParryClient
        end
        if gcMissTool == tool and tick() - lastParryScan < 5 then
            cachedParryClient = getLiteParryClient()
            return cachedParryClient
        end
        cachedParryClient = nil
        if not force and tick() - lastParryScan < 1 then return nil end
        lastParryScan = tick()
        local function isGameClient(t)
            return not rawget(t, "_lite") and isLiveParryClient(t)
        end
        hookParryClass()
        cachedParryClient = regFind("parry", isGameClient)
            or (gcMissTool ~= tool and gcFindTable({ "daggerFolder", "cooldownToken" }, isGameClient)) or nil
        if cachedParryClient then ensureParryBackup() end
        if not cachedParryClient then
            gcMissTool = tool
            cachedParryClient = getLiteParryClient()
        end
        return cachedParryClient
    end
    local s3 = SurTab:AddSection("Auto Parry [BETA]")
    local parryToggleRef = nil
    local parryBtnRef = nil
    local parryShortcutVal = false
    local parryHotkey = Enum.KeyCode.P
    local parryHotkeyStr = "P"
    local function toggleParryShortcut()
        if not parryToggleRef then return end
        local newVal = not parryEnabled
        parryToggleRef:SetValue(newVal)
        Notify("Auto Parry", newVal and "Auto Parry ON" or "Auto Parry OFF")
    end
    local function updateVisualRing()
        if not ringConn then
            ringConn = RunService.RenderStepped:Connect(function()
                if not (parryEnabled and showRing) then
                    ringStroke.Transparency = 1
                    return
                end
                local team = LocalPlayer.Team
                if not team or not team.Name:lower():find("survivor") then
                    ringStroke.Transparency = 1
                    return
                end
                local hasDagger = LocalPlayer:GetAttribute("EquippedItem") == "Parrying Dagger"
                if not hasDagger then
                    ringStroke.Transparency = 1
                    return
                end
                local char = LocalPlayer.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if root then
                    local r = math.max(parryRange, CONTACT_RANGE)
                    visualRing.Size = Vector3.new(r * 2, 0.1, r * 2)
                    visualRing.CFrame = CFrame.new(root.Position - Vector3.new(0, 3, 0))
                    ringStroke.Transparency = 0.15
                else
                    ringStroke.Transparency = 1
                end
            end)
        end
    end
    s3:AddToggle({
        Title    = "Enable Auto Parry Shortcut",
        Default  = false,
        Callback = function(val)
            parryShortcutVal = val
            if val then
                if not parryBtnRef then
                    parryBtnRef = Library.FeatureHUDManager:AddButton("Auto Parry", function()
                        toggleParryShortcut()
                    end, parryHotkeyStr)
                    TeamHUDManager.Register(parryBtnRef, "Survivor")
                end
            else
                if parryBtnRef then
                    Library.FeatureHUDManager:RemoveButton(parryBtnRef)
                    parryBtnRef = nil
                end
            end
        end,
    })
    s3:AddHotkey({
        Title    = "Auto Parry Hotkey",
        Default  = "P",
        Callback = function(k, kStr)
            parryHotkey = k
            parryHotkeyStr = kStr
            if parryBtnRef then parryBtnRef:UpdateHotkey(kStr) end
            Notify("Hotkey", "Auto Parry Hotkey set to: " .. kStr)
        end,
    })
    UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if parryShortcutVal and input.KeyCode == parryHotkey then
            toggleParryShortcut()
        end
    end)
    parryToggleRef = s3:AddToggle({
        Title    = "Enable Auto Parry",
        Default  = false,
        Callback = function(v)
            parryEnabled = v
            for _, cList in pairs(killerConns) do
                for _, conn in ipairs(cList) do pcall(function() conn:Disconnect() end) end
            end
            killerConns = {}
            for _, c in ipairs(parryConns) do pcall(function() c:Disconnect() end) end
            parryConns = {}
            if not v then
                ringStroke.Transparency = 1
                isParryResolving  = false
                isParryOnCooldown = false
                return
            end
            updateVisualRing()
            updateVisualRing()
            local ATTACK_ANIMS = {
                ["rbxassetid://110355011987939"] = true,
                ["rbxassetid://105374834496520"] = true,
                ["rbxassetid://113255068724446"] = true,
                ["rbxassetid://117042998468241"] = true,
                ["rbxassetid://122812055447896"] = true,
                ["rbxassetid://118907603246885"] = true,
                ["rbxassetid://129784271201071"] = true,
                ["rbxassetid://121216847022485"] = true,
                ["rbxassetid://138720291317243"] = true,
                ["rbxassetid://115244153053858"] = true,
                ["rbxassetid://117070354890871"] = true,
                ["rbxassetid://73426590603915"]  = true,
                ["rbxassetid://111471189402744"] = true,
                ["rbxassetid://135002183282873"] = true,
                ["rbxassetid://113499071528107"] = true,
                ["rbxassetid://138606330835999"] = true,
                ["rbxassetid://129918027564423"] = true,
                ["rbxassetid://111920872708571"] = true,
                ["rbxassetid://130593238885843"] = true,
                ["rbxassetid://106871536134254"] = true,
                ["rbxassetid://74968262036854"] = true,
                ["rbxassetid://82666958311998"] = true,
                ["rbxassetid://98163597193511"] = true,
                ["rbxassetid://114699370608778"] = true,
                ["rbxassetid://78935059863801"]  = true,
                ["rbxassetid://92098503722633"]  = true,
                ["rbxassetid://84093948968516"]  = true,
                ["rbxassetid://138045669415653"] = true,
                ["rbxassetid://137688077908355"] = true,
                ["rbxassetid://78432063483146"]  = true,
                ["rbxassetid://77081789642514"]  = true,
                ["rbxassetid://133963973694098"] = true,
                ["rbxassetid://132817836308238"] = true,
                ["rbxassetid://139369275981139"] = true,
                ["rbxassetid://83333467665074"]  = true,
                ["rbxassetid://127417297154354"] = true,
                ["rbxassetid://81963230963908"]  = true,
                ["rbxassetid://84926129581106"]  = true,
                ["rbxassetid://101636125032002"] = true,
                ["rbxassetid://125430111937587"] = true,
                ["rbxassetid://95934119190708"]  = true,
                ["rbxassetid://113691709436161"] = true,
                ["rbxassetid://129626174716003"] = true,
                ["rbxassetid://75618342544502"]  = true,
                ["rbxassetid://79310600168078"]  = true,
                ["rbxassetid://93902163029544"]  = true,
                ["rbxassetid://104540716539347"] = true,
            }
            local WINDUP_ANIMS = {
                ["rbxassetid://98163597193511"] = 0.85,
                ["rbxassetid://114699370608778"] = 0.5,
            }
            local LUNGE_ANIMS = {
                ["rbxassetid://113255068724446"] = true,
                ["rbxassetid://105374834496520"] = true,
                ["rbxassetid://115244153053858"] = true,
                ["rbxassetid://117070354890871"] = true,
                ["rbxassetid://138720291317243"] = true,
                ["rbxassetid://127417297154354"] = true,
                ["rbxassetid://84926129581106"]  = true,
                ["rbxassetid://125430111937587"] = true,
                ["rbxassetid://117042998468241"] = true,
                ["rbxassetid://129918027564423"] = true,
                ["rbxassetid://129626174716003"] = true,
                ["rbxassetid://135002183282873"] = true,
                ["rbxassetid://93902163029544"]  = true,
                ["rbxassetid://104540716539347"] = true,
            }
            local function animKey(id)
                local n = string.match(tostring(id or ""), "%d+")
                return n and ("rbxassetid://" .. n) or ""
            end
            local FACE_DOT = 0.4
            local HIT_DELAY = 0.2
            local LUNGE_LEAD = 0.15
            local RENDER_LAG = 0.05
            local MIN_MOVE_SPEED = 4
            local MOVE_DOT = 0.5
            local losParams = RaycastParams.new()
            losParams.FilterType = Enum.RaycastFilterType.Exclude
            losParams.IgnoreWater = true
            losParams.RespectCanCollide = true
            local losCharsT = 0
            local function hasLineOfSight(killerRoot, myRoot)
                local now = os.clock()
                if now - losCharsT > 1 then
                    losCharsT = now
                    local chars = {}
                    for _, pl in ipairs(Players:GetPlayers()) do
                        if pl.Character then chars[#chars + 1] = pl.Character end
                    end
                    losParams.FilterDescendantsInstances = chars
                end
                local hit = workspace:Raycast(myRoot.Position, killerRoot.Position - myRoot.Position, losParams)
                return hit == nil
            end
            local killerVel = {}
            local velSample = {}
            local VEL_WINDOW = 0.12
            local function sampleVel(key, r, now)
                local s = velSample[key]
                if not s or s.root ~= r then
                    s = { root = r, hist = {} }
                    velSample[key] = s
                end
                local h = s.hist
                h[#h + 1] = { t = now, p = r.Position }
                while #h > 2 and now - h[2].t >= VEL_WINDOW do table.remove(h, 1) end
                local a, b = h[1], h[#h]
                if b.t - a.t >= 0.05 then
                    killerVel[key] = (b.p - a.p) / (b.t - a.t)
                end
            end
            local lastVelTrack = 0
            local function trackVelocities()
                local now = tick()
                if now - lastVelTrack < 1 / 30 then return end
                lastVelTrack = now
                for _, pl in ipairs(Players:GetPlayers()) do
                    local ch = pl.Character
                    local r = ch and ch:FindFirstChild("HumanoidRootPart")
                    if r then sampleVel(pl, r, now) end
                end
                for key in pairs(killerConns) do
                    if typeof(key) == "Instance" and key:IsA("Model") then
                        local r = key:FindFirstChild("HumanoidRootPart")
                        if r then sampleVel(key, r, now) end
                    end
                end
            end
            local snap = {}
            local netRemote = ReplicatedStorage:FindFirstChild("Remotes")
            netRemote = netRemote and netRemote:FindFirstChild("Mechanics")
            netRemote = netRemote and netRemote:FindFirstChild("NetRemote")
            if netRemote then
                table.insert(parryConns, netRemote.OnClientEvent:Connect(function(p)
                    if type(p) ~= "table" or p.kind ~= "Snapshot" or type(p.data) ~= "table" then return end
                    local t = tonumber(p.data.t)
                    if not t then return end
                    local now = tick()
                    for _, e in pairs(p.data.players or {}) do
                        if type(e) == "table" and e.id and typeof(e.pos) == "Vector3" then
                            local s = snap[e.id]
                            if not s then
                                snap[e.id] = { pos = e.pos, t = t, at = now, baseP = e.pos, baseT = t, vel = Vector3.zero }
                            elseif t > s.t then
                                s.pos, s.t, s.at = e.pos, t, now
                                if t - s.baseT >= 0.05 then
                                    s.vel = (e.pos - s.baseP) / (t - s.baseT)
                                    s.baseP, s.baseT = e.pos, t
                                end
                            end
                        end
                    end
                end))
            end
            local function killerState(pl, killerRoot, velKey)
                local s = pl and snap[pl.UserId]
                if s and tick() - s.at < 0.5 then
                    return s.pos + s.vel * math.min(tick() - s.at, 0.2), s.vel
                end
                local v = killerVel[velKey or pl] or Vector3.zero
                return killerRoot.Position + v * RENDER_LAG, v
            end
            local DASH_WIDTH = 6
            local function dashPathHitsMe(killerRoot, myPos)
                local look = killerRoot.CFrame.LookVector
                local fl = Vector3.new(look.X, 0, look.Z)
                if fl.Magnitude == 0 then return true end
                fl = fl.Unit
                local to = Vector3.new(myPos.X - killerRoot.Position.X, 0, myPos.Z - killerRoot.Position.Z)
                local along = to:Dot(fl)
                if along <= 0 then return false end
                local lateral = (to - fl * along).Magnitude
                return lateral <= DASH_WIDTH
            end
            local function isComingAtMe(vel, killerPos, myPos, dist)
                if dist <= CONTACT_RANGE then return true end
                local flatVel = Vector3.new(vel.X, 0, vel.Z)
                if flatVel.Magnitude < MIN_MOVE_SPEED then return false end
                local toMe = Vector3.new(myPos.X - killerPos.X, 0, myPos.Z - killerPos.Z)
                if toMe.Magnitude == 0 then return true end
                return flatVel.Unit:Dot(toMe.Unit) >= MOVE_DOT
            end
            local function isFacingMe(killerRoot, killerPos, myPos)
                local look = killerRoot.CFrame.LookVector
                local flatLook = Vector3.new(look.X, 0, look.Z)
                local toMe = Vector3.new(myPos.X - killerPos.X, 0, myPos.Z - killerPos.Z)
                if flatLook.Magnitude == 0 or toMe.Magnitude == 0 then return true end
                return flatLook.Unit:Dot(toMe.Unit) >= FACE_DOT
            end
            local function canParry(pc)
                if pc.isParryOnCooldown or pc.isParryResolving or pc.isSilenced then return false end
                if not isLiveParryClient(pc) then return false end
                local ch = pc.character
                return not (ch:GetAttribute("Trapped") or ch:GetAttribute("IsCarried") or ch:GetAttribute("IsHooked"))
            end
            local function fireParry(pc, killerRoot)
                local character, rootPart, humanoid = pc.character, pc.rootPart, pc.humanoid
                if not (character and rootPart and humanoid) then return end
                local autoRotate = humanoid.AutoRotate
                local lands = character:GetAttribute("ParryLands") or 0
                local token = pc.cooldownToken
                local tool = pc.tool
                local equippedByUs = false
                if tool and tool.Parent ~= character then
                    pcall(function() humanoid:EquipTool(tool) end)
                    equippedByUs = true
                    RunService.Heartbeat:Wait()
                end
                pc.isParryResolving = true
                pcall(pc._refreshVisual, pc)
                pc.parryEvent:FireServer(character)
                if equippedByUs then
                    task.spawn(function()
                        local untilT = os.clock() + 2
                        while pc.isParryResolving and os.clock() < untilT do task.wait(0.05) end
                        task.wait(0.1)
                        if tool.Parent == character and LocalPlayer.Character == character then
                            pcall(function() humanoid:UnequipTools() end)
                        end
                    end)
                end
                humanoid.AutoRotate = false
                if killerRoot then
                    local lockUntil = tick() + (tonumber(pc.lockDuration) or 0.8)
                    task.spawn(function()
                        while tick() < lockUntil and rootPart.Parent and killerRoot.Parent do
                            local d = killerRoot.Position - rootPart.Position
                            d = Vector3.new(d.X, 0, d.Z)
                            if d.Magnitude > 0 then
                                rootPart.CFrame = CFrame.new(rootPart.Position, rootPart.Position + d.Unit)
                            end
                            RunService.Heartbeat:Wait()
                        end
                    end)
                end
                local track = pc.parryTrack
                if track then pcall(function() track:Play() end) end
                CollectionService:AddTag(rootPart, "doing action")
                pcall(function() pc.slow:Fire(0, 1, 0) end)
                task.delay(3, function()
                    if pc.isParryResolving and pc.cooldownToken == token then
                        pc.isParryResolving = false
                        pcall(pc._refreshVisual, pc)
                    end
                end)
                if track then
                    local deadline = os.clock() + math.max(track.Length + 2, 5)
                    while track.IsPlaying and os.clock() < deadline and LocalPlayer.Character == character
                        and (character:GetAttribute("ParryLands") or 0) == lands do
                        task.wait()
                    end
                end
                if LocalPlayer.Character == character and (character:GetAttribute("ParryLands") or 0) > lands then
                    pcall(pc._freeFromParry, pc)
                end
                if LocalPlayer.Character == character and not (character:GetAttribute("IsCarried") or character:GetAttribute("IsHooked")) then
                    humanoid.AutoRotate = autoRotate
                end
                if rootPart.Parent then
                    CollectionService:RemoveTag(rootPart, "doing action")
                end
            end
            local spentNotified = nil
            local function doParry(killerChar, animId, track)
                if not parryEnabled then return end
                local pc = getParryClient()
                if not pc then return end
                local myChar = LocalPlayer.Character
                if pc.isParryOnCooldown and myChar and myChar:GetAttribute("ParrySpent")
                    and spentNotified ~= pc.cooldownToken then
                    spentNotified = pc.cooldownToken
                    Notify("Auto Parry", "Dagger sudah terpakai (ParrySpent): parry baru bisa lagi setelah dipulihkan server.")
                end
                if not canParry(pc) then return end
                local char = LocalPlayer.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if not char or not root then return end
                if killerChar then
                    local killerRoot = killerChar:FindFirstChild("HumanoidRootPart")
                    if not killerRoot then return end
                    local ping = 0
                    pcall(function() ping = LocalPlayer:GetNetworkPing() end)
                    ping = math.clamp(ping, 0, 0.3)
                    local windupTime = WINDUP_ANIMS[animId]
                    if windupTime then
                        local compWait = math.max(0, windupTime - ping)
                        if compWait > 0 then
                            task.wait(compWait)
                        end
                    end
                    local isLunge = LUNGE_ANIMS[animId] == true
                    local thresh = windupTime and (parryRange + 70) or CONTACT_RANGE
                    local outerRange = math.max(parryRange, CONTACT_RANGE)
                    local startT = tick()
                    local triggered = false
                    local maxWait = windupTime and 0.45 or (isLunge and 1.5 or 0.8)
                    local killerPlayer = Players:GetPlayerFromCharacter(killerChar)
                    while tick() - startT < maxWait do
                        if not killerRoot.Parent or not root.Parent then return end
                        local killerPos, vel = killerState(killerPlayer, killerRoot, killerPlayer or killerChar)
                        if track and not track.IsPlaying and tick() - startT > 0.1 then break end
                        pcall(function() ping = math.clamp(LocalPlayer:GetNetworkPing(), 0, 0.3) end)
                        local lead = ping
                        if isLunge then
                            lead = math.min(LUNGE_LEAD + ping, 0.45)
                        elseif not windupTime then
                            lead = math.max(0, HIT_DELAY - (tick() - startT)) + ping
                        end
                        local predictedKillerPos = killerPos + (vel * lead)
                        local myVel = killerVel[LocalPlayer] or Vector3.zero
                        local predictedMyPos = root.Position + (myVel * math.max(0, lead - ping))
                        local predictedDist = (predictedKillerPos - predictedMyPos).Magnitude
                        local aimOk
                        if windupTime then
                            aimOk = dashPathHitsMe(killerRoot, root.Position)
                        else
                            aimOk = isComingAtMe(vel, predictedKillerPos, root.Position, predictedDist)
                        end
                        local nowDist = (killerPos - root.Position).Magnitude
                        if predictedDist <= thresh
                            and (windupTime or nowDist <= outerRange)
                            and isFacingMe(killerRoot, predictedKillerPos, root.Position)
                            and aimOk
                            and hasLineOfSight(killerRoot, root) then
                            triggered = true
                            break
                        end
                        RunService.Heartbeat:Wait()
                    end
                    if not triggered then return end
                end
                if not canParry(pc) then return end
                local ok, err = pcall(fireParry, pc, killerChar and killerChar:FindFirstChild("HumanoidRootPart"))
                if not ok then
                    pc.isParryResolving = false
                    warn("[Lynx Auto Parry] " .. tostring(err))
                end
            end
            local function disconnectKiller(pl)
                if killerConns[pl] then
                    for _, conn in ipairs(killerConns[pl]) do
                        pcall(function() conn:Disconnect() end)
                    end
                    killerConns[pl] = nil
                end
            end
            local function hookKiller(pl)
                if not parryEnabled then return end
                if pl == LocalPlayer then return end
                disconnectKiller(pl)
                local char = pl.Character
                if not char then return end
                local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10)
                if not hum then return end
                local animator = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 10)
                if not animator or not parryEnabled or pl.Character ~= char then return end
                disconnectKiller(pl)
                local conns = {}
                table.insert(conns, animator.AnimationPlayed:Connect(function(track)
                    local id = animKey(track.Animation and track.Animation.AnimationId)
                    if not ATTACK_ANIMS[id] then return end
                    if not parryEnabled then return end
                    task.spawn(function() doParry(char, id, track) end)
                end))
                killerConns[pl] = conns
            end
            local function isBotKiller(m)
                return m:IsA("Model") and m:GetAttribute("MorphedKiller") ~= nil
                    and not Players:GetPlayerFromCharacter(m)
            end
            local function hookBotKiller(model)
                if not parryEnabled or killerConns[model] then return end
                local hum = model:FindFirstChildOfClass("Humanoid")
                local animator = hum and hum:FindFirstChildOfClass("Animator")
                if not animator then return end
                local conns = {}
                table.insert(conns, animator.AnimationPlayed:Connect(function(track)
                    local id = animKey(track.Animation and track.Animation.AnimationId)
                    if not ATTACK_ANIMS[id] or not parryEnabled then return end
                    task.spawn(function() doParry(model, id, track) end)
                end))
                table.insert(conns, model.AncestryChanged:Connect(function()
                    if not model:IsDescendantOf(workspace) then disconnectKiller(model) end
                end))
                killerConns[model] = conns
            end
            table.insert(parryConns, RunService.Heartbeat:Connect(trackVelocities))
            local lastWarm = 0
            table.insert(parryConns, RunService.Heartbeat:Connect(function()
                if tick() - lastWarm < 2 then return end
                lastWarm = tick()
                local team = LocalPlayer.Team
                local char = LocalPlayer.Character
                local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
                if team and team.Name == "Survivors" and char and (char:FindFirstChild("Parrying Dagger")
                    or (bp and bp:FindFirstChild("Parrying Dagger"))) then
                    getParryClient()
                end
                if team and team.Name == "Survivors" then
                    for _, m in ipairs(workspace:GetChildren()) do
                        if isBotKiller(m) then hookBotKiller(m) end
                    end
                end
            end))
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= LocalPlayer then
                    task.spawn(hookKiller, pl)
                    table.insert(parryConns, pl.CharacterAdded:Connect(function(newChar)
                        task.wait(1)
                        hookKiller(pl)
                    end))
                end
            end
            table.insert(parryConns, Players.PlayerAdded:Connect(function(pl)
                table.insert(parryConns, pl.CharacterAdded:Connect(function()
                    task.wait(1)
                    hookKiller(pl)
                end))
            end))
            table.insert(parryConns, Players.PlayerRemoving:Connect(function(pl)
                disconnectKiller(pl)
            end))
            table.insert(parryConns, LocalPlayer.CharacterAdded:Connect(function()
                isParryResolving  = false
                isParryOnCooldown = false
                cachedParryClient = nil
            end))
        end,
    })
    s3:AddInput({
        Title    = "Parry Range (studs)",
        Default  = "20",
        Callback = function(v)
            local n = tonumber(v)
            if n then parryRange = math.max(1, n) end
        end,
    })
    s3:AddToggle({
        Title    = "Show Visual Range (Ring)",
        Default  = false,
        Callback = function(v)
            showRing = v
            updateVisualRing()
        end,
    })
    s3:AddDropdown({
        Title   = "Ring Color",
        Options = {"Red", "White", "Green", "Blue", "Yellow", "Purple", "Cyan", "Pink"},
        Default = "Red",
        Callback = function(v)
            if v == "Red" then ringColor = Color3.fromRGB(255, 50, 50)
            elseif v == "White" then ringColor = Color3.fromRGB(255, 255, 255)
            elseif v == "Green" then ringColor = Color3.fromRGB(50, 255, 50)
            elseif v == "Blue" then ringColor = Color3.fromRGB(50, 100, 255)
            elseif v == "Yellow" then ringColor = Color3.fromRGB(255, 255, 50)
            elseif v == "Purple" then ringColor = Color3.fromRGB(150, 50, 255)
            elseif v == "Cyan" then ringColor = Color3.fromRGB(50, 255, 255)
            elseif v == "Pink" then ringColor = Color3.fromRGB(255, 100, 200)
            end
            ringStroke.Color = ringColor
        end
    })
end
task.wait()
do
    local moonwalkEnabled = false
    local moonwalkKey = Enum.KeyCode.X
    local moonwalking = false
    local RunService = game:GetService("RunService")
    local moonwalkConnName = "MoonwalkMacroLoop"
    local mwButtonHeld = false
    local mwSection = SurTab:AddSection("Moonwalk Mode")
    local stopMoonwalk
    local function startMoonwalk()
        if moonwalking then return end
        moonwalking = true
        local moonwalkTime = 0
        local totalActiveTime = 0
        local isLeft = true
        local controls = nil
        pcall(function()
            local PlayerModule = require(LocalPlayer.PlayerScripts:WaitForChild("PlayerModule"))
            controls = PlayerModule:GetControls()
        end)
        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local startForward = root and root.CFrame.LookVector or Vector3.new(0, 0, -1)
        startForward = Vector3.new(startForward.X, 0, startForward.Z).Unit
        local startRight = Vector3.new(startForward.Z, 0, -startForward.X)
        local baseRot = CFrame.lookAt(Vector3.zero, startForward)
        RunService:BindToRenderStep(moonwalkConnName, Enum.RenderPriority.Character.Value + 5, function(dt)
            if not mwButtonHeld and not game:GetService("UserInputService"):IsKeyDown(moonwalkKey) then
                task.defer(stopMoonwalk)
                return
            end
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if not hum or not root then return end
            hum.AutoRotate = false
            moonwalkTime = moonwalkTime + dt
            if moonwalkTime >= 0.07 then
                moonwalkTime = 0
                isLeft = not isLeft
            end
            local strafe = isLeft and -1 or 1
            local combined = (startRight * strafe) + (-startForward)
            if combined.Magnitude > 1 then
                combined = combined.Unit
            end
            hum:Move(combined, false)
            local targetAngle = isLeft and 75 or -75
            local lookVector = (baseRot * CFrame.Angles(0, math.rad(targetAngle), 0)).LookVector
            local targetRot = CFrame.lookAt(Vector3.zero, Vector3.new(lookVector.X, 0, lookVector.Z))
            local currentRot = root.CFrame - root.Position
            root.CFrame = CFrame.new(root.Position) * currentRot:Lerp(targetRot, 15 * dt)
        end)
    end
    stopMoonwalk = function()
        if not moonwalking then return end
        moonwalking = false
        RunService:UnbindFromRenderStep(moonwalkConnName)
        pcall(function()
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local controls = require(LocalPlayer.PlayerScripts:WaitForChild("PlayerModule")):GetControls()
            if hum then
                hum.AutoRotate = true
                if controls then
                    hum:Move(controls:GetMoveVector(), true)
                end
            end
        end)
    end
    local mobileButton = nil
    local function setupMobileButton(visible)
        local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
        if not playerGui then return end
        local activeMob = playerGui:FindFirstChild("Survivor-mob") or playerGui:FindFirstChild("Spectator")
        if not activeMob then return end
        local controls = activeMob:FindFirstChild("Controls")
        if not controls then return end
        local sprintBtn = controls:FindFirstChild("sprint")
        if not sprintBtn then return end
        if not mobileButton or not mobileButton.Parent or mobileButton.Parent ~= controls then
            if mobileButton then mobileButton:Destroy() end
            mobileButton = sprintBtn:Clone()
            mobileButton.Name = "MoonwalkBtn"
            for _, child in ipairs(mobileButton:GetDescendants()) do
                if child:IsA("LocalScript") or child:IsA("Script") then
                    child:Destroy()
                end
            end
            mobileButton.Parent = controls
            local height = sprintBtn.AbsoluteSize.Y
            if height == 0 then
                if sprintBtn.Size.Y.Offset > 0 then height = sprintBtn.Size.Y.Offset else height = 60 end
            end
            local width = sprintBtn.AbsoluteSize.X
            if width == 0 then
                if sprintBtn.Size.X.Offset > 0 then width = sprintBtn.Size.X.Offset else width = 60 end
            end
            local yOffset = height * 1.9
            local xOffset = width * 1.6
            mobileButton.Position = UDim2.new(
                sprintBtn.Position.X.Scale, sprintBtn.Position.X.Offset + xOffset,
                sprintBtn.Position.Y.Scale, sprintBtn.Position.Y.Offset - yOffset
            )
            local icon = mobileButton:FindFirstChild("Icon") or mobileButton:FindFirstChildWhichIsA("ImageLabel")
            if icon then icon.Visible = false end
            local textLbl = Instance.new("TextLabel")
            textLbl.Name = "MWText"
            textLbl.Size = UDim2.new(0.55, 0, 0.55, 0)
            textLbl.Position = UDim2.new(0.225, 0, 0.225, 0)
            textLbl.BackgroundTransparency = 1
            textLbl.Text = "MW"
            textLbl.TextColor3 = Color3.new(1, 1, 1)
            textLbl.TextScaled = true
            textLbl.Font = Enum.Font.GothamBold
            textLbl.Parent = mobileButton
            if mobileButton:IsA("GuiButton") then
                mobileButton.Active = false
            end
            local activeInput = nil
            mobileButton.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                    if activeInput then return end
                    activeInput = input
                    mwButtonHeld = true
                    startMoonwalk()
                    local conn
                    conn = input.Changed:Connect(function()
                        if input.UserInputState == Enum.UserInputState.End then
                            activeInput = nil
                            mwButtonHeld = false
                            stopMoonwalk()
                            if conn then conn:Disconnect(); conn = nil end
                        end
                    end)
                end
            end)
        end
        mobileButton.Visible = visible
    end
    local playerGui = LocalPlayer:WaitForChild("PlayerGui")
    playerGui.ChildAdded:Connect(function(child)
        if (child.Name == "Survivor-mob" or child.Name == "Spectator") and moonwalkEnabled then
            task.delay(1, function()
                setupMobileButton(moonwalkEnabled)
            end)
        end
    end)
    local mwPcIndicatorRef = nil
    local mwHotkeyStr = "X"
    mwSection:AddToggle({
        Title    = "Enable Moonwalk (Hold Hotkey/Button)",
        Default  = false,
        Callback = function(v)
            moonwalkEnabled = v
            pcall(function() setupMobileButton(v) end)
            local isMobile = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").MouseEnabled
            if not isMobile then
                if v then
                    if not mwPcIndicatorRef then
                        mwPcIndicatorRef = Library.FeatureHUDManager:AddPCIndicator("Moonwalk", mwHotkeyStr)
                        TeamHUDManager.Register(mwPcIndicatorRef, "Survivor")
                    end
                else
                    if mwPcIndicatorRef then
                        Library.FeatureHUDManager:RemoveButton(mwPcIndicatorRef)
                        mwPcIndicatorRef = nil
                    end
                end
            end
            if not v then stopMoonwalk() end
        end,
    })
    mwSection:AddHotkey({
        Title    = "Moonwalk Hotkey",
        Default  = "X",
        Callback = function(k, kStr)
            moonwalkKey = k
            mwHotkeyStr = kStr
            if mwPcIndicatorRef then mwPcIndicatorRef:UpdateHotkey(kStr) end
            Notify("Hotkey", "Moonwalk Hotkey set to: " .. kStr)
        end,
    })
    game:GetService("UserInputService").InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if input.KeyCode == moonwalkKey and moonwalkEnabled then
            startMoonwalk()
        end
    end)
    game:GetService("UserInputService").InputEnded:Connect(function(input, gpe)
        if input.KeyCode == moonwalkKey then
            stopMoonwalk()
        end
    end)
end
task.wait()
do
    local s = SurTab:AddSection("Survival Utility")
    s:AddToggle({
        Title    = "No Fall Damage",
        Default  = false,
        Callback = function(v)
            _G.NoFallDamageEnabled = v
        end,
    })
    local CollectionService = game:GetService("CollectionService")
    local healNearbyEnabled = false
    local healThread = nil
    local healTarget = nil
    local healCtrl, healCtrlChar = nil, nil
    local healPauseUntil = 0
    local HEAL_KILLER_STOP = 20
    local HealSurvivorActions, HealConfig, HealControls
    pcall(function() HealSurvivorActions = require(ReplicatedStorage.Modules.Survivors.SurvivorActions) end)
    pcall(function() HealConfig = require(ReplicatedStorage.Modules.Survivors.SurvivorConfig) end)
    local function healRange()
        return ((HealConfig and HealConfig.DETECTION_RADIUS) or 4) + 1
    end
    local healScanGate = makeScanGate()
    local function getHealCtrl(char)
        if healCtrl and healCtrlChar == char then return healCtrl end
        local function isMine(t) return rawget(t, "character") == char and rawget(t, "prompts") ~= nil end
        healCtrl = regFind("act", isMine)
        if not healCtrl and gcTableCheap and healScanGate(char) then
            healCtrl = gcFindTable({ "character", "state", "prompts", "script" }, isMine)
        end
        healCtrlChar = healCtrl and char
        return healCtrl
    end
    local function wantsToMove()
        if not HealControls then
            pcall(function()
                HealControls = require(LocalPlayer.PlayerScripts:WaitForChild("PlayerModule", 5)):GetControls()
            end)
        end
        local ok, mv = pcall(function() return HealControls:GetMoveVector() end)
        return ok and typeof(mv) == "Vector3" and mv.Magnitude > 0.1
    end
    local function killerNear(pos)
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer and pl.Team and pl.Team.Name == "Killer" then
                local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
                if r and (r.Position - pos).Magnitude < HEAL_KILLER_STOP then return true end
            end
        end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and m:GetAttribute("MorphedKiller") and not Players:GetPlayerFromCharacter(m) then
                local r = m:FindFirstChild("HumanoidRootPart")
                if r and (r.Position - pos).Magnitude < HEAL_KILLER_STOP then return true end
            end
        end
        return false
    end
    local function healCandidates()
        local list, seen = {}, {}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer and pl.Character then
                seen[pl.Character] = true
                list[#list + 1] = pl.Character
            end
        end
        for _, tag in ipairs({ "SurvivorBot", "VDHealTestDummy" }) do
            for _, m in ipairs(CollectionService:GetTagged(tag)) do
                if m:IsA("Model") and not seen[m] and m:IsDescendantOf(workspace) then
                    seen[m] = true
                    list[#list + 1] = m
                end
            end
        end
        return list
    end
    local healRay = RaycastParams.new()
    healRay.FilterType = Enum.RaycastFilterType.Exclude
    local function canHealTarget(myChar, myRoot, hrp, maxDist)
        local char = hrp and hrp.Parent
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not (hum and hum.Health > 0 and hrp:IsDescendantOf(workspace)) then return false end
        if hrp:GetAttribute("CanGetHealed") ~= true then return false end
        if char:GetAttribute("IsHooked") or char:GetAttribute("IsCarried") then return false end
        if CollectionService:HasTag(hrp, "doing action") and healTarget ~= hrp then return false end
        local dist = (hrp.Position - myRoot.Position).Magnitude
        if dist > maxDist then return false end
        if dist < 3.5 then return true end
        healRay.FilterDescendantsInstances = { myChar }
        local hit = workspace:Raycast(myRoot.Position, hrp.Position - myRoot.Position, healRay)
        return hit ~= nil and hit.Instance:IsDescendantOf(char)
    end
    local function stopHealNearby()
        local target = healTarget
        healTarget = nil
        local char = LocalPlayer.Character
        local ci = char and char:FindFirstChild("CheckInterractable")
        if not (target and ci and ci:GetAttribute("isHealing")) then return end
        local ctrl = getHealCtrl(char)
        if ctrl and HealSurvivorActions and ctrl.state and ctrl.state.currentHealPoint == target then
            pcall(HealSurvivorActions.stopHeal, ctrl)
            ctrl.state.activeMouseAction = nil
        end
    end
    local BUSY_HEAL = { "isVaulting", "isSliding", "isDroppingPallet", "isRepairing", "isHealing", "isUnhooking", "isExiting" }
    local function healStep()
        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local ci = char and char:FindFirstChild("CheckInterractable")
        if not (root and hum and ci) or not (LocalPlayer.Team and LocalPlayer.Team.Name == "Survivors") then
            healTarget = nil
            return
        end
        if healTarget then
            local stop = wantsToMove() or killerNear(root.Position)
                or not ci:GetAttribute("isHealing")
                or not canHealTarget(char, root, healTarget, healRange() + 1)
            if stop then
                if wantsToMove() then healPauseUntil = tick() + 2 end
                stopHealNearby()
            end
            return
        end
        if tick() < healPauseUntil then return end
        if _G.LynxKaitunStop then return end
        if hum.Health <= 50 or wantsToMove() or killerNear(root.Position) then return end
        if char:GetAttribute("Trapped") or char:GetAttribute("IsHooked") or char:GetAttribute("IsCarried")
            or char:GetAttribute("Knocked") or CollectionService:HasTag(root, "doing action") then
            return
        end
        for _, k in ipairs(BUSY_HEAL) do
            if ci:GetAttribute(k) then return end
        end
        local best, bestDist = nil, healRange()
        for _, m in ipairs(healCandidates()) do
            local hrp = m:FindFirstChild("HumanoidRootPart")
            if hrp and canHealTarget(char, root, hrp, bestDist) then
                best, bestDist = hrp, (hrp.Position - root.Position).Magnitude
            end
        end
        if not best then return end
        local ctrl = getHealCtrl(char)
        if not (ctrl and HealSurvivorActions) then return end
        local ok, action = pcall(HealSurvivorActions.startHeal, ctrl, best)
        if ok and action then
            ctrl.state.activeMouseAction = action
            healTarget = best
        end
    end
    s:AddToggle({
        Title    = "Heal Nearby Player",
        Default  = false,
        Callback = function(v)
            healNearbyEnabled = v
            if healThread then pcall(task.cancel, healThread) healThread = nil end
            if not v then
                stopHealNearby()
                return
            end
            healThread = task.spawn(function()
                while healNearbyEnabled do
                    local ok, err = pcall(healStep)
                    if not ok then warn("[Lynx Heal Nearby] " .. tostring(err)) end
                    task.wait(0.25)
                end
            end)
            Notify("Heal Nearby", "Heal survivor terluka dalam " .. healRange() .. " stud. Gerakkan karakter untuk berhenti.")
        end,
    })
    local godEnabled = false
    local godThread  = nil
    local godToggleVal = false
    local godBtnRef = nil
    local godHotkey = Enum.KeyCode.G
    local godHotkeyStr = "G"
    local function setGodMode(v)
        godEnabled = v
        if godThread then pcall(task.cancel, godThread); godThread = nil end
        if v then
            Notify("God Mode", "God Mode Activated")
            godThread = task.spawn(function()
                while godEnabled do
                    local c = LocalPlayer.Character
                    if c then
                        local hum = c:FindFirstChildOfClass("Humanoid")
                        local isCarried = c:GetAttribute("IsCarried")
                        if hum and not isCarried then
                            if hum.Health < hum.MaxHealth then
                                hum.Health = hum.MaxHealth
                            end
                        end
                    end
                    task.wait(0.5)
                end
            end)
        else
            Notify("God Mode", "God Mode Deactivated")
        end
    end
    s:AddToggle({
        Title = "Enable God Mode Shortcut",
        Default = false,
        Callback = function(val)
            godToggleVal = val
            if val then
                if not godBtnRef then
                    godBtnRef = Library.FeatureHUDManager:AddButton("God Mode", function()
                        setGodMode(not godEnabled)
                    end, godHotkeyStr)
                    if TeamHUDManager and TeamHUDManager.Register then
                        TeamHUDManager.Register(godBtnRef, "Both")
                    end
                end
            else
                if godBtnRef then
                    Library.FeatureHUDManager:RemoveButton(godBtnRef)
                    godBtnRef = nil
                end
            end
        end,
    })
    s:AddHotkey({
        Title    = "God Mode Hotkey",
        Default  = "G",
        Callback = function(k, kStr)
            godHotkey = k
            godHotkeyStr = kStr
            if godBtnRef and godBtnRef.UpdateHotkey then godBtnRef:UpdateHotkey(kStr) end
            Notify("Hotkey", "God Mode Hotkey set to: " .. kStr)
        end,
    })
    local UserInputService = game:GetService("UserInputService")
    UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if godToggleVal and input.KeyCode == godHotkey then
            setGodMode(not godEnabled)
        end
    end)
    local autoCrouchAbysswalker = false
    local crouchConns = {}
    local crouchGen = 0
    local WAVE_LAT    = 9
    local WAVE_DY     = 9
    local WAVE_LEAD   = 0.45
    local WAVE_PASS   = 5
    local WIND_RANGE  = 25
    local WIND_HOLD   = 1.6
    local SLASH_ANIMS = {
        ["rbxassetid://100014992013740"] = true,
        ["rbxassetid://80411309607666"]  = true,
    }
    local waves = {}
    local windupUntil = 0
    local autoCrouched = false
    local crouchCtrl, crouchCtrlChar = nil, nil
    local crouchScanGate = makeScanGate()
    local function getCrouchCtrl(char, scan)
        if crouchCtrl and crouchCtrlChar == char then return crouchCtrl end
        local function isMine(t) return rawget(t, "character") == char and rawget(t, "changeatt") ~= nil end
        crouchCtrl = regFind("move", isMine)
        if not crouchCtrl and scan and gcTableCheap and crouchScanGate(char) then
            crouchCtrl = gcFindTable({ "changeatt", "character" }, isMine)
        end
        crouchCtrlChar = crouchCtrl and char
        return crouchCtrl
    end
    local function setCrouch(on)
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        local ctrl = getCrouchCtrl(char)
        if ctrl and type(ctrl._setCrouching) == "function" then
            if on and (ctrl.isShiftHeld or char:GetAttribute("Sprinting")) then
                ctrl.resumeSprintAfterCrouch = true
                ctrl.isShiftHeld = false
                pcall(ctrl._syncSprint, ctrl)
                pcall(function() ctrl.runevent:FireServer(char, false) end)
            end
            pcall(ctrl._setCrouching, ctrl, on)
            if not on and ctrl.resumeSprintAfterCrouch then
                ctrl.resumeSprintAfterCrouch = false
                if hum.Health > 50 then
                    ctrl.isShiftHeld = true
                    pcall(ctrl._syncSprint, ctrl)
                    pcall(function() ctrl.runevent:FireServer(char, true) end)
                end
            end
            pcall(function()
                if not ctrl:_movementLocked() then ctrl:_checkConditions() end
            end)
        else
            char:SetAttribute("Crouching", on)
            pcall(function()
                ReplicatedStorage.Remotes.Mechanics.ChangeAttribute:FireServer("Crouchingserver", on)
            end)
        end
    end
    local watchedAnimators = {}
    local function watchKiller(kChar)
        if kChar:GetAttribute("MorphedKiller") ~= "Abysswalker" then return end
        local hum = kChar:FindFirstChildOfClass("Humanoid")
        local animator = hum and hum:FindFirstChildOfClass("Animator")
        if not animator or watchedAnimators[animator] then return end
        watchedAnimators[animator] = true
        table.insert(crouchConns, animator.AnimationPlayed:Connect(function(track)
            local id = track.Animation and string.match(track.Animation.AnimationId, "%d+")
            if not (id and SLASH_ANIMS["rbxassetid://" .. id]) then return end
            local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            local kRoot = kChar:FindFirstChild("HumanoidRootPart")
            if not (myRoot and kRoot) then return end
            local off = myRoot.Position - kRoot.Position
            if off.Magnitude > WIND_RANGE then return end
            local flat = Vector3.new(off.X, 0, off.Z)
            local look = kRoot.CFrame.LookVector
            if flat.Magnitude > 3 and Vector3.new(look.X, 0, look.Z).Unit:Dot(flat.Unit) < 0.5 then return end
            windupUntil = os.clock() + WIND_HOLD
        end))
    end
    local function scanKillers()
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer and pl.Character then watchKiller(pl.Character) end
        end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and m:GetAttribute("MorphedKiller") and not Players:GetPlayerFromCharacter(m) then
                watchKiller(m)
            end
        end
    end
    local function stopAutoCrouch()
        for _, c in ipairs(crouchConns) do pcall(function() c:Disconnect() end) end
        crouchConns = {}
        table.clear(watchedAnimators)
        table.clear(waves)
        windupUntil = 0
        if autoCrouched then
            autoCrouched = false
            local char = LocalPlayer.Character
            if char and char:GetAttribute("Crouching") then setCrouch(false) end
        end
    end
    local function startAutoCrouch()
        stopAutoCrouch()
        local vis = ReplicatedStorage:FindFirstChild("Remotes")
        vis = vis and vis:FindFirstChild("Killers")
        vis = vis and vis:FindFirstChild("Abysswalker")
        vis = vis and vis:FindFirstChild("visualize")
        if vis then
            table.insert(crouchConns, vis.OnClientEvent:Connect(function(cf, dir, speed, range)
                if typeof(cf) ~= "CFrame" or typeof(dir) ~= "Vector3" or dir.Magnitude < 1e-3 then return end
                speed = tonumber(speed) or 65
                table.insert(waves, {
                    origin = cf.Position, dir = dir.Unit, speed = speed,
                    range = tonumber(range) or speed * 3.5, t = os.clock(),
                })
            end))
        end
        table.insert(crouchConns, RunService.Heartbeat:Connect(function()
            local char = LocalPlayer.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if not root then return end
            local now = os.clock()
            local ping = 0
            pcall(function() ping = LocalPlayer:GetNetworkPing() end)
            local threat = now < windupUntil
            for i = #waves, 1, -1 do
                local w = waves[i]
                local traveled = (now - w.t + ping) * w.speed
                if traveled > w.range + WAVE_PASS or now - w.t > 8 then
                    table.remove(waves, i)
                else
                    local rel = root.Position - (w.origin + w.dir * traveled)
                    local ahead = rel:Dot(w.dir)
                    local side = rel - w.dir * ahead
                    if ahead > -WAVE_PASS and ahead < w.speed * WAVE_LEAD
                        and Vector3.new(side.X, 0, side.Z).Magnitude <= WAVE_LAT
                        and math.abs(rel.Y) <= WAVE_DY then
                        threat = true
                        windupUntil = 0
                    end
                end
            end
            if char:GetAttribute("Knocked") or char:GetAttribute("IsHooked") or char:GetAttribute("IsCarried") then
                threat = false
            end
            if threat then
                if not char:GetAttribute("Crouching") then
                    setCrouch(true)
                    autoCrouched = true
                end
            elseif autoCrouched then
                autoCrouched = false
                if char:GetAttribute("Crouching") then setCrouch(false) end
            end
        end))
        table.insert(crouchConns, workspace.ChildAdded:Connect(function(m)
            if m:IsA("Model") then task.delay(1, function() if autoCrouchAbysswalker then watchKiller(m) end end) end
        end))
        crouchGen = crouchGen + 1
        local myGen = crouchGen
        task.spawn(function()
            while autoCrouchAbysswalker and myGen == crouchGen do
                scanKillers()
                local abyss = false
                for animator in pairs(watchedAnimators) do
                    if animator.Parent then abyss = true else watchedAnimators[animator] = nil end
                end
                local char = LocalPlayer.Character
                if abyss and char and char:FindFirstChild("HumanoidRootPart") and LocalPlayer.Team
                    and LocalPlayer.Team.Name == "Survivors" then
                    getCrouchCtrl(char, true)
                end
                task.wait(2)
            end
        end)
    end
    s:AddToggle({
        Title    = "Auto Crouch Abysswalker Slash",
        Default  = false,
        Callback = function(v)
            autoCrouchAbysswalker = v
            if v then startAutoCrouch() else stopAutoCrouch() end
        end,
    })
    LynxGenv.AutoFastVaultEnabled = false
    LynxGenv.FastVaultHooked = false
    local function applyFastVaultHooks()
        task.spawn(function()
            pcall(function()
                local RS = game:GetService("ReplicatedStorage")
                local mods = RS:WaitForChild("Modules", 5)
                local sur = mods and mods:WaitForChild("Survivors", 5)
                local ctrl = sur and sur:WaitForChild("SurvivorAnimationsController", 5)
                if ctrl then
                    local obj = require(ctrl)
                    if type(obj) == "table" then
                        if type(rawget(obj, "_validateFastVault")) == "function" and not rawget(obj, "__LynxFastVaultHooked") then
                            obj.__LynxFastVaultHooked = true
                            local oldValidate = obj._validateFastVault
                            obj._validateFastVault = function(self, point, sprinting, ...)
                                local ok, reason, dist = oldValidate(self, point, sprinting, ...)
                                if LynxGenv.AutoFastVaultEnabled and not ok and reason ~= "locked" then
                                    return true, "ready", 3
                                end
                                return ok, reason, dist
                            end
                        end
                        if type(rawget(obj, "_onVaultAnimation")) == "function" and not rawget(obj, "__LynxVaultSprintHooked") then
                            obj.__LynxVaultSprintHooked = true
                            local oldVault = obj._onVaultAnimation
                            obj._onVaultAnimation = function(self, point, sprinting, ...)
                                if LynxGenv.AutoFastVaultEnabled then sprinting = true end
                                return oldVault(self, point, sprinting, ...)
                            end
                        end
                        if type(rawget(obj, "_onPalletSlide")) == "function" and not rawget(obj, "__LynxSlideSprintHooked") then
                            obj.__LynxSlideSprintHooked = true
                            local oldSlide = obj._onPalletSlide
                            obj._onPalletSlide = function(self, point, sprinting, ...)
                                if LynxGenv.AutoFastVaultEnabled then sprinting = true end
                                return oldSlide(self, point, sprinting, ...)
                            end
                        end
                    end
                end
            end)
        end)
    end
    s:AddToggle({
        Title    = "Auto Fast Vault",
        Default  = false,
        Callback = function(v)
            LynxGenv.AutoFastVaultEnabled = v
            if v and not LynxGenv.FastVaultHooked then
                LynxGenv.FastVaultHooked = true
                applyFastVaultHooks()
            end
        end,
    })
    local selfHealConn = nil
    local function triggerSelfHeal()
        local char = LocalPlayer.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local healingRem = remotes and remotes:FindFirstChild("Healing")
        local healEvent = healingRem and healingRem:FindFirstChild("HealEvent")
        if healEvent then
            healEvent:FireServer(hrp, true)
            char:SetAttribute("isHealing", true)
            if selfHealConn then selfHealConn:Disconnect() end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                selfHealConn = hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
                    if hum.MoveDirection.Magnitude > 0 then
                        pcall(function()
                            healEvent:FireServer(hrp, false)
                            char:SetAttribute("isHealing", false)
                        end)
                        if selfHealConn then
                            selfHealConn:Disconnect()
                            selfHealConn = nil
                        end
                    end
                end)
            end
        end
    end
    local selfHealToggleVal = false
    local selfHealBtnRef = nil
    local selfHealHotkey = Enum.KeyCode.H
    local selfHealHotkeyStr = "H"
    s:AddToggle({
        Title = "Enable Self Heal Shortcut",
        Default = false,
        Callback = function(val)
            selfHealToggleVal = val
            if val then
                if not selfHealBtnRef then
                    selfHealBtnRef = Library.FeatureHUDManager:AddButton("Self Heal", function()
                        triggerSelfHeal()
                    end, selfHealHotkeyStr)
                    TeamHUDManager.Register(selfHealBtnRef, "Survivor")
                end
            else
                if selfHealBtnRef then
                    Library.FeatureHUDManager:RemoveButton(selfHealBtnRef)
                    selfHealBtnRef = nil
                end
            end
        end,
    })
    s:AddHotkey({
        Title    = "Self Heal Hotkey",
        Default  = "H",
        Callback = function(k, kStr)
            selfHealHotkey = k
            selfHealHotkeyStr = kStr
            if selfHealBtnRef then selfHealBtnRef:UpdateHotkey(kStr) end
            Notify("Hotkey", "Self Heal Hotkey set to: " .. kStr)
        end,
    })
    UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if selfHealToggleVal and input.KeyCode == selfHealHotkey then
            triggerSelfHeal()
        end
    end)
end
task.wait()
do
    _G.AutoSkillcheckPerfect = false
    local scMode = "Legit"
    local SC_INSTANT_DELAY = 0.25
    local s = SurTab:AddSection("Auto Skillcheck Perfect")
    LynxToggles.AutoSkillcheck = s:AddToggle({
        Title    = "Enable Auto Skillcheck Perfect",
        Default  = false,
        Callback = function(v)
            _G.AutoSkillcheckPerfect = v
            if _G.RefreshTrapSkillcheck then _G.RefreshTrapSkillcheck() end
            if _G.SkillcheckThread then
                pcall(task.cancel, _G.SkillcheckThread)
                _G.SkillcheckThread = nil
            end
            if not v then return end
            _G.SkillcheckThread = task.spawn(function()
                local VirtualInputManager = game:GetService("VirtualInputManager")
                local isMobile            = UserInputService.TouchEnabled
                local function triggerInput(PlayerGui)
                    if _G.LynxSkillcheckPress and _G.LynxSkillcheckPress() then return "direct" end
                    if isMobile and type(getconnections) == "function" then
                        local survivorMob = PlayerGui:FindFirstChild("Survivor-mob")
                        local controls    = survivorMob and survivorMob:FindFirstChild("Controls")
                        local action      = controls and controls:FindFirstChild("action")
                        local fired = false
                        if action then
                            local okC, conns = pcall(getconnections, action.MouseButton1Down)
                            for _, conn in ipairs(okC and type(conns) == "table" and conns or {}) do
                                if type(conn.Function) == "function" then
                                    pcall(conn.Function)
                                    fired = true
                                end
                            end
                        end
                        if fired then return "direct" end
                    end
                    local okK, key = pcall(function() return Enum.KeyCode[LocalPlayer:GetAttribute("kb_skillcheck") or "Space"] end)
                    key = (okK and key) or Enum.KeyCode.Space
                    pcall(function() VirtualInputManager:SendKeyEvent(true, key, false, game) end)
                    task.delay(0.03, function()
                        pcall(function() VirtualInputManager:SendKeyEvent(false, key, false, game) end)
                    end)
                    return "delayed"
                end
                local triggered   = false
                local lastGoalRaw = nil
                local lastChar    = nil
                local lastLr, lastT, lineVel, frameDt = nil, nil, 0, 1 / 60
                local directPress = true
                local goalSeenAt = 0
                while true do
                    RunService.Heartbeat:Wait()
                    local PlayerGui = LocalPlayer:FindFirstChild("PlayerGui")
                    if not PlayerGui then continue end
                    local prompt = _G.LynxSkillCheckGui and _G.LynxSkillCheckGui() or PlayerGui:FindFirstChild("SkillCheckPromptGui")
                    if not prompt then continue end
                    local check = prompt:FindFirstChild("Check")
                    if not check then continue end
                    local line = check:FindFirstChild("Line")
                    local goal = check:FindFirstChild("Goal")
                    if not line or not goal then continue end
                    if not check.Visible then
                        triggered   = false
                        lastGoalRaw = nil
                        continue
                    end
                    local team = LocalPlayer.Team and LocalPlayer.Team.Name or ""
                    if team ~= "Survivors" then continue end
                    local char = LocalPlayer.Character
                    if not char then continue end
                    local trapPerfect, trapGoal = check:FindFirstChild("TrapPerfect"), check:FindFirstChild("TrapGoal")
                    if char:GetAttribute("Trapped") == true or (trapPerfect and trapPerfect.Visible)
                        or (trapGoal and trapGoal.Visible) then
                        continue
                    end
                    if char ~= lastChar then
                        lastChar    = char
                        triggered   = false
                        lastGoalRaw = nil
                    end
                    local rawGoal = goal.Rotation
                    if rawGoal ~= lastGoalRaw then
                        lastGoalRaw = rawGoal
                        triggered   = false
                        lastLr, lastT = nil, nil
                        goalSeenAt  = os.clock()
                    end
                    local lr = line.Rotation
                    local now = os.clock()
                    if lastLr and lastT and now > lastT then
                        local v = (lr - lastLr) / (now - lastT)
                        if v > 0 then lineVel = v end
                        frameDt = math.clamp(now - lastT, 1 / 240, 0.2)
                    end
                    lastLr, lastT = lr, now
                    if triggered then continue end
                    local isScourge = _G.KingScourgeActive == true
                    if isScourge and _G.InstantScourgeEnabled then continue end
                    if isScourge then
                        if lr >= rawGoal + 104 and lr <= rawGoal + 114 then
                            triggerInput(PlayerGui)
                            triggered = true
                        end
                        continue
                    end
                    local zoneLo, zoneHi, center = rawGoal + 103, rawGoal + 115, rawGoal + 109
                    if scMode == "Instant" and _G.LynxSkillcheckPress then
                        if now - goalSeenAt < SC_INSTANT_DELAY then continue end
                        local prevRot = line.Rotation
                        line.Rotation = center
                        if _G.LynxSkillcheckPress() then
                            triggered = true
                            continue
                        end
                        line.Rotation = prevRot
                    end
                    local step = lineVel * frameDt
                    local at = directPress and lr or (lr + step)
                    if at >= zoneLo and at <= zoneHi then
                        if at >= center - 3 or at + step > zoneHi then
                            directPress = triggerInput(PlayerGui) ~= "delayed"
                            triggered = true
                        end
                    elseif at < zoneLo and step > 0 and at + step > zoneHi then
                        line.Rotation = center
                        directPress = triggerInput(PlayerGui) ~= "delayed"
                        triggered = true
                    elseif at > zoneHi and at <= rawGoal + 159 then
                        directPress = triggerInput(PlayerGui) ~= "delayed"
                        triggered = true
                    end
                end
            end)
        end,
    })
    s:AddDropdown({
        Title    = "Skillcheck Mode",
        Options  = { "Legit", "Instant" },
        Default  = "Legit",
        Callback = function(v)
            if v == "Legit" or v == "Instant" then scMode = v end
        end,
    })
    local autoStruggle = false
    local trapConn = nil
    local VIM = game:GetService("VirtualInputManager")
    local canScan = type(getgc) == "function" and type(debug.getupvalues) == "function"
        and type(getfenv) == "function" and type(islclosure) == "function"
    local trapFns = { script = nil, startFreeing = nil, scanT = 0 }
    local function getTrapClient()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        return pg and pg:FindFirstChild("TrapClient")
    end
    local function getStartFreeing()
        if not canScan or _G.TrapSkillcheckForceFallback then return nil end
        local tc = getTrapClient()
        if not tc then return nil end
        if trapFns.script == tc and trapFns.startFreeing then return trapFns.startFreeing end
        if tick() - trapFns.scanT < 2 then return nil end
        trapFns.scanT = tick()
        local f = gcFindFunction("startFreeing", tc)
        if f then trapFns.script, trapFns.startFreeing = tc, f end
        return f
    end
    local function getJudge(startFreeing)
        local ok, ups = pcall(debug.getupvalues, startFreeing)
        if not ok then return nil end
        for _, v in pairs(ups) do
            if type(v) == "function" then
                local okN, name = pcall(debug.info, v, "n")
                if okN and name == "judge" then return v end
            end
        end
        return nil
    end
    local function isMobile()
        if LocalPlayer:GetAttribute("platform") == "Mobile" then return true end
        return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    end
    local function pressMobileAction()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local mob = pg and pg:FindFirstChild("Survivor-mob")
        local controls = mob and mob:FindFirstChild("Controls")
        local btn = controls and controls:FindFirstChild("action")
        if not btn then return false end
        if type(getconnections) == "function" then
            local tc = getTrapClient()
            local fired = false
            local okC, conns = pcall(getconnections, btn.MouseButton1Down)
            for _, c in ipairs(okC and type(conns) == "table" and conns or {}) do
                local fn = c.Function
                if type(fn) == "function" then
                    local mine = true
                    if type(getfenv) == "function" then
                        local okEnv, env = pcall(getfenv, fn)
                        if okEnv and env and rawget(env, "script") then mine = rawget(env, "script") == tc end
                    end
                    if mine then
                        pcall(fn)
                        fired = true
                    end
                end
            end
            if fired then return true end
        end
        local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
        local inset = game:GetService("GuiService"):GetGuiInset()
        local x, y = pos.X + size.X / 2, pos.Y + size.Y / 2 + inset.Y
        VIM:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.delay(0.03, function() VIM:SendMouseButtonEvent(x, y, 0, false, game, 1) end)
        return true
    end
    local function tapSkillcheckKey()
        local ok, kc = pcall(function() return Enum.KeyCode[LocalPlayer:GetAttribute("kb_skillcheck")] end)
        kc = (ok and kc) or Enum.KeyCode.Space
        VIM:SendKeyEvent(true, kc, false, game)
        task.delay(0.03, function() VIM:SendKeyEvent(false, kc, false, game) end)
    end
    local butcherCheckT, butcherMatch = 0, false
    local function isButcherMatch()
        if tick() - butcherCheckT < 1 then return butcherMatch end
        butcherCheckT = tick()
        butcherMatch = false
        if not (LocalPlayer.Team and LocalPlayer.Team.Name == "Survivors") then return false end
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer and pl.Team and pl.Team.Name == "Killer" then
                local mk = pl.Character and pl.Character:GetAttribute("MorphedKiller")
                if mk == "Butcher" or (mk == nil and pl:GetAttribute("SelectedKiller") == "Butcher") then
                    butcherMatch = true
                    return true
                end
            end
        end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and m:GetAttribute("MorphedKiller") == "Butcher" and not Players:GetPlayerFromCharacter(m) then
                butcherMatch = true
                return true
            end
        end
        return false
    end
    local lastStart = 0
    local judgedZone = nil
    local function step()
        if not isButcherMatch() then
            judgedZone = nil
            return
        end
        local char = LocalPlayer.Character
        if not (char and char:GetAttribute("Trapped") == true and not char:GetAttribute("IsCarried")) then
            judgedZone = nil
            return
        end
        local startFreeing = getStartFreeing()
        local mobile = isMobile()
        local gui = _G.LynxSkillCheckGui()
        local check = gui and gui:FindFirstChild("Check")
        local checkOn = check ~= nil and check.Visible
        if autoStruggle and tick() - lastStart > 0.25 then
            lastStart = tick()
            if startFreeing then
                pcall(startFreeing)
            elseif mobile and not checkOn and not char:GetAttribute("EscapingTrap") then
                pressMobileAction()
            end
        end
        if not (_G.AutoSkillcheckPerfect and checkOn) then
            judgedZone = nil
            return
        end
        local line = check:FindFirstChild("Line")
        local tp = check:FindFirstChild("TrapPerfect")
        local zoneObj = (tp and tp.Visible) and tp or check:FindFirstChild("TrapGoal")
        if not (line and zoneObj and zoneObj.Visible) then return end
        local zone, lr = zoneObj.Rotation, line.Rotation
        if judgedZone == zone or lr < zone + 104 or lr > zone + 114 then return end
        judgedZone = zone
        local judge = startFreeing and getJudge(startFreeing)
        if judge then
            pcall(judge)
        elseif mobile then
            pressMobileAction()
        else
            tapSkillcheckKey()
        end
    end
    local function refreshLoop()
        local on = _G.AutoSkillcheckPerfect or autoStruggle
        if on and not trapConn then
            trapConn = RunService.RenderStepped:Connect(step)
        elseif not on and trapConn then
            trapConn:Disconnect()
            trapConn = nil
        end
    end
    _G.RefreshTrapSkillcheck = refreshLoop
    refreshLoop()
    s:AddToggle({
        Title    = "Auto Escape Trap (No Hold)",
        Default  = false,
        Callback = function(v)
            autoStruggle = v
            refreshLoop()
        end,
    })
end
task.wait()
do
    local scourgeSection = SurTab:AddSection("King's Scourge")
    local instantScourgeEnabled = false
    local scourgeConns = {}
    local judgedGoal = nil
    local VIM = game:GetService("VirtualInputManager")
    _G.InstantScourgeEnabled = false
    _G.KingScourgeActive = false
    local function getCheck()
        local gui = _G.LynxSkillCheckGui and _G.LynxSkillCheckGui()
        return gui and gui:FindFirstChild("Check")
    end
    local function pressScourge()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local mob = pg and pg:FindFirstChild("Survivor-mob")
        local controls = mob and mob:FindFirstChild("Controls")
        local action = controls and controls:FindFirstChild("action")
        if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and action
            and type(getconnections) == "function" then
            local fired = false
            local okC, conns = pcall(getconnections, action.MouseButton1Down)
            if okC and type(conns) == "table" then
                for _, cn in ipairs(conns) do
                    if type(cn.Function) == "function" then
                        pcall(cn.Function)
                        fired = true
                    end
                end
            end
            if fired then return end
        end
        local ok, key = pcall(function() return Enum.KeyCode[LocalPlayer:GetAttribute("kb_skillcheck")] end)
        key = (ok and key) or Enum.KeyCode.Space
        VIM:SendKeyEvent(true, key, false, game)
        task.delay(0.03, function() VIM:SendKeyEvent(false, key, false, game) end)
    end
    local handlerCache, handlerScript, handlerScanT = nil, nil, 0
    local function getScourgeHandler()
        local sc = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Skillcheck-gen")
        if not sc then return nil end
        if handlerCache and handlerScript == sc then return handlerCache end
        if not (type(getgc) == "function" and type(getfenv) == "function") then return nil end
        if tick() - handlerScanT < 2 then return nil end
        handlerScanT = tick()
        local handle = gcFindFunction("handleSkillCheck", sc)
        if not handle then return nil end
        for _, fn in ipairs(gcFindUsers(handle, sc)) do
            local okUp, ups = pcall(debug.getupvalues, fn)
            if okUp then
                for _, v in pairs(ups) do
                    if type(v) == "function" then
                        local okN, n = pcall(debug.info, v, "n")
                        if okN and n == "startScourgeSpin" then
                            handlerCache, handlerScript = fn, sc
                            return fn
                        end
                    end
                end
            end
        end
        return nil
    end
    local function fakeInput()
        local raw = LocalPlayer:GetAttribute("kb_skillcheck") or "Space"
        local okT, ut = pcall(function() return Enum.UserInputType[raw] end)
        if okT and ut then return { UserInputType = ut, KeyCode = Enum.KeyCode.Unknown } end
        local okK, kc = pcall(function() return Enum.KeyCode[raw] end)
        return { UserInputType = Enum.UserInputType.Keyboard, KeyCode = (okK and kc) or Enum.KeyCode.Space }
    end
    local healCache, healScript, healScanT = nil, nil, 0
    local function getHealHandler()
        local sc = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Skillcheck-player")
        if not sc then return nil end
        if healCache and healScript == sc then return healCache end
        if tick() - healScanT < 2 then return nil end
        healScanT = tick()
        local fn = gcFindFunction("handleSkillCheck", sc)
        if fn then healCache, healScript = fn, sc end
        return fn
    end
    local function isHealingNow()
        local ci = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("CheckInterractable")
        return ci ~= nil and ci:GetAttribute("isHealing") == true
    end
    _G.LynxSkillcheckPress = function()
        if isHealingNow() then
            local heal = getHealHandler()
            if not heal then return false end
            return (pcall(heal, "success"))
        end
        local handler = getScourgeHandler()
        if not handler then return false end
        return (pcall(handler, fakeInput(), false))
    end
    local activeSince = 0
    local scourgeStartClock = 0
    if _G.LynxScourgeTrackConns then
        for _, c in ipairs(_G.LynxScourgeTrackConns) do pcall(function() c:Disconnect() end) end
    end
    _G.LynxScourgeTrackConns = {}
    do
        local ks = ReplicatedStorage:FindFirstChild("Remotes")
        ks = ks and ks:FindFirstChild("KillerPerks")
        ks = ks and ks:FindFirstChild("kingscourge")
        local startEv = ks and ks:FindFirstChild("KingScourgeStart")
        local endEv = ks and ks:FindFirstChild("KingScourgeEnd")
        if startEv then
            table.insert(_G.LynxScourgeTrackConns, startEv.OnClientEvent:Connect(function(_, _, _, _, character, requestId)
                local c = LocalPlayer.Character
                if character ~= nil and character ~= c then return end
                local ci = c and c:FindFirstChild("CheckInterractable")
                if not (ci and ci:GetAttribute("isRepairing")) then return end
                if requestId and ci:GetAttribute("RepairRequestId") ~= requestId then return end
                judgedGoal = nil
                scourgeStartClock = os.clock()
                activeSince = tick()
                _G.KingScourgeActive = true
                local myStart = activeSince
                task.spawn(function()
                    task.wait(1)
                    while _G.KingScourgeActive and activeSince == myStart do
                        local check = getCheck()
                        if not (check and check.Visible) then
                            _G.KingScourgeActive = false
                            break
                        end
                        task.wait(0.1)
                    end
                end)
            end))
        end
        if endEv then
            table.insert(_G.LynxScourgeTrackConns, endEv.OnClientEvent:Connect(function(_, _, character)
                if character == nil or character == LocalPlayer.Character then
                    _G.KingScourgeActive = false
                end
            end))
        end
        table.insert(_G.LynxScourgeTrackConns, LocalPlayer.CharacterAdded:Connect(function(c)
            _G.KingScourgeActive = false
            task.delay(8, function()
                if LocalPlayer.Character == c and c:FindFirstChild("Skillcheck-gen") then getScourgeHandler() end
                if LocalPlayer.Character == c and c:FindFirstChild("Skillcheck-player") then getHealHandler() end
            end)
        end))
    end
    local scourgeMode = "Instant"
    local SCOURGE_FIRST = 0.45
    local SCOURGE_GAP   = 0.3
    local lastLr, lastT = nil, nil
    local hitCount = 0
    local spinStart = 0
    local forceLegit = false
    local function step()
        if not _G.KingScourgeActive then lastLr = nil forceLegit = false return end
        local check = getCheck()
        local line = check and check:FindFirstChild("Line")
        local goal = check and check:FindFirstChild("Goal")
        if not (check and line and goal and check.Visible) then lastLr = nil return end
        local g, lr = goal.Rotation, line.Rotation
        local now = os.clock()
        local stepDeg = 0
        if lastLr == nil then
            hitCount = 0
            spinStart = now
        end
        if lastLr and lastT and now > lastT and lr >= lastLr then stepDeg = lr - lastLr end
        lastLr, lastT = lr, now
        if judgedGoal == g then return end
        local handler = getScourgeHandler()
        local lo, hi, center = g + 104, g + 114, g + 109
        if scourgeMode == "Instant" and handler and not forceLegit then
            if now - spinStart < SCOURGE_FIRST + hitCount * SCOURGE_GAP then return end
            judgedGoal = g
            line.Rotation = center
            pcall(handler, fakeInput(), false)
            if goal.Rotation ~= g or not check.Visible or not _G.KingScourgeActive then
                hitCount += 1
            else
                forceLegit = true
                judgedGoal = nil
            end
            return
        end
        local inZone = lr >= lo and lr <= hi
        local willSkip = lr < lo and stepDeg > 0 and lr + stepDeg > hi
        if not (inZone or willSkip) then return end
        judgedGoal = g
        if handler and not forceLegit then
            if willSkip then line.Rotation = center end
            pcall(handler, fakeInput(), false)
            return
        end
        pressScourge()
    end
    local function disconnectAll()
        for _, c in ipairs(scourgeConns) do pcall(function() c:Disconnect() end) end
        scourgeConns = {}
    end
    scourgeSection:AddToggle({
        Title    = "Instant King's Scourge",
        Default  = false,
        Callback = function(v)
            instantScourgeEnabled = v
            _G.InstantScourgeEnabled = v
            disconnectAll()
            if not v then return end
            table.insert(scourgeConns, RunService.RenderStepped:Connect(step))
        end,
    })
    scourgeSection:AddDropdown({
        Title    = "Scourge Mode",
        Options  = { "Instant", "Safe" },
        Default  = "Instant",
        Callback = function(v)
            if v == "Instant" or v == "Safe" then scourgeMode = v end
        end,
    })
end
task.wait()
do
    local SM = { Speed = 165, Gravity = Vector3.new(0, -98.1, 0), SpawnOffset = 3, MaxLife = 4 }
    local SW = nil
    pcall(function() SM = require(ReplicatedStorage.Modules.Killers.Veil.SpearMath) end)
    pcall(function() SW = require(ReplicatedStorage.Modules.Killers.Veil.SpearWorld) end)
    local CAM_UP, CAM_FWD = 1.67, 1
    local SIM_DT = 1 / 30
    local SIM_RATE = 1 / 20
    local SIM_MAX_DIST = 300
    local CollectionService = game:GetService("CollectionService")
    local castParams = RaycastParams.new()
    castParams.FilterType = Enum.RaycastFilterType.Exclude
    local predEnabled = false
    local predConn = nil
    local predFolder = nil
    local pools = {}
    local chargeStart = {}
    local lastSim = 0
    local COLOR_PATH = Color3.fromRGB(255, 70, 70)
    local COLOR_LAND = Color3.fromRGB(255, 200, 40)
    local COLOR_HIT  = Color3.fromRGB(255, 40, 255)
    local function newPart(size, shape)
        local p = Instance.new("Part")
        p.Anchored = true
        p.CanCollide = false
        p.CanTouch = false
        p.CanQuery = false
        p.CastShadow = false
        p.Material = Enum.Material.Neon
        p.Size = size
        if shape then p.Shape = shape end
        p.Transparency = 1
        p.Parent = predFolder
        return p
    end
    local function getPool(char)
        local pool = pools[char]
        if pool then return pool end
        pool = { segs = {}, mark = newPart(Vector3.new(2, 2, 2), Enum.PartType.Ball) }
        pools[char] = pool
        return pool
    end
    local function hidePool(pool)
        if pool.hidden then return end
        pool.hidden = true
        for _, s in ipairs(pool.segs) do s.Transparency = 1 end
        pool.mark.Transparency = 1
    end
    local function destroyAll()
        if predFolder then predFolder:Destroy() end
        predFolder = nil
        table.clear(pools)
        table.clear(chargeStart)
    end
    local function simulate(char)
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return nil end
        local look = char:GetAttribute("CamLook")
        if typeof(look) ~= "Vector3" or look.Magnitude < 1e-3 then look = hrp.CFrame.LookVector end
        local dir = look.Unit
        local flat = Vector3.new(dir.X, 0, dir.Z)
        flat = flat.Magnitude > 1e-3 and flat.Unit or Vector3.zero
        local camOrigin = hrp.Position + Vector3.new(0, CAM_UP, 0) + flat * CAM_FWD
        local origin = camOrigin + dir * SM.SpawnOffset
        local charge = os.clock() - (chargeStart[char] or os.clock())
        local speed = math.clamp(charge * SM.Speed, 1, SM.Speed)
        local vel = dir * speed
        local g = SM.Gravity
        local piercing = char:GetAttribute("EmpoweredSpear") ~= nil
        local points = { origin }
        local last = camOrigin
        local hitPos, hitChar = nil, nil
        local steps = math.floor((SM.MaxLife or 4) / SIM_DT)
        local excl = { char }
        local survRoots = {}
        for _, pl in ipairs(Players:GetPlayers()) do
            local c = pl.Character
            if c then
                excl[#excl + 1] = c
                local r = c ~= char and c:FindFirstChild("HumanoidRootPart")
                if r then survRoots[#survRoots + 1] = r end
            end
        end
        for _, b in ipairs(CollectionService:GetTagged("SurvivorBot")) do
            local r = b:FindFirstChild("HumanoidRootPart")
            if r then survRoots[#survRoots + 1] = r end
        end
        castParams.FilterDescendantsInstances = excl
        local ignoreFn = SW and SW.ignore
        local ignoredBudget = 24
        for i = 1, steps do
            local t = i * SIM_DT
            local p = origin + vel * t + g * (0.5 * t * t)
            local wall = nil
            if not piercing then
                local seg = p - last
                local segLen = seg.Magnitude
                while segLen > 1e-6 do
                    local r = workspace:Raycast(last, seg, castParams)
                    if not r then break end
                    if ignoreFn and ignoredBudget > 0 and ignoreFn(r.Instance) then
                        ignoredBudget = ignoredBudget - 1
                        excl[#excl + 1] = r.Instance
                        castParams.FilterDescendantsInstances = excl
                    else
                        wall = { Fraction = r.Distance / segLen, Position = r.Position }
                        break
                    end
                end
            end
            local body = nil
            if SW and SW.characterHit and #survRoots > 0 then
                local mid, reach = (last + p) * 0.5, (p - last).Magnitude * 0.5 + 6
                for _, r in ipairs(survRoots) do
                    if r.Parent and (r.Position - mid).Magnitude <= reach then
                        body = SW.characterHit(last, p, char, nil)
                        break
                    end
                end
            end
            local hit = wall
            if body and (not wall or body.Fraction < wall.Fraction) then hit = body end
            if hit then
                hitPos = hit.Position or p
                hitChar = hit.Character
                points[#points + 1] = hitPos
                break
            end
            points[#points + 1] = p
            last = p
        end
        return points, hitPos, hitChar
    end
    local function draw(pool, points, hitPos, hitChar)
        pool.hidden = false
        local n = #points - 1
        for i = 1, n do
            local seg = pool.segs[i]
            if not seg then
                seg = newPart(Vector3.new(0.18, 0.18, 1))
                pool.segs[i] = seg
            end
            local a, b = points[i], points[i + 1]
            local len = (b - a).Magnitude
            if len > 1e-3 then
                seg.Size = Vector3.new(0.18, 0.18, len)
                seg.CFrame = CFrame.lookAt((a + b) * 0.5, b)
                seg.Color = COLOR_PATH
                seg.Transparency = 0.2
            else
                seg.Transparency = 1
            end
        end
        for i = n + 1, #pool.segs do pool.segs[i].Transparency = 1 end
        if hitPos then
            pool.mark.CFrame = CFrame.new(hitPos)
            pool.mark.Color = hitChar and COLOR_HIT or COLOR_LAND
            pool.mark.Transparency = 0.15
        else
            pool.mark.Transparency = 1
        end
    end
    local function isVeil(char)
        return char:GetAttribute("Veil") == true or char:GetAttribute("MorphedKiller") == "Veil"
    end
    local active = {}
    local veilChars = {}
    local lastVeilScan = 0
    local function stepPred()
        local now = os.clock()
        if now - lastVeilScan > 0.5 then
            lastVeilScan = now
            table.clear(veilChars)
            for _, pl in ipairs(Players:GetPlayers()) do
                local char = pl.Character
                if pl ~= LocalPlayer and char and isVeil(char) then veilChars[#veilChars + 1] = char end
            end
        end
        if #veilChars == 0 and next(pools) == nil then return end
        if not predFolder or not predFolder.Parent then
            predFolder = Instance.new("Folder")
            predFolder.Name = "LynxSpearPrediction"
            predFolder.Parent = workspace.CurrentCamera or workspace
            table.clear(pools)
        end
        local doSim = now - lastSim >= SIM_RATE
        if doSim then lastSim = now end
        table.clear(active)
        local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        for _, char in ipairs(veilChars) do
            if char.Parent then
                local kRoot = char:FindFirstChild("HumanoidRootPart")
                local near = not (myRoot and kRoot) or (kRoot.Position - myRoot.Position).Magnitude <= SIM_MAX_DIST
                if near and char:GetAttribute("VeilSpearCharging") == true then
                    if not chargeStart[char] then chargeStart[char] = now end
                    active[char] = true
                    if doSim then
                        local points, hitPos, hitChar = simulate(char)
                        if points then draw(getPool(char), points, hitPos, hitChar) end
                    end
                else
                    chargeStart[char] = nil
                end
            end
        end
        for char, pool in pairs(pools) do
            if not active[char] then
                hidePool(pool)
                if not char.Parent then
                    for _, s in ipairs(pool.segs) do s:Destroy() end
                    pool.mark:Destroy()
                    pools[char] = nil
                end
            end
        end
    end
    local predSection = SurTab:AddSection("Spear Veil Prediction")
    predSection:AddToggle({
        Title    = "Spear Veil Prediction",
        Default  = false,
        Callback = function(v)
            predEnabled = v
            if predConn then predConn:Disconnect() predConn = nil end
            destroyAll()
            if v then predConn = RunService.RenderStepped:Connect(stepPred) end
        end,
    })
end
task.wait()
do
    local fakePerksSection = SurTab:AddSection("Fake Perks")
    local fakeFlowstateEnabled = false
    local flowstateLoop = nil
    fakePerksSection:AddToggle({
        Title    = "Fake Flowstate",
        Default  = false,
        Callback = function(v)
            fakeFlowstateEnabled = v
            if v then
                flowstateLoop = task.spawn(function()
                    while fakeFlowstateEnabled do
                        if LocalPlayer.Team and LocalPlayer.Team.Name == "Survivors" then
                            local char = LocalPlayer.Character
                            if char then
                                char:SetAttribute("Flowstate", true)
                            end
                        end
                        task.wait(1)
                    end
                end)
            else
                if flowstateLoop then
                    pcall(task.cancel, flowstateLoop)
                    flowstateLoop = nil
                end
                local char = LocalPlayer.Character
                if char then
                    char:SetAttribute("Flowstate", false)
                end
            end
        end,
    })
    local fakeHeadsUpEnabled = false
    local headsUpCooldown = 0
    local headsUpWasNear = false
    local headsUpConn = nil
    fakePerksSection:AddToggle({
        Title    = "Fake Heads Up",
        Default  = false,
        Callback = function(v)
            fakeHeadsUpEnabled = v
            if headsUpConn then headsUpConn:Disconnect(); headsUpConn = nil end
            headsUpWasNear = false
            if v then
                local lastHeadsUpCheck = 0
                headsUpConn = game:GetService("RunService").Heartbeat:Connect(function()
                    if not fakeHeadsUpEnabled then return end
                    local nowT = tick()
                    if nowT - lastHeadsUpCheck < 0.2 then return end
                    lastHeadsUpCheck = nowT
                    if not (LocalPlayer.Team and LocalPlayer.Team.Name == "Survivors") then return end
                    local char = LocalPlayer.Character
                    if not char then return end
                    local hrp = char:FindFirstChild("HumanoidRootPart")
                    if not hrp then return end
                    if tick() < headsUpCooldown then return end
                    local killer
                    for _, pl in ipairs(Players:GetPlayers()) do
                        if pl ~= LocalPlayer and pl.Character and pl.Team then
                            local t = string.lower(pl.Team.Name)
                            if string.find(t, "killer") or string.find(t, "murderer") then
                                killer = pl.Character
                                break
                            end
                        end
                    end
                    if not killer then
                        killer = game:GetService("CollectionService"):GetTagged("Killer")[1]
                    end
                    if not killer then headsUpWasNear = false end
                    if killer then
                        local kHrp = killer:FindFirstChild("HumanoidRootPart")
                        if kHrp then
                            local dist = (kHrp.Position - hrp.Position).Magnitude
                            local isNear = dist <= 50
                            local entered = isNear and not headsUpWasNear
                            headsUpWasNear = isNear
                            if entered then
                                headsUpCooldown = tick() + 3
                                local sound = Instance.new("Sound")
                                sound.SoundId = "rbxassetid://609149795"
                                sound.Volume = 5
                                sound.Parent = workspace
                                sound:Play()
                                game:GetService("Debris"):AddItem(sound, 2)
                                local hl = Instance.new("Highlight")
                                hl.FillColor = Color3.fromRGB(255, 0, 0)
                                hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                                hl.FillTransparency = 0.5
                                hl.Parent = killer
                                game:GetService("Debris"):AddItem(hl, 4)
                            end
                        end
                    end
                end)
            else
                if headsUpConn then
                    headsUpConn:Disconnect()
                    headsUpConn = nil
                end
            end
        end,
    })
    local EOH_COLOR = Color3.fromRGB(142, 99, 210)
    local eohEnabled = false
    local eohRange = 130
    local eohHL = {}
    local eohConns = {}
    local eohThread = nil
    local function eohAdd(inst)
        local model = inst:IsA("Model") and inst or inst:FindFirstAncestorOfClass("Model")
        if not model or eohHL[model] or not model:IsDescendantOf(workspace) then return end
        local hl = Instance.new("Highlight")
        hl.Adornee = model
        hl.FillColor = EOH_COLOR
        hl.FillTransparency = 0.75
        hl.OutlineColor = EOH_COLOR
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Enabled = false
        hl.Parent = model
        eohHL[model] = hl
    end
    local function eohClear()
        for _, c in ipairs(eohConns) do pcall(function() c:Disconnect() end) end
        eohConns = {}
        if eohThread then pcall(task.cancel, eohThread) eohThread = nil end
        for _, hl in pairs(eohHL) do pcall(function() hl:Destroy() end) end
        eohHL = {}
    end
    fakePerksSection:AddDropdown({
        Title   = "Eyes of Heaven Range",
        Options = {"100", "115", "130"},
        Default = "130",
        Callback = function(v)
            eohRange = tonumber(v) or 130
        end,
    })
    fakePerksSection:AddToggle({
        Title    = "Fake Eyes of Heaven",
        Default  = false,
        Callback = function(v)
            eohEnabled = v
            eohClear()
            if not v then return end
            local CollectionService = game:GetService("CollectionService")
            for _, tag in ipairs({"pallet", "window"}) do
                for _, inst in ipairs(CollectionService:GetTagged(tag)) do eohAdd(inst) end
                table.insert(eohConns, CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
                    task.defer(eohAdd, inst)
                end))
            end
            local EOH_MAX = (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) and 6 or 12
            local near = {}
            eohThread = task.spawn(function()
                while eohEnabled do
                    local char = LocalPlayer.Character
                    local hrp = char and char:FindFirstChild("HumanoidRootPart")
                    table.clear(near)
                    for model, hl in pairs(eohHL) do
                        if not (model.Parent and hl.Parent) then
                            pcall(function() hl:Destroy() end)
                            eohHL[model] = nil
                        else
                            local d = hrp and (model:GetPivot().Position - hrp.Position).Magnitude
                            if d and d <= eohRange then
                                near[#near + 1] = { hl = hl, d = d }
                            elseif hl.Enabled then
                                hl.Enabled = false
                            end
                        end
                    end
                    if #near > EOH_MAX then table.sort(near, function(a, b) return a.d < b.d end) end
                    for i, e in ipairs(near) do
                        local want = i <= EOH_MAX
                        if e.hl.Enabled ~= want then e.hl.Enabled = want end
                    end
                    task.wait(0.5)
                end
            end)
        end,
    })
    if not _G.PerfectLandingHooked and type(hookmetamethod) == "function" and type(xGetNamecall) == "function" then
        _G.PerfectLandingHooked = true
        local HOOKED_METHODS = { Play = true, FireServer = true, GetUserThumbnailAsync = true }
        local BLOCKED_ANIM_IDS = {
            ["116394362601423"] = true, ["92576248245388"] = true, ["72862325728065"] = true,
            ["75333108913266"] = true, ["124735239320776"] = true, ["111824163160605"] = true,
            ["75029269564639"] = true,
        }
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            local method = xGetNamecall()
            if not HOOKED_METHODS[method] then
                return oldNamecall(self, ...)
            end
            local selfName = method == "FireServer" and tostring(self) or nil
            if method == "FireServer" then
                local chainFire = LynxG.SilentChainFire
                if chainFire then
                    local okC, newDir = pcall(chainFire, self, ...)
                    if xSetNamecall then xSetNamecall(method) end
                    if okC and newDir then
                        return oldNamecall(self, newDir, select(2, ...))
                    end
                end
                local antiParry = LynxG.AntiParryFire
                if antiParry then
                    local okA, blocked = pcall(antiParry, self, ...)
                    if okA and blocked then return nil end
                end
                if xSetNamecall then xSetNamecall(method) end
            end
            if method == "Play" and typeof(self) == "Instance" and self.ClassName == "AnimationTrack" then
                local anim = self.Animation
                local id = anim and string.match(anim.AnimationId, "%d+")
                if id and BLOCKED_ANIM_IDS[id] then
                    local c = game.Players.LocalPlayer.Character
                    if c and (c:GetAttribute("Knocked") or c:GetAttribute("IsKnocked") or c:GetAttribute("IsCarried") or c:GetAttribute("IsHooked") or c:GetAttribute("Hooked")) then
                        if xSetNamecall then xSetNamecall(method) end
                        self.Priority = Enum.AnimationPriority.Core
                        self:AdjustWeight(0, 0)
                        self:AdjustSpeed(0)
                        self:Stop(0)
                        return
                    end
                end
            end
            if method == "FireServer" and LynxG.NoFallDamageEnabled and selfName == "Fall"
                and self.Parent and self.Parent.Name == "Mechanics" then
                return nil
            end
            local invisPose = LynxG.LynxInvisPose
            if method == "FireServer" and invisPose and (LynxG.LynxInvisH or 3) < 2.5 then
                local rname = selfName
                if rname == "RepairEvent" or rname == "HealEvent" or rname == "LeverEvent" then
                    local args = table.pack(...)
                    local rid = args[3] or args[4]
                    local deferred = LynxG.LynxInvisDeferred
                    if not deferred then deferred = {}; LynxG.LynxInvisDeferred = deferred end
                    if args[2] == true and rid ~= nil and not deferred[rid] then
                        deferred[rid] = true
                        LynxG.LynxInvisForceUp = os.clock() + 3
                        local remote = self
                        local wait = math.clamp((3 - (LynxG.LynxInvisH or 3)) / 6 + 0.1, 0.35, 2.5)
                        task.delay(wait, function()
                            pcall(function() remote:FireServer(table.unpack(args, 1, args.n)) end)
                        end)
                        return nil
                    end
                end
            end
            if method == "FireServer" and invisPose and selfName == "UpdateCharacterLook" then
                local a6, a7, a8 = select(6, ...)
                if xSetNamecall then xSetNamecall(method) end
                return oldNamecall(self, invisPose[1], invisPose[2], invisPose[3], invisPose[4], invisPose[5], a6, a7, a8)
            end
            if method == "FireServer" and LynxGenv.AutoFastVaultEnabled then
                local remoteName = selfName
                if remoteName == "PalletSlideEvent" or remoteName == "VaultEvent" then
                    local args = table.pack(...)
                    if args.n >= 2 and args[2] == false then
                        args[2] = true
                        if xSetNamecall then xSetNamecall(method) end
                        return oldNamecall(self, table.unpack(args, 1, args.n))
                    end
                end
            end
            if LynxG.spoofAvatarEnabled and method == "GetUserThumbnailAsync" and self == game.GetService(game, "Players") then
                local args = {...}
                if args[1] == LocalPlayer.UserId then
                    return LynxG.spoofAvatarId, true
                end
            end
            if (LynxG.ToFAntiJam or LynxG.ToFPreCharge) and method == "FireServer" and selfName == "AimHold"
                and self.Parent and self.Parent.Name == "Twist of Fate" then
                local on = select(2, ...) == true
                if LynxG.ToFPreCharge and not LynxG.ToFOwnAimHold and LynxG.ToFChargedAt then
                    LynxG.ToFAimStart = on and LynxG.ToFChargedAt or nil
                    return nil
                end
                if not LynxG.ToFOwnAimHold then
                    LynxG.ToFAimStart = on and tick() or nil
                end
            end
            if LynxG.ToFPreCharge and method == "FireServer" and selfName == "Fire"
                and self.Parent and self.Parent.Name == "Twist of Fate" then
                LynxG.ToFChargedAt = nil
            end
            if LynxG.isSilentAimEnabled and method == "FireServer" and selfName == "Fire" and self.Parent and self.Parent.Name == "Twist of Fate" then
                if LynxG.FiringSilentAim then
                    if xSetNamecall then xSetNamecall(method) end
                    return oldNamecall(self, ...)
                end
                if LynxG.JustForceFired and tick() - LynxG.JustForceFired < 0.5 then
                    return
                end
                if LynxG.getSilentAimTargetDirection then
                    local success, direction, originPos, predictedPos = pcall(LynxG.getSilentAimTargetDirection)
                    if success and direction and originPos and predictedPos then
                        local arg1 = select(1, ...)
                        local safeLook = direction
                        if safeLook.X ~= safeLook.X then
                            if xSetNamecall then xSetNamecall(method) end
                            return oldNamecall(self, ...)
                        end
                        LynxG.SilentAimLastDir, LynxG.SilentAimLastDirT = safeLook, tick()
                        if xSetNamecall then xSetNamecall(method) end
                        return oldNamecall(self, arg1, safeLook, select(3, ...))
                    end
                end
            end
            if LynxG.FlaskSilentAimEnabled and method == "FireServer" and typeof(self) == "Instance" and selfName == "ThrowFlask" and self.Parent and self.Parent.Name == "Cure" then
                if LynxG.FiringFlaskSilentAim then
                    if xSetNamecall then xSetNamecall(method) end
                    return oldNamecall(self, ...)
                end
                if LynxG.getFlaskSilentAimTargetDirection then
                    local origin = select(2, ...)
                    local finalDir
                    if typeof(LynxG.FlaskLastDir) == "Vector3" and tick() - (LynxG.FlaskLastDirT or 0) < 0.3 then
                        finalDir = LynxG.FlaskLastDir
                    else
                        local ok, d = pcall(LynxG.getFlaskSilentAimTargetDirection, typeof(origin) == "Vector3" and origin or nil, true)
                        if ok then finalDir = d end
                    end
                    LynxG.FlaskLastDir = nil
                    if typeof(finalDir) == "Vector3" and finalDir.X == finalDir.X then
                        if xSetNamecall then xSetNamecall(method) end
                        return oldNamecall(self, finalDir, select(2, ...))
                    end
                end
            end
            if method == "FireServer" and LynxG.SpearSilentAimEnabled and selfName == "SpearState" then
                local action, _, chargeStart = ...
                if action == "charge" and type(chargeStart) == "number" then
                    LynxG.SpearChargeStart = chargeStart
                    LynxG.SpearCharging = true
                elseif action == "cancel" then
                    LynxG.SpearCharging = false
                end
            end
            if method == "FireServer" and selfName == "Spearthrow" then
                LynxG.SpearCharging = false
            end
            if LynxG.SpearSilentAimEnabled and method == "FireServer" and selfName == "Spearthrow" and self.Parent and self.Parent.Name == "Veil" then
                local payload = ...
                if type(payload) == "table" and typeof(payload.Origin) == "Vector3" and LynxG.getSpearSilentAimTargetDirection then
                    local speed
                    if type(payload.ReleasedAt) == "number" and type(LynxG.SpearChargeStart) == "number" then
                        speed = (payload.ReleasedAt - LynxG.SpearChargeStart) * (LynxG.SpearSpeedMax or 165)
                    end
                    local success, finalDir, _, _, _, _, _, _, viewDelay = pcall(LynxG.getSpearSilentAimTargetDirection, speed, payload.Origin)
                    if success and typeof(finalDir) == "Vector3" and finalDir.X == finalDir.X then
                        local newPayload = table.clone(payload)
                        newPayload.Direction = finalDir
                        if type(viewDelay) == "number" then
                            newPayload.ViewDelay = viewDelay
                        else
                            pcall(function()
                                local pvc = require(game:GetService("ReplicatedStorage").Modules.World.ProjectileVisualsClient)
                                newPayload.ViewDelay = pvc.viewDelay(payload.Origin, finalDir)
                            end)
                        end
                        LynxG.SpearLastDir, LynxG.SpearLastDirT = finalDir, tick()
                        if xSetNamecall then xSetNamecall(method) end
                        return oldNamecall(self, newPayload, select(2, ...))
                    end
                end
            end
            if xSetNamecall then
                xSetNamecall(method)
            end
            return oldNamecall(self, ...)
        end)
    end
end
task.wait()
do
    local genEspSection = SurTab:AddSection("Generator Info")
    local genEspEnabled = false
    local genEspGen     = 0
    local genEspItems = {}
    local GEN_RED, GEN_YELLOW, GEN_GREEN = Color3.fromRGB(255, 50, 50), Color3.fromRGB(255, 200, 50), Color3.fromRGB(50, 255, 50)
    local function inMatch()
        local team = LocalPlayer.Team
        if not team then return false end
        local n = team.Name
        if n == "Killer" then return true end
        if not string.find(string.lower(n), "survivor", 1, true) then return false end
        local char = LocalPlayer.Character
        return char ~= nil and char:FindFirstChild("HumanoidRootPart") ~= nil
    end
    local function removeGenItem(gen)
        local item = genEspItems[gen]
        if item then
            if item.bg then pcall(function() item.bg:Destroy() end) end
            genEspItems[gen] = nil
        end
    end
    local function clearGenESP()
        for gen in pairs(genEspItems) do removeGenItem(gen) end
    end
    local function buildGenItem(gen)
        local rootPart = gen:FindFirstChild("GeneratorBody") or gen.PrimaryPart or gen:FindFirstChildWhichIsA("BasePart")
        if not rootPart then return nil end
        local old = rootPart:FindFirstChild("LynxGenESP")
        if old then old:Destroy() end
        do
            local bg = Instance.new("BillboardGui")
            bg.Name = "LynxGenESP"
            bg.Size = UDim2.new(0, 65, 0, 24)
            bg.StudsOffset = Vector3.new(0, 4.5, 0)
            bg.AlwaysOnTop = true
            bg.Parent = rootPart
            local label = Instance.new("TextLabel")
            label.Name = "ProgText"
            label.Size = UDim2.new(1, 0, 0, 14)
            label.Position = UDim2.new(0, 0, 0, 0)
            label.BackgroundTransparency = 1
            label.TextStrokeTransparency = 0.3
            label.TextStrokeColor3 = Color3.new(0, 0, 0)
            label.Font = Enum.Font.GothamBlack
            label.TextSize = 11
            label.TextColor3 = Color3.new(1, 1, 1)
            label.ZIndex = 2
            label.Parent = bg
            local backBar = Instance.new("Frame")
            backBar.Name = "BackBar"
            backBar.Size = UDim2.new(1, 0, 0, 5)
            backBar.Position = UDim2.new(0, 0, 0, 17)
            backBar.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
            backBar.BackgroundTransparency = 0.2
            backBar.BorderSizePixel = 0
            backBar.Parent = bg
            local backCorner = Instance.new("UICorner")
            backCorner.CornerRadius = UDim.new(1, 0)
            backCorner.Parent = backBar
            local backStroke = Instance.new("UIStroke")
            backStroke.Color = Color3.fromRGB(0, 0, 0)
            backStroke.Thickness = 1.2
            backStroke.Transparency = 0.3
            backStroke.Parent = backBar
            local fillBar = Instance.new("Frame")
            fillBar.Name = "FillBar"
            fillBar.Size = UDim2.new(0, 0, 1, 0)
            fillBar.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
            fillBar.BorderSizePixel = 0
            fillBar.Parent = backBar
            local fillCorner = Instance.new("UICorner")
            fillCorner.CornerRadius = UDim.new(1, 0)
            fillCorner.Parent = fillBar
            return { part = rootPart, bg = bg, label = label, fill = fillBar }
        end
    end
    local function updateGenItem(item, gen)
        local pct = math.clamp(tonumber(gen:GetAttribute("RepairProgress")) or 0, 0, 100)
        pct = math.floor(pct * 10 + 0.5) / 10
        if item.pct == pct then return end
        item.pct = pct
        item.label.Text = string.format("%.1f%%", pct)
        item.fill.Size = UDim2.new(pct / 100, 0, 1, 0)
        local color = (pct >= 100 and GEN_GREEN) or (pct > 0 and GEN_YELLOW) or GEN_RED
        if item.color ~= color then
            item.color = color
            item.fill.BackgroundColor3 = color
        end
    end
    genEspSection:AddToggle({
        Title    = "Show Generator Progression",
        Default  = false,
        Callback = function(v)
            genEspEnabled = v
            genEspGen = genEspGen + 1
            clearGenESP()
            if not v then return end
            local myGen = genEspGen
            task.spawn(function()
                local lastScan = 0
                while genEspEnabled and myGen == genEspGen do
                    if not inMatch() then
                        if next(genEspItems) then clearGenESP() end
                        task.wait(0.5)
                    else
                        local now = os.clock()
                        if now - lastScan > 3 then
                            lastScan = now
                            local alive = {}
                            for _, gen in ipairs(getMapCache().gens) do
                                if gen.Parent then
                                    alive[gen] = true
                                    local item = genEspItems[gen]
                                    if not (item and item.bg.Parent and item.part.Parent) then
                                        removeGenItem(gen)
                                        genEspItems[gen] = buildGenItem(gen)
                                    end
                                end
                            end
                            for gen in pairs(genEspItems) do
                                if not alive[gen] then removeGenItem(gen) end
                            end
                        end
                        for gen, item in pairs(genEspItems) do
                            if gen.Parent and item.bg.Parent then
                                updateGenItem(item, gen)
                            else
                                removeGenItem(gen)
                            end
                        end
                        task.wait(0.2)
                    end
                end
                if myGen == genEspGen then clearGenESP() end
            end)
        end
    })
end
task.wait()
local KillerTab = Win:AddTab({ Name = "Killer", Icon = "boss" })
do
    local autoAttack = false
    local attackRange = 12
    local s = KillerTab:AddSection("Auto Attack")
    s:AddToggle({
        Title    = "Auto Attack (No Animation)",
        Default  = false,
        Callback = function(v)
            autoAttack = v
            if v then
                task.spawn(function()
                    local ok, remote = pcall(function()
                        return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Attacks"):WaitForChild("BasicAttack")
                    end)
                    if not ok or not remote then return end
                    while autoAttack do
                        local root = GetRoot()
                        local char = LocalPlayer.Character
                        if root and root.Parent and char
                            and not char:GetAttribute("IsCarried")
                            and not char:GetAttribute("IsStunned")
                            and not char:GetAttribute("Immobile") then
                            for _, pl in ipairs(Players:GetPlayers()) do
                                if not autoAttack then break end
                                if pl ~= LocalPlayer and pl.Character then
                                    local tr = pl.Character:FindFirstChild("HumanoidRootPart")
                                    local hum = pl.Character:FindFirstChildOfClass("Humanoid")
                                    if tr and tr.Parent and hum and hum.Health > 0 then
                                        if (tr.Position - root.Position).Magnitude <= attackRange then
                                            pcall(function() remote:FireServer(false) end)
                                            break
                                        end
                                    end
                                end
                            end
                        end
                        task.wait(0.15)
                    end
                end)
            end
        end,
    })
    s:AddInput({
        Title    = "Attack Range (studs)",
        Default  = "12",
        Callback = function(v)
            local n = tonumber(v)
            if n then attackRange = n end
        end
    })
end
task.wait()
do
    local noFlashlight = false
    local blindConns = {}
    local blindCharConns = {}
    local BLIND_FX = { FlashBlindColor = true, FlashBlindBlur = true }
    local function clearConns(list)
        for _, c in ipairs(list) do pcall(function() c:Disconnect() end) end
        table.clear(list)
    end
    local function muteFx(fx)
        if not (fx:IsA("PostEffect") and BLIND_FX[fx.Name]) then return end
        if fx.Enabled then fx.Enabled = false end
        table.insert(blindConns, fx:GetPropertyChangedSignal("Enabled"):Connect(function()
            if noFlashlight and fx.Enabled then fx.Enabled = false end
        end))
    end
    local function isBlindOverlay(g)
        return g:IsA("GuiObject") and g:FindFirstChild("Vignette") ~= nil and g:FindFirstChild("Glow") ~= nil
            and g:FindFirstChild("Smoke") ~= nil
    end
    local mutedOverlays = {}
    local function muteOverlay(g)
        if mutedOverlays[g] then return end
        mutedOverlays[g] = true
        if g.Visible then g.Visible = false end
        table.insert(blindConns, g:GetPropertyChangedSignal("Visible"):Connect(function()
            if noFlashlight and g.Visible then g.Visible = false end
        end))
    end
    local function watchHead(char)
        clearConns(blindCharConns)
        local head = char and char:WaitForChild("Head", 10)
        if not (noFlashlight and head) then return end
        local function zero()
            local b = head:GetAttribute("Blindness")
            if type(b) == "number" and b > 0 then head:SetAttribute("Blindness", 0) end
        end
        zero()
        table.insert(blindCharConns, head:GetAttributeChangedSignal("Blindness"):Connect(function()
            if noFlashlight then zero() end
        end))
    end
    local function watchCamera(cam)
        if not cam then return end
        for _, fx in ipairs(cam:GetChildren()) do muteFx(fx) end
        table.insert(blindConns, cam.ChildAdded:Connect(function(fx)
            if noFlashlight then task.defer(muteFx, fx) end
        end))
    end
    local s = KillerTab:AddSection("Killer Utility")
    s:AddToggle({
        Title    = "No Flashlight (Anti Blind)",
        Default  = false,
        Callback = function(v)
            noFlashlight = v
            clearConns(blindConns)
            clearConns(blindCharConns)
            table.clear(mutedOverlays)
            if not v then return end
            task.spawn(watchHead, LocalPlayer.Character)
            table.insert(blindConns, LocalPlayer.CharacterAdded:Connect(function(c) task.spawn(watchHead, c) end))
            watchCamera(workspace.CurrentCamera)
            table.insert(blindConns, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
                if noFlashlight then watchCamera(workspace.CurrentCamera) end
            end))
            local pg = LocalPlayer:WaitForChild("PlayerGui")
            for _, d in ipairs(pg:GetDescendants()) do
                if d.Name == "Blind" and d:IsA("GuiObject") then
                    d:Destroy()
                elseif isBlindOverlay(d) then
                    muteOverlay(d)
                end
            end
            table.insert(blindConns, pg.DescendantAdded:Connect(function(d)
                if not noFlashlight then return end
                if d.Name == "Blind" and d:IsA("GuiObject") then
                    task.defer(function() if d.Parent then d:Destroy() end end)
                elseif d:IsA("GuiObject") then
                    task.defer(function()
                        if d.Parent and isBlindOverlay(d) then muteOverlay(d) end
                    end)
                end
            end))
        end,
    })
end
task.wait()
do
    local hiddenSec = KillerTab:AddSection("Hidden M2 Aimbot")
    local DASH_RANGE = 45
    local AIM_WINDOW = 1.4
    local m2AimbotEnabled = false
    local aimUntil = 0
    local m2Conns = {}
    local m2RayParams = RaycastParams.new()
    m2RayParams.FilterType = Enum.RaycastFilterType.Exclude
    m2RayParams.RespectCanCollide = true
    local velSample = setmetatable({}, { __mode = "k" })
    local function sampleVelocity(tr)
        local now = tick()
        local s = velSample[tr]
        if not s then
            velSample[tr] = { pos = tr.Position, t = now, vel = Vector3.zero }
        elseif now - s.t >= 0.05 then
            local raw = (tr.Position - s.pos) / (now - s.t)
            s.vel = s.vel:Lerp(Vector3.new(raw.X, 0, raw.Z), 0.5)
            s.pos, s.t = tr.Position, now
        end
    end
    local function isHiddenKiller()
        return LocalPlayer:GetAttribute("SelectedKiller") == "Hidden" and LocalPlayer.Team ~= nil and LocalPlayer.Team.Name == "Killer"
    end
    local function addIfAlive(list, char)
        local tr = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if tr and hum and hum.Health > 0
            and not (char:GetAttribute("Knocked") or char:GetAttribute("IsHooked") or char:GetAttribute("IsCarried")) then
            table.insert(list, tr)
        end
    end
    local function survivorRoots()
        local list = {}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer and pl.Team and pl.Team.Name == "Survivors" then addIfAlive(list, pl.Character) end
        end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and m ~= LocalPlayer.Character and not Players:GetPlayerFromCharacter(m)
                and m:FindFirstChildOfClass("Humanoid") then
                addIfAlive(list, m)
            end
        end
        return list
    end
    local function getTarget()
        local c = LocalPlayer.Character
        local hrp = c and c:FindFirstChild("HumanoidRootPart")
        if not hrp then return nil end
        local best, bestDist = nil, DASH_RANGE
        for _, tr in ipairs(survivorRoots()) do
            local delta = Vector3.new(tr.Position.X - hrp.Position.X, 0, tr.Position.Z - hrp.Position.Z)
            local dist = delta.Magnitude
            if dist < bestDist and dist > 0.5 then
                m2RayParams.FilterDescendantsInstances = { c, tr.Parent }
                local from = CFrame.lookAt(hrp.Position, hrp.Position + delta)
                if not workspace:Blockcast(from, hrp.Size, delta, m2RayParams) then
                    best, bestDist = tr, dist
                end
            end
        end
        return best, bestDist
    end
    local function aimPoint(tr, dist)
        local s = velSample[tr]
        local vel = s and s.vel or Vector3.zero
        return tr.Position + vel * (math.min(dist / 80, 0.4) + 0.1)
    end
    _G.HiddenM2AimDir = function(char)
        if not (m2AimbotEnabled and isHiddenKiller() and char == LocalPlayer.Character) then return nil end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local tr, dist = getTarget()
        if not (hrp and tr) then return nil end
        local d = aimPoint(tr, dist) - hrp.Position
        d = Vector3.new(d.X, 0, d.Z)
        if d.Magnitude < 0.5 then return nil end
        d = d.Unit
        hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + d)
        return d
    end
    local function wrapDash()
        if _G.HiddenDashWrapped then return end
        local ok, mod = pcall(function() return require(ReplicatedStorage.Modules.Killers.HiddenMarkDash) end)
        if not (ok and type(mod) == "table" and type(mod.start) == "function") then return end
        local origStart = mod.start
        mod.start = function(char, dir, ...)
            if LynxG.HiddenM2AimDir then
                local okDir, d = pcall(LynxG.HiddenM2AimDir, char)
                if okDir and typeof(d) == "Vector3" then dir = d end
            end
            return origStart(char, dir, ...)
        end
        _G.HiddenDashWrapped = true
    end
    hiddenSec:AddToggle({
        Title = "Hidden M2 Aimbot (Nearest Visible)",
        Default = false,
        Callback = function(v)
            m2AimbotEnabled = v
            for _, c in ipairs(m2Conns) do c:Disconnect() end
            m2Conns = {}
            pcall(function() RunService:UnbindFromRenderStep("LynxHiddenM2Aim") end)
            aimUntil = 0
            if not v then return end
            wrapDash()
            local hiddenRemotes = ReplicatedStorage:FindFirstChild("Remotes")
            hiddenRemotes = hiddenRemotes and hiddenRemotes:FindFirstChild("Killers")
            hiddenRemotes = hiddenRemotes and hiddenRemotes:FindFirstChild("Hidden")
            local prepare = hiddenRemotes and hiddenRemotes:FindFirstChild("preparem2")
            if prepare and prepare:IsA("BindableEvent") then
                table.insert(m2Conns, prepare.Event:Connect(function()
                    if isHiddenKiller() then aimUntil = tick() + AIM_WINDOW end
                end))
            end
            local lastSample = 0
            table.insert(m2Conns, RunService.Heartbeat:Connect(function()
                if not isHiddenKiller() or tick() - lastSample < 0.05 then return end
                lastSample = tick()
                for _, tr in ipairs(survivorRoots()) do sampleVelocity(tr) end
            end))
            RunService:BindToRenderStep("LynxHiddenM2Aim", Enum.RenderPriority.Camera.Value + 1, function()
                if tick() > aimUntil or not isHiddenKiller() then return end
                local tr, dist = getTarget()
                local cam = workspace.CurrentCamera
                if tr and cam then
                    cam.CFrame = CFrame.lookAt(cam.CFrame.Position, aimPoint(tr, dist))
                end
            end)
        end
    })
end
task.wait()
do
    local autoParryKiller = false
    local ANTI_PARRY_RANGE = 10
    local PARRY_WINDOW = 0.9
    local PARRY_ANIM_IDS = { ["rbxassetid://81793464499285"] = true }
    local function learnParryAnim(char)
        if not getscriptbytecode then return end
        for _, m in ipairs(char:GetChildren()) do
            if m:IsA("Model") then
                for _, s in ipairs(m:GetDescendants()) do
                    if s:IsA("LocalScript") then
                        local ok, bc = pcall(getscriptbytecode, s)
                        if ok and type(bc) == "string" and bc:find("ParryClient", 1, true) then
                            for i = 1, #bc - 8 do
                                if bc:byte(i) == 2 then
                                    local n = string.unpack("<d", bc, i + 1)
                                    if n >= 1e6 and n < 1e16 and n == math.floor(n) then
                                        PARRY_ANIM_IDS[string.format("rbxassetid://%d", n)] = true
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    local antiParryConns = {}
    local ATTACK_WINDOW = 0.4
    local parryUntil = setmetatable({}, { __mode = "k" })
    local attackUntil = 0
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local attacks = remotes and remotes:FindFirstChild("Attacks")
    local basicAttackRemote = attacks and attacks:FindFirstChild("BasicAttack")
    local lungeRemote = attacks and attacks:FindFirstChild("Lunge")
    local lookRemote = remotes and remotes:FindFirstChild("getlookvector")
    local ATTACK_DELAY = 0.15
    local turnUntil, turnFrom, turnStartedAt = 0, nil, 0
    local function turnAwayFrom(survivorRoot, untilT)
        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not (root and hum) then return end
        turnFrom = survivorRoot
        local running = tick() < turnUntil
        turnUntil = math.max(turnUntil, untilT)
        if running then return end
        turnStartedAt = tick()
        local oldLook = root.CFrame.LookVector
        oldLook = Vector3.new(oldLook.X, 0, oldLook.Z)
        local camYaw = 0
        local away = root.Position - survivorRoot.Position
        away = Vector3.new(away.X, 0, away.Z)
        if away.Magnitude > 0 then
            root.CFrame = CFrame.lookAt(root.Position, root.Position + away.Unit)
            local cam = workspace.CurrentCamera
            if cam and oldLook.Magnitude > 0 then
                camYaw = math.atan2(-away.X, -away.Z) - math.atan2(-oldLook.X, -oldLook.Z)
                local p = root.Position
                cam.CFrame = CFrame.new(p) * CFrame.Angles(0, camYaw, 0) * CFrame.new(-p) * cam.CFrame
            end
            if lookRemote then pcall(function() lookRemote:FireServer(away.Unit) end) end
        end
        hum.AutoRotate = false
        task.spawn(function()
            while tick() < turnUntil and root.Parent and turnFrom and turnFrom.Parent
                and not char:GetAttribute("Immobile") do
                local away = root.Position - turnFrom.Position
                away = Vector3.new(away.X, 0, away.Z)
                if away.Magnitude > 0 then
                    root.CFrame = CFrame.lookAt(root.Position, root.Position + away.Unit)
                end
                RunService.Heartbeat:Wait()
            end
            turnUntil = 0
            if root.Parent and not char:GetAttribute("Immobile") then
                if oldLook.Magnitude > 0 then
                    root.CFrame = CFrame.lookAt(root.Position, root.Position + oldLook.Unit)
                end
                local cam = workspace.CurrentCamera
                if cam and camYaw ~= 0 then
                    local p = root.Position
                    cam.CFrame = CFrame.new(p) * CFrame.Angles(0, -camYaw, 0) * CFrame.new(-p) * cam.CFrame
                end
            end
            local waitUntil = tick() + 6
            while hum.Parent and char:GetAttribute("Immobile") and tick() < waitUntil do
                RunService.Heartbeat:Wait()
            end
            if hum.Parent then hum.AutoRotate = true end
        end)
    end
    local function tryTurnFrom(char)
        local myChar = LocalPlayer.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local sRoot = char:FindFirstChild("HumanoidRootPart")
        if not (myRoot and sRoot) then return end
        if myChar:GetAttribute("IsStunned") or myChar:GetAttribute("Immobile") then return end
        local to = sRoot.Position - myRoot.Position
        to = Vector3.new(to.X, 0, to.Z)
        if to.Magnitude > ANTI_PARRY_RANGE then return end
        local look = myRoot.CFrame.LookVector
        look = Vector3.new(look.X, 0, look.Z)
        if to.Magnitude > 0 and look.Magnitude > 0 and look.Unit:Dot(to.Unit) < 0 then return end
        turnAwayFrom(sRoot, math.max(parryUntil[char] or 0, attackUntil))
        return true
    end
    local function hookSurvivorParry(pl)
        local char = pl.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local animator = hum and hum:FindFirstChildOfClass("Animator")
        if not animator then return end
        pcall(learnParryAnim, char)
        table.insert(antiParryConns, char.ChildAdded:Connect(function(c)
            if c:IsA("Model") then task.wait(0.5) pcall(learnParryAnim, char) end
        end))
        table.insert(antiParryConns, animator.AnimationPlayed:Connect(function(track)
            if not autoParryKiller then return end
            local id = track.Animation and track.Animation.AnimationId or ""
            if not PARRY_ANIM_IDS[id] then return end
            parryUntil[char] = tick() + PARRY_WINDOW
            if tick() < attackUntil then tryTurnFrom(char) end
        end))
    end
    local resending = false
    local function resend(remote, args)
        resending = true
        pcall(function() remote:FireServer(table.unpack(args, 1, args.n)) end)
        resending = false
    end
    local function onOwnAttack(remote, ...)
        attackUntil = tick() + ATTACK_WINDOW
        local active = false
        for _, t in pairs(parryUntil) do
            if t > tick() then active = true break end
        end
        if not active then return false end
        for char, t in pairs(parryUntil) do
            if t > tick() then tryTurnFrom(char) end
        end
        local args = table.pack(...)
        local wait = tick() < turnUntil and (turnStartedAt + ATTACK_DELAY - tick()) or 0
        if wait <= 0 then
            task.spawn(resend, remote, args)
        elseif remote == basicAttackRemote then
            task.delay(wait, resend, remote, args)
        end
        return true
    end
    _G.AntiParryOnFire = nil
    _G.AntiParryFire = function(remote, ...)
        if not autoParryKiller or resending then return false end
        if remote ~= basicAttackRemote and remote ~= lungeRemote then return false end
        return onOwnAttack(remote, ...)
    end
    local s = KillerTab:AddSection("Trigger Auto Parry")
    s:AddToggle({
        Title    = "Trigger Auto Parry (Fake Hit)",
        Default  = false,
        Callback = function(v)
            autoParryKiller = v
            for _, c in ipairs(antiParryConns) do pcall(function() c:Disconnect() end) end
            antiParryConns = {}
            if v then
                for _, pl in ipairs(Players:GetPlayers()) do
                    if pl ~= LocalPlayer then
                        hookSurvivorParry(pl)
                        table.insert(antiParryConns, pl.CharacterAdded:Connect(function()
                            task.wait(1)
                            hookSurvivorParry(pl)
                        end))
                    end
                end
                table.insert(antiParryConns, Players.PlayerAdded:Connect(function(pl)
                    table.insert(antiParryConns, pl.CharacterAdded:Connect(function()
                        task.wait(1)
                        hookSurvivorParry(pl)
                    end))
                end))
                task.spawn(function()
                    local attackAnimIds = {
                        "rbxassetid://110355011987939"
                    }
                    local currentAnimator = nil
                    local loadedTracks = {}
                    while autoParryKiller do
                        local char = game.Players.LocalPlayer.Character
                        if char and not char:GetAttribute("IsStunned") and not char:GetAttribute("Immobile") then
                            local hum = char:FindFirstChildOfClass("Humanoid")
                            local animator = hum and hum:FindFirstChildOfClass("Animator")
                            if animator then
                                if currentAnimator ~= animator then
                                    currentAnimator = animator
                                    loadedTracks = {}
                                    for _, id in ipairs(attackAnimIds) do
                                        pcall(function()
                                            local fakeAnim = Instance.new("Animation")
                                            fakeAnim.AnimationId = id
                                            local track = animator:LoadAnimation(fakeAnim)
                                            track.Priority = Enum.AnimationPriority.Core
                                            table.insert(loadedTracks, track)
                                        end)
                                    end
                                end
                                for _, track in ipairs(loadedTracks) do
                                    pcall(function()
                                        track:Play(0, 0.001, 1)
                                        task.delay(0.2, function()
                                            if track and track.IsPlaying then track:Stop() end
                                        end)
                                    end)
                                end
                            end
                        end
                        task.wait(0.3)
                    end
                end)
            end
        end
    })
end
task.wait()
do
    local fakePerksSection = KillerTab:AddSection("Fake Perks & Attributes")
    local FAKE_ATTRS = {
        swift      = { mult = 2, on = false },
        breakspeed = { mult = 2, on = false },
    }
    local fakeBase = {}
    local fakeApplied = {}
    local fakeConns = {}
    local fakeChar = nil
    local function isKillerNow()
        return LocalPlayer.Team ~= nil and LocalPlayer.Team.Name == "Killer"
    end
    local function applyFake(attr)
        local char = fakeChar
        if not (char and char.Parent) then return end
        local cfg = FAKE_ATTRS[attr]
        local cur = char:GetAttribute(attr)
        if cur ~= nil and cur ~= fakeApplied[attr] then fakeBase[attr] = cur end
        local base = tonumber(fakeBase[attr]) or 1
        if cfg.on and isKillerNow() then
            local want = math.max(base, 1) * cfg.mult
            fakeApplied[attr] = want
            if cur ~= want then char:SetAttribute(attr, want) end
        elseif fakeApplied[attr] ~= nil then
            fakeApplied[attr] = nil
            if cur ~= base then char:SetAttribute(attr, base) end
        end
    end
    local function bindFakeChar(char)
        for _, c in ipairs(fakeConns) do pcall(function() c:Disconnect() end) end
        table.clear(fakeConns)
        table.clear(fakeBase)
        table.clear(fakeApplied)
        fakeChar = char
        if not char then return end
        for attr in pairs(FAKE_ATTRS) do
            table.insert(fakeConns, char:GetAttributeChangedSignal(attr):Connect(function()
                if char:GetAttribute(attr) ~= fakeApplied[attr] then applyFake(attr) end
            end))
            applyFake(attr)
        end
    end
    local function refreshFake()
        if LocalPlayer.Character ~= fakeChar then bindFakeChar(LocalPlayer.Character) end
        for attr in pairs(FAKE_ATTRS) do applyFake(attr) end
    end
    LocalPlayer.CharacterAdded:Connect(function(c) task.defer(bindFakeChar, c) end)
    LocalPlayer:GetPropertyChangedSignal("Team"):Connect(function() task.defer(refreshFake) end)
    fakePerksSection:AddToggle({
        Title    = "Fake Containment (Instant Vault)",
        Default  = false,
        Callback = function(v)
            FAKE_ATTRS.swift.on = v
            refreshFake()
        end,
    })
    fakePerksSection:AddToggle({
        Title    = "Instant Break (Pallet & Gen)",
        Default  = false,
        Callback = function(v)
            FAKE_ATTRS.breakspeed.on = v
            refreshFake()
        end,
    })
end
task.wait()
local EspTab = Win:AddTab({ Name = "ESP", Icon = "eyes" })
do
    local espEnabled   = false
    local espSurvivor  = true
    local espMurder    = true
    local espGenerator = true
    local espGate      = false
    local espHook      = false
    local espPallet    = false
    local espTrap      = false
    local espPumpkin   = false
    local espZombie    = true
    local ShowName     = false
    local ShowDistance = false
    local ShowHP       = false
    local ShowHL       = true
    local HL_BUDGET    = (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) and 10 or 22
    local LOOP_RATE    = 1
    local SCAN_CHUNK   = 400
    local playerESP          = {}
    local mapESP             = {}
    local zombieESP          = {}
    local labelCache         = {}
    local mapScanConnections = {}
    local perPlayerConnections = {}
    local globalConnections  = {}
    local mapScanned         = false
    local scanGen            = 0
    local C_SUR    = Color3.fromRGB(64, 224, 255)
    local C_KIL    = Color3.fromRGB(255, 93, 108)
    local C_GEN    = Color3.fromRGB(150, 0, 200)
    local C_GATE   = Color3.fromRGB(255, 255, 255)
    local C_HOOK   = Color3.fromRGB(132, 255, 169)
    local C_PAL    = Color3.fromRGB(74, 255, 181)
    local C_TRAP   = Color3.fromRGB(255, 120, 0)
    local C_TRAP_OFF = Color3.fromRGB(140, 140, 140)
    local C_PUMPKIN = Color3.fromRGB(255, 190, 40)
    local C_ZOMBIE = Color3.fromRGB(255, 200, 0)
    local C_KNOCK  = Color3.fromRGB(255, 165, 0)
    local CollectionServiceESP = game:GetService("CollectionService")
    local function disconnectAll(list)
        for _, c in pairs(list) do pcall(function() c:Disconnect() end) end
        table.clear(list)
    end
    local function destroyData(d)
        if d.highlight then pcall(function() d.highlight:Destroy() end) end
        if d.bill then pcall(function() d.bill:Destroy() end) end
    end
    local function removePlayerESP(char)
        local d = playerESP[char]
        if d then destroyData(d) playerESP[char] = nil labelCache[char] = nil end
    end
    local function removeMapESP(obj)
        local d = mapESP[obj]
        if d then destroyData(d) mapESP[obj] = nil end
    end
    local function removeZombieESP(obj)
        local d = zombieESP[obj]
        if d then destroyData(d) zombieESP[obj] = nil end
    end
    local function setColor(d, color)
        if d.color == color then return end
        d.color = color
        if d.highlight then d.highlight.FillColor, d.highlight.OutlineColor = color, color end
        if d.mainLbl then d.mainLbl.TextColor3 = color end
    end
    local function objPos(obj)
        if obj:IsA("BasePart") then return obj.Position end
        local ok, cf = pcall(obj.GetPivot, obj)
        return ok and cf.Position or nil
    end
    local function buildESP(obj, color, title, withLabel)
        local hl = Instance.new("Highlight")
        hl.Adornee = obj
        hl.FillColor = color
        hl.FillTransparency = 0.8
        hl.OutlineColor = color
        hl.OutlineTransparency = 0.1
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Enabled = false
        hl.Parent = obj
        local d = { highlight = hl, hlOn = false, color = color, baseName = title or obj.Name, obj = obj }
        if withLabel then
            local bill = Instance.new("BillboardGui")
            bill.Size = UDim2.new(0, 400, 0, 30)
            bill.Adornee = obj
            bill.AlwaysOnTop = true
            bill.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
            bill.Enabled = false
            bill.Parent = obj
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1, 0, 1, 0)
            lbl.BackgroundTransparency = 1
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 13
            lbl.TextColor3 = color
            lbl.TextStrokeTransparency = 0
            lbl.TextXAlignment = Enum.TextXAlignment.Center
            lbl.Text = d.baseName
            lbl.Parent = bill
            d.bill, d.mainLbl = bill, lbl
        else
            d.pos = objPos(obj)
        end
        return d
    end
    local function setHL(d, on)
        if d.hlOn ~= on then
            d.hlOn = on
            d.highlight.Enabled = on
        end
    end
    local candidates = {}
    local function refreshHighlights()
        if not ShowHL then
            for _, d in pairs(playerESP) do setHL(d, false) end
            for _, d in pairs(mapESP) do setHL(d, false) end
            for _, d in pairs(zombieESP) do setHL(d, false) end
            return
        end
        local budget = HL_BUDGET
        for _, d in pairs(playerESP) do
            if budget > 0 then setHL(d, true) budget = budget - 1 else setHL(d, false) end
        end
        local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        local myPos = root and root.Position or Vector3.zero
        table.clear(candidates)
        for obj, d in pairs(zombieESP) do
            d.pos = objPos(obj) or d.pos
            if d.pos then d.dist = (d.pos - myPos).Magnitude candidates[#candidates + 1] = d end
        end
        for _, d in pairs(mapESP) do
            if d.pos then d.dist = (d.pos - myPos).Magnitude candidates[#candidates + 1] = d end
        end
        if #candidates > budget then
            table.sort(candidates, function(a, b) return a.dist < b.dist end)
        end
        for i, d in ipairs(candidates) do setHL(d, i <= budget) end
    end
    local refreshQueued = false
    local function queueRefresh()
        if refreshQueued then return end
        refreshQueued = true
        task.delay(0.1, function()
            refreshQueued = false
            if espEnabled then refreshHighlights() end
        end)
    end
    local function getGameValue(obj, name)
        if not obj then return nil end
        local a = obj:GetAttribute(name)
        if a ~= nil then return a end
        local c = obj:FindFirstChild(name)
        if c then
            local ok, v = pcall(function() return c.Value end)
            if ok then return v end
        end
        return nil
    end
    local function isKnockedDown(char)
        if char:GetAttribute("Knocked") == true then return true end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then return true end
        return char:FindFirstChild("Knocked") ~= nil
    end
    local function tryAddScp(obj)
        if not (espEnabled and espZombie) or zombieESP[obj] or not obj:IsA("Model") then return end
        if not obj:FindFirstChildOfClass("Humanoid") then
            for _ = 1, 10 do
                task.wait(0.2)
                if not obj.Parent then return end
                if obj:FindFirstChildOfClass("Humanoid") then break end
            end
            if not obj:FindFirstChildOfClass("Humanoid") then return end
        end
        if espEnabled and espZombie and not zombieESP[obj] and obj.Parent then
            zombieESP[obj] = buildESP(obj, C_ZOMBIE, "Zombie Dummy")
            queueRefresh()
        end
    end
    local function isScp(obj)
        return string.lower(string.sub(obj.Name, 1, 3)) == "scp"
    end
    local function applyPlayerESP(pl)
        local char = pl.Character
        if not espEnabled or not char or char.Name == "Lobby" then return end
        local isMurder = false
        for _ = 1, 10 do
            if pl.Team and pl.Team.Name ~= "Neutral" and pl.Team.Name ~= "" then
                isMurder = pl.Team.Name == "Killer"
                break
            end
            task.wait(0.5)
            if not espEnabled or pl.Character ~= char then return end
        end
        local existing = playerESP[char]
        if existing and existing.isMurder ~= isMurder then
            removePlayerESP(char)
            existing = nil
        end
        if isMurder then
            if not espMurder then removePlayerESP(char) return end
            if not existing then
                local selKiller = getGameValue(pl, "SelectedKiller")
                local kName = (selKiller and tostring(selKiller) ~= "") and tostring(selKiller) or pl.Name
                local d = buildESP(char, C_KIL, kName, true)
                d.isMurder, d.isKiller = true, true
                playerESP[char] = d
                queueRefresh()
            end
        else
            if not espSurvivor then removePlayerESP(char) return end
            if not existing then
                local d = buildESP(char, C_SUR, pl.Name, true)
                d.isMurder, d.isKiller, d.wasKnocked = false, false, false
                playerESP[char] = d
                queueRefresh()
            end
        end
    end
    local function botKind(m)
        if not (m and m:IsA("Model") and m.Parent == workspace) then return nil end
        if Players:GetPlayerFromCharacter(m) or not m:FindFirstChildOfClass("Humanoid") then return nil end
        if isScp(m) then return nil end
        if m:GetAttribute("MorphedKiller") or CollectionServiceESP:HasTag(m, "Killer") then return "killer" end
        if m:GetAttribute("RoundBot") or CollectionServiceESP:HasTag(m, "SurvivorBot") then return "survivor" end
        return nil
    end
    local function applyBotESP(m)
        if not espEnabled then return end
        local kind = botKind(m)
        if not kind then return end
        local isMurder = kind == "killer"
        local existing = playerESP[m]
        if existing and existing.isMurder ~= isMurder then
            removePlayerESP(m)
            existing = nil
        end
        if isMurder then
            if not espMurder then removePlayerESP(m) return end
            if not existing then
                local mk = m:GetAttribute("MorphedKiller")
                local d = buildESP(m, C_KIL, (mk and tostring(mk) ~= "") and (tostring(mk) .. " (Bot)") or (m.Name .. " (Bot)"), true)
                d.isMurder, d.isKiller = true, true
                playerESP[m] = d
                queueRefresh()
            end
        else
            if not espSurvivor then removePlayerESP(m) return end
            if not existing then
                local d = buildESP(m, C_SUR, m.Name .. " (Bot)", true)
                d.isMurder, d.isKiller, d.wasKnocked = false, false, false
                playerESP[m] = d
                queueRefresh()
            end
        end
    end
    local function refreshAllPlayers()
        if not espEnabled then return end
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer then task.spawn(applyPlayerESP, pl) end
        end
        for m in pairs(playerESP) do
            if not Players:GetPlayerFromCharacter(m) then
                local kind = botKind(m)
                if (kind == "killer" and not espMurder) or (kind == "survivor" and not espSurvivor) then removePlayerESP(m) end
            end
        end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") then applyBotESP(m) end
        end
    end
    local ESP_MAP_NAMES = { Generator = true, Gate = true, Hook = true, Pallet = true, Palletwrong = true, Newpallet = true }
    local function handleMapObject(child)
        if not espEnabled or mapESP[child] then return end
        local name = child.Name
        if not ESP_MAP_NAMES[name] or not child:IsA("Model") or not child.Parent then return end
        local d
        if name == "Generator" then
            if espGenerator then d = buildESP(child, C_GEN, "Generator") end
        elseif name == "Gate" then
            if espGate and child:FindFirstChild("ExitLever", true) then d = buildESP(child, C_GATE, "Gate") end
        elseif name == "Hook" then
            if espHook then d = buildESP(child, C_HOOK, "Hook") end
        elseif espPallet then
            d = buildESP(child, C_PAL, "Pallet")
        end
        if d then mapESP[child] = d queueRefresh() end
    end
    local function clearAllMapESP()
        for obj in pairs(mapESP) do removeMapESP(obj) end
        for obj in pairs(zombieESP) do removeZombieESP(obj) end
    end
    local function scanMapOnce()
        if not espEnabled or mapScanned then return end
        mapScanned = true
        scanGen = scanGen + 1
        local myGen = scanGen
        disconnectAll(mapScanConnections)
        clearAllMapESP()
        local wantMap = espGenerator or espGate or espHook or espPallet
        local map = workspace:FindFirstChild("Map")
        if map and (wantMap or espZombie) then
            task.spawn(function()
                local visited = 0
                local function walk(parent, depth)
                    for _, child in ipairs(parent:GetChildren()) do
                        if myGen ~= scanGen then return end
                        visited = visited + 1
                        if visited % SCAN_CHUNK == 0 then task.wait() end
                        if ESP_MAP_NAMES[child.Name] and child:IsA("Model") then
                            handleMapObject(child)
                        elseif isScp(child) and child:IsA("Model") then
                            if espZombie then task.spawn(tryAddScp, child) end
                        elseif depth < 4 and (child:IsA("Folder") or child:IsA("Model")) then
                            walk(child, depth + 1)
                        end
                    end
                end
                walk(map, 1)
            end)
            table.insert(mapScanConnections, map.DescendantAdded:Connect(function(desc)
                local n = desc.Name
                if ESP_MAP_NAMES[n] then
                    if desc:IsA("Model") then task.defer(handleMapObject, desc) end
                elseif n == "ExitLever" then
                    local gate = desc:FindFirstAncestor("Gate")
                    if gate then task.defer(handleMapObject, gate) end
                elseif espZombie and desc:IsA("Model") and isScp(desc) then
                    task.spawn(tryAddScp, desc)
                end
            end))
            table.insert(mapScanConnections, map.DescendantRemoving:Connect(function(desc)
                if mapESP[desc] then removeMapESP(desc) end
                if zombieESP[desc] then removeZombieESP(desc) end
            end))
        end
        if espZombie then
            for _, child in ipairs(workspace:GetChildren()) do
                if isScp(child) then task.spawn(tryAddScp, child) end
            end
            table.insert(mapScanConnections, workspace.ChildAdded:Connect(function(child)
                if isScp(child) then task.spawn(tryAddScp, child) end
            end))
            table.insert(mapScanConnections, workspace.ChildRemoved:Connect(function(child)
                if zombieESP[child] then removeZombieESP(child) end
            end))
        end
        local function paintTrap(trap)
            local d = mapESP[trap]
            if d then setColor(d, trap:GetAttribute("Armed") == false and C_TRAP_OFF or C_TRAP) end
        end
        local function addTrap(trap)
            if not (espEnabled and espTrap) or mapESP[trap] then return end
            if not (trap:IsA("Model") and trap:IsDescendantOf(workspace)) then return end
            mapESP[trap] = buildESP(trap, C_TRAP, "Trap")
            paintTrap(trap)
            table.insert(mapScanConnections, trap:GetAttributeChangedSignal("Armed"):Connect(function()
                paintTrap(trap)
            end))
            queueRefresh()
        end
        if espTrap then
            for _, trap in ipairs(CollectionServiceESP:GetTagged("BearTrap")) do addTrap(trap) end
            table.insert(mapScanConnections, CollectionServiceESP:GetInstanceAddedSignal("BearTrap"):Connect(function(trap)
                task.defer(addTrap, trap)
            end))
            table.insert(mapScanConnections, CollectionServiceESP:GetInstanceRemovedSignal("BearTrap"):Connect(function(trap)
                if mapESP[trap] then removeMapESP(trap) end
            end))
        end
        local function addPumpkin(part)
            if not (espEnabled and espPumpkin) or mapESP[part] then return end
            if not (part:IsA("BasePart") and part:IsDescendantOf(workspace)) then return end
            local target = part
            local parent = part.Parent
            if part.Transparency >= 1 and parent and parent:IsA("Model") and parent ~= workspace
                and parent.Name ~= "Map" and parent.Name ~= "Pumpkins" then
                target = parent
            end
            mapESP[part] = buildESP(target, C_PUMPKIN, "Pumpkin")
            queueRefresh()
        end
        if espPumpkin then
            for _, part in ipairs(CollectionServiceESP:GetTagged("pumpkin")) do addPumpkin(part) end
            table.insert(mapScanConnections, CollectionServiceESP:GetInstanceAddedSignal("pumpkin"):Connect(function(part)
                task.defer(addPumpkin, part)
            end))
            table.insert(mapScanConnections, CollectionServiceESP:GetInstanceRemovedSignal("pumpkin"):Connect(function(part)
                if mapESP[part] then removeMapESP(part) end
            end))
        end
    end
    local function buildLabelText(char, data, hrp)
        local parts = {}
        if ShowName then parts[#parts + 1] = data.baseName end
        if ShowHP then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then parts[#parts + 1] = "[ " .. math.floor(hum.Health) .. " HP ]" end
        end
        if ShowDistance and hrp then
            local tp = char:FindFirstChild("HumanoidRootPart")
            if tp then
                parts[#parts + 1] = "[ " .. math.floor((hrp.Position - tp.Position).Magnitude / 2) * 2 .. " M ]"
            end
        end
        return #parts > 0 and table.concat(parts, " ") or nil
    end
    local function startEspLoop()
        if _G.LynxEspThread then
            pcall(task.cancel, _G.LynxEspThread)
            _G.LynxEspThread = nil
        end
        _G.LynxEspThread = task.spawn(function()
            while espEnabled do
                local needLabel = ShowName or ShowDistance or ShowHP
                local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                for char, data in pairs(playerESP) do
                    if not char.Parent then
                        removePlayerESP(char)
                    else
                        if not data.isKiller then
                            local knocked = isKnockedDown(char)
                            if data.wasKnocked ~= knocked then
                                data.wasKnocked = knocked
                                setColor(data, knocked and C_KNOCK or C_SUR)
                            end
                        end
                        if data.bill then
                            local text = needLabel and buildLabelText(char, data, hrp) or nil
                            if text then
                                if labelCache[char] ~= text then
                                    labelCache[char] = text
                                    data.mainLbl.Text = text
                                end
                                if not data.bill.Enabled then data.bill.Enabled = true end
                            elseif data.bill.Enabled then
                                labelCache[char] = nil
                                data.bill.Enabled = false
                            end
                        end
                    end
                end
                for obj in pairs(mapESP) do
                    if not obj.Parent then removeMapESP(obj) end
                end
                for obj in pairs(zombieESP) do
                    if not obj.Parent then removeZombieESP(obj) end
                end
                refreshHighlights()
                task.wait(LOOP_RATE)
            end
        end)
    end
    local function cleanupPlayer(pl)
        if perPlayerConnections[pl] then
            disconnectAll(perPlayerConnections[pl])
            perPlayerConnections[pl] = nil
        end
        if pl.Character then removePlayerESP(pl.Character) end
    end
    local function watchPlayer(pl)
        if pl == LocalPlayer then return end
        if perPlayerConnections[pl] then disconnectAll(perPlayerConnections[pl]) end
        perPlayerConnections[pl] = {
            pl.CharacterAdded:Connect(function()
                task.wait(2)
                applyPlayerESP(pl)
            end),
            pl.CharacterRemoving:Connect(removePlayerESP),
            pl:GetPropertyChangedSignal("Team"):Connect(function()
                task.wait(0.5)
                if not espEnabled or not pl.Character or pl.Character.Name == "Lobby" then return end
                removePlayerESP(pl.Character)
                applyPlayerESP(pl)
            end),
        }
        if pl.Character then task.spawn(applyPlayerESP, pl) end
    end
    local function setupPlayerEvents()
        for pl in pairs(perPlayerConnections) do cleanupPlayer(pl) end
        perPlayerConnections = {}
        disconnectAll(globalConnections)
        for _, pl in ipairs(Players:GetPlayers()) do watchPlayer(pl) end
        table.insert(globalConnections, Players.PlayerAdded:Connect(watchPlayer))
        table.insert(globalConnections, Players.PlayerRemoving:Connect(cleanupPlayer))
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") then task.spawn(applyBotESP, m) end
        end
        table.insert(globalConnections, workspace.ChildAdded:Connect(function(m)
            if m.Name == "Map" then
                task.delay(1, function()
                    if espEnabled then mapScanned = false scanMapOnce() end
                end)
            elseif m:IsA("Model") then
                task.delay(0.5, applyBotESP, m)
                task.delay(2, applyBotESP, m)
            end
        end))
        table.insert(globalConnections, workspace.ChildRemoved:Connect(function(m)
            if playerESP[m] and not Players:GetPlayerFromCharacter(m) then removePlayerESP(m) end
        end))
        for _, tag in ipairs({ "SurvivorBot", "Killer" }) do
            table.insert(globalConnections, CollectionServiceESP:GetInstanceAddedSignal(tag):Connect(function(m)
                task.defer(applyBotESP, m)
            end))
        end
    end
    local function stopESP()
        if _G.LynxEspThread then
            pcall(task.cancel, _G.LynxEspThread)
            _G.LynxEspThread = nil
        end
        scanGen = scanGen + 1
        for char in pairs(playerESP) do removePlayerESP(char) end
        clearAllMapESP()
        disconnectAll(mapScanConnections)
        for pl in pairs(perPlayerConnections) do cleanupPlayer(pl) end
        disconnectAll(globalConnections)
        labelCache = {}
        mapScanned = false
    end
    local function startESP()
        setupPlayerEvents()
        mapScanned = false
        scanMapOnce()
        startEspLoop()
    end
    LocalPlayer.CharacterAdded:Connect(function()
        if not espEnabled then return end
        task.wait(2)
        if not espEnabled then return end
        stopESP()
        startESP()
    end)
    local s1 = EspTab:AddSection("Enable ESP")
    s1:AddToggle({ Title = "Enable ESP", Default = false, Callback = function(v)
        if espEnabled == v then return end
        espEnabled = v
        if v then startESP() else stopESP() end
    end })
    local s2 = EspTab:AddSection("ESP Role")
    s2:AddToggle({ Title = "ESP Survivor",     Default = true, Callback = function(v)
        espSurvivor = v
        refreshAllPlayers()
    end })
    s2:AddToggle({ Title = "ESP Killer",       Default = true, Callback = function(v)
        espMurder = v
        refreshAllPlayers()
    end })
    local function rescanMapESP()
        if not espEnabled then return end
        mapScanned = false
        scanMapOnce()
    end
    s2:AddToggle({ Title = "ESP Zombie Dummy", Default = true, Callback = function(v)
        espZombie = v
        rescanMapESP()
    end })
    local s3 = EspTab:AddSection("ESP Object")
    s3:AddToggle({ Title = "ESP Generator", Default = true,  Callback = function(v) espGenerator = v; rescanMapESP() end })
    s3:AddToggle({ Title = "ESP Gate",      Default = false, Callback = function(v) espGate = v; rescanMapESP() end })
    s3:AddToggle({ Title = "ESP Hook",      Default = false, Callback = function(v) espHook = v; rescanMapESP() end })
    s3:AddToggle({ Title = "ESP Pallet",    Default = false, Callback = function(v) espPallet = v; rescanMapESP() end })
    s3:AddToggle({ Title = "ESP Trap",      Default = false, Callback = function(v) espTrap = v; rescanMapESP() end })
    s3:AddToggle({ Title = "ESP Pumpkin",   Default = false, Callback = function(v) espPumpkin = v; rescanMapESP() end })
    local s4 = EspTab:AddSection("ESP Settings")
    s4:AddToggle({ Title = "Show Name",     Default = false, Callback = function(v) ShowName = v end })
    s4:AddToggle({ Title = "Show Distance", Default = false, Callback = function(v) ShowDistance = v end })
    s4:AddToggle({ Title = "Show Health",   Default = false, Callback = function(v) ShowHP = v end })
    local colorTemplates = {
        ["Default Survivor"]     = Color3.fromRGB(64, 224, 255),
        ["Default Killer"]       = Color3.fromRGB(255, 93, 108),
        ["Default Generator"]    = Color3.fromRGB(150, 0, 200),
        ["Default Gate"]         = Color3.fromRGB(255, 255, 255),
        ["Default Hook"]         = Color3.fromRGB(132, 255, 169),
        ["Default Pallet"]       = Color3.fromRGB(74, 255, 181),
        ["Default Trap"]         = Color3.fromRGB(255, 120, 0),
        ["Default Pumpkin"]      = Color3.fromRGB(255, 190, 40),
        ["Default Zombie Dummy"] = Color3.fromRGB(255, 200, 0),
        ["Merah (Red)"]          = Color3.fromRGB(255, 0, 0),
        ["Hijau (Green)"]        = Color3.fromRGB(0, 255, 0),
        ["Biru (Blue)"]          = Color3.fromRGB(0, 0, 255),
        ["Kuning (Yellow)"]      = Color3.fromRGB(255, 255, 0),
        ["Ungu (Purple)"]        = Color3.fromRGB(128, 0, 128),
        ["Cyan"]                 = Color3.fromRGB(0, 255, 255),
        ["Putih (White)"]        = Color3.fromRGB(255, 255, 255),
        ["Hitam (Black)"]        = Color3.fromRGB(0, 0, 0),
        ["Pink"]                 = Color3.fromRGB(255, 192, 203),
        ["Orange"]               = Color3.fromRGB(255, 165, 0),
    }
    local colorOptions = {}
    for k in pairs(colorTemplates) do table.insert(colorOptions, k) end
    local function recolorMap(name, color)
        for obj, d in pairs(mapESP) do
            if d.baseName == name then setColor(d, color) end
        end
    end
    local s5 = EspTab:AddSection("Custom ESP Colors")
    pcall(function()
        s5:AddDropdown({ Title = "Survivor Color", Options = colorOptions, Default = "Default Survivor", Callback = function(v)
            if not colorTemplates[v] then return end
            C_SUR = colorTemplates[v]
            for _, d in pairs(playerESP) do
                if not d.isKiller and not d.wasKnocked then setColor(d, C_SUR) end
            end
        end })
        s5:AddDropdown({ Title = "Killer Color", Options = colorOptions, Default = "Default Killer", Callback = function(v)
            if not colorTemplates[v] then return end
            C_KIL = colorTemplates[v]
            for _, d in pairs(playerESP) do
                if d.isKiller then setColor(d, C_KIL) end
            end
        end })
        s5:AddDropdown({ Title = "Zombie Dummy Color", Options = colorOptions, Default = "Default Zombie Dummy", Callback = function(v)
            if not colorTemplates[v] then return end
            C_ZOMBIE = colorTemplates[v]
            for _, d in pairs(zombieESP) do setColor(d, C_ZOMBIE) end
        end })
        s5:AddDropdown({ Title = "Generator Color", Options = colorOptions, Default = "Default Generator", Callback = function(v)
            if colorTemplates[v] then C_GEN = colorTemplates[v] recolorMap("Generator", C_GEN) end
        end })
        s5:AddDropdown({ Title = "Gate Color", Options = colorOptions, Default = "Default Gate", Callback = function(v)
            if colorTemplates[v] then C_GATE = colorTemplates[v] recolorMap("Gate", C_GATE) end
        end })
        s5:AddDropdown({ Title = "Hook Color", Options = colorOptions, Default = "Default Hook", Callback = function(v)
            if colorTemplates[v] then C_HOOK = colorTemplates[v] recolorMap("Hook", C_HOOK) end
        end })
        s5:AddDropdown({ Title = "Pallet Color", Options = colorOptions, Default = "Default Pallet", Callback = function(v)
            if colorTemplates[v] then C_PAL = colorTemplates[v] recolorMap("Pallet", C_PAL) end
        end })
        s5:AddDropdown({ Title = "Trap Color", Options = colorOptions, Default = "Default Trap", Callback = function(v)
            if not colorTemplates[v] then return end
            C_TRAP = colorTemplates[v]
            for obj, d in pairs(mapESP) do
                if d.baseName == "Trap" and obj:GetAttribute("Armed") ~= false then setColor(d, C_TRAP) end
            end
        end })
        s5:AddDropdown({ Title = "Pumpkin Color", Options = colorOptions, Default = "Default Pumpkin", Callback = function(v)
            if colorTemplates[v] then C_PUMPKIN = colorTemplates[v] recolorMap("Pumpkin", C_PUMPKIN) end
        end })
    end)
end
task.wait()
local AimTab = Win:AddTab({ Name = "Aimbot", Icon = "crosshair" })
do
    local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    local aim = {
        enabled   = false,
        mode      = IS_MOBILE and "Shortcut" or "Hold RMB",
        target    = "Auto",
        part      = "Torso",
        fov       = 120,
        smooth    = 0,
        wallCheck = false,
        showFOV   = false,
        showLine  = false,
        rmbHeld   = false,
        locked    = false,
    }
    local cross = {
        enabled = false,
        style   = "Cross",
        size    = 8,
        gap     = 4,
        thick   = 2,
        color   = Color3.fromRGB(255, 255, 255),
        outline = true,
    }
    local AIM_BIND = "LynxAimbot"
    local aimConns = {}
    local aimRayParams = RaycastParams.new()
    aimRayParams.FilterType = Enum.RaycastFilterType.Exclude
    aimRayParams.IgnoreWater = true
    if _G.LynxAimGui then pcall(function() _G.LynxAimGui:Destroy() end) end
    local aimGui = Instance.new("ScreenGui")
    aimGui.Name = "LynxAimGui"
    aimGui.IgnoreGuiInset = true
    aimGui.ResetOnSpawn = false
    aimGui.DisplayOrder = 10
    aimGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    if not pcall(function() aimGui.Parent = gethui() end) or not aimGui.Parent then
        if not pcall(function() aimGui.Parent = game:GetService("CoreGui") end) or not aimGui.Parent then
            aimGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
        end
    end
    _G.LynxAimGui = aimGui
    local fovRing = Instance.new("Frame")
    fovRing.Name = "FOV"
    fovRing.AnchorPoint = Vector2.new(0.5, 0.5)
    fovRing.Position = UDim2.fromScale(0.5, 0.5)
    fovRing.BackgroundTransparency = 1
    fovRing.Visible = false
    fovRing.Parent = aimGui
    Instance.new("UICorner", fovRing).CornerRadius = UDim.new(0.5, 0)
    local fovStroke = Instance.new("UIStroke")
    fovStroke.Color = Color3.fromRGB(255, 255, 255)
    fovStroke.Transparency = 0.35
    fovStroke.Thickness = 1.5
    fovStroke.Parent = fovRing
    local function refreshFOV()
        fovRing.Size = UDim2.fromOffset(aim.fov * 2, aim.fov * 2)
        fovRing.Visible = aim.enabled and aim.showFOV
    end
    local chRoot = Instance.new("Frame")
    chRoot.Name = "Crosshair"
    chRoot.AnchorPoint = Vector2.new(0.5, 0.5)
    chRoot.Position = UDim2.fromScale(0.5, 0.5)
    chRoot.Size = UDim2.fromOffset(0, 0)
    chRoot.BackgroundTransparency = 1
    chRoot.Visible = false
    chRoot.Parent = aimGui
    local chParts = {}
    local function chPiece(name, anchor)
        local f = Instance.new("Frame")
        f.Name = name
        f.AnchorPoint = anchor
        f.Position = UDim2.fromOffset(0, 0)
        f.BorderSizePixel = 0
        f.Parent = chRoot
        local st = Instance.new("UIStroke")
        st.Color = Color3.new(0, 0, 0)
        st.Thickness = 1
        st.Transparency = 0.35
        st.Parent = f
        chParts[name] = { frame = f, stroke = st }
        return f
    end
    chPiece("Top",    Vector2.new(0.5, 1))
    chPiece("Bottom", Vector2.new(0.5, 0))
    chPiece("Left",   Vector2.new(1, 0.5))
    chPiece("Right",  Vector2.new(0, 0.5))
    local dot = chPiece("Dot", Vector2.new(0.5, 0.5))
    Instance.new("UICorner", dot).CornerRadius = UDim.new(0.5, 0)
    local function refreshCrosshair()
        local L, G, T = cross.size, cross.gap, cross.thick
        local showLines = cross.style ~= "Dot"
        local showDot = cross.style ~= "Cross"
        local p = chParts
        p.Top.frame.Size,    p.Top.frame.Position    = UDim2.fromOffset(T, L), UDim2.fromOffset(0, -G)
        p.Bottom.frame.Size, p.Bottom.frame.Position = UDim2.fromOffset(T, L), UDim2.fromOffset(0, G)
        p.Left.frame.Size,   p.Left.frame.Position   = UDim2.fromOffset(L, T), UDim2.fromOffset(-G, 0)
        p.Right.frame.Size,  p.Right.frame.Position  = UDim2.fromOffset(L, T), UDim2.fromOffset(G, 0)
        local dotSize = math.max(2, T + 2)
        p.Dot.frame.Size = UDim2.fromOffset(dotSize, dotSize)
        for name, part in pairs(p) do
            part.frame.BackgroundColor3 = cross.color
            part.frame.Visible = (name == "Dot") and showDot or (name ~= "Dot" and showLines)
            part.stroke.Enabled = cross.outline
        end
        chRoot.Visible = cross.enabled
    end
    refreshCrosshair()
    local beam, attFrom, attTo
    local function destroyLine()
        for _, o in ipairs({ beam, attFrom, attTo }) do
            if o then pcall(function() o:Destroy() end) end
        end
        beam, attFrom, attTo = nil, nil, nil
    end
    local function ensureLine(root)
        if beam and beam.Parent and attFrom and attFrom.Parent == root then return true end
        destroyLine()
        attFrom = Instance.new("Attachment")
        attFrom.Name = "LynxAimFrom"
        attFrom.Parent = root
        attTo = Instance.new("Attachment")
        attTo.Name = "LynxAimTo"
        attTo.Parent = workspace.Terrain
        beam = Instance.new("Beam")
        beam.Name = "LynxAimBeam"
        beam.Attachment0, beam.Attachment1 = attFrom, attTo
        beam.Color = ColorSequence.new(Color3.fromRGB(255, 100, 0))
        beam.Width0, beam.Width1 = 0.08, 0.08
        beam.FaceCamera = true
        beam.LightEmission, beam.LightInfluence = 1, 0
        beam.Segments = 1
        beam.Enabled = false
        beam.Parent = root
        return true
    end
    local function setLine(on, pos)
        if not on then
            if beam and beam.Enabled then beam.Enabled = false end
            return
        end
        local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not root then return end
        ensureLine(root)
        attTo.WorldPosition = pos
        if not beam.Enabled then beam.Enabled = true end
    end
    local candidates = {}
    local lastCandidateScan = 0
    local function wantKillers()
        if aim.target == "Killer" then return true end
        if aim.target == "Survivor" then return false end
        return not (LocalPlayer.Team and LocalPlayer.Team.Name == "Killer")
    end
    local function validTarget(model, isKiller)
        local hum = model:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return false end
        if not isKiller and (model:GetAttribute("Knocked") or model:GetAttribute("IsHooked")) then return false end
        return model:FindFirstChild("HumanoidRootPart") ~= nil
    end
    local function rebuildCandidates()
        table.clear(candidates)
        local killers = wantKillers()
        for _, pl in ipairs(Players:GetPlayers()) do
            local c = pl.Character
            if pl ~= LocalPlayer and c and pl.Team then
                local isKiller = pl.Team.Name == "Killer"
                local isSurv = string.find(string.lower(pl.Team.Name), "survivor", 1, true) ~= nil
                if ((killers and isKiller) or (not killers and isSurv)) and validTarget(c, isKiller) then
                    candidates[#candidates + 1] = c
                end
            end
        end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and not Players:GetPlayerFromCharacter(m) then
                local isKiller = m:GetAttribute("MorphedKiller") ~= nil
                local isSurv = m:GetAttribute("RoundBot") ~= nil
                if ((killers and isKiller) or (not killers and isSurv)) and validTarget(m, isKiller) then
                    candidates[#candidates + 1] = m
                end
            end
        end
    end
    local function aimPoint(model)
        if aim.part == "Head" then
            local head = model:FindFirstChild("Head")
            if head then return head.Position end
        end
        local root = model:FindFirstChild("HumanoidRootPart")
        return root and root.Position
    end
    local function visible(cam, model, pos)
        if not aim.wallCheck then return true end
        aimRayParams.FilterDescendantsInstances = { LocalPlayer.Character, model }
        local origin = cam.CFrame.Position
        return workspace:Raycast(origin, pos - origin, aimRayParams) == nil
    end
    local currentTarget = nil
    local function pickTarget(cam, center)
        local best, bestPos, bestDist = nil, nil, math.huge
        if currentTarget and currentTarget.Parent and table.find(candidates, currentTarget) then
            local pos = aimPoint(currentTarget)
            if pos then
                local sp, onScreen = cam:WorldToViewportPoint(pos)
                if onScreen and sp.Z > 0 then
                    local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                    if d <= aim.fov * 1.5 and visible(cam, currentTarget, pos) then
                        return currentTarget, pos
                    end
                end
            end
        end
        for _, model in ipairs(candidates) do
            if model.Parent then
                local pos = aimPoint(model)
                if pos then
                    local sp, onScreen = cam:WorldToViewportPoint(pos)
                    if onScreen and sp.Z > 0 then
                        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        if d <= aim.fov and d < bestDist and visible(cam, model, pos) then
                            best, bestPos, bestDist = model, pos, d
                        end
                    end
                end
            end
        end
        return best, bestPos
    end
    local function wantsAim()
        if aim.mode == "Always" then return true end
        if aim.mode == "Hold RMB" then return aim.rmbHeld end
        return aim.locked
    end
    local function aimStep(dt)
        local cam = workspace.CurrentCamera
        local myChar = LocalPlayer.Character
        if not cam or not myChar or not myChar:FindFirstChild("HumanoidRootPart") then
            setLine(false)
            return
        end
        local now = os.clock()
        if now - lastCandidateScan > 0.25 then
            lastCandidateScan = now
            rebuildCandidates()
        end
        local vp = cam.ViewportSize
        local target, pos = pickTarget(cam, Vector2.new(vp.X * 0.5, vp.Y * 0.5))
        currentTarget = target
        if not target then
            setLine(false)
            return
        end
        setLine(aim.showLine, pos)
        if not wantsAim() then return end
        local camPos = cam.CFrame.Position
        local goal = CFrame.lookAt(camPos, pos)
        if aim.smooth <= 0 then
            cam.CFrame = goal
        else
            local alpha = 1 - math.clamp(aim.smooth, 0, 0.95) ^ (math.max(dt, 1 / 240) * 60)
            cam.CFrame = cam.CFrame:Lerp(goal, alpha)
        end
    end
    local function stopAim()
        pcall(function() RunService:UnbindFromRenderStep(AIM_BIND) end)
        for _, c in ipairs(aimConns) do pcall(function() c:Disconnect() end) end
        table.clear(aimConns)
        aim.rmbHeld = false
        currentTarget = nil
        destroyLine()
        refreshFOV()
    end
    local function startAim()
        stopAim()
        RunService:BindToRenderStep(AIM_BIND, Enum.RenderPriority.Camera.Value + 1, aimStep)
        table.insert(aimConns, UserInputService.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton2 then aim.rmbHeld = true end
        end))
        table.insert(aimConns, UserInputService.InputEnded:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton2 then aim.rmbHeld = false end
        end))
        table.insert(aimConns, LocalPlayer.CharacterAdded:Connect(function()
            destroyLine()
            currentTarget = nil
        end))
        refreshFOV()
    end
    local aimBtnRef = nil
    local aimHotkey, aimHotkeyStr = Enum.KeyCode.X, "X"
    local function setLocked(v)
        aim.locked = v
        if not v then currentTarget = nil end
        if aimBtnRef and aimBtnRef.SetActive then aimBtnRef:SetActive(v) end
    end
    local function toggleLocked()
        if not aim.enabled then return end
        setLocked(not aim.locked)
    end
    local function refreshShortcut()
        local need = aim.enabled and aim.mode == "Shortcut"
        if need and not aimBtnRef then
            aimBtnRef = Library.FeatureHUDManager:AddButton("Aim Lock", toggleLocked, aimHotkeyStr)
            if aimBtnRef and aimBtnRef.SetActive then aimBtnRef:SetActive(aim.locked) end
        elseif not need and aimBtnRef then
            Library.FeatureHUDManager:RemoveButton(aimBtnRef)
            aimBtnRef = nil
        end
        if not need then setLocked(false) end
    end
    UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe or not aim.enabled or aim.mode ~= "Shortcut" then return end
        if inp.KeyCode == aimHotkey then toggleLocked() end
    end)
    local s1 = AimTab:AddSection("Aimbot")
    s1:AddToggle({
        Title    = "Enable Aimbot",
        Default  = false,
        Callback = function(v)
            aim.enabled = v
            if v then startAim() else stopAim() end
            refreshShortcut()
        end,
    })
    s1:AddDropdown({
        Title    = "Aim Activation",
        Default  = aim.mode,
        Options  = { "Hold RMB", "Shortcut", "Always" },
        Callback = function(v)
            if v == "Hold RMB" or v == "Shortcut" or v == "Always" then aim.mode = v end
            refreshShortcut()
        end,
    })
    s1:AddHotkey({
        Title    = "Aim Lock Hotkey",
        Default  = "X",
        Callback = function(k, kStr)
            aimHotkey, aimHotkeyStr = k, kStr
            if aimBtnRef and aimBtnRef.UpdateHotkey then aimBtnRef:UpdateHotkey(kStr) end
        end,
    })
    s1:AddDropdown({
        Title    = "Aim Target",
        Default  = "Auto",
        Options  = { "Auto", "Killer", "Survivor" },
        Callback = function(v)
            aim.target = v
            currentTarget = nil
            lastCandidateScan = 0
        end,
    })
    s1:AddDropdown({
        Title    = "Aim Part",
        Default  = "Torso",
        Options  = { "Torso", "Head" },
        Callback = function(v) aim.part = v end,
    })
    s1:AddToggle({
        Title    = "Wall Check",
        Default  = false,
        Callback = function(v) aim.wallCheck = v end,
    })
    s1:AddInput({
        Title    = "FOV Radius (pixels)",
        Default  = "120",
        Callback = function(v)
            local n = tonumber(v)
            if not n then return end
            aim.fov = math.clamp(math.floor(n), 10, 1000)
            refreshFOV()
        end,
    })
    s1:AddInput({
        Title    = "Aim Smoothness (0 - 0.9)",
        Default  = "0",
        Callback = function(v)
            local n = tonumber(v)
            if n then aim.smooth = math.clamp(n, 0, 0.95) end
        end,
    })
    s1:AddToggle({
        Title    = "Show FOV Circle",
        Default  = false,
        Callback = function(v) aim.showFOV = v refreshFOV() end,
    })
    s1:AddToggle({
        Title    = "Show Aim Line (3D)",
        Default  = false,
        Callback = function(v)
            aim.showLine = v
            if not v then setLine(false) end
        end,
    })
    local s2 = AimTab:AddSection("Crosshair")
    s2:AddToggle({
        Title    = "Enable Crosshair",
        Default  = false,
        Callback = function(v) cross.enabled = v refreshCrosshair() end,
    })
    s2:AddDropdown({
        Title    = "Crosshair Style",
        Default  = "Cross",
        Options  = { "Cross", "Dot", "Cross + Dot" },
        Callback = function(v)
            if v == "Cross" or v == "Dot" or v == "Cross + Dot" then cross.style = v end
            refreshCrosshair()
        end,
    })
    local CH_COLORS = {
        White  = Color3.fromRGB(255, 255, 255),
        Red    = Color3.fromRGB(255, 50, 50),
        Green  = Color3.fromRGB(50, 255, 50),
        Blue   = Color3.fromRGB(50, 130, 255),
        Yellow = Color3.fromRGB(255, 255, 50),
        Purple = Color3.fromRGB(170, 80, 255),
        Cyan   = Color3.fromRGB(50, 255, 255),
        Pink   = Color3.fromRGB(255, 100, 200),
    }
    s2:AddDropdown({
        Title    = "Crosshair Color",
        Default  = "White",
        Options  = { "White", "Red", "Green", "Blue", "Yellow", "Purple", "Cyan", "Pink" },
        Callback = function(v)
            cross.color = CH_COLORS[v] or cross.color
            refreshCrosshair()
        end,
    })
    s2:AddToggle({
        Title    = "Crosshair Outline",
        Default  = true,
        Callback = function(v) cross.outline = v refreshCrosshair() end,
    })
    s2:AddInput({
        Title    = "Crosshair Length (pixels)",
        Default  = "8",
        Callback = function(v)
            local n = tonumber(v)
            if n then cross.size = math.clamp(math.floor(n), 2, 60) refreshCrosshair() end
        end,
    })
    s2:AddInput({
        Title    = "Crosshair Gap (pixels)",
        Default  = "4",
        Callback = function(v)
            local n = tonumber(v)
            if n then cross.gap = math.clamp(math.floor(n), 0, 40) refreshCrosshair() end
        end,
    })
    s2:AddInput({
        Title    = "Crosshair Thickness (pixels)",
        Default  = "2",
        Callback = function(v)
            local n = tonumber(v)
            if n then cross.thick = math.clamp(math.floor(n), 1, 10) refreshCrosshair() end
        end,
    })
end
task.wait()
do
    local LaserBeam     = nil
    local ToFItem  = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Items"):WaitForChild("Twist of Fate")
    local ToFEvent = ToFItem:WaitForChild("Fire")
    local targetSelection = "Killer"
    local zombieSet, zombieRoots, zombieCleanT, zombieConn = {}, {}, 0, nil
    local function tryAddZombie(hum)
        local model = hum.Parent
        if not model or not model:IsA("Model") or Players:GetPlayerFromCharacter(model) then return end
        local r = model:FindFirstChild("HumanoidRootPart")
        if r and not zombieSet[r] then
            zombieSet[r] = true
            table.insert(zombieRoots, r)
        end
    end
    local function getZombieRoots()
        if not zombieConn then
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj.ClassName == "Humanoid" then tryAddZombie(obj) end
            end
            zombieConn = workspace.DescendantAdded:Connect(function(d)
                if d.ClassName == "Humanoid" then task.delay(0.5, tryAddZombie, d) end
            end)
        end
        if tick() - zombieCleanT > 1 then
            zombieCleanT = tick()
            for i = #zombieRoots, 1, -1 do
                local r = zombieRoots[i]
                if not r.Parent or not r:IsDescendantOf(workspace) or Players:GetPlayerFromCharacter(r.Parent) then
                    zombieSet[r] = nil
                    table.remove(zombieRoots, i)
                end
            end
        end
        return zombieRoots
    end
    local function findClosestTargetPart()
        local char = LocalPlayer.Character
        if not char then return nil end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return nil end
        local closestTorso, shortestDist = nil, math.huge
        if targetSelection == "Killer" or targetSelection == "Survivor" then
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= LocalPlayer then
                    local isKiller = (pl.Team and pl.Team.Name == "Killer") or pl:GetAttribute("Team") == "Killer"
                    local isTarget = false
                    if targetSelection == "Killer" and isKiller then
                        isTarget = true
                    elseif targetSelection == "Survivor" and not isKiller then
                        isTarget = true
                    end
                    if isTarget and pl.Character then
                        local torso = pl.Character:FindFirstChild("HumanoidRootPart") or pl.Character:FindFirstChild("UpperTorso") or pl.Character:FindFirstChild("Torso")
                        if torso then
                            local dist = (hrp.Position - torso.Position).Magnitude
                            if dist < shortestDist then
                                shortestDist = dist
                                closestTorso = torso
                            end
                        end
                    end
                end
            end
        end
        if targetSelection == "Zombie" then
            for _, torso in ipairs(getZombieRoots()) do
                if torso.Parent then
                    local dist = (hrp.Position - torso.Position).Magnitude
                    if dist < shortestDist then
                        shortestDist = dist
                        closestTorso = torso
                    end
                end
            end
        end
        return closestTorso
    end
    local velTrackPart = nil
    local velHist = {}
    local trackedVelocity = Vector3.new(0, 0, 0)
    local VEL_WINDOW = 0.12
    local VEL_MAX = 45
    local function updateVelocityTracking()
        local myChar = LocalPlayer.Character
        if not (myChar and myChar:FindFirstChild("Twist of Fate")) then
            if velTrackPart then
                velTrackPart = nil
                table.clear(velHist)
                trackedVelocity = Vector3.zero
            end
            return
        end
        local torso = findClosestTargetPart()
        if torso ~= velTrackPart then
            velTrackPart = torso
            velHist = {}
        end
        if not torso then
            trackedVelocity = Vector3.new(0, 0, 0)
            return
        end
        local now = tick()
        velHist[#velHist + 1] = { t = now, p = torso.Position }
        while #velHist > 2 and now - velHist[1].t > 0.4 do table.remove(velHist, 1) end
        local last, first = velHist[#velHist], velHist[1]
        for i = #velHist, 1, -1 do
            if last.t - velHist[i].t >= VEL_WINDOW then first = velHist[i] break end
        end
        local dt = last.t - first.t
        if dt < 0.03 then
            trackedVelocity = Vector3.new(0, 0, 0)
            return
        end
        local v = (last.p - first.p) / dt
        v = Vector3.new(v.X, 0, v.Z)
        trackedVelocity = (v.Magnitude <= VEL_MAX) and v or Vector3.new(0, 0, 0)
    end
    local MUZZLE_OFFSET = Vector3.new(0.7, 1.373, -2.5)
    local LEAD_BASE = 0.06
    _G.SilentAimPredictScale = _G.SilentAimPredictScale or 1
    local function getTargetDirection()
        local char = LocalPlayer.Character
        if not char then return nil, nil, nil end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return nil, nil, nil end
        local closestTorso = findClosestTargetPart()
        if not closestTorso then return nil, nil, nil end
        local isCarried = char:GetAttribute("IsCarried")
        local targetHum = closestTorso.Parent and closestTorso.Parent:FindFirstChildOfClass("Humanoid")
        local targetPos = closestTorso.Position
        if targetHum and not isCarried then
            local vel = (velTrackPart == closestTorso) and trackedVelocity or Vector3.new(0, 0, 0)
            if vel.Magnitude > 1 then
                local ping = 0.05
                pcall(function() ping = LocalPlayer:GetNetworkPing() end)
                if type(ping) ~= "number" or ping < 0 then ping = 0.05 end
                local lead = math.clamp(ping + LEAD_BASE, 0.05, 0.25) * (_G.SilentAimPredictScale or 1)
                targetPos = targetPos + vel * lead
            end
        end
        local originPos = (hrp.CFrame * CFrame.new(MUZZLE_OFFSET)).Position
        if (targetPos - originPos).Magnitude < 1 then
            originPos = hrp.Position + Vector3.new(0, 1.373, 0)
        end
        local isKnocked = false
        local myTorso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
        if myTorso and math.abs(myTorso.CFrame.UpVector.Y) < 0.5 then
            isKnocked = true
        end
        local exactDirection
        if isCarried then
            originPos = (hrp.CFrame * CFrame.new(MUZZLE_OFFSET)).Position
            targetPos = closestTorso.Position + closestTorso.CFrame.RightVector * 1.5
            exactDirection = (targetPos - originPos).Unit
        elseif isKnocked then
            targetPos = closestTorso.Position - Vector3.new(0, 1.2, 0)
            exactDirection = (targetPos - originPos).Unit
        else
            exactDirection = (targetPos - originPos).Unit
        end
        return exactDirection, originPos, targetPos
    end
    _G.getSilentAimTargetDirection = getTargetDirection
    local function getItemRef()
        local char = LocalPlayer.Character
        if not char then return nil end
        local baseToF = char:FindFirstChild("Twist of Fate", true) or LocalPlayer.Backpack:FindFirstChild("Twist of Fate", true)
        if not baseToF then return nil end
        local gunScript = baseToF:FindFirstChild("gun", true)
        if gunScript and gunScript:IsA("LocalScript") and gunScript.Parent then
            return gunScript.Parent
        end
        local rightArm = baseToF:FindFirstChild("Right Arm")
        if rightArm then
            local gunPart = rightArm:FindFirstChild("gun")
            if gunPart then return gunPart end
            local emperorGun = rightArm:FindFirstChild("EmperorGun")
            if emperorGun then return emperorGun end
        end
        return baseToF
    end
    local function clearLaser()
        if LaserBeam then
            LaserBeam:Destroy()
            LaserBeam = nil
        end
    end
    local s2 = AimTab:AddSection("Silent Aim")
    local isSilentAimEnabled = false
    local silentAimBtnRef = nil
    local function updateSilentAimBtnText(txt)
        if not silentAimBtnRef then return end
        if silentAimBtnRef.isPC then
            silentAimBtnRef:UpdateText(txt)
        else
            local lbl = silentAimBtnRef.container and silentAimBtnRef.container:FindFirstChild("Label")
            if lbl then
                lbl.Text = "<b>" .. tostring(txt) .. "</b>"
            end
        end
    end
    s2:AddDropdown({
        Title = "Target Mode",
        Options = {"Killer", "Survivor", "Zombie"},
        Default = "Killer",
        Callback = function(v)
            targetSelection = v
            updateSilentAimBtnText("Target: " .. v)
        end
    })
    s2:AddInput({
        Title    = "Prediction Strength (%)",
        Default  = "100",
        Callback = function(v)
            local n = tonumber(v)
            if n then _G.SilentAimPredictScale = math.clamp(n, 0, 300) / 100 end
        end,
    })
    local tofAntiConn = nil
    local tofShootFn, tofShootItem, tofShootScanT = nil, nil, 0
    local tofFiredFor = nil
    local tofItemCache, tofItemBase = nil, nil
    local function tofItem()
        local char = LocalPlayer.Character
        local base = char and char:FindFirstChild("Twist of Fate")
        if not base then return nil end
        if tofItemBase == base and tofItemCache and tofItemCache:IsDescendantOf(base) then return tofItemCache end
        tofItemBase, tofItemCache = base, nil
        for _, d in ipairs(base:GetDescendants()) do
            if d.Name == "gun" and d:IsA("LocalScript") then
                tofItemCache = d.Parent
                break
            end
        end
        return tofItemCache
    end
    local function tofShootFor(item)
        if tofShootFn and tofShootItem == item then return tofShootFn end
        if tick() - tofShootScanT < 1 then return nil end
        tofShootScanT = tick()
        for _, f in ipairs(gcFunctionsNamed("shootNow")) do
            local okU, ups = pcall(debug.getupvalues, f)
            if okU then
                for _, v in pairs(ups) do
                    if v == item then
                        tofShootFn, tofShootItem = f, item
                        return f
                    end
                end
            end
        end
        return nil
    end
    s2:AddToggle({
        Title    = "Twist of Fate Anti Jam (Auto Shoot)",
        Default  = false,
        Callback = function(v)
            if tofAntiConn then tofAntiConn:Disconnect() tofAntiConn = nil end
            _G.ToFAntiJam = v or nil
            _G.ToFAimStart = nil
            if not v then return end
            local Tuning
            pcall(function() Tuning = require(ReplicatedStorage.Modules.Items.TwistOfFate.TwistoffateTuning) end)
            local steps = Tuning and Tuning.STEPS
            if type(steps) ~= "table" or #steps == 0 then
                Notify("Twist of Fate", "Data step senjata tidak ditemukan.")
                return
            end
            Notify("Twist of Fate", "Tahan aim tanpa menembak: tembakan keluar otomatis saat dijamin tidak macet.")
            tofAntiConn = RunService.Heartbeat:Connect(function()
                local aimStart = _G.ToFAimStart
                if not aimStart then tofFiredFor = nil return end
                if tofFiredFor == aimStart then return end
                local item = tofItem()
                if not item or item:GetAttribute("tofState") == "cooldown" then return end
                local roll = tonumber(item:GetAttribute("tofRoll"))
                if not roll then return end
                local shots = item:GetAttribute("shots")
                local key = ((shots == nil and 1 or shots) > 0) and "jam" or "empty"
                local safeAt = nil
                for _, st in ipairs(steps) do
                    if roll >= (tonumber(st[key]) or 1) then
                        safeAt = st.at
                        break
                    end
                end
                if not safeAt then return end
                local ping = 0.1
                pcall(function() ping = LocalPlayer:GetNetworkPing() end)
                if tick() - aimStart < safeAt + math.clamp(ping, 0.05, 0.3) + 0.08 then return end
                local shoot = tofShootFor(item)
                if not shoot then return end
                tofFiredFor = aimStart
                task.spawn(pcall, shoot, tick())
            end)
        end,
    })
    local tofChargeConn = nil
    local tofChargeItem = nil
    local tofChargeStepFns, tofChargeScanT = {}, 0
    local tofChargeScanItem = nil
    local function sendAimHold(item, on)
        local remote = ReplicatedStorage.Remotes.Items["Twist of Fate"]:FindFirstChild("AimHold")
        if not remote then return end
        _G.ToFOwnAimHold = true
        pcall(function() remote:FireServer(item, on) end)
        _G.ToFOwnAimHold = false
    end
    s2:AddToggle({
        Title    = "Twist of Fate Pre-Charge (Instant Max Aim)",
        Default  = false,
        Callback = function(v)
            if tofChargeConn then tofChargeConn:Disconnect() tofChargeConn = nil end
            if not v then
                _G.ToFPreCharge = nil
                if tofChargeItem and _G.ToFChargedAt then sendAimHold(tofChargeItem, false) end
                _G.ToFChargedAt, tofChargeItem = nil, nil
                return
            end
            local Tuning
            pcall(function() Tuning = require(ReplicatedStorage.Modules.Items.TwistOfFate.TwistoffateTuning) end)
            _G.ToFPreCharge = true
            local lastStep = 0
            tofChargeConn = RunService.Heartbeat:Connect(function()
                local item = tofItem()
                local team = LocalPlayer.Team
                if not item or not (team and team.Name == "Survivors") then
                    _G.ToFChargedAt, tofChargeItem = nil, nil
                    return
                end
                if item ~= tofChargeItem then _G.ToFChargedAt, tofChargeItem = nil, item end
                if item:GetAttribute("tofState") == "cooldown" then
                    _G.ToFChargedAt = nil
                    return
                end
                if not _G.ToFChargedAt then
                    sendAimHold(item, true)
                    _G.ToFChargedAt = tick()
                end
                if tick() - lastStep < 0.25 or not Tuning then return end
                lastStep = tick()
                local needScan = tofChargeScanItem ~= item or (#tofChargeStepFns == 0 and tick() - tofChargeScanT > 10)
                if needScan then
                    tofChargeScanT = tick()
                    tofChargeScanItem = item
                    tofChargeStepFns = {}
                    for _, f in ipairs(gcFunctionsNamed("stepTimes")) do
                        local okA, a = pcall(debug.getupvalue, f, 1)
                        local okB, b = pcall(debug.getupvalue, f, 2)
                        if okA and okB and a == Tuning and type(b) == "number" then
                            tofChargeStepFns[#tofChargeStepFns + 1] = f
                        end
                    end
                end
                for _, f in ipairs(tofChargeStepFns) do
                    local ok, cur = pcall(debug.getupvalue, f, 2)
                    if ok and type(cur) == "number" and cur > _G.ToFChargedAt then
                        pcall(debug.setupvalue, f, 2, _G.ToFChargedAt)
                    end
                end
            end)
            Notify("Twist of Fate", "Pre-Charge aktif: aim server diisi di belakang layar, tembakan langsung di step tertinggi setelah 3 detik siap.")
        end,
    })
    local function cycleTargetMode()
        if targetSelection == "Killer" then
            targetSelection = "Survivor"
        elseif targetSelection == "Survivor" then
            targetSelection = "Zombie"
        else
            targetSelection = "Killer"
        end
        Notify("Silent Aim Target", "Target changed to: " .. targetSelection)
        updateSilentAimBtnText("Target: " .. targetSelection)
    end
    s2:AddToggle({
        Title = "Enable Target Cycle Shortcut",
        Default = false,
        Callback = function(val)
            if val then
                if not silentAimBtnRef then
                    silentAimBtnRef = Library.FeatureHUDManager:AddButton("Target: " .. targetSelection, function()
                        cycleTargetMode()
                    end, "K/J/L")
                    if _G.SilentAimHUDLoop then _G.SilentAimHUDLoop:Disconnect() end
                    local lastHudCheck = 0
                    _G.SilentAimHUDLoop = game:GetService("RunService").Heartbeat:Connect(function()
                        local now = tick()
                        if now - lastHudCheck < 1 then return end
                        lastHudCheck = now
                        if silentAimBtnRef and silentAimBtnRef.container then
                            local tName = game.Players.LocalPlayer.Team and string.lower(game.Players.LocalPlayer.Team.Name) or ""
                            local isSurv = (tName == "survivor" or tName == "survivors")
                            silentAimBtnRef.container.Visible = (isSurv and getItemRef() ~= nil)
                        end
                    end)
                end
            else
                if silentAimBtnRef then
                    Library.FeatureHUDManager:RemoveButton(silentAimBtnRef)
                    silentAimBtnRef = nil
                end
                if _G.SilentAimHUDLoop then
                    _G.SilentAimHUDLoop:Disconnect()
                    _G.SilentAimHUDLoop = nil
                end
            end
        end
    })
    local hkKiller   = Enum.KeyCode.K
    local hkSurvivor = Enum.KeyCode.J
    local hkZombie   = Enum.KeyCode.L
    s2:AddHotkey({
        Title = "Hotkey PC (Target Killer)",
        Default = "K",
        Callback = function(k, kStr)
            hkKiller = k
        end
    })
    s2:AddHotkey({
        Title = "Hotkey PC (Target Survivor)",
        Default = "J",
        Callback = function(k, kStr)
            hkSurvivor = k
        end
    })
    s2:AddHotkey({
        Title = "Hotkey PC (Target Zombie)",
        Default = "L",
        Callback = function(k, kStr)
            hkZombie = k
        end
    })
    if _G.AimTargetHotkeysConn then _G.AimTargetHotkeysConn:Disconnect() end
    _G.AimTargetHotkeysConn = game:GetService("UserInputService").InputBegan:Connect(function(input, gpe)
        if gpe or not isSilentAimEnabled then return end
        if input.KeyCode == hkKiller then
            targetSelection = "Killer"
            Notify("Silent Aim Target", "Target changed to: Killer")
            updateSilentAimBtnText("Target: Killer")
        elseif input.KeyCode == hkSurvivor then
            targetSelection = "Survivor"
            Notify("Silent Aim Target", "Target changed to: Survivor")
            updateSilentAimBtnText("Target: Survivor")
        elseif input.KeyCode == hkZombie then
            targetSelection = "Zombie"
            Notify("Silent Aim Target", "Target changed to: Zombie")
            updateSilentAimBtnText("Target: Zombie")
        end
    end)
    s2:AddToggle({
        Title    = "Enable Silent Aim",
        Default  = false,
        Callback = function(v)
            isSilentAimEnabled = v
            _G.isSilentAimEnabled = v
            for _, key in ipairs({
                "SilentAimConn", "SilentAimRMBConn", "SilentAimRMBEndConn",
                "SilentAimFireConn", "SilentAimMobConn", "SilentAimForceFireConn",
                "SilentAimAnimConn", "SilentAimCharAddedConn", "SilentAimVelTrackConn"
            }) do
                if _G[key] then _G[key]:Disconnect(); _G[key] = nil end
            end
            if v then
                if not _G.ToFEffectsWrapped then
                    pcall(function()
                        local fx = require(ReplicatedStorage.Modules.Items.TwistOfFate.TwistoffateEffects)
                        local origOwn = fx.own
                        if type(origOwn) ~= "function" then return end
                        fx.own = function(ownChar, item, dir, ...)
                            if LynxG.isSilentAimEnabled and typeof(LynxG.SilentAimLastDir) == "Vector3"
                                and tick() - (LynxG.SilentAimLastDirT or 0) < 0.3 then
                                dir = LynxG.SilentAimLastDir
                            end
                            return origOwn(ownChar, item, dir, ...)
                        end
                        _G.ToFEffectsWrapped = true
                    end)
                end
                _G.SilentAimVelTrackConn = RunService.Heartbeat:Connect(updateVelocityTracking)
                local function bindAnimHook(char)
                    task.spawn(function()
                        local hum = char:WaitForChild("Humanoid", 3)
                        if not hum then return end
                        local animator = hum:WaitForChild("Animator", 3)
                        if not animator then return end
                        if _G.SilentAimAnimConn then _G.SilentAimAnimConn:Disconnect() end
                        _G.SilentAimAnimConn = animator.AnimationPlayed:Connect(function(track)
                            local id = tostring(track.Animation and track.Animation.AnimationId or "")
                            if id:find("116394362601423") or id:find("92576248245388")
                                or id:find("72862325728065") or id:find("75333108913266")
                                or id:find("124735239320776") or id:find("111824163160605")
                                or id:find("75029269564639") then
                                local c = game.Players.LocalPlayer.Character
                                if c and (c:GetAttribute("Knocked") or c:GetAttribute("IsKnocked") or c:GetAttribute("IsCarried") or c:GetAttribute("IsHooked") or c:GetAttribute("Hooked")) then
                                    track.Priority = Enum.AnimationPriority.Core
                                    track:AdjustWeight(0, 0)
                                    track:AdjustSpeed(0)
                                    track:Stop(0)
                                end
                            end
                        end)
                    end)
                end
                if LocalPlayer.Character then
                    bindAnimHook(LocalPlayer.Character)
                end
                _G.SilentAimCharAddedConn = LocalPlayer.CharacterAdded:Connect(bindAnimHook)
            end
        end,
    })
    s2:AddToggle({
        Title    = "Enable Laser Effect",
        Default  = false,
        Callback = function(v)
            if typeof(_G.SilentAimLaserConn) == "RBXScriptConnection" then
                _G.SilentAimLaserConn:Disconnect()
            end
            _G.SilentAimLaserConn = nil
            pcall(function() game:GetService("RunService"):UnbindFromRenderStep("SilentAimHeadTrack") end)
            if _G.SilentAimLaserRMBConn then
                _G.SilentAimLaserRMBConn:Disconnect()
                _G.SilentAimLaserRMBConn = nil
            end
            if _G.SilentAimLaserRMBEndConn then
                _G.SilentAimLaserRMBEndConn:Disconnect()
                _G.SilentAimLaserRMBEndConn = nil
            end
            clearLaser()
            if not v then return end
            local isAiming = false
            local function readAiming()
                local c = LocalPlayer.Character
                isAiming = c ~= nil and c:GetAttribute("Aiming") == true
                _G.SilentAimIsAiming = isAiming
                if not isAiming and LaserBeam then LaserBeam.Transparency = 1 end
            end
            local function bindAimingAttr(c)
                if _G.SilentAimLaserRMBConn then _G.SilentAimLaserRMBConn:Disconnect() end
                _G.SilentAimLaserRMBConn = c:GetAttributeChangedSignal("Aiming"):Connect(readAiming)
                readAiming()
            end
            if LocalPlayer.Character then bindAimingAttr(LocalPlayer.Character) end
            _G.SilentAimLaserRMBEndConn = LocalPlayer.CharacterAdded:Connect(function(c)
                clearLaser()
                bindAimingAttr(c)
            end)
            if typeof(_G.SilentAimLaserConn) == "RBXScriptConnection" then
                _G.SilentAimLaserConn:Disconnect()
            end
            pcall(function() RunService:UnbindFromRenderStep("SilentAimHeadTrack") end)
            _G.SilentAimLaserConn = true
            RunService:BindToRenderStep("SilentAimHeadTrack", 2000, function()
                local char = LocalPlayer.Character
                local head = char and char:FindFirstChild("Head")
                local neck = head and (head:FindFirstChild("Neck") or (char:FindFirstChild("Torso") and char.Torso:FindFirstChild("Neck")))
                if not isAiming then
                    if LaserBeam and LaserBeam.Transparency ~= 1 then LaserBeam.Transparency = 1 end
                    if neck and _G.OriginalNeckC0 then
                        neck.C0 = _G.OriginalNeckC0
                        _G.OriginalNeckC0 = nil
                    end
                    return
                end
                local direction, originPos, targetPos = getTargetDirection()
                if not direction or not originPos or not targetPos then
                    if LaserBeam and LaserBeam.Transparency ~= 1 then LaserBeam.Transparency = 1 end
                    if neck and _G.OriginalNeckC0 then
                        neck.C0 = _G.OriginalNeckC0
                        _G.OriginalNeckC0 = nil
                    end
                    return
                end
                if neck and head and neck.Part0 and neck.Part1 then
                    if not _G.OriginalNeckC0 then _G.OriginalNeckC0 = neck.C0 end
                    local goalCF = CFrame.lookAt(head.Position, targetPos, neck.Part0.CFrame.UpVector)
                    local desiredC0 = neck.Part0.CFrame:Inverse() * goalCF * neck.C1
                    neck.C0 = CFrame.new(_G.OriginalNeckC0.Position) * (desiredC0 - desiredC0.Position)
                end
                if not LaserBeam then
                    LaserBeam            = Instance.new("Part")
                    LaserBeam.Name       = "ToFLaser"
                    LaserBeam.Anchored   = true
                    LaserBeam.CanCollide = false
                    LaserBeam.CanTouch   = false
                    LaserBeam.CastShadow = false
                    LaserBeam.Material   = Enum.Material.Neon
                    LaserBeam.Color      = Color3.fromRGB(255, 50, 50)
                    LaserBeam.Parent     = workspace
                end
                local dist             = (targetPos - originPos).Magnitude
                LaserBeam.Size         = Vector3.new(0.05, 0.05, dist)
                LaserBeam.CFrame       = CFrame.new((originPos + targetPos) / 2, targetPos)
                LaserBeam.Transparency = 0
            end)
        end,
    })
end
task.wait()
do
    local spearRange = math.huge
    local SpearLaser = nil
    local SpearThrow = game:GetService("ReplicatedStorage").Remotes.Killers.Veil.Spearthrow
    local SpearVfx    = game:GetService("ReplicatedStorage").Remotes.Killers.Veil.vfx
    local function getSpearOrigin()
        local char = LocalPlayer.Character
        if not char then return nil end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return nil end
        return hrp.Position + hrp.CFrame.LookVector * 3 + Vector3.new(0, 1.5, 0)
    end
    local function isSpearMode()
        local char = LocalPlayer.Character
        if not char then return false end
        return char:GetAttribute("spearmode") == true
    end
    local function solveTrajectory(originPos, targetPos, speed, gravityAccel)
        local gravity = gravityAccel or 98.1
        local dx = targetPos.X - originPos.X
        local dy = targetPos.Y - originPos.Y
        local dz = targetPos.Z - originPos.Z
        local horizontalDist = math.sqrt(dx * dx + dz * dz)
        if horizontalDist < 0.01 then
            return Vector3.new(0, 1, 0), 0
        end
        local a = -0.5 * gravity * horizontalDist * horizontalDist / (speed * speed)
        local b = horizontalDist
        local c = a - dy
        local discriminant = b * b - 4 * a * c
        if discriminant < 0 then
            discriminant = 0
        end
        local tanAngle = (-b + math.sqrt(discriminant)) / (2 * a)
        local angle    = math.atan(tanAngle)
        local cosA = math.cos(angle)
        local sinA = math.sin(angle)
        local dirH = Vector3.new(dx, 0, dz).Unit
        local dir  = Vector3.new(dirH.X * cosA, sinA, dirH.Z * cosA)
        local travelTime = horizontalDist / (speed * cosA)
        return dir, travelTime
    end
    local SpearCollection = game:GetService("CollectionService")
    local function spearTargetAlive(m)
        local hum = m:FindFirstChildOfClass("Humanoid")
        local tr  = m:FindFirstChild("HumanoidRootPart")
        if not tr or not hum or hum.Health <= 0 then return nil end
        if m:GetAttribute("IsCarried") or m:GetAttribute("IsDead") or m:GetAttribute("Knocked")
            or m:GetAttribute("IsHooked") then
            return nil
        end
        return tr
    end
    local function spearTargets()
        local list = {}
        local myChar = LocalPlayer.Character
        local tagged = {}
        for _, tag in ipairs({ "Survivor", "SurvivorBot" }) do
            for _, m in ipairs(SpearCollection:GetTagged(tag)) do
                if not tagged[m] and m ~= myChar and m:IsA("Model") and m:IsDescendantOf(workspace)
                    and not SpearCollection:HasTag(m, "Killer") then
                    tagged[m] = true
                    local tr = spearTargetAlive(m)
                    if tr then table.insert(list, tr) end
                end
            end
        end
        if next(tagged) then return list end
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer and pl.Team and pl.Team.Name == "Survivors" and pl.Character then
                local tr = spearTargetAlive(pl.Character)
                if tr then table.insert(list, tr) end
            end
        end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and m ~= myChar and not Players:GetPlayerFromCharacter(m)
                and not m:GetAttribute("MorphedKiller") and not SpearCollection:HasTag(m, "Killer")
                and m:FindFirstChildOfClass("Humanoid") then
                local tr = spearTargetAlive(m)
                if tr then table.insert(list, tr) end
            end
        end
        return list
    end
    local function findClosestSurvivorTorso()
        local char = LocalPlayer.Character
        if not char or char:GetAttribute("Spears") == nil then return nil end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then return nil end
        local closest, closestDist = nil, math.huge
        for _, tr in ipairs(spearTargets()) do
            local dist = (tr.Position - root.Position).Magnitude
            if dist <= spearRange and dist < closestDist then
                closestDist = dist
                closest     = tr
            end
        end
        return closest
    end
    local SPEAR_VEL_WINDOW, SPEAR_VEL_MAX = 0.15, 45
    local spearVelHist = {}
    local spearSeen = {}
    local lastSpearTrack = 0
    local function updateSpearVelocityTracking()
        local char = LocalPlayer.Character
        if not char or char:GetAttribute("Spears") == nil then
            if next(spearVelHist) then table.clear(spearVelHist) end
            return
        end
        local now = os.clock()
        if now - lastSpearTrack < 1 / 30 then return end
        lastSpearTrack = now
        local seen = spearSeen
        table.clear(seen)
        for _, tr in ipairs(spearTargets()) do
            seen[tr] = true
            local h = spearVelHist[tr]
            if not h then
                h = {}
                spearVelHist[tr] = h
            end
            table.insert(h, { t = now, p = tr.Position })
            while #h > 2 and now - h[2].t >= SPEAR_VEL_WINDOW do
                table.remove(h, 1)
            end
        end
        for tr in pairs(spearVelHist) do
            if not seen[tr] then spearVelHist[tr] = nil end
        end
    end
    local function spearTargetVelocity(tr)
        local h = spearVelHist[tr]
        if not h or #h < 2 then return Vector3.zero end
        local a, b = h[1], h[#h]
        local dt = b.t - a.t
        if dt < 0.05 then return Vector3.zero end
        local v = (b.p - a.p) / dt
        v = Vector3.new(v.X, 0, v.Z)
        if v.Magnitude > SPEAR_VEL_MAX then return Vector3.zero end
        return v
    end
    local function spearTargetViewDelay(tr)
        local m = tr.Parent
        local at = m and m:GetAttribute("VeilRenderedAt")
        if type(at) ~= "number" or at ~= at then return nil end
        return math.clamp(workspace:GetServerTimeNow() - at, 0, 1)
    end
    local SPEAR_SPEED, SPEAR_GRAVITY, SPEAR_SPAWN = 180, 98.1, 3
    pcall(function()
        local sm = require(ReplicatedStorage.Modules.Killers.Veil.SpearMath)
        SPEAR_SPEED   = tonumber(sm.Speed) or SPEAR_SPEED
        SPEAR_GRAVITY = (typeof(sm.Gravity) == "Vector3" and -sm.Gravity.Y) or SPEAR_GRAVITY
        SPEAR_SPAWN   = tonumber(sm.SpawnOffset) or SPEAR_SPAWN
    end)
    LynxG.SpearSpeedMax = SPEAR_SPEED
    _G.SpearPredictScale = _G.SpearPredictScale or 1
    local function solveSpearFor(tr, offsetY, speed, camPos)
        local vel = spearTargetVelocity(tr) * (_G.SpearPredictScale or 1)
        local viewDelay = spearTargetViewDelay(tr)
        local extra = 0
        if not viewDelay then
            local ping = 0.08
            pcall(function() ping = LocalPlayer:GetNetworkPing() end)
            if type(ping) ~= "number" or ping < 0 then ping = 0.08 end
            extra = math.clamp(ping, 0, 0.3) * 0.5 + (_G.SpearNoCompLead or 0.1)
        end
        local base = tr.Position + Vector3.new(0, offsetY, 0)
        local aimTarget = base + vel * extra
        local dir = (aimTarget - camPos).Unit
        local travelTime = 0
        for _ = 1, 8 do
            dir, travelTime = solveTrajectory(camPos + dir * SPEAR_SPAWN, aimTarget, speed, SPEAR_GRAVITY)
            aimTarget = base + vel * (travelTime + extra)
        end
        return dir, travelTime, aimTarget, viewDelay
    end
    local spearWorld = nil
    pcall(function() spearWorld = require(ReplicatedStorage.Modules.Killers.Veil.SpearWorld) end)
    local function spearPathClear(camPos, dir, speed, travelTime, char)
        if not (spearWorld and type(spearWorld.cast) == "function") then return true end
        local spawnPos = camPos + dir * SPEAR_SPAWN
        local v0 = dir * speed
        local g = Vector3.new(0, -SPEAR_GRAVITY, 0)
        local tEnd = math.max(0, travelTime - 1 / speed)
        local ok, blocked = pcall(function()
            if spearWorld.cast(camPos, spawnPos, char) then return true end
            local prev = spawnPos
            local steps = math.clamp(math.ceil(tEnd * 30), 1, 130)
            for i = 1, steps do
                local t = tEnd * i / steps
                local p = spawnPos + v0 * t + g * (0.5 * t * t)
                if spearWorld.cast(prev, p, char) then return true end
                prev = p
            end
            return false
        end)
        return not ok or not blocked
    end
    local SPEAR_AIM_OFFSETS = { 0, 1.3, -1.8 }
    local spearLaserCache, spearLaserCacheT = nil, 0
    local function getClosestSurvivor(overrideSpeed, overrideOrigin)
        local char = LocalPlayer.Character
        if not char or char:GetAttribute("Spears") == nil then return nil end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then return nil end
        local isLaser = overrideOrigin == nil and overrideSpeed == nil
        if isLaser and spearLaserCache and os.clock() - spearLaserCacheT < 0.1 then
            return table.unpack(spearLaserCache)
        end
        local speed = math.clamp(overrideSpeed or SPEAR_SPEED, 1, SPEAR_SPEED)
        local camPos = overrideOrigin or workspace.CurrentCamera.CFrame.Position
        local cands = {}
        for _, tr in ipairs(spearTargets()) do
            local dist = (tr.Position - root.Position).Magnitude
            if dist <= spearRange then table.insert(cands, { tr = tr, dist = dist }) end
        end
        if #cands == 0 then return nil end
        table.sort(cands, function(a, b) return a.dist < b.dist end)
        local tr, finalDir, aimTarget, viewDelay
        for i = 1, math.min(#cands, 5) do
            for _, off in ipairs(SPEAR_AIM_OFFSETS) do
                local d, tt, aimT, vd = solveSpearFor(cands[i].tr, off, speed, camPos)
                if d == d and spearPathClear(camPos, d, speed, tt, char) then
                    tr, finalDir, aimTarget, viewDelay = cands[i].tr, d, aimT, vd
                    break
                end
            end
            if tr then break end
        end
        if not tr then
            tr = cands[1].tr
            local _tt
            finalDir, _tt, aimTarget, viewDelay = solveSpearFor(tr, 0, speed, camPos)
        end
        local originPos = camPos + finalDir * SPEAR_SPAWN
        local rawTargetPos = aimTarget - Vector3.new(0, 2.5, 0)
        local laserOriginPos = root.Position - Vector3.new(0, 2.5, 0)
        if isLaser then
            spearLaserCache = { finalDir, originPos, aimTarget, speed, rawTargetPos, laserOriginPos, tr, viewDelay }
            spearLaserCacheT = os.clock()
        end
        return finalDir, originPos, aimTarget, speed, rawTargetPos, laserOriginPos, tr, viewDelay
    end
    local function clearSpearLaser()
        if SpearLaser then
            SpearLaser:Destroy()
            SpearLaser = nil
        end
    end
    local s2 = AimTab:AddSection("Spear Aimbot (Veil) [BETA]")
    s2:AddToggle({
        Title    = "Enable Spear Laser",
        Default  = false,
        NoSave   = true,
        Callback = function(v)
            if _G.SpearLaserConn then
                _G.SpearLaserConn:Disconnect()
                _G.SpearLaserConn = nil
            end
            clearSpearLaser()
            if not v then return end
            _G.SpearLaserConn = RunService.RenderStepped:Connect(function()
                local c = LocalPlayer.Character
                if not (c and c:GetAttribute("Spears") ~= nil) then
                    if SpearLaser and SpearLaser.Transparency ~= 1 then SpearLaser.Transparency = 1 end
                    return
                end
                local direction, originPos, aimPos, speed, rawTargetPos, laserOriginPos = getClosestSurvivor()
                if not direction or not originPos or not aimPos then
                    if SpearLaser and SpearLaser.Transparency ~= 1 then SpearLaser.Transparency = 1 end
                    return
                end
                if not SpearLaser then
                    SpearLaser            = Instance.new("Part")
                    SpearLaser.Name       = "SpearLaser"
                    SpearLaser.Anchored   = true
                    SpearLaser.CanCollide = false
                    SpearLaser.CanTouch   = false
                    SpearLaser.CastShadow = false
                    SpearLaser.Material   = Enum.Material.Neon
                    SpearLaser.Color      = _G.SpearLaserColor or Color3.fromRGB(50, 150, 255)
                    SpearLaser.Parent     = workspace
                end
                local dist              = (rawTargetPos - laserOriginPos).Magnitude
                SpearLaser.Size         = Vector3.new(0.05, 0.05, dist)
                SpearLaser.CFrame       = CFrame.lookAt(laserOriginPos, rawTargetPos) * CFrame.new(0, 0, -dist / 2)
                SpearLaser.Color        = _G.SpearLaserColor or Color3.fromRGB(50, 150, 255)
                SpearLaser.Transparency = 0
            end)
        end,
    })
    local laserColorTemplates = {
        ["Default Blue"]         = Color3.fromRGB(50, 150, 255),
        ["Merah (Red)"]          = Color3.fromRGB(255, 0, 0),
        ["Hijau (Green)"]        = Color3.fromRGB(0, 255, 0),
        ["Biru (Blue)"]          = Color3.fromRGB(0, 0, 255),
        ["Kuning (Yellow)"]      = Color3.fromRGB(255, 255, 0),
        ["Ungu (Purple)"]        = Color3.fromRGB(128, 0, 128),
        ["Cyan"]                 = Color3.fromRGB(0, 255, 255),
        ["Putih (White)"]        = Color3.fromRGB(255, 255, 255),
        ["Hitam (Black)"]        = Color3.fromRGB(0, 0, 0),
        ["Pink"]                 = Color3.fromRGB(255, 192, 203),
        ["Orange"]               = Color3.fromRGB(255, 165, 0),
    }
    local laserColorOptions = {}
    for k in pairs(laserColorTemplates) do table.insert(laserColorOptions, k) end
    s2:AddDropdown({
        Title    = "Laser Color",
        Options  = laserColorOptions,
        Default  = "Default Blue",
        Callback = function(v)
            if laserColorTemplates[v] then
                _G.SpearLaserColor = laserColorTemplates[v]
            end
        end
    })
    s2:AddInput({
        Title    = "Spear Prediction Strength (%)",
        Default  = "100",
        Callback = function(v)
            local n = tonumber(v)
            if n then _G.SpearPredictScale = math.clamp(n, 0, 300) / 100 end
        end,
    })
    s2:AddToggle({
        Title    = "Enable Silent Spear",
        Default  = false,
        Callback = function(v)
            _G.SpearSilentAimEnabled = v
            _G.getSpearSilentAimTargetDirection = getClosestSurvivor
            if _G.SpearVelTrackConn then
                _G.SpearVelTrackConn:Disconnect()
                _G.SpearVelTrackConn = nil
            end
            if v and not _G.SpearPredictWrapped then
                pcall(function()
                    local pvc = require(ReplicatedStorage.Modules.World.ProjectileVisualsClient)
                    local origPredict = pvc.predict
                    if type(origPredict) ~= "function" then return end
                    pvc.predict = function(src, seq, origin, dir, ...)
                        if LynxG.SpearSilentAimEnabled and typeof(LynxG.SpearLastDir) == "Vector3"
                            and tick() - (LynxG.SpearLastDirT or 0) < 0.3 then
                            dir = LynxG.SpearLastDir
                        end
                        return origPredict(src, seq, origin, dir, ...)
                    end
                    _G.SpearPredictWrapped = true
                end)
            end
            if v then
                _G.SpearVelTrackConn = RunService.Heartbeat:Connect(updateSpearVelocityTracking)
            end
            pcall(function() RunService:UnbindFromRenderStep("LynxSpearAim") end)
        end,
    })
    LocalPlayer.CharacterAdded:Connect(function()
        clearSpearLaser()
    end)
end
task.wait()
do
    local ChainProjectile, ChainVisuals
    local function loadChainModules()
        if ChainProjectile and ChainVisuals then return true end
        local ok = pcall(function()
            local folder = ReplicatedStorage.Modules.Killers.Butcher
            ChainProjectile = require(folder.ChainProjectile)
            ChainVisuals = require(folder.Visuals)
        end)
        return ok and ChainProjectile ~= nil and ChainVisuals ~= nil
    end
    local chainVel = {}
    local chainSeen = {}
    local lastChainSample = 0
    local function sampleChainVelocities()
        local now = tick()
        if now - lastChainSample < 1 / 30 then return end
        lastChainSample = now
        local char = LocalPlayer.Character
        if not (char and char:GetAttribute("MorphedKiller") == "Butcher") then
            if next(chainVel) then table.clear(chainVel) end
            return
        end
        if not loadChainModules() then return end
        local seen = chainSeen
        table.clear(seen)
        for _, model in ipairs(ChainProjectile.gatherTargets(char)) do
            local hrp = model:FindFirstChild("HumanoidRootPart")
            if hrp then
                seen[model] = true
                local rec = chainVel[model]
                if rec and now > rec.t then
                    local raw = (hrp.Position - rec.pos) / (now - rec.t)
                    rec.vel = rec.vel:Lerp(Vector3.new(raw.X, 0, raw.Z), 0.5)
                    rec.pos, rec.t = hrp.Position, now
                elseif not rec then
                    chainVel[model] = { pos = hrp.Position, t = now, vel = Vector3.zero }
                end
            end
        end
        for model in pairs(chainVel) do
            if not seen[model] then chainVel[model] = nil end
        end
    end
    local function getChainAimDir()
        if not loadChainModules() then return nil end
        local char = LocalPlayer.Character
        local origin = char and ChainProjectile.throwOrigin(char)
        local cam = workspace.CurrentCamera
        if not (origin and cam) then return nil end
        local targets = ChainProjectile.gatherTargets(char)
        if #targets == 0 then return nil end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = true
        local exclude = { char }
        for _, m in ipairs(targets) do exclude[#exclude + 1] = m end
        params.FilterDescendantsInstances = exclude
        local look = cam.CFrame.LookVector
        local bestDir, bestDot = nil, -math.huge
        for _, model in ipairs(targets) do
            local hrp = model:FindFirstChild("HumanoidRootPart")
            if hrp then
                local vel = chainVel[model] and chainVel[model].vel or Vector3.zero
                local aimPos = hrp.Position
                for _ = 1, 3 do
                    local t = (aimPos - origin).Magnitude / ChainProjectile.SPEED
                    aimPos = hrp.Position + vel * t
                end
                local offset = aimPos - origin
                local dist = offset.Magnitude
                if dist > 0.5 and dist <= ChainProjectile.MAX_RANGE then
                    local dir = offset / dist
                    local blocked = workspace:Raycast(origin, offset, params)
                    if not blocked and ChainProjectile.aimAllowed(char, dir) then
                        local dot = dir:Dot(look)
                        if dot > bestDot then bestDot, bestDir = dot, dir end
                    end
                end
            end
        end
        return bestDir
    end
    local silentChain = false
    local velConn = nil
    local function wrapPredictThrow()
        if _G.SilentChainPredictWrapped or not loadChainModules() then return end
        local orig = ChainVisuals.predictThrow
        if type(orig) ~= "function" then return end
        ChainVisuals.predictThrow = function(dir, ...)
            if LynxG.SilentChainGetDir then
                local ok, aimed = pcall(LynxG.SilentChainGetDir)
                if ok and typeof(aimed) == "Vector3" then
                    LynxG.SilentChainLastDir, LynxG.SilentChainLastDirT = aimed, tick()
                    dir = aimed
                end
            end
            return orig(dir, ...)
        end
        _G.SilentChainPredictWrapped = true
    end
    _G.SilentChainFire = function(remote, dir)
        if not silentChain or typeof(dir) ~= "Vector3" then return nil end
        if tostring(remote) ~= "ChainThrow" then return nil end
        local d = _G.SilentChainLastDir
        if typeof(d) ~= "Vector3" or tick() - (_G.SilentChainLastDirT or 0) > 0.3 then return nil end
        _G.SilentChainLastDir = nil
        return d
    end
    local s = AimTab:AddSection("Silent Hook (Butcher)")
    s:AddToggle({
        Title    = "Enable Silent Hook",
        Default  = false,
        Callback = function(v)
            silentChain = v
            _G.SilentChainGetDir = v and getChainAimDir or nil
            if velConn then velConn:Disconnect() velConn = nil end
            table.clear(chainVel)
            if v then
                wrapPredictThrow()
                velConn = RunService.Heartbeat:Connect(sampleChainVelocities)
            end
        end,
    })
end
task.wait()
do
    local flaskSection = AimTab:AddSection("Silent Flask (The Cure)")
    local FLASK_SPEED, FLASK_GRAVITY, FLASK_UPBIAS, FLASK_TRAVEL = 95, 196.2, 0.35, 70
    pcall(function()
        local ft = require(ReplicatedStorage.Modules.Killers.Cure.FlaskTrajectory)
        FLASK_SPEED   = tonumber(ft.ThrowSpeed) or FLASK_SPEED
        FLASK_GRAVITY = (typeof(ft.Gravity) == "Vector3" and -ft.Gravity.Y) or FLASK_GRAVITY
        FLASK_UPBIAS  = tonumber(ft.UpBias) or FLASK_UPBIAS
        FLASK_TRAVEL  = tonumber(ft.TravelSpeed) or FLASK_TRAVEL
    end)
    _G.FlaskPredictScale = _G.FlaskPredictScale or 1
    local flaskVelSample = { root = nil, pos = Vector3.zero, t = 0, vel = Vector3.zero }
    local function flaskLaunchDir(origin, target, highArc)
        local delta = target - origin
        local flat = Vector3.new(delta.X, 0, delta.Z)
        local d = flat.Magnitude
        if d < 0.01 then return Vector3.new(0, delta.Y >= 0 and 1 or -1, 0) end
        local v2 = FLASK_SPEED * FLASK_SPEED
        local disc = v2 * v2 - FLASK_GRAVITY * (FLASK_GRAVITY * d * d + 2 * delta.Y * v2)
        local root = disc >= 0 and math.sqrt(disc) or 0
        local theta = disc < 0 and math.pi / 4
            or math.atan((v2 + (highArc and root or -root)) / (FLASK_GRAVITY * d))
        return flat.Unit * math.cos(theta) + Vector3.new(0, math.sin(theta), 0)
    end
    local function flaskSendDir(launchDir)
        local up = launchDir.Y
        local b = FLASK_UPBIAS
        local k = (2 * b * up + math.sqrt(4 * b * b * up * up - 4 * (b * b - 1))) / 2
        return (launchDir * k - Vector3.new(0, b, 0)).Unit
    end
    local function flaskTraceEnd(origin, sendDir)
        local ok, endPos = pcall(function()
            local ft = require(ReplicatedStorage.Modules.Killers.Cure.FlaskTrajectory)
            local char = LocalPlayer.Character
            local path = ft.trace(origin, sendDir, function(from, delta)
                return ft.cast(workspace, from, delta, { char })
            end)
            return path and path.EndPosition
        end)
        return ok and endPos or nil
    end
    local function flaskArriveTime(origin, launchDir, target)
        local flat = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z).Magnitude
        local hSpeed = math.max(FLASK_SPEED * Vector3.new(launchDir.X, 0, launchDir.Z).Magnitude, 1)
        local tEnd = flat / hSpeed
        local len, prev = 0, origin
        for i = 1, 12 do
            local t = tEnd * i / 12
            local p = origin + launchDir * FLASK_SPEED * t + Vector3.new(0, -0.5 * FLASK_GRAVITY * t * t, 0)
            len = len + (p - prev).Magnitude
            prev = p
        end
        return len / FLASK_TRAVEL
    end
    local function getFlaskClosestSurvivor(overrideOrigin, checkPath)
        local Players = game:GetService("Players")
        local LocalPlayer = Players.LocalPlayer
        local char = LocalPlayer.Character
        if not char then return nil, nil, nil end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then return nil, nil, nil end
        local maxDist = 60
        local closest, closestDist = nil, maxDist
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl == LocalPlayer then continue end
            if not pl.Team or pl.Team.Name ~= "Survivors" then continue end
            if not pl.Character then continue end
            local hum = pl.Character:FindFirstChildOfClass("Humanoid")
            local tr  = pl.Character:FindFirstChild("HumanoidRootPart")
            if not tr or not hum or hum.Health <= 0 then continue end
            local isDowned = pl.Character:GetAttribute("IsCarried")
                or pl.Character:GetAttribute("IsDead")
                or pl.Character:GetAttribute("Knocked")
                or pl.Character:GetAttribute("IsHooked")
            if isDowned then continue end
            local dist = (tr.Position - root.Position).Magnitude
            if dist < closestDist then
                closestDist = dist
                closest     = pl
            end
        end
        if not closest or not closest.Character then return nil, nil, nil end
        local tr = closest.Character:FindFirstChild("HumanoidRootPart")
        if not tr then return nil, nil, nil end
        local vel = Vector3.zero
        local s = flaskVelSample
        local now = tick()
        if s.root == tr and now - s.t > 0 then
            if now - s.t >= 0.05 then
                local raw = (tr.Position - s.pos) / (now - s.t)
                s.vel = s.vel:Lerp(Vector3.new(raw.X, 0, raw.Z), 0.5)
                s.pos, s.t = tr.Position, now
            end
            vel = s.vel
        else
            flaskVelSample = { root = tr, pos = tr.Position, t = now, vel = Vector3.zero }
        end
        vel = vel * (_G.FlaskPredictScale or 1)
        local originPos = overrideOrigin or workspace.CurrentCamera.CFrame.Position
        local aimPos = tr.Position
        local finalDir, launchDir, arrive = nil, nil, 0
        for _ = 1, 6 do
            launchDir = flaskLaunchDir(originPos, aimPos)
            arrive = flaskArriveTime(originPos, launchDir, aimPos)
            aimPos = tr.Position + vel * arrive
        end
        finalDir = flaskSendDir(flaskLaunchDir(originPos, aimPos))
        if finalDir.X ~= finalDir.X then return nil, nil, nil end
        if checkPath then
            local function miss(p) return math.min((p - aimPos).Magnitude, (p - tr.Position).Magnitude) end
            local lowEnd = flaskTraceEnd(originPos, finalDir)
            if lowEnd and miss(lowEnd) > 4 then
                local highDir = flaskSendDir(flaskLaunchDir(originPos, aimPos, true))
                local highEnd = highDir.X == highDir.X and flaskTraceEnd(originPos, highDir)
                if highEnd and miss(highEnd) < miss(lowEnd) then
                    finalDir = highDir
                end
            end
        end
        local laserOriginPos = root.Position
        local rawTargetPos = aimPos
        return finalDir, originPos, aimPos, rawTargetPos, laserOriginPos
    end
    _G.getFlaskSilentAimTargetDirection = getFlaskClosestSurvivor
    flaskSection:AddInput({
        Title    = "Flask Prediction Strength (%)",
        Default  = "100",
        Callback = function(v)
            local n = tonumber(v)
            if n then _G.FlaskPredictScale = math.clamp(n, 0, 300) / 100 end
        end,
    })
    flaskSection:AddToggle({
        Title    = "Enable Silent Flask",
        Default  = false,
        NoSave   = true,
        Callback = function(v)
            _G.FlaskSilentAimEnabled = v
            if v then
                _G.getFlaskSilentAimTargetDirection = getFlaskClosestSurvivor
            end
            if _G.FlaskVelTrackConn then _G.FlaskVelTrackConn:Disconnect(); _G.FlaskVelTrackConn = nil end
            if v then
                local lastTrack = 0
                _G.FlaskVelTrackConn = RunService.Heartbeat:Connect(function()
                    if tick() - lastTrack < 0.05 then return end
                    lastTrack = tick()
                    local c = LocalPlayer.Character
                    if c and c:GetAttribute("MorphedKiller") == "Cure" then
                        pcall(getFlaskClosestSurvivor)
                    end
                end)
            end
            if v and not _G.FlaskPredictWrapped then
                pcall(function()
                    local fv = require(ReplicatedStorage.Modules.Killers.Cure.Visuals)
                    local origPredict = fv.predict
                    if type(origPredict) ~= "function" then return end
                    fv.predict = function(seq, origin, dir, ...)
                        if LynxG.FlaskSilentAimEnabled and LynxG.getFlaskSilentAimTargetDirection then
                            local ok, newDir = pcall(LynxG.getFlaskSilentAimTargetDirection, origin, true)
                            if ok and typeof(newDir) == "Vector3" then
                                dir = newDir
                                LynxG.FlaskLastDir, LynxG.FlaskLastDirT = newDir, tick()
                            end
                        end
                        return origPredict(seq, origin, dir, ...)
                    end
                    _G.FlaskPredictWrapped = true
                end)
            end
        end,
    })
    local function clearFlaskLaser()
        if _G.FlaskLaser then
            _G.FlaskLaser:Destroy()
            _G.FlaskLaser = nil
        end
    end
    flaskSection:AddToggle({
        Title = "Enable Flask Laser",
        Default = false,
        NoSave = true,
        Callback = function(v)
            if _G.FlaskLaserConn then
                _G.FlaskLaserConn:Disconnect()
                _G.FlaskLaserConn = nil
            end
            clearFlaskLaser()
            if not v then return end
            _G.FlaskLaserConn = game:GetService("RunService").RenderStepped:Connect(function()
                local c = LocalPlayer.Character
                if not (c and c:GetAttribute("MorphedKiller") == "Cure") then
                    if _G.FlaskLaser and _G.FlaskLaser.Transparency ~= 1 then _G.FlaskLaser.Transparency = 1 end
                    return
                end
                local finalDir, originPos, aimPos, rawTargetPos, laserOriginPos = getFlaskClosestSurvivor()
                if not finalDir or not rawTargetPos or not laserOriginPos then
                    if _G.FlaskLaser and _G.FlaskLaser.Transparency ~= 1 then _G.FlaskLaser.Transparency = 1 end
                    return
                end
                if not _G.FlaskLaser then
                    _G.FlaskLaser            = Instance.new("Part")
                    _G.FlaskLaser.Name       = "FlaskLaser"
                    _G.FlaskLaser.Anchored   = true
                    _G.FlaskLaser.CanCollide = false
                    _G.FlaskLaser.CanTouch   = false
                    _G.FlaskLaser.CastShadow = false
                    _G.FlaskLaser.Material   = Enum.Material.Neon
                    _G.FlaskLaser.Color      = Color3.fromRGB(150, 0, 255)
                    _G.FlaskLaser.Parent     = workspace
                end
                local dist              = (rawTargetPos - laserOriginPos).Magnitude
                _G.FlaskLaser.Size         = Vector3.new(0.05, 0.05, dist)
                _G.FlaskLaser.CFrame       = CFrame.lookAt(laserOriginPos, rawTargetPos) * CFrame.new(0, 0, -dist / 2)
                _G.FlaskLaser.Transparency = 0
            end)
        end
    })
    game:GetService("Players").LocalPlayer.CharacterAdded:Connect(function()
        clearFlaskLaser()
    end)
end
task.wait()
do
    local flashAimEnabled  = false
    local flashAimConn     = nil
    local flashAimSection  = AimTab:AddSection("Auto Aim Flashlight")
    local flashRingEnabled = false
    local flashRingRange   = 35
    local flashRingConn    = nil
    local flashRingColor   = Color3.fromRGB(255, 255, 50)
    local visualFlashRing = Instance.new("Part")
    visualFlashRing.Name        = "LynxFlashlightRing"
    visualFlashRing.Anchored    = true
    visualFlashRing.CanCollide  = false
    visualFlashRing.CanQuery    = false
    visualFlashRing.CastShadow  = false
    visualFlashRing.Transparency = 1
    visualFlashRing.Size        = Vector3.new(flashRingRange * 2, 0.1, flashRingRange * 2)
    visualFlashRing.Parent      = workspace
    local fRingGui = Instance.new("SurfaceGui")
    fRingGui.Name = "FRingGui"
    fRingGui.Face = Enum.NormalId.Top
    fRingGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    fRingGui.PixelsPerStud = 20
    fRingGui.Parent = visualFlashRing
    local fRingFrame = Instance.new("Frame")
    fRingFrame.Size = UDim2.fromScale(1, 1)
    fRingFrame.BackgroundTransparency = 1
    fRingFrame.Parent = fRingGui
    local fRingCorner = Instance.new("UICorner")
    fRingCorner.CornerRadius = UDim.new(0.5, 0)
    fRingCorner.Parent = fRingFrame
    local fRingStroke = Instance.new("UIStroke")
    fRingStroke.Color = flashRingColor
    fRingStroke.Thickness = 6
    fRingStroke.Transparency = 1
    fRingStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    fRingStroke.Parent = fRingFrame
    local function updateFlashRing()
        if not flashRingConn then
            flashRingConn = RunService.RenderStepped:Connect(function()
                if not flashRingEnabled then
                    fRingStroke.Transparency = 1
                    return
                end
                local equipped = LocalPlayer:GetAttribute("EquippedItem")
                if equipped ~= "Flashlight" then
                    fRingStroke.Transparency = 1
                    return
                end
                local char = LocalPlayer.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if root then
                    for _, part in ipairs(game:GetService("CollectionService"):GetTagged("FocusBeam")) do
                        if part:IsDescendantOf(char) then
                            local spot = part:FindFirstChildOfClass("SpotLight")
                            if spot then flashRingRange = spot:GetAttribute("FocusRange") or spot.Range end
                            break
                        end
                    end
                    visualFlashRing.Size = Vector3.new(flashRingRange * 2, 0.1, flashRingRange * 2)
                    visualFlashRing.CFrame = CFrame.new(root.Position - Vector3.new(0, 3, 0))
                    fRingStroke.Transparency = 0.15
                else
                    fRingStroke.Transparency = 1
                end
            end)
        end
    end
    local CollectionService = game:GetService("CollectionService")
    local BUSY_FLAGS = { "isVaulting", "isSliding", "isDroppingPallet", "isRepairing", "isHealing", "isUnhooking", "isExiting" }
    local function getFlashLight(char)
        for _, part in ipairs(CollectionService:GetTagged("FocusBeam")) do
            if part:IsDescendantOf(char) then return part end
        end
        return nil
    end
    local function isFlashlightOn(char, hrp, hum)
        if LocalPlayer:GetAttribute("EquippedItem") ~= "Flashlight" then return false end
        if hum.AutoRotate or not CollectionService:HasTag(hrp, "doing action") then return false end
        local ci = char:FindFirstChild("CheckInterractable")
        if ci then
            for _, flag in ipairs(BUSY_FLAGS) do
                if ci:GetAttribute(flag) then return false end
            end
        end
        return true
    end
    local function getKillerHead(fromPos, maxRange)
        local best, bestDist = nil, maxRange
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer and pl.Team and pl.Character then
                local tname = string.lower(pl.Team.Name)
                if string.find(tname, "killer") or string.find(tname, "murderer") then
                    local head = pl.Character:FindFirstChild("Head") or pl.Character:FindFirstChild("HumanoidRootPart")
                    if head then
                        local d = (head.Position - fromPos).Magnitude
                        if d < bestDist then best, bestDist = head, d end
                    end
                end
            end
        end
        return best
    end
    local flashAimBound = false
    local aimBias = Vector3.zero
    local lastAimLook = nil
    local function startFlashAim()
        if flashAimBound then return end
        flashAimBound = true
        RunService:BindToRenderStep("FlashAutoAim", Enum.RenderPriority.Camera.Value + 1, function()
            if not flashAimEnabled then return end
            local char = LocalPlayer.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local light = hrp and hum and isFlashlightOn(char, hrp, hum) and getFlashLight(char)
            if not light then
                lastAimLook = nil
                return
            end
            local spot = light:FindFirstChildOfClass("SpotLight")
            local range = (spot and (spot:GetAttribute("FocusRange") or spot.Range) or 64) + 6
            local head = getKillerHead(light.Position, range)
            local cam = workspace.CurrentCamera
            if not (head and cam) then
                lastAimLook = nil
                return
            end
            local dir = head.Position - light.Position
            if dir.Magnitude < 1 then return end
            if lastAimLook then
                aimBias = aimBias:Lerp(lastAimLook - light.CFrame.LookVector, 0.1)
                if aimBias.Magnitude > 0.15 then aimBias = aimBias.Unit * 0.15 end
            end
            local look = (dir.Unit + aimBias).Unit
            lastAimLook = look
            local camPos = cam.CFrame.Position
            cam.CFrame = CFrame.lookAt(camPos, camPos + look)
        end)
    end
    local function stopFlashAim()
        if flashAimBound then
            RunService:UnbindFromRenderStep("FlashAutoAim")
            flashAimBound = false
        end
    end
    flashAimSection:AddToggle({
        Title    = "Auto Aim Senter ke Killer",
        Default  = false,
        Callback = function(v)
            flashAimEnabled = v
            if v then
                startFlashAim()
                Library:MakeNotify({
                    Title       = "Flash Auto Aim ON",
                    Description = "Klik kanan / tombol senter = auto aim ke killer!",
                    Delay       = 3,
                })
            else
                stopFlashAim()
                Library:MakeNotify({
                    Title       = "Flash Auto Aim OFF",
                    Description = "Auto aim senter dimatikan.",
                    Delay       = 2,
                })
            end
        end,
    })
    flashAimSection:AddToggle({
        Title    = "Tampilkan Jarak Senter (Ring)",
        Default  = false,
        Callback = function(v)
            flashRingEnabled = v
            if v then
                updateFlashRing()
            else
                if flashRingConn then
                    flashRingConn:Disconnect()
                    flashRingConn = nil
                end
                fRingStroke.Transparency = 1
            end
        end,
    })
end
task.wait()
local AnimationTab = Win:AddTab({ Name = "Animation", Icon = "next" })
do
    local animSec = AnimationTab:AddSection("Custom Animations Tools")
    local p = game:GetService("Players")
    local rs = game:GetService("RunService")
    local lp = p.LocalPlayer
    local jerkActive = false
    local jerkConns = {}
    local jerkEnabled = false
    local charAddedConn1 = nil
    local function createJerkTool()
        local t = Instance.new("Tool")
        t.Name = "Jerk Off"
        t.RequiresHandle = false
        t.Parent = lp.Backpack
        return t
    end
    local jerkTracks = {}
    local function playJerkAnim(id, t1, t2, id2)
        local char = lp.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        local a = Instance.new("Animation")
        a.AnimationId = "rbxassetid://" .. id
        local tr = hum:LoadAnimation(a)
        jerkTracks[#jerkTracks + 1] = tr
        jerkConns[id2] = rs.RenderStepped:Connect(function()
            if jerkActive then
                if tr.TimePosition >= t2 or tr.IsPlaying == false then
                    tr:Play()
                    tr.TimePosition = t1
                end
            else
                tr:Stop()
            end
        end)
        tr:Play()
        tr.TimePosition = t1
    end
    local function startJerk()
        jerkActive = true
        playJerkAnim("72042024", 0.5, 0.9, 1)
        playJerkAnim("168268306", 1, 1.001, 2)
    end
    local function stopJerk()
        jerkActive = false
        for i, v in pairs(jerkConns) do
            v:Disconnect()
        end
        jerkConns = {}
        for _, tr in ipairs(jerkTracks) do
            pcall(function() tr:Stop() tr:Destroy() end)
        end
        table.clear(jerkTracks)
    end
    animSec:AddToggle({
        Title    = "Enable Jerk Off Tool",
        Default  = false,
        Callback = function(val)
            jerkEnabled = val
            if val then
                local old = lp.Backpack:FindFirstChild("Jerk Off")
                if old then old:Destroy() end
                local st = createJerkTool()
                st.Equipped:Connect(startJerk)
                st.Unequipped:Connect(stopJerk)
                if charAddedConn1 then charAddedConn1:Disconnect() end
                charAddedConn1 = lp.CharacterAdded:Connect(function()
                    task.wait(1)
                    if not jerkEnabled then return end
                    local old2 = lp.Backpack:FindFirstChild("Jerk Off")
                    if old2 then old2:Destroy() end
                    local nt = createJerkTool()
                    nt.Equipped:Connect(startJerk)
                    nt.Unequipped:Connect(stopJerk)
                end)
            else
                stopJerk()
                if charAddedConn1 then
                    charAddedConn1:Disconnect()
                    charAddedConn1 = nil
                end
                local old = lp.Backpack:FindFirstChild("Jerk Off")
                if old then old:Destroy() end
                local char = lp.Character
                if char then
                    local tool = char:FindFirstChild("Jerk Off")
                    if tool then tool:Destroy() end
                end
            end
        end
    })
    local repairAnimId = "83160743983246"
    local currentRepairTrack = nil
    local repairEnabled = false
    local charAddedConn2 = nil
    local function createRepairTool()
        local t = Instance.new("Tool")
        t.Name = "Repair Anim"
        t.RequiresHandle = false
        t.Parent = lp.Backpack
        return t
    end
    local function stopRepairAnim()
        if currentRepairTrack then
            local tr = currentRepairTrack
            currentRepairTrack = nil
            tr:Stop(0.4)
            task.delay(0.5, function() pcall(function() tr:Destroy() end) end)
        end
    end
    local function startRepairAnim()
        local char = lp.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        local animator = hum:FindFirstChildOfClass("Animator")
        if not animator then
            animator = Instance.new("Animator", hum)
        end
        stopRepairAnim()
        local anim = Instance.new("Animation")
        anim.AnimationId = "rbxassetid://" .. repairAnimId
        currentRepairTrack = animator:LoadAnimation(anim)
        currentRepairTrack.Looped = true
        currentRepairTrack:Play(0.4)
    end
    animSec:AddToggle({
        Title    = "Enable Repair Anim Tool",
        Default  = false,
        Callback = function(val)
            repairEnabled = val
            if val then
                local old = lp.Backpack:FindFirstChild("Repair Anim")
                if old then old:Destroy() end
                local st = createRepairTool()
                st.Equipped:Connect(startRepairAnim)
                st.Unequipped:Connect(stopRepairAnim)
                if charAddedConn2 then charAddedConn2:Disconnect() end
                charAddedConn2 = lp.CharacterAdded:Connect(function()
                    task.wait(1)
                    if not repairEnabled then return end
                    local old2 = lp.Backpack:FindFirstChild("Repair Anim")
                    if old2 then old2:Destroy() end
                    local nt = createRepairTool()
                    nt.Equipped:Connect(startRepairAnim)
                    nt.Unequipped:Connect(stopRepairAnim)
                end)
            else
                stopRepairAnim()
                if charAddedConn2 then
                    charAddedConn2:Disconnect()
                    charAddedConn2 = nil
                end
                local old = lp.Backpack:FindFirstChild("Repair Anim")
                if old then old:Destroy() end
                local char = lp.Character
                if char then
                    local tool = char:FindFirstChild("Repair Anim")
                    if tool then tool:Destroy() end
                end
            end
        end
    })
    local freeEmoteSec = AnimationTab:AddSection("Free Emotes (Bypass Shop)")
    local emotesFolder = game:GetService("ReplicatedStorage"):WaitForChild("Emotes", 5)
    local emoteList = {}
    local emoteDict = {}
    if emotesFolder then
        for _, child in ipairs(emotesFolder:GetChildren()) do
            if child:IsA("Folder") then
                local animId = child:GetAttribute("animationid")
                if animId then
                    table.insert(emoteList, child.Name)
                    emoteDict[child.Name] = animId
                end
            end
        end
    end
    table.sort(emoteList)
    local selectedEmote = ""
    if #emoteList > 0 then selectedEmote = emoteList[1] end
    freeEmoteSec:AddDropdown({
        Title = "Select Emote",
        Options = emoteList,
        Default = selectedEmote,
        Callback = function(val)
            selectedEmote = val
        end
    })
    local currentFreeEmoteTrack = nil
    local currentFreeEmoteSound = nil
    local function stopFreeEmote()
        if currentFreeEmoteTrack then
            currentFreeEmoteTrack:Stop(0.3)
            currentFreeEmoteTrack = nil
        end
        local EmoteHandler = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        if EmoteHandler then
            EmoteHandler = EmoteHandler:FindFirstChild("EmoteHandler")
            if EmoteHandler then
                EmoteHandler:FireServer("StopEmote")
            end
        end
    end
    freeEmoteSec:AddButton({
        Title = "Play Emote",
        Callback = function()
            if selectedEmote == "" then return end
            stopFreeEmote()
            local EmoteHandler = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
            if EmoteHandler then
                EmoteHandler = EmoteHandler:FindFirstChild("EmoteHandler")
                if EmoteHandler then
                    EmoteHandler:FireServer(selectedEmote)
                    EmoteHandler:FireServer("Play", selectedEmote)
                    EmoteHandler:FireServer("PlayEmote", selectedEmote)
                end
            end
            local char = lp.Character
            if not char then return end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum then return end
            local animator = hum:FindFirstChildOfClass("Animator")
            if not animator then
                animator = Instance.new("Animator", hum)
            end
            local animId = emoteDict[selectedEmote]
            if animId then
                local anim = Instance.new("Animation")
                anim.AnimationId = animId
                currentFreeEmoteTrack = animator:LoadAnimation(anim)
                currentFreeEmoteTrack:Play(0.3)
            end
        end
    })
    freeEmoteSec:AddButton({
        Title = "Stop Emote",
        Callback = function()
            stopFreeEmote()
        end
    })
end
task.wait()
do
    local AvatarSection = AnimationTab:AddSection("Avatar Changer")
    local _avatar = {
        enabled      = false,
        mode         = "Template Avatar",
        templateId   = nil,
        templateName = "",
        inputId      = nil,
        inputName    = "",
        applyConn    = nil,
        currentDesc  = nil,
    }
    local _originalDesc = nil
    local AVATAR_LIST = {
        { Id = 7077243300,  Label = "TV_TIKMAN" },
        { Id = 6010134024,  Label = "Ninjaso02YT" },
        { Id = 1105009763,  Label = "s1mple" },
        { Id = 3232392707,  Label = "G0DG0MER" },
        { Id = 8673396266,  Label = "spiderman" },
        { Id = 9939245108,  Label = "ApiqqStoreeX8" },
        { Id = 8849874931,  Label = "SnoopDogs" },
        { Id = 495215054,   Label = "SnoopDog" },
        { Id = 3658593465,  Label = "CFIDxMuell" },
        { Id = 8723543936,  Label = "Izyy" },
        { Id = 9068204572,  Label = "Cero" },
        { Id = 1922874709,  Label = "StanniBunny" },
        { Id = 3853262070,  Label = "S4INTRL" },
        { Id = 1718757907,  Label = "1_PFT" },
        { Id = 8343523,     Label = "Neko_Overlord" },
        { Id = 925872199,   Label = "gamer" },
        { Id = 9758684471,  Label = "Azure" },
        { Id = 776077949,   Label = "DuckXander" },
        { Id = 293229095,   Label = "SinisterUGC" },
        { Id = 3622565596,  Label = "Bluff_006" },
        { Id = 77696047,    Label = "caIIdrops" },
        { Id = 32958887,    Label = "Juno" },
        { Id = 63578527,    Label = "MistyPhantom" },
        { Id = 293215507,   Label = "LoneWalker_L" },
        { Id = 178596165,   Label = "LilDisquit" },
        { Id = 7712365803,  Label = "TATA" },
        { Id = 9331384193,  Label = "Ficha_NR" },
        { Id = 8898545773,  Label = "Gracee" },
        { Id = 8997690084,  Label = "3quinox" },
        { Id = 9273180503,  Label = "Your_Miffy" },
        { Id = 425367613,   Label = "QueenChroma" },
        { Id = 147302717,   Label = "Hoshiko" },
        { Id = 8476353635,  Label = "kify168" },
        { Id = 40397833,    Label = "WILDES" },
        { Id = 75974130,    Label = "TALON" },
        { Id = 510075070,   Label = "Solace A.K.A Soleh" },
        { Id = 7909420830,  Label = "ZAER" },
        { Id = 111233359,   Label = "EA_GAMES" },
        { Id = 56602747,    Label = "Stealthy" },
        { Id = 47058434,    Label = "RZXTL" },
    }
    local BODY_PARTS = {
        "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg",
        "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm",
        "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand",
        "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
        "LeftFoot", "RightFoot",
    }
    local function _getAvatarOptions()
        local list = {}
        for _, v in ipairs(AVATAR_LIST) do
            table.insert(list, v.Label)
        end
        return list
    end
    local function _getIdByLabel(label)
        for _, v in ipairs(AVATAR_LIST) do
            if v.Label == label then return v.Id end
        end
        return nil
    end
    local function _copyDummyToChar(dummyChar, char, desc)
        for _, obj in ipairs(char:GetChildren()) do
            if obj:IsA("Accessory") or obj:IsA("Hat")
            or obj:IsA("Shirt")     or obj:IsA("Pants")
            or obj:IsA("ShirtGraphic") or obj:IsA("CharacterMesh") then
                obj:Destroy()
            end
        end
        for _, obj in ipairs(dummyChar:GetChildren()) do
            if obj:IsA("Accessory") or obj:IsA("Hat") then
                pcall(function()
                    local clone  = obj:Clone()
                    clone.Parent = char
                    local handle = clone:FindFirstChild("Handle")
                    if not handle then return end
                    local oldWeld = handle:FindFirstChild("AccessoryWeld")
                    if oldWeld then oldWeld:Destroy() end
                    local attName = nil
                    for _, child in ipairs(handle:GetChildren()) do
                        if child:IsA("Attachment") then attName = child.Name; break end
                    end
                    local targetPart, targetAtt = nil, nil
                    for _, part in ipairs(char:GetDescendants()) do
                        if part:IsA("Attachment") and part.Name == attName and part.Parent ~= handle then
                            targetPart = part.Parent
                            targetAtt  = part
                            break
                        end
                    end
                    if targetPart and targetPart:IsA("BasePart") then
                        local weld      = Instance.new("Weld")
                        weld.Name       = "AccessoryWeld"
                        weld.Part0      = targetPart
                        weld.Part1      = handle
                        weld.C0         = targetAtt.CFrame
                        local handleAtt = handle:FindFirstChild(attName)
                        weld.C1         = handleAtt and handleAtt.CFrame or CFrame.new()
                        weld.Parent     = handle
                    else
                        local root = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
                        if root then
                            local weld  = Instance.new("Weld")
                            weld.Name   = "AccessoryWeld"
                            weld.Part0  = root
                            weld.Part1  = handle
                            weld.Parent = handle
                        end
                    end
                end)
            elseif obj:IsA("Shirt") or obj:IsA("Pants")
            or obj:IsA("ShirtGraphic") or obj:IsA("CharacterMesh") then
                pcall(function()
                    local clone = obj:Clone()
                    clone.Parent = char
                end)
            end
        end
        if not char:FindFirstChildOfClass("Shirt") and desc and desc.Shirt and desc.Shirt ~= 0 then
            pcall(function()
                local shirt = Instance.new("Shirt")
                shirt.ShirtTemplate = "rbxassetid://" .. tostring(desc.Shirt)
                shirt.Parent = char
            end)
        end
        if not char:FindFirstChildOfClass("Pants") and desc and desc.Pants and desc.Pants ~= 0 then
            pcall(function()
                local pants = Instance.new("Pants")
                pants.PantsTemplate = "rbxassetid://" .. tostring(desc.Pants)
                pants.Parent = char
            end)
        end
        if desc and desc.GraphicTShirt and desc.GraphicTShirt ~= 0 then
            if not char:FindFirstChildOfClass("ShirtGraphic") then
                pcall(function()
                    local tshirt = Instance.new("ShirtGraphic")
                    tshirt.Graphic = "rbxassetid://" .. tostring(desc.GraphicTShirt)
                    tshirt.Parent  = char
                end)
            end
        end
        local dummyBC = dummyChar:FindFirstChildOfClass("BodyColors")
        local myBC    = char:FindFirstChildOfClass("BodyColors")
        if dummyBC and myBC then
            myBC.HeadColor3     = dummyBC.HeadColor3
            myBC.TorsoColor3    = dummyBC.TorsoColor3
            myBC.LeftArmColor3  = dummyBC.LeftArmColor3
            myBC.RightArmColor3 = dummyBC.RightArmColor3
            myBC.LeftLegColor3  = dummyBC.LeftLegColor3
            myBC.RightLegColor3 = dummyBC.RightLegColor3
        end
        local dummyHead = dummyChar:FindFirstChild("Head")
        local myHead    = char:FindFirstChild("Head")
        if dummyHead and myHead then
            local dummyMesh = dummyHead:FindFirstChild("Mesh") or dummyHead:FindFirstChildOfClass("SpecialMesh")
            local myMesh    = myHead:FindFirstChild("Mesh")    or myHead:FindFirstChildOfClass("SpecialMesh")
            if dummyMesh then
                if not myMesh then
                    myMesh        = Instance.new("SpecialMesh")
                    myMesh.Name   = "Mesh"
                    myMesh.Parent = myHead
                end
                pcall(function()
                    local mId = dummyMesh.MeshId or ""
                    local tId = dummyMesh.TextureId or ""
                    if mId:find("id=") then mId = "rbxassetid://" .. mId:match("id=(%d+)") end
                    if tId:find("id=") then tId = "rbxassetid://" .. tId:match("id=(%d+)") end
                    myMesh.MeshId    = mId
                    myMesh.TextureId = tId
                    myMesh.Scale     = dummyMesh.Scale
                    myMesh.Offset    = dummyMesh.Offset
                    myMesh.MeshType  = dummyMesh.MeshType
                end)
            end
            local dummyFace = dummyHead:FindFirstChild("face") or dummyHead:FindFirstChildOfClass("Decal")
            local myFace = myHead:FindFirstChild("face") or myHead:FindFirstChildOfClass("Decal")
            if dummyFace then
                if not myFace then
                    myFace = dummyFace:Clone()
                    myFace.Parent = myHead
                else
                    local tex = dummyFace.Texture or ""
                    if tex:find("id=") then tex = "rbxassetid://" .. tex:match("id=(%d+)") end
                    pcall(function() myFace.Texture = tex end)
                end
            elseif myFace then
                myFace:Destroy()
            end
            pcall(function()
                myHead.Color = dummyHead.Color
                myHead.Transparency = dummyHead.Transparency
            end)
        end
        for _, partName in ipairs(BODY_PARTS) do
            local dummyPart = dummyChar:FindFirstChild(partName)
            local myPart    = char:FindFirstChild(partName)
            if dummyPart and myPart then
                pcall(function() myPart.Color = dummyPart.Color end)
                local dummySA = dummyPart:FindFirstChildOfClass("SurfaceAppearance")
                local mySA    = myPart:FindFirstChildOfClass("SurfaceAppearance")
                if dummySA then
                    if not mySA then
                        mySA        = Instance.new("SurfaceAppearance")
                        mySA.Parent = myPart
                    end
                    pcall(function()
                        mySA.ColorMap     = dummySA.ColorMap
                        mySA.NormalMap    = dummySA.NormalMap
                        mySA.RoughnessMap = dummySA.RoughnessMap
                        mySA.MetalnessMap = dummySA.MetalnessMap
                    end)
                elseif mySA then
                    mySA:Destroy()
                end
            end
        end
    end
    local function _spawnDummyAndCopy(desc, char)
        local dummyChar = nil
        local ok = pcall(function()
            dummyChar = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
        end)
        if not ok or not dummyChar then return false end
        pcall(function()
            dummyChar.Parent = workspace
            if dummyChar.PrimaryPart then
                dummyChar:SetPrimaryPartCFrame(CFrame.new(0, 50000, 0))
            end
        end)
        task.wait(3)
        local success = pcall(function()
            _copyDummyToChar(dummyChar, char, desc)
            local myHumanoid = char:FindFirstChildOfClass("Humanoid")
            if myHumanoid then
                pcall(function()
                    myHumanoid.BodyDepthScale.Value  = desc.DepthScale
                    myHumanoid.BodyHeightScale.Value = desc.HeightScale
                    myHumanoid.BodyWidthScale.Value  = desc.WidthScale
                    myHumanoid.HeadScale.Value       = desc.HeadScale
                end)
            end
        end)
        pcall(function() dummyChar:Destroy() end)
        return success
    end
    local function _applyAvatarDirect(userId)
        local char    = LocalPlayer.Character
        if not char then return false end
        local ok, desc = pcall(function()
            return Players:GetHumanoidDescriptionFromUserId(userId)
        end)
        if not ok or not desc then return false end
        local success = _spawnDummyAndCopy(desc, char)
        if success then _avatar.currentDesc = desc end
        return success
    end
    local function _removeAvatar()
        local char    = LocalPlayer.Character
        if not char then return end
        local descToUse = _originalDesc
        if not descToUse then
            local ok, freshDesc = pcall(function()
                return Players:GetHumanoidDescriptionFromUserId(LocalPlayer.UserId)
            end)
            if not ok or not freshDesc then return end
            descToUse = freshDesc
        end
        _spawnDummyAndCopy(descToUse, char)
        _avatar.currentDesc = nil
    end
    local function notify(desc, color)
        Library:MakeNotify({
            Title       = "Avatar Changer",
            Description = desc,
            Color       = color or Color3.fromRGB(100, 200, 255),
            Delay       = 2,
        })
    end
    local function getCurrentTarget()
        return _avatar.mode == "Template Avatar" and _avatar.templateId or _avatar.inputId,
               _avatar.mode == "Template Avatar" and _avatar.templateName or _avatar.inputName
    end
    local function triggerApply(idToUse, nameToUse)
        if not idToUse then return notify("Pilih avatar/username dulu!", Color3.fromRGB(255, 100, 100)) end
        task.spawn(function()
            if not _originalDesc then
                local ok, desc = pcall(function() return Players:GetHumanoidDescriptionFromUserId(LocalPlayer.UserId) end)
                if ok and desc then _originalDesc = desc end
            end
            local ok = _applyAvatarDirect(idToUse)
            if ok then notify("Berhasil apply: " .. nameToUse) else notify("Gagal apply avatar!", Color3.fromRGB(255, 100, 100)) end
        end)
    end
    AvatarSection:AddDropdown({ Title = "Select Mode", Options = {"Template Avatar", "Input Username"}, Default = "Template Avatar", Callback = function(mode) _avatar.mode = mode end })
    AvatarSection:AddDropdown({
        Title = "Select Avatar", Options = _getAvatarOptions(),
        Callback = function(selected)
            _avatar.templateId, _avatar.templateName = _getIdByLabel(selected), selected
            if _avatar.enabled and _avatar.mode == "Template Avatar" then triggerApply(_avatar.templateId, selected) end
        end
    })
    AvatarSection:AddInput({
        Title = "Input Username", Default = "",
        Callback = function(text)
            if not text or text == "" then return end
            task.spawn(function()
                local ok, userId = pcall(function() return Players:GetUserIdFromNameAsync(text) end)
                if ok and userId then
                    _avatar.inputId, _avatar.inputName = userId, text
                    if _avatar.enabled and _avatar.mode == "Input Username" then triggerApply(userId, text) else notify("Avatar " .. text .. " dipilih! (Aktifkan toggle)") end
                else notify("Username tidak ditemukan!", Color3.fromRGB(255, 100, 100)) end
            end)
        end
    })
    AvatarSection:AddToggle({
        Title = "Enable Avatar Changer", Default = false, NoSave = true,
        Callback = function(on)
            _avatar.enabled = on
            if _avatar.applyConn then _avatar.applyConn:Disconnect(); _avatar.applyConn = nil end
            if not on then
                task.spawn(function() _removeAvatar(); notify("Avatar dikembalikan ke asli.") end)
                return
            end
            local id, name = getCurrentTarget()
            if id then triggerApply(id, name) else notify("Pilih avatar/username terlebih dahulu!", Color3.fromRGB(255,100,100)) end
            _avatar.applyConn = LocalPlayer.CharacterAdded:Connect(function(newChar)
                local curId = getCurrentTarget()
                if not _avatar.enabled or not curId then return end
                task.wait(2)
                local ok, desc = pcall(function() return Players:GetHumanoidDescriptionFromUserId(curId) end)
                if ok and desc then _spawnDummyAndCopy(desc, newChar) end
            end)
        end
    })
    AvatarSection:AddButton({ Title = "Apply Now", Callback = function() local id, name = getCurrentTarget(); triggerApply(id, name) end })
    AvatarSection:AddButton({
        Title = "Reset to Original",
        Callback = function()
            _avatar.enabled = false
            if _avatar.applyConn then _avatar.applyConn:Disconnect(); _avatar.applyConn = nil end
            task.spawn(function() _removeAvatar(); notify("Avatar dikembalikan ke asli.") end)
        end
    })
end
task.wait()
local AutoFarmTab = Win:AddTab({ Name = "Auto Farm", Icon = "payment" })
do
    local CollectionService = game:GetService("CollectionService")
    local PathfindingService = game:GetService("PathfindingService")
    local kaitunEnabled = false
    local kaitunThread = nil
    local statusLabel = "Idle"
    local KILLER_FLEE = 22
    local KILLER_AVOID = 40
    local SurvivorActions
    pcall(function() SurvivorActions = require(ReplicatedStorage.Modules.Survivors.SurvivorActions) end)
    local function setStatus(s)
        if statusLabel ~= s then
            statusLabel = s
            if _G.KaitunDebug then print("[Kaitun] " .. s) end
        end
    end
    local function myChar()
        local c = LocalPlayer.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local hrp = c and c:FindFirstChild("HumanoidRootPart")
        if c and hum and hrp and hum.Health > 0 then return c, hum, hrp end
        return nil
    end
    local function inMatch()
        return LocalPlayer.Team ~= nil and LocalPlayer.Team.Name == "Survivors"
            and workspace:FindFirstChild("Map") ~= nil and ReplicatedStorage:GetAttribute("RoundInProgress") ~= false
    end
    local function isDisabled(c)
        return c:GetAttribute("Knocked") or c:GetAttribute("IsHooked") or c:GetAttribute("IsCarried")
            or c:GetAttribute("Trapped") or c:GetAttribute("IsDead")
    end
    local ctrlCache, ctrlChar, ctrlScanT = nil, nil, 0
    local function getCtrl(force)
        local c = LocalPlayer.Character
        if ctrlCache and ctrlChar == c then return ctrlCache end
        if (not force and tick() - ctrlScanT < 2) or not inMatch() then return nil end
        ctrlScanT = tick()
        local function isMine(x) return rawget(x, "character") == c and rawget(x, "prompts") ~= nil end
        local t = regFind("act", isMine) or gcFindTable({ "character", "state", "prompts", "script" }, isMine)
        if t then ctrlCache, ctrlChar = t, c end
        return t
    end
    local function killerRoots()
        local list = {}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer and pl.Team and pl.Team.Name == "Killer" then
                local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
                if r then list[#list + 1] = r end
            end
        end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and m:GetAttribute("MorphedKiller") and not Players:GetPlayerFromCharacter(m) then
                local r = m:FindFirstChild("HumanoidRootPart")
                if r then list[#list + 1] = r end
            end
        end
        return list
    end
    local function killerDistance(pos)
        local best, bestRoot = math.huge, nil
        for _, r in ipairs(killerRoots()) do
            local d = (r.Position - pos).Magnitude
            if d < best then best, bestRoot = d, r end
        end
        return best, bestRoot
    end
    local lastKillerPos, lastKillerT = nil, 0
    local function nearRecentKiller(pos)
        return lastKillerPos ~= nil and tick() - lastKillerT < 20 and (pos - lastKillerPos).Magnitude < 45
    end
    local function gensRemaining()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        for _, gname in ipairs({ "Survivor", "Survivor-mob", "Survivor-con" }) do
            local gui = pg and pg:FindFirstChild(gname)
            local bl = gui and gui:FindFirstChild("bottom left")
            local gen = bl and bl:FindFirstChild("Gen")
            local holder = gen and gen:FindFirstChild("genholder")
            local count = holder and holder:FindFirstChild("Gencount")
            local n = count and tonumber(count.Text)
            if n then return n end
        end
        return nil
    end
    local animCtrl, animCtrlChar, animScanT = nil, nil, 0
    local function getAnimCtrl()
        local c = LocalPlayer.Character
        if animCtrl and animCtrlChar == c then return animCtrl end
        if tick() - animScanT < 2 or not inMatch() then return nil end
        animScanT = tick()
        local function isMine(x) return rawget(x, "character") == c and rawget(x, "runevent") ~= nil end
        local t = regFind("move", isMine) or gcFindTable({ "character", "isShiftHeld", "runevent" }, isMine)
        if t then animCtrl, animCtrlChar = t, c end
        return t
    end
    local sprinting = false
    local function applySprint(on)
        local ac = getAnimCtrl()
        if not ac then return end
        if on and (ac.isKnocked or (ac.humanoid and ac.humanoid.Health <= 50)) then on = false end
        if ac.isShiftHeld == on then return end
        ac.isShiftHeld = on
        pcall(ac._syncSprint, ac)
        pcall(function() ac.runevent:FireServer(ac.character, on) end)
        pcall(ac._checkConditions, ac)
    end
    local function setSprint(on)
        sprinting = on
        applySprint(on)
    end
    local moveToken = 0
    local unreachable = setmetatable({}, { __mode = "k" })
    local function isReachable(part)
        return not (unreachable[part] and tick() < unreachable[part])
    end
    local function markUnreachable(part, secs)
        if part then unreachable[part] = tick() + (secs or 30) end
    end
    local blockFolder = nil
    local function clearBlocks()
        if blockFolder then blockFolder:Destroy() blockFolder = nil end
    end
    local function addBlock(pos)
        if not (blockFolder and blockFolder.Parent) then
            blockFolder = Instance.new("Folder")
            blockFolder.Name = "LynxKaitunBlocks"
            blockFolder.Parent = workspace
        end
        local blk = Instance.new("Part")
        blk.Name = "Blocked"
        blk.Anchored, blk.CanCollide, blk.CanTouch, blk.CanQuery = true, false, false, false
        blk.Transparency = 1
        blk.Size = Vector3.new(5, 12, 5)
        blk.CFrame = CFrame.new(pos)
        local mod = Instance.new("PathfindingModifier")
        mod.Label = "KaitunBlocked"
        mod.Parent = blk
        blk.Parent = blockFolder
        game:GetService("Debris"):AddItem(blk, 90)
    end
    local preparedMap, prepareConn = nil, nil
    local passGroups = nil
    local function markPassThrough(p)
        if p.CanCollide and passGroups[p.CollisionGroup] and not p:FindFirstChild("KaitunPass") then
            local m = Instance.new("PathfindingModifier")
            m.Name = "KaitunPass"
            m.PassThrough = true
            m.Parent = p
        end
    end
    local function prepareMap()
        local map = workspace:FindFirstChild("Map")
        if not map or preparedMap == map then return end
        preparedMap = map
        if prepareConn then prepareConn:Disconnect() prepareConn = nil end
        if not passGroups then
            passGroups = {}
            local PS = game:GetService("PhysicsService")
            pcall(function()
                for _, g in ipairs(PS:GetRegisteredCollisionGroups()) do
                    if not PS:CollisionGroupsAreCollidable("Player", g.name) then passGroups[g.name] = true end
                end
            end)
        end
        for _, d in ipairs(map:GetDescendants()) do
            if d:IsA("BasePart") then markPassThrough(d) end
        end
        prepareConn = map.DescendantAdded:Connect(function(d)
            if d:IsA("BasePart") then markPassThrough(d) end
        end)
    end
    local clearParams = RaycastParams.new()
    clearParams.FilterType = Enum.RaycastFilterType.Exclude
    clearParams.RespectCanCollide = false
    clearParams.CollisionGroup = "Player"
    local CLEAR_BOX = Vector3.new(2.2, 3, 2.2)
    local clearFilterT = 0
    local function refreshClearFilter()
        if tick() - clearFilterT < 1 then return end
        clearFilterT = tick()
        local list = { workspace:FindFirstChild("LynxKaitunBlocks") }
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then list[#list + 1] = m end
        end
        clearParams.FilterDescendantsInstances = list
    end
    local function castAhead(from, delta)
        refreshClearFilter()
        return workspace:Blockcast(CFrame.new(from + Vector3.new(0, 0.5, 0)), CLEAR_BOX, delta, clearParams)
    end
    local function isClear(from, to)
        local delta = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
        if delta.Magnitude < 0.5 then return true end
        if math.abs(to.Y - from.Y) > 2.5 then return false end
        return castAhead(from, delta) == nil
    end
    local streamedAt = {}
    local function streamAround(pos)
        local key = math.floor(pos.X / 32) .. ":" .. math.floor(pos.Z / 32)
        if streamedAt[key] and tick() - streamedAt[key] < 20 then return end
        streamedAt[key] = tick()
        pcall(function() LocalPlayer:RequestStreamAroundAsync(pos, 3) end)
    end
    local KILLER_ZONE = 16
    local killerZones = {}
    local function updateKillerZones()
        local roots = killerRoots()
        local folder = workspace:FindFirstChild("LynxKaitunKiller")
        if not folder then
            folder = Instance.new("Folder")
            folder.Name = "LynxKaitunKiller"
            folder.Parent = workspace
        end
        for i, r in ipairs(roots) do
            local z = killerZones[i]
            if not (z and z.Parent) then
                z = Instance.new("Part")
                z.Name = "KillerZone"
                z.Anchored, z.CanCollide, z.CanQuery, z.CanTouch = true, false, false, false
                z.Transparency = 1
                z.Size = Vector3.new(KILLER_ZONE * 2, 12, KILLER_ZONE * 2)
                local m = Instance.new("PathfindingModifier")
                m.Label = "KaitunKiller"
                m.Parent = z
                z.Parent = folder
                killerZones[i] = z
            end
            z.CFrame = CFrame.new(r.Position)
        end
        for i = #roots + 1, #killerZones do
            if killerZones[i] then killerZones[i]:Destroy() end
            killerZones[i] = nil
        end
    end
    local function clearKillerZones()
        local folder = workspace:FindFirstChild("LynxKaitunKiller")
        if folder then folder:Destroy() end
        killerZones = {}
    end
    local PATH_RADII = { 2, 1.5 }
    local function tryPath(from, goal)
        for _, r in ipairs(PATH_RADII) do
            local path = PathfindingService:CreatePath({
                AgentRadius = r, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 4,
                Costs = { KaitunBlocked = math.huge, KaitunKiller = 25, VaultBlocked = math.huge },
            })
            local ok = pcall(function() path:ComputeAsync(from, goal) end)
            if ok and path.Status == Enum.PathStatus.Success then
                return path:GetWaypoints()
            end
        end
        return nil
    end
    local groundParams = RaycastParams.new()
    groundParams.FilterType = Enum.RaycastFilterType.Exclude
    groundParams.IgnoreWater = true
    local function computePath(from, to)
        prepareMap()
        updateKillerZones()
        if blockFolder then
            for _, b in ipairs(blockFolder:GetChildren()) do
                if (b.Position - from).Magnitude < 4.5 then b:Destroy() end
            end
        end
        if (to - from).Magnitude > 60 then task.spawn(streamAround, to) end
        local wps = tryPath(from, to)
        if wps then return wps end
        local dist = (to - from).Magnitude
        if dist < 6 then return nil end
        if dist < 80 then
            for i = 0, 7 do
                local a = i * math.pi / 4
                wps = tryPath(from, to + Vector3.new(math.cos(a) * 3, 0, math.sin(a) * 3))
                if wps then return wps end
            end
            return nil
        end
        groundParams.FilterDescendantsInstances = { LocalPlayer.Character, workspace:FindFirstChild("LynxKaitunBlocks") }
        for _, f in ipairs({ 0.66, 0.45, 0.3, 0.18 }) do
            local mid = from + (to - from) * f
            local top = math.max(from.Y, to.Y) + 8
            local hit = workspace:Raycast(Vector3.new(mid.X, top, mid.Z), Vector3.new(0, -(top - math.min(from.Y, to.Y)) - 30, 0), groundParams)
            if hit then
                wps = tryPath(from, hit.Position + Vector3.new(0, 3, 0))
                if wps and #wps >= 3 then return wps end
            end
        end
        return nil
    end
    local function unstick(hum, hrp)
        local look = hrp.CFrame.LookVector
        local side = hrp.CFrame.RightVector * (math.random() < 0.5 and -1 or 1)
        hum:MoveTo(hrp.Position - Vector3.new(look.X, 0, look.Z) * 3 + side * 3)
        hum.Jump = true
        task.wait(0.45)
    end
    local function doVault(hrp)
        local ctrl = getCtrl()
        local c = LocalPlayer.Character
        local ci = c and c:FindFirstChild("CheckInterractable")
        if not (ctrl and SurvivorActions and ci) then return false end
        local best, bd = nil, 7
        for _, vp in ipairs(CollectionService:GetTagged("VaultPoint")) do
            local d = (vp.Position - hrp.Position).Magnitude
            if d < bd then best, bd = vp, d end
        end
        if not best then return false end
        setStatus("Vault jendela")
        for _ = 1, 2 do
            local started = false
            pcall(SurvivorActions.startVault, ctrl, best)
            local t0 = tick()
            while tick() - t0 < 3 do
                task.wait(0.05)
                if ci:GetAttribute("isVaulting") then
                    started = true
                elseif started or tick() - t0 > 0.4 then
                    break
                end
            end
            if started then return true end
            if ci:GetAttribute("isVaulting") then ci:SetAttribute("isVaulting", false) end
            task.wait(0.3)
        end
        local link = best.Parent and best.Parent:FindFirstChildWhichIsA("PathfindingLink")
        if link and link.Label == "Vault" then
            link.Label = "VaultBlocked"
            task.delay(20, function()
                if link.Parent and link.Label == "VaultBlocked" then link.Label = "Vault" end
            end)
        end
        return false
    end
    local function isLinkWaypoint(w)
        return w.Action == Enum.PathWaypointAction.Jump or w.Action == Enum.PathWaypointAction.Custom
    end
    local RECOMPUTE = 2.5
    local function walkTo(target, reach, stopIf)
        moveToken = moveToken + 1
        local token = moveToken
        local c, hum, hrp = myChar()
        if not c then return false end
        reach = reach or 3
        local function closeEnough()
            return (hrp.Position - target).Magnitude <= reach
        end
        if closeEnough() then return true end
        local waypoints = computePath(hrp.Position, target)
        if not waypoints and (hrp.Position - target).Magnitude < 6 then
            waypoints = { { Position = hrp.Position }, { Position = target, Action = Enum.PathWaypointAction.Walk } }
        end
        if not waypoints then
            if not kaitunEnabled or token ~= moveToken then return false end
            task.wait(0.3)
            c, hum, hrp = myChar()
            if not c then return false end
            waypoints = computePath(hrp.Position, target)
        end
        if not waypoints then return false end
        local idx = 2
        local pending, lastCompute = nil, tick()
        local lastPos, stuckT, lastStopCheck, lastLook = hrp.Position, tick(), 0, 0
        local failures, deadline = 0, tick() + 120
        local function adopt(wps)
            local best, bd = 2, math.huge
            for i = 1, math.min(#wps, 8) do
                local d = (wps[i].Position - hrp.Position).Magnitude
                if d < bd then best, bd = i, d end
            end
            if isLinkWaypoint(wps[best]) then
                waypoints, idx = wps, best
            else
                waypoints, idx = wps, math.min(best + 1, #wps)
            end
        end
        setSprint(true)
        while kaitunEnabled and token == moveToken and tick() < deadline do
            RunService.Heartbeat:Wait()
            c, hum, hrp = myChar()
            if not c or isDisabled(c) then return false end
            if tick() - lastStopCheck > 0.2 then
                lastStopCheck = tick()
                if stopIf and stopIf() then return false end
            end
            if closeEnough() then return true end
            if hrp.Anchored then hrp.Anchored = false end
            if sprinting then applySprint(true) end
            if not pending and tick() - lastCompute > RECOMPUTE then
                local job = { from = hrp.Position }
                pending, lastCompute = job, tick()
                task.spawn(function()
                    job.result = computePath(job.from, target) or false
                end)
            end
            if pending and pending.result ~= nil then
                if pending.result then adopt(pending.result) end
                pending = nil
            end
            local wp = waypoints[idx]
            if not wp then
                local wps = computePath(hrp.Position, target)
                if not wps then
                    failures = failures + 1
                    if failures >= 2 then return false end
                    unstick(hum, hrp)
                else
                    adopt(wps)
                end
                lastCompute = tick()
            else
                if tick() - lastLook >= 0.1 then
                    lastLook = tick()
                    local limit = math.min(#waypoints, idx + 6)
                    for j = idx + 1, limit do
                        if isLinkWaypoint(waypoints[j]) then limit = j - 1 break end
                    end
                    for j = limit, idx + 1, -1 do
                        if isClear(hrp.Position, waypoints[j].Position) then
                            idx = j
                            wp = waypoints[idx]
                            break
                        end
                    end
                end
                local flat = Vector3.new(wp.Position.X - hrp.Position.X, 0, wp.Position.Z - hrp.Position.Z)
                local isVaultWp = wp.Action == Enum.PathWaypointAction.Custom and wp.Label == "Vault"
                local linkStart = isVaultWp and waypoints[idx - 1] or nil
                local nearStart = linkStart ~= nil and Vector3.new(linkStart.Position.X - hrp.Position.X, 0,
                    linkStart.Position.Z - hrp.Position.Z).Magnitude < 2.5
                if isVaultWp and (nearStart or flat.Magnitude < 5) then
                    local vaulted = doVault(hrp)
                    c, hum, hrp = myChar()
                    if not c then return false end
                    if vaulted then
                        idx = idx + 1
                        wp = waypoints[idx] or wp
                        lastPos, stuckT, lastCompute, pending = hrp.Position, tick(), tick(), nil
                    else
                        local wps = computePath(hrp.Position, target)
                        if not wps then return false end
                        adopt(wps)
                        wp = waypoints[idx]
                        lastPos, stuckT, lastCompute, pending = hrp.Position, tick(), tick(), nil
                    end
                    flat = Vector3.new(wp.Position.X - hrp.Position.X, 0, wp.Position.Z - hrp.Position.Z)
                end
                if flat.Magnitude < 1.5 and math.abs(wp.Position.Y - hrp.Position.Y) < 6 then
                    idx = idx + 1
                    local nxt = waypoints[idx]
                    if nxt and nxt.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
                    wp = nxt or wp
                end
                if wp.Action == Enum.PathWaypointAction.Custom and wp.Label == "Vault" and waypoints[idx - 1] then
                    hum:MoveTo(waypoints[idx - 1].Position)
                else
                    hum:MoveTo(wp.Position)
                end
                if tick() - stuckT >= 1.5 then
                    local moved = Vector3.new(hrp.Position.X - lastPos.X, 0, hrp.Position.Z - lastPos.Z).Magnitude
                    if moved < 5 then
                        failures = failures + 1
                        if failures >= 6 then return false end
                        local dir = Vector3.new(wp.Position.X - hrp.Position.X, 0, wp.Position.Z - hrp.Position.Z)
                        if dir.Magnitude > 0.1 then
                            local hit = castAhead(hrp.Position, dir.Unit * 3)
                            local part = hit and hit.Instance
                            local nearWindow = false
                            for _, vp in ipairs(CollectionService:GetTagged("VaultPoint")) do
                                if (vp.Position - hrp.Position).Magnitude < 6 then nearWindow = true break end
                            end
                            if part and not part.CanCollide and not nearWindow and not part:FindFirstChild("KaitunAvoid") then
                                local m = Instance.new("PathfindingModifier")
                                m.Name = "KaitunAvoid"
                                m.Label = "KaitunBlocked"
                                m.Parent = part
                                if _G.KaitunDebug then print("[Kaitun] tembok tak terlihat: " .. part:GetFullName()) end
                            else
                                addBlock(hrp.Position + dir.Unit * 4)
                            end
                        end
                        unstick(hum, hrp)
                        c, hum, hrp = myChar()
                        if not c then return false end
                        local wps = computePath(hrp.Position, target)
                        if wps then adopt(wps) end
                        lastCompute, pending = tick(), nil
                    elseif moved < 9 then
                        hum.Jump = true
                    end
                    lastPos, stuckT = hrp.Position, tick()
                end
            end
        end
        return false
    end
    local function stopMoving()
        moveToken = moveToken + 1
        setSprint(false)
        local c, hum, hrp = myChar()
        if c then hum:MoveTo(hrp.Position) end
    end
    local function releaseActions()
        local c = LocalPlayer.Character
        local ci = c and c:FindFirstChild("CheckInterractable")
        if not (ci and SurvivorActions) then return end
        if not (ci:GetAttribute("isRepairing") or ci:GetAttribute("isExiting")) then return end
        local ctrl = getCtrl(true)
        if not ctrl then return end
        if ci:GetAttribute("isRepairing") then pcall(SurvivorActions.stopRepair, ctrl) end
        if ci:GetAttribute("isExiting") then pcall(SurvivorActions.stopExit, ctrl) end
    end
    local function genOf(pt)
        local m = pt.Parent
        while m and m ~= workspace and m.Name ~= "Generator" do m = m.Parent end
        return (m and m.Name == "Generator") and m or nil
    end
    local function pointFree(pt)
        return pt:IsA("BasePart") and pt:IsDescendantOf(workspace)
            and not CollectionService:HasTag(pt, "doing action")
            and not (pt.Parent and CollectionService:HasTag(pt.Parent, "Blocked"))
    end
    local function pathLength(from, to)
        local wps = tryPath(from, to)
        if not wps then return nil end
        local roots = killerRoots()
        local len, prev, nearKiller = 0, from, math.huge
        for _, w in ipairs(wps) do
            len = len + (w.Position - prev).Magnitude
            prev = w.Position
            for _, r in ipairs(roots) do
                nearKiller = math.min(nearKiller, (w.Position - r.Position).Magnitude)
            end
        end
        return len, nearKiller
    end
    local function markGenUnreachable(gen, secs)
        for _, pt in ipairs(CollectionService:GetTagged("GeneratorPoint")) do
            if genOf(pt) == gen then markUnreachable(pt, secs) end
        end
    end
    local function pickGeneratorPoint(myPos)
        local perGen = {}
        for _, pt in ipairs(CollectionService:GetTagged("GeneratorPoint")) do
            local gen = genOf(pt)
            if gen and pointFree(pt) and isReachable(pt) and (gen:GetAttribute("RepairProgress") or 0) < 100
                and killerDistance(pt.Position) > KILLER_AVOID and not nearRecentKiller(pt.Position) then
                local d = (pt.Position - myPos).Magnitude
                if not perGen[gen] or d < perGen[gen].d then perGen[gen] = { pt = pt, d = d } end
            end
        end
        local list = {}
        for gen, e in pairs(perGen) do
            list[#list + 1] = { gen = gen, pt = e.pt, d = e.d, score = e.d - (gen:GetAttribute("RepairProgress") or 0) * 0.8 }
        end
        table.sort(list, function(a, b) return a.score < b.score end)
        prepareMap()
        updateKillerZones()
        local best, bestScore = nil, math.huge
        local blockedByKiller = false
        for i = 1, math.min(#list, 4) do
            local e = list[i]
            local len, nearKiller = pathLength(myPos, e.pt.Position)
            if len and nearKiller < KILLER_FLEE + 3 then
                blockedByKiller = true
            elseif len then
                local score = len - (e.gen:GetAttribute("RepairProgress") or 0) * 0.8
                if score < bestScore then best, bestScore = e.pt, score end
            elseif e.d < 120 then
                markGenUnreachable(e.gen, 25)
            end
        end
        if best then return best end
        if blockedByKiller then return nil end
        for _, e in ipairs(list) do
            if isReachable(e.pt) then return e.pt end
        end
        return nil
    end
    local function repairAt(pt)
        setSprint(false)
        local ctrl = getCtrl()
        local c = LocalPlayer.Character
        local ci = c and c:FindFirstChild("CheckInterractable")
        if not (ctrl and SurvivorActions and ci) then return end
        local gen = genOf(pt)
        setStatus("Repair " .. (gen and math.floor(gen:GetAttribute("RepairProgress") or 0) or 0) .. "%")
        pcall(SurvivorActions.startRepair, ctrl, pt)
        local t0 = tick()
        task.wait(0.5)
        while kaitunEnabled do
            local _, _, hrp = myChar()
            if not hrp or isDisabled(c) then break end
            if not ci:GetAttribute("isRepairing") then break end
            if gen and (gen:GetAttribute("RepairProgress") or 0) >= 100 then break end
            if #CollectionService:GetTagged("ExitPoint") > 0 then break end
            local fleeAt = _G.KingScourgeActive and 8 or KILLER_FLEE
            if killerDistance(hrp.Position) < fleeAt then break end
            if tick() - t0 > 120 then break end
            if gen then setStatus("Repair " .. math.floor(gen:GetAttribute("RepairProgress") or 0) .. "%") end
            task.wait(0.2)
        end
        if ci:GetAttribute("isRepairing") then pcall(SurvivorActions.stopRepair, ctrl) end
    end
    local function steerAway(hrp, kpos)
        local best, bestScore = nil, -math.huge
        for i = 0, 11 do
            local a = i * math.pi / 6
            local dir = Vector3.new(math.cos(a), 0, math.sin(a))
            if not castAhead(hrp.Position, dir * 8) then
                local score = (hrp.Position + dir * 8 - kpos).Magnitude
                if score > bestScore then best, bestScore = dir, score end
            end
        end
        return best
    end
    local function flee()
        local c, hum, hrp = myChar()
        if not c then return end
        local _, kr = killerDistance(hrp.Position)
        if not kr then return end
        setStatus("Kabur dari killer")
        lastKillerPos, lastKillerT = kr.Position, tick()
        setSprint(true)
        local job = { done = false, target = nil }
        task.spawn(function()
            local _, _, h = myChar()
            if not h then job.done = true return end
            local kpos = kr.Position
            local myD = (h.Position - kpos).Magnitude
            updateKillerZones()
            local cands = {}
            for _, tag in ipairs({ "GeneratorPoint", "VaultPoint", "PalletPoint" }) do
                for _, p in ipairs(CollectionService:GetTagged(tag)) do
                    if p:IsA("BasePart") then
                        local dist = (p.Position - h.Position).Magnitude
                        local away = (p.Position - kpos).Magnitude - myD
                        if dist > 20 and dist < 160 and away > 15 then
                            cands[#cands + 1] = { pos = p.Position, score = away }
                        end
                    end
                end
            end
            table.sort(cands, function(a, b) return a.score > b.score end)
            local bestScore = -math.huge
            for i = 1, math.min(#cands, 4) do
                local wps = tryPath(h.Position, cands[i].pos)
                if wps then
                    local closest = math.huge
                    for j = 2, math.min(#wps, 9) do
                        closest = math.min(closest, (wps[j].Position - kpos).Magnitude)
                    end
                    if closest >= myD - 3 then
                        local score = cands[i].score + closest
                        if score > bestScore then job.target, bestScore = cands[i].pos, score end
                    end
                end
            end
            job.done = true
        end)
        local function safeNow()
            local _, _, h = myChar()
            if not h then return true end
            local d, r = killerDistance(h.Position)
            if r then lastKillerPos, lastKillerT = r.Position, tick() end
            return d > KILLER_AVOID + 15
        end
        local t0 = tick()
        while kaitunEnabled and not (job.done and job.target) and tick() - t0 < 10 do
            c, hum, hrp = myChar()
            if not c or isDisabled(c) or safeNow() then return end
            local _, r = killerDistance(hrp.Position)
            local dir = r and steerAway(hrp, r.Position)
            if dir then hum:MoveTo(hrp.Position + dir * 10) end
            if sprinting then applySprint(true) end
            if job.done and not job.target and tick() - t0 > 3 then break end
            task.wait(0.15)
        end
        if job.target and kaitunEnabled then
            walkTo(job.target, 6, safeNow)
        end
    end
    local function exitPoints()
        local list = CollectionService:GetTagged("ExitPoint")
        if #list == 0 then list = CollectionService:GetTagged("Exit") end
        return list
    end
    local function escapeParts()
        return CollectionService:GetTagged("EscapePart")
    end
    local function nearest(list, pos)
        local best, bd = nil, math.huge
        for _, p in ipairs(list) do
            if p:IsA("BasePart") then
                local d = (p.Position - pos).Magnitude
                if d < bd then best, bd = p, d end
            end
        end
        return best, bd
    end
    local match = { key = nil }
    local function matchState()
        local m = workspace:FindFirstChild("Map")
        local key = tostring(m and m:GetAttribute("StreamMapName")) .. "|"
            .. tostring(ReplicatedStorage:GetAttribute("RoundSpawnGeneration"))
        if match.key ~= key or match.char ~= LocalPlayer.Character then
            match = { key = key, char = LocalPlayer.Character, powered = false, openGate = nil }
            clearBlocks()
        end
        return match
    end
    local function gateOf(part)
        local m = part
        while m and m ~= workspace and m.Name ~= "Gate" do m = m.Parent end
        return (m and m.Name == "Gate") and m or nil
    end
    local function findOpenedGate()
        local c, _, hrp = myChar()
        local best, bd = nil, math.huge
        for _, p in ipairs(CollectionService:GetTagged("Exit")) do
            if (p:GetAttribute("ActivationProgress") or 0) >= 100 then
                local gate = gateOf(p)
                local d = hrp and (p.Position - hrp.Position).Magnitude or 0
                if gate and d < bd then best, bd = gate, d end
            end
        end
        return best
    end
    local function someoneAtLever(p)
        for _, m in ipairs(workspace:GetChildren()) do
            if m ~= LocalPlayer.Character and m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then
                local r = m:FindFirstChild("HumanoidRootPart")
                if r and (r.Position - p.Position).Magnitude < 7 then return true end
            end
        end
        return false
    end
    local function pickLever(pos)
        local best, bd = nil, math.huge
        local list, seen = {}, {}
        for _, tag in ipairs({ "ExitPoint", "Exit" }) do
            for _, p in ipairs(CollectionService:GetTagged(tag)) do
                if not seen[p] and (p:GetAttribute("ActivationProgress") or 0) < 100 then
                    seen[p] = true
                    list[#list + 1] = p
                end
            end
        end
        for _, p in ipairs(list) do
            local busy = p:GetAttribute("IsBeingActivated") and someoneAtLever(p)
            if p:IsA("BasePart") and not busy and isReachable(p) then
                local d = (p.Position - pos).Magnitude
                if d < bd then best, bd = p, d end
            end
        end
        return best
    end
    local function openGate(pt)
        setSprint(false)
        local ctrl = getCtrl()
        local c = LocalPlayer.Character
        local ci = c and c:FindFirstChild("CheckInterractable")
        if not (ctrl and SurvivorActions and ci) then return end
        for attempt = 1, 3 do
            if ci:GetAttribute("isExiting") then
                pcall(SurvivorActions.stopExit, ctrl)
                task.wait(0.3)
            end
            local _, hum, hrp = myChar()
            if not hrp then return end
            local function flatDist()
                return Vector3.new(pt.Position.X - hrp.Position.X, 0, pt.Position.Z - hrp.Position.Z).Magnitude
            end
            if flatDist() > 2.5 then
                hum:MoveTo(pt.Position)
                local tm = tick()
                while flatDist() > 2.5 and tick() - tm < 1.5 do task.wait(0.05) end
            end
            setStatus(attempt == 1 and "Membuka gerbang" or ("Membuka gerbang (coba " .. attempt .. ")"))
            local progress0 = pt:GetAttribute("ActivationProgress") or 0
            pcall(SurvivorActions.startExit, ctrl, pt)
            local t0 = tick()
            local interrupted, progressed = false, false
            while kaitunEnabled and tick() - t0 < 60 do
                task.wait(0.2)
                local prog = pt:GetAttribute("ActivationProgress") or 0
                if prog >= 100 then break end
                if prog > progress0 then progressed = true end
                if not ci:GetAttribute("isExiting") then break end
                local _, _, h = myChar()
                if not h or isDisabled(c) or killerDistance(h.Position) < KILLER_FLEE then
                    interrupted = true
                    break
                end
                if not progressed and tick() - t0 > 3 then break end
            end
            if ci:GetAttribute("isExiting") then pcall(SurvivorActions.stopExit, ctrl) end
            if (pt:GetAttribute("ActivationProgress") or 0) >= 100 then
                local ms = matchState()
                ms.openGate = gateOf(pt) or ms.openGate
                return
            end
            if interrupted or not kaitunEnabled then return end
            task.wait(0.5)
        end
        markUnreachable(pt, 15)
    end
    local function gateRef(gate)
        if not gate then return nil end
        for _, p in ipairs(CollectionService:GetTagged("Exit")) do
            if p:IsDescendantOf(gate) then return p.Position end
        end
        local ok, cf = pcall(function() return (gate:GetBoundingBox()) end)
        return ok and cf.Position or gate:GetPivot().Position
    end
    local function escape(gate)
        local c, hum, hrp = myChar()
        if not c then return false end
        local ref = gateRef(gate) or hrp.Position
        local list, all = {}, {}
        for _, p in ipairs(escapeParts()) do
            if p:IsA("BasePart") then
                all[#all + 1] = p
                if isReachable(p) then list[#list + 1] = p end
            end
        end
        local fin = nearest(list, ref)
        local ownFin = nearest(all, ref)
        if not fin or (ownFin and fin ~= ownFin and (fin.Position - ref).Magnitude > (ownFin.Position - ref).Magnitude + 40) then
            fin = ownFin
            if fin then unreachable[fin] = nil end
        end
        if not fin then return false end
        setStatus("Kabur lewat gerbang")
        local BODY = Vector3.new(1.5, 3, 1.5)
        local function insideFinish(pos)
            local rel = fin.CFrame:PointToObjectSpace(pos)
            local half = fin.Size / 2 + BODY
            return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z
        end
        local rel = fin.CFrame:PointToObjectSpace(hrp.Position)
        local half = fin.Size / 2
        local ix, iy, iz = math.min(4, half.X), math.min(1, half.Y), math.min(4, half.Z)
        local inner = fin.CFrame:PointToWorldSpace(Vector3.new(
            math.clamp(rel.X, -half.X + ix, half.X - ix),
            math.clamp(rel.Y, -half.Y + iy, half.Y - iy),
            math.clamp(rel.Z, -half.Z + iz, half.Z - iz)))
        groundParams.FilterDescendantsInstances = { c, workspace:FindFirstChild("LynxKaitunBlocks") }
        local floor = workspace:Raycast(inner + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), groundParams)
        local target = floor and (floor.Position + Vector3.new(0, 3, 0)) or inner
        if insideFinish(hrp.Position) then
            hum:MoveTo(target)
            task.wait(0.5)
            return true
        end
        local killerStop = false
        local ok = walkTo(target, 2.5, function()
            local _, _, h = myChar()
            killerStop = not h or killerDistance(h.Position) < 10
            return killerStop or (h ~= nil and insideFinish(h.Position))
        end)
        local _, _, h = myChar()
        if h and insideFinish(h.Position) then return true end
        if not ok and not killerStop then markUnreachable(fin, 20) end
        return ok
    end
    local farmPumpkin = false
    local function pickPumpkin(myPos)
        local best, bd = nil, math.huge
        for _, p in ipairs(CollectionService:GetTagged("pumpkin")) do
            if p:IsA("BasePart") and p:IsDescendantOf(workspace) and isReachable(p)
                and not CollectionService:HasTag(p, "doing action")
                and killerDistance(p.Position) > KILLER_AVOID then
                local d = (p.Position - myPos).Magnitude
                if d < bd then best, bd = p, d end
            end
        end
        return best
    end
    local function stompPumpkin(part)
        setStatus("Jalan ke labu")
        local stopped = false
        local reached = walkTo(part.Position, 3, function()
            local _, _, h = myChar()
            stopped = not h or killerDistance(h.Position) < KILLER_FLEE
                or not CollectionService:HasTag(part, "pumpkin") or not part:IsDescendantOf(workspace)
            return stopped
        end)
        if not reached then
            if not stopped then markUnreachable(part, 30) end
            return
        end
        local ctrl = getCtrl()
        if not (ctrl and SurvivorActions) then return end
        setSprint(false)
        setStatus("Injak labu")
        pcall(SurvivorActions.startPumpkin, ctrl, part)
        local t0 = tick()
        while kaitunEnabled and tick() - t0 < 3 and CollectionService:HasTag(part, "pumpkin") and part:IsDescendantOf(workspace) do
            task.wait(0.1)
        end
        if CollectionService:HasTag(part, "pumpkin") and part:IsDescendantOf(workspace) then
            markUnreachable(part, 30)
        end
    end
    local function kaitunStep()
        local c, hum, hrp = myChar()
        if not (c and inMatch()) then
            setStatus("Menunggu match")
            setSprint(false)
            task.wait(1)
        elseif isDisabled(c) then
            setStatus("Menunggu (knocked/hooked/trapped)")
            stopMoving()
            task.wait(0.5)
        elseif killerDistance(hrp.Position) < KILLER_FLEE then
            flee()
        else
            local ms = matchState()
            local remaining = gensRemaining()
            if remaining and remaining > 0 then ms.sawGens = true end
            if (remaining ~= nil and remaining <= 0 and ms.sawGens) or #CollectionService:GetTagged("ExitPoint") > 0 then
                ms.powered = true
            end
            if ms.openGate then
                local lever = ms.openGate.Parent and ms.openGate:FindFirstChild("ExitLever")
                local main = lever and lever:FindFirstChild("Main")
                if not (main and (main:GetAttribute("ActivationProgress") or 0) >= 100) then ms.openGate = nil end
            end
            if ms.powered and not ms.openGate then ms.openGate = findOpenedGate() end
            local pumpkin = farmPumpkin and not ms.openGate and pickPumpkin(hrp.Position) or nil
            if pumpkin then
                stompPumpkin(pumpkin)
            elseif ms.powered then
                if ms.openGate then
                    escape(ms.openGate)
                    task.wait(0.5)
                else
                    local pt = pickLever(hrp.Position)
                    if pt then
                        setStatus("Jalan ke tuas gerbang")
                        local killerStop = false
                        if walkTo(pt.Position, 3, function()
                            local _, _, h = myChar()
                            killerStop = not h or killerDistance(h.Position) < KILLER_FLEE
                            return killerStop
                        end) then
                            openGate(pt)
                        elseif not killerStop then
                            markUnreachable(pt, 15)
                        end
                    else
                        setStatus("Tuas gerbang tidak ditemukan")
                        task.wait(1)
                    end
                end
            else
                local pt = pickGeneratorPoint(hrp.Position)
                if pt then
                    setStatus("Jalan ke generator")
                    local gen = genOf(pt)
                    local stopped = false
                    local reached = walkTo(pt.Position, 2.5, function()
                        local _, _, h = myChar()
                        stopped = not h or killerDistance(h.Position) < KILLER_FLEE or not pointFree(pt)
                            or (gen ~= nil and (gen:GetAttribute("RepairProgress") or 0) >= 100)
                        return stopped
                    end)
                    if reached then
                        repairAt(pt)
                    elseif not stopped then
                        if gen then markGenUnreachable(gen, 30) else markUnreachable(pt, 30) end
                    end
                else
                    if killerDistance(hrp.Position) < KILLER_AVOID then
                        flee()
                    else
                        setStatus("Tidak ada generator aman")
                        task.wait(1)
                    end
                end
            end
        end
    end
    local function kaitunLoop()
        while kaitunEnabled do
            local ok, err = pcall(kaitunStep)
            if not ok then
                warn("[Lynx Kaitun] " .. tostring(err))
                setStatus("Error, mencoba lagi")
                pcall(releaseActions)
                task.wait(1)
            end
            task.wait(0.1)
        end
        stopMoving()
    end
    local s = AutoFarmTab:AddSection("Kaitun Auto Farm")
    s:AddToggle({
        Title    = "Enable Kaitun Auto Farm",
        Default  = false,
        Callback = function(v)
            if _G.LynxKaitunStop then
                pcall(_G.LynxKaitunStop)
                _G.LynxKaitunStop = nil
            end
            kaitunEnabled = v
            if kaitunThread then pcall(task.cancel, kaitunThread) kaitunThread = nil end
            if not v then
                stopMoving()
                clearBlocks()
                clearKillerZones()
                if prepareConn then prepareConn:Disconnect() prepareConn = nil end
                preparedMap = nil
                releaseActions()
                setStatus("Idle")
                return
            end
            if not (SurvivorActions and type(getgc) == "function") then
                Notify("Kaitun", "Executor tidak mendukung getgc, Kaitun tidak bisa jalan.")
                return
            end
            for _, key in ipairs({ "AutoSkillcheck", "SkipCutscenes", "AutoContinue" }) do
                local t = LynxToggles[key]
                if t and not t:GetValue() then pcall(t.SetValue, t, true) end
            end
            kaitunThread = task.spawn(kaitunLoop)
            local myThread = kaitunThread
            _G.LynxKaitunStop = function()
                kaitunEnabled = false
                pcall(task.cancel, myThread)
                stopMoving()
                releaseActions()
            end
            Notify("Kaitun", "Auto farm aktif: Auto Skillcheck Perfect, Skip Cutscenes, dan Auto Continue ikut dinyalakan.")
        end,
    })
    s:AddToggle({
        Title    = "Auto Farm Pumpkin",
        Default  = false,
        Callback = function(v)
            farmPumpkin = v
        end,
    })
    local HttpService = game:GetService("HttpService")
    local WH_BOT_NAME = "Lynx"
    local WH_AVATAR = "https://raw.githubusercontent.com/habibrodriguez7-art/kontol/refs/heads/main/majesticons--planet-ring-2.png"
    local WH_BULLET = "\227\128\162"
    local _httpFnCache = nil
    local function getHTTP()
        if _httpFnCache then return _httpFnCache end
        for _, name in ipairs({ "request", "http_request" }) do
            local f = rawget(getfenv and getfenv(0) or _G, name) or rawget(getgenv and getgenv() or {}, name)
            if type(f) == "function" then _httpFnCache = f return f end
        end
        for _, tbl in ipairs({ syn, fluxus, solara, http }) do
            if type(tbl) == "table" and type(tbl.request) == "function" then
                _httpFnCache = tbl.request
                return tbl.request
            end
        end
        return nil
    end
    local function cleanStr(v) return (tostring(v):gsub("^%s*(.-)%s*$", "%1")) end
    local function cleanId(v) return (tostring(v):gsub("%D", "")) end
    local function fmtNum(n)
        n = tonumber(n)
        if not n then return "-" end
        local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
        return s
    end
    local function fmtDuration(sec)
        sec = math.max(0, math.floor(sec))
        local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
        if h > 0 then return string.format("%dh %dm", h, m) end
        return string.format("%dm %ds", m, sec % 60)
    end
    local function sendHTTP(url, payload)
        local httpFn = getHTTP()
        if not httpFn or not url or url == "" then return false end
        local ok, res = pcall(function()
            return httpFn({
                Url     = url,
                Method  = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body    = HttpService:JSONEncode(payload),
            })
        end)
        return ok and (not res or not res.StatusCode or (res.StatusCode >= 200 and res.StatusCode < 300))
    end
    local function buildPayload(opts)
        local mention = (opts.userId and #opts.userId >= 17) and ("<@" .. opts.userId .. ">") or ""
        local payload = {
            content          = mention ~= "" and (mention .. " " .. (opts.alertText or "")) or (opts.alertText or ""),
            username         = WH_BOT_NAME,
            avatar_url       = WH_AVATAR,
            allowed_mentions = mention ~= "" and { parse = { "users" } } or nil,
            embeds = {{
                author      = { name = WH_BOT_NAME .. " Webhook | " .. (opts.headerTitle or ""), icon_url = WH_AVATAR },
                description = opts.bodyText or "",
                color       = opts.color or 16746496,
                fields      = opts.fields or {},
                footer      = { text = WH_BOT_NAME .. " Webhook • " .. os.date("%m/%d/%Y %I:%M"), icon_url = WH_AVATAR },
                timestamp   = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            }},
        }
        if opts.thumbnailUrl then payload.embeds[1].thumbnail = { url = opts.thumbnailUrl } end
        return payload
    end
    local avatarUrlCache = nil
    local function getAvatarUrl()
        if avatarUrlCache then return avatarUrlCache end
        local httpFn = getHTTP()
        if not httpFn then return nil end
        local ok, url = pcall(function()
            local res = httpFn({
                Url = string.format("https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds=%d&size=420x420&format=Png&isCircular=false", LocalPlayer.UserId),
                Method = "GET",
            })
            local data = res and res.Body and HttpService:JSONDecode(res.Body)
            return data and data.data and data.data[1] and data.data[1].imageUrl
        end)
        if ok and url then avatarUrlCache = url end
        return avatarUrlCache
    end
    local function stat(attr)
        if _G.LynxRealStat then return _G.LynxRealStat(attr) end
        return LocalPlayer:GetAttribute(attr)
    end
    local whState = {
        url = "", id = "", hide = "", interval = 30, unit = "Minutes",
        enabled = false, thread = nil, startT = 0, start = {}, sent = 0,
    }
    local TRACKED = { "Screws", "Gears", "Candy", "EXP", "Level" }
    local function snapshot()
        local t = {}
        for _, k in ipairs(TRACKED) do t[k] = tonumber(stat(k)) or 0 end
        return t
    end
    local function gainText(now)
        local parts = {}
        for _, k in ipairs({ "Screws", "Gears", "Candy" }) do
            local d = (now[k] or 0) - (whState.start[k] or now[k] or 0)
            parts[#parts + 1] = string.format("%s%s %s", d >= 0 and "+" or "", fmtNum(d), k)
        end
        return table.concat(parts, " • ")
    end
    local STATUS_EN = {
        ["Vault jendela"] = "Vaulting a window",
        ["Kabur dari killer"] = "Fleeing from the killer",
        ["Membuka gerbang"] = "Opening the gate",
        ["Kabur lewat gerbang"] = "Escaping through the gate",
        ["Jalan ke labu"] = "Walking to a pumpkin",
        ["Injak labu"] = "Stomping a pumpkin",
        ["Menunggu match"] = "Waiting for a match",
        ["Menunggu (knocked/hooked/trapped)"] = "Waiting (knocked/hooked/trapped)",
        ["Jalan ke tuas gerbang"] = "Walking to the gate lever",
        ["Tuas gerbang tidak ditemukan"] = "Gate lever not found",
        ["Jalan ke generator"] = "Walking to a generator",
        ["Tidak ada generator aman"] = "No safe generator",
    }
    local function statusEN(s)
        s = tostring(s or "")
        if STATUS_EN[s] then return STATUS_EN[s] end
        local n = s:match("^Membuka gerbang %(coba (%d+)%)$")
        if n then return "Opening the gate (attempt " .. n .. ")" end
        local p = s:match("^Repair (%d+)%%$")
        if p then return "Repairing a generator (" .. p .. "%)" end
        return s
    end
    local function locationText()
        local team = LocalPlayer.Team and LocalPlayer.Team.Name or "?"
        if team == "Survivors" or team == "Killer" then
            local map = workspace:FindFirstChild("Map")
            return "Match (" .. team .. ")" .. (map and map:GetAttribute("StreamMapName") and (" • " .. tostring(map:GetAttribute("StreamMapName"))) or "")
        end
        return "Lobby"
    end
    local function buildStatsPayload(isTest)
        local name = whState.hide ~= "" and whState.hide or (LocalPlayer.DisplayName .. " (@" .. LocalPlayer.Name .. ")")
        local now = snapshot()
        local fields = {
            { name = WH_BULLET .. "Level :",         value = fmtNum(now.Level) .. " (EXP " .. fmtNum(now.EXP) .. ")", inline = true },
            { name = WH_BULLET .. "Screws :",        value = fmtNum(now.Screws), inline = true },
            { name = WH_BULLET .. "Gears :",         value = fmtNum(now.Gears), inline = true },
            { name = WH_BULLET .. "Candy :",         value = fmtNum(now.Candy), inline = true },
            { name = WH_BULLET .. "Killer Chance :", value = fmtNum(LocalPlayer:GetAttribute("KillerChance")) .. "%", inline = true },
            { name = WH_BULLET .. "Pass EXP :",      value = fmtNum(LocalPlayer:GetAttribute("PassExp")), inline = true },
            { name = WH_BULLET .. "Location :",      value = locationText(), inline = false },
            { name = WH_BULLET .. "Kaitun :",        value = kaitunEnabled and ("ON • " .. statusEN(statusLabel)) or "OFF", inline = false },
        }
        if not isTest and whState.startT > 0 then
            fields[#fields + 1] = { name = WH_BULLET .. "Earned Since Start :", value = gainText(now), inline = false }
            fields[#fields + 1] = { name = WH_BULLET .. "Uptime :", value = fmtDuration(tick() - whState.startT) .. " • Report #" .. (whState.sent + 1), inline = false }
        end
        return buildPayload({
            userId       = whState.id,
            alertText    = isTest and "Stats webhook **test**" or "Account status report",
            headerTitle  = "Account Stats",
            bodyText     = string.format("**||%s||** — current account status%s.", name, isTest and " (**Webhook Test**)" or ""),
            color        = 16746496,
            fields       = fields,
            thumbnailUrl = whState.hide == "" and getAvatarUrl() or WH_AVATAR,
        })
    end
    local function intervalSeconds()
        local n = tonumber(whState.interval) or 30
        n = math.max(n, whState.unit == "Hours" and 0.05 or 1)
        return n * (whState.unit == "Hours" and 3600 or 60)
    end
    local wh = AutoFarmTab:AddSection("Webhook Stats")
    wh:AddInput({ Title = "Webhook URL (Stats)",     Default = "", Placeholder = "https://discord.com/api/webhooks/...", Callback = function(v) whState.url  = cleanStr(v) end })
    wh:AddInput({ Title = "Discord User ID (Stats)", Default = "", Placeholder = "123456789012345678",                  Callback = function(v) whState.id   = cleanId(v)  end })
    wh:AddInput({ Title = "Hide Identity (Stats)",   Default = "", Placeholder = "Enter custom name...",                Callback = function(v) whState.hide = cleanStr(v) end })
    wh:AddInput({ Title = "Interval",                Default = "30", Placeholder = "contoh: 30",                        Callback = function(v)
        local n = tonumber(cleanStr(v))
        if n and n > 0 then whState.interval = n end
    end })
    wh:AddDropdown({
        Title    = "Interval Unit",
        Options  = { "Minutes", "Hours" },
        Default  = "Minutes",
        Callback = function(v) if v == "Minutes" or v == "Hours" then whState.unit = v end end,
    })
    wh:AddToggle({
        Title    = "Enable Stats Webhook",
        Default  = false,
        Callback = function(on)
            whState.enabled = on
            if whState.thread then pcall(task.cancel, whState.thread) whState.thread = nil end
            if not on then return end
            if whState.url == "" then
                Library:MakeNotify({ Title = "Webhook", Description = "Webhook URL (Stats) belum diisi!", Delay = 3 })
                return
            end
            if not getHTTP() then
                Library:MakeNotify({ Title = "Webhook", Description = "Executor tidak mendukung HTTP request!", Delay = 3 })
                return
            end
            whState.startT, whState.start, whState.sent = tick(), snapshot(), 0
            whState.thread = task.spawn(function()
                while whState.enabled do
                    if sendHTTP(whState.url, buildStatsPayload(false)) then whState.sent = whState.sent + 1 end
                    local waited = 0
                    while whState.enabled and waited < intervalSeconds() do
                        task.wait(1)
                        waited = waited + 1
                    end
                end
            end)
            Library:MakeNotify({ Title = "Webhook", Description = "Stats webhook aktif, tiap " .. tostring(whState.interval) .. " " .. (whState.unit == "Hours" and "jam" or "menit") .. ".", Delay = 3 })
        end,
    })
    wh:AddButton({
        Title = "Test Stats Webhook",
        Callback = function()
            if whState.url == "" then Library:MakeNotify({ Title = "Webhook", Description = "Webhook URL (Stats) belum diisi!", Delay = 3 }) return end
            local ok = sendHTTP(whState.url, buildStatsPayload(true))
            Library:MakeNotify({ Title = "Webhook", Description = ok and "Test message sent!" or "Failed! Check executor / URL.", Delay = ok and 3 or 4 })
        end,
    })
end
task.wait()
local SettingsTab = Win:AddTab({ Name = "Settings", Icon = "settings"})
do
    local predictEnabled = false
    local predictGen = 0
    local MAX_ROWS = 3
    local C_BG     = Color3.fromRGB(14, 14, 18)
    local C_ACCENT = Color3.fromRGB(255, 72, 72)
    local C_TEXT   = Color3.fromRGB(240, 240, 245)
    local C_DIM    = Color3.fromRGB(150, 150, 160)
    local C_TRACK  = Color3.fromRGB(255, 255, 255)
    local ui = nil
    local function inMatch()
        local t = LocalPlayer.Team
        if not t then return false end
        return t.Name == "Killer" or string.find(string.lower(t.Name), "survivor", 1, true) ~= nil
    end
    local function nameOf(pl)
        if pl == LocalPlayer and _G.LynxSpoofEnabled and _G.LynxSpoofName and _G.LynxSpoofName ~= "" then
            return _G.LynxSpoofName
        end
        return pl.DisplayName
    end
    local function destroyUI()
        if ui then
            for _, c in ipairs(ui.conns) do pcall(function() c:Disconnect() end) end
            pcall(function() ui.gui:Destroy() end)
            ui = nil
        end
    end
    local function newText(parent, props)
        local t = Instance.new("TextLabel")
        t.BackgroundTransparency = 1
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.TextTruncate = Enum.TextTruncate.AtEnd
        for k, v in pairs(props) do t[k] = v end
        t.Parent = parent
        return t
    end
    local function buildUI()
        destroyUI()
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return end
        local old = pg:FindFirstChild("VDPredictKillerIndicator")
        if old then old:Destroy() end
        local sg = Instance.new("ScreenGui")
        sg.Name = "VDPredictKillerIndicator"
        sg.ResetOnSpawn = false
        sg.IgnoreGuiInset = true
        sg.DisplayOrder = 50
        sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        sg.Parent = pg
        local card = Instance.new("Frame")
        card.Name = "Card"
        card.AnchorPoint = Vector2.new(1, 0)
        card.Position = UDim2.new(1, -16, 0, 70)
        card.Size = UDim2.fromOffset(210, 0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.BackgroundColor3 = C_BG
        card.BackgroundTransparency = 0.12
        card.BorderSizePixel = 0
        card.Active = true
        card.Parent = sg
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)
        local stroke = Instance.new("UIStroke")
        stroke.Color = C_ACCENT
        stroke.Transparency = 0.6
        stroke.Thickness = 1
        stroke.Parent = card
        local pad = Instance.new("UIPadding")
        pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 9), UDim.new(0, 10)
        pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
        pad.Parent = card
        local list = Instance.new("UIListLayout")
        list.SortOrder = Enum.SortOrder.LayoutOrder
        list.Padding = UDim.new(0, 7)
        list.Parent = card
        local header = Instance.new("Frame")
        header.BackgroundTransparency = 1
        header.Size = UDim2.new(1, 0, 0, 14)
        header.LayoutOrder = 0
        header.Parent = card
        local dot = Instance.new("Frame")
        dot.AnchorPoint = Vector2.new(0, 0.5)
        dot.Position = UDim2.new(0, 0, 0.5, 0)
        dot.Size = UDim2.fromOffset(6, 6)
        dot.BackgroundColor3 = C_ACCENT
        dot.BorderSizePixel = 0
        dot.Parent = header
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
        newText(header, {
            Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -12, 1, 0),
            Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C_ACCENT, Text = "KILLER PREDICTION",
        })
        local sub = newText(header, {
            Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right,
            Font = Enum.Font.GothamMedium, TextSize = 10, TextColor3 = C_DIM, Text = "next round",
        })
        local rows = {}
        for i = 1, MAX_ROWS do
            local row = Instance.new("Frame")
            row.BackgroundTransparency = 1
            row.Size = UDim2.new(1, 0, 0, 22)
            row.LayoutOrder = i
            row.Visible = false
            row.Parent = card
            local name = newText(row, {
                Size = UDim2.new(1, -46, 0, 15), Font = i == 1 and Enum.Font.GothamBold or Enum.Font.GothamMedium,
                TextSize = i == 1 and 13 or 12, TextColor3 = i == 1 and C_TEXT or C_DIM, Text = "",
            })
            local pct = newText(row, {
                AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(44, 15),
                TextXAlignment = Enum.TextXAlignment.Right, Font = Enum.Font.GothamBold,
                TextSize = i == 1 and 13 or 12, TextColor3 = i == 1 and C_ACCENT or C_DIM, Text = "",
            })
            local track = Instance.new("Frame")
            track.AnchorPoint = Vector2.new(0, 1)
            track.Position = UDim2.new(0, 0, 1, 0)
            track.Size = UDim2.new(1, 0, 0, 3)
            track.BackgroundColor3 = C_TRACK
            track.BackgroundTransparency = 0.92
            track.BorderSizePixel = 0
            track.Parent = row
            Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
            local fill = Instance.new("Frame")
            fill.Size = UDim2.new(0, 0, 1, 0)
            fill.BackgroundColor3 = i == 1 and C_ACCENT or C_DIM
            fill.BorderSizePixel = 0
            fill.Parent = track
            Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
            rows[i] = { frame = row, name = name, pct = pct, fill = fill }
        end
        local empty = newText(card, {
            Size = UDim2.new(1, 0, 0, 16), LayoutOrder = MAX_ROWS + 1, Font = Enum.Font.GothamMedium,
            TextSize = 12, TextColor3 = C_DIM, Text = "Menunggu data pemain...",
        })
        local conns = {}
        table.insert(conns, card.InputBegan:Connect(function(input)
            local t = input.UserInputType
            if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
            local startPos, startCard = input.Position, card.Position
            local moveConn, endConn
            moveConn = UserInputService.InputChanged:Connect(function(mv)
                if mv.UserInputType == Enum.UserInputType.MouseMovement or mv == input then
                    local d = mv.Position - startPos
                    card.Position = UDim2.new(startCard.X.Scale, startCard.X.Offset + d.X, startCard.Y.Scale, startCard.Y.Offset + d.Y)
                end
            end)
            endConn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    moveConn:Disconnect()
                    endConn:Disconnect()
                end
            end)
        end))
        ui = { gui = sg, rows = rows, empty = empty, sub = sub, conns = conns, last = "" }
    end
    local function refresh()
        if not (ui and ui.gui.Parent) then buildUI() end
        if not ui then return end
        local show = not inMatch()
        if ui.gui.Enabled ~= show then ui.gui.Enabled = show end
        if not show then return end
        local entries, total = {}, 0
        for _, pl in ipairs(Players:GetPlayers()) do
            local c = tonumber(pl:GetAttribute("KillerChance"))
            if c and c > 0 then
                entries[#entries + 1] = { pl = pl, chance = c }
                total = total + c
            end
        end
        table.sort(entries, function(a, b) return a.chance > b.chance end)
        local sig = {}
        for i = 1, math.min(MAX_ROWS, #entries) do
            sig[#sig + 1] = entries[i].pl.UserId .. ":" .. entries[i].chance
        end
        local key = table.concat(sig, "|") .. "#" .. total .. "#" .. tostring(_G.LynxSpoofName)
        if key == ui.last then return end
        ui.last = key
        ui.empty.Visible = #entries == 0
        ui.sub.Text = #entries > 0 and (#entries .. " pemain") or "next round"
        for i, row in ipairs(ui.rows) do
            local e = entries[i]
            row.frame.Visible = e ~= nil
            if e then
                local p = total > 0 and (e.chance / total) or 0
                row.name.Text = nameOf(e.pl) .. (e.pl == LocalPlayer and "  (kamu)" or "")
                row.pct.Text = string.format("%d%%", math.floor(p * 100 + 0.5))
                row.fill.Size = UDim2.new(math.clamp(p, 0, 1), 0, 1, 0)
            end
        end
    end
    local lobbySec = SettingsTab:AddSection("Killer prediction")
    lobbySec:AddToggle({
        Title    = "Predict Killer",
        Default  = false,
        Callback = function(v)
            predictEnabled = v
            predictGen = predictGen + 1
            if _G.PredictKillerPosConn then pcall(function() _G.PredictKillerPosConn:Disconnect() end) _G.PredictKillerPosConn = nil end
            if not v then destroyUI() return end
            local myGen = predictGen
            task.spawn(function()
                while predictEnabled and myGen == predictGen do
                    pcall(refresh)
                    task.wait(1)
                end
            end)
        end,
    })
end
task.wait()
do
    local originalCanCollide = {}
    local noclipConnection = nil
    local moonConn = nil
    local noclipEnabled = false
    local moonwalkEnabled = false
    local PlayerFeatureSection = SettingsTab:AddSection("Player Utility")
    local NOCLIP_PARTS = {
        "HumanoidRootPart","Head","Torso","UpperTorso","LowerTorso",
        "LeftLeg","RightLeg","LeftUpperLeg","RightUpperLeg",
        "LeftLowerLeg","RightLowerLeg","LeftFoot","RightFoot",
        "LeftUpperArm","RightUpperArm","LeftLowerArm","RightLowerArm",
        "LeftHand","RightHand"
    }
    local function startNoclip()
        if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
        local char = LocalPlayer.Character
        if not char then return end
        originalCanCollide = {}
        for _, part in char:GetDescendants() do
            if part:IsA("BasePart") then
                originalCanCollide[part] = part.CanCollide
                part.CanCollide = false
            end
        end
        noclipConnection = RunService.Stepped:Connect(function()
            local c = LocalPlayer.Character
            if not c then return end
            if c:GetAttribute("IsCarried") then return end
            if c:GetAttribute("IsHooked") then return end
            if c:GetAttribute("IsStunned") then return end
            for _, name in ipairs(NOCLIP_PARTS) do
                local p = c:FindFirstChild(name)
                if p and p.CanCollide then p.CanCollide = false end
            end
        end)
    end
    PlayerFeatureSection:AddToggle({
        Title    = "No Clip",
        Default  = false,
        Callback = function(v)
            noclipEnabled = v
            if v then
                startNoclip()
            else
                if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
                local char = LocalPlayer.Character
                if char and next(originalCanCollide) then
                    for _, part in char:GetDescendants() do
                        if part:IsA("BasePart") then
                            local orig = originalCanCollide[part]
                            if orig ~= nil then part.CanCollide = orig end
                        end
                    end
                end
                originalCanCollide = {}
            end
        end,
    })
    local function startMoonwalk()
        if moonConn then moonConn:Disconnect(); moonConn = nil end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.AutoRotate = false end
        moonConn = RunService.RenderStepped:Connect(function()
            local c = LocalPlayer.Character
            if not c then return end
            if c:GetAttribute("IsCarried") then return end
            if c:GetAttribute("IsHooked") then return end
            if c:GetAttribute("IsStunned") then return end
            local hrp = c:FindFirstChild("HumanoidRootPart")
            if not hrp then return end
            local h = c:FindFirstChildOfClass("Humanoid")
            if h and h.AutoRotate then h.AutoRotate = false end
            local look = Workspace.CurrentCamera.CFrame.LookVector
            local flat = Vector3.new(look.X, 0, look.Z)
            if flat.Magnitude > 0.001 then
                hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat.Unit)
            end
        end)
    end
    PlayerFeatureSection:AddToggle({
        Title    = "Moonwalk (Body Follows Camera)",
        Default  = false,
        Callback = function(v)
            moonwalkEnabled = v
            if moonConn then moonConn:Disconnect(); moonConn = nil end
            if not v then
                local char = LocalPlayer.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum then hum.AutoRotate = true end
                return
            end
            startMoonwalk()
        end,
    })
    LocalPlayer.CharacterAdded:Connect(function(character)
        originalCanCollide = {}
        if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
        if moonConn then moonConn:Disconnect(); moonConn = nil end
        character:WaitForChild("HumanoidRootPart", 10)
        character:WaitForChild("Humanoid", 10)
        character:WaitForChild("CheckInterractable", 15)
        task.wait(0.5)
        if noclipEnabled then startNoclip() end
        if moonwalkEnabled then startMoonwalk() end
    end)
    local alwaysRunConn = nil
    local alwaysRunEnabled = false
    local isShiftSpoofed = false
    PlayerFeatureSection:AddToggle({
        Title    = "Always Run (PC)",
        Default  = false,
        Callback = function(v)
            alwaysRunEnabled = v
            local vim = game:GetService("VirtualInputManager")
            if alwaysRunConn then alwaysRunConn:Disconnect(); alwaysRunConn = nil end
            if v then
                alwaysRunConn = RunService.Heartbeat:Connect(function()
                    local c = LocalPlayer.Character
                    local hum = c and c:FindFirstChildOfClass("Humanoid")
                    if hum and hum.MoveDirection.Magnitude > 0 then
                        if not isShiftSpoofed then
                            isShiftSpoofed = true
                            vim:SendKeyEvent(true, Enum.KeyCode.LeftShift, false, game)
                        end
                    else
                        if isShiftSpoofed then
                            isShiftSpoofed = false
                            vim:SendKeyEvent(false, Enum.KeyCode.LeftShift, false, game)
                        end
                    end
                end)
            else
                if isShiftSpoofed then
                    isShiftSpoofed = false
                    vim:SendKeyEvent(false, Enum.KeyCode.LeftShift, false, game)
                end
            end
        end,
    })
    local SPD_CONFIG = {
        DEFAULT_SPEED = 16,
        BOOSTED_SPEED = 48,
    }
    local _spdLoopConn = nil
    PlayerFeatureSection:AddInput({
        Title = "Speed Boost Value",
        Default = tostring(SPD_CONFIG.BOOSTED_SPEED),
        Callback = function(text)
            local val = tonumber(text)
            if val then
                SPD_CONFIG.BOOSTED_SPEED = val
            end
        end
    })
    PlayerFeatureSection:AddToggle({
        Title    = "Speed Boost",
        Default  = false,
        Callback = function(v)
            if _spdLoopConn then _spdLoopConn:Disconnect(); _spdLoopConn = nil end
            if v then
                _spdLoopConn = RunService.RenderStepped:Connect(function()
                    local char = LocalPlayer.Character
                    if char then
                        local hum = char:FindFirstChildOfClass("Humanoid")
                        if hum and hum.WalkSpeed < SPD_CONFIG.BOOSTED_SPEED then
                            hum.WalkSpeed = SPD_CONFIG.BOOSTED_SPEED
                        end
                    end
                end)
            else
                local char = LocalPlayer.Character
                if char then
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if hum then
                        hum.WalkSpeed = SPD_CONFIG.DEFAULT_SPEED
                    end
                end
            end
        end,
    })
    local ZOOM_MAX = 500
    local unlimitedZoomEnabled = false
    local _zoomConns = {}
    local gameMaxZoom = LocalPlayer.CameraMaxZoomDistance
    local function zoomAllowed()
        local teamName = LocalPlayer.Team and string.lower(LocalPlayer.Team.Name) or ""
        return teamName == "survivors" or teamName == "survivor" or teamName == "spectator" or teamName == "lobby"
    end
    local cameraModule, lastCamScan = nil, 0
    local function getCameraController()
        if cameraModule and cameraModule.activeCameraController then return cameraModule.activeCameraController end
        if cameraModule then return nil end
        if tick() - lastCamScan < 2 then return nil end
        lastCamScan = tick()
        pcall(function()
            local pm = require(LocalPlayer.PlayerScripts:FindFirstChild("PlayerModule"))
            local cams = type(pm) == "table" and rawget(pm, "cameras")
            if type(cams) == "table" and rawget(cams, "activeCameraController") ~= nil then cameraModule = cams end
        end)
        if not cameraModule then cameraModule = gcFindTable({ "activeCameraController" }) end
        return cameraModule and cameraModule.activeCameraController
    end
    local function manualZoomNeeded()
        local char = LocalPlayer.Character
        local cam = workspace.CurrentCamera
        return char and char:FindFirstChild("SmoothCamera") and cam and cam.CameraType == Enum.CameraType.Custom
    end
    local function setZoomDistance(getNew)
        local ctrl = getCameraController()
        if not (ctrl and ctrl.GetCameraToSubjectDistance and ctrl.SetCameraToSubjectDistance) then return end
        local dist = ctrl:GetCameraToSubjectDistance()
        local newDist = math.clamp(getNew(dist), LocalPlayer.CameraMinZoomDistance, ZOOM_MAX)
        pcall(ctrl.SetCameraToSubjectDistance, ctrl, newDist)
    end
    PlayerFeatureSection:AddToggle({
        Title    = "Unlimited Zoom",
        Default  = false,
        Callback = function(v)
            local wasEnabled = unlimitedZoomEnabled
            unlimitedZoomEnabled = v
            for _, c in ipairs(_zoomConns) do c:Disconnect() end
            _zoomConns = {}
            if v then
                if LocalPlayer.CameraMaxZoomDistance ~= ZOOM_MAX then gameMaxZoom = LocalPlayer.CameraMaxZoomDistance end
                table.insert(_zoomConns, LocalPlayer:GetPropertyChangedSignal("CameraMaxZoomDistance"):Connect(function()
                    local cur = LocalPlayer.CameraMaxZoomDistance
                    if cur == ZOOM_MAX then return end
                    gameMaxZoom = cur
                    if zoomAllowed() then LocalPlayer.CameraMaxZoomDistance = ZOOM_MAX end
                end))
                if zoomAllowed() then LocalPlayer.CameraMaxZoomDistance = ZOOM_MAX end
                table.insert(_zoomConns, LocalPlayer:GetPropertyChangedSignal("Team"):Connect(function()
                    if zoomAllowed() then
                        LocalPlayer.CameraMaxZoomDistance = ZOOM_MAX
                    elseif LocalPlayer.CameraMaxZoomDistance == ZOOM_MAX then
                        LocalPlayer.CameraMaxZoomDistance = gameMaxZoom
                    end
                end))
                table.insert(_zoomConns, UserInputService.InputChanged:Connect(function(input, gpe)
                    if gpe or input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
                    if not (zoomAllowed() and manualZoomNeeded()) then return end
                    local z = input.Position.Z
                    setZoomDistance(function(d) return d - z * math.max(2, d * 0.2) end)
                end))
                local pinchBase = nil
                table.insert(_zoomConns, UserInputService.TouchPinch:Connect(function(_, scale, _, state, gpe)
                    if gpe or not (zoomAllowed() and manualZoomNeeded()) then pinchBase = nil return end
                    local ctrl = getCameraController()
                    if state == Enum.UserInputState.Begin or not pinchBase then
                        pinchBase = ctrl and ctrl.GetCameraToSubjectDistance and ctrl:GetCameraToSubjectDistance()
                    end
                    if pinchBase and scale > 0 then
                        local base = pinchBase
                        setZoomDistance(function() return base / scale end)
                    end
                    if state == Enum.UserInputState.End then pinchBase = nil end
                end))
            else
                if gameMaxZoom == ZOOM_MAX then
                    local char = LocalPlayer.Character
                    gameMaxZoom = (char and char:FindFirstChild("SmoothCamera")) and 6 or 30
                end
                if LocalPlayer.CameraMaxZoomDistance == ZOOM_MAX then
                    LocalPlayer.CameraMaxZoomDistance = gameMaxZoom
                end
                if wasEnabled then
                    task.spawn(setZoomDistance, function(d) return math.min(d, gameMaxZoom) end)
                end
            end
        end,
    })
end
task.wait()
do
    local fullBright = false
    local noFog      = false
    local visGen     = 0
    local FB_VALUES = {
        Brightness           = 2,
        Ambient              = Color3.fromRGB(255, 255, 255),
        OutdoorAmbient       = Color3.fromRGB(128, 128, 128),
        ExposureCompensation = 0,
        GlobalShadows        = false,
    }
    local FB_CLOCK = 14
    local fbSaved, ccSaved, fogSaved = {}, {}, {}
    local clockSaved = nil
    local function same(a, b)
        local ta = typeof(a)
        if ta ~= typeof(b) then return false end
        if ta == "number" then return math.abs(a - b) < 1e-3 end
        if ta == "Color3" then
            return math.abs(a.R - b.R) < 2e-3 and math.abs(a.G - b.G) < 2e-3 and math.abs(a.B - b.B) < 2e-3
        end
        return a == b
    end
    local function isMapColorCorrection(inst)
        return inst:IsA("ColorCorrectionEffect") and inst.Name:sub(1, 5) ~= "VDHit"
    end
    local function applyVisuals()
        if fullBright then
            for prop, value in pairs(FB_VALUES) do
                local cur = Lighting[prop]
                if not same(cur, value) then
                    fbSaved[prop] = cur
                    pcall(function() Lighting[prop] = value end)
                end
            end
            for _, child in ipairs(Lighting:GetChildren()) do
                if isMapColorCorrection(child) and child.Enabled then
                    ccSaved[child] = true
                    child.Enabled = false
                end
            end
        end
        if noFog then
            for _, child in ipairs(Lighting:GetChildren()) do
                if child:IsA("Atmosphere") and child.Density > 1e-3 then
                    fogSaved[child] = child.Density
                    child.Density = 0
                end
            end
        end
    end
    local function restoreFullBright()
        for prop, v in pairs(fbSaved) do pcall(function() Lighting[prop] = v end) end
        table.clear(fbSaved)
        if clockSaved ~= nil then
            pcall(function() Lighting.ClockTime = clockSaved end)
            clockSaved = nil
        end
        for cc in pairs(ccSaved) do
            if cc.Parent then pcall(function() cc.Enabled = true end) end
        end
        table.clear(ccSaved)
    end
    local function restoreNoFog()
        for atm, density in pairs(fogSaved) do
            if atm.Parent then pcall(function() atm.Density = density end) end
        end
        table.clear(fogSaved)
    end
    local function restartLoop()
        visGen = visGen + 1
        if not (fullBright or noFog) then return end
        local myGen = visGen
        task.spawn(function()
            while (fullBright or noFog) and myGen == visGen do
                pcall(applyVisuals)
                task.wait(0.5)
            end
        end)
    end
    local s = SettingsTab:AddSection("Visuals")
    s:AddToggle({
        Title    = "Full Bright",
        Default  = false,
        Callback = function(v)
            fullBright = v
            if v then
                if clockSaved == nil then
                    clockSaved = Lighting.ClockTime
                    pcall(function() Lighting.ClockTime = FB_CLOCK end)
                end
            else
                restoreFullBright()
            end
            restartLoop()
        end,
    })
    s:AddToggle({
        Title    = "No Fog",
        Default  = false,
        Callback = function(v)
            noFog = v
            if not v then restoreNoFog() end
            restartLoop()
        end,
    })
end
task.wait()
do
    local s = SettingsTab:AddSection("Performance")
    local WALK_BUDGET = 1200
    local perfWatchers = {}
    local perfAddConn = nil
    local function perfRefreshWatch()
        if next(perfWatchers) then
            if not perfAddConn then
                perfAddConn = Workspace.DescendantAdded:Connect(function(obj)
                    for _, fn in pairs(perfWatchers) do fn(obj) end
                end)
            end
        elseif perfAddConn then
            perfAddConn:Disconnect()
            perfAddConn = nil
        end
    end
    local function perfWatch(name, fn)
        perfWatchers[name] = fn
        perfRefreshWatch()
    end
    local charCache = setmetatable({}, { __mode = "k" })
    local function isCharacterModel(m)
        local v = charCache[m]
        if v == nil then
            v = m:FindFirstChildOfClass("Humanoid") ~= nil
            charCache[m] = v
        end
        return v
    end
    local function inCharacter(inst)
        local a = inst.Parent
        while a and a ~= Workspace do
            if a:IsA("Model") and isCharacterModel(a) then return true end
            a = a.Parent
        end
        return false
    end
    local function perfWalk(alive, visit, skipChars, budget)
        budget = budget or WALK_BUDGET
        task.spawn(function()
            local stack = { Workspace }
            local n = 0
            while #stack > 0 do
                if not alive() then return end
                local node = stack[#stack]
                stack[#stack] = nil
                for _, child in ipairs(node:GetChildren()) do
                    if not (skipChars and child:IsA("Model") and isCharacterModel(child)) then
                        pcall(visit, child)
                        stack[#stack + 1] = child
                    end
                    n = n + 1
                    if n % budget == 0 then
                        task.wait()
                        if not alive() then return end
                    end
                end
            end
        end)
    end
    local PARTICLE_CLASSES = { ParticleEmitter = true, Trail = true, Beam = true, Fire = true, Smoke = true, Sparkles = true }
    local ZERO_LIFE = NumberRange.new(0)
    local particlesOff = false
    local particleGen = 0
    local particleSaved = {}
    local function muteParticle(obj)
        local entry = particleSaved[obj]
        if not entry then
            entry = { enabled = obj.Enabled }
            if obj.ClassName == "ParticleEmitter" then entry.lifetime = obj.Lifetime end
            particleSaved[obj] = entry
        end
        if obj.Enabled then obj.Enabled = false end
        if entry.lifetime and obj.Lifetime.Max > 0 then obj.Lifetime = ZERO_LIFE end
    end
    local function stopParticles()
        particleGen = particleGen + 1
        perfWatch("particles", nil)
        for obj, entry in pairs(particleSaved) do
            if obj.Parent then
                pcall(function()
                    obj.Enabled = entry.enabled
                    if entry.lifetime then obj.Lifetime = entry.lifetime end
                end)
            end
        end
        particleSaved = {}
    end
    s:AddToggle({
        Title    = "Disable Particles",
        Default  = false,
        Callback = function(v)
            particlesOff = v
            stopParticles()
            if not v then return end
            local myGen = particleGen
            local function alive() return particlesOff and myGen == particleGen end
            perfWatch("particles", function(obj)
                if PARTICLE_CLASSES[obj.ClassName] then pcall(muteParticle, obj) end
            end)
            perfWalk(alive, function(obj)
                if PARTICLE_CLASSES[obj.ClassName] then muteParticle(obj) end
            end, false)
            task.spawn(function()
                local list = {}
                while alive() do
                    task.wait(3)
                    table.clear(list)
                    for obj in pairs(particleSaved) do list[#list + 1] = obj end
                    for i, obj in ipairs(list) do
                        if not alive() then break end
                        if not obj.Parent then
                            particleSaved[obj] = nil
                        elseif obj.Enabled or (obj.ClassName == "ParticleEmitter" and obj.Lifetime.Max > 0) then
                            pcall(muteParticle, obj)
                        end
                        if i % 400 == 0 then task.wait() end
                    end
                end
            end)
        end,
    })
    local lowGfx = false
    local gfxSaved, gfxConns = {}, {}
    local gfxQualityBefore, gfxSavedQualityBefore, gfxMeshLodBefore = nil, nil, nil
    local GFX_EFFECTS = { BloomEffect = true, DepthOfFieldEffect = true, SunRaysEffect = true, BlurEffect = true }
    local function gfxForce(inst, prop, value)
        gfxSaved[inst] = gfxSaved[inst] or {}
        if gfxSaved[inst][prop] == nil then gfxSaved[inst][prop] = inst[prop] end
        if inst[prop] ~= value then inst[prop] = value end
        table.insert(gfxConns, inst:GetPropertyChangedSignal(prop):Connect(function()
            if lowGfx and inst[prop] ~= value then
                gfxSaved[inst][prop] = inst[prop]
                inst[prop] = value
            end
        end))
    end
    local function gfxEffect(child)
        if GFX_EFFECTS[child.ClassName] and child.Name:sub(1, 5) ~= "VDHit" and not gfxSaved[child] then
            gfxForce(child, "Enabled", false)
        end
    end
    local function stopLowGfx()
        for _, c in ipairs(gfxConns) do c:Disconnect() end
        gfxConns = {}
        for inst, props in pairs(gfxSaved) do
            if inst.Parent then
                for prop, val in pairs(props) do pcall(function() inst[prop] = val end) end
            end
        end
        gfxSaved = {}
        if gfxQualityBefore then
            pcall(function() settings().Rendering.QualityLevel = gfxQualityBefore end)
            gfxQualityBefore = nil
        end
        if gfxSavedQualityBefore then
            pcall(function() UserSettings():GetService("UserGameSettings").SavedQualityLevel = gfxSavedQualityBefore end)
            gfxSavedQualityBefore = nil
        end
        if gfxMeshLodBefore then
            pcall(function() settings().Rendering.MeshPartDetailLevel = gfxMeshLodBefore end)
            gfxMeshLodBefore = nil
        end
    end
    s:AddToggle({
        Title    = "Lower Graphics",
        Default  = false,
        Callback = function(v)
            lowGfx = v
            stopLowGfx()
            if not v then return end
            pcall(function()
                local ugs = UserSettings():GetService("UserGameSettings")
                gfxSavedQualityBefore = ugs.SavedQualityLevel
                ugs.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1
            end)
            pcall(function()
                gfxQualityBefore = settings().Rendering.QualityLevel
                settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
            end)
            pcall(function()
                gfxMeshLodBefore = settings().Rendering.MeshPartDetailLevel
                settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
            end)
            pcall(gfxForce, Lighting, "EnvironmentDiffuseScale", 0)
            pcall(gfxForce, Lighting, "EnvironmentSpecularScale", 0)
            pcall(gfxForce, Workspace.Terrain, "Decoration", false)
            pcall(gfxForce, Workspace.Terrain, "WaterReflectance", 0)
            pcall(gfxForce, Workspace.Terrain, "WaterWaveSize", 0)
            for _, child in ipairs(Lighting:GetChildren()) do gfxEffect(child) end
            table.insert(gfxConns, Lighting.ChildAdded:Connect(function(child)
                if lowGfx then gfxEffect(child) end
            end))
        end,
    })
    local texOff = false
    local texGen = 0
    local texSaved = {}
    local texSA = {}
    local KEEP_MATERIALS = {
        [Enum.Material.Neon] = true, [Enum.Material.Glass] = true,
        [Enum.Material.ForceField] = true, [Enum.Material.SmoothPlastic] = true,
    }
    local function stripTexture(inst)
        if texSaved[inst] ~= nil or texSA[inst] ~= nil then return end
        local cls = inst.ClassName
        if cls == "Decal" or cls == "Texture" then
            if inst.Transparency < 1 then
                texSaved[inst] = inst.Transparency
                inst.Transparency = 1
            end
        elseif cls == "SurfaceAppearance" then
            if inst.Parent then
                texSA[inst] = inst.Parent
                inst.Parent = nil
            end
        elseif inst:IsA("BasePart") then
            local entry = nil
            if not KEEP_MATERIALS[inst.Material] then
                entry = { material = inst.Material }
                inst.Material = Enum.Material.SmoothPlastic
            end
            if cls == "MeshPart" and inst.TextureID ~= "" then
                entry = entry or {}
                entry.texture = inst.TextureID
                inst.TextureID = ""
            end
            if entry then texSaved[inst] = entry end
        end
    end
    local function restoreTextures()
        texGen = texGen + 1
        perfWatch("textures", nil)
        for inst, v in pairs(texSaved) do
            if inst.Parent then
                pcall(function()
                    if type(v) == "number" then
                        inst.Transparency = v
                    else
                        if v.material then inst.Material = v.material end
                        if v.texture then inst.TextureID = v.texture end
                    end
                end)
            end
        end
        for sa, parent in pairs(texSA) do
            if parent and parent.Parent then pcall(function() sa.Parent = parent end) end
        end
        texSaved = {}
        texSA = {}
    end
    local TEX_CLASSES = { Decal = true, Texture = true, SurfaceAppearance = true }
    s:AddToggle({
        Title    = "Remove Textures",
        Default  = false,
        Callback = function(v)
            texOff = v
            restoreTextures()
            if not v then return end
            local myGen = texGen
            local function alive() return texOff and myGen == texGen end
            perfWatch("textures", function(obj)
                if TEX_CLASSES[obj.ClassName] or obj:IsA("BasePart") then
                    task.defer(function()
                        if alive() and obj.Parent and not inCharacter(obj) then pcall(stripTexture, obj) end
                    end)
                end
            end)
            perfWalk(alive, stripTexture, true, 250)
            task.spawn(function()
                while alive() do
                    task.wait(15)
                    for inst in pairs(texSaved) do
                        if not inst.Parent then texSaved[inst] = nil end
                    end
                end
            end)
        end,
    })
    local noShadows = false
    local shadowGen = 0
    local shadowSaved, shadowConn = nil, nil
    local lightSaved = {}
    local function muteLight(obj)
        if obj:IsA("Light") and obj.Shadows then
            lightSaved[obj] = true
            obj.Shadows = false
        end
    end
    s:AddToggle({
        Title    = "Disable Shadows",
        Default  = false,
        Callback = function(v)
            noShadows = v
            shadowGen = shadowGen + 1
            perfWatch("shadows", nil)
            if shadowConn then
                shadowConn:Disconnect()
                shadowConn = nil
            end
            for light in pairs(lightSaved) do
                if light.Parent then pcall(function() light.Shadows = true end) end
            end
            lightSaved = {}
            if v then
                shadowSaved = Lighting.GlobalShadows
                Lighting.GlobalShadows = false
                shadowConn = Lighting:GetPropertyChangedSignal("GlobalShadows"):Connect(function()
                    if noShadows and Lighting.GlobalShadows then
                        shadowSaved = true
                        Lighting.GlobalShadows = false
                    end
                end)
                local myGen = shadowGen
                perfWatch("shadows", function(obj)
                    if obj:IsA("Light") then
                        task.defer(function()
                            if noShadows and myGen == shadowGen then pcall(muteLight, obj) end
                        end)
                    end
                end)
                perfWalk(function() return noShadows and myGen == shadowGen end, muteLight, false)
            elseif shadowSaved ~= nil then
                Lighting.GlobalShadows = shadowSaved
                shadowSaved = nil
            end
        end,
    })
    local fpsCapEnabled = false
    local fpsCapValue   = 0
    local fpsCapBefore  = nil
    local function fpsCapText(n)
        return n == 0 and "tanpa batas" or (tostring(n) .. " FPS")
    end
    local function effectiveCap(n)
        if n == 0 and UserInputService.TouchEnabled then return 120 end
        return n
    end
    s:AddToggle({
        Title    = "FPS Unlocker",
        Default  = false,
        Callback = function(v)
            fpsCapEnabled = v
            if not setfpscap then
                Notify("FPS Unlocker", "setfpscap tidak didukung executor ini")
                return
            end
            if v then
                if fpsCapBefore == nil then
                    fpsCapBefore = (getfpscap and getfpscap()) or 60
                end
                setfpscap(effectiveCap(fpsCapValue))
                Notify("FPS Unlocker", "FPS: " .. fpsCapText(effectiveCap(fpsCapValue)))
            elseif fpsCapBefore ~= nil then
                setfpscap(fpsCapBefore)
                Notify("FPS Unlocker", "FPS kembali ke " .. fpsCapText(fpsCapBefore >= 10000 and 0 or fpsCapBefore))
                fpsCapBefore = nil
            end
        end,
    })
    s:AddDropdown({
        Title    = "FPS Cap Value",
        Default  = "60",
        Options  = {"60", "90", "120", "144", "165", "180", "240", "Unlimited"},
        Callback = function(v)
            local n = v == "Unlimited" and 0 or tonumber(v)
            if not n then return end
            fpsCapValue = n
            if fpsCapEnabled and setfpscap then
                setfpscap(effectiveCap(n))
                Notify("FPS Unlocker", "FPS: " .. fpsCapText(effectiveCap(n)))
            end
        end,
    })
    local fpsGen = 0
    local fpsFrameConn = nil
    local fpsGuiConns = {}
    local function clearFpsGui()
        for _, c in ipairs(fpsGuiConns) do c:Disconnect() end
        fpsGuiConns = {}
        local existing = LocalPlayer.PlayerGui:FindFirstChild("VD_FPS")
        if existing then existing:Destroy() end
    end
    local function buildFpsGui()
        clearFpsGui()
        local sg = Instance.new("ScreenGui")
        sg.Name           = "VD_FPS"
        sg.ResetOnSpawn   = false
        sg.DisplayOrder   = 999999
        sg.IgnoreGuiInset = true
        sg.Parent         = LocalPlayer.PlayerGui
        local container = Instance.new("Frame")
        container.Size                   = UDim2.new(0, 0, 0, 30)
        container.Position               = UDim2.new(0.5, 0, 0, 14)
        container.AnchorPoint            = Vector2.new(0.5, 0)
        container.AutomaticSize          = Enum.AutomaticSize.X
        container.BackgroundColor3       = Color3.fromRGB(18, 8, 2)
        container.BackgroundTransparency = 0.45
        container.BorderSizePixel        = 0
        container.Parent                 = sg
        Instance.new("UICorner", container).CornerRadius = UDim.new(1, 0)
        local grad = Instance.new("UIGradient")
        grad.Color = ColorSequence.new{
            ColorSequenceKeypoint.new(0,    Color3.fromRGB(8,  4,  1)),
            ColorSequenceKeypoint.new(0.25, Color3.fromRGB(30, 12, 2)),
            ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(70, 28, 4)),
            ColorSequenceKeypoint.new(0.75, Color3.fromRGB(30, 12, 2)),
            ColorSequenceKeypoint.new(1,    Color3.fromRGB(8,  4,  1)),
        }
        grad.Parent = container
        local padding = Instance.new("UIPadding")
        padding.PaddingLeft  = UDim.new(0, 14)
        padding.PaddingRight = UDim.new(0, 14)
        padding.Parent       = container
        local shine = Instance.new("Frame")
        shine.Size                   = UDim2.new(0.7, 0, 0, 1)
        shine.Position               = UDim2.new(0.15, 0, 0, 1)
        shine.BackgroundColor3       = Color3.fromRGB(255, 160, 60)
        shine.BackgroundTransparency = 0.5
        shine.BorderSizePixel        = 0
        shine.Parent                 = container
        Instance.new("UICorner", shine).CornerRadius = UDim.new(1, 0)
        local shineGrad = Instance.new("UIGradient")
        shineGrad.Transparency = NumberSequence.new{
            NumberSequenceKeypoint.new(0,   1),
            NumberSequenceKeypoint.new(0.2, 0.3),
            NumberSequenceKeypoint.new(0.5, 0.2),
            NumberSequenceKeypoint.new(0.8, 0.3),
            NumberSequenceKeypoint.new(1,   1),
        }
        shineGrad.Parent = shine
        local lbl = Instance.new("TextLabel")
        lbl.Size                   = UDim2.new(0, 0, 1, 0)
        lbl.AutomaticSize          = Enum.AutomaticSize.X
        lbl.BackgroundTransparency = 1
        lbl.Text                   = "<b>...</b>"
        lbl.TextColor3             = Color3.fromRGB(210, 150, 80)
        lbl.TextSize               = 11
        lbl.Font                   = Enum.Font.GothamBold
        lbl.TextXAlignment         = Enum.TextXAlignment.Center
        lbl.RichText               = true
        lbl.Parent                 = container
        table.insert(fpsGuiConns, container.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1
                and input.UserInputType ~= Enum.UserInputType.Touch then return end
            local startPos, startCont = input.Position, container.Position
            local moveConn, endConn
            moveConn = UserInputService.InputChanged:Connect(function(mv)
                if mv.UserInputType == Enum.UserInputType.MouseMovement or mv == input then
                    local delta = mv.Position - startPos
                    container.Position = UDim2.new(startCont.X.Scale, startCont.X.Offset + delta.X,
                        startCont.Y.Scale, startCont.Y.Offset + delta.Y)
                end
            end)
            endConn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    moveConn:Disconnect()
                    endConn:Disconnect()
                end
            end)
            table.insert(fpsGuiConns, moveConn)
            table.insert(fpsGuiConns, endConn)
        end))
        return lbl
    end
    local FPS_GOOD = { 80, 255, 140 }
    local FPS_WARN = { 255, 220, 90 }
    local FPS_BAD  = { 255, 90, 90 }
    local function tag(c) return string.format('<font color="rgb(%d,%d,%d)">', c[1], c[2], c[3]) end
    local SEP = '<font color="rgb(90,40,10)"> · </font>'
    s:AddToggle({
        Title    = "FPS Counter",
        Default  = false,
        Callback = function(v)
            fpsGen = fpsGen + 1
            if fpsFrameConn then fpsFrameConn:Disconnect() fpsFrameConn = nil end
            clearFpsGui()
            if not v then return end
            local myGen = fpsGen
            local frames = 0
            fpsFrameConn = RunService.Heartbeat:Connect(function() frames = frames + 1 end)
            local dataPing = nil
            pcall(function() dataPing = game:GetService("Stats").Network.ServerStatsItem["Data Ping"] end)
            task.spawn(function()
                local lbl = buildFpsGui()
                local last, lastText, pingMs, pingT = os.clock(), "", 0, 0
                while myGen == fpsGen do
                    task.wait(0.5)
                    if myGen ~= fpsGen then break end
                    if not (lbl and lbl.Parent) then lbl = buildFpsGui() end
                    local now = os.clock()
                    local fps = math.floor(frames / math.max(now - last, 1e-3) + 0.5)
                    frames, last = 0, now
                    if now - pingT >= 1 then
                        pingT = now
                        pcall(function()
                            pingMs = math.floor(dataPing and dataPing:GetValue() or LocalPlayer:GetNetworkPing() * 1000)
                        end)
                    end
                    local text = string.format("%s%d fps</font>%s%s%d ms</font>",
                        tag(fps >= 50 and FPS_GOOD or (fps >= 30 and FPS_WARN or FPS_BAD)), fps, SEP,
                        tag(pingMs <= 100 and FPS_GOOD or (pingMs <= 200 and FPS_WARN or FPS_BAD)), pingMs)
                    if text ~= lastText then
                        lastText = text
                        lbl.Text = text
                    end
                end
            end)
        end,
    })
end
task.wait()
do
    local stayActiveEnabled = false
    local stayActiveThread = nil
    local idledConn = nil
    local VirtualUser = game:GetService("VirtualUser")
    local function pokeActive()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(), workspace.CurrentCamera.CFrame)
        end)
    end
    local function onIdled() pokeActive() end
    local function setIdledHandlers(enabled)
        if type(getconnections) ~= "function" then return end
        pcall(function()
            for _, c in ipairs(getconnections(LocalPlayer.Idled)) do
                if c.Function ~= onIdled and c.Enabled ~= enabled then
                    pcall(function() if enabled then c:Enable() else c:Disable() end end)
                end
            end
        end)
    end
    local s = SettingsTab:AddSection("Anti AFK")
    s:AddToggle({
        Title    = "Stay Active (Anti AFK)",
        Default  = true,
        Callback = function(v)
            if v == stayActiveEnabled then return end
            stayActiveEnabled = v
            if stayActiveThread then pcall(task.cancel, stayActiveThread) stayActiveThread = nil end
            if idledConn then idledConn:Disconnect() idledConn = nil end
            if v then
                idledConn = LocalPlayer.Idled:Connect(onIdled)
                stayActiveThread = task.spawn(function()
                    while stayActiveEnabled do
                        setIdledHandlers(false)
                        task.wait(30)
                    end
                end)
            else
                setIdledHandlers(true)
            end
        end,
    })
end
task.wait()
do
    local PLATFORM_LOBBY_GUI = { PC = "Spectatot", Mobile = "Spectatot-mob", Console = "Spectatot-con" }
    local platformChoice = "Mobile"
    local platformSpoof = false
    local platformGuard = nil
    local guardPending, lastGuardApply = false, 0
    local function realPlatform()
        if UserInputService.GamepadEnabled then return "Console" end
        if UserInputService.TouchEnabled then return "Mobile" end
        return "PC"
    end
    local function applyPlatform(p)
        LocalPlayer:SetAttribute("platform", p)
        local remote = ReplicatedStorage:FindFirstChild("Remotes")
        remote = remote and remote:FindFirstChild("platform")
        if remote then pcall(function() remote:FireServer(p) end) end
        if LocalPlayer.Team and LocalPlayer.Team.Name == "Spectator" then
            local spec = ReplicatedStorage:FindFirstChild("Spectator")
            local tpl = spec and spec:FindFirstChild(PLATFORM_LOBBY_GUI[p] or "Spectatot")
            local pg = LocalPlayer:FindFirstChild("PlayerGui")
            if tpl and pg then
                local old = pg:FindFirstChild("Spectator")
                local tagP = old and old:GetAttribute("LynxPlatform")
                if not (old and (tagP == p or (tagP == nil and p == realPlatform()))) then
                    if old then old:Destroy() end
                    local g = tpl:Clone()
                    g.Name = "Spectator"
                    g:SetAttribute("LynxPlatform", p)
                    g.Parent = pg
                    g.Enabled = true
                end
            end
        end
    end
    local platSec = SettingsTab:AddSection("Switch Platform")
    platSec:AddDropdown({
        Title    = "Platform",
        Options  = { "PC", "Mobile", "Console" },
        Default  = "Mobile",
        Callback = function(v)
            if not PLATFORM_LOBBY_GUI[v] then return end
            platformChoice = v
            if platformSpoof then applyPlatform(v) end
            if _G.LynxRefreshTouchBridge then _G.LynxRefreshTouchBridge() end
        end,
    })
    platSec:AddToggle({
        Title    = "Enable Switch Platform",
        Default  = false,
        Callback = function(v)
            local wasOn = platformSpoof
            platformSpoof = v
            if platformGuard then platformGuard:Disconnect() platformGuard = nil end
            if not v and not wasOn then return end
            if v then
                platformGuard = LocalPlayer:GetAttributeChangedSignal("platform"):Connect(function()
                    if not (platformSpoof and LocalPlayer:GetAttribute("platform") ~= platformChoice) then return end
                    if guardPending then return end
                    guardPending = true
                    task.delay(math.max(0.05, 0.5 - (tick() - lastGuardApply)), function()
                        guardPending = false
                        lastGuardApply = tick()
                        if platformSpoof and LocalPlayer:GetAttribute("platform") ~= platformChoice then
                            applyPlatform(platformChoice)
                        end
                    end)
                end)
                applyPlatform(platformChoice)
                Notify("Switch Platform", "Platform: " .. platformChoice .. " (GUI match berubah di match berikutnya).")
            else
                applyPlatform(realPlatform())
                Notify("Switch Platform", "Platform kembali ke " .. realPlatform() .. ".")
            end
            if _G.LynxRefreshTouchBridge then _G.LynxRefreshTouchBridge() end
        end,
    })
    local bridgeConns = {}
    local bridgeTouch = nil
    local bridgeHandler, bridgeBtn = nil, nil
    local function fnHasUpvalueNamed(f, name)
        local ok, ups = pcall(debug.getupvalues, f)
        if not ok then return false end
        for _, val in pairs(ups) do
            if type(val) == "function" then
                local okN, n = pcall(debug.info, val, "n")
                if okN and n == name then return true end
            end
        end
        return false
    end
    local function getAimMobButton()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local mob = pg and pg:FindFirstChild("Survivor-mob")
        local controls = mob and mob.Enabled and mob:FindFirstChild("Controls")
        local b = controls and controls:FindFirstChild("Gui-mob")
        if b and b:IsA("GuiObject") and b.Visible then return b end
        return nil
    end
    local function getTouchHandler(b)
        if bridgeBtn == b and bridgeHandler then return bridgeHandler end
        if type(filtergc) ~= "function" then return nil end
        local ok, list = pcall(filtergc, "function", { Upvalues = { b } }, false)
        for _, f in ipairs(ok and list or {}) do
            if fnHasUpvalueNamed(f, "releaseAim") and fnHasUpvalueNamed(f, "shootNow") then
                bridgeBtn, bridgeHandler = b, f
                return f
            end
        end
        return nil
    end
    local function insideAimCircle(b, pos)
        local ap, as = b.AbsolutePosition, b.AbsoluteSize
        local r = math.min(as.X, as.Y) / 2 * 0.8
        local dx, dy = pos.X - (ap.X + as.X / 2), pos.Y - (ap.Y + as.Y / 2)
        return dx * dx + dy * dy <= r * r
    end
    local function stopTouchBridge()
        for _, c in ipairs(bridgeConns) do pcall(function() c:Disconnect() end) end
        bridgeConns = {}
        local t = bridgeTouch
        bridgeTouch = nil
        if t and t.ended then
            t.fake.UserInputState = Enum.UserInputState.End
            pcall(t.ended, t.fake)
        end
    end
    local function startTouchBridge()
        stopTouchBridge()
        table.insert(bridgeConns, UserInputService.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 or bridgeTouch then return end
            local b = getAimMobButton()
            if not b or not insideAimCircle(b, input.Position) then return end
            local handler = getTouchHandler(b)
            if not handler then return end
            local fake = {
                UserInputType = Enum.UserInputType.Touch,
                UserInputState = Enum.UserInputState.Begin,
                Position = input.Position,
                Delta = Vector3.zero,
                KeyCode = Enum.KeyCode.Unknown,
            }
            if not pcall(handler, fake) then return end
            local changed, ended = nil, nil
            local ok, list = pcall(filtergc, "function", { Upvalues = { fake } }, false)
            for _, f in ipairs(ok and list or {}) do
                if fnHasUpvalueNamed(f, "releaseAim") then ended = f else changed = changed or f end
            end
            if ended then bridgeTouch = { fake = fake, changed = changed, ended = ended } end
        end))
        table.insert(bridgeConns, UserInputService.InputChanged:Connect(function(input)
            local t = bridgeTouch
            if not t or input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
            t.fake.Position = input.Position
            t.fake.UserInputState = Enum.UserInputState.Change
            if t.changed then pcall(t.changed, t.fake) end
        end))
        table.insert(bridgeConns, UserInputService.InputEnded:Connect(function(input)
            local t = bridgeTouch
            if not t or input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
            bridgeTouch = nil
            t.fake.Position = input.Position
            t.fake.UserInputState = Enum.UserInputState.End
            pcall(t.ended, t.fake)
        end))
    end
    _G.LynxRefreshTouchBridge = function()
        if platformSpoof and platformChoice == "Mobile" and not UserInputService.TouchEnabled then
            startTouchBridge()
        else
            stopTouchBridge()
        end
    end
    local unlockMouseEnabled = false
    local unlockMouseConn = nil
    local function inMatch()
        local team = LocalPlayer.Team
        return team ~= nil and team.Name ~= "Spectator"
    end
    platSec:AddToggle({
        Title    = "Unlock Mouse (Disable Shiftlock)",
        Default  = false,
        Callback = function(v)
            unlockMouseEnabled = v
            if unlockMouseConn then unlockMouseConn:Disconnect() unlockMouseConn = nil end
            if v then
                unlockMouseConn = RunService.RenderStepped:Connect(function()
                    if not inMatch() then return end
                    if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
                        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                    end
                    if not UserInputService.MouseIconEnabled then
                        UserInputService.MouseIconEnabled = true
                    end
                end)
                Notify("Unlock Mouse", "Shiftlock dimatikan di match. Tahan klik kanan untuk memutar kamera.")
            elseif inMatch() then
                UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
                UserInputService.MouseIconEnabled = false
            end
        end,
    })
end
task.wait()
do
    local ServerSection = SettingsTab:AddSection("Server")
    ServerSection:AddButton({
        Title    = "Rejoin Server",
        Callback = function()
            pcall(function()
                game:GetService("TeleportService"):Teleport(game.PlaceId, LocalPlayer)
            end)
        end,
    })
    ServerSection:AddButton({
        Title    = "Serverhop (Find Small Server)",
        Callback = function()
            local TeleportService = game:GetService("TeleportService")
            local HttpService     = game:GetService("HttpService")
            local placeId         = game.PlaceId
            local currentJobId    = game.JobId
            Notify("Serverhop", "Finding a safe small server... (Don't move)")
            task.spawn(function()
                local foundJobId = nil
                local cursor = nil
                repeat
                    local ok, result = pcall(function()
                        local url = string.format(
                            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
                            placeId,
                            cursor and ("&cursor=" .. cursor) or ""
                        )
                        return HttpService:JSONDecode(game:HttpGet(url))
                    end)
                    if not ok or type(result) ~= "table" or not result.data then
                        ok, result = pcall(function()
                            local url = string.format(
                                "https://games.roproxy.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
                                placeId,
                                cursor and ("&cursor=" .. cursor) or ""
                            )
                            return HttpService:JSONDecode(game:HttpGet(url))
                        end)
                        if not ok or type(result) ~= "table" or not result.data then break end
                    end
                    for _, server in ipairs(result.data) do
                        if server.id ~= currentJobId and server.playing > 0 and server.playing < server.maxPlayers then
                            foundJobId = server.id
                            break
                        end
                    end
                    cursor = result.nextPageCursor
                until foundJobId or not cursor
                pcall(function()
                    if foundJobId then
                        Notify("Serverhop", "Small server found! Teleporting...")
                        task.wait(1)
                        TeleportService:TeleportToPlaceInstance(placeId, foundJobId, LocalPlayer)
                    else
                        Notify("Serverhop", "Failed to find a small server, joining a random server...")
                        task.wait(1)
                        TeleportService:Teleport(placeId, LocalPlayer)
                    end
                end)
            end)
        end,
    })
end
task.wait()
do
    local hideStatsSec = SettingsTab:AddSection("Hide Stats (Spoof)")
    local spoofEnabled = false
    local hideOthers = false
    _G.spoofAvatarEnabled = false
    _G.spoofAvatarId = "rbxassetid://104332967321169"
    local spoofName = LocalPlayer.Name
    local spoofAvatar, spoofColor = _G.spoofAvatarId, Color3.fromRGB(255, 140, 0)
    local myUserId = tostring(LocalPlayer.UserId)
    local spoofLevel = LocalPlayer:GetAttribute("Level") or 100
    local spoofScrews = LocalPlayer:GetAttribute("Screws") or 9999
    local spoofGears = LocalPlayer:GetAttribute("Gears") or 9999
    local nameRules = {}
    local otherAlias, otherCount = {}, 0
    local function namePattern(name)
        local pat = name:gsub("%W", "%%%0"):gsub("%a", function(c)
            return "[" .. c:lower() .. c:upper() .. "]"
        end)
        if name:sub(1, 1):match("[%w_]") then pat = "%f[%w_]" .. pat end
        if name:sub(-1):match("[%w_]") then pat = pat .. "%f[^%w_]" end
        return pat
    end
    local function rebuildNameRules()
        local list = {}
        local function add(name, repl)
            if type(name) == "string" and #name >= 2 and repl ~= "" and name ~= repl then
                list[#list + 1] = { pat = namePattern(name), repl = repl:gsub("%%", "%%%%"), len = #name }
            end
        end
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl == LocalPlayer then
                add(pl.Name, spoofName)
                add(pl.DisplayName, spoofName)
            elseif hideOthers then
                if not otherAlias[pl.UserId] then
                    otherCount = otherCount + 1
                    otherAlias[pl.UserId] = "Player " .. otherCount
                end
                add(pl.Name, otherAlias[pl.UserId])
                add(pl.DisplayName, otherAlias[pl.UserId])
            end
        end
        table.sort(list, function(a, b) return a.len > b.len end)
        nameRules = list
    end
    local function spoofString(s)
        if type(s) ~= "string" or s == "" then return s end
        for _, r in ipairs(nameRules) do s = s:gsub(r.pat, r.repl) end
        return s
    end
    local function thumbOwner(img)
        if type(img) ~= "string" or not img:find("type=Avatar", 1, true) then return nil end
        return img:match("[?&]id=(%d+)")
    end
    local entries = {}
    local trackConns = {}
    local sweepThread = nil
    local function apply(e)
        local obj, prop = e.obj, e.prop
        local ok, cur = pcall(function() return obj[prop] end)
        if not ok then return end
        if e.written == nil or cur ~= e.written then e.orig = cur end
        local want = nil
        if spoofEnabled then want = e.rule(e.orig) end
        if want == nil or want == e.orig then
            local mine = e.written ~= nil and cur == e.written
            e.written = nil
            if mine then pcall(function() obj[prop] = e.orig end) end
        else
            e.written = want
            if cur ~= want then pcall(function() obj[prop] = want end) end
        end
        if e.after then e.after() end
    end
    local function track(obj, prop, rule, after)
        local props = entries[obj]
        if not props then
            props = {}
            entries[obj] = props
        end
        if props[prop] then return props[prop] end
        local e = { obj = obj, prop = prop, rule = rule, after = after }
        props[prop] = e
        e.conn = obj:GetPropertyChangedSignal(prop):Connect(function() apply(e) end)
        apply(e)
        return e
    end
    local function refreshAll()
        for _, props in pairs(entries) do
            for _, e in pairs(props) do apply(e) end
        end
    end
    local function textRule(orig) return spoofString(orig) end
    local function imageRule(orig)
        local owner = thumbOwner(orig)
        if owner and (owner == myUserId or hideOthers) then return spoofAvatar end
    end
    local TEXT_CLASSES = { TextLabel = true, TextButton = true }
    local IMAGE_CLASSES = { ImageLabel = true, ImageButton = true }
    local function trackObject(obj)
        local cls = obj.ClassName
        if TEXT_CLASSES[cls] then
            track(obj, "Text", textRule)
        elseif IMAGE_CLASSES[cls] then
            local imgEntry
            imgEntry = track(obj, "Image", imageRule, function()
                if imgEntry and (imgEntry.written ~= nil or (entries[obj] and entries[obj].ImageColor3)) then
                    local ce = track(obj, "ImageColor3", function()
                        if imgEntry.written ~= nil then return spoofColor end
                    end)
                    apply(ce)
                end
            end)
            imgEntry.after()
        elseif cls == "Humanoid" then
            track(obj, "DisplayName", textRule)
        end
    end
    local function watchTree(root, filter)
        for _, d in ipairs(root:GetDescendants()) do
            if filter(d) then pcall(trackObject, d) end
        end
        table.insert(trackConns, root.DescendantAdded:Connect(function(d)
            if filter(d) then pcall(trackObject, d) end
        end))
    end
    local function guiFilter(d)
        local cls = d.ClassName
        return TEXT_CLASSES[cls] or IMAGE_CLASSES[cls]
    end
    local function worldFilter(d)
        local cls = d.ClassName
        return TEXT_CLASSES[cls] or cls == "Humanoid"
    end
    local function stopTracking()
        for _, c in ipairs(trackConns) do c:Disconnect() end
        trackConns = {}
        if sweepThread then pcall(task.cancel, sweepThread) sweepThread = nil end
        for _, props in pairs(entries) do
            for _, e in pairs(props) do e.conn:Disconnect() end
        end
        entries = {}
    end
    local function startTracking()
        stopTracking()
        pcall(watchTree, LocalPlayer:WaitForChild("PlayerGui"), guiFilter)
        pcall(watchTree, game:GetService("CoreGui"), guiFilter)
        pcall(watchTree, Workspace, worldFilter)
        table.insert(trackConns, Players.PlayerAdded:Connect(function()
            rebuildNameRules()
            refreshAll()
        end))
        sweepThread = task.spawn(function()
            while spoofEnabled do
                task.wait(15)
                for obj, props in pairs(entries) do
                    if not obj.Parent then
                        for _, e in pairs(props) do e.conn:Disconnect() end
                        entries[obj] = nil
                    end
                end
            end
        end)
    end
    local STAT_GETTERS = {
        Level  = function() return spoofLevel end,
        Screws = function() return spoofScrews end,
        Gears  = function() return spoofGears end,
    }
    local statReal = {}
    _G.LynxRealStat = function(attr)
        if spoofEnabled and statReal[attr] ~= nil then return statReal[attr] end
        return LocalPlayer:GetAttribute(attr)
    end
    local statConn = nil
    local function applyStats()
        for attr, get in pairs(STAT_GETTERS) do
            local cur = LocalPlayer:GetAttribute(attr)
            if cur ~= nil then
                if statReal[attr] == nil then statReal[attr] = cur end
                if cur ~= get() then LocalPlayer:SetAttribute(attr, get()) end
            end
        end
    end
    local function startStats()
        statReal = {}
        applyStats()
        statConn = LocalPlayer.AttributeChanged:Connect(function(attr)
            local get = STAT_GETTERS[attr]
            if not (spoofEnabled and get) then return end
            local v = LocalPlayer:GetAttribute(attr)
            if v ~= get() then
                statReal[attr] = v
                LocalPlayer:SetAttribute(attr, get())
            end
        end)
    end
    local function stopStats()
        if statConn then statConn:Disconnect() statConn = nil end
        for attr, v in pairs(statReal) do LocalPlayer:SetAttribute(attr, v) end
        statReal = {}
    end
    local chatHooked = false
    local function hookChat()
        if chatHooked then return end
        chatHooked = true
        pcall(function()
            local tcs = game:GetService("TextChatService")
            if tcs.ChatVersion ~= Enum.ChatVersion.TextChatService then return end
            local oldOnIncoming = tcs.OnIncomingMessage
            tcs.OnIncomingMessage = function(msg)
                local props = Instance.new("TextChatMessageProperties")
                if oldOnIncoming then
                    local s, r = pcall(oldOnIncoming, msg)
                    if s and r then props = r end
                end
                if spoofEnabled and msg.TextSource then
                    local prefix = props.PrefixText ~= "" and props.PrefixText or msg.PrefixText
                    local spoofed = spoofString(prefix)
                    if spoofed ~= prefix then props.PrefixText = spoofed end
                end
                return props
            end
        end)
    end
    hideStatsSec:AddToggle({
        Title    = "Enable Spoof Stats & Streamer Mode",
        Default  = false,
        Callback = function(v)
            if v == spoofEnabled then return end
            spoofEnabled = v
            _G.spoofAvatarEnabled = v
            _G.LynxSpoofEnabled = v
            _G.LynxSpoofName = spoofName
            if v then
                rebuildNameRules()
                hookChat()
                startTracking()
                startStats()
            else
                refreshAll()
                stopTracking()
                stopStats()
            end
        end,
    })
    hideStatsSec:AddToggle({
        Title    = "Hide Other Players (Name & Avatar)",
        Default  = false,
        Callback = function(v)
            hideOthers = v
            rebuildNameRules()
            refreshAll()
        end,
    })
    hideStatsSec:AddInput({
        Title    = "Spoof Username",
        Default  = spoofName,
        Callback = function(v)
            if v and v ~= "" then
                spoofName = v
                _G.LynxSpoofName = v
                rebuildNameRules()
                refreshAll()
            end
        end,
    })
    hideStatsSec:AddInput({
        Title    = "Spoof Level",
        Default  = tostring(spoofLevel),
        Callback = function(v)
            local n = tonumber(v)
            if n then
                spoofLevel = n
                if spoofEnabled then applyStats() end
            end
        end,
    })
    hideStatsSec:AddInput({
        Title    = "Spoof Screws",
        Default  = tostring(spoofScrews),
        Callback = function(v)
            local n = tonumber(v)
            if n then
                spoofScrews = n
                if spoofEnabled then applyStats() end
            end
        end,
    })
    hideStatsSec:AddInput({
        Title    = "Spoof Gears",
        Default  = tostring(spoofGears),
        Callback = function(v)
            local n = tonumber(v)
            if n then
                spoofGears = n
                if spoofEnabled then applyStats() end
            end
        end,
    })
end
task.wait()
do
    if _G.SkipCutAddedConn then _G.SkipCutAddedConn:Disconnect() _G.SkipCutAddedConn = nil end
    local cutSec = SettingsTab:AddSection("Skip Cutscenes")
    local skipActive = false
    local patched = {}
    local watchConn = nil
    local endConn = nil
    local cancelPlaybackFn = nil
    local function getCancelPlayback()
        if cancelPlaybackFn then return cancelPlaybackFn end
        local mod = ReplicatedStorage:FindFirstChild("Modules")
        mod = mod and mod:FindFirstChild("EndscreenClient")
        if not mod then return nil end
        cancelPlaybackFn = gcFindFunction("cancelPlayback", mod)
        return cancelPlaybackFn
    end
    local function skipEndscreen(_, opts)
        if type(opts) == "table" and opts.test then return end
        local cancel = getCancelPlayback()
        if not cancel then return end
        local deadline = os.clock() + 20
        while skipActive and os.clock() < deadline do
            local ok, playing = pcall(debug.getupvalue, cancel, 1)
            if ok and playing then
                pcall(cancel)
                break
            end
            task.wait(0.1)
        end
        if skipActive and type(opts) == "table" and opts.localStage then
            LocalPlayer:SetAttribute("EndscreenResultsReady", nil)
            LocalPlayer:SetAttribute("EndscreenResultsReady", true)
        end
    end
    local canPatch = type(getgc) == "function" and type(debug.getupvalues) == "function"
        and type(debug.setupvalue) == "function" and type(getfenv) == "function"
    local function fastTweenCamera(cam, cf)
        cam.CFrame = cf
    end
    local function getIntroScript()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local dark = pg and pg:FindFirstChild("Darkness")
        local frame = dark and dark:FindFirstChild("Frame")
        return frame and frame:FindFirstChild("LocalScript")
    end
    local function unpatch()
        for _, p in ipairs(patched) do
            pcall(debug.setupvalue, p.fn, p.index, p.orig)
        end
        table.clear(patched)
    end
    local function patchIntro()
        unpatch()
        local target = getIntroScript()
        if not (canPatch and target) then return 0 end
        local tween = gcFindFunction("tweenCamera", target)
        if not tween then return 0 end
        for _, f in ipairs(gcFindUsers(tween, target)) do
            local okUp, ups = pcall(debug.getupvalues, f)
            if okUp then
                for index, v in pairs(ups) do
                    if v == tween and pcall(debug.setupvalue, f, index, fastTweenCamera) then
                        table.insert(patched, { fn = f, index = index, orig = v })
                    end
                end
            end
        end
        return #patched
    end
    LynxToggles.SkipCutscenes = cutSec:AddToggle({
        Title = "Skip Cutscenes",
        Default = false,
        Callback = function(state)
            skipActive = state
            if watchConn then watchConn:Disconnect() watchConn = nil end
            if endConn then endConn:Disconnect() endConn = nil end
            if not state then
                unpatch()
                return
            end
            if not canPatch then
                Notify("Skip Cutscenes", "Executor ini tidak mendukung getgc/debug.setupvalue.")
                return
            end
            local playEndscreen = ReplicatedStorage:FindFirstChild("Remotes")
            playEndscreen = playEndscreen and playEndscreen:FindFirstChild("Game")
            playEndscreen = playEndscreen and playEndscreen:FindFirstChild("PlayEndscreen")
            if playEndscreen then
                endConn = playEndscreen.OnClientEvent:Connect(function(name, opts)
                    task.spawn(skipEndscreen, name, opts)
                end)
            end
            local n = patchIntro()
            Notify("Skip Cutscenes", n > 0 and "Intro dan cutscene akhir match akan dilewati." or "Aktif, menunggu script intro dimuat.")
            local pg = LocalPlayer:WaitForChild("PlayerGui")
            watchConn = pg.DescendantAdded:Connect(function(d)
                if skipActive and d:IsA("LocalScript") and d.Name == "LocalScript"
                    and d.Parent and d.Parent.Name == "Frame" and d.Parent.Parent and d.Parent.Parent.Name == "Darkness" then
                    task.delay(1, function()
                        if skipActive then patchIntro() end
                    end)
                end
            end)
        end
    })
    local autoContinue = false
    local continueThread = nil
    LynxToggles.AutoContinue = cutSec:AddToggle({
        Title = "Auto Continue (Result)",
        Default = false,
        Callback = function(state)
            autoContinue = state
            if continueThread then pcall(task.cancel, continueThread) continueThread = nil end
            if not state then return end
            continueThread = task.spawn(function()
                local shownAt = nil
                while autoContinue do
                    local pg = LocalPlayer:FindFirstChild("PlayerGui")
                    local res = pg and pg:FindFirstChild("Results")
                    local frame = nil
                    if res and res.Enabled then
                        for _, name in ipairs({ "Frame", "FrameRanked" }) do
                            local f = res:FindFirstChild(name)
                            if f and f.Visible then frame = f break end
                        end
                    end
                    local close = frame and frame:FindFirstChild("Close")
                    if close and close:IsA("GuiButton") then
                        shownAt = shownAt or tick()
                        if tick() - shownAt > 1 then
                            local fired = false
                            if type(getconnections) == "function" then
                                local okC, conns = pcall(getconnections, close.Activated)
                                if okC and type(conns) == "table" then
                                    for _, conn in ipairs(conns) do
                                        if type(conn.Function) == "function" then
                                            pcall(conn.Function)
                                            fired = true
                                        end
                                    end
                                end
                            end
                            if not fired and type(firesignal) == "function" then
                                pcall(firesignal, close.Activated)
                            end
                            if tick() - shownAt > 3 then
                                local pos, size = close.AbsolutePosition, close.AbsoluteSize
                                local inset = game:GetService("GuiService"):GetGuiInset()
                                local x, y = pos.X + size.X / 2, pos.Y + size.Y / 2 + inset.Y
                                pcall(function()
                                    local vim = game:GetService("VirtualInputManager")
                                    vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
                                    task.wait(0.05)
                                    vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
                                end)
                                shownAt = tick() - 1
                            end
                        end
                    else
                        shownAt = nil
                    end
                    task.wait(0.5)
                end
            end)
        end,
    })
end
Win:Build()
