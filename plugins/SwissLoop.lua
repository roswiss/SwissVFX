-- Swiss Loop | Animation and effects preview for Roblox Studio.
local RunService = game:GetService("RunService")
if not RunService:IsEdit() then
	return
end
local Selection = game:GetService("Selection")
local provider = game:GetService("AnimationClipProvider")
-- Studio MCP and the installed plugin share this editor-only session.
-- selene: allow(global_usage)
local sharedEditor = _G
-- Keep the toolbar across a hot reload.
local tool = sharedEditor.SwissLoopTool
if sharedEditor.SwissLoop then
	if not tool then
		return -- Reuse the installed plugin after a restart.
	end
	sharedEditor.SwissLoop.dispose()
end
local session = { version = 3 }
local connections = {}
local function listen(signal, callback)
	table.insert(connections, signal:Connect(callback))
end
local widget = Instance.new("ScreenGui")
widget.Name = "SwissLoopEditor"
widget.Enabled = false
widget.DisplayOrder = 100
widget.ResetOnSpawn = false
widget.Archivable = false
widget.Parent = game:GetService("CoreGui")
session.widget = widget
if not tool then
	local toolbar = plugin:CreateToolbar("Swiss Loop")
	tool = {
		owner = plugin,
		toolbar = toolbar,
		button = toolbar:CreateButton(
			"SwissLoop",
			"Loop animation and effects",
			"rbxassetid://4458901886",
			"Swiss Loop"
		),
	}
	sharedEditor.SwissLoopTool = tool
	tool.owner.Unloading:Once(function()
		local active = sharedEditor.SwissLoop
		if active then
			active.dispose()
		end
		sharedEditor.SwissLoopTool = nil
		tool.button:Destroy()
		tool.toolbar:Destroy()
	end)
end
local button = tool.button
button.ClickableWhenViewportHidden = true
button:SetActive(widget.Enabled)
listen(button.Click, function()
	widget.Enabled = not widget.Enabled
end)

-- Layout from SwissUI / SwissLoop. Keep the transport usable on narrow docks.
local rows = {
	{ "Title", "L", 16, 12, 170, 26, "Swiss Loop", 19, "#F4F7FB" },
	{ "State", "L", 170, 14, 110, 22, "READY", 11, "#58EAC7" },
	{ "TargetLabel", "L", 16, 48, 200, 18, "TARGET", 11 },
	{ "Target", "L", 16, 70, 203, 34, "No target", 15, "#F4F7FB", "#252D38" },
	{ "Pin", "B", 227, 70, 97, 34, "Select", 13 },
	{ "Anim", "B", 16, 119, 150, 35, "Animation", 14, "#63F4CF", "#14443F" },
	{ "Vfx", "B", 174, 119, 150, 35, "VFX", 14, "#63F4CF", "#14443F" },
	{ "ClipLabel", "L", 16, 169, 300, 18, "SCENES  ·  0", 11 },
	{ "Scenes", "B", 16, 191, 308, 34, "Select a target first", 13, "#63F4CF" },
	{ "Asset", "T", 16, 233, 203, 34, "Asset ID or Auto", 13 },
	{ "Clip", "B", 227, 233, 97, 34, "Load clip", 13 },
	{ "SecondsLabel", "L", 16, 282, 154, 18, "DURATION (s)", 11 },
	{ "SpeedLabel", "L", 174, 282, 150, 18, "SPEED (x)", 11 },
	{ "Seconds", "T", 16, 304, 150, 34, "Auto", 14 },
	{ "Speed", "T", 174, 304, 150, 34, "1", 14 },
	{ "Status", "L", 16, 349, 308, 38, "Choose a scene or load a clip.", 13, "#C0CDDB" },
	{ "Time", "L", 16, 390, 308, 22, "0.00 s", 12, "#B2C2D4" },
	{ "Rail", "F", 16, 418, 308, 5, "", 0, nil, "#333D4D" },
	{ "Start", "B", 16, 442, 144, 38, "Start", 15, "#092B26", "#5EE9C5" },
	{ "Stop", "B", 168, 442, 75, 38, "Stop", 13 },
	{ "Demo", "B", 251, 442, 73, 38, "Demo", 13 },
}
local color = Color3.fromHex
local canvas = Instance.new("ScrollingFrame")
canvas.Name = "LoopPanel"
canvas.BackgroundColor3 = color("1B202A")
local panel = Instance.new("Frame")
panel.Name = "SwissLoop"
panel.BackgroundColor3 = color("1B202A")
panel.BorderSizePixel = 0
panel.Size = UDim2.new(1, -16, 1, -16)
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
Instance.new("UISizeConstraint", panel).MaxSize = Vector2.new(340, 557)
panel.Position = UDim2.new(1, -356, 0.5, -278)
panel.Parent = widget
session.panel = panel
canvas.Size = UDim2.new(1, 0, 1, -30)
canvas.BorderSizePixel = 0
canvas.ScrollingDirection = Enum.ScrollingDirection.Y
canvas.ScrollBarThickness = 4
canvas.CanvasSize = UDim2.fromOffset(0, 440)
canvas.Parent = panel
local ui = {}
session.ui = ui
local classes = { F = "Frame", L = "TextLabel", B = "TextButton", T = "TextBox" }
for _, r in rows do
	local name, k, x, y, w, h, txt, size, fg, bg = table.unpack(r, 1, 10)
	local item = Instance.new(classes[k])
	item.Name = name
	item.BorderSizePixel = 0
	item.Position = UDim2.new(x / 340, 0, 0, y)
	item.Size = UDim2.new(w / 340, 0, 0, h)
	bg = bg or (k == "B" and "303B4B" or k == "T" and "10141B" or nil)
	if bg then
		item.BackgroundColor3 = color(bg)
		Instance.new("UICorner", item).CornerRadius = UDim.new(0, 7)
	else
		item.BackgroundTransparency = 1
	end
	if k ~= "F" then
		item.Font = if k == "T" or name == "Status" then Enum.Font.GothamMedium else Enum.Font.GothamBold
		item.TextSize = size
		item.TextColor3 = color(fg or (k == "L" and "9BACC2" or "EDF4FA"))
		item.TextXAlignment = if name == "State"
			then Enum.TextXAlignment.Right
			elseif k == "L" and not bg then Enum.TextXAlignment.Left
			else Enum.TextXAlignment.Center
		item.TextWrapped = name == "Status"
		item.TextTruncate = Enum.TextTruncate.AtEnd
		if k == "T" then
			item.ClearTextOnFocus = false
			item.PlaceholderText = txt
			item.PlaceholderColor3 = color("A5B4C5")
			item.Text = ""
		else
			item.Text = txt
		end
	end
	item.Parent = canvas
	ui[name] = item
end
local close = Instance.new("TextButton")
close.Name = "Close"
close.Size = UDim2.fromOffset(32, 32)
close.Position = UDim2.new(1, -40, 0, 9)
close.Text = "×"
close.TextColor3 = color("D4E0ED")
close.TextSize = 24
close.BackgroundTransparency = 1
close.Parent = canvas
listen(close.Activated, function()
	widget.Enabled = false
end)
local handle = Instance.new("TextButton")
handle.Name = "Drag"
handle.BackgroundTransparency = 1
handle.Text = ""
handle.Size = UDim2.new(1, 0, 0, 30)
handle.Position = UDim2.new(0, 0, 1, -30)
handle.Parent = panel
local line = Instance.new("Frame")
line.Name = "Grip"
line.BackgroundColor3 = Color3.new(1, 1, 1)
line.BorderSizePixel = 0
line.AnchorPoint = Vector2.new(0.5, 0.5)
line.Position = UDim2.fromScale(0.5, 0.5)
line.Size = UDim2.fromOffset(106, 5)
Instance.new("UICorner", line).CornerRadius = UDim.new(1, 0)
line.Parent = handle
local inputService = game:GetService("UserInputService")
local drag
local function move(x, y)
	local bounds = widget.AbsoluteSize - panel.AbsoluteSize
	panel.Position = UDim2.fromOffset(math.clamp(x, 0, math.max(bounds.X, 0)), math.clamp(y, 0, math.max(bounds.Y, 0)))
end
local function clampPosition()
	local pos = panel.AbsolutePosition - widget.AbsolutePosition
	move(pos.X, pos.Y)
end
listen(widget:GetPropertyChangedSignal("AbsoluteSize"), clampPosition)
listen(handle.InputBegan, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		drag = { key = input, origin = input.Position, pos = panel.AbsolutePosition - widget.AbsolutePosition }
	end
end)
listen(inputService.InputChanged, function(input)
	if drag and (input == drag.key or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local delta = input.Position - drag.origin
		move(drag.pos.X + delta.X, drag.pos.Y + delta.Y)
	end
end)
listen(inputService.InputEnded, function(input)
	if drag and (input == drag.key or input.UserInputType == Enum.UserInputType.MouseButton1) then
		drag = nil
	end
end)
task.defer(clampPosition)
session.move = move
local fill = Instance.new("Frame")
fill.Name = "Position"
fill.BackgroundColor3 = color("5EE9C5")
fill.BorderSizePixel = 0
fill.Size = UDim2.fromScale(0, 1)
Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 7)
fill.Parent = ui.Rail
local target, selectedClip, run
local useAnim, useVfx = true, true
local function message(text, err)
	ui.Status.Text = text
	ui.Status.TextColor3 = color(err and "FFAD84" or "C0CDDB")
end
local function refresh()
	ui.Target.Text = target and target.Name or "No target"
	ui.State.Text = not run and "READY" or run.paused and "PAUSE" or run.demo and "DEMO" or "LOOP"
	ui.Start.Text = not run and "Start" or run.paused and "Resume" or "Pause"
	for item, on in { [ui.Anim] = useAnim, [ui.Vfx] = useVfx } do
		item.Text = (item == ui.Anim and "Animation" or "VFX") .. (on and "" or "  · off")
		item.BackgroundColor3 = color(on and "14443F" or "303B4B")
		item.TextColor3 = color(on and "63F4CF" or "AEBACA")
	end
end

local function isClip(obj)
	return obj and (obj:IsA("AnimationClip") or obj:IsA("Animation"))
end
-- Match the exact rig path in each optional Moon project.
-- Identical names in different folders refer to separate objects.
local http = game:GetService("HttpService")
local storage = game:GetService("ServerStorage")
local replicated = game:GetService("ReplicatedStorage")
local function moonOwns(file, obj)
	if not file or not file:IsA("StringValue") then
		return false
	end
	local ok, data = pcall(http.JSONDecode, http, file.Value)
	if not ok or type(data) ~= "table" or type(data.Items) ~= "table" then
		return false
	end
	for _, item in data.Items do
		local path = type(item) == "table" and item.Path
		local names = type(path) == "table" and path.InstanceNames
		if type(names) == "table" and names[2] == "Workspace" then
			local node = obj
			for i = #names, 2, -1 do
				if not node or names[i] ~= node.Name then
					node = nil
					break
				end
				node = node.Parent
			end
			if node == game then
				return true
			end
		end
	end
	return false
end
local function scenesFor(obj)
	local found = {}
	if not obj or not obj:IsDescendantOf(workspace) then
		return found
	end
	local library = replicated:FindFirstChild("MoonClips")
	local files = storage:FindFirstChild("MoonAnimator2Saves")
	local fx = storage:FindFirstChild("SwissVFX")
	local sheets = fx and fx:FindFirstChild(obj.Name)
	if sheets and sheets:GetAttribute("Target") ~= obj:GetFullName() then
		sheets = nil
	end
	if library then
		for _, clip in library:GetChildren() do
			if isClip(clip) then
				local source = clip:GetAttribute("MoonSource")
				local name = type(source) == "string" and source:match("^ServerStorage%.MoonAnimator2Saves%.(.+)$")
				local file = files and files:FindFirstChild(name or clip.Name)
				if moonOwns(file, obj) or (not file and sheets and sheets:FindFirstChild(clip.Name)) then
					table.insert(found, clip)
				end
			end
		end
	end
	-- Native clips under a rig do not require Moon Animator.
	if obj:IsA("Model") or obj:IsA("BasePart") then
		for _, clip in obj:GetDescendants() do
			if isClip(clip) and not clip:GetAttribute("_SwissLoopPreview") then
				table.insert(found, clip)
			end
		end
	end
	table.sort(found, function(a, b)
		local ai = a.Name:lower():sub(-4) == "idle"
		local bi = b.Name:lower():sub(-4) == "idle"
		if ai ~= bi then
			return ai
		end
		return a.Name:lower() < b.Name:lower()
	end)
	return found
end
session.scenesFor = scenesFor

local choices = {}
local menu = Instance.new("ScrollingFrame")
menu.Name = "SceneList"
menu.Active = true
menu.Visible = false
menu.BorderSizePixel = 0
menu.BackgroundColor3 = color("10141B")
menu.ScrollBarImageColor3 = color("63F4CF")
menu.ScrollBarThickness = 5
menu.ScrollingDirection = Enum.ScrollingDirection.Y
menu.Position = UDim2.new(16 / 340, 0, 0, 229)
menu.ZIndex = 10
menu.Parent = canvas
ui.SceneList = menu
local function sceneLabel()
	ui.ClipLabel.Text = "SCENES  ·  " .. #choices
	local label = if selectedClip
		then selectedClip.Name
		elseif not target then "Select a target first"
		elseif #choices == 0 then "No scenes found"
		else "Choose scene"
	ui.Scenes.Text = label .. (if menu.Visible then "   ▴" elseif #choices > 0 then "   ▾" else "")
	ui.Scenes.TextColor3 = color(#choices > 0 and "63F4CF" or "AEBACA")
end
local function closeMenu()
	menu.Visible = false
	sceneLabel()
end
local function refreshScenes()
	choices = scenesFor(target)
	closeMenu()
end

local function isEffect(obj)
	return obj:IsA("ParticleEmitter") or obj:IsA("Beam") or obj:IsA("Trail") or obj:IsA("Light")
end
local function under(obj, root)
	return obj == root or obj:IsDescendantOf(root)
end
local function number(box, default, lo, hi)
	local raw = box.Text:gsub("%s", ""):gsub(",", ".")
	if raw == "" then
		return default
	end
	local v = tonumber(raw)
	if v and v >= lo and v <= hi then
		return v
	end
	error(string.format("%s must be between %g and %g.", box == ui.Seconds and "Duration" or "Speed", lo, hi), 0)
end
local function attribute(obj, key, default, limit)
	local val = obj:GetAttribute(key)
	return if typeof(val) == "number" and val == val then math.clamp(val, 0, limit) else default
end
local function destroyFx(s)
	for _, entry in s.fx do
		if entry.conn then
			entry.conn:Disconnect()
		end
		if entry.copy then
			entry.copy:Destroy()
		end
	end
	table.clear(s.fx)
end
local function stop()
	closeMenu()
	local s = run
	run = nil
	if s then
		if s.designer then
			s.designer.clear()
		end
		destroyFx(s)
		if s.track then
			s.track:Stop(0)
			pcall(function()
				s.animator:StepAnimations(0)
			end)
			s.track:Destroy()
		end
		local motors = false
		for joint, pose in s.pose do
			if joint.Parent then
				joint.Transform = pose
				motors = motors or joint:IsA("Motor6D")
			end
		end
		-- Studio does not step physics after the last transform in Edit mode.
		if motors and s.animator and s.animator.Parent then
			pcall(function()
				s.animator:StepAnimations(0)
			end)
		end
		for _, temp in s.owned do
			temp:Destroy()
		end
	end
	fill.Size = UDim2.fromScale(0, 1)
	ui.Time.Text = "0.00 s"
	refresh()
	message(target and "Choose a scene or load a clip." or "Select a target in Explorer and click Select.")
end
local function pin(obj)
	if not obj or obj == workspace or not obj:IsDescendantOf(workspace) or isClip(obj) then
		message("Select a target in Workspace.", true)
		return
	end
	if obj:GetAttribute("_SwissLoopPreview") then
		message("Select the original effect.", true)
		return
	end
	if obj:IsA("Bone") then
		obj = obj:FindFirstAncestorOfClass("Model") or obj
	end
	stop()
	target = obj
	selectedClip = nil
	refreshScenes()
	ui.Asset.Text = ""
	ui.Asset.PlaceholderText = "Asset ID or Auto"
	refresh()
	message("Choose a scene or load a clip.")
end
local function chooseClip(obj)
	if not isClip(obj) then
		message("Select an Animation, KeyframeSequence or CurveAnimation in Explorer.", true)
		return
	end
	stop()
	ui.Asset.Text = ""
	selectedClip = obj
	ui.Asset.PlaceholderText = obj.Name
	closeMenu()
	message("Clip loaded. Click Start to preview.")
end
local function own(s, class)
	local obj = Instance.new(class)
	obj.Archivable = false
	table.insert(s.owned, obj)
	return obj
end
local function demoClip(head)
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = "SwissLoop_Demo"
	local path = {}
	local part = head
	while part and part:IsA("Bone") do
		table.insert(path, 1, part.Name)
		part = part.Parent
	end
	if part then
		table.insert(path, 1, part.Name)
	end
	for i, yaw in { 0, 0.32, 0, -0.32, 0 } do
		local frame = Instance.new("Keyframe")
		frame.Time = (i - 1) * 0.5
		frame.Parent = sequence
		local parent = frame
		for _, name in path do
			local pose = Instance.new("Pose")
			pose.Name = name
			pose.Parent = parent
			parent = pose
		end
		parent.CFrame = CFrame.Angles(0, yaw, 0)
		parent.EasingStyle = Enum.PoseEasingStyle.Cubic
		parent.EasingDirection = Enum.PoseEasingDirection.InOut
	end
	return sequence
end

local function prepareTrack(s, head)
	local clip = selectedClip
	local id = ui.Asset.Text:gsub("%s", "")
	if s.demo then
		if not head then
			return
		end
		clip = demoClip(head)
		table.insert(s.owned, clip)
		id = ""
	elseif id ~= "" then
		local digits = id:match("^rbxassetid://(%d+)$") or id:match("^(%d+)$")
		if not digits then
			error("Enter a valid animation ID.", 0)
		end
		id = "rbxassetid://" .. digits
	elseif not clip then
		clip = target:FindFirstChildWhichIsA("AnimationClip", true) or target:FindFirstChildWhichIsA("Animation", true)
	end
	if id == "" and not clip then
		return
	end
	local rig = target
	while rig and rig ~= workspace do
		s.animator = rig:FindFirstChildWhichIsA("Animator", true)
		if s.animator then
			break
		end
		rig = rig:FindFirstAncestorOfClass("Model")
	end
	if not s.animator then
		error("The model needs an Animator.", 0)
	end
	if #s.animator:GetPlayingAnimationTracks() > 0 then
		error("Stop the other animation first.", 0)
	end
	if id == "" then
		id = if clip:IsA("Animation") then clip.AnimationId else provider:RegisterAnimationClip(clip)
	end
	local anim = own(s, "Animation")
	anim.AnimationId = id
	for _, joint in rig:GetDescendants() do
		if joint:IsA("Bone") or joint:IsA("Motor6D") then
			s.pose[joint] = joint.Transform
		end
	end
	s.track = s.animator:LoadAnimation(anim)
	s.track.Looped = true
	s.track:Play(0, 1, 0)
	s.waiting = 0
end

local function demoEmitter(s, head)
	local base = head or (target:IsA("BasePart") and target) or target:FindFirstChildWhichIsA("BasePart", true)
	if not base then
		return
	end
	local at = own(s, "Attachment")
	at.Name = "SwissLoop_Demo"
	at.Position = Vector3.new(0, head and 0.5 or base.Size.Y / 2, 0)
	at.Parent = base
	local p = own(s, "ParticleEmitter")
	p.Name = "SwissLoop_Sparks"
	p.Enabled = false
	p.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	p.Color = ColorSequence.new(color("86FFF2"), color("9A86FF"))
	p.LightEmission = 0.85
	p.Lifetime = NumberRange.new(0.45, 0.95)
	p.Speed = NumberRange.new(2, 5)
	p.SpreadAngle = Vector2.new(145, 145)
	p.Size = NumberSequence.new(0.45, 0)
	p:SetAttribute("EmitCount", 24)
	p.Parent = at
	s.demoFx = p
end
local function addEffect(s, src)
	if s.fx[src] or src:GetAttribute("_SwissLoopPreview") then
		return
	end
	if src.Enabled then
		-- Already playing in edit mode. Never mute or double the original.
		s.enabled = true
		return
	end
	local copy
	if src == s.demoFx then
		copy = src
	else
		copy = src:Clone()
		if not copy then
			return
		end
		copy:ClearAllChildren()
		copy.Name = "SwissLoop_" .. src.Name
		copy.Archivable = false
		copy:SetAttribute("_SwissLoopPreview", true)
		copy.Parent = src.Parent
	end
	local entry = { copy = copy, particle = copy:IsA("ParticleEmitter"), trail = copy:IsA("Trail") }
	s.fx[src] = entry
	if src ~= copy then
		entry.conn = src.Changed:Connect(function(key)
			if
				key ~= "Enabled"
				and key ~= "Parent"
				and key ~= "Archivable"
				and key ~= "Name"
				and key ~= "TimeScale"
			then
				pcall(function()
					copy[key] = src[key]
				end)
			end
		end)
	end
end
local function beginCycle(s)
	s.cycles += 1
	s.enabled = false
	s.designer = if useVfx and not s.demo then sharedEditor.SwissVFX else nil
	local extra = s.designer and s.designer.count(target, selectedClip) or 0
	if useVfx then
		if s.demo then
			if s.demoFx then
				addEffect(s, s.demoFx)
			end
		else
			if isEffect(target) then
				addEffect(s, target)
			end
			for _, obj in target:GetDescendants() do
				if isEffect(obj) then
					addEffect(s, obj)
				end
			end
		end
	end
	for src, e in s.fx do
		e.fired = false
		e.delay = attribute(src, "EmitDelay", 0, 3600)
		e.duration = attribute(src, "EmitDuration", e.particle and 0 or s.period, 3600)
		e.count = attribute(src, "EmitCount", e.duration > 0 and 0 or 12, 5000)
		if e.particle and src ~= e.copy then
			e.baseScale = src.TimeScale
		end
		e.copy.Enabled = false
		if e.particle or e.trail then
			e.copy:Clear()
		end
	end
	if not s.track and not next(s.fx) and extra == 0 then
		error(
			s.enabled and "Effects active. Disable Enabled before looping." or "No clip or effects found. Try Demo.",
			0
		)
	end
	local label = if s.demo then "Demo" elseif s.track then "Animation" else "VFX"
	local count = extra
	for _ in s.fx do
		count += 1
	end
	if count > 0 then
		label ..= string.format("  ·  %d %s", count, count == 1 and "effect" or "effects")
	end
	if not s.track and useAnim and not s.demo then
		label ..= "  ·  no clip"
	end
	if s.enabled then
		label ..= "  ·  live effects skipped"
	end
	message(label)
end
local function draw(s)
	if s.track then
		s.track.TimePosition = s.t % s.track.Length
		s.animator:StepAnimations(0)
	end
	if s.designer and s.designer == sharedEditor.SwissVFX then
		s.designer.draw(s, target, selectedClip)
	end
	for src, e in s.fx do
		local p = e.copy
		if not p.Parent or not under(src, target) or src.Parent ~= p.Parent or (src ~= p and src.Enabled) then
			if e.conn then
				e.conn:Disconnect()
			end
			p:Destroy()
			s.fx[src] = nil
			continue
		end
		local elapsed = s.t - e.delay
		local active = elapsed >= 0 and elapsed < e.duration
		if e.particle then
			p.TimeScale = if s.paused then 0 else math.clamp(s.speed * (e.baseScale or 1), 0, 1)
			if elapsed >= 0 and not e.fired then
				e.fired = true
				if e.count >= 1 then
					p:Emit(math.floor(e.count))
				end
			end
		end
		p.Enabled = active and not (s.paused and (e.particle or e.trail))
	end
	local mark = math.floor(s.t * 30)
	if mark ~= s.lastMark or s.lastRound ~= s.cycles then
		ui.Time.Text = string.format("%.2f / %.2f s     ·     Loop %d", s.t, s.period, s.cycles)
		s.lastMark = mark
		s.lastRound = s.cycles
	end
	fill.Size = UDim2.fromScale(s.t / s.period, 1)
end
local function tickLoop(dt)
	local s = run
	if not s then
		return
	end
	if not RunService:IsEdit() or not target:IsDescendantOf(workspace) then
		stop()
		return
	end
	if
		s.track
		and not (session.swiss and session.swiss.busy)
		and sharedEditor.MoonGlobal
		and sharedEditor.MoonGlobal.ready
		and sharedEditor.MoonGlobal.Windows.MoonAnimator.g_e.LayerSystem.CurrentFile
	then
		stop()
		message("Moon Animator controls this pose.")
		return
	end
	if s.waiting then
		s.waiting += dt
		if s.track.Length <= 0 then
			if s.waiting > 6 then
				error("Clip unavailable. Check ID and permissions.", 0)
			end
			return
		end
		s.waiting = nil
		s.period = s.override or s.track.Length
	end
	if s.cycles == 0 then
		beginCycle(s)
	elseif s.paused then
		return
	else
		s.t += dt * s.speed
		if s.t >= s.period then
			s.t %= s.period
			beginCycle(s)
		end
	end
	draw(s)
end
local function safe(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		stop()
		message(tostring(err), true)
	end
	return ok
end
local function play(demo)
	stop()
	if
		useAnim
		and sharedEditor.MoonGlobal
		and sharedEditor.MoonGlobal.ready
		and sharedEditor.MoonGlobal.Windows.MoonAnimator.g_e.LayerSystem.CurrentFile
	then
		error("Close the Moon Animator timeline first.", 0)
	end
	if not target or not target:IsDescendantOf(workspace) then
		error("Select a target in Workspace first.", 0)
	end
	if not useAnim and not useVfx then
		error("Enable Animation or VFX.", 0)
	end
	local s = { demo = demo, owned = {}, pose = {}, fx = {}, cycles = 0, t = 0, paused = false }
	run = s
	s.override = number(ui.Seconds, nil, 0.05, 600)
	s.period = s.override or 2
	s.speed = number(ui.Speed, 1, 0.05, 4)
	local head = target:FindFirstChild("Head", true)
	if head and not head:IsA("Bone") then
		head = nil
	end
	if useAnim then
		prepareTrack(s, head)
	end
	if useVfx and demo then
		demoEmitter(s, head)
	end
	message("Loading preview…")
	refresh()
	tickLoop(0)
end
local function pause()
	if not run then
		return
	end
	run.paused = not run.paused
	if run.cycles > 0 then
		draw(run)
	end
	refresh()
end
local function toggle(kind)
	if kind == "Anim" then
		useAnim = not useAnim
	else
		useVfx = not useVfx
	end
	if run and (useAnim or useVfx) then
		safe(play, run.demo)
	else
		stop()
	end
end

-- Change scenes without starting a stopped preview.
local function selectScene(clip)
	closeMenu()
	if not table.find(scenesFor(target), clip) then
		refreshScenes()
		message("This scene no longer belongs to the target.", true)
		return false
	end
	local resume = run and not run.paused and not run.demo
	chooseClip(clip)
	useAnim = true
	refresh()
	if resume then
		return safe(play, false)
	end
	return true
end
local function openMenu()
	refreshScenes()
	if #choices == 0 then
		message(target and "No scene. Enter an ID or load a clip." or "Select a target first.")
		return
	end
	menu:ClearAllChildren()
	local height = math.min(#choices, 5) * 34
	menu.Size = UDim2.new(308 / 340, 0, 0, height)
	menu.CanvasSize = UDim2.fromOffset(0, #choices * 34)
	local index = table.find(choices, selectedClip) or 1
	for i, clip in choices do
		local item = ui.Clip:Clone()
		item.Name = clip.Name
		item.ZIndex = 11
		item.Size = UDim2.new(1, -10, 0, 32)
		item.Position = UDim2.fromOffset(2, (i - 1) * 34 + 1)
		item.Text = (clip == selectedClip and "✓  " or "") .. clip.Name
		item.TextColor3 = color(clip == selectedClip and "63F4CF" or "EDF4FA")
		item.BackgroundColor3 = color(clip == selectedClip and "14443F" or "252D38")
		item.Parent = menu
		item.Activated:Connect(function()
			selectScene(clip)
		end)
	end
	menu.Visible = true
	menu.CanvasPosition = Vector2.new(0, math.max(0, index * 34 - height))
	canvas.CanvasPosition = Vector2.new(
		0,
		math.clamp(canvas.CanvasPosition.Y, math.max(0, math.min(191, 229 + height - canvas.AbsoluteSize.Y)), 191)
	)
	sceneLabel()
end
session.openScenes = openMenu
session.selectScene = selectScene
listen(ui.Scenes.Activated, function()
	if menu.Visible then
		closeMenu()
	else
		openMenu()
	end
end)
listen(inputService.InputBegan, function(input)
	if not menu.Visible then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
		closeMenu()
	elseif
		input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	then
		local function hit(gui)
			local d = Vector2.new(input.Position.X, input.Position.Y) - gui.AbsolutePosition
			return d.X >= 0 and d.Y >= 0 and d.X <= gui.AbsoluteSize.X and d.Y <= gui.AbsoluteSize.Y
		end
		if not hit(menu) and not hit(ui.Scenes) then
			closeMenu()
		end
	end
end)
-- Refresh when the clip library changes.
local queued = false
local function changed(clip)
	if queued or not isClip(clip) then
		return
	end
	queued = true
	task.defer(function()
		queued = false
		if session.closed then
			return
		end
		if selectedClip and not selectedClip.Parent then
			stop()
			selectedClip = nil
			ui.Asset.PlaceholderText = "Asset ID or Auto"
		end
		if menu.Visible then
			openMenu()
		else
			refreshScenes()
		end
	end)
end
listen(replicated.DescendantAdded, changed)
listen(replicated.DescendantRemoving, changed)

local function pinSelection(obj)
	if obj and obj:IsDescendantOf(workspace) and (obj:IsA("BasePart") or obj:IsA("Bone")) then
		local parent = obj:FindFirstAncestorOfClass("Model")
		while parent do
			if #scenesFor(parent) > 0 then
				obj = parent
				break
			end
			parent = parent:FindFirstAncestorOfClass("Model")
		end
	end
	pin(obj)
end
session.pinSelection = pinSelection
listen(ui.Pin.Activated, function()
	pinSelection(Selection:Get()[1])
end)
listen(ui.Clip.Activated, function()
	chooseClip(Selection:Get()[1])
end)
listen(ui.Start.Activated, function()
	if run then
		safe(pause)
	else
		safe(play, false)
	end
end)
listen(ui.Stop.Activated, stop)
listen(ui.Demo.Activated, function()
	safe(play, true)
end)
listen(ui.Anim.Activated, function()
	toggle("Anim")
end)
listen(ui.Vfx.Activated, function()
	toggle("Vfx")
end)
listen(ui.Asset:GetPropertyChangedSignal("Text"), function()
	if ui.Asset.Text == "" and selectedClip then
		return
	end
	selectedClip = nil
	closeMenu()
	ui.Asset.PlaceholderText = "Asset ID or Auto"
	if run then
		stop()
	end
end)
for _, box in { ui.Seconds, ui.Speed } do
	listen(box.FocusLost, function()
		if run then
			safe(function()
				run.speed = number(ui.Speed, 1, 0.05, 4)
				run.override = number(ui.Seconds, nil, 0.05, 600)
				run.period = run.override or (run.track and run.track.Length > 0 and run.track.Length or 2)
			end)
		end
	end)
end
listen(widget:GetPropertyChangedSignal("Enabled"), function()
	button:SetActive(widget.Enabled)
	if not widget.Enabled then
		stop()
	end
end)
listen(RunService.Heartbeat, function(dt)
	if run then
		safe(tickLoop, dt)
	end
end)
local function dispose()
	if session.closed then
		return
	end
	session.closed = true
	for _, conn in connections do
		conn:Disconnect()
	end
	stop()
	widget:Destroy()
	if sharedEditor.SwissLoop == session then
		sharedEditor.SwissLoop = nil
	end
end
session.dispose = dispose
session.stop = stop
session.play = function(demo)
	return safe(play, demo)
end
session.pause = pause
session.pin = pin
session.clip = chooseClip
session.toggle = toggle
session.current = function()
	return run
end
session.seek = function(seconds)
	if not run or run.waiting then
		return false
	end
	run.paused = true
	run.t = math.clamp(seconds, 0, run.period - 0.00001)
	run.seeking = true
	for _, entry in run.fx do
		if entry.particle or entry.trail then
			entry.copy:Clear()
		end
		entry.fired = run.t > entry.delay + 0.04
	end
	draw(run)
	run.seeking = false
	refresh()
	return true
end
session.settings = function()
	return {
		target = target,
		clip = selectedClip,
		animation = useAnim,
		vfx = useVfx,
		seconds = ui.Seconds.Text,
		speed = ui.Speed.Text,
		asset = ui.Asset.Text,
	}
end
session.configure = function(options)
	if options.animation ~= nil then
		useAnim = options.animation
	end
	if options.vfx ~= nil then
		useVfx = options.vfx
	end
	if options.speed then
		ui.Speed.Text = tostring(options.speed)
	end
	if options.seconds then
		ui.Seconds.Text = options.seconds == 0 and "" or tostring(options.seconds)
	end
	if options.asset ~= nil then
		selectedClip = nil
		ui.Asset.PlaceholderText = "Asset ID or Auto"
		ui.Asset.Text = options.asset
		closeMenu()
	end
	refresh()
end
session.preview = function(model, clip)
	useAnim = true
	widget.Enabled = true
	pin(model)
	chooseClip(clip)
	return safe(play, false)
end
sharedEditor.SwissLoop = session
local initial = Selection:Get()[1]
if initial and initial:IsDescendantOf(workspace) then
	pinSelection(initial)
else
	stop()
end

-- Swiss Loop | Automation
do
	-- selene: allow(global_usage)
	local bridge = _G
	local host = assert(bridge.SwissLoop, "Swiss Loop is unavailable")
	local api = { version = 1 }
	local function finite(x)
		return type(x) == "number" and x == x and math.abs(x) < math.huge
	end
	local function valid(cf)
		for _, x in { cf:GetComponents() } do
			if not finite(x) then
				return false
			end
		end
		local x, y, z = cf.XVector, cf.YVector, cf.ZVector
		return math.abs(x.Magnitude - 1) < 0.001
			and math.abs(y.Magnitude - 1) < 0.001
			and math.abs(z.Magnitude - 1) < 0.001
			and math.abs(x:Dot(y)) < 0.001
			and (x:Cross(y) - z).Magnitude < 0.001
	end
	local function delta(a, b)
		local ax, rad = a:ToObjectSpace(b):ToAxisAngle()
		return b.Position - a.Position, ax * math.deg(rad)
	end
	local function scan(rig)
		assert(rig and rig:IsDescendantOf(workspace), "Select a rig in Workspace")
		local byName, ordered = {}, {}
		for _, b in rig:GetDescendants() do
			local motor = b:IsA("Motor6D")
			if not (motor or b:IsA("Bone")) then
				continue
			end
			if motor then
				assert(
					b.Part0 and b.Part1 and b.Part0:IsDescendantOf(rig) and b.Part1:IsDescendantOf(rig),
					"Disconnected motor " .. b.Name
				)
			end
			local key = motor and b.Part1.Name or b.Name
			assert(not byName[key], "Ambiguous joint " .. key)
			assert(
				valid(b.Transform) and valid(motor and b.C0 or b.CFrame) and (not motor or valid(b.C1)),
				"Invalid base " .. key
			)
			byName[key] = b
			table.insert(ordered, key)
		end
		table.sort(ordered)
		assert(#ordered > 0, "No Bones or Motor6D joints")
		return byName, ordered
	end
	local function decode(seq)
		assert(seq and seq:IsA("KeyframeSequence"), "Select a KeyframeSequence")
		local frames = seq:GetKeyframes()
		table.sort(frames, function(a, b)
			return a.Time < b.Time
		end)
		local tracks, prev = {}, -1
		for _, f in frames do
			assert(finite(f.Time) and f.Time >= 0 and f.Time > prev, "Duplicate or invalid time")
			prev = f.Time
			for _, p in f:GetDescendants() do
				if not p:IsA("Pose") or p.Weight == 0 then
					continue
				end
				local name = p.Name
				local list = tracks[name] or {}
				assert(
					valid(p.CFrame) and finite(p.Weight) and p.Weight > 0 and p.Weight <= 1,
					"Transform " .. name .. " @ " .. f.Time
				)
				assert(not list[#list] or list[#list].t < f.Time, "Duplicate pose " .. name)
				table.insert(
					list,
					{ t = f.Time, cf = p.CFrame, ease = p.EasingStyle.Name, weight = p.Weight, parent = p.Parent.Name }
				)
				tracks[name] = list
			end
		end
		assert(prev > 0 and next(tracks), "Empty clip")
		return tracks, prev, #frames
	end
	local function analyse(rig, seq, opt)
		opt = opt or {}
		local bones, names = scan(rig)
		local tracks, length, frames = {}, 0, 0
		if seq then
			tracks, length, frames = decode(seq)
		end
		local report = {
			rig = rig.Name,
			clip = seq and seq.Name,
			joints = #names,
			frames = frames,
			keys = 0,
			length = length,
			moving = 0,
			tracks = 0,
			issues = {},
			parts = {},
			loop = seq and seq.Loop,
		}
		for key, list in tracks do
			local b = assert(bones[key], "Unknown joint " .. key)
			local parent = b:IsA("Motor6D") and b.Part0 or b.Parent
			for _, k in list do
				if parent:IsA("Bone") or b:IsA("Motor6D") then
					assert(k.parent == parent.Name, "Wrong hierarchy " .. key .. " under " .. k.parent)
				end
			end
		end
		for _, key in names do
			local b = bones[key]
			local list = tracks[key] or {}
			local part = {
				name = key,
				kind = b.ClassName,
				parent = (b:IsA("Motor6D") and b.Part0 or b.Parent).Name,
				keys = #list,
				active = false,
			}
			table.insert(report.parts, part)
			if #list == 0 then
				continue
			end
			report.tracks += 1
			report.keys += #list
			local function flag(kind, t, value)
				table.insert(report.issues, { joint = key, kind = kind, time = t, value = value })
			end
			local startV, startW, v, w
			for i, k in list do
				if i == 1 then
					continue
				end
				local a = list[i - 1]
				local dt = k.t - a.t
				local d, r = delta(a.cf, k.cf)
				if d.Magnitude > 0.0001 or r.Magnitude > 0.01 then
					part.active = true
				end
				local nv, nw = d / dt, r / dt
				if r.Magnitude > (opt.jump or 75) or nw.Magnitude > (opt.spin or 1350) then
					flag("Rotation °/s", k.t, nw.Magnitude)
				end
				if nv.Magnitude > (opt.speed or 90) then
					flag("Offset studs/s", k.t, nv.Magnitude)
				end
				if w and (nw - w).Magnitude > (opt.jerk or 1100) then
					flag("Angular jump °/s", a.t, (nw - w).Magnitude)
				end
				if v and (nv - v).Magnitude > (opt.linearJerk or 60) then
					flag("Linear jump studs/s", a.t, (nv - v).Magnitude)
				end
				startV, startW = startV or nv, startW or nw
				v, w = nv, nw
			end
			if part.active then
				report.moving += 1
			end
			if report.loop and #list > 1 then
				local a, z = list[1], list[#list]
				local d, r = delta(a.cf, z.cf)
				if d.Magnitude > 0.001 or r.Magnitude > 0.1 or math.abs(a.weight - z.weight) > 0.001 then
					flag("Loop mismatch", length, math.max(d.Magnitude, r.Magnitude))
				end
				if a.t > 0.0001 then
					startV, startW = Vector3.zero, Vector3.zero
				end
				if z.t < length - 0.0001 then
					v, w = Vector3.zero, Vector3.zero
				end
				if (w - startW).Magnitude > (opt.seam or 300) then
					flag("Loop °/s", length, (w - startW).Magnitude)
				end
				if (v - startV).Magnitude > (opt.seamSpeed or 10) then
					flag("Loop studs/s", length, (v - startV).Magnitude)
				end
			end
		end
		return report, bones, tracks
	end
	function api.inspect(rig, seq, opt)
		local report = analyse(rig, seq, opt)
		return report
	end
	function api.snapshot(rig)
		local values = {}
		for _, b in scan(rig) do
			values[b] = b.Transform
		end
		return function()
			for b, cf in values do
				if b.Parent then
					b.Transform = cf
				end
			end
		end
	end
	-- Reject weighted and curved poses before linear import.
	local function linear(tracks)
		for key, list in tracks do
			for _, k in list do
				assert(k.ease == "Linear" and k.weight == 1, "Bake curves and weights first: " .. key)
			end
		end
	end
	function api.sampler(rig, seq)
		local report, bones, tracks = analyse(rig, seq)
		linear(tracks)
		local restore = api.snapshot(rig)
		local motors, initialFrames = {}, {}
		for _, joint in bones do
			if joint:IsA("Motor6D") then
				assert(not motors[joint.Part1], "Two motors for " .. joint.Part1.Name)
				motors[joint.Part1] = joint
				initialFrames[joint.Part1] = joint.Part1.CFrame
			end
		end
		local ordered, visited = {}, {}
		local function order(part)
			if not motors[part] or visited[part] == "done" then
				return
			end
			assert(not visited[part], "Motor cycle")
			visited[part] = "visiting"
			order(motors[part].Part0)
			table.insert(ordered, motors[part])
			visited[part] = "done"
		end
		for part in motors do
			order(part)
		end
		return function(t)
			assert(finite(t) and t >= 0 and t <= report.length + 0.0001, "Time outside clip")
			for name, list in tracks do
				local low, high = 1, #list
				while low < high do
					local mid = math.floor((low + high) / 2)
					if list[mid].t < t then
						low = mid + 1
					else
						high = mid
					end
				end
				local b = list[low]
				local a = list[low - 1]
				bones[name].Transform = if a then a.cf:Lerp(b.cf, math.clamp((t - a.t) / (b.t - a.t), 0, 1)) else b.cf
			end
			-- Step the pose manually in Edit mode.
			for _, m in ordered do
				m.Part1.CFrame = m.Part0.CFrame * m.C0 * m.Transform * m.C1:Inverse()
			end
		end,
			function()
				restore()
				for part, cf in initialFrames do
					if part.Parent then
						part.CFrame = cf
					end
				end
			end,
			report
	end
	local function fromPlan(plan)
		local tracks = {}
		local length = 0
		for key, keys in plan.tracks do
			local list = {}
			for _, k in keys do
				assert(#k == 7 and finite(k[1]) and k[1] >= 0 and k[1] % 1 == 0, "Expected frame, XYZ and XYZ angles")
				local cf = CFrame.new(k[2], k[3], k[4]) * CFrame.Angles(math.rad(k[5]), math.rad(k[6]), math.rad(k[7]))
				assert(valid(cf) and (#list == 0 or k[1] > list[#list].frame), "Invalid key " .. key)
				table.insert(list, { frame = k[1], cf = cf })
				length = math.max(length, k[1])
			end
			assert(#list > 0, "Empty track " .. key)
			tracks[key] = list
		end
		return tracks, length
	end
	function api.moon(rig, source, name, options)
		local opt = options or {}
		assert(game:GetService("RunService"):IsEdit() and not api.busy, "Requires idle Edit mode")
		assert(type(name) == "string" and name:match("^[%w_ %-]+$"), "Invalid project name")
		local moon = assert(
			bridge.MoonGlobal,
			"Create Moon requires Moon Animator. Use Load clip for a native Roblox animation."
		)
		local files = game.ServerStorage:FindFirstChild("MoonAnimator2Saves")
		local library = game.ReplicatedStorage:FindFirstChild("MoonClips")
		assert(files and library, "MoonAnimator2Saves and MoonClips are missing")
		local imported = typeof(source) == "Instance"
		local reuse = imported and library:FindFirstChild(name) == source
		assert(not files:FindFirstChild(name) and (reuse or not library:FindFirstChild(name)), "Name already taken")
		local window = moon.Windows.MoonAnimator
		local timeline = window.g_e.LayerSystem
		assert(
			moon.ready
				and not window.Visible
				and not timeline.CurrentFile
				and timeline.LayerHandler.LayerContainer.size == 0,
			"A Moon project is open"
		)
		local active = host.settings().target
		assert(
			not host.current()
				or not active
				or (active ~= rig and not active:IsDescendantOf(rig) and not rig:IsDescendantOf(active)),
			"Active rig protected"
		)
		local fps = opt.fps or 30
		assert(finite(fps) and fps % 1 == 0 and fps >= 1 and fps <= 120, "Invalid FPS")
		local tracks, last, looped, priority
		if imported then
			local report, _, decoded = analyse(rig, source)
			linear(decoded)
			tracks = decoded
			last = math.round(report.length * fps)
			looped, priority = source.Loop, source.Priority.Name
			for key, list in tracks do
				for _, k in list do
					k.frame = math.round(k.t * fps)
					assert(math.abs(k.frame - k.t * fps) < 0.001, "Time is off the frame grid: " .. key)
				end
			end
		else
			tracks, last = fromPlan(source)
			looped, priority = source.loop == true, source.priority or "Movement"
		end
		local joints = scan(rig)
		local expected = 0
		for key in tracks do
			assert(joints[key], "Missing joint: " .. key)
			expected += 1
		end
		assert(last > 0 and last <= 60000 and Enum.AnimationPriority[priority], "Invalid clip")
		local selection = game:GetService("Selection")
		local previous = selection:Get()
		local restore = api.snapshot(rig)
		local file = moon.Files.NewFile(name, "moon2")
		local output, saved
		api.busy = true
		local ok, result = pcall(function()
			assert(timeline:OpenFile(file), "Could not open Moon project")
			timeline:SetFPS(fps)
			timeline:SetTimelineLength(last)
			timeline.PlaybackHandler:SetLoop(looped)
			timeline.ExportPriority = priority
			window.compositeActions.AddItems({ ItemList = { rig }, PropList = { "Rig" }, MarkerTrack = false })
			local item = timeline.LayerHandler.ActiveItemObject
				or timeline.LayerHandler.LayerContainer.Objects[1].ItemObject
			local keyframe = require(moon.class.Keyframe)
			local count, total = 0, 0
			item.RigContainer:Iterate(function(track)
				local b = track.Target
				local motor = b:IsA("Motor6D")
				if not (motor or b:IsA("Bone")) then
					return
				end
				local keys = tracks[motor and b.Part1.Name or b.Name]
				if not keys then
					return
				end
				for _, k in keys do
					track:AddKeyframe(keyframe.Detableize({
						frm_pos = k.frame,
						TargetValues = if motor then track.defaultValue * k.cf:Inverse() else k.cf,
					}))
					total += 1
				end
				count += 1
			end, "KeyframeTrack")
			assert(count == expected, "Incomplete Moon tracks")
			timeline.PlaybackHandler:BufferKeyframeTracks()
			output = moon.ExportItemObject(item)
			local seq = assert(output:FindFirstChildWhichIsA("KeyframeSequence", true), "Empty export")
			local back, len = decode(seq)
			assert(seq.Loop == looped and math.abs(len - last / fps) < 0.001, "Duration or loop mismatch")
			for key, list in tracks do
				local index = 1
				for _, k in list do
					local actual = assert(back[key], "Missing track " .. key)
					while actual[index] and actual[index].t < k.frame / fps - 0.0001 do
						index += 1
					end
					local value = actual[index]
					assert(
						value and math.abs(value.t - k.frame / fps) < 0.0001,
						"Missing key " .. key .. " " .. k.frame
					)
					local d, r = delta(k.cf, value.cf)
					assert(d.Magnitude < 0.001 and r.Magnitude < 0.1, "Pose mismatch " .. key .. " " .. k.frame)
				end
			end
			timeline:SaveFile()
			saved = timeline.CurrentFile
			assert(moon.Files.OpenFile(saved).Items[1] and saved:FindFirstChild("1"), "Moon project save incomplete")
			if not opt.probe then
				assert(not files:FindFirstChild(name) and (reuse or not library:FindFirstChild(name)), "Target busy")
				saved.Parent = files
				if not reuse then
					seq.Name = name
					seq.Priority = Enum.AnimationPriority[priority]
					seq.Parent = library
				end
				local final = if reuse then source else seq
				final:SetAttribute("MoonSource", saved:GetFullName())
			end
			return {
				project = name,
				probe = opt.probe == true,
				keys = total,
				tracks = count,
				frames = last,
				fps = fps,
				verified = true,
			}
		end)
		local reset, reason = pcall(function()
			if timeline.CurrentFile == file or (saved and timeline.CurrentFile == saved) then
				timeline:Reset()
			end
		end)
		if output then
			output:Destroy()
		end
		api.busy = false
		if opt.probe or not ok then
			(saved or file):Destroy()
		end
		restore()
		selection:Set(previous)
		assert(reset, tostring(reason))
		assert(ok, tostring(result))
		return result
	end
	local controls = host.ui
	local scroll = controls.Demo.Parent
	scroll.CanvasSize = UDim2.fromOffset(0, 527)
	controls.Title.Text = "Swiss Loop"
	local function control(name, title, x, fn)
		if scroll:FindFirstChild(name) then
			scroll[name]:Destroy()
		end
		local btn = controls.Stop:Clone()
		btn.Name = name
		btn.Text = title
		btn.Position = UDim2.new(x / 340, 0, 0, 488)
		btn.Size = UDim2.new(150 / 340, 0, 0, 32)
		btn.Parent = scroll
		btn.Activated:Connect(function()
			local state = host.settings()
			local ok, feedback = pcall(fn, state.target, state.clip)
			controls.Status.Text = tostring(feedback)
			if not ok then
				warn(feedback)
			end
		end)
	end
	control("SwissCheck", "Check rig", 16, function(rig, seq)
		local r = api.inspect(rig, seq)
		for _, issue in r.issues do
			warn(issue.joint, issue.time, issue.kind, issue.value)
		end
		return string.format("%d joints · %d moving · %d notes", r.joints, r.moving, #r.issues)
	end)
	control("SwissMoon", "Create Moon", 174, function(rig, seq)
		assert(seq, "Select a clip")
		local r = api.moon(rig, seq, seq.Name)
		return r.project .. " · " .. r.keys .. " keys verified"
	end)
	host.swiss = api
end
