--// VẠN KIẾM QUY TÔNG v2 - nâng cấp toàn diện VFX
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local Camera = workspace.CurrentCamera

local CFG = { COOLDOWN = 8, RADIUS = 240, SKY = 130, GIANT = 18 }
local TIP, SINK = 3.4, 1.6
local isCoolingDown = false

-- Bảng màu
local C_BLUE = Color3.fromRGB(0, 130, 255)
local C_CYAN = Color3.fromRGB(0, 215, 255)
local C_TEAL = Color3.fromRGB(50, 245, 215)
local C_MINT = Color3.fromRGB(160, 255, 240)
local C_WHITE = Color3.fromRGB(250, 255, 255)

local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function rnd(a, b) return a + math.random() * (b - a) end
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

-- Dọn bản cũ
local oldFx = workspace:FindFirstChild("VanKiemFX")
if oldFx then oldFx:Destroy() end
local fxFolder = Instance.new("Folder")
fxFolder.Name = "VanKiemFX"
fxFolder.Parent = workspace
pcall(function() RunService:UnbindFromRenderStep("VanKiemShake") end)
for _, n in ipairs({ "VanKiemCC", "VanKiemBloom", "VanKiemBlur", "VanKiemDOF", "VanKiemRays" }) do
	local o = Lighting:FindFirstChild(n)
	if o then o:Destroy() end
end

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
		l.TextStrokeColor3 = C_CYAN
		l.TextStrokeTransparency = 1
		l.ZIndex = 4
		l.Parent = screenGui
		local sc = Instance.new("UIScale")
		sc.Scale = 1.6
		sc.Parent = l
		return l, sc
	end
	local big, bigS = lbl("萬劍歸宗", 76, C_WHITE, 0)
	local sub, subS = lbl("VẠN KIẾM QUY TÔNG", 24, C_MINT, 64)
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

local btn = Instance.new("TextButton")
btn.Name = "CastBtn"
btn.Size = UDim2.fromOffset(190, 56)
btn.Position = UDim2.new(1, -210, 1, -115)
btn.BackgroundColor3 = C_WHITE
btn.AutoButtonColor = false
btn.Text = ""
btn.ZIndex = 5
btn.ClipsDescendants = true
btn.Parent = screenGui

local bgGrad = Instance.new("UIGradient")
bgGrad.Color = ColorSequence.new(Color3.fromRGB(16, 46, 90), Color3.fromRGB(6, 16, 34))
bgGrad.Rotation = 90
bgGrad.Parent = btn

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = btn

local stroke = Instance.new("UIStroke")
stroke.Color = C_WHITE
stroke.Thickness = 2.5
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stroke.Parent = btn

local strokeGrad = Instance.new("UIGradient")
strokeGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, C_CYAN),
	ColorSequenceKeypoint.new(0.35, C_WHITE),
	ColorSequenceKeypoint.new(0.7, C_TEAL),
	ColorSequenceKeypoint.new(1, C_CYAN),
})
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
label.TextColor3 = C_MINT
label.TextStrokeColor3 = C_BLUE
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

----------------------------------------------------------------
-- RUNG CAMERA + ÁNH SÁNG MÀN HÌNH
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
		total = math.min(total, 6)
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame
			* CFrame.new(rnd(-1, 1) * total, rnd(-1, 1) * total, rnd(-1, 1) * total * 0.5)
			* CFrame.Angles(0, 0, rnd(-1, 1) * total * 0.012)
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

----------------------------------------------------------------
-- HẠT / VỤ NỔ / SÓNG XUNG KÍCH
----------------------------------------------------------------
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

local function burst(pos, o)
	local p = newPart({ Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(pos) })
	local e = Instance.new("ParticleEmitter")
	e.Texture = o.smoke and TEX_SMOKE or TEX_SPARK
	e.Color = ColorSequence.new(o.c0 or C_WHITE, o.c1 or C_CYAN)
	e.LightEmission = o.smoke and 0.2 or 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ kp(0, o.size or 1), kp(1, o.smoke and (o.size or 1) * 1.6 or 0) })
	e.Transparency = NumberSequence.new({ kp(0, o.smoke and 0.55 or 0), kp(0.7, 0.4), kp(1, 1) })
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

local function shockRing(pos, diam, color, dur, thick, both, rev)
	local s0, s1 = diam * 0.15, diam
	if rev then s0, s1 = diam, diam * 0.1 end
	local part = newPart({ Transparency = 1, Size = Vector3.new(s0, 0.2, s0), CFrame = CFrame.new(pos) })
	local strokes = {}
	for _, face in ipairs(both and { Enum.NormalId.Top, Enum.NormalId.Bottom } or { Enum.NormalId.Top }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(256, 256)
		sg.LightInfluence = 0
		sg.Brightness = 4
		sg.Parent = part
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(0.88, 0.88)
		f.BackgroundTransparency = 1
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
		local st = Instance.new("UIStroke")
		st.Thickness = thick or 12
		st.Color = color
		st.Parent = f
		f.Parent = sg
		table.insert(strokes, st)
	end
	tw(part, dur, { Size = Vector3.new(s1, 0.2, s1) })
	for _, st in ipairs(strokes) do
		tw(st, dur, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	Debris:AddItem(part, dur + 0.05)
end

local function blastBall(pos, diam, color, dur, trans0)
	local b = newPart({
		Shape = Enum.PartType.Ball, Color = color, Transparency = trans0 or 0.15,
		Size = Vector3.one * diam * 0.1, CFrame = CFrame.new(pos),
	})
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = 6
	l.Range = math.min(diam * 1.4, 60)
	l.Parent = b
	tw(b, dur, { Size = Vector3.one * diam, Transparency = 1 })
	tw(l, dur, { Brightness = 0 })
	Debris:AddItem(b, dur + 0.05)
end

local function pillar(pos, h, r, color, dur)
	local p = newPart({
		Shape = Enum.PartType.Cylinder, Color = color, Transparency = 0.2,
		Size = Vector3.new(h, r * 2, r * 2),
		CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	})
	tw(p, dur, { Size = Vector3.new(h, 0.2, 0.2), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(p, dur + 0.05)
end

local function lightning(a, b, color, thick, segs)
	local dir = b - a
	local u = dir.Unit
	local p1 = u:Cross(Vector3.yAxis)
	if p1.Magnitude < 0.1 then p1 = Vector3.xAxis end
	p1 = p1.Unit
	local p2 = u:Cross(p1)
	local jit = dir.Magnitude / segs * 0.6
	local pts = { a }
	for i = 1, segs - 1 do
		table.insert(pts, a + dir * (i / segs) + p1 * rnd(-jit, jit) + p2 * rnd(-jit, jit))
	end
	table.insert(pts, b)
	for i = 1, #pts - 1 do
		local q0, q1 = pts[i], pts[i + 1]
		local len = (q1 - q0).Magnitude
		local cf = CFrame.lookAt((q0 + q1) / 2, q1)
		local outer = newPart({ Size = Vector3.new(thick, thick, len), CFrame = cf, Color = color, Transparency = 0.2 })
		local inner = newPart({ Size = Vector3.new(thick * 0.4, thick * 0.4, len), CFrame = cf, Color = C_WHITE })
		tw(outer, 0.2, { Transparency = 1, Size = Vector3.new(thick * 0.2, thick * 0.2, len) })
		tw(inner, 0.2, { Transparency = 1, Size = Vector3.new(thick * 0.1, thick * 0.1, len) })
		Debris:AddItem(outer, 0.25)
		Debris:AddItem(inner, 0.25)
	end
end

local function cracks(pos, n, len)
	local list = {}
	local base = pos + Vector3.new(0, 0.2, 0)
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + rnd(-0.2, 0.2)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = newPart({ Color = C_WHITE, Size = Vector3.new(3, 0.5, 0.1), CFrame = CFrame.lookAt(base, base + dir) })
		table.insert(list, { p = p, dir = dir, l = len * rnd(0.6, 1.2) })
	end
	task.spawn(function()
		animate(0.2, function(a)
			for _, c in ipairs(list) do
				local l = math.max(c.l * a, 0.1)
				c.p.Size = Vector3.new(3, 0.5, l)
				c.p.CFrame = CFrame.lookAt(base + c.dir * (l / 2), base + c.dir * l)
			end
		end)
		for _, c in ipairs(list) do
			tw(c.p, 1.1, { Transparency = 1, Color = C_CYAN, Size = Vector3.new(0.4, 0.5, c.l) })
			Debris:AddItem(c.p, 1.2)
		end
	end)
end

local function debris(pos, n, spread, h, ps)
	local list = {}
	for _ = 1, n do
		local s = rnd(0.5, 1.5) * (ps or 1)
		local p = newPart({
			Size = Vector3.new(s, s * rnd(0.6, 1.2), s * rnd(0.8, 1.2)),
			Material = Enum.Material.Slate, Color = Color3.fromRGB(55, 72, 95), CFrame = CFrame.new(pos),
		})
		local a, r = rnd(0, math.pi * 2), rnd(0.3, 1) * spread
		table.insert(list, {
			p = p, from = pos, to = pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r),
			h = h * rnd(0.6, 1.2), life = rnd(0.45, 0.8), done = false,
			spin = Vector3.new(rnd(-8, 8), rnd(-8, 8), rnd(-8, 8)),
		})
	end
	task.spawn(function()
		local t0, alive = os.clock(), true
		while alive do
			alive = false
			local t = os.clock() - t0
			for _, d in ipairs(list) do
				local a = t / d.life
				if a < 1 then
					alive = true
					local p2 = d.from:Lerp(d.to, a) + Vector3.new(0, 4 * d.h * a * (1 - a), 0)
					d.p.CFrame = CFrame.new(p2) * CFrame.Angles(d.spin.X * t, d.spin.Y * t, d.spin.Z * t)
				elseif not d.done then
					d.done = true
					tw(d.p, 0.25, { Size = Vector3.zero, Transparency = 1 })
					Debris:AddItem(d.p, 0.3)
				end
			end
			if alive then RunService.Heartbeat:Wait() end
		end
	end)
end

----------------------------------------------------------------
-- VÒNG TRIỆU HỒI (SurfaceGui: vòng nét, vòng đứt, sao 8 cánh, ký tự cổ)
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
			st.Color = C_WHITE
			st.LineJoinMode = Enum.LineJoinMode.Miter
			st.Parent = f
			local g = Instance.new("UIGradient")
			g.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, ca),
				ColorSequenceKeypoint.new(0.5, C_WHITE),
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
		core.BackgroundColor3 = C_WHITE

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
			l.TextColor3 = C_WHITE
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
	e.Color = ColorSequence.new(ca, C_WHITE)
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
-- KIẾM (lõi trắng + hào quang ellipsoid + chắn + chuôi + trail + hạt)
----------------------------------------------------------------
local function buildSword(blade, accent, big)
	local m = Instance.new("Model")
	m.Name = "Sword"

	local function add(size, y, color, mat, trans, sphere)
		local p = newPart({
			Size = size, CFrame = CFrame.new(0, y, 0), Color = color,
			Material = mat, Transparency = trans, Parent = m,
		})
		if sphere then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
		return p
	end

	local core = add(Vector3.new(0.16, 6.0, 0.34), 0, C_WHITE, Enum.Material.Neon, 0)
	add(Vector3.new(0.5, 6.8, 1.4), 0.2, blade, Enum.Material.Neon, 0.35, true)
	add(Vector3.new(0.3, 0.3, 2.6), -2.9, accent, Enum.Material.Neon, 0)
	add(Vector3.new(0.55, 0.55, 0.55), -2.9, C_WHITE, Enum.Material.Neon, 0, true)
	add(Vector3.new(0.26, 1.5, 0.26), -3.75, Color3.fromRGB(20, 50, 100), Enum.Material.Metal, 0)
	add(Vector3.new(0.55, 0.55, 0.55), -4.65, accent, Enum.Material.Neon, 0, true)
	m.PrimaryPart = core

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
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.4, blade),
		ColorSequenceKeypoint.new(1, C_BLUE),
	})
	trail.Transparency = NumberSequence.new({ kp(0, 0.1), kp(1, 1) })
	trail.WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0.15) })
	trail.Parent = core

	local b0 = Instance.new("Attachment")
	b0.Position = Vector3.new(0, 3.4, 1.8)
	b0.Parent = core
	local b1 = Instance.new("Attachment")
	b1.Position = Vector3.new(0, 3.4, -1.8)
	b1.Parent = core
	local t2 = Instance.new("Trail")
	t2.Attachment0 = b0
	t2.Attachment1 = b1
	t2.Lifetime = 0.45
	t2.MinLength = 0.05
	t2.FaceCamera = false
	t2.LightEmission = 1
	t2.LightInfluence = 0
	t2.Color = ColorSequence.new(blade, C_BLUE)
	t2.Transparency = NumberSequence.new({ kp(0, 0.35), kp(1, 1) })
	t2.WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0) })
	t2.Parent = core

	local e = Instance.new("ParticleEmitter")
	e.Texture = TEX_SPARK
	e.Color = ColorSequence.new(C_WHITE, blade)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ kp(0, 0.5), kp(1, 0) })
	e.Lifetime = NumberRange.new(0.3, 0.6)
	e.Rate = big and 80 or 16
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

local tplA = buildSword(C_CYAN, C_TEAL)
local tplB = buildSword(C_TEAL, C_WHITE)
local tplC = buildSword(C_BLUE, C_CYAN)
local giantTpl = buildSword(C_CYAN, C_WHITE, true)

----------------------------------------------------------------
-- VA CHẠM
----------------------------------------------------------------
local function materialize(m, t)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local o = d.Transparency
			d.Transparency = 1
			tw(d, t, { Transparency = o })
		end
	end
end

local function beamUp(pos, h)
	local r = 14
	local rot = CFrame.Angles(0, 0, math.rad(90))
	local p = newPart({
		Shape = Enum.PartType.Cylinder, Color = C_CYAN, Transparency = 0.3,
		Size = Vector3.new(1, r * 2, r * 2), CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0)) * rot,
	})
	tw(p, 0.45, { Size = Vector3.new(h, r * 2, r * 2), CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * rot }, Enum.EasingStyle.Quint)
	task.delay(0.45, function() tw(p, 0.5, { Size = Vector3.new(h, 0.5, 0.5), Transparency = 1 }) end)
	Debris:AddItem(p, 1.1)
end

local function energyCage(target, sky, r)
	local holder = newPart({ Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(target) })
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
		b.Color = ColorSequence.new(C_WHITE, C_CYAN)
		b.Transparency = NumberSequence.new({ kp(0, 0.3), kp(1, 0.7) })
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 1
		b.Width0 = 0
		b.Width1 = 0
		b.Parent = holder
		table.insert(beams, b)
		task.delay(i * 0.02, function()
			tw(b, 0.4, { Width0 = 6, Width1 = 6 }, Enum.EasingStyle.Back)
		end)
	end
	return function()
		for _, b in ipairs(beams) do tw(b, 0.5, { Width0 = 0, Width1 = 0 }) end
		Debris:AddItem(holder, 0.7)
	end
end

local function impactSmall(pos, idx)
	local p = pos + Vector3.new(0, 0.4, 0)
	burst(p, { count = 14, speed = 90, life = 0.45, size = 4.5, spread = 80, c0 = C_WHITE, c1 = C_CYAN })
	shockRing(pos + Vector3.new(0, 0.15, 0), 40, (idx % 2 == 0) and C_TEAL or C_CYAN, 0.4, 12)
	pillar(pos, 60, 4, (idx % 2 == 0) and C_TEAL or C_CYAN, 0.35)
	blastBall(pos + Vector3.new(0, 6, 0), 30, C_WHITE, 0.2, 0.2)
	task.delay(0.08, function() shockRing(pos + Vector3.new(0, 0.15, 0), 70, C_WHITE, 0.45, 6) end)
	if idx % 3 == 0 then debris(pos, 3, 20, 12, 3) end
	if idx % 6 == 0 then
		burst(p, { count = 5, smoke = true, size = 15, life = 0.9, speed = 30, spread = 90, c0 = C_MINT, c1 = C_BLUE, grav = 2 })
	end
	if (Camera.CFrame.Position - pos).Magnitude < 600 then shakeCamera(0.3, 0.12) end
end

local function megaImpact(pos, ctx)
	screenFlash(0.7, 0.55)
	ctx.blur.Size = 28
	tw(ctx.blur, 0.7, { Size = 0 })
	Lighting.ExposureCompensation = ctx.exp0 + 1.5
	tw(Lighting, 0.9, { ExposureCompensation = ctx.exp0 - 0.4 })
	ctx.bloom.Intensity = 3.2
	tw(ctx.bloom, 0.9, { Intensity = 1 })
	ctx.cc.Brightness = 0.3
	ctx.cc.Contrast = 0.35
	tw(ctx.cc, 0.6, { Brightness = -0.04, Contrast = 0.08 })
	shakeCamera(4.5, 0.75)
	Camera.FieldOfView = ctx.fov + 18
	tw(Camera, 0.7, { FieldOfView = ctx.fov + 5 })

	blastBall(pos + Vector3.new(0, 40, 0), 460, C_WHITE, 0.35, 0.05)
	blastBall(pos + Vector3.new(0, 30, 0), 720, C_TEAL, 0.5, 0.4)

	local dome = newPart({
		Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = C_CYAN,
		Transparency = 0.3, Size = Vector3.one * 4, CFrame = CFrame.new(pos),
	})
	tw(dome, 0.8, { Size = Vector3.one * 760, Transparency = 1 })
	Debris:AddItem(dome, 0.9)

	local rings = { { 1100, C_WHITE }, { 850, C_CYAN }, { 600, C_TEAL } }
	for i, r in ipairs(rings) do
		task.delay((i - 1) * 0.07, function()
			shockRing(pos + Vector3.new(0, 0.2, 0), r[1], r[2], 0.9, 8)
		end)
	end

	pillar(pos, 700, 70, C_CYAN, 0.9)
	pillar(pos, 700, 30, C_WHITE, 0.7)
	cracks(pos, 24, 380)
	debris(pos, 50, 340, 100, 6)

	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2 + rnd(-0.2, 0.2)
		local r = rnd(120, 360)
		lightning(pos + Vector3.new(0, 500, 0), pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), (i % 2 == 0) and C_WHITE or C_CYAN, rnd(8, 14), 10)
	end

	local glyph = buildCircle(380, C_WHITE, C_CYAN)
	glyph.part.CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0))
	circleIn(glyph, 0.25)
	table.insert(ctx.circles, { c = glyph, pos = pos + Vector3.new(0, 0.3, 0), spd = -0.8, ang = 0 })
	task.delay(2.2, function() circleOut(glyph, 0.8) end)

	local ep = newPart({ Transparency = 1, Size = Vector3.new(500, 2, 500), CFrame = CFrame.new(pos + Vector3.new(0, 5, 0)) })
	local ee = Instance.new("ParticleEmitter")
	ee.Texture = TEX_SPARK
	ee.Color = ColorSequence.new(C_WHITE, C_TEAL)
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

	local p = pos + Vector3.new(0, 1, 0)
	burst(p, { count = 150, speed = 300, life = 0.9, size = 7, spread = 70, c0 = C_WHITE, c1 = C_CYAN })
	burst(p, { count = 40, smoke = true, size = 35, life = 1.8, speed = 130, spread = 85, c0 = C_MINT, c1 = C_BLUE, grav = 3 })

	for i = 1, 3 do
		task.delay(0.22 * i, function()
			shakeCamera(3 - i * 0.6, 0.35)
			screenFlash(0.25, 0.25)
			blastBall(pos + Vector3.new(0, 20, 0), 300 + i * 120, (i % 2 == 0) and C_TEAL or C_WHITE, 0.4, 0.3)
			shockRing(pos + Vector3.new(0, 0.2, 0), 500 + i * 250, C_CYAN, 0.7, 8)
			burst(pos + Vector3.new(0, 2, 0), { count = 60, speed = 200, life = 0.7, size = 5, spread = 75 })
			debris(pos, 14, 280, 70, 5)
		end)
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

	-- Ánh sáng / không khí
	tw(cc, 0.6, { Saturation = 0.25, Contrast = 0.08, Brightness = -0.04, TintColor = Color3.fromRGB(205, 240, 255) })
	tw(bloom, 0.6, { Intensity = 1.4 })
	tw(Camera, 0.8, { FieldOfView = baseFov + 5 })

	-- Vòng triệu hồi
	local circles = {
		{ c = buildCircle(720, C_CYAN, C_TEAL), pos = sky, spd = 0.7, ang = 0 },
		{ c = buildCircle(420, C_TEAL, C_WHITE), pos = sky + Vector3.new(0, 12, 0), spd = -1.2, ang = 0 },
		{ c = buildCircle(600, C_CYAN, C_TEAL), pos = target + Vector3.new(0, 0.25, 0), spd = 0.5, ang = 0 },
	}
	-- animation xuất hiện: vòng đất -> vòng giữa -> vòng trời, cột sáng bắn lên
	local delays = { 0.4, 0.2, 0 }
	for i, e in ipairs(circles) do
		e.c.part.CFrame = CFrame.new(e.pos)
		e.c.emitter.Enabled = false
		e.c.light.Brightness = 0
		task.delay(delays[i], function() circleIn(e.c, 0.6) end)
	end
	beamUp(target, CFG.SKY)
	local closeCage = energyCage(target, sky, 300)
	letterbox(true)
	showTitle()

	local mist = Instance.new("ParticleEmitter")
	mist.Texture = TEX_SMOKE
	mist.Color = ColorSequence.new(C_TEAL, C_BLUE)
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
		hl.FillColor = C_CYAN
		hl.OutlineColor = C_WHITE
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.Parent = char
		tw(hl, 0.4, { FillTransparency = 0.65, OutlineTransparency = 0 })
		auraE = Instance.new("ParticleEmitter")
		auraE.Texture = TEX_SPARK
		auraE.Color = ColorSequence.new(C_WHITE, C_CYAN)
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
				shockRing(root.Position - Vector3.new(0, 2.8, 0), 24 + i * 10, C_CYAN, 0.6, 8)
			end)
		end
	end
	shockRing(target + Vector3.new(0, 0.2, 0), 500, C_TEAL, 0.7, 10)
	burst(target + Vector3.new(0, 4, 0), { count = 60, speed = 120, life = 0.6, size = 6, spread = 75 })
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

	-- Đội hình kiếm: 3 vòng (8 + 16 + 24)
	local formation = {}
	local rings = { { 10, 55 }, { 20, 110 }, { 30, 165 }, { 40, 225 } }
	for ri, r in ipairs(rings) do
		for k = 0, r[1] - 1 do
			local a = (k / r[1]) * math.pi * 2 + ri * 0.4
			table.insert(formation, { off = Vector3.new(math.cos(a) * r[2], 0, math.sin(a) * r[2]), a = a })
		end
	end
	local N = #formation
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
		local hold = sky + f.off
		local oD = pointCF(Vector3.zero, Vector3.new(0, -1, 0), f.a)
		local m = ({ tplA, tplB, tplC })[i % 3 + 1]:Clone()
		m:PivotTo(CFrame.new(sky) * oD)
		m.Parent = fxFolder
		m:ScaleTo(0.05)
		materialize(m, 0.3)
		burst(hold, { count = 6, speed = 30, life = 0.3, size = 4 })

		animate(0.3, function(a)
			m:PivotTo(CFrame.new(sky:Lerp(hold, easeOutBack(a))) * oD)
			m:ScaleTo(k * math.max(a, 0.05))
		end)

		-- treo lơ lửng
		local phase = f.a * 3
		while os.clock() < T0 + launchAt - 0.1 do
			m:PivotTo(CFrame.new(hold + Vector3.new(0, math.sin(os.clock() * 3 + phase) * 2, 0)) * oD)
			RunService.RenderStepped:Wait()
		end

		-- lấy đà + xoay mũi về mục tiêu
		local dir = (hit - hold).Unit
		local oA = pointCF(Vector3.zero, dir, f.a)
		local final = hit - dir * (TIP * k - SINK * k)
		local upPos = hold + Vector3.new(0, 10, 0)
		animate(0.1, function(a)
			local jit = Vector3.new(rnd(-0.6, 0.6), rnd(-0.6, 0.6), rnd(-0.6, 0.6))
			m:PivotTo(CFrame.new(hold:Lerp(upPos, a) + jit) * oD:Lerp(oA, a))
		end)

		-- lao xuống
		local dur = (final - upPos).Magnitude / rnd(850, 1050)
		animate(dur, function(a)
			m:PivotTo(CFrame.new(upPos:Lerp(final, a * a)) * oA)
		end)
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

	task.spawn(function()
		waitUntil(T0 + 1.0)
		while os.clock() < T0 + 2.7 do
			local a = rnd(0, math.pi * 2)
			local top = sky + Vector3.new(math.cos(a) * rnd(80, 320), 0, math.sin(a) * rnd(80, 320))
			local ba = rnd(0, math.pi * 2)
			local br = math.sqrt(math.random()) * CFG.RADIUS
			local gx, gz = target.X + math.cos(ba) * br, target.Z + math.sin(ba) * br
			local bot = Vector3.new(gx, groundAt(gx, gz, target.Y), gz)
			lightning(top, bot, (math.random() < 0.5) and C_CYAN or C_WHITE, rnd(2.5, 5), 9)
			burst(bot + Vector3.new(0, 3, 0), { count = 8, speed = 60, life = 0.4, size = 3.5, spread = 80 })
			task.wait(0.06)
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

			local chargeP = newPart({ Transparency = 1, Size = Vector3.one * 140, CFrame = CFrame.new(hover) })
			local ce = Instance.new("ParticleEmitter")
			ce.Texture = TEX_SPARK
			ce.Color = ColorSequence.new(C_WHITE, C_CYAN)
			ce.LightEmission = 1
			ce.LightInfluence = 0
			ce.Size = NumberSequence.new({ kp(0, 6), kp(1, 0) })
			ce.Lifetime = NumberRange.new(0.5, 0.7)
			ce.Rate = 300
			ce.Speed = NumberRange.new(100, 140)
			ce.Shape = Enum.ParticleEmitterShape.Sphere
			ce.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
			ce.Parent = chargeP
			task.spawn(function()
				for _ = 1, 6 do
					shockRing(hover, 500, C_WHITE, 0.55, 6, true, true)
					task.wait(0.14)
				end
			end)

			tw(Camera, 0.85, { FieldOfView = baseFov - 6 }, Enum.EasingStyle.Sine)
			task.spawn(function()
				local t1 = os.clock() + 0.85
				while os.clock() < t1 do
					local a = rnd(0, math.pi * 2)
					local top = sky + Vector3.new(math.cos(a) * 340, 0, math.sin(a) * 340)
					lightning(top, hover, (math.random() < 0.5) and C_WHITE or C_CYAN, rnd(2, 4), 8)
					task.wait(0.07)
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
			burst(target + Vector3.new(0, 60, 0), { count = 80, speed = 150, life = 0.8, size = 8, c0 = C_WHITE, c1 = C_TEAL, grav = 25 })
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
	tw(cc, 0.6, { Saturation = 0, Contrast = 0, Brightness = 0, TintColor = C_WHITE })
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
	label.TextColor3 = C_MINT
	fill.Size = UDim2.fromScale(0, 1)
	scale.Scale = 1.15
	tw(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	isCoolingDown = false
end)
