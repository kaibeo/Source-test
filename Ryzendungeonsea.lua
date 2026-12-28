--// BLOX FRUITS - AUTO SEA DUNGEON FULL (FIXED BOARDING, DRIVING & 60° 20-STUD BOW RADAR)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local CommF_ = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CommF_")

-- Cleanup lần chạy trước để khỏi chồng loop & UI
local env = (getgenv and getgenv()) or _G
if env.SeaDungeonCleanup then
    pcall(env.SeaDungeonCleanup)
end

local Running = true
local Connections = {}

--==================================================
-- 1. CẤU HÌNH
--==================================================
local Config = {
    Enabled = false,
    AutoSail = true,           -- Tự mua thuyền, leo & lái ra biển Lv6
    AutoSkill = true,          -- Tự xả chiêu Z, X, C
    FastAttack = true,         -- Đánh nhanh
    TweenSpeed = 300,          -- Tốc độ bay nhân vật
    BoatSpeed = 190,           -- Tốc độ lái thuyền (160 - 200 ổn định)
    HoverHeight = 25,          -- Độ cao lơ lửng trên đầu Boss/Clone
    WeaponType = "Melee",      -- "Melee", "Sword", hoặc "Blox Fruit"

    -- Danh sách thuyền ưu tiên
    BoatPriority = {"Guardian", "Miracle", "Sentinel", "PirateGrandBrigade", "PirateBrigade", "PirateSloop"},
    BoatDealerCFrame = CFrame.new(-16927, 9, 433), -- NPC Boat Dealer tại Tiki Outpost
    Danger6Points = {
        CFrame.new(-35000, 20, 433),
        CFrame.new(-38000, 20, 3500),
        CFrame.new(-35000, 20, -3000)
    },

    -- Cấu hình Rada đầu thuyền (60° - 20 studs)
    RadarDistance = 20,        -- Tầm quét phát hiện vật cản tính từ mũi thuyền (studs)
    RadarConeAngle = 60,       -- Tổng góc quét phần đầu thuyền (60° = -30° đến +30°)
    RadarRays = 7,             -- Số tia quét trong góc 60° (cách nhau 10°)
    RadarHeightOffset = 2,     -- Độ cao tia so với ghế lái
    RadarClearCheck = 45,      -- Tầm dò lối trống khi rada phát hiện vật cản
    DodgeHoldTime = 0.55,      -- Thời gian giữ lái sau khi né để khỏi đảo lắc
    ShowRadarDebug = false,    -- Vẽ tia rada (tắt mặc định để tối ưu FPS)
    SailHeight = 20,           -- Độ cao mặt nước khi lái thuyền

    EntranceKeywords = {"SeaDungeon", "DungeonEntrance", "LairEntrance", "PrismaticLair", "DungeonPortal", "LairPortal"},
    KeyKeywords = {"DungeonKey", "LairKey", "SeaDungeonKey", "PrismaticKey"},
    BossNames = {"The Ashen Tyrant", "The Frost Warden", "Noxious"}
}

local CurrentState = "Idle"
local PatrolIndex = 1
local IsSailing = false
local IsBoarding = false
local LastBuyAttempt = 0

-- Trạng thái lái, né & chống kẹt
local CurrentMoveDir = nil
local DodgeDir = nil
local DodgeSide = ""
local DodgeUntil = 0
local LastDodgeAngleSign = 0
local LastStuckCheckPos = nil
local LastStuckTime = 0
local StuckEscapeCount = 0
local EscapeUntil = 0

-- Cache kích thước mũi thuyền & movers đã tắt tạm
local CachedBoat = nil
local CachedFrontDist = 12
local CachedHalfWidth = 5
local MoversSuppressedBoat = nil
local SavedBoatMovers = {}

-- Cache quét workspace (giảm lag mobile)
local LastKeyScan = 0
local CachedKeyPart, CachedKeyPrompt = nil, nil
local LastEntranceScan = 0
local CachedEntPart, CachedEntPrompt, CachedEntClick, CachedEntTouch = nil, nil, nil, nil

--==================================================
-- 2. DEBUG RADA (TÙY CHỌN)
--==================================================
local DebugFolder = nil
local DebugLines = {}

local function ClearDebugLines()
    if DebugFolder and DebugFolder.Parent then
        DebugFolder:Destroy()
    end
    DebugFolder = nil
    table.clear(DebugLines)
end

local function DrawDebugRay(idx, origin, dir, length, isHit)
    if not Config.ShowRadarDebug then return end
    if not DebugFolder or not DebugFolder.Parent then
        DebugFolder = Instance.new("Folder")
        DebugFolder.Name = "SeaDungeonRadarDebug"
        DebugFolder.Parent = workspace
    end

    local line = DebugLines[idx]
    if not line or not line.Parent then
        line = Instance.new("Part")
        line.Name = "Ray_" .. idx
        line.Anchored = true
        line.CanCollide = false
        line.CanQuery = false
        line.CanTouch = false
        line.CastShadow = false
        line.Material = Enum.Material.Neon
        line.Transparency = 0.25
        line.Parent = DebugFolder
        DebugLines[idx] = line
    end

    local len = math.max(0.2, length)
    local endPos = origin + dir * len
    local mid = (origin + endPos) * 0.5
    line.Color = isHit and Color3.fromRGB(255, 45, 45) or Color3.fromRGB(45, 255, 110)
    line.Size = Vector3.new(0.18, 0.18, len)
    line.CFrame = CFrame.lookAt(mid, endPos)
end

local function TrimDebugLines(usedCount)
    for i = usedCount + 1, #DebugLines do
        if DebugLines[i] and DebugLines[i].Parent then
            DebugLines[i]:Destroy()
        end
        DebugLines[i] = nil
    end
end

--==================================================
-- 3. HÀM HỖ TRỢ (CHARACTER, NOCLIP, TWEEN)
--==================================================
local function GetChar()
    local char = LocalPlayer.Character
    if char and char.Parent and char:FindFirstChild("HumanoidRootPart") and char:FindFirstChild("Humanoid") then
        return char, char.HumanoidRootPart, char.Humanoid
    end
    return nil, nil, nil
end

local function StopBodyVelocity()
    local _, hrp = GetChar()
    if hrp then
        local bv = hrp:FindFirstChild("DungeonBodyVelocity")
        if bv then bv:Destroy() end
    end
end

local function SetCharCollide(char, enabled)
    if not char then return end
    for _, name in ipairs({"HumanoidRootPart", "LowerTorso", "UpperTorso", "Torso", "Head"}) do
        local p = char:FindFirstChild(name)
        if p and p:IsA("BasePart") then
            p.CanCollide = enabled
        end
    end
end

table.insert(Connections, LocalPlayer.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end))

table.insert(Connections, RunService.Stepped:Connect(function()
    if not Running or not Config.Enabled then return end
    local char, hrp, hum = GetChar()
    if not char or not hrp or not hum then return end

    -- Khi đang leo thuyền hoặc đang ngồi ghế: tuyệt đối không bật noclip/BV kẻo tịt ngồi
    if IsBoarding or hum.Sit then
        if hrp:FindFirstChild("DungeonBodyVelocity") then
            hrp.DungeonBodyVelocity:Destroy()
        end
        return
    end

    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then
            part.CanCollide = false
        end
    end
    if not hrp:FindFirstChild("DungeonBodyVelocity") then
        local bv = Instance.new("BodyVelocity")
        bv.Name = "DungeonBodyVelocity"
        bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        bv.Velocity = Vector3.zero
        bv.Parent = hrp
    end
end))

local ActiveTween = nil
local function CancelTween()
    if ActiveTween then
        ActiveTween:Cancel()
        ActiveTween = nil
    end
end

local function TweenTo(targetCFrame, speed)
    if not Running or not Config.Enabled then return end
    local _, hrp = GetChar()
    if not hrp then return end
    local dist = (hrp.Position - targetCFrame.Position).Magnitude
    if dist < 12 then
        CancelTween()
        hrp.CFrame = targetCFrame
        return
    end
    CancelTween()
    local info = TweenInfo.new(dist / (speed or Config.TweenSpeed), Enum.EasingStyle.Linear)
    ActiveTween = TweenService:Create(hrp, info, {CFrame = targetCFrame})
    ActiveTween:Play()
end

--==================================================
-- 4. LOGIC THUYỀN, TỰ LEO, LÁI & RADA 60° (20 STUDS)
--==================================================
local function RotateY(dir, angleDeg)
    return (CFrame.Angles(0, math.rad(angleDeg), 0):VectorToWorldSpace(dir)).Unit
end

local function RotateTowardHorizontal(fromDir, toDir, maxAngleRad)
    local fAngle = math.atan2(fromDir.X, fromDir.Z)
    local tAngle = math.atan2(toDir.X, toDir.Z)
    local diff = (tAngle - fAngle + math.pi) % (2 * math.pi) - math.pi
    if math.abs(diff) <= maxAngleRad then
        return Vector3.new(toDir.X, 0, toDir.Z).Unit
    end
    local newAngle = fAngle + math.clamp(diff, -maxAngleRad, maxAngleRad)
    return Vector3.new(math.sin(newAngle), 0, math.cos(newAngle)).Unit
end

local BoughtBoat = nil -- thuyền mới xuất hiện ngay sau khi mua

local function GetOwnerValue(boat)
    local owner = boat:FindFirstChild("Owner")
    if owner and owner:IsA("ValueBase") then return owner.Value end
    return boat:GetAttribute("Owner")
end

local function IsOtherPlayers(boat)
    local val = GetOwnerValue(boat)
    if val == nil then return false end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and (val == plr or tostring(val) == plr.Name or tostring(val) == tostring(plr.UserId)) then
            return true
        end
    end
    return false
end

local function GetMyBoat()
    local boats = workspace:FindFirstChild("Boats")
    if not boats then return nil, nil end

    for _, boat in ipairs(boats:GetChildren()) do
        local isOwner = false
        local owner = boat:FindFirstChild("Owner")
        if owner then
            local val = owner.Value
            if val == LocalPlayer
                or val == LocalPlayer.Name
                or val == LocalPlayer.UserId
                or tostring(val) == LocalPlayer.Name
                or tostring(val) == tostring(LocalPlayer.UserId) then
                isOwner = true
            end
        end
        if not isOwner then
            local attr = boat:GetAttribute("Owner")
            if attr == LocalPlayer.Name or attr == LocalPlayer.UserId then
                isOwner = true
            end
        end

        if boat == BoughtBoat then
            isOwner = true
        end

        if isOwner then
            local hp = boat:FindFirstChild("Health") or boat:FindFirstChild("BoatHealth")
            if hp and tonumber(hp.Value) and tonumber(hp.Value) <= 0 then
                continue
            end
            local seat = boat:FindFirstChild("VehicleSeat", true)
            if not (seat and seat:IsA("VehicleSeat")) then
                seat = boat:FindFirstChildWhichIsA("VehicleSeat", true)
            end
            if seat and seat.Parent then
                return boat, seat
            end
        end
    end
    return nil, nil
end

local function IsSeatedIn(hum, seat)
    return hum and seat and hum.Sit and (hum.SeatPart == seat or seat.Occupant == hum)
end

-- Tắt tạm BodyMover/Constraint có sẵn của thuyền để không kéo ngược lại khi auto lái
local function SuppressBoatMovers(boat)
    if not boat or MoversSuppressedBoat == boat then return end
    if MoversSuppressedBoat then
        for inst, data in pairs(SavedBoatMovers) do
            if inst and inst.Parent then
                pcall(function()
                    if data.Type == "Enabled" then
                        inst.Enabled = data.Value
                    elseif data.Type == "MaxForce" then
                        inst.MaxForce = data.Value
                    elseif data.Type == "MaxTorque" then
                        inst.MaxTorque = data.Value
                    end
                end)
            end
        end
        table.clear(SavedBoatMovers)
    end

    MoversSuppressedBoat = boat
    for _, inst in ipairs(boat:GetDescendants()) do
        if inst:IsA("LinearVelocity") or inst:IsA("AlignPosition") or inst:IsA("AlignOrientation") or inst:IsA("VectorForce") then
            SavedBoatMovers[inst] = {Type = "Enabled", Value = inst.Enabled}
            pcall(function() inst.Enabled = false end)
        elseif inst:IsA("BodyVelocity") or inst:IsA("BodyPosition") then
            SavedBoatMovers[inst] = {Type = "MaxForce", Value = inst.MaxForce}
            pcall(function() inst.MaxForce = Vector3.zero end)
        elseif inst:IsA("BodyGyro") then
            SavedBoatMovers[inst] = {Type = "MaxTorque", Value = inst.MaxTorque}
            pcall(function() inst.MaxTorque = Vector3.zero end)
        end
    end
end

local function RestoreBoatMovers()
    for inst, data in pairs(SavedBoatMovers) do
        if inst and inst.Parent then
            pcall(function()
                if data.Type == "Enabled" then
                    inst.Enabled = data.Value
                elseif data.Type == "MaxForce" then
                    inst.MaxForce = data.Value
                elseif data.Type == "MaxTorque" then
                    inst.MaxTorque = data.Value
                end
            end)
        end
    end
    table.clear(SavedBoatMovers)
    MoversSuppressedBoat = nil
end

local function StopSailing()
    IsSailing = false
    CurrentMoveDir = nil
    DodgeDir = nil
    DodgeSide = ""
    DodgeUntil = 0
    LastDodgeAngleSign = 0
    LastStuckCheckPos = nil
    StuckEscapeCount = 0
    EscapeUntil = 0
    RestoreBoatMovers()
    ClearDebugLines()
end

local function LeaveBoat()
    StopSailing()
    IsBoarding = false
    local _, _, hum = GetChar()
    if hum and hum.Sit then
        hum.Jump = true
        hum.Sit = false
        task.wait(0.25)
    end
end

local BuyCount = 0 -- giới hạn số lần mua để không mất tiền liên tục

local function BuyAvailableBoat()
    if GetMyBoat() then return true end
    if tick() - LastBuyAttempt < 3 then return false end
    LastBuyAttempt = tick()

    for _, boatName in ipairs(Config.BoatPriority) do
        if not Config.Enabled or not Running then return false end
        local before = {}
        local boats = workspace:FindFirstChild("Boats")
        if boats then
            for _, b in ipairs(boats:GetChildren()) do before[b] = true end
        end
        if BuyCount >= 3 then
            warn("[SeaDungeon] Đã gọi mua 3 lần mà không nhận ra thuyền, ngừng mua")
            return false
        end
        BuyCount += 1
        pcall(function()
            CommF_:InvokeServer("BuyBoat", boatName)
        end)
        -- Chờ server spawn thuyền tối đa ~1.5s rồi mới thử thuyền tiếp theo
        for _ = 1, 10 do
            task.wait(0.15)
            if GetMyBoat() then
                return true
            end
            boats = workspace:FindFirstChild("Boats")
            local _, hrp = GetChar()
            if boats and hrp then
                local best, bestDist = nil, 300
                for _, b in ipairs(boats:GetChildren()) do
                    if not before[b] and not IsOtherPlayers(b) and b:FindFirstChildWhichIsA("VehicleSeat", true) then
                        local d = (b:GetPivot().Position - hrp.Position).Magnitude
                        if d < bestDist then
                            best, bestDist = b, d
                        end
                    end
                end
                if best then
                    BoughtBoat = best
                    return true
                end
            end
        end
    end
    return false
end

-- Hàm leo thuyền đã fix dứt điểm lỗi lơ lửng không chịu ngồi
local function BoardBoat(boat, seat)
    local char, hrp, hum = GetChar()
    if not char or not hrp or not hum or not boat or not seat or not seat.Parent then
        return false
    end

    if IsSeatedIn(hum, seat) then
        IsBoarding = false
        return true
    end

    -- Nếu đang ngồi nhầm ghế phụ / thuyền người khác thì nhảy ra trước
    if hum.Sit and hum.SeatPart ~= seat then
        hum.Jump = true
        hum.Sit = false
        task.wait(0.3)
    end

    if seat.Occupant and seat.Occupant ~= hum then
        return false, "occupied"
    end

    local distToSeat = (hrp.Position - seat.Position).Magnitude
    if distToSeat > 16 then
        IsBoarding = false
        TweenTo(seat.CFrame * CFrame.new(0, 4, 0))
        return false, "approaching"
    end

    -- Bắt đầu pha leo ghế: tắt noclip & hủy BodyVelocity để ghế bắt được nhân vật
    IsBoarding = true
    CancelTween()
    StopBodyVelocity()

    local ok, err = pcall(function()
        SetCharCollide(char, true)
        seat.Disabled = false
        seat.CanTouch = true
        hum.PlatformStand = false
        hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
        hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        task.wait(0.2)

        for attempt = 1, 6 do
            if not Running or not Config.Enabled or not seat.Parent or not hum.Parent then break end
            if IsSeatedIn(hum, seat) then break end

            -- Đặt nhân vật phía trên ghế MỘT lần rồi để rơi tự nhiên (không ghim CFrame liên tục)
            StopBodyVelocity()
            hrp.Anchored = false
            hrp.CFrame = seat.CFrame * CFrame.new(0, 3, 0)
            hrp.AssemblyLinearVelocity = Vector3.new(0, -8, 0)
            hrp.AssemblyAngularVelocity = Vector3.zero

            local start = tick()
            while tick() - start < 0.7 and not IsSeatedIn(hum, seat) do
                task.wait(0.05)
            end

            -- Chưa ngồi được: giả lập chạm ghế, lần cuối mới ép ngồi
            if not IsSeatedIn(hum, seat) and firetouchinterest then
                firetouchinterest(hrp, seat, 0)
                task.wait(0.1)
                firetouchinterest(hrp, seat, 1)
                task.wait(0.3)
            end
            if not IsSeatedIn(hum, seat) and attempt >= 4 then
                seat:Sit(hum)
                task.wait(0.3)
            end
        end
    end)

    IsBoarding = false
    if ok and IsSeatedIn(hum, seat) then
        return true
    end
    warn("[SeaDungeon] Không ngồi được ghế: " .. (ok and ("cách ghế " .. math.floor((hrp.Position - seat.Position).Magnitude) .. " stud") or tostring(err)))
    return false, "retry"
end

-- Tính chính xác vị trí mũi thuyền & bề rộng nửa thân (cache theo từng thuyền)
local function GetBowGeometry(boat, seat, forward)
    if CachedBoat ~= boat then
        CachedBoat = boat
        CachedFrontDist = 12
        CachedHalfWidth = 5

        local ok, cf, size = pcall(function() return boat:GetBoundingBox() end)
        if ok and cf and size then
            local look = seat.CFrame.LookVector
            local initFwd = Vector3.new(look.X, 0, look.Z)
            if initFwd.Magnitude < 0.01 then initFwd = Vector3.new(0, 0, -1) else initFwd = initFwd.Unit end
            local initSide = Vector3.new(-initFwd.Z, 0, initFwd.X)

            local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
            local halfProjFwd =
                math.abs(initFwd:Dot(r)) * (size.X * 0.5)
                + math.abs(initFwd:Dot(u)) * (size.Y * 0.5)
                + math.abs(initFwd:Dot(l)) * (size.Z * 0.5)
            local centerOffset = (cf.Position - seat.Position):Dot(initFwd)
            CachedFrontDist = math.clamp(centerOffset + halfProjFwd, 4, 65)

            local halfProjSide =
                math.abs(initSide:Dot(r)) * (size.X * 0.5)
                + math.abs(initSide:Dot(u)) * (size.Y * 0.5)
                + math.abs(initSide:Dot(l)) * (size.Z * 0.5)
            CachedHalfWidth = math.clamp(halfProjSide * 0.72, 2.5, 14)
        end
    end

    local bowOrigin = seat.Position + forward * (CachedFrontDist + 0.5)
    bowOrigin = Vector3.new(bowOrigin.X, seat.Position.Y + Config.RadarHeightOffset, bowOrigin.Z)
    return bowOrigin, CachedHalfWidth
end

-- Quét rada 60° (từ -30° đến +30°) ở phần đầu thuyền, khoảng cách 20 studs
local function ScanBowRadar(boat, seat, forward, rayParams)
    local bowOrigin, halfWidth = GetBowGeometry(boat, seat, forward)
    local rightVec = Vector3.new(-forward.Z, 0, forward.X)

    local rayCount = math.max(3, Config.RadarRays)
    local halfCone = Config.RadarConeAngle * 0.5
    local dist = Config.RadarDistance

    local hasHit = false
    local closestDist = dist
    local debugIdx = 0

    for i = 0, rayCount - 1 do
        local angleDeg = -halfCone + (Config.RadarConeAngle * i / (rayCount - 1))
        local dir = RotateY(forward, angleDeg)
        local hit = workspace:Raycast(bowOrigin, dir * dist, rayParams)

        debugIdx += 1
        DrawDebugRay(debugIdx, bowOrigin, dir, hit and hit.Distance or dist, hit ~= nil)

        if hit then
            hasHit = true
            if hit.Distance < closestDist then
                closestDist = hit.Distance
            end
        end
    end

    -- 2 tia phụ giữ mép trái/phải mũi thuyền (góc 0°, vẫn nằm gọn trong vùng 60° đầu thuyền)
    for _, sideSign in ipairs({-1, 1}) do
        local cornerOrigin = bowOrigin + rightVec * (halfWidth * sideSign)
        local hit = workspace:Raycast(cornerOrigin, forward * dist, rayParams)

        debugIdx += 1
        DrawDebugRay(debugIdx, cornerOrigin, forward, hit and hit.Distance or dist, hit ~= nil)

        if hit then
            hasHit = true
            if hit.Distance < closestDist then
                closestDist = hit.Distance
            end
        end
    end

    TrimDebugLines(debugIdx)
    return hasHit, closestDist, bowOrigin
end

-- Tìm hướng bẻ lái sang chỗ không có vật cản
local function FindBestClearDirection(seatOrigin, bowOrigin, forward, targetDir, rayParams)
    local candidateAngles = {25, -25, 35, -35, 50, -50, 65, -65, 80, -80, 100, -100, 125, -125, 150, -150, 180}
    local bestDir = RotateY(forward, -65)
    local bestAngle = -65
    local bestScore = -1e9

    for _, angleDeg in ipairs(candidateAngles) do
        local candDir = RotateY(forward, angleDeg)
        local hitSeat = workspace:Raycast(seatOrigin, candDir * Config.RadarClearCheck, rayParams)
        local clearSeat = hitSeat and hitSeat.Distance or Config.RadarClearCheck

        local hitBow = nil
        local clearBow = Config.RadarDistance + 10
        if math.abs(angleDeg) <= 95 then
            hitBow = workspace:Raycast(bowOrigin, candDir * (Config.RadarDistance + 10), rayParams)
            clearBow = hitBow and hitBow.Distance or (Config.RadarDistance + 10)
        end

        local fullyClear = (hitSeat == nil) and (hitBow == nil)
        local score = clearSeat + clearBow * 0.8
        if fullyClear then
            score += 50
        end

        -- Ưu tiên bẻ góc vừa đủ, thuận hướng mục tiêu và giữ 1 bên tránh lắc
        score -= math.abs(angleDeg) * 0.18
        score += candDir:Dot(targetDir) * 8
        local sign = angleDeg >= 0 and 1 or -1
        if LastDodgeAngleSign ~= 0 and sign == LastDodgeAngleSign then
            score += 10
        end

        if score > bestScore then
            bestScore = score
            bestDir = candDir
            bestAngle = angleDeg
        end
    end

    LastDodgeAngleSign = bestAngle >= 0 and 1 or -1
    local sideLabel = (bestAngle == 180) and "Quay đầu" or (bestAngle >= 0 and "Trái" or "Phải")
    return bestDir, sideLabel, bestAngle
end

local function MoveBoatTo(boat, seat, targetSeatCF)
    local offset = seat.CFrame:ToObjectSpace(boat:GetPivot())
    local root = seat.AssemblyRootPart or seat
    seat.AssemblyLinearVelocity = Vector3.zero
    seat.AssemblyAngularVelocity = Vector3.zero
    if root and root ~= seat then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
    seat.ThrottleFloat = 0
    seat.SteerFloat = 0
    boat:PivotTo(targetSeatCF * offset)
end

local RadarStatusText = "Trống"

-- Vòng lặp Heartbeat lái thuyền + rada 60° (20 studs)
table.insert(Connections, RunService.Heartbeat:Connect(function(dt)
    if not Running or not Config.Enabled or not Config.AutoSail or not IsSailing then return end

    local char, _, hum = GetChar()
    if not char or not hum or hum.Health <= 0 then
        StopSailing()
        return
    end

    local boat, seat = GetMyBoat()
    if not boat or not seat or not IsSeatedIn(hum, seat) then
        StopSailing()
        return
    end

    SuppressBoatMovers(boat)

    local targetCF = Config.Danger6Points[PatrolIndex]
    local currentPos = seat.Position
    local targetPos = Vector3.new(targetCF.Position.X, Config.SailHeight, targetCF.Position.Z)
    local flatVec = Vector3.new(targetPos.X - currentPos.X, 0, targetPos.Z - currentPos.Z)
    local dist = flatVec.Magnitude

    if dist < 100 then
        PatrolIndex = (PatrolIndex % #Config.Danger6Points) + 1
        DodgeUntil = 0
        DodgeDir = nil
        LastDodgeAngleSign = 0
        return
    end

    local targetDir = flatVec.Unit
    local look = seat.CFrame.LookVector
    local bowForward = Vector3.new(look.X, 0, look.Z)
    if bowForward.Magnitude < 0.01 then
        bowForward = CurrentMoveDir or targetDir
    else
        bowForward = bowForward.Unit
    end

    if not CurrentMoveDir then
        CurrentMoveDir = bowForward
    end

    local filterList = {boat, char}
    if DebugFolder then table.insert(filterList, DebugFolder) end
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = filterList
    rayParams.IgnoreWater = true
    rayParams.RespectCanCollide = true

    -- Chống kẹt góc chết (nếu đứng im <8 stud trong 2.5s)
    local now = tick()
    if not LastStuckCheckPos then
        LastStuckCheckPos = currentPos
        LastStuckTime = now
    elseif now - LastStuckTime >= 2.5 then
        local moved = (Vector3.new(currentPos.X, 0, currentPos.Z) - Vector3.new(LastStuckCheckPos.X, 0, LastStuckCheckPos.Z)).Magnitude
        LastStuckCheckPos = currentPos
        LastStuckTime = now
        if moved < 8 then
            StuckEscapeCount += 1
            local escapeAngle = (StuckEscapeCount % 2 == 1) and 120 or -120
            DodgeDir = RotateY(bowForward, escapeAngle)
            DodgeSide = escapeAngle > 0 and "Thoát kẹt Trái" or "Thoát kẹt Phải"
            DodgeUntil = now + 0.9
            EscapeUntil = DodgeUntil
            LastDodgeAngleSign = escapeAngle > 0 and 1 or -1
        else
            StuckEscapeCount = 0
        end
    end

    -- Quét rada 60° - 20 studs tại mũi thuyền
    local hasHit, closestDist, bowOrigin = ScanBowRadar(boat, seat, bowForward, rayParams)
    local seatOrigin = Vector3.new(currentPos.X, currentPos.Y + Config.RadarHeightOffset, currentPos.Z)

    local desiredDir = targetDir
    local isDodging = false
    local speedMult = 1

    if hasHit and now >= EscapeUntil then
        -- Phát hiện vật thể trong vùng 60° phía trước 20 studs -> tự chọn hướng trống bẻ lái ngay
        DodgeDir, DodgeSide = FindBestClearDirection(seatOrigin, bowOrigin, bowForward, targetDir, rayParams)
        DodgeUntil = now + (closestDist < 10 and 0.75 or Config.DodgeHoldTime)
        desiredDir = DodgeDir
        isDodging = true
        speedMult = closestDist < 10 and 0.55 or 0.8
        RadarStatusText = string.format("Rada 60°: Né %s (%.0fm)", DodgeSide, closestDist)
    elseif now < DodgeUntil and DodgeDir then
        -- Giữ hướng né thêm một nhịp để vượt hẳn qua vật cản
        desiredDir = DodgeDir
        isDodging = true
        speedMult = 0.85
        RadarStatusText = "Rada 60°: Đang vượt vật cản (" .. DodgeSide .. ")"
    else
        -- Hết thời gian giữ né -> check đường về waypoint có trống 20 stud không trước khi quay mũi
        if DodgeDir then
            local backBlocked = workspace:Raycast(bowOrigin, targetDir * Config.RadarDistance, rayParams)
            if backBlocked then
                DodgeUntil = now + 0.25
                desiredDir = DodgeDir
                isDodging = true
                RadarStatusText = "Rada 60°: Giữ hướng né"
            else
                DodgeDir = nil
                LastDodgeAngleSign = 0
                RadarStatusText = "Rada 60°: Trống"
            end
        else
            RadarStatusText = "Rada 60°: Trống"
        end
    end

    -- Quay hướng mượt bằng góc atan2 (bẻ nhanh khi né, êm khi đi thẳng)
    local maxTurnRad = math.rad(isDodging and 300 or 115) * dt
    CurrentMoveDir = RotateTowardHorizontal(CurrentMoveDir, desiredDir, maxTurnRad)

    local step = math.min(Config.BoatSpeed * speedMult * dt, dist)
    local nextY = currentPos.Y + (Config.SailHeight - currentPos.Y) * math.clamp(dt * 5, 0, 1)
    local nextPos = Vector3.new(
        currentPos.X + CurrentMoveDir.X * step,
        nextY,
        currentPos.Z + CurrentMoveDir.Z * step
    )

    MoveBoatTo(boat, seat, CFrame.lookAt(nextPos, nextPos + CurrentMoveDir))
end))

--==================================================
-- 5. TRANG BỊ VŨ KHÍ, FAST ATTACK & AUTO SKILL
--==================================================
local function EquipWeapon()
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("Humanoid") then return end
    local function IsWanted(tool)
        return tool.ToolTip == Config.WeaponType or string.find(tool.Name, Config.WeaponType, 1, true) ~= nil
    end
    local held = char:FindFirstChildOfClass("Tool")
    if held and IsWanted(held) then return end
    for _, tool in ipairs(LocalPlayer.Backpack:GetChildren()) do
        if tool:IsA("Tool") and IsWanted(tool) then
            char.Humanoid:EquipTool(tool)
            return
        end
    end
    if not char:FindFirstChildOfClass("Tool") then
        local firstTool = LocalPlayer.Backpack:FindFirstChildOfClass("Tool")
        if firstTool then char.Humanoid:EquipTool(firstTool) end
    end
end

local RegisterAttack, RegisterHit
pcall(function()
    local Net = ReplicatedStorage:WaitForChild("Modules", 3):WaitForChild("Net", 3)
    RegisterAttack = Net:FindFirstChild("RE/RegisterAttack")
    RegisterHit = Net:FindFirstChild("RE/RegisterHit")
end)

local function DoFastAttack(targetModel)
    if not Config.FastAttack or not targetModel then return end
    local head = targetModel:FindFirstChild("Head") or targetModel:FindFirstChild("HumanoidRootPart")
    if not head then return end

    if RegisterAttack and RegisterHit then
        pcall(function()
            RegisterAttack:FireServer(0)
            RegisterHit:FireServer(head, {{targetModel, head}})
        end)
    else
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(Vector2.new(1280, 672))
        VirtualUser:Button1Up(Vector2.new(1280, 672))
    end
end

local function UseSkills()
    if not Config.AutoSkill then return end
    for _, key in ipairs({Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C}) do
        VirtualInputManager:SendKeyEvent(true, key, false, game)
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(false, key, false, game)
    end
end

--==================================================
-- 6. LOGIC QUÉT SEA DUNGEON (ĐÃ LỌC FALSE-POSITIVE)
--==================================================
local function MatchesKeyword(name, list)
    local lower = string.lower(name)
    for _, kw in ipairs(list) do
        if string.find(lower, string.lower(kw), 1, true) then
            return true
        end
    end
    return false
end

local function IsInIgnoredContainer(obj)
    local char = LocalPlayer.Character
    if char and obj:IsDescendantOf(char) then return true end
    for _, folderName in ipairs({"Boats", "Enemies", "Characters"}) do
        local f = workspace:FindFirstChild(folderName)
        if f and obj:IsDescendantOf(f) then return true end
    end
    if DebugFolder and obj:IsDescendantOf(DebugFolder) then return true end
    return false
end

local function FindPlayerClone()
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    for _, mob in ipairs(enemies:GetChildren()) do
        local hum = mob:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then
            local lower = string.lower(mob.Name)
            if string.find(mob.Name, LocalPlayer.Name, 1, true) or string.find(lower, "clone", 1, true) or string.find(lower, "copy", 1, true) then
                return mob
            end
        end
    end
    return nil
end

local function FindDungeonKey()
    if tick() - LastKeyScan < 3 then
        if CachedKeyPart and CachedKeyPart.Parent and CachedKeyPart.Transparency < 1 then
            return CachedKeyPart, CachedKeyPrompt
        end
        return nil, nil
    end
    LastKeyScan = tick()
    CachedKeyPart, CachedKeyPrompt = nil, nil

    for _, obj in ipairs(workspace:GetDescendants()) do
        if (obj:IsA("BasePart") or obj:IsA("Model"))
            and string.find(string.lower(obj.Name), "key", 1, true)
            and not IsInIgnoredContainer(obj) then
            local lower = string.lower(obj.Name)
            local matched = MatchesKeyword(obj.Name, Config.KeyKeywords)
            local prompt, touch
            if matched or lower == "key" then
                prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
                touch = obj:FindFirstChildWhichIsA("TouchTransmitter", true)
            end

            -- Chỉ nhận đúng tên Key riêng nếu có prompt/touch thật (chống nhầm Monkey / prop map)
            if not matched and lower == "key" and (prompt or touch) then
                matched = true
            end

            if matched then
                local part = obj:IsA("Model") and (obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")) or obj
                if part and part.Transparency < 1 then
                    CachedKeyPart, CachedKeyPrompt = part, prompt
                    return part, prompt
                end
            end
        end
    end
    return nil, nil
end

local function FindDungeonTarget()
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil, false end

    for _, mob in ipairs(enemies:GetChildren()) do
        local hum = mob:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 and MatchesKeyword(mob.Name, Config.BossNames) then
            return mob, true
        end
    end

    local _, hrp = GetChar()
    if not hrp then return nil, false end
    -- Không đánh quái thường khi đang ngồi thuyền hoặc còn ở khu bến mua thuyền
    local _, _, myHum = GetChar()
    if Config.AutoSail and ((myHum and myHum.Sit)
        or (hrp.Position - Config.BoatDealerCFrame.Position).Magnitude < 1500) then
        return nil, false
    end
    local nearest, minDist = nil, 450
    for _, mob in ipairs(enemies:GetChildren()) do
        local hum = mob:FindFirstChildOfClass("Humanoid")
        local mHrp = mob:FindFirstChild("HumanoidRootPart")
        if hum and hum.Health > 0 and mHrp then
            local d = (hrp.Position - mHrp.Position).Magnitude
            if d < minDist then
                minDist = d
                nearest = mob
            end
        end
    end
    return nearest, false
end

local function FindDungeonEntrance()
    if tick() - LastEntranceScan < 3 then
        if CachedEntPart and CachedEntPart.Parent then
            return CachedEntPart, CachedEntPrompt, CachedEntClick, CachedEntTouch
        end
        return nil, nil, nil, nil
    end
    LastEntranceScan = tick()
    CachedEntPart, CachedEntPrompt, CachedEntClick, CachedEntTouch = nil, nil, nil, nil

    for _, container in ipairs({workspace}) do
        if container then
            for _, obj in ipairs(container:GetDescendants()) do
                if (obj:IsA("Model") or obj:IsA("BasePart")) and MatchesKeyword(obj.Name, Config.EntranceKeywords) and not IsInIgnoredContainer(obj) then
                    local part = obj:IsA("Model") and (obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")) or obj
                    if part then
                        local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
                        local click = obj:FindFirstChildWhichIsA("ClickDetector", true)
                        local touch = part:FindFirstChildOfClass("TouchTransmitter") or obj:FindFirstChildWhichIsA("TouchTransmitter", true)
                        CachedEntPart, CachedEntPrompt, CachedEntClick, CachedEntTouch = part, prompt, click, touch
                        return part, prompt, click, touch
                    end
                end
            end
        end
    end
    return nil, nil, nil, nil
end

--==================================================
-- 7. VÒNG LẶP CHÍNH
--==================================================
local StatusLabel

local function UpdateStatus(text)
    CurrentState = text
    if StatusLabel and StatusLabel.Parent then
        StatusLabel.Text = "Trạng thái: " .. text
    end
end

local function MainTick()
        if not Config.Enabled then
            IsBoarding = false
            StopSailing()
            UpdateStatus("Đang tắt")
            return
        end

        local char, hrp, hum = GetChar()
        if not char or hum.Health <= 0 then
            IsBoarding = false
            StopSailing()
            UpdateStatus("Đang chờ hồi sinh...")
            return
        end

        -- BƯỚC 1: Hạ Bản sao (Clone) mở cổng
        local clone = FindPlayerClone()
        if clone and clone:FindFirstChild("HumanoidRootPart") then
            LeaveBoat()
            UpdateStatus("Đang hạ Bản sao mở cổng...")
            EquipWeapon()
            local targetPos = clone.HumanoidRootPart.CFrame * CFrame.new(0, Config.HoverHeight, 0) * CFrame.Angles(math.rad(-90), 0, 0)
            TweenTo(targetPos)
            if (hrp.Position - clone.HumanoidRootPart.Position).Magnitude < 60 then
                DoFastAttack(clone)
                UseSkills()
            end
            return
        end

        -- BƯỚC 2: Nhặt Chìa khóa
        local keyPart, keyPrompt = FindDungeonKey()
        if keyPart then
            LeaveBoat()
            UpdateStatus("Đang nhặt Chìa khóa Dungeon...")
            TweenTo(keyPart.CFrame * CFrame.new(0, 3, 0))
            if (hrp.Position - keyPart.Position).Magnitude < 15 then
                if keyPrompt then
                    pcall(function() fireproximityprompt(keyPrompt) end)
                elseif firetouchinterest then
                    pcall(function()
                        firetouchinterest(hrp, keyPart, 0)
                        task.wait(0.1)
                        firetouchinterest(hrp, keyPart, 1)
                    end)
                end
            end
            return
        end

        -- BƯỚC 3: Đánh Boss / Quái
        local target, isBoss = FindDungeonTarget()
        if target and target:FindFirstChild("HumanoidRootPart") then
            LeaveBoat()
            UpdateStatus(isBoss and ("Đang đánh Boss: " .. target.Name) or ("Đang dọn quái: " .. target.Name))
            EquipWeapon()
            local targetPos = target.HumanoidRootPart.CFrame * CFrame.new(0, Config.HoverHeight, 0) * CFrame.Angles(math.rad(-90), 0, 0)
            TweenTo(targetPos)
            if (hrp.Position - target.HumanoidRootPart.Position).Magnitude < 60 then
                DoFastAttack(target)
                if isBoss then UseSkills() end
            end
            return
        end

        -- BƯỚC 4: Kích hoạt đảo / Vào cổng
        local entrancePart, entrancePrompt, entranceClick, entranceTouch = FindDungeonEntrance()
        if entrancePart then
            LeaveBoat()
            UpdateStatus("Đang kích hoạt đảo / Vào cổng Sea Dungeon...")
            TweenTo(entrancePart.CFrame * CFrame.new(0, 3, 0))
            if (hrp.Position - entrancePart.Position).Magnitude < 20 then
                if entrancePrompt then pcall(function() fireproximityprompt(entrancePrompt) end) end
                if entranceClick and fireclickdetector then pcall(function() fireclickdetector(entranceClick) end) end
                if (entranceTouch or not entrancePrompt) and firetouchinterest then
                    local touchPart = entranceTouch and entranceTouch.Parent or entrancePart
                    pcall(function()
                        firetouchinterest(hrp, touchPart, 0)
                        task.wait(0.15)
                        firetouchinterest(hrp, touchPart, 1)
                    end)
                end
                task.wait(0.5)
            end
            return
        end

        -- BƯỚC 5: Tự mua thuyền, leo ghế lái & tuần tra Biển Danger Lv6
        if Config.AutoSail then
            local boat, seat = GetMyBoat()
            if not boat or not seat then
                StopSailing()
                IsBoarding = false
                local distToDealer = (hrp.Position - Config.BoatDealerCFrame.Position).Magnitude
                if distToDealer > 20 then
                    UpdateStatus("Đang bay tới NPC mua thuyền...")
                    TweenTo(Config.BoatDealerCFrame)
                else
                    local boats = workspace:FindFirstChild("Boats")
                    UpdateStatus("Đang mua thuyền... chưa thấy thuyền của bạn (Boats: "
                        .. (boats and #boats:GetChildren() or "không có") .. ")")
                    BuyAvailableBoat()
                end
            else
                BuyCount = 0
                if not IsSeatedIn(hum, seat) then
                    StopSailing()
                    UpdateStatus("Đang leo lên ghế lái...")
                    local boarded, reason = BoardBoat(boat, seat)
                    if reason == "occupied" then
                        UpdateStatus("Ghế lái đang có người ngồi...")
                    elseif boarded then
                        IsSailing = true
                        LastStuckCheckPos = seat.Position
                        LastStuckTime = tick()
                        SuppressBoatMovers(boat)
                        UpdateStatus("Đã lên thuyền, bắt đầu lái...")
                    end
                else
                    if not IsSailing then
                        IsSailing = true
                        LastStuckCheckPos = seat.Position
                        LastStuckTime = tick()
                        SuppressBoatMovers(boat)
                    end
                    UpdateStatus("Đang lái Lv6 | " .. RadarStatusText)
                end
            end
        else
            IsBoarding = false
            StopSailing()
            UpdateStatus("Đang chờ Sea Dungeon xuất hiện...")
        end
end

task.spawn(function()
    while Running and task.wait(0.25) do
        local ok, err = pcall(MainTick)
        if not ok then
            IsBoarding = false
            warn("[SeaDungeon] " .. tostring(err))
        end
    end
end)

--==================================================
-- 8. GIAO DIỆN MOBILE (DARK RED + NÚT KÉO THẢ)
--==================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SeaDungeonUI"
ScreenGui.ResetOnSpawn = false
pcall(function() ScreenGui.Parent = game:GetService("CoreGui") end)
if not ScreenGui.Parent then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(0, 48, 0, 48)
ToggleBtn.Position = UDim2.new(0, 20, 0.4, 0)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(180, 20, 20)
ToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 14
ToggleBtn.Text = "SD"
ToggleBtn.Draggable = true
ToggleBtn.Active = true
ToggleBtn.Parent = ScreenGui
Instance.new("UICorner", ToggleBtn).CornerRadius = UDim.new(1, 0)

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 270, 0, 272)
MainFrame.Position = UDim2.new(0.5, -135, 0.5, -136)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 20)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 10)

local Stroke = Instance.new("UIStroke", MainFrame)
Stroke.Color = Color3.fromRGB(200, 30, 30)
Stroke.Thickness = 1.5

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 34)
Title.BackgroundColor3 = Color3.fromRGB(30, 12, 12)
Title.TextColor3 = Color3.fromRGB(255, 70, 70)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.Text = "AUTO SEA DUNGEON (RADAR 60°)"
Title.Parent = MainFrame
Instance.new("UICorner", Title).CornerRadius = UDim.new(0, 10)

StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -20, 0, 32)
StatusLabel.Position = UDim2.new(0, 10, 0, 38)
StatusLabel.BackgroundTransparency = 1
StatusLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.TextSize = 11
StatusLabel.TextWrapped = true
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Text = "Trạng thái: Đang tắt"
StatusLabel.Parent = MainFrame

local function CreateToggle(text, yPos, defaultVal, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -20, 0, 32)
    btn.Position = UDim2.new(0, 10, 0, yPos)
    btn.BackgroundColor3 = defaultVal and Color3.fromRGB(180, 25, 25) or Color3.fromRGB(35, 35, 40)
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 13
    btn.Text = text .. (defaultVal and ": ON" or ": OFF")
    btn.Parent = MainFrame
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    local state = defaultVal
    btn.MouseButton1Click:Connect(function()
        state = not state
        btn.BackgroundColor3 = state and Color3.fromRGB(180, 25, 25) or Color3.fromRGB(35, 35, 40)
        btn.Text = text .. (state and ": ON" or ": OFF")
        callback(state)
    end)
end

CreateToggle("Auto Sea Dungeon", 75, Config.Enabled, function(val)
    Config.Enabled = val
    if not val then
        CancelTween()
        IsBoarding = false
        StopSailing()
        StopBodyVelocity()
        SetCharCollide(LocalPlayer.Character, true)
    end
end)

CreateToggle("Auto Mua & Lái Thuyền Lv6", 113, Config.AutoSail, function(val)
    Config.AutoSail = val
    if not val then
        IsBoarding = false
        StopSailing()
    end
end)

CreateToggle("Fast Attack", 151, Config.FastAttack, function(val)
    Config.FastAttack = val
end)

CreateToggle("Auto Skill (Z/X/C)", 189, Config.AutoSkill, function(val)
    Config.AutoSkill = val
end)

CreateToggle("Rada 60° Debug (20s)", 227, Config.ShowRadarDebug, function(val)
    Config.ShowRadarDebug = val
    if not val then ClearDebugLines() end
end)

ToggleBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = not MainFrame.Visible
end)

env.SeaDungeonCleanup = function()
    Running = false
    Config.Enabled = false
    IsBoarding = false
    CancelTween()
    StopSailing()
    StopBodyVelocity()
    SetCharCollide(LocalPlayer.Character, true)
    for _, conn in ipairs(Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Connections)
    if ScreenGui and ScreenGui.Parent then
        ScreenGui:Destroy()
    end
    env.SeaDungeonCleanup = nil
end