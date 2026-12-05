return function(ctx)
local Players, ReplicatedStorage, localPlayer = ctx.Players, ctx.ReplicatedStorage, ctx.localPlayer
local MovementCard, FakePerksCard, GenCard, ShieldCard, StatsCard = ctx.MovementCard, ctx.FakePerksCard, ctx.GenCard, ctx.ShieldCard, ctx.StatsCard
local VirtualInputManager = game:GetService("VirtualInputManager")
local RunService = game:GetService("RunService")

local Speed = _G.MX.Speed

local Perk = {hyper = false, hyperBonus = 0.15, snake = false, snakeBonus = 0.8, blood = false}
local Vault = {on = false}
local Boost = {on = false, level = 2}
local Shield = {on = false, range = 35, busyUntil = 0}

local service
local function speedService()
    if service == nil then
        local ok, module = pcall(function()
            local modules = ReplicatedStorage:FindFirstChild("Modules")
            return modules and require(modules:FindFirstChild("SpeedService"))
        end)
        service = ok and type(module) == "table" and module.set and module or false
    end
    return service
end

local applied = {}
local function apply(key, character, value)
    local entry = applied[key]
    if value and character and character.Parent then
        if entry and entry.character == character and entry.value == value then
            return
        end
        if entry and entry.character ~= character then
            local old = speedService()
            if old and entry.character then
                pcall(old.clear, entry.character, key)
            end
        end
        local svc = speedService()
        if svc then
            pcall(svc.set, character, key, value)
            applied[key] = {character = character, value = value}
        end
    elseif entry then
        local svc = speedService()
        if svc and entry.character then
            pcall(svc.clear, entry.character, key)
        end
        applied[key] = nil
    end
end

local function isSurvivor()
    return localPlayer.Team ~= nil and localPlayer.Team.Name == "Survivors"
end

local bloodOriginal

task.spawn(function()
    while _G.MX.ScriptAlive do
        local character = localPlayer.Character
        local survivor = isSurvivor()
        local crouching = character ~= nil and character:GetAttribute("Crouching") == true
        local sprinting = character ~= nil and character:GetAttribute("Sprinting") == true
        local gain = math.clamp((Speed.Value - 0.1) / 1.4, 0, 1) * 0.3
        apply("MXHUB_Native", character, Speed.Enabled and 1 + gain or nil)
        apply("MXHUB_Hyper", character, Perk.hyper and survivor and not crouching and not sprinting and 1 + Perk.hyperBonus or nil)
        apply("MXHUB_Snake", character, Perk.snake and survivor and crouching and 1 + Perk.snakeBonus or nil)
        if Perk.blood then
            if bloodOriginal == nil then
                bloodOriginal = localPlayer:GetAttribute("familyfriendly") or false
            end
            if localPlayer:GetAttribute("familyfriendly") ~= true then
                localPlayer:SetAttribute("familyfriendly", true)
            end
        elseif bloodOriginal ~= nil then
            localPlayer:SetAttribute("familyfriendly", bloodOriginal)
            bloodOriginal = nil
        end
        task.wait(0.15)
    end
    for key in pairs(applied) do
        apply(key, nil, nil)
    end
end)

FakePerksCard:AddToggle("Hyperactive", false, function(on)
    Perk.hyper = on
end, {Flag = "FakeHA"})

FakePerksCard:AddToggle("Snake Step", false, function(on)
    Perk.snake = on
end, {Flag = "FakeSS"})

FakePerksCard:AddToggle("No Blood", false, function(on)
    Perk.blood = on
end, {Flag = "FakeNB"})

local vaultClass, vaultOriginal
local function patchVault(on)
    if type(getgc) ~= "function" then
        return
    end
    if not vaultClass then
        for _, entry in ipairs(getgc(true)) do
            if type(entry) == "table" and rawget(entry, "_validateFastVault") and rawget(entry, "_finishVaultOrSlideSpeed") then
                vaultClass = entry
                vaultOriginal = rawget(entry, "_validateFastVault")
                break
            end
        end
    end
    if not vaultClass then
        return
    end
    pcall(function()
        if on then
            vaultClass._validateFastVault = function(self, entry, sprinting)
                local fast, reason = vaultOriginal(self, entry, sprinting)
                if fast then
                    return fast, reason
                end
                return true, reason
            end
        else
            vaultClass._validateFastVault = vaultOriginal
        end
    end)
end

FakePerksCard:AddToggle("Fast Vault", false, function(on)
    Vault.on = on
    task.spawn(patchVault, on)
end, {Flag = "FastVault"})

local function repairRemote()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local group = remotes and remotes:FindFirstChild("Generator")
    return group and group:FindFirstChild("RepairEvent")
end

task.spawn(function()
    local remote
    while _G.MX.ScriptAlive do
        task.wait(0.12)
        if Boost.on then
            remote = remote and remote.Parent and remote or repairRemote()
            local character = localPlayer.Character
            local point = _G.MX.RepairPoint
            local busy = character and character:FindFirstChild("CheckInterractable")
            if remote and point and point.Parent and busy and busy:GetAttribute("isRepairing") == true then
                local id = busy:GetAttribute("RepairRequestId")
                for _ = 1, Boost.level do
                    remote:FireServer(point, true, nil, id, character)
                end
            end
        end
    end
end)

GenCard:AddToggle("Gen Boost", false, function(on)
    Boost.on = on
end, {Flag = "GenBoost"})

GenCard:AddSlider("Boost Power", 1, 4, 2, function(value)
    Boost.level = math.floor(value)
end, {Increment = 1, Flag = "GenBoostPower"})

local function bind(attr, default, down)
    local raw = localPlayer:GetAttribute(attr)
    if typeof(raw) ~= "string" or raw == "" then
        raw = default
    end
    local mouse = raw:match("^MouseButton(%d)$")
    if mouse then
        local camera = workspace.CurrentCamera
        VirtualInputManager:SendMouseButtonEvent(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2, tonumber(mouse) - 1, down, game, 0)
        return
    end
    local ok, key = pcall(function()
        return Enum.KeyCode[raw]
    end)
    if ok and key then
        VirtualInputManager:SendKeyEvent(down, key, false, game)
    end
end

local function tap(attr, default)
    bind(attr, default, true)
    task.wait(0.05)
    bind(attr, default, false)
end

local function nearestKiller(root, range)
    local best, bestDistance = nil, range
    for _, player in ipairs(Players:GetPlayers()) do
        local character = player ~= localPlayer and player.Team and player.Team.Name == "Killer" and player.Character
        local killerRoot = character and character:FindFirstChild("HumanoidRootPart")
        if killerRoot then
            local distance = (killerRoot.Position - root.Position).Magnitude
            if distance <= bestDistance then
                best, bestDistance = killerRoot, distance
            end
        end
    end
    return best
end

local function faceFor(root, target, seconds)
    local started = os.clock()
    while os.clock() - started < seconds and root.Parent and target.Parent do
        local goal = Vector3.new(target.Position.X, root.Position.Y, target.Position.Z)
        if (goal - root.Position).Magnitude > 0.3 then
            root.CFrame = CFrame.lookAt(root.Position, goal)
        end
        RunService.Heartbeat:Wait()
    end
end

local function shieldTool(character)
    local tool = character:FindFirstChild("Riot Shield")
    if tool then
        return tool
    end
    local backpack = localPlayer:FindFirstChildOfClass("Backpack")
    return backpack and backpack:FindFirstChild("Riot Shield")
end

local function rush(character, root, killerRoot, humanoid)
    local tool = shieldTool(character)
    if not tool then
        return false
    end
    if tool.Parent ~= character then
        humanoid:EquipTool(tool)
        task.wait(0.35)
    end
    faceFor(root, killerRoot, 0.15)
    tap("kb_item", "MouseButton2")
    local started = os.clock()
    task.spawn(faceFor, root, killerRoot, 1.4)
    task.wait(3.2)
    if os.clock() - started >= 3.2 and character.Parent then
        tap("kb_item", "MouseButton2")
    end
    return true
end

task.spawn(function()
    while _G.MX.ScriptAlive do
        task.wait(0.2)
        if Shield.on and isSurvivor() and os.clock() >= Shield.busyUntil then
            local character = localPlayer.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            if root and humanoid and humanoid.Health >= humanoid.MaxHealth * 0.5
                and not character:GetAttribute("Knocked") and not character:GetAttribute("IsCarried")
                and not character:GetAttribute("IsHooked") and not character:GetAttribute("Trapped") then
                local killerRoot = nearestKiller(root, Shield.range)
                if killerRoot then
                    Shield.busyUntil = os.clock() + 15
                    pcall(rush, character, root, killerRoot, humanoid)
                end
            end
        end
    end
end)

ShieldCard:AddToggle("Auto Riot Shield", false, function(on)
    Shield.on = on
end, {Flag = "AutoRiotShield"})

ShieldCard:AddSlider("Shield Range", 15, 60, 35, function(value)
    Shield.range = value
end, {Increment = 1, Flag = "ShieldRange"})

local realStats = {}
_G.MX.RealWallet = realStats

local function customStat(attribute, title, flag)
    local fake
    realStats[attribute] = localPlayer:GetAttribute(attribute)

    local function enforce()
        if fake ~= nil and localPlayer:GetAttribute(attribute) ~= fake then
            localPlayer:SetAttribute(attribute, fake)
        end
    end

    localPlayer:GetAttributeChangedSignal(attribute):Connect(function()
        local current = localPlayer:GetAttribute(attribute)
        if fake ~= nil and current == fake then
            return
        end
        realStats[attribute] = current
        enforce()
    end)

    StatsCard:AddTextbox("Change " .. title, "angka bebas, kosong untuk reset", function(text)
        local value = tonumber((tostring(text):gsub("[%s,]", "")))
        if value then
            if fake == nil then
                realStats[attribute] = localPlayer:GetAttribute(attribute)
            end
            fake = value
            enforce()
        elseif fake ~= nil then
            fake = nil
            localPlayer:SetAttribute(attribute, realStats[attribute])
        end
    end, {Flag = flag})
end

customStat("Level", "Level", "ChangeLevel")
customStat("Screws", "Screws", "ChangeScrews")
customStat("Gears", "Gears", "ChangeGears")

local Name = {value = nil, original = setmetatable({}, {__mode = "k"}), hooked = setmetatable({}, {__mode = "k"})}

local function escape(text)
    return (text:gsub("%p", "%%%0"))
end

local function swapLabel(label)
    local original = Name.original[label]
    if not Name.value then
        if original and label.Text ~= original then
            label.Text = original
        end
        Name.original[label] = nil
        return
    end
    local text = label.Text
    local changed = text
    local replacement = Name.value:gsub("%%", "%%%%")
    for _, real in ipairs({localPlayer.DisplayName, localPlayer.Name}) do
        if real ~= "" and changed:find(real, 1, true) then
            changed = changed:gsub(escape(real), replacement)
        end
    end
    if changed ~= text then
        Name.original[label] = original or text
        label.Text = changed
    end
end

local function watchLabel(label)
    if not (label:IsA("TextLabel") or label:IsA("TextButton")) then
        return
    end
    if not Name.hooked[label] then
        Name.hooked[label] = label:GetPropertyChangedSignal("Text"):Connect(function()
            if Name.value then
                swapLabel(label)
            end
        end)
    end
    swapLabel(label)
end

local function applyName()
    local character = localPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        humanoid.DisplayName = Name.value or localPlayer.DisplayName
    end
    local gui = localPlayer:FindFirstChildOfClass("PlayerGui")
    if gui then
        for _, descendant in ipairs(gui:GetDescendants()) do
            watchLabel(descendant)
        end
    end
end

task.spawn(function()
    local gui = localPlayer:WaitForChild("PlayerGui")
    gui.DescendantAdded:Connect(function(descendant)
        if Name.value then
            watchLabel(descendant)
        end
    end)
end)

localPlayer.CharacterAdded:Connect(function()
    if Name.value then
        task.wait(0.5)
        applyName()
    end
end)

StatsCard:AddTextbox("Change Name", "nama baru, kosong untuk reset", function(text)
    text = tostring(text)
    Name.value = text ~= "" and text or nil
    applyName()
end, {Flag = "ChangeName"})
end
