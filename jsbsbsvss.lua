--[[
    MOBILE FLY SCRIPT v4 - CARRY BEBAS (AlignPosition)
    - Objek di-attach pakai AlignPosition + AlignOrientation
    - Offset bisa diubah real-time: naik/turun/samping/depan/belakang
    - Objek tetap rigid (nggak sliding, nggak jatuh)
    - Tombol CARRY OFFSET: ▲▼◀▶ + FWD/BACK buat geser objek relatif ke root
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local Config = {
    FlyEnabled = false,
    FlySpeed = 100,
    NoclipEnabled = false,
    SafeZone = Vector3.new(0, 50, 0),
    AttachRadius = 8,
    AttachedPart = nil,
    AlignPos = nil,
    AlignOri = nil,
    Attach0 = nil, -- attachment di root (target)
    Attach1 = nil, -- attachment di part (mover)
    Offset = Vector3.new(0, -5, 0), -- offset relatif ke root, BISA DIUBAH
    OffsetStep = 2, -- stud per tap tombol offset
    OriginalProps = nil,
}

local SPEED_MIN, SPEED_MAX = 50, 2000
local btnPressed = { W=false, A=false, S=false, D=false, Up=false, Down=false }
local flyConnection, noclipConnection, bodyVelocity, bodyGyro

local function GetRoot()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function GetHumanoid()
    local c = LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function FormatNum(n)
    local s = tostring(math.floor(n)); local k
    repeat s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
    return s
end

-- ═══════════════════════════════════════════════════════════════════════
-- NOCLIP
-- ═══════════════════════════════════════════════════════════════════════
local function StartNoclip()
    if noclipConnection then return end
    Config.NoclipEnabled = true
    noclipConnection = RunService.Stepped:Connect(function()
        if not Config.NoclipEnabled then return end
        local char = LocalPlayer.Character
        if not char then return end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
        end
    end)
end
local function StopNoclip()
    Config.NoclipEnabled = false
    if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
    local char = LocalPlayer.Character
    if char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then p.CanCollide = true end
        end
    end
end

-- ═══════════════════════════════════════════════════════════════════════
-- UPDATE OFFSET TARGET  (dipanggil tiap frame, murah)
-- ═══════════════════════════════════════════════════════════════════════
local function UpdateOffsetTarget()
    if not Config.Attach0 or not Config.AttachedPart then return end
    -- attachment di root diposisikan sesuai Config.Offset (relatif ke root)
    -- AlignPosition akan tarik part ke titik ini
    Config.Attach0.Position = Config.Offset
end

-- ═══════════════════════════════════════════════════════════════════════
-- ATTACH / DETACH  — AlignPosition + AlignOrientation
-- ═══════════════════════════════════════════════════════════════════════
local function FindNearestAttachable()
    local root = GetRoot()
    if not root then return nil end
    local myPos = root.Position
    local bestPart, bestDist = nil, Config.AttachRadius

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                local d = (hrp.Position - myPos).Magnitude
                if d < bestDist then bestPart, bestDist = hrp, d end
            end
        end
    end
    local myChar = LocalPlayer.Character
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj ~= root
            and (not myChar or not obj:IsDescendantOf(myChar))
            and not obj.Anchored
            and obj.Name ~= "HumanoidRootPart"
        then
            local d = (obj.Position - myPos).Magnitude
            if d < bestDist then bestPart, bestDist = obj, d end
        end
    end
    return bestPart
end

local function AttachTo(part)
    local root = GetRoot()
    if not root or not part then return false end
    if Config.AlignPos then Config.AlignPos:Destroy(); Config.AlignPos = nil end
    if Config.AlignOri then Config.AlignOri:Destroy(); Config.AlignOri = nil end
    if Config.Attach0 then Config.Attach0:Destroy(); Config.Attach0 = nil end
    if Config.Attach1 then Config.Attach1:Destroy(); Config.Attach1 = nil end

    -- simpan property asli
    Config.OriginalProps = {
        Anchored   = part.Anchored,
        CanCollide = part.CanCollide,
        Massless   = part.Massless,
        -- simpan juga kalau part punya BodyMovers lama? tidak perlu, kita bikin baru
    }

    part.Anchored   = false
    part.CanCollide = false
    part.Massless   = true

    -- attachment di root (target point, posisinya = Offset relatif ke root)
    local a0 = Instance.new("Attachment")
    a0.Name = "CarryTarget"
    a0.Position = Config.Offset
    a0.Parent = root

    -- attachment di part (mover point, di center part)
    local a1 = Instance.new("Attachment")
    a1.Name = "CarryMover"
    a1.Position = Vector3.zero
    a1.Parent = part

    -- AlignPosition: tarik part ke a0
    local ap = Instance.new("AlignPosition")
    ap.Attachment0 = a1       -- yang digerakkan
    ap.Attachment1 = a0       -- target
    ap.Mode = Enum.PositionAlignmentMode.OneAttachment
    ap.RigidityEnabled = true -- rigid, nggak sliding
    ap.MaxForce = math.huge
    ap.Responsiveness = 200
    ap.Parent = part

    -- AlignOrientation: kunci rotasi part sama dengan root
    local ao = Instance.new("AlignOrientation")
    ao.Attachment0 = a1
    ao.Attachment1 = a0
    ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
    ao.RigidityEnabled = true
    ao.MaxTorque = math.huge
    ao.Responsiveness = 200
    ao.Parent = part

    Config.AttachedPart = part
    Config.AlignPos = ap
    Config.AlignOri = ao
    Config.Attach0 = a0
    Config.Attach1 = a1
    return true
end

local function Detach()
    if Config.AlignPos then Config.AlignPos:Destroy(); Config.AlignPos = nil end
    if Config.AlignOri then Config.AlignOri:Destroy(); Config.AlignOri = nil end
    if Config.Attach0 then Config.Attach0:Destroy(); Config.Attach0 = nil end
    if Config.Attach1 then Config.Attach1:Destroy(); Config.Attach1 = nil end

    local part = Config.AttachedPart
    local props = Config.OriginalProps
    if part and props and part.Parent then
        part.Anchored   = props.Anchored
        part.CanCollide = props.CanCollide
        part.Massless   = props.Massless
    end
    Config.AttachedPart = nil
    Config.OriginalProps = nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- FLY
-- ═══════════════════════════════════════════════════════════════════════
local function StartFly()
    local root = GetRoot()
    local hum = GetHumanoid()
    if not root or not hum then return end

    Config.FlyEnabled = true
    hum.PlatformStand = true

    if not bodyVelocity then
        bodyVelocity = Instance.new("BodyVelocity")
        bodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
        bodyVelocity.Velocity = Vector3.zero
        bodyVelocity.Parent = root
    end
    if not bodyGyro then
        bodyGyro = Instance.new("BodyGyro")
        bodyGyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
        bodyGyro.P = 3000; bodyGyro.D = 500
        bodyGyro.CFrame = root.CFrame
        bodyGyro.Parent = root
    end

    if not flyConnection then
        flyConnection = RunService.RenderStepped:Connect(function()
            if not Config.FlyEnabled then return end
            local r = GetRoot()
            if not r or not bodyVelocity or not bodyGyro then return end

            local camCFrame = workspace.CurrentCamera.CFrame
            local forward = (btnPressed.W and 1 or 0) - (btnPressed.S and 1 or 0)
            local right   = (btnPressed.D and 1 or 0) - (btnPressed.A and 1 or 0)
            local up      = (btnPressed.Up and 1 or 0) - (btnPressed.Down and 1 or 0)

            local vec = camCFrame.LookVector * forward
                      + camCFrame.RightVector * right
                      + Vector3.new(0, 1, 0) * up

            bodyVelocity.Velocity = vec.Magnitude > 0 and (vec.Unit * Config.FlySpeed) or Vector3.zero
            bodyGyro.CFrame = camCFrame

            -- update target attachment posisi sesuai Config.Offset
            -- ini bikin objek bisa digeser naik/turun/samping real-time
            UpdateOffsetTarget()
        end)
    end
end

local function StopFly()
    Config.FlyEnabled = false
    local hum = GetHumanoid()
    if hum then hum.PlatformStand = false end
    if bodyVelocity then bodyVelocity:Destroy(); bodyVelocity = nil end
    if bodyGyro then bodyGyro:Destroy(); bodyGyro = nil end
    if flyConnection then flyConnection:Disconnect(); flyConnection = nil end
    for k in pairs(btnPressed) do btnPressed[k] = false end
    Detach()
end

-- ═══════════════════════════════════════════════════════════════════════
-- SAFE ZONE
-- ═══════════════════════════════════════════════════════════════════════
local function TeleportToSafeZone()
    local root = GetRoot()
    if not root then return end
    root.CFrame = CFrame.new(Config.SafeZone + Vector3.new(0, 3, 0))
    if bodyVelocity then bodyVelocity.Velocity = Vector3.zero end
end

-- ═══════════════════════════════════════════════════════════════════════
-- UI
-- ═══════════════════════════════════════════════════════════════════════
local parent = game:GetService("CoreGui")
if gethui then local ok, hui = pcall(gethui); if ok and hui then parent = hui end end

local C = {
    BG=Color3.fromRGB(15,15,18), PANEL=Color3.fromRGB(28,28,34), INPUT=Color3.fromRGB(22,22,28),
    TEXT=Color3.fromRGB(240,240,245), TEXT_DIM=Color3.fromRGB(140,140,155),
    ACCENT=Color3.fromRGB(110,80,250), GREEN=Color3.fromRGB(50,200,100),
    RED=Color3.fromRGB(220,70,70), STROKE=Color3.fromRGB(45,45,55),
}
local function Create(cls, props)
    local o = Instance.new(cls)
    for k,v in pairs(props) do if k ~= "Parent" then o[k] = v end end
    if props.Parent then o.Parent = props.Parent end
    return o
end

local ScreenGui = Create("ScreenGui", { Name="MobileFlyUI", ResetOnSpawn=false, IgnoreGuiInset=true, Parent=parent })

local PanelW, PanelH = 320, 320
local Panel = Create("Frame", {
    Size=UDim2.fromOffset(PanelW, PanelH),
    Position=UDim2.new(0.5, -PanelW/2, 0, 30),
    BackgroundColor3=C.BG, BackgroundTransparency=0.1,
    BorderSizePixel=0, Active=true, Parent=ScreenGui
})
Create("UICorner", { CornerRadius=UDim.new(0,10), Parent=Panel })
Create("UIStroke", { Color=C.STROKE, Thickness=1, Parent=Panel })

local DragHandle = Create("TextButton", {
    Size=UDim2.new(1,0,0,22), BackgroundColor3=C.PANEL, BackgroundTransparency=0.3,
    Text="≡  FLY + CARRY BEBAS", TextColor3=C.TEXT_DIM,
    Font=Enum.Font.GothamBold, TextSize=11, BorderSizePixel=0, AutoButtonColor=false, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(0,10), Parent=DragHandle })

local dragPanel, dragStart, startPos = false, nil, nil
DragHandle.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
        dragPanel=true; dragStart=i.Position; startPos=Panel.Position
    end
end)
UserInputService.InputChanged:Connect(function(i)
    if dragPanel and (i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseMovement) then
        local d = i.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset+d.X, startPos.Y.Scale, startPos.Y.Offset+d.Y)
    end
end)
UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then dragPanel=false end
end)

local CoordFrame = Create("Frame", {
    Size=UDim2.new(1,-20,0,24), Position=UDim2.new(0,10,0,26),
    BackgroundColor3=C.PANEL, BackgroundTransparency=0.3, BorderSizePixel=0, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(0,6), Parent=CoordFrame })
local CoordLabel = Create("TextLabel", {
    Size=UDim2.new(1,-10,1,0), Position=UDim2.new(0,5,0,0),
    BackgroundTransparency=1, Text="X: 0  Y: 0  Z: 0",
    TextColor3=C.ACCENT, Font=Enum.Font.Code, TextSize=12,
    TextXAlignment=Enum.TextXAlignment.Center, Parent=CoordFrame
})
RunService.RenderStepped:Connect(function()
    local r = GetRoot()
    if r then
        local p = r.Position
        CoordLabel.Text = string.format("X: %d  Y: %d  Z: %d", math.floor(p.X), math.floor(p.Y), math.floor(p.Z))
    end
end)

local FlyBtn = Create("TextButton", {
    Size=UDim2.new(0.5,-15,0,32), Position=UDim2.new(0,10,0,56),
    BackgroundColor3=C.PANEL, Text="FLY: OFF", TextColor3=C.TEXT,
    Font=Enum.Font.GothamBold, TextSize=13, BorderSizePixel=0, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(0,8), Parent=FlyBtn })
FlyBtn.MouseButton1Click:Connect(function()
    if Config.FlyEnabled then
        StopFly(); FlyBtn.Text="FLY: OFF"; FlyBtn.BackgroundColor3=C.PANEL; FlyBtn.TextColor3=C.TEXT
    else
        StartFly(); FlyBtn.Text="FLY: ON"; FlyBtn.BackgroundColor3=C.ACCENT; FlyBtn.TextColor3=Color3.new(1,1,1)
    end
end)

local NoclipBtn = Create("TextButton", {
    Size=UDim2.new(0.5,-15,0,32), Position=UDim2.new(0.5,5,0,56),
    BackgroundColor3=C.PANEL, Text="NOCLIP: OFF", TextColor3=C.TEXT,
    Font=Enum.Font.GothamBold, TextSize=13, BorderSizePixel=0, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(0,8), Parent=NoclipBtn })
NoclipBtn.MouseButton1Click:Connect(function()
    if Config.NoclipEnabled then
        StopNoclip(); NoclipBtn.Text="NOCLIP: OFF"; NoclipBtn.BackgroundColor3=C.PANEL; NoclipBtn.TextColor3=C.TEXT
    else
        StartNoclip(); NoclipBtn.Text="NOCLIP: ON"; NoclipBtn.BackgroundColor3=C.GREEN; NoclipBtn.TextColor3=Color3.new(1,1,1)
    end
end)

local SpeedLabel = Create("TextLabel", {
    Size=UDim2.new(0,150,0,16), Position=UDim2.new(0,10,0,92),
    BackgroundTransparency=1, Text="Speed: "..FormatNum(Config.FlySpeed),
    TextColor3=C.ACCENT, Font=Enum.Font.GothamBold, TextSize=12,
    TextXAlignment=Enum.TextXAlignment.Left, Parent=Panel
})
local SpeedBarBG = Create("Frame", {
    Size=UDim2.new(1,-25,0,10), Position=UDim2.new(0,10,0,110),
    BackgroundColor3=C.STROKE, BorderSizePixel=0, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(1,0), Parent=SpeedBarBG })
local SpeedBarFill = Create("Frame", {
    Size=UDim2.new((Config.FlySpeed-SPEED_MIN)/(SPEED_MAX-SPEED_MIN),0,1,0),
    BackgroundColor3=C.ACCENT, BorderSizePixel=0, Parent=SpeedBarBG
})
Create("UICorner", { CornerRadius=UDim.new(1,0), Parent=SpeedBarFill })
local draggingSpeed = false
local function UpdateSpeedFromX(x)
    local pos = math.clamp((x-SpeedBarBG.AbsolutePosition.X)/SpeedBarBG.AbsoluteSize.X,0,1)
    SpeedBarFill.Size = UDim2.new(pos,0,1,0)
    Config.FlySpeed = math.floor(SPEED_MIN + pos*(SPEED_MAX-SPEED_MIN))
    SpeedLabel.Text = "Speed: "..FormatNum(Config.FlySpeed)
end
SpeedBarBG.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
        draggingSpeed=true; UpdateSpeedFromX(i.Position.X)
    end
end)
UserInputService.InputChanged:Connect(function(i)
    if draggingSpeed and (i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseMovement) then
        UpdateSpeedFromX(i.Position.X)
    end
end)
UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then draggingSpeed=false end
end)

-- CARRY
Create("TextLabel", {
    Size=UDim2.new(0,120,0,14), Position=UDim2.new(0,10,0,126),
    BackgroundTransparency=1, Text="CARRY / ATTACH",
    TextColor3=C.GREEN, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, Parent=Panel
})
local AttachBtn = Create("TextButton", {
    Size=UDim2.new(0.5,-15,0,28), Position=UDim2.new(0,10,0,142),
    BackgroundColor3=C.PANEL, Text="ATTACH", TextColor3=C.TEXT,
    Font=Enum.Font.GothamBold, TextSize=12, BorderSizePixel=0, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(0,6), Parent=AttachBtn })
AttachBtn.MouseButton1Click:Connect(function()
    local target = FindNearestAttachable()
    if target and AttachTo(target) then
        AttachBtn.Text="ATTACHED"; AttachBtn.BackgroundColor3=C.GREEN; AttachBtn.TextColor3=Color3.new(1,1,1)
        print("[CARRY] attached:", target:GetFullName())
    else
        AttachBtn.Text="GAK ADA TARGET"; task.wait(1); AttachBtn.Text="ATTACH"
    end
end)

local DetachBtn = Create("TextButton", {
    Size=UDim2.new(0.5,-15,0,28), Position=UDim2.new(0.5,5,0,142),
    BackgroundColor3=C.PANEL, Text="DETACH", TextColor3=C.TEXT,
    Font=Enum.Font.GothamBold, TextSize=12, BorderSizePixel=0, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(0,6), Parent=DetachBtn })
DetachBtn.MouseButton1Click:Connect(function()
    Detach(); AttachBtn.Text="ATTACH"; AttachBtn.BackgroundColor3=C.PANEL; AttachBtn.TextColor3=C.TEXT
end)

-- OFFSET CONTROLS (bikin objek bebas naik/turun/samping di bawah)
Create("TextLabel", {
    Size=UDim2.new(0,150,0,14), Position=UDim2.new(0,10,0,176),
    BackgroundTransparency=1, Text="OFFSET CARRY",
    TextColor3=C.GREEN, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, Parent=Panel
})
local OffsetLabel = Create("TextLabel", {
    Size=UDim2.new(0,150,0,14), Position=UDim2.new(0,160,0,176),
    BackgroundTransparency=1, Text="Y: -5",
    TextColor3=C.ACCENT, Font=Enum.Font.Code, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Right, Parent=Panel
})

-- 6 tombol offset: Y-, Y+, X-, X+, Z-, Z+
local offsetBtnSize = 28
local offsetBtnGap = 6
local offsetRow1Y = 194
local offsetRow2Y = 194 + offsetBtnSize + offsetBtnGap

local function CreateOffsetBtn(label, x, y, delta)
    local b = Create("TextButton", {
        Size=UDim2.fromOffset(offsetBtnSize, offsetBtnSize),
        Position=UDim2.new(0, x, 0, y),
        BackgroundColor3=C.PANEL, Text=label, TextColor3=C.ACCENT,
        Font=Enum.Font.GothamBold, TextSize=14, BorderSizePixel=0, Parent=Panel
    })
    Create("UICorner", { CornerRadius=UDim.new(0,5), Parent=b })
    Create("UIStroke", { Color=C.STROKE, Thickness=1, Parent=b })
    b.MouseButton1Click:Connect(function()
        Config.Offset = Config.Offset + delta
        -- clamp biar nggak kejauhan
        Config.Offset = Vector3.new(
            math.clamp(Config.Offset.X, -30, 30),
            math.clamp(Config.Offset.Y, -40, 40),
            math.clamp(Config.Offset.Z, -30, 30)
        )
        OffsetLabel.Text = string.format("X:%d Y:%d Z:%d", Config.Offset.X, Config.Offset.Y, Config.Offset.Z)
        UpdateOffsetTarget()
    end)
    return b
end

-- layout: baris 1: Y+ (tengah), X- X+ (kiri kanan)
-- baris 2: Y- , Z- Z+
local baseX = 10
CreateOffsetBtn("▲", baseX + offsetBtnSize + offsetBtnGap, offsetRow1Y, Vector3.new(0, Config.OffsetStep, 0))
CreateOffsetBtn("▼", baseX + offsetBtnSize + offsetBtnGap, offsetRow2Y, Vector3.new(0, -Config.OffsetStep, 0))
CreateOffsetBtn("◀", baseX, offsetRow1Y, Vector3.new(-Config.OffsetStep, 0, 0))
CreateOffsetBtn("▶", baseX + (offsetBtnSize + offsetBtnGap) * 2, offsetRow1Y, Vector3.new(Config.OffsetStep, 0, 0))
CreateOffsetBtn("F", baseX, offsetRow2Y, Vector3.new(0, 0, -Config.OffsetStep)) -- maju (depan)
CreateOffsetBtn("B", baseX + (offsetBtnSize + offsetBtnGap) * 2, offsetRow2Y, Vector3.new(0, 0, Config.OffsetStep)) -- mundur

-- tombol reset offset
local ResetOffsetBtn = Create("TextButton", {
    Size=UDim2.fromOffset(offsetBtnSize * 2 + offsetBtnGap, offsetBtnSize),
    Position=UDim2.new(0, baseX + (offsetBtnSize + offsetBtnGap) * 3, 0, offsetRow1Y),
    BackgroundColor3=C.RED, Text="RESET", TextColor3=Color3.new(1,1,1),
    Font=Enum.Font.GothamBold, TextSize=11, BorderSizePixel=0, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(0,5), Parent=ResetOffsetBtn })
ResetOffsetBtn.MouseButton1Click:Connect(function()
    Config.Offset = Vector3.new(0, -5, 0)
    OffsetLabel.Text = string.format("X:%d Y:%d Z:%d", Config.Offset.X, Config.Offset.Y, Config.Offset.Z)
    UpdateOffsetTarget()
end)

-- Radius
local RadiusLabel = Create("TextLabel", {
    Size=UDim2.new(0,100,0,14), Position=UDim2.new(0,10,0,262),
    BackgroundTransparency=1, Text="Radius: "..Config.AttachRadius,
    TextColor3=C.TEXT_DIM, Font=Enum.Font.Gotham, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, Parent=Panel
})
local RadiusBox = Create("TextBox", {
    Size=UDim2.new(0,40,0,16), Position=UDim2.new(0,110,0,260),
    BackgroundColor3=C.INPUT, Text=tostring(Config.AttachRadius),
    TextColor3=C.TEXT, Font=Enum.Font.Code, TextSize=11,
    BorderSizePixel=0, ClearTextOnFocus=false, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(0,4), Parent=RadiusBox })
RadiusBox.FocusLost:Connect(function()
    local n = tonumber(RadiusBox.Text)
    if n and n>=2 and n<=50 then
        Config.AttachRadius=n; RadiusLabel.Text="Radius: "..n
    else RadiusBox.Text=tostring(Config.AttachRadius) end
end)

-- SAFE ZONE (ringkas, di bawah panel)
Create("TextLabel", {
    Size=UDim2.new(0,90,0,14), Position=UDim2.new(0,10,0,284),
    BackgroundTransparency=1, Text="SAFE ZONE",
    TextColor3=C.GREEN, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, Parent=Panel
})
local inputW, inputGap, inputY = 62, 6, 300
local function CreateCoordInput(label, offsetX, defaultVal)
    local box = Create("TextBox", {
        Size=UDim2.new(0,inputW,0,18), Position=UDim2.new(0,offsetX,0,inputY),
        BackgroundColor3=C.INPUT, Text=tostring(defaultVal),
        TextColor3=C.TEXT, Font=Enum.Font.Code, TextSize=10,
        BorderSizePixel=0, ClearTextOnFocus=false, Parent=Panel
    })
    Create("UICorner", { CornerRadius=UDim.new(0,4), Parent=box })
    Create("TextLabel", {
        Size=UDim2.new(0,12,1,0), Position=UDim2.new(0,2,0,0),
        BackgroundTransparency=1, Text=label, TextColor3=C.ACCENT,
        Font=Enum.Font.GothamBold, TextSize=9, Parent=box
    })
    return box
end
local XInput = CreateCoordInput("X", 10, math.floor(Config.SafeZone.X))
local YInput = CreateCoordInput("Y", 10+inputW+inputGap, math.floor(Config.SafeZone.Y))
local ZInput = CreateCoordInput("Z", 10+(inputW+inputGap)*2, math.floor(Config.SafeZone.Z))

local TPBtn = Create("TextButton", {
    Size=UDim2.new(0, PanelW-20-(inputW+inputGap)*3, 0, 18),
    Position=UDim2.new(0, 10+(inputW+inputGap)*3, 0, inputY),
    BackgroundColor3=C.GREEN, Text="TP", TextColor3=Color3.new(1,1,1),
    Font=Enum.Font.GothamBold, TextSize=10, BorderSizePixel=0, Parent=Panel
})
Create("UICorner", { CornerRadius=UDim.new(0,4), Parent=TPBtn })
TPBtn.MouseButton1Click:Connect(function()
    Config.SafeZone = Vector3.new(
        tonumber(XInput.Text) or Config.SafeZone.X,
        tonumber(YInput.Text) or Config.SafeZone.Y,
        tonumber(ZInput.Text) or Config.SafeZone.Z
    )
    local wasN = Config.NoclipEnabled
    if not wasN then StartNoclip() end
    TeleportToSafeZone()
    if not wasN then
        task.wait(0.3); StopNoclip()
        NoclipBtn.Text="NOCLIP: OFF"; NoclipBtn.BackgroundColor3=C.PANEL; NoclipBtn.TextColor3=C.TEXT
    end
end)

-- Direction buttons
local BtnSize, BtnGap = 70, 8
local function CreateDirButton(text, pos, key)
    local b = Create("TextButton", {
        Size=UDim2.fromOffset(BtnSize,BtnSize), Position=pos,
        BackgroundColor3=C.PANEL, BackgroundTransparency=0.2,
        Text=text, TextColor3=C.ACCENT, Font=Enum.Font.GothamBold,
        TextSize=30, BorderSizePixel=0, Parent=ScreenGui
    })
    Create("UICorner", { CornerRadius=UDim.new(0,14), Parent=b })
    Create("UIStroke", { Color=C.STROKE, Thickness=2, Parent=b })
    b.InputBegan:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.Touch then
            btnPressed[key]=true; b.BackgroundColor3=C.ACCENT; b.TextColor3=Color3.new(1,1,1)
        end
    end)
    b.InputEnded:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.Touch then
            btnPressed[key]=false; b.BackgroundColor3=C.PANEL; b.TextColor3=C.ACCENT
        end
    end)
end
local ox = 20; local oy = -(BtnSize*2+BtnGap+20)
CreateDirButton("▲", UDim2.new(0, ox+BtnSize+BtnGap, 1, oy), "W")
CreateDirButton("◀", UDim2.new(0, ox, 1, oy+BtnSize+BtnGap), "A")
CreateDirButton("▼", UDim2.new(0, ox+BtnSize+BtnGap, 1, oy+BtnSize+BtnGap), "S")
CreateDirButton("▶", UDim2.new(0, ox+(BtnSize+BtnGap)*2, 1, oy+BtnSize+BtnGap), "D")

local UpBtn = Create("TextButton", {
    Size=UDim2.fromOffset(65,65), Position=UDim2.new(1,-(65*2+15+20),1,-(65+100)),
    BackgroundColor3=C.PANEL, BackgroundTransparency=0.2, Text="⬆",
    TextColor3=C.ACCENT, Font=Enum.Font.GothamBold, TextSize=30,
    BorderSizePixel=0, Parent=ScreenGui
})
Create("UICorner", { CornerRadius=UDim.new(0,14), Parent=UpBtn })
Create("UIStroke", { Color=C.STROKE, Thickness=2, Parent=UpBtn })
UpBtn.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch then btnPressed.Up=true; UpBtn.BackgroundColor3=C.ACCENT; UpBtn.TextColor3=Color3.new(1,1,1) end
end)
UpBtn.InputEnded:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch then btnPressed.Up=false; UpBtn.BackgroundColor3=C.PANEL; UpBtn.TextColor3=C.ACCENT end
end)

local DownBtn = Create("TextButton", {
    Size=UDim2.fromOffset(65,65), Position=UDim2.new(1,-65-15-20,1,-(65+100)),
    BackgroundColor3=C.PANEL, BackgroundTransparency=0.2, Text="⬇",
    TextColor3=C.ACCENT, Font=Enum.Font.GothamBold, TextSize=30,
    BorderSizePixel=0, Parent=ScreenGui
})
Create("UICorner", { CornerRadius=UDim.new(0,14), Parent=DownBtn })
Create("UIStroke", { Color=C.STROKE, Thickness=2, Parent=DownBtn })
DownBtn.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch then btnPressed.Down=true; DownBtn.BackgroundColor3=C.ACCENT; DownBtn.TextColor3=Color3.new(1,1,1) end
end)
DownBtn.InputEnded:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch then btnPressed.Down=false; DownBtn.BackgroundColor3=C.PANEL; DownBtn.TextColor3=C.ACCENT end
end)

LocalPlayer.CharacterAdded:Connect(function()
    Detach()
    if Config.FlyEnabled then
        StopFly(); task.wait(0.5); StartFly()
        FlyBtn.Text="FLY: ON"; FlyBtn.BackgroundColor3=C.ACCENT; FlyBtn.TextColor3=Color3.new(1,1,1)
    end
    if Config.NoclipEnabled then StartNoclip() end
    AttachBtn.Text="ATTACH"; AttachBtn.BackgroundColor3=C.PANEL; AttachBtn.TextColor3=C.TEXT
end)

print("[Mobile Fly v4] Loaded! Carry bebas (AlignPosition) | Speed max "..SPEED_MAX)