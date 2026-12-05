local _ok, _err = xpcall(function()
-- Safe runtime defaults for mobile executors
if not task then
    task = {
        spawn = function(fn, ...)
            local co = coroutine.create(fn)
            return coroutine.resume(co, ...)
        end,
        wait = function(t)
            return wait(t)
        end,
        delay = function(t, fn)
            delay(t, fn)
        end,
    }
end

--[[
    POTTASIUM.GG V6 - Mobile Touch Build
    Standalone Script (Keyless, Zero External Dependencies)

    - Defaults Aim Part to Head ("Head" priority) + adds "Hit Part: Head / Torso" toggle
    - Upgraded ESP: team/enemy-aware outlines, 3D bounding box adornments, health bars,
      name/team/distance/HP tags, and off-screen / target tracers
    - Keeps upgraded velocity-predicted Silent Aim + Flick Bot + PlayerGui-first mobile mount
    - Includes PottasiumSilentAim & PottasiumFlickAim BindableFunctions
]]

-- Re-execution cleanup via getgenv() when exposed
local envTable = nil
pcall(function()
    if type(getgenv) == "function" then
        local g = getgenv()
        if type(g) == "table" then
            envTable = g
        end
    end
end)

if envTable and type(envTable._PottasiumGuiCleanup) == "function" then
    pcall(envTable._PottasiumGuiCleanup)
end

-- Executor loadstring fallback for Lua/Luau environments
if type(loadstring) ~= "function" and type(load) == "function" then
    loadstring = function(chunk, chunkName)
        return load(chunk, chunkName)
    end
end

local function safeService(name)
    local ok, svc = pcall(function()
        return game:GetService(name)
    end)
    return ok and svc or nil
end

local Players = safeService("Players")
local UserInputService = safeService("UserInputService")
local TweenService = safeService("TweenService")
local RunService = safeService("RunService")
local Lighting = safeService("Lighting")
local Workspace = safeService("Workspace")
local SoundService = safeService("SoundService")
local Stats = safeService("Stats")
local CoreGui = safeService("CoreGui")

-- Non-blocking LocalPlayer resolution
local Player = Players and Players.LocalPlayer

local function getPlayerGuiSafe()
    if not Player and Players then
        pcall(function()
            Player = Players.LocalPlayer
        end)
    end
    if not Player then return nil end
    return Player:FindFirstChild("PlayerGui")
end

local PlayerGui = getPlayerGuiSafe()

-- Protected overlay mount: gethui() -> CoreGui -> PlayerGui (atomic mount)
local function resolveGuiParent()
    local candidates = {}

    local hasGethui = false
    pcall(function()
        hasGethui = (type(gethui) == "function") or (typeof and typeof(gethui) == "function")
    end)

    if hasGethui then
        local ok, hui = pcall(gethui)
        if ok and hui then
            table.insert(candidates, hui)
        end
    end

    if CoreGui then
        table.insert(candidates, CoreGui)
    end

    local pg = getPlayerGuiSafe() or PlayerGui
    if pg then
        table.insert(candidates, pg)
    end

    for _, container in ipairs(candidates) do
        local ok = pcall(function()
            local probe = Instance.new("Folder")
            probe.Name = "_UiProbe"
            probe.Parent = container
            probe:Destroy()
        end)
        if ok then
            return container
        end
    end

    return pg or CoreGui or game
end

local GuiParent = resolveGuiParent()

-- Theme
local C = {
    Window   = Color3.fromRGB(12, 12, 15),
    Panel    = Color3.fromRGB(17, 17, 21),
    Box      = Color3.fromRGB(20, 20, 25),
    Row      = Color3.fromRGB(26, 26, 32),
    Selected = Color3.fromRGB(28, 28, 34),
    Stroke   = Color3.fromRGB(46, 46, 56),
    Accent   = Color3.fromRGB(0, 132, 224),
    Text     = Color3.fromRGB(230, 230, 236),
    Dim      = Color3.fromRGB(115, 115, 128),
    Off      = Color3.fromRGB(40, 40, 48),
}

-- World / combat configuration
local Config = {
    FovRadius = 115,
    MaxTargetDistance = 850,
    AimSmoothness = 0.22,
    PredictionLead = 0.135,
    ProjectileSpeed = 420,
    AimMode = "Head", -- "Head" or "Torso"
    HeadPriority = { "Head", "UpperTorso", "Torso", "HumanoidRootPart" },
    TorsoPriority = { "UpperTorso", "Torso", "HumanoidRootPart", "Head" },
    SprintSpeed = 24,
    DefaultWalkSpeed = 16,
    DefaultJumpPower = 50,
    JumpBoostPower = 72,
    TargetCycleIndex = 1,
    MaxCandidates = 128,
    FlickCooldown = 0.16,
    FlickSnapAlpha = 0.85,
    AimbotSmoothing = 0.34,
    AimbotStickyLock = true,
    AxisSnappyLock = true,
    AimbotWallCheck = true,
    AimbotTeamCheck = true,
    AimbotDeadzonePx = 3.5,
    AimbotPredictionScale = 1.0,
}

-- Sidebar layout (ordered)
local Sections = {
    { "game", {
        "Combat Training", "Player Visuals", "Rage & Combat Lab",
        "Movement", "Match Tools", "World & Lighting",
    }},
    { "hubs", {
        "Sleepy Hub", "Axis Hub", "Matcha Hub", "Mobile Hub", "V6 Suite",
    }},
    { "settings", {
        "Utilities", "Lua Studio", "Audio Studio",
        "AI Assistant", "Extra Features",
    }},
}

local Features = {
    ["Combat Training"] = {
        "Aimbot", "Aimbot Lock Button", "Aimbot Wall Check", "Aimbot Sticky Target",
        "Silent Aim", "Flick Bot", "Hit Part: Head / Torso", "Aim Trainer",
        "FOV Display", "Aim Smoothness", "Target Selection",
        "Reaction Trainer", "Hitbox Visualizer", "Damage Display",
        "Shooting Practice", "Training Statistics"
    },
    ["Player Visuals"] = {
        "Player Names", "Team Indicators", "Distance Display",
        "Health Display", "Character Outlines", "Bounding Boxes",
        "Tracers", "Player Count", "Team Colors", "Local Crosshair",
        "Visual Debugger"
    },
    ["Rage & Combat Lab"] = {
        "Combat Simulator", "Recoil Trainer",
        "Fire Rate Display", "Weapon Statistics", "Hit Registration Test",
        "Damage Simulator", "Combat Analytics", "Training Mode",
        "Combat Notifications"
    },
    ["Movement"] = {
        "Walk Speed Display", "Jump Statistics", "Movement Trainer",
        "Sprint Toggle", "Movement Timer", "Velocity Display",
        "Landing Effects", "Jump Counter", "Movement Analytics",
        "Parkour Practice"
    },
    ["Sleepy Hub"] = {
        "Sleepy Theme", "Sleepy Notifications", "Night Mode",
        "Soft Animations", "Minimal Interface", "Sleepy Colors",
        "Relaxed Crosshair", "Ambient UI", "Compact Display",
        "Sleepy Preset"
    },
    ["Axis Hub"] = {
        "Axis Theme", "Axis Dashboard", "Axis Statistics",
        "Axis Notifications", "Axis Color Preset", "Axis Layout",
        "Axis Performance", "Axis Visualizer", "Axis Compact Mode",
        "Axis Configuration"
    },
    ["Matcha Hub"] = {
        "Matcha Theme", "Matcha Colors", "Matcha Dashboard",
        "Matcha Notifications", "Matcha Animations", "Matcha Layout",
        "Matcha Crosshair", "Matcha Statistics", "Matcha Preset",
        "Matcha Compact Mode"
    },
    ["World & Lighting"] = {
        "Clock Display", "Lighting Information", "Atmosphere Display",
        "Brightness Display", "World Information", "Weather Display",
        "Environment Debugger", "Color Preview", "Time Information",
        "World Statistics"
    },
    ["Utilities"] = {
        "FPS Display", "Session Timer", "Clock",
        "Coordinate Display", "Ping Display", "UI Scale",
        "Quick Notifications", "Reset Interface", "Help Panel",
        "Debug Console"
    },
    ["Lua Studio"] = {
        "Code Viewer", "Syntax Reference", "Lua Notes",
        "Function Library", "Code Formatter Helper", "Error Notes",
        "Script Information", "Variable Inspector", "API Reference",
        "Developer Mode"
    },
    ["Audio Studio"] = {
        "Music Interface", "Volume Display", "Audio Visualizer",
        "Sound Notifications", "Mute Interface Sounds", "Audio Settings",
        "Sound Test", "Music Information", "Audio Preset",
        "Audio Debugger"
    },
    ["Mobile Hub"] = {
        "Mobile Layout", "Touch Controls", "Large Buttons",
        "Mobile Notifications", "Touch Indicator", "Compact Sidebar",
        "Mobile Scaling", "Portrait Layout", "Landscape Layout",
        "Mobile Preset"
    },
    ["AI Assistant"] = {
        "Assistant Panel", "Help Assistant", "Code Tips",
        "Lua Help", "Debugging Guide", "Feature Guide",
        "Project Notes", "Quick Commands", "Developer Tips",
        "AI Settings"
    },
    ["Match Tools"] = {
        "Match Timer", "Match Statistics", "Round Counter",
        "Team Information", "Score Display", "Match Notifications",
        "Session Statistics", "Practice Timer", "Round History",
        "Match Dashboard"
    },
    ["V6 Suite"] = {
        "V6 Overdrive", "Smart Target Lock", "Auto Respawn Watch",
        "FOV Pulse", "ESP Health Glow", "Speed Boost V6",
        "Low Gravity V6", "V6 Telemetry", "V6 Reset All", "About V6"
    },
    ["Extra Features"] = {
        "Custom Theme", "Custom Accent", "Window Transparency",
        "Draggable Interface", "Show Watermark", "Hide Interface",
        "Interface Animation", "Configuration Preview",
        "Feature Counter", "About Pottasium"
    }
}

-- Feature state
local FeatureStates = {}
for _, items in pairs(Features) do
    for _, name in ipairs(items) do
        FeatureStates[name] = false
    end
end

local FeatureHandlers = {}

-- Helpers
local function corner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = parent
    return c
end

local function stroke(parent, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

local function label(parent, text, size, color, font, xAlign)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextSize = size
    l.TextColor3 = color
    l.Font = font or Enum.Font.Gotham
    l.TextXAlignment = xAlign or Enum.TextXAlignment.Left
    l.Parent = parent
    return l
end

-- Clean up any existing instance across containers
for _, container in ipairs({ GuiParent, PlayerGui, CoreGui }) do
    if container then
        local old = container:FindFirstChild("PottasiumUi_V6")
        if old then
            pcall(function() old:Destroy() end)
        end
    end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "PottasiumUi_V6"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local function attachScreenGui()
    if ScreenGui and ScreenGui.Parent then
        return true
    end
    local resolved = resolveGuiParent()
    local pg = getPlayerGuiSafe() or PlayerGui
    for _, candidate in ipairs({ resolved, GuiParent, CoreGui, pg }) do
        if candidate then
            local ok = pcall(function()
                ScreenGui.Parent = candidate
            end)
            if ok and ScreenGui.Parent then
                return true
            end
        end
    end
    return false
end

-- Main window (compact for mobile)
local WIDTH, HEIGHT = 370, 230

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.fromOffset(WIDTH, HEIGHT)
Main.AnchorPoint = Vector2.new(0.5, 0.5)
Main.Position = UDim2.fromScale(0.5, 0.5)
Main.BackgroundColor3 = C.Window
Main.BorderSizePixel = 0
Main.ZIndex = 10
Main.Parent = ScreenGui
corner(Main, 6)
stroke(Main, C.Stroke, 1.5, 0.15)

-- Auto-shrink on mobile screens
local Scale = Instance.new("UIScale")
Scale.Parent = Main

local manualScaleOverride = nil

local function applyScale()
    local cam = Workspace and Workspace.CurrentCamera
    if manualScaleOverride then
        Scale.Scale = manualScaleOverride
        return
    end
    if not cam then
        Scale.Scale = 0.85
        return
    end
    local vp = cam.ViewportSize
    if vp.X <= 0 or vp.Y <= 0 then
        Scale.Scale = 0.85
        return
    end
    Scale.Scale = math.clamp(math.min(vp.X * 0.90 / WIDTH, vp.Y * 0.82 / HEIGHT), 0.55, 1.05)
end
applyScale()
if Workspace and Workspace.CurrentCamera then
    pcall(function() Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyScale) end)
end

-- Header
local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, 28)
Header.BackgroundTransparency = 1
Header.Parent = Main

local Title = label(Header, "", 14, C.Text, Enum.Font.GothamBold)
Title.RichText = false
Title.Text = "pottasium.gg"
Title.TextColor3 = C.Accent
Title.Size = UDim2.new(0, 128, 1, 0)
Title.Position = UDim2.new(0, 12, 0, 0)

local TopTabs = Instance.new("Frame")
TopTabs.Name = "TopTabs"
TopTabs.BackgroundTransparency = 1
TopTabs.Size = UDim2.new(0, 124, 1, 0)
TopTabs.Position = UDim2.new(0, 142, 0, 0)
TopTabs.Parent = Header

local TopTabsLayout = Instance.new("UIListLayout")
TopTabsLayout.FillDirection = Enum.FillDirection.Horizontal
TopTabsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
TopTabsLayout.Padding = UDim.new(0, 8)
TopTabsLayout.SortOrder = Enum.SortOrder.LayoutOrder
TopTabsLayout.Parent = TopTabs

local Version = label(Header, "v6", 9, C.Dim, Enum.Font.Gotham, Enum.TextXAlignment.Right)
Version.Size = UDim2.new(0, 56, 1, 0)
Version.Position = UDim2.new(1, -92, 0, 0)

local Close = Instance.new("TextButton")
Close.Size = UDim2.fromOffset(24, 20)
Close.Position = UDim2.new(1, -30, 0.5, -10)
Close.BackgroundColor3 = C.Row
Close.BorderSizePixel = 0
Close.Text = "x"
Close.TextColor3 = C.Dim
Close.TextSize = 12
Close.Font = Enum.Font.GothamBold
Close.AutoButtonColor = false
Close.Parent = Header
corner(Close, 4)

-- Sidebar
local Sidebar = Instance.new("ScrollingFrame")
Sidebar.Name = "Sidebar"
Sidebar.Size = UDim2.new(0, 102, 1, -54)
Sidebar.Position = UDim2.new(0, 8, 0, 30)
Sidebar.BackgroundColor3 = C.Panel
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 2
Sidebar.ScrollBarImageColor3 = C.Accent
Sidebar.CanvasSize = UDim2.new()
Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
Sidebar.ScrollingDirection = Enum.ScrollingDirection.Y
Sidebar.Parent = Main
corner(Sidebar, 5)
stroke(Sidebar, C.Stroke, 1, 0.5)

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding = UDim.new(0, 2)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
SideLayout.Parent = Sidebar

local SidePad = Instance.new("UIPadding")
SidePad.PaddingTop = UDim.new(0, 5)
SidePad.PaddingBottom = UDim.new(0, 5)
SidePad.PaddingLeft = UDim.new(0, 5)
SidePad.PaddingRight = UDim.new(0, 5)
SidePad.Parent = Sidebar

-- Content
local Content = Instance.new("ScrollingFrame")
Content.Name = "Content"
Content.Size = UDim2.new(1, -124, 1, -54)
Content.Position = UDim2.new(0, 118, 0, 30)
Content.BackgroundTransparency = 1
Content.BorderSizePixel = 0
Content.ScrollBarThickness = 2
Content.ScrollBarImageColor3 = C.Accent
Content.CanvasSize = UDim2.new()
Content.AutomaticCanvasSize = Enum.AutomaticSize.Y
Content.ScrollingDirection = Enum.ScrollingDirection.Y
Content.Parent = Main

local ContentLayout = Instance.new("UIListLayout")
ContentLayout.Padding = UDim.new(0, 6)
ContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
ContentLayout.Parent = Content

local ContentPad = Instance.new("UIPadding")
ContentPad.PaddingRight = UDim.new(0, 6)
ContentPad.PaddingBottom = UDim.new(0, 4)
ContentPad.Parent = Content

-- Footer
local Status = label(Main, "ready", 9, C.Dim)
Status.Name = "Status"
Status.Size = UDim2.new(0.6, 0, 0, 16)
Status.Position = UDim2.new(0, 10, 1, -19)

local Credit = label(Main, "", 9, C.Dim, Enum.Font.Gotham, Enum.TextXAlignment.Right)
Credit.RichText = false
Credit.Text = "pottasium.gg"
Credit.TextColor3 = C.Accent
Credit.Size = UDim2.new(0.35, 0, 0, 16)
Credit.Position = UDim2.new(0.65, -10, 1, -19)

local animDuration = 0.12

-- Feature rows (touch-friendly hit area)
local function createToggleRow(parent, name, order)
    local Row = Instance.new("Frame")
    Row.Name = name
    Row.Size = UDim2.new(1, 0, 0, 26)
    Row.BackgroundTransparency = 1
    Row.LayoutOrder = order
    Row.Parent = parent

    local Label = label(Row, name, 11, C.Text)
    Label.Size = UDim2.new(1, -46, 1, 0)
    Label.Position = UDim2.new(0, 8, 0, 0)
    Label.TextTruncate = Enum.TextTruncate.AtEnd

    local Track = Instance.new("TextButton")
    Track.Size = UDim2.fromOffset(32, 16)
    Track.Position = UDim2.new(1, -38, 0.5, -8)
    Track.BackgroundColor3 = C.Off
    Track.BorderSizePixel = 0
    Track.Text = ""
    Track.AutoButtonColor = false
    Track.Parent = Row
    corner(Track, 8)

    local Knob = Instance.new("Frame")
    Knob.Size = UDim2.fromOffset(12, 12)
    Knob.Position = UDim2.new(0, 2, 0.5, -6)
    Knob.BackgroundColor3 = C.Dim
    Knob.BorderSizePixel = 0
    Knob.Parent = Track
    corner(Knob, 6)

    local function refresh(animate)
        local on = FeatureStates[name]
        local goal = {
            Position = on and UDim2.new(1, -14, 0.5, -6) or UDim2.new(0, 2, 0.5, -6),
            BackgroundColor3 = on and Color3.new(1, 1, 1) or C.Dim,
        }
        local trackGoal = { BackgroundColor3 = on and C.Accent or C.Off }
        if animate and animDuration > 0 and TweenService then
            local info = TweenInfo.new(animDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            TweenService:Create(Knob, info, goal):Play()
            TweenService:Create(Track, info, trackGoal):Play()
        else
            Knob.Position = goal.Position
            Knob.BackgroundColor3 = goal.BackgroundColor3
            Track.BackgroundColor3 = trackGoal.BackgroundColor3
        end
    end

    refresh(false)

    Track.MouseButton1Click:Connect(function()
        local handler = FeatureHandlers[name]
        if not handler then
            Status.Text = "not available: " .. name:lower()
            return
        end

        local nextState = not FeatureStates[name]
        local success, err = pcall(handler, nextState)
        if not success then
            warn("[POTTASIUM] Feature error:", name, err)
            Status.Text = "error: " .. name:lower()
            return
        end

        FeatureStates[name] = nextState
        refresh(true)
        Status.Text = name:lower() .. (nextState and " enabled" or " disabled")
    end)
end

local function clearContent()
    for _, child in ipairs(Content:GetChildren()) do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
end

local SideButtons = {}

local function setSelected(category)
    for cat, btn in pairs(SideButtons) do
        local selected = (cat == category)
        btn.Button.BackgroundTransparency = selected and 0 or 1
        btn.Button.TextColor3 = selected and C.Text or C.Dim
        btn.Bar.Visible = selected
    end
end

local function showCategory(category)
    clearContent()
    setSelected(category)
    Content.CanvasPosition = Vector2.new(0, 0)

    local Box = Instance.new("Frame")
    Box.Name = "Box"
    Box.Size = UDim2.new(1, 0, 0, 0)
    Box.AutomaticSize = Enum.AutomaticSize.Y
    Box.BackgroundColor3 = C.Box
    Box.BorderSizePixel = 0
    Box.Parent = Content
    corner(Box, 5)
    stroke(Box, C.Stroke, 1, 0.5)

    local BoxLayout = Instance.new("UIListLayout")
    BoxLayout.Padding = UDim.new(0, 1)
    BoxLayout.SortOrder = Enum.SortOrder.LayoutOrder
    BoxLayout.Parent = Box

    local BoxPad = Instance.new("UIPadding")
    BoxPad.PaddingTop = UDim.new(0, 4)
    BoxPad.PaddingBottom = UDim.new(0, 5)
    BoxPad.PaddingLeft = UDim.new(0, 4)
    BoxPad.PaddingRight = UDim.new(0, 4)
    BoxPad.Parent = Box

    local Head = Instance.new("Frame")
    Head.Size = UDim2.new(1, 0, 0, 22)
    Head.BackgroundTransparency = 1
    Head.LayoutOrder = 0
    Head.Parent = Box

    local Dot = Instance.new("Frame")
    Dot.Size = UDim2.fromOffset(3, 12)
    Dot.Position = UDim2.new(0, 4, 0.5, -6)
    Dot.BackgroundColor3 = C.Accent
    Dot.BorderSizePixel = 0
    Dot.Parent = Head
    corner(Dot, 2)

    local HeadText = label(Head, category:lower(), 11, C.Text, Enum.Font.GothamBold)
    HeadText.Size = UDim2.new(1, -16, 1, 0)
    HeadText.Position = UDim2.new(0, 14, 0, 0)

    local Divider = Instance.new("Frame")
    Divider.Size = UDim2.new(1, 0, 0, 1)
    Divider.BackgroundColor3 = C.Stroke
    Divider.BackgroundTransparency = 0.5
    Divider.BorderSizePixel = 0
    Divider.LayoutOrder = 1
    Divider.Parent = Box

    for i, name in ipairs(Features[category]) do
        createToggleRow(Box, name, i + 1)
    end
end

-- Sidebar buttons
do
    local order = 0
    for _, section in ipairs(Sections) do
        order = order + 1
        local SHeader = label(Sidebar, section[1], 9, C.Dim, Enum.Font.GothamMedium)
        SHeader.Size = UDim2.new(1, 0, 0, 16)
        SHeader.LayoutOrder = order
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 4)
        pad.Parent = SHeader

        for _, category in ipairs(section[2]) do
            order = order + 1
            local Button = Instance.new("TextButton")
            Button.Size = UDim2.new(1, 0, 0, 24)
            Button.BackgroundColor3 = C.Selected
            Button.BackgroundTransparency = 1
            Button.BorderSizePixel = 0
            Button.Text = category:lower()
            Button.TextColor3 = C.Dim
            Button.TextSize = 10
            Button.Font = Enum.Font.GothamMedium
            Button.TextXAlignment = Enum.TextXAlignment.Left
            Button.AutoButtonColor = false
            Button.LayoutOrder = order
            Button.Parent = Sidebar
            corner(Button, 4)

            local textPad = Instance.new("UIPadding")
            textPad.PaddingLeft = UDim.new(0, 10)
            textPad.Parent = Button

            local Bar = Instance.new("Frame")
            Bar.Size = UDim2.fromOffset(2, 12)
            Bar.Position = UDim2.new(0, -6, 0.5, -6)
            Bar.BackgroundColor3 = C.Accent
            Bar.BorderSizePixel = 0
            Bar.Visible = false
            Bar.Parent = Button
            corner(Bar, 1)

            SideButtons[category] = { Button = Button, Bar = Bar }

            Button.MouseButton1Click:Connect(function()
                showCategory(category)
            end)
        end
    end
end

local TopTabButtons = {}
local topTabDefs = {
    { id = "base", text = "base", category = "Combat Training", order = 1 },
    { id = "visuals", text = "esp", category = "Player Visuals", order = 2 },
    { id = "v6", text = "v6", category = "V6 Suite", order = 3 },
}

local function setActiveTopTab(activeId)
    for id, item in pairs(TopTabButtons) do
        local isSel = (id == activeId)
        item.Button.TextColor3 = isSel and C.Text or C.Dim
        item.Bar.Visible = isSel
    end
end

for _, tab in ipairs(topTabDefs) do
    local tabHolder = Instance.new("TextButton")
    tabHolder.Name = "TopTab_" .. tab.id
    tabHolder.BackgroundTransparency = 1
    tabHolder.BorderSizePixel = 0
    tabHolder.Size = UDim2.fromOffset(36, 22)
    tabHolder.Text = tab.text
    tabHolder.TextColor3 = C.Dim
    tabHolder.TextSize = 10
    tabHolder.Font = Enum.Font.GothamMedium
    tabHolder.AutoButtonColor = false
    tabHolder.LayoutOrder = tab.order
    tabHolder.Parent = TopTabs

    local underline = Instance.new("Frame")
    underline.Name = "Underline"
    underline.AnchorPoint = Vector2.new(0.5, 1)
    underline.Position = UDim2.new(0.5, 0, 1, -2)
    underline.Size = UDim2.new(1, 0, 0, 2)
    underline.BackgroundColor3 = C.Accent
    underline.BorderSizePixel = 0
    underline.Visible = false
    underline.Parent = tabHolder
    corner(underline, 1)

    TopTabButtons[tab.id] = { Button = tabHolder, Bar = underline, Category = tab.category }

    tabHolder.MouseButton1Click:Connect(function()
        setActiveTopTab(tab.id)
        showCategory(tab.category)
    end)
end

setActiveTopTab("base")

-- Dragging helper (touch + mouse)
local draggableEnabled = true

local function makeDraggable(handle, target, onTap)
    local dragging = false
    local moved = false
    local dragInput = nil
    local dragStart, startPos

    handle.InputBegan:Connect(function(input)
        if not draggableEnabled then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            dragInput = input
            dragStart = input.Position
            startPos = target.Position
        end
    end)

    if UserInputService then
        UserInputService.InputChanged:Connect(function(input)
            if not draggableEnabled then
                dragging = false
                return
            end
            if dragging and (
                input == dragInput
                or input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch
            ) then
                local delta = input.Position - dragStart
                if delta.Magnitude > 5 then
                    moved = true
                end
                if moved then
                    target.Position = UDim2.new(
                        startPos.X.Scale, startPos.X.Offset + delta.X,
                        startPos.Y.Scale, startPos.Y.Offset + delta.Y
                    )
                end
            end
        end)

        UserInputService.InputEnded:Connect(function(input)
            if dragging and (
                input == dragInput
                or input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
            ) then
                dragging = false
                dragInput = nil
                if not moved and onTap then
                    onTap()
                end
            end
        end)
    end
end

-- Floating mobile toggle button
local OpenButton = Instance.new("TextButton")
OpenButton.Name = "OpenButton"
OpenButton.Size = UDim2.fromOffset(44, 44)
OpenButton.Position = UDim2.new(0, 14, 0.5, -22)
OpenButton.BackgroundColor3 = C.Window
OpenButton.BorderSizePixel = 0
OpenButton.Text = "P"
OpenButton.TextColor3 = C.Accent
OpenButton.TextSize = 20
OpenButton.Font = Enum.Font.GothamBold
OpenButton.AutoButtonColor = false
OpenButton.ZIndex = 25
OpenButton.Parent = ScreenGui
corner(OpenButton, 22)
stroke(OpenButton, C.Accent, 1.5, 0.2)

-- Mobile Flick trigger button (appears when Flick Bot is active)
local FlickButton = Instance.new("TextButton")
FlickButton.Name = "FlickButton"
FlickButton.Size = UDim2.fromOffset(52, 52)
FlickButton.Position = UDim2.new(1, -68, 0.58, -26)
FlickButton.BackgroundColor3 = C.Window
FlickButton.BorderSizePixel = 0
FlickButton.Text = "FLICK"
FlickButton.TextColor3 = C.Accent
FlickButton.TextSize = 11
FlickButton.Font = Enum.Font.GothamBold
FlickButton.AutoButtonColor = false
FlickButton.ZIndex = 25
FlickButton.Visible = false
FlickButton.Parent = ScreenGui
corner(FlickButton, 26)
stroke(FlickButton, C.Accent, 1.5, 0.15)

-- Mobile Aimbot Lock trigger button (appears when Aimbot or Aimbot Lock Button is active)
local AimLockButton = Instance.new("TextButton")
AimLockButton.Name = "AimLockButton"
AimLockButton.Size = UDim2.fromOffset(52, 52)
AimLockButton.Position = UDim2.new(1, -68, 0.44, -26)
AimLockButton.BackgroundColor3 = C.Window
AimLockButton.BorderSizePixel = 0
AimLockButton.Text = "LOCK"
AimLockButton.TextColor3 = C.Accent
AimLockButton.TextSize = 11
AimLockButton.Font = Enum.Font.GothamBold
AimLockButton.AutoButtonColor = false
AimLockButton.ZIndex = 25
AimLockButton.Visible = false
AimLockButton.Parent = ScreenGui
corner(AimLockButton, 26)
stroke(AimLockButton, C.Accent, 1.5, 0.15)

local function setOpen(open)
    Main.Visible = open
    OpenButton.TextColor3 = open and C.Text or C.Accent
end

local function toggleOpen()
    setOpen(not Main.Visible)
end

-- HUD & overlays
local Hud = Instance.new("TextLabel")
Hud.Name = "PottasiumHud"
Hud.BackgroundColor3 = C.Panel
Hud.BackgroundTransparency = 0.12
Hud.BorderSizePixel = 0
Hud.Position = UDim2.new(0, 12, 0, 36)
Hud.Size = UDim2.fromOffset(220, 100)
Hud.AutomaticSize = Enum.AutomaticSize.Y
Hud.Font = Enum.Font.Code
Hud.TextSize = 11
Hud.TextColor3 = C.Text
Hud.TextXAlignment = Enum.TextXAlignment.Left
Hud.TextYAlignment = Enum.TextYAlignment.Top
Hud.TextWrapped = true
Hud.Visible = false
Hud.Parent = ScreenGui
corner(Hud, 5)
stroke(Hud, C.Stroke, 1, 0.25)
local hudPad = Instance.new("UIPadding")
hudPad.PaddingTop = UDim.new(0, 6)
hudPad.PaddingBottom = UDim.new(0, 6)
hudPad.PaddingLeft = UDim.new(0, 7)
hudPad.PaddingRight = UDim.new(0, 7)
hudPad.Parent = Hud

local Crosshair = Instance.new("TextLabel")
Crosshair.Name = "LocalCrosshair"
Crosshair.BackgroundTransparency = 1
Crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
Crosshair.Position = UDim2.fromScale(0.5, 0.5)
Crosshair.Size = UDim2.fromOffset(24, 24)
Crosshair.Text = "+"
Crosshair.Font = Enum.Font.GothamBold
Crosshair.TextSize = 22
Crosshair.TextColor3 = C.Accent
Crosshair.Visible = false
Crosshair.Parent = ScreenGui

local FovCircle = Instance.new("Frame")
FovCircle.Name = "TrainingFOVDisplay"
FovCircle.BackgroundTransparency = 1
FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FovCircle.Position = UDim2.fromScale(0.5, 0.5)
FovCircle.Size = UDim2.fromOffset(Config.FovRadius * 2, Config.FovRadius * 2)
FovCircle.Visible = false
FovCircle.Parent = ScreenGui
corner(FovCircle, Config.FovRadius)
stroke(FovCircle, C.Accent, 1.5, 0.2)

local TargetIndicator = Instance.new("Frame")
TargetIndicator.Name = "SilentAimTargetIndicator"
TargetIndicator.AnchorPoint = Vector2.new(0.5, 0.5)
TargetIndicator.Size = UDim2.fromOffset(10, 10)
TargetIndicator.BackgroundColor3 = C.Accent
TargetIndicator.BorderSizePixel = 0
TargetIndicator.Visible = false
TargetIndicator.Parent = ScreenGui
corner(TargetIndicator, 5)

local TracerContainer = Instance.new("Frame")
TracerContainer.Name = "EspTracerContainer"
TracerContainer.BackgroundTransparency = 1
TracerContainer.Size = UDim2.fromScale(1, 1)
TracerContainer.ZIndex = 3
TracerContainer.Visible = false
TracerContainer.Parent = ScreenGui

local startedAt = os.clock()
local fps = 0
local lastHudUpdate = 0
local lastEspRefresh = 0
local jumpCount = 0
local shotsFired = 0
local hitsLanded = 0
local flickCount = 0
local lastFlickTime = 0
local flickSnapProgress = 0
local flickTargetPos = nil
local reactionStartClock = nil
local lastReactionMs = nil
local lastSmoothDir = nil
local activeSilentTargetPart = nil
local activeSilentPredictedPos = nil
local aimbotLockedTargetPart = nil
local aimbotEngaged = true
local aimbotLockToggleActive = false
local espHighlights = {}
local hitboxAdornments = {}
local espGuis = {}
local espBoxes = {}
local espTracers = {}
local humanoidJumpConn = nil
local humanoidStateConn = nil

local hudFlags = {
    fps = false, timer = false, clock = false, coords = false, ping = false,
    speed = false, jump = false, velocity = false, players = false, world = false,
    fireRate = false, weaponStats = false, combatStats = false,
    moveTimer = false, moveAnalytics = false, lightingInfo = false,
    atmosphereInfo = false, brightnessInfo = false, weatherInfo = false,
    timeInfo = false, worldStats = false, volumeInfo = false,
    musicInfo = false, matchTimer = false, matchStats = false,
    roundCounter = false, teamInfo = false, scoreDisplay = false,
    sessionStats = false, practiceTimer = false, roundHistory = false,
    featureCounter = false
}

local savedLighting = {
    Brightness = Lighting and Lighting.Brightness or 2,
    ClockTime = Lighting and Lighting.ClockTime or 14,
    Ambient = Lighting and Lighting.Ambient or Color3.fromRGB(127, 127, 127),
    OutdoorAmbient = Lighting and Lighting.OutdoorAmbient or Color3.fromRGB(127, 127, 127)
}
local originalMainTransparency = Main.BackgroundTransparency
local originalAccent = C.Accent

local function notify(message)
    Status.Text = tostring(message)
    if FeatureStates["Sound Notifications"] and SoundService then
        pcall(function()
            local pingSound = Instance.new("Sound")
            pingSound.SoundId = "rbxassetid://9118823105"
            pingSound.Volume = SoundService:GetAttribute("PottasiumMuted") and 0 or 0.35
            pingSound.Parent = SoundService
            pingSound:Play()
            pingSound.Ended:Connect(function()
                pingSound:Destroy()
            end)
        end)
    end
end

local function setHudFlag(key, enabled)
    hudFlags[key] = enabled
    local anyOn = false
    for _, v in pairs(hudFlags) do
        if v then
            anyOn = true
            break
        end
    end
    Hud.Visible = anyOn
end

local function applyAccentTheme(color)
    C.Accent = color
    Title.Text = "pottasium.gg"
    Title.TextColor3 = color
    Credit.Text = Title.Text
    OpenButton.TextColor3 = color
    FlickButton.TextColor3 = color
    AimLockButton.TextColor3 = color
    if FovCircle:FindFirstChildOfClass("UIStroke") then
        FovCircle:FindFirstChildOfClass("UIStroke").Color = color
    end
    if OpenButton:FindFirstChildOfClass("UIStroke") then
        OpenButton:FindFirstChildOfClass("UIStroke").Color = color
    end
    if FlickButton:FindFirstChildOfClass("UIStroke") then
        FlickButton:FindFirstChildOfClass("UIStroke").Color = color
    end
    if AimLockButton:FindFirstChildOfClass("UIStroke") then
        AimLockButton:FindFirstChildOfClass("UIStroke").Color = color
    end
    Crosshair.TextColor3 = color
    TargetIndicator.BackgroundColor3 = color
    Sidebar.ScrollBarImageColor3 = color
    Content.ScrollBarImageColor3 = color
    if TopTabButtons then
        for _, item in pairs(TopTabButtons) do
            if item.Bar then
                item.Bar.BackgroundColor3 = color
            end
        end
    end
end

local function isTeammate(plr)
    return plr and Player and Player.Team and plr.Team == Player.Team
end

local function getPlayerEspColor(plr)
    if FeatureStates["Team Colors"] and plr and plr.Team then
        return plr.Team.TeamColor.Color
    end
    if isTeammate(plr) then
        return Color3.fromRGB(80, 215, 130)
    end
    return C.Accent
end

local function isValidEnemyCharacter(model)
    if not model or (Player and model == Player.Character) then return false end
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return false end
    local targetPlayer = Players and Players:GetPlayerFromCharacter(model)
    if isTeammate(targetPlayer) then
        return false
    end
    return true
end

local function getAimPart(model)
    local list = (Config.AimMode == "Torso") and Config.TorsoPriority or Config.HeadPriority
    for _, partName in ipairs(list) do
        local part = model:FindFirstChild(partName)
        if part and part:IsA("BasePart") then
            return part
        end
    end
    return nil
end

local function getPartVelocity(model, part)
    if not part then return Vector3.zero end
    local vel = part.AssemblyLinearVelocity
    if vel and vel.Magnitude > 0.25 then
        return vel
    end
    local root = model and model:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") and root.AssemblyLinearVelocity.Magnitude > 0.25 then
        return root.AssemblyLinearVelocity
    end
    local hum = model and model:FindFirstChildOfClass("Humanoid")
    if hum and hum.MoveDirection.Magnitude > 0.05 then
        return hum.MoveDirection * (hum.WalkSpeed > 0 and hum.WalkSpeed or Config.DefaultWalkSpeed)
    end
    return Vector3.zero
end

local function predictTargetPosition(origin, model, part)
    local basePos = part.Position
    local vel = getPartVelocity(model, part)
    local dist = (basePos - origin).Magnitude
    local travelTime = Config.ProjectileSpeed > 0 and (dist / Config.ProjectileSpeed) or 0
    local leadTime = math.clamp(travelTime + Config.PredictionLead, 0, 0.45)
    local predicted = basePos + (vel * leadTime)
    if vel.Y > 8 then
        predicted = predicted + Vector3.new(0, math.clamp(vel.Y * 0.04, 0, 1.2), 0)
    end
    return predicted
end

local function hasLineOfSight(origin, targetPos, targetModel)
    if not Workspace then return true end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local filter = {}
    if Player and Player.Character then
        table.insert(filter, Player.Character)
    end
    if targetModel then
        table.insert(filter, targetModel)
    end
    params.FilterDescendantsInstances = filter
    params.IgnoreWater = true

    local delta = targetPos - origin
    if delta.Magnitude < 0.5 then return true end
    local result = Workspace:Raycast(origin, delta, params)
    return result == nil
end

local function collectCandidateCharacters()
    local candidates = {}
    if Players then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= Player and plr.Character then
                table.insert(candidates, plr.Character)
            end
        end
    end
    return candidates
end

local function findClosestTargetInFov(customFov)
    local camera = Workspace and Workspace.CurrentCamera
    if not camera then return nil, nil, nil end

    local fovLimit = customFov or Config.FovRadius
    local vp = camera.ViewportSize
    local screenCenter = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    local bestPart = nil
    local bestScreenPos = nil
    local bestPredictedPos = nil
    local bestScore = math.huge
    local matched = {}

    local candidates = collectCandidateCharacters()
    local maxIterations = math.min(#candidates, Config.MaxCandidates)
    for i = 1, maxIterations do
        local model = candidates[i]
        if isValidEnemyCharacter(model) then
            local part = getAimPart(model)
            if part then
                local dist = (part.Position - camera.CFrame.Position).Magnitude
                if dist <= Config.MaxTargetDistance then
                    local predictedWorld = predictTargetPosition(camera.CFrame.Position, model, part)
                    local screenPoint, onScreen = camera:WorldToViewportPoint(predictedWorld)
                    if not onScreen then
                        screenPoint, onScreen = camera:WorldToViewportPoint(part.Position)
                    end
                    if onScreen and screenPoint.Z > 0 then
                        local pt2d = Vector2.new(screenPoint.X, screenPoint.Y)
                        local fovDist = (pt2d - screenCenter).Magnitude
                        if fovDist <= fovLimit and hasLineOfSight(camera.CFrame.Position, predictedWorld, model) then
                            local score = (fovDist * 1.35) + (dist * 0.05)
                            table.insert(matched, {
                                part = part,
                                pos = pt2d,
                                predicted = predictedWorld,
                                score = score,
                            })
                            if score < bestScore then
                                bestScore = score
                                bestPart = part
                                bestScreenPos = pt2d
                                bestPredictedPos = predictedWorld
                            end
                        end
                    end
                end
            end
        end
    end

    if FeatureStates["Target Selection"] and #matched > 0 then
        local idx = ((Config.TargetCycleIndex - 1) % #matched) + 1
        local pick = matched[idx]
        return pick.part, pick.pos, pick.predicted
    end

    return bestPart, bestScreenPos, bestPredictedPos
end

local function computeSilentAimDirection(origin, fallbackDirection)
    local baseDir = (typeof(fallbackDirection) == "Vector3" and fallbackDirection.Magnitude > 1e-4)
        and fallbackDirection.Unit or Vector3.zAxis

    if not FeatureStates["Silent Aim"] then
        lastSmoothDir = baseDir
        return baseDir
    end

    local aimPoint = activeSilentPredictedPos
    if not aimPoint and activeSilentTargetPart and activeSilentTargetPart.Parent then
        aimPoint = predictTargetPosition(origin, activeSilentTargetPart.Parent, activeSilentTargetPart)
    end
    if not aimPoint then
        local part, _, pred = findClosestTargetInFov()
        if part then
            aimPoint = pred or part.Position
        end
    end
    if not aimPoint then
        lastSmoothDir = baseDir
        return baseDir
    end

    shotsFired = shotsFired + 1
    hitsLanded = hitsLanded + 1

    local delta = aimPoint - origin
    if delta.Magnitude < 1e-4 then
        return baseDir
    end

    local desiredDir = delta.Unit
    if FeatureStates["Aim Smoothness"] then
        local alpha = math.clamp(Config.AimSmoothness, 0.04, 1)
        local currentDir = lastSmoothDir or baseDir
        local blended = currentDir:Lerp(desiredDir, alpha)
        local resultDir = blended.Magnitude > 1e-4 and blended.Unit or desiredDir
        lastSmoothDir = resultDir
        return resultDir
    end

    lastSmoothDir = desiredDir
    return desiredDir
end

local function triggerFlick(forced)
    if not FeatureStates["Flick Bot"] and not forced then return false end
    local now = os.clock()
    if (now - lastFlickTime) < Config.FlickCooldown then
        return false
    end

    local cam = Workspace and Workspace.CurrentCamera
    if not cam then return false end

    local part, _, predicted = findClosestTargetInFov(Config.FovRadius * 1.45)
    local aimPos = predicted or (part and part.Position)
    if not aimPos then
        notify("Flick: no target in range")
        return false
    end

    lastFlickTime = now
    flickCount = flickCount + 1
    flickTargetPos = aimPos
    flickSnapProgress = 0
    activeSilentTargetPart = part
    activeSilentPredictedPos = aimPos

    local lookCf = CFrame.lookAt(cam.CFrame.Position, aimPos)
    cam.CFrame = cam.CFrame:Lerp(lookCf, Config.FlickSnapAlpha)
    notify("Flick (" .. Config.AimMode .. ") #" .. tostring(flickCount))
    return true
end

local bridgeContainer = PlayerGui or GuiParent
if bridgeContainer then
    pcall(function()
        local existingBridge = bridgeContainer:FindFirstChild("PottasiumSilentAim")
        if existingBridge then existingBridge:Destroy() end

        local SilentAimBridge = Instance.new("BindableFunction")
        SilentAimBridge.Name = "PottasiumSilentAim"
        SilentAimBridge.OnInvoke = function(origin, fallbackDirection)
            if typeof(origin) ~= "Vector3" then
                local cam = Workspace and Workspace.CurrentCamera
                origin = cam and cam.CFrame.Position or Vector3.zero
            end
            return computeSilentAimDirection(origin, fallbackDirection)
        end
        SilentAimBridge.Parent = bridgeContainer

        local existingFlickBridge = bridgeContainer:FindFirstChild("PottasiumFlickAim")
        if existingFlickBridge then existingFlickBridge:Destroy() end

        local FlickBridge = Instance.new("BindableFunction")
        FlickBridge.Name = "PottasiumFlickAim"
        FlickBridge.OnInvoke = function()
            return triggerFlick(true)
        end
        FlickBridge.Parent = bridgeContainer

        local existingAimbotBridge = bridgeContainer:FindFirstChild("PottasiumAimbot")
        if existingAimbotBridge then existingAimbotBridge:Destroy() end

        local AimbotBridge = Instance.new("BindableFunction")
        AimbotBridge.Name = "PottasiumAimbot"
        AimbotBridge.OnInvoke = function(action)
            if action == "toggle" then
                aimbotLockToggleActive = not aimbotLockToggleActive
                AimLockButton.Text = aimbotLockToggleActive and "LOCKED" or "LOCK"
                return aimbotLockToggleActive
            elseif action == "clear" then
                aimbotLockedTargetPart = nil
                return true
            end
            return aimbotLockedTargetPart
        end
        AimbotBridge.Parent = bridgeContainer
    end)
end

-- Hitbox visualizer helpers
local function clearHitboxes()
    for _, box in ipairs(hitboxAdornments) do
        if box then box:Destroy() end
    end
    hitboxAdornments = {}
end

local function refreshHitboxes()
    clearHitboxes()
    if not FeatureStates["Hitbox Visualizer"] then return end
    local candidates = collectCandidateCharacters()
    local priority = (Config.AimMode == "Torso") and Config.TorsoPriority or Config.HeadPriority
    for i = 1, math.min(#candidates, Config.MaxCandidates) do
        local model = candidates[i]
        for idx, partName in ipairs(priority) do
            local part = model:FindFirstChild(partName)
            if part and part:IsA("BasePart") then
                local box = Instance.new("BoxHandleAdornment")
                box.Name = "PottasiumHitbox"
                box.Adornee = part
                box.Size = part.Size
                box.Color3 = (idx == 1) and C.Accent or Color3.fromRGB(120, 130, 160)
                box.Transparency = (idx == 1) and 0.55 or 0.78
                box.AlwaysOnTop = true
                box.ZIndex = 5
                box.Parent = ScreenGui
                table.insert(hitboxAdornments, box)
            end
        end
    end
end

-- ESP helpers
local function clearHighlights()
    for model, hl in pairs(espHighlights) do
        if hl then hl:Destroy() end
        espHighlights[model] = nil
    end
end

local function refreshHighlights()
    clearHighlights()
    if not FeatureStates["Character Outlines"] or not Players then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= Player and plr.Character then
            local espCol = getPlayerEspColor(plr)
            local hl = Instance.new("Highlight")
            hl.Name = "PottasiumOutline"
            hl.FillTransparency = 0.72
            hl.OutlineTransparency = 0
            hl.FillColor = espCol
            hl.OutlineColor = Color3.new(1, 1, 1)
            hl.Adornee = plr.Character
            hl.Parent = plr.Character
            espHighlights[plr.Character] = hl
        end
    end
end

local function clearEspBoxes()
    for plr, box in pairs(espBoxes) do
        if box then box:Destroy() end
        espBoxes[plr] = nil
    end
end

local function refreshEspBoxes()
    clearEspBoxes()
    if not FeatureStates["Bounding Boxes"] or not Players then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= Player and plr.Character then
            local root = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("UpperTorso") or plr.Character:FindFirstChild("Torso")
            if root and root:IsA("BasePart") then
                local espCol = getPlayerEspColor(plr)
                local box = Instance.new("SelectionBox")
                box.Name = "PottasiumBoundBox"
                box.Adornee = root
                box.Color3 = espCol
                box.LineThickness = 0.035
                box.SurfaceTransparency = 0.85
                box.SurfaceColor3 = espCol
                box.Parent = ScreenGui
                espBoxes[plr] = box
            end
        end
    end
end

local function clearEspGuis()
    for plr, bb in pairs(espGuis) do
        if bb then bb:Destroy() end
        espGuis[plr] = nil
    end
end

local function refreshEspGuis()
    clearEspGuis()
    local needGui = FeatureStates["Player Names"] or FeatureStates["Team Indicators"]
        or FeatureStates["Distance Display"] or FeatureStates["Health Display"]
        or FeatureStates["Bounding Boxes"]
    if not needGui or not Players then return end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= Player and plr.Character then
            local head = plr.Character:FindFirstChild("Head")
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            if head and head:IsA("BasePart") then
                local espCol = getPlayerEspColor(plr)
                local bb = Instance.new("BillboardGui")
                bb.Name = "PottasiumEspTag"
                bb.Adornee = head
                bb.Size = UDim2.fromOffset(156, 48)
                bb.StudsOffset = Vector3.new(0, 2.35, 0)
                bb.AlwaysOnTop = true
                bb.Parent = ScreenGui

                local holder = Instance.new("Frame")
                holder.Size = UDim2.fromScale(1, 1)
                holder.BackgroundColor3 = C.Window
                holder.BackgroundTransparency = FeatureStates["Bounding Boxes"] and 0.25 or 0.45
                holder.BorderSizePixel = 0
                holder.Parent = bb
                corner(holder, 4)
                if FeatureStates["Bounding Boxes"] then
                    stroke(holder, espCol, 1, 0.2)
                end

                local parts = {}
                if FeatureStates["Player Names"] then table.insert(parts, plr.DisplayName) end
                if FeatureStates["Team Indicators"] and plr.Team then table.insert(parts, "[" .. plr.Team.Name .. "]") end
                if FeatureStates["Health Display"] and hum then
                    table.insert(parts, math.max(0, math.floor(hum.Health)) .. "/" .. math.max(1, math.floor(hum.MaxHealth)) .. "HP")
                end
                if FeatureStates["Distance Display"] then
                    local myRoot = Player and Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
                    if myRoot then
                        table.insert(parts, math.floor((head.Position - myRoot.Position).Magnitude) .. "m")
                    end
                end

                local txt = Instance.new("TextLabel")
                txt.Size = UDim2.new(1, -6, 1, FeatureStates["Health Display"] and -8 or -2)
                txt.Position = UDim2.fromOffset(3, 1)
                txt.BackgroundTransparency = 1
                txt.TextColor3 = espCol
                txt.TextSize = 10
                txt.Font = Enum.Font.Code
                txt.TextWrapped = true
                txt.Text = (#parts > 0) and table.concat(parts, " | ") or plr.DisplayName
                txt.Parent = holder

                if FeatureStates["Health Display"] and hum then
                    local barBg = Instance.new("Frame")
                    barBg.Name = "HpBarBg"
                    barBg.Size = UDim2.new(1, -8, 0, 4)
                    barBg.Position = UDim2.new(0, 4, 1, -6)
                    barBg.BackgroundColor3 = Color3.fromRGB(35, 35, 42)
                    barBg.BorderSizePixel = 0
                    barBg.Parent = holder
                    corner(barBg, 2)

                    local ratio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
                    local hpColor = (ratio > 0.5) and Color3.fromRGB(70, 220, 120)
                        or ((ratio > 0.25) and Color3.fromRGB(240, 190, 60) or Color3.fromRGB(235, 70, 75))

                    local barFill = Instance.new("Frame")
                    barFill.Name = "HpBarFill"
                    barFill.Size = UDim2.new(ratio, 0, 1, 0)
                    barFill.BackgroundColor3 = hpColor
                    barFill.BorderSizePixel = 0
                    barFill.Parent = barBg
                    corner(barFill, 2)
                end

                espGuis[plr] = bb
            end
        end
    end
end

local function getOrCreateTracer(plr)
    if espTracers[plr] then return espTracers[plr] end
    local line = Instance.new("Frame")
    line.Name = "PottasiumTracer"
    line.AnchorPoint = Vector2.new(0.5, 0.5)
    line.BorderSizePixel = 0
    line.BackgroundTransparency = 0.2
    line.Visible = false
    line.Parent = TracerContainer
    espTracers[plr] = line
    return line
end

local function updateTracers()
    if not FeatureStates["Tracers"] or not Players then
        TracerContainer.Visible = false
        return
    end
    local cam = Workspace and Workspace.CurrentCamera
    if not cam then
        TracerContainer.Visible = false
        return
    end
    TracerContainer.Visible = true
    local vp = cam.ViewportSize
    local origin2d = Vector2.new(vp.X * 0.5, vp.Y * 0.92)

    local activePlayers = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= Player and plr.Character then
            activePlayers[plr] = true
            local root = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("Head")
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            local line = getOrCreateTracer(plr)
            if root and root:IsA("BasePart") and hum and hum.Health > 0 then
                local screenPt, onScreen = cam:WorldToViewportPoint(root.Position)
                if onScreen and screenPt.Z > 0 then
                    local target2d = Vector2.new(screenPt.X, screenPt.Y)
                    local delta = target2d - origin2d
                    local distPx = delta.Magnitude
                    if distPx > 2 then
                        line.BackgroundColor3 = getPlayerEspColor(plr)
                        line.Size = UDim2.fromOffset(distPx, 1.5)
                        line.Position = UDim2.fromOffset((origin2d.X + target2d.X) * 0.5, (origin2d.Y + target2d.Y) * 0.5)
                        line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
                        line.Visible = true
                    else
                        line.Visible = false
                    end
                else
                    line.Visible = false
                end
            else
                line.Visible = false
            end
        end
    end

    for plr, line in pairs(espTracers) do
        if not activePlayers[plr] then
            line:Destroy()
            espTracers[plr] = nil
        end
    end
end

local function refreshAllEsp()
    refreshHighlights()
    refreshEspBoxes()
    refreshEspGuis()
    updateTracers()
end

local function bindHumanoidEvents(character)
    if humanoidJumpConn then humanoidJumpConn:Disconnect() humanoidJumpConn = nil end
    if humanoidStateConn then humanoidStateConn:Disconnect() humanoidStateConn = nil end

    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end

    if FeatureStates["Sprint Toggle"] then
        humanoid.WalkSpeed = Config.SprintSpeed
    end
    if FeatureStates["Jump Statistics"] then
        humanoid.UseJumpPower = true
        humanoid.JumpPower = Config.JumpBoostPower
    end

    humanoidJumpConn = humanoid.Jumping:Connect(function(active)
        if active then
            jumpCount = jumpCount + 1
        end
    end)

    humanoidStateConn = humanoid.StateChanged:Connect(function(_, newState)
        if newState == Enum.HumanoidStateType.Landed and FeatureStates["Landing Effects"] and Workspace then
            local root = character:FindFirstChild("HumanoidRootPart")
            if root then
                local ring = Instance.new("Part")
                ring.Name = "PottasiumLandRing"
                ring.Shape = Enum.PartType.Cylinder
                ring.Size = Vector3.new(0.2, 4, 4)
                ring.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
                ring.Anchored = true
                ring.CanCollide = false
                ring.Material = Enum.Material.Neon
                ring.Color = C.Accent
                ring.Transparency = 0.35
                ring.Parent = Workspace
                task.delay(0.35, function()
                    if ring and ring.Parent then ring:Destroy() end
                end)
            end
        end
    end)
end

-- SleepyHub-caliber Aimbot target acquisition + frame-rate-independent camera tracking
local function isStickyTargetStillValid(part)
    if not part or not part.Parent then return false end
    local model = part.Parent
    if not isValidEnemyCharacter(model) then return false end
    local cam = Workspace and Workspace.CurrentCamera
    if not cam then return false end

    local dist = (part.Position - cam.CFrame.Position).Magnitude
    if dist > Config.MaxTargetDistance then return false end

    local predicted = predictTargetPosition(cam.CFrame.Position, model, part)
    local screenPt, onScreen = cam:WorldToViewportPoint(predicted)
    if not onScreen or screenPt.Z <= 0 then return false end

    local vp = cam.ViewportSize
    local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    local fovDist = (Vector2.new(screenPt.X, screenPt.Y) - center).Magnitude
    if fovDist > (Config.FovRadius * 1.35) then return false end

    if Config.AimbotWallCheck and not hasLineOfSight(cam.CFrame.Position, predicted, model) then
        return false
    end

    return true
end

local function resolveAimbotTarget()
    local cam = Workspace and Workspace.CurrentCamera
    if not cam then return nil, nil, nil end

    if Config.AimbotStickyLock and aimbotLockedTargetPart and isStickyTargetStillValid(aimbotLockedTargetPart) then
        local model = aimbotLockedTargetPart.Parent
        local preferredPart = getAimPart(model) or aimbotLockedTargetPart
        aimbotLockedTargetPart = preferredPart
        local predicted = predictTargetPosition(cam.CFrame.Position, model, preferredPart)
        local sp, onScreen = cam:WorldToViewportPoint(predicted)
        if onScreen and sp.Z > 0 then
            return preferredPart, Vector2.new(sp.X, sp.Y), predicted
        end
    end

    -- Fallback or fresh acquisition inside FOV
    local fovLimit = Config.FovRadius
    local vp = cam.ViewportSize
    local screenCenter = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    local bestPart, bestScreenPos, bestPredicted = nil, nil, nil
    local bestScore = math.huge

    local candidates = collectCandidateCharacters()
    for i = 1, math.min(#candidates, Config.MaxCandidates) do
        local model = candidates[i]
        if isValidEnemyCharacter(model) then
            local part = getAimPart(model)
            if part then
                local dist = (part.Position - cam.CFrame.Position).Magnitude
                if dist <= Config.MaxTargetDistance then
                    local predicted = predictTargetPosition(cam.CFrame.Position, model, part)
                    local sp, onScreen = cam:WorldToViewportPoint(predicted)
                    if onScreen and sp.Z > 0 then
                        local pt2d = Vector2.new(sp.X, sp.Y)
                        local fovDist = (pt2d - screenCenter).Magnitude
                        local visibleOk = (not Config.AimbotWallCheck) or hasLineOfSight(cam.CFrame.Position, predicted, model)
                        if fovDist <= fovLimit and visibleOk then
                            local score = (fovDist * 1.4) + (dist * 0.04)
                            if score < bestScore then
                                bestScore = score
                                bestPart = part
                                bestScreenPos = pt2d
                                bestPredicted = predicted
                            end
                        end
                    end
                end
            end
        end
    end

    aimbotLockedTargetPart = bestPart
    return bestPart, bestScreenPos, bestPredicted
end

local function stepAimbot(dt)
    if not FeatureStates["Aimbot"] then
        aimbotLockedTargetPart = nil
        return
    end

    -- When Aimbot Lock Button mode is active, require LOCK toggle or RightMouseButton/E hold
    if FeatureStates["Aimbot Lock Button"] then
        local rmbHeld = UserInputService and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        if not (aimbotLockToggleActive or rmbHeld) then
            aimbotLockedTargetPart = nil
            TargetIndicator.Visible = false
            return
        end
    end

    local cam = Workspace and Workspace.CurrentCamera
    if not cam then return end

    local part, screenPos, predictedPos = resolveAimbotTarget()
    if not part or not predictedPos or not screenPos then
        TargetIndicator.Visible = false
        return
    end

    TargetIndicator.Position = UDim2.fromOffset(screenPos.X, screenPos.Y)
    TargetIndicator.Visible = true

    local vp = cam.ViewportSize
    local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    if (screenPos - center).Magnitude <= Config.AimbotDeadzonePx then
        return
    end

    local desiredCf = CFrame.lookAt(cam.CFrame.Position, predictedPos)
    local baseSmooth = FeatureStates["Aim Smoothness"] and 0.20 or Config.AimbotSmoothing
    local alpha = 1 - math.pow(1 - math.clamp(baseSmooth, 0.05, 0.98), math.clamp(dt * 60, 0.25, 3))
    cam.CFrame = cam.CFrame:Lerp(desiredCf, alpha)
end

-- Feature handlers
FeatureHandlers["Aimbot"] = function(enabled)
    aimbotLockedTargetPart = nil
    aimbotLockToggleActive = enabled
    AimLockButton.Text = enabled and "LOCKED" or "LOCK"
    AimLockButton.Visible = enabled or FeatureStates["Aimbot Lock Button"]
    FovCircle.Visible = enabled or FeatureStates["Aimbot"] or FeatureStates["FOV Display"] or FeatureStates["Silent Aim"] or FeatureStates["Flick Bot"]
    TargetIndicator.Visible = false
    if enabled then
        notify("Axis Aimbot (" .. Config.AimMode .. ") active — Axis Lock + Prediction")
    end
end

FeatureHandlers["Aimbot Lock Button"] = function(enabled)
    AimLockButton.Visible = enabled or FeatureStates["Aimbot"]
    if enabled then
        aimbotLockToggleActive = false
        AimLockButton.Text = "LOCK"
        notify("Tap LOCK button or hold RMB to engage Aimbot")
    else
        aimbotLockToggleActive = FeatureStates["Aimbot"]
        AimLockButton.Text = aimbotLockToggleActive and "LOCKED" or "LOCK"
    end
end

FeatureHandlers["Aimbot Wall Check"] = function(enabled)
    Config.AimbotWallCheck = enabled
    aimbotLockedTargetPart = nil
    notify("Axis Wall Check: " .. (enabled and "ON" or "OFF"))
end

FeatureHandlers["Aimbot Sticky Target"] = function(enabled)
    Config.AimbotStickyLock = enabled
    if not enabled then
        aimbotLockedTargetPart = nil
    end
    notify("Axis Sticky Target: " .. (enabled and "ON" or "OFF"))
end

FeatureHandlers["Silent Aim"] = function(enabled)
    activeSilentTargetPart = nil
    activeSilentPredictedPos = nil
    lastSmoothDir = nil
    TargetIndicator.Visible = false
    FovCircle.Visible = enabled or FeatureStates["Aimbot"] or FeatureStates["FOV Display"] or FeatureStates["Flick Bot"]
    if enabled then
        if reactionStartClock then
            lastReactionMs = math.floor((os.clock() - reactionStartClock) * 1000)
            reactionStartClock = nil
        end
    else
        reactionStartClock = os.clock()
    end
end

FeatureHandlers["Flick Bot"] = function(enabled)
    FlickButton.Visible = enabled
    FovCircle.Visible = enabled or FeatureStates["Aimbot"] or FeatureStates["FOV Display"] or FeatureStates["Silent Aim"]
    if enabled then
        notify("Flick (" .. Config.AimMode .. ") armed — tap FLICK or Q")
        triggerFlick(true)
    else
        flickTargetPos = nil
        flickSnapProgress = 0
    end
end

FeatureHandlers["Hit Part: Head / Torso"] = function(enabled)
    Config.AimMode = enabled and "Torso" or "Head"
    activeSilentTargetPart = nil
    activeSilentPredictedPos = nil
    if FeatureStates["Hitbox Visualizer"] then
        refreshHitboxes()
    end
    notify("Aim part set to " .. Config.AimMode)
end

FeatureHandlers["Aim Trainer"] = function(enabled)
    FovCircle.Visible = enabled or FeatureStates["Aimbot"] or FeatureStates["FOV Display"] or FeatureStates["Silent Aim"] or FeatureStates["Flick Bot"]
    Crosshair.Visible = enabled or FeatureStates["Local Crosshair"]
end

FeatureHandlers["FOV Display"] = function(enabled)
    FovCircle.Visible = enabled or FeatureStates["Aimbot"] or FeatureStates["Silent Aim"] or FeatureStates["Flick Bot"]
end

FeatureHandlers["Aim Smoothness"] = function(enabled)
    Config.AimSmoothness = enabled and 0.14 or 0.22
end

FeatureHandlers["Target Selection"] = function(enabled)
    if enabled then
        Config.TargetCycleIndex = Config.TargetCycleIndex + 1
    end
    refreshHitboxes()
end

FeatureHandlers["Reaction Trainer"] = function(enabled)
    if enabled then
        reactionStartClock = os.clock()
        notify("Reaction timer armed")
    elseif reactionStartClock then
        lastReactionMs = math.floor((os.clock() - reactionStartClock) * 1000)
        reactionStartClock = nil
        notify("Reaction: " .. tostring(lastReactionMs) .. "ms")
    end
end

FeatureHandlers["Hitbox Visualizer"] = function(enabled)
    if enabled then
        refreshHitboxes()
    else
        clearHitboxes()
    end
end

FeatureHandlers["Damage Display"] = function(enabled) setHudFlag("combatStats", enabled) end
FeatureHandlers["Shooting Practice"] = function(enabled) setHudFlag("combatStats", enabled or FeatureStates["Damage Display"]) end
FeatureHandlers["Training Statistics"] = function(enabled) setHudFlag("combatStats", enabled) end

-- Player Visuals
FeatureHandlers["Player Names"] = function() refreshEspGuis() end
FeatureHandlers["Team Indicators"] = function() refreshEspGuis() end
FeatureHandlers["Distance Display"] = function() refreshEspGuis() end
FeatureHandlers["Health Display"] = function() refreshEspGuis() end
FeatureHandlers["Bounding Boxes"] = function()
    refreshEspBoxes()
    refreshEspGuis()
end
FeatureHandlers["Tracers"] = function(enabled)
    updateTracers()
    if not enabled then TracerContainer.Visible = false end
end
FeatureHandlers["Team Colors"] = function()
    refreshAllEsp()
end
FeatureHandlers["Character Outlines"] = function(enabled)
    if enabled then
        refreshHighlights()
    else
        clearHighlights()
    end
end
FeatureHandlers["Player Count"] = function(enabled) setHudFlag("players", enabled) end
FeatureHandlers["Local Crosshair"] = function(enabled) Crosshair.Visible = enabled end
FeatureHandlers["Visual Debugger"] = function(enabled)
    refreshAllEsp()
    refreshHitboxes()
    setHudFlag("world", enabled)
end

-- Rage & Combat Lab
FeatureHandlers["Combat Simulator"] = function(enabled) setHudFlag("combatStats", enabled) end
FeatureHandlers["Recoil Trainer"] = function(enabled) Crosshair.Visible = enabled or FeatureStates["Local Crosshair"] end
FeatureHandlers["Fire Rate Display"] = function(enabled) setHudFlag("fireRate", enabled) end
FeatureHandlers["Weapon Statistics"] = function(enabled) setHudFlag("weaponStats", enabled) end
FeatureHandlers["Hit Registration Test"] = function(enabled) setHudFlag("combatStats", enabled) end
FeatureHandlers["Damage Simulator"] = function(enabled) setHudFlag("combatStats", enabled) end
FeatureHandlers["Combat Analytics"] = function(enabled) setHudFlag("combatStats", enabled) end
FeatureHandlers["Training Mode"] = function(enabled)
    setHudFlag("practiceTimer", enabled)
end
FeatureHandlers["Combat Notifications"] = function(enabled) if enabled then notify("Combat notifications active") end end

-- Movement
FeatureHandlers["Walk Speed Display"] = function(enabled) setHudFlag("speed", enabled) end
FeatureHandlers["Jump Statistics"] = function(enabled)
    setHudFlag("jump", enabled)
    local humanoid = Player and Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        humanoid.UseJumpPower = true
        humanoid.JumpPower = enabled and Config.JumpBoostPower or Config.DefaultJumpPower
    end
end
FeatureHandlers["Movement Trainer"] = function(enabled)
    setHudFlag("speed", enabled)
    setHudFlag("velocity", enabled)
    setHudFlag("moveTimer", enabled)
end
FeatureHandlers["Sprint Toggle"] = function(enabled)
    local humanoid = Player and Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        humanoid.WalkSpeed = enabled and Config.SprintSpeed or Config.DefaultWalkSpeed
    end
end
FeatureHandlers["Movement Timer"] = function(enabled) setHudFlag("moveTimer", enabled) end
FeatureHandlers["Velocity Display"] = function(enabled) setHudFlag("velocity", enabled) end
FeatureHandlers["Landing Effects"] = function()
    if Player and Player.Character then bindHumanoidEvents(Player.Character) end
end
FeatureHandlers["Jump Counter"] = function(enabled) setHudFlag("jump", enabled) end
FeatureHandlers["Movement Analytics"] = function(enabled) setHudFlag("moveAnalytics", enabled) end
FeatureHandlers["Parkour Practice"] = function(enabled)
    local humanoid = Player and Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        humanoid.UseJumpPower = true
        humanoid.JumpPower = enabled and Config.JumpBoostPower or Config.DefaultJumpPower
        humanoid.WalkSpeed = enabled and Config.SprintSpeed or Config.DefaultWalkSpeed
    end
    setHudFlag("jump", enabled)
end

-- Sleepy Hub
FeatureHandlers["Sleepy Theme"] = function(enabled)
    applyAccentTheme(enabled and Color3.fromRGB(155, 130, 220) or originalAccent)
end
FeatureHandlers["Sleepy Notifications"] = function(enabled) if enabled then notify("Sleepy notifications enabled") end end
FeatureHandlers["Night Mode"] = function(enabled)
    if not Lighting then return end
    if enabled then
        Lighting.Brightness = 1
        Lighting.ClockTime = 0
    else
        Lighting.Brightness = savedLighting.Brightness
        Lighting.ClockTime = savedLighting.ClockTime
    end
end
FeatureHandlers["Soft Animations"] = function(enabled) animDuration = enabled and 0.24 or 0.12 end
FeatureHandlers["Minimal Interface"] = function(enabled)
    Version.Visible = not enabled
    Credit.Visible = not enabled
end
FeatureHandlers["Sleepy Colors"] = function(enabled)
    Main.BackgroundColor3 = enabled and Color3.fromRGB(15, 13, 22) or C.Window
end
FeatureHandlers["Relaxed Crosshair"] = function(enabled)
    Crosshair.Text = enabled and "o" or "+"
    Crosshair.Visible = enabled or FeatureStates["Local Crosshair"]
end
FeatureHandlers["Ambient UI"] = function(enabled)
    Main.BackgroundTransparency = enabled and 0.12 or originalMainTransparency
end
FeatureHandlers["Compact Display"] = function(enabled)
    Main.Size = enabled and UDim2.fromOffset(330, 200) or UDim2.fromOffset(WIDTH, HEIGHT)
end
FeatureHandlers["Sleepy Preset"] = function(enabled)
    applyAccentTheme(enabled and Color3.fromRGB(155, 130, 220) or originalAccent)
    animDuration = enabled and 0.24 or 0.12
    Main.BackgroundTransparency = enabled and 0.12 or originalMainTransparency
end

-- Axis Hub
FeatureHandlers["Axis Theme"] = function(enabled)
    applyAccentTheme(enabled and Color3.fromRGB(255, 145, 70) or originalAccent)
end
FeatureHandlers["Axis Dashboard"] = function(enabled) setHudFlag("fps", enabled) setHudFlag("coords", enabled) end
FeatureHandlers["Axis Statistics"] = function(enabled) setHudFlag("combatStats", enabled) end
FeatureHandlers["Axis Notifications"] = function(enabled) if enabled then notify("Axis notifications active") end end
FeatureHandlers["Axis Color Preset"] = function(enabled)
    applyAccentTheme(enabled and Color3.fromRGB(255, 110, 60) or originalAccent)
end
FeatureHandlers["Axis Layout"] = function(enabled)
    Main.Position = enabled and UDim2.new(0.72, 0, 0.5, 0) or UDim2.fromScale(0.5, 0.5)
end
FeatureHandlers["Axis Performance"] = function(enabled) setHudFlag("fps", enabled) setHudFlag("ping", enabled) end
FeatureHandlers["Axis Visualizer"] = function(enabled) FovCircle.Visible = enabled end
FeatureHandlers["Axis Compact Mode"] = function(enabled)
    Main.Size = enabled and UDim2.fromOffset(340, 205) or UDim2.fromOffset(WIDTH, HEIGHT)
end
FeatureHandlers["Axis Configuration"] = function(enabled)
    applyAccentTheme(enabled and Color3.fromRGB(255, 145, 70) or originalAccent)
    setHudFlag("fps", enabled)
end

-- Matcha Hub
FeatureHandlers["Matcha Theme"] = function(enabled)
    applyAccentTheme(enabled and Color3.fromRGB(130, 205, 150) or originalAccent)
end
FeatureHandlers["Matcha Colors"] = function(enabled)
    Main.BackgroundColor3 = enabled and Color3.fromRGB(14, 20, 17) or C.Window
end
FeatureHandlers["Matcha Dashboard"] = function(enabled) setHudFlag("timer", enabled) setHudFlag("players", enabled) end
FeatureHandlers["Matcha Notifications"] = function(enabled) if enabled then notify("Matcha notifications active") end end
FeatureHandlers["Matcha Animations"] = function(enabled) animDuration = enabled and 0.18 or 0.12 end
FeatureHandlers["Matcha Layout"] = function(enabled)
    Main.Position = enabled and UDim2.new(0.28, 0, 0.5, 0) or UDim2.fromScale(0.5, 0.5)
end
FeatureHandlers["Matcha Crosshair"] = function(enabled)
    Crosshair.Text = enabled and "x" or "+"
    Crosshair.Visible = enabled
end
FeatureHandlers["Matcha Statistics"] = function(enabled) setHudFlag("sessionStats", enabled) end
FeatureHandlers["Matcha Preset"] = function(enabled)
    applyAccentTheme(enabled and Color3.fromRGB(130, 205, 150) or originalAccent)
    Main.BackgroundColor3 = enabled and Color3.fromRGB(14, 20, 17) or C.Window
end
FeatureHandlers["Matcha Compact Mode"] = function(enabled)
    Main.Size = enabled and UDim2.fromOffset(335, 205) or UDim2.fromOffset(WIDTH, HEIGHT)
end

-- World & Lighting
FeatureHandlers["Clock Display"] = function(enabled) setHudFlag("clock", enabled) end
FeatureHandlers["Lighting Information"] = function(enabled) setHudFlag("lightingInfo", enabled) end
FeatureHandlers["Atmosphere Display"] = function(enabled) setHudFlag("atmosphereInfo", enabled) end
FeatureHandlers["Brightness Display"] = function(enabled) setHudFlag("brightnessInfo", enabled) end
FeatureHandlers["World Information"] = function(enabled) setHudFlag("world", enabled) end
FeatureHandlers["Weather Display"] = function(enabled) setHudFlag("weatherInfo", enabled) end
FeatureHandlers["Environment Debugger"] = function(enabled)
    setHudFlag("lightingInfo", enabled)
    setHudFlag("atmosphereInfo", enabled)
    setHudFlag("world", enabled)
end
FeatureHandlers["Color Preview"] = function(enabled)
    if Lighting then
        Lighting.Ambient = enabled and C.Accent or savedLighting.Ambient
    end
end
FeatureHandlers["Time Information"] = function(enabled) setHudFlag("timeInfo", enabled) end
FeatureHandlers["World Statistics"] = function(enabled) setHudFlag("worldStats", enabled) end

-- Utilities
FeatureHandlers["FPS Display"] = function(enabled) setHudFlag("fps", enabled) end
FeatureHandlers["Session Timer"] = function(enabled) setHudFlag("timer", enabled) end
FeatureHandlers["Clock"] = function(enabled) setHudFlag("clock", enabled) end
FeatureHandlers["Coordinate Display"] = function(enabled) setHudFlag("coords", enabled) end
FeatureHandlers["Ping Display"] = function(enabled) setHudFlag("ping", enabled) end
FeatureHandlers["UI Scale"] = function(enabled)
    manualScaleOverride = enabled and 1.15 or nil
    applyScale()
end
FeatureHandlers["Quick Notifications"] = function(enabled) if enabled then notify("Quick notifications enabled") end end
FeatureHandlers["Reset Interface"] = function(enabled)
    if enabled then
        manualScaleOverride = nil
        draggableEnabled = true
        animDuration = 0.12
        Main.Size = UDim2.fromOffset(WIDTH, HEIGHT)
        Main.Position = UDim2.fromScale(0.5, 0.5)
        OpenButton.Position = UDim2.new(0, 14, 0.5, -22)
        FlickButton.Position = UDim2.new(1, -68, 0.58, -26)
        AimLockButton.Position = UDim2.new(1, -68, 0.44, -26)
        Main.BackgroundColor3 = C.Window
        Main.BackgroundTransparency = originalMainTransparency
        applyAccentTheme(originalAccent)
        applyScale()
        notify("Interface reset")
    end
end
FeatureHandlers["Help Panel"] = function(enabled)
    if enabled then notify("Tap P to toggle | Tap FLICK to snap") end
end
FeatureHandlers["Debug Console"] = function(enabled)
    setHudFlag("fps", enabled)
    setHudFlag("ping", enabled)
    setHudFlag("coords", enabled)
end

-- Lua Studio
FeatureHandlers["Code Viewer"] = function(enabled) notify(enabled and "Mobile standalone build active" or "Code viewer closed") end
FeatureHandlers["Syntax Reference"] = function(enabled) notify(enabled and "Luau types: Vector3, CFrame, RaycastParams" or "Syntax ref closed") end
FeatureHandlers["Lua Notes"] = function(enabled) notify(enabled and "Bridges: PottasiumSilentAim & PottasiumFlickAim" or "Lua notes closed") end
FeatureHandlers["Function Library"] = function(enabled) notify(enabled and "Helpers: predictTargetPosition, refreshAllEsp" or "Lib closed") end
FeatureHandlers["Code Formatter Helper"] = function(enabled) notify(enabled and "Keyless standalone — zero HTTP calls" or "Formatter idle") end
FeatureHandlers["Error Notes"] = function(enabled) notify(enabled and "Errors log with [POTTASIUM]" or "Error notes closed") end
FeatureHandlers["Script Information"] = function(enabled) notify(enabled and "POTTASIUM.GG V6 PREMIUM (v6)" or "Script info closed") end
FeatureHandlers["Variable Inspector"] = function(enabled) setHudFlag("coords", enabled) setHudFlag("velocity", enabled) end
FeatureHandlers["API Reference"] = function(enabled) notify(enabled and "Services: Players, RunService, UIS, TweenService" or "API ref closed") end
FeatureHandlers["Developer Mode"] = function(enabled)
    setHudFlag("fps", enabled)
    setHudFlag("ping", enabled)
    setHudFlag("world", enabled)
end

-- Audio Studio
FeatureHandlers["Music Interface"] = function(enabled) setHudFlag("musicInfo", enabled) end
FeatureHandlers["Volume Display"] = function(enabled) setHudFlag("volumeInfo", enabled) end
FeatureHandlers["Audio Visualizer"] = function(enabled) setHudFlag("volumeInfo", enabled) end
FeatureHandlers["Sound Notifications"] = function(enabled) if enabled then notify("Sound alerts active") end end
FeatureHandlers["Mute Interface Sounds"] = function(enabled)
    if SoundService then SoundService:SetAttribute("PottasiumMuted", enabled) end
end
FeatureHandlers["Audio Settings"] = function(enabled) setHudFlag("volumeInfo", enabled) end
FeatureHandlers["Sound Test"] = function(enabled)
    if enabled and SoundService then
        pcall(function()
            local s = Instance.new("Sound")
            s.SoundId = "rbxassetid://9118823105"
            s.Volume = SoundService:GetAttribute("PottasiumMuted") and 0 or 0.4
            s.Parent = SoundService
            s:Play()
            s.Ended:Connect(function() s:Destroy() end)
        end)
    end
end
FeatureHandlers["Music Information"] = function(enabled) setHudFlag("musicInfo", enabled) end
FeatureHandlers["Audio Preset"] = function(enabled)
    if SoundService then SoundService:SetAttribute("PottasiumMuted", not enabled) end
end
FeatureHandlers["Audio Debugger"] = function(enabled) setHudFlag("volumeInfo", enabled) setHudFlag("musicInfo", enabled) end

-- Mobile Hub
FeatureHandlers["Mobile Layout"] = function(enabled)
    Main.Size = enabled and UDim2.fromOffset(330, 200) or UDim2.fromOffset(WIDTH, HEIGHT)
end
FeatureHandlers["Touch Controls"] = function(enabled) OpenButton.Size = enabled and UDim2.fromOffset(48, 48) or UDim2.fromOffset(44, 44) end
FeatureHandlers["Large Buttons"] = function(enabled) OpenButton.Size = enabled and UDim2.fromOffset(50, 50) or UDim2.fromOffset(44, 44) end
FeatureHandlers["Mobile Notifications"] = function(enabled) if enabled then notify("Mobile alerts enabled") end end
FeatureHandlers["Touch Indicator"] = function(enabled) Crosshair.Visible = enabled or FeatureStates["Local Crosshair"] end
FeatureHandlers["Compact Sidebar"] = function(enabled) Sidebar.Size = enabled and UDim2.new(0, 84, 1, -54) or UDim2.new(0, 102, 1, -54) end
FeatureHandlers["Mobile Scaling"] = function(enabled)
    manualScaleOverride = enabled and 0.9 or nil
    applyScale()
end
FeatureHandlers["Portrait Layout"] = function(enabled)
    Main.Position = enabled and UDim2.new(0.5, 0, 0.40, 0) or UDim2.fromScale(0.5, 0.5)
end
FeatureHandlers["Landscape Layout"] = function(enabled)
    Main.Position = enabled and UDim2.new(0.5, 0, 0.5, 0) or UDim2.fromScale(0.5, 0.5)
end
FeatureHandlers["Mobile Preset"] = function(enabled)
    Main.Size = enabled and UDim2.fromOffset(330, 200) or UDim2.fromOffset(WIDTH, HEIGHT)
    OpenButton.Size = enabled and UDim2.fromOffset(48, 48) or UDim2.fromOffset(44, 44)
end

-- AI Assistant
FeatureHandlers["Assistant Panel"] = function(enabled) notify(enabled and "Assistant ready: toggle any feature row" or "Assistant hidden") end
FeatureHandlers["Help Assistant"] = function(enabled) notify(enabled and "Tip: Silent Aim defaults to Head" or "Help closed") end
FeatureHandlers["Code Tips"] = function(enabled) notify(enabled and "Toggle Hit Part: Head / Torso to switch" or "Tips closed") end
FeatureHandlers["Lua Help"] = function(enabled) notify(enabled and "Use task.delay for transient parts" or "Lua help closed") end
FeatureHandlers["Debugging Guide"] = function(enabled) notify(enabled and "Check Status bar for active state" or "Debug guide closed") end
FeatureHandlers["Feature Guide"] = function(enabled) notify(enabled and "All 16 categories wired in V6 v6" or "Feature guide closed") end
FeatureHandlers["Project Notes"] = function(enabled) notify(enabled and "POTTASIUM.GG V6 mobile build" or "Project notes closed") end
FeatureHandlers["Quick Commands"] = function(enabled) notify(enabled and "Tap P to toggle | Tap FLICK to snap" or "Commands closed") end
FeatureHandlers["Developer Tips"] = function(enabled) notify(enabled and "ESP tags & bars refresh automatically" or "Dev tips closed") end
FeatureHandlers["AI Settings"] = function(enabled) notify(enabled and "AI mode: direct telemetry" or "AI settings closed") end

-- Match Tools
FeatureHandlers["Match Timer"] = function(enabled) setHudFlag("matchTimer", enabled) end
FeatureHandlers["Match Statistics"] = function(enabled) setHudFlag("matchStats", enabled) end
FeatureHandlers["Round Counter"] = function(enabled) setHudFlag("roundCounter", enabled) end
FeatureHandlers["Team Information"] = function(enabled) setHudFlag("teamInfo", enabled) end
FeatureHandlers["Score Display"] = function(enabled) setHudFlag("scoreDisplay", enabled) end
FeatureHandlers["Match Notifications"] = function(enabled) if enabled then notify("Match notifications enabled") end end
FeatureHandlers["Session Statistics"] = function(enabled) setHudFlag("sessionStats", enabled) end
FeatureHandlers["Practice Timer"] = function(enabled) setHudFlag("practiceTimer", enabled) end
FeatureHandlers["Round History"] = function(enabled) setHudFlag("roundHistory", enabled) end
FeatureHandlers["Match Dashboard"] = function(enabled)
    setHudFlag("matchTimer", enabled)
    setHudFlag("scoreDisplay", enabled)
    setHudFlag("roundCounter", enabled)
end

-- V6 Suite
FeatureHandlers["V6 Overdrive"] = function(enabled)
    Config.AimbotSmoothing = enabled and 0.52 or 0.34
    Config.SprintSpeed = enabled and 30 or 24
    local hum = Player and Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = enabled and Config.SprintSpeed or Config.DefaultWalkSpeed
    end
    notify("V6 Overdrive: " .. (enabled and "ON" or "OFF"))
end
FeatureHandlers["Smart Target Lock"] = function(enabled)
    Config.AimbotStickyLock = enabled
    Config.AxisSnappyLock = enabled
    notify("Smart Target Lock: " .. (enabled and "ON" or "OFF"))
end
FeatureHandlers["Auto Respawn Watch"] = function(enabled)
    notify("Respawn watcher: " .. (enabled and "ARMED" or "OFF"))
end
FeatureHandlers["FOV Pulse"] = function(enabled)
    FovCircle.Visible = enabled or FeatureStates["Aimbot"] or FeatureStates["FOV Display"] or FeatureStates["Silent Aim"] or FeatureStates["Flick Bot"]
end
FeatureHandlers["ESP Health Glow"] = function(enabled)
    FeatureStates["Health Display"] = enabled
    refreshEspGuis()
end
FeatureHandlers["Speed Boost V6"] = function(enabled)
    local hum = Player and Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = enabled and 28 or Config.DefaultWalkSpeed
    end
end
FeatureHandlers["Low Gravity V6"] = function(enabled)
    if Workspace then
        Workspace.Gravity = enabled and 110 or 196.2
    end
end
FeatureHandlers["V6 Telemetry"] = function(enabled)
    setHudFlag("fps", enabled)
    setHudFlag("ping", enabled)
    setHudFlag("combatStats", enabled)
end
FeatureHandlers["V6 Reset All"] = function(enabled)
    if enabled then
        if Workspace then Workspace.Gravity = 196.2 end
        local hum = Player and Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = Config.DefaultWalkSpeed
            hum.JumpPower = Config.DefaultJumpPower
        end
        Config.AimbotSmoothing = 0.34
        Config.SprintSpeed = 24
        applyAccentTheme(originalAccent)
        notify("V6 settings reset")
    end
end
FeatureHandlers["About V6"] = function(enabled)
    if enabled then notify("POTTASIUM.GG V6 PREMIUM standalone (no loadstring)") end
end

-- Extra Features
FeatureHandlers["Custom Theme"] = function(enabled)
    Main.BackgroundColor3 = enabled and Color3.fromRGB(16, 18, 24) or C.Window
end
FeatureHandlers["Custom Accent"] = function(enabled)
    applyAccentTheme(enabled and Color3.fromRGB(0, 215, 255) or originalAccent)
end
FeatureHandlers["Window Transparency"] = function(enabled)
    Main.BackgroundTransparency = enabled and 0.18 or originalMainTransparency
end
FeatureHandlers["Draggable Interface"] = function(enabled)
    draggableEnabled = enabled
end
FeatureHandlers["Show Watermark"] = function(enabled)
    Credit.Visible = enabled
end
FeatureHandlers["Hide Interface"] = function(enabled)
    Main.Visible = not enabled
end
FeatureHandlers["Interface Animation"] = function(enabled)
    animDuration = enabled and 0.16 or 0
end
FeatureHandlers["Configuration Preview"] = function(enabled)
    setHudFlag("featureCounter", enabled)
end
FeatureHandlers["Feature Counter"] = function(enabled)
    setHudFlag("featureCounter", enabled)
end
FeatureHandlers["About Pottasium"] = function(enabled)
    if enabled then notify("POTTASIUM.GG V6 PREMIUM v6 — mobile build") end
end

if Player then
    if Player.Character then
        bindHumanoidEvents(Player.Character)
    end

    Player.CharacterAdded:Connect(function(character)
        bindHumanoidEvents(character)
        refreshAllEsp()
        if FeatureStates["Hitbox Visualizer"] then refreshHitboxes() end
    end)
end

if Players then
    Players.PlayerAdded:Connect(function(plr)
        plr.CharacterAdded:Connect(function(char)
            refreshAllEsp()
            if FeatureStates["Hitbox Visualizer"] then refreshHitboxes() end
            char.AncestryChanged:Connect(function(_, parent)
                if not parent and espHighlights[char] then
                    espHighlights[char]:Destroy()
                    espHighlights[char] = nil
                end
            end)
        end)
    end)

    Players.PlayerRemoving:Connect(function(plr)
        if espGuis[plr] then
            espGuis[plr]:Destroy()
            espGuis[plr] = nil
        end
        if espBoxes[plr] then
            espBoxes[plr]:Destroy()
            espBoxes[plr] = nil
        end
        if espTracers[plr] then
            espTracers[plr]:Destroy()
            espTracers[plr] = nil
        end
        if plr.Character and espHighlights[plr.Character] then
            espHighlights[plr.Character]:Destroy()
            espHighlights[plr.Character] = nil
        end
    end)
end

if RunService then
    RunService.RenderStepped:Connect(function(dt)
        if FeatureStates["Aimbot"] then
            stepAimbot(dt)
        end

        if FeatureStates["Silent Aim"] then
            local part, screenPos, predictedPos = findClosestTargetInFov()
            activeSilentTargetPart = part
            activeSilentPredictedPos = predictedPos
            if part and screenPos then
                TargetIndicator.Position = UDim2.fromOffset(screenPos.X, screenPos.Y)
                TargetIndicator.Visible = true
            else
                TargetIndicator.Visible = false
                lastSmoothDir = nil
            end
        else
            activeSilentTargetPart = nil
            activeSilentPredictedPos = nil
            if not FeatureStates["Aimbot"] then
                TargetIndicator.Visible = false
            end
            lastSmoothDir = nil
        end

        if FeatureStates["Flick Bot"] and flickTargetPos and flickSnapProgress < 1 then
            local cam = Workspace and Workspace.CurrentCamera
            if cam then
                flickSnapProgress = math.min(1, flickSnapProgress + (dt * 12))
                local lookCf = CFrame.lookAt(cam.CFrame.Position, flickTargetPos)
                cam.CFrame = cam.CFrame:Lerp(lookCf, math.clamp(flickSnapProgress, 0, 1))
            end
        end

        if FeatureStates["Tracers"] then
            updateTracers()
        end

        local now = os.clock()
        if (now - lastEspRefresh) >= 0.35 then
            lastEspRefresh = now
            if FeatureStates["Player Names"] or FeatureStates["Team Indicators"]
                or FeatureStates["Distance Display"] or FeatureStates["Health Display"]
                or FeatureStates["Bounding Boxes"] then
                refreshEspGuis()
            end
        end

        if now - lastHudUpdate < 0.2 then return end
        lastHudUpdate = now

        if dt > 0 then
            fps = math.floor(1 / dt + 0.5)
        end

        local lines = {}
        local character = Player and Player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")

        if hudFlags.fps then table.insert(lines, "FPS: " .. tostring(fps)) end
        if hudFlags.ping and Stats then
            local ok, pingVal = pcall(function()
                local pingStat = Stats.Network and Stats.Network:FindFirstChild("ServerStatsItem")
                    and Stats.Network.ServerStatsItem:FindFirstChild("Data Ping")
                return pingStat and math.floor(pingStat:GetValue() + 0.5) or 0
            end)
            table.insert(lines, "Ping: " .. tostring(ok and pingVal or 0) .. "ms")
        end
        if hudFlags.timer or hudFlags.moveTimer or hudFlags.matchTimer or hudFlags.practiceTimer then
            local elapsed = math.floor(now - startedAt)
            table.insert(lines, string.format("Timer: %02d:%02d", math.floor(elapsed / 60), elapsed % 60))
        end
        if hudFlags.clock or hudFlags.timeInfo then table.insert(lines, "Time: " .. os.date("%H:%M:%S")) end
        if hudFlags.coords and root then
            local p = root.Position
            table.insert(lines, string.format("XYZ: %.1f, %.1f, %.1f", p.X, p.Y, p.Z))
        end
        if hudFlags.speed and humanoid then table.insert(lines, string.format("Walk speed: %.1f", humanoid.WalkSpeed)) end
        if hudFlags.jump and humanoid then
            local jumpMetric = humanoid.UseJumpPower and humanoid.JumpPower or (humanoid.JumpHeight or humanoid.JumpPower)
            table.insert(lines, string.format("Jump: %.1f (%d)", jumpMetric, jumpCount))
        end
        if hudFlags.velocity and root then
            table.insert(lines, string.format("Velocity: %.1f", root.AssemblyLinearVelocity.Magnitude))
        end
        if hudFlags.moveAnalytics then
            local vel = root and root.AssemblyLinearVelocity.Magnitude or 0
            table.insert(lines, string.format("Move: %.1f u/s | Jumps: %d", vel, jumpCount))
        end
        if hudFlags.players and Players then table.insert(lines, "Players: " .. #Players:GetPlayers()) end
        if hudFlags.teamInfo and Player then
            table.insert(lines, "Team: " .. (Player.Team and Player.Team.Name or "None"))
        end
        if (hudFlags.world or hudFlags.lightingInfo or hudFlags.brightnessInfo) and Lighting then
            table.insert(lines, string.format("Brightness: %.1f | Clock: %.1f", Lighting.Brightness, Lighting.ClockTime))
        end
        if hudFlags.atmosphereInfo and Lighting then
            local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
            table.insert(lines, "Atmosphere: " .. (atmo and string.format("Density %.2f", atmo.Density) or "None"))
        end
        if (hudFlags.weatherInfo or hudFlags.worldStats) and Workspace then
            table.insert(lines, "Gravity: " .. tostring(Workspace.Gravity))
        end
        if hudFlags.combatStats or hudFlags.weaponStats or hudFlags.fireRate or hudFlags.matchStats or hudFlags.scoreDisplay or hudFlags.roundCounter or hudFlags.sessionStats or hudFlags.roundHistory then
            local rx = lastReactionMs and (tostring(lastReactionMs) .. "ms") or "N/A"
            table.insert(lines, string.format("Aim: %s | Shots: %d | Hits: %d | Flicks: %d | Rx: %s", Config.AimMode, shotsFired, hitsLanded, flickCount, rx))
        end
        if (hudFlags.volumeInfo or hudFlags.musicInfo) and SoundService then
            local muted = SoundService:GetAttribute("PottasiumMuted") and "Muted" or "Active"
            table.insert(lines, "Audio: " .. muted)
        end
        if hudFlags.featureCounter then
            local activeCount = 0
            for _, v in pairs(FeatureStates) do
                if v then activeCount = activeCount + 1 end
            end
            table.insert(lines, "Active features: " .. tostring(activeCount))
        end

        Hud.Text = table.concat(lines, "\n")
    end)
end

makeDraggable(Header, Main)
makeDraggable(OpenButton, OpenButton, toggleOpen)
makeDraggable(FlickButton, FlickButton, function()
    triggerFlick(true)
end)
makeDraggable(AimLockButton, AimLockButton, function()
    if not FeatureStates["Aimbot"] then
        FeatureStates["Aimbot"] = true
        FeatureHandlers["Aimbot"](true)
        showCategory("Combat Training")
        return
    end
    aimbotLockToggleActive = not aimbotLockToggleActive
    if not aimbotLockToggleActive then
        aimbotLockedTargetPart = nil
    end
    AimLockButton.Text = aimbotLockToggleActive and "LOCKED" or "LOCK"
    notify(aimbotLockToggleActive and "Axis Aimbot: LOCKED" or "Axis Aimbot: STANDBY")
end)

Close.MouseButton1Click:Connect(function()
    setOpen(false)
end)

if UserInputService then
    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.KeyCode == Enum.KeyCode.RightShift then
            toggleOpen()
        elseif input.KeyCode == Enum.KeyCode.Q and FeatureStates["Flick Bot"] then
            triggerFlick(true)
        elseif input.KeyCode == Enum.KeyCode.E and FeatureStates["Aimbot"] then
            aimbotLockToggleActive = not aimbotLockToggleActive
            if not aimbotLockToggleActive then
                aimbotLockedTargetPart = nil
            end
            AimLockButton.Text = aimbotLockToggleActive and "LOCKED" or "LOCK"
            notify(aimbotLockToggleActive and "Axis Aimbot: LOCKED" or "Axis Aimbot: STANDBY")
        end
    end)
end

showCategory("Combat Training")
setOpen(true)
attachScreenGui()


if envTable then
    envTable._PottasiumGuiCleanup = function()
        pcall(function()
            if ScreenGui and ScreenGui.Parent then
                ScreenGui:Destroy()
            end
        end)
        pcall(clearHitboxes)
        pcall(clearHighlights)
        pcall(clearEspBoxes)
        pcall(clearEspGuis)
    end
end

print("[POTTASIUM.GG] V6 Mobile Standalone loaded.")

end, function(e)
    return debug and debug.traceback and debug.traceback(tostring(e), 2) or tostring(e)
end)

if not _ok then
    warn("[POTTASIUM] Startup error:", _err)
    pcall(function()
        local g = Instance.new("ScreenGui")
        g.Name = "PottasiumErr_V6"
        g.ResetOnSpawn = false
        local t = Instance.new("TextLabel")
        t.Size = UDim2.new(0.9, 0, 0, 90)
        t.Position = UDim2.new(0.05, 0, 0.08, 0)
        t.BackgroundColor3 = Color3.fromRGB(25, 15, 18)
        t.TextColor3 = Color3.fromRGB(255, 110, 110)
        t.TextWrapped = true
        t.TextSize = 11
        t.Font = Enum.Font.Code
        t.Text = "UI Load Error: " .. tostring(_err)
        t.Parent = g
        local target = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui") or game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
        g.Parent = target
    end)
end
