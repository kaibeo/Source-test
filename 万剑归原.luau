--// v12: AURA người chơi nâng cấp - ngọn khí bốc quanh thân, vỏ năng lượng thở nhịp, trận đồ quay dưới chân, dải sáng xoáy, vòng sáng dâng từ chân lên đầu, cột sáng + bùng nổ khi tăng uy áp.
--// v11: VFX phong cách RPG - sóng cầu nổ, vòng sóng đứng, quả cầu tụ năng lượng, phun trào cột sáng, khung hình va chạm manga, hào quang đại kiếm, bùng nổ khi cast.
--// v10: VFX nâng cấp - đuôi sao chổi khi kiếm lao, bụi/đá văng/vết cháy/cột sáng khi chạm đất, xoáy năng lượng quanh đại kiếm, vòng cảnh báo + vệt sét lúc bổ, dư quang & tàn lửa sau cú nổ.
--// v9: dọn aura kiếm (bỏ halo/bụi/emitter thừa -> quầng mềm + dải năng lượng xoắn), thêm AURA NGƯỜI CHƠI (viền thở nhịp, khí linh, kiếm quang xoay quanh người), bỏ toàn bộ hiệu ứng dưới mặt đất.
--// VẠN KIẾM QUY TÔNG v8 (SKILL 45s)
--// v8: 0-10s pháp trận (vòng nhỏ hiện dần, mỗi vòng = 1 kiếm) | 10-15s triệu hồi kiếm | 15-25s phóng kiếm | 25-35s nhiều vòng phép tạo kiếm bay vào đại kiếm, cuối giải phóng uy áp | 35-45s đại kiếm khởi động và bổ xuống.
--// VẠN KIẾM QUY TÔNG v7 (MÚA KIẾM BAY LƯỢN)
--// v7: combo 5 đòn dạng múa kiếm - vòng cung rộng, xen kẽ trái/phải/trên/dưới, chốt hạ bằng vòng kiếm xoay tròn (arcs).
--// Thêm "bóng mờ lưỡi kiếm" (afterimage) chạy dọc theo quỹ đạo chém để tạo cảm giác nhiều vòng cung chồng lên nhau.
--// v6: kiếm dựng khối thật (thân thép phản chiếu, viền neon, rãnh sáng, chắn cánh cong, ngọc, chuôi quấn, tua đuôi) + bụi năng lượng dọc lưỡi + va chạm nhiều lớp.
--// v5: sprite tô cọ nhúng sẵn (nét chém, khói, vòng sóng, sao nổ). Cần writefile + getcustomasset; không có thì tự dùng hiệu ứng cũ.
--// Gộp: Skill + M1 (4 kiếm cầm tay, combo 3 hit) + Skin + VFX mềm (beam / glow / particle, chuyển động sin)
--// v4: easing liền vận tốc, damping theo dt, ánh sáng/FOV không bị giật, M1 có input buffer, tự giảm hiệu ứng phụ khi FPS thấp.
--// Nút "SKIN" đổi bảng màu cho cả M1 lẫn skill. Cầm kiếm bị lệch hướng thì chỉnh GRIP_ROT.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local Camera = workspace.CurrentCamera

local CFG = { COOLDOWN = 50, RADIUS = 240, SKY = 130, GIANT = 18, COUNT = 110 }
local TIP, SINK = 3.4, 1.6
local GRIP_ROT = CFrame.Angles(0, 0, 0)
local isCoolingDown = false

----------------------------------------------------------------
-- SKIN (bảng màu). bolts = mật độ sét của skill
----------------------------------------------------------------
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local SKINS = {
	{ name = "Thanh Lam", bolts = 1.0, blue = rgb(0, 130, 255), cyan = rgb(0, 215, 255), teal = rgb(50, 245, 215), mint = rgb(160, 255, 240), white = rgb(250, 255, 255) },
	{ name = "Hỏa Phượng", bolts = 0.7, blue = rgb(255, 70, 20), cyan = rgb(255, 140, 40), teal = rgb(255, 205, 70), mint = rgb(255, 232, 175), white = rgb(255, 250, 240) },
	{ name = "Tử Điện", bolts = 1.6, blue = rgb(110, 60, 255), cyan = rgb(170, 100, 255), teal = rgb(230, 120, 255), mint = rgb(235, 200, 255), white = rgb(250, 245, 255) },
	{ name = "Kim Quang", bolts = 0.9, blue = rgb(230, 150, 0), cyan = rgb(255, 200, 40), teal = rgb(255, 235, 110), mint = rgb(255, 245, 190), white = rgb(255, 252, 240) },
	{ name = "Huyết Nguyệt", bolts = 1.0, blue = rgb(150, 0, 30), cyan = rgb(255, 40, 70), teal = rgb(255, 110, 120), mint = rgb(255, 190, 190), white = rgb(255, 245, 245) },
	{ name = "Lục Ngọc", bolts = 0.8, blue = rgb(0, 150, 90), cyan = rgb(40, 230, 130), teal = rgb(130, 255, 170), mint = rgb(200, 255, 220), white = rgb(245, 255, 248) },
}
local skinIdx = 1
local P = {}
local function setPalette(i)
	skinIdx = i
	for k, v in pairs(SKINS[i]) do P[k] = v end
end
setPalette(1)

local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEXDATA = {
	glow = [==[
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
]==],
	star = [==[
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
]==],
	spark = [==[
iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAACvElEQVR42u2bXUsbQRSGn5QNKCIJBb0oFIyx2VrFghAs2Auv+rt7kYBBCBgaNW
qaXhYLpUGKQoT0ou/CoWi+mt01O3PgsJmdnezskzOz75nd5IbDIS7bCxw3D8AD8AA8AA/AA0jPNuSpWZAygJK231yNgE25sxGwmfYckCaAPFA2
nweuDYEt4I18y8U5oGIAVFwbAoEuetXACIAHVyLgLRCacqh9zgyBbflT5UwDKAPv5JFF5bILAHaBHaBo9hW1bzfrAPaMT1OXCQDrwHt5+Eh9aO
rXswZgCdg3/pTZY5ayogNyQNV4aUx2WAV+Ar+BGjBcZAA54ANwYLbj7ADoA3cSRsdxQghiDvuqLugjcDjh+QIdOzDlE+B+kQCsaxxX9csfAoUp
2heAI2WJy8AK0ARuFgHAnmbyfRMBs5ynAHzS9iWwBpwCrbmO0Tk+GyxLyFgApTl9d08REAH4AnSfA4BAScy2pOyOAIQxDa2OALSBM+AcuPifLH
IWAHktYFTkoQFQTEhX/DIAOsCl/JopV5YmAbChUI4WMMtmIWOV52G3wJW8C3yV9xiz4uz8gxE/BPwk6G+Dc5fZ8xJC6JdtSAo34xBCcSjBFvAd
+KGsrj+DFEbt6kqGThZJCqOOflZKe6eJ6WgKCH21r5kIWKhkCHW4ZiaovLR9MEHY19W2vsjpMOr4sc6zrAg4HNOmoTaNuC8+qRWhoUJ4RVndqx
F3h56OjTz2tziTejR2r0lsDXg9AkDT+H0SHUtSCt/oNnYqQfOYyInqb5LqVNK5QMv4NHWZAYBUXFt63mr7turIOoCudPyZ2ReVuy4AQEnM+Yhy
5gFc/DMRdrQvcUvrDZEH5e+3Kl+SwtshaQKILvrKfMY1ANcGwLWLAAZm1h+4CAD+rtymah5AyufvpQ0g5/836Lh5AB6AB+ABeAAu2x+nxNDhn1
ciogAAAABJRU5ErkJggg==
]==],
	ring = [==[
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
]==],
	slash = [==[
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
aClBETkQAAAABJRU5ErkJggg==
]==],
	slashCore = [==[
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
]==],
	streak = [==[
iVBORw0KGgoAAAANSUhEUgAAAQAAAABACAYAAAD1Xam+AAABV0lEQVR42u3cQW7CMBBAUbviXvHR2pNhn2xYVeoOiiYhjt9bsYAg2fGPA4gaEQ
VY05chAAEABABYya2U0gwD2AEAAgC4BQDsAAABAC56C7AZBlg3AJBhJBzDxUgAmHSB938er73xHgKRrEbE3TCAHcAe2uTj88pVLfvKmD3e2wXn
5cj5vfwO4Dtx2+XE+vwJZg7WCcLICIA/BIBF+R0ACAAgAIAAAAIACAAgAIAAAAIACAAgAIAAAAIACAAgAIAAAAIACAAgAIAAAAIACAAgAIAAAA
IACAAgAIAAAAIACAAgAIAAAM/dSik/T56z7fj+zRRAqv7Cc8bvgxoRd2MGbgEAAQBW+gyAcxk7H38zxPwNwDAMU+oHv25PzXTaAVic51ycRyzU
LgifC0CfZHEwxyK3eCe6GNWIsI0TL+fAoudojQiTBovyNSAsLPMWALADAAQAEADgvB43rDS2Bp61XAAAAABJRU5ErkJggg==
]==],
	smoke = [==[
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
]==],
	lines = [==[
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
]==],
}

local TX = {}
do
	local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local lut = {}
	for i = 1, 64 do lut[B64:byte(i)] = i - 1 end
	local function b64decode(s)
		local out, n, buf, bits = {}, 0, 0, 0
		for i = 1, #s do
			local v = lut[s:byte(i)]
			if v then
				buf = buf * 64 + v
				bits += 6
				if bits >= 8 then
					bits -= 8
					local p = 2 ^ bits
					local byte = math.floor(buf / p)
					buf = buf - byte * p
					n += 1
					out[n] = string.char(byte)
				end
			end
		end
		return table.concat(out)
	end
	if typeof(writefile) == "function" and typeof(getcustomasset) == "function" and typeof(isfile) == "function" then
		for name, b64 in pairs(TEXDATA) do
			pcall(function()
				local path = "VanKiemFX_" .. name .. "_" .. #b64 .. ".png"
				if not isfile(path) then writefile(path, b64decode(b64)) end
				local id = getcustomasset(path)
				if id and id ~= "" then TX[name] = id end
			end)
		end
	end
end
TEXDATA = nil
if TX.spark then TEX_SPARK = TX.spark end
if TX.smoke then TEX_SMOKE = TX.smoke end

local function rnd(a, b) return a + math.random() * (b - a) end
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

-- Dọn bản cũ
for _, n in ipairs({ "VanKiemFX", "VanKiemSwordFX" }) do
	local o = workspace:FindFirstChild(n)
	if o then o:Destroy() end
end
local fxFolder = Instance.new("Folder")
fxFolder.Name = "VanKiemFX"
fxFolder.Parent = workspace
pcall(function() RunService:UnbindFromRenderStep("VanKiemShake") end)
for _, n in ipairs({ "VanKiemCC", "VanKiemBloom", "VanKiemBlur", "VanKiemDOF", "VanKiemRays" }) do
	local o = Lighting:FindFirstChild(n)
	if o then o:Destroy() end
end
local env = (typeof(getgenv) == "function" and getgenv()) or _G
if env.__VanKiemConn then pcall(function() env.__VanKiemConn:Disconnect() end) end

local LIGHT0 = { exp = Lighting.ExposureCompensation, bright = Lighting.Brightness }
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

----------------------------------------------------------------
-- TIỆN ÍCH
----------------------------------------------------------------
local function tw(obj, t, props, style, dir)
	local tween = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end

local function newPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then p.Shape = props.Shape end
	for k, v in pairs(props) do
		if k ~= "Parent" and k ~= "Shape" then p[k] = v end
	end
	p.Parent = props.Parent or fxFolder
	return p
end

local function anchor(pos)
	return newPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(pos) })
end

-- Easing
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function smoother(x)
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end
local function outCubic(x)
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end
-- Damping không phụ thuộc FPS (thay cho Lerp(.., 0.4) cố định theo frame)
local function damp(rate, dt)
	return 1 - math.exp(-rate * dt)
end

-- fn(a, dt, raw): a đã qua easing (nếu có), dt = thời gian giữa 2 frame
local function animate(dur, fn, ease)
	local t0 = os.clock()
	local last = t0
	while true do
		local now = os.clock()
		local raw = math.clamp((now - t0) / dur, 0, 1)
		fn(ease and ease(raw) or raw, now - last, raw)
		last = now
		if raw >= 1 then break end
		RunService.RenderStepped:Wait()
	end
end

-- "Nhấn" một thuộc tính: lên đỉnh rất nhanh (attack) rồi thả về (release), không snap 1 frame
local function pulse(obj, peak, rest, attack, release, style)
	local t1 = tw(obj, attack, peak, Enum.EasingStyle.Sine)
	t1.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			tw(obj, release, rest, style or Enum.EasingStyle.Quad)
		end
	end)
end

-- Theo dõi FPS (EMA). FPS thấp -> tự cắt bớt hiệu ứng phụ để giữ độ mượt
local perf = { fps = 60 }
if env.__VanKiemPerf then pcall(function() env.__VanKiemPerf:Disconnect() end) end
env.__VanKiemPerf = RunService.Heartbeat:Connect(function(dt)
	if dt > 0 then perf.fps += (1 / dt - perf.fps) * math.min(dt * 2, 1) end
end)
local function lite() return perf.fps < 40 end

local function waitUntil(t)
	local d = t - os.clock()
	if d > 0 then task.wait(d) end
end

local function easeOutBack(x)
	local c1, c3 = 1.70158, 2.70158
	return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end

-- Kiếm: trục Y của model chỉ theo dir
local function pointCF(pos, dir, roll)
	local up = math.abs(dir.Unit.Y) > 0.99 and Vector3.xAxis or Vector3.yAxis
	return CFrame.lookAt(pos, pos + dir, up) * CFrame.Angles(math.rad(-90), roll or 0, 0)
end

local function groundAt(x, z, refY)
	local r = workspace:Raycast(Vector3.new(x, refY + 300, z), Vector3.new(0, -700, 0), rayParams)
	return r and r.Position.Y or refY
end

local give -- khai báo trước, gán ở phần M1

----------------------------------------------------------------
-- UI
----------------------------------------------------------------
local function getGuiRoot()
	if typeof(gethui) == "function" then
		local ok, gui = pcall(gethui)
		if ok and gui then return gui end
	end
	return player:WaitForChild("PlayerGui")
end

local guiRoot = getGuiRoot()
local oldUI = guiRoot:FindFirstChild("VanKiemUI")
if oldUI then oldUI:Destroy() end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VanKiemUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = guiRoot

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.fromRGB(225, 255, 255)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.ZIndex = 1
flash.Parent = screenGui

local function screenFlash(a, t)
	flash.BackgroundColor3 = P.white
	pulse(flash, { BackgroundTransparency = 1 - a }, { BackgroundTransparency = 1 }, 0.035, t)
end

local linesImg = Instance.new("ImageLabel")
linesImg.AnchorPoint = Vector2.new(0.5, 0.5)
linesImg.Position = UDim2.fromScale(0.5, 0.5)
linesImg.BackgroundTransparency = 1
linesImg.ImageTransparency = 1
linesImg.ZIndex = 2
if TX.lines then linesImg.Image = TX.lines end
linesImg.Parent = screenGui

-- Vạch tốc độ kiểu truyện tranh, đổi góc theo nhịp ~16 fps cho cảm giác vẽ tay
local function speedLines(dur, color)
	if not TX.lines then return end
	local vp = workspace.CurrentCamera.ViewportSize
	local s = math.max(vp.X, vp.Y) * 1.35
	linesImg.Size = UDim2.fromOffset(s, s)
	linesImg.ImageColor3 = color or P.white
	linesImg.ImageTransparency = 0.12
	local tEnd = os.clock() + dur
	task.spawn(function()
		while os.clock() < tEnd do
			linesImg.Rotation = rnd(0, 360)
			task.wait(1 / 16)
		end
		tw(linesImg, 0.18, { ImageTransparency = 1 })
	end)
end

local barT = Instance.new("Frame")
barT.Size = UDim2.new(1, 0, 0, 0)
barT.BackgroundColor3 = Color3.new(0, 0, 0)
barT.BorderSizePixel = 0
barT.ZIndex = 3
barT.Parent = screenGui
local barB = barT:Clone()
barB.AnchorPoint = Vector2.new(0, 1)
barB.Position = UDim2.fromScale(0, 1)
barB.Parent = screenGui

local function letterbox(on)
	local h = on and UDim2.new(1, 0, 0.1, 0) or UDim2.new(1, 0, 0, 0)
	tw(barT, 0.55, { Size = h }, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
	tw(barB, 0.55, { Size = h }, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
end

local function showTitle()
	local function lbl(text, size, color, y)
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.new(0.5, 0, 0.22, y)
		l.Size = UDim2.fromOffset(760, size + 20)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBlack
		l.TextSize = size
		l.Text = text
		l.TextColor3 = color
		l.TextTransparency = 1
		l.TextStrokeColor3 = P.cyan
		l.TextStrokeTransparency = 1
		l.ZIndex = 4
		l.Parent = screenGui
		local sc = Instance.new("UIScale")
		sc.Scale = 1.6
		sc.Parent = l
		return l, sc
	end
	local big, bigS = lbl("萬劍歸宗", 76, P.white, 0)
	local sub, subS = lbl("VẠN KIẾM QUY TÔNG", 24, P.mint, 64)
	tw(big, 0.5, { TextTransparency = 0, TextStrokeTransparency = 0.3 }, Enum.EasingStyle.Quint)
	tw(bigS, 0.5, { Scale = 1 }, Enum.EasingStyle.Quint)
	task.delay(0.15, function()
		tw(sub, 0.5, { TextTransparency = 0, TextStrokeTransparency = 0.5 }, Enum.EasingStyle.Quint)
		tw(subS, 0.5, { Scale = 1 }, Enum.EasingStyle.Quint)
	end)
	task.delay(1.9, function()
		for _, l in ipairs({ big, sub }) do
			tw(l, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1, Position = l.Position + UDim2.fromOffset(0, -20) })
			Debris:AddItem(l, 0.7)
		end
	end)
end

-- Nút skill
local btn = Instance.new("TextButton")
btn.Name = "CastBtn"
btn.Size = UDim2.fromOffset(190, 56)
btn.Position = UDim2.new(1, -210, 1, -115)
btn.BackgroundColor3 = P.white
btn.AutoButtonColor = false
btn.Text = ""
btn.ZIndex = 5
btn.ClipsDescendants = true
btn.Parent = screenGui

local bgGrad = Instance.new("UIGradient")
bgGrad.Rotation = 90
bgGrad.Parent = btn

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = btn

local stroke = Instance.new("UIStroke")
stroke.Color = P.white
stroke.Thickness = 2.5
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stroke.Parent = btn

local strokeGrad = Instance.new("UIGradient")
strokeGrad.Parent = stroke
TweenService:Create(strokeGrad, TweenInfo.new(3, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = Color3.fromRGB(90, 120, 150)
fill.BackgroundTransparency = 0.5
fill.BorderSizePixel = 0
fill.ZIndex = 1
fill.Parent = btn

local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.Font = Enum.Font.GothamBlack
label.TextSize = 15
label.Text = "VẠN KIẾM QUY TÔNG"
label.TextStrokeTransparency = 0.6
label.ZIndex = 2
label.Parent = btn

local scale = Instance.new("UIScale")
scale.Parent = btn
scale.Scale = 0
tw(scale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
btn.MouseEnter:Connect(function() tw(scale, 0.15, { Scale = 1.06 }) end)
btn.MouseLeave:Connect(function() tw(scale, 0.15, { Scale = 1 }) end)
btn.MouseButton1Down:Connect(function() tw(scale, 0.08, { Scale = 0.94 }) end)
btn.MouseButton1Up:Connect(function() tw(scale, 0.12, { Scale = 1.06 }) end)

-- Nút skin
local skinBtn = Instance.new("TextButton")
skinBtn.Name = "SkinBtn"
skinBtn.Size = UDim2.fromOffset(190, 38)
skinBtn.Position = UDim2.new(1, -210, 1, -165)
skinBtn.BackgroundColor3 = Color3.fromRGB(8, 18, 34)
skinBtn.AutoButtonColor = false
skinBtn.Font = Enum.Font.GothamBold
skinBtn.TextSize = 13
skinBtn.ZIndex = 5
skinBtn.Parent = screenGui
local skinCorner = Instance.new("UICorner")
skinCorner.CornerRadius = UDim.new(0, 10)
skinCorner.Parent = skinBtn
local skinStroke = Instance.new("UIStroke")
skinStroke.Thickness = 2
skinStroke.Parent = skinBtn
local skinScale = Instance.new("UIScale")
skinScale.Parent = skinBtn

local function refreshUI()
	local dark = Color3.new(0, 0, 0)
	bgGrad.Color = ColorSequence.new(P.blue:Lerp(dark, 0.78), P.blue:Lerp(dark, 0.92))
	strokeGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, P.cyan),
		ColorSequenceKeypoint.new(0.35, P.white),
		ColorSequenceKeypoint.new(0.7, P.teal),
		ColorSequenceKeypoint.new(1, P.cyan),
	})
	label.TextColor3 = P.mint
	label.TextStrokeColor3 = P.blue
	skinStroke.Color = P.cyan
	skinBtn.TextColor3 = P.mint
	skinBtn.Text = "SKIN · " .. P.name
end
refreshUI()

----------------------------------------------------------------
-- RUNG CAMERA (tổng hợp sin, mượt) + ÁNH SÁNG MÀN HÌNH
----------------------------------------------------------------
local shakes = {}
local function shakeCamera(mag, dur)
	table.insert(shakes, { mag = mag, t0 = os.clock(), dur = dur })
end

RunService:BindToRenderStep("VanKiemShake", Enum.RenderPriority.Camera.Value + 1, function()
	local now, total = os.clock(), 0
	for i = #shakes, 1, -1 do
		local s = shakes[i]
		local el = now - s.t0
		local p = 1 - el / s.dur
		if p <= 0 then
			table.remove(shakes, i)
		else
			total += s.mag * p * p * smooth(el / 0.045)
		end
	end
	if total > 0 then
		if total > 3 then total = 3 + 2 * (1 - math.exp(-(total - 3) / 2)) end -- chặn mềm, không cắt cụt
		local t = now * 38
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame
			* CFrame.new(math.sin(t) * total * 0.6, math.sin(t * 1.31 + 1.7) * total * 0.6, math.sin(t * 0.77 + 0.4) * total * 0.2)
			* CFrame.Angles(0, 0, math.sin(t * 0.83 + 0.4) * total * 0.008)
	end
end)

local function makeLightFX()
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "VanKiemCC"
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "VanKiemBloom"
	bloom.Intensity = 0
	bloom.Size = 30
	bloom.Threshold = 0.9
	bloom.Parent = Lighting
	return cc, bloom
end

local function extraFX()
	local r = {}
	r.blur = Instance.new("BlurEffect")
	r.blur.Name = "VanKiemBlur"
	r.blur.Size = 0
	r.blur.Parent = Lighting
	r.dof = Instance.new("DepthOfFieldEffect")
	r.dof.Name = "VanKiemDOF"
	r.dof.FarIntensity = 0
	r.dof.NearIntensity = 0
	r.dof.FocusDistance = 120
	r.dof.InFocusRadius = 250
	r.dof.Parent = Lighting
	r.rays = Instance.new("SunRaysEffect")
	r.rays.Name = "VanKiemRays"
	r.rays.Intensity = 0
	r.rays.Spread = 0.8
	r.rays.Parent = Lighting
	r.exp0, r.bright0 = Lighting.ExposureCompensation, Lighting.Brightness
	tw(r.dof, 1, { FarIntensity = 0.25 })
	tw(r.rays, 1, { Intensity = 0.2 })
	tw(Lighting, 0.8, { ExposureCompensation = r.exp0 - 0.4, Brightness = r.bright0 * 0.6 })
	return r
end

local function endExtraFX(r)
	tw(Lighting, 0.7, { ExposureCompensation = r.exp0, Brightness = r.bright0 })
	tw(r.dof, 0.6, { FarIntensity = 0 })
	tw(r.rays, 0.6, { Intensity = 0 })
	task.delay(0.9, function()
		r.blur:Destroy()
		r.dof:Destroy()
		r.rays:Destroy()
	end)
end

----------------------------------------------------------------
-- HIỆU ỨNG MỀM: hạt / glow / vòng / cột sáng / tia
----------------------------------------------------------------
local function burst(pos, o)
	local p = anchor(pos)
	local e = Instance.new("ParticleEmitter")
	e.Texture = o.smoke and TEX_SMOKE or TEX_SPARK
	if o.smoke and TX.smoke then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Color = ColorSequence.new(o.c0 or P.white, o.c1 or P.cyan)
	e.LightEmission = o.smoke and 0.25 or 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ kp(0, o.size or 1), kp(1, o.smoke and (o.size or 1) * 1.8 or 0) })
	e.Transparency = NumberSequence.new({ kp(0, o.smoke and (TX.smoke and 0.2 or 0.6) or 0), kp(0.7, 0.4), kp(1, 1) })
	local life = o.life or 0.5
	e.Lifetime = NumberRange.new(life, life * 1.6)
	local spd = o.speed or 20
	e.Speed = NumberRange.new(spd * 0.4, spd)
	e.SpreadAngle = Vector2.new(o.spread or 180, o.spread or 180)
	e.Drag = o.drag or 3
	e.Acceleration = Vector3.new(0, o.grav or -12, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-180, 180)
	e.Enabled = false
	e.Parent = p
	e:Emit(math.max(1, math.floor((o.count or 20) * (lite() and 0.55 or 1) + 0.5)))
	Debris:AddItem(p, life * 1.6 + 0.6)
end

-- Quầng sáng mềm (nhiều lớp tròn mờ dần) + tia sao tuỳ chọn
local function glowOld(pos, size, color, dur, o)
	o = o or {}
	local p = anchor(pos)
	local bb = Instance.new("BillboardGui")
	bb.Adornee = p
	bb.Size = UDim2.fromScale(size, size)
	bb.LightInfluence = 0
	bb.Brightness = 2.2
	bb.Parent = p
	local grp = Instance.new("CanvasGroup")
	grp.AnchorPoint = Vector2.new(0.5, 0.5)
	grp.Position = UDim2.fromScale(0.5, 0.5)
	grp.Size = UDim2.fromScale(1, 1)
	grp.BackgroundTransparency = 1
	grp.Parent = bb
	local sc = Instance.new("UIScale")
	sc.Scale = o.s0 or 0.35
	sc.Parent = grp

	local L = 6
	for i = 1, L do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		local s = 1 - (i - 1) / L
		f.Size = UDim2.fromScale(s, s)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color:Lerp(P.white, (i - 1) / (L - 1))
		f.BackgroundTransparency = 0.94 - 0.5 * ((i - 1) / (L - 1))
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
		f.Parent = grp
	end

	if o.streak then
		for k = 1, 2 do
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = (k == 1) and UDim2.fromScale(1, 0.05) or UDim2.fromScale(0.05, 0.7)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = P.white
			f.BackgroundTransparency = 0.05
			f.Rotation = rnd(-18, 18)
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = f
			local g = Instance.new("UIGradient")
			g.Transparency = NumberSequence.new({ kp(0, 1), kp(0.5, 0), kp(1, 1) })
			g.Rotation = (k == 1) and 0 or 90
			g.Parent = f
			f.Parent = grp
		end
	end

	tw(sc, dur, { Scale = o.s1 or 1 }, Enum.EasingStyle.Quart)
	tw(grp, dur, { GroupTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(p, dur + 0.1)
end

-- Quầng sáng vẽ tay: sprite glow (đổ bóng bậc thang) + sao nổ xoay chậm
local function glow(pos, size, color, dur, o)
	if not TX.glow then return glowOld(pos, size, color, dur, o) end
	o = o or {}
	local p = anchor(pos)
	local bb = Instance.new("BillboardGui")
	bb.Adornee = p
	bb.Size = UDim2.fromScale(size, size)
	bb.LightInfluence = 0
	bb.Brightness = 2.2
	bb.Parent = p
	local grp = Instance.new("Frame")
	grp.AnchorPoint = Vector2.new(0.5, 0.5)
	grp.Position = UDim2.fromScale(0.5, 0.5)
	grp.Size = UDim2.fromScale(1, 1)
	grp.BackgroundTransparency = 1
	grp.Parent = bb
	local sc = Instance.new("UIScale")
	sc.Scale = o.s0 or 0.35
	sc.Parent = grp
	local imgs = {}
	local function img(tex, s, col, trans, rot)
		local l = Instance.new("ImageLabel")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.5)
		l.Size = UDim2.fromScale(s, s)
		l.BackgroundTransparency = 1
		l.Image = tex
		l.ImageColor3 = col
		l.ImageTransparency = trans
		l.Rotation = rot or 0
		l.Parent = grp
		table.insert(imgs, l)
		return l
	end
	img(TX.glow, 1, color, 0.2)
	img(TX.glow, 0.5, color:Lerp(P.white, 0.65), 0.05)
	if o.streak and TX.star then
		local s1 = img(TX.star, 1, P.white, 0.05, rnd(0, 360))
		local s2 = img(TX.star, 0.6, color:Lerp(P.white, 0.5), 0.1, rnd(0, 360))
		tw(s1, dur, { Rotation = s1.Rotation + rnd(25, 55) }, Enum.EasingStyle.Quad)
		tw(s2, dur, { Rotation = s2.Rotation - rnd(35, 70) }, Enum.EasingStyle.Quad)
	end
	tw(sc, dur, { Scale = o.s1 or 1 }, Enum.EasingStyle.Quart)
	for _, l in ipairs(imgs) do
		tw(l, dur, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	Debris:AddItem(p, dur + 0.1)
end

-- Sóng xung kích: 3 lớp nét (rìa mờ, thân, lõi) để không bị "vòng thép"
local function shockRingOld(pos, diam, color, dur, thick, both, rev)
	thick = thick or 12
	local s0, s1 = diam * 0.15, diam
	if rev then s0, s1 = diam, diam * 0.1 end
	local part = newPart({ Transparency = 1, Size = Vector3.new(s0, 0.2, s0), CFrame = CFrame.new(pos) })
	local strokes = {}
	local specs = {
		{ 1.0, thick * 1.9, 0.82, color },
		{ 0.97, thick, 0.3, color:Lerp(P.white, 0.35) },
		{ 0.94, thick * 0.3, 0, P.white },
	}
	for _, face in ipairs(both and { Enum.NormalId.Top, Enum.NormalId.Bottom } or { Enum.NormalId.Top }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(256, 256)
		sg.LightInfluence = 0
		sg.Brightness = 4
		sg.Parent = part
		for _, sp in ipairs(specs) do
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = UDim2.fromScale(0.8 * sp[1], 0.8 * sp[1])
			f.BackgroundTransparency = 1
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = f
			local st = Instance.new("UIStroke")
			st.Thickness = sp[2]
			st.Transparency = sp[3]
			st.Color = sp[4]
			st.Parent = f
			f.Parent = sg
			table.insert(strokes, st)
		end
	end
	tw(part, dur, { Size = Vector3.new(s1, 0.2, s1) }, Enum.EasingStyle.Quint)
	for _, st in ipairs(strokes) do
		tw(st, dur, { Transparency = 1, Thickness = st.Thickness * 0.35 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	Debris:AddItem(part, dur + 0.05)
end

-- Vòng sóng vẽ tay: ring sprite răng cưa, xoay nhẹ khi nở
local function shockRing(pos, diam, color, dur, thick, both, rev)
	if not TX.ring then return shockRingOld(pos, diam, color, dur, thick, both, rev) end
	local s0, s1 = diam * 0.15, diam
	if rev then s0, s1 = diam, diam * 0.1 end
	local part = newPart({ Transparency = 1, Size = Vector3.new(s0, 0.2, s0), CFrame = CFrame.new(pos) * CFrame.Angles(0, rnd(0, math.pi * 2), 0) })
	local labels = {}
	local spin = rnd(-30, 30)
	for _, face in ipairs(both and { Enum.NormalId.Top, Enum.NormalId.Bottom } or { Enum.NormalId.Top }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(256, 256)
		sg.LightInfluence = 0
		sg.Brightness = 4
		sg.Parent = part
		local function layer(col, s, trans)
			local l = Instance.new("ImageLabel")
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.fromScale(0.5, 0.5)
			l.Size = UDim2.fromScale(s, s)
			l.BackgroundTransparency = 1
			l.Image = TX.ring
			l.ImageColor3 = col
			l.ImageTransparency = trans
			l.Parent = sg
			table.insert(labels, l)
		end
		layer(color, 1, 0.1)
		layer(P.white, 0.93, 0.35)
	end
	tw(part, dur, { Size = Vector3.new(s1, 0.2, s1) }, Enum.EasingStyle.Quint)
	for _, l in ipairs(labels) do
		tw(l, dur, { ImageTransparency = 1, Rotation = spin }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	Debris:AddItem(part, dur + 0.05)
end

-- Cột sáng: xếp 3 beam (rộng mờ -> hẹp sáng) nên rìa mềm, hai đầu tan dần
local function column(pos, h, r, color, dur)
	local p = anchor(pos)
	local a0 = Instance.new("Attachment")
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, h, 0)
	a1.Parent = p
	local layers = { { 1, 0.7, color }, { 0.6, 0.42, color:Lerp(P.white, 0.5) }, { 0.28, 0.08, P.white } }
	for _, L in ipairs(layers) do
		local textured = TX.streak and L[1] > 0.5
		local t = L[2] * (textured and 0.45 or 1)
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = ColorSequence.new(L[3])
		b.Transparency = NumberSequence.new({ kp(0, math.min(1, t + 0.35)), kp(0.1, t), kp(0.65, math.min(1, t + 0.12)), kp(1, 1) })
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 1
		if textured then
			b.Texture = TX.streak
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = math.max(h / 6, 8)
			b.TextureSpeed = 2.5
		end
		local w = r * 2 * L[1]
		b.Width0 = 0
		b.Width1 = 0
		b.Parent = p
		tw(b, dur * 0.2, { Width0 = w, Width1 = w * 0.7 }, Enum.EasingStyle.Quad)
		task.delay(dur * 0.2, function()
			tw(b, dur * 0.8, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		end)
	end
	Debris:AddItem(p, dur + 0.1)
end

-- Chuỗi tia (sét / nứt đất): beam mảnh, lõi trắng, thu nhỏ dần
local function chain(points, color, width, life, taper)
	taper = taper or 0.5
	local holder = anchor(points[1])
	local atts = {}
	for i, pt in ipairs(points) do
		local a = Instance.new("Attachment")
		a.Parent = holder
		a.WorldPosition = pt
		atts[i] = a
	end
	local n = #points - 1
	for _, L in ipairs({ { 1, 0.5, color }, { 0.35, 0, P.white } }) do
		for i = 1, n do
			local b = Instance.new("Beam")
			b.Attachment0 = atts[i]
			b.Attachment1 = atts[i + 1]
			b.Color = ColorSequence.new(L[3])
			b.Transparency = NumberSequence.new(L[2])
			b.LightEmission = 1
			b.LightInfluence = 0
			b.FaceCamera = true
			b.Segments = 1
			b.Width0 = width * L[1] * (1 - (i - 1) / n * taper)
			b.Width1 = width * L[1] * (1 - i / n * taper)
			b.Parent = holder
			tw(b, life, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		end
	end
	Debris:AddItem(holder, life + 0.1)
end

local function lightning(a, b, color, thick, segs, noBranch)
	local dir = b - a
	local u = dir.Unit
	local p1 = u:Cross(Vector3.yAxis)
	if p1.Magnitude < 0.1 then p1 = Vector3.xAxis end
	p1 = p1.Unit
	local p2 = u:Cross(p1)
	local jit = dir.Magnitude / segs * 0.55
	local pts = { a }
	for i = 1, segs - 1 do
		local env2 = math.sin(i / segs * math.pi)
		table.insert(pts, a + dir * (i / segs) + (p1 * rnd(-jit, jit) + p2 * rnd(-jit, jit)) * (0.4 + env2))
	end
	table.insert(pts, b)
	chain(pts, color, thick, 0.22, 0.35)
	if not noBranch and math.random() < 0.4 then
		local mid = pts[math.floor(segs / 2) + 1]
		local off = (p1 * rnd(-1, 1) + p2 * rnd(-1, 1)).Unit * dir.Magnitude * 0.25
		lightning(mid, mid + off + u * dir.Magnitude * 0.15, color, thick * 0.55, 4, true)
	end
end

-- Nứt đất: tia ngoằn ngoèo bám mặt đất
local function cracks(pos, n, len)
	local base = pos + Vector3.new(0, 0.3, 0)
	for i = 1, n do
		local ang = (i / n) * math.pi * 2 + rnd(-0.2, 0.2)
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local L = len * rnd(0.6, 1.2)
		local pts = {}
		for j = 0, 7 do
			local d = L * (j / 7)
			local wob = math.sin(j * 1.7 + ang * 3) * L * 0.025 + rnd(-1, 1) * L * 0.012
			table.insert(pts, base + dir * d + side * wob)
		end
		chain(pts, P.cyan, math.max(2.6, len * 0.018), rnd(0.9, 1.3), 0.85)
	end
end

----------------------------------------------------------------
-- VÒNG TRIỆU HỒI
----------------------------------------------------------------
local function dashSeq(n, solid)
	n = math.min(n, 5) -- NumberSequence tối đa 20 keypoint, mỗi nét đứt = 4 keypoint
	local k = {}
	for i = 0, n - 1 do
		local a = i / n
		table.insert(k, kp(a, 0))
		table.insert(k, kp(a + solid / n, 0))
		table.insert(k, kp(a + solid / n + 0.001, 1))
		table.insert(k, kp(i == n - 1 and 1 or (i + 1) / n - 0.001, 1))
	end
	return NumberSequence.new(k)
end

-- 24 ký tự cho vòng phù văn ngoài + bát quái cho vòng trong
local RUNES24 = {}
for _, cp in utf8.codes("天地玄黃宇宙洪荒日月盈昃辰宿列張寒來暑往秋收冬藏") do
	table.insert(RUNES24, utf8.char(cp))
end
local BAGUA = { "乾", "兌", "離", "震", "巽", "坎", "艮", "坤" }

-- Vòng trận pháp tròn nhiều lớp: viền ngoài + thước đo + vòng phù văn + bát quái + sao 8 cánh + lục mang tinh + tâm kiếm
-- Mọi vòng đều là hình tròn thật (UICorner), các lớp quay ngược chiều nhau
local function buildCircle(d, ca, cb)
	local big = d >= 300
	local part = newPart({ Transparency = 1, Size = Vector3.new(d, 0.2, d) })
	local spinners, roots = {}, {}

	local function face(side)
		local sg = Instance.new("SurfaceGui")
		sg.Face = side
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(1024, 1024)
		sg.LightInfluence = 0
		sg.Brightness = 3
		sg.Parent = part

		local root = Instance.new("CanvasGroup")
		root.Size = UDim2.fromScale(1, 1)
		root.BackgroundTransparency = 1
		root.GroupTransparency = 1
		root.Parent = sg
		table.insert(roots, root)

		local function spin(obj, speed)
			if speed ~= 0 then table.insert(spinners, { obj, speed }) end
		end

		-- khung vuông ở giữa, sc = đường kính theo tỉ lệ canvas
		local function frame(parent, sc, round)
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = UDim2.fromScale(sc, sc)
			f.BackgroundTransparency = 1
			f.BorderSizePixel = 0
			if round then
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(1, 0)
				c.Parent = f
			end
			f.Parent = parent
			return f
		end

		-- lớp phủ toàn vòng, có thể quay
		local function layer(speed)
			local f = frame(root, 1, false)
			spin(f, speed)
			return f
		end

		local function stroke(f, thick, speed, dashes)
			local st = Instance.new("UIStroke")
			st.Thickness = thick
			st.Color = P.white
			st.Parent = f
			local g = Instance.new("UIGradient")
			g.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, ca),
				ColorSequenceKeypoint.new(0.5, P.white),
				ColorSequenceKeypoint.new(1, cb),
			})
			if dashes then g.Transparency = dashSeq(dashes, 0.7) end
			g.Parent = st
			spin(g, speed)
		end

		local function ring(sc, thick, speed, dashes)
			local f = frame(root, sc, true)
			stroke(f, thick, speed, dashes)
			return f
		end

		local function polar(r, a)
			return 0.5 + math.sin(a) * r, 0.5 - math.cos(a) * r
		end

		local function line(parent, x0, y0, x1, y1, thick, color)
			local dx, dy = x1 - x0, y1 - y0
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale((x0 + x1) / 2, (y0 + y1) / 2)
			f.Size = UDim2.new(math.sqrt(dx * dx + dy * dy), 0, 0, thick)
			f.Rotation = math.deg(math.atan2(dy, dx))
			f.BackgroundColor3 = color
			f.BorderSizePixel = 0
			f.Parent = parent
			return f
		end

		local function dot(parent, x, y, sc, color, round, rot)
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(x, y)
			f.Size = UDim2.fromScale(sc, sc)
			f.Rotation = rot or 0
			f.BackgroundColor3 = color
			f.BorderSizePixel = 0
			if round then
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(1, 0)
				c.Parent = f
			end
			f.Parent = parent
			return f
		end

		local function label(parent, text, r, a, sc)
			local x, y = polar(r, a)
			local l = Instance.new("TextLabel")
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Size = UDim2.fromScale(sc, sc)
			l.Position = UDim2.fromScale(x, y)
			l.Rotation = math.deg(a)
			l.BackgroundTransparency = 1
			l.Font = Enum.Font.GothamBlack
			l.TextScaled = true
			l.Text = text
			l.TextColor3 = P.white
			l.Parent = parent
			local st = Instance.new("UIStroke")
			st.Thickness = 1.5
			st.Color = ca
			st.Transparency = 0.2
			st.Parent = l
			return l
		end

		-- 1) viền ngoài dày + vòng đứt nét + 8 hình thoi trang trí
		ring(0.98, 18, 40)
		ring(0.945, 4, -60, 6)
		local deco = layer(-3)
		for i = 0, 7 do
			local x, y = polar(0.49, math.rad(i * 45))
			local dm = dot(deco, x, y, 0.045, P.white, false, i * 45 + 45)
			dm.BackgroundTransparency = 1
			stroke(dm, 4, 0)
		end

		-- 2) thước đo: vạch ngắn / dài
		local ticks = layer(4)
		local NT = big and 120 or 48
		for i = 0, NT - 1 do
			local a = i / NT * math.pi * 2
			local long = (i % 5 == 0)
			local x, y = polar(0.462, a)
			local t = Instance.new("Frame")
			t.AnchorPoint = Vector2.new(0.5, 0.5)
			t.Position = UDim2.fromScale(x, y)
			t.Size = UDim2.new(0, long and 5 or 3, long and 0.034 or 0.018, 0)
			t.Rotation = math.deg(a)
			t.BackgroundColor3 = long and P.white or ca
			t.BorderSizePixel = 0
			t.Parent = ticks
		end

		-- 3) vòng phù văn ngoài (24 ký tự)
		ring(0.88, 5, 70)
		ring(0.76, 4, -90, 4)
		local runes = layer(-9)
		for i, ch in ipairs(RUNES24) do
			if big or i % 2 == 1 then
				label(runes, ch, 0.41, math.rad((i - 1) * 15), 0.052)
			end
		end

		-- 4) vòng bát quái
		ring(0.62, 6, 90)
		local bagua = layer(14)
		for i, ch in ipairs(BAGUA) do
			local a = math.rad((i - 1) * 45)
			label(bagua, ch, 0.345, a, 0.075)
			local x, y = polar(0.345, a + math.rad(22.5))
			dot(bagua, x, y, 0.018, P.white, false, 45)
		end

		-- 5) sao 8 cánh {8/3} + chấm tại đỉnh
		local oct = layer(-6)
		for i = 0, 7 do
			local x0, y0 = polar(0.295, math.rad(i * 45))
			local x1, y1 = polar(0.295, math.rad(((i + 3) % 8) * 45))
			line(oct, x0, y0, x1, y1, 4, P.white)
			dot(oct, x0, y0, 0.022, ca, true)
		end

		-- 6) vòng trong + lục mang tinh (hai tam giác lồng nhau)
		ring(0.46, 4, 120)
		local hex = layer(10)
		for k = 0, 1 do
			for i = 0, 2 do
				local x0, y0 = polar(0.2, math.rad(i * 120 + k * 60))
				local x1, y1 = polar(0.2, math.rad((i + 1) * 120 + k * 60))
				line(hex, x0, y0, x1, y1, 4, k == 0 and P.white or ca)
			end
		end
		ring(0.4, 5, -110, 5)
		ring(0.2, 4, 130)

		if TX.ring then
			local im = Instance.new("ImageLabel")
			im.AnchorPoint = Vector2.new(0.5, 0.5)
			im.Position = UDim2.fromScale(0.5, 0.5)
			im.Size = UDim2.fromScale(1.02, 1.02)
			im.BackgroundTransparency = 1
			im.Image = TX.ring
			im.ImageColor3 = ca
			im.ImageTransparency = 0.3
			im.Parent = root
		end

		-- 7) tâm: đĩa sáng + chữ KIẾM
		local disc = frame(root, 0.15, true)
		disc.BackgroundTransparency = 0.5
		disc.BackgroundColor3 = ca
		local hub = Instance.new("TextLabel")
		hub.AnchorPoint = Vector2.new(0.5, 0.5)
		hub.Position = UDim2.fromScale(0.5, 0.5)
		hub.Size = UDim2.fromScale(0.12, 0.12)
		hub.BackgroundTransparency = 1
		hub.Font = Enum.Font.GothamBlack
		hub.TextScaled = true
		hub.Text = "劍"
		hub.TextColor3 = P.white
		hub.Parent = root
		local hst = Instance.new("UIStroke")
		hst.Thickness = 2
		hst.Color = ca
		hst.Parent = hub
	end

	face(Enum.NormalId.Top)
	face(Enum.NormalId.Bottom)

	local light = Instance.new("PointLight")
	light.Color = ca
	light.Brightness = 2
	light.Range = math.min(d * 0.9, 60)
	light.Parent = part

	local e = Instance.new("ParticleEmitter")
	e.Texture = TEX_SPARK
	e.Color = ColorSequence.new(ca, P.white)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ kp(0, 3), kp(1, 0) })
	e.Lifetime = NumberRange.new(1, 1.8)
	e.Speed = NumberRange.new(6, 18)
	e.Acceleration = Vector3.new(0, 8, 0)
	e.Rate = math.floor(d * 0.3)
	e.Shape = Enum.ParticleEmitterShape.Disc
	e.Parent = part

	return { part = part, d = d, spinners = spinners, roots = roots, light = light, emitter = e }
end

local function circleIn(c, t)
	c.part.Size = Vector3.new(c.d * 0.3, 0.2, c.d * 0.3)
	c.emitter.Enabled = true
	tw(c.light, t, { Brightness = 2 })
	for _, r in ipairs(c.roots) do tw(r, t, { GroupTransparency = 0 }) end
	tw(c.part, t, { Size = Vector3.new(c.d, 0.2, c.d) }, Enum.EasingStyle.Back)
end

local function circleOut(c, t)
	c.emitter.Enabled = false
	for _, r in ipairs(c.roots) do tw(r, t, { GroupTransparency = 1 }) end
	tw(c.light, t, { Brightness = 0 })
	tw(c.part, t, { Size = Vector3.new(c.d * 1.3, 0.2, c.d * 1.3) })
	Debris:AddItem(c.part, t + 0.1)
end

----------------------------------------------------------------
-- KIẾM: lưỡi = beam thon nhọn (không còn khối ellipsoid), chắn/chuôi tròn
----------------------------------------------------------------
-- core: Part chứa attachment; y0..y1 là đoạn lưỡi (toạ độ cục bộ của core)
-- Aura lưỡi gọn: quầng sáng mềm + viền màu + lõi trắng.
-- level 1: thêm 1 dải năng lượng xoắn; level 2: thêm dải thứ hai
local function bladeFX(core, y0, y1, w, blade, level)
	level = (level == true) and 2 or (level or 0)
	local len = y1 - y0
	local function att(y, yaw)
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, y, 0)
		if yaw then a.Orientation = Vector3.new(0, yaw, 0) end
		a.Parent = core
		return a
	end
	local A, B, C = att(y0), att(y0 + len * 0.72), att(y1)
	local list = {}
	local function beam(a0, a1, w0, w1, color, trans, curve, tex)
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Width0 = w0
		b.Width1 = w1
		b.Color = (typeof(color) == "ColorSequence") and color or ColorSequence.new(color)
		b.Transparency = NumberSequence.new(trans)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		if curve then
			b.Segments = 14
			b.CurveSize0 = curve
			b.CurveSize1 = -curve
		else
			b.Segments = 1
		end
		if tex and TX.streak then
			b.Texture = TX.streak
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = 3
			b.TextureSpeed = 2.5
		end
		b.Parent = core
		table.insert(list, b)
	end

	-- quầng sáng mềm
	beam(A, B, w * 1.9, w * 1.9, blade, { kp(0, 1), kp(0.3, 0.84), kp(1, 0.82) })
	beam(B, C, w * 1.9, 0, blade, 0.82)
	-- viền màu + lõi trắng
	beam(A, B, w, w, blade, 0.35)
	beam(B, C, w, 0, blade, 0.35)
	beam(A, B, w * 0.3, w * 0.3, P.white, 0)
	beam(B, C, w * 0.3, 0, P.white, 0)

	-- dải năng lượng xoắn quanh lưỡi
	local swirlColor = ColorSequence.new({ ColorSequenceKeypoint.new(0, P.white), ColorSequenceKeypoint.new(1, blade) })
	local fade = { kp(0, 1), kp(0.18, 0.25), kp(0.8, 0.45), kp(1, 1) }
	local R = w * 2.6
	if level >= 1 then
		beam(att(y0, 0), att(y1, 0), w * 0.3, 0, swirlColor, fade, R, true)
	end
	if level >= 2 then
		beam(att(y0, 90), att(y1, 90), w * 0.3, 0, swirlColor, fade, -R, true)
	end
	return list
end

-- Hình học kiếm 3D dùng chung cho kiếm skill (Model) và kiếm cầm tay (Tool)
-- add(size, cf, color, material, shape) -> Part ; cf tính từ gốc kiếm
-- by = y chân lưỡi, bl = dài lưỡi, bw = bản rộng lưỡi, grip = { cyl, y0 (đỉnh chuôi), y1 (đuôi chuôi) }
local function swordParts(add, by, bl, bw, blade, accent, grip)
	local black = Color3.new(0, 0, 0)
	local steel = Color3.fromRGB(214, 228, 240):Lerp(blade, 0.12)
	local darkMetal = P.blue:Lerp(black, 0.8)
	local gold = accent:Lerp(Color3.fromRGB(255, 220, 140), 0.35)
	local Metal, Neon, Smooth = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.SmoothPlastic
	local Z90 = CFrame.Angles(0, 0, math.rad(90))
	local function at(y, z) return CFrame.new(0, y, z or 0) end

	-- thân lưỡi + mũi thon (bậc nhỏ, bên trên còn beam neon phủ nên nhìn như một mũi nhọn)
	local bodyLen = bl * 0.78
	local tipLen = bl - bodyLen
	add(Vector3.new(0.1, bodyLen, bw), at(by + bodyLen / 2), steel, Metal).Reflectance = 0.25
	local widths = { 0.8, 0.58, 0.36, 0.17 }
	local th = tipLen / #widths
	for i, f in ipairs(widths) do
		add(Vector3.new(0.1 - (i - 1) * 0.012, th * 1.02, bw * f), at(by + bodyLen + (i - 0.5) * th), steel, Metal).Reflectance = 0.25
	end

	-- viền lưỡi phát sáng + rãnh sáng giữa + hoa văn kim cương
	for _, s in ipairs({ -1, 1 }) do
		add(Vector3.new(0.13, bodyLen, bw * 0.07), at(by + bodyLen / 2, s * bw * 0.47), blade, Neon)
		for i = 1, 3 do
			add(Vector3.new(0.13, bw * 0.12, bw * 0.12), at(by + bodyLen * (0.25 + 0.2 * i), s * bw * 0.28) * CFrame.Angles(math.rad(45), 0, 0), accent, Neon)
		end
	end
	add(Vector3.new(0.14, bodyLen * 0.8, bw * 0.14), at(by + bodyLen * 0.45), P.white, Neon)
	add(Vector3.one * 0.14, at(by + bl), P.white, Neon, Enum.PartType.Ball) -- đốm sáng đầu mũi

	-- tấm chắn: khối giữa + 2 cánh cong vểnh lên + bi cuối cánh + ngọc
	local gy = by - 0.15
	add(Vector3.new(0.3, 0.3, bw * 0.75), at(gy), darkMetal, Metal)
	local tilt = math.rad(16)
	for _, s in ipairs({ -1, 1 }) do
		local half = bw * 0.475
		add(Vector3.new(0.22, 0.17, bw * 0.95), at(gy + 0.04, s * bw * 0.85) * CFrame.Angles(-s * tilt, 0, 0), gold, Metal)
		add(Vector3.one * 0.2, at(gy + 0.04 + half * math.sin(tilt), s * (bw * 0.85 + half * math.cos(tilt))), accent, Neon, Enum.PartType.Ball)
	end
	add(Vector3.one * 0.3, at(gy), accent:Lerp(P.white, 0.3), Neon, Enum.PartType.Ball)
	add(Vector3.new(0.18, 0.4, 0.4), at(gy - 0.22) * Z90, gold, Metal, Enum.PartType.Cylinder)

	-- chuôi: lõi (chỉ Model cần) + các vòng quấn + đuôi kiếm + tua
	local glen = grip.y0 - grip.y1
	if grip.cyl then
		add(Vector3.new(glen, 0.3, 0.3), at((grip.y0 + grip.y1) / 2) * Z90, darkMetal, Smooth, Enum.PartType.Cylinder)
	end
	local n = math.max(2, math.floor(glen / 0.3))
	for i = 1, n do
		add(Vector3.new(0.09, 0.38, 0.38), at(grip.y0 - (i - 0.5) * glen / n) * Z90, (i % 2 == 0) and gold or darkMetal, Metal, Enum.PartType.Cylinder)
	end
	local py = grip.y1
	add(Vector3.new(0.14, 0.46, 0.46), at(py - 0.07) * Z90, gold, Metal, Enum.PartType.Cylinder)
	add(Vector3.one * 0.52, at(py - 0.3), accent, Neon, Enum.PartType.Ball)
	add(Vector3.new(0.55, 0.05, 0.05), at(py - 0.8) * Z90, darkMetal, Smooth, Enum.PartType.Cylinder)
	add(Vector3.one * 0.2, at(py - 1.1), accent, Neon, Enum.PartType.Ball)
end

-- Tàn quang nhẹ bay dọc lưỡi (chỉ đại kiếm / kiếm cầm tay)
local function bladeSpark(core, blade, rate)
	local d = Instance.new("ParticleEmitter")
	d.Texture = TX.glow or TEX_SPARK
	d.Color = ColorSequence.new(P.white, blade)
	d.LightEmission = 1
	d.LightInfluence = 0
	d.Size = NumberSequence.new({ kp(0, 0.5), kp(0.4, 0.35), kp(1, 0) })
	d.Transparency = NumberSequence.new({ kp(0, 1), kp(0.2, 0.45), kp(1, 1) })
	d.Lifetime = NumberRange.new(0.7, 1.3)
	d.Rate = rate
	d.Speed = NumberRange.new(0.5, 2)
	d.SpreadAngle = Vector2.new(20, 20)
	d.Acceleration = Vector3.new(0, 3, 0)
	d.Parent = core
	return d
end

local function buildSword(blade, accent, big)
	local m = Instance.new("Model")
	m.Name = "Sword"

	local function add(size, cf, color, mat, shape)
		return newPart({ Size = size, CFrame = cf, Color = color, Material = mat, Shape = shape, Parent = m })
	end

	local core = add(Vector3.new(0.08, 6.0, 0.08), CFrame.new(), P.white, Enum.Material.Neon)
	swordParts(add, -2.75, 6.05, 0.95, blade, accent, { cyl = true, y0 = -3.05, y1 = -4.4 })
	if big then bladeSpark(core, blade, 28) end
	m.PrimaryPart = core

	bladeFX(core, -2.9, 3.3, 1.0, blade, big and 2 or 1)

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 3.2, 0)
	a0.Parent = core
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -2.2, 0)
	a1.Parent = core

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.5
	trail.MinLength = 0.05
	trail.FaceCamera = true
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, P.white),
		ColorSequenceKeypoint.new(0.4, blade),
		ColorSequenceKeypoint.new(1, P.blue),
	})
	trail.Transparency = NumberSequence.new({ kp(0, 0.1), kp(1, 1) })
	trail.WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0.15) })
	if TX.streak then
		trail.Texture = TX.streak
		trail.TextureMode = Enum.TextureMode.Stretch
	end
	trail.Parent = core

	if big then
		local l = Instance.new("PointLight")
		l.Color = blade
		l.Brightness = 8
		l.Range = 60
		l.Parent = core
	end
	return m
end

local function materialize(m, t)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local o = d.Transparency
			d.Transparency = 1
			tw(d, t, { Transparency = o })
		end
	end
end

----------------------------------------------------------------
-- VA CHẠM
----------------------------------------------------------------
----------------------------------------------------------------
-- v10: VFX NÂNG CẤP (đuôi sao chổi, bụi/đá văng, vết cháy mặt đất, xoáy năng lượng, dư quang)
----------------------------------------------------------------
-- Đuôi sao chổi: hạt glow để lại phía sau kiếm (hạt ở world space nên tạo vệt cong theo quỹ đạo)
local function cometTail(core, color, scale)
	scale = scale or 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = TX.glow or TEX_SPARK
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, P.white),
		ColorSequenceKeypoint.new(0.35, color),
		ColorSequenceKeypoint.new(1, P.blue),
	})
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ kp(0, 2.4 * scale), kp(1, 0) })
	e.Transparency = NumberSequence.new({ kp(0, 0.35), kp(1, 1) })
	e.Lifetime = NumberRange.new(0.35, 0.6)
	e.Rate = lite() and 40 or 90
	e.Speed = NumberRange.new(0, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = core
	return e
end

-- Vành bụi: các luồng khói bắn tỏa ra theo mặt đất
local function groundDust(pos, radius, power, n)
	n = n or (lite() and 8 or 14)
	local dust = Color3.fromRGB(125, 135, 145):Lerp(P.teal, 0.2)
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + rnd(-0.15, 0.15)
		local dir = Vector3.new(math.cos(a), 0.12, math.sin(a)).Unit
		local base = pos + Vector3.new(0, 0.6, 0)
		local p = newPart({
			Transparency = 1,
			Size = Vector3.one * 0.2,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.lookAt(base, base + dir),
		})
		local e = Instance.new("ParticleEmitter")
		e.Texture = TEX_SMOKE
		if TX.smoke then
			e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		end
		e.EmissionDirection = Enum.NormalId.Front
		e.SpreadAngle = Vector2.new(10, 10)
		e.Color = ColorSequence.new(dust:Lerp(P.white, 0.25), dust)
		e.LightEmission = 0.15
		e.LightInfluence = 0.5
		e.Size = NumberSequence.new({ kp(0, radius * 0.05), kp(1, radius * 0.17) })
		e.Transparency = NumberSequence.new({ kp(0, 0.45), kp(0.6, 0.65), kp(1, 1) })
		e.Lifetime = NumberRange.new(1.1, 1.8)
		e.Speed = NumberRange.new(radius * power * 0.55, radius * power * 0.9)
		e.Drag = 2.5
		e.Acceleration = Vector3.new(0, 3, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-60, 60)
		e.Enabled = false
		e.Parent = p
		e:Emit(lite() and 2 or 3)
		Debris:AddItem(p, 2.6)
	end
end

-- Đá văng: bay theo parabol, nảy một lần, mỗi viên có tàn lửa phát sáng
local function rocks(pos, n, power, spread)
	n = math.max(1, math.floor(n * (lite() and 0.5 or 1)))
	local list = {}
	for i = 1, n do
		local a = rnd(0, math.pi * 2)
		local sp = rnd(0.35, 1) * power
		local s = rnd(0.8, 2.6)
		local r0 = math.random() * spread
		local start = pos + Vector3.new(math.cos(a) * r0, 0.6, math.sin(a) * r0)
		local part = newPart({
			Material = Enum.Material.Slate,
			Color = Color3.fromRGB(58, 64, 74),
			Size = Vector3.new(s, s * rnd(0.6, 1), s * rnd(0.8, 1.3)),
			CFrame = CFrame.new(start),
		})
		local em = Instance.new("ParticleEmitter")
		em.Texture = TX.glow or TEX_SPARK
		em.Color = ColorSequence.new(P.white, P.cyan)
		em.LightEmission = 1
		em.LightInfluence = 0
		em.Size = NumberSequence.new({ kp(0, 1), kp(1, 0) })
		em.Transparency = NumberSequence.new({ kp(0, 0.3), kp(1, 1) })
		em.Lifetime = NumberRange.new(0.3, 0.5)
		em.Rate = 14
		em.Speed = NumberRange.new(0, 2)
		em.Parent = part
		list[i] = {
			p = part,
			pos = start,
			vel = Vector3.new(math.cos(a) * sp * 0.6, power * rnd(0.5, 1), math.sin(a) * sp * 0.6),
			rot = CFrame.Angles(rnd(-0.2, 0.2), rnd(-0.2, 0.2), rnd(-0.2, 0.2)),
			cf = CFrame.Angles(rnd(0, 6), rnd(0, 6), rnd(0, 6)),
			bounced = false,
			done = false,
			em = em,
		}
		Debris:AddItem(part, 6)
	end
	local y0 = pos.Y
	task.spawn(function()
		local t0 = os.clock()
		local last = t0
		while os.clock() - t0 < 3.6 do
			local now = os.clock()
			local dt = math.min(now - last, 0.05)
			last = now
			for _, r in ipairs(list) do
				if not r.done and r.p.Parent then
					r.vel += Vector3.new(0, -140 * dt, 0)
					r.pos += r.vel * dt
					r.cf = r.cf * r.rot
					if r.pos.Y < y0 + 0.5 and r.vel.Y < 0 then
						if r.bounced then
							r.done = true
							r.em.Rate = 0
							r.pos = Vector3.new(r.pos.X, y0 + 0.5, r.pos.Z)
						else
							r.bounced = true
							r.pos = Vector3.new(r.pos.X, y0 + 0.5, r.pos.Z)
							r.vel = Vector3.new(r.vel.X * 0.5, -r.vel.Y * 0.3, r.vel.Z * 0.5)
						end
					end
					r.p.CFrame = CFrame.new(r.pos) * r.cf
				end
			end
			RunService.RenderStepped:Wait()
		end
		for _, r in ipairs(list) do
			if r.p.Parent then
				r.em.Rate = 0
				tw(r.p, 0.5, { Transparency = 1 })
			end
		end
	end)
end

-- Vết cháy mặt đất: đĩa tối nở ra + lõi nóng sáng nguội dần
local function scorch(pos, radius, life)
	local function disc(color, mat, trans, rad)
		return newPart({
			Shape = Enum.PartType.Cylinder,
			Material = mat,
			Color = color,
			Transparency = trans,
			Size = Vector3.new(0.15, rad * 0.3, rad * 0.3),
			CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		})
	end
	local d = disc(Color3.fromRGB(8, 12, 16), Enum.Material.SmoothPlastic, 0.25, radius)
	tw(d, 0.35, { Size = Vector3.new(0.15, radius, radius) }, Enum.EasingStyle.Quint)
	task.delay(life * 0.55, function()
		if d.Parent then tw(d, life * 0.45, { Transparency = 1 }, Enum.EasingStyle.Sine) end
	end)
	Debris:AddItem(d, life + 0.3)

	local h = disc(P.cyan, Enum.Material.Neon, 0.3, radius * 0.5)
	h.CFrame = h.CFrame + Vector3.new(0, 0.05, 0)
	tw(h, 0.3, { Size = Vector3.new(0.15, radius * 0.55, radius * 0.55) }, Enum.EasingStyle.Quint)
	tw(h, 1.4, { Transparency = 1, Color = P.blue }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(h, 1.6)
end

-- Tàn lửa bay lên chậm sau cú nổ lớn
local function lingerEmbers(pos, radius, dur)
	task.spawn(function()
		local tEnd = os.clock() + dur
		while os.clock() < tEnd do
			local a, r = rnd(0, math.pi * 2), math.sqrt(math.random()) * radius
			burst(pos + Vector3.new(math.cos(a) * r, 1, math.sin(a) * r), {
				count = lite() and 2 or 4, speed = 14, life = 2.2, size = 1.6, spread = 30,
				c0 = P.white, c1 = P.cyan, grav = 9, drag = 1,
			})
			task.wait(0.08)
		end
	end)
end

-- Dư quang: ánh sáng nền tắt dần (PointLight tối đa Range 60)
local function afterglow(pos, dur)
	local p = anchor(pos + Vector3.new(0, 6, 0))
	local l = Instance.new("PointLight")
	l.Color = P.cyan
	l.Brightness = 14
	l.Range = 60
	l.Shadows = false
	l.Parent = p
	tw(l, dur, { Brightness = 0 }, Enum.EasingStyle.Quad)
	Debris:AddItem(p, dur + 0.3)
end

-- Xoáy năng lượng: các dải sáng xoắn ốc thu nhỏ dần quanh đại kiếm
local function energyHelix(centerFn, t0, t1, r0, r1, height, count, color, dirSign)
	count = lite() and math.max(2, math.ceil(count / 2)) or count
	dirSign = dirSign or 1
	local orbs = {}
	for i = 1, count do
		local part = newPart({ Transparency = 1, Size = Vector3.one * 0.2 })
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position = Vector3.new(0, 9, 0)
		a1.Position = Vector3.new(0, -9, 0)
		a0.Parent, a1.Parent = part, part
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Lifetime = 0.8
		tr.MinLength = 0.05
		tr.FaceCamera = true
		tr.LightEmission = 1
		tr.LightInfluence = 0
		tr.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, P.white),
			ColorSequenceKeypoint.new(0.4, color),
			ColorSequenceKeypoint.new(1, P.blue),
		})
		tr.Transparency = NumberSequence.new({ kp(0, 0.25), kp(1, 1) })
		tr.WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0) })
		if TX.streak then
			tr.Texture = TX.streak
			tr.TextureMode = Enum.TextureMode.Stretch
		end
		tr.Parent = part
		orbs[i] = { part = part, tr = tr, ph = (i / count) * math.pi * 2, y = ((i - 0.5) / count - 0.5) * 2 * height }
	end
	task.spawn(function()
		waitUntil(t0)
		while os.clock() < t1 do
			local now = os.clock()
			local el = now - t0
			local k = smooth(el / (t1 - t0))
			local c = centerFn()
			local r = r0 + (r1 - r0) * k
			for _, o in ipairs(orbs) do
				local ang = o.ph + dirSign * el * (2 + 6 * k)
				local y = o.y + math.sin(el * 1.5 + o.ph) * height * 0.15
				o.part.Position = c + Vector3.new(math.cos(ang) * r, y, math.sin(ang) * r)
			end
			RunService.RenderStepped:Wait()
		end
		for _, o in ipairs(orbs) do
			o.tr.Enabled = false
			Debris:AddItem(o.part, 1)
		end
	end)
end

----------------------------------------------------------------
-- v11: VFX phong cách RPG (sóng cầu nổ, vòng sóng đứng, quả cầu tụ năng lượng, phun trào cột sáng, khung hình va chạm)
----------------------------------------------------------------
-- Sóng cầu nổ: vỏ ForceField + lõi neon nở nhanh rồi tan (soft = chỉ dùng neon cho hiệu ứng nhỏ)
local function domeWave(pos, diam, color, dur, soft)
	local function sph(mat, col, trans, s0)
		return newPart({ Shape = Enum.PartType.Ball, Material = mat, Color = col, Transparency = trans, Size = Vector3.one * s0, CFrame = CFrame.new(pos) })
	end
	local outer = sph(soft and Enum.Material.Neon or Enum.Material.ForceField, color, soft and 0.6 or 0.15, diam * 0.1)
	local inner = sph(Enum.Material.Neon, P.white, 0.4, diam * 0.08)
	tw(outer, dur, { Size = Vector3.one * diam }, Enum.EasingStyle.Quint)
	tw(outer, dur, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tw(inner, dur * 0.7, { Size = Vector3.one * diam * 0.7 }, Enum.EasingStyle.Quart)
	tw(inner, dur * 0.7, { Transparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
	Debris:AddItem(outer, dur + 0.15)
	Debris:AddItem(inner, dur + 0.15)
end

-- Vòng sóng theo CFrame bất kỳ (trục Y của CFrame là pháp tuyến): dùng cho vòng đứng/cổng ánh sáng
local function ringCF(cf, diam, color, dur, rev)
	local s0, s1 = diam * 0.15, diam
	if rev then s0, s1 = diam, diam * 0.1 end
	local part = newPart({ Transparency = 1, Size = Vector3.new(s0, 0.2, s0), CFrame = cf })
	local items = {}
	for _, face in ipairs({ Enum.NormalId.Top, Enum.NormalId.Bottom }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(256, 256)
		sg.LightInfluence = 0
		sg.Brightness = 4
		sg.Parent = part
		local function layer(col, s, trans, th)
			if TX.ring then
				local l = Instance.new("ImageLabel")
				l.AnchorPoint = Vector2.new(0.5, 0.5)
				l.Position = UDim2.fromScale(0.5, 0.5)
				l.Size = UDim2.fromScale(s, s)
				l.BackgroundTransparency = 1
				l.Image = TX.ring
				l.ImageColor3 = col
				l.ImageTransparency = trans
				l.Parent = sg
				table.insert(items, { l, "ImageTransparency" })
			else
				local f = Instance.new("Frame")
				f.AnchorPoint = Vector2.new(0.5, 0.5)
				f.Position = UDim2.fromScale(0.5, 0.5)
				f.Size = UDim2.fromScale(0.8 * s, 0.8 * s)
				f.BackgroundTransparency = 1
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(1, 0)
				c.Parent = f
				local st = Instance.new("UIStroke")
				st.Thickness = th
				st.Transparency = trans
				st.Color = col
				st.Parent = f
				f.Parent = sg
				table.insert(items, { st, "Transparency" })
			end
		end
		layer(color, 1, 0.1, 12)
		layer(P.white, 0.93, 0.3, 4)
	end
	tw(part, dur, { Size = Vector3.new(s1, 0.2, s1) }, Enum.EasingStyle.Quint)
	for _, it in ipairs(items) do
		tw(it[1], dur, { [it[2]] = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	Debris:AddItem(part, dur + 0.05)
end

-- Vòng sóng nổ trên màn hình (cảm giác xung kích đập vào camera)
local function screenRing(color, dur)
	local vp = Camera.ViewportSize
	local m = math.max(vp.X, vp.Y)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(m * 0.1, m * 0.1)
	f.BackgroundTransparency = 1
	f.ZIndex = 2
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = f
	local st = Instance.new("UIStroke")
	st.Thickness = 16
	st.Color = color
	st.Transparency = 0.1
	st.Parent = f
	f.Parent = screenGui
	tw(f, dur, { Size = UDim2.fromOffset(m * 2.3, m * 2.3) }, Enum.EasingStyle.Quint)
	tw(st, dur, { Transparency = 1, Thickness = 2 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(f, dur + 0.1)
end

-- Khung hình va chạm kiểu manga: đen -> trắng -> tan
local function impactFrame()
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BorderSizePixel = 0
	f.ZIndex = 4
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 0.15
	f.Parent = screenGui
	task.delay(0.06, function()
		f.BackgroundColor3 = P.white
		f.BackgroundTransparency = 0.05
	end)
	task.delay(0.12, function()
		tw(f, 0.35, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	end)
	Debris:AddItem(f, 0.7)
end

-- Phun trào: cột sáng + sóng + bụi + tia lửa bùng lên rải rác quanh điểm đánh
local function eruptions(pos, radius, n, delay0)
	for i = 1, n do
		task.delay(delay0 + (i / n) * 0.9, function()
			local a, r = rnd(0, math.pi * 2), radius * rnd(0.2, 1)
			local x, z = pos.X + math.cos(a) * r, pos.Z + math.sin(a) * r
			local g = Vector3.new(x, groundAt(x, z, pos.Y), z)
			column(g, rnd(160, 360), rnd(5, 10), (i % 2 == 0) and P.white or P.cyan, 0.9)
			shockRing(g + Vector3.new(0, 0.5, 0), 70, P.cyan, 0.4, 4)
			groundDust(g, 22, 1, 5)
			burst(g + Vector3.new(0, 2, 0), { count = 18, speed = 90, life = 0.6, size = 3, spread = 40, c0 = P.white, c1 = P.teal, grav = -50 })
		end)
	end
end

-- Quả cầu tụ năng lượng: lõi neon + vỏ ForceField xoay + quầng mờ, nở to dần rồi nổ bung
local function chargeOrb(centerFn, t0, t1, maxD, color)
	task.spawn(function()
		waitUntil(t0)
		local function sph(mat, col, trans)
			return newPart({ Shape = Enum.PartType.Ball, Material = mat, Color = col, Transparency = trans, Size = Vector3.one })
		end
		local core = sph(Enum.Material.Neon, P.white, 0.15)
		local shell = sph(Enum.Material.ForceField, color, 0.2)
		local halo = sph(Enum.Material.Neon, color, 0.8)
		local spin = 0
		while os.clock() < t1 do
			local el = os.clock() - t0
			local k = smooth(el / (t1 - t0))
			local pl = 1 + math.sin(el * 18) * 0.05 * (0.5 + k)
			local c = centerFn()
			spin += 0.06
			core.Size = Vector3.one * (maxD * 0.5 * k * pl + 1)
			core.Position = c
			shell.Size = Vector3.one * (maxD * k * pl + 2)
			shell.CFrame = CFrame.new(c) * CFrame.Angles(0, spin, spin * 0.5)
			halo.Size = Vector3.one * (maxD * 1.5 * k + 2)
			halo.Position = c
			RunService.RenderStepped:Wait()
		end
		tw(core, 0.3, { Size = Vector3.one * maxD * 1.3, Transparency = 1 }, Enum.EasingStyle.Quint)
		tw(shell, 0.4, { Size = Vector3.one * maxD * 2.6, Transparency = 1 }, Enum.EasingStyle.Quint)
		tw(halo, 0.5, { Size = Vector3.one * maxD * 3.2, Transparency = 1 }, Enum.EasingStyle.Quint)
		Debris:AddItem(core, 0.6)
		Debris:AddItem(shell, 0.6)
		Debris:AddItem(halo, 0.6)
	end)
end

local function impactSmall(pos, idx)
	burst(pos + Vector3.new(0, 1.2, 0), { count = 10, speed = 70, life = 0.45, size = 3, spread = 60, c0 = P.white, c1 = P.cyan, grav = -40 })
	if not lite() then glow(pos + Vector3.new(0, 4, 0), 18, P.white, 0.25, { s0 = 0.25 }) end
	pcall(function()
		groundDust(pos, 16, 1, lite() and 5 or 7)
		shockRing(pos + Vector3.new(0, 0.4, 0), 46, P.cyan, 0.45, 4)
		if not lite() then
			domeWave(pos + Vector3.new(0, 1, 0), 34, ((idx or 0) % 2 == 0) and P.teal or P.cyan, 0.35, true)
			rocks(pos, 4, 55, 3)
			column(pos, 34, 1.3, ((idx or 0) % 2 == 0) and P.teal or P.cyan, 0.5)
			burst(pos + Vector3.new(0, 2, 0), { count = 5, speed = 12, life = 1.6, size = 1.4, spread = 35, c0 = P.white, c1 = P.teal, grav = 8, drag = 1 })
		end
	end)
	if (Camera.CFrame.Position - pos).Magnitude < 600 then shakeCamera(0.22, 0.1) end
end

local function megaImpact(pos, ctx)
	local function up(y) return pos + Vector3.new(0, y, 0) end
	screenFlash(0.6, 0.6)
	pulse(ctx.blur, { Size = 24 }, { Size = 0 }, 0.05, 0.65)
	pulse(Lighting, { ExposureCompensation = ctx.exp0 + 1.3 }, { ExposureCompensation = ctx.exp0 - 0.4 }, 0.05, 0.85)
	pulse(ctx.bloom, { Intensity = 2.8 }, { Intensity = 1 }, 0.05, 0.85)
	pulse(ctx.cc, { Brightness = 0.2, Contrast = 0.75, Saturation = -0.9 }, { Brightness = -0.04, Contrast = 0.08, Saturation = 0.25 }, 0.025, 0.6)
	speedLines(0.55)
	shakeCamera(4, 0.9)
	pulse(Camera, { FieldOfView = ctx.fov + 16 }, { FieldOfView = ctx.fov + 5 }, 0.06, 0.8, Enum.EasingStyle.Sine)

	-- thay quả cầu / dome cứng bằng quầng sáng mềm
	glow(up(40), 560, P.white, 0.6, { streak = true, s0 = 0.15 })
	glow(up(25), 900, P.teal, 0.9, { s0 = 0.1 })

	local nb = math.floor(10 * P.bolts + 0.5)
	for i = 1, nb do
		local a = (i / nb) * math.pi * 2 + rnd(-0.2, 0.2)
		local r = rnd(120, 360)
		lightning(up(500), pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), (i % 2 == 0) and P.white or P.cyan, rnd(8, 14), 10)
	end

	local p = up(1)
	burst(p, { count = 150, speed = 300, life = 0.9, size = 7, spread = 70, c0 = P.white, c1 = P.cyan, grav = -60 })

	for i = 1, 3 do
		task.delay(0.22 * i, function()
			shakeCamera(3 - i * 0.6, 0.35)
			screenFlash(0.22, 0.25)
			glow(up(20), 300 + i * 120, (i % 2 == 0) and P.teal or P.white, 0.45, { s0 = 0.3 })
			burst(up(2), { count = 60, speed = 200, life = 0.7, size = 5, spread = 75, grav = -60 })
		end)
	end

	-- v10: va chạm mặt đất nhiều lớp
	pcall(function()
		groundDust(pos, 230, 1.6, lite() and 12 or 24)
		rocks(pos, 46, 190, 40)
		scorch(pos, 260, 9)
		cracks(pos, lite() and 10 or 18, 230)
		for i = 0, 3 do
			task.delay(i * 0.12, function()
				shockRing(up(0.5), 420 + i * 170, (i % 2 == 0) and P.white or P.teal, 0.8 + i * 0.1, 14 - i * 2)
			end)
		end
		column(pos, 900, 34, P.white, 1.4)
		column(pos, 900, 70, P.teal, 1.8)
		afterglow(pos, 3.5)
		lingerEmbers(pos, 200, 7)

		-- v11
		impactFrame()
		screenRing(P.white, 0.9)
		task.delay(0.18, function() screenRing(P.cyan, 1.2) end)
		domeWave(up(0), 760, P.white, 1.0)
		domeWave(up(0), 520, P.teal, 1.25)
		for i = 0, 7 do
			task.delay(i * 0.05, function()
				shockRing(up(10 + i * 30), 300 - i * 20, (i % 2 == 0) and P.cyan or P.white, 0.6, 7)
			end)
		end
		eruptions(pos, 220, lite() and 7 or 14, 0.25)
	end)
end

----------------------------------------------------------------
-- M1: kiếm khí lưỡi liềm (cong, thon hai đầu, gợn sin) + combo 3 hit
----------------------------------------------------------------
local function crescentOld(root, o)
	local n = 14
	local span = 1.2
	local R = 5.5 * o.size
	local holder = newPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = root.CFrame * CFrame.new(0, 0.6, -3) })
	local ca, sa = math.cos(o.tilt), math.sin(o.tilt)
	local atts, base, wid = {}, {}, {}
	for i = 0, n do
		local th = -span + 2 * span * i / n
		local x = R * math.sin(th)
		local z = -R * (math.cos(th) - math.cos(span))
		local pos = Vector3.new(x * ca, x * sa, z)
		local a = Instance.new("Attachment")
		a.Position = pos
		a.Parent = holder
		atts[i] = a
		base[i] = pos
		wid[i] = o.size * 1.5 * math.max(math.cos(th / span * math.pi / 2), 0) ^ 0.8
	end
	local beams = {}
	for _, L in ipairs({ { 1, 0.45, o.c1 }, { 0.4, 0.05, P.white } }) do
		for i = 0, n - 1 do
			local b = Instance.new("Beam")
			b.Attachment0 = atts[i]
			b.Attachment1 = atts[i + 1]
			b.Color = ColorSequence.new(L[3])
			b.Transparency = NumberSequence.new(L[2])
			b.LightEmission = 1
			b.LightInfluence = 0
			b.FaceCamera = true
			b.Segments = 1
			b.Width0 = 0
			b.Width1 = 0
			b.Parent = holder
			table.insert(beams, { b = b, w0 = wid[i] * L[1], w1 = wid[i + 1] * L[1] })
		end
	end
	burst(holder.CFrame:PointToWorldSpace(base[0]), { count = 5, speed = 25, life = 0.3, size = 1.6, c0 = P.white, c1 = o.c1 })
	burst(holder.CFrame:PointToWorldSpace(base[n]), { count = 5, speed = 25, life = 0.3, size = 1.6, c0 = P.white, c1 = o.c1 })

	task.spawn(function()
		local startCF = holder.CFrame
		animate(o.life, function(a)
			local e = 1 - (1 - a) ^ 3
			holder.CFrame = startCF * CFrame.new(0, 0, -o.dist * e)
			local grow = 1 + 0.55 * e
			for i = 0, n do atts[i].Position = base[i] * Vector3.new(grow, grow, 1) end
			local pop = smooth(a * 8)
			local fade = (1 - a) ^ 1.3
			for j, bm in ipairs(beams) do
				local k = pop * fade * (1 + 0.18 * math.sin(a * 18 + j * 0.9))
				bm.b.Width0 = bm.w0 * k
				bm.b.Width1 = bm.w1 * k
			end
		end)
		holder:Destroy()
	end)
end

-- Nét chém tô cọ: 1 mặt phẳng ảnh nằm trong mặt phẳng cung chém, được "vẽ" từ trái sang phải
local function crescent(root, o)
	if not TX.slash then return crescentOld(root, o) end
	local rcf = root.CFrame
	local f = rcf.LookVector
	local l = rcf.RightVector * math.cos(o.tilt) + rcf.UpVector * math.sin(o.tilt)
	local W = 11 * o.size
	local D = W * 0.5
	local origin = (rcf * CFrame.new(0, 0.6, -3)).Position + f * (D * 0.4)
	local baseCF = CFrame.fromMatrix(origin, l, f) -- trục Y của ảnh = hướng chém, bụng cung hướng về phía trước
	local part = newPart({ Transparency = 1, Size = Vector3.new(W * 0.7, D * 0.7, 0.05), CFrame = baseCF })
	local labels, grads = {}, {}
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(256, 128)
		sg.LightInfluence = 0
		sg.Brightness = 4
		sg.Parent = part
		local function layer(tex, col)
			local lb = Instance.new("ImageLabel")
			lb.Size = UDim2.fromScale(1, 1)
			lb.BackgroundTransparency = 1
			lb.Image = tex
			lb.ImageColor3 = col
			lb.Parent = sg
			local g = Instance.new("UIGradient")
			g.Transparency = NumberSequence.new({ kp(0, 0), kp(0.42, 0), kp(0.58, 1), kp(1, 1) })
			g.Offset = Vector2.new(-0.6, 0)
			g.Parent = lb
			table.insert(labels, lb)
			table.insert(grads, g)
		end
		layer(TX.slash, o.c1)
		layer(TX.slashCore, P.white)
	end
	burst(origin, { count = 6, speed = 30, life = 0.35, size = 2, spread = 70, c0 = P.white, c1 = o.c1, grav = -6 })
	burst(origin, { count = 3, smoke = true, size = 9, life = 0.7, speed = 14, spread = 60, c0 = P.mint, c1 = o.c1, grav = 2 })
	Debris:AddItem(part, o.life + 0.4)
	task.spawn(function()
		animate(o.life, function(a)
			local e = 1 - (1 - a) ^ 3
			local s = 0.7 + 0.8 * e
			part.CFrame = baseCF + f * (o.dist * e)
			part.Size = Vector3.new(W * s, D * s, 0.05)
			local gx = -0.6 + 1.2 * smooth(a / 0.4)
			for _, g in ipairs(grads) do g.Offset = Vector2.new(gx, 0) end
			local fade = smooth((a - 0.45) / 0.55)
			for _, lb in ipairs(labels) do lb.ImageTransparency = fade end
		end)
		part:Destroy()
	end)
end

-- Combo múa kiếm: 5 đòn vòng cung rộng xen kẽ (trái/phải/chéo/dưới lên), càng về sau cung càng rộng,
-- "arcs" = số vệt chém phụ bắn thêm quanh đòn chính (tạo cảm giác xoay tròn nhiều lớp), chốt hạ xoay full vòng.
-- Bóng mờ lưỡi kiếm: chụp lại vệt kiếm tại các thời điểm trong lúc vung, tạo cảm giác múa nhiều vòng cung chồng nhau
local function ghostBlade(posA, posB, color)
	local p = newPart({ Transparency = 1, Size = Vector3.one * 0.1, CFrame = CFrame.new((posA + posB) / 2) })
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.WorldPosition, a1.WorldPosition = posA, posB
	a0.Parent, a1.Parent = p, p
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Width0, b.Width1 = 0.85, 0.05
	b.Color = ColorSequence.new(color)
	b.Transparency = NumberSequence.new(0.4)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Segments = 1
	b.Parent = p
	tw(b, 0.22, { Transparency = NumberSequence.new(1) })
	Debris:AddItem(p, 0.3)
end

local COMBO = {
	{ tilt = math.rad(-46), size = 1.0, dist = 46, life = 0.38, anim = "Slash", busy = 0.34, arcs = 1 },
	{ tilt = math.rad(52), size = 1.05, dist = 50, life = 0.38, anim = "Slash", busy = 0.34, arcs = 1 },
	{ tilt = math.rad(-78), size = 1.15, dist = 54, life = 0.4, anim = "Lunge", busy = 0.38, arcs = 2 },
	{ tilt = math.rad(80), size = 1.25, dist = 58, life = 0.42, anim = "Slash", busy = 0.4, arcs = 3 },
	{ tilt = math.rad(90), size = 1.65, dist = 68, life = 0.52, anim = "Lunge", busy = 0.66, finisher = true, arcs = 7 },
}

local SWORDS = {
	{ name = "Thanh Phong Kiếm", blade = "cyan", accent = "teal", len = 4.2, wide = 1.0 },
	{ name = "Ngọc Hàn Kiếm", blade = "teal", accent = "white", len = 4.8, wide = 1.1 },
	{ name = "Lam Thiên Kiếm", blade = "blue", accent = "cyan", len = 5.6, wide = 1.3 },
	{ name = "Bạch Long Kiếm", blade = "mint", accent = "white", len = 6.4, wide = 1.6 },
}

local function buildTool(cfg)
	local L, W = cfg.len, cfg.wide
	local blade, accent = P[cfg.blade], P[cfg.accent]

	local tool = Instance.new("Tool")
	tool.Name = cfg.name
	tool.ToolTip = cfg.name .. " · " .. P.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, 0, 0) * GRIP_ROT
	tool:SetAttribute("VanKiem", true)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 1.7, 0.3)
	handle.Color = Color3.fromRGB(14, 20, 38)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CastShadow = false
	handle.Massless = true
	handle.Parent = tool

	local function mk(size, y, color, trans, shape, rot)
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Transparency = trans or 0
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Massless = true
		if shape then p.Shape = shape end
		local w = Instance.new("Weld")
		w.Part0 = handle
		w.Part1 = p
		w.C0 = CFrame.new(0, y, 0) * (rot or CFrame.new())
		w.Parent = p
		p.Parent = tool
		return p
	end

	local function addT(size, cf, color, mat, shape)
		local p = mk(size, 0, color, 0, shape, cf)
		p.Material = mat
		return p
	end
	local core = mk(Vector3.new(0.08, L, 0.08), 1.1 + L / 2, P.white)
	swordParts(addT, 1.1, L, 0.6 * W, blade, accent, { cyl = false, y0 = 0.8, y1 = -0.75 })
	bladeSpark(core, blade, lite() and 3 or 7)

	local beams = bladeFX(core, -L / 2, L / 2 + 0.25, 0.8 * W, blade, 2)

	local function att(y)
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, y, 0)
		a.Parent = core
		return a
	end
	local function mkTrail(a0, a1, life, trans0)
		local t = Instance.new("Trail")
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.Lifetime = life
		t.MinLength = 0.05
		t.FaceCamera = true
		t.LightEmission = 1
		t.LightInfluence = 0
		t.Enabled = false
		t.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, P.white),
			ColorSequenceKeypoint.new(0.4, blade),
			ColorSequenceKeypoint.new(1, P.blue),
		})
		t.Transparency = NumberSequence.new({ kp(0, trans0), kp(1, 1) })
		t.WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0.1) })
		if TX.streak then
			t.Texture = TX.streak
			t.TextureMode = Enum.TextureMode.Stretch
		end
		t.Parent = core
		return t
	end
	local trailA = mkTrail(att(L / 2 - 0.1), att(-L / 2 + 0.3), 0.3, 0.1)
	local trailB = mkTrail(att(L / 2), att(L / 2 - 1.2), 0.45, 0.35)

	local light = Instance.new("PointLight")
	light.Color = blade
	light.Brightness = 1.5
	light.Range = 12
	light.Parent = core

	local function emitter(rate)
		local e = Instance.new("ParticleEmitter")
		e.Texture = TEX_SPARK
		e.Color = ColorSequence.new(P.white, blade)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ kp(0, 0.45), kp(1, 0) })
		e.Lifetime = NumberRange.new(0.4, 0.8)
		e.Speed = NumberRange.new(1, 4)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rate = rate
		e.Parent = core
		return e
	end
	emitter(4)
	local burstE = emitter(0)
	burstE.Speed = NumberRange.new(8, 18)

	tool.Equipped:Connect(function()
		for _, p in ipairs(tool:GetChildren()) do
			if p:IsA("BasePart") and p ~= handle then
				local o = p.Transparency
				p.Transparency = 1
				tw(p, 0.3, { Transparency = o })
			end
		end
		for _, b in ipairs(beams) do
			local w0, w1 = b.Width0, b.Width1
			b.Width0, b.Width1 = 0, 0
			tw(b, 0.4, { Width0 = w0, Width1 = w1 }, Enum.EasingStyle.Sine)
		end
		burstE:Emit(25)
	end)

	local busy, queued, busyUntil, trailTok = false, false, 0, 0
	local comboI, lastHit = 0, 0
	local attack
	attack = function()
		busy = true
		queued = false
		local char = tool.Parent
		local root = char and char:FindFirstChild("HumanoidRootPart")

		local now = os.clock()
		if now - lastHit > 1.1 then comboI = 0 end
		comboI = comboI % #COMBO + 1
		lastHit = now
		local step = COMBO[comboI]
		busyUntil = os.clock() + step.busy

		local anim = Instance.new("StringValue") -- Animate mặc định chạy animation chém
		anim.Name = "toolanim"
		anim.Value = step.anim
		anim.Parent = tool

		trailA.Enabled = true
		trailB.Enabled = true
		burstE:Emit(12)

		-- vung kiếm để lại bóng mờ dọc quỹ đạo, càng về sau combo càng nhiều lớp
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < step.busy and core.Parent do
				local cf = core.CFrame
				ghostBlade(cf:PointToWorldSpace(Vector3.new(0, L / 2 + 0.2, 0)), cf:PointToWorldSpace(Vector3.new(0, -L / 2 - 0.2, 0)), blade)
				task.wait(lite() and 0.08 or 0.04)
			end
		end)

		if root then
			crescent(root, { tilt = step.tilt, size = step.size * W ^ 0.4, dist = step.dist, life = step.life, c1 = blade })
			burst(root.Position + root.CFrame.LookVector * 5, { count = 10, speed = 45, life = 0.35, size = 1.6, spread = 60, c1 = blade, grav = -20 })

			-- vòng cung phụ xoè ra quanh đòn chính -> cảm giác múa kiếm xoay vòng nhiều lớp
			if step.arcs and step.arcs > 0 then
				local span = step.finisher and (math.pi * 2) or math.rad(26)
				for k = 1, step.arcs do
					task.delay(k * 0.045, function()
						if root.Parent then
							crescent(root, {
								tilt = step.tilt + (k / step.arcs) * span,
								size = step.size * W ^ 0.4 * 0.82,
								dist = step.dist * 0.78,
								life = step.life * 0.8,
								c1 = blade,
							})
						end
					end)
				end
			end
			if step.finisher then
				shakeCamera(1.1, 0.25)
				speedLines(0.2, blade)
			end
		end

		trailTok += 1
		local myTok = trailTok
		task.delay(0.38, function()
			if trailTok ~= myTok then return end -- đòn kế đã bật trail lại, đừng tắt giữa chừng
			trailA.Enabled = false
			trailB.Enabled = false
		end)
		task.wait(step.busy)
		busy = false
		if queued and tool.Parent == player.Character then attack() end
	end

	tool.Activated:Connect(function()
		if busy then
			-- bấm sớm trong 0.2s cuối của đòn hiện tại -> xếp hàng, đòn sau nối liền mạch
			if os.clock() > busyUntil - 0.2 then queued = true end
			return
		end
		attack()
	end)

	return tool
end

give = function()
	local bp = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack")
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local held
	for _, c in ipairs(bp:GetChildren()) do
		if c:GetAttribute("VanKiem") then c:Destroy() end
	end
	if char then
		for _, c in ipairs(char:GetChildren()) do
			if c:IsA("Tool") and c:GetAttribute("VanKiem") then
				held = c.Name
				c:Destroy()
			end
		end
	end
	local reequip
	for _, cfg in ipairs(SWORDS) do
		local t = buildTool(cfg)
		t.Parent = bp
		if held == cfg.name then reequip = t end
	end
	if reequip and hum then
		task.defer(function() hum:EquipTool(reequip) end)
	end
end

----------------------------------------------------------------
-- CACHE MẪU KIẾM (dựng sẵn theo skin -> lúc cast không bị khựng)
----------------------------------------------------------------
local tplCache = { idx = 0 }
local function getTemplates()
	if tplCache.idx ~= skinIdx then
		if tplCache.list then
			for _, m in ipairs(tplCache.list) do m:Destroy() end
			tplCache.giant:Destroy()
		end
		tplCache.list = { buildSword(P.cyan, P.teal), buildSword(P.teal, P.white), buildSword(P.blue, P.cyan) }
		tplCache.giant = buildSword(P.cyan, P.white, true)
		tplCache.idx = skinIdx
	end
	return tplCache.list, tplCache.giant
end

----------------------------------------------------------------
-- VÒNG NHỎ (mỗi vòng = 1 thanh kiếm): nhẹ, chỉ viền + rune, không CanvasGroup
----------------------------------------------------------------
local function buildMini(d, ca, cb)
	local part = newPart({ Transparency = 1, Size = Vector3.new(0.5, 0.2, 0.5) })
	for _, side in ipairs({ Enum.NormalId.Top, Enum.NormalId.Bottom }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = side
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(256, 256)
		sg.LightInfluence = 0
		sg.Brightness = 3
		sg.Parent = part
		local function ring(sc, thick, col, rot, round)
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = UDim2.fromScale(sc, sc)
			f.Rotation = rot or 0
			f.BackgroundTransparency = 1
			f.BorderSizePixel = 0
			if round then
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(1, 0)
				c.Parent = f
			end
			local st = Instance.new("UIStroke")
			st.Thickness = thick
			st.Color = col
			st.Parent = f
			f.Parent = sg
		end
		ring(0.96, 10, ca, 0, true)
		ring(0.72, 5, P.white, 0, true)
		ring(0.48, 6, cb, 0, false)
		ring(0.48, 6, cb, 45, false)
		local core = Instance.new("Frame")
		core.AnchorPoint = Vector2.new(0.5, 0.5)
		core.Position = UDim2.fromScale(0.5, 0.5)
		core.Size = UDim2.fromScale(0.12, 0.12)
		core.BackgroundColor3 = P.white
		core.BorderSizePixel = 0
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(1, 0)
		cr.Parent = core
		core.Parent = sg
	end
	return part
end

local function miniIn(mc)
	tw(mc.part, 0.5, { Size = Vector3.new(mc.d, 0.2, mc.d) }, Enum.EasingStyle.Back)
end

local function miniOut(mc, minis)
	minis[mc] = nil
	tw(mc.part, 0.35, { Size = Vector3.new(0.5, 0.2, 0.5) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(mc.part, 0.45)
end

----------------------------------------------------------------
-- AURA NGƯỜI CHƠI: viền sáng thở nhịp + khí linh bốc lên + kiếm quang xoay quanh người
----------------------------------------------------------------
local function playerAura(char, root, tpls)
	local t0 = os.clock()
	local tClose
	local power, pwS = 1, 1
	local ang = 0
	local weak = lite()
	local nextRing, nextBurst = t0 + 1.6, t0 + 0.8

	local hl = Instance.new("Highlight")
	hl.FillColor = P.cyan
	hl.OutlineColor = P.white
	hl.FillTransparency = 1
	hl.OutlineTransparency = 1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = char

	local light = Instance.new("PointLight")
	light.Color = P.cyan
	light.Range = 18
	light.Brightness = 0
	light.Parent = root

	-- khí linh bốc lên quanh thân
	local mist = Instance.new("ParticleEmitter")
	mist.Texture = TX.glow or TEX_SPARK
	mist.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, P.white),
		ColorSequenceKeypoint.new(0.4, P.teal),
		ColorSequenceKeypoint.new(1, P.blue),
	})
	mist.LightEmission = 1
	mist.LightInfluence = 0
	mist.Size = NumberSequence.new({ kp(0, 2.4), kp(0.4, 3), kp(1, 0) })
	mist.Transparency = NumberSequence.new({ kp(0, 1), kp(0.2, 0.6), kp(0.7, 0.82), kp(1, 1) })
	mist.Lifetime = NumberRange.new(0.9, 1.5)
	mist.Speed = NumberRange.new(1.5, 4)
	mist.SpreadAngle = Vector2.new(12, 12)
	mist.Acceleration = Vector3.new(0, 7, 0)
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-40, 40)
	mist.Rate = 0
	mist.Parent = root

	-- đốm sáng nhỏ bay lên
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = TEX_SPARK
	sparks.Color = ColorSequence.new(P.white, P.cyan)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Size = NumberSequence.new({ kp(0, 0.55), kp(1, 0) })
	sparks.Transparency = NumberSequence.new({ kp(0, 0.1), kp(0.7, 0.3), kp(1, 1) })
	sparks.Lifetime = NumberRange.new(0.9, 1.6)
	sparks.Speed = NumberRange.new(4, 9)
	sparks.SpreadAngle = Vector2.new(35, 35)
	sparks.Acceleration = Vector3.new(0, 4, 0)
	sparks.Rate = 0
	sparks.Parent = root

	-- v12: ngọn khí bốc quanh thân (phát trong khối hộp quanh người)
	local ap = newPart({ Transparency = 1, Size = Vector3.new(3.6, 5.5, 3.6), CFrame = root.CFrame })
	local flame = Instance.new("ParticleEmitter")
	flame.Texture = TX.glow or TEX_SPARK
	flame.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, P.white),
		ColorSequenceKeypoint.new(0.25, P.mint),
		ColorSequenceKeypoint.new(0.6, P.cyan),
		ColorSequenceKeypoint.new(1, P.blue),
	})
	flame.LightEmission = 1
	flame.LightInfluence = 0
	flame.Size = NumberSequence.new({ kp(0, 0.4), kp(0.25, 2.8), kp(1, 0) })
	flame.Transparency = NumberSequence.new({ kp(0, 1), kp(0.15, 0.45), kp(0.7, 0.7), kp(1, 1) })
	flame.Lifetime = NumberRange.new(0.8, 1.4)
	flame.Speed = NumberRange.new(5, 11)
	flame.SpreadAngle = Vector2.new(6, 6)
	flame.Acceleration = Vector3.new(0, 6, 0)
	flame.Drag = 1
	flame.Rotation = NumberRange.new(0, 360)
	flame.RotSpeed = NumberRange.new(-70, 70)
	flame.Rate = 0
	flame.Parent = ap

	-- vỏ năng lượng thở nhịp quanh người
	local shell = newPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = P.cyan, Transparency = 1, Size = Vector3.one * 8, CFrame = root.CFrame })

	-- trận đồ quay dưới chân
	local floor = newPart({ Transparency = 1, Size = Vector3.new(16, 0.2, 16), CFrame = root.CFrame })
	local fsg = Instance.new("SurfaceGui")
	fsg.Face = Enum.NormalId.Top
	fsg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	fsg.CanvasSize = Vector2.new(256, 256)
	fsg.LightInfluence = 0
	fsg.Brightness = 4
	fsg.Parent = floor
	local floorL = {}
	for _, d in ipairs({
		{ kind = "ring", s = 1, col = P.cyan, base = 0.25, spd = 25, th = 8 },
		{ kind = "ring", s = 0.72, col = P.white, base = 0.45, spd = -40, th = 3 },
		{ kind = "glow", s = 0.95, col = P.cyan, base = 0.7, spd = 0 },
	}) do
		local obj, set
		if d.kind == "ring" and TX.ring then
			obj = Instance.new("ImageLabel")
			obj.Image = TX.ring
			obj.ImageColor3 = d.col
			set = function(t) obj.ImageTransparency = t end
		elseif d.kind == "glow" and TX.glow then
			obj = Instance.new("ImageLabel")
			obj.Image = TX.glow
			obj.ImageColor3 = d.col
			set = function(t) obj.ImageTransparency = t end
		elseif d.kind == "ring" then
			obj = Instance.new("Frame")
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = obj
			local st = Instance.new("UIStroke")
			st.Thickness = d.th
			st.Color = d.col
			st.Parent = obj
			set = function(t) st.Transparency = t end
		end
		if obj then
			obj.AnchorPoint = Vector2.new(0.5, 0.5)
			obj.Position = UDim2.fromScale(0.5, 0.5)
			obj.Size = UDim2.fromScale(d.s * (obj:IsA("Frame") and 0.8 or 1), d.s * (obj:IsA("Frame") and 0.8 or 1))
			obj.BackgroundTransparency = 1
			obj.Parent = fsg
			set(1)
			table.insert(floorL, { obj = obj, set = set, base = d.base, spd = d.spd })
		end
	end
	local gY = groundAt(root.Position.X, root.Position.Z, root.Position.Y)
	local nextGround, nextRise = 0, t0 + 1.2

	-- dải sáng xoáy quanh thân
	local orbs = {}
	for i = 1, (weak and 2 or 3) do
		local part = newPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = root.CFrame })
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position = Vector3.new(0, 1.1, 0)
		a1.Position = Vector3.new(0, -1.1, 0)
		a0.Parent, a1.Parent = part, part
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Lifetime = 0.55
		tr.MinLength = 0.05
		tr.FaceCamera = true
		tr.LightEmission = 1
		tr.LightInfluence = 0
		tr.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, P.white),
			ColorSequenceKeypoint.new(0.4, P.cyan),
			ColorSequenceKeypoint.new(1, P.blue),
		})
		tr.Transparency = NumberSequence.new({ kp(0, 0.2), kp(1, 1) })
		tr.WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0) })
		if TX.streak then
			tr.Texture = TX.streak
			tr.TextureMode = Enum.TextureMode.Stretch
		end
		tr.Parent = part
		orbs[i] = { part = part, tr = tr, ph = (i / 3) * math.pi * 2 }
	end

	-- cột sáng xuyên trời (chỉ hiện khi tăng uy áp)
	local pa0, pa1 = Instance.new("Attachment"), Instance.new("Attachment")
	pa0.Position = Vector3.new(0, -3, 0)
	pa1.Position = Vector3.new(0, 45, 0)
	pa0.Parent, pa1.Parent = ap, ap
	local pillar = Instance.new("Beam")
	pillar.Attachment0, pillar.Attachment1 = pa0, pa1
	pillar.Color = ColorSequence.new(P.white, P.cyan)
	pillar.Transparency = NumberSequence.new(1)
	pillar.LightEmission = 1
	pillar.LightInfluence = 0
	pillar.FaceCamera = true
	pillar.Segments = 1
	pillar.Width0 = 3
	pillar.Width1 = 1
	pillar.Parent = ap

	-- 4 thanh kiếm thật xoay quanh người (hai tầng cao/thấp xen kẽ)
	local NS = 4
	local swords = {}
	for i = 1, NS do
		local col = (i % 2 == 0) and P.teal or P.cyan
		local m = tpls[(i - 1) % #tpls + 1]:Clone()
		m:ScaleTo(0.1)
		m.Parent = fxFolder
		materialize(m, 0.7)
		local core = m.PrimaryPart
		local att = Instance.new("Attachment")
		att.Parent = core
		bladeSpark(core, col, weak and 4 or 9)
		swords[i] = { m = m, att = att, ph = (i - 1) * math.pi / 2, sc = 0.1 }
	end

	-- dây năng lượng nối 4 kiếm thành vòng, uốn lượn theo nhịp
	local links = {}
	for i = 1, NS do
		local b = Instance.new("Beam")
		b.Attachment0 = swords[i].att
		b.Attachment1 = swords[i % NS + 1].att
		b.Color = ColorSequence.new(P.white, P.cyan)
		b.Transparency = NumberSequence.new(1)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 12
		b.Width0 = 0.16
		b.Width1 = 0.16
		if TX.streak then
			b.Texture = TX.streak
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = 3
			b.TextureSpeed = 2
		end
		b.Parent = swords[i].m.PrimaryPart
		links[i] = b
	end

	-- hiệu ứng triệu hồi lúc xuất hiện
	glow(root.Position, 26, P.white, 0.7, { streak = true })
	burst(root.Position, { count = 22, speed = 26, life = 0.7, size = 1.6, c0 = P.white, c1 = P.cyan, grav = 6 })

	local api = {}
	local conn
	local function destroyAll()
		if conn then conn:Disconnect() end
		hl:Destroy()
		light:Destroy()
		mist.Enabled = false
		sparks.Enabled = false
		pcall(function()
			ap:Destroy()
			shell:Destroy()
			floor:Destroy()
			for _, o in ipairs(orbs) do
				o.tr.Enabled = false
				Debris:AddItem(o.part, 1)
			end
		end)
		Debris:AddItem(mist, 2)
		Debris:AddItem(sparks, 2)
		for _, s in ipairs(swords) do
			if s.m.Parent and s.m.PrimaryPart then
				burst(s.m.PrimaryPart.Position, { count = 8, speed = 22, life = 0.45, size = 1.4, c0 = P.white, c1 = P.cyan, grav = 0 })
			end
			s.m:Destroy()
		end
	end

	conn = RunService.RenderStepped:Connect(function(dt)
		if not root.Parent then
			destroyAll()
			return
		end
		local now = os.clock()
		local fade
		if tClose then
			fade = 1 - smooth((now - tClose) / 0.7)
		else
			fade = smooth((now - t0) / 1.1)
		end
		local breath = 0.5 + 0.5 * math.sin((now - t0) * 2.6)
		pwS += (math.min(power, 1.8) - pwS) * damp(3, dt)

		hl.FillTransparency = 1 - fade * math.min(0.45, (0.12 + 0.1 * breath) * pwS)
		hl.OutlineTransparency = 1 - fade * (0.55 + 0.25 * breath)
		light.Brightness = fade * (1.2 + 0.6 * breath) * pwS
		mist.Rate = fade * 34 * pwS * (weak and 0.6 or 1)
		sparks.Rate = fade * 16 * pwS * (weak and 0.6 or 1)

		ang += dt * 1.7 * pwS
		local rp = root.Position
		-- v12: cập nhật aura
		ap.Position = rp
		flame.Rate = fade * 58 * pwS * (weak and 0.55 or 1)
		shell.Position = rp + Vector3.new(0, 0.2, 0)
		shell.Size = Vector3.one * (8 * (1 + 0.35 * (pwS - 1)) * (1 + 0.05 * breath))
		shell.Transparency = 1 - fade * (0.32 + 0.08 * breath)
		if now >= nextGround then
			nextGround = now + 0.12
			gY = groundAt(rp.X, rp.Z, rp.Y)
		end
		floor.CFrame = CFrame.new(rp.X, gY + 0.12, rp.Z)
		local fs = 16 * (1 + 0.5 * (pwS - 1))
		floor.Size = Vector3.new(fs, 0.2, fs)
		for _, L in ipairs(floorL) do
			L.obj.Rotation = (L.obj.Rotation + L.spd * dt) % 360
			L.set(1 - (1 - L.base) * fade * (0.8 + 0.2 * breath))
		end
		for _, o in ipairs(orbs) do
			local oa = now * 3.2 * pwS + o.ph
			local oR = 3.1 * (1 + 0.2 * (pwS - 1))
			o.part.Position = rp + Vector3.new(math.cos(oa) * oR, 0.3 + 2.4 * math.sin(now * 1.8 + o.ph * 2), math.sin(oa) * oR)
		end
		local pb = math.clamp((pwS - 1) / 0.8, 0, 1)
		pillar.Transparency = NumberSequence.new({ kp(0, 1 - 0.6 * pb * fade), kp(1, 1) })
		pillar.Width0 = 3 + 3 * pb
		for i, s in ipairs(swords) do
			local a = ang + s.ph
			local R = (4.8 + 0.5 * math.sin(now * 1.7 + s.ph)) * (1 + 0.22 * (pwS - 1)) * (1 + 2.2 * (1 - fade) ^ 2)
			local y = 0.9 + ((i % 2 == 0) and 1.0 or -0.4) + 0.5 * math.sin(now * 2.2 + s.ph * 1.3)
			local pos = rp + Vector3.new(math.cos(a) * R, y, math.sin(a) * R)
			local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
			local dir = (tangent + Vector3.new(0, 0.3 * math.sin(now * 2 + s.ph), 0)).Unit
			s.m:PivotTo(pointCF(pos, dir, a))
			local sc = math.max(0.55 * (0.15 + 0.85 * fade) * (1 + 0.25 * (pwS - 1)), 0.06)
			if math.abs(sc - s.sc) > 0.004 then
				s.sc = sc
				s.m:ScaleTo(sc)
			end
		end
		for i, b in ipairs(links) do
			b.Transparency = NumberSequence.new(1 - fade * (0.5 + 0.25 * breath))
			local w = 1.4 * math.sin(now * 3 + i * 1.6)
			b.CurveSize0 = w
			b.CurveSize1 = -w
		end

		-- nhịp hiệu ứng định kỳ: tia lửa bắn từ kiếm + sóng xung kích ngang eo
		if not tClose and fade > 0.9 then
			if now >= nextBurst then
				nextBurst = now + 0.5 / pwS
				local s = swords[math.random(NS)]
				if s.m.PrimaryPart then
					burst(s.m.PrimaryPart.Position, { count = 4, speed = 14, life = 0.4, size = 1.1, c0 = P.white, c1 = P.cyan, grav = 0 })
				end
			end
			if not weak and now >= nextRing then
				nextRing = now + 2.4 / pwS
				shockRing(rp + Vector3.new(0, 0.4, 0), 15 * pwS, P.cyan, 0.9, 6, true)
			end
			if not weak and now >= nextRise then
				nextRise = now + 1.4 / pwS
				for k = 0, 3 do
					task.delay(k * 0.07, function()
						if root.Parent and not tClose then
							ringCF(CFrame.new(root.Position + Vector3.new(0, -2.5 + k * 1.6, 0)), 8 * pwS, (k % 2 == 0) and P.cyan or P.white, 0.45)
						end
					end)
				end
			end
		end
	end)

	function api.setPower(x)
		power = x
		if x > 1.2 then
			pcall(function()
				domeWave(root.Position, 46, P.cyan, 0.6, true)
				shockRing(root.Position + Vector3.new(0, 0.4, 0), 70, P.white, 0.7, 5)
				burst(root.Position, { count = 40, speed = 50, life = 0.8, size = 2, c0 = P.white, c1 = P.cyan, grav = 6 })
			end)
		end
	end
	function api.close()
		if tClose then return end
		tClose = os.clock()
		task.delay(0.8, destroyAll)
	end
	return api
end
----------------------------------------------------------------
-- SKILL CHÍNH (45s)
--  0-10   khởi tạo pháp trận (vòng lớn + dần dần hiện từng vòng nhỏ)
--  10-15  mỗi vòng nhỏ triệu hồi 1 thanh kiếm
--  15-25  phóng toàn bộ kiếm
--  25-35  nhiều vòng phép tạo kiếm + năng lượng bay vào đại kiếm; cuối giải phóng uy áp
--  35-45  khởi động đại kiếm, phóng xuống
----------------------------------------------------------------
local TL = {
	miniStart = 1.5, miniEnd = 9.5,
	emerge0 = 10, emerge1 = 14.2,
	launch0 = 15, launch1 = 24.2,
	giant0 = 25, pressure = 33.5,
	charge0 = 35, lift = 41, drop = 41.8,
	shrink = 43.2, fin = 43.8,
}

local function runSkill(target)
	local T0 = os.clock()
	local baseFov = Camera.FieldOfView
	local sky = target + Vector3.new(0, CFG.SKY, 0)
	local cc, bloom = makeLightFX()
	local fx2 = extraFX()
	local ctx = { cc = cc, bloom = bloom, fov = baseFov, blur = fx2.blur, exp0 = fx2.exp0, circles = {} }
	rayParams.FilterDescendantsInstances = { fxFolder, player.Character }

	local tpls, giantTpl = getTemplates()

	-- Ánh sáng / không khí
	tw(cc, 1.2, { Saturation = 0.25, Contrast = 0.08, Brightness = -0.04, TintColor = P.mint:Lerp(P.white, 0.6) })
	tw(bloom, 1.2, { Intensity = 1.4 })
	tw(Camera, 1.5, { FieldOfView = baseFov + 5 })

	local circles = {} -- vòng pháp trận lớn chỉ xuất hiện khi đại kiếm khởi tạo
	letterbox(true)
	showTitle()

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local aura = (char and root) and playerAura(char, root, tpls) or nil
	pcall(function()
		if root then
			domeWave(root.Position, 46, P.cyan, 0.7, true)
			shockRing(root.Position + Vector3.new(0, 0.4, 0), 60, P.white, 0.6, 4)
			screenRing(P.cyan, 0.7)
		end
	end)
	glow(sky, 320, P.white, 1.0, { streak = true, s0 = 0.1 })
	shakeCamera(0.8, 0.22)

	ctx.circles = circles

	-- Đội hình kiếm: xoắn ốc hướng dương + sóng sin theo chiều cao
	local N = lite() and 80 or CFG.COUNT
	local formation = {}
	for i = 1, N do
		local a = i * 2.39996
		local r = 34 + 190 * math.sqrt(i / N)
		table.insert(formation, { off = Vector3.new(math.cos(a) * r, math.sin(i * 0.9) * 10, math.sin(a) * r), a = a })
	end
	local order = {}
	for i = 1, N do order[i] = i end
	for i = N, 2, -1 do
		local j = math.random(i)
		order[i], order[j] = order[j], order[i]
	end
	local rank = {}
	for r, idx in ipairs(order) do rank[idx] = r end

	-- Vị trí vòng nhỏ: quay chậm quanh tâm vòng trời
	local function anchorPos(f, t)
		local off = CFrame.Angles(0, 0.1 * t, 0):VectorToWorldSpace(f.off)
		return sky + off + Vector3.new(0, math.sin(t * 2 + f.a * 3) * 1.6, 0)
	end
	local minis = {}

	local conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - T0
		for _, e in ipairs(circles) do
			if e.follow then e.pos = e.follow() end
			if e.c.part.Parent then
				e.ang += e.spd * dt * (1 + 10 * math.max(0, 1 - t / 1.2) ^ 2)
				if e.look then
					e.c.part.CFrame = pointCF(e.pos, e.look - e.pos, e.ang)
				else
					e.c.part.CFrame = CFrame.new(e.pos) * CFrame.Angles(0, e.ang, 0)
				end
				for _, s in ipairs(e.c.spinners) do
					s[1].Rotation = (s[1].Rotation + s[2] * dt) % 360
				end
			end
		end
		for mc in pairs(minis) do
			if mc.part.Parent then
				mc.ang += mc.spd * dt
				mc.part.CFrame = CFrame.new(anchorPos(mc.f, t)) * CFrame.Angles(0, mc.ang, 0)
			else
				minis[mc] = nil
			end
		end
	end)

	local function swordRun(i, f, appearAt, emergeAt, launchAt, x, z, k)
		-- 1-10s: vòng nhỏ hiện dần
		waitUntil(T0 + appearAt)
		local col = (i % 2 == 0) and P.teal or P.cyan
		local D = 26
		local mc = { part = buildMini(D, col, P.white), d = D, f = f, ang = rnd(0, 6.28), spd = rnd(1, 2.2) * ((i % 2 == 0) and 1 or -1) }
		mc.part.CFrame = CFrame.new(anchorPos(f, os.clock() - T0))
		minis[mc] = true
		miniIn(mc)
		glow(anchorPos(f, os.clock() - T0), 22, col, 0.4)

		-- 10-15s: triệu hồi kiếm từ vòng
		waitUntil(T0 + emergeAt)
		local hang = 4.4 * k + 1.5
		local function holdPos(t) return anchorPos(f, t) - Vector3.new(0, hang, 0) end
		local oD = pointCF(Vector3.zero, Vector3.new(0, -1, 0), f.a)
		local m = tpls[i % 3 + 1]:Clone()
		m:ScaleTo(k)
		m:PivotTo(CFrame.new(anchorPos(f, os.clock() - T0) + Vector3.new(0, 3.4 * k, 0)) * oD)
		m.Parent = fxFolder
		materialize(m, 0.25)
		glow(anchorPos(f, os.clock() - T0), 36, P.white, 0.45, { streak = true })
		burst(anchorPos(f, os.clock() - T0), { count = 6, speed = 30, life = 0.35, size = 3.5, c0 = P.white, c1 = col })
		animate(0.7, function(a)
			local t = os.clock() - T0
			local s = anchorPos(f, t) + Vector3.new(0, 3.4 * k, 0)
			m:PivotTo(CFrame.new(s:Lerp(holdPos(t), a)) * oD)
		end, outCubic)

		-- treo lơ lửng chờ lệnh phóng
		local tHold = os.clock()
		local wob = CFrame.new()
		while os.clock() < T0 + launchAt - 0.1 do
			local t = os.clock() - T0
			local amt = smooth((os.clock() - tHold) / 0.6)
			wob = CFrame.Angles(math.sin(t * 2.3 + f.a) * 0.07 * amt, 0, math.sin(t * 1.9 + f.a * 2) * 0.07 * amt)
			m:PivotTo(CFrame.new(holdPos(t)) * oD * wob)
			RunService.RenderStepped:Wait()
		end

		local hit = Vector3.new(x, groundAt(x, z, target.Y), z)

		-- 15-25s: phóng
		miniOut(mc, minis)
		local tNow = os.clock() - T0
		local start = holdPos(tNow)
		local v0 = (holdPos(tNow + 0.03) - start) / 0.03
		local dir = (hit - start).Unit
		local oA = pointCF(Vector3.zero, dir, f.a)
		local oStart = oD * wob
		local final = hit - dir * (TIP * k - SINK * k)
		local WD = 0.15
		local upPos = start + v0 * WD * 0.5 + Vector3.new(0, 10, 0)
		animate(WD, function(u)
			local shiver = Vector3.new(math.sin(u * 60 + f.a), math.cos(u * 53), math.sin(u * 47 + 1)) * 0.35 * math.sin(u * math.pi)
			local pos = start + v0 * WD * (u - u * u / 2) + Vector3.new(0, 10 * smooth(u), 0) + shiver
			m:PivotTo(CFrame.new(pos) * oStart:Lerp(oA, smooth(u)))
		end)

		local dist = (final - upPos).Magnitude
		local tail
		pcall(function()
			tail = cometTail(m.PrimaryPart, col, 1)
			if not lite() then
				ringCF(pointCF(upPos, dir, 0), 46, col, 0.4)
				ringCF(pointCF(upPos - dir * 6, dir, 0), 30, P.white, 0.3)
			end
		end)
		local dur = dist / rnd(520, 700)
		local side = dir:Cross(Vector3.yAxis)
		if side.Magnitude < 0.1 then side = Vector3.xAxis end
		side = side.Unit
		local amp = rnd(10, 22) * ((math.random() < 0.5) and -1 or 1)
		local waves = rnd(1.5, 2.5)
		local prev, oCur = upPos, oA
		animate(dur, function(a, dt)
			local lat = math.sin(a * math.pi * 2 * waves) * amp * (1 - a) ^ 1.5 * smooth(a / 0.2)
			local pos = upPos:Lerp(final, a * a) + side * lat
			local v = pos - prev
			if v.Magnitude > 0.05 then
				local want = pointCF(Vector3.zero, v.Unit, f.a)
				want = want:Lerp(oA, smooth((a - 0.7) / 0.3))
				oCur = oCur:Lerp(want, damp(22, dt))
			end
			prev = pos
			m:PivotTo(CFrame.new(pos) * oCur)
		end)
		m:PivotTo(CFrame.new(final) * oA)
		if tail then tail.Rate = 0 end
		impactSmall(hit, i)

		task.wait(rnd(0.35, 0.7))
		burst(hit + Vector3.new(0, 8, 0), { count = 8, speed = 40, life = 0.5, size = 3.5, grav = 15 })
		animate(0.3, function(a) m:ScaleTo(k * (1 - a) + 0.05) end, smooth)
		m:Destroy()
	end

	for i, f in ipairs(formation) do
		local r = rank[i]
		local ang = math.random() * math.pi * 2
		local rad = (r <= 4) and rnd(0, 4) or math.sqrt(math.random()) * CFG.RADIUS
		local x, z = target.X + math.cos(ang) * rad, target.Z + math.sin(ang) * rad
		local appearAt = TL.miniStart + (r / N) ^ 0.85 * (TL.miniEnd - TL.miniStart)
		local emergeAt = TL.emerge0 + (r / N) * (TL.emerge1 - TL.emerge0)
		local launchAt = TL.launch0 + (r / N) * (TL.launch1 - TL.launch0)
		task.spawn(function()
			local ok, err = pcall(swordRun, i, f, appearAt, emergeAt, launchAt, x, z, rnd(3.5, 5))
			if not ok then warn("VanKiem sword:", err) end
		end)
	end

	-- 0-10s: sét lan trong pháp trận
	task.spawn(function()
		waitUntil(T0 + 2)
		while os.clock() < T0 + TL.emerge0 do
			local a1, a2 = rnd(0, math.pi * 2), rnd(0, math.pi * 2)
			local p1 = sky + Vector3.new(math.cos(a1) * rnd(40, 300), rnd(-6, 14), math.sin(a1) * rnd(40, 300))
			local p2 = sky + Vector3.new(math.cos(a2) * rnd(40, 300), rnd(-6, 14), math.sin(a2) * rnd(40, 300))
			lightning(p1, p2, (math.random() < 0.5) and P.cyan or P.white, rnd(1.5, 3), 7, true)
			task.wait(rnd(0.15, 0.4) / P.bolts)
		end
	end)
	-- 15-25s: mưa sét khi kiếm lao xuống
	task.spawn(function()
		waitUntil(T0 + TL.launch0)
		while os.clock() < T0 + TL.launch1 + 0.5 do
			local a = rnd(0, math.pi * 2)
			local top = sky + Vector3.new(math.cos(a) * rnd(80, 320), 0, math.sin(a) * rnd(80, 320))
			local ba = rnd(0, math.pi * 2)
			local br = math.sqrt(math.random()) * CFG.RADIUS
			local gx, gz = target.X + math.cos(ba) * br, target.Z + math.sin(ba) * br
			local bot = Vector3.new(gx, groundAt(gx, gz, target.Y), gz)
			lightning(top, bot, (math.random() < 0.5) and P.cyan or P.white, rnd(2.5, 5), 9)
			task.wait(0.14 / P.bolts)
		end
	end)

	-- 25-45s: đại kiếm
	task.spawn(function()
		local ok, err = pcall(function()
			waitUntil(T0 + TL.giant0)
			local gk = CFG.GIANT
			local hover = sky + Vector3.new(0, 50, 0)
			local oD = pointCF(Vector3.zero, Vector3.new(0, -1, 0), 0)
			local spinAng = 0
			local function giantCF(pos) return CFrame.new(pos) * oD * CFrame.Angles(0, spinAng, 0) end

			local m = giantTpl:Clone()
			m:PivotTo(CFrame.new(hover) * oD)
			m.Parent = fxFolder
			m:ScaleTo(gk * 0.1)
			pcall(function()
				if TX.glow and m.PrimaryPart then
					local bb = Instance.new("BillboardGui")
					bb.Adornee = m.PrimaryPart
					bb.Size = UDim2.fromScale(260, 260)
					bb.LightInfluence = 0
					bb.Brightness = 2
					bb.Parent = m.PrimaryPart
					local img = Instance.new("ImageLabel")
					img.AnchorPoint = Vector2.new(0.5, 0.5)
					img.Position = UDim2.fromScale(0.5, 0.5)
					img.Size = UDim2.fromScale(1, 1)
					img.BackgroundTransparency = 1
					img.Image = TX.glow
					img.ImageColor3 = P.cyan
					img.ImageTransparency = 0.55
					img.Parent = bb
					TweenService:Create(bb, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Size = UDim2.fromScale(340, 340) }):Play()
				end
			end)
			materialize(m, 1.2)
			glow(hover, 160, P.white, 1.0, { streak = true, s0 = 0.1 })
			shockRing(hover, 500, P.cyan, 1.0, 8, true)

			-- vòng pháp trận (nhỏ hơn) nằm trên chuôi, bám theo đại kiếm
			local mainC = buildCircle(320, P.cyan, P.teal)
			local mainE = { c = mainC, pos = hover + Vector3.new(0, 40, 0), spd = 0.6, ang = 0 }
			mainE.follow = function()
				return m:GetPivot().Position + Vector3.new(0, math.max(m:GetScale() * 6.2, 40), 0)
			end
			mainC.part.CFrame = CFrame.new(mainE.pos)
			mainC.emitter.Enabled = false
			mainC.light.Brightness = 0
			table.insert(circles, mainE)
			circleIn(mainC, 1.0)

			-- v10: hai dải xoáy năng lượng ngược chiều quanh đại kiếm
			pcall(function()
				local function cen() return m:GetPivot().Position end
				energyHelix(cen, T0 + TL.giant0 + 1.5, T0 + TL.lift, 130, 36, 70, 5, P.cyan, 1)
				energyHelix(cen, T0 + TL.giant0 + 2.5, T0 + TL.lift, 110, 30, 55, 4, P.teal, -1)
			end)

			-- 25s: nhiều vòng ma thuật bao quanh đại kiếm
			local NC = lite() and 6 or 10
			local sumC = {}
			for j = 1, NC do
				local a = (j / NC) * math.pi * 2
				local pos = hover + Vector3.new(math.cos(a) * 300, math.sin(j * 1.7) * 45, math.sin(a) * 300)
				local c = buildCircle(170, (j % 2 == 0) and P.cyan or P.teal, P.white)
				c.part.CFrame = pointCF(pos, hover - pos, 0)
				c.emitter.Enabled = false
				c.light.Brightness = 0
				local e = { c = c, pos = pos, look = hover, spd = (j % 2 == 0) and 1.3 or -1.3, ang = 0 }
				table.insert(circles, e)
				table.insert(sumC, e)
				task.delay(j * 0.12, function() circleIn(c, 0.8) end)
			end

			-- kiếm + năng lượng bay vào đại kiếm
			local absorbed = 0
			local function absorbSword(from, idx)
				local sw = tpls[idx % 3 + 1]:Clone()
				sw:ScaleTo(1.7)
				sw.Parent = fxFolder
				materialize(sw, 0.15)
				local toC = hover - from
				local sideV = toC:Cross(Vector3.yAxis)
				if sideV.Magnitude < 0.1 then sideV = Vector3.xAxis end
				sideV = sideV.Unit
				local ctrl = from:Lerp(hover, 0.45) + sideV * rnd(-90, 90) + Vector3.new(0, rnd(20, 90), 0)
				local roll = rnd(0, 6.28)
				local dur = rnd(0.8, 1.1)
				local prev = from
				if idx % 2 == 0 then lightning(from, hover, P.white, 1.6, 6, true) end
				burst(from, { count = 6, speed = 40, life = 0.35, size = 4, c0 = P.white, c1 = P.cyan })
				animate(dur, function(a)
					local u = a ^ 1.6
					local p = from * (1 - u) ^ 2 + ctrl * (2 * u * (1 - u)) + hover * (u * u)
					local v = p - prev
					if v.Magnitude > 0.01 then
						sw:PivotTo(CFrame.new(p) * pointCF(Vector3.zero, v.Unit, roll))
					end
					prev = p
				end)
				sw:Destroy()
				absorbed += 1
				burst(hover, { count = 8, speed = 60, life = 0.4, size = 4, c0 = P.white, c1 = P.cyan })
				if absorbed % 3 == 0 then
					glow(hover, 70 + absorbed * 1.2, P.cyan, 0.3, { s0 = 0.3 })
					shakeCamera(0.3, 0.12)
				end
			end
			for j, e in ipairs(sumC) do
				task.spawn(function()
					waitUntil(T0 + TL.giant0 + 1.2 + j * 0.08)
					local n = 0
					while os.clock() < T0 + TL.pressure - 1.0 do
						n += 1
						task.spawn(absorbSword, e.pos, j + n)
						task.wait(rnd(0.5, 0.7))
					end
				end)
			end

			-- 33.5-35s: giải phóng uy áp đè xuống
			task.spawn(function()
				waitUntil(T0 + TL.pressure)
				shakeCamera(3, 1.6)
				if aura then aura.setPower(1.8) end
				screenFlash(0.35, 0.5)
				speedLines(1.4, P.white)
				pulse(ctx.blur, { Size = 14 }, { Size = 0 }, 0.2, 1.2)
				tw(cc, 0.6, { Brightness = -0.1, Saturation = -0.1, Contrast = 0.25 }, Enum.EasingStyle.Sine)
				glow(hover, 700, P.white, 1.3, { streak = true, s0 = 0.1 })
				for h = 0, 5 do
					task.delay(h * 0.08, function()
						shockRing(hover:Lerp(target, h / 8), 620 + h * 40, (h % 2 == 0) and P.white or P.cyan, 0.9, 10, true)
					end)
				end
				task.delay(0.7, function() shakeCamera(2, 0.8) end)
			end)

			-- khởi động: 35s tụ khí, quay tăng tốc, sét về đại kiếm
			local chargeP = anchor(hover)
			chargeP.Size = Vector3.new(120, 120, 120)
			local ce = Instance.new("ParticleEmitter")
			ce.Texture = TEX_SPARK
			ce.Color = ColorSequence.new(P.white, P.cyan)
			ce.LightEmission = 1
			ce.LightInfluence = 0
			ce.Size = NumberSequence.new({ kp(0, 6), kp(1, 0) })
			ce.Lifetime = NumberRange.new(0.5, 0.7)
			ce.Rate = 0
			ce.Speed = NumberRange.new(100, 140)
			ce.Shape = Enum.ParticleEmitterShape.Sphere
			ce.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
			ce.Parent = chargeP

			task.spawn(function()
				waitUntil(T0 + TL.charge0)
				for _, e in ipairs(sumC) do circleOut(e.c, 0.8) end
				tw(Camera, TL.lift - TL.charge0, { FieldOfView = baseFov - 6 }, Enum.EasingStyle.Sine)
				tw(ce, TL.lift - TL.charge0, { Rate = 320 }, Enum.EasingStyle.Quad)
				glow(hover, 260, P.white, 1.2, { s0 = 0.1, s1 = 1.2 })
				pcall(function()
					chargeOrb(function()
						return m:GetPivot().Position + Vector3.new(0, math.max(m:GetScale() * 6.2, 40) + 5, 0)
					end, os.clock(), T0 + TL.lift, 90, P.cyan)
				end)
				local tEnd = T0 + TL.lift
				local lastRing = 0
				while os.clock() < tEnd do
					local p = (os.clock() - (T0 + TL.charge0)) / (TL.lift - TL.charge0)
					local a = rnd(0, math.pi * 2)
					local top = sky + Vector3.new(math.cos(a) * 340, 0, math.sin(a) * 340)
					lightning(top, hover, (math.random() < 0.5) and P.white or P.cyan, rnd(2, 4), 8)
					if os.clock() - lastRing > 0.5 - 0.3 * p then
						lastRing = os.clock()
						shockRing(hover, 500, P.white, 0.55, 6, true, true)
						pcall(function() shockRing(target + Vector3.new(0, 1, 0), 360, P.cyan, 0.55, 5, false, true) end)
						shakeCamera(0.3 + p * 0.9, 0.25)
					end
					task.wait((0.2 - 0.12 * p) / P.bolts)
				end
			end)

			-- vòng đời đại kiếm: lớn dần (25-33.5) -> uy áp -> quay tăng tốc (35-41)
			animate(TL.lift - TL.giant0, function(a, dt)
				local t = os.clock() - T0
				local sc, speed, amp = 1, 3.2, 1.5
				if t < TL.pressure then
					local g = smooth((t - TL.giant0) / (TL.pressure - TL.giant0))
					sc = 0.1 + 0.9 * g
					speed = 1.2 + 2 * g
				elseif t >= TL.charge0 then
					local c = smooth((t - TL.charge0) / (TL.lift - TL.charge0))
					speed = 3.2 + 28 * c * c
					amp = 1.5 + 2.5 * c
				end
				spinAng += speed * dt
				m:ScaleTo(math.max(gk * sc, 0.3))
				m:PivotTo(giantCF(hover + Vector3.new(math.sin(t * 5) * amp * 0.4, math.sin(t * 2) * amp, math.cos(t * 4) * amp * 0.4)))
			end)

			-- 41s: nhấc lên một nhịp
			local top = hover + Vector3.new(0, 14, 0)
			shakeCamera(1.4, 0.5)
			animate(TL.drop - TL.lift, function(a, dt)
				spinAng += 34 * dt
				m:PivotTo(giantCF(hover:Lerp(top, a)))
			end, outCubic)

			mainE.follow = nil
			circleOut(mainC, 0.6)

			-- 41.8s: phóng xuống
			ce.Enabled = false
			Debris:AddItem(chargeP, 1)
			local final = target + Vector3.new(0, TIP * gk - gk * 0.5, 0)
			pcall(function()
				chain({ top, target + Vector3.new(0, 1, 0) }, P.white, 12, 0.5, 0.1)
				if m.PrimaryPart then cometTail(m.PrimaryPart, P.cyan, 6) end
			end)
			animate(0.3, function(a, dt)
				spinAng += 20 * (1 - a) * dt
				m:PivotTo(giantCF(top:Lerp(final, a * a * a)))
			end)
			megaImpact(target, ctx)

			waitUntil(T0 + TL.shrink)
			burst(target + Vector3.new(0, 60, 0), { count = 80, speed = 150, life = 0.8, size = 8, c0 = P.white, c1 = P.teal, grav = -30 })
			animate(TL.fin - TL.shrink - 0.1, function(a) m:ScaleTo(gk * (1 - a) + 0.1) end)
			m:Destroy()
		end)
		if not ok then warn("VanKiem giant:", err) end
	end)

	-- Kết thúc
	waitUntil(T0 + TL.fin)
	for _, e in ipairs(circles) do pcall(circleOut, e.c, 0.6) end
	task.wait(0.8)
	conn:Disconnect()
	tw(Camera, 0.6, { FieldOfView = baseFov }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	letterbox(false)
	endExtraFX(fx2)
	if aura then aura.close() end
	tw(cc, 0.6, { Saturation = 0, Contrast = 0, Brightness = 0, TintColor = Color3.new(1, 1, 1) })
	tw(bloom, 0.6, { Intensity = 0 })
	task.wait(0.7)
	cc:Destroy()
	bloom:Destroy()
end

----------------------------------------------------------------
-- KÍCH HOẠT
----------------------------------------------------------------
local function getTargetPos()
	if mouse and mouse.Hit then
		return mouse.Hit.Position
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		return root.Position + root.CFrame.LookVector * 30
	end
	return nil
end

local function failCleanup(err, fov0)
	warn("VanKiemUI error:", err)
	for _, n in ipairs({ "VanKiemCC", "VanKiemBloom", "VanKiemBlur", "VanKiemDOF", "VanKiemRays" }) do
		local o = Lighting:FindFirstChild(n)
		if o then o:Destroy() end
	end
	Lighting.ExposureCompensation = LIGHT0.exp
	Lighting.Brightness = LIGHT0.bright
	fxFolder:ClearAllChildren()
	letterbox(false)
	tw(Camera, 0.4, { FieldOfView = fov0 })
	local toast = Instance.new("TextLabel")
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 20)
	toast.Size = UDim2.fromOffset(640, 60)
	toast.BackgroundColor3 = Color3.fromRGB(40, 0, 0)
	toast.BackgroundTransparency = 0.2
	toast.TextColor3 = Color3.fromRGB(255, 190, 190)
	toast.Font = Enum.Font.GothamBold
	toast.TextSize = 14
	toast.TextWrapped = true
	toast.Text = "Skill lỗi: " .. tostring(err)
	toast.ZIndex = 10
	toast.Parent = screenGui
	Debris:AddItem(toast, 10)
end

skinBtn.Activated:Connect(function()
	if isCoolingDown then return end
	setPalette(skinIdx % #SKINS + 1)
	refreshUI()
	give()
	task.defer(getTemplates)
	skinScale.Scale = 1.12
	tw(skinScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		glow(root.Position, 16, P.cyan, 0.6, { streak = true })
		burst(root.Position, { count = 18, speed = 30, life = 0.6, size = 1.6, c0 = P.white, c1 = P.cyan, grav = 4 })
	end
end)

btn.Activated:Connect(function()
	if isCoolingDown then return end
	local pos = getTargetPos()
	if not pos then return end

	isCoolingDown = true
	label.TextColor3 = Color3.fromRGB(150, 175, 200)
	fill.Size = UDim2.fromScale(0, 1)
	tw(fill, CFG.COOLDOWN, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Linear)

	task.spawn(function()
		local fov0 = Camera.FieldOfView
		local ok, err = pcall(runSkill, pos)
		if not ok then failCleanup(err, fov0) end
	end)

	local tEnd = os.clock() + CFG.COOLDOWN
	local shown = -1
	while os.clock() < tEnd do
		local s = math.ceil(tEnd - os.clock())
		if s ~= shown then
			shown = s
			label.Text = tostring(s) .. "s"
		end
		task.wait(0.1)
	end

	label.Text = "VẠN KIẾM QUY TÔNG"
	label.TextColor3 = P.mint
	fill.Size = UDim2.fromScale(0, 1)
	scale.Scale = 1.15
	tw(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	isCoolingDown = false
end)

-- M1: phát kiếm vào Backpack (và phát lại khi hồi sinh)
give()
env.__VanKiemConn = player.CharacterAdded:Connect(function()
	task.wait(0.5)
	give()
end)

-- Dựng sẵn mẫu kiếm của skin hiện tại để lần cast đầu không bị khựng
task.defer(getTemplates)
