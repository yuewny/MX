return function(ctx)
local Players, RunService, localPlayer = ctx.Players, ctx.RunService, ctx.localPlayer
local MXTrack = getgenv().MXHUB_Track or function(c) return c end

local COLORS = {
    calm = Color3.fromRGB(0, 170, 255),
    near = Color3.fromRGB(255, 190, 60),
    danger = Color3.fromRGB(255, 70, 80),
    cooldown = Color3.fromRGB(170, 170, 180),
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
    local nearestDistance
    for _, player in ipairs(Players:GetPlayers()) do
        local killerRoot = player ~= localPlayer and isKiller(player) and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if killerRoot then
            local distance = (killerRoot.Position - root.Position).Magnitude
            if distance <= radius + WARN_RANGE then
                if not nearestDistance or distance < nearestDistance then
                    nearestDistance = distance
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
end))
end