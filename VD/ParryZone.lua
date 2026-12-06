return function(ctx)
local Players, RunService, localPlayer = ctx.Players, ctx.RunService, ctx.localPlayer
local MXTrack = getgenv().MXHUB_Track or function(c) return c end

local COLORS = {
    calm = Color3.fromRGB(90, 200, 255),
    near = Color3.fromRGB(255, 190, 60),
    danger = Color3.fromRGB(255, 70, 80),
    cooldown = Color3.fromRGB(170, 170, 180),
    stun = Color3.fromRGB(90, 255, 170),
}
local WARN_RANGE = 22
local MARKERS = 4

local anchor = Instance.new("Part")
anchor.Name = "MXHUB_ZoneAnchor"
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.CastShadow = false
anchor.Transparency = 1
anchor.Size = Vector3.new(1, 1, 1)

local function cylinder(name, order)
    local part = Instance.new("CylinderHandleAdornment")
    part.Name = name
    part.Adornee = anchor
    part.AlwaysOnTop = true
    part.ZIndex = order
    part.Height = 0.05
    part.Parent = anchor
    return part
end

local ring = cylinder("Ring", 3)
local glow = cylinder("Glow", 2)
local fill = cylinder("Fill", 1)
local inner = cylinder("Inner", 2)

local markers = {}
for index = 1, MARKERS do
    local marker = Instance.new("BoxHandleAdornment")
    marker.Name = "Marker" .. index
    marker.Adornee = anchor
    marker.AlwaysOnTop = true
    marker.ZIndex = 4
    marker.Size = Vector3.new(0.7, 0.12, 2.4)
    marker.Parent = anchor
    markers[index] = marker
end

local tags = {}
local function tagFor(player)
    local tag = tags[player]
    if tag then
        return tag
    end
    local gui = Instance.new("BillboardGui")
    gui.Name = "MXHUB_KillerTag"
    gui.AlwaysOnTop = true
    gui.Size = UDim2.fromOffset(150, 44)
    gui.StudsOffset = Vector3.new(0, 4.6, 0)
    gui.Parent = anchor

    local box = Instance.new("Frame")
    box.AnchorPoint = Vector2.new(0.5, 0)
    box.Position = UDim2.fromScale(0.5, 0)
    box.Size = UDim2.new(1, 0, 0, 24)
    box.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
    box.BackgroundTransparency = 0.3
    box.BorderSizePixel = 0
    box.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 7)
    corner.Parent = box
    local stroke = Instance.new("UIStroke")
    stroke.Thickness = 1.5
    stroke.Parent = box

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamBold
    label.TextSize = 13
    label.TextStrokeTransparency = 0.5
    label.Parent = box

    local track = Instance.new("Frame")
    track.AnchorPoint = Vector2.new(0.5, 0)
    track.Position = UDim2.new(0.5, 0, 0, 30)
    track.Size = UDim2.new(0.8, 0, 0, 5)
    track.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
    track.BackgroundTransparency = 0.25
    track.BorderSizePixel = 0
    track.Parent = gui
    local trackCorner = Instance.new("UICorner")
    trackCorner.CornerRadius = UDim.new(1, 0)
    trackCorner.Parent = track
    local bar = Instance.new("Frame")
    bar.Size = UDim2.fromScale(0, 1)
    bar.BorderSizePixel = 0
    bar.Parent = track
    local barCorner = Instance.new("UICorner")
    barCorner.CornerRadius = UDim.new(1, 0)
    barCorner.Parent = bar

    tag = {gui = gui, label = label, stroke = stroke, bar = bar}
    tags[player] = tag
    return tag
end

local function dropTag(player)
    local tag = tags[player]
    if tag then
        tag.gui:Destroy()
        tags[player] = nil
    end
end

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
local floorY, floorAt = 0, 0

local function groundHeight(root, character)
    local now = os.clock()
    if now - floorAt > 0.12 then
        floorAt = now
        floorParams.FilterDescendantsInstances = {character, anchor}
        local hit = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), floorParams)
        floorY = hit and hit.Position.Y + 0.1 or root.Position.Y - 2.9
    end
    return floorY
end

local function isKiller(player)
    return player.Team ~= nil and player.Team.Name == "Killer"
end

local function hide()
    anchor.Parent = nil
    for player in pairs(tags) do
        dropTag(player)
    end
end

local color = COLORS.calm
local connection
connection = MXTrack(RunService.RenderStepped:Connect(function(delta)
    if not _G.MX.ScriptAlive then
        connection:Disconnect()
        anchor:Destroy()
        return
    end
    local config = _G.MX.ParryConfig
    local character = localPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not (config.AutoParry and config.ParryCircle and root) then
        hide()
        return
    end

    local radius = config.ParryRadius
    local nearest, nearestDistance
    local seen = {}
    for _, player in ipairs(Players:GetPlayers()) do
        local killerRoot = player ~= localPlayer and isKiller(player) and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if killerRoot then
            local distance = (killerRoot.Position - root.Position).Magnitude
            if distance <= radius + WARN_RANGE then
                seen[player] = {root = killerRoot, distance = distance}
                if not nearestDistance or distance < nearestDistance then
                    nearest, nearestDistance = player, distance
                end
            end
        end
    end

    local target = COLORS.calm
    if _G.MX.State.ParryCooldown then
        target = COLORS.cooldown
    elseif nearestDistance then
        target = nearestDistance <= radius and COLORS.danger or COLORS.near
    end
    color = color:Lerp(target, math.clamp(delta * 10, 0, 1))

    local clock = os.clock()
    local speed = nearestDistance and nearestDistance <= radius and 7 or 2.4
    local pulse = 0.5 + 0.5 * math.sin(clock * speed)
    anchor.CFrame = CFrame.new(root.Position.X, groundHeight(root, character), root.Position.Z)
    anchor.Parent = workspace.CurrentCamera

    local flat = CFrame.Angles(math.rad(90), 0, 0)
    ring.Radius = radius
    ring.InnerRadius = radius - 0.45
    ring.CFrame = flat
    ring.Color3 = color
    ring.Transparency = 0.05 + 0.15 * pulse
    glow.Radius = radius + 0.9
    glow.InnerRadius = radius - 1.4
    glow.CFrame = flat
    glow.Color3 = color
    glow.Transparency = 0.72 + 0.12 * pulse
    fill.Radius = radius
    fill.InnerRadius = 0
    fill.CFrame = flat
    fill.Color3 = color
    fill.Transparency = nearestDistance and nearestDistance <= radius and 0.8 or 0.93
    inner.Radius = radius * 0.5
    inner.InnerRadius = radius * 0.5 - 0.15
    inner.CFrame = flat
    inner.Color3 = color
    inner.Transparency = 0.6

    for index, marker in ipairs(markers) do
        local angle = clock * 0.9 + (index - 1) * math.pi * 2 / MARKERS
        marker.CFrame = CFrame.new(math.cos(angle) * radius, 0.05, math.sin(angle) * radius) * CFrame.Angles(0, -angle, 0)
        marker.Color3 = color
        marker.Transparency = 0.1
    end

    for player, info in pairs(seen) do
        local character2 = player.Character
        local tag = tagFor(player)
        tag.gui.Adornee = info.root
        local stunned = character2 and (character2:GetAttribute("IsStunned") == true or character2:GetAttribute("Immobile") == true)
        local tagColor = stunned and COLORS.stun or (info.distance <= radius and COLORS.danger or COLORS.near)
        tag.label.Text = string.format(stunned and "STUN  %dm" or "KILLER  %dm", info.distance)
        tag.label.TextColor3 = tagColor
        tag.stroke.Color = tagColor
        tag.bar.BackgroundColor3 = tagColor
        tag.bar.Size = UDim2.fromScale(math.clamp(1 - (info.distance - radius) / WARN_RANGE, 0.04, 1), 1)
    end
    for player in pairs(tags) do
        if not seen[player] then
            dropTag(player)
        end
    end
end))
end
