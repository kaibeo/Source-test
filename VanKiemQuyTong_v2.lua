--// VẠN KIẾM QUY TÔNG v3
--// Gộp: Skill + M1 (4 kiếm cầm tay, combo 3 hit) + Skin + VFX mềm (beam / glow / particle, chuyển động sin)
--// Nút "SKIN" đổi bảng màu cho cả M1 lẫn skill. Cầm kiếm bị lệch hướng thì chỉnh GRIP_ROT.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local Camera = workspace.CurrentCamera

local CFG = { COOLDOWN = 8, RADIUS = 240, SKY = 130, GIANT = 18, COUNT = 84 }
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

local function animate(dur, fn)
	local t0 = os.clock()
	while true do
		local a = math.clamp((os.clock() - t0) / dur, 0, 1)
		fn(a)
		if a >= 1 then break end
		RunService.RenderStepped:Wait()
	end
end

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
	flash.BackgroundTransparency = 1 - a
	tw(flash, t, { BackgroundTransparency = 1 })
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
	tw(barT, 0.5, { Size = h })
	tw(barB, 0.5, { Size = h })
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
		local p = 1 - (now - s.t0) / s.dur
		if p <= 0 then
			table.remove(shakes, i)
		else
			total += s.mag * p * p
		end
	end
	if total > 0 then
		total = math.min(total, 5)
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
	e.Color = ColorSequence.new(o.c0 or P.white, o.c1 or P.cyan)
	e.LightEmission = o.smoke and 0.25 or 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ kp(0, o.size or 1), kp(1, o.smoke and (o.size or 1) * 1.8 or 0) })
	e.Transparency = NumberSequence.new({ kp(0, o.smoke and 0.6 or 0), kp(0.7, 0.4), kp(1, 1) })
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
	e:Emit(o.count or 20)
	Debris:AddItem(p, life * 1.6 + 0.6)
end

-- Quầng sáng mềm (nhiều lớp tròn mờ dần) + tia sao tuỳ chọn
local function glow(pos, size, color, dur, o)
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

-- Sóng xung kích: 3 lớp nét (rìa mờ, thân, lõi) để không bị "vòng thép"
local function shockRing(pos, diam, color, dur, thick, both, rev)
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
		local t = L[2]
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = ColorSequence.new(L[3])
		b.Transparency = NumberSequence.new({ kp(0, math.min(1, t + 0.35)), kp(0.1, t), kp(0.65, math.min(1, t + 0.12)), kp(1, 1) })
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 1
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
		chain(pts, P.cyan, 2.6, rnd(0.9, 1.3), 0.85)
	end
end

----------------------------------------------------------------
-- VÒNG TRIỆU HỒI
----------------------------------------------------------------
local function dashSeq(n, solid)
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

local RUNES = { "萬", "劍", "歸", "宗", "天", "地", "玄", "氣" }

local function buildCircle(d, ca, cb)
	local part = newPart({ Transparency = 1, Size = Vector3.new(d, 0.2, d) })
	local spinners, roots = {}, {}

	local function face(side)
		local sg = Instance.new("SurfaceGui")
		sg.Face = side
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(720, 720)
		sg.LightInfluence = 0
		sg.Brightness = 3
		sg.Parent = part

		local root = Instance.new("CanvasGroup")
		root.Size = UDim2.fromScale(1, 1)
		root.BackgroundTransparency = 1
		root.GroupTransparency = 1
		root.Parent = sg
		table.insert(roots, root)

		local function mk(sc, rot, round)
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
			f.Parent = root
			return f
		end

		local function strokeIt(f, thick, speed, dashes)
			local st = Instance.new("UIStroke")
			st.Thickness = thick
			st.Color = P.white
			st.LineJoinMode = Enum.LineJoinMode.Miter
			st.Parent = f
			local g = Instance.new("UIGradient")
			g.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, ca),
				ColorSequenceKeypoint.new(0.5, P.white),
				ColorSequenceKeypoint.new(1, cb),
			})
			if dashes then g.Transparency = dashSeq(dashes, 0.7) end
			g.Parent = st
			if speed ~= 0 then table.insert(spinners, { g, speed }) end
		end

		strokeIt(mk(0.95, 0, true), 14, 40)
		strokeIt(mk(0.85, 0, true), 5, -70, 5)
		strokeIt(mk(0.62, 0, true), 6, 90)
		strokeIt(mk(0.44, 0, false), 4, 0)
		strokeIt(mk(0.44, 45, false), 4, 0)
		strokeIt(mk(0.24, 0, true), 3, -120, 4)

		local core = mk(0.1, 0, true)
		core.BackgroundTransparency = 0.1
		core.BackgroundColor3 = P.white

		for i, ch in ipairs(RUNES) do
			local a = math.rad((i - 1) * 45)
			local l = Instance.new("TextLabel")
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Size = UDim2.fromScale(0.08, 0.08)
			l.Position = UDim2.fromScale(0.5 + math.sin(a) * 0.375, 0.5 - math.cos(a) * 0.375)
			l.Rotation = (i - 1) * 45
			l.BackgroundTransparency = 1
			l.Font = Enum.Font.GothamBlack
			l.TextScaled = true
			l.Text = ch
			l.TextColor3 = P.white
			l.Parent = root
		end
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
	e.Size = NumberSequence.new({ kp(0, 4), kp(1, 0) })
	e.Lifetime = NumberRange.new(1, 1.8)
	e.Speed = NumberRange.new(10, 30)
	e.Acceleration = Vector3.new(0, 10, 0)
	e.Rate = math.floor(d * 0.5)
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
local function bladeFX(core, y0, y1, w, blade, halo)
	local function att(y)
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, y, 0)
		a.Parent = core
		return a
	end
	local A, B, C = att(y0), att(y0 + (y1 - y0) * 0.72), att(y1)
	local list = {}
	local function beam(a0, a1, w0, w1, color, trans)
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Width0 = w0
		b.Width1 = w1
		b.Color = ColorSequence.new(color)
		b.Transparency = NumberSequence.new(trans)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 1
		b.Parent = core
		table.insert(list, b)
	end
	if halo then
		beam(A, B, w * 1.9, w * 1.9, blade, 0.86)
		beam(B, C, w * 1.9, 0, blade, 0.86)
	end
	beam(A, B, w, w, blade, 0.35)
	beam(B, C, w, 0, blade, 0.35)
	beam(A, B, w * 0.36, w * 0.36, P.white, 0)
	beam(B, C, w * 0.36, 0, P.white, 0)
	return list
end

local function buildSword(blade, accent, big)
	local m = Instance.new("Model")
	m.Name = "Sword"

	local function add(size, cf, color, mat, shape)
		return newPart({ Size = size, CFrame = cf, Color = color, Material = mat, Shape = shape, Parent = m })
	end

	local core = add(Vector3.new(0.14, 6.0, 0.14), CFrame.new(), P.white, Enum.Material.Neon)
	add(Vector3.new(2.6, 0.26, 0.26), CFrame.new(0, -2.9, 0) * CFrame.Angles(0, math.rad(90), 0), accent, Enum.Material.Neon, Enum.PartType.Cylinder)
	add(Vector3.one * 0.55, CFrame.new(0, -2.9, 0), P.white, Enum.Material.Neon, Enum.PartType.Ball)
	add(Vector3.new(1.5, 0.26, 0.26), CFrame.new(0, -3.75, 0) * CFrame.Angles(0, 0, math.rad(90)), P.blue:Lerp(Color3.new(0, 0, 0), 0.7), Enum.Material.Metal, Enum.PartType.Cylinder)
	add(Vector3.one * 0.55, CFrame.new(0, -4.65, 0), accent, Enum.Material.Neon, Enum.PartType.Ball)
	m.PrimaryPart = core

	bladeFX(core, -2.9, 3.3, 1.0, blade, big)

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 3.2, 0)
	a0.Parent = core
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -2.2, 0)
	a1.Parent = core

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.3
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
	trail.Parent = core

	local e = Instance.new("ParticleEmitter")
	e.Texture = TEX_SPARK
	e.Color = ColorSequence.new(P.white, blade)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ kp(0, 0.5), kp(1, 0) })
	e.Lifetime = NumberRange.new(0.3, 0.6)
	e.Rate = big and 80 or 14
	e.Speed = NumberRange.new(1, 4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = core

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

local function energyCage(target, sky, r)
	local holder = anchor(target)
	local beams = {}
	local n = 20
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		local a2 = a + math.pi / n
		local top = Instance.new("Attachment")
		top.Parent = holder
		top.WorldPosition = sky + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local bot = Instance.new("Attachment")
		bot.Parent = holder
		bot.WorldPosition = target + Vector3.new(math.cos(a2) * r, 0, math.sin(a2) * r)
		local b = Instance.new("Beam")
		b.Attachment0 = top
		b.Attachment1 = bot
		b.Color = ColorSequence.new(P.white, P.cyan)
		b.Transparency = NumberSequence.new({ kp(0, 0.45), kp(0.5, 0.65), kp(1, 0.85) })
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 1
		b.Width0 = 0
		b.Width1 = 0
		b.Parent = holder
		table.insert(beams, b)
		task.delay(i * 0.02, function()
			tw(b, 0.5, { Width0 = 4, Width1 = 4 }, Enum.EasingStyle.Sine)
		end)
	end
	return function()
		for _, b in ipairs(beams) do tw(b, 0.5, { Width0 = 0, Width1 = 0 }) end
		Debris:AddItem(holder, 0.7)
	end
end

----------------------------------------------------------------
-- VA CHẠM
----------------------------------------------------------------
local function impactSmall(pos, idx)
	local c = (idx % 2 == 0) and P.teal or P.cyan
	local p = pos + Vector3.new(0, 0.4, 0)
	glow(pos + Vector3.new(0, 3, 0), 26, P.white, 0.28, { streak = true, s0 = 0.25 })
	shockRing(pos + Vector3.new(0, 0.15, 0), 40, c, 0.45, 9)
	column(pos, 55, 3.4, c, 0.4)
	burst(p, { count = 12, speed = 90, life = 0.5, size = 4, spread = 80, c0 = P.white, c1 = P.cyan, grav = -45 })
	task.delay(0.07, function()
		shockRing(pos + Vector3.new(0, 0.15, 0), 68, P.white, 0.5, 5)
	end)
	if idx % 5 == 0 then
		burst(p, { count = 4, smoke = true, size = 14, life = 0.9, speed = 28, spread = 90, c0 = P.mint, c1 = P.blue, grav = 2 })
	end
	if (Camera.CFrame.Position - pos).Magnitude < 600 then shakeCamera(0.25, 0.12) end
end

local function megaImpact(pos, ctx)
	local function up(y) return pos + Vector3.new(0, y, 0) end
	screenFlash(0.6, 0.6)
	ctx.blur.Size = 24
	tw(ctx.blur, 0.7, { Size = 0 })
	Lighting.ExposureCompensation = ctx.exp0 + 1.3
	tw(Lighting, 0.9, { ExposureCompensation = ctx.exp0 - 0.4 })
	ctx.bloom.Intensity = 2.8
	tw(ctx.bloom, 0.9, { Intensity = 1 })
	ctx.cc.Brightness = 0.25
	ctx.cc.Contrast = 0.3
	tw(ctx.cc, 0.6, { Brightness = -0.04, Contrast = 0.08 })
	shakeCamera(4, 0.8)
	Camera.FieldOfView = ctx.fov + 16
	tw(Camera, 0.8, { FieldOfView = ctx.fov + 5 }, Enum.EasingStyle.Sine)

	-- thay quả cầu / dome cứng bằng quầng sáng mềm
	glow(up(40), 560, P.white, 0.6, { streak = true, s0 = 0.15 })
	glow(up(25), 900, P.teal, 0.9, { s0 = 0.1 })
	glow(up(6), 300, P.cyan, 1.1, { s0 = 0.4 })

	-- gợn sóng nhiều vòng lệch nhịp
	for i = 1, 5 do
		task.delay((i - 1) * 0.07, function()
			shockRing(up(0.2), 420 + i * 170, (i % 2 == 0) and P.cyan or P.white, 0.8 + i * 0.07, 7)
		end)
	end

	column(pos, 700, 60, P.cyan, 1.0)
	column(pos, 700, 24, P.white, 0.8)
	cracks(pos, 22, 380)

	local nb = math.floor(10 * P.bolts + 0.5)
	for i = 1, nb do
		local a = (i / nb) * math.pi * 2 + rnd(-0.2, 0.2)
		local r = rnd(120, 360)
		lightning(up(500), pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), (i % 2 == 0) and P.white or P.cyan, rnd(8, 14), 10)
	end

	local glyph = buildCircle(380, P.white, P.cyan)
	glyph.part.CFrame = CFrame.new(up(0.3))
	circleIn(glyph, 0.25)
	table.insert(ctx.circles, { c = glyph, pos = up(0.3), spd = -0.8, ang = 0 })
	task.delay(2.2, function() circleOut(glyph, 0.8) end)

	local ep = newPart({ Transparency = 1, Size = Vector3.new(500, 2, 500), CFrame = CFrame.new(up(5)) })
	local ee = Instance.new("ParticleEmitter")
	ee.Texture = TEX_SPARK
	ee.Color = ColorSequence.new(P.white, P.teal)
	ee.LightEmission = 1
	ee.LightInfluence = 0
	ee.Size = NumberSequence.new({ kp(0, 3), kp(1, 0) })
	ee.Lifetime = NumberRange.new(2.5, 4)
	ee.Speed = NumberRange.new(5, 25)
	ee.SpreadAngle = Vector2.new(30, 30)
	ee.Acceleration = Vector3.new(0, 12, 0)
	ee.Rate = 90
	ee.Parent = ep
	task.delay(2.5, function() ee.Enabled = false end)
	Debris:AddItem(ep, 7)

	local p = up(1)
	burst(p, { count = 150, speed = 300, life = 0.9, size = 7, spread = 70, c0 = P.white, c1 = P.cyan, grav = -60 })
	burst(p, { count = 40, smoke = true, size = 35, life = 1.8, speed = 130, spread = 85, c0 = P.mint, c1 = P.blue, grav = 3 })

	for i = 1, 3 do
		task.delay(0.22 * i, function()
			shakeCamera(3 - i * 0.6, 0.35)
			screenFlash(0.22, 0.25)
			glow(up(20), 300 + i * 120, (i % 2 == 0) and P.teal or P.white, 0.45, { s0 = 0.3 })
			shockRing(up(0.2), 500 + i * 250, P.cyan, 0.7, 8)
			burst(up(2), { count = 60, speed = 200, life = 0.7, size = 5, spread = 75, grav = -60 })
		end)
	end
end

----------------------------------------------------------------
-- M1: kiếm khí lưỡi liềm (cong, thon hai đầu, gợn sin) + combo 3 hit
----------------------------------------------------------------
local function crescent(root, o)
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
			local pop = math.min(a * 8, 1)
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

local COMBO = {
	{ tilt = math.rad(-32), size = 1.0, dist = 44, life = 0.34, anim = "Slash", busy = 0.38 },
	{ tilt = math.rad(34), size = 1.1, dist = 48, life = 0.34, anim = "Slash", busy = 0.38 },
	{ tilt = math.rad(90), size = 1.55, dist = 60, life = 0.42, anim = "Lunge", busy = 0.62, finisher = true },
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
	handle.Size = Vector3.new(0.4, 1.7, 0.4)
	handle.Color = Color3.fromRGB(18, 42, 90)
	handle.Material = Enum.Material.Metal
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

	mk(Vector3.new(2.2 * W, 0.26, 0.26), 0.95, accent, 0, Enum.PartType.Cylinder, CFrame.Angles(0, math.rad(90), 0))
	mk(Vector3.one * 0.5, 0.95, P.white, 0, Enum.PartType.Ball)
	mk(Vector3.one * 0.55, -1.0, accent, 0, Enum.PartType.Ball)
	local core = mk(Vector3.new(0.12, L, 0.16), 1.1 + L / 2, P.white)

	local beams = bladeFX(core, -L / 2, L / 2 + 0.25, 0.8 * W, blade, true)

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
	emitter(8)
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

	local busy = false
	local comboI, lastHit = 0, 0
	tool.Activated:Connect(function()
		if busy then return end
		busy = true
		local char = tool.Parent
		local root = char and char:FindFirstChild("HumanoidRootPart")

		local now = os.clock()
		if now - lastHit > 1.1 then comboI = 0 end
		comboI = comboI % #COMBO + 1
		lastHit = now
		local step = COMBO[comboI]

		local anim = Instance.new("StringValue") -- Animate mặc định chạy animation chém
		anim.Name = "toolanim"
		anim.Value = step.anim
		anim.Parent = tool

		trailA.Enabled = true
		trailB.Enabled = true
		burstE:Emit(12)
		if root then
			crescent(root, { tilt = step.tilt, size = step.size * W ^ 0.4, dist = step.dist, life = step.life, c1 = blade })
			if step.finisher then
				local fwd = root.CFrame.LookVector
				local gpos = root.Position + fwd * 14 - Vector3.new(0, 2.8, 0)
				glow(gpos + Vector3.new(0, 3, 0), 24, blade, 0.4, { streak = true, s0 = 0.2 })
				shockRing(gpos + Vector3.new(0, 0.2, 0), 46, blade, 0.5, 9)
				column(gpos, 40, 3, blade, 0.35)
				burst(gpos + Vector3.new(0, 1, 0), { count = 16, speed = 80, life = 0.5, size = 3, spread = 80, c1 = blade, grav = -45 })
				shakeCamera(1.1, 0.25)
			end
		end

		task.delay(0.38, function()
			trailA.Enabled = false
			trailB.Enabled = false
		end)
		task.wait(step.busy)
		busy = false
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
-- SKILL CHÍNH
----------------------------------------------------------------
local function runSkill(target)
	local T0 = os.clock()
	local baseFov = Camera.FieldOfView
	local sky = target + Vector3.new(0, CFG.SKY, 0)
	local cc, bloom = makeLightFX()
	local fx2 = extraFX()
	local ctx = { cc = cc, bloom = bloom, fov = baseFov, blur = fx2.blur, exp0 = fx2.exp0, circles = {} }
	rayParams.FilterDescendantsInstances = { fxFolder, player.Character }

	local tpls = { buildSword(P.cyan, P.teal), buildSword(P.teal, P.white), buildSword(P.blue, P.cyan) }
	local giantTpl = buildSword(P.cyan, P.white, true)

	-- Ánh sáng / không khí
	tw(cc, 0.6, { Saturation = 0.25, Contrast = 0.08, Brightness = -0.04, TintColor = P.mint:Lerp(P.white, 0.6) })
	tw(bloom, 0.6, { Intensity = 1.4 })
	tw(Camera, 0.8, { FieldOfView = baseFov + 5 })

	-- Vòng triệu hồi
	local circles = {
		{ c = buildCircle(720, P.cyan, P.teal), pos = sky, spd = 0.7, ang = 0 },
		{ c = buildCircle(420, P.teal, P.white), pos = sky + Vector3.new(0, 12, 0), spd = -1.2, ang = 0 },
		{ c = buildCircle(600, P.cyan, P.teal), pos = target + Vector3.new(0, 0.25, 0), spd = 0.5, ang = 0 },
	}
	local delays = { 0.4, 0.2, 0 }
	for i, e in ipairs(circles) do
		e.c.part.CFrame = CFrame.new(e.pos)
		e.c.emitter.Enabled = false
		e.c.light.Brightness = 0
		task.delay(delays[i], function() circleIn(e.c, 0.6) end)
	end
	column(target, CFG.SKY, 12, P.cyan, 0.9)
	local closeCage = energyCage(target, sky, 300)
	letterbox(true)
	showTitle()

	local mist = Instance.new("ParticleEmitter")
	mist.Texture = TEX_SMOKE
	mist.Color = ColorSequence.new(P.teal, P.blue)
	mist.LightEmission = 0.5
	mist.LightInfluence = 0
	mist.Size = NumberSequence.new({ kp(0, 40), kp(1, 70) })
	mist.Transparency = NumberSequence.new({ kp(0, 0.9), kp(0.3, 0.75), kp(1, 1) })
	mist.Lifetime = NumberRange.new(3, 4)
	mist.Speed = NumberRange.new(5, 12)
	mist.Rate = 25
	mist.Shape = Enum.ParticleEmitterShape.Disc
	mist.Parent = circles[3].c.part

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hl, auraE
	if char and root then
		hl = Instance.new("Highlight")
		hl.FillColor = P.cyan
		hl.OutlineColor = P.white
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.Parent = char
		tw(hl, 0.4, { FillTransparency = 0.65, OutlineTransparency = 0 })
		auraE = Instance.new("ParticleEmitter")
		auraE.Texture = TEX_SPARK
		auraE.Color = ColorSequence.new(P.white, P.cyan)
		auraE.LightEmission = 1
		auraE.LightInfluence = 0
		auraE.Size = NumberSequence.new({ kp(0, 0.6), kp(1, 0) })
		auraE.Lifetime = NumberRange.new(0.6, 1.1)
		auraE.Speed = NumberRange.new(6, 14)
		auraE.SpreadAngle = Vector2.new(25, 25)
		auraE.Rate = 70
		auraE.Parent = root
		for i = 0, 2 do
			task.delay(i * 0.2, function()
				shockRing(root.Position - Vector3.new(0, 2.8, 0), 24 + i * 10, P.cyan, 0.6, 8)
			end)
		end
	end
	shockRing(target + Vector3.new(0, 0.2, 0), 500, P.teal, 0.7, 10)
	glow(target + Vector3.new(0, 6, 0), 70, P.white, 0.6, { streak = true })
	burst(target + Vector3.new(0, 4, 0), { count = 60, speed = 120, life = 0.6, size = 6, spread = 75, grav = -40 })
	shakeCamera(0.8, 0.22)

	ctx.circles = circles
	local conn = RunService.RenderStepped:Connect(function(dt)
		for _, e in ipairs(circles) do
			if e.c.part.Parent then
				e.ang += e.spd * dt * (1 + 10 * math.max(0, 1 - (os.clock() - T0) / 1.2) ^ 2)
				e.c.part.CFrame = CFrame.new(e.pos) * CFrame.Angles(0, e.ang, 0)
				for _, s in ipairs(e.c.spinners) do
					s[1].Rotation = (s[1].Rotation + s[2] * dt) % 360
				end
			end
		end
	end)

	-- Đội hình kiếm: xoắn ốc hướng dương (golden angle) + sóng sin theo chiều cao
	local N = CFG.COUNT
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

	local function swordRun(i, f, emergeAt, launchAt, hit, k)
		waitUntil(T0 + emergeAt)
		local function holdPos(t)
			local off = CFrame.Angles(0, 0.35 * t, 0):VectorToWorldSpace(f.off)
			return sky + off + Vector3.new(0, math.sin(t * 3 + f.a * 3) * 2.2, 0)
		end
		local oD = pointCF(Vector3.zero, Vector3.new(0, -1, 0), f.a)
		local m = tpls[i % 3 + 1]:Clone()
		m:PivotTo(CFrame.new(sky) * oD)
		m.Parent = fxFolder
		m:ScaleTo(0.05)
		materialize(m, 0.3)
		burst(holdPos(os.clock() - T0), { count = 6, speed = 30, life = 0.3, size = 4 })

		-- xuất hiện: xoáy sin rồi vào vị trí treo
		animate(0.35, function(a)
			local e = easeOutBack(a)
			local swirl = Vector3.new(math.sin(a * math.pi * 2 + f.a), 0, math.cos(a * math.pi * 2 + f.a)) * 14 * (1 - a)
			m:PivotTo(CFrame.new(sky:Lerp(holdPos(os.clock() - T0), e) + swirl) * oD)
			m:ScaleTo(k * math.max(a, 0.05))
		end)

		-- treo lơ lửng, quay quanh tâm, rung nhẹ theo sin
		while os.clock() < T0 + launchAt - 0.1 do
			local t = os.clock() - T0
			local wob = CFrame.Angles(math.sin(t * 2.3 + f.a) * 0.07, 0, math.sin(t * 1.9 + f.a * 2) * 0.07)
			m:PivotTo(CFrame.new(holdPos(t)) * oD * wob)
			RunService.RenderStepped:Wait()
		end

		-- lấy đà + xoay mũi về mục tiêu
		local start = holdPos(os.clock() - T0)
		local dir = (hit - start).Unit
		local oA = pointCF(Vector3.zero, dir, f.a)
		local final = hit - dir * (TIP * k - SINK * k)
		local upPos = start + Vector3.new(0, 10, 0)
		animate(0.12, function(a)
			local jit = Vector3.new(math.sin(a * 60 + f.a), math.cos(a * 53), math.sin(a * 47 + 1)) * 0.5
			m:PivotTo(CFrame.new(start:Lerp(upPos, a) + jit) * oD:Lerp(oA, a))
		end)

		-- lao xuống theo đường cong sin
		local dist = (final - upPos).Magnitude
		local dur = dist / rnd(520, 700)
		local side = dir:Cross(Vector3.yAxis)
		if side.Magnitude < 0.1 then side = Vector3.xAxis end
		side = side.Unit
		local amp = rnd(10, 22) * ((math.random() < 0.5) and -1 or 1)
		local waves = rnd(1.5, 2.5)
		local prev, oCur = upPos, oA
		animate(dur, function(a)
			local lat = math.sin(a * math.pi * 2 * waves) * amp * (1 - a) ^ 1.5
			local pos = upPos:Lerp(final, a * a) + side * lat
			local v = pos - prev
			if v.Magnitude > 0.05 then
				local want = pointCF(Vector3.zero, v.Unit, f.a)
				want = want:Lerp(oA, math.clamp((a - 0.78) / 0.22, 0, 1))
				oCur = oCur:Lerp(want, 0.4)
			end
			prev = pos
			m:PivotTo(CFrame.new(pos) * oCur)
		end)
		m:PivotTo(CFrame.new(final) * oA)
		impactSmall(hit, i)

		-- cắm đất rồi tan biến
		task.wait(rnd(0.35, 0.7))
		burst(hit + Vector3.new(0, 8, 0), { count = 8, speed = 40, life = 0.5, size = 3.5, grav = 15 })
		animate(0.25, function(a) m:ScaleTo(k * (1 - a) + 0.05) end)
		m:Destroy()
	end

	for i, f in ipairs(formation) do
		local r = rank[i]
		local ang = math.random() * math.pi * 2
		local rad = (r <= 4) and rnd(0, 4) or math.sqrt(math.random()) * CFG.RADIUS
		local x, z = target.X + math.cos(ang) * rad, target.Z + math.sin(ang) * rad
		local hit = Vector3.new(x, groundAt(x, z, target.Y), z)
		local emergeAt = 0.3 + (i / N) * 0.4
		local launchAt = 1.1 + (r / N) * 1.3
		task.spawn(function()
			local ok, err = pcall(swordRun, i, f, emergeAt, launchAt, hit, rnd(3.5, 5))
			if not ok then warn("VanKiem sword:", err) end
		end)
	end

	-- Mưa sét mảnh
	task.spawn(function()
		waitUntil(T0 + 1.0)
		while os.clock() < T0 + 2.7 do
			local a = rnd(0, math.pi * 2)
			local top = sky + Vector3.new(math.cos(a) * rnd(80, 320), 0, math.sin(a) * rnd(80, 320))
			local ba = rnd(0, math.pi * 2)
			local br = math.sqrt(math.random()) * CFG.RADIUS
			local gx, gz = target.X + math.cos(ba) * br, target.Z + math.sin(ba) * br
			local bot = Vector3.new(gx, groundAt(gx, gz, target.Y), gz)
			lightning(top, bot, (math.random() < 0.5) and P.cyan or P.white, rnd(2.5, 5), 9)
			burst(bot + Vector3.new(0, 3, 0), { count = 8, speed = 60, life = 0.4, size = 3.5, spread = 80, grav = -40 })
			task.wait(0.06 / P.bolts)
		end
	end)

	-- Đại kiếm
	task.spawn(function()
		local ok, err = pcall(function()
			waitUntil(T0 + 1.5)
			local gk = CFG.GIANT
			local hover = sky + Vector3.new(0, 50, 0)
			local oD = pointCF(Vector3.zero, Vector3.new(0, -1, 0), 0)
			local m = giantTpl:Clone()
			m:PivotTo(CFrame.new(hover) * oD)
			m.Parent = fxFolder
			m:ScaleTo(0.3)
			materialize(m, 0.5)

			local chargeP = anchor(hover)
			local ce = Instance.new("ParticleEmitter")
			ce.Texture = TEX_SPARK
			ce.Color = ColorSequence.new(P.white, P.cyan)
			ce.LightEmission = 1
			ce.LightInfluence = 0
			ce.Size = NumberSequence.new({ kp(0, 6), kp(1, 0) })
			ce.Lifetime = NumberRange.new(0.5, 0.7)
			ce.Rate = 300
			ce.Speed = NumberRange.new(100, 140)
			ce.Shape = Enum.ParticleEmitterShape.Sphere
			ce.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
			ce.Parent = chargeP
			glow(hover, 220, P.white, 0.95, { s0 = 0.1, s1 = 1.2 })
			task.spawn(function()
				for _ = 1, 6 do
					shockRing(hover, 500, P.white, 0.55, 6, true, true)
					task.wait(0.14)
				end
			end)

			tw(Camera, 0.85, { FieldOfView = baseFov - 6 }, Enum.EasingStyle.Sine)
			task.spawn(function()
				local t1 = os.clock() + 0.85
				while os.clock() < t1 do
					local a = rnd(0, math.pi * 2)
					local top = sky + Vector3.new(math.cos(a) * 340, 0, math.sin(a) * 340)
					lightning(top, hover, (math.random() < 0.5) and P.white or P.cyan, rnd(2, 4), 8)
					task.wait(0.07 / P.bolts)
				end
			end)
			animate(0.85, function(a)
				local e = a * a * (3 - 2 * a)
				m:ScaleTo(math.max(gk * e, 0.3))
				m:PivotTo(CFrame.new(hover + Vector3.new(0, math.sin(a * 14) * 0.4, 0)) * oD * CFrame.Angles(0, a * a * math.pi * 6, 0))
			end)
			ce.Enabled = false
			Debris:AddItem(chargeP, 1)
			shakeCamera(1.2, 0.3)
			task.wait(0.12)

			local final = target + Vector3.new(0, TIP * gk - gk * 0.5, 0)
			animate(0.2, function(a)
				m:PivotTo(CFrame.new(hover:Lerp(final, a * a * a)) * oD)
			end)
			megaImpact(target, ctx)

			task.wait(1.1)
			burst(target + Vector3.new(0, 60, 0), { count = 80, speed = 150, life = 0.8, size = 8, c0 = P.white, c1 = P.teal, grav = -30 })
			animate(0.4, function(a) m:ScaleTo(gk * (1 - a) + 0.1) end)
			m:Destroy()
		end)
		if not ok then warn("VanKiem giant:", err) end
	end)

	-- Kết thúc
	waitUntil(T0 + 3.7)
	mist.Enabled = false
	for _, e in ipairs(circles) do circleOut(e.c, 0.6) end
	task.wait(0.8)
	conn:Disconnect()
	tw(Camera, 0.5, { FieldOfView = baseFov })
	letterbox(false)
	closeCage()
	endExtraFX(fx2)
	if hl then
		tw(hl, 0.5, { FillTransparency = 1, OutlineTransparency = 1 })
		Debris:AddItem(hl, 0.6)
	end
	if auraE then
		auraE.Enabled = false
		Debris:AddItem(auraE, 2)
	end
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

skinBtn.Activated:Connect(function()
	if isCoolingDown then return end
	setPalette(skinIdx % #SKINS + 1)
	refreshUI()
	give()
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
		local ok, err = pcall(runSkill, pos)
		if not ok then warn("VanKiemUI error:", err) end
	end)

	for s = CFG.COOLDOWN, 1, -1 do
		label.Text = tostring(s) .. "s"
		task.wait(1)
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
