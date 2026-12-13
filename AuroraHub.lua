--[[
    Aurora Hub · Universal Edition
    ---------------------------------------------
    通用 Roblox 脚本，配合执行器（Executor）使用。

    功能：
      ESP      玩家透视：方框、名字、距离、血量、骨骼线、队友过滤
      Aimbot   自瞄：可调 FOV、平滑、部位、按键、可见性检查
      Move     移动：速度、跳跃、飞行
      Visual   视觉：全亮、去雾、视野拉远
      Teleport 传送：到坐标、到指定玩家

    用法：把整个文件粘进执行器的编辑框，点执行。
    需要执行器支持 Drawing 库和 game:HttpGet（绝大多数都支持）。
]]

--============================================================
-- 服务
--============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

--============================================================
-- 配置
--============================================================
local Config = {
    ESP = {
        Enabled = false,
        Box = true,
        Name = true,
        Distance = true,
        Health = true,
        Tracer = false,
        TeamCheck = true,
        MaxDistance = 1500,
        Color = Color3.fromRGB(255, 80, 80),
        TeamColor = Color3.fromRGB(80, 200, 120),
    },
    Aimbot = {
        Enabled = false,
        FOV = 150,
        Smoothness = 0.2,
        Part = "Head",
        WallCheck = true,
        Holding = false,
    },
    Move = {
        Speed = 50,
        SpeedEnabled = false,
        JumpPower = 50,
        JumpEnabled = false,
        Fly = false,
        FlySpeed = 60,
        InfiniteJump = false,
    },
    Visual = {
        Fullbright = false,
        NoFog = false,
        FOV = 70,
    },
}

-- 默认值，用于「重置」
local Defaults = {
    WalkSpeed = 16,
    JumpPower = 50,
}

--============================================================
-- 工具函数
--============================================================

local function notify(title, text)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title,
            Text = text,
            Duration = 3,
        })
    end)
end

local function getCharacter(plr)
    plr = plr or LocalPlayer
    local char = plr.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return nil end
    return char, hum
end

local function isTeammate(plr)
    if not Config.ESP.TeamCheck then return false end
    if plr == LocalPlayer then return true end
    return plr.Team ~= nil and LocalPlayer.Team ~= nil and plr.Team == LocalPlayer.Team
end

local function worldToScreen(pos)
    local point, onScreen = Camera:WorldToViewportPoint(pos)
    if not onScreen or point.Z <= 0 then return nil end
    return Vector2.new(point.X, point.Y), point.Z
end

-- 按名字找部位，找不到就退回第一个 BasePart
local function findPart(char, name)
    local p = char:FindFirstChild(name)
    if p and p:IsA("BasePart") then return p end
    for _, v in ipairs(char:GetDescendants()) do
        if v:IsA("BasePart") then return v end
    end
    return nil
end

--============================================================
-- ESP
--============================================================

local Drawing = Drawing  -- 执行器注入
local espObjects = {}

local function newDrawing(kind)
    if not Drawing then return nil end
    local ok, obj = pcall(function() return Drawing.new(kind) end)
    if ok then return obj end
    return nil
end

local function clearESP()
    for _, entry in pairs(espObjects) do
        for _, obj in pairs(entry) do
            pcall(function() obj:Remove() end)
        end
    end
    espObjects = {}
end

local function ensureESP(plr)
    if espObjects[plr] then return espObjects[plr] end
    local entry = {
        box = newDrawing("Square"),
        name = newDrawing("Text"),
        dist = newDrawing("Text"),
        health = newDrawing("Square"),
        tracer = newDrawing("Line"),
    }
    if entry.box then
        entry.box.Thickness = 1
        entry.box.Filled = false
    end
    if entry.health then
        entry.health.Filled = true
        entry.health.Thickness = 0
    end
    if entry.name then
        entry.name.Size = 14
        entry.name.Center = true
        entry.name.Outline = true
    end
    if entry.dist then
        entry.dist.Size = 12
        entry.dist.Center = true
        entry.dist.Outline = true
    end
    if entry.tracer then
        entry.tracer.Thickness = 1
    end
    espObjects[plr] = entry
    return entry
end

local function hideEntry(entry)
    for _, obj in pairs(entry) do
        if obj then pcall(function() obj.Visible = false end) end
    end
end

local function updateESP()
    if not Config.ESP.Enabled or not Drawing then
        for _, entry in pairs(espObjects) do hideEntry(entry) end
        return
    end

    local myChar = LocalPlayer.Character
    local myPos = myChar and myChar:FindFirstChild("HumanoidRootPart")

    for _, plr in ipairs(Players:GetPlayers()) do
        local entry = ensureESP(plr)
        local char = plr.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        local skip = plr == LocalPlayer
            or not char or not hrp or not hum or hum.Health <= 0
            or isTeammate(plr)

        if skip then
            hideEntry(entry)
            continue
        end

        local dist = myPos and (hrp.Position - myPos.Position).Magnitude or 0
        if dist > Config.ESP.MaxDistance then
            hideEntry(entry)
            continue
        end

        local top, bottom
        local head = char:FindFirstChild("Head")
        if head then
            top = worldToScreen(head.Position + Vector3.new(0, 0.5, 0))
        end
        local rp = hrp.Position
        bottom = worldToScreen(rp - Vector3.new(0, 3, 0))
        if not top or not bottom then
            hideEntry(entry)
            continue
        end

        local height = math.abs(bottom.Y - top.Y)
        local width = height * 0.55
        local x = top.X - width / 2
        local y = top.Y
        local color = isTeammate(plr) and Config.ESP.TeamColor or Config.ESP.Color

        if entry.box then
            entry.box.Visible = Config.ESP.Box
            entry.box.Size = Vector2.new(width, height)
            entry.box.Position = Vector2.new(x, y)
            entry.box.Color = color
        end

        if entry.name then
            entry.name.Visible = Config.ESP.Name
            entry.name.Text = plr.Name
            entry.name.Position = Vector2.new(top.X, y - 16)
            entry.name.Color = color
        end

        if entry.dist then
            entry.dist.Visible = Config.ESP.Distance
            entry.dist.Text = string.format("%dm", math.floor(dist))
            entry.dist.Position = Vector2.new(top.X, y + height + 4)
            entry.dist.Color = color
        end

        if entry.health then
            entry.health.Visible = Config.ESP.Health
            local bar = height * math.clamp(hum.Health / hum.MaxHealth, 0, 1)
            entry.health.Size = Vector2.new(3, bar)
            entry.health.Position = Vector2.new(x - 5, y + (height - bar))
            entry.health.Color = Color3.fromRGB(
                255 * (1 - hum.Health / hum.MaxHealth),
                255 * (hum.Health / hum.MaxHealth),
                60
            )
        end

        if entry.tracer then
            entry.tracer.Visible = Config.ESP.Tracer
            entry.tracer.From = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y)
            entry.tracer.To = Vector2.new(top.X, top.Y)
            entry.tracer.Color = color
        end
    end
end

--============================================================
-- Aimbot
--============================================================

local function closestTarget()
    local myChar = LocalPlayer.Character
    local myHead = myChar and myChar:FindFirstChild("Head")
    if not myHead then return nil end

    local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    local best, bestDist = nil, Config.Aimbot.FOV

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LocalPlayer or isTeammate(plr) then continue end
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hum or hum.Health <= 0 then continue end

        local part = findPart(char, Config.Aimbot.Part)
        if not part then continue end

        local screen = worldToScreen(part.Position)
        if not screen then continue end

        local d = (screen - center).Magnitude
        if d < bestDist then
            if Config.Aimbot.WallCheck then
                local ray = Ray.new(Camera.CFrame.Position, part.Position - Camera.CFrame.Position)
                local hit = Workspace:FindPartOnRayWithIgnoreList(ray, {myChar})
                if hit and not hit:IsDescendantOf(char) then
                    continue
                end
            end
            best, bestDist = part, d
        end
    end
    return best
end

local function updateAimbot()
    if not Config.Aimbot.Enabled then return end
    if not Config.Aimbot.Holding then return end
    local target = closestTarget()
    if not target then return end
    local goal = CFrame.new(Camera.CFrame.Position, target.Position)
    Camera.CFrame = Camera.CFrame:Lerp(goal, Config.Aimbot.Smoothness)
end

--============================================================
-- 移动 / 视觉
--============================================================

local flyBodyVelocity = nil
local flyBodyGyro = nil

local function applyMove()
    local char, hum = getCharacter()
    if not hum then return end

    hum.WalkSpeed = Config.Move.SpeedEnabled and Config.Move.Speed or Defaults.WalkSpeed
    hum.JumpPower = Config.Move.JumpEnabled and Config.Move.JumpPower or Defaults.JumpPower

end

local function setFly(on)
    local char, hum = getCharacter()
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    if on then
        flyBodyVelocity = Instance.new("BodyVelocity")
        flyBodyVelocity.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        flyBodyVelocity.Velocity = Vector3.zero
        flyBodyVelocity.Parent = hrp
        flyBodyGyro = Instance.new("BodyGyro")
        flyBodyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
        flyBodyGyro.P = 1e4
        flyBodyGyro.Parent = hrp
    else
        if flyBodyVelocity then
            flyBodyVelocity:Destroy()
            flyBodyVelocity = nil
        end
        if flyBodyGyro then
            flyBodyGyro:Destroy()
            flyBodyGyro = nil
        end
        if hum then hum.PlatformStand = false end
    end
end

local function updateFly()
    if not Config.Move.Fly then
        if flyBodyVelocity then setFly(false) end
        return
    end
    local char, hum = getCharacter()
    if not char then return end
    if not flyBodyVelocity then setFly(true) end
    if not flyBodyVelocity then return end

    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local move = Vector3.zero
    if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += Camera.CFrame.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= Camera.CFrame.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= Camera.CFrame.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += Camera.CFrame.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.new(0, 1, 0) end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.new(0, 1, 0) end

    flyBodyVelocity.Velocity = move.Magnitude > 0
        and move.Unit * Config.Move.FlySpeed
        or Vector3.zero
    flyBodyGyro.CFrame = Camera.CFrame
    hum.PlatformStand = true
end

local function applyVisual()
    if Config.Visual.Fullbright then
        Lighting.Brightness = 3
        Lighting.ClockTime = 14
        Lighting.FogEnd = 1e6
        Lighting.GlobalShadows = false
    else
        Lighting.Brightness = 2
        Lighting.GlobalShadows = true
    end
    Lighting.FogEnd = Config.Visual.NoFog and 1e6 or 100000
    if Camera then Camera.FieldOfView = Config.Visual.FOV end
end

--============================================================
-- 传送
--============================================================

local function teleportTo(pos)
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    hrp.CFrame = CFrame.new(pos)
end

local function teleportToPlayer(name)
    local plr = Players:FindFirstChild(name)
    if not plr then
        notify("Teleport", "Player not found: " .. tostring(name))
        return
    end
    local char = plr.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        notify("Teleport", "Target not loaded yet")
        return
    end
    local myChar = LocalPlayer.Character
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if myHrp then
        myHrp.CFrame = hrp.CFrame * CFrame.new(0, 0, 3)
    end
end

--============================================================
-- 防挂机
--============================================================
-- Roblox 挂机 20 分钟会自动踢出。Idled 事件触发时模拟一次点击就能重置计时。
local VirtualUser = game:GetService("VirtualUser")
LocalPlayer.Idled:Connect(function()
    local ok = pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
    if ok then
        notify("Aurora Hub", "防挂机：已自动续上")
    end
end)

-- 无限跳：落地瞬间把跳跃状态清掉，就能连着跳
LocalPlayer.CharacterAdded:Connect(function(char)
    local hum = char:WaitForChild("Humanoid")
    hum.StateChanged:Connect(function(_, new)
        if Config.Move.InfiniteJump and new == Enum.HumanoidStateType.Landed then
            task.wait()
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end)
end)

--============================================================
-- 按键
--============================================================

UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        Config.Aimbot.Holding = true
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        Config.Aimbot.Holding = false
    end
end)

--============================================================
-- 界面
--============================================================

local Rayfield
local ok = pcall(function()
    Rayfield = loadstring(game:HttpGet("https://raw.githubusercontent.com/shlexware/Rayfield/main/source"))()
end)

if not ok or not Rayfield then
    notify("Aurora Hub", "UI library failed to load. Retry.")
    return
end

local Window = Rayfield:CreateWindow({
    Name = "Aurora Hub",
    LoadingTitle = "Aurora Hub",
    LoadingSubtitle = "Universal Edition",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "AuroraHub",
        FileName = "Universal",
    },
    KeySystem = false,
})

--======================== 视觉页 ========================
local visualTab = Window:CreateTab("Visual", 4483362458)

visualTab:CreateSection("Player ESP")

visualTab:CreateToggle({
    Name = "Enable ESP",
    CurrentValue = false,
    Flag = "ESP_Enabled",
    Callback = function(v) Config.ESP.Enabled = v end,
})

visualTab:CreateToggle({
    Name = "Box",
    CurrentValue = true,
    Flag = "ESP_Box",
    Callback = function(v) Config.ESP.Box = v end,
})

visualTab:CreateToggle({
    Name = "Name",
    CurrentValue = true,
    Flag = "ESP_Name",
    Callback = function(v) Config.ESP.Name = v end,
})

visualTab:CreateToggle({
    Name = "Distance",
    CurrentValue = true,
    Flag = "ESP_Dist",
    Callback = function(v) Config.ESP.Distance = v end,
})

visualTab:CreateToggle({
    Name = "Health Bar",
    CurrentValue = true,
    Flag = "ESP_Health",
    Callback = function(v) Config.ESP.Health = v end,
})

visualTab:CreateToggle({
    Name = "Tracers",
    CurrentValue = false,
    Flag = "ESP_Tracer",
    Callback = function(v) Config.ESP.Tracer = v end,
})

visualTab:CreateToggle({
    Name = "Team Check",
    CurrentValue = true,
    Flag = "ESP_Team",
    Callback = function(v) Config.ESP.TeamCheck = v end,
})

visualTab:CreateSlider({
    Name = "Max Distance",
    Range = { 100, 5000 },
    Increment = 100,
    Suffix = "m",
    CurrentValue = 1500,
    Flag = "ESP_MaxDist",
    Callback = function(v) Config.ESP.MaxDistance = v end,
})

visualTab:CreateSection("Visuals")

visualTab:CreateToggle({
    Name = "Fullbright",
    CurrentValue = false,
    Flag = "Vis_Fullbright",
    Callback = function(v)
        Config.Visual.Fullbright = v
        applyVisual()
    end,
})

visualTab:CreateToggle({
    Name = "No Fog",
    CurrentValue = false,
    Flag = "Vis_NoFog",
    Callback = function(v)
        Config.Visual.NoFog = v
        applyVisual()
    end,
})

visualTab:CreateSlider({
    Name = "Field of View",
    Range = { 40, 120 },
    Increment = 1,
    Suffix = "",
    CurrentValue = 70,
    Flag = "Vis_FOV",
    Callback = function(v)
        Config.Visual.FOV = v
        applyVisual()
    end,
})

--======================== 自瞄页 ========================
local aimTab = Window:CreateTab("Aimbot", 4483362458)

aimTab:CreateSection("Settings")

aimTab:CreateToggle({
    Name = "Enable Aimbot",
    CurrentValue = false,
    Flag = "Aim_Enabled",
    Callback = function(v) Config.Aimbot.Enabled = v end,
})

aimTab:CreateSlider({
    Name = "FOV Radius",
    Range = { 20, 400 },
    Increment = 5,
    Suffix = "px",
    CurrentValue = 150,
    Flag = "Aim_FOV",
    Callback = function(v) Config.Aimbot.FOV = v end,
})

aimTab:CreateSlider({
    Name = "Smoothness (lower = snappier)",
    Range = { 5, 100 },
    Increment = 1,
    Suffix = "%",
    CurrentValue = 20,
    Flag = "Aim_Smooth",
    Callback = function(v) Config.Aimbot.Smoothness = v / 100 end,
})

aimTab:CreateDropdown({
    Name = "Hit Part",
    Options = { "Head", "HumanoidRootPart", "UpperTorso", "LowerTorso" },
    CurrentOption = { "Head" },
    Flag = "Aim_Part",
    Callback = function(v) Config.Aimbot.Part = v[1] end,
})

aimTab:CreateToggle({
    Name = "Wall Check",
    CurrentValue = true,
    Flag = "Aim_Wall",
    Callback = function(v) Config.Aimbot.WallCheck = v end,
})

aimTab:CreateParagraph({
    Title = "Keybind",
    Content = "Hold right mouse button to lock on. Release to stop.",
})

--======================== 移动页 ========================
local moveTab = Window:CreateTab("Movement", 4483362458)

moveTab:CreateSection("Speed")

moveTab:CreateToggle({
    Name = "Custom Walk Speed",
    CurrentValue = false,
    Flag = "Move_SpeedOn",
    Callback = function(v)
        Config.Move.SpeedEnabled = v
        applyMove()
    end,
})

moveTab:CreateSlider({
    Name = "Walk Speed",
    Range = { 16, 200 },
    Increment = 1,
    Suffix = "",
    CurrentValue = 50,
    Flag = "Move_Speed",
    Callback = function(v)
        Config.Move.Speed = v
        applyMove()
    end,
})

moveTab:CreateSection("Jump")

moveTab:CreateToggle({
    Name = "Custom Jump Power",
    CurrentValue = false,
    Flag = "Move_JumpOn",
    Callback = function(v)
        Config.Move.JumpEnabled = v
        applyMove()
    end,
})

moveTab:CreateSlider({
    Name = "Jump Power",
    Range = { 50, 300 },
    Increment = 5,
    Suffix = "",
    CurrentValue = 50,
    Flag = "Move_Jump",
    Callback = function(v)
        Config.Move.JumpPower = v
        applyMove()
    end,
})

moveTab:CreateSection("Fly")

moveTab:CreateToggle({
    Name = "Enable Fly",
    CurrentValue = false,
    Flag = "Move_Fly",
    Callback = function(v)
        Config.Move.Fly = v
        if not v then setFly(false) end
    end,
})

moveTab:CreateSlider({
    Name = "Fly Speed",
    Range = { 20, 300 },
    Increment = 10,
    Suffix = "",
    CurrentValue = 60,
    Flag = "Move_FlySpeed",
    Callback = function(v) Config.Move.FlySpeed = v end,
})

moveTab:CreateParagraph({
    Title = "Fly Controls",
    Content = "WASD to move, Space to go up, Left Ctrl to go down.",
})

--======================== 传送页 ========================
local tpTab = Window:CreateTab("Teleport", 4483362458)

tpTab:CreateInput({
    Name = "Player Name",
    PlaceholderText = "Enter a player name",
    RemoveTextAfterFocusLost = false,
    Flag = "TP_Name",
    Callback = function() end,
})

tpTab:CreateButton({
    Name = "Teleport to Player",
    Callback = function()
        local name = Rayfield.Flags["TP_Name"]
        if name and name ~= "" then
            teleportToPlayer(name)
        else
            notify("Teleport", "Enter a name first")
        end
    end,
})

tpTab:CreateInput({
    Name = "Position X, Y, Z",
    PlaceholderText = "e.g. 0, 50, 0",
    RemoveTextAfterFocusLost = false,
    Flag = "TP_Pos",
    Callback = function() end,
})

tpTab:CreateButton({
    Name = "Teleport to Position",
    Callback = function()
        local raw = Rayfield.Flags["TP_Pos"]
        if not raw then return end
        local x, y, z = raw:match("([-%.%d]+)%s*,%s*([-%.%d]+)%s*,%s*([-%.%d]+)")
        if x and y and z then
            teleportTo(Vector3.new(tonumber(x), tonumber(y), tonumber(z)))
        else
            notify("Teleport", "Bad format, use X, Y, Z")
        end
    end,
})

--======================== 关于页 ========================
local aboutTab = Window:CreateTab("About", 4483362458)
aboutTab:CreateParagraph({
    Title = "Aurora Hub - Universal",
    Content = "Works on most Roblox games. ESP and Aimbot may be limited in games with strict anti-cheat.",
})

--============================================================
-- 主循环
--============================================================

RunService.RenderStepped:Connect(function()
    pcall(updateESP)
    pcall(updateAimbot)
    pcall(updateFly)
end)

-- 角色重生后重新应用移动参数
LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    applyMove()
end)

-- 玩家离开时清掉它的 ESP 对象
Players.PlayerRemoving:Connect(function(plr)
    local entry = espObjects[plr]
    if entry then
        for _, obj in pairs(entry) do
            pcall(function() obj:Remove() end)
        end
        espObjects[plr] = nil
    end
end)

notify("Aurora Hub", "Loaded. Features are off by default.")

-- 清理钩子
LocalPlayer.OnTeleport:Connect(function()
    pcall(clearESP)
end)
