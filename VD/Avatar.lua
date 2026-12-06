return function(ctx)
local Card, localPlayer = ctx.AvatarCard, ctx.localPlayer
local MXTrack = getgenv().MXHUB_Track or function(c) return c end

local ASSETS = {
    crown = 10159600649,
    horns = 215718515,
    leg = 139607718,
    korbloxHead = 99223542650102,
}
local LEG_FALLBACK = {mesh = 902942093, overlay = 902843398}
local TAG = "MXAvatar"

local enabled = {headless = false, korbloxHead = false, leg = false, crown = false, horns = false}
local cache = {}

local function load(id)
    if cache[id] ~= nil then
        return cache[id]
    end
    local ok, result = pcall(function()
        return game:GetObjects("rbxassetid://" .. id)
    end)
    cache[id] = ok and type(result) == "table" and result[1] or false
    return cache[id]
end

local function find(root, class)
    if root:IsA(class) then
        return root
    end
    return root:FindFirstChildWhichIsA(class, true)
end

local function marked(character, name)
    return character:FindFirstChild(TAG .. name)
end

local function clear(character, name)
    local item = marked(character, name)
    while item do
        item:Destroy()
        item = marked(character, name)
    end
end

local faceState = setmetatable({}, {__mode = "k"})

local function hideHead(character, hidden)
    local head = character:FindFirstChild("Head")
    if not head then
        return
    end
    head.Transparency = hidden and 1 or 0
    for _, child in ipairs(head:GetChildren()) do
        if child:IsA("Decal") then
            if hidden and faceState[child] == nil then
                faceState[child] = child.Transparency
            end
            child.Transparency = hidden and 1 or (faceState[child] or 0)
        end
    end
end

local function applyHeadMesh(character, on)
    clear(character, "Head")
    local head = character:FindFirstChild("Head")
    if not head then
        return
    end
    if not on then
        hideHead(character, enabled.headless)
        return
    end
    local asset = load(ASSETS.korbloxHead)
    local source = asset and find(asset, "MeshPart")
    if not source then
        return
    end
    hideHead(character, true)
    local clone = source:Clone()
    clone.Name = TAG .. "Head"
    clone.Anchored = false
    clone.CanCollide = false
    clone.CanQuery = false
    clone.CanTouch = false
    clone.Massless = true
    clone.Transparency = 0
    for _, child in ipairs(clone:GetChildren()) do
        if child:IsA("Script") or child:IsA("LocalScript") then
            child:Destroy()
        end
    end
    clone.CFrame = head.CFrame
    local weld = Instance.new("Weld")
    weld.Part0 = head
    weld.Part1 = clone
    weld.Parent = clone
    clone.Parent = character
end

local function applyLeg(character, on)
    clear(character, "Leg")
    if not on then
        return
    end
    for _, child in ipairs(character:GetChildren()) do
        if child:IsA("CharacterMesh") and child.BodyPart == Enum.BodyPart.RightLeg then
            child:Destroy()
        end
    end
    local asset = load(ASSETS.leg)
    local source = asset and find(asset, "CharacterMesh")
    local mesh = Instance.new("CharacterMesh")
    mesh.BodyPart = Enum.BodyPart.RightLeg
    mesh.MeshId = source and source.MeshId or LEG_FALLBACK.mesh
    mesh.OverlayTextureId = source and source.OverlayTextureId or LEG_FALLBACK.overlay
    mesh.BaseTextureId = source and source.BaseTextureId or 0
    mesh.Name = TAG .. "Leg"
    mesh.Parent = character
end

local function applyAccessory(character, name, id, on)
    clear(character, name)
    if not on then
        return
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local asset = load(id)
    local source = asset and find(asset, "Accessory")
    if not (humanoid and source) then
        return
    end
    local clone = source:Clone()
    clone.Name = TAG .. name
    humanoid:AddAccessory(clone)
end

local function refresh()
    local character = localPlayer.Character
    if not character then
        return
    end
    pcall(hideHead, character, enabled.headless or enabled.korbloxHead)
    pcall(applyHeadMesh, character, enabled.korbloxHead)
    pcall(applyLeg, character, enabled.leg)
    pcall(applyAccessory, character, "Crown", ASSETS.crown, enabled.crown)
    pcall(applyAccessory, character, "Horns", ASSETS.horns, enabled.horns)
end

local function change(key)
    return function(on)
        enabled[key] = on
        task.spawn(refresh)
    end
end

MXTrack(localPlayer.CharacterAdded:Connect(function(character)
    character:WaitForChild("Humanoid", 10)
    character:WaitForChild("Head", 10)
    task.wait(1.5)
    for _, on in pairs(enabled) do
        if on then
            refresh()
            break
        end
    end
end))

Card:AddToggle("Headless", false, change("headless"), {Flag = "AvatarHeadless"})
Card:AddToggle("Korblox Head", false, change("korbloxHead"), {Flag = "AvatarKorbloxHead"})
Card:AddToggle("Korblox Leg", false, change("leg"), {Flag = "AvatarKorbloxLeg"})
Card:AddToggle("8-Bit Crown", false, change("crown"), {Flag = "AvatarCrown"})
Card:AddToggle("Fiery Horns", false, change("horns"), {Flag = "AvatarHorns"})
end
