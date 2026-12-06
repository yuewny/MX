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

local tags = {}
local function tagFor(player)
    local tag = tags[player]
    if tag then
        return tag
    end
    local gui = Instance.new("BillboardGui")
    gui.Name = "MXHUB_KillerTag"
    gui.AlwaysOnTop = true
    gui.Size = UDim2.fromOffset(110, 26)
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

    tag = {gui = gui, label = label, stroke = stroke}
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
        floorY = hit and hit.Position.Y + 0.2 or root.Position.Y - 2.9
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

    anchor.CFrame = CFrame.new(root.Position.X, groundHeight(root, character), root.Position.Z)
    anchor.Parent = workspace.CurrentCamera

    local flat = CFrame.Angles(math.rad(90), 0, 0)
    ring.Radius = radius
    ring.InnerRadius = radius - RING_WIDTH
    ring.CFrame = flat
    ring.Color3 = color
    ring.Transparency = 0

    for player, info in pairs(seen) do
        local character2 = player.Character
        local tag = tagFor(player)
        tag.gui.Adornee = info.root
        local stunned = character2 and (character2:GetAttribute("IsStunned") == true or character2:GetAttribute("Immobile") == true)
        local tagColor = stunned and COLORS.stun or (info.distance <= radius and COLORS.danger or COLORS.near)
        tag.label.Text = stunned and "STUN" or "KILLER"
        tag.label.TextColor3 = tagColor
        tag.stroke.Color = tagColor
    end
    for player in pairs(tags) do
        if not seen[player] then
            dropTag(player)
        end
    end
end))
end
