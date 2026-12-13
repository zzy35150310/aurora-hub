--[[
    Aurora Hub · Lite Edition (FREE)
    ---------------------------------------------
    免费版，只保留最基础的功能。
    完整版（自瞄、飞行、传送、防挂机等）在这里：
    https://aurorahub.sell.app

    用法：粘进执行器执行。
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local Config = {
    ESP = false,
    Box = true,
    Name = true,
    Distance = true,
    TeamCheck = true,
    MaxDistance = 1000,
    Speed = false,
    SpeedValue = 40,
}

--==================== 界面 ====================
local Rayfield
local ok = pcall(function()
    Rayfield = loadstring(game:HttpGet("https://raw.githubusercontent.com/shlexware/Rayfield/main/source"))()
end)
if not ok or not Rayfield then
    print("[Aurora Lite] 界面库加载失败")
    return
end

local Window = Rayfield:CreateWindow({
    Name = "Aurora Hub · Lite",
    LoadingTitle = "Aurora Hub",
    LoadingSubtitle = "Lite Edition (FREE)",
    ConfigurationSaving = { Enabled = true, FolderName = "AuroraHub", FileName = "Lite" },
    KeySystem = false,
})

local tab = Window:CreateTab("Visual", 4483362458)

tab:CreateSection("Player ESP")

tab:CreateToggle({
    Name = "Enable ESP",
    CurrentValue = false,
    Flag = "esp",
    Callback = function(v) Config.ESP = v end,
})

tab:CreateToggle({
    Name = "Box",
    CurrentValue = true,
    Flag = "box",
    Callback = function(v) Config.Box = v end,
})

tab:CreateToggle({
    Name = "Name",
    CurrentValue = true,
    Flag = "name",
    Callback = function(v) Config.Name = v end,
})

tab:CreateToggle({
    Name = "Distance",
    CurrentValue = true,
    Flag = "dist",
    Callback = function(v) Config.Distance = v end,
})

tab:CreateToggle({
    Name = "Team Check",
    CurrentValue = true,
    Flag = "team",
    Callback = function(v) Config.TeamCheck = v end,
})

tab:CreateSlider({
    Name = "Max Distance",
    Range = { 100, 3000 },
    Increment = 100,
    Suffix = "m",
    CurrentValue = 1000,
    Flag = "maxd",
    Callback = function(v) Config.MaxDistance = v end,
})

tab:CreateSection("Movement")

tab:CreateToggle({
    Name = "Walk Speed",
    CurrentValue = false,
    Flag = "spd",
    Callback = function(v)
        Config.Speed = v
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = v and Config.SpeedValue or 16 end
    end,
})

tab:CreateSlider({
    Name = "Speed Value",
    Range = { 16, 100 },
    Increment = 1,
    CurrentValue = 40,
    Flag = "spdv",
    Callback = function(v)
        Config.SpeedValue = v
        if Config.Speed then
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = v end
        end
    end,
})

tab:CreateParagraph({
    Title = "Aurora Hub Pro",
    Content = "Aimbot, Fly, Teleport, Infinite Jump, Anti-AFK and more in the full version: aurorahub.sell.app",
})

--==================== ESP 实现 ====================
local Drawing = Drawing
local objects = {}

local function newDrawing(kind)
    if not Drawing then return nil end
    local ok2, obj = pcall(function() return Drawing.new(kind) end)
    return ok2 and obj or nil
end

local function entryFor(plr)
    if objects[plr] then return objects[plr] end
    local e = {
        box = newDrawing("Square"),
        name = newDrawing("Text"),
        dist = newDrawing("Text"),
    }
    if e.box then e.box.Thickness = 1; e.box.Filled = false end
    if e.name then e.name.Size = 14; e.name.Center = true; e.name.Outline = true end
    if e.dist then e.dist.Size = 12; e.dist.Center = true; e.dist.Outline = true end
    objects[plr] = e
    return e
end

local function hide(e)
    for _, o in pairs(e) do if o then pcall(function() o.Visible = false end) end end
end

local function w2s(pos)
    local p, on = Camera:WorldToViewportPoint(pos)
    if not on or p.Z <= 0 then return nil end
    return Vector2.new(p.X, p.Y)
end

local function isTeam(plr)
    if not Config.TeamCheck then return false end
    if plr == LocalPlayer then return true end
    return plr.Team ~= nil and LocalPlayer.Team ~= nil and plr.Team == LocalPlayer.Team
end

RunService.RenderStepped:Connect(function()
    if not Config.ESP or not Drawing then
        for _, e in pairs(objects) do hide(e) end
        return
    end
    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

    for _, plr in ipairs(Players:GetPlayers()) do
        local e = entryFor(plr)
        local char = plr.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        if plr == LocalPlayer or not char or not hrp or not hum or hum.Health <= 0 or isTeam(plr) then
            hide(e)
        else
            local d = myRoot and (hrp.Position - myRoot.Position).Magnitude or 0
            local head = char:FindFirstChild("Head")
            local top = head and w2s(head.Position + Vector3.new(0, 0.5, 0))
            local bot = w2s(hrp.Position - Vector3.new(0, 3, 0))

            if d > Config.MaxDistance or not top or not bot then
                hide(e)
            else
                local h = math.abs(bot.Y - top.Y)
                local w = h * 0.55
                local x = top.X - w / 2

                if e.box then
                    e.box.Visible = Config.Box
                    e.box.Size = Vector2.new(w, h)
                    e.box.Position = Vector2.new(x, top.Y)
                    e.box.Color = Color3.fromRGB(255, 80, 80)
                end
                if e.name then
                    e.name.Visible = Config.Name
                    e.name.Text = plr.Name
                    e.name.Position = Vector2.new(top.X, top.Y - 16)
                    e.name.Color = Color3.fromRGB(255, 80, 80)
                end
                if e.dist then
                    e.dist.Visible = Config.Distance
                    e.dist.Text = string.format("%dm", math.floor(d))
                    e.dist.Position = Vector2.new(top.X, top.Y + h + 4)
                    e.dist.Color = Color3.fromRGB(255, 80, 80)
                end
            end
        end
    end
end)

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum and Config.Speed then hum.WalkSpeed = Config.SpeedValue end
end)

print("[Aurora Lite] 已加载 · 完整版: aurorahub.sell.app")
