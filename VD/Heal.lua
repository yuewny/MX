return function(ctx)
local MXTrack = getgenv().MXHUB_Track or function(c) return c end
local CollectionService, Players, ReplicatedStorage, RunService, SurvivorHealCard, localPlayer = ctx.CollectionService, ctx.Players, ctx.ReplicatedStorage, ctx.RunService, ctx.SurvivorHealCard, ctx.localPlayer
do
    local HealCard = SurvivorHealCard
    local H = {team = false, bandage = false, startRange = 5.5, keepRange = 9, still = 6}

    local function healable(char, root)
        return root:GetAttribute("CanGetHealed") == true or char:GetAttribute("Knocked") == true
    end

    local function healCandidate(myRoot)
        local best, bestDist = nil, H.startRange
        for _, plr in ipairs(Players:GetPlayers()) do
            local char = plr ~= localPlayer and plr.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if root and hum and hum.Health > 0 and healable(char, root) and not root:HasTag("doing action")
                and not char:GetAttribute("IsHooked") and not char:GetAttribute("IsCarried") then
                local d = (root.Position - myRoot.Position).Magnitude
                if d <= bestDist then
                    best, bestDist = root, d
                end
            end
        end
        return best
    end

    local function standingStill(root, humanoid)
        local velocity = root.AssemblyLinearVelocity
        return Vector3.new(velocity.X, 0, velocity.Z).Magnitude < H.still and humanoid.MoveDirection.Magnitude < 0.1
    end

    HealCard:AddToggle("Heal Team", false, function(v)
        H.team = v
    end, {Flag = "HealTeam"})

    task.spawn(function()
        while _G.MX.ScriptAlive do
            task.wait(0.25)
            if H.team and localPlayer.Team and localPlayer.Team.Name ~= "Killer" then
                pcall(function()
                    local char = localPlayer.Character
                    local myRoot = char and char:FindFirstChild("HumanoidRootPart")
                    local myHum = char and char:FindFirstChildOfClass("Humanoid")
                    if not (myRoot and myHum and myHum.Health > 0) or char:GetAttribute("Trapped") or char:GetAttribute("IsHooked")
                        or char:GetAttribute("IsCarried") or _G.MX.IsRepairing() then
                        return
                    end
                    local target = standingStill(myRoot, myHum) and healCandidate(myRoot)
                    if not target or not _G.MX.Act.try("heal", 30) then
                        return
                    end
                    _G.MX.Net.heal(target, true)
                    local t0 = os.clock()
                    while H.team and _G.MX.ScriptAlive and os.clock() - t0 < 25 do
                        task.wait(0.2)
                        if _G.MX.IsRepairing() then
                            break
                        end
                        local r = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
                        if not (r and target.Parent) or not healable(target.Parent, target)
                            or (target.Position - r.Position).Magnitude > H.keepRange then
                            break
                        end
                    end
                    _G.MX.Net.heal(target, false)
                    task.wait(0.3)
                end)
                _G.MX.Act.done("heal")
            end
        end
    end)

    local track = nil

    local function gateOf(character)
        return character and character:FindFirstChild("CheckInterractable")
    end

    MXTrack(RunService.Heartbeat:Connect(function()
        if not H.team or _G.MX.State.healBusy then
            return
        end
        local gate = gateOf(localPlayer.Character)
        if not (gate and gate:GetAttribute("isHealing") == true) then
            track = nil
            return
        end
        local playerGui = localPlayer:FindFirstChild("PlayerGui")
        local prompt = playerGui and playerGui:FindFirstChild("SkillCheckPromptGui")
        local check = prompt and prompt:FindFirstChild("Check")
        local line = check and check:FindFirstChild("Line")
        local goal = check and check:FindFirstChild("Goal")
        if not (check and check.Visible and line and goal) then
            track = nil
            return
        end

        local now = os.clock()
        local rot, goalRot = line.Rotation % 360, goal.Rotation % 360
        if not track or track.check ~= check or math.abs(track.goal - goalRot) > 0.5 then
            track = {check = check, goal = goalRot, born = now, last = nil, lastT = now, vel = 277, dt = 1 / 60, fired = false}
        end
        if track.last then
            local dt = now - track.lastT
            local moved = (rot - track.last) % 360
            if dt > 0.0005 and moved < 180 then
                track.vel = track.vel * 0.6 + (moved / dt) * 0.4
                track.dt = track.dt * 0.7 + math.min(dt, 0.2) * 0.3
            end
        end
        track.last, track.lastT = rot, now
        if track.fired then
            return
        end

        local lo, hi = 102, 116
        local center = (lo + hi) / 2
        local rel = (rot - goalRot) % 360
        local remaining = (goalRot + center - rot) % 360
        local lead = track.dt * 1.5 + 0.01
        local ready = now - track.born >= 0.15 or (rel >= lo and rel <= hi) or (remaining <= track.vel * lead and remaining < 90 and rel < center)
        if ready then
            track.fired = true
            _G.MX.State.healBusy = true
            task.spawn(function()
                line.Rotation = goal.Rotation + center
                _G.MX.PressSkill()
                task.wait(0.15)
                _G.MX.State.healBusy = false
            end)
        end
    end))

    local function bandageTool()
        local char = localPlayer.Character
        local backpack = localPlayer:FindFirstChildOfClass("Backpack")
        return (char and char:FindFirstChild("Bandage")) or (backpack and backpack:FindFirstChild("Bandage"))
    end

    HealCard:AddToggle("Infinite Bandage", false, function(v)
        H.bandage = v
    end, {Flag = "InfiniteBandage"})

    local bandageId = 1000
    task.spawn(function()
        local fire
        while _G.MX.ScriptAlive do
            task.wait(0.3)
            if H.bandage and localPlayer.Team and localPlayer.Team.Name ~= "Killer" then
                pcall(function()
                    local char = localPlayer.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    local tool = bandageTool()
                    if not fire or not fire.Parent then
                        local r = ReplicatedStorage:FindFirstChild("Remotes")
                        local items = r and r:FindFirstChild("Items")
                        local bandage = items and items:FindFirstChild("Bandage")
                        fire = bandage and bandage:FindFirstChild("Fire")
                    end
                    if not (hum and tool and fire) or hum.Health <= 0 or hum.Health >= hum.MaxHealth
                        or char:GetAttribute("IsCarried") or char:GetAttribute("IsHooked") or char:GetAttribute("Trapped")
                        or CollectionService:HasTag(char, "Antiheal") or CollectionService:HasTag(char, "Silenced") then
                        return
                    end
                    bandageId += 1
                    local id = bandageId
                    fire:FireServer(true, tool, id)
                    local t0 = os.clock()
                    while H.bandage and os.clock() - t0 < 6 and hum.Health > 0 and hum.Health < hum.MaxHealth
                        and not char:GetAttribute("IsCarried") do
                        task.wait(0.15)
                    end
                    fire:FireServer(false, tool, id)
                    task.wait(0.2)
                end)
            end
        end
    end)
end
end