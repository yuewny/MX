return function(ctx)
local MXTrack = getgenv().MXHUB_Track or function(c) return c end
local Players, RunService, localPlayer, Card, getGenerators = ctx.Players, ctx.RunService, ctx.localPlayer, ctx.PointerCard, ctx.GetGenerators

local Config = {killerPointer = false, genPointer = false}

local COLORS = {
    killer = Color3.fromRGB(255, 70, 70),
    survivor = Color3.fromRGB(80, 235, 120),
    hurt = Color3.fromRGB(255, 190, 70),
    gen = Color3.fromRGB(255, 220, 60),
}

local function guiParent()
    local ok, hidden = pcall(function()
        return gethui and gethui()
    end)
    return ok and hidden or game:GetService("CoreGui")
end

local gui = Instance.new("ScreenGui")
gui.Name = "MXPointerLayer"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 40
gui.Parent = guiParent()

local pointers = {}
local function pointer(key, color)
    local entry = pointers[key]
    if entry then
        return entry
    end
    local holder = Instance.new("Frame")
    holder.Name = "Pointer"
    holder.AnchorPoint = Vector2.new(0.5, 0.5)
    holder.Size = UDim2.fromOffset(56, 56)
    holder.BackgroundTransparency = 1
    holder.Visible = false
    holder.Parent = gui

    local arrow = Instance.new("TextLabel")
    arrow.AnchorPoint = Vector2.new(0.5, 0.5)
    arrow.Position = UDim2.fromScale(0.5, 0.4)
    arrow.Size = UDim2.fromOffset(30, 30)
    arrow.BackgroundTransparency = 1
    arrow.Font = Enum.Font.GothamBlack
    arrow.Text = "▲"
    arrow.TextSize = 28
    arrow.TextColor3 = color
    arrow.TextStrokeTransparency = 0.3
    arrow.Parent = holder

    local label = Instance.new("TextLabel")
    label.AnchorPoint = Vector2.new(0.5, 0)
    label.Position = UDim2.fromScale(0.5, 0.72)
    label.Size = UDim2.fromOffset(96, 16)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamBold
    label.TextSize = 12
    label.TextColor3 = color
    label.TextStrokeTransparency = 0.35
    label.Parent = holder

    entry = {holder = holder, arrow = arrow, label = label}
    pointers[key] = entry
    return entry
end

local function hidePointer(key)
    local entry = pointers[key]
    if entry then
        entry.holder.Visible = false
    end
end

local function placePointer(key, color, position, text, camera)
    local viewport = camera.ViewportSize
    local relative = camera.CFrame:PointToObjectSpace(position)
    local projected, onScreen = camera:WorldToViewportPoint(position)
    local margin = 60
    local inside = onScreen and projected.X > margin and projected.X < viewport.X - margin and projected.Y > margin and projected.Y < viewport.Y - margin
    if inside then
        hidePointer(key)
        return
    end
    local direction = Vector2.new(relative.X, -relative.Y)
    if relative.Z > 0 then
        direction = -direction
    end
    if direction.Magnitude < 0.001 then
        direction = Vector2.new(0, 1)
    end
    direction = direction.Unit
    local reachX = viewport.X / 2 - margin
    local reachY = viewport.Y / 2 - margin
    local scale = math.min(reachX / math.max(math.abs(direction.X), 0.001), reachY / math.max(math.abs(direction.Y), 0.001))
    local entry = pointer(key, color)
    entry.holder.Position = UDim2.fromOffset(viewport.X / 2 + direction.X * scale, viewport.Y / 2 + direction.Y * scale)
    entry.arrow.Rotation = math.deg(math.atan2(direction.Y, direction.X)) + 90
    entry.arrow.TextColor3 = color
    entry.label.TextColor3 = color
    entry.label.Text = text
    entry.holder.Visible = true
end

local function isKiller(player)
    return player.Team ~= nil and player.Team.Name == "Killer"
end

local connection
connection = MXTrack(RunService.RenderStepped:Connect(function()
    if not _G.MX.ScriptAlive then
        connection:Disconnect()
        gui:Destroy()
        return
    end
    local camera = workspace.CurrentCamera
    local character = localPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local master = _G.MX.ESPConfig.Master
    if not (camera and root and master) then
        for key in pairs(pointers) do
            hidePointer(key)
        end
        return
    end

    if Config.killerPointer then
        for _, player in ipairs(Players:GetPlayers()) do
            local key = "killer" .. player.UserId
            local killerRoot = player ~= localPlayer and isKiller(player) and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            if killerRoot then
                local distance = (killerRoot.Position - root.Position).Magnitude
                placePointer(key, COLORS.killer, killerRoot.Position, string.format("KILLER  %dm", distance), camera)
            else
                hidePointer(key)
            end
        end
    end

    if Config.genPointer then
        local best, bestDistance, bestProgress
        for _, generator in pairs(getGenerators()) do
            local model = generator.model
            local part = generator.part or (model and model:FindFirstChildWhichIsA("BasePart"))
            local progress = model and tonumber(model:GetAttribute("RepairProgress")) or 0
            if part and model.Parent and progress < 100 then
                local distance = (part.Position - root.Position).Magnitude
                if not bestDistance or distance < bestDistance then
                    best, bestDistance, bestProgress = part, distance, progress
                end
            end
        end
        if best then
            placePointer("gen", COLORS.gen, best.Position, string.format("GEN %d%%  %dm", bestProgress, bestDistance), camera)
        else
            hidePointer("gen")
        end
    end
end))

Card:AddToggle("Killer Pointer", false, function(on)
    Config.killerPointer = on
    if not on then
        for key in pairs(pointers) do
            if string.sub(key, 1, 6) == "killer" then
                hidePointer(key)
            end
        end
    end
end, {Flag = "KillerPointer"})

Card:AddToggle("Generator Pointer", false, function(on)
    Config.genPointer = on
    if not on then
        hidePointer("gen")
    end
end, {Flag = "GeneratorPointer"})

end
