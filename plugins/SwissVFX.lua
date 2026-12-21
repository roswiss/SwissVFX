-- Swiss VFX | Timeline and effect authoring for Roblox Studio.
local rs = game:GetService("RunService")
if not rs:IsEdit() then
	return
end
-- selene: allow(global_usage)
local editor = _G
local tool = editor.SwissVFXTool
if editor.SwissVFX then
	if not tool then
		return -- A restart is needed for older sessions.
	end
	editor.SwissVFX.dispose()
end
local vfx = {}
local storage = game:GetService("ServerStorage")
local replicated = game:GetService("ReplicatedStorage")
local history = game:GetService("ChangeHistoryService")
local selection = game:GetService("Selection")
local encoding = game:GetService("EncodingService")
local connections = {}
local function listen(signal, fn)
	table.insert(connections, signal:Connect(fn))
end
local function loop()
	return assert(editor.SwissLoop, "Swiss Loop is unavailable")
end
local function folder(root, name, make)
	local child = root and root:FindFirstChild(name)
	if child then
		assert(child:IsA("Folder"), "Name conflict: " .. name)
	end
	if not child and make then
		child = Instance.new("Folder")
		child.Name = name
		child.Parent = root
	end
	return child
end
local function sheet(target, clip, make)
	if not target then
		return nil
	end
	local top = folder(storage, "SwissVFX", make)
	local rig = folder(top, target.Name, make)
	if rig and rig:GetAttribute("Target") and rig:GetAttribute("Target") ~= target:GetFullName() then
		error("Ambiguous model name", 0)
	end
	if rig and make then
		rig:SetAttribute("Target", target:GetFullName())
	end
	return folder(rig, clip and clip.Name or "Free Preview", make)
end
local function rows(page)
	local result = {}
	if page then
		for _, t in page:GetChildren() do
			if t:IsA("Folder") and t:FindFirstChild("Source") then
				table.insert(result, t)
			end
		end
	end
	table.sort(result, function(a, b)
		return a.Name < b.Name
	end)
	return result
end
function vfx.count(target, clip)
	return #rows(sheet(target, clip))
end
local function findAnchor(target, name)
	if not name or name == "" or name == "@pivot" then
		return target
	end
	local a = target:FindFirstChild(name, true)
	assert(a and (a:IsA("Attachment") or a:IsA("BasePart")), "Missing anchor: " .. name)
	return a
end
-- BEGIN SwissFollow
local SwissFollow = (function()
	--!nonstrict

	local follow = {}

	function follow.skip(track, air, detail, lite)
		local motion = track:GetAttribute("Motion")
		if air and (motion == "groundRing" or motion == "landingDust" or motion == "jetWash") then
			return true
		end
		if motion == "radialStorm" then
			return lite or detail <= 0.25
		end
		if detail <= 0.25 then
			return motion == "electricArc"
				or motion == "ribbon"
				or track.Source:IsA("Light")
				or track.Source:IsA("Trail")
		end
		return false
	end

	function follow.configure(p, t, air, detail)
		if p:IsA("ParticleEmitter") then
			local free = t:GetAttribute("SwissFree")
			if free == nil then
				free = not p.LockedToPart and t:GetAttribute("Surface") == "glint"
			end
			if air then
				p.LockedToPart = not free
				if free then
					p.Lifetime = NumberRange.new(math.min(0.06, p.Lifetime.Min), math.min(0.105, p.Lifetime.Max))
				end
			end
			p.Rate *= detail
		elseif p:IsA("Trail") and air then
			p.Lifetime = math.min(p.Lifetime, 0.09)
			p.MaxLength = if p.MaxLength > 0 then math.min(7, p.MaxLength) else 7
		elseif p:IsA("Beam") and detail < 1 then
			p.Segments = math.max(1, math.ceil(p.Segments * detail))
		end
	end

	-- Keep preview effects separate from the target.

	function follow.mount(scene, entries)
		local group = Instance.new("Model")
		group.Name = scene.Name .. " · Follow"
		group.Archivable = false
		group:SetAttribute("_SwissLoopPreview", true)
		scene.Parent = group
		group.PrimaryPart = scene
		group.Parent = workspace
		local free
		local last = scene.CFrame
		local function reset()
			for _, e in entries do
				if e.path then
					table.clear(e.path.points)
					table.clear(e.path.times)
					for _, pair in e.path.strips do
						for _, line in pair do
							line.Enabled = false
						end
					end
				end
				if e.p:IsA("Trail") or e.p:IsA("ParticleEmitter") then
					e.p:Clear()
				end
				if e.free then
					table.clear(e.origins)
					for _, item in e.pool do
						if item.label then
							item.label.ImageTransparency = 1
						else
							item.decal.Transparency = 1
						end
					end
				end
			end
		end
		return {
			move = function(cf)
				if cf == last or not scene.Parent then
					return
				end
				if (cf.Position - last.Position).Magnitude > 24 then
					reset()
				end
				group:PivotTo(cf)
				last = cf
			end,
			release = function(part)
				if not free then
					free = Instance.new("Folder")
					free.Name = "SwissFX · Sparks"
					free.Archivable = false
					free:SetAttribute("_SwissLoopPreview", true)
					free.Parent = workspace
				end
				part.Parent = free
			end,
			clear = function()
				if free then
					free:Destroy()
				end
				group:Destroy()
			end,
		}
	end
	return follow
end)()
-- END SwissFollow
local function world(a)
	if a:IsA("Bone") then
		return a.TransformedWorldCFrame
	end
	if a:IsA("Attachment") then
		return a.WorldCFrame
	end
	return a:GetPivot()
end
local function timesOf(t)
	local a = {}
	for str in string.gmatch(t:GetAttribute("Times") or "0", "[^,]+") do
		local n = tonumber(str)
		if n and n >= 0 then
			table.insert(a, n)
		end
	end
	table.sort(a)
	return a
end
local function setTimes(t, list)
	assert(#list >= 1 and #list <= 128, "Specify 1 to 128 key times")
	local nums = {}
	for _, n in list do
		assert(type(n) == "number" and n >= 0 and n <= 600, "Invalid time")
		table.insert(nums, n)
	end
	table.sort(nums)
	local text = {}
	for i, n in nums do
		if i == 1 or n - nums[i - 1] > 0.00001 then
			table.insert(text, string.format("%.6f", n))
		end
	end
	t:SetAttribute("Times", table.concat(text, ","))
end
local function touch()
	vfx.dirty = true
	vfx.redraw = true
end
-- Cache only textures used by this session.
local chunks, images, cache = {}, {}, {}
function vfx.receive(id, width, height, index, last, chunk)
	if index == 1 then
		chunks[id] = {}
	end
	local parts = assert(chunks[id], "First texture chunk missing")
	assert(index == #parts + 1 and width <= 1024 and height <= 1024, "Invalid texture chunk")
	parts[index] = chunk
	if last then
		local buf = encoding:Base64Decode(buffer.fromstring(table.concat(parts)))
		chunks[id] = nil
		assert(buffer.len(buf) == width * height * 4, "Incomplete image data")
		local data =
			buffer.tostring(encoding:Base64Encode(encoding:CompressBuffer(buf, Enum.CompressionAlgorithm.Zstd)))
		cache[id] = { width, height, data }
		pcall(function()
			tool.owner:SetSetting("SwissVFX" .. id, cache[id])
		end)
		touch()
	end
	return true
end
-- Build each procedural texture once per session.
local function surfaceFor(name)
	if images[name] then
		return images[name]
	end
	local pearl = name == "pearlBubble"
	local n = 1024
	local bytes = buffer.create(n * n * 4)
	local function bell(d)
		return math.exp(-d * d)
	end
	local function puffDistance(u, v, x, y, r)
		return math.sqrt((u - x) ^ 2 + (v - y) ^ 2) - r
	end
	local function blend(a, b)
		local k = math.max(0.095 - math.abs(a - b), 0)
		return math.min(a, b) - k * k / 0.38
	end
	for y = 0, n - 1 do
		local v = 2 * (y + 0.5) / n - 1
		for x = 0, n - 1 do
			local u = 2 * (x + 0.5) / n - 1
			local r2 = u * u + v * v
			if r2 > 0.998 or (name == "pulseEdge" and r2 < 0.33) then
				continue
			end
			local r = math.sqrt(r2)
			local a, red, green, blue
			if name == "glint" then
				local ax, az = math.abs(u), math.abs(v)
				local d = (ax ^ 0.39 + (az * 0.86) ^ 0.39)
				local core = math.clamp((0.81 - d) * 25, 0, 1)
				local ray = bell(ax / 0.015) * bell(az / 0.57) + bell(az / 0.015) * bell(ax / 0.48)
				local warmth = bell(r / 0.285)
				local light = math.min(1, core + 0.75 * ray + 0.25 * warmth)
				a = math.min(1, light + 0.46 * warmth + 0.15 * bell(r / 0.61)) * math.clamp((1 - r) * 9, 0, 1)
				red = 255
				green = 171 + 84 * light
				blue = 48 + 207 * light
			elseif name == "cloudPuff" then
				local d = puffDistance(u, v, -0.12, -0.115, 0.51)
				d = blend(d, puffDistance(u, v, 0.32, 0.012, 0.416))
				d = blend(d, puffDistance(u, v, -0.524, 0.125, 0.347))
				d = blend(d, puffDistance(u, v, 0.654, 0.165, 0.233))
				d = blend(d, puffDistance(u, v, 0.016, 0.181, 0.398))
				if d > 0.14 then
					continue
				end
				local light = math.clamp(0.73 - 0.58 * v + 0.18 * bell((d + 0.045) / 0.042), 0, 1)
				a = (0.72 * math.clamp(0.47 - d * 18, 0, 1) + 0.28 * math.clamp(0.55 - d * 4, 0, 1))
					* math.clamp(0.9 - v * 0.64, 0, 1)
				red = 174 + 81 * light
				green = 216 + 39 * light
				blue = 255
			elseif pearl then
				if r > 0.936 then
					continue
				end
				local edge = math.clamp((0.934 - r) * n * 0.45, 0, 1)
				local rim = bell((r - 0.886) / 0.032)
				local shine = bell((r - 0.716) / 0.061) * bell((u + 0.38) / 0.28) * (v < 0 and 1 or 0)
				local spot = bell((u + 0.12) / 0.074) * bell((v + 0.48) / 0.074)
				local lower = bell((r - 0.798) / 0.09) * bell((u - 0.54) / 0.37) * (v > 0 and 1 or 0)
				local spec = math.min(1, 1.5 * shine + 1.4 * spot + lower + 0.63 * rim)
				a = edge * math.min(1, 0.08 + 0.38 * r ^ 5 + spec + 0.52 * bell((r - 0.92) / 0.024))
				red = 50 + 205 * spec
				green = 201 + 54 * spec
				blue = 244 + 11 * spec
			else
				local d = r - 0.866
				local arc = math.max(0, math.cos(3 * math.atan2(v, u) + 0.6)) ^ 2
				local main = bell(d / 0.019)
				local inner = arc * bell((r - 0.768) / 0.012)
				a = math.min(1, main + 0.36 * bell(d / 0.065) + 0.84 * inner)
				red = 98 + 157 * main
				green = 255
				blue = 222 + 33 * main
			end
			local index = (y * n + x) * 4
			buffer.writeu8(bytes, index, red)
			buffer.writeu8(bytes, index + 1, green)
			buffer.writeu8(bytes, index + 2, blue)
			buffer.writeu8(bytes, index + 3, math.round(a * 255))
		end
	end
	local size = Vector2.new(n, n)
	local im = assert(game:GetService("AssetService"):CreateEditableImage({ Size = size }), "Image memory exhausted")
	im:WritePixelsBuffer(Vector2.zero, size, bytes)
	images[name] = im
	return im
end
function vfx.surfacePixels(name)
	local im = surfaceFor(name)
	return im:ReadPixelsBuffer(Vector2.zero, im.Size)
end
local function imageFor(id)
	if not id then
		return nil
	end
	if images[id] then
		return images[id]
	end
	local item = cache[id] or tool.owner:GetSetting("SwissVFX" .. id)
	if not item then
		return nil
	end
	local size = Vector2.new(item[1], item[2])
	local buf =
		encoding:DecompressBuffer(encoding:Base64Decode(buffer.fromstring(item[3])), Enum.CompressionAlgorithm.Zstd)
	local im = game:GetService("AssetService"):CreateEditableImage({ Size = size })
	if im then
		im:WritePixelsBuffer(Vector2.zero, size, buf)
		images[id] = im
	end
	return im
end
local function copyOf(src)
	local allowed = src:IsA("ParticleEmitter")
		or src:IsA("Beam")
		or src:IsA("Trail")
		or src:IsA("Light")
		or src:IsA("MeshPart")
		or src:IsA("Part")
	assert(allowed, "Select an effect, light or MeshPart")
	local obj = assert(src:Clone(), "Cannot copy this effect")
	obj:ClearAllChildren()
	if obj:IsA("BasePart") then
		obj.Anchored = true
		obj.CanCollide = false
		obj.CanTouch = false
		obj.CanQuery = false
		obj.CastShadow = false
		obj.CFrame = CFrame.identity
	else
		obj.Enabled = false
	end
	if obj:IsA("Trail") or obj:IsA("Beam") then
		obj.Attachment0 = nil
		obj.Attachment1 = nil
	end
	return obj
end
local function vector(v)
	return Vector3.new(v[1], v[2], v[3])
end
local function setAxis(at, pos, direction)
	local x = direction.Unit
	local ref = math.abs(x.Y) > 0.98 and Vector3.zAxis or Vector3.yAxis
	local z = x:Cross(ref).Unit
	at.WorldCFrame = CFrame.fromMatrix(pos, x, z:Cross(x), z)
end
local function configureRibbon(p)
	p.Segments = 26
	p.FaceCamera = true
	p.LightInfluence = 0
	p.LightEmission = 0.72
	p.Width0 = 0.154
	p.Width1 = 0.004
	p.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(229, 255, 255)),
		ColorSequenceKeypoint.new(0.36, Color3.fromRGB(112, 255, 242)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(47, 169, 255)),
	})
	p.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.085),
		NumberSequenceKeypoint.new(0.36, 0.18),
		NumberSequenceKeypoint.new(0.74, 0.56),
		NumberSequenceKeypoint.new(1, 1),
	})
end
-- Only the leading point follows the bone. Other points retain world positions.
local trailSteps, trailLife = 10, 0.92
local function makeTrail(e)
	local nodes, strips = { e.base }, {}
	local width = e.p.Width0 * 0.71
	local function tint(u)
		return Color3.fromRGB(205, 255, 255):Lerp(Color3.fromRGB(44, 169, 255), u)
	end
	for i = 1, trailSteps do
		local a, b = (i - 1) / trailSteps, i / trailSteps
		local node = if i == trailSteps then e.tip else Instance.new("Attachment")
		node.Parent = e.base.Parent
		nodes[i + 1] = node
		local beam = if i == 1 then e.p else Instance.new("Beam")
		beam.Name = "Track" .. i
		beam.Enabled = false
		beam.Segments = 5
		beam.FaceCamera = true
		beam.LightInfluence = 0
		beam.LightEmission = 0.82
		beam.Attachment0 = nodes[i]
		beam.Attachment1 = node
		beam.Color = ColorSequence.new(tint(a), tint(b))
		beam.Transparency = NumberSequence.new(1 - 0.86 * (1 - a ^ 1.4), 1 - 0.86 * (1 - b ^ 1.4))
		beam.Parent = e.base
		local glow = Instance.new("Beam")
		glow.Name = "Edge" .. i
		glow.Enabled = false
		glow.Segments = 5
		glow.FaceCamera = true
		glow.LightInfluence = 0
		glow.LightEmission = 1
		glow.Attachment0 = nodes[i]
		glow.Attachment1 = node
		glow.Color = ColorSequence.new(Color3.fromRGB(73, 249, 247))
		glow.Transparency = NumberSequence.new(0.84 + 0.16 * a, 0.84 + 0.16 * b)
		glow.Parent = e.base
		strips[i] = { beam, glow }
	end
	e.path =
		{ nodes = nodes, strips = strips, width = width, points = {}, times = {}, curve = {}, widths = {}, clock = 0 }
	return e.path
end

local function followRibbon(e, dt, visible)
	local path = e.path or makeTrail(e)
	local frame = e.relative and e.base.Parent.CFrame
	local pos = if frame then e.base.Position else e.base.WorldPosition
	local points, times, curve = path.points, path.times, path.curve
	local n = #points
	if not visible or dt < 0 or dt > 0.25 or (n > 0 and (pos - points[n]).Magnitude > 3) then
		table.clear(points)
		table.clear(times)
		path.clock = 0
		n = 0
	end
	path.clock += math.max(dt, 0)
	local now = path.clock
	if n == 0 or dt > 0 then
		n += 1
	end
	points[n], times[n] = pos, now
	while n > 2 and times[2] <= now - trailLife do
		table.remove(points, 1)
		table.remove(times, 1)
		n -= 1
	end
	-- Resample at fixed intervals across frame rates and loop boundaries.
	local j = n
	curve[1] = pos
	for i = 1, trailSteps do
		local time = now - trailLife * i / trailSteps
		while j > 1 and times[j - 1] >= time do
			j -= 1
		end
		curve[i + 1] = if j == 1
			then points[1]
			else points[j - 1]:Lerp(points[j], (time - times[j - 1]) / (times[j] - times[j - 1]))
	end
	-- Smooth twice and keep the tip on the bone.
	for _ = 1, 2 do
		local prev = curve[1]
		for i = 2, trailSteps do
			local raw = curve[i]
			curve[i] = raw * 0.5 + (prev + curve[i + 1]) * 0.25
			prev = raw
		end
	end
	for i, node in path.nodes do
		local dir = curve[math.min(i + 1, trailSteps + 1)] - curve[math.max(1, i - 1)]
		if frame then
			dir = frame:VectorToWorldSpace(dir)
		end
		setAxis(
			node,
			if frame then frame:PointToWorldSpace(curve[i]) else curve[i],
			if dir.Magnitude > 0.0001 then dir else Vector3.xAxis
		)
		local speed = dir.Magnitude * (if i == 1 then 2 else 1)
		path.widths[i] = path.width * (1 - (i - 1) / trailSteps) ^ 0.82 * math.min(1, speed / 0.14)
	end
	for i, pair in path.strips do
		local dist = (curve[i + 1] - curve[i]).Magnitude
		local active = visible and dist > 0.0005
		local w0, w1 = path.widths[i], path.widths[i + 1]
		for layer, beam in pair do
			beam.Enabled = active
			if active then
				local scale = if layer == 1 then 1 else 2.15
				beam.Width0 = w0 * scale
				beam.Width1 = w1 * scale
				beam.CurveSize0 = dist / 3
				beam.CurveSize1 = dist / 3
			end
		end
	end
end

local function modify(t, a)
	local o = t.Source
	if a.motion then
		if a.motion == "ribbon" then
			assert(o:IsA("Beam"), "Ribbon requires a Beam")
			configureRibbon(o)
		elseif a.motion == "electricArc" then
			assert(o:IsA("Beam"), "Electric arc requires a Beam")
		else
			assert(o:IsA("ParticleEmitter"), "Ground motion requires a particle track")
		end
		t:SetAttribute("Motion", a.motion)
	end
	if a.strengths then
		t:SetAttribute("Strengths", table.concat(a.strengths, ","))
	end
	if a.footSpacing then
		t:SetAttribute("FootSpacing", a.footSpacing)
	end
	if a.washReach then
		t:SetAttribute("WashReach", a.washReach)
	end
	if a.bone then
		t:SetAttribute("Bone", a.bone)
	end
	if a.endpoint then
		t:SetAttribute("Endpoint", a.endpoint)
	end
	if a.offset then
		t:SetAttribute("Offset", vector(a.offset))
	end
	if a.finish then
		t:SetAttribute("Finish", vector(a.finish))
	end
	if a.times then
		setTimes(t, a.times)
	end
	for k, key in { count = "Count", duration = "Duration", scale = "EndScale", muted = "Muted" } do
		if a[k] ~= nil then
			t:SetAttribute(key, a[k])
		end
	end
	if a.surface then
		assert(o:IsA("ParticleEmitter"), "Particle track required")
		t:SetAttribute("Surface", a.surface)
		t:SetAttribute("TextureKey", nil)
		t:SetAttribute("LocalFile", nil)
	elseif a.texture then
		t:SetAttribute("Surface", nil)
		assert(o:IsA("Beam") or o:IsA("ParticleEmitter") or o:IsA("Trail"), "Unsupported texture type")
		t:SetAttribute("TextureKey", a.textureKey)
		t:SetAttribute("LocalFile", a.textureKey and a.texture or nil)
		if not a.textureKey then
			o.Texture = a.texture
		end
	end
	if a.color then
		local c = Color3.fromHex(a.color)
		if o:IsA("Light") or o:IsA("BasePart") then
			o.Color = c
		else
			o.Color = ColorSequence.new(c, Color3.fromHex(a.tint or a.color))
		end
	end
	if o:IsA("ParticleEmitter") then
		if a.cameraOffset then
			o.ZOffset = a.cameraOffset
		end
		if a.size then
			o.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, a.size * 0.15),
				NumberSequenceKeypoint.new(0.16, a.size),
				NumberSequenceKeypoint.new(0.68, a.size * 0.84),
				NumberSequenceKeypoint.new(1, a.size * 0.16),
			})
		end
		if a.lifetime then
			o.Lifetime = NumberRange.new(a.lifetime * 0.88, a.lifetime)
		end
		if a.speed then
			o.Speed = NumberRange.new(a.speed * 0.65, a.speed)
		end
		if a.spread then
			o.SpreadAngle = Vector2.new(a.spread, a.spread)
		end
		if a.acceleration then
			o.Acceleration = vector(a.acceleration)
		end
		if a.emission then
			o.LightEmission = a.emission
		end
		if a.rate then
			o.Rate = a.rate
		end
		if a.spin then
			o.RotSpeed = NumberRange.new(-a.spin, a.spin)
		end
		if a.locked ~= nil then
			o.LockedToPart = a.locked
		end
		if a.opacity then
			o.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.12, 1 - a.opacity),
				NumberSequenceKeypoint.new(0.56, 1 - a.opacity * 0.86),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		if a.layout then
			o.FlipbookLayout = Enum.ParticleFlipbookLayout[a.layout]
			if a.layout ~= "None" then
				o.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
			end
		end
	elseif o:IsA("Beam") then
		if a.size then
			o.Width0 = a.size
			o.Width1 = a.size
		end
	elseif o:IsA("Trail") then
		if a.lifetime then
			o.Lifetime = a.lifetime
		end
	elseif o:IsA("Light") then
		if a.size then
			o.Range = a.size
		end
		if a.brightness then
			o.Brightness = a.brightness
		end
	elseif o:IsA("BasePart") and a.size then
		o.Size = Vector3.one * a.size
	end
end
local function makeTrack(target, clip, a, source, draft)
	assert(a.name and #a.name > 0 and not string.find(a.name, "[./]"), "Enter a unique track name")
	local page = draft or sheet(target, clip, true)
	assert(not page:FindFirstChild(a.name), "Track already exists")
	findAnchor(target, a.bone)
	if a.endpoint then
		findAnchor(target, a.endpoint)
	end
	local t = Instance.new("Folder")
	t.Name = a.name
	local src
	if source then
		src = copyOf(source)
		if src:IsA("Trail") or src:IsA("Beam") then
			local u, v = source.Attachment0, source.Attachment1
			if u and v and not a.finish then
				local delta = u.WorldCFrame:PointToObjectSpace(v.WorldPosition)
				a.finish = { delta.X, delta.Y, delta.Z }
			end
		end
	else
		src = Instance.new(a.kind or "ParticleEmitter")
		if src:IsA("BasePart") then
			src.Shape = Enum.PartType.Ball
			src.Material = Enum.Material.Neon
			src.Size = Vector3.one * 0.25
			src.Anchored = true
			src.CanCollide = false
			src.CanTouch = false
			src.CanQuery = false
			src.CastShadow = false
		else
			src.Enabled = false
		end
		if src:IsA("ParticleEmitter") then
			src.LightInfluence = 0
			src.Lifetime = NumberRange.new(0.5)
			src.Speed = NumberRange.new(1)
			src.Rate = 10
			src.Size = NumberSequence.new(0.4, 0)
		elseif src:IsA("Beam") then
			src.FaceCamera = true
			src.Width0 = 0.12
			src.Width1 = 0.12
		end
	end
	src.Name = "Source"
	src.Parent = t
	t:SetAttribute("Bone", "@pivot")
	t:SetAttribute("Count", src:GetAttribute("EmitCount") or 1)
	t:SetAttribute("Duration", src:GetAttribute("EmitDuration") or (src:IsA("ParticleEmitter") and 0 or 0.4))
	t:SetAttribute("Times", "0")
	t:SetAttribute("Offset", Vector3.zero)
	t:SetAttribute("Finish", Vector3.new(0, 1, 0))
	t:SetAttribute("EndScale", 2)
	modify(t, a)
	t.Parent = page
	if not draft then
		touch()
	end
	return t
end

-- Dispose of temporary effects on stop, track change or unload.

local function stormImage(kind, n)
	local key = "Storm/" .. kind .. n
	if images[key] then
		return Content.fromObject(images[key])
	end
	local size = if kind == "mist" or kind == "spark" then 192 else 384
	local pixels = buffer.create(size * size * 4)
	local abs, min, max, cos, sin = math.abs, math.min, math.max, math.cos, math.sin
	local pi = math.pi
	local function line(x, w)
		local p = max(0, 1 - abs(x) / w)
		return p * p * (3 - 2 * p)
	end
	for y = 0, size - 1 do
		local v = (2 * y + 1) / size - 1
		for x = 0, size - 1 do
			local u = (2 * x + 1) / size - 1
			local r = math.sqrt(u * u + v * v)
			if r >= 1 then
				continue
			end
			local a = math.atan2(v, u)
			local b = a * n
			local noise = 0.55 * sin(17 * a + 7 * r) + 0.29 * sin(31 * a - 9 * r) + 0.16 * sin(67 * a + 28 * r)
			local f = abs((b / (2 * pi) + 0.5) % 1 - 0.5) * 2
			local l = cos(f * pi / n) * r
			local alpha = 0
			if kind == "mist" then
				alpha = (1 - r) ^ 2 * (0.8 + 0.2 * noise)
			elseif kind == "spark" then
				alpha = line(r, 0.98) * 0.48
					+ line(r, 0.23)
					+ line(u, 0.012 + 0.06 * (1 - r) ^ 6) * (1 - r)
					+ line(v, 0.013 + 0.1 * (1 - r) ^ 5) * (1 - r)
			elseif kind == "veil" then
				local phase = cos(b + 5 * r + sin(3 * a))
				local edge = 0.64 + 0.09 * phase + 0.04 * noise
				alpha = line(r - edge, 0.024)
					+ line(r - edge, 0.29) * (0.42 + 0.33 * cos(8 * b + 22 * r))
					+ 0.38 * line(r - edge - 0.09, 0.017)
			elseif kind == "flare" then
				local rim = 0.56 + 0.11 * noise + 0.07 * cos(b + 4 * r)
				alpha = line(r - rim, 0.18) * 0.6
					+ line(r - rim, 0.021)
					+ line(r - 0.54, 0.015)
					+ line(r - 0.62, 0.36) * max(0, cos(b + 2 * r + 0.4 * noise)) ^ 12
			elseif kind == "tech" or kind == "clock" then
				local d = kind == "clock" and r or l
				alpha = line(d - 0.71, 0.018)
					+ line(d - 0.51, 0.009)
					+ line(d - 0.9, 0.009)
					+ line(d - 0.78, 0.074) * line(f, 0.084)
					+ line(d - 0.754, 0.032) * line((f * 3 + 0.5) % 1 - 0.5, 0.14)
					+ line(d - 0.607, 0.041) * (f < 0.58 and 0.66 or 0)
				if kind == "tech" then
					alpha += line(d - 0.845, 0.029) * (f > 0.58 and 1 or 0) + line(d - 0.515 - 0.09 * f, 0.014)
				end
			elseif kind == "gem" or kind == "prism" then
				local z = abs(r - 0.674) * 3.65 + f
				alpha = line(z - 0.89, 0.054)
					+ line(l - 0.67, 0.012)
					+ line(r - 0.49, 0.012)
					+ line(f, 0.045) * line(r - 0.77, 0.22)
				if kind == "gem" then
					alpha += max(0, 0.89 - z) * 0.84 + line(l - 0.805, 0.019)
				else
					alpha += line(f - 0.52, 0.1) * line(r - 0.76, 0.22) + line(z - 0.45, 0.055) + line(r - 0.87, 0.007)
				end
			elseif kind == "eclipse" then
				alpha = line(r - 0.57, 0.024)
					+ line(r - 0.595, 0.145) * (0.62 + noise * 0.27)
					+ line(r - 0.81, 0.01)
					+ line(r - 0.56, 0.41) * max(0, cos(b + 5 * r + noise)) ^ 22
			elseif kind == "thorn" or kind == "rift" then
				local seg = (b / (2 * pi)) % 1
				local jag = if kind == "rift" then 0.033 * math.floor(4 * noise) else 0.02 * noise
				local d = (r - 0.38) * 1.75 - seg ^ 2 + jag
				alpha = line(d, 0.057)
					+ line(d - 0.13, 0.026)
					+ (d > 0 and d < 0.21 and 0.42 or 0)
					+ line(r - 0.6 - jag, 0.012)
			elseif kind == "vortex" then
				local v1 = cos(b + 12 * r + sin(2 * a + 5 * r))
				alpha = (max(0, v1) ^ 4 * 0.64 + line(v1 - 0.97, 0.038) + 0.38 * line(v1 + 0.88, 0.12))
						* line(r - 0.59, 0.41)
					+ line(r - 0.42, 0.011)
			end
			if alpha > 0 then
				local index = (y * size + x) * 4
				buffer.writeu32(
					pixels,
					index,
					16777215 + math.round(min(1, alpha) * min(1, (1 - r) * 12) * 255) * 16777216
				)
			end
		end
	end
	local dims = Vector2.new(size, size)
	local img =
		assert(game:GetService("AssetService"):CreateEditableImage({ Size = dims }), "VFX image memory exhausted")
	img:WritePixelsBuffer(Vector2.zero, dims, pixels)
	images[key] = img
	return Content.fromObject(img)
end

local movingLayers = {}
local function createLayer(layer)
	local scene, active, entries, lastTime, round, watched
	local follower, owner
	layer.detail = layer.detail or 1
	function layer.follow(cf)
		if follower and owner.Parent then
			follower.move(cf or world(owner))
		end
	end
	local function dirtyLayer()
		layer.dirty = true
		vfx.redraw = true
	end
	layer.entries = function()
		return entries
	end
	local function clear()
		if watched then
			for _, c in watched do
				c:Disconnect()
			end
		end
		movingLayers[layer] = nil
		if follower then
			follower.clear()
			follower, owner = nil, nil
		elseif scene then
			scene:Destroy()
		end
		scene, active, entries, lastTime, round, watched = nil, nil, nil, nil, nil, nil
	end
	layer.clear = clear
	local function mount(part)
		local at = Instance.new("Attachment")
		at.Visible = false
		at.Parent = part
		return at
	end
	-- Use the loop clock to scrub camera-facing sprites.

	local function sample(points, u)
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			if b.Time >= u then
				local f = (u - a.Time) / (b.Time - a.Time)
				if typeof(a.Value) == "Color3" then
					return a.Value:Lerp(b.Value, f)
				end
				return a.Value + (b.Value - a.Value) * f
			end
		end
		return points[#points].Value
	end
	local function sprite(content, localMask)
		local quad = Instance.new("Part")
		quad.Name = "VFX · local"
		quad.Archivable = false
		quad.Anchored = true
		quad.CastShadow = false
		quad.CanCollide = false
		quad.CanTouch = false
		quad.CanQuery = false
		quad.Transparency = 1
		quad.Size = Vector3.new(0.01, 0.01, 0.01)
		if localMask then
			-- EditableImage decals may be missing in Studio captures.
			local surface = Instance.new("SurfaceGui")
			surface.Face = Enum.NormalId.Front
			surface.LightInfluence = 0
			surface.Brightness = 1.6
			surface.CanvasSize = Vector2.new(256, 256)
			surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			local label = Instance.new("ImageLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.ImageContent = content
			label.Parent = surface
			surface.Parent = quad
			quad.Parent = scene
			return { quad = quad, label = label }
		end
		local decal = Instance.new("Decal")
		decal.ColorMapContent = content
		decal.Parent = quad
		quad.Parent = scene
		return { quad = quad, decal = decal }
	end
	local function shade(mark, color, alpha)
		if mark.label then
			mark.label.ImageColor3 = color
			mark.label.ImageTransparency = alpha
		else
			mark.decal.Color3 = color
			mark.decal.Transparency = alpha
		end
	end
	local axes = {
		Top = Vector3.yAxis,
		Bottom = -Vector3.yAxis,
		Right = Vector3.xAxis,
		Left = -Vector3.xAxis,
		Back = Vector3.zAxis,
		Front = -Vector3.zAxis,
	}

	-- Align dust with the ground and stagger the two plumes.

	local function landingSprite(e, mark, origin, cameraRotation, u, i, event, seed)
		local power = e.strengths[event] or 1
		local extent = e.diameter * power
		local alpha = e.opacity * math.min(1, power)
		local w, h, pose
		if e.motion == "groundRing" then
			local ease = 1 - (1 - u) ^ 3
			w = extent * (0.26 + 0.74 * ease)
			h = w
			pose = origin * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, 0, u * 0.16)
			alpha *= math.min(1, u * 22) * (1 - u * u) ^ 2
		else
			local sign = if i % 2 == 1 then -1 else 1
			local lane = math.floor((i - 1) / 2)
			local fleck = lane % 5 >= 3
			local t = math.clamp((u - lane % 3 * 0.032) / (fleck and 0.71 or 0.91), 0, 1)
			local variation = (seed * 0.73) % 1
			local travel = 1 - (1 - t) ^ 3
			local bearing = math.rad((lane % 3 - 1) * 46 + (variation - 0.5) * 20)
			local radius = power * e.p.Speed.Max * e.p.Lifetime.Max * (0.41 + 0.13 * variation) * travel
			local swell = 1 - (1 - t) ^ 5
			local height = power * (0.04 + (fleck and 0.28 or 0.11) * math.sin(t * math.pi) + t * 0.11)
			local pos = origin:PointToWorldSpace(
				Vector3.new(sign * (e.spacing * 0.5 + radius * math.cos(bearing)), height, radius * math.sin(bearing))
			)
			w = extent * (0.74 + 0.34 * variation) * (0.25 + 0.75 * swell) * (1 - 0.32 * t)
			if fleck then
				w *= 0.27
			end
			h = w * (if fleck then 0.84 else 0.56 + 0.24 * t)
			pose = CFrame.new(pos) * cameraRotation * CFrame.Angles(0, 0, sign * (0.08 + t * (fleck and 1.7 or 0.37)))
			alpha *= math.min(1, t * 11) * (1 - t * t) ^ 2
		end
		mark.quad.Size = Vector3.new(w, h, 0.005)
		mark.quad.CFrame = pose
		shade(mark, sample(e.color, u), 1 - math.clamp(alpha, 0, 1))
	end

	local function showSprites(e, s, cf, reset)
		local p = e.p
		if reset then
			table.clear(e.origins)
		end
		local now = s.t
		local rate = p.Rate
		local used = 0
		local maxCount = math.min(96, e.count + math.ceil(rate * e.duration))
		local cam = workspace.CurrentCamera
		local rotation = (layer.camera or cam.CFrame).Rotation * CFrame.Angles(0, math.pi, 0)
		for j, time in e.times do
			if now < time then
				break
			end
			if now - time > p.Lifetime.Max + e.duration then
				continue
			end
			for i = 1, maxCount do
				if used >= 96 then
					break
				end
				local birth = time + (i <= e.count and 0 or (i - e.count) / math.max(0.001, rate))
				local age = now - birth
				if age < 0 then
					break
				end
				local idx = j * 1000 + i
				local seed = idx * 1.618034
				local u = age / (p.Lifetime.Min + (p.Lifetime.Max - p.Lifetime.Min) * (seed % 1))
				if u >= 1 then
					continue
				end
				used += 1
				if not e.pool[used] then
					e.pool[used] = sprite(e.content, e.track:GetAttribute("TextureKey") ~= nil)
					if e.free then
						follower.release(e.pool[used].quad)
					end
				end
				local mark = e.pool[used]
				if not e.origins[idx] or p.LockedToPart then
					e.origins[idx] = cf
				end
				local origin = e.origins[idx]
				if e.ground then
					landingSprite(e, mark, origin, rotation, u, i, j, seed)
					continue
				end
				local speed = p.Speed.Min + (p.Speed.Max - p.Speed.Min) * ((seed * 3.7) % 1)
				local pitch = math.rad(p.SpreadAngle.X) * math.sqrt((seed * 0.7) % 1)
				local yaw = seed * math.pi * 2
				local axis = axes[p.EmissionDirection.Name]
				local ref = if math.abs(axis.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
				local side = axis:Cross(ref).Unit
				local dir = axis * math.cos(pitch)
					+ (math.sin(yaw) * side + math.cos(yaw) * axis:Cross(side)) * math.sin(pitch)
				local spin = p.RotSpeed.Min + (p.RotSpeed.Max - p.RotSpeed.Min) * ((seed * 0.63) % 1)
				local angle = p.Rotation.Min + (p.Rotation.Max - p.Rotation.Min) * ((seed * 0.85) % 1)
				local pos = origin:PointToWorldSpace(dir * speed * age) + 0.5 * p.Acceleration * age * age
				-- Das Licht bleibt auf derselben Sichtlinie, aber vor dem Stern.
				if p.ZOffset > 0 then
					local view = (layer.camera or cam.CFrame).Position - pos
					if view.Magnitude > 0.001 then
						pos += view.Unit * math.min(p.ZOffset, view.Magnitude * 0.35)
					end
				end
				local size = math.max(0.002, sample(e.size, u))
				mark.quad.Size = Vector3.new(size, size, 0.005)
				mark.quad.CFrame = CFrame.new(pos) * rotation * CFrame.Angles(0, 0, math.rad(angle + spin * age))
				shade(mark, sample(e.color, u), math.clamp(sample(e.fade, u), 0, 1))
			end
		end
		for i = used + 1, #e.pool do
			shade(e.pool[i], Color3.new(1, 1, 1), 1)
		end
	end

	local function build(target, page)
		clear()
		active = page
		entries = {}
		watched = {}
		layer.dirty = false
		layer.warning = nil
		if not page then
			return
		end
		scene = Instance.new("Part")
		scene.Name = "Swiss VFX · Preview"
		scene:SetAttribute("_SwissLoopPreview", true)
		scene.Archivable = false
		scene.Anchored = true
		scene.CanCollide = false
		scene.CanTouch = false
		scene.CanQuery = false
		scene.Transparency = 1
		scene.Size = Vector3.one * 0.05
		scene.CFrame = world(target)
		if layer.moving then
			owner = target
			movingLayers[layer] = true
			follower = SwissFollow.mount(scene, entries)
		else
			scene.Parent = workspace
		end
		local function observe(obj)
			table.insert(watched, obj.Changed:Connect(dirtyLayer))
			table.insert(watched, obj.AttributeChanged:Connect(dirtyLayer))
		end
		table.insert(watched, page.DescendantAdded:Connect(dirtyLayer))
		table.insert(watched, page.DescendantRemoving:Connect(dirtyLayer))
		for _, t in rows(page) do
			observe(t)
			observe(t.Source)
			if t:GetAttribute("Muted") then
				continue
			end
			local ok, err = pcall(function()
				if SwissFollow.skip(t, layer.air, layer.detail, layer.lite) then
					return
				end
				local bone = findAnchor(target, t:GetAttribute("Bone"))
				local endpoint = t:GetAttribute("Endpoint")
				local other = if endpoint and endpoint ~= "" then findAnchor(target, endpoint) else bone
				local p = copyOf(t.Source)

				SwissFollow.configure(p, t, layer.air, layer.detail)
				local base = mount(scene)
				local tip
				p.Archivable = false
				if p:IsA("Beam") or p:IsA("Trail") then
					tip = mount(scene)
					p.Attachment0 = base
					p.Attachment1 = tip
				end
				if p:IsA("BasePart") then
					p.Parent = scene
					p.Transparency = 1
				else
					p.Parent = base
				end
				local localImage
				local key = t:GetAttribute("TextureKey")
				local surface = t:GetAttribute("Surface")
				if surface then
					localImage = surfaceFor(surface)
				elseif key then
					local im = imageFor(key)
					if im then
						if p:IsA("ParticleEmitter") and p.FlipbookLayout == Enum.ParticleFlipbookLayout.None then
							localImage = im
						else
							p.TextureContent = Content.fromObject(im)
						end
					else
						layer.warning = "Reload local texture: " .. t.Name
					end
				end
				local motion = t:GetAttribute("Motion")
				local ground = p:IsA("ParticleEmitter") and (motion == "landingDust" or motion == "groundRing")
				local content = if localImage
					then Content.fromObject(localImage)
					elseif
						(
							ground
							or (
								layer.camera
								and p:IsA("ParticleEmitter")
								and p.FlipbookLayout == Enum.ParticleFlipbookLayout.None
							)
						) and not key
					then p.TextureContent
					else nil
				local strengths = {}
				for value in (t:GetAttribute("Strengths") or ""):gmatch("[^,]+") do
					table.insert(strengths, tonumber(value) or 1)
				end
				table.insert(entries, {
					track = t,
					bone = bone,
					content = content,
					motion = motion,
					ground = ground,
					relative = layer.moving,
					free = follower and content and not p.LockedToPart,
					strengths = strengths,
					spacing = t:GetAttribute("FootSpacing") or 0.84,
					diameter = ground and sample(p.Size.Keypoints, 0.16),
					opacity = ground and 1 - sample(p.Transparency.Keypoints, 0.12),
					pool = {},
					origins = {},
					size = content and p.Size.Keypoints,
					fade = content and p.Transparency.Keypoints,
					color = content and p.Color.Keypoints,
					other = other,
					base = base,
					tip = tip,
					p = p,
					times = timesOf(t),
					count = math.ceil((t:GetAttribute("Count") or 0) * layer.detail),
					duration = t:GetAttribute("Duration"),
					offset = CFrame.new(t:GetAttribute("Offset")),
					finish = CFrame.new(t:GetAttribute("Finish")),
					scale = t:GetAttribute("EndScale"),
					hits = 0,
				})
			end)
			if not ok then
				layer.warning = tostring(err)
			end
		end
	end
	-- BEGIN ElectricArc
	-- Link two moving anchors without an uploaded texture.
	local ElectricArc = {}
	ElectricArc.__index = ElectricArc

	local function electrode(root)
		local node = Instance.new("Attachment")
		node.Visible = false
		node.Parent = root
		return node
	end

	local function line(a, b, color, alpha)
		local beam = Instance.new("Beam")
		beam.Enabled = false
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(color)
		beam.Transparency = NumberSequence.new(alpha)
		beam.Segments = 1
		beam.Attachment0 = a
		beam.Attachment1 = b
		beam.Parent = a
		return beam
	end

	function ElectricArc.new(parent, width, core, halo)
		local part = Instance.new("Part")
		part.Name = "Electric arc"
		part.Anchored = true
		part.Transparency = 1
		part.Archivable = false
		part.Size = Vector3.one * 0.05
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Parent = parent
		return setmetatable({
			root = part,
			width = width or 0.045,
			core = core or Color3.fromRGB(255, 255, 229),
			halo = halo or Color3.fromRGB(22, 194, 255),
			pool = {},
			used = 0,
		}, ElectricArc)
	end

	-- Share a single pool across the core, rim and sparks.
	function ElectricArc:stroke(a, b, w0, w1, glow)
		self.used += 1
		local e = self.pool[self.used]
		if not e then
			local from, to = electrode(self.root), electrode(self.root)
			e = { from = from, to = to, core = line(from, to, self.core, 0.025) }
			self.pool[self.used] = e
		end
		e.from.WorldPosition = a
		e.to.WorldPosition = b
		e.core.Width0 = w0
		e.core.Width1 = w1
		e.core.Enabled = true
		if glow and not e.edge then
			e.edge = line(e.from, e.to, self.halo, 0.5)
			e.aura = line(e.from, e.to, self.halo, 0.85)
		end
		if e.edge then
			e.edge.Enabled = glow
			e.aura.Enabled = glow
			e.edge.Width0 = w0 * 2.35
			e.edge.Width1 = w1 * 2.35
			e.aura.Width0 = w0 * 5
			e.aura.Width1 = w1 * 5
		end
	end

	local function drawPulse(self, a, b, u, power, seed)
		local delta = b - a
		local length = delta.Magnitude
		if length < 0.005 then
			return
		end
		self.root.CFrame = CFrame.new(a)
		local axis = delta.Unit
		local normal = axis:Cross(if math.abs(axis.Y) > 0.96 then Vector3.zAxis else Vector3.yAxis).Unit
		local up = normal:Cross(axis)
		local scale = math.min(length / 1.8, 1.65)
		local width = self.width * power * scale
		-- Use reproducible branches for scrubbing.
		local strike = math.floor(u * 7)
		local energy = math.min(1, 0.22 + u * 14) * math.max(0, 1 - (u / 0.74) ^ 2)
		if energy > 0.01 then
			local rand = Random.new(983 * seed + strike * 41)
			local previous = a
			local w = width * energy
			local lastWidth = w * 0.55
			local route = {
				{ 0.13, 0.11 },
				{ 0.25, 0.058 },
				{ 0.39, 0.216 },
				{ 0.49, 0.113 },
				{ 0.457, 0.026 },
				{ 0.64, 0.109 },
				{
					0.755,
					-0.01,
				},
				{
					0.89,
					0.076,
				},
				{
					1,
					0,
				},
			}
			for i, k in route do
				local pt = b
				if i < #route then
					pt = a
						+ delta * k[1]
						+ up * scale * (self.bend or 1) * (k[2] + rand:NextNumber(-0.051, 0.051))
						+ normal * scale * math.abs(self.bend or 1) * rand:NextNumber(-0.073, 0.073)
				end
				local dir = (pt - previous).Unit
				local tipWidth = if i == #route then w * 0.52 else w * rand:NextNumber(0.74, 1.12)
				self:stroke(previous - dir * lastWidth * 0.27, pt + dir * tipWidth * 0.27, lastWidth, tipWidth, true)
				if (i == 3 or i == 7) and energy > 0.38 then
					local sign = if i == 3 then 1 else -1
					local branch = (up * sign + normal * rand:NextNumber(-0.8, 0.8)) * scale
					local corner = pt + branch * 0.14 - axis * 0.06 * scale
					self:stroke(pt, corner, w * 0.54, w * 0.32, true)
					self:stroke(corner, corner + branch * 0.08 + axis * 0.17 * scale, w * 0.32, 0.001, true)
				end
				previous, lastWidth = pt, tipWidth
			end
		end
		-- Sparks decay more slowly than the arc.
		local rand = Random.new(67 + seed * 577)
		for i = 1, 10 do
			local sign = if i % 2 == 0 then 1 else -1
			local angle = i * 2.39996 + rand:NextNumber(-0.35, 0.35)
			local side = (up * math.sin(angle) + normal * math.cos(angle))
			local dir = (side + axis * sign * rand:NextNumber(0.18, 0.97)).Unit
			local life = rand:NextNumber(0.49, 0.84)
			local progress = (u - rand:NextNumber(0.045, 0.16)) / life
			local reach = rand:NextNumber(0.29, 0.68) * scale
			if progress > 0 and progress < 1 then
				local speed = 1 - progress
				local origin = if sign > 0 then b else a
				local tip = origin + dir * reach * (1 - speed ^ 3) - Vector3.yAxis * (progress ^ 2 * 0.2 * scale)
				self:stroke(tip - dir * speed ^ 2 * 0.21 * scale, tip, 0.001, width * speed * 0.83, false)
			end
		end
	end

	function ElectricArc:draw(a, b, age, duration, power, seed)
		local last = self.used
		self.used = 0
		if age >= 0 and age < duration then
			drawPulse(self, a, b, age / duration, power or 1, seed or 1)
		end
		for i = self.used + 1, last do
			local e = self.pool[i]
			e.core.Enabled = false
			if e.edge then
				e.edge.Enabled = false
				e.aura.Enabled = false
			end
		end
	end

	function ElectricArc:Destroy()
		self.root:Destroy()
		table.clear(self.pool)
		self.used = 0
	end
	-- END ElectricArc

	-- Ground wash between two anchors.
	local function newWash(e, target)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { target, scene }
		params.RespectCanCollide = true
		local wash = { params = params, arcs = {}, dust = {} }
		local p = e.p
		for i = 1, 6 do
			local a, b = mount(scene), mount(scene)
			local beam = line(a, b, p.Color.Keypoints[1].Value, 0)
			beam.Name = "Ground flow"
			beam.Segments = 12
			beam.LightEmission = 0.32
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.22, 0.47),
				NumberSequenceKeypoint.new(0.66, 0.25),
				NumberSequenceKeypoint.new(1, 1),
			})
			wash.arcs[i] = beam
		end
		for i = 1, math.clamp(e.count, 0, 24) do
			local mark = sprite(p.TextureContent)
			mark.quad.Name = "Dust"
			mark.decal.Transparency = 1
			wash.dust[i] = mark
		end
		return wash
	end

	local function washArc(frame, angle, radius)
		local sn, cs = math.sin(angle), math.cos(angle)
		return frame
			* CFrame.fromMatrix(Vector3.new(cs * radius, 0, sn * radius), Vector3.new(-sn, 0, cs), Vector3.yAxis)
	end

	local function drawWash(e, target, cf, elapsed, on)
		e.p.Enabled = false
		if not e.wash then
			if not on then
				return
			end
			e.wash = newWash(e, target)
		end
		local wash = e.wash
		local other = if e.other == e.bone then cf else world(e.other) * e.finish
		local center = cf:Lerp(other, 0.5)
		local reach = e.track:GetAttribute("WashReach") or 7
		local hit = on and workspace:Raycast(center.Position, -center.UpVector * reach, wash.params)
		local power = 0
		if hit and hit.Normal.Y > 0.5 then
			local near = math.clamp((1 - hit.Distance / reach) * 2, 0, 1)
			power = near * near * (3 - 2 * near) * math.max(0, hit.Normal:Dot(center.UpVector))
		end
		if power < 0.015 then
			if wash.visible then
				for _, beam in wash.arcs do
					beam.Enabled = false
				end
				for _, mark in wash.dust do
					mark.decal.Transparency = 1
				end
				wash.visible = false
			end
			return
		end
		wash.visible = true
		local normal = hit.Normal
		local right = normal:Cross(center.LookVector)
		if right.Magnitude < 0.001 then
			right = normal:Cross(Vector3.zAxis)
		end
		local frame = CFrame.fromMatrix(hit.Position + normal * 0.06, right.Unit, normal)
		local lifetime = math.max(0.1, e.p.Lifetime.Max)
		local distance = e.p.Speed.Max * lifetime * (0.48 + 0.52 * power)
		local time = elapsed / lifetime
		-- Stagger short, open arcs.
		for i, beam in wash.arcs do
			local u = (time + i * 0.382) % 1
			local radius = 0.38 + distance * (1 - (1 - u) ^ 2)
			local angle = i * math.pi / 3 + u * 0.63
			local span = 0.35 + 0.76 * (1 - u)
			local tangent = radius * 4 / 3 * math.tan(span / 4)
			beam.Attachment0.WorldCFrame = washArc(frame, angle, radius)
			beam.Attachment1.WorldCFrame = washArc(frame, angle + span, radius)
			beam.CurveSize0, beam.CurveSize1 = tangent, tangent
			beam.Width0 = 0.106 * power * math.sin(math.pi * u)
			beam.Width1 = beam.Width0 * 0.23
			beam.Enabled = true
		end
		local camera = workspace.CurrentCamera.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
		for i, mark in wash.dust do
			local u = (time + i * 0.618) % 1
			local a = i * 2 * math.pi / #wash.dust + 0.36 * u
			local arc = math.sin(math.pi * u)
			local radius = 0.31 + distance * (1 - (1 - u) ^ 2) * (0.72 + 0.4 * ((i * 0.37) % 1))
			local size = sample(e.p.Size.Keypoints, u) * (0.75 + 0.25 * power)
			local pos =
				frame:PointToWorldSpace(Vector3.new(math.cos(a) * radius, 0.04 + arc * 0.17, math.sin(a) * radius))
			mark.quad.Size = Vector3.new(size * 1.45, size * 0.51, 0.01)
			mark.roll = 0.18 * math.sin(a + u * 3)
			mark.quad.CFrame = CFrame.new(pos) * camera * CFrame.Angles(0, 0, mark.roll)
			mark.decal.Color3 = sample(e.p.Color.Keypoints, u)
			mark.decal.Transparency = 1 - power * (1 - sample(e.p.Transparency.Keypoints, u))
		end
	end

	-- Use absolute time for pausing, scrubbing and looping.
	local function makeStorm(e)
		local row = e.track
		local id = row:GetAttribute("Index")
		local n = row:GetAttribute("Spokes")
		local turns = row:GetAttribute("Turns")
		local kind = row:GetAttribute("Pattern")
		local rank = math.floor((id - 7) / 6) + 1
		local core = e.p.Color.Keypoints[1].Value
		local fire = e.p.Color.Keypoints[2].Value
		local accent = row:GetAttribute("Accent")
		local white = Color3.new(1, 1, 1)
		local black = Color3.fromRGB(6, 1, 19)
		local V = Vector3.new
		local pi, sin, cos = math.pi, math.sin, math.cos
		local tau = 2 * pi
		local size = e.p.Size.Keypoints[1].Value
		local fit = layer.bounds or V(size, size, size)
		local compact = layer.air or layer.detail < 1
		local k = math.max(fit.X * 0.9, fit.Y * 0.92) * (if layer.air then 0.64 else 1)
		local tall = fit.Y / k
		local rear = -math.max(1.32, fit.X / k * 1.45)
		local space, phase, angle, pulse, wave
		local marks, lines = {}, {}
		local mIndex, bIndex
		local function mark(tex, num, point, w, h, rz, c, opacity, flat)
			mIndex += 1
			local a = marks[mIndex]
			if not a then
				a = sprite(stormImage(tex, num), true)
				a.label.Parent.CanvasSize = Vector2.new(384, 384)
				a.label.Parent.Brightness = 1.85
				marks[mIndex] = a
			end
			local rot = if flat
				then CFrame.Angles(math.pi * 0.5, 0, 0)
				else (layer.camera or workspace.CurrentCamera.CFrame).Rotation * CFrame.Angles(0, pi, 0)
			a.quad.CFrame = CFrame.new(space:PointToWorldSpace(point * k)) * rot * CFrame.Angles(0, 0, rz)
			a.quad.Size = V(w * k, h * k, 0.005)
			shade(a, c, 1 - math.clamp(opacity, 0, 1))
		end
		local function stroke(p, q, start, finish, w, endWidth, color, alpha, dark)
			bIndex += 1
			local segment = lines[bIndex]
			if not segment then
				local a, b = mount(scene), mount(scene)
				local beam = Instance.new("Beam")
				beam.FaceCamera = true
				beam.Attachment0 = a
				beam.Attachment1 = b
				beam.Segments = 14
				beam.LightInfluence = 0
				beam.LightEmission = dark and 0 or 0.84
				beam.Brightness = dark and 1 or 2.25
				beam.Parent = scene
				segment = { a = a, b = b, beam = beam }
				lines[bIndex] = segment
			end
			local function orient(pt, dir)
				local up = if math.abs(dir.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
				local cf = CFrame.fromMatrix(pt * k, dir.Unit, dir.Unit:Cross(up):Cross(dir.Unit).Unit)
				return space * cf
			end
			segment.a.WorldCFrame = orient(p, start)
			segment.b.WorldCFrame = orient(q, finish)
			local beam = segment.beam
			beam.CurveSize0 = start.Magnitude * k
			beam.CurveSize1 = finish.Magnitude * k
			beam.Width0 = w * k
			beam.Width1 = endWidth * k
			if segment.color ~= color then
				segment.color = color
				beam.Color = ColorSequence.new(color)
			end
			beam.Transparency = NumberSequence.new(1 - math.clamp(alpha, 0, 1))
		end
		local function star(pos, r, c, spin, brightness)
			mark("spark", 0, pos, r, r, spin, c, brightness)
		end
		local function fog(pos, r, c, opacity)
			mark("mist", 0, pos, r, r, 0, c, opacity)
		end
		local function tint(j)
			if id == 13 then
				return Color3.fromHSV((j * 0.137 + phase) % 1, 0.84, 1)
			end
			if id == 30 and j % 3 == 0 then
				return black
			end
			return if j % 2 == 0 then core else accent
		end
		local function crown()
			local span = 6.64 + 0.24 * rank + 0.47 * pulse + (id >= 28 and 1.15 or 0)
			local glow = V(0, 0.08, rear - 0.6)
			fog(glow, span * 1.39, fire, 0.98)
			for j = -1, 1, 2 do
				fog(V(1.87 * j, 0.28 * sin(angle * 2 + j), rear - 0.52), 4.6, tint(j + 1), 0.5 + 0.28 * pulse)
			end
			local rotation = turns * angle
			if id == 25 then
				rotation = 0.15 * sin(angle * 2)
			end

			local squash = if id == 25 then 0.62 elseif id == 21 then 0.77 else 1
			local lean = if id == 25 or id == 21 then 0.32 else 0
			mark(kind, n, V(0, 0, rear - 0.31), span, span * squash, rotation + lean, core, 0.85 + 0.13 * pulse)
			mark(
				kind,
				n,
				V(0, 0, rear - 0.29),
				span * 0.93,
				span * 0.93 * squash,
				-rotation + lean + pi / n,
				fire,
				0.53
			)
			if rank >= 3 then
				mark(kind, n, V(0, 0, rear - 0.25), span * 0.76, span * 0.76, rotation * 2, accent, 0.65)
			end
			if id == 30 then
				mark("rift", 11, V(0.11 * sin(13 * angle), 0, rear - 0.13), span * 0.98, span, -rotation, black, 0.98)
			end
			if layer.air then
				return
			end
			local floorY = layer.stormGround and (layer.stormGround - space.Position.Y) / k or -1.84 * tall
			mark(kind, n, V(0, floorY, 0), 5.7, 5.7, -rotation, core, 0.79, true)
			local d = 3.1 + wave * 4.25
			mark("eclipse", 18, V(0, floorY + 0.036, 0), d, d, angle, accent, (1 - wave) ^ 1.2, true)
		end
		local function sparks()
			local count = if compact then math.ceil(8 * layer.detail) else 10 + rank * 4
			for j = 1, count do
				local t = (phase * (2 + j % 3) + j * 0.617) % 1
				local a = j * 2.39996 + angle * (j % 2 == 0 and 1 or -1) + t * 0.29
				local dist = 1.45 + t * (1.4 + 0.48 * sin(j * 17))
				if id == 25 or id == 14 then
					dist = 4 - dist + 0.42
				end
				local pos = V(cos(a) * dist, sin(a) * dist + 0.24, cos(j * 4 + angle * 2) * 1.3 - 0.32)
				local f = sin(pi * t)
				local r = (0.22 + 0.38 * (j % 4) + 0.32 * pulse) * f
				star(pos, r, tint(j), a, f)
			end
		end
		local function orbit(j, total)
			local sign = if j % 2 == 0 then 1 else -1
			local a = angle * sign * (1 + j % 2) + j * tau / total
			local color = tint(j)
			local rad = 2.1 + 0.34 * sin(2 * angle + j * 5)
			local function point(t)
				if id == 29 or id == 24 then
					return V(sin(t) * 2.84, 1.58 * sin(2 * t) * sign + 0.3, 1.6 * cos(t) - 0.8)
				end
				local h = if id == 25 then 0.25 elseif id == 21 then 0.45 else 0.77
				return V(rad * cos(t), rad * sin(t) * h + 0.68 * sign * cos(t), 1.8 * sin(t) * sign - 0.64)
			end
			local p, q = point(a), point(a - 1.6 * sign)
			local s = (point(a - 0.01 * sign) - p) * 54
			local f = (q - point(a - 1.59 * sign)) * 54
			stroke(p, q, s, f, 0.46, 0.018, color, 0.34)
			stroke(p, q, s, f, 0.125, 0.006, color, 0.99)
			star(p, 1.34 + 0.34 * pulse, color, a, 1)
			star(p, 0.74, white, 0, 0.98)
		end
		local function fans()
			local num = if id == 30 then 9 elseif id == 22 or id == 28 then 7 else 5
			for _, sign in { -1, 1 } do
				for j = 1, num do
					local u = (j - 1) / (num - 1)
					local beat = sin(angle * 3 + u * 2 + sign * 0.21)
					local c = tint(j)
					local reach = 2.15 + 1.01 * cos((u - 0.4) * pi) + 0.23 * beat
					local x = sign * reach
					local y = 2.75 - 3.73 * u + 0.29 * beat
					local z = rear + 0.45 * sin(angle * 2 + j)
					local p = V(0.66 * sign, 0.04 - u * 0.88, rear)
					local q = V(x, y, z)
					local t1 = V(sign * 0.89, 1.36 - 0.39 * u, 0.17)
					local t2 = V(sign * 0.63, 0.08 + beat * 0.37, -0.23)
					if id == 23 or id == 14 or id == 30 then
						t1 = V(sign * 1.24, -0.63, 0.12)
						t2 = V(sign * (-0.57 + 0.3 * u), 1.1, -0.08)
						stroke(p, q, t1, t2, 0.72, 0.02, black, 1, true)
						stroke(p + V(0, 0.2, 0.14), q, t1, t2, 0.13, 0.022, c, 0.95)
					elseif id == 17 or id == 12 then
						local d = (q - p) * 0.12
						stroke(p, q, d, d, 0.75, 0.004, fire, 0.92)
						stroke(p, q, d, d, 0.28, 0.01, c, 1)
					elseif id == 20 or id == 18 then
						local a = V(sign * (1.4 + u * 1.31), -0.88 + 0.28 * beat, z)
						local b = V(a.X + 0.41 * sign * beat, 2.58 + 0.43 * beat, z)
						stroke(a, b, V(0.7 * sign, 0.83, 0), V(-0.52 * sign, 0.9, 0), 0.54, 0.14, c, 0.57)
						stroke(a, b, V(0.7 * sign, 0.83, 0), V(-0.52 * sign, 0.9, 0), 0.09, 0.01, white, 0.6)
						q = b
					else
						stroke(p, q, t1, t2, 0.62, 0.014, c, 0.86)
						stroke(p, q, t1, t2, 0.21, 0.001, white, 0.96)
					end
					if j % 2 == 1 then
						star(q, 0.88 + 0.38 * beat, c, angle, 1)
					end
				end
			end
		end
		local function eruption()
			local rays = if id == 27 or id == 30 then 16 elseif id == 26 then 12 else 8
			for j = 1, rays do
				local u = (phase * 3 + j * 0.381) % 1
				local a = j * tau / rays + angle * (id == 26 and 1 or -1)
				local x, y = cos(a), sin(a)
				local r = 2.38 + 0.61 * sin(j * 34 + angle * 3) + 0.48 * pulse
				local c = tint(j)
				local p = V(1.19 * x, 1.19 * y, rear)
				local q = V(r * x, r * y, rear + 0.59 * cos(3 * angle + j))
				local bend = V(-y, x, 0.05) * (0.73 * sin(angle * 3 + j))
				local diff = (q - p) * 0.36
				if id == 26 or id == 16 or id == 11 then
					p = V(2.4 * x, 2.4 * y, rear)
					q = V(2.9 * x, 2.9 * y, rear)
					bend = Vector3.zero
					diff = (q - p) * 0.2
				end
				stroke(p, q, diff + bend, diff - bend, 0.33 + 0.27 * pulse, 0.012, c, 0.96)
				if j % 2 == 0 then
					star(q, 1 + u, c, a, 1 - u * 0.67)
				end
			end
		end
		local function finale()
			-- Each apex has independent secondary motion.
			for side = -1, 1, 2 do
				local color = side == 1 and core or accent
				local point = V(side * 2.68, 1.68 + sin(angle * 2 + side) * 0.55, rear - 0.1)
				if id == 29 then
					local t = angle * side * 2
					mark("vortex", 4, point, 3.48, 3.48, t, color, 0.98)
					fog(point, 3.7, fire, 0.9)
					star(point, 2.1, white, -t, 0.97)
				end
				for j = 1, 5 do
					local u = (phase * 2 + j * 0.2) % 1
					local a = angle * 3 + side + j * 1.68
					local r = 2.35 + 0.65 * sin(a)
					local p = V(side * r, -1.27 + 5.34 * u, rear + 0.64 * cos(a))
					local f = sin(u * pi)
					local d = V(0.42 * side * sin(a), 0.68, 0)
					if id == 25 then
						p = V(side * (3.68 - 1.29 * u), 0.94 * sin(a) + side * 0.74, rear + sin(a))
						d = V(-side * 0.65, 0.08, 0)
					elseif id == 26 then
						p = V(side * 3.01 * cos(a), 3.01 * sin(a), rear)
						d = V(side * 0.36 * cos(a), 0.36 * sin(a), 0)
					elseif id == 27 then
						d = V(side * cos(j * 0.34), sin(j * 0.34), 0.1)
						p = d * (2.4 + 1.55 * u) + V(0, 0, rear)
					elseif id == 28 then
						d = Vector3.yAxis * 1.9
					elseif id == 30 then
						d = V(side * (1.14 + 0.38 * cos(13 * angle + j)), 0.034, 0)
						p += V(0, 0.12 * sin(angle * 11 + j), 0)
					end
					local col = tint(j)
					stroke(p - d, p, d * 0.26, d * 0.34, 0.016, 0.125 * f, col, 0.96 * f, col == black)
					star(p, 1.38 * f, color, a, f)
				end
			end
			if id == 30 then
				local eye = V(0, 3.1 + 0.24 * cos(angle * 2), rear - 0.47)
				fog(eye, 5.3, fire, 1)
				mark("rift", 11, eye, 5.1, 4.8, angle, accent, 0.97)
				local iris = eye + V(0.36 * sin(2 * angle), 0, 0.25)
				for sign = -1, 1, 2 do
					local left = eye + V(-2.45, 0, 0.04)
					local right = eye + V(2.45, 0, 0.04)
					local open = 1.23 - 0.82 * math.max(0, cos(3 * angle)) ^ 14
					local lead = V(1.2, sign * open, 0)
					local tail = V(1.4, -sign * open, 0)
					stroke(left, right, lead, tail, 0.36, 0.14, black, 1, true)
					stroke(left + V(0, 0, 0.09), right + V(0, 0, 0.09), lead, tail, 0.09, 0.03, white, 1)
				end
				mark("vortex", 4, iris, 1.84, 1.84, -3 * angle, core, 0.95)
				stroke(
					iris - V(0, 0.58, -0.08),
					iris + V(0, 0.58, 0.08),
					Vector3.yAxis * 0.25,
					Vector3.yAxis * 0.25,
					0.32,
					0.05,
					black,
					1,
					true
				)
				star(iris + V(0.17, 0.23, 0.16), 0.79, accent, angle, 1)
			end
		end
		-- Sample trails using absolute time to support reverse scrubbing.
		local span = row:GetAttribute("LiftSpan")
		local height = row:GetAttribute("LiftHeight")
		local cycles = row:GetAttribute("LiftCycles")
		local rays = row:GetAttribute("LiftRays")
		local bend = row:GetAttribute("LiftBend")
		local twist = row:GetAttribute("LiftTwist")
		local function smooth(u)
			u = math.clamp(u, 0, 1)
			return u * u * (3 - 2 * u)
		end
		local function lift()
			local floorY = layer.stormGround and (layer.stormGround - space.Position.Y) / k or -1.82 * tall
			-- Use a compact arrangement on narrow targets.
			local reach = if layer.bounds then span else 4.48
			local top = if layer.bounds then height else math.min(3.55, height)
			local period = phase * cycles
			for side = -1, 1, 2 do
				local function plume(t, j, fan)
					local climb = math.min(1, t / 0.63)
					local outward = math.clamp((t - 0.54) / 0.46, 0, 1)
					local arc = sin(pi * outward)
					local wind = twist * climb * tau + fan * 1.1 + side * 0.39
					local z = cos(wind) * 0.94 - 0.54
					local x = 1.32 + 0.88 * climb + 0.39 * fan + 0.51 * sin(wind)
					local y = floorY + (top - floorY) * climb * (0.86 + 0.14 * climb) + 0.36 * fan * climb
					-- Compress before fanning out.
					local shot = 1 - (1 - outward) ^ 2.55
					x += (reach * (1 - 0.13 * math.abs(fan)) - x) * shot
					y += shot * fan * 1.74 + bend * arc - 1.33 * outward ^ 2
					z += shot * (fan * 1.25 + 0.42 * side)
					if id == 20 then
						y += 0.6 * sin(3 * pi * outward + fan) * arc
					elseif id == 21 or id == 25 then
						y -= shot * (1.2 + 0.75 * side)
						z += arc * side * 1.5
						if id == 25 then
							x -= 0.82 * outward ^ 4
						end
					elseif id == 22 or id == 28 then
						y += 0.73 * shot
						x -= 0.55 * fan * arc
					elseif id == 23 then
						y -= 1.88 * shot
						x += 0.56 * arc - 0.72 * outward ^ 3
					elseif id == 24 or id == 29 then
						y += side * 1.35 * sin(tau * outward) * arc
						z += 1.44 * arc * cos(outward * tau)
					elseif id == 26 then
						x += 0.26 * arc * sin(6 * pi * outward)
					elseif id == 27 then
						y += shot * (fan * 0.97 - 0.55)
					elseif id == 30 then
						y += arc * (0.42 * math.abs(sin(4 * pi * outward + j)) - 0.21) * 2.2
						x += 0.36 * arc * sin(tau * 2 * outward)
					end
					return V(x * side, y, z)
				end
				-- Stagger the bursts.
				for j = 1, rays do
					local fan = 2 * (j - 1) / (rays - 1) - 1
					local group = (j % 2 == 0 and 0.48 or 0)
					local t = (period + group - 0.061 * fan - 0.024 * side) % 1
					local c = if id == 24 then (side < 0 and core or accent) elseif j % 3 == 0 then fire else tint(j)
					if id == 30 and j % 3 == 0 then
						c = accent
					end
					local flash = math.exp(-((t - 0.61) / 0.081) ^ 2)
					local envelope = smooth(t / 0.093) * (1 - smooth((t - 0.82) / 0.18))
					local len = 0.25 + 0.064 * flash
					local head = plume(t, j, fan)
					local tail = plume(math.max(0, t - len), j, fan)
					local d0 = (plume(math.max(0, t - len) + 0.026, j, fan) - tail) * 1.94
					local d1 = (head - plume(math.max(0, t - 0.026), j, fan)) * 1.94
					if d1.Magnitude < 0.0001 then
						d1 = V(0, 0.001, 0)
					end
					if d0.Magnitude < 0.0001 then
						d0 = V(0, 0.001, 0)
					end
					local w = (0.13 + 0.085 * flash + 0.035 * math.abs(fan)) * envelope
					local dark = id == 30 or id == 23
					stroke(
						tail,
						head,
						d0,
						d1,
						0.001,
						w * 3.6,
						dark and black or c,
						envelope * (dark and 0.87 or 0.29),
						dark
					)
					stroke(tail, head, d0, d1, 0.001, w * 1.36, c, envelope)
					local glow = 1.2 + 0.93 * flash + 0.17 * sin(t * 17 + j)
					star(head, glow, c, side * t * 3.8, envelope)
					star(head, glow * 0.56, white, side * t * 3.8 + 0.3, envelope)
					if j % 2 == 1 then
						fog(head, glow * 1.62, c, 0.7 * envelope)
						-- Release sparks after the burst.
						local u = math.clamp((t - 0.57) / 0.43, 0, 1)
						local fragment = head
							+ V(-side * 1.33 * u, side * fan * u * 1.26 + 0.78 * sin(u * pi), 0.81 * u)
						star(fragment, 0.86, c, tau * u, sin(u * pi))
						local chip = head + V(-side * 0.72 * u, -1.35 * u, 0.23)
						mark("spark", 0, chip, 0.42, 1.18, -side * 0.77, accent, sin(u * pi))
					end
				end
				-- Small lights rise independently of the main burst.
				for j = 1, 9 do
					local u = (phase * (2 + j % 2) + j * 0.618 + side * 0.05) % 1
					local kick = smooth((u - 0.43) / 0.48)
					local theta = tau * (u * twist + j * 0.39)
					local dx = 1.49 + 0.52 * sin(theta) + 0.73 * u + kick * (reach - 2.36) * (0.41 + 0.56 * (j % 4) / 3)
					local dy = floorY + u * (top - floorY + 0.12) + kick * (sin(j * 3.72) * 1.23 - 0.65)
					local pos = V(side * dx, dy, 0.83 * cos(theta) - 0.45)
					local opacity = sin(u * pi) ^ 0.75
					local c = if j % 3 == 0 then white elseif j % 2 == 0 then core else accent
					local lean = -side * (kick * 1.13 + 0.11 * cos(theta))
					local w = 0.19 + 0.17 * sin(3 * angle + j) ^ 2
					mark("spark", 0, pos, w * 1.38, w * (2.8 + kick * 2.5), lean, c, opacity)
					if j % 3 == 0 then
						fog(pos, 0.87, c, 0.66 * opacity)
					end
				end
				local charging = (period - 0.024 * side) % 0.5
				local strength = sin(math.pi * charging * 2) ^ 2
				local foot = V(side * 1.68, floorY + 0.08, 0.06)
				fog(foot, 2.56, core, 0.35 + 0.39 * strength)
				mark("spark", 0, foot, 2.55 + 1.56 * strength, 0.58, 0, accent, 0.87)
			end
		end
		return function(cf, time)
			mIndex, bIndex = 0, 0
			local view = (layer.camera or workspace.CurrentCamera.CFrame).Position - cf.Position
			local back = V(view.X, 0, view.Z)
			space = if back.Magnitude > 0.01 then CFrame.lookAt(cf.Position, cf.Position - back) else cf
			phase = time / 6
			angle = phase * tau
			pulse = (0.5 + 0.5 * cos(angle * (rank + 1))) ^ 4
			wave = (phase * (rank + 1)) % 1
			crown()
			if compact then
				orbit(1, 2)
				orbit(2, 2)
				sparks()
				return
			end
			if
				id == 12
				or id == 14
				or id == 17
				or id == 18
				or id == 20
				or id == 22
				or id == 23
				or id == 28
				or id == 30
			then
				fans()
			end
			if id == 10 or id == 11 or id == 15 or id == 16 or id == 19 or id == 26 or id == 27 or id == 30 then
				eruption()
			end
			local count = if id == 13
				then 7
				elseif id == 29 or id == 21 or id == 24 or id == 25 then 4
				elseif id == 28 or id == 30 or id == 27 then 3
				else 2
			for j = 1, count do
				orbit(j, count)
			end
			sparks()
			if id >= 25 then
				finale()
			end
			if id >= 20 and span then
				lift()
			end
		end
	end

	function layer.draw(s, target, clip)
		local manual = layer == vfx and vfx.flightPreview
		local air = manual or target:GetAttribute("SwissTransport") == true
		local detail = if manual then vfx.flightDetail else 1
		if layer.air ~= air or layer.detail ~= detail then
			layer.air = air
			layer.moving = air or layer.bounds ~= nil
			layer.detail = detail
			layer.dirty = true
		end
		local page = layer.swissPage or sheet(target, clip)
		if active ~= page or layer.dirty or not entries then
			build(target, page)
		end
		if not scene then
			return
		end
		if follower then
			follower.move(world(target))
		end
		local reset = round ~= s.cycles or s.seeking or (lastTime and s.t < lastTime)
		local prior = reset and -0.0001 or lastTime or s.t - 0.035
		for _, e in entries do
			local p = e.p
			if not e.bone.Parent or not e.other.Parent or not p.Parent then
				dirtyLayer()
				continue
			end
			local cf = world(e.bone) * e.offset
			e.base.WorldCFrame = cf
			if e.tip then
				e.tip.WorldCFrame = world(e.other) * e.finish
			end
			local particle = p:IsA("ParticleEmitter")
			if reset then
				e.hits = 0
				if particle or p:IsA("Trail") then
					p:Clear()
				end
			end
			local elapsed, event = math.huge, 0
			for index, time in e.times do
				if time > s.t + 0.000001 then
					break
				end
				elapsed = math.max(0, s.t - time)
				event = index
				if time > prior + 0.000001 and (not s.seeking or elapsed < 0.035) then
					e.hits += 1
					if particle and not e.content and e.motion ~= "jetWash" and e.count > 0 then
						p:Emit(math.floor(e.count))
					end
				end
			end
			local on = elapsed < e.duration
			if e.motion == "radialStorm" then
				if not e.storm then
					e.storm = makeStorm(e)
				end
				e.storm(cf, s.t)
			elseif e.motion == "jetWash" then
				drawWash(e, target, cf, elapsed, on)
			elseif e.motion == "electricArc" then
				p.Enabled = false
				if on and not e.arc then
					local colors = p.Color.Keypoints
					e.arc = ElectricArc.new(scene, p.Width0, colors[1].Value, colors[#colors].Value)
				end
				if e.arc then
					e.arc:draw(cf.Position, e.tip.WorldPosition, elapsed, e.duration, e.strengths[event], event)
				end
			elseif e.motion == "ribbon" then
				local dt = if s.seeking or not lastTime
					then -1
					elseif s.cycles ~= round then s.period - lastTime + s.t
					else s.t - lastTime
				followRibbon(e, dt, on)
			elseif e.content then
				showSprites(e, s, cf, reset)
			elseif p:IsA("BasePart") then
				local u = on and elapsed / math.max(0.001, e.duration) or 1
				p.CFrame = cf
				p.Size = e.track.Source.Size * (1 + (e.scale - 1) * u)
				p.Transparency = 1 - (1 - e.track.Source.Transparency) * (1 - u * u)
			else
				if particle then
					p.TimeScale = s.paused and 0 or math.min(s.speed * e.track.Source.TimeScale, 1)
				end
				if p:IsA("Light") and on then
					p.Brightness = e.track.Source.Brightness * (1 - elapsed / e.duration) ^ 2
				end
				p.Enabled = on and not (s.paused and (particle or p:IsA("Trail")))
			end
		end
		lastTime = s.t
		round = s.cycles
	end
	layer.showSprites = showSprites
end
createLayer(vfx)
local function describe(page, length)
	local entries = vfx.entries()
	local list = {}
	local total, peak, windows = 0, 0, {}
	local warnings = {}
	for _, t in rows(page) do
		local o = t.Source
		local times = timesOf(t)
		local row = {
			name = t.Name,
			kind = o.ClassName,
			motion = t:GetAttribute("Motion"),
			washReach = t:GetAttribute("WashReach"),
			surface = t:GetAttribute("Surface"),
			strengths = t:GetAttribute("Strengths"),
			bone = t:GetAttribute("Bone"),
			times = times,
			duration = t:GetAttribute("Duration"),
			count = t:GetAttribute("Count"),
			file = t:GetAttribute("LocalFile"),
			key = t:GetAttribute("TextureKey"),
			muted = t:GetAttribute("Muted") or false,
		}
		if entries then
			for _, e in entries do
				if e.track == t then
					row.triggered = e.hits
					row.texture = e.content and (row.file or row.surface) and "local image preview"
						or tostring(e.p:IsA("ParticleEmitter") and e.p.TextureContent or "")
				end
			end
		end
		table.insert(list, row)
		if row.muted then
			continue
		end
		for _, time in times do
			if time >= length then
				table.insert(warnings, t.Name .. " is outside the loop")
				continue
			end
			if o:IsA("ParticleEmitter") then
				local n = row.count + math.ceil(o.Rate * row.duration)
				total += n
				table.insert(windows, { time, n })
				table.insert(windows, { time + row.duration + o.Lifetime.Max, -n })
			end
		end
	end
	table.sort(windows, function(a, b)
		return a[1] < b[1]
	end)
	local n = 0
	for _, w in windows do
		n += w[2]
		peak = math.max(n, peak)
	end
	if peak > 100 then
		table.insert(warnings, "Over 100 simultaneous particles possible")
	end
	if vfx.warning then
		table.insert(warnings, vfx.warning)
	end
	return { tracks = list, particlesPerLoop = total, estimatedPeakUpperBound = peak, warnings = warnings }
end
local function lengthOf(clip)
	local s = loop().current()
	if s and not s.waiting then
		return s.period
	end
	if clip and clip:IsA("KeyframeSequence") then
		local length = 0
		for _, key in clip:GetKeyframes() do
			length = math.max(length, key.Time)
		end
		if length > 0 then
			return length
		end
	end
	return tonumber(loop().ui.Seconds.Text) or 2
end
local function argModel(path)
	local obj = workspace
	for name in path:gmatch("[^.]+") do
		if name == "Workspace" or name == "workspace" then
			continue
		end
		obj = assert(obj:FindFirstChild(name), "Target not found: " .. name)
	end
	assert(obj:IsA("Model") or obj:IsA("BasePart"), "Select a Model or BasePart")
	return obj
end
local function report()
	local l = loop()
	local cfg = l.settings()
	local s = l.current()
	local length = lengthOf(cfg.clip)
	local r = describe(sheet(cfg.target, cfg.clip), length)
	r.model = cfg.target and cfg.target:GetFullName()
	r.clip = cfg.clip and cfg.clip.Name
	r.seconds = length
	r.position = s and s.t or 0
	r.state = l.ui.State.Text
	r.vfx = cfg.vfx
	return r
end
local function editTrack(target, t, args)
	if args.bone then
		findAnchor(target, args.bone)
	end
	if args.endpoint then
		findAnchor(target, args.endpoint)
	end
	local test = t:Clone()
	modify(test, args)
	test:Destroy()
	modify(t, args)
	touch()
end
local function export(page, model, clip)
	assert(page and #rows(page) > 0, "No tracks to export")
	local root = folder(replicated, "SwissVFXExport", true)
	local name = model.Name .. "_" .. page.Name
	local existing = root:FindFirstChild(name)
	assert(not existing or existing:GetAttribute("SwissVFXSource") == page:GetFullName(), "Export name already in use")
	local bundle = page:Clone()
	bundle.Name = name
	bundle:SetAttribute("SwissVFXSource", page:GetFullName())
	bundle:SetAttribute("Length", lengthOf(clip))
	local pending = 0
	for _, t in rows(bundle) do
		if t:GetAttribute("LocalFile") or t:GetAttribute("Surface") then
			pending += 1
		end
	end
	bundle:SetAttribute("UnresolvedTextures", pending)
	if clip and clip.Archivable then
		local c = clip:Clone()
		c.Name = "Animation"
		c.Parent = bundle
	end
	if existing then
		existing:Destroy()
	end
	bundle.Parent = root
	return { path = bundle:GetFullName(), missingTextureIds = pending }
end
local selected
local function execute(cmd, a)
	local l = loop()
	if cmd == "vfx_sync" then
		local model = argModel(a.target)
		local clip
		if a.clip and a.clip ~= "" then
			for _, candidate in l.scenesFor(model) do
				if candidate.Name == a.clip then
					assert(not clip, "Ambiguous clip name. Use a unique name or select the clip in Swiss Loop.")
					clip = candidate
				end
			end
			assert(clip, "Clip not found for this target. Place a native clip under the rig or use Load clip.")
		end
		l.pin(model)
		if clip then
			l.clip(clip)
		end
		l.configure({ animation = clip ~= nil, vfx = true, seconds = a.seconds or 0 })
		selected = nil
		touch()
	elseif cmd == "vfx_preview" then
		if a.action == "show" or a.action == "hide" then
			vfx.gui.Enabled = a.action == "show"
		elseif a.action == "stop" then
			l.stop()
		elseif a.action == "pause" or a.action == "resume" then
			local s = assert(l.current(), "No preview")
			if (a.action == "pause") ~= s.paused then
				l.pause()
			end
		elseif a.action == "seek" then
			assert(a.time and l.seek(a.time), "Start the preview first")
		else
			l.widget.Enabled = true
			l.configure({ vfx = true })
			assert(l.play(false), l.ui.Status.Text)
		end
	elseif cmd == "vfx_reload" then
		touch()
	elseif cmd ~= "vfx_analyze" and cmd ~= "vfx_status" then
		local cfg = l.settings()
		local model = assert(cfg.target, "Select a model in Swiss Loop first")
		local page = sheet(model, cfg.clip)
		if cmd == "vfx_export" then
			return export(page, model, cfg.clip)
		end
		if cmd == "vfx_create" then
			local src
			if a.selection then
				src = assert(selection:Get()[1], "Select an effect first")
			end
			selected = makeTrack(model, cfg.clip, a, src)
		else
			local t = assert(page and page:FindFirstChild(a.name), "Missing track")
			if cmd == "vfx_timeline" and a.frames then
				a.times = {}
				for _, f in a.frames do
					table.insert(a.times, f / (a.fps or 30))
				end
			end
			editTrack(model, t, a)
			selected = t
		end
		history:SetWaypoint("Swiss VFX · " .. a.name)
	end
	return report()
end
vfx.execute = execute

-- Studio timeline panel.
local input = game:GetService("UserInputService")
local function new(class, parent, props)
	local o = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function curve(obj, r)
	new("UICorner", obj, { CornerRadius = UDim.new(0, r) })
end
local rgb = Color3.fromHex
local px = UDim2.fromOffset
local gui = new(
	"ScreenGui",
	game:GetService("CoreGui"),
	{ Name = "SwissVFXStudio", Enabled = false, DisplayOrder = 101, Archivable = false, ResetOnSpawn = false }
)
vfx.gui = gui
if not tool then
	local toolbar = plugin:CreateToolbar("Swiss VFX")
	tool = {
		owner = plugin,
		toolbar = toolbar,
		button = toolbar:CreateButton(
			"SwissVFXTimeline",
			"Swiss VFX · Timeline",
			"rbxassetid://4458901886",
			"Swiss VFX"
		),
	}
	editor.SwissVFXTool = tool
	tool.owner.Unloading:Once(function()
		local activePlugin = editor.SwissVFX
		if activePlugin then
			activePlugin.dispose()
		end
		editor.SwissVFXTool = nil
		tool.button:Destroy()
		tool.toolbar:Destroy()
	end)
end
local button = tool.button
button.ClickableWhenViewportHidden = true
listen(button.Click, function()
	gui.Enabled = not gui.Enabled
end)
listen(gui:GetPropertyChangedSignal("Enabled"), function()
	button:SetActive(gui.Enabled)
end)
button:SetActive(gui.Enabled)
local panel = new("Frame", gui, {
	Name = "VFXPanel",
	Size = px(506, 360),
	Position = UDim2.new(0, 20, 1, -382),
	BackgroundColor3 = rgb("1B202A"),
	BorderSizePixel = 0,
	Active = true,
})
curve(panel, 10)
local scale = new("UIScale", panel, { Scale = 1 })
local ui = {}
local specs = {
	{ "Title", "L", 16, 10, 150, 24, "Swiss VFX", 18, "#F6F9FF" },
	{ "Rig", "L", 166, 12, 290, 22, "No target selected", 13, "#A0B5CC" },
	{ "Close", "B", 471, 8, 26, 26, "×", 20 },
	{ "Clock", "L", 16, 43, 110, 21, "0.00 / 6.40 s", 12, "#68EDCC" },
	{ "Ruler", "B", 133, 44, 357, 20, "", 11, nil, "#26303D" },
	{ "Tracks", "F", 14, 70, 480, 108, "", 0, nil, "#151A22" },
	{ "Transport", "B", 16, 188, 80, 30, "Start", 13, "#0D3028", "#61E8C6" },
	{ "Stop", "B", 103, 188, 63, 30, "Stop", 12 },
	{ "Add", "B", 173, 188, 121, 30, "+ Selection", 12 },
	{ "Bind", "B", 301, 188, 99, 30, "Bind", 12 },
	{ "Mute", "B", 407, 188, 83, 30, "Mute", 12 },
	{ "Detail", "L", 16, 225, 474, 23, "No track", 13, "#EAF3FF" },
	{ "WhenLabel", "L", 16, 253, 180, 16, "KEY TIMES (s)", 10 },
	{ "CountLabel", "L", 205, 253, 68, 16, "COUNT", 10 },
	{ "DurationLabel", "L", 283, 253, 70, 16, "DURATION (s)", 10 },
	{ "When", "T", 16, 272, 181, 30, "0.7, 3.5", 13 },
	{ "Count", "T", 205, 272, 69, 30, "1", 13 },
	{ "Duration", "T", 283, 272, 70, 30, "0", 13 },
	{ "Source", "B", 362, 272, 128, 30, "Properties", 12 },
	{ "Hint", "L", 16, 308, 332, 24, "Click the timeline or drag a key.", 12, "#A6B8CD" },
	{ "Flight", "B", 358, 306, 132, 24, "Flight · Auto", 12, "9AE8FF", "1E384E" },
	{ "Grip", "F", 200, 343, 106, 5, "", 0, nil, "#FFFFFF" },
}
local function control(parent, name, k, x, y, w, h, txt, size, fg, bg)
	local class = ({ L = "TextLabel", T = "TextBox", B = "TextButton", F = "Frame", S = "ScrollingFrame" })[k]
	local o = new(class, parent, { Name = name, Position = px(x, y), Size = px(w, h), BorderSizePixel = 0 })
	if k == "L" then
		o.BackgroundTransparency = 1
		o.TextXAlignment = Enum.TextXAlignment.Left
	else
		o.BackgroundColor3 = rgb(bg or (k == "T" and "10141B" or "303B4B"))
		curve(o, 6)
	end
	if k ~= "F" and k ~= "S" then
		o.Font = if k == "T" or name == "Hint" then Enum.Font.GothamMedium else Enum.Font.GothamBold
		o.TextSize = size
		o.TextColor3 = rgb(fg or (k == "L" and "9BACC2" or "EDF4FA"))
		o.Text = txt
		o.TextTruncate = Enum.TextTruncate.AtEnd
		if k == "T" then
			o.ClearTextOnFocus = false
		end
	end
	return o
end
for _, spec in specs do
	if spec[1] == "Tracks" then
		spec[2] = "S"
	end
	ui[spec[1]] = control(panel, table.unpack(spec, 1, 10))
end
local tracks = ui.Tracks
tracks.ScrollingDirection = Enum.ScrollingDirection.Y
tracks.ScrollBarThickness = 3
local grip = control(panel, "Drag", "B", 0, 331, 506, 29, "", 10)
grip.BackgroundTransparency = 1
local cursor = control(panel, "Position", "F", 133, 43, 2, 135, "", 0, nil, "FFFFFF")
cursor.ZIndex = 6
cursor.BackgroundTransparency = 0.17
for i = 0, 10 do
	control(
		ui.Ruler,
		"Tick",
		"F",
		math.floor(i * 35.2),
		i % 5 == 0 and 3 or 9,
		2,
		i % 5 == 0 and 14 or 8,
		"",
		0,
		nil,
		"64768D"
	)
end
local function move(x, y)
	local bound = gui.AbsoluteSize - panel.AbsoluteSize
	panel.Position = px(math.clamp(x, 0, math.max(0, bound.X)), math.clamp(y, 0, math.max(0, bound.Y)))
end
local function resize()
	scale.Scale = math.min(1, (gui.AbsoluteSize.X - 4) / 506, (gui.AbsoluteSize.Y - 4) / 360)
	local pos = panel.AbsolutePosition - gui.AbsolutePosition
	move(pos.X, pos.Y)
end
listen(gui:GetPropertyChangedSignal("AbsoluteSize"), resize)
task.defer(resize)
local function hint(text, err)
	ui.Hint.Text = text
	ui.Hint.TextColor3 = rgb(err and "FFB27C" or "A6B8CD")
end
local function guard(fn)
	local ok, err = pcall(fn)
	if not ok then
		hint(tostring(err), true)
		vfx.redraw = true
	end
end
local currentPage, currentModel, currentClip, currentLength
local function apply(a)
	assert(selected and selected.Parent == currentPage, "Select a track first")
	editTrack(currentModel, selected, a)
	history:SetWaypoint("VFX · " .. selected.Name)
end
local drag
local function scrub(x)
	local u = math.clamp((x - ui.Ruler.AbsolutePosition.X) / (352 * scale.Scale), 0, 1)
	local time = math.clamp(math.round(u * currentLength * 30) / 30, 0, math.max(0, currentLength - 0.0001))
	if loop().current() then
		loop().seek(time)
	end
	return time
end
local function down(i)
	return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function beginMove(i)
	if down(i) then
		drag = { start = i.Position, pos = panel.AbsolutePosition - gui.AbsolutePosition, kind = "panel" }
	end
end
listen(grip.InputBegan, beginMove)
listen(ui.Title.InputBegan, beginMove)
listen(ui.Ruler.InputBegan, function(i)
	if down(i) then
		guard(function()
			assert(loop().current(), "Click Start first")
			drag = { kind = "scrub" }
			scrub(i.Position.X)
		end)
	end
end)
listen(input.InputChanged, function(i)
	if
		not drag
		or not (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch)
	then
		return
	end
	if drag.kind == "panel" then
		local d = i.Position - drag.start
		move(drag.pos.X + d.X, drag.pos.Y + d.Y)
	else
		guard(function()
			drag.time = scrub(i.Position.X)
			if drag.dot then
				drag.dot.Position = px(math.floor(352 * drag.time / currentLength) - 6, 8)
			end
		end)
	end
end)
listen(input.InputEnded, function(i)
	if not drag or not down(i) then
		return
	end
	local d = drag
	drag = nil
	if d.dot then
		guard(function()
			selected = d.track
			if d.time then
				local times = timesOf(selected)
				times[d.index] = d.time
				apply({ times = times })
			end
			vfx.redraw = true
		end)
	end
end)
local function render(page, target, clip, length)
	currentPage, currentModel, currentClip, currentLength = page, target, clip, length
	vfx.redraw = false
	local list = rows(page)
	if not selected or not page or selected.Parent ~= page then
		selected = list[1]
	end
	ui.Rig.Text = target and target.Name .. "   /   " .. (clip and clip.Name or "Free Preview")
		or "Select a target in Swiss Loop"
	tracks:ClearAllChildren()
	tracks.CanvasSize = px(0, #list * 34 + 6)
	if #list == 0 then
		control(
			tracks,
			"Empty",
			"L",
			14,
			30,
			448,
			42,
			"Select an effect in Explorer and click + Selection.",
			13,
			"B8CADB"
		)
	end
	for i, t in list do
		local y = 5 + (i - 1) * 34
		local muted = t:GetAttribute("Muted")
		local tint = muted and "8390A1" or ({ "66E9CD", "8BC6FF", "FFD16E", "E7A8FF" })[(i - 1) % 4 + 1]
		local label =
			control(tracks, "Track", "B", 6, y, 107, 28, t.Name, 12, tint, t == selected and "354759" or "222D3B")
		label.Activated:Connect(function()
			selected = t
			vfx.redraw = true
		end)
		local bar = control(tracks, "Lane", "F", 119, y, 352, 28, "", 0, nil, "232D3B")
		for j, time in timesOf(t) do
			local x = math.floor(352 * math.clamp(time / length, 0, 1))
			local duration = t:GetAttribute("Duration") or 0
			if duration > 0 and x < 352 then
				local tail = control(
					bar,
					"Duration",
					"F",
					x,
					10,
					math.min(352 - x, 352 * duration / length),
					8,
					"",
					0,
					nil,
					tint
				)
				tail.BackgroundTransparency = 0.66
			end
			local dot = control(bar, "Time", "B", x - 6, 8, 12, 12, "", 10, nil, time >= length and "FF8855" or tint)
			dot.InputBegan:Connect(function(inputObject)
				if not down(inputObject) then
					return
				end
				guard(function()
					drag = { kind = "key", dot = dot, track = t, index = j }
					if loop().current() then
						loop().seek(time)
					end
				end)
			end)
		end
	end
	ui.Detail.Text = selected
			and selected.Name .. "    /    " .. selected:GetAttribute("Bone") .. "    ·    " .. selected.Source.ClassName
		or "No track selected"
	ui.Mute.Text = selected and selected:GetAttribute("Muted") and "Unmute" or "Mute"
	local pretty = {}
	if selected then
		for _, t in timesOf(selected) do
			table.insert(pretty, string.format("%.3f", t):gsub("0+$", ""):gsub("%.$", "") .. "")
		end
	end
	ui.When.Text = table.concat(pretty, ", ")
	ui.Count.Text = selected and tostring(selected:GetAttribute("Count")) or ""
	ui.Duration.Text = selected and tostring(selected:GetAttribute("Duration")) or ""
end
local function action(o, fn)
	listen(o.Activated, function()
		guard(fn)
	end)
end
-- Flight preview leaves saved tracks unchanged.
function vfx.transport(detail)
	assert(detail == nil or detail == 1 or detail == 0.65 or detail == 0.25, "Flight profile")
	vfx.flightPreview = detail ~= nil
	vfx.flightDetail = detail
	ui.Flight.Text = detail and ("Flight · " .. math.round(detail * 100) .. "%") or "Flight · Auto"
	vfx.dirty = true
	vfx.redraw = true
end
action(ui.Flight, function()
	local d = vfx.flightDetail
	vfx.transport(if not d then 1 elseif d == 1 then 0.65 elseif d == 0.65 then 0.25 else nil)
	hint(if vfx.flightPreview then "Flight preview active · ground effects hidden" else "Using the model profile.")
end)
action(ui.Close, function()
	gui.Enabled = false
end)
action(ui.Transport, function()
	local l = loop()
	if l.current() then
		l.pause()
	else
		l.configure({ vfx = true })
		assert(l.play(false), l.ui.Status.Text)
	end
end)
action(ui.Stop, function()
	loop().stop()
end)
action(ui.Source, function()
	assert(selected, "Choose a track")
	selection:Set({ selected.Source })
	hint("Studio property edits appear in the preview immediately.")
end)
action(ui.Mute, function()
	assert(selected, "Choose a track")
	apply({ muted = not selected:GetAttribute("Muted") })
end)
action(ui.Bind, function()
	local obj = selection:Get()[1]
	assert(
		obj and obj:IsDescendantOf(currentModel) and (obj:IsA("Attachment") or obj:IsA("BasePart")),
		"Select a Bone, Attachment or BasePart inside the model"
	)
	apply({ bone = obj.Name })
	hint("Bound to " .. obj.Name)
end)
action(ui.Add, function()
	local source = assert(selection:Get()[1], "Select an effect in Explorer")
	assert(currentModel, "Pin a target in Swiss Loop first")
	local name = source.Name:gsub("[./]", "_")
	local base = name
	local k = 1
	while currentPage and currentPage:FindFirstChild(name) do
		k += 1
		name = base .. " " .. k
	end
	local s = loop().current()
	local at = s and s.t or 0
	local bone = "@pivot"
	if
		source.Parent
		and source.Parent:IsDescendantOf(currentModel)
		and (source.Parent:IsA("Attachment") or source.Parent:IsA("BasePart"))
	then
		bone = source.Parent.Name
	end
	execute("vfx_create", { name = name, times = { at }, bone = bone, selection = true })
	hint("Track added. Select a bone in Explorer and click Bind.")
end)
listen(ui.When.FocusLost, function()
	guard(function()
		local times = {}
		for val in ui.When.Text:gmatch("[^,;%s]+") do
			table.insert(times, assert(tonumber(val), "Enter seconds with a decimal point") + 0)
		end
		apply({ times = times })
	end)
end)
for field, key in { Count = "count", Duration = "duration" } do
	listen(ui[field].FocusLost, function()
		guard(function()
			local val = tonumber((ui[field].Text:gsub(",", ".")))
			assert(val and val >= 0 and val <= (key == "count" and 500 or 600), "Invalid value")
			apply({ [key] = key == "count" and math.floor(val) or val })
		end)
	end)
end
-- Keep particle age and origin fixed while moving the camera during pause.

local lastView
listen(rs.PreRender, function()
	for layer in movingLayers do
		layer.follow()
	end
	local l = editor.SwissLoop
	local s = l and l.current()
	local cam = workspace.CurrentCamera
	local entries = vfx.entries()
	if not s or not s.paused or s.designer ~= vfx or not entries or not cam then
		lastView = nil
		return
	end
	if lastView == cam.CFrame then
		return
	end
	lastView = cam.CFrame
	for _, e in entries do
		if e.motion == "jetWash" and e.wash and e.wash.visible then
			for _, mark in e.wash.dust do
				local pos = mark.quad.Position
				mark.quad.CFrame = CFrame.new(pos) * cam.CFrame.Rotation * CFrame.Angles(0, math.pi, mark.roll)
			end
		elseif e.content and e.base.Parent and e.motion ~= "groundRing" then
			vfx.showSprites(e, s, e.base.WorldCFrame, false)
		end
	end
end)
local timer = 0
listen(rs.Heartbeat, function(dt)
	timer += dt
	if timer < 1 / 30 or not editor.SwissLoop then
		return
	end
	timer = 0
	guard(function()
		local l = loop()
		local cfg = l.settings()
		local s = l.current()
		if s and s.paused and not s.waiting and s.designer == vfx and vfx.dirty then
			l.seek(s.t)
		end
		if not gui.Enabled then
			return
		end
		local page = sheet(cfg.target, cfg.clip)
		local length = if s and not s.waiting
			then s.period
			elseif currentClip ~= cfg.clip or not currentLength or vfx.redraw then lengthOf(cfg.clip)
			else currentLength
		if
			not drag
			and (
				vfx.redraw
				or currentPage ~= page
				or currentModel ~= cfg.target
				or currentClip ~= cfg.clip
				or length ~= currentLength
			)
		then
			render(page, cfg.target, cfg.clip, length)
		end
		local t = s and s.t or 0
		cursor.Position = px(133 + math.floor(352 * math.min(t / length, 1)), 43)
		ui.Clock.Text = string.format("%.2f / %.2f s", t, length)
		ui.Transport.Text = not s and "Start" or s.paused and "Resume" or "Pause"
		if vfx.warning then
			hint(vfx.warning, true)
		elseif ui.Hint.Text:find("Reload local texture") then
			hint("Local textures loaded.")
		end
	end)
end)
function vfx.dispose()
	if vfx.closed then
		return
	end
	vfx.closed = true
	if vfx.swiss then
		vfx.swiss.dispose()
	end
	for _, c in connections do
		c:Disconnect()
	end
	vfx.clear()

	for _, im in images do
		im:Destroy()
	end
	gui:Destroy()
	if editor.SwissVFX == vfx then
		editor.SwissVFX = nil
	end
end
vfx.panel = panel
vfx.ui = ui
editor.SwissVFX = vfx

-- Swiss VFX | Automation
do
	-- selene: allow(global_usage)
	local bridge = _G
	local host = assert(bridge.SwissVFX, "Swiss VFX is unavailable")
	local api = { version = 1, receive = vfx.receive }
	assert(not host.swiss or not host.swiss.session, "Capture in progress")
	if host.swiss and host.swiss.dispose then
		host.swiss.dispose()
	end
	local function duration(clip)
		local n = 0
		if clip then
			for _, key in clip:GetKeyframes() do
				n = math.max(n, key.Time)
			end
		end
		return n
	end
	local function anchor(rig, name)
		if name and name ~= "@pivot" and name ~= "" then
			local count = 0
			for _, obj in rig:GetDescendants() do
				if obj.Name == name and (obj:IsA("Attachment") or obj:IsA("BasePart")) then
					count += 1
				end
			end
			assert(count == 1, "Missing or ambiguous anchor: " .. name)
		end
		return findAnchor(rig, name)
	end
	local function add(rig, clip, a, draft)
		assert(a.kind == "ParticleEmitter" or a.kind == "Trail" or a.kind == "Beam", "Missing effect type")
		anchor(rig, a.bone)
		if a.endpoint then
			anchor(rig, a.endpoint)
		end
		if a.kind ~= "ParticleEmitter" then
			assert(a.endpoint or a.finish, "Set a second anchor or finish offset")
		end
		if a.textureKey then
			assert(imageFor(a.textureKey), "Texture not loaded")
		end
		for _, pair in
			{
				{ "count", 0, 1000 },
				{ "duration", 0, 600 },
				{ "lifetime", 0.001, 20 },
				{ "rate", 0, 1000 },
				{ "opacity", 0, 1 },
				{ "size", 0.001, 500 },
			}
		do
			local n = a[pair[1]]
			if n ~= nil then
				assert(type(n) == "number" and n >= pair[2] and n <= pair[3], "Check value: " .. pair[1])
			end
		end
		local length = duration(clip)
		for _, t in a.times or { 0 } do
			assert(length == 0 or t < length, "Time exceeds clip duration")
		end
		local t = makeTrack(rig, clip, a, nil, draft)
		local p = t.Source
		if a.kind == "Trail" then
			if a.size then
				p.WidthScale = NumberSequence.new(a.size, 0)
			end
			p.FaceCamera = true
		end
		if not p:IsA("ParticleEmitter") then
			if a.emission then
				p.LightEmission = a.emission
			end
			if a.opacity then
				p.Transparency = NumberSequence.new(1 - a.opacity)
			end
		end
		return t
	end
	-- Validate the entire draft before adding new tracks.
	function api.apply(rig, clip, recipes)
		assert(rs:IsEdit() and #recipes > 0, "Empty draft")
		local original = sheet(rig, clip)
		local temp = Instance.new("Folder")
		local ok, result = pcall(function()
			for _, a in recipes do
				assert(not (original and original:FindFirstChild(a.name)), "Track already exists: " .. a.name)
				add(rig, clip, a, temp)
			end
			local page = sheet(rig, clip, true)
			local created = {}
			for _, track in temp:GetChildren() do
				track.Parent = page
				table.insert(created, track.Name)
			end
			host.dirty = true
			host.redraw = true
			return created
		end)
		temp:Destroy()
		assert(ok, tostring(result))
		return result
	end
	function api.attachment(rig, bone, name, offset)
		local b = anchor(rig, bone)
		assert(b:IsA("BasePart") or b:IsA("Bone"), "Bone or BasePart required")
		local cf = offset or CFrame.identity
		local prior = b:FindFirstChild(name)
		if prior then
			assert(
				prior.ClassName == "Attachment"
					and prior:GetAttribute("SwissAnchor")
					and prior.CFrame:FuzzyEq(cf, 0.0001),
				"Anchor name already in use"
			)
			return prior
		end
		assert(not rig:FindFirstChild(name, true), "Ambiguous anchor name")
		local at = Instance.new("Attachment")
		at.Name = name
		at.CFrame = cf
		at.Visible = false
		at:SetAttribute("SwissAnchor", true)
		at.Parent = b
		return at
	end
	for method, kind in { beam = "Beam", trail = "Trail", particles = "ParticleEmitter" } do
		api[method] = function(rig, clip, spec)
			local a = table.clone(spec)
			a.kind = kind
			return api.apply(rig, clip, { a })
		end
	end
	-- Include particles from earlier cycles in the peak estimate.
	function api.budget(rig, clip, options, page)
		local opt = options or {}
		local period = opt.seconds or duration(clip)
		assert(period > 0 and period < math.huge, "Missing clip duration")
		local cycle = if opt.looped == nil then (not clip or clip.Loop) else opt.looped
		local result = {
			period = period,
			tracks = 0,
			beams = 0,
			trails = 0,
			emitters = 0,
			attachments = 0,
			perCycle = 0,
			peak = 0,
			events = {},
			warnings = {},
		}
		local changes, base = {}, 0
		local function interval(a, b, num)
			if num <= 0 or b <= a then
				return
			end
			if cycle then
				local n = math.floor((b - a) / period)
				base += n * num
				b -= n * period
				if b > period then
					base += num
					b -= period
				end
			end
			changes[a] = (changes[a] or 0) + num
			changes[b] = (changes[b] or 0) - num
		end
		for _, t in rows(page or sheet(rig, clip)) do
			if t:GetAttribute("Muted") then
				continue
			end
			local p = t.Source
			anchor(rig, t:GetAttribute("Bone"))
			anchor(rig, t:GetAttribute("Endpoint"))
			local d = t:GetAttribute("Duration") or 0
			local count = t:GetAttribute("Count") or 0
			local particle = p:IsA("ParticleEmitter")
			result.tracks += 1
			result.attachments += if p:IsA("Beam") or p:IsA("Trail") then 2 else 1
			if particle then
				result.emitters += 1
			elseif p:IsA("Beam") then
				result.beams += 1
			elseif p:IsA("Trail") then
				result.trails += 1
			end
			for _, time in timesOf(t) do
				if time >= period then
					table.insert(result.warnings, t.Name .. " exceeds clip duration")
					continue
				end
				local tail = if particle
					then p.Lifetime.Max / math.max(0.001, p.TimeScale)
					elseif p:IsA("Trail") then p.Lifetime
					else 0
				local n = 0
				if particle then
					if p.TimeScale == 0 then
						table.insert(result.warnings, t.Name .. " TimeScale 0 · unbounded duration")
					end
					local continuous = math.ceil(p.Rate * d)
					interval(time, time + tail, math.floor(count))
					interval(time, time + tail + d, continuous)
					n = math.floor(count) + continuous
					result.perCycle += n
				end
				table.insert(result.events, { track = t.Name, at = time, duration = d, tail = tail, particles = n })
			end
		end
		local points = {}
		for k in changes do
			table.insert(points, k)
		end
		table.sort(points)
		local active = base
		result.peak = base
		for _, t in points do
			active += changes[t]
			if active > result.peak then
				result.peak = active
				result.peakTime = t
			end
		end
		result.perSecond = result.perCycle / period
		if result.peak > (opt.limit or 100) then
			table.insert(result.warnings, "Particle budget exceeded")
		end
		table.sort(result.events, function(a, b)
			return a.at < b.at or a.at == b.at and a.track < b.track
		end)
		return result
	end
	local function xyz(v)
		return { v.X, v.Y, v.Z }
	end
	function api.close(id)
		local s = api.session
		if not s then
			return true
		end
		assert(s.id == id, "Capture belongs to another session")
		api.session = nil
		if s.layer.clear then
			s.layer.clear()
		end
		if s.restore then
			s.restore()
		end
		s.root:Destroy()
		return true
	end
	-- Correct legacy anchors only when the previous value matches exactly.
	local function align(rig, page, tips)
		local fixes = {}
		if not tips or not rig.PrimaryPart then
			return fixes
		end
		for _, row in rows(page) do
			local function resolve(bone, key)
				local point = tips[bone]
				if not point then
					return
				end
				local b = anchor(rig, bone)
				if not b:IsA("Bone") then
					return
				end
				local p = Vector3.new(table.unpack(point))
				local old = b.WorldCFrame:PointToObjectSpace(rig.PrimaryPart.CFrame * p)
				local correct = b.WorldCFrame:PointToObjectSpace(rig:GetPivot() * p)
				local value = row:GetAttribute(key)
				if (value - old).Magnitude < 0.002 and (correct - value).Magnitude > 0.002 then
					row:SetAttribute(key, correct)
					table.insert(fixes, row.Name .. " / " .. key)
					return correct - value
				end
			end
			local bone = row:GetAttribute("Bone")
			local other = row:GetAttribute("Endpoint")
			local shift = resolve(bone, "Offset")
			if row.Source:IsA("Trail") and bone == other and shift then
				row:SetAttribute("Finish", row:GetAttribute("Finish") + shift)
			elseif other and row.Source:IsA("Beam") then
				resolve(other, "Finish")
			end
		end
		return fixes
	end
	function api.begin(id, rig, clip, opt)
		assert(rs:IsEdit() and not api.session and type(id) == "string", "Capture busy")
		local root = Instance.new("Folder")
		root.Name = "SwissInspector_" .. id
		root.Archivable = false
		root:SetAttribute("_SwissLoopPreview", true)
		local s = { root = root, id = id, clip = clip, layer = {}, stamp = os.clock() }
		api.session = s
		task.spawn(function()
			while api.session == s do
				task.wait(5)
				if api.session == s and os.clock() - s.stamp > 90 then
					api.close(id)
				end
			end
		end)
		local ok, answer = pcall(function()
			local copy = assert(rig:Clone(), "Cannot clone rig")
			copy.Parent = root
			for _, o in copy:GetDescendants() do
				if o:IsA("LuaSourceContainer") or o:IsA("Animator") or o:IsA("Sound") then
					o:Destroy()
				elseif o:IsA("Bone") or o:IsA("Motor6D") then
					o.Transform = CFrame.identity
				elseif o:IsA("ParticleEmitter") or o:IsA("Beam") or o:IsA("Trail") then
					o.Enabled = false
				end
			end
			local cf, size = copy:GetBoundingBox()
			local anchorPos = Vector3.new(0, 512, -1536)
			local rotate = CFrame.Angles(0, math.pi, 0)
			copy:PivotTo(CFrame.new(anchorPos) * rotate * CFrame.new(-copy:GetPivot():PointToObjectSpace(cf.Position)))
			root.Parent = workspace
			local page = sheet(rig, clip)
			local draft = if page then page:Clone() else Instance.new("Folder")
			draft.Name = "Effects"
			draft.Parent = root
			local adjusted = align(rig, draft, opt.tips)
			for _, a in opt.effects or {} do
				add(copy, clip, a, draft)
			end
			s.rig = copy
			local inspection
			s.pose, s.restore, inspection = loop().swiss.sampler(copy, clip)
			s.period = inspection.length
			createLayer(s.layer)
			s.layer.swissPage = draft
			local budget = api.budget(copy, clip, opt.budget, draft)
			s.count = budget.tracks
			local centre = copy:GetBoundingBox().Position
			local radius = math.max(size.X, size.Y, size.Z)
			local view = opt.view or { 0.36, 0.18, 1 }
			local eye = centre + Vector3.new(table.unpack(view)).Unit * radius * (opt.distance or 1.35)
			s.layer.camera = CFrame.lookAt(eye, centre)
			local backdrop = Instance.new("Part")
			backdrop.Name = "SwissBackdrop"
			backdrop.Anchored = true
			backdrop.CanCollide = false
			backdrop.CanTouch = false
			backdrop.CanQuery = false
			backdrop.CastShadow = false
			backdrop.Material = Enum.Material.SmoothPlastic
			backdrop.Color = Color3.fromRGB(44, 55, 82)
			backdrop.Size = Vector3.new(radius * 18, radius * 12, 0.1)
			backdrop.CFrame = CFrame.lookAt(centre, eye) * CFrame.new(0, 0, radius * 1.35)
			backdrop.Parent = root
			return { eye = xyz(eye), aim = xyz(centre), budget = budget, length = s.period, adjusted = adjusted }
		end)
		if not ok then
			api.close(id)
			error(answer, 0)
		end
		return answer
	end
	function api.frame(id, t)
		local s = api.session
		assert(s and s.id == id, "Invalid capture")
		s.stamp = os.clock()
		local ok, answer = pcall(function()
			assert(rs:IsEdit() and t >= 0 and t <= s.period + 0.0001, "Time outside capture range")
			s.layer.clear()
			-- Warm up particles and trails in editor frames.
			local steps = math.ceil(math.min(0.6, t) * 30)
			for i = steps, 0, -1 do
				assert(s == api.session, "Capture ended")
				local now = math.max(0, t - i / 30)
				s.pose(now)
				s.layer.draw(
					{ t = now, cycles = 1, period = s.period, speed = 1, paused = false, seeking = false },
					s.rig,
					s.clip
				)
				assert(not s.layer.warning, s.layer.warning)
				if i > 0 then
					task.wait(1 / 30)
				end
			end
			local entries = s.layer.entries()
			assert(#entries == s.count, "Missing VFX tracks")
			local hits, attachments = 0, 0
			for _, e in entries do
				hits += e.hits
				attachments += if e.tip then 2 else 1
				if e.p:IsA("ParticleEmitter") then
					e.p.TimeScale = 0
				end
			end
			task.wait()
			return { time = t, hits = hits, tracks = #entries, attachments = attachments }
		end)
		if not ok then
			api.close(id)
			error(answer, 0)
		end
		return answer
	end
	local controls = host.ui
	controls.Title.Text = "Swiss VFX"
	controls.Title.Size = UDim2.fromOffset(112, 24)
	controls.Rig.Position = UDim2.fromOffset(213, 12)
	controls.Rig.Size = UDim2.fromOffset(247, 22)
	local btn = controls.Stop:Clone()
	btn.Name = "SwissBudget"
	btn.Text = "Budget"
	btn.Size = UDim2.fromOffset(73, 24)
	btn.Position = UDim2.fromOffset(131, 10)
	btn.Parent = host.panel
	btn.Activated:Connect(function()
		local state = loop().settings()
		local ok, result = pcall(
			api.budget,
			state.target,
			state.clip,
			{ seconds = if state.clip then duration(state.clip) else tonumber(state.seconds) }
		)
		controls.Hint.Text = if ok
			then string.format(
				"%d tracks · ~%d peak · %.1f/s · %d notes",
				result.tracks,
				result.peak,
				result.perSecond,
				#result.warnings
			)
			else tostring(result)
		if ok then
			for _, message in result.warnings do
				warn(message)
			end
		end
	end)
	function api.dispose()
		if api.session then
			api.close(api.session.id)
		end
		btn:Destroy()
		if vfx ~= host then
			for _, im in images do
				im:Destroy()
			end
		end
	end
	host.swiss = api
end
