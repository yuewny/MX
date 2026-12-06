return function(ctx)
local MXTrack = getgenv().MXHUB_Track or function(c) return c end
local CollectionService, CoreGui, IsDowned, PistolSection, Players, ReplicatedStorage, RunService, UserInputService, localPlayer, playerGui = ctx.CollectionService, ctx.CoreGui, ctx.IsDowned, ctx.PistolSection, ctx.Players, ctx.ReplicatedStorage, ctx.RunService, ctx.UserInputService, ctx.localPlayer, ctx.playerGui
local GetSCPs, createTargetSelectorUI, destroyTargetSelectorUI, getGunObject, getTargetPosition, hookMobileButtons, isTargetVisible, setupMobileButton, startConnection, stopConnection
    local fire
    do
        local okFire, fireRemote = pcall(function()
            return ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("Items", 10)["Twist of Fate"].Fire
        end)
        if okFire and fireRemote then
            fire = fireRemote
        else
            warn("[MXHUB] Twist of Fate remote not found; related features are disabled")
            fire = {FireServer = function() end}
        end
    end
    local flag4 = false
    local flag8 = false
    local connection2 = nil
    local str = "Killer"

    local tbl9 = {
        Lead = 1,
        NoJam = true,
        FOVDot = -1,
        SkipDowned = true,
        TargetBody = "Torso",
    }

    local tracks = setmetatable({}, {__mode = "k"})
    local lastTarget = nil
    local lastShot = nil

    local function sampleTargets()
        if str ~= "Killer" and str ~= "Survivors" then
            return
        end
        local now = os.clock()
        for _, player in ipairs(Players:GetPlayers()) do
            local character = player ~= localPlayer and player.Team and player.Team.Name == str and player.Character
            local body = character and (character:FindFirstChild(tbl9.TargetBody) or character:FindFirstChild("HumanoidRootPart"))
            if body then
                local track = tracks[body]
                if track then
                    local dt = now - track.time
                    if dt > 0.001 then
                        local raw = (body.Position - track.position) / dt
                        track.velocity = raw.Magnitude > 90 and Vector3.zero or track.velocity:Lerp(raw, 0.35)
                    end
                    track.position, track.time = body.Position, now
                else
                    tracks[body] = {position = body.Position, time = now, velocity = Vector3.zero}
                end
            end
        end
    end

    local function targetVelocity(part)
        local track = tracks[part]
        local velocity = track and track.velocity or Vector3.zero
        if Vector3.new(velocity.X, 0, velocity.Z).Magnitude < 1 then
            velocity = part.AssemblyLinearVelocity
        end
        return Vector3.new(velocity.X, 0, velocity.Z)
    end

    getGunObject = function()
        local character = localPlayer.Character
        if not character then
            return nil
        end
        local cg = tbl9.GunCache
        if cg and cg.Parent and cg:IsDescendantOf(character) then
            return cg
        end
        tbl9.GunCache = nil
        local twistOfFate = character:FindFirstChild("Twist of Fate", true)
        if not twistOfFate then
            return nil
        end
        local names = {"barrel", "smokepart", "muzzle", "gun", "emperorgun", "shoot", "handle"}
        local rank, found = math.huge, nil
        for _, d in ipairs(twistOfFate:GetDescendants()) do
            if d:IsA("BasePart") or d:IsA("Model") then
                local lname = string.lower(d.Name)
                for i, want in ipairs(names) do
                    if i < rank and lname == want then
                        rank, found = i, d
                    end
                end
            end
        end
        if not found then
            local arm = twistOfFate:FindFirstChild("Right Arm")
            local gunLike = arm and (arm:FindFirstChild("gun") or arm:FindFirstChild("EmperorGun"))
            found = gunLike or twistOfFate.PrimaryPart or twistOfFate:FindFirstChildWhichIsA("BasePart", true)
        end
        if found then
            tbl9.GunCache = found
            return found
        end

        return twistOfFate
    end

    isTargetVisible = function(arg, arg2, arg3)
        local n2 = arg2 - arg
        local magnitude = n2.Magnitude
        if magnitude < 0.1 then
            return true
        end
        local raycastParams = RaycastParams.new()
        raycastParams.FilterType = Enum.RaycastFilterType.Exclude
        local filterDescendantsInstances = {}
        local character = localPlayer.Character

        if character then
            table.insert(filterDescendantsInstances, character)
        end

        if arg3 and arg3 ~= character then
            table.insert(filterDescendantsInstances, arg3)
        end


        raycastParams.FilterDescendantsInstances = filterDescendantsInstances
        local flag9 = workspace:Raycast(arg, n2.Unit * magnitude, raycastParams) == nil
        return flag9
    end

    local tbl10 = {}
    local n2 = 0

    GetSCPs = function()
        if tick() - n2 < 1.5 then
            return tbl10
        end
        local tbl11 = {}
        local map = workspace:FindFirstChild("Map")

        if map then
            for k, descendant in pairs(map:GetDescendants()) do
                if descendant:IsA("Model") then
                    local attributes = descendant:GetAttributes()

                    if descendant:GetAttribute("CorpseCreated0492") or next(attributes) ~= nil then
                        local humanoidRootPart = descendant:FindFirstChild("HumanoidRootPart")

                        if humanoidRootPart then
                            table.insert(tbl11, humanoidRootPart)
                        end
                    end
                end
            end
        end

        tbl10 = tbl11
        n2 = tick()
        return tbl10
    end

    getTargetPosition = function()
        local character = localPlayer.Character
        local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
        if not humanoidRootPart then
            return nil, nil, nil, nil
        end
        local v34 = getGunObject() or humanoidRootPart
        local position = humanoidRootPart.Position
        local n3 = nil

        if character:GetAttribute("IsCarried") then
            n3 = character.HumanoidRootPart.Position + character.HumanoidRootPart.CFrame.LookVector * 2
        else
            pcall(function()
                local isBasePart = v34:IsA("BasePart")
                local position2 = isBasePart and v34.Position

                if not position2 then
                    local basePart = v34:FindFirstChildOfClass("BasePart")
                    position2 = basePart and v34:FindFirstChildOfClass("BasePart").Position
                end

                n3 = position2
            end)

            local vector = n3 or Vector3.new(position.X, position.Y + 1.5, position.Z)
            n3 = vector
        end

        local function fn73(arg, arg2, ignoreWalls)
            local position2 = arg.Position
            if not ignoreWalls and not isTargetVisible(n3, position2, arg2) then
                return nil, nil, nil, nil
            end
            lastTarget = arg
            if tbl9.Lead > 0 then
                local pingSeconds = _G.MX.VeilPing
                if type(pingSeconds) ~= "number" or pingSeconds <= 0 then
                    pingSeconds = 0.08
                end
                local velocity = targetVelocity(arg)
                local base = position2
                for _ = 1, 2 do
                    local flight = (position2 - humanoidRootPart.Position).Magnitude / 800
                    local seconds = math.clamp(pingSeconds + 0.1 + flight, 0.1, 0.5) * tbl9.Lead
                    local shift = velocity * seconds
                    if shift.Magnitude > 14 then
                        shift = shift.Unit * 14
                    end
                    position2 = base + shift
                end
            end
            local v35 = getGunObject() or humanoidRootPart
            local rootPosition = humanoidRootPart.Position
            local flatTarget = Vector3.new(position2.X, rootPosition.Y, position2.Z)
            local position3 = n3

            if (flatTarget - rootPosition).Magnitude > 0.05 then
                position3 = (CFrame.lookAt(rootPosition, flatTarget) * CFrame.new(0.7, 1.373, -2.5)).Position
            end

            return (position2 - position3).Unit, v35, position3, position2
        end

        local cam = workspace.CurrentCamera
        local camPos, camLook = cam.CFrame.Position, cam.CFrame.LookVector
        local cands = {}
        local function skipDowned(model)
            if not (tbl9.SkipDowned and model) then
                return false
            end
            return IsDowned(model) or model:GetAttribute("IsCarried") == true
        end
        local function bodyPart(model)
            return model:FindFirstChild(tbl9.TargetBody or "Torso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")
        end

        if str == "Killer" or str == "Survivors" then
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= localPlayer and player.Team and player.Team.Name == str and player.Character then
                    local ch = player.Character
                    local body = bodyPart(ch)
                    local hum = ch:FindFirstChildOfClass("Humanoid")
                    if body and not (hum and hum.Health <= 0) and not (str == "Survivors" and skipDowned(ch)) then
                        local dir = body.Position - camPos
                        local dist = dir.Magnitude
                        local dot = dist > 0.01 and camLook:Dot(dir.Unit) or 1
                        if str == "Killer" then
                            table.insert(cands, {body, ch, (position - body.Position).Magnitude})
                        elseif dot > tbl9.FOVDot then

                            table.insert(cands, {body, ch, (1 - dot) * 200 + dist * 0.05})
                        end
                    end
                end
            end
        elseif str == "Zombie" then
            for _, p in ipairs(GetSCPs()) do
                if p and p.Parent then
                    local dir = p.Position - camPos
                    local dist = dir.Magnitude
                    local dot = dist > 0.01 and camLook:Dot(dir.Unit) or 1
                    if dot > tbl9.FOVDot then
                        table.insert(cands, {p, p.Parent, (1 - dot) * 200 + dist * 0.05})
                    end
                end
            end
        else
            return nil, nil, nil, nil
        end

        table.sort(cands, function(x, y)
            return x[3] < y[3]
        end)
        for _, c in ipairs(cands) do
            local r1, r2, r3, r4 = fn73(c[1], c[2])
            if r1 then
                return r1, r2, r3, r4
            end
        end
        if cands[1] then
            return fn73(cands[1][1], cands[1][2], true)
        end
        return nil, nil, nil, nil
    end

    local tbl11 = {}

    local function fn73()
        local attribute = localPlayer:GetAttribute("EquippedSkin_Twist_of_Fate")
        local str2 = attribute or ""
        if str2:find("AWP") or str2:find("Awp") or str2:find("awp") then
            return "rbxassetid://119691839016468"
        end

        if not str2:find("SCP") and not str2:find("3108") then
            return "rbxassetid://124735239320776"
        end
        return "rbxassetid://116394362601423"
    end

    local function fn74()
        for i, v34 in ipairs(tbl11) do
            v34:Disconnect()
        end

        tbl11 = {}
        local character = localPlayer.Character
        if not character then
            return
        end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
        if not animator then
            return
        end

        local function fn75()
            local attribute = character:GetAttribute("IsCarried")
            local attribute2 = attribute or character:GetAttribute("Knocked")
            return attribute2
        end

        local function fn76()
            local tbl12 = {}
            tbl12[fn73()] = true
            tbl12["rbxassetid://111824163160605"] = true
            tbl12["rbxassetid://72749744367268"] = true
            return tbl12
        end

        table.insert(tbl11, animator.AnimationPlayed:Connect(function(arg)
            if not fn75() then
                return
            end

            if not arg.Animation then
                return
            end

            local trackName = string.lower(tostring(arg.Name or arg.Animation.Name or ""))
            if fn76()[arg.Animation.AnimationId] or string.find(trackName, "aim", 1, true) or string.find(trackName, "tof", 1, true) or string.find(trackName, "twist", 1, true) then
                arg:Stop(0)
            end
        end))

        table.insert(tbl11, character:GetAttributeChangedSignal("IsCarried"):Connect(function()
            if not fn75() then
                return
            end
            local v34 = fn76()

            for i, v35 in ipairs(animator:GetPlayingAnimationTracks()) do
                if v35.Animation and v34[v35.Animation.AnimationId] then
                    v35:Stop(0)
                end
            end
        end))

        table.insert(tbl11, character:GetAttributeChangedSignal("Knocked"):Connect(function()
            if not fn75() then
                return
            end
            local v34 = fn76()

            for i, v35 in ipairs(animator:GetPlayingAnimationTracks()) do
                if v35.Animation and v34[v35.Animation.AnimationId] then
                    v35:Stop(0)
                end
            end
        end))
    end

    task.defer(fn74)

    MXTrack(localPlayer.CharacterAdded:Connect(function()
        task.defer(function()
            task.wait(0.25)
            fn74()
        end)
    end))

    local function aimUnit()
        local _, _, muzzle, aimPoint = getTargetPosition()
        if muzzle and aimPoint and (aimPoint - muzzle).Magnitude > 0.01 then
            return (aimPoint - muzzle).Unit
        end
        return nil
    end

    startConnection = function()
        if connection2 then
            return
        end

        connection2 = MXTrack(RunService.Heartbeat:Connect(function()
            local character = localPlayer.Character
            if flag4 then
                sampleTargets()
            end
            if flag4 and character and character:GetAttribute("Aiming") == true then
                local v34, v35, v36, v37 = getTargetPosition()

                if v34 and v35 and v37 then
                    pcall(function()
                        local character = localPlayer.Character
                        local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")

                        if humanoidRootPart and not character:GetAttribute("IsCarried") then
                            humanoidRootPart.CFrame = CFrame.new(humanoidRootPart.Position, Vector3.new(v37.X, humanoidRootPart.Position.Y, v37.Z))
                        end
                    end)

                    if _G.MX.AimConfig.LockAim then
                        local cframe = CFrame.lookAt(workspace.CurrentCamera.CFrame.Position, v37)
                        workspace.CurrentCamera.CFrame = workspace.CurrentCamera.CFrame:Lerp(cframe, 0.15)
                    end
                end
            end
        end))
    end

    stopConnection = function()
        if connection2 then
            connection2:Disconnect()
            connection2 = nil
        end

    end
    local v34 = nil
    local connection3 = nil

    local tbl12 = {
        {
            internal = "Killer",
            display = "Killer (K)",
            activeColor = Color3.fromRGB(180, 45, 45),
            activeTxt = Color3.fromRGB(255, 180, 180),
        },
        {
            internal = "Survivors",
            display = "Survivors (J)",
            activeColor = Color3.fromRGB(25, 80, 150),
            activeTxt = Color3.fromRGB(160, 210, 255),
        },
        {
            internal = "Zombie",
            display = "Zombie (L)",
            activeColor = Color3.fromRGB(120, 80, 10),
            activeTxt = Color3.fromRGB(255, 210, 100),
        },
    }

    local udim2 = UDim2.new(0.5, -82, 0, 30)

    createTargetSelectorUI = function()
        if not CoreGui then
            return
        end

        if v34 and v34.Parent then
            return
        end
        local toFTargetSelector = CoreGui:FindFirstChild("ToFTargetSelector")

        if toFTargetSelector then
            toFTargetSelector:Destroy()
        end

        local screenGui2 = Instance.new("ScreenGui")
        screenGui2.Name = "ToFTargetSelector"
        screenGui2.ResetOnSpawn = false
        screenGui2.IgnoreGuiInset = true
        screenGui2.Parent = CoreGui
        local frame2 = Instance.new("Frame")
        frame2.Name = "Main"
        frame2.Size = UDim2.new(0, 165, 0, 32)
        frame2.Position = udim2
        frame2.BackgroundTransparency = 1
        frame2.Active = true
        frame2.Parent = screenGui2
        local visible = false
        local textButton = Instance.new("TextButton")
        textButton.Size = UDim2.new(1, 0, 1, 0)
        textButton.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
        textButton.BackgroundTransparency = 0.25
        textButton.BorderSizePixel = 0
        textButton.Font = Enum.Font.GothamBold
        textButton.TextSize = 11
        textButton.TextColor3 = Color3.fromRGB(240, 240, 240)
        textButton.Parent = frame2
        Instance.new("UICorner", textButton).CornerRadius = UDim.new(0, 8)
        local uiStroke3 = Instance.new("UIStroke", textButton)
        uiStroke3.Color = Color3.fromRGB(100, 100, 110)
        uiStroke3.Thickness = 1.2
        uiStroke3.Transparency = 0.3
        local frame3 = Instance.new("Frame")
        frame3.Size = UDim2.new(1, 0, 0, 0)
        frame3.Position = UDim2.new(0, 0, 1, 5)
        frame3.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
        frame3.BackgroundTransparency = 0.25
        frame3.BorderSizePixel = 0
        frame3.ClipsDescendants = true
        frame3.Visible = false
        frame3.AutomaticSize = Enum.AutomaticSize.Y
        frame3.Parent = frame2
        Instance.new("UICorner", frame3).CornerRadius = UDim.new(0, 8)
        local uiStroke4 = Instance.new("UIStroke", frame3)
        uiStroke4.Color = Color3.fromRGB(80, 80, 90)
        uiStroke4.Thickness = 1.2
        uiStroke4.Transparency = 0.4
        local uiListLayout = Instance.new("UIListLayout", frame3)
        uiListLayout.FillDirection = Enum.FillDirection.Vertical
        uiListLayout.SortOrder = Enum.SortOrder.LayoutOrder
        uiListLayout.Padding = UDim.new(0, 4)
        local uiPadding = Instance.new("UIPadding", frame3)
        uiPadding.PaddingTop = UDim.new(0, 4)
        uiPadding.PaddingBottom = UDim.new(0, 4)
        uiPadding.PaddingLeft = UDim.new(0, 4)
        uiPadding.PaddingRight = UDim.new(0, 4)
        local tbl13 = {}

        local function fn75()
            local str2 = "Unknown"

            for i, v35 in ipairs(tbl12) do
                if v35.internal == str then
                    str2 = v35.internal
                    break
                end
            end

            local v35 = visible
            local str3 = v35 and "v" or ">"
            textButton.Text = string.format("Target: %s   %s", str2, str3)
            frame3.Visible = visible

            for i, v36 in ipairs(tbl12) do
                local v37 = tbl13[v36.internal]

                if v37 then
                    if v36.internal == str then
                        v37.BackgroundColor3 = v36.activeColor
                        v37.TextColor3 = v36.activeTxt
                    else
                        v37.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
                        v37.TextColor3 = Color3.fromRGB(150, 150, 150)
                    end
                end
            end
        end

        for i, v35 in ipairs(tbl12) do
            local textButton2 = Instance.new("TextButton")
            textButton2.Size = UDim2.new(1, 0, 0, 26)
            textButton2.BorderSizePixel = 0
            textButton2.Font = Enum.Font.GothamBold
            textButton2.TextSize = 10
            textButton2.Text = v35.display
            textButton2.LayoutOrder = i
            textButton2.Parent = frame3
            Instance.new("UICorner", textButton2).CornerRadius = UDim.new(0, 6)

            local function fn76()
                str = v35.internal
                visible = false
                fn75()
            end

            textButton2.MouseButton1Click:Connect(fn76)

            MXTrack(textButton2.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.Touch then
                    fn76()
                end
            end))

            tbl13[v35.internal] = textButton2
        end

        fn75()
        local flag9 = false
        local flag10 = false
        local v35 = nil
        local position = nil
        local position2 = nil

        MXTrack(textButton.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                flag9 = true
                flag10 = false
                v35 = input
                position = input.Position
                position2 = frame2.Position
            end
        end))

        MXTrack(textButton.InputEnded:Connect(function(input)
            if input == v35 then
                flag9 = false

                if not flag10 then
                    local flag11

                    if visible then
                        flag11 = false
                    else
                        flag11 = true
                    end

                    visible = flag11
                    fn75()
                end

                v35 = nil
            end
        end))

        MXTrack(UserInputService.InputChanged:Connect(function(input)
            if not flag9 then
                return
            end
            local flag11 = false

            if input.UserInputType == Enum.UserInputType.Touch and input == v35 then
                flag11 = true
            elseif input.UserInputType == Enum.UserInputType.MouseMovement and v35.UserInputType == Enum.UserInputType.MouseButton1 then
                flag11 = true
            end

            if flag11 then
                local n3 = input.Position - position

                if math.abs(n3.X) > 4 or math.abs(n3.Y) > 4 then
                    flag10 = true
                end

                if flag10 then
                    local udim22 = UDim2.new(position2.X.Scale, position2.X.Offset + n3.X, position2.Y.Scale, position2.Y.Offset + n3.Y)
                    frame2.Position = udim22
                    udim2 = udim22
                end
            end
        end))

        if connection3 then
            connection3:Disconnect()
            connection3 = nil
        end

        connection3 = MXTrack(UserInputService.InputBegan:Connect(function(input, gameProcessed)
            if not flag4 then
                return
            end

            if gameProcessed or input.UserInputType ~= Enum.UserInputType.Keyboard then
                return
            end
            local str2 = nil

            if input.KeyCode == Enum.KeyCode.K then
                str2 = "Killer"
            elseif input.KeyCode == Enum.KeyCode.J then
                str2 = "Survivors"
            elseif input.KeyCode == Enum.KeyCode.L then
                str2 = "Zombie"
            end

            if str2 and str2 ~= str then
                str = str2
                fn75()
            end
        end))

        v34 = screenGui2
    end

    destroyTargetSelectorUI = function()
        if connection3 then
            connection3:Disconnect()
            connection3 = nil
        end

        if v34 then
            v34:Destroy()
            v34 = nil
        end
    end

    local ToF = {remote = fire}
    _G.MX.ToF = ToF

    local bulletRemote = fire.Parent and fire.Parent:FindFirstChild("VisualizeBullet")

    if bulletRemote then
        MXTrack(bulletRemote.OnClientEvent:Connect(function(origin, finish, _, _, gun)
            local shot = lastShot
            local character = localPlayer.Character
            if not shot or not shot.body.Parent or os.clock() - shot.time > 1.5 or typeof(origin) ~= "Vector3" or typeof(finish) ~= "Vector3" then
                return
            end
            if typeof(gun) ~= "Instance" or not character or not gun:IsDescendantOf(character) then
                return
            end
            local segment = finish - origin
            local length = segment.Magnitude
            if length < 0.1 then
                return
            end
            local along = math.clamp((shot.body.Position - origin):Dot(segment) / (length * length), 0, 1)
            local miss = (origin + segment * along - shot.body.Position).Magnitude
            warn(string.format("[MXHUB] ToF jarak %.1f | gerak %.1f | meleset %.1f", shot.distance, shot.speed, miss))
            lastShot = nil
        end))
    end

    local function fallbackUnit()
        local character = localPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root or (str ~= "Killer" and str ~= "Survivors") then
            return nil
        end
        local best, bestDistance = nil, math.huge
        for _, player in ipairs(Players:GetPlayers()) do
            local other = player ~= localPlayer and player.Team and player.Team.Name == str and player.Character
            local body = other and (other:FindFirstChild(tbl9.TargetBody) or other:FindFirstChild("HumanoidRootPart"))
            local humanoid = other and other:FindFirstChildOfClass("Humanoid")
            if body and not (humanoid and humanoid.Health <= 0) then
                local distance = (body.Position - root.Position).Magnitude
                if distance < bestDistance then
                    best, bestDistance = body, distance
                end
            end
        end
        if not best then
            return nil
        end
        lastTarget = best
        local origin = root.Position + Vector3.new(0, 1.373, 0)
        local aimPoint = best.Position + targetVelocity(best) * 0.2
        return (aimPoint - origin).Unit
    end

    function ToF.onFire(item, look, step)
        if not flag4 or typeof(item) ~= "Instance" then
            return nil
        end
        local okAim, unit = pcall(aimUnit)
        if not okAim then
            warn("[MXHUB] ToF error: " .. tostring(unit))
            unit = nil
        end
        local fallback = false
        if not unit then
            unit = fallbackUnit()
            fallback = true
        end
        if not unit then
            warn("[MXHUB] ToF tanpa target")
            return nil
        end
        local character = localPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if root and lastTarget and lastTarget.Parent then
            lastShot = {
                time = os.clock(),
                body = lastTarget,
                distance = (lastTarget.Position - root.Position).Magnitude,
                speed = targetVelocity(lastTarget).Magnitude,
            }
            warn(string.format("[MXHUB] ToF tembak jarak %.1f | gerak %.1f%s", lastShot.distance, lastShot.speed, fallback and " | cadangan" or ""))
        end
        if root and not character:GetAttribute("IsCarried") then
            pcall(function()
                root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(unit.X, 0, unit.Z))
            end)
        end
        return item, unit, tbl9.NoJam and 3 or step
    end

    local chargeTuning = nil
    local chargeBackup = nil
    local holdPatched = nil
    local INSTANT_AT = 0.1

    local function patchHold(on)
        if type(getgc) ~= "function" or type(debug.getupvalues) ~= "function" or type(debug.setupvalue) ~= "function" then
            return
        end
        if on and not holdPatched then
            holdPatched = {}
            for _, candidate in ipairs(getgc(true)) do
                if type(candidate) == "function" then
                    local okSource, source = pcall(function()
                        return debug.getinfo(candidate, "s").source
                    end)
                    if okSource and type(source) == "string" and source:find("TwistoffateClient", 1, true) then
                        local okUp, upvalues = pcall(debug.getupvalues, candidate)
                        if okUp and type(upvalues) == "table" then
                            for index, value in pairs(upvalues) do
                                if value == 0.75 and pcall(debug.setupvalue, candidate, index, INSTANT_AT) then
                                    holdPatched[#holdPatched + 1] = {candidate, index}
                                end
                            end
                        end
                    end
                end
            end
        elseif not on and holdPatched then
            for _, entry in ipairs(holdPatched) do
                pcall(debug.setupvalue, entry[1], entry[2], 0.75)
            end
            holdPatched = nil
        end
    end

    local function setInstantCharge(on)
        task.spawn(patchHold, on)
        if not chargeTuning then
            local okTuning, tuning = pcall(function()
                return require(ReplicatedStorage.Modules.Items.TwistOfFate.TwistoffateTuning)
            end)
            if not okTuning or type(tuning) ~= "table" or type(tuning.STEPS) ~= "table" then
                return
            end
            chargeTuning = tuning
        end

        if on and not chargeBackup then
            chargeBackup = {}
            for index, step in ipairs(chargeTuning.STEPS) do
                chargeBackup[index] = {at = step.at, casual = step.casual, ranked = step.ranked}
                step.at, step.casual, step.ranked = INSTANT_AT, INSTANT_AT, INSTANT_AT
            end
        elseif not on and chargeBackup then
            for index, saved in ipairs(chargeBackup) do
                local step = chargeTuning.STEPS[index]
                if step then
                    step.at, step.casual, step.ranked = saved.at, saved.casual, saved.ranked
                end
            end
            chargeBackup = nil
        end
    end

    PistolSection:AddToggle("Silent Aim TOF", false, function(on)
        flag4 = on
        setInstantCharge(on)
        if on then
            createTargetSelectorUI()
            startConnection()
        else
            stopConnection()
            destroyTargetSelectorUI()
        end
    end, {Flag = "ToFSilentAim"})

    local function flashEquipped()
        local char = localPlayer.Character
        return char ~= nil and char:FindFirstChild("Flashlight") ~= nil
    end

    local function itemInput(input)
        local raw = localPlayer:GetAttribute("kb_item")
        if typeof(raw) ~= "string" or raw == "" then
            raw = "MouseButton2"
        end
        if raw:match("^MouseButton%d$") then
            return input.UserInputType.Name == raw
        end
        return input.KeyCode.Name == raw
    end

    PistolSection:AddToggle("Silent Aim Flashlight", false, function(on)
        _G.MX.AimConfig.Flash_Silent = on
    end, {Flag = "FlashSilentAim"})

    MXTrack(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        local flag9 = input.UserInputType == Enum.UserInputType.Touch
        if gameProcessed and not flag9 then
            return
        end

        if itemInput(input) then
            flag8 = true

            if _G.MX.AimConfig.Flash_Silent and flashEquipped() then
                _G.MX.PistolHold = true
            end
        end
    end))

    MXTrack(UserInputService.InputEnded:Connect(function(input)
        if itemInput(input) then
            flag8 = false
            _G.MX.PistolHold = false
        end
    end))

    local connection4 = nil

    hookMobileButtons = function(arg)
        task.wait(0.5)
        local controls = arg:WaitForChild("Controls", 10)
        if not controls then
            return
        end
        local guiMob = controls:WaitForChild("Gui-mob", 5)
        if not guiMob then
            return
        end

        MXTrack(guiMob.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                flag8 = true

                if _G.MX.AimConfig.Flash_Silent and flashEquipped() then
                    _G.MX.PistolHold = true
                end
            end
        end))

        MXTrack(guiMob.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                flag8 = false
                _G.MX.PistolHold = false
            end
        end))
    end

    setupMobileButton = function()
        local playerGui2 = localPlayer:WaitForChild("PlayerGui", 10)
        if not playerGui2 then
            return
        end
        local survivorMob = playerGui2:FindFirstChild("Survivor-mob")

        if survivorMob then
            task.spawn(hookMobileButtons, survivorMob)
        end

        if connection4 then
            connection4:Disconnect()
            connection4 = nil
        end

        connection4 = MXTrack(playerGui2.ChildAdded:Connect(function(child)
            if child.Name == "Survivor-mob" then
                task.spawn(hookMobileButtons, child)
            end
        end))
    end

    setupMobileButton()

    MXTrack(localPlayer.CharacterAdded:Connect(function(character)
        tbl10 = {}
        n2 = 0
        flag8 = false
        character:WaitForChild("HumanoidRootPart", 5)
        setupMobileButton()

        if flag4 then
            stopConnection()
            task.wait(0.2)
            startConnection()
        end
    end))

    MXTrack(playerGui.ChildRemoved:Connect(function(child)
        if not flag4 then
            return
        end
        task.wait(0.5)
        if not flag4 then
            return
        end

        if child.Name == "ToFTargetSelector" then
        end
    end))

end
