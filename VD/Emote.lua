return function(ctx)
local MXTrack = getgenv().MXHUB_Track or function(c) return c end
    local ExtraCard, lib, localPlayer = ctx.ExtraCard, ctx.lib, ctx.localPlayer
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local UserInputService = game:GetService("UserInputService")
    local HttpService = game:GetService("HttpService")

    local SLOT_COUNT = 8
    local PAGE_SIZE = 12
    local SPAM_DELAY = 0.3
    local EMOTE_LIST_URL = "https://pastebin.com/raw/DVUbsm3x"
    local SAVE_FILE = "MXHUB/emote_slots.json"
    local SLOT_ATTRIBUTE = "OwnsEmoteSlots"
    local PANEL_Z = 10

    local COLOR_ACCENT = Color3.fromRGB(104, 118, 255)
    local COLOR_STOP = Color3.fromRGB(220, 70, 80)

    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local handler = remotes and remotes:FindFirstChild("EmoteHandler")
    local shop = remotes and remotes:FindFirstChild("Shop")
    local canFile = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

    local enabled = false
    local previousAttribute
    local slots = {}
    local emoteList = {}
    local page = 1
    local activeSlot = 1
    local spamName
    local spamming = false
    local bindToken = 0
    local ui = {}
    local conns = {}
    local watchConn
    local created = {}

    local ownedMap
    local extras = {}
    local localTrack, localName, localSound, localConn

    local function assetId(value)
        return value ~= nil and string.match(tostring(value), "%d+") or nil
    end

    local function stopLocal()
        if localConn then
            localConn:Disconnect()
            localConn = nil
        end
        if localTrack then
            pcall(function()
                localTrack:Stop(0.2)
                localTrack:Destroy()
            end)
            localTrack = nil
        end
        if localSound then
            localSound:Destroy()
            localSound = nil
        end
        localName = nil
    end

    local function playLocal(name)
        if localTrack and localTrack.IsPlaying and localName == name then
            return
        end
        local folder = ReplicatedStorage:FindFirstChild("Emotes")
        local entry = folder and folder:FindFirstChild(name)
        local extra = extras[name]
        local animId = assetId(entry and entry:GetAttribute("animationid") or extra and extra.id)
        local char = localPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not (animId and hum and root) or hum.Health <= 0 then
            return
        end
        stopLocal()
        local animator = hum:FindFirstChildOfClass("Animator")
        if not animator then
            animator = Instance.new("Animator")
            animator.Parent = hum
        end
        local anim = Instance.new("Animation")
        anim.AnimationId = "rbxassetid://" .. animId
        local ok, loaded = pcall(animator.LoadAnimation, animator, anim)
        if not ok or not loaded then
            return
        end
        localTrack = loaded
        localName = name
        loaded.Priority = Enum.AnimationPriority.Action4
        loaded.Looped = true
        loaded:Play(0.2)
        local songId = assetId(extra and extra.song)
        if songId then
            localSound = Instance.new("Sound")
            localSound.SoundId = "rbxassetid://" .. songId
            localSound.Looped = true
            localSound.Parent = root
            localSound:Play()
        end
        localConn = MXTrack(game:GetService("RunService").Heartbeat:Connect(function()
            if not (localTrack and localTrack.IsPlaying) or hum.Health <= 0 or hum.MoveDirection.Magnitude > 0.1 then
                stopLocal()
            end
        end))
    end

    local function isOwned(name)
        return ownedMap == nil or ownedMap[name] == true
    end

    local function fire(name)
        if not name or name == "" then
            return
        end
        if isOwned(name) then
            if handler then
                handler:FireServer(name)
            end
        else
            playLocal(name)
        end
    end

    local function saveSlots()
        if canFile then
            local copy = {}
            for index = 1, SLOT_COUNT do
                copy[index] = slots[index] or ""
            end
            pcall(writefile, SAVE_FILE, HttpService:JSONEncode(copy))
        end
    end

    local function loadSaved()
        if not canFile then
            return nil
        end
        local okExists, exists = pcall(isfile, SAVE_FILE)
        if not (okExists and exists) then
            return nil
        end
        local okRead, body = pcall(readfile, SAVE_FILE)
        if not okRead then
            return nil
        end
        local okJson, data = pcall(HttpService.JSONDecode, HttpService, body)
        return okJson and type(data) == "table" and data or nil
    end

    local function fetchEmotes()
        local folder = ReplicatedStorage:FindFirstChild("Emotes")
        local getOwned = shop and shop:FindFirstChild("GetOwnedEmotes")
        if getOwned then
            local ok, result = pcall(getOwned.InvokeServer, getOwned)
            if ok and type(result) == "table" then
                ownedMap = result
            end
        end
        local seen, list = {}, {}
        if folder then
            for _, child in ipairs(folder:GetChildren()) do
                if child:IsA("Folder") and not seen[child.Name] then
                    seen[child.Name] = true
                    list[#list + 1] = child.Name
                end
            end
        end
        local okGet, body = pcall(game.HttpGet, game, EMOTE_LIST_URL)
        local okJson, data = false, nil
        if okGet then
            okJson, data = pcall(HttpService.JSONDecode, HttpService, body)
        end
        if okJson and type(data) == "table" then
            for _, entry in pairs(data) do
                local label = tostring(entry.name or entry.id or "")
                local lower = string.lower(label)
                local id = assetId(entry.id)
                if id and id ~= "0" and not lower:find("emotold") and not lower:find("modelold") and not seen[label] then
                    seen[label] = true
                    extras[label] = entry
                    list[#list + 1] = label
                end
            end
        end
        table.sort(list)
        return list
    end

    local function pageCount()
        return math.max(1, math.ceil(#emoteList / PAGE_SIZE))
    end

    local function slotTitle(index)
        local slot = ui.wheel and ui.wheel:FindFirstChild(tostring(index))
        local frame = slot and slot:FindFirstChild("Frame")
        return frame and frame:FindFirstChild("title")
    end

    local function applySlots()
        for index = 1, SLOT_COUNT do
            local title = slotTitle(index)
            if title and slots[index] and title.Text ~= slots[index] then
                title.Text = slots[index]
            end
        end
    end

    local function refresh()
        if not ui.list then
            return
        end
        for index, cell in ipairs(ui.cells) do
            local name = emoteList[(page - 1) * PAGE_SIZE + index]
            cell.Visible = name ~= nil
            if name then
                cell.Text = name
                cell.BackgroundColor3 = name == spamName and COLOR_ACCENT or Color3.new(0, 0, 0)
                cell.BackgroundTransparency = name == spamName and 0.2 or 0.45
            end
        end
        ui.header.Text = "Slot " .. activeSlot .. "  ·  " .. page .. "/" .. pageCount()
        ui.spam.Text = spamming and "■" or "▶  Spam"
        ui.spam.BackgroundColor3 = spamming and COLOR_STOP or COLOR_ACCENT
        ui.spam.BackgroundTransparency = 0.15
        if ui.play then
            ui.playText.Text = spamming and "■" or "▶"
            ui.playText.TextColor3 = spamming and COLOR_STOP or Color3.new(1, 1, 1)
        end
    end

    local function stopSpam()
        spamming = false
        refresh()
    end

    local function startSpam()
        local target = spamName or slots[activeSlot]
        if not target or target == "" then
            return
        end
        spamName = target
        spamming = true
        refresh()
        task.spawn(function()
            while spamming and enabled do
                fire(spamName)
                task.wait(SPAM_DELAY)
            end
        end)
    end

    local function toggleSpam()
        if spamming then
            stopSpam()
        else
            startSpam()
        end
    end

    local function make(class, props, parent)
        local object = Instance.new(class)
        for key, value in pairs(props) do
            object[key] = value
        end
        object.Parent = parent
        return object
    end

    local function listButton(props, parent, style)
        props.AutoButtonColor = true
        props.BorderSizePixel = 0
        props.BackgroundColor3 = props.BackgroundColor3 or Color3.new(0, 0, 0)
        props.BackgroundTransparency = props.BackgroundTransparency or 0.45
        props.Font = style.Font
        props.TextColor3 = style.Color
        props.TextScaled = true
        local object = make("TextButton", props, parent)
        make("UICorner", {CornerRadius = UDim.new(0, 6)}, object)
        make("UITextSizeConstraint", {MaxTextSize = style.Max or 16, MinTextSize = 6}, object)
        make("UIPadding", {
            PaddingLeft = UDim.new(0, 3),
            PaddingRight = UDim.new(0, 3),
            PaddingTop = UDim.new(0, 2),
            PaddingBottom = UDim.new(0, 2)
        }, object)
        return object
    end

    local function clearBindings()
        for _, conn in ipairs(conns) do
            conn:Disconnect()
        end
        conns = {}
        for _, object in ipairs(created) do
            if object.Parent then
                object:Destroy()
            end
        end
        created = {}
        ui = {}
    end

    local function buildList(wheel, style)
        local list = make("Frame", {
            Name = "MXEmoteList",
            Position = UDim2.new(1.04, 0, 0.04, 0),
            Size = UDim2.new(0.8, 0, 0.92, 0),
            BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 0.4,
            BorderSizePixel = 0
        }, wheel)
        make("UICorner", {CornerRadius = UDim.new(0, 10)}, list)
        make("UIPadding", {
            PaddingLeft = UDim.new(0.04, 0),
            PaddingRight = UDim.new(0.04, 0),
            PaddingTop = UDim.new(0.03, 0),
            PaddingBottom = UDim.new(0.03, 0)
        }, list)
        created[#created + 1] = list

        ui.list = list
        ui.header = make("TextLabel", {
            Size = UDim2.new(1, 0, 0.09, 0),
            BackgroundTransparency = 1,
            Font = style.Font,
            TextColor3 = style.Color,
            TextScaled = true,
            Text = ""
        }, list)
        make("UITextSizeConstraint", {MaxTextSize = 16, MinTextSize = 6}, ui.header)

        local grid = make("Frame", {
            Position = UDim2.new(0, 0, 0.11, 0),
            Size = UDim2.new(1, 0, 0.68, 0),
            BackgroundTransparency = 1
        }, list)
        make("UIGridLayout", {
            CellSize = UDim2.new(0.3, 0, 0.22, 0),
            CellPadding = UDim2.new(0.05, 0, 0.04, 0),
            SortOrder = Enum.SortOrder.LayoutOrder
        }, grid)

        ui.cells = {}
        for index = 1, PAGE_SIZE do
            local cell = listButton({LayoutOrder = index, Text = ""}, grid, style)
            cell.Activated:Connect(function()
                local name = emoteList[(page - 1) * PAGE_SIZE + index]
                if name then
                    slots[activeSlot] = name
                    spamName = name
                    applySlots()
                    saveSlots()
                    refresh()
                end
            end)
            ui.cells[index] = cell
        end

        local bar = make("Frame", {
            Position = UDim2.new(0, 0, 0.82, 0),
            Size = UDim2.new(1, 0, 0.16, 0),
            BackgroundTransparency = 1
        }, list)
        local prev = listButton({Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(0.26, 0, 1, 0), Text = "<"}, bar, style)
        ui.spam = listButton({Position = UDim2.new(0.3, 0, 0, 0), Size = UDim2.new(0.4, 0, 1, 0), Text = ""}, bar, style)
        local nextButton = listButton({Position = UDim2.new(0.74, 0, 0, 0), Size = UDim2.new(0.26, 0, 1, 0), Text = ">"}, bar, style)

        prev.Activated:Connect(function()
            page = page <= 1 and pageCount() or page - 1
            refresh()
        end)
        nextButton.Activated:Connect(function()
            page = page >= pageCount() and 1 or page + 1
            refresh()
        end)
        ui.spam.Activated:Connect(toggleSpam)

        for _, descendant in ipairs(list:GetDescendants()) do
            if descendant:IsA("GuiObject") then
                descendant.ZIndex = PANEL_Z
            end
        end
        list.ZIndex = PANEL_Z
    end

    local function buildPlayButton(gameGui)
        local holder = gameGui:FindFirstChild("emotebut")
        local source = holder and holder:FindFirstChild("emote")
        if not source then
            return
        end
        if not UserInputService.TouchEnabled then
            holder.Visible = true
        end
        local play = source:Clone()
        play.Name = "MXPlay"
        local width = source.Size.X
        play.Position = UDim2.new(
            source.Position.X.Scale - width.Scale * 1.15,
            source.Position.X.Offset - width.Offset * 1.15,
            source.Position.Y.Scale,
            source.Position.Y.Offset
        )
        local icon = play:FindFirstChild("icon")
        if icon then
            icon.Visible = false
        end
        ui.playText = make("TextLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(0.6, 0.6),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextScaled = true,
            TextColor3 = Color3.new(1, 1, 1),
            Text = "▶",
            ZIndex = play.ZIndex + 1
        }, play)
        play.Parent = holder
        play.Activated:Connect(toggleSpam)
        ui.play = play
        created[#created + 1] = play
    end

    local function bind(gameGui)
        bindToken = bindToken + 1
        local token = bindToken
        clearBindings()
        local wheel = gameGui:WaitForChild("EmoteWheelvip", 5)
        if not wheel or token ~= bindToken or not enabled then
            return
        end
        ui.wheel = wheel

        local style = {Font = Enum.Font.GothamBold, Color = Color3.new(1, 1, 1)}
        local firstTitle
        for _ = 1, 30 do
            firstTitle = slotTitle(1)
            if firstTitle and firstTitle.Text ~= "" then
                break
            end
            task.wait(0.1)
        end
        if token ~= bindToken or not enabled then
            return
        end
        if firstTitle then
            style.Font = firstTitle.Font
            style.Color = firstTitle.TextColor3
        end

        local saved = loadSaved()
        for index = 1, SLOT_COUNT do
            local title = slotTitle(index)
            local current = slots[index]
            if not current and saved and type(saved[index]) == "string" and saved[index] ~= "" then
                current = saved[index]
            end
            if not current and title and title.Text ~= "" then
                current = title.Text
            end
            slots[index] = current
        end
        local used = {}
        for index = 1, SLOT_COUNT do
            if slots[index] then
                used[slots[index]] = true
            end
        end
        local cursor = 1
        for index = 1, SLOT_COUNT do
            if not slots[index] then
                while emoteList[cursor] and used[emoteList[cursor]] do
                    cursor = cursor + 1
                end
                slots[index] = emoteList[cursor]
                used[slots[index] or ""] = true
            end
        end

        for index = 1, SLOT_COUNT do
            local slot = wheel:FindFirstChild(tostring(index))
            local title = slotTitle(index)
            if slot and title then
                conns[#conns + 1] = title:GetPropertyChangedSignal("Text"):Connect(function()
                    if enabled and slots[index] and title.Text ~= slots[index] then
                        title.Text = slots[index]
                    end
                end)
                conns[#conns + 1] = slot.MouseButton1Click:Connect(function()
                    activeSlot = index
                    spamName = slots[index]
                    if spamName and not isOwned(spamName) then
                        playLocal(spamName)
                    end
                    refresh()
                end)
            end
        end
        applySlots()
        buildList(wheel, style)
        buildPlayButton(gameGui)
        refresh()
    end

    local function watchGui()
        local playerGui = localPlayer:WaitForChild("PlayerGui")
        local existing = playerGui:FindFirstChild("Emotes")
        if existing then
            task.spawn(bind, existing)
        end
        watchConn = MXTrack(playerGui.ChildAdded:Connect(function(child)
            if enabled and child.Name == "Emotes" then
                task.spawn(bind, child)
            end
        end))
    end

    local function setEnabled(on)
        if on == enabled then
            return
        end
        enabled = on
        if on then
            previousAttribute = localPlayer:GetAttribute(SLOT_ATTRIBUTE)
            localPlayer:SetAttribute(SLOT_ATTRIBUTE, true)
            task.spawn(function()
                emoteList = fetchEmotes()
                if enabled then
                    watchGui()
                end
            end)
        else
            spamming = false
            stopLocal()
            bindToken = bindToken + 1
            if watchConn then
                watchConn:Disconnect()
                watchConn = nil
            end
            clearBindings()
            localPlayer:SetAttribute(SLOT_ATTRIBUTE, previousAttribute)
        end
    end

    ExtraCard:AddToggle("Emote", false, function(on)
        setEnabled(on)
    end, {Flag = "EmoteCustomPanel"})

    lib.API.Track(function()
        setEnabled(false)
    end)
end
