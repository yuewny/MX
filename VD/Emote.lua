return function(ctx)
local MXTrack = getgenv().MXHUB_Track or function(c) return c end
    local ExtraCard, lib, localPlayer = ctx.ExtraCard, ctx.lib, ctx.localPlayer
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local HttpService = game:GetService("HttpService")
    local CoreGui = game:GetService("CoreGui")

    local SLOT_COUNT = 8
    local PAGE_SIZE = 12
    local SPAM_DELAY = 0.3
    local SAVE_FILE = "MXHUB/emote_slots.json"

    local COLOR_BG = Color3.fromRGB(20, 21, 28)
    local COLOR_PANEL = Color3.fromRGB(30, 32, 42)
    local COLOR_CELL = Color3.fromRGB(42, 45, 58)
    local COLOR_ACCENT = Color3.fromRGB(104, 118, 255)
    local COLOR_TEXT = Color3.fromRGB(235, 237, 245)
    local COLOR_MUTED = Color3.fromRGB(150, 154, 172)
    local COLOR_STOP = Color3.fromRGB(220, 70, 80)

    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local handler = remotes and remotes:FindFirstChild("EmoteHandler")
    local shop = remotes and remotes:FindFirstChild("Shop")

    local canFile = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

    local slots = {}
    local emoteList = {}
    local page = 1
    local activeSlot = 1
    local spamName
    local spamming = false
    local enabled = false
    local gui, panel, slotButtons, cellButtons, pageLabel, spamButton, centerLabel, toggleButton, playButton
    local gameHidden = {}
    local hideConns = {}

    local function fire(name)
        if handler and name and name ~= "" then
            handler:FireServer(name)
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
        local ownedMap
        local getOwned = shop and shop:FindFirstChild("GetOwnedEmotes")
        if getOwned then
            local ok, result = pcall(getOwned.InvokeServer, getOwned)
            if ok and type(result) == "table" then
                ownedMap = result
            end
        end
        local list = {}
        if folder then
            for _, child in ipairs(folder:GetChildren()) do
                if child:IsA("Folder") and (not ownedMap or ownedMap[child.Name] == true) then
                    list[#list + 1] = child.Name
                end
            end
        end
        table.sort(list)
        return list
    end

    local function fillDefaultSlots()
        local saved = loadSaved()
        if saved then
            for index = 1, SLOT_COUNT do
                if type(saved[index]) == "string" and saved[index] ~= "" then
                    slots[index] = saved[index]
                end
            end
        end
        local getEquipped = shop and shop:FindFirstChild("GetEquippedEmotes")
        if getEquipped then
            local ok, result = pcall(getEquipped.InvokeServer, getEquipped)
            if ok and type(result) == "table" then
                for key, name in pairs(result) do
                    local index = tonumber(key)
                    if index and index >= 1 and index <= SLOT_COUNT and type(name) == "string" and name ~= "" and not slots[index] then
                        slots[index] = name
                    end
                end
            end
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
                if emoteList[cursor] then
                    slots[index] = emoteList[cursor]
                    used[emoteList[cursor]] = true
                end
            end
        end
    end

    local function pageCount()
        return math.max(1, math.ceil(#emoteList / PAGE_SIZE))
    end

    local function refresh()
        if not gui then
            return
        end
        for index, slotButton in ipairs(slotButtons) do
            local stroke = slotButton:FindFirstChildOfClass("UIStroke")
            slotButton.Text = slots[index] or "-"
            stroke.Color = index == activeSlot and COLOR_ACCENT or COLOR_CELL
            stroke.Thickness = index == activeSlot and 2.5 or 1
        end
        for index, cell in ipairs(cellButtons) do
            local name = emoteList[(page - 1) * PAGE_SIZE + index]
            cell.Visible = name ~= nil
            if name then
                cell.Text = name
                cell.BackgroundColor3 = name == spamName and COLOR_ACCENT or COLOR_CELL
            end
        end
        pageLabel.Text = "Page " .. page .. " / " .. pageCount()
        centerLabel.Text = "Slot " .. activeSlot
        spamButton.Text = spamming and "■  Stop" or "▶  Spam Emote"
        spamButton.BackgroundColor3 = spamming and COLOR_STOP or COLOR_ACCENT
        playButton.Text = spamming and "■" or "▶"
        playButton.TextColor3 = spamming and COLOR_STOP or COLOR_TEXT
        playButton.UIStroke.Color = spamming and COLOR_STOP or COLOR_ACCENT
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

    local function make(class, props, parent)
        local object = Instance.new(class)
        for key, value in pairs(props) do
            object[key] = value
        end
        object.Parent = parent
        return object
    end

    local function round(object, radius)
        make("UICorner", {CornerRadius = UDim.new(0, radius)}, object)
    end

    local function button(props, parent)
        local radius = props.Radius or 8
        props.Radius = nil
        props.AutoButtonColor = true
        props.BorderSizePixel = 0
        props.Font = props.Font or Enum.Font.GothamMedium
        props.TextColor3 = props.TextColor3 or COLOR_TEXT
        local object = make("TextButton", props, parent)
        round(object, radius)
        return object
    end

    local function setPanelOpen(open)
        if not gui then
            return
        end
        panel.Visible = open
        toggleButton.Text = open and "✕" or "🙂"
        if open then
            task.spawn(function()
                local list = fetchEmotes()
                if gui and #list > 0 then
                    emoteList = list
                    page = math.min(page, pageCount())
                    refresh()
                end
            end)
        end
    end

    local function buildGui()
        gui = make("ScreenGui", {
            Name = "MXEmotePanel",
            ResetOnSpawn = false,
            DisplayOrder = 60,
            IgnoreGuiInset = true,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        })
        local okParent = pcall(function()
            gui.Parent = CoreGui
        end)
        if not okParent then
            gui.Parent = localPlayer:WaitForChild("PlayerGui")
        end

        toggleButton = button({
            Name = "Toggle",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -14, 0.35, 0),
            Size = UDim2.fromOffset(46, 46),
            BackgroundColor3 = COLOR_BG,
            Text = "🙂",
            TextSize = 24,
            Radius = 23
        }, gui)
        make("UIStroke", {Color = COLOR_ACCENT, Thickness = 1.5}, toggleButton)

        playButton = button({
            Name = "Play",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -68, 0.35, 0),
            Size = UDim2.fromOffset(46, 46),
            BackgroundColor3 = COLOR_BG,
            Text = "▶",
            TextSize = 20,
            Radius = 23
        }, gui)
        make("UIStroke", {Color = COLOR_ACCENT, Thickness = 1.5}, playButton)

        panel = make("Frame", {
            Name = "Panel",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(560, 320),
            BackgroundColor3 = COLOR_BG,
            BorderSizePixel = 0,
            Visible = false
        }, gui)
        round(panel, 14)
        make("UIStroke", {Color = COLOR_CELL, Thickness = 1}, panel)
        local scale = make("UIScale", {}, panel)

        local function fitScale()
            local camera = workspace.CurrentCamera
            if camera then
                local view = camera.ViewportSize
                scale.Scale = math.clamp(math.min(view.X / 600, view.Y / 350), 0.5, 1.2)
            end
        end
        fitScale()
        local camera = workspace.CurrentCamera
        if camera then
            MXTrack(camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScale))
        end

        local ring = make("Frame", {
            Name = "Ring",
            Position = UDim2.fromOffset(10, 10),
            Size = UDim2.fromOffset(300, 300),
            BackgroundTransparency = 1
        }, panel)

        local hub = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(150, 150),
            Size = UDim2.fromOffset(70, 70),
            BackgroundColor3 = COLOR_PANEL,
            BorderSizePixel = 0
        }, ring)
        round(hub, 35)
        centerLabel = make("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 14,
            TextColor3 = COLOR_MUTED,
            Text = "Slot 1"
        }, hub)

        slotButtons = {}
        for index = 1, SLOT_COUNT do
            local angle = math.rad((index - 1) * 360 / SLOT_COUNT)
            local slot = button({
                Name = tostring(index),
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromOffset(150 + 112 * math.sin(angle), 150 - 112 * math.cos(angle)),
                Size = UDim2.fromOffset(76, 76),
                BackgroundColor3 = COLOR_PANEL,
                TextSize = 12,
                TextWrapped = true,
                Text = "-",
                Radius = 38
            }, ring)
            make("UIStroke", {Color = COLOR_CELL, Thickness = 1}, slot)
            make("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, slot)
            slot.Activated:Connect(function()
                activeSlot = index
                if slots[index] then
                    spamName = slots[index]
                    fire(slots[index])
                end
                refresh()
            end)
            slotButtons[index] = slot
        end

        local side = make("Frame", {
            Name = "Side",
            Position = UDim2.fromOffset(322, 10),
            Size = UDim2.fromOffset(230, 300),
            BackgroundTransparency = 1
        }, panel)

        pageLabel = make("TextLabel", {
            Size = UDim2.new(1, 0, 0, 22),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 13,
            TextColor3 = COLOR_MUTED,
            Text = "Page 1 / 1"
        }, side)

        local grid = make("Frame", {
            Position = UDim2.fromOffset(0, 28),
            Size = UDim2.fromOffset(230, 194),
            BackgroundTransparency = 1
        }, side)
        make("UIGridLayout", {
            CellSize = UDim2.fromOffset(72, 44),
            CellPadding = UDim2.fromOffset(7, 7),
            SortOrder = Enum.SortOrder.LayoutOrder
        }, grid)

        cellButtons = {}
        for index = 1, PAGE_SIZE do
            local cell = button({
                LayoutOrder = index,
                BackgroundColor3 = COLOR_CELL,
                TextSize = 11,
                TextWrapped = true,
                Text = ""
            }, grid)
            make("UIPadding", {PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4)}, cell)
            cell.Activated:Connect(function()
                local name = emoteList[(page - 1) * PAGE_SIZE + index]
                if name then
                    slots[activeSlot] = name
                    spamName = name
                    saveSlots()
                    refresh()
                end
            end)
            cellButtons[index] = cell
        end

        local bar = make("Frame", {
            Position = UDim2.fromOffset(0, 234),
            Size = UDim2.fromOffset(230, 42),
            BackgroundTransparency = 1
        }, side)

        local prev = button({
            Size = UDim2.fromOffset(50, 42),
            BackgroundColor3 = COLOR_CELL,
            TextSize = 20,
            Text = "<"
        }, bar)
        spamButton = button({
            Position = UDim2.fromOffset(55, 0),
            Size = UDim2.fromOffset(120, 42),
            BackgroundColor3 = COLOR_ACCENT,
            TextSize = 13,
            Font = Enum.Font.GothamBold,
            Text = "▶  Spam Emote"
        }, bar)
        local nextButton = button({
            Position = UDim2.fromOffset(180, 0),
            Size = UDim2.fromOffset(50, 42),
            BackgroundColor3 = COLOR_CELL,
            TextSize = 20,
            Text = ">"
        }, bar)

        make("TextLabel", {
            Position = UDim2.fromOffset(0, 282),
            Size = UDim2.new(1, 0, 0, 16),
            BackgroundTransparency = 1,
            Font = Enum.Font.Gotham,
            TextSize = 11,
            TextColor3 = COLOR_MUTED,
            Text = "Pick a slot, then pick an emote"
        }, side)

        prev.Activated:Connect(function()
            page = page <= 1 and pageCount() or page - 1
            refresh()
        end)
        nextButton.Activated:Connect(function()
            page = page >= pageCount() and 1 or page + 1
            refresh()
        end)
        spamButton.Activated:Connect(function()
            if spamming then
                stopSpam()
            else
                startSpam()
            end
        end)
        playButton.Activated:Connect(function()
            if spamming then
                stopSpam()
            else
                startSpam()
            end
        end)
        toggleButton.Activated:Connect(function()
            setPanelOpen(not panel.Visible)
        end)

        refresh()
    end

    local function hideScreenGui(node)
        if node and node:IsA("ScreenGui") then
            if gameHidden[node] == nil then
                gameHidden[node] = node.Enabled
            end
            node.Enabled = false
            hideConns[#hideConns + 1] = node:GetPropertyChangedSignal("Enabled"):Connect(function()
                if enabled and node.Enabled then
                    node.Enabled = false
                end
            end)
        end
    end

    local function hideGameGui()
        local playerGui = localPlayer:FindFirstChild("PlayerGui")
        if not playerGui then
            return
        end
        hideScreenGui(playerGui:FindFirstChild("Emotes"))
        local mobile = playerGui:FindFirstChild("Survivor-mob")
        local wheel = mobile and mobile:FindFirstChild("EmoteWheel")
        if wheel and wheel:IsA("GuiObject") then
            wheel.Visible = false
            hideConns[#hideConns + 1] = wheel:GetPropertyChangedSignal("Visible"):Connect(function()
                if enabled and wheel.Visible then
                    wheel.Visible = false
                end
            end)
        end
        hideConns[#hideConns + 1] = playerGui.ChildAdded:Connect(function(child)
            if enabled and child.Name == "Emotes" then
                task.defer(hideScreenGui, child)
            end
        end)
    end

    local function restoreGameGui()
        for _, conn in ipairs(hideConns) do
            conn:Disconnect()
        end
        hideConns = {}
        for node, state in pairs(gameHidden) do
            if node.Parent then
                node.Enabled = state
            end
        end
        gameHidden = {}
    end

    local function setEnabled(on)
        if on == enabled then
            return
        end
        enabled = on
        if on then
            hideGameGui()
            if #emoteList == 0 then
                emoteList = fetchEmotes()
                fillDefaultSlots()
            end
            buildGui()
        else
            spamming = false
            restoreGameGui()
            if gui then
                gui:Destroy()
                gui = nil
            end
        end
    end

    ExtraCard:AddToggle("Emote", false, function(on)
        setEnabled(on)
    end, {Flag = "EmoteCustomPanel"})

    lib.API.Track(function()
        setEnabled(false)
    end)
end
