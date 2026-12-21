-- Minimal editor services for exercising both plugins without a Studio installation.
-- This stub does not simulate rendering, asset delivery, networking or animation playback.
local _G = {}
local edit = false
local function blank() return {} end
local function noop() end
local signal = {Connect = function() return {Disconnect=noop} end, Once=noop}
local task = {defer=noop, spawn=noop}
local Enum = setmetatable({}, {__index=function() return {} end})
local UDim = {new=blank}
local UDim2 = {new=blank,fromOffset=blank,fromScale=blank}
local Color3 = {new=blank,fromHex=blank,fromRGB=blank}
local Vector2 = {new=blank}
local Vector3 = {new=blank,one=1,zero=0,xAxis=1,yAxis=2,zAxis=3}
local ColorSequence = {new=blank}
local NumberSequence = {new=blank}
local NumberSequenceKeypoint = {new=blank}
local NumberRange = {new=function(a,b) return {Min=a,Max=b or a} end}
local methods = { SetActive=noop, GetPropertyChangedSignal=function() return signal end,
    IsEdit=function() return edit end, Get=blank, Set=noop, GetSetting=noop, SetWaypoint=noop }
local Instance = {}
function methods:IsA(c)
    return self.ClassName == c or (c=="BasePart" and self.ClassName=="Part")
        or (c=="AnimationClip" and (self.ClassName=="KeyframeSequence" or self.ClassName=="CurveAnimation"))
end
function methods:FindFirstChildWhichIsA(c, recursive)
    for _,v in (if recursive then self:GetDescendants() else self:GetChildren()) do
        if v:IsA(c) then return v end
    end
end
function methods:RegisterAnimationClip(clip)
    assert(clip:IsA("AnimationClip"))
    return "stub://" .. clip.Name
end
function methods:GetPlayingAnimationTracks() return {} end
function methods:LoadAnimation(animation)
    assert(animation.AnimationId~="")
    local track=Instance.new("AnimationTrack")
    track.asset=animation.AnimationId
    track.Length=2
    track.Play, track.Stop = noop, noop
    return track
end
methods.StepAnimations=noop
methods.GetKeyframes=function() return {{Time=0},{Time=2}} end
function methods:GetAttribute(k) return self.attrs[k] end
function methods:SetAttribute(k,v) self.attrs[k]=v end
function methods:GetFullName() return self.Parent and self.Parent:GetFullName() .. "." .. self.Name or self.Name end
function methods:IsDescendantOf(p) return self.Parent ~= nil and (self.Parent==p or self.Parent:IsDescendantOf(p)) end
function methods:GetChildren()
    local kids={}
    for _,v in self.kids do if v.Parent==self then table.insert(kids,v) end end
    return kids
end
function methods:GetDescendants()
    local all={}
    for _,kid in self:GetChildren() do
        table.insert(all,kid)
        for _,other in kid:GetDescendants() do table.insert(all,other) end
    end
    return all
end
function methods:FindFirstChild(name,recursive)
    for _,v in (if recursive then self:GetDescendants() else self:GetChildren()) do
        if v.Name==name then return v end
    end
end
function methods:Destroy() self.Parent=nil end
local events={}
for name in string.gmatch("Click Unloading Activated FocusLost InputBegan InputEnded InputChanged Heartbeat PreRender DescendantRemoving DescendantAdded Changed MouseButton1Down MouseButton1Click RenderStepped SelectionChanged AncestryChanged", "%w+") do events[name]=signal end
function Instance.new(c,p)
    local o=setmetatable({ClassName=c,Name=c,kids={},attrs={},TimeScale=1}, {
        __index=function(t,k)
            if k=="Parent" then return rawget(t,"owner") end
            return methods[k] or events[k] or t:FindFirstChild(k)
        end,
        __newindex=function(t,k,v)
            if k=="Parent" then
                rawset(t,"owner",v)
                if v then table.insert(v.kids,t) end
            else rawset(t,k,v) end
        end
    })
    o.Parent=p
    return o
end
function methods:Clone() return Instance.new(self.ClassName) end
function methods:CreateToolbar() return Instance.new("Toolbar") end
function methods:CreateButton() return Instance.new("ToolbarButton") end
local plugin=Instance.new("Plugin")
local services = {}
local game = {PlaceId=0}
function game:GetService(k)
    if not services[k] then services[k]=Instance.new(k) end
    return services[k]
end
local workspace=game:GetService("Workspace")
