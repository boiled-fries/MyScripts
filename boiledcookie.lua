--// Cookie Panel ANTI-LAG + BUY / SELL
--// Steal a Brainrot: 109983668079237
--// Client-side GUI; executor environment required for getgenv/gethui/getupvalues.

if getgenv().CookiePanelAntiLagCleanup then pcall(getgenv().CookiePanelAntiLagCleanup) end

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local currentMode, animationSuppressionEnabled = "OFF", false
local fovMode, selectedFOV = "FLEX", 70
local savedProperties, optimizationConnections, animationConnections, mainConnections = {}, {}, {}, {}
local oldQuality, oldGlobalShadows
local autoArmed, autoBuyActive, anchored, antiDieEnabled = false, false, false, false
local moneyAlertActive, moneyAlertThreshold, moneyWasBelow = false, nil, false
local seen, arrivedAt, firedAt, trackedUid = {}, {}, {}, nil
local running = true
local eventVisualsDisabled = false
local eventSavedProperties, eventConnections = {}, {}
local lockedBrainrots = {}
local antiSellEnabled = true
local dashboard={started=os.clock(),history={},cash="Unavailable",income="Unavailable"}
local function recordEvent(text)
    local log=dashboard.history
    if log[1] and log[1].text==text then return end
    table.insert(log,1,{text=text,time=os.date("%H:%M:%S")})
    if #log>20 then table.remove(log) end
end
recordEvent("Panel opened with Anti-Sell on")
local visibilityModeEnabled = false
local oldBrightness, oldFogStart, oldFogEnd, oldFogColor
local visibilityBrightness, visibilityRadius = 2, 180
local skyPresetIndex = 1
local skyPresets = {
    {name="Winter Blue",sky=Color3.fromRGB(125,190,255),air=Color3.fromRGB(170,215,255),density=.28,haze=1.2,glare=.12,decay=Color3.fromRGB(100,135,190),ambient=Color3.fromRGB(95,105,145),outdoor=Color3.fromRGB(125,145,185),exposure=.15},
    {name="Christmas Green",sky=Color3.fromRGB(95,190,145),air=Color3.fromRGB(155,225,185),density=.24,haze=1,glare=.18,decay=Color3.fromRGB(75,145,110),ambient=Color3.fromRGB(80,125,95),outdoor=Color3.fromRGB(120,175,135),exposure=.1},
    {name="Santa Red",sky=Color3.fromRGB(235,105,125),air=Color3.fromRGB(255,175,185),density=.3,haze=1.5,glare=.2,decay=Color3.fromRGB(155,65,75),ambient=Color3.fromRGB(135,65,75),outdoor=Color3.fromRGB(180,100,110),exposure=.05},
    {name="Aurora Purple",sky=Color3.fromRGB(175,125,255),air=Color3.fromRGB(205,175,255),density=.3,haze=1.4,glare=.3,decay=Color3.fromRGB(105,75,165),ambient=Color3.fromRGB(100,75,145),outdoor=Color3.fromRGB(145,115,190),exposure=.15},
    {name="Underwater",sky=Color3.fromRGB(15,95,130),air=Color3.fromRGB(45,170,195),density=.52,haze=4.5,glare=0,offset=.18,decay=Color3.fromRGB(10,65,105),ambient=Color3.fromRGB(15,75,100),outdoor=Color3.fromRGB(35,115,140),exposure=-.35},
    {name="Hellfire",sky=Color3.fromRGB(120,18,8),air=Color3.fromRGB(255,75,18),density=.46,haze=3.2,glare=.45,offset=.12,decay=Color3.fromRGB(95,12,5),ambient=Color3.fromRGB(95,22,10),outdoor=Color3.fromRGB(155,45,18),exposure=.25},
    {name="Original",sky=nil,air=nil,density=nil,haze=nil,glare=nil,decay=nil,ambient=nil,outdoor=nil,exposure=nil}
}
local originalSkyTint, originalAtmosphereColor, originalAtmosphereSettings, originalLightingColors, originalExposure
local refreshInventory
local mask, updateRadiusMask
local GUI_NAME = "CookiePanelAntiLag"
local isTargetGame = game.PlaceId == 109983668079237

local function disconnectAll(list)
    for _, c in ipairs(list) do pcall(function() c:Disconnect() end) end
    table.clear(list)
end
local function restoreEventVisuals()
    eventVisualsDisabled = false
    disconnectAll(eventConnections)
    for obj, props in pairs(eventSavedProperties) do
        if obj and obj.Parent then
            for prop, original in pairs(props) do
                pcall(function() obj[prop] = original end)
            end
        end
    end
    table.clear(eventSavedProperties)
end

local restoreRagdoll
local function cleanup()
    running = false
    if restoreRagdoll then restoreRagdoll() end
    restoreEventVisuals()
    anchored = false
    pcall(function() for _,part in ipairs(Player.Character:GetDescendants()) do if part:IsA("BasePart") then part.Anchored=false end end end)
    disconnectAll(optimizationConnections); disconnectAll(animationConnections); disconnectAll(mainConnections)
    animationSuppressionEnabled = false
    pcall(function() RunService:UnbindFromRenderStep("CookiePanelFOVLock") end)
    for object, props in pairs(savedProperties) do
        if object and object.Parent then
            for prop, value in pairs(props) do pcall(function() object[prop] = value end) end
        end
    end
    table.clear(savedProperties)
    if oldQuality then pcall(function() settings().Rendering.QualityLevel = oldQuality end) end
    if oldGlobalShadows ~= nil then pcall(function() Lighting.GlobalShadows = oldGlobalShadows end) end
    if oldBrightness ~= nil then pcall(function() Lighting.Brightness=oldBrightness end) end
    local sky=Lighting:FindFirstChildOfClass("Sky"); if sky and originalSkyTint then pcall(function() sky.SkyboxTint=originalSkyTint end) end
    local atmosphere=Lighting:FindFirstChildOfClass("Atmosphere"); if atmosphere then
        if originalAtmosphereColor then pcall(function() atmosphere.Color=originalAtmosphereColor end) end
        if originalAtmosphereSettings then for prop,value in pairs(originalAtmosphereSettings) do pcall(function() atmosphere[prop]=value end) end end
    end
    if originalLightingColors then for prop,value in pairs(originalLightingColors) do pcall(function() Lighting[prop]=value end) end end
    if originalExposure~=nil then pcall(function() Lighting.ExposureCompensation=originalExposure end) end
    if mask then pcall(function() mask:Destroy() end) end
    local old = PlayerGui:FindFirstChild(GUI_NAME); if old then old:Destroy() end
    local stats=PlayerGui:FindFirstChild("CookiePanelPerformance"); if stats then stats:Destroy() end
    local huiOk, hui = pcall(gethui)
    if huiOk and hui then local g = hui:FindFirstChild(GUI_NAME); if g then g:Destroy() end; local stats2=hui:FindFirstChild("CookiePanelPerformance"); if stats2 then stats2:Destroy() end end
end
getgenv().CookiePanelAntiLagCleanup = cleanup

local function saveAndSet(obj, prop, value)
    if not obj or not obj.Parent then return end
    savedProperties[obj] = savedProperties[obj] or {}
    if savedProperties[obj][prop] == nil then
        local ok, original = pcall(function() return obj[prop] end)
        if not ok then return end
        savedProperties[obj][prop] = original
    end
    pcall(function() obj[prop] = value end)
end
local function restoreProperties()
    for obj, props in pairs(savedProperties) do
        if obj and obj.Parent then for prop, value in pairs(props) do pcall(function() obj[prop] = value end) end end
    end
    table.clear(savedProperties); disconnectAll(optimizationConnections)
end
local function stopAnimator(animator)
    if animationSuppressionEnabled and animator:IsA("Animator") then
        pcall(function() for _, track in ipairs(animator:GetPlayingAnimationTracks()) do track:Stop(0) end end)
    end
end
local function connectAnimator(animator)
    if not animationSuppressionEnabled or not animator:IsA("Animator") then return end
    stopAnimator(animator)
    local ok, c = pcall(function()
        return animator.AnimationPlayed:Connect(function(track)
            if animationSuppressionEnabled then task.defer(function() pcall(function() track:Stop(0) end) end) end
        end)
    end)
    if ok and c then table.insert(animationConnections, c) end
end
local function enableAnimationSuppression()
    if animationSuppressionEnabled then return end
    animationSuppressionEnabled = true
    for _, obj in ipairs(Workspace:GetDescendants()) do if obj:IsA("Animator") then connectAnimator(obj) end end
    table.insert(animationConnections, Workspace.DescendantAdded:Connect(function(obj) if obj:IsA("Animator") then connectAnimator(obj) end end))
end
local function disableAnimationSuppression()
    animationSuppressionEnabled = false; disconnectAll(animationConnections)
end
local function optimizeObject(obj, mode)
    if not obj then return end
    local super = mode == "SUPER"
    if obj:IsA("BasePart") then saveAndSet(obj, "CastShadow", false); saveAndSet(obj, "Reflectance", 0); if super then saveAndSet(obj, "Material", Enum.Material.Plastic) end end
    if obj:IsA("Decal") or obj:IsA("Texture") then saveAndSet(obj, "Transparency", super and 1 or 0.5) end
    if obj:IsA("MeshPart") and super then saveAndSet(obj, "TextureID", "") end
    if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then saveAndSet(obj, "Enabled", false) end
    if obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then saveAndSet(obj, "Shadows", false); if super then saveAndSet(obj, "Enabled", false) end end
    if obj:IsA("PostEffect") then saveAndSet(obj, "Enabled", false) end
    if obj:IsA("Atmosphere") and super then saveAndSet(obj, "Density", 0); saveAndSet(obj, "Haze", 0); saveAndSet(obj, "Glare", 0) end
    if obj:IsA("Sky") and super then saveAndSet(obj, "StarCount", 0) end
    if super and obj:IsA("Shirt") then saveAndSet(obj, "ShirtTemplate", "") end
    if super and obj:IsA("Pants") then saveAndSet(obj, "PantsTemplate", "") end
    if super and obj:IsA("ShirtGraphic") then saveAndSet(obj, "Graphic", "") end
end
local function applyMode(mode)
    restoreProperties(); disableAnimationSuppression(); currentMode = mode
    if mode == "OFF" then
        if oldQuality then pcall(function() settings().Rendering.QualityLevel = oldQuality end) end
        if oldGlobalShadows ~= nil then pcall(function() Lighting.GlobalShadows = oldGlobalShadows end) end
    if visibilityModeEnabled then pcall(function() Lighting.Brightness=visibilityBrightness end) end
        return
    end
    pcall(function() if not oldQuality then oldQuality = settings().Rendering.QualityLevel end; settings().Rendering.QualityLevel = mode == "NORMAL" and Enum.QualityLevel.Level04 or Enum.QualityLevel.Level01 end)
    if oldGlobalShadows == nil then oldGlobalShadows = Lighting.GlobalShadows end
    saveAndSet(Lighting, "GlobalShadows", false)
    for _, obj in ipairs(Workspace:GetDescendants()) do optimizeObject(obj, mode) end
    for _, obj in ipairs(Lighting:GetDescendants()) do optimizeObject(obj, mode) end
    table.insert(optimizationConnections, Workspace.DescendantAdded:Connect(function(obj) if currentMode ~= "OFF" then optimizeObject(obj, currentMode) end end))
    table.insert(optimizationConnections, Lighting.DescendantAdded:Connect(function(obj) if currentMode ~= "OFF" then optimizeObject(obj, currentMode) end end))
    enableAnimationSuppression()
end
local function getCamera() return Workspace.CurrentCamera end
local function setFOV(value)
    selectedFOV = math.clamp(value, 1, 120)
    local camera = getCamera(); if camera then pcall(function() camera.FieldOfView = selectedFOV end) end
end
local function setFOVMode(mode)
    fovMode = mode; pcall(function() RunService:UnbindFromRenderStep("CookiePanelFOVLock") end)
    if mode == "LOCK" then RunService:BindToRenderStep("CookiePanelFOVLock", Enum.RenderPriority.Camera.Value + 1, function()
        local camera = getCamera(); if camera then pcall(function() camera.FieldOfView = selectedFOV end) end
    end) end
end
if getCamera() then selectedFOV = math.clamp(getCamera().FieldOfView, 1, 120) end

--// GUI HELPERS
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME; ScreenGui.ResetOnSpawn = false; ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; ScreenGui.DisplayOrder = 100
local Main = Instance.new("Frame")
Main.Name = "Main"; Main.ClipsDescendants = true; Main.Size = UDim2.fromOffset(470, 465); Main.Position = UDim2.new(0.5, -235, 0.5, -232); Main.BackgroundColor3 = Color3.fromRGB(15, 12, 25); Main.BorderSizePixel = 0; Main.Active = true; Main.Parent = ScreenGui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 16)
local mainGradient=Instance.new("UIGradient",Main)
mainGradient.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(24,18,39)),ColorSequenceKeypoint.new(.55,Color3.fromRGB(16,13,27)),ColorSequenceKeypoint.new(1,Color3.fromRGB(31,18,48))})
mainGradient.Rotation=35

local stroke = Instance.new("UIStroke", Main); stroke.Color = Color3.fromRGB(172, 112, 255); stroke.Thickness = 1.5; stroke.Transparency=.12
local TopBar = Instance.new("Frame", Main); TopBar.Size = UDim2.new(1,0,0,46); TopBar.BackgroundColor3 = Color3.fromRGB(35,17,60); TopBar.BorderSizePixel = 0
Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0,12)
local topGradient=Instance.new("UIGradient",TopBar); topGradient.Color=ColorSequence.new(Color3.fromRGB(65,34,96),Color3.fromRGB(35,22,58)); topGradient.Rotation=0

-- Cookie badge with chocolate chips. No external image dependency.
do
    local function disk(parent,x,y,d,color)
        local v=Instance.new("Frame",parent)
        v.Size=UDim2.fromOffset(d,d)
        v.Position=UDim2.fromOffset(x,y)
        v.BorderSizePixel=0
        v.BackgroundColor3=Color3.fromHex(color)
        Instance.new("UICorner",v).CornerRadius=UDim.new(1,0)
        return v
    end
    local badge=disk(TopBar,9,7,32,"A85E32")
    badge.ZIndex=3
    local dough=disk(badge,1,0,30,"FFCA79")
    for _,c in ipairs({{7,5,5},{18,4,4},{12,13,6},{22,14,4},{5,18,3},{16,22,4}}) do
        disk(dough,c[1],c[2],c[3],"683825")
    end
end
local Title = Instance.new("TextLabel", TopBar); Title.Size = UDim2.new(1,-139,1,0); Title.Position = UDim2.fromOffset(49,0); Title.BackgroundTransparency = 1; Title.Text = "Cookie Panel  |  ANTI-LAG"; Title.TextColor3 = Color3.fromRGB(225,195,255); Title.TextSize = 15; Title.Font = Enum.Font.GothamBlack; Title.TextStrokeTransparency=1; Title.TextXAlignment = Enum.TextXAlignment.Left
local Minimize = Instance.new("TextButton", TopBar); Minimize.Size = UDim2.fromOffset(34,29); Minimize.Position = UDim2.new(1,-42,0,8); Minimize.BackgroundColor3 = Color3.fromRGB(100,40,160); Minimize.Text = "—"; Minimize.TextColor3 = Color3.new(1,1,1); Minimize.TextSize = 19; Minimize.Font = Enum.Font.GothamBlack; Instance.new("UICorner",Minimize).CornerRadius=UDim.new(0,7)
local Tabs = Instance.new("Frame", Main); Tabs.Position=UDim2.fromOffset(10,54); Tabs.Size=UDim2.new(1,-20,0,35); Tabs.BackgroundTransparency=1
local tabLayout=Instance.new("UIListLayout",Tabs); tabLayout.FillDirection=Enum.FillDirection.Horizontal; tabLayout.Padding=UDim.new(0,3)
local function newTabButton(text)
    local b=Instance.new("TextButton",Tabs); b.Size=UDim2.new(1/7,-3,1,0); b.BackgroundColor3=Color3.fromRGB(112,66,166); b.Text=text; b.TextColor3=Color3.new(1,1,1); b.TextSize=10; b.Font=Enum.Font.GothamBlack; Instance.new("UICorner",b).CornerRadius=UDim.new(0,7); return b
end
local AntiTab=newTabButton("ANTI-LAG"); local BuyTab=newTabButton("BUY/SELL"); local MoneyTab=newTabButton("MONEY"); local TraitTab=newTabButton("TRAIT"); local CollectTab=newTabButton("COLLECT"); local ConfigTab=newTabButton("CONFIG")
local Pages=Instance.new("Frame",Main); Pages.Position=UDim2.fromOffset(12,98); Pages.Size=UDim2.new(1,-24,1,-110); Pages.BackgroundTransparency=1
local AntiPage=Instance.new("ScrollingFrame",Pages); AntiPage.Size=UDim2.fromScale(1,1); AntiPage.BackgroundTransparency=1; AntiPage.BorderSizePixel=0; AntiPage.ScrollBarThickness=4; AntiPage.AutomaticCanvasSize=Enum.AutomaticSize.Y; AntiPage.CanvasSize=UDim2.new()
local BuyPage=Instance.new("ScrollingFrame",Pages); BuyPage.Size=UDim2.fromScale(1,1); BuyPage.BackgroundTransparency=1; BuyPage.BorderSizePixel=0; BuyPage.ScrollBarThickness=4; BuyPage.AutomaticCanvasSize=Enum.AutomaticSize.Y; BuyPage.CanvasSize=UDim2.new(); BuyPage.Visible=false
local MoneyPage=Instance.new("Frame",Pages); MoneyPage.Size=UDim2.fromScale(1,1); MoneyPage.BackgroundTransparency=1; MoneyPage.Visible=false
local TraitPage=Instance.new("ScrollingFrame",Pages)
TraitPage.CanvasSize=UDim2.new()
TraitPage.AutomaticCanvasSize=Enum.AutomaticSize.Y
TraitPage.ScrollBarThickness=4
TraitPage.BorderSizePixel=0
 TraitPage.Size=UDim2.fromScale(1,1); TraitPage.BackgroundTransparency=1; TraitPage.Visible=false
local CollectPage=Instance.new("ScrollingFrame",Pages); CollectPage.Size=UDim2.fromScale(1,1); CollectPage.BackgroundTransparency=1; CollectPage.BorderSizePixel=0; CollectPage.ScrollBarThickness=4; CollectPage.AutomaticCanvasSize=Enum.AutomaticSize.Y; CollectPage.CanvasSize=UDim2.new(); CollectPage.Visible=false
local ConfigPage=Instance.new("ScrollingFrame",Pages); ConfigPage.Size=UDim2.fromScale(1,1); ConfigPage.BackgroundTransparency=1; ConfigPage.BorderSizePixel=0; ConfigPage.ScrollBarThickness=4; ConfigPage.AutomaticCanvasSize=Enum.AutomaticSize.Y; ConfigPage.CanvasSize=UDim2.new(); ConfigPage.Visible=false
local function vertical(parent, padding)
    local l=Instance.new("UIListLayout",parent); l.Padding=UDim.new(0,padding or 7); l.SortOrder=Enum.SortOrder.LayoutOrder
    local p=Instance.new("UIPadding",parent); p.PaddingBottom=UDim.new(0,5); p.PaddingRight=UDim.new(0,3); p.PaddingLeft=UDim.new(0,3); p.PaddingTop=UDim.new(0,3)
end
vertical(AntiPage,7)
local function label(parent,text,height)
    local x=Instance.new("TextLabel",parent); x.Size=UDim2.new(1,0,0,height or 23); x.BackgroundTransparency=1; x.Text=text; x.TextColor3=Color3.fromRGB(242,232,255); x.TextSize=14; x.Font=Enum.Font.GothamBlack; x.TextXAlignment=Enum.TextXAlignment.Left; return x
end
local function button(parent,text,color,height)
    local b=Instance.new("TextButton",parent); b.Size=UDim2.new(1,0,0,height or 37); b.BackgroundColor3=color; b.BorderSizePixel=0; b.Text=text; b.TextColor3=Color3.fromRGB(250,246,255); b.TextSize=13; b.Font=Enum.Font.GothamBlack; b.AutoButtonColor=false
    Instance.new("UICorner",b).CornerRadius=UDim.new(0,9)
    b.TextStrokeTransparency=.64
    b.TextTruncate=Enum.TextTruncate.AtEnd
    local edge=Instance.new("UIStroke",b); edge.Color=Color3.fromRGB(235,211,255); edge.Transparency=.18; edge.Thickness=1.35
    edge.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
    edge.Transparency=.7
    local grad=Instance.new("UIGradient",b)
    grad.Color=ColorSequence.new(Color3.new(1,1,1),Color3.fromRGB(220,221,242))
    grad.Rotation=90
    b.MouseEnter:Connect(function() TweenService:Create(edge,TweenInfo.new(.13),{Transparency=.18}):Play() end)
    b.MouseLeave:Connect(function() TweenService:Create(edge,TweenInfo.new(.13),{Transparency=.7}):Play() end)
    return b
end
local function input(parent,placeholder,default)
    local x=Instance.new("TextBox",parent); x.Size=UDim2.new(1,0,0,32); x.BackgroundColor3=Color3.fromRGB(32,27,43); x.BorderSizePixel=0; x.PlaceholderText=placeholder; x.Text=default or ""; x.ClearTextOnFocus=false; x.TextColor3=Color3.new(1,1,1); x.PlaceholderColor3=Color3.fromRGB(145,130,160); x.TextSize=13; x.Font=Enum.Font.GothamMedium; Instance.new("UICorner",x).CornerRadius=UDim.new(0,6); return x
end
label(AntiPage,"FPS OPTIMIZATION")
local NormalButton=button(AntiPage,"NORMAL BOOST",Color3.fromRGB(90,45,150),40)
local SuperButton=button(AntiPage,"SUPER FPS BOOST",Color3.fromRGB(145,35,210),40)
local OffButton=button(AntiPage,"TURN BOOST OFF",Color3.fromRGB(65,35,85),34)
local AnimationButton=button(AntiPage,"ANIMATIONS: ON",Color3.fromRGB(75,45,105),34)
local function paintAnimationButton()
    AnimationButton.Text=animationSuppressionEnabled and "ANIMATIONS: OFF" or "ANIMATIONS: ON"
    AnimationButton.BackgroundColor3=animationSuppressionEnabled and Color3.fromRGB(135,45,200) or Color3.fromRGB(75,45,105)
end
-- ON means animations are allowed; OFF means playing animation tracks are stopped.
AnimationButton.MouseButton1Click:Connect(function()
    if animationSuppressionEnabled then
        disableAnimationSuppression()
    else
        enableAnimationSuppression()
    end
    paintAnimationButton()
end)
paintAnimationButton()

--// VISUAL RANGE + BRIGHTNESS CONTROLS
label(AntiPage,"VISUAL RANGE & LIGHTING")
local visibilityButton=button(AntiPage,"◉  CIRCLE VISION: OFF",Color3.fromRGB(112,64,194),39)
local function makeSlider(parent,titleText,minValue,maxValue,initial,unit)
    local wrap=Instance.new("Frame",parent); wrap.Size=UDim2.new(1,0,0,50); wrap.BackgroundColor3=Color3.fromRGB(39,29,58); wrap.BorderSizePixel=0; Instance.new("UICorner",wrap).CornerRadius=UDim.new(0,10)
    local outline=Instance.new("UIStroke",wrap); outline.Color=Color3.fromRGB(129,91,179); outline.Transparency=.48
    local title=Instance.new("TextLabel",wrap); title.BackgroundTransparency=1; title.Position=UDim2.fromOffset(11,3); title.Size=UDim2.new(.6,0,0,19); title.Text=titleText; title.TextColor3=Color3.fromRGB(246,233,255); title.Font=Enum.Font.GothamBlack; title.TextSize=12; title.TextXAlignment=Enum.TextXAlignment.Left
    local value=Instance.new("TextLabel",wrap); value.BackgroundTransparency=1; value.Position=UDim2.new(.6,-8,0,3); value.Size=UDim2.new(.4,0,0,19); value.TextColor3=Color3.fromRGB(218,184,255); value.Font=Enum.Font.GothamBlack; value.TextSize=12; value.TextXAlignment=Enum.TextXAlignment.Right
    local track=Instance.new("Frame",wrap); track.Position=UDim2.fromOffset(11,30); track.Size=UDim2.new(1,-22,0,7); track.BackgroundColor3=Color3.fromRGB(67,54,85); track.BorderSizePixel=0; Instance.new("UICorner",track).CornerRadius=UDim.new(1,0)
    local fill=Instance.new("Frame",track); fill.Size=UDim2.new((initial-minValue)/(maxValue-minValue),0,1,0); fill.BackgroundColor3=Color3.fromRGB(205,151,255); fill.BorderSizePixel=0; Instance.new("UICorner",fill).CornerRadius=UDim.new(1,0)
    local knob=Instance.new("Frame",track); knob.AnchorPoint=Vector2.new(.5,.5); knob.Position=UDim2.new(fill.Size.X.Scale,0,.5,0); knob.Size=UDim2.fromOffset(15,15); knob.BackgroundColor3=Color3.fromRGB(255,250,255); knob.BorderSizePixel=0; Instance.new("UICorner",knob).CornerRadius=UDim.new(1,0); local ks=Instance.new("UIStroke",knob); ks.Color=Color3.fromRGB(166,103,235); ks.Thickness=2
    local dragging=false
    local function setFromX(x)
        local pct=math.clamp((x-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1); local current=math.floor(minValue+pct*(maxValue-minValue)+.5)
        fill.Size=UDim2.new(pct,0,1,0); knob.Position=UDim2.new(pct,0,.5,0); value.Text=tostring(current)..unit
        if titleText=="Brightness" then visibilityBrightness=current; if oldBrightness==nil then oldBrightness=Lighting.Brightness end; Lighting.Brightness=current else visibilityRadius=current; if visibilityModeEnabled then updateRadiusMask() end end
    end
    track.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then dragging=true; setFromX(i.Position.X) end end)
    table.insert(mainConnections,UserInputService.InputChanged:Connect(function(i) if dragging and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then setFromX(i.Position.X) end end))
    table.insert(mainConnections,UserInputService.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then dragging=false end end))
    value.Text=tostring(initial)..unit
    return wrap
end
makeSlider(AntiPage,"Brightness",0,15,visibilityBrightness,"")
makeSlider(AntiPage,"Radius",40,500,visibilityRadius," studs")
local skyColorButton=button(AntiPage,"☃  SKY / ATMOSPHERE: WINTER BLUE",Color3.fromRGB(55,105,155),38)
local function applySkyPreset(index)
    skyPresetIndex=index; local preset=skyPresets[index]
    local sky=Lighting:FindFirstChildOfClass("Sky"); local atmosphere=Lighting:FindFirstChildOfClass("Atmosphere")
    if sky then if originalSkyTint==nil then originalSkyTint=sky.SkyboxTint end; TweenService:Create(sky,TweenInfo.new(.55,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{SkyboxTint=preset.sky or originalSkyTint}):Play() end
    if atmosphere then
        if originalAtmosphereColor==nil then originalAtmosphereColor=atmosphere.Color end
        if not originalAtmosphereSettings then originalAtmosphereSettings={Density=atmosphere.Density,Haze=atmosphere.Haze,Glare=atmosphere.Glare,Offset=atmosphere.Offset,Decay=atmosphere.Decay} end
        local target={Color=preset.air or originalAtmosphereColor}
        for _,prop in ipairs({"Density","Haze","Glare","Offset","Decay"}) do
            local value=preset[string.lower(prop)]
            if value==nil then value=originalAtmosphereSettings[prop] end
            if value~=nil then target[prop]=value end
        end
        TweenService:Create(atmosphere,TweenInfo.new(.6,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),target):Play()
    end
    if not originalLightingColors then originalLightingColors={Ambient=Lighting.Ambient,OutdoorAmbient=Lighting.OutdoorAmbient} end
    if originalExposure==nil then originalExposure=Lighting.ExposureCompensation end
    TweenService:Create(Lighting,TweenInfo.new(.6,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),{Ambient=preset.ambient or originalLightingColors.Ambient,OutdoorAmbient=preset.outdoor or originalLightingColors.OutdoorAmbient,ExposureCompensation=preset.exposure or originalExposure}):Play()
    skyColorButton.Text="☃  ATMOSPHERE: "..string.upper(preset.name)
    local oldSize=skyColorButton.Size
    TweenService:Create(skyColorButton,TweenInfo.new(.11,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Size=UDim2.new(oldSize.X.Scale,oldSize.X.Offset,0,oldSize.Y.Offset+4)}):Play()
    task.delay(.12,function() if skyColorButton.Parent then TweenService:Create(skyColorButton,TweenInfo.new(.16,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Size=oldSize}):Play() end end)
end
skyColorButton.MouseButton1Click:Connect(function() applySkyPreset(skyPresetIndex%#skyPresets+1) end)

-- Screen-space darkness mask: four panels leave a centered viewing window. Roblox GUI
-- cannot make a true transparent circular cut-out without an uploaded mask texture;
-- this keeps the opening centered and radius-adjustable rather than altering world fog.
mask=Instance.new("ScreenGui"); mask.Name="CookiePanelVisionMask"; mask.IgnoreGuiInset=true; mask.DisplayOrder=90; mask.ResetOnSpawn=false
local maskRoot=Instance.new("Frame",mask); maskRoot.Size=UDim2.fromScale(1,1); maskRoot.BackgroundTransparency=1
local maskPanels={}
for i=1,180 do
    local left=Instance.new("Frame",maskRoot); left.BackgroundColor3=Color3.new(0,0,0); left.BorderSizePixel=0; left.Visible=false
    local right=Instance.new("Frame",maskRoot); right.BackgroundColor3=Color3.new(0,0,0); right.BorderSizePixel=0; right.Visible=false
    maskPanels[#maskPanels+1]=left; maskPanels[#maskPanels+1]=right
end
local topMask=Instance.new("Frame",maskRoot); topMask.BackgroundColor3=Color3.new(0,0,0); topMask.BorderSizePixel=0; topMask.Visible=false
local bottomMask=Instance.new("Frame",maskRoot); bottomMask.BackgroundColor3=Color3.new(0,0,0); bottomMask.BorderSizePixel=0; bottomMask.Visible=false
updateRadiusMask=function()
    if not maskRoot or not maskRoot.Parent then return end
    local cam=Workspace.CurrentCamera; local vp=cam and cam.ViewportSize or Vector2.new(1280,720)
    local radius=math.clamp(visibilityRadius*1.15,35,math.min(vp.X,vp.Y)*.48)
    local cx,cy=vp.X*.5,vp.Y*.52
    local bandHeight=(radius*2)/180
    topMask.Position=UDim2.fromOffset(0,0); topMask.Size=UDim2.fromOffset(vp.X,math.max(0,cy-radius))
    bottomMask.Position=UDim2.fromOffset(0,cy+radius); bottomMask.Size=UDim2.fromOffset(vp.X,math.max(0,vp.Y-(cy+radius)))
    for i=1,180 do
        local y=-radius+(i-.5)*bandHeight
        local halfWidth=math.sqrt(math.max(0,radius*radius-y*y))
        local panelY=cy-radius+(i-1)*bandHeight
        local l=maskPanels[(i-1)*2+1]; local r=maskPanels[(i-1)*2+2]
        l.Position=UDim2.fromOffset(0,panelY); l.Size=UDim2.fromOffset(math.max(0,cx-halfWidth),bandHeight+1)
        r.Position=UDim2.fromOffset(cx+halfWidth,panelY); r.Size=UDim2.fromOffset(math.max(0,vp.X-(cx+halfWidth)),bandHeight+1)
    end
end
local function toggleCircleVision(forceState)
    local nextState=forceState
    if type(nextState)~="boolean" then nextState=not visibilityModeEnabled end
    visibilityModeEnabled=nextState
    if visibilityModeEnabled then
        if oldBrightness==nil then oldBrightness=Lighting.Brightness end
        Lighting.Brightness=visibilityBrightness
        local maskParent=PlayerGui; pcall(function() local hui=gethui(); if typeof(hui)=="Instance" then maskParent=hui end end)
        mask.Parent=maskParent; for _,f in ipairs(maskPanels) do f.Visible=true end; topMask.Visible=true; bottomMask.Visible=true; updateRadiusMask()
        visibilityButton.Text="◉  CIRCLE VISION: ON"; visibilityButton.BackgroundColor3=Color3.fromRGB(192,116,255)
    else
        mask.Parent=nil
        if oldBrightness~=nil then Lighting.Brightness=oldBrightness; oldBrightness=nil end
        visibilityButton.Text="◉  CIRCLE VISION: OFF"; visibilityButton.BackgroundColor3=Color3.fromRGB(112,64,194)
    end
end
visibilityButton.MouseButton1Click:Connect(function() toggleCircleVision() end)
table.insert(mainConnections,RunService.RenderStepped:Connect(function() if visibilityModeEnabled then updateRadiusMask(); if math.abs(Lighting.Brightness-visibilityBrightness)>.01 then Lighting.Brightness=visibilityBrightness end end end))

--// EVENT VISUALS ONLY: hides event-themed local visuals; remotes/scripts remain untouched.
local EventButton = button(AntiPage,"HIDE EVENT VISUALS: OFF",Color3.fromRGB(75,45,105),34)
local eventKeywords = {
    "event", "festival", "seasonal", "christmas", "halloween", "easter",
    "firework", "meteor", "bloodmoon", "tornado", "volcano", "ufo",
    "alien", "galaxy", "aurora", "disco", "admin event", "snow event"
}
local function isEventVisual(obj)
    local current = obj
    while current and current ~= game do
        local n = string.lower(current.Name)
        for _, keyword in ipairs(eventKeywords) do
            if string.find(n, keyword, 1, true) then return true end
        end
        current = current.Parent
    end
    return false
end
local function setEventVisual(obj, prop, value)
    if not obj or not obj.Parent then return end
    local props = eventSavedProperties[obj]
    if not props then props = {}; eventSavedProperties[obj] = props end
    if props[prop] == nil then
        local ok, original = pcall(function() return obj[prop] end)
        if not ok then return end
        props[prop] = original
    end
    pcall(function() obj[prop] = value end)
end
local function disableEventVisual(obj)
    if not eventVisualsDisabled or not isEventVisual(obj) then return end
    if obj:IsA("BasePart") then
        setEventVisual(obj,"LocalTransparencyModifier",1)
    elseif obj:IsA("Decal") or obj:IsA("Texture") then
        setEventVisual(obj,"Transparency",1)
    elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
        setEventVisual(obj,"Enabled",false)
    elseif obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
        setEventVisual(obj,"Enabled",false)
    elseif obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") then
        setEventVisual(obj,"Enabled",false)
    elseif obj:IsA("GuiObject") then
        setEventVisual(obj,"Visible",false)
    elseif obj:IsA("PostEffect") then
        setEventVisual(obj,"Enabled",false)
    end
end
local function scanEventVisuals()
    for _, root in ipairs({Workspace, PlayerGui, Lighting}) do
        for _, obj in ipairs(root:GetDescendants()) do disableEventVisual(obj) end
    end
end
EventButton.MouseButton1Click:Connect(function()
    if eventVisualsDisabled then
        restoreEventVisuals()
        EventButton.Text = "HIDE EVENT VISUALS: OFF"
        EventButton.BackgroundColor3 = Color3.fromRGB(75,45,105)
    else
        eventVisualsDisabled = true
        scanEventVisuals()
        table.insert(eventConnections, Workspace.DescendantAdded:Connect(function(obj)
            task.defer(function() disableEventVisual(obj) end)
        end))
        table.insert(eventConnections, PlayerGui.DescendantAdded:Connect(function(obj)
            task.defer(function() disableEventVisual(obj) end)
        end))
        table.insert(eventConnections, Lighting.DescendantAdded:Connect(function(obj)
            task.defer(function() disableEventVisual(obj) end)
        end))
        EventButton.Text = "HIDE EVENT VISUALS: ON"
        EventButton.BackgroundColor3 = Color3.fromRGB(135,45,200)
    end
end)

local function paintBoost()
    NormalButton.Text=currentMode=="NORMAL" and "NORMAL BOOST  ✓" or "NORMAL BOOST"
    SuperButton.Text=currentMode=="SUPER" and "SUPER FPS BOOST  ✓" or "SUPER FPS BOOST"
end
NormalButton.MouseButton1Click:Connect(function() applyMode(currentMode=="NORMAL" and "OFF" or "NORMAL"); paintBoost(); paintAnimationButton() end)
SuperButton.MouseButton1Click:Connect(function() applyMode(currentMode=="SUPER" and "OFF" or "SUPER"); paintBoost(); paintAnimationButton() end)
OffButton.MouseButton1Click:Connect(function() applyMode("OFF"); paintBoost(); paintAnimationButton() end)
label(AntiPage,"FIELD OF VIEW")
local FOVDisplay=label(AntiPage,"FOV: "..selectedFOV.."  |  FLEX",24); FOVDisplay.TextColor3=Color3.fromRGB(225,195,255); FOVDisplay.TextXAlignment=Enum.TextXAlignment.Center
local fovRow=Instance.new("Frame",AntiPage); fovRow.Size=UDim2.new(1,0,0,34); fovRow.BackgroundTransparency=1
local function smallButton(parent,text,pos)
    local b=Instance.new("TextButton",parent); b.Size=UDim2.new(.48,0,1,0); b.Position=pos; b.BackgroundColor3=Color3.fromRGB(85,35,130); b.Text=text; b.TextColor3=Color3.new(1,1,1); b.TextSize=29; b.Font=Enum.Font.SourceSansBold; b.TextTransparency=0; b.TextStrokeTransparency=1; b.TextXAlignment=Enum.TextXAlignment.Center; b.TextYAlignment=Enum.TextYAlignment.Center; Instance.new("UICorner",b).CornerRadius=UDim.new(0,7); return b
end
smallButton(fovRow,"−",UDim2.new(0,0,0,0)).MouseButton1Click:Connect(function() setFOV(selectedFOV-5); FOVDisplay.Text="FOV: "..selectedFOV.."  |  "..fovMode end)
smallButton(fovRow,"+",UDim2.new(.52,0,0,0)).MouseButton1Click:Connect(function() setFOV(selectedFOV+5); FOVDisplay.Text="FOV: "..selectedFOV.."  |  "..fovMode end)
label(AntiPage,"FOV CONTROL MODE")
local modeRow=Instance.new("Frame",AntiPage); modeRow.Size=UDim2.new(1,0,0,34); modeRow.BackgroundTransparency=1
local FlexButton=smallButton(modeRow,"FOV FLEX",UDim2.new(0,0,0,0)); local LockButton=smallButton(modeRow,"FOV LOCK",UDim2.new(.52,0,0,0))
local function paintFOV()
    FOVDisplay.Text="FOV: "..selectedFOV.."  |  "..fovMode
    FlexButton.BackgroundColor3=fovMode=="FLEX" and Color3.fromRGB(135,45,200) or Color3.fromRGB(65,35,95)
    LockButton.BackgroundColor3=fovMode=="LOCK" and Color3.fromRGB(135,45,200) or Color3.fromRGB(65,35,95)
end
FlexButton.MouseButton1Click:Connect(function() setFOVMode("FLEX"); paintFOV() end)
LockButton.MouseButton1Click:Connect(function() setFOVMode("LOCK"); paintFOV() end)
paintFOV()


-- Keep page callbacks in a separate scope to stay within Luau's local limit.
local function buildPages()
--// BUY / SELL PAGE
local status=label(BuyPage,isTargetGame and "Loading your base..." or "Join Steal a Brainrot to use these controls",22)
status.TextTruncate=Enum.TextTruncate.AtEnd
status.TextSize=12
status.TextColor3=Color3.fromRGB(218,207,236)
local AutoButton
local antiSellButton=button(BuyPage,"✦  ANTI-SELL: ON  •  ALL SALES BLOCKED",Color3.fromRGB(34,157,111),38); antiSellButton.Position=UDim2.fromOffset(0,25)
local inventory=Instance.new("ScrollingFrame",BuyPage); inventory.Position=UDim2.fromOffset(0,65); inventory.Size=UDim2.new(1,0,0,145); inventory.BackgroundColor3=Color3.fromRGB(22,19,31); inventory.BorderSizePixel=0; inventory.ScrollBarThickness=4; inventory.AutomaticCanvasSize=Enum.AutomaticSize.Y; inventory.CanvasSize=UDim2.new(); Instance.new("UICorner",inventory).CornerRadius=UDim.new(0,7)
local invLayout=Instance.new("UIListLayout",inventory); invLayout.Padding=UDim.new(0,4); invLayout.SortOrder=Enum.SortOrder.LayoutOrder
local invPad=Instance.new("UIPadding",inventory); invPad.PaddingTop=UDim.new(0,5); invPad.PaddingLeft=UDim.new(0,5); invPad.PaddingRight=UDim.new(0,5)
local thresholdBox=input(BuyPage,"Auto-sell threshold ($/s), e.g. 3m","3m"); thresholdBox.Position=UDim2.fromOffset(0,215)
local sellRow=Instance.new("Frame",BuyPage); sellRow.Position=UDim2.fromOffset(0,253); sellRow.Size=UDim2.new(1,0,0,32); sellRow.BackgroundTransparency=1
AutoButton=button(sellRow,"AUTO SELL: OFF",Color3.fromRGB(75,45,105),32); AutoButton.Size=UDim2.new(.49,0,1,0)
local SellUnderButton=button(sellRow,"SELL UNDER",Color3.fromRGB(46,120,78),32); SellUnderButton.Size=UDim2.new(.49,0,1,0); SellUnderButton.Position=UDim2.new(.51,0,0,0)
local saveRarities,loadRarities
local rarityButton=button(BuyPage,"Choose rarities",Color3.fromRGB(68,50,104),32)
rarityButton.Position=UDim2.fromOffset(0,292)
local buyRow=Instance.new("Frame",BuyPage); buyRow.Position=UDim2.fromOffset(0,330); buyRow.Size=UDim2.new(1,0,0,32); buyRow.BackgroundTransparency=1
local AutoBuyButton=button(buyRow,"AUTO BUY: OFF",Color3.fromRGB(75,45,105),32); AutoBuyButton.Size=UDim2.new(1,0,1,0)
local carpetHeading=label(BuyPage,"WALKING   /   NAME AND RARITY",24)
carpetHeading.Position=UDim2.fromOffset(0,369)
carpetHeading.TextSize=12
local hint=label(BuyPage,"Looking for moving Buy prompts…",24)
hint.Position=UDim2.fromOffset(0,396)
hint.TextWrapped=true
hint.AutomaticSize=Enum.AutomaticSize.Y
hint.TextSize=13
hint.LineHeight=1.3
hint.Font=Enum.Font.GothamMedium
hint.TextColor3=Color3.fromRGB(213,236,233)
--// COLLECT PAGE: mirrors the supplied base collection controls, sharing the same state.
vertical(CollectPage,8)
label(CollectPage,"BUY / SELL AND CHARACTER CONTROLS",25)
local collectStatus=label(CollectPage,"Controls below use the same collection state as BUY / SELL.",30)
collectStatus.TextWrapped=true; collectStatus.TextSize=11; collectStatus.Font=Enum.Font.GothamMedium
local collectThresholdBox=input(CollectPage,"Auto-sell threshold ($/s), e.g. 3m","3m")
local collectSellRow=Instance.new("Frame",CollectPage); collectSellRow.Size=UDim2.new(1,0,0,36); collectSellRow.BackgroundTransparency=1
local collectAutoButton=button(collectSellRow,"AUTO SELL: OFF",Color3.fromRGB(75,45,105),36); collectAutoButton.Size=UDim2.new(.49,0,1,0)
local collectSellUnderButton=button(collectSellRow,"SELL UNDER",Color3.fromRGB(46,120,78),36); collectSellUnderButton.Size=UDim2.new(.49,0,1,0); collectSellUnderButton.Position=UDim2.new(.51,0,0,0)
local collectRarity=button(CollectPage,"Choose rarities",Color3.fromRGB(68,50,104),36)
local collectAutoBuyButton=button(CollectPage,"AUTO BUY: OFF",Color3.fromRGB(75,45,105),36)
local collectAnchorButton=button(CollectPage,"ANCHOR CHARACTER: OFF",Color3.fromRGB(75,45,105),36)
local function setProtection(enabled)
    antiSellEnabled=enabled
    if enabled then
        autoArmed=false
        for _,b in ipairs({AutoButton,collectAutoButton}) do
            b.Text="AUTO SELL: OFF"
            b.BackgroundColor3=Color3.fromRGB(75,45,105)
        end
    end
    antiSellButton.Text=enabled and "ANTI-SELL ON   •   Panel sales blocked" or "ANTI-SELL OFF   •   Panel sales allowed"
    antiSellButton.BackgroundColor3=enabled and Color3.fromRGB(19,109,82) or Color3.fromRGB(148,53,66)
end
setProtection(true)
antiSellButton.Activated:Connect(function()
    setProtection(not antiSellEnabled)
    recordEvent(antiSellEnabled and "Anti-Sell on. Auto Sell stopped." or "Anti-Sell off. Panel sales allowed.")
end)
local collectInfo=label(CollectPage,"New brainrots are checked against your threshold after they reach your base. Anti-Sell blocks all sell actions while enabled.",54)
collectInfo.TextWrapped=true; collectInfo.TextSize=11; collectInfo.Font=Enum.Font.GothamMedium


--// TRAITFARM PAGE - polished control cards
local traitHeader=label(TraitPage,"CHARACTER TOOLS",25)
traitHeader.TextSize=15
local function traitCard(parent, titleText, descText, buttonText, iconText, order)
    local card=Instance.new("Frame",parent); card.Name=titleText:gsub("%W","").."Card"
    card.Size=UDim2.new(1,0,0,132); card.Position=UDim2.fromOffset(0,0)
    card.BackgroundColor3=Color3.fromRGB(35,25,51); card.BorderSizePixel=0; card.LayoutOrder=order or 1
    Instance.new("UICorner",card).CornerRadius=UDim.new(0,11)
    local outline=Instance.new("UIStroke",card); outline.Color=Color3.fromRGB(105,66,145); outline.Thickness=1
    local icon=Instance.new("TextLabel",card); icon.BackgroundColor3=Color3.fromRGB(75,43,105); icon.Position=UDim2.fromOffset(11,12); icon.Size=UDim2.fromOffset(34,34); icon.Text=iconText; icon.TextSize=19; icon.Font=Enum.Font.GothamBlack; icon.TextColor3=Color3.new(1,1,1); Instance.new("UICorner",icon).CornerRadius=UDim.new(0,9)
    local title=Instance.new("TextLabel",card); title.BackgroundTransparency=1; title.Position=UDim2.fromOffset(54,10); title.Size=UDim2.new(1,-65,0,23); title.Text=titleText; title.TextColor3=Color3.fromRGB(240,225,255); title.TextSize=14; title.Font=Enum.Font.GothamBlack; title.TextXAlignment=Enum.TextXAlignment.Left
    local desc=Instance.new("TextLabel",card); desc.BackgroundTransparency=1; desc.Position=UDim2.fromOffset(54,34); desc.Size=UDim2.new(1,-66,0,27); desc.Text=descText; desc.TextColor3=Color3.fromRGB(175,160,194); desc.TextSize=11; desc.Font=Enum.Font.Gotham; desc.TextWrapped=true; desc.TextXAlignment=Enum.TextXAlignment.Left; desc.TextYAlignment=Enum.TextYAlignment.Top
    local toggle=button(card,buttonText,Color3.fromRGB(75,45,105),34); toggle.Position=UDim2.new(0,11,1,-43); toggle.Size=UDim2.new(1,-22,0,32)
    return card,toggle,outline
end
local anchorCard,AnchoredButton=traitCard(TraitPage,"ANCHOR CHARACTER","Lock your character in place. Turn it off whenever you want to move again.","ANCHOR CHARACTER: OFF","⚓",1)
local traitStatus=Instance.new("TextLabel",anchorCard); traitStatus.BackgroundTransparency=1; traitStatus.Position=UDim2.new(0,12,1,-68); traitStatus.Size=UDim2.new(1,-24,0,18); traitStatus.Text="●  Status: free to move"; traitStatus.TextColor3=Color3.fromRGB(165,215,180); traitStatus.TextSize=10; traitStatus.Font=Enum.Font.Gotham; traitStatus.TextXAlignment=Enum.TextXAlignment.Left
local antiDieCard,AntiDieButton=traitCard(TraitPage,"ANTI-DIE","Attempts to keep your character's health topped up locally while enabled. Server-side damage may still override it.","ANTI-DIE: OFF","✚",2)
local traitLayout=Instance.new("UIListLayout",TraitPage); traitLayout.Padding=UDim.new(0,9); traitLayout.SortOrder=Enum.SortOrder.LayoutOrder

--// MONEY ALERT PAGE
vertical(MoneyPage,8)
local moneyStatus=label(MoneyPage,"Get a warning when your cash drops below a set amount.",38)
moneyStatus.TextWrapped=true; moneyStatus.TextSize=14
local moneyThresholdBox=input(MoneyPage,"Alert threshold (e.g. 500k or 2m)","100000")
local moneyToggle=button(MoneyPage,"MONEY ALERT: OFF",Color3.fromRGB(75,45,105),40)
local moneyCurrentLabel=label(MoneyPage,"Current money: checking...",28)
moneyCurrentLabel.TextColor3=Color3.fromRGB(165,220,175); moneyCurrentLabel.TextSize=15
local moneyHint=label(MoneyPage,"The alert appears once when your balance crosses below the threshold. It rearms after your balance rises above it.",64)
moneyHint.TextWrapped=true; moneyHint.TextSize=12; moneyHint.Font=Enum.Font.Gotham

--// CONFIG SAVE / LOAD (executor file API)
vertical(ConfigPage,8)
label(ConfigPage,"CONFIGURATION PROFILES",25)
local configNameBox=input(ConfigPage,"Config name (e.g. Christmas)","Christmas"); configNameBox.Size=UDim2.new(1,0,0,36)
local configDropdownButton=button(ConfigPage,"▼  SELECT SAVED CONFIG",Color3.fromRGB(95,65,145),34)
local configDropdown=Instance.new("Frame",ConfigPage); configDropdown.Size=UDim2.new(1,0,0,0); configDropdown.AutomaticSize=Enum.AutomaticSize.Y; configDropdown.BackgroundColor3=Color3.fromRGB(24,18,38); configDropdown.Visible=false; configDropdown.ClipsDescendants=true; Instance.new("UICorner",configDropdown).CornerRadius=UDim.new(0,8); vertical(configDropdown,3)
local function refreshConfigDropdown()
    for _,child in ipairs(configDropdown:GetChildren()) do if child:IsA("TextButton") then child:Destroy() end end
    local filesFound={}
    if type(listfiles)=="function" then local ok,files=pcall(listfiles,"CookiePanel_Configs"); if ok and type(files)=="table" then for _,path in ipairs(files) do if type(path)=="string" and path:match("%.json$") then table.insert(filesFound,path) end end end end
    if #filesFound==0 then local empty=label(configDropdown,"No saved configs found yet.",24); empty.Font=Enum.Font.GothamBold; return end
    for _,path in ipairs(filesFound) do local name=path:match("([^/\\]+)%.json$") or path; local pick=button(configDropdown,name,Color3.fromRGB(66,45,100),30); pick.MouseButton1Click:Connect(function() configNameBox.Text=name; configDropdownButton.Text="✓  "..name; configDropdown.Visible=false end) end
end
configDropdownButton.MouseButton1Click:Connect(function() configDropdown.Visible=not configDropdown.Visible; if configDropdown.Visible then refreshConfigDropdown() end end)
local configStatus=label(ConfigPage,"Configs are stored locally by your executor.",42); configStatus.TextWrapped=true; configStatus.Font=Enum.Font.GothamMedium
local saveConfigButton=button(ConfigPage,"✦  SAVE CONFIG",Color3.fromRGB(35,145,100),40)
local loadConfigButton=button(ConfigPage,"❄  LOAD CONFIG",Color3.fromRGB(75,105,175),40)
local function configPath() local name=configNameBox.Text:gsub("[^%w_%-]",""); if name=="" then name="Default" end; return "CookiePanel_Configs/"..name..".json" end
for _,notice in ipairs({moneyStatus,collectStatus,configStatus,traitStatus}) do
    notice:GetPropertyChangedSignal("Text"):Connect(function()
        if notice.Text~="" then recordEvent(notice.Text) end
    end)
end
local statusUntil=0
status:GetPropertyChangedSignal("Text"):Connect(function()
    local text=status.Text
    if not text:find("'s base  |  ",1,true) then statusUntil=os.clock()+3 end
    if text:find("blocked",1,true) or text:find("not loaded",1,true) or text:find("Enter ",1,true)
        or text:find("failed",1,true) or text:find("not ready",1,true) then recordEvent(text) end
end)
local function configSnapshot() return {mode=currentMode,brightness=visibilityBrightness,radius=visibilityRadius,visibility=visibilityModeEnabled,fov=selectedFOV,fovMode=fovMode,antiSell=antiSellEnabled,sky=skyPresetIndex,animations=animationSuppressionEnabled,buyRarities=saveRarities()} end
local function applyConfig(c)
    if type(c)~="table" then return false,"Invalid config" end
    if type(c.mode)=="string" and (c.mode=="OFF" or c.mode=="NORMAL" or c.mode=="SUPER") then applyMode(c.mode) end
    if type(c.brightness)=="number" then visibilityBrightness=math.clamp(c.brightness,0,15); if oldBrightness==nil then oldBrightness=Lighting.Brightness end; Lighting.Brightness=visibilityBrightness end
    if type(c.radius)=="number" then visibilityRadius=math.clamp(c.radius,40,500) end
    if type(c.fov)=="number" then setFOV(c.fov) end
    if c.fovMode=="LOCK" or c.fovMode=="FLEX" then setFOVMode(c.fovMode) end
    if type(c.sky)=="number" and skyPresets[c.sky] then applySkyPreset(c.sky) end
    loadRarities(c.buyRarities)
    -- Loading a profile may enable protection, but never disables it silently.
    if c.antiSell==true then setProtection(true)
    elseif c.antiSell==false and antiSellEnabled then recordEvent("Kept Anti-Sell on while loading profile") end
    if type(c.visibility)=="boolean" and c.visibility~=visibilityModeEnabled then toggleCircleVision(c.visibility) end
    if type(c.animations)=="boolean" and c.animations~=animationSuppressionEnabled then if c.animations then enableAnimationSuppression() else disableAnimationSuppression() end; paintAnimationButton() end
    if updateRadiusMask then updateRadiusMask() end
    return true,"Config loaded"
end
saveConfigButton.MouseButton1Click:Connect(function()
    if type(writefile)~="function" or type(makefolder)~="function" then configStatus.Text="Executor file APIs unavailable; cannot save configs."; return end
    pcall(makefolder,"CookiePanel_Configs"); local ok,err=pcall(function() writefile(configPath(),HttpService:JSONEncode(configSnapshot())) end)
    configStatus.Text=ok and ("Saved: "..configPath()) or ("Save failed: "..tostring(err)); if ok then refreshConfigDropdown() end
end)
loadConfigButton.MouseButton1Click:Connect(function()
    if type(readfile)~="function" or type(isfile)~="function" then configStatus.Text="Executor file APIs unavailable; cannot load configs."; return end
    local path=configPath(); if not isfile(path) then configStatus.Text="Config not found: "..path; return end
    local ok,result=pcall(function() return HttpService:JSONDecode(readfile(path)) end); if not ok then configStatus.Text="Config file is invalid."; return end
    local applied,msg=applyConfig(result); configStatus.Text=msg
end)

--// GAME DATA + BASE SELL FUNCTIONS
local PlotController, AnimalData, MutationData, TraitData, GameData
if isTargetGame then
    local function required(parent,name)
        local child=parent:WaitForChild(name,4)
        if not child then error(name.." unavailable",0) end
        return child
    end
    local ok,err=pcall(function()
        local data=required(ReplicatedStorage,"Datas")
        AnimalData=require(required(data,"Animals"))
        MutationData=require(required(data,"Mutations"))
        TraitData=require(required(data,"Traits"))
        GameData=require(required(data,"Game"))
        PlotController=require(required(required(ReplicatedStorage,"Controllers"),"PlotController"))
    end)
    if not ok then
        status.Text="Base data unavailable. Reopen the panel after joining."
        recordEvent("Base data unavailable • "..tostring(err))
    end
else
    recordEvent("Base controls require Steal a Brainrot.")
end
-- Inventory portraits: use the catalog image or frame a local copy of the model.
local function portraitSource(index,display,info)
    if type(info)=="table" and typeof(info.Model)=="Instance" and info.Model:IsA("Model") then
        return info.Model
    end
    local models=ReplicatedStorage:FindFirstChild("Models")
    for _,root in ipairs({models or ReplicatedStorage,ReplicatedStorage}) do
        for _,folder in ipairs({"Animals","Brainrots"}) do
            local library=root:FindFirstChild(folder)
            if library then
                local item=library:FindFirstChild(tostring(index),true) or library:FindFirstChild(display,true)
                if item and item:IsA("Model") then return item end
            end
        end
    end
end

local function renderPortrait(image,source)
    local model=source:Clone()
    if not model then return end
    for _,obj in ipairs(model:GetDescendants()) do
        if obj:IsA("BasePart") then
            obj.Anchored=true
            obj.LocalTransparencyModifier=0
        elseif obj:IsA("LuaSourceContainer") or obj:IsA("LayerCollector") or obj:IsA("ProximityPrompt") then
            obj:Destroy()
        end
    end
    if not model:FindFirstChildWhichIsA("BasePart",true) then model:Destroy() return end
    model:PivotTo(CFrame.new())
    local bounds,size=model:GetBoundingBox()
    local view=Instance.new("ViewportFrame")
    view.Name="Portrait"
    view.Size=UDim2.fromScale(1,1)
    view.BackgroundTransparency=1
    view.Ambient=Color3.fromRGB(195,195,205)
    view.LightColor=Color3.new(1,1,1)
    view.LightDirection=Vector3.new(-1,-2,1)
    local camera=Instance.new("Camera",view)
    camera.FieldOfView=32
    local center=bounds.Position
    local direction=Vector3.new(.58,.33,-1).Unit
    local basis=CFrame.lookAt(center+direction,center)
    local distance=0.1
    for x=-1,1,2 do
        for y=-1,1,2 do
            for z=-1,1,2 do
                local corner=bounds:PointToWorldSpace(size*Vector3.new(x,y,z)*.5)
                local v=basis:VectorToObjectSpace(corner-center)
                distance=math.max(distance,v.Z+1.07*math.max(math.abs(v.X),math.abs(v.Y))/math.tan(math.rad(16)))
            end
        end
    end
    camera.CFrame=CFrame.lookAt(center+direction*distance,center)
    view.CurrentCamera=camera
    model.Parent=view
    view.Parent=image
end

local function updatePortrait(row,index,display,info)
    local image=row.image
    if row.portraitId~=index then
        row.portraitId=index
        row.retryAt=0
        local previous=image:FindFirstChild("Portrait")
        if previous then previous:Destroy() end
        image.Image=""
        if type(info)=="table" then
            for _,key in ipairs({"Icon","Image","ImageId","ImageID","Thumbnail","IconImage","IconId","ThumbnailId"}) do
                local id=tostring(info[key] or "")
                if id:match("^%d+$") then id="rbxassetid://"..id end
                if id~="rbxassetid://0" and (id:match("^rbxassetid://%d+$") or id:match("^rbxthumb://") or id:match("^https?://")) then
                    image.Image=id
                    break
                end
            end
        end
    end
    local fallback=image:FindFirstChild("Initials")
    if not fallback then
        fallback=label(image,"",36)
        fallback.Name="Initials"
        fallback.Size=UDim2.fromScale(1,1)
        fallback.TextXAlignment=Enum.TextXAlignment.Center
    end
    local loaded=image.Image~="" and image.IsLoaded
    local view=image:FindFirstChild("Portrait")
    if loaded and view then view:Destroy() view=nil end
    if not loaded and not view and os.clock()>=row.retryAt then
        row.retryAt=os.clock()+5
        local source=portraitSource(index,display,info)
        if source then pcall(renderPortrait,image,source) end
        view=image:FindFirstChild("Portrait")
    end
    fallback.Visible=not loaded and not view
    if fallback.Visible then
        local first,second=display:match("^(%w)%S*%s+(%w)")
        fallback.Text=first and (first..second):upper() or (display:match("%w%w?") or "?"):upper()
    end
end
local function parseThreshold(str)
    if type(str)~="string" then return nil end
    local s=string.lower(str):gsub(",",""):gsub("%s",""):gsub("%$",""):gsub("/s","")
    local n,suffix=s:match("^([%d%.]+)([kmb]?)$"); local v=tonumber(n)
    if not v or v<0 or v~=v or v==math.huge then return nil end
    if suffix=="k" then v*=1e3 elseif suffix=="m" then v*=1e6 elseif suffix=="b" then v*=1e9 end
    return v
end
local function formatRate(v)
    if type(v)~="number" then return "? /s" end
    if v>=1e15 then return string.format("$%.2fQa/s",v/1e15) elseif v>=1e12 then return string.format("$%.2fT/s",v/1e12) elseif v>=1e9 then return string.format("$%.2fB/s",v/1e9) elseif v>=1e6 then return string.format("$%.2fM/s",v/1e6) elseif v>=1e3 then return string.format("$%.1fK/s",v/1e3) end
    return string.format("$%d/s",math.floor(v+.5))
end
local function generationOf(index,mutation,traits)
    if not AnimalData then return nil end
    local data=AnimalData[index]; if type(data)~="table" then return nil end
    local base=data.Generation
    if type(base)~="number" then local mod=GameData and GameData.Game and GameData.Game.AnimalGanerationModifier; if type(data.Price)~="number" or type(mod)~="number" then return nil end; base=data.Price*mod end
    local mult=1
    if type(mutation)=="string" and MutationData then local m=MutationData[mutation]; if type(m)=="table" and type(m.Modifier)=="number" then mult+=m.Modifier end end
    local sleepy=false
    if type(traits)=="table" and TraitData then for _,t in pairs(traits) do local d=TraitData[t]; if type(d)=="table" then if t=="Sleepy" then sleepy=true elseif type(d.MultiplierModifier)=="number" then mult+=d.MultiplierModifier end end end end
    local result=base*mult; if sleepy then result*=.5 end; return math.round(result)
end
local function ownPlot()
    if not PlotController or type(PlotController.GetMyPlot)~="function" then return nil end
    local ok, ups=pcall(getupvalues,PlotController.GetMyPlot); if not ok or type(ups)~="table" then return nil end
    local plot=ups[1]; if type(plot)~="table" then return nil end
    local model=plot.PlotModel; if typeof(model)~="Instance" or not model.Parent then return nil end
    local channel=plot.Channel; if type(channel)~="table" or type(channel.Get)~="function" then return nil end
    local good,owner=pcall(function() return channel:Get("Owner") end)
    if not good or owner~=Player then return nil end
    return plot
end
-- Collection is a walking route. No sale actions or cash requests.
local function installFloorPicker()
    local selected,choices,job=1,{},nil
    local function controlRow(order)
        local row=Instance.new("Frame",CollectPage)
        row.Size=UDim2.new(1,0,0,36)
        row.LayoutOrder=order
        row.BackgroundTransparency=1
        return row
    end
    local heading=label(CollectPage,"COLLECT MONEY   /   SELECT FLOOR",24)
    heading.LayoutOrder=-6
    local picker=controlRow(-5)
    local delayRow=controlRow(-4)
    local delayLabel=label(delayRow,"Seconds between sessions",36)
    delayLabel.Size=UDim2.new(.65,0,1,0)
    local delayBox=input(delayRow,"Seconds","1")
    delayBox.Position=UDim2.new(.65,0,0,2)
    delayBox.Size=UDim2.new(.35,0,0,32)
    local actions=controlRow(-3)
    local start=button(actions,"COLLECT MONEY",Color3.fromRGB(26,137,107),36)
    start.Size=UDim2.new(.7,-4,1,0)
    local stop=button(actions,"STOP",Color3.fromRGB(143,45,71),36)
    stop.Position=UDim2.new(.7,4,0,0)
    stop.Size=UDim2.new(.3,-4,1,0)
    local statusLine=label(CollectPage,"",36)
    statusLine.TextWrapped=true
    statusLine.TextSize=12
    statusLine.LayoutOrder=-2
    local function cancel()
        local old=job
        job=nil
        if old and old.hum.Parent and old.root.Parent then
            old.hum:MoveTo(old.root.Position)
        end
        start.Text="COLLECT MONEY"
    end
    local function paint()
        for i,b in ipairs(choices) do
            b.BackgroundColor3=i==selected and Color3.fromRGB(116,65,190) or Color3.fromRGB(51,42,75)
            b.Text=(i==selected and "✓  " or "").."FLOOR "..i
        end
    end
    for i=1,3 do
        local b=button(picker,"",Color3.fromRGB(51,42,75),36)
        b.Size=UDim2.new(1/3,-4,1,0)
        b.Position=UDim2.new((i-1)/3,0,0,0)
        choices[i]=b
        b.Activated:Connect(function()
            cancel()
            selected=i
            paint()
            statusLine.Text="Floor "..i.." selected. Start there to collect from occupied pads."
        end)
        b.MouseLeave:Connect(function() task.delay(.16,function() if running then paint() end end) end)
    end
    paint()
    statusLine.Text="Start on floor 1. Only occupied pads are visited."
    stop.Activated:Connect(function() cancel() recordEvent("Collection stopped") statusLine.Text="Collection stopped." end)
    ScreenGui.Destroying:Connect(cancel)

    local function locatePad(slot)
        local best,score=nil,0
        for _,part in ipairs(slot:GetDescendants()) do
            if part:IsA("BasePart") then
                local node=part
                local marked=false
                while node and node~=slot do
                    local name=node.Name:lower()
                    if name:find("claim",1,true) or name:find("collect",1,true) then marked=true break end
                    node=node.Parent
                end
                if marked then
                    local size=part.Size
                    local weight=math.min(size.X,size.Z)
                    if part.CanTouch then weight+=4 end
                    if part.Name=="Hitbox" or part.Name=="Button" then weight+=2 end
                    if part.Color.G>part.Color.R and part.Color.G>part.Color.B then weight+=2 end
                    if weight>score then best,score=part,weight end
                end
            end
        end
        return best
    end
    local function getPads(plot,floor,root)
        local podiums=plot.PlotModel:FindFirstChild("AnimalPodiums",true)
        if not podiums then return nil,"Could not find your base's AnimalPodiums." end
        local pads,slotNames={},{}
        local first=false
        for _,slot in ipairs(podiums:GetChildren()) do
            local pad=locatePad(slot)
            if pad then
                if tonumber(slot.Name)==1 then first=pad end
                slotNames[pad]=slot.Name
                table.insert(pads,pad)
            end
        end
        if not first then return nil,"Could not identify the floor 1 collection pads." end
        table.sort(pads,function(a,b) return a.Position.Y<b.Position.Y end)
        local levels={}
        for _,pad in ipairs(pads) do
            local level=levels[#levels]
            if not level or pad.Position.Y-level.y>5 then
                level={y=pad.Position.Y}
                table.insert(levels,level)
            end
            table.insert(level,pad)
        end
        if #levels>3 or not table.find(levels[1],first) then return nil,"Could not verify floor heights." end
        if not levels[floor] then return nil,"No collection pads found on floor "..floor.."." end
        if floor==3 and math.abs((levels[3].y-levels[2].y)-(levels[2].y-levels[1].y))>5 then
            return nil,"Could not verify floor 3 height."
        end
        -- Group before filtering so empty floors do not renumber upper floors.
        local ok,list=pcall(function() return plot.Channel:Get("AnimalList") end)
        if not ok or type(list)~="table" then return nil,"Inventory unavailable. Try again when your base loads." end
        local occupied={}
        for _,pad in ipairs(levels[floor]) do
            local key=slotNames[pad]
            local entry=list[key] or list[tonumber(key)]
            if type(entry)=="table" and type(entry.Index)=="string" and entry.Index~="" then
                table.insert(occupied,pad)
            end
        end
        if #occupied==0 then return nil,"No occupied pads matched on floor "..floor.."." end
        local feet=root.Position.Y-3
        local distance=math.abs(feet-levels[floor].y)
        for i,level in ipairs(levels) do
            if i~=floor and math.abs(feet-level.y)+1<distance then
                return nil,"Go to floor "..floor.." first, then press Collect Money."
            end
        end
        return occupied

    end
    local function valid(j)
        return running and job==j and not anchored and Player.Character==j.char
            and j.root.Parent and not j.root.Anchored and j.hum.Health>0 and j.model.Parent
    end
    local function walk(j,goal,jump)
        if not valid(j) then return false end
        if jump then j.hum.Jump=true end
        j.hum:MoveTo(goal)
        local deadline=os.clock()+3
        repeat
            task.wait(.06)
            if not valid(j) then return false end
            local d=j.root.Position-goal
            if d.X*d.X+d.Z*d.Z<=3.24 and math.abs(d.Y)<5 then return true end
        until os.clock()>deadline
        return false
    end
    local function visit(j,pad)
        if not pad:IsDescendantOf(j.model) then return false end
        local goal=pad.Position+Vector3.new(0,pad.Size.Y*.5,0)
        -- Use a short straight walk on the same floor before computing a route.
        local delta=j.root.Position-goal
        if math.abs(delta.Y)<5 and delta.Magnitude<=12 then
            if walk(j,goal,false) then return true end
            if not valid(j) then return false end
        end
        local path=game:GetService("PathfindingService"):CreatePath({WaypointSpacing=5})
        local ok=pcall(function() path:ComputeAsync(j.root.Position,goal) end)
        local points=ok and path.Status==Enum.PathStatus.Success and path:GetWaypoints() or {}
        path:Destroy()
        if not valid(j) or not pad:IsDescendantOf(j.model) then return false end
        if #points==0 then return false end
        for n=2,#points do
            local point=points[n]
            if not walk(j,point.Position,point.Action==Enum.PathWaypointAction.Jump) then return false end
        end
        return walk(j,goal,false)
    end
    start.Activated:Connect(function()
        if job then return end
        local plot=ownPlot()
        if not plot then statusLine.Text="Wait for your base to load." return end
        local char=Player.Character
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health<=0 then statusLine.Text="Wait for your character to spawn." return end
        if anchored or root.Anchored then statusLine.Text="Turn off Anchor Character before collecting." return end
        local seconds=tonumber((delayBox.Text:gsub(",",".")))
        if not seconds or seconds<0 or seconds~=seconds or seconds==math.huge then
            statusLine.Text="Enter seconds such as 0, 0.5 or 2."
            return
        end
        local pads,msg=getPads(plot,selected,root)
        if not pads then statusLine.Text=msg recordEvent(msg) return end
        local j={hum=hum,root=root,char=char,model=plot.PlotModel}
        job=j
        recordEvent("Collection started on floor "..selected)
        local ok,message=pcall(function()
            local session=0
            while valid(j) do
                session+=1
                start.Text="COLLECTING   •   FLOOR "..selected
                local total,reached=#pads,0
                while #pads>0 and valid(j) do
                    local current=ownPlot()
                    if not current or current.PlotModel~=j.model then return "Base changed. Collection stopped." end
                    local closest,dist=1,math.huge
                    for i,pad in ipairs(pads) do
                        local d=(root.Position-pad.Position).Magnitude
                        if d<dist then closest,dist=i,d end
                    end
                    statusLine.Text=string.format("Session %d   •   Floor %d   •   Pad %d/%d",session,selected,total-#pads+1,total)
                    if visit(j,table.remove(pads,closest)) then reached+=1 end
                end
                if not valid(j) then break end
                if reached==0 then return "No pads reached. Try starting on the selected floor." end
                start.Text="WAITING   •   FLOOR "..selected
                local deadline=os.clock()+seconds
                repeat
                    local left=math.max(0,deadline-os.clock())
                    statusLine.Text=string.format("Reached %d/%d pads   •   Next session in %.1f s",reached,total,left)
                    task.wait(math.min(.1,left))
                until not valid(j) or os.clock()>=deadline
                if not valid(j) then break end
                local current=ownPlot()
                if not current or current.PlotModel~=j.model then return "Base changed. Collection stopped." end
                pads,msg=getPads(current,selected,root)
                if not pads then return msg end
            end
            return "Collection interrupted."
        end)
        if job~=j then return end
        cancel()
        statusLine.Text=ok and message or "Collection stopped due to a route error."
        recordEvent(statusLine.Text)
    end)
end
installFloorPicker()
local function sellRemote(plot)
    local bySlot=plot.AnimalsPrompts; if type(bySlot)~="table" then return nil end
    for _,entry in pairs(bySlot) do
        local prompts=type(entry)=="table" and entry.Prompts
        if type(prompts)=="table" then for _,p in pairs(prompts) do
            if type(p)=="table" and p.State=="Sell" and type(p.TargetCallback)=="function" then
                local ok,ups=pcall(getupvalues,p.TargetCallback)
                if ok and type(ups)=="table" then for _,u in ipairs(ups) do if typeof(u)=="Instance" and u:IsA("RemoteEvent") and u.Parent then return u end end end
            end
        end end
    end
    return nil
end
local function sellSlotId(plot,slot)
    local e=plot.AnimalsPrompts and plot.AnimalsPrompts[slot]; local prompts=type(e)=="table" and e.Prompts
    if type(prompts)=="table" then for _,p in pairs(prompts) do if type(p)=="table" and p.State=="Sell" and type(p.Index)=="number" then return p.Index end end end
    return nil
end
local function canSellEntry(e) return type(e)=="table" and type(e.Index)=="string" and e.Timer==nil and type(e.Machine)~="table" end
local function sellSlot(slot)
    if antiSellEnabled then return false,"ANTI-SELL IS ON — selling is blocked" end
    local plot=ownPlot(); if not plot then return false,"Your base is not loaded" end
    local list=plot.Channel:Get("AnimalList"); local entry=type(list)=="table" and list[slot]
    if not canSellEntry(entry) then return false,"That slot cannot be sold" end
    local id=sellSlotId(plot,slot); local remote=sellRemote(plot)
    if type(id)~="number" or not remote then return false,"Sell prompt is not ready" end
    local uuid=entry.UUID
    if type(uuid)=="string" and lockedBrainrots[uuid] then return false,"Brainrot is locked — unlock it before selling" end
    if type(uuid)=="string" and firedAt[uuid] and os.clock()-firedAt[uuid]<1.5 then return false,"Sell already sent" end
    if type(uuid)=="string" then firedAt[uuid]=os.clock() end
    local ok,err=pcall(function() remote:FireServer(id) end)
    if not ok then return false,tostring(err) end
    return true,entry.Index
end
local rows={}
local function clearRows() for _,r in pairs(rows) do if r.Parent then r:Destroy() end end; table.clear(rows) end
local function makeInventoryRow(slot)
    local row=Instance.new("Frame",inventory); row.Size=UDim2.new(1,-4,0,46); row.BackgroundColor3=Color3.fromRGB(38,31,51); row.BorderSizePixel=0; Instance.new("UICorner",row).CornerRadius=UDim.new(0,9)
    local edge=Instance.new("UIStroke",row); edge.Color=Color3.fromRGB(100,78,126); edge.Transparency=.72; edge.Thickness=1
    local image=Instance.new("ImageLabel",row); image.Name="BrainrotThumbnail"; image.Position=UDim2.fromOffset(6,5); image.Size=UDim2.fromOffset(36,36); image.BackgroundColor3=Color3.fromRGB(52,42,67); image.BorderSizePixel=0; image.ScaleType=Enum.ScaleType.Fit; Instance.new("UICorner",image).CornerRadius=UDim.new(0,7)
    local name=Instance.new("TextButton",row); name.Position=UDim2.fromOffset(49,4); name.Size=UDim2.new(1,-132,0,21); name.BackgroundTransparency=1; name.TextColor3=Color3.fromRGB(249,244,255); name.TextSize=12; name.Font=Enum.Font.GothamBlack; name.TextXAlignment=Enum.TextXAlignment.Left; name.AutoButtonColor=false
    local rate=Instance.new("TextLabel",row); rate.Position=UDim2.fromOffset(49,24); rate.Size=UDim2.new(1,-132,0,16); rate.BackgroundTransparency=1; rate.TextColor3=Color3.fromRGB(151,222,179); rate.TextSize=10; rate.Font=Enum.Font.GothamMedium; rate.TextXAlignment=Enum.TextXAlignment.Left
    local sell=Instance.new("TextButton",row); sell.Size=UDim2.fromOffset(66,29); sell.Position=UDim2.new(1,-73,.5,-14); sell.BackgroundColor3=Color3.fromRGB(45,139,91); sell.Text="SELL"; sell.TextColor3=Color3.new(1,1,1); sell.Font=Enum.Font.GothamBlack; sell.TextSize=11; sell.AutoButtonColor=false; Instance.new("UICorner",sell).CornerRadius=UDim.new(0,7)
    local locked=Instance.new("TextLabel",row); locked.Size=UDim2.fromOffset(66,29); locked.Position=sell.Position; locked.BackgroundColor3=Color3.fromRGB(91,63,129); locked.Text="LOCKED"; locked.TextColor3=Color3.fromRGB(244,229,255); locked.Font=Enum.Font.GothamBlack; locked.TextSize=10; locked.Visible=false; Instance.new("UICorner",locked).CornerRadius=UDim.new(0,7)
    local tip=Instance.new("TextButton",row); tip.Size=UDim2.fromOffset(112,22); tip.Position=UDim2.new(0,46,0,-22); tip.BackgroundColor3=Color3.fromRGB(76,49,105); tip.Text="LOCK BRAINROT"; tip.TextColor3=Color3.fromRGB(249,236,255); tip.TextSize=10; tip.Font=Enum.Font.GothamBlack; tip.Visible=false; tip.ZIndex=10; tip.AutoButtonColor=false; Instance.new("UICorner",tip).CornerRadius=UDim.new(0,6)
    name.MouseEnter:Connect(function() tip.Visible=true end); name.MouseLeave:Connect(function() tip.Visible=false end)
    local function toggleBrainrotLock()
        local plot=ownPlot(); local list=plot and plot.Channel:Get("AnimalList"); local e=type(list)=="table" and list[slot]; local uuid=type(e)=="table" and e.UUID
        if type(uuid)=="string" then lockedBrainrots[uuid]=not lockedBrainrots[uuid]; status.Text=lockedBrainrots[uuid] and "Brainrot locked — sell button removed" or "Brainrot unlocked" end
    end
    name.MouseButton1Click:Connect(toggleBrainrotLock); tip.MouseButton1Click:Connect(toggleBrainrotLock)
    sell.MouseButton1Click:Connect(function() local ok,result=sellSlot(slot); status.Text=ok and ("Sell sent: "..tostring(result)) or tostring(result) end)
    return {frame=row,image=image,name=name,rate=rate,sell=sell,locked=locked,tip=tip}
end
refreshInventory=function()
    dashboard.income="Unavailable"
    if not isTargetGame or not PlotController then return nil end
    local plot=ownPlot(); if not plot then clearRows(); status.Text="Waiting for your base..."; return nil end
    local list=plot.Channel:Get("AnimalList"); if type(list)~="table" then status.Text="No inventory data yet"; return plot end
    local alive,count,total,complete={},0,0,true
    for slot,e in pairs(list) do
        if canSellEntry(e) then
            alive[slot]=true; count+=1
            local r=rows[slot] or makeInventoryRow(slot); rows[slot]=r
            local info=AnimalData[e.Index]; local display=type(info)=="table" and info.DisplayName or e.Index
            r.name.Text=(e.Mutation and e.Mutation~="" and (tostring(e.Mutation).." ") or "")..tostring(display)
            updatePortrait(r,e.Index,tostring(display),info)
            local rate=generationOf(e.Index,e.Mutation,e.Traits)
            if rate then total+=rate else complete=false end
            r.rate.Text=formatRate(rate); r.frame.LayoutOrder=type(slot)=="number" and slot or count
            local available=sellSlotId(plot,slot)~=nil; local isLocked=antiSellEnabled or (type(e.UUID)=="string" and lockedBrainrots[e.UUID]==true)
            r.sell.Visible=available and not isLocked; r.sell.Active=available and not isLocked; r.locked.Visible=available and isLocked
            if antiSellEnabled then r.locked.Text="SAFE" elseif isLocked then r.locked.Text="LOCKED" end
        end
    end
    for slot,r in pairs(rows) do if not alive[slot] then r.frame:Destroy(); rows[slot]=nil end end
    dashboard.income=complete and (count>0 or next(list)==nil) and formatRate(total) or "Unavailable"
    if os.clock()>=statusUntil then status.Text=Player.DisplayName.."'s base  |  "..count.." brainrots" end
    return plot
end
local function snapshot(plot)
    local list=plot.Channel:Get("AnimalList"); if type(list)~="table" then return false end
    table.clear(seen); table.clear(arrivedAt)
    for _,e in pairs(list) do if type(e)=="table" and type(e.UUID)=="string" then seen[e.UUID]=true end end
    return true
end
local function sellMatching(plot,threshold,onlyNew)
    local list=plot.Channel:Get("AnimalList"); if type(list)~="table" then return 0 end
    local sent=0
    for slot,e in pairs(list) do
        if canSellEntry(e) and type(e.UUID)=="string" then
            local rate=generationOf(e.Index,e.Mutation,e.Traits); local under=type(rate)=="number" and rate<threshold; local isNew=seen[e.UUID]~=true
            if under and (not onlyNew or isNew) and sellSlotId(plot,slot)~=nil then
                local ok=sellSlot(slot)
                if ok then seen[e.UUID]=true; arrivedAt[e.UUID]=nil; sent+=1
                elseif onlyNew then
                    -- Keep retrying while the sell prompt/remote is unavailable.
                    arrivedAt[e.UUID]=arrivedAt[e.UUID] or os.clock()
                end
            elseif onlyNew and not isNew then
                seen[e.UUID]=true
            elseif onlyNew and isNew and not under then
                seen[e.UUID]=true
            end
        end
    end
    return sent
end
local function paintToggle(btn,on,onText,offText)
    btn.Text=on and onText or offText; btn.BackgroundColor3=on and Color3.fromRGB(135,45,200) or Color3.fromRGB(75,45,105)
end
AutoButton.MouseButton1Click:Connect(function()
    if antiSellEnabled then status.Text="ANTI-SELL is ON — turn it off before enabling Auto Sell"; return end
    if autoArmed then autoArmed=false; paintToggle(AutoButton,false,"AUTO SELL: ON","AUTO SELL: OFF"); paintToggle(collectAutoButton,false,"AUTO SELL: ON","AUTO SELL: OFF"); status.Text="Auto Sell disabled"; return end
    local threshold=parseThreshold(thresholdBox.Text); if not threshold then status.Text="Enter a threshold like 3m or 500k"; return end
    local plot=ownPlot(); if not plot or not snapshot(plot) then status.Text="Your base is not loaded"; return end
    trackedUid=plot.UID; autoArmed=true; paintToggle(AutoButton,true,"AUTO SELL: ON","AUTO SELL: OFF"); paintToggle(collectAutoButton,true,"AUTO SELL: ON","AUTO SELL: OFF"); status.Text="Auto Sell enabled: under "..formatRate(threshold)
end)
SellUnderButton.MouseButton1Click:Connect(function()
    if antiSellEnabled then status.Text="ANTI-SELL is ON — selling is blocked"; return end
    local threshold=parseThreshold(thresholdBox.Text); if not threshold then status.Text="Enter a threshold like 3m or 500k"; return end
    local plot=ownPlot(); if not plot then status.Text="Your base is not loaded"; return end
    local n=sellMatching(plot,threshold,false); status.Text="Sell requests sent: "..n
end)
local function setAnchored(value)
    local char=Player.Character; if not char then return end
    for _,part in ipairs(char:GetDescendants()) do if part:IsA("BasePart") then pcall(function() part.Anchored=value end) end end
end
AnchoredButton.MouseButton1Click:Connect(function()
    anchored=not anchored
    setAnchored(anchored)
    paintToggle(collectAnchorButton,anchored,"ANCHOR CHARACTER: ON","ANCHOR CHARACTER: OFF")
    paintToggle(AnchoredButton,anchored,"ANCHOR CHARACTER: ON","ANCHOR CHARACTER: OFF")
    traitStatus.Text=anchored and "●  Status: anchored in place" or "●  Status: free to move"; traitStatus.TextColor3=anchored and Color3.fromRGB(205,165,255) or Color3.fromRGB(165,215,180)
end)
Player.CharacterAdded:Connect(function(char)
    if anchored then task.wait(.2); for _,p in ipairs(char:GetDescendants()) do if p:IsA("BasePart") then pcall(function() p.Anchored=true end) end end end
end)
collectAutoButton.MouseButton1Click:Connect(function()
    if antiSellEnabled then collectStatus.Text="Turn ANTI-SELL off before enabling Auto Sell"; return end
    if autoArmed then autoArmed=false; paintToggle(AutoButton,false,"AUTO SELL: ON","AUTO SELL: OFF"); paintToggle(collectAutoButton,false,"AUTO SELL: ON","AUTO SELL: OFF"); collectStatus.Text="Auto Sell disabled"; return end
    local threshold=parseThreshold(collectThresholdBox.Text); if not threshold then collectStatus.Text="Enter a threshold like 3m or 500k"; return end
    local plot=ownPlot(); if not plot or not snapshot(plot) then collectStatus.Text="Your base is not loaded"; return end
    thresholdBox.Text=collectThresholdBox.Text; trackedUid=plot.UID; autoArmed=true
    paintToggle(AutoButton,true,"AUTO SELL: ON","AUTO SELL: OFF"); paintToggle(collectAutoButton,true,"AUTO SELL: ON","AUTO SELL: OFF")
    collectStatus.Text="Auto Sell enabled — watching for new brainrots"
end)
collectSellUnderButton.MouseButton1Click:Connect(function()
    if antiSellEnabled then collectStatus.Text="ANTI-SELL is ON — selling is blocked"; return end
    local threshold=parseThreshold(collectThresholdBox.Text); if not threshold then collectStatus.Text="Enter a threshold like 3m or 500k"; return end
    local plot=ownPlot(); if not plot then collectStatus.Text="Your base is not loaded"; return end
    thresholdBox.Text=collectThresholdBox.Text
    local n=sellMatching(plot,threshold,false); collectStatus.Text="Sell requests sent: "..n
end)
collectAnchorButton.MouseButton1Click:Connect(function()
    anchored=not anchored; setAnchored(anchored)
    paintToggle(AnchoredButton,anchored,"ANCHOR CHARACTER: ON","ANCHOR CHARACTER: OFF")
    paintToggle(collectAnchorButton,anchored,"ANCHOR CHARACTER: ON","ANCHOR CHARACTER: OFF")
    collectStatus.Text=anchored and "Character anchored" or "Character unanchored"
end)
-- Character tools are session-only and start disabled.
do
    local function installCharacterTools()
        local _,rag=traitCard(TraitPage,"ANTI-RAGDOLL","Resists pushes, launches and ragdolls. Pauses while seated.","ANTI-RAGDOLL: OFF","↑",3)
        local _,idle=traitCard(TraitPage,"ANTI-AFK","Sends a simulated right-click when Roblox reports inactivity.","ANTI-AFK: OFF","◷",4)
        local recover,keepActive=false,false
        local function listen(signal,callback)
            local connection=signal:Connect(callback)
            table.insert(mainConnections,connection)
            return connection
        end
        local types=Enum.HumanoidStateType
        local blocked={types.Ragdoll,types.FallingDown,types.PlatformStanding}
        local active,previousY
        local saved={}
        restoreRagdoll=function()
            if not active then return end
            for state,value in pairs(saved) do
                pcall(function() active:SetStateEnabled(state,value) end)
            end
            table.clear(saved)
            active,previousY=nil,nil
        end
        local function protect()
            if not running or not recover then return end
            local char=Player.Character
            local hum=char and char:FindFirstChildOfClass("Humanoid")
            local root=char and char:FindFirstChild("HumanoidRootPart")
            if not hum or not root or hum.Health<=0 or hum.SeatPart or hum.Sit or anchored or root.Anchored then
                restoreRagdoll()
                return
            end
            if active~=hum then
                restoreRagdoll()
                active=hum
                for _,state in ipairs(blocked) do saved[state]=hum:GetStateEnabled(state) end
            end
            local state=hum:GetState()
            local down=hum.PlatformStand or state==types.Physics
            for _,kind in ipairs(blocked) do
                if state==kind then down=true end
                if hum:GetStateEnabled(kind) then hum:SetStateEnabled(kind,false) end
            end
            local v=root.AssemblyLinearVelocity
            local flat=Vector3.new(v.X,0,v.Z)
            local jump=hum.UseJumpPower and hum.JumpPower or math.sqrt(2*workspace.Gravity*hum.JumpHeight)
            -- Keep the component the player requested, without adding speed.
            local input=hum.MoveDirection
            local direction=Vector3.new(input.X,0,input.Z)
            local allowed=Vector3.zero
            if direction.Magnitude>.01 then
                local axis=direction.Unit
                local cap=math.max(0,hum.WalkSpeed)*math.min(1,direction.Magnitude)
                allowed=axis*math.clamp(flat:Dot(axis),0,cap)
            end
            local excess=(flat-allowed).Magnitude
            local pushed=excess>(direction.Magnitude>.01 and 3 or .5)
            local jumping=hum.Jump or state==types.Jumping
            local y=v.Y
            if down then
                y=math.min(0,y)
            elseif jumping then
                y=math.min(y,jump+2)
            elseif previousY and y>math.max(0,previousY)+6 then
                -- Cancel new upward impulses without cancelling an existing jump.
                y=math.max(0,previousY)
            elseif y>jump+5 then
                y=0
            end
            if down or pushed or y~=v.Y then
                local horizontal=(down or pushed) and allowed or flat
                root.AssemblyLinearVelocity=Vector3.new(horizontal.X,y,horizontal.Z)
                if down or excess>6 or y~=v.Y then root.AssemblyAngularVelocity=Vector3.zero end
            end
            previousY=y
            if down then
                if hum.PlatformStand then hum.PlatformStand=false end
                hum:ChangeState(types.GettingUp)
            end
        end
        rag.Activated:Connect(function()
            recover=not recover
            if recover then protect() else restoreRagdoll() end
            paintToggle(rag,recover,"ANTI-RAGDOLL: ON","ANTI-RAGDOLL: OFF")
        end)
        idle.Activated:Connect(function()
            keepActive=not keepActive
            paintToggle(idle,keepActive,"ANTI-AFK: ON","ANTI-AFK: OFF")
        end)
        local before=listen(RunService.PreSimulation,protect)
        local after=listen(RunService.PostSimulation,protect)
        local idleConnection=listen(Player.Idled,function()
            if not running or not keepActive then return end
            local ok,err=pcall(function()
                local virtualUser=game:GetService("VirtualUser")
                virtualUser:CaptureController()
                virtualUser:ClickButton2(Vector2.new(0,0))
            end)
            if not ok then
                keepActive=false
                paintToggle(idle,false,"","ANTI-AFK: UNAVAILABLE")
                warn("Anti-AFK unavailable",err)
            end
        end)
        ScreenGui.Destroying:Connect(function()
            recover=false
            before:Disconnect()
            after:Disconnect()
            restoreRagdoll()
            idleConnection:Disconnect()
        end)
    end
    installCharacterTools()
end

AntiDieButton.MouseButton1Click:Connect(function()
    antiDieEnabled=not antiDieEnabled
    paintToggle(AntiDieButton,antiDieEnabled,"ANTI-DIE: ON","ANTI-DIE: OFF")
    status.Text=antiDieEnabled and "Anti-Die enabled (client-side attempt)" or "Anti-Die disabled"
end)
task.spawn(function()
    while running do
        if antiDieEnabled then
            local char=Player.Character
            local hum=char and char:FindFirstChildOfClass("Humanoid")
            if hum then pcall(function() if hum.Health>0 and hum.Health<hum.MaxHealth then hum.Health=hum.MaxHealth end end) end
        end
        task.wait(.12)
    end
end)

--// MONEY ALERT NOTIFICATION
local toast=Instance.new("Frame",ScreenGui)
toast.Name="MoneyWarningToast"
toast.AnchorPoint=Vector2.new(.5,0)
toast.Position=UDim2.new(.5,0,0,-150)
toast.Size=UDim2.fromOffset(540,142)
toast.BackgroundColor3=Color3.fromRGB(31,18,46)
toast.BackgroundTransparency=.03
toast.BorderSizePixel=0
toast.Visible=false
toast.ZIndex=20
Instance.new("UICorner",toast).CornerRadius=UDim.new(0,13)
local toastStroke=Instance.new("UIStroke",toast)
toastStroke.Color=Color3.fromRGB(185,105,255)
toastStroke.Thickness=2

local toastTitle=Instance.new("TextLabel",toast)
toastTitle.BackgroundTransparency=1
toastTitle.Position=UDim2.fromOffset(18,9)
toastTitle.Size=UDim2.new(1,-76,0,27)
toastTitle.Text="⚠  MONEY LOW"
toastTitle.TextColor3=Color3.fromRGB(255,225,255)
toastTitle.TextSize=25
toastTitle.Font=Enum.Font.GothamBlack
toastTitle.TextXAlignment=Enum.TextXAlignment.Left
toastTitle.ZIndex=21

local toastText=Instance.new("TextLabel",toast)
toastText.BackgroundTransparency=1
toastText.Position=UDim2.fromOffset(18,39)
toastText.Size=UDim2.new(1,-36,0,30)
toastText.TextColor3=Color3.fromRGB(245,230,255)
toastText.TextSize=19
toastText.Font=Enum.Font.GothamMedium
toastText.TextWrapped=true
toastText.TextXAlignment=Enum.TextXAlignment.Left
toastText.ZIndex=21

local countdownText=Instance.new("TextLabel",toast)
countdownText.BackgroundTransparency=1
countdownText.Position=UDim2.new(0,18,1,-27)
countdownText.Size=UDim2.new(1,-36,0,18)
countdownText.TextColor3=Color3.fromRGB(194,157,225)
countdownText.TextSize=14
countdownText.Font=Enum.Font.Gotham
countdownText.TextXAlignment=Enum.TextXAlignment.Left
countdownText.ZIndex=21

local closeToast=Instance.new("TextButton",toast)
closeToast.Name="CloseWarning"
closeToast.AnchorPoint=Vector2.new(1,0)
closeToast.Position=UDim2.new(1,-9,0,8)
closeToast.Size=UDim2.fromOffset(29,29)
closeToast.BackgroundColor3=Color3.fromRGB(104,48,145)
closeToast.BorderSizePixel=0
closeToast.Text="×"
closeToast.TextColor3=Color3.fromRGB(255,255,255)
closeToast.TextSize=24
closeToast.Font=Enum.Font.GothamBlack
closeToast.ZIndex=22
Instance.new("UICorner",closeToast).CornerRadius=UDim.new(0,7)

local toastSound=Instance.new("Sound")
toastSound.Name="MoneyAlertSound"
toastSound.SoundId="rbxassetid://6026984224"
toastSound.Volume=1.5
toastSound.Parent=SoundService
task.spawn(function() pcall(function() ContentProvider:PreloadAsync({toastSound}) end) end)

local toastBusy=false
local toastToken=0
local function dismissMoneyWarning()
    toastToken+=1
    toastBusy=false
    if toast and toast.Parent then
        local tw=TweenService:Create(toast,TweenInfo.new(.18,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{
            Position=UDim2.new(.5,0,0,-150)
        })
        tw:Play()
        tw.Completed:Connect(function()
            if toast and toast.Parent and not toastBusy then toast.Visible=false end
        end)
    end
end
closeToast.MouseButton1Click:Connect(dismissMoneyWarning)

local function showMoneyWarning(balance,threshold)
    recordEvent("Low balance • "..dashboard.cash)
    if toastBusy or not ScreenGui.Parent then return end
    toastBusy=true
    toastToken+=1
    local thisToken=toastToken
    toastText.Text=formatRate(balance):gsub("/s$","").." remaining  •  Alert limit "..formatRate(threshold):gsub("/s$","")
    countdownText.Text="Closing in 10 seconds"
    toast.Visible=true
    toast.Position=UDim2.new(.5,0,0,-150)
    pcall(function()
        toastSound:Stop()
        SoundService:PlayLocalSound(toastSound)
    end)
    TweenService:Create(toast,TweenInfo.new(.3,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{
        Position=UDim2.new(.5,0,0,18)
    }):Play()

    task.spawn(function()
        for seconds=10,1,-1 do
            if thisToken~=toastToken or not toastBusy or not toast.Parent then return end
            countdownText.Text="Closing in "..seconds.." second"..(seconds==1 and "" or "s").."  •  Click × to dismiss"
            task.wait(1)
        end
        if thisToken==toastToken and toastBusy and toast.Parent then
            toastBusy=false
            local tw=TweenService:Create(toast,TweenInfo.new(.25,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{
                Position=UDim2.new(.5,0,0,-150)
            })
            tw:Play()
            tw.Completed:Wait()
            if thisToken==toastToken and toast.Parent then toast.Visible=false end
        end
    end)
end
local function readPlayerMoney()
    -- Try common cash/stat containers used by Roblox experiences, including attributes.
    for _,containerName in ipairs({"leaderstats","Data","data","Stats","stats"}) do
        local container=Player:FindFirstChild(containerName)
        if container then
            for _,valueName in ipairs({"Money","Cash","Coins","Currency"}) do
                local v=container:FindFirstChild(valueName,true)
                if v and (v:IsA("NumberValue") or v:IsA("IntValue") or v:IsA("StringValue")) then
                    local n=tonumber(v.Value); if n then return n end
                end
            end
        end
    end
    for _,valueName in ipairs({"Money","Cash","Coins","Currency"}) do
        local attr=Player:GetAttribute(valueName); local n=tonumber(attr); if n then return n end
        local v=Player:FindFirstChild(valueName)
        if v and v:IsA("ValueBase") then local value=tonumber(v.Value); if value then return value end end
    end
    return nil
end
moneyToggle.MouseButton1Click:Connect(function()
    if moneyAlertActive then
        moneyAlertActive=false; moneyWasBelow=false
        paintToggle(moneyToggle,false,"MONEY ALERT: ON","MONEY ALERT: OFF")
        moneyStatus.Text="Money alert disabled"; return
    end
    local threshold=parseThreshold(moneyThresholdBox.Text)
    if not threshold then moneyStatus.Text="Enter a valid amount, e.g. 500k or 2m"; return end
    moneyAlertThreshold=threshold; moneyAlertActive=true; moneyWasBelow=false
    paintToggle(moneyToggle,true,"MONEY ALERT: ON","MONEY ALERT: OFF")
    moneyStatus.Text="Alert enabled below "..formatRate(threshold):gsub("/s$","")
end)
task.spawn(function()
    while running do
        if moneyAlertActive then
            local balance=readPlayerMoney()
            dashboard.cash=balance and formatRate(balance):gsub("/s$","") or "Unavailable"
            if balance then
                moneyCurrentLabel.Text="Current money: "..formatRate(balance):gsub("/s$","")
                local below=balance<moneyAlertThreshold
                if below and not moneyWasBelow then showMoneyWarning(balance,moneyAlertThreshold) end
                moneyWasBelow=below
            else
                moneyCurrentLabel.Text="Current money: stat not found"
            end
        else
            local balance=readPlayerMoney()
            dashboard.cash=balance and formatRate(balance):gsub("/s$","") or "Unavailable"
            moneyCurrentLabel.Text=balance and ("Current money: "..formatRate(balance):gsub("/s$","")) or "Current money: checking..."
        end
        task.wait(.5)
    end
end)

-- Catalog-backed carpet list. Show nearby movement even with Auto Buy off.
local function installCarpet()
    local byName,tiers,selected={},{},{}
    local function cleanName(s)
        return tostring(s or ""):gsub("<[^>]+>",""):gsub("^%s+",""):gsub("%s+$",""):gsub("%s+"," "):lower()
    end
    local function addName(name,entry)
        local key=cleanName(name)
        if key=="" then return end
        if byName[key]==nil then byName[key]=entry
        elseif byName[key]~=entry then byName[key]=false end
    end
    for id,data in pairs(AnimalData or {}) do
        if type(data)=="table" then
            local rarity=data.Rarity
            if type(rarity)=="table" then rarity=rarity.Name end
            if type(rarity)=="string" and cleanName(rarity)~="" then
                local key=cleanName(rarity)
                tiers[key]=rarity
                local info={name=tostring(data.DisplayName or id),tier=key}
                addName(id,info)
                addName(info.name,info)
            end
        end
    end
    local order={}
    for key in pairs(tiers) do table.insert(order,key) end
    table.sort(order)
    local buttons={}
    local function update()
        local names={}
        for _,key in ipairs(order) do
            local b=buttons[key]
            if selected[key] then table.insert(names,tiers[key]) end
            b.Text=(selected[key] and "✓  " or "")..tiers[key]
            b.BackgroundColor3=selected[key] and Color3.fromRGB(24,116,87) or Color3.fromRGB(56,45,78)
        end
        local summary=#names==0 and "Choose rarities" or table.concat(names,", ")
        if #summary>33 then summary=#names.." rarities selected" end
        for _,b in ipairs({rarityButton,collectRarity}) do b.Text="RARITY   •   "..summary.."   ▾" end
        for _,b in ipairs({AutoBuyButton,collectAutoBuyButton}) do
            paintToggle(b,autoBuyActive,"AUTO BUY: ON","AUTO BUY: OFF")
        end
    end
    local picker=Instance.new("Frame",Pages)
    picker.Size=UDim2.fromScale(1,1)
    picker.ZIndex=10
    picker.Active=true
    picker.Visible=false
    picker.BackgroundColor3=Color3.fromRGB(26,21,37)
    picker.BorderSizePixel=0
    Instance.new("UICorner",picker).CornerRadius=UDim.new(0,12)
    local heading=label(picker,"BUY ONLY SELECTED RARITIES",26)
    heading.Position=UDim2.fromOffset(12,6)
    local note=label(picker,"Exact matches only. Changing the filter stops Auto Buy.",26)
    note.TextSize=11
    note.Position=UDim2.fromOffset(12,31)
    local choices=Instance.new("ScrollingFrame",picker)
    choices.Position=UDim2.fromOffset(10,62)
    choices.Size=UDim2.new(1,-20,1,-119)
    choices.BackgroundTransparency=1
    choices.BorderSizePixel=0
    choices.ScrollBarThickness=3
    choices.CanvasSize=UDim2.fromOffset(0,math.ceil(#order/2)*40)
    for i,key in ipairs(order) do
        local b=button(choices,tiers[key],Color3.fromRGB(56,45,78),34)
        b.Size=UDim2.new(.5,-7,0,34)
        b.Position=UDim2.new((i-1)%2*.5,0,0,math.floor((i-1)/2)*40)
        buttons[key]=b
        b.Activated:Connect(function()
            autoBuyActive=false
            selected[key]=not selected[key] or nil
            update()
        end)
    end
    if #order==0 then note.Text="No rarity data available. Auto Buy is disabled." end
    local clear=button(picker,"CLEAR",Color3.fromRGB(101,49,68),36)
    clear.Size=UDim2.new(.5,-15,0,36)
    clear.Position=UDim2.new(0,10,1,-46)
    clear.Activated:Connect(function() autoBuyActive=false table.clear(selected) update() end)
    local done=button(picker,"DONE",Color3.fromRGB(29,119,87),36)
    done.Size=clear.Size
    done.Position=UDim2.new(.5,5,1,-46)
    done.Activated:Connect(function() picker.Visible=false end)
    for _,b in ipairs({rarityButton,collectRarity}) do
        b.Activated:Connect(function() picker.Visible=true end)
    end
    for _,page in ipairs({BuyPage,CollectPage,Pages}) do
        page:GetPropertyChangedSignal("Visible"):Connect(function() picker.Visible=false end)
    end
    local resetAttempts
    local function toggle()
        if not next(selected) then
            picker.Visible=true
            return
        end
        autoBuyActive=not autoBuyActive
        if resetAttempts then resetAttempts() end
        update()
        recordEvent(autoBuyActive and "Auto Buy enabled for selected rarities" or "Auto Buy stopped")
    end
    AutoBuyButton.Activated:Connect(toggle)
    collectAutoBuyButton.Activated:Connect(toggle)
    saveRarities=function()
        local keys={}
        for key in pairs(selected) do table.insert(keys,key) end
        return keys
    end
    loadRarities=function(keys)
        autoBuyActive=false
        table.clear(selected)
        if type(keys)=="table" then
            for _,key in ipairs(keys) do if tiers[key] then selected[key]=true end end
        end
        update()
    end
    update()
    if not isTargetGame or #order==0 then
        hint.Text="Rarity data unavailable. Auto Buy stays off."
        return
    end

    local tracked,shown={},{}
    local holding
    local function release()
        local h=holding
        holding=nil
        if h then pcall(function() h.prompt:InputHoldEnd() end) end
    end
    ScreenGui.Destroying:Connect(release)
    resetAttempts=function()
        release()
        for _,state in pairs(tracked) do
            if not state.triggered then state.tried=false end
        end
    end
    local service=game:GetService("ProximityPromptService")
    local function track(p)
        if p:IsA("ProximityPrompt") and not tracked[p] then tracked[p]={} end
    end
    local function listen(signal,fn)
        table.insert(mainConnections,signal:Connect(fn))
    end
    listen(Workspace.DescendantAdded,track)
    listen(Workspace.DescendantRemoving,function(p) tracked[p]=nil shown[p]=nil end)
    listen(service.PromptShown,function(p) track(p) shown[p]=true end)
    listen(service.PromptHidden,function(p)
        shown[p]=nil
        if holding and holding.prompt==p then release() end
    end)
    for _,p in ipairs(Workspace:GetDescendants()) do track(p) end
    local function identify(p)
        if not p.Enabled or not p.Parent then return end
        local action=cleanName(p.ActionText)
        if not (action:match("^buy%f[%A]") or action:match("^purchase%f[%A]")) then return end
        local title=cleanName(p.ObjectText)
        local info=byName[title] or byName[(title:gsub("%s*[%(%[]?%$[%d%.,%a]+[%]%)]?%s*$",""))]
        local reason="Name or rarity not recognized"
        local model,rarity
        local node=p
        while node and node~=Workspace do
            if node.Name=="AnimalPodiums" or node.Name=="Plots" then return end
            local id=node:GetAttribute("Index") or node:GetAttribute("AnimalIndex")
            local candidate=id and byName[cleanName(id)]
            if id and not candidate and type(id)=="string" and not tonumber(id) then return nil,"Unknown catalog ID" end
            if node:IsA("Model") then
                model=model or node
                candidate=candidate or byName[cleanName(node.Name)]
            end
            if candidate then
                if info and info~=candidate then return nil,"Conflicting names" end
                info=candidate
            end
            local tier=node:GetAttribute("Rarity")
            if tier then
                local value=cleanName(tier)
                if rarity and rarity~=value then return nil,"Conflicting rarities" end
                rarity=value
            end
            node=node.Parent
        end
        if not info then return nil,reason end
        if rarity and rarity~=info.tier then return nil,"Rarity mismatch" end
        local obj=p.Parent
        local pos
        if obj:IsA("Attachment") then pos=obj.WorldPosition
        elseif obj:IsA("BasePart") then pos=obj.Position
        elseif model then pos=model:GetPivot().Position else return nil,"Missing position" end
        return info,pos,model
    end
    listen(service.PromptTriggered,function(p,who)
        local h=holding
        if h and h.prompt==p and (not who or who==Player) then
            h.state.triggered=true
            recordEvent("Buy prompt triggered • "..h.info.name.." (purchase unconfirmed)")
        end
    end)
    local function eligible(h)
        if not running or not autoBuyActive or not selected[h.info.tier] or not shown[h.prompt]
            or tracked[h.prompt]~=h.state then return false end
        local char=Player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not root then return false end
        local info,pos,model=identify(h.prompt)
        return info==h.info and model==h.model and (root.Position-pos).Magnitude<=h.prompt.MaxActivationDistance
    end
    local function attempt(h)
        if holding or not eligible(h) then return end
        holding=h
        local state=h.state
        state.tried=true
        task.spawn(function()
            local ok=pcall(function()
                if holding~=h or not eligible(h) then return end
                local prompt=h.prompt
                prompt.HoldDuration = 0
                local deadline=os.clock()+prompt.HoldDuration+.15
                prompt:InputHoldBegin()
                repeat
                    task.wait(.03)
                    if holding~=h or state.triggered or not eligible(h) then break end
                until os.clock()>=deadline
            end)
            if holding==h then release() end
            if running and not state.triggered then
                recordEvent((ok and "Buy not confirmed • " or "Buy input failed • ")..h.info.name)
            end
        end)
    end
    local function scan()
        local char=Player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not root then hint.Text="Waiting for your character." return end
        local walking={}
        local now=os.clock()
        local visible=Main.Visible and Pages.Visible and BuyPage.Visible
        if not visible and not autoBuyActive then return end
        local nearest,best=nil,math.huge
        local warning
        for prompt,state in pairs(tracked) do
            local info,pos,model=identify(prompt)
            if not info then
                state.last=nil
                if state.model and state.model.Parent then
                    if not prompt.Enabled or not pos then
                        state.tried,state.triggered=false,false
                    end
                end
                if shown[prompt] and pos then warning=pos end
            else
                if state.info~=info or state.model~=model then
                    state.info,state.model,state.last,state.tried,state.triggered,state.moved=info,model,nil,false,false,nil
                end
                local prev=state.last
                state.last=pos
                local d=prev and (pos-prev) or Vector3.new()
                local distance=(root.Position-pos).Magnitude
                local movement=d.X*d.X+d.Z*d.Z
                if movement>.04 and movement<225 then state.moved=now end
                local moving=state.moved and now-state.moved<.8
                if moving or shown[prompt] then
                    local reason
                    if not selected[info.tier] then reason="Skipped"
                    elseif state.triggered then reason="Prompt triggered"
                    elseif holding and holding.prompt==prompt then reason="Holding Buy"
                    elseif state.tried then reason="Unconfirmed"
                    elseif not moving then reason="Waiting for movement"
                    elseif not autoBuyActive then reason="Auto Buy off"
                    elseif distance>prompt.MaxActivationDistance then reason="Out of range"
                    elseif not shown[prompt] then reason="Waiting for Buy prompt"
                    else
                        reason="Ready"
                        if distance<best then
                            best=distance
                            nearest={prompt=prompt,state=state,info=info,model=model}
                        end
                    end
                    if visible then
                        table.insert(walking,{distance=distance,text=info.name.."  •  "..tiers[info.tier].."  /  "..reason})
                    end
                end
            end
        end
        if nearest and not holding then attempt(nearest) end
        if visible then
            table.sort(walking,function(a,b) return a.distance<b.distance end)
            local lines={}
            if warning then table.insert(lines,"Skipped • "..warning) end
            for _,item in ipairs(walking) do table.insert(lines,item.text) end
            hint.Text=#lines>0 and table.concat(lines,"\n") or "No Buy prompts detected. Stand near the carpet."
        end
    end
    task.spawn(function()
        while running do
            local ok=pcall(scan)
            if not ok then
                autoBuyActive=false
                update()
                hint.Text="Could not read carpet prompts. Auto Buy stopped."
                recordEvent(hint.Text)
                task.wait(1)
            end
            task.wait(.25)
        end
    end)
end
installCarpet()

--// Refresh inventory + auto sell
 task.spawn(function()
    while running do
        local plot=refreshInventory()
        if autoArmed and plot then
            if plot.UID~=trackedUid then snapshot(plot); trackedUid=plot.UID; status.Text="Auto Sell re-armed on your base" end
            local threshold=parseThreshold(thresholdBox.Text)
            if threshold then local n=sellMatching(plot,threshold,true); if n>0 then status.Text="Auto sold "..n.." brainrot(s)" end
            else status.Text="Auto Sell paused: invalid threshold" end
        end
        task.wait(.2)
    end
end)


end
buildPages()
table.insert(mainConnections,RunService.RenderStepped:Connect(function()
    if fovMode=="FLEX" then local cam=getCamera(); if cam then FOVDisplay.Text="FOV: "..math.floor(cam.FieldOfView+.5).."  |  FLEX" end end
end))

local StatsHud=Instance.new("TextLabel")
StatsHud.Name="CookiePanelPerformance"; StatsHud.AnchorPoint=Vector2.new(1,0); StatsHud.Position=UDim2.new(1,-14,0,12); StatsHud.Size=UDim2.fromOffset(154,34); StatsHud.BackgroundColor3=Color3.fromRGB(18,15,29); StatsHud.BackgroundTransparency=.12; StatsHud.TextColor3=Color3.fromRGB(255,248,255); StatsHud.TextStrokeTransparency=.65; StatsHud.Font=Enum.Font.GothamBlack; StatsHud.TextSize=13; StatsHud.Text="FPS --  |  -- ms"; StatsHud.ZIndex=100; Instance.new("UICorner",StatsHud).CornerRadius=UDim.new(0,9); local statStroke=Instance.new("UIStroke",StatsHud); statStroke.Color=Color3.fromRGB(105,220,170); statStroke.Thickness=1.4
local parent=PlayerGui
pcall(function() local hui=gethui(); if typeof(hui)=="Instance" then parent=hui end end)
ScreenGui.Parent=parent

StatsHud.Parent=ScreenGui
local function installInterface()
local function menuButton(parent,text,color,height)
    local b=Instance.new("TextButton",parent); b.Size=UDim2.new(1,0,0,height or 37); b.BackgroundColor3=color; b.BorderSizePixel=0; b.Text=""; b.TextColor3=Color3.fromRGB(250,246,255); b.TextSize=13; b.Font=Enum.Font.GothamBlack; b.AutoButtonColor=false
    Instance.new("UICorner",b).CornerRadius=UDim.new(0,9)
    local edge=Instance.new("UIStroke",b); edge.Color=Color3.fromRGB(235,211,255); edge.Transparency=.18; edge.Thickness=1.35
    local grad=Instance.new("UIGradient",b); grad.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,color:Lerp(Color3.fromRGB(255,255,255),.42)),ColorSequenceKeypoint.new(.48,color:Lerp(Color3.fromRGB(212,174,255),.18)),ColorSequenceKeypoint.new(1,color:Lerp(Color3.fromRGB(35,18,70),.22))}); grad.Rotation=90
    b.MouseEnter:Connect(function() TweenService:Create(b,TweenInfo.new(.13),{BackgroundColor3=color:Lerp(Color3.new(1,1,1),.24)}):Play(); TweenService:Create(edge,TweenInfo.new(.13),{Transparency=0,Thickness=1.9}):Play() end)
    b.MouseLeave:Connect(function() TweenService:Create(b,TweenInfo.new(.13),{BackgroundColor3=color}):Play(); TweenService:Create(edge,TweenInfo.new(.13),{Transparency=.18,Thickness=1.35}):Play() end)
    edge.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
    local caption=label(b,text,height)
    caption.Name="Caption"
    caption.Size=UDim2.fromScale(1,1)
    caption.TextXAlignment=Enum.TextXAlignment.Center
    caption.TextSize=13
    return b
end
local homeTab=newTabButton("HOME")
local home=Instance.new("ScrollingFrame",Pages)
home.Size=UDim2.fromScale(1,1)
home.BorderSizePixel=0
home.BackgroundTransparency=1
home.CanvasSize=UDim2.new()
home.AutomaticCanvasSize=Enum.AutomaticSize.Y
home.ScrollBarThickness=3
vertical(home,7)
local tabs={homeTab,AntiTab,BuyTab,MoneyTab,TraitTab,CollectTab,ConfigTab}

local pages={home,AntiPage,BuyPage,MoneyPage,TraitPage,CollectPage,ConfigPage}
tabLayout.SortOrder=Enum.SortOrder.LayoutOrder
for i,b in ipairs(tabs) do b.LayoutOrder=i end
local perf,config=AntiPage,ConfigPage
local UIS,Run,player=UserInputService,RunService,Player
local C=Color3.fromHex
-- Name, accent, surface, motif, emblem
local themes={
    {"Xmas","A8F4EA","164552","snow","🎅"},
    {"Backrooms","F7CD61","57421B","dust","00"},
    {"Underwater","57F3EF","075373","reef","🐠"},
    {"Cherry Blossom","FFA5CC","632944","petal","🌸"},
    {"Northern Lights","72FFBB","224673","stars","✦"},
    {"Solar Flare","FFB659","762D27","ember","☀"},
    {"Cyberpunk","ED84FF","472A82","rain","⚡"},
    {"Moonlit Garden","B9E886","26463C","dust","☾"},
    {"Deep Space","91A9FF","272063","stars","🪐"},
    {"Candy Cloud","FF9BDB","633882","stars","🍬"},
    {"Violet","C699FF","402158","stars","✦"},
    {"Mint","69EABD","13443E","dust","✧"},
    {"Ice","87CAFF","1B395D","snow","❄"},
    {"Sunset","FF967A","602539","ember","☀"},
    {"Cookie Dough","FFCE8B","5E372B","dust","🍪"},
    {"Custom","F477CA","292334","stars","✦"}
}
local custom=#themes
local active,theme,compact,snow=1,custom-1,false,true
local favorites,opacity={},0
local function nextTheme()
    for step=1,#themes-1 do
        local i=(theme+step-1)%#themes+1
        if not next(favorites) or favorites[themes[i][1]] then return i end
    end
    return theme%#themes+1
end
local keys={Enum.KeyCode.H,Enum.KeyCode.Y,Enum.KeyCode.M}
local waiting,unloading,stopped=nil,false,false
local controls,connections={},{}
local function connect(signal,fn)
    table.insert(connections,signal:Connect(fn))
end
local function clean()
    if stopped then return end
    stopped=true
    for _,c in ipairs(connections) do c:Disconnect() end

end
ScreenGui.Destroying:Connect(clean)
-- Decorative siblings stay behind the page controls and never capture input.
local function atmosphere()
    local function layer(parent,pos,size)
        local v=Instance.new("Frame",parent)
        v.Position=pos
        v.Size=size
        v.BackgroundTransparency=1
        v.Active=false
        v.Interactable=false
        v.ClipsDescendants=true
        v.ZIndex=1
        return v
    end
    local back=layer(Main,UDim2.fromOffset(0,46),UDim2.new(1,0,1,-46))
    local strip=layer(TopBar,UDim2.fromOffset(258,2),UDim2.fromOffset(122,42))
    TopBar.ZIndex=3
    Tabs.ZIndex=2
    Pages.ZIndex=2
    local particles={}
    local mode,clock,acc=nil,0,0
    local rng=Random.new(297)
    local function dot(parent,x,y,w,h,color)
        local f=Instance.new("Frame",parent)
        f.AnchorPoint=Vector2.new(.5,.5)
        f.Position=UDim2.fromOffset(x,y)
        f.Size=UDim2.fromOffset(w,h)
        f.BackgroundColor3=color
        f.BorderSizePixel=0
        f.Active=false
        Instance.new("UICorner",f).CornerRadius=UDim.new(.5,0)
        return f
    end
    local function fish(parent,n,bright)
        local f=Instance.new("CanvasGroup",parent)
        f.Size=UDim2.fromOffset(36,22)
        f.BackgroundTransparency=1
        f.GroupTransparency=bright and .05 or .54
        f.Interactable=false
        local colors={"FF985C","54E7EF","FFD474","FF8298"}
        local c=C(colors[(n-1)%4+1])
        local tail=dot(f,29,11,8,13,c)
        tail.Rotation=26
        dot(f,15,8,9,10,c:Lerp(C("FFFFFF"),.3))
        dot(f,15,11,24,14,c)
        dot(f,14,11,4,13,C("FFF6DB"))
        dot(f,20,11,2,10,C("FFF6DB"))
        dot(f,8,10,4,4,C("102040"))
        return f,tail
    end
    local function populate(parent,bright,count)
        for i=1,count do
            local v,tail
            local swimming=mode=="reef" and i<=(bright and 2 or 5)
            if swimming then
                v,tail=fish(parent,i,bright)
            else
                local size=rng:NextInteger(8,bright and 16 or 19)
                v=Instance.new("TextLabel",parent)
                v.Size=UDim2.fromOffset(22,22)
                v.BackgroundTransparency=1
                v.Font=Enum.Font.GothamBold
                v.TextSize=size
                v.Text=({snow=i%3==0 and "❄" or "•",reef="○",stars="✦",rain="┃",petal="❀",ember="✧",dust="·"})[mode]
                v.TextTransparency=bright and .15 or rng:NextNumber(.45,.78)
            end
            v.AnchorPoint=Vector2.new(.5,.5)
            v.Active=false
            particles[#particles+1]={v=v,tail=tail,bright=bright,seed=rng:NextNumber(),x=rng:NextNumber(),i=i,
                speed=rng:NextNumber(.76,1.26)}
        end
    end
    local function tick(dt)
        if not back.Visible then return end
        acc+=dt
        if acc<1/30 then return end
        clock+=acc
        acc=0
        for _,q in ipairs(particles) do
            local v=q.v
            local phase=clock*q.speed
            local wave=math.sin(phase*1.6+q.seed*6.28)
            if q.tail then
                local travel=(phase/(q.bright and 6 or 16)+q.i*.47)%1
                local lane=q.bright and (.25+(q.i-1)*.49) or q.i/6
                v.Position=UDim2.new(1-travel,22-44*travel,lane,wave*(q.bright and 3 or 9))
                q.tail.Rotation=26+16*math.sin(phase*7)
            elseif mode=="stars" then
                v.Position=UDim2.fromScale(q.x,q.seed)
                v.TextTransparency=(q.bright and .36 or .72)+.19*wave
            else
                local rate=mode=="rain" and 2.2 or (q.bright and 3 or 10)
                local f=(phase/rate+q.seed)%1
                if mode=="reef" or mode=="ember" or mode=="dust" then f=1-f end
                v.Position=UDim2.new(q.x,mode=="rain" and 0 or wave*(q.bright and 4 or 14),f,22*f-11)
                if mode=="snow" or mode=="petal" then v.Rotation=phase*25+wave*24 end
            end
        end
    end
    connect(Run.Heartbeat,tick)
    return function(style,accent,enabled)
        back.Visible=enabled
        strip.Visible=enabled
        if not enabled then return end
        if style~=mode then
            back:ClearAllChildren()
            strip:ClearAllChildren()
            table.clear(particles)
            mode=style
            populate(back,false,mode=="snow" and 44 or 23)
            populate(strip,true,10)
        end
        for _,q in ipairs(particles) do
            if not q.tail then
                q.v.TextColor3=mode=="snow" and (q.i%4==0 and accent or C("FFFFFF")) or accent
            end
        end
        tick(.04)
    end
end
local paintEffects=atmosphere()
local function action(p,text,fn,red)
    local b=menuButton(p,text,Color3.fromRGB(210,210,210),37)
    b.Activated:Connect(fn)
    controls[b]=red and "danger" or "default"
    return b
end
local function note(p,text)
    local n=label(p,text,40)
    n.TextWrapped=true
    n.Font=Enum.Font.GothamMedium
    n.TextSize=13
    return n
end
local draw
local function changeTheme(i)
    theme=i
    draw()
end
local stats=label(perf,"-- FPS     /     -- ms",48)
stats.TextSize=24
stats.TextXAlignment=Enum.TextXAlignment.Center
local snowBtn=action(perf,"",function() snow=not snow draw() end)
-- Palette lives outside the tab navigation. The selected page stays mounted.
local paletteOpen=false
local paletteIcon=Instance.new("TextButton",TopBar)
paletteIcon.Name="Themes"
paletteIcon.Size=UDim2.fromOffset(34,29)
paletteIcon.Position=UDim2.new(1,-83,0,8)
paletteIcon.Text="🎨"
paletteIcon.TextSize=18
paletteIcon.TextColor3=Color3.new(1,1,1)
paletteIcon.BorderSizePixel=0
Instance.new("UICorner",paletteIcon).CornerRadius=UDim.new(0,7)
local palette=Instance.new("ScrollingFrame",Main)
palette.Name="ThemePicker"
palette.ZIndex=2
palette.Position=UDim2.fromOffset(12,54)
palette.Size=UDim2.new(1,-24,1,-66)
palette.BackgroundTransparency=1
palette.BorderSizePixel=0
palette.ScrollBarThickness=3
palette.AutomaticCanvasSize=Enum.AutomaticSize.Y
palette.CanvasSize=UDim2.new()
vertical(palette,6)
local paletteChoices={}
paletteIcon.Activated:Connect(function()
    if compact then return end
    paletteOpen=not paletteOpen
    waiting=nil
    unloading=false
    draw()
end)
-- Keep the title bar at the same height when collapsing.
local scale=Instance.new("UIScale",Main)
Main.AnchorPoint=Vector2.new(.5,0)
local placed=false
local zoom=100
local sizeLabel
local function position(x,y)
    local size=ScreenGui.AbsoluteSize
    local w=235*scale.Scale
    local h=(compact and 46 or 465)*scale.Scale
    Main.Position=UDim2.fromOffset(
        math.clamp(x,w,math.max(w,size.X-w)),
        math.clamp(y,0,math.max(0,size.Y-h)))
end
local function resize()
    local v=ScreenGui.AbsoluteSize
    if v.X<=0 or v.Y<=0 then return end
    local fit=math.max(.05,math.min((v.X-14)/470,(v.Y-14)/465))
    zoom=math.min(zoom,math.max(100,math.floor(fit*10)*10))
    scale.Scale=math.min(fit,math.min(1,fit)*zoom/100)
    if sizeLabel then
        sizeLabel.Text="UI SIZE   "..zoom.."%"..(zoom<160 and math.min(1,fit)*(zoom+10)/100>fit and "   •   SCREEN LIMIT" or "")
    end
    if placed then
        position(Main.Position.X.Offset,Main.Position.Y.Offset)
    else
        position(v.X/2,(v.Y-465*scale.Scale)/2)
        placed=true
    end
end
ScreenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
local function minimize()
    paletteOpen=false
    compact=not compact
    position(Main.Position.X.Offset,Main.Position.Y.Offset)
    waiting=nil
    TweenService:Create(Main,TweenInfo.new(.25,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),
        {Size=UDim2.fromOffset(470,compact and 46 or 465)}):Play()
    draw()
end
Minimize.Activated:Connect(minimize)
action(perf,"COMPACT COUNTER",minimize)
action(perf,"NEXT THEME",function() changeTheme(nextTheme()) end)
note(perf,"The counter samples rendered frames and network ping twice a second. Turn off theme motion to reduce UI effects.")
Pages.ClipsDescendants=true
local function show(i)
    paletteOpen=false
    if tabs[i]==BuyTab and refreshInventory then task.defer(refreshInventory) end
    active=i
    waiting=nil
    unloading=false
    draw()
    local p=pages[i]
    p.Position=UDim2.fromOffset(0,snow and 8 or 0)
    TweenService:Create(p,TweenInfo.new(.22,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Position=UDim2.new()}):Play()
end
local paletteHex
local favorite=action(palette,"",function()
    local name=themes[theme][1]
    favorites[name]=not favorites[name] or nil
    draw()
end)
favorite.LayoutOrder=-1
local paletteHint=label(palette,"Pinned themes come first in the theme shortcut.",24)
for i,t in ipairs(themes) do
    local choice=action(palette,t[1],function() changeTheme(i) end)
    choice:SetAttribute("ThemeId",i)
    local dot=Instance.new("Frame",choice)
    dot.Name="Swatch"
    dot.Size=UDim2.fromOffset(16,16)
    dot.Position=UDim2.new(0,14,.5,-8)
    dot.BorderSizePixel=0
    Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
    paletteChoices[i]=choice
end
paletteHex=input(palette,"Custom accent, e.g. #F477CA",themes[custom][2])
paletteHex.LayoutOrder=200
local applyColor=action(palette,"APPLY CUSTOM COLOR",function()
    local value=paletteHex.Text:match("^%s*#?(%x%x%x%x%x%x)%s*$")
    if not value then paletteHint.Text="Use six hex digits, e.g. #F477CA" return end
    themes[custom][2]=value
    paletteHint.Text="THEMES   /   Custom color applied"
    changeTheme(custom)
end)
applyColor.LayoutOrder=201
local function sizeControls()
    sizeLabel=label(config,"UI SIZE",24)
    sizeLabel.LayoutOrder=-2
    local row=Instance.new("Frame",config)
    row.LayoutOrder=-1
    row.BackgroundTransparency=1
    row.Size=UDim2.new(1,0,0,36)
    for i,name in ipairs({"− 10%","RESET","+ 10%"}) do
        local b=action(row,name,function()
            zoom=i==2 and 100 or math.clamp(zoom+(i-2)*10,60,160)
            resize()
        end)
        b.Size=UDim2.new(1/3,-4,1,0)
        b.Position=UDim2.new((i-1)/3,0,0,0)
    end
end
sizeControls()
local transparency=action(config,"",function()
    opacity=(opacity+10)%60
    draw()
end)
transparency.LayoutOrder=-1
local bindings={}
local names={"Hide / show","Next theme","Compact view"}
label(config,"SHORTCUTS    /    PRESS ESC TO CANCEL")
for i=1,3 do
    bindings[i]=action(config,"",function()
        if waiting==i then waiting=nil else waiting=i end
        unloading=false
        draw()
    end)
end
-- Appearance only. Keep the session copy if local file APIs are unavailable.
local function preferences()
    local path="CookiePanel_UI_v1.json"
    local message=note(config,"Save your layout to restore it next time.")
    message.LayoutOrder=-1
    local saved
    local function save()
        local pinned={}
        for name in pairs(favorites) do table.insert(pinned,name) end
        saved={theme=themes[theme][1],motion=snow,zoom=zoom,opacity=opacity,pins=pinned,
            color=themes[custom][2],keys={keys[1].Name,keys[2].Name,keys[3].Name},
            x=Main.Position.X.Offset,y=Main.Position.Y.Offset}
        local ok=pcall(function() writefile(path,HttpService:JSONEncode(saved)) end)
        message.Text=ok and "Layout saved. It will load next time." or "Saved for this session. Local file storage unavailable."
        recordEvent(message.Text)
    end
    local function load()
        if not saved then
            local ok,v=pcall(function() return HttpService:JSONDecode(readfile(path)) end)
            if not ok or type(v)~="table" then return false end
            saved=v
        end
        local v=saved
        if type(v.color)=="string" and v.color:match("^%x%x%x%x%x%x$") then themes[custom][2]=v.color end
        paletteHex.Text=themes[custom][2]
        table.clear(favorites)
        for i,t in ipairs(themes) do
            if v.theme==t[1] then theme=i end
            if type(v.pins)=="table" and table.find(v.pins,t[1]) then favorites[t[1]]=true end
        end
        if type(v.keys)=="table" then
            local restored={}
            for i=1,3 do
                local ok,k=pcall(function() return Enum.KeyCode[v.keys[i]] end)
                if not ok or not k or k==Enum.KeyCode.Unknown or k==Enum.KeyCode.Escape or table.find(restored,k) then break end
                restored[i]=k
            end
            if #restored==3 then keys=restored end
        end
        snow=v.motion~=false
        zoom=math.clamp(tonumber(v.zoom) or 100,60,160)
        opacity=math.clamp(tonumber(v.opacity) or 0,0,50)
        resize()
        if placed and type(v.x)=="number" and type(v.y)=="number" then position(v.x,v.y) end
        waiting=nil
        message.Text="Layout restored."
        recordEvent(message.Text)
        draw()
        return true
    end
    local saveButton=action(config,"SAVE LAYOUT",save)
    saveButton.LayoutOrder=-1
    local restoreButton=action(config,"RESTORE LAYOUT",function()
        if not load() then message.Text="No saved layout found. Use Save Layout first." end
    end)
    restoreButton.LayoutOrder=-1
    return load
end
local loadPreferences=preferences()
local unload=action(config,"UNLOAD",function()
    if unloading then clean() cleanup() return end
    waiting=nil
    unloading=true
    draw()
end,true)
local cancel=action(config,"CANCEL",function() unloading=false draw() end)
local restore=Instance.new("TextButton",ScreenGui)
restore.Size=UDim2.fromOffset(125,34)
restore.Position=UDim2.fromOffset(10,10)
restore.Text="Cookie Panel  +"
restore.Font=Enum.Font.GothamBold
restore.TextColor3=Color3.new(1,1,1)
Instance.new("UICorner",restore)
local function hide()
    paletteOpen=false
    Main.Visible=not Main.Visible
    waiting=nil
    unloading=false
    draw()
end
restore.Activated:Connect(hide)
local subtitle=label(TopBar,"",15)
subtitle.Position=UDim2.fromOffset(50,25)
subtitle.Size=UDim2.fromOffset(203,15)
subtitle.TextSize=10
subtitle.ZIndex=2
Title.ZIndex=2
Title.TextTruncate=Enum.TextTruncate.AtEnd
local function title()
    Title.Text="Cookie Panel  |  "..(compact and stats.Text or tabs[active].Text)
    Title.Position=UDim2.fromOffset(49,compact and 0 or 4)
    Title.Size=UDim2.fromOffset(compact and 360 or 207,compact and 46 or 23)
    Title.TextSize=compact and 14 or 13
    subtitle.Visible=not compact
    subtitle.Text=string.upper(themes[theme][1])
end
draw=function()
    local t=themes[theme]
    local accent,base=C(t[2]),C(t[3])
    local tint=accent:Lerp(C("FFFFFF"),.42)
    Main.BackgroundTransparency=opacity/100
    transparency.Caption.Text="BACKGROUND TRANSPARENCY   "..opacity.."%   •   +10%"
    Main.BackgroundColor3=C("FFFFFF")
    TopBar.BackgroundColor3=C("FFFFFF")
    mainGradient.Color=ColorSequence.new(base:Lerp(C("080812"),.62),C("0D0C17"))
    topGradient.Color=ColorSequence.new(base,base:Lerp(C("090916"),.45))
    stroke.Color=accent
    statStroke.Color=accent
    for _,page in ipairs(pages) do
        if page:IsA("ScrollingFrame") then page.ScrollBarImageColor3=accent end
    end
    palette.ScrollBarImageColor3=accent
    Minimize.BackgroundColor3=base
    restore.BackgroundColor3=base
    restore.Visible=not Main.Visible
    Minimize.Text=compact and "+" or "—"
    Title.TextColor3=tint
    stats.TextColor3=tint
    Tabs.Visible=not compact and not paletteOpen
    Pages.Visible=Tabs.Visible
    palette.Visible=paletteOpen and not compact
    paletteIcon.Visible=not compact
    paletteIcon.BackgroundColor3=base
    paletteIcon.Text=paletteOpen and "×" or "🎨"
    favorite.Caption.Text=(favorites[t[1]] and "★  Unpin " or "☆  Pin ")..t[1]
    for i,b in ipairs(paletteChoices) do
        b.LayoutOrder=favorites[themes[i][1]] and i or 100+i
        b.UIStroke.Color=theme==i and accent or base
        b.Swatch.BackgroundColor3=C(themes[i][2])
        b.Caption.Text=themes[i][1]..(theme==i and "   ✓" or "")
    end
    subtitle.TextColor3=tint
    paintEffects(t[4],accent,snow and not compact and Main.Visible)
    snowBtn.Caption.Text="THEME MOTION   "..(snow and "ON" or "OFF")
    for i,b in ipairs(tabs) do
        pages[i].Visible=active==i
        TweenService:Create(b,TweenInfo.new(.16),{BackgroundColor3=i==active and accent or base}):Play()
        local light=accent.R*.299+accent.G*.587+accent.B*.114
        b.TextColor3=i==active and light>.55 and C("12101A") or C("FFFFFF")
        b.TextScaled=true
        if not b:FindFirstChildOfClass("UITextSizeConstraint") then
            local limit=Instance.new("UITextSizeConstraint",b)
            limit.MinTextSize=7
            limit.MaxTextSize=10
        end
    end
    for b,kind in pairs(controls) do
        local c=kind=="danger" and C("8A2441") or base
        local swatch=b:FindFirstChild("Swatch")
        if swatch then c=C(themes[b:GetAttribute("ThemeId")][3]) end
        local highlight=swatch and swatch.BackgroundColor3 or (kind=="danger" and C("FF5165") or accent)
        b.UIGradient.Color=ColorSequence.new(c:Lerp(highlight,.20),c)
    end
    for i,b in ipairs(bindings) do
        b.Caption.Text=names[i].."   [ "..(waiting==i and "Press a key" or keys[i].Name).." ]"
    end
    unload.Caption.Text=unloading and "CONFIRM UNLOAD" or "UNLOAD"
    cancel.Visible=unloading
    title()
end
for i,b in ipairs(tabs) do b.Activated:Connect(function() show(i) end) end
local drag,start,origin
local handle=Instance.new("Frame",TopBar)
handle.Name="DragHandle"
handle.BackgroundTransparency=1
handle.Active=true
handle.ZIndex=21
local function updateHandle()
    handle.Size=UDim2.new(1,paletteIcon.Visible and -86 or -45,1,0)
end
paletteIcon:GetPropertyChangedSignal("Visible"):Connect(updateHandle)
updateHandle()
handle.InputBegan:Connect(function(e)
    if drag then return end
    if e.UserInputType==Enum.UserInputType.MouseButton1 or e.UserInputType==Enum.UserInputType.Touch then
        drag,start,origin=e,e.Position,Main.Position
    end
end)
connect(UIS.InputChanged,function(e)
    if drag and (e==drag or (drag.UserInputType==Enum.UserInputType.MouseButton1 and e.UserInputType==Enum.UserInputType.MouseMovement)) then
        local d=e.Position-start
        position(origin.X.Offset+d.X,origin.Y.Offset+d.Y)
    end
end)
connect(UIS.InputEnded,function(e) if e==drag then drag=nil end end)
connect(UIS.InputBegan,function(e,processed)
    if stopped or e.UserInputType~=Enum.UserInputType.Keyboard then return end
    local key=e.KeyCode
    if key==Enum.KeyCode.Escape then paletteOpen=false unloading=false waiting=nil draw() return end
    if processed or UIS:GetFocusedTextBox() or key==Enum.KeyCode.Unknown then return end
    if waiting then
        for i,k in ipairs(keys) do if k==key then keys[i]=keys[waiting] break end end
        keys[waiting]=key
        waiting=nil
        draw()
    elseif key==keys[1] then hide()
    elseif Main.Visible and key==keys[2] then changeTheme(nextTheme())
    elseif Main.Visible and key==keys[3] then minimize() end
end)
-- Fixed-size sample buffers. Only repaint graphs while Home is visible.
local function makeHome()
    local function card(parent,x,width,height)
        local v=Instance.new("Frame",parent)
        v.Size=UDim2.new(width,-4,0,height)
        v.Position=UDim2.fromScale(x,0)
        v.BackgroundColor3=C("171421")
        v.BackgroundTransparency=.08
        v.BorderSizePixel=0
        Instance.new("UICorner",v).CornerRadius=UDim.new(0,10)
        return v
    end
    local function textAt(parent,str,y,size,color)
        local l=label(parent,str,size+6)
        l.Position=UDim2.fromOffset(10,y)
        l.Size=UDim2.new(1,-20,0,size+6)
        l.TextSize=size
        l.TextTruncate=Enum.TextTruncate.AtEnd
        l.TextColor3=C(color)
        return l
    end
    local function row(h)
        local r=Instance.new("Frame",home)
        r.Size=UDim2.new(1,0,0,h)
        r.BackgroundTransparency=1
        return r
    end
    local banner=card(home,0,1,38)
    local protection=textAt(banner,"Checking protection",9,12,"8BE8BE")
    protection.Size=UDim2.new(.55,-10,0,20)
    local session=textAt(banner,"",9,12,"E6DCEF")
    session.Position=UDim2.new(.55,0,0,9)
    session.Size=UDim2.new(.45,-10,0,20)
    session.TextXAlignment=Enum.TextXAlignment.Right
    local money=row(62)
    local function metric(x,title,color)
        local c=card(money,x,.5,62)
        textAt(c,title,6,10,"BDB6CD")
        return textAt(c,"Unavailable",24,18,color)
    end
    local cash=metric(0,"CASH","91EAC0")
    local income=metric(.5,"EST. INVENTORY INCOME","FFCD8C")
    local graphs=row(83)
    local function graph(x,title,color)
        local panel=card(graphs,x,.5,83)
        local heading=textAt(panel,title,6,12,color)
        local bars,values={},{}
        for i=1,60 do
            local b=Instance.new("Frame",panel)
            b.AnchorPoint=Vector2.new(0,1)
            b.Position=UDim2.new((i-1)/60,10-(i-1)/3,1,-10)
            b.BackgroundColor3=C(color)
            b.BorderSizePixel=0
            b.Visible=false
            bars[i]=b
        end
        return function(value,visible)
            table.insert(values,value or false)
            if #values>60 then table.remove(values,1) end
            if not visible then return end
            heading.Text=title.."   "..(value and tostring(math.floor(value+.5)) or "—").."    /    30 s"
            local peak=1
            for _,n in ipairs(values) do if n then peak=math.max(peak,n) end end
            for i,b in ipairs(bars) do
                local n=values[i-60+#values]
                b.Visible=not not n
                if n then b.Size=UDim2.fromOffset(2,math.max(1,44*n/peak)) end
            end
        end
    end
    local fpsGraph=graph(0,"FPS","8DEDC5")
    local pingGraph=graph(.5,"PING (ms)","C7ABFF")
    local log=card(home,0,1,148)
    textAt(log,"NOTIFICATIONS",7,11,"FFCE8B")
    local clear=Instance.new("TextButton",log)
    clear.BackgroundTransparency=1
    clear.Text="Clear"
    clear.Font=Enum.Font.GothamBold
    clear.TextSize=12
    clear.TextColor3=C("D8CBEA")
    clear.Size=UDim2.fromOffset(58,25)
    clear.Position=UDim2.new(1,-60,0,3)
    clear.Activated:Connect(function() table.clear(dashboard.history) end)
    local feed=Instance.new("ScrollingFrame",log)
    feed.Size=UDim2.new(1,-6,1,-34)
    feed.Position=UDim2.fromOffset(0,29)
    feed.BackgroundTransparency=1
    feed.BorderSizePixel=0
    feed.ScrollBarThickness=3
    feed.CanvasSize=UDim2.new()
    local lines,last={},nil
    local function sample(fps,ms)
        local visible=Main.Visible and Pages.Visible and home.Visible
        fpsGraph(fps,visible)
        pingGraph(ms,visible)
        if not visible then return end
        protection.Text=antiSellEnabled and "Anti-Sell enabled" or "Anti-Sell disabled"
        protection.TextColor3=C(antiSellEnabled and "8BE8BE" or "FF929E")
        local t=math.floor(os.clock()-dashboard.started)
        session.Text=string.format("SESSION   %02d:%02d:%02d",math.floor(t/3600),math.floor(t/60)%60,t%60)
        cash.Text=dashboard.cash
        income.Text=dashboard.income
        if last~=dashboard.history[1] then
            last=dashboard.history[1]
            for i,item in ipairs(dashboard.history) do
                local l=lines[i] or textAt(feed,"",(i-1)*36,12,"EBE7F6")
                l.Size=UDim2.new(1,-24,0,35)
                l.TextWrapped=true
                l.Font=Enum.Font.GothamMedium
                l.Text=item.time.."    "..item.text
                l.Visible=true
                lines[i]=l
            end
            for i=#dashboard.history+1,#lines do lines[i].Visible=false end
            feed.CanvasSize=UDim2.fromOffset(0,#dashboard.history*36)
            feed.CanvasPosition=Vector2.new()
        end
    end
    return sample
end
local sampleHome=makeHome()

local frames,elapsed=0,0
connect(Run.RenderStepped,function(dt)
    if stopped then return end
    frames,elapsed=frames+1,elapsed+dt
    if elapsed<.5 then return end
    local ok,ping=pcall(function() return player:GetNetworkPing() end)
    stats.Text=string.format("%.0f FPS     /     %s ms",frames/elapsed,ok and string.format("%.0f",ping*1000) or "--")
    StatsHud.Text=stats.Text
    sampleHome(frames/elapsed,ok and ping*1000 or nil)
    frames,elapsed=0,0
    if compact then title() end
end)

resize()
loadPreferences()
show(1)

end
installInterface()
getgenv().CookiePanelAntiLagCleanup=cleanup
print("Cookie Panel loaded")
