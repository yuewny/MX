return function(ctx)
local ReplicatedStorage, localPlayer = ctx.ReplicatedStorage, ctx.localPlayer
local FakePerksCard, UserCard = ctx.FakePerksCard, ctx.UserCard

local Speed = _G.MX.Speed

local Perk = {hyper = false, hyperBonus = 0.15}
local Vault = {on = false}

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

local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local TOTAL_CAP = 1.2
local RAMP_UP_PER_SECOND = 0.5
local QUANTUM = 0.005
local NEAR_ACTION_RANGE = 9
local BLOCKED = {"IsStunned", "Immobile", "IsCarried", "IsCarrying", "Knocked", "IsHooked", "Trapped", "Ragdolled", "Locked", "ForensicsLaunch", "ChainsawRushActive", "Frenzy", "Pursuit", "AC_MovementGraceUntil"}
local ACTION_FLAGS = {"isVaulting", "isSliding", "isDroppingPallet", "isRepairing", "isHealing", "isUnhooking", "isExiting"}
local AIRBORNE = {
    [Enum.HumanoidStateType.Freefall] = true,
    [Enum.HumanoidStateType.Jumping] = true,
    [Enum.HumanoidStateType.Climbing] = true,
    [Enum.HumanoidStateType.Swimming] = true,
    [Enum.HumanoidStateType.Seated] = true,
    [Enum.HumanoidStateType.Flying] = true,
}

local actionParts, actionPartsAt = {}, 0
local function nearAction(position)
    local now = os.clock()
    if now - actionPartsAt > 2 then
        actionPartsAt = now
        table.clear(actionParts)
        for _, tag in ipairs({"VaultPoint", "PalletPoint", "pallet"}) do
            for _, instance in ipairs(CollectionService:GetTagged(tag)) do
                local part = instance:IsA("BasePart") and instance or (instance:IsA("Model") and instance.PrimaryPart) or instance:FindFirstChildWhichIsA("BasePart", true)
                if part then
                    actionParts[#actionParts + 1] = part
                end
            end
        end
    end
    for _, part in ipairs(actionParts) do
        if part.Parent and (part.Position - position).Magnitude < NEAR_ACTION_RANGE then
            return true
        end
    end
    return false
end

local function actionBusy(character, root)
    if not (character and root) then
        return true
    end
    for _, attribute in ipairs(BLOCKED) do
        local value = character:GetAttribute(attribute)
        if attribute == "AC_MovementGraceUntil" then
            if type(value) == "number" and value > workspace:GetServerTimeNow() then
                return true
            end
        elseif value == true then
            return true
        end
    end
    local gate = character:FindFirstChild("CheckInterractable")
    if gate then
        for _, flag in ipairs(ACTION_FLAGS) do
            if gate:GetAttribute(flag) then
                return true
            end
        end
    end
    if CollectionService:HasTag(root, "doing action") then
        return true
    end
    return nearAction(root.Position)
end

local function movingOnGround(humanoid, root)
    if not (humanoid and root) or humanoid.Health <= 0 then
        return false
    end
    if humanoid.MoveDirection.Magnitude < 0.1 or AIRBORNE[humanoid:GetState()] then
        return false
    end
    local velocity = root.AssemblyLinearVelocity
    return Vector3.new(velocity.X, 0, velocity.Z).Magnitude < 45
end

local function externalSpeed(character)
    local svc = speedService()
    if not (svc and svc.get) then
        return 1
    end
    local ok, total = pcall(svc.get, character)
    if not ok or type(total) ~= "number" then
        return 1
    end
    local native = applied.MXHUB_Native and applied.MXHUB_Native.value or 1
    local hyper = applied.MXHUB_Hyper and applied.MXHUB_Hyper.value or 1
    return total / (native * hyper)
end

local ramp = 1
task.spawn(function()
    while _G.MX.ScriptAlive do
        local dt = RunService.Heartbeat:Wait()
        local character = localPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local survivor = isSurvivor()
        local crouching = character ~= nil and character:GetAttribute("Crouching") == true
        local sprinting = character ~= nil and character:GetAttribute("Sprinting") == true

        local busy = actionBusy(character, root)
        local hyperValue = Perk.hyper and survivor and not busy and not crouching and not sprinting and 1 + Perk.hyperBonus or nil

        local want = 1
        if Speed.Enabled and not busy and not crouching and movingOnGround(humanoid, root) and math.abs(externalSpeed(character) - 1) <= 0.01 then
            local percent = math.clamp(tonumber(Speed.Percent) or 6, 0, 15) / 100
            want = math.max(1, math.min(1 + percent, TOTAL_CAP / (hyperValue or 1)))
        end

        if want <= 1 then
            ramp = 1
        elseif ramp < want then
            ramp = math.min(want, ramp + RAMP_UP_PER_SECOND * dt)
        else
            ramp = want
        end

        local quantized = math.floor(ramp / QUANTUM + 0.5) * QUANTUM
        apply("MXHUB_Native", character, quantized > 1.004 and quantized or nil)
        apply("MXHUB_Hyper", character, hyperValue)
    end
    for key in pairs(applied) do
        apply(key, nil, nil)
    end
end)

FakePerksCard:AddToggle("Hyperactive", false, function(on)
    Perk.hyper = on
end, {Flag = "FakeHA"})

FakePerksCard:AddToggle("Hide Blood", false, function(on)
    if _G.MX.HideBlood then
        task.spawn(_G.MX.HideBlood, on)
    end
end, {Flag = "HideBlood"})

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

    UserCard:AddTextbox("Change " .. title, "angka bebas, kosong untuk reset", function(text)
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

UserCard:AddTextbox("Change Name", "nama baru, kosong untuk reset", function(text)
    text = tostring(text)
    Name.value = text ~= "" and text or nil
    applyName()
end, {Flag = "ChangeName"})
end
