--// AUTO FIND LEVIATHAN (FROZEN DIMENSION) - SAFE BOUNDARY & OBSTACLE AVOIDANCE
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer

-- ================= CẤU HÌNH (CHỈNH NẾU CẦN) =================
local CONFIG = {
    BoatSpeed = 75,            -- Tốc độ chạy thuyền (nên để 65 - 85 cho Beast Hunter đỡ giật/bay)
    DetectRange = 160,         -- Tầm quét đá/đảo phía trước (studs)
    EmergencyRange = 45,       -- Khoảng cách nguy hiểm (lùi nhẹ + bẻ gắt)
    PatrolRadius = 1800,       -- Bán kính vòng tuần tra trong vùng ???? (an toàn không chạm biên)
    MaxWorldCoord = 42000,     -- Giới hạn tọa độ tối đa của map (vượt quá tự quay đầu vào tâm)
    ScanInterval = 0.08,       -- Tần suất quét radar (giây) - tối ưu FPS cho máy yếu
    IslandCheckInterval = 0.5  -- Tần suất quét Frozen Dimension
}

-- ================= BIẾN HỆ THỐNG =================
local isRunning = false
local currentPhase = "IDLE" -- IDLE | TO_DANGER6 | PATROL | AVOIDING | FOUND
local safeCenter = nil
local initialSailDir = nil
local patrolIndex = 1
local currentDir = Vector3.new(0, 0, -1)

local lastScanTime = 0
local lastIslandCheck = 0
local lastDangerCheck = 0
local isInDanger6 = false

local activeBV = nil
local activeBG = nil
local activeSeat = nil

-- 4 điểm tuần tra tạo vòng lặp an toàn quanh safeCenter
local PATROL_OFFSETS = {
    Vector3.new(1, 0, 0),
    Vector3.new(0, 0, 1),
    Vector3.new(-1, 0, 0),
    Vector3.new(0, 0, -1)
}

-- ================= TẠO UI ĐEN - ĐỎ KÉO THẢ =================
local guiParent = pcall(function() return game:GetService("CoreGui") end) and game:GetService("CoreGui") or LocalPlayer:WaitForChild("PlayerGui")
if guiParent:FindFirstChild("AutoLeviUI") then
    guiParent.AutoLeviUI:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AutoLeviUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = guiParent

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 230, 0, 145)
MainFrame.Position = UDim2.new(0.05, 0, 0.25, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 18)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui

local Corner = Instance.new("UICorner", MainFrame)
Corner.CornerRadius = UDim.new(0, 10)

local Stroke = Instance.new("UIStroke", MainFrame)
Stroke.Color = Color3.fromRGB(210, 30, 45)
Stroke.Thickness = 1.5

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -16, 0, 28)
Title.Position = UDim2.new(0, 8, 0, 4)
Title.BackgroundTransparency = 1
Title.Text = "AUTO FIND LEVIATHAN"
Title.TextColor3 = Color3.fromRGB(255, 65, 80)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = MainFrame

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -16, 0, 22)
StatusLabel.Position = UDim2.new(0, 8, 0, 32)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Trạng thái: Đang tắt"
StatusLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.TextSize = 12
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Parent = MainFrame

local InfoLabel = Instance.new("TextLabel")
InfoLabel.Size = UDim2.new(1, -16, 0, 20)
InfoLabel.Position = UDim2.new(0, 8, 0, 52)
InfoLabel.BackgroundTransparency = 1
InfoLabel.Text = "Biển: Chưa rõ | HP Thuyền: --"
InfoLabel.TextColor3 = Color3.fromRGB(165, 165, 175)
InfoLabel.Font = Enum.Font.Gotham
InfoLabel.TextSize = 11
InfoLabel.TextXAlignment = Enum.TextXAlignment.Left
InfoLabel.Parent = MainFrame

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(1, -16, 0, 32)
ToggleBtn.Position = UDim2.new(0, 8, 0, 78)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(185, 25, 40)
ToggleBtn.Text = "BẬT AUTO FIND"
ToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 13
ToggleBtn.Parent = MainFrame
Instance.new("UICorner", ToggleBtn).CornerRadius = UDim.new(0, 6)

local SetCenterBtn = Instance.new("TextButton")
SetCenterBtn.Size = UDim2.new(1, -16, 0, 24)
SetCenterBtn.Position = UDim2.new(0, 8, 0, 114)
SetCenterBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
SetCenterBtn.Text = "Khóa Tâm Tuần Tra Tại Đây"
SetCenterBtn.TextColor3 = Color3.fromRGB(210, 210, 215)
SetCenterBtn.Font = Enum.Font.GothamMedium
SetCenterBtn.TextSize = 11
SetCenterBtn.Parent = MainFrame
Instance.new("UICorner", SetCenterBtn).CornerRadius = UDim.new(0, 6)

-- Hỗ trợ kéo thả mượt trên cả Mobile (Touch) và PC (Mouse)
do
    local dragging, dragStart, startPos
    MainFrame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = MainFrame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- ================= HÀM HỖ TRỢ =================
local function notify(title, text)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title,
            Text = text,
            Duration = 8
        })
    end)
end

local function getSeatedBoat()
    local char = LocalPlayer.Character
    if not char then return nil, nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or not hum.SeatPart then return nil, nil end
    local seat = hum.SeatPart
    if seat:IsA("VehicleSeat") then
        return seat, seat:FindFirstAncestorOfClass("Model")
    end
    return nil, nil
end

local function getBoatHP(boatModel)
    if not boatModel then return "--" end
    local hum = boatModel:FindFirstChildOfClass("Humanoid")
    if hum then
        return math.floor(hum.Health) .. "/" .. math.floor(hum.MaxHealth)
    end
    local hpVal = boatModel:FindFirstChild("Health", true)
    if hpVal and (hpVal:IsA("NumberValue") or hpVal:IsA("IntValue")) then
        return tostring(math.floor(hpVal.Value))
    end
    return "OK"
end

-- Quét xem Frozen Dimension đã xuất hiện chưa
local function findFrozenDimension()
    local map = workspace:FindFirstChild("Map")
    if map then
        if map:FindFirstChild("FrozenDimension") then
            return map.FrozenDimension
        end
        for _, child in ipairs(map:GetChildren()) do
            local nameLow = child.Name:lower()
            if nameLow:find("frozen") and nameLow:find("dimension") then
                return child
            end
        end
    end
    local worldOrigin = workspace:FindFirstChild("_WorldOrigin")
    if worldOrigin and worldOrigin:FindFirstChild("Locations") then
        local loc = worldOrigin.Locations:FindFirstChild("Frozen Dimension")
        if loc then return loc end
    end
    return nil
end

-- Kiểm tra UI game có đang hiện vùng ???? (Sea Danger Level 6) không
local function checkDangerLevel6()
    local pgui = LocalPlayer:FindFirstChild("PlayerGui")
    if not pgui then return false end
    local main = pgui:FindFirstChild("Main")
    if not main then return false end
    for _, obj in ipairs(main:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Visible then
            local txt = obj.Text
            if txt == "????" or txt:find("????") or txt:find("Danger Level 6") then
                return true
            end
        end
    end
    return false
end

-- Dọn sạch lực đẩy & phanh thuyền
local function stopBoatControl()
    if activeBV then
        activeBV:Destroy()
        activeBV = nil
    end
    if activeBG then
        activeBG:Destroy()
        activeBG = nil
    end
    if activeSeat and activeSeat.Parent then
        activeSeat.Throttle = 0
        activeSeat.Steer = 0
        pcall(function()
            activeSeat.AssemblyLinearVelocity = Vector3.new(0, activeSeat.AssemblyLinearVelocity.Y, 0)
            activeSeat.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
        end)
    end
    activeSeat = nil
end

local function disableSystem(reasonText, isFound)
    isRunning = false
    stopBoatControl()
    ToggleBtn.Text = "BẬT AUTO FIND"
    ToggleBtn.BackgroundColor3 = Color3.fromRGB(185, 25, 40)
    StatusLabel.Text = "Trạng thái: " .. (reasonText or "Đã tắt")
    StatusLabel.TextColor3 = isFound and Color3.fromRGB(0, 255, 170) or Color3.fromRGB(220, 220, 220)
end

-- ================= RADAR NÉ CHƯỚNG NGẠI VẬT (7 TIA) =================
local RAY_ANGLES = {0, -12, 12, -25, 25, -40, 40}

local function computeAvoidance(seat, boatModel, baseDir)
    local origin = seat.Position + Vector3.new(0, 4, 0)
    local flatDir = Vector3.new(baseDir.X, 0, baseDir.Z)
    if flatDir.Magnitude < 0.01 then flatDir = Vector3.new(0, 0, -1) end
    flatDir = flatDir.Unit

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.IgnoreWater = true
    local ignoreList = {boatModel}
    if LocalPlayer.Character then
        table.insert(ignoreList, LocalPlayer.Character)
    end
    params.FilterDescendantsInstances = ignoreList

    local forwardBlocked = false
    local emergencyClose = false
    local bestAngle = 0
    local maxClearDist = -1

    for _, deg in ipairs(RAY_ANGLES) do
        local rad = math.rad(deg)
        local rayDir = (CFrame.Angles(0, rad, 0):VectorToWorldSpace(flatDir)).Unit
        local result = workspace:Raycast(origin, rayDir * CONFIG.DetectRange, params)
        local dist = result and result.Distance or CONFIG.DetectRange

        -- Kiểm tra 3 tia chính giữa xem có bị cản không
        if math.abs(deg) <= 15 and result then
            forwardBlocked = true
            if dist < CONFIG.EmergencyRange then
                emergencyClose = true
            end
        end

        -- Ưu tiên góc thoáng nhất (nếu bằng nhau thì ưu tiên góc nhỏ nhất)
        if dist > maxClearDist then
            maxClearDist = dist
            bestAngle = deg
        end
    end

    if not forwardBlocked then
        return flatDir, false, false
    end

    -- Nếu tất cả các tia đều bị chặn cực gần -> bẻ gắt 85 độ sang hướng thoáng hơn
    if maxClearDist < CONFIG.EmergencyRange then
        local leftRay = workspace:Raycast(origin, CFrame.Angles(0, math.rad(85), 0):VectorToWorldSpace(flatDir) * CONFIG.DetectRange, params)
        local rightRay = workspace:Raycast(origin, CFrame.Angles(0, math.rad(-85), 0):VectorToWorldSpace(flatDir) * CONFIG.DetectRange, params)
        local leftDist = leftRay and leftRay.Distance or CONFIG.DetectRange
        local rightDist = rightRay and rightRay.Distance or CONFIG.DetectRange
        bestAngle = (leftDist >= rightDist) and 85 or -85
    end

    local newDir = (CFrame.Angles(0, math.rad(bestAngle), 0):VectorToWorldSpace(flatDir)).Unit
    return newDir, true, emergencyClose
end

-- ================= NÚT ĐIỀU KHIỂN =================
ToggleBtn.MouseButton1Click:Connect(function()
    if isRunning then
        disableSystem("Đã tắt thủ công", false)
        return
    end

    local seat, boat = getSeatedBoat()
    if not seat or not boat then
        StatusLabel.Text = "Lỗi: Hãy ngồi vào ghế lái thuyền!"
        StatusLabel.TextColor3 = Color3.fromRGB(255, 190, 60)
        return
    end

    -- Kiểm tra ngay xem đảo đã có sẵn chưa
    if findFrozenDimension() then
        disableSystem("ĐÃ THẤY FROZEN DIMENSION!", true)
        notify("AUTO LEVI", "Frozen Dimension đang ở ngoài biển rồi kìa!")
        return
    end

    isRunning = true
    activeSeat = seat
    local look = seat.CFrame.LookVector
    initialSailDir = Vector3.new(look.X, 0, look.Z).Unit
    currentDir = initialSailDir

    -- Nếu lúc bật đã ở sẵn trong ???? thì khóa tâm tuần tra luôn
    isInDanger6 = checkDangerLevel6()
    if isInDanger6 then
        safeCenter = seat.Position + initialSailDir * 600
        currentPhase = "PATROL"
    else
        safeCenter = nil
        currentPhase = "TO_DANGER6"
    end

    ToggleBtn.Text = "TẮT AUTO FIND"
    ToggleBtn.BackgroundColor3 = Color3.fromRGB(40, 150, 80)
    StatusLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
end)

SetCenterBtn.MouseButton1Click:Connect(function()
    local seat = getSeatedBoat()
    if seat then
        safeCenter = seat.Position
        currentPhase = "PATROL"
        StatusLabel.Text = "Đã khóa tâm tuần tra mới!"
    else
        StatusLabel.Text = "Ngồi vào thuyền mới khóa tâm được!"
    end
end)

-- ================= VÒNG LẶP CHÍNH =================
RunService.Heartbeat:Connect(function(dt)
    if not isRunning then return end

    local now = tick()

    -- 1. Quét Frozen Dimension mỗi 0.5s -> Có đảo là TẮT NGAY
    if now - lastIslandCheck >= CONFIG.IslandCheckInterval then
        lastIslandCheck = now
        if findFrozenDimension() then
            disableSystem("ĐÃ RA ĐẢO FROZEN DIMENSION!", true)
            notify("FROZEN DIMENSION SPAWNED!", "Hệ thống đã tự tắt và phanh thuyền. Vào cổng ngay!")
            return
        end
    end

    -- 2. Kiểm tra ghế lái & thuyền
    local seat, boat = getSeatedBoat()
    if not seat or not boat then
        disableSystem("Mất ghế lái / Thuyền nổ", false)
        return
    end
    activeSeat = seat

    -- Tạo BodyVelocity (Y=0 để thuyền tự nổi theo sóng, không bị dìm chết) và BodyGyro để xoay mượt
    if not activeBV or activeBV.Parent ~= seat then
        if activeBV then activeBV:Destroy() end
        activeBV = Instance.new("BodyVelocity")
        activeBV.Name = "AutoLevi_BV"
        activeBV.MaxForce = Vector3.new(5e5, 0, 5e5)
        activeBV.P = 4000
        activeBV.Velocity = Vector3.zero
        activeBV.Parent = seat
    end

    if not activeBG or activeBG.Parent ~= seat then
        if activeBG then activeBG:Destroy() end
        activeBG = Instance.new("BodyGyro")
        activeBG.Name = "AutoLevi_BG"
        activeBG.MaxTorque = Vector3.new(1e5, 5e5, 1e5)
        activeBG.P = 5000
        activeBG.D = 600
        activeBG.CFrame = seat.CFrame
        activeBG.Parent = seat
    end

    -- 3. Kiểm tra Sea Danger 6 mỗi 1s
    if now - lastDangerCheck >= 1 then
        lastDangerCheck = now
        isInDanger6 = checkDangerLevel6()
        InfoLabel.Text = string.format("Biển: %s | HP: %s", isInDanger6 and "???? (Lv6)" or "Đang ra khơi", getBoatHP(boat))

        if isInDanger6 and not safeCenter then
            -- Vừa chạm Danger 6 -> tiến sâu thêm 800 studs rồi lấy làm tâm tuần tra
            safeCenter = seat.Position + initialSailDir * 800
            currentPhase = "PATROL"
            notify("AUTO LEVI", "Đã vào vùng ???? - Bắt đầu tuần tra an toàn!")
        end
    end

    -- 4. Tính hướng mục tiêu + Giới hạn biên biển
    local pos = seat.Position
    local targetDir = initialSailDir

    -- Chống văng ra biên map tuyệt đối (nếu đi quá xa khi chưa khóa tâm)
    if math.abs(pos.X) > CONFIG.MaxWorldCoord or math.abs(pos.Z) > CONFIG.MaxWorldCoord then
        local backToOrigin = Vector3.new(-pos.X, 0, -pos.Z).Unit
        if not safeCenter then
            safeCenter = pos + backToOrigin * 1500
            currentPhase = "PATROL"
        end
        targetDir = backToOrigin
        StatusLabel.Text = "Trạng thái: Chạm biên - Quay đầu!"
    elseif currentPhase == "PATROL" and safeCenter then
        local distFromCenter = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(safeCenter.X, 0, safeCenter.Z)).Magnitude
        if distFromCenter > CONFIG.PatrolRadius + 400 then
            -- Lệch khỏi vùng an toàn -> kéo ngược về tâm
            targetDir = (Vector3.new(safeCenter.X - pos.X, 0, safeCenter.Z - pos.Z)).Unit
            StatusLabel.Text = "Trạng thái: Về lại vùng an toàn"
        else
            -- Chạy lần lượt qua 4 mốc tuần tra tạo vòng tròn rộng
            local wp = safeCenter + (PATROL_OFFSETS[patrolIndex] * CONFIG.PatrolRadius)
            local toWP = Vector3.new(wp.X - pos.X, 0, wp.Z - pos.Z)
            if toWP.Magnitude < 350 then
                patrolIndex = (patrolIndex % #PATROL_OFFSETS) + 1
            end
            targetDir = toWP.Unit
            StatusLabel.Text = "Trạng thái: Tuần tra vùng ????"
        end
    else
        StatusLabel.Text = "Trạng thái: Đang tiến ra ????"
    end

    -- 5. Quét Radar né vật cản theo chu kỳ
    local speedMult = 1
    if now - lastScanTime >= CONFIG.ScanInterval then
        lastScanTime = now
        local avoidedDir, isAvoiding, isEmergency = computeAvoidance(seat, boat, targetDir)
        if isAvoiding then
            targetDir = avoidedDir
            StatusLabel.Text = isEmergency and "Trạng thái: Né gấp vật cản!" or "Trạng thái: Đang bẻ lái né đá"
            if isEmergency then
                speedMult = -0.35 -- Lùi nhẹ tránh đập mũi thuyền mất máu
            else
                speedMult = 0.75
            end
        end
        -- Làm mượt góc bẻ lái để thuyền không quay giật cục
        currentDir = currentDir:Lerp(targetDir, 0.25).Unit
    end

    -- 6. Áp dụng vận tốc & góc quay ngang mặt nước
    local targetSpeed = math.min(CONFIG.BoatSpeed, seat.MaxSpeed > 0 and seat.MaxSpeed or CONFIG.BoatSpeed)
    activeBV.Velocity = currentDir * (targetSpeed * speedMult)
    activeBG.CFrame = CFrame.lookAt(pos, pos + currentDir, Vector3.new(0, 1, 0))
end)
