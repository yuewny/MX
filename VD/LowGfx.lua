return function(ctx)
local RunService, Lighting, lib = ctx.RunService, game:GetService("Lighting"), ctx.lib
local MXTrack = getgenv().MXHUB_Track or function(c) return c end

local FRAME_BUDGET = 0.004
local KEEP_MATERIALS = {
    [Enum.Material.SmoothPlastic] = true,
    [Enum.Material.Neon] = true,
    [Enum.Material.ForceField] = true,
}

local state = {enabled = false, saved = {}, queue = {}, head = 1, seen = setmetatable({}, {__mode = "k"}), world = nil}

local function remember(instance, property, value)
    state.saved[#state.saved + 1] = {instance, property, value}
end

local function change(instance, property, value)
    local ok, old = pcall(function()
        return instance[property]
    end)
    if ok and old ~= value then
        remember(instance, property, old)
        pcall(function()
            instance[property] = value
        end)
    end
end

local function isOurs(instance)
    local node = instance
    while node and node ~= game do
        if string.sub(node.Name, 1, 5) == "MXHUB" or string.sub(node.Name, 1, 2) == "MX" and node:IsA("ScreenGui") then
            return true
        end
        node = node.Parent
    end
    return false
end

local function inAvatar(instance)
    local model = instance:FindFirstAncestorWhichIsA("Model")
    while model and model ~= workspace do
        if model:FindFirstChildOfClass("Humanoid") then
            return true
        end
        model = model.Parent and model.Parent:FindFirstAncestorWhichIsA("Model")
    end
    return false
end

local EMITTERS = {"ParticleEmitter", "Trail", "Beam", "Smoke", "Fire", "Sparkles", "Explosion"}
local EFFECTS = {"BloomEffect", "BlurEffect", "DepthOfFieldEffect", "SunRaysEffect", "ColorCorrectionEffect"}

local function matches(instance, classes)
    for _, class in ipairs(classes) do
        if instance:IsA(class) then
            return true
        end
    end
    return false
end

local function process(instance)
    if state.seen[instance] or not instance.Parent then
        return
    end
    state.seen[instance] = true
    if matches(instance, EMITTERS) then
        if not isOurs(instance) then
            change(instance, "Enabled", false)
        end
    elseif matches(instance, EFFECTS) then
        change(instance, "Enabled", false)
    elseif instance:IsA("Atmosphere") or instance:IsA("Clouds") then
        remember(instance, "Parent", instance.Parent)
        instance.Parent = nil
    elseif instance:IsA("BasePart") then
        if isOurs(instance) then
            return
        end
        change(instance, "CastShadow", false)
        if instance:IsA("MeshPart") then
            pcall(function()
                change(instance, "RenderFidelity", Enum.RenderFidelity.Performance)
            end)
        end
        if not inAvatar(instance) then
            if not KEEP_MATERIALS[instance.Material] then
                change(instance, "Material", Enum.Material.SmoothPlastic)
            end
            change(instance, "Reflectance", 0)
            if instance:IsA("MeshPart") then
                change(instance, "TextureID", "")
            end
        end
    elseif instance:IsA("Decal") or instance:IsA("Texture") then
        if not isOurs(instance) and not inAvatar(instance) then
            change(instance, "Texture", "")
        end
    elseif instance:IsA("SurfaceAppearance") then
        if not inAvatar(instance) then
            remember(instance, "Parent", instance.Parent)
            instance.Parent = nil
        end
    elseif instance:IsA("SpecialMesh") then
        if not inAvatar(instance) then
            change(instance, "TextureId", "")
        end
    end
end

local function enqueue(instance)
    state.queue[#state.queue + 1] = instance
end

local function enqueueWorld()
    table.clear(state.seen)
    state.queue, state.head = {}, 1
    for _, root in ipairs({workspace, Lighting}) do
        for _, descendant in ipairs(root:GetDescendants()) do
            state.queue[#state.queue + 1] = descendant
        end
    end
end

local function applyGlobals()
    if state.world then
        return
    end
    state.world = {
        shadows = Lighting.GlobalShadows,
        technology = nil,
        quality = nil,
    }
    Lighting.GlobalShadows = false
    pcall(function()
        state.world.technology = gethiddenproperty and gethiddenproperty(Lighting, "Technology")
        if sethiddenproperty then
            sethiddenproperty(Lighting, "Technology", Enum.Technology.Compatibility)
        end
    end)
    pcall(function()
        state.world.quality = settings().Rendering.QualityLevel
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)
    pcall(function()
        local terrain = workspace:FindFirstChildOfClass("Terrain")
        if terrain and sethiddenproperty then
            sethiddenproperty(terrain, "Decoration", false)
        end
        if terrain then
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
        end
    end)
end

local function restoreGlobals()
    local world = state.world
    if not world then
        return
    end
    state.world = nil
    pcall(function()
        Lighting.GlobalShadows = world.shadows
    end)
    pcall(function()
        if world.technology and sethiddenproperty then
            sethiddenproperty(Lighting, "Technology", world.technology)
        end
    end)
    pcall(function()
        if world.quality then
            settings().Rendering.QualityLevel = world.quality
        end
    end)
end

local worker
local function startWorker()
    if worker then
        return
    end
    worker = MXTrack(RunService.Heartbeat:Connect(function()
        if not state.enabled then
            return
        end
        local started = os.clock()
        local queue = state.queue
        while state.head <= #queue and os.clock() - started < FRAME_BUDGET do
            local instance = queue[state.head]
            queue[state.head] = false
            state.head = state.head + 1
            if instance then
                process(instance)
            end
        end
        if state.head > #queue and #queue > 0 then
            state.queue, state.head = {}, 1
        end
    end))
end

local streamer
local function restoreAll()
    state.enabled = false
    if streamer then
        streamer:Disconnect()
        streamer = nil
    end
    local saved = state.saved
    state.saved = {}
    state.queue, state.head = {}, 1
    table.clear(state.seen)
    for index = #saved, 1, -1 do
        local entry = saved[index]
        pcall(function()
            entry[1][entry[2]] = entry[3]
        end)
        if index % 400 == 0 then
            task.wait()
        end
    end
    restoreGlobals()
end

local function toggle(on)
    if on == state.enabled then
        return
    end
    if not on then
        restoreAll()
        return
    end
    state.enabled = true
    applyGlobals()
    startWorker()
    task.spawn(enqueueWorld)
    streamer = MXTrack(workspace.DescendantAdded:Connect(function(descendant)
        if state.enabled then
            enqueue(descendant)
        end
    end))
end

local function rescan()
    if state.enabled then
        task.spawn(enqueueWorld)
    end
end

_G.MX.LowGfx = {toggle = toggle, rescan = rescan}
lib.API.Track(restoreAll)
end
