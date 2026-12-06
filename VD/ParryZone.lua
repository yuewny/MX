return function(ctx)
local Players, RunService, localPlayer = ctx.Players, ctx.RunService, ctx.localPlayer
local MXTrack = getgenv().MXHUB_Track or function(c) return c end

local COLORS = {
    calm = Color3.fromRGB(0, 170, 255),
    near = Color3.fromRGB(255, 190, 60),
    danger = Color3.fromRGB(255, 70, 80),
    cooldown = Color3.fromRGB(170, 170, 180),
    stun = Color3.fromRGB(90, 255, 170),
}
local WARN_RANGE = 22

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
    part.AlwaysOnTop = false
    part.ZIndex = order
    part.Height = 0.05
    part.Parent = anchor
    return part
end

local RING_WIDTH = 0.22
local ring = cylinder("Ring", 1)

local alert = Instance.new("BillboardGui")
alert.Name = "MXHUB_ZoneAlert"
alert.AlwaysOnTop = true
alert.Size = UDim2.fromOffset(44, 44)
alert.StudsOffset = Vector3.new(0, 4.4, 0)
alert.Enabled = false
alert.Parent = anchor

local badge = Instance.new("Frame")
badge.AnchorPoint = Vector2.new(0.5, 0.5)
badge.Position = UDim2.fromScale(0.5, 0.5)
badge.Size = UDim2.fromOffset(28, 28)
badge.Rotation = 45
badge.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
badge.BackgroundTransparency = 0.15
badge.BorderSizePixel = 0
badge.Parent = alert

local badgeCorner = Instance.new("UICorner")
badgeCorner.CornerRadius = UDim.new(0, 7)
badgeCorner.Parent = badge

local badgeStroke = Instance.new("UIStroke")
badgeStroke.Thickness = 2.5
badgeStroke.Parent = badge

local badgeScale = Instance.new("UIScale")
badgeScale.Parent = badge

local mark = Instance.new("TextLabel")
mark.AnchorPoint = Vector2.new(0.5, 0.5)
mark.Position = UDim2.fromScale(0.5, 0.5)
mark.Size = UDim2.fromOffset(28, 28)
mark.Rotation = -45
mark.BackgroundTransparency = 1
mark.Font = Enum.Font.GothamBlack
mark.Text = "!"
mark.TextSize = 22
mark.Parent = badge

local stunRings = {}
local function stunRingFor(player)
    local ringPart = stunRings[player]
    if ringPart then
        return ringPart
    end
    ringPart = Instance.new("CylinderHandleAdornment")
    ringPart.Name = "MXHUB_StunRing"
    ringPart.AlwaysOnTop = false
    ringPart.Height = 0.05
    ringPart.Radius = 3.4
    ringPart.InnerRadius = 2.7
    ringPart.Color3 = COLORS.stun
    ringPart.CFrame = CFrame.Angles(math.rad(90), 0, 0)
    ringPart.Parent = anchor
    stunRings[player] = ringPart
    return ringPart
end

local function dropStunRing(player)
    local ringPart = stunRings[player]
    if ringPart then
        ringPart:Destroy()
        stunRings[player] = nil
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
        floorY = hit and hit.Position.Y + 0.2 or root.Position.Y - 2.9
    end
    return floorY
end

local function isKiller(player)
    return player.Team ~= nil and player.Team.Name == "Killer"
end

local hidden = true
local function hide()
    if hidden then
        return
    end
    hidden = true
    anchor.Parent = nil
    alert.Enabled = false
    for player in pairs(stunRings) do
        dropStunRing(player)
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

    anchor.CFrame = CFrame.new(root.Position.X, groundHeight(root, character), root.Position.Z)
    anchor.Parent = workspace.CurrentCamera
    hidden = false

    local flat = CFrame.Angles(math.rad(90), 0, 0)
    ring.Radius = radius
    ring.InnerRadius = radius - RING_WIDTH
    ring.CFrame = flat
    ring.Color3 = color
    ring.Transparency = 0

    if nearestDistance then
        local close = nearestDistance <= radius
        local tone = _G.MX.State.ParryCooldown and COLORS.cooldown or (close and COLORS.danger or COLORS.near)
        alert.Adornee = root
        alert.Enabled = true
        badgeStroke.Color = tone
        mark.TextColor3 = tone
        badgeScale.Scale = 1 + (close and 0.12 * math.sin(os.clock() * 9) or 0)
    else
        alert.Enabled = false
    end

    for player, info in pairs(seen) do
        local killerCharacter = player.Character
        local stunned = killerCharacter and (killerCharacter:GetAttribute("IsStunned") == true or killerCharacter:GetAttribute("Immobile") == true)
        if stunned then
            local ringPart = stunRingFor(player)
            ringPart.Adornee = info.root
            ringPart.CFrame = CFrame.new(0, -2.8, 0) * CFrame.Angles(math.rad(90), 0, 0)
            ringPart.Transparency = 0.1 + 0.25 * (0.5 + 0.5 * math.sin(os.clock() * 8))
        else
            dropStunRing(player)
        end
    end
    for player in pairs(stunRings) do
        if not seen[player] then
            dropStunRing(player)
        end
    end
end))
end