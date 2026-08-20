--[[
    NEF31 HUB - V10.9 FINAL ULTIMATE EDITION
    Clean Modular Local Framework (Fully Fixed Scope & All Features Integrated)
]]

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local VirtualUser = game:GetService("VirtualUser")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

--------------------------------------------------
-- GLOBAL BUCKET & INSTANCE CLEANUP
--------------------------------------------------

local function GetGlobalBucket()
    if type(getgenv) == "function" then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then
            return env
        end
    end
    if type(shared) == "table" then
        return shared
    end
    return nil
end

local GLOBAL_NAME = "NEF31_V10_INSTANCE"
local globalBucket = GetGlobalBucket()
local oldInstance = globalBucket and globalBucket[GLOBAL_NAME]

if oldInstance and type(oldInstance.Destroy) == "function" then
    pcall(function()
        oldInstance:Destroy()
    end)
end

--------------------------------------------------
-- FORWARD DECLARATIONS (Scope & Reference Safety)
--------------------------------------------------

local CharacterManager = {}
local ConnectionManager = {}
local InstanceManager = {}
local TargetExploits = {}

--------------------------------------------------
-- ENGINE STATE & CONFIG
--------------------------------------------------

local Engine = {
    Alive = true,

    Config = {
        WalkSpeed = 16,
        JumpPower = 50,
        InfJump = false,
        Noclip = false,
        GodMode = false,
        Fly = false,
        FlySpeed = 50,
        ClickTP = false,
        
        InfStamina = false,
        FastAttack = false,
        HitChainExploit = true,
        InstantInteract = true,
        AntiAFK = true,

        ESP = false,
        Highlight = false,
        NameESP = false,
        DistanceESP = false,
        HealthESP = false,
        FOV = 70,
        Fullbright = false,
        Aimbot = false,
        TargetLock = false,

        HitboxSize = 2,
        Debug = false,
    },

    SelectedTarget = nil,

    Character = {
        Model = nil,
        Humanoid = nil,
        RootPart = nil,
    },

    Connections = {},
    Instances = {},
    Original = {},
    State = {
        CameraToken = 0,
        CharacterToken = 0,
        InfoAccumulator = 0,
        LastAttackTick = 0,
    },

    UI = {
        ScreenGui = nil,
        MainFrame = nil,
    }
}

if type(getgenv) == "function" then
    pcall(function()
        local env = getgenv()
        if type(env) == "table" then
            env[GLOBAL_NAME] = Engine
        end
    end)
end

if type(shared) == "table" then
    shared[GLOBAL_NAME] = Engine
end

--------------------------------------------------
-- UTILITY & SAFETY HELPERS
--------------------------------------------------

local function Log(category, message, force)
    if not Engine.Config.Debug and not force then return end
    print(string.format("[NEF31][%s] %s", tostring(category), tostring(message)))
end

local function SafeSetProperty(object, propertyName, value)
    if object == nil or propertyName == nil then return false end
    return pcall(function() object[propertyName] = value end)
end

local function CountConnections()
    local count = 0
    for _ in pairs(Engine.Connections) do count += 1 end
    return count
end

--------------------------------------------------
-- CONNECTION & INSTANCE MANAGERS
--------------------------------------------------

function ConnectionManager:Add(name, connection)
    self:Remove(name)
    if connection then Engine.Connections[name] = connection end
    return connection
end

function ConnectionManager:Remove(name)
    local connection = Engine.Connections[name]
    if connection then
        pcall(function() connection:Disconnect() end)
        Engine.Connections[name] = nil
    end
end

function ConnectionManager:Clear()
    for name, connection in pairs(Engine.Connections) do
        pcall(function() if connection and connection.Disconnect then connection:Disconnect() end end)
        Engine.Connections[name] = nil
    end
end

function InstanceManager:Add(instance)
    table.insert(Engine.Instances, instance)
    return instance
end

function InstanceManager:Clear()
    for i = #Engine.Instances, 1, -1 do
        local instance = Engine.Instances[i]
        if instance then
            pcall(function()
                local isInstance = typeof and typeof(instance) == "Instance" or true
                if isInstance and instance.Destroy then instance:Destroy() end
            end)
        end
        Engine.Instances[i] = nil
    end
end

--------------------------------------------------
-- CHARACTER MANAGER
--------------------------------------------------

function CharacterManager:Clear()
    Engine.Character.Model = nil
    Engine.Character.Humanoid = nil
    Engine.Character.RootPart = nil
end

function CharacterManager:Load(character)
    self:Clear()
    if not character or not character.Parent then return false end

    local humanoidOk, humanoid = pcall(function() return character:WaitForChild("Humanoid", 4) end)
    if not humanoidOk or not humanoid then return false end

    local rootOk, root = pcall(function() return character:WaitForChild("HumanoidRootPart", 4) end)
    if not rootOk or not root then return false end

    if not Engine.Alive then return false end

    Engine.Character.Model = character
    Engine.Character.Humanoid = humanoid
    Engine.Character.RootPart = root

    self:ApplyMovement()
    return true
end

function CharacterManager:ApplyMovement()
    local humanoid = Engine.Character.Humanoid
    if not humanoid or not humanoid.Parent then return end

    pcall(function()
        humanoid.WalkSpeed = Engine.Config.WalkSpeed
        if humanoid.UseJumpPower then
            humanoid.JumpPower = Engine.Config.JumpPower
        else
            humanoid.JumpHeight = math.max(1, Engine.Config.JumpPower / 7)
        end
    end)
end

--------------------------------------------------
-- ORIGINAL VALUES
--------------------------------------------------

local function SaveOriginalValues()
    local humanoid = Engine.Character.Humanoid
    if humanoid then
        if Engine.Original.WalkSpeed == nil then Engine.Original.WalkSpeed = humanoid.WalkSpeed end
        if Engine.Original.UseJumpPower == nil then Engine.Original.UseJumpPower = humanoid.UseJumpPower end
        if Engine.Original.JumpPower == nil then Engine.Original.JumpPower = humanoid.JumpPower end
        if Engine.Original.JumpHeight == nil then Engine.Original.JumpHeight = humanoid.JumpHeight end
    end

    if Engine.Original.FOV == nil and Camera then
        Engine.Original.FOV = Camera.FieldOfView
    end

    if Engine.Original.Lighting == nil then
        Engine.Original.Lighting = {
            Brightness = Lighting.Brightness,
            ClockTime = Lighting.ClockTime,
            FogEnd = Lighting.FogEnd,
            GlobalShadows = Lighting.GlobalShadows,
            Ambient = Lighting.Ambient,
            OutdoorAmbient = Lighting.OutdoorAmbient,
        }
    end
end

--------------------------------------------------
-- TARGET EXPLOITS
--------------------------------------------------

function TargetExploits:TeleportToTarget()
    local target = Engine.SelectedTarget
    if not target or not target.Character then return false end
    local targetRoot = target.Character:FindFirstChild("HumanoidRootPart")
    local myRoot = Engine.Character.RootPart
    if targetRoot and myRoot then
        myRoot.CFrame = targetRoot.CFrame + Vector3.new(0, 3, 0)
        return true
    end
    return false
end

function TargetExploits:SpectateTarget(state)
    if state then
        local target = Engine.SelectedTarget
        if target and target.Character then
            local hum = target.Character:FindFirstChildOfClass("Humanoid")
            if hum and Camera then Camera.CameraSubject = hum end
        end
    else
        if Engine.Character.Humanoid and Camera then Camera.CameraSubject = Engine.Character.Humanoid end
    end
end

--------------------------------------------------
-- ON-HIT MULTI-VECTOR EXPLOIT CHAIN
--------------------------------------------------

local function ApplyHitChainExploit(enemyRoot, enemyHumanoid)
    if not Engine.Config.HitChainExploit or not enemyRoot then return end
    
    pcall(function()
        enemyRoot.Velocity = Vector3.new(math.random(-5000, 5000), 8000, math.random(-5000, 5000))
        enemyRoot.RotVelocity = Vector3.new(99999, 99999, 99999)
        
        local currentCFrame = enemyRoot.CFrame
        enemyRoot.CFrame = currentCFrame + Vector3.new(0, -300, 0)
        
        task.delay(0.05, function()
            if enemyRoot and enemyRoot.Parent then
                enemyRoot.CFrame = currentCFrame + Vector3.new(math.random(-20, 20), 100, math.random(-20, 20))
            end
        end)

        if enemyHumanoid then
            enemyHumanoid.PlatformStand = true
            task.delay(0.5, function()
                if enemyHumanoid and enemyHumanoid.Parent then
                    enemyHumanoid.PlatformStand = false
                end
            end)
        end
    end)
end

ConnectionManager:Add("ToolHitListener", RunService.Heartbeat:Connect(function()
    if not Engine.Config.HitChainExploit or not Engine.Character.Model then return end
    
    pcall(function()
        local tool = Engine.Character.Model:FindFirstChildOfClass("Tool")
        if tool then
            for _, part in pairs(tool:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.Touched:Connect(function(hit)
                        local enemyModel = hit.Parent
                        if enemyModel and enemyModel ~= Engine.Character.Model then
                            local enemyHumanoid = enemyModel:FindFirstChildOfClass("Humanoid")
                            local enemyRoot = enemyModel:FindFirstChild("HumanoidRootPart")
                            if enemyHumanoid and enemyRoot then
                                ApplyHitChainExploit(enemyRoot, enemyHumanoid)
                            end
                        end
                    end)
                end
            end
        end
    end)
end))

--------------------------------------------------
-- WORKING EXPLOITS & PIPELINES
--------------------------------------------------

ConnectionManager:Add("FlyPipeline", RunService.RenderStepped:Connect(function()
    if not Engine.Config.Fly or not Engine.Character.RootPart or not Camera then return end
    pcall(function()
        local root = Engine.Character.RootPart
        local camCFrame = Camera.CFrame
        local moveDir = Vector3.new()

        if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += camCFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= camCFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += camCFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= camCFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir += Vector3.new(0, 1, 0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then moveDir -= Vector3.new(0, 1, 0) end

        if moveDir.Magnitude > 0 then
            root.Velocity = moveDir.Unit * Engine.Config.FlySpeed
        else
            root.Velocity = Vector3.new(0, 0.1, 0)
        end
    end)
end))

ConnectionManager:Add("ClickTP", UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed or not Engine.Config.ClickTP then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
        pcall(function()
            local mouse = LocalPlayer:GetMouse()
            if mouse and mouse.Hit and Engine.Character.RootPart then
                Engine.Character.RootPart.CFrame = CFrame.new(mouse.Hit.Position + Vector3.new(0, 3, 0))
            end
        end)
    end
end))

local function ApplyFOV()
    if Camera and Camera.CameraType ~= Enum.CameraType.Scriptable then
        SafeSetProperty(Camera, "FieldOfView", Engine.Config.FOV)
    end
end

ConnectionManager:Add("CameraMonitor", Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    Camera = Workspace.CurrentCamera
    ApplyFOV()
end))

local function ApplyFullbright()
    if Engine.Config.Fullbright then
        SafeSetProperty(Lighting, "Brightness", 2)
        SafeSetProperty(Lighting, "ClockTime", 14)
        SafeSetProperty(Lighting, "FogEnd", 100000)
        SafeSetProperty(Lighting, "GlobalShadows", false)
        SafeSetProperty(Lighting, "Ambient", Color3.new(1, 1, 1))
        SafeSetProperty(Lighting, "OutdoorAmbient", Color3.new(1, 1, 1))
    else
        local original = Engine.Original.Lighting
        if not original then return end
        SafeSetProperty(Lighting, "Brightness", original.Brightness)
        SafeSetProperty(Lighting, "ClockTime", original.ClockTime)
        SafeSetProperty(Lighting, "FogEnd", original.FogEnd)
        SafeSetProperty(Lighting, "GlobalShadows", original.GlobalShadows)
        SafeSetProperty(Lighting, "Ambient", original.Ambient)
        SafeSetProperty(Lighting, "OutdoorAmbient", original.OutdoorAmbient)
    end
end

local function SetupAntiAFK()
    ConnectionManager:Remove("AntiAFK")
    ConnectionManager:Add("AntiAFK", LocalPlayer.Idled:Connect(function()
        if not Engine.Config.AntiAFK then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end))
end

ConnectionManager:Add("InfJumpInput", UserInputService.JumpRequest:Connect(function()
    if Engine.Config.InfJump and Engine.Character.Humanoid then
        pcall(function() Engine.Character.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end)
    end
end))

ConnectionManager:Add("PlayerStatePipeline", RunService.Heartbeat:Connect(function()
    if not Engine.Alive then return end

    if Engine.Config.GodMode and Engine.Character.Humanoid then
        pcall(function() Engine.Character.Humanoid.Health = Engine.Character.Humanoid.MaxHealth end)
    end

    if Engine.Config.InfStamina and Engine.Character.Model then
        pcall(function()
            for _, v in pairs(Engine.Character.Model:GetDescendants()) do
                if (v.Name:lower():find("stamina") or v.Name:lower():find("energy")) and (v:IsA("NumberValue") or v:IsA("IntValue")) then
                    v.Value = 100
                end
            end
        end)
    end
end))

ConnectionManager:Add("NoclipPipeline", RunService.Stepped:Connect(function()
    if Engine.Config.Noclip and Engine.Character.Model then
        pcall(function()
            for _, v in pairs(Engine.Character.Model:GetDescendants()) do
                if v:IsA("BasePart") then v.CanCollide = false end
            end
        end)
    end
end))

ConnectionManager:Add("HitboxPipeline", RunService.Heartbeat:Connect(function()
    if Engine.Config.HitboxSize > 2 then
        pcall(function()
            for _, p in pairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character then
                    local root = p.Character:FindFirstChild("HumanoidRootPart")
                    if root then
                        root.Size = Vector3.new(Engine.Config.HitboxSize, Engine.Config.HitboxSize, Engine.Config.HitboxSize)
                        root.Transparency = 0.6
                    end
                end
            end
        end)
    end
end))

ConnectionManager:Add("FastAttackPipeline", RunService.Heartbeat:Connect(function()
    if not Engine.Config.FastAttack or not Engine.Character.Model then return end
    local currentTime = tick()
    if currentTime - Engine.State.LastAttackTick >= 0.28 then
        Engine.State.LastAttackTick = currentTime
        pcall(function()
            local tool = Engine.Character.Model:FindFirstChildOfClass("Tool")
            if tool then tool:Activate() end
        end)
    end
end))

ConnectionManager:Add("AimbotPipeline", RunService.RenderStepped:Connect(function()
    if (Engine.Config.Aimbot or Engine.Config.TargetLock) and Camera then
        pcall(function()
            local closest, minDist = nil, math.huge
            local mousePos = UserInputService:GetMouseLocation()
            for _, p in pairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character then
                    local head = p.Character:FindFirstChild("Head")
                    if head then
                        local screenPos, onScreen = Camera:WorldToViewportPoint(head.Position)
                        if onScreen then
                            local dist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                            if dist < minDist then
                                minDist = dist
                                closest = head
                            end
                        end
                    end
                end
            end
            if closest then
                Camera.CFrame = CFrame.new(Camera.CFrame.Position, closest.Position)
            end
        end)
    end
end))

ConnectionManager:Add("ESPPipeline", RunService.RenderStepped:Connect(function()
    if not Engine.Config.ESP then
        for _, p in pairs(Players:GetPlayers()) do
            if p.Character then
                local hl = p.Character:FindFirstChild("NefHighlight")
                if hl then hl:Destroy() end
                local head = p.Character:FindFirstChild("Head")
                if head then
                    local tag = head:FindFirstChild("NefTag")
                    if tag then tag:Destroy() end
                end
            end
        end
        return
    end

    for _, p in pairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local hl = p.Character:FindFirstChild("NefHighlight")
            if Engine.Config.Highlight and not hl then
                hl = Instance.new("Highlight", p.Character)
                hl.Name = "NefHighlight"
                hl.FillColor = Color3.fromRGB(212, 175, 55)
            elseif not Engine.Config.Highlight and hl then
                hl:Destroy()
            end

            local head = p.Character:FindFirstChild("Head")
            if head then
                local bill = head:FindFirstChild("NefTag")
                if not bill then
                    bill = Instance.new("BillboardGui", head)
                    bill.Name = "NefTag"
                    bill.Size = UDim2.new(0, 140, 0, 40)
                    bill.StudsOffset = Vector3.new(0, 2.3, 0)
                    bill.AlwaysOnTop = true

                    local txt = Instance.new("TextLabel", bill)
                    txt.Name = "Text"
                    txt.Size = UDim2.new(1, 0, 1, 0)
                    txt.BackgroundTransparency = 1
                    txt.TextColor3 = Color3.fromRGB(212, 175, 55)
                    txt.Font = Enum.Font.GothamBold
                    txt.TextSize = 11
                end

                local label = bill:FindFirstChild("Text")
                if label then
                    local info = ""
                    if Engine.Config.NameESP then info = info .. p.Name end
                    if Engine.Config.DistanceESP and Engine.Character.RootPart then
                        local dist = math.floor((Engine.Character.RootPart.Position - p.Character.HumanoidRootPart.Position).Magnitude)
                        info = info .. " [" .. dist .. "m]"
                    end
                    if Engine.Config.HealthESP then
                        local hum = p.Character:FindFirstChildOfClass("Humanoid")
                        if hum then info = info .. " HP: " .. math.floor(hum.Health) end
                    end
                    label.Text = info
                end
            end
        end
    end
end))

ConnectionManager:Add("InstantInteract", Workspace.DescendantAdded:Connect(function(v)
    if Engine.Config.InstantInteract and v:IsA("ProximityPrompt") then
        v.HoldDuration = 0
    end
end))

--------------------------------------------------
-- CONFIG HELPERS
--------------------------------------------------

local function SetConfig(key, value)
    if Engine.Config[key] == nil then return false end
    Engine.Config[key] = value

    if key == "WalkSpeed" or key == "JumpPower" then
        CharacterManager:ApplyMovement()
    elseif key == "FOV" then
        ApplyFOV()
    elseif key == "Fullbright" then
        ApplyFullbright()
    elseif key == "AntiAFK" then
        SetupAntiAFK()
    end
    return true
end

--------------------------------------------------
-- GUI ARCHITECTURE & COMPONENTS
--------------------------------------------------

local UI = {}
local GOLD = Color3.fromRGB(212, 175, 55)
local DARK = Color3.fromRGB(12, 12, 12)
local PANEL = Color3.fromRGB(22, 22, 22)
local TEXT = Color3.fromRGB(220, 220, 220)
local MUTED = Color3.fromRGB(150, 150, 150)

function UI:Corner(instance, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 6)
    c.Parent = instance
    return c
end

function UI:Stroke(instance)
    local s = Instance.new("UIStroke")
    s.Color = GOLD
    s.Thickness = 1
    s.Transparency = 0.35
    s.Parent = instance
    return s
end

function UI:Label(parent, text, size)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, 0, 0, size or 30)
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = TEXT
    l.Font = Enum.Font.GothamMedium
    l.TextSize = 13
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = parent
    return l
end

function UI:Button(parent, text)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 34)
    b.BackgroundColor3 = PANEL
    b.Text = text
    b.TextColor3 = TEXT
    b.Font = Enum.Font.GothamMedium
    b.TextSize = 12
    b.TextXAlignment = Enum.TextXAlignment.Left
    b.AutoButtonColor = false
    self:Corner(b)
    self:Stroke(b)
    b.Parent = parent
    return b
end

function UI:Toggle(parent, title, configKey)
    local b = self:Button(parent, "  " .. title .. " : [ OFF ]")
    local function Refresh()
        if Engine.Config[configKey] then
            b.Text = "  " .. title .. " : [ ON ]"
            b.BackgroundColor3 = GOLD
            b.TextColor3 = DARK
        else
            b.Text = "  " .. title .. " : [ OFF ]"
            b.BackgroundColor3 = PANEL
            b.TextColor3 = TEXT
        end
    end
    ConnectionManager:Add("UI_" .. configKey, b.MouseButton1Click:Connect(function()
        SetConfig(configKey, not Engine.Config[configKey])
        Refresh()
    end))
    Refresh()
    return b
end

function UI:Slider(parent, title, configKey, min, max)
    local container = Instance.new("Frame")
    container.Size = UDim2.new(1, 0, 0, 58)
    container.BackgroundTransparency = 1
    container.Parent = parent

    local label = self:Label(container, "", 24)
    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, 0, 0, 8)
    bar.Position = UDim2.new(0, 0, 0, 32)
    bar.BackgroundColor3 = PANEL
    bar.BorderSizePixel = 0
    bar.Parent = container
    self:Corner(bar, 4)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = GOLD
    fill.BorderSizePixel = 0
    fill.Parent = bar
    self:Corner(fill, 4)

    local dragging = false
    local range = math.max(max - min, 1)

    local function Render(val)
        val = math.clamp(math.floor(val + 0.5), min, max)
        label.Text = string.format("%s : %d", title, val)
        local pct = math.clamp((val - min) / range, 0, 1)
        fill.Size = UDim2.new(pct, 0, 1, 0)
    end

    local function Update(inputX)
        if bar.AbsoluteSize.X <= 0 then return end
        local pct = math.clamp((inputX - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        local val = min + ((max - min) * pct)
        val = math.clamp(math.floor(val + 0.5), min, max)
        SetConfig(configKey, val)
        Render(val)
    end

    ConnectionManager:Add("SliderBegan_" .. configKey, bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            Update(input.Position.X)
        end
    end))

    ConnectionManager:Add("SliderEnded_" .. configKey, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    ConnectionManager:Add("SliderChanged_" .. configKey, UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            Update(input.Position.X)
        end
    end))

    Render(Engine.Config[configKey])
    return container
end

local function CreateTab(parent)
    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, 0, 1, 0)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.Visible = false
    scroll.Parent = parent

    local padding = Instance.new("UIPadding")
    padding.PaddingTop = UDim.new(0, 4)
    padding.PaddingBottom = UDim.new(0, 8)
    padding.Parent = scroll

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 7)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll

    ConnectionManager:Add("Canvas_" .. tostring(scroll), layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        scroll.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 12)
    end))
    return scroll
end

--------------------------------------------------
-- BUILD GUI
--------------------------------------------------

local function BuildGUI()
    if Engine.UI.ScreenGui then
        pcall(function() Engine.UI.ScreenGui:Destroy() end)
        Engine.UI.ScreenGui = nil
    end

    InstanceManager:Clear()

    local ok, err = xpcall(function()
        local screenGui = InstanceManager:Add(Instance.new("ScreenGui"))
        screenGui.Name = "Nef31_EnterpriseHub"
        screenGui.ResetOnSpawn = false
        screenGui.IgnoreGuiInset = true
        screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

        pcall(function() screenGui.Parent = CoreGui end)
        if not screenGui.Parent then screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
        Engine.UI.ScreenGui = screenGui

        local main = InstanceManager:Add(Instance.new("Frame"))
        main.Name = "Main"
        main.Size = UDim2.new(0, 430, 0, 540)
        main.Position = UDim2.new(0.5, -215, 0.5, -270)
        main.BackgroundColor3 = DARK
        main.Active = true
        main.Draggable = true
        main.Parent = screenGui

        UI:Corner(main, 10)
        UI:Stroke(main)
        Engine.UI.MainFrame = main

        local title = InstanceManager:Add(Instance.new("TextLabel"))
        title.Size = UDim2.new(1, -20, 0, 38)
        title.Position = UDim2.new(0, 10, 0, 5)
        title.BackgroundTransparency = 1
        title.Text = "NEF31 // V10.9 FINAL EDITION"
        title.TextColor3 = GOLD
        title.Font = Enum.Font.GothamBold
        title.TextSize = 16
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Parent = main

        local tabBar = Instance.new("Frame")
        tabBar.Size = UDim2.new(1, -20, 0, 32)
        tabBar.Position = UDim2.new(0, 10, 0, 45)
        tabBar.BackgroundTransparency = 1
        tabBar.Parent = main

        local tabLayout = Instance.new("UIListLayout")
        tabLayout.FillDirection = Enum.FillDirection.Horizontal
        tabLayout.Padding = UDim.new(0, 3)
        tabLayout.Parent = tabBar

        local content = Instance.new("Frame")
        content.Size = UDim2.new(1, -20, 1, -95)
        content.Position = UDim2.new(0, 10, 0, 82)
        content.BackgroundTransparency = 1
        content.Parent = main

        local tabs = {}
        local tabNames = {"Player", "Combat", "Visuals", "Targets", "Settings"}

        for _, name in ipairs(tabNames) do
            tabs[name] = CreateTab(content)
            local button = UI:Button(tabBar, name)
            button.Size = UDim2.new(0, 78, 0, 30)
            ConnectionManager:Add("Tab_" .. name, button.MouseButton1Click:Connect(function()
                for tName, frame in pairs(tabs) do
                    frame.Visible = (tName == name)
                end
            end))
        end

        tabs.Player.Visible = true

        -- 1. PLAYER TAB
        UI:Label(tabs.Player, "MOVEMENT & EXPLOITS", 26)
        UI:Slider(tabs.Player, "WalkSpeed", "WalkSpeed", 8, 120)
        UI:Slider(tabs.Player, "JumpPower", "JumpPower", 20, 200)
        UI:Toggle(tabs.Player, "Fly (Uçma Modu)", "Fly")
        UI:Slider(tabs.Player, "Fly Hızı", "FlySpeed", 20, 150)
        UI:Toggle(tabs.Player, "Click TP (Ctrl + Click)", "ClickTP")
        UI:Toggle(tabs.Player, "Infinite Jump (Sınırsız Zıplama)", "InfJump")
        UI:Toggle(tabs.Player, "Noclip (Duvar Geçme)", "Noclip")
        UI:Toggle(tabs.Player, "Ölümsüzlük (GodMode)", "GodMode")

        -- 2. COMBAT TAB
        UI:Label(tabs.Combat, "COMBAT OVERLOAD & HIT-CHAIN", 26)
        UI:Toggle(tabs.Combat, "Hit-Chain Exploit (Vurunca Buga Sok)", "HitChainExploit")
        UI:Toggle(tabs.Combat, "Fast Attack (~3-4 Saniyede)", "FastAttack")
        UI:Toggle(tabs.Combat, "Aimbot Kilit", "Aimbot")
        UI:Toggle(tabs.Combat, "Target Lock", "TargetLock")
        UI:Slider(tabs.Combat, "Hitbox Boyutu", "HitboxSize", 2, 10)

        -- 3. VISUALS TAB
        UI:Label(tabs.Visuals, "ESP & CAMERA", 26)
        UI:Toggle(tabs.Visuals, "Genel ESP", "ESP")
        UI:Toggle(tabs.Visuals, "Karakter Highlight", "Highlight")
        UI:Toggle(tabs.Visuals, "İsim ESP", "NameESP")
        UI:Toggle(tabs.Visuals, "Mesafe ESP", "DistanceESP")
        UI:Toggle(tabs.Visuals, "Can (HP) ESP", "HealthESP")
        UI:Slider(tabs.Visuals, "Field Of View", "FOV", 40, 120)
        UI:Toggle(tabs.Visuals, "Fullbright", "Fullbright")

        -- 4. TARGETS TAB
        UI:Label(tabs.Targets, "PLAYER TARGETING & TELEPORT", 26)

        local targetStatusLabel = UI:Label(tabs.Targets, "Seçilen Hedef: Yok", 34)
        targetStatusLabel.TextColor3 = GOLD

        local targetScrollContainer = Instance.new("ScrollingFrame", tabs.Targets)
        targetScrollContainer.Size = UDim2.new(1, 0, 0, 160)
        targetScrollContainer.BackgroundColor3 = PANEL
        targetScrollContainer.BorderSizePixel = 0
        targetScrollContainer.ScrollBarThickness = 4
        UI:Corner(targetScrollContainer, 6)
        UI:Stroke(targetScrollContainer)

        local targetListLayout = Instance.new("UIListLayout", targetScrollContainer)
        targetListLayout.SortOrder = Enum.SortOrder.LayoutOrder
        targetListLayout.Padding = UDim.new(0, 4)

        local function RefreshTargetList()
            for _, child in ipairs(targetScrollContainer:GetChildren()) do
                if child:IsA("TextButton") then child:Destroy() end
            end

            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer then
                    local pBtn = Instance.new("TextButton")
                    pBtn.Size = UDim2.new(1, -4, 0, 30)
                    pBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
                    pBtn.Text = "  " .. p.Name
                    pBtn.TextColor3 = TEXT
                    pBtn.Font = Enum.Font.GothamMedium
                    pBtn.TextSize = 12
                    pBtn.TextXAlignment = Enum.TextXAlignment.Left
                    UI:Corner(pBtn, 4)
                    pBtn.Parent = targetScrollContainer

                    pBtn.MouseButton1Click:Connect(function()
                        Engine.SelectedTarget = p
                        targetStatusLabel.Text = "Seçilen Hedef: " .. p.Name
                    end)
                end
            end
            targetScrollContainer.CanvasSize = UDim2.new(0, 0, 0, targetListLayout.AbsoluteContentSize.Y + 10)
        end

        RefreshTargetList()
        ConnectionManager:Add("PlayerAddedTarget", Players.PlayerAdded:Connect(RefreshTargetList))
        ConnectionManager:Add("PlayerRemovingTarget", Players.PlayerRemoving:Connect(RefreshTargetList))

        local tpBtn = UI:Button(tabs.Targets, "  -> Hedefin Yanına Işınlan (Teleport)")
        tpBtn.MouseButton1Click:Connect(function() TargetExploits:TeleportToTarget() end)

        local specActive = false
        local specToggle = UI:Toggle(tabs.Targets, "Hedefi Kamera ile İzle (Spectate)", "SpectateState")
        specToggle.MouseButton1Click:Connect(function()
            specActive = not specActive
            TargetExploits:SpectateTarget(specActive)
        end)

        -- 5. SETTINGS TAB
        UI:Label(tabs.Settings, "SYSTEM DIAGNOSTICS", 26)
        UI:Toggle(tabs.Settings, "Debug Mode", "Debug")

        local info = UI:Label(tabs.Settings, "", 110)
        info.TextWrapped = true
        info.TextYAlignment = Enum.TextYAlignment.Top
        info.TextColor3 = MUTED

        ConnectionManager:Add("InfoUpdater", RunService.Heartbeat:Connect(function(dt)
            if not Engine.Alive then return end
            Engine.State.InfoAccumulator += dt
            if Engine.State.InfoAccumulator < 0.25 then return end
            Engine.State.InfoAccumulator = 0

            local humanoid = Engine.Character.Humanoid
            local state = "N/A"
            if humanoid and humanoid.Parent then
                pcall(function() state = tostring(humanoid:GetState()) end)
            end

            info.Text = string.format(
                "NEF31 V10.9 FINAL\n\nPlayer: %s\nTarget: %s\nActive Connections: %d",
                LocalPlayer.Name,
                Engine.SelectedTarget and Engine.SelectedTarget.Name or "Yok",
                CountConnections()
            )
        end))

    end, debug.traceback)

    if not ok then
        Log("GUI", "Build failed: " .. tostring(err), true)

        pcall(function()
            if Engine.UI.ScreenGui then
                Engine.UI.ScreenGui:Destroy()
            end
        end)

        Engine.UI.ScreenGui = nil
        Engine.UI.MainFrame = nil

        pcall(function()
            Engine:Destroy()
        end)

        return false
    end

    return true
end

--------------------------------------------------
-- DESTROY METHOD
--------------------------------------------------

function Engine:Destroy()
    if not self.Alive then return end
    self.Alive = false

    TargetExploits:SpectateTarget(false)

    local humanoid = self.Character.Humanoid
    if humanoid and humanoid.Parent then
        pcall(function()
            if self.Original.WalkSpeed then SafeSetProperty(humanoid, "WalkSpeed", self.Original.WalkSpeed) end
            local useJumpPower = self.Original.UseJumpPower
            if useJumpPower == nil then
                useJumpPower = humanoid.UseJumpPower
            end
            if useJumpPower then
                if self.Original.JumpPower then SafeSetProperty(humanoid, "JumpPower", self.Original.JumpPower) end
            elseif self.Original.JumpHeight then
                SafeSetProperty(humanoid, "JumpHeight", self.Original.JumpHeight)
            end
        end)
    end

    local camera = workspace.CurrentCamera
    if camera and self.Original.FOV then
        SafeSetProperty(camera, "FieldOfView", self.Original.FOV)
    end

    local lighting = self.Original.Lighting
    if lighting then
        SafeSetProperty(Lighting, "Brightness", lighting.Brightness)
        SafeSetProperty(Lighting, "ClockTime", lighting.ClockTime)
        SafeSetProperty(Lighting, "FogEnd", lighting.FogEnd)
        SafeSetProperty(Lighting, "GlobalShadows", lighting.GlobalShadows)
        SafeSetProperty(Lighting, "Ambient", lighting.Ambient)
        SafeSetProperty(Lighting, "OutdoorAmbient", lighting.OutdoorAmbient)
    end

    ConnectionManager:Clear()
    InstanceManager:Clear()

    self.UI.ScreenGui = nil
    self.UI.MainFrame = nil
    self.State.InfoAccumulator = 0
    self.State.CameraToken = 0
    self.State.CharacterToken = 0

    CharacterManager:Clear()

    local bucket = GetGlobalBucket()
    if bucket and bucket[GLOBAL_NAME] == self then
        bucket[GLOBAL_NAME] = nil
    end
    if type(shared) == "table" and shared[GLOBAL_NAME] == self then
        shared[GLOBAL_NAME] = nil
    end
end

function Engine:CharacterClear()
    CharacterManager:Clear()
end

--------------------------------------------------
-- INITIALIZATION
--------------------------------------------------

SaveOriginalValues()
ApplyFOV()
ApplyFullbright()
SetupAntiAFK()

ConnectionManager:Add("CharacterAdded", LocalPlayer.CharacterAdded:Connect(function(char)
    if not Engine.Alive then return end
    Engine.State.CharacterToken += 1
    local token = Engine.State.CharacterToken

    CharacterManager:Clear()

    task.defer(function()
        if not Engine.Alive or token ~= Engine.State.CharacterToken then return end
        if CharacterManager:Load(char) then
            SaveOriginalValues()
            ApplyFOV()
            task.delay(0.4, function()
                if Engine.Alive and token == Engine.State.CharacterToken and Engine.Character.Model == char then
                    CharacterManager:ApplyMovement()
                end
            end)
        end
    end))
end))

if LocalPlayer.Character then
    task.spawn(function()
        if CharacterManager:Load(LocalPlayer.Character) then
            SaveOriginalValues()
        end
    end)
end

if not BuildGUI() then
    return
end

Log("Core", "NEF31 V10.9 successfully initialized.", true)
