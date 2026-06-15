if not game:IsLoaded() then game.Loaded:Wait() end

local privateBuild = false
local SharedState = {
    SelectedPetData = nil,
    AllAnimalsCache = nil,
    DisableStealSpeed = nil,
    ListNeedsRedraw = true,
    AdminButtonCache = {},
    StealSpeedToggleFunc = nil,
    _ssUpdateBtn = nil,
    AdminProxBtn = nil,
    BalloonedPlayers = {},
    MobileScaleObjects = {},
    RefreshMobileScale = nil,
    InitialScanComplete = false,
}
_G.firePromptDirect = function(prompt)
    if not prompt or not prompt.Parent then return end
    if not prompt.Enabled then return end
    pcall(function() fireproximityprompt(prompt) end)
end
_G.triggerSafePollBoost = function() end
local Services = {
    Players = game:GetService("Players"),
    RunService = game:GetService("RunService"),
    UserInputService = game:GetService("UserInputService"),
    ReplicatedStorage = game:GetService("ReplicatedStorage"),
    TweenService = game:GetService("TweenService"),
    HttpService = game:GetService("HttpService"),
    Workspace = game:GetService("Workspace"),
    Lighting = game:GetService("Lighting"),
    VirtualInputManager = Instance.new("VirtualInputManager"),
    GuiService = game:GetService("GuiService"),
    TeleportService = game:GetService("TeleportService"),
}
local Players = Services.Players
local RunService = Services.RunService
local UserInputService = Services.UserInputService
local ReplicatedStorage = Services.ReplicatedStorage
local TweenService = Services.TweenService
local HttpService = Services.HttpService
local Workspace = Services.Workspace
local Lighting = Services.Lighting
local OriginalLighting = {
    Brightness               = Lighting.Brightness,
    Ambient                  = Lighting.Ambient,
    OutdoorAmbient           = Lighting.OutdoorAmbient,
    ClockTime                = Lighting.ClockTime,
    FogEnd                   = Lighting.FogEnd,
    FogStart                 = Lighting.FogStart,
    GlobalShadows            = Lighting.GlobalShadows,
    EnvironmentDiffuseScale  = Lighting.EnvironmentDiffuseScale,
    EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
}
local VirtualInputManager = Services.VirtualInputManager
local GuiService = Services.GuiService
local TeleportService = Services.TeleportService
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local ZawaRawSync
do
    local ok, built = pcall(function()
        local Packages      = ReplicatedStorage:WaitForChild("Packages")
        local folder        = Packages:WaitForChild("Synchronizer")
        local channelFolder = folder:WaitForChild("Channel")
        local routeRemote   = folder:WaitForChild("CommunicationRoute")
        local requestData   = folder:FindFirstChild("RequestData")
        local plots         = Workspace:WaitForChild("Plots")
        local plotAnimalSync = {
            caches      = {},
            connections = {},
        }
        local function splitSyncPath(path)
            if typeof(path) == "table" then
                return path
            end
            local out = {}
            for part in string.gmatch(tostring(path), "[^%.]+") do
                table.insert(out, tonumber(part) or part)
            end
            return out
        end
        local function resolveSyncPath(path, root)
            local current = root
            local parent = nil
            local key = nil
            for _, part in ipairs(splitSyncPath(path)) do
                parent = current
                key = part
                current = current and current[part] or nil
            end
            return current, parent, key
        end
        local function applyPlotSyncDiff(channelName, packet)
            local cache = plotAnimalSync.caches[channelName]
            if typeof(cache) ~= "table" then
                return
            end
            local path, action, a, b = packet[1], packet[2], packet[3], packet[4]
            local current, parent, key = resolveSyncPath(path, cache)
            if action == "Changed" then
                if parent ~= nil then
                    parent[key] = a
                end
            elseif action == "ArrayInsert" then
                if current ~= nil then
                    table.insert(current, b, a)
                end
            elseif action == "ArrayRemoved" then
                if current ~= nil then
                    table.remove(current, b)
                end
            elseif action == "DictionaryInsert" then
                if current ~= nil then
                    current[b] = a
                end
            elseif action == "DictionaryRemoved" then
                if current ~= nil then
                    current[b] = nil
                end
            end
        end
        local function attachPlotChannel(remote)
            if plotAnimalSync.connections[remote] then
                return
            end
            local channelName = tostring(remote.Name)
            if not plots:FindFirstChild(channelName) then
                return
            end
            if requestData and plotAnimalSync.caches[channelName] == nil then
                local ok, data = pcall(function()
                    return requestData:InvokeServer(channelName)
                end)
                if ok and typeof(data) == "table" then
                    plotAnimalSync.caches[channelName] = data
                else
                    plotAnimalSync.caches[channelName] = {}
                end
            elseif plotAnimalSync.caches[channelName] == nil then
                plotAnimalSync.caches[channelName] = {}
            end
            plotAnimalSync.connections[remote] = remote.OnClientEvent:Connect(function(queue)
                for _, packet in ipairs(queue) do
                    applyPlotSyncDiff(channelName, packet)
                end
            end)
        end
        local function detachPlotChannel(channelName)
            for remote, conn in pairs(plotAnimalSync.connections) do
                if tostring(remote.Name) == tostring(channelName) then
                    conn:Disconnect()
                    plotAnimalSync.connections[remote] = nil
                    plotAnimalSync.caches[tostring(channelName)] = nil
                    break
                end
            end
        end
        for _, child in ipairs(channelFolder:GetChildren()) do
            if child:IsA("RemoteEvent") then
                attachPlotChannel(child)
            end
        end
        channelFolder.ChildAdded:Connect(function(child)
            if child:IsA("RemoteEvent") then
                attachPlotChannel(child)
            end
        end)
        routeRemote.OnClientEvent:Connect(function(actions)
            for _, action in ipairs(actions) do
                local kind, channelName = action[1], tostring(action[2])
                if not plots:FindFirstChild(channelName) then
                    continue
                end
                if kind == "ListenerAdded" then
                    local remote = channelFolder:FindFirstChild(channelName)
                    if remote and remote:IsA("RemoteEvent") then
                        attachPlotChannel(remote)
                    end
                elseif kind == "ListenerRemoved" then
                    detachPlotChannel(channelName)
                end
            end
        end)
        return { caches = plotAnimalSync.caches }
    end)
    if ok and built then
        ZawaRawSync = built
    else
        warn("[ZawaHub] raw synchronizer init failed:", built)
        ZawaRawSync = { caches = {} }
    end
end
_G.ZawaRawSync = ZawaRawSync
local Decrypted
Decrypted = setmetatable({}, {
    __index = function(S, ez)
        local Netty = ReplicatedStorage.Packages.Net
        local prefix, path
        if     ez:sub(1,3) == "RE/" then prefix = "RE/";  path = ez:sub(4)
        elseif ez:sub(1,3) == "RF/" then prefix = "RF/";  path = ez:sub(4)
        else return nil end
        local Remote
        for i, v in Netty:GetChildren() do
            if v.Name == ez then
                Remote = Netty:GetChildren()[i + 1]
                break
            end
        end
        if Remote and not rawget(Decrypted, ez) then rawset(Decrypted, ez, Remote) end
        return rawget(Decrypted, ez)
    end
})
local Utility = {}
function Utility:LarpNet(F) return Decrypted[F] end
local Camera = Workspace.CurrentCamera
local Mouse = LocalPlayer:GetMouse()
local function parseMinGen(str)
    if not str or type(str) ~= "string" then return 0 end
    str = str:gsub("%s", ""):lower()
    if str == "" then return 0 end
    local num, suffix = str:match("^([%d%.]+)([kmb]?)$")
    if not num then return 0 end
    num = tonumber(num)
    if not num or num < 0 then return 0 end
    if suffix == "k" then return num * 1e3
    elseif suffix == "m" then return num * 1e6
    elseif suffix == "b" then return num * 1e9
    end
    return num
end
local DANGER_TOOLS = {
    ["Boogie Bomb"]       = true,
    ["Medusa's Head"]     = true,
    ["Body Swap Potion"]  = true,
    ["Laser Cape"]        = true,
    ["Rainbowrath Sword"] = true,
    ["Gummy Bear"]        = true,
}
local function isMobile()
    return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.MouseEnabled
end
local IS_MOBILE = isMobile()
local FileName = "ZawasPublic_v1.json" 
local PriorityFileName = "ZawasPublic_priority.json"
local DefaultConfig = {
    Positions = {
        AdminPanel = {X = 0.1859375, Y = 0.5767123526556385}, 
        StealSpeed = {X = 0.02, Y = 0.18}, 
        Settings = {X = 0.834375, Y = 0.43590998043052839}, 
        InvisPanel = {X = 0.8578125, Y = 0.17260276361454258}, 
        AutoSteal = {X = 0.02, Y = 0.35}, 
        MobileControls = {X = 0.9, Y = 0.4},
        MobileBtn_TP = {X = 0.5, Y = 0.4},
        MobileBtn_CL = {X = 0.5, Y = 0.4},
        MobileBtn_SP = {X = 0.5, Y = 0.4},
        MobileBtn_IV = {X = 0.5, Y = 0.4},
        MobileBtn_UI = {X = 0.5, Y = 0.4},
        JobJoiner = {X = 0.5, Y = 0.85},
        AutoBuy = {X = 0.02, Y = 0.55},
        TargetControls = {X = 0.5, Y = 0.3},
    }, 
    TpSettings = {
        Tool             = "Flying Carpet",
        Speed            = 2, 
        TpKey            = "T",
        CloneKey         = "V",
        TpOnLoad         = false,
        MinGenForTp      = "",
        MinGenForNearest = "",
        CarpetSpeedKey   = "Q",
        InfiniteJump     = false,
    },
    StealSpeed   = 20,
    AntiBodySwap = false,
    ShowStealSpeedPanel = true,
    MenuKey      = "LeftControl",
    MobileGuiScale = 0.5,
    AntiRagdoll  = 0,
    AntiRagdollV2 = false,
    PlayerESP    = true,
    TracerEnabled = true,
    BrainrotESP = true,
    LineToBase = false,
    StealNearest = false,
    StealHighest = true,
    StealPriority = false,
    DefaultToNearest = false,
    DefaultToHighest = false,
    DefaultToPriority = false,
    UILocked     = false,
    HideAdminPanel = false,
    HideAutoSteal = false,
    CompactAutoSteal = false,
    AutoKickOnSteal = false,
    InvisStealAngle = 233,
    SinkSliderValue = 5,
    AutoRecoverLagback = true,
    AutoInvisDuringSteal = false,
    InvisToggleKey = "I",
    ClickToAP = false,
    ClickToAPKeybind = "L",
    DisableClickToAPOnMoby = false,
    ProximityAP = false,
    ProximityAPKeybind = "P",
    ProximityRange = 15,
    StealSpeedKey = "C",
    ShowInvisPanel = true,
    ShowRemoteSell = false,
    AutoSell = false,
    AutoSellPodium = 0, 
    ShowAutoSellZone = false,
    AutoStealEnabled = true,
    StealBarEnabled = false,
    FPSBoost     = true,
    FPSBoostDarkMode = false,
    DarkModeBrightness = 0.3,
    ResetKey = "X",
    AutoResetOnBalloon = false,
    AntiBeeDisco = false,
    AutoDestroyTurrets = false,
    FOV = 70,
    SubspaceMineESP = false,
    AutoUnlockOnSteal = false,
    ShowUnlockButtonsHUD = false,
    AutoTPOnFailedSteal = false,
    AutoKickOnSteal = false,
    AutoTPPriority = true,
    KickKey = "",
    AutoTurretKey = "",
    BaseTimerESP = false,
    MobyESPInAdminPanel = true,
    CleanErrorGUIs = false,
    ClickToAPSingleCommand = false,
    RagdollSelfKey = "",
    DuelBaseESP = true,
    UseTpV2 = false,
    UseTweenTp = false,
    TweenTpSideMode = false,
    TweenTpV3Mode = false,
    ShowTpPath = false,
    AutoTPFloor2FromFloor1 = false,   
    AutoGrab = false,
    AutoTPStartDelay         = 0.50,
    Floor1Velocity           = 800,
    Floor1Height             = 50,
    Floor1SpeedVelocity      = 50,
    Floor1CloneDelay         = 0,
    Floor1InstantCloneSpeed  = 0.05,
    Floor1InstantCloneSpeedHP= 0.1,
    Floor1BrainrotSpeed      = 0.4,
    Floor2Velocity           = 130,
    Floor2Height             = 40,
    Floor2SpeedVelocity      = 50,
    Floor2CloneDelay         = 0,
    Floor2InstantCloneSpeed  = 0.05,
    Floor2InstantCloneSpeedHP= 0.1,
    Floor2BrainrotSpeed      = 0.4,
    TweenTpSpeedF1           = 140,  
    TweenTpSpeedF2           = 130,  
    AlertsEnabled = true,
    AlertSoundID = "rbxassetid://6518811702",
    GriefDetectorEnabled = true,
    GriefDetectorWebhookURL = "",
    DisableProximitySpamOnMoby = false,
    DisableAPPanelOnMoby = false,
    PanelScales = {},
    DisableClickToAPOnKawaifu = false,
    DisableProximitySpamOnKawaifu = false,
    DisableAPPanelOnKawaifu = false,
    KawaifuESPInAdminPanel = true,
    HideKawaifuFromPanel = false,
    DisableClickToAPOnAtlas = false,
    DisableProximitySpamOnAtlas = false,
    DisableAPPanelOnAtlas = false,
    AtlasESPInAdminPanel = true,
    DisableClickToAPOnBraintopia = false,
    DisableProximitySpamOnBraintopia = false,
    DisableAPPanelOnBraintopia = false,
    BraintopiaESPInAdminPanel = true,
    AutoStealSpeed = false,
    ShowJobJoiner = true,
    JobJoinerKey = "J",
    ShowServerPos = false,
    ShowMiniPanel = false,
    BlacklistedUsers = {},
}
local Config = DefaultConfig
if isfile and isfile(FileName) then
    pcall(function()
        local ok, decoded = pcall(function() return HttpService:JSONDecode(readfile(FileName)) end)
        if not ok then return end
        for k, v in pairs(DefaultConfig) do
            if decoded[k] == nil then decoded[k] = v end
        end
        if decoded.TpSettings then
            for k, v in pairs(DefaultConfig.TpSettings) do
                if decoded.TpSettings[k] == nil then decoded.TpSettings[k] = v end
            end
        end
        if decoded.Positions then
            for k, v in pairs(DefaultConfig.Positions) do
                if decoded.Positions[k] == nil then decoded.Positions[k] = v end
            end
        end
        Config = decoded
    end)
end
Config.ProximityAP = false
if Config.TweenTpV3Mode and (Config.UseTweenTp or Config.TweenTpSideMode) then
    Config.UseTweenTp = false
    Config.TweenTpSideMode = false
end
local function ApplyDarkModeLighting()
    local bright = tonumber(Config.DarkModeBrightness) or 0.3
    bright = math.clamp(bright, 0, 1.5)
    local frac = bright / 1.5  
    if Lighting.Brightness ~= bright then
        Lighting.Brightness = bright
    end
    local ambVal = math.floor(60 * frac)
    local targetAmb = Color3.fromRGB(ambVal, ambVal, ambVal)
    if Lighting.Ambient ~= targetAmb then
        Lighting.Ambient = targetAmb
    end
    local outAmbVal = math.floor(128 * frac)
    local targetOutAmb = Color3.fromRGB(outAmbVal, outAmbVal, outAmbVal)
    if Lighting.OutdoorAmbient ~= targetOutAmb then
        Lighting.OutdoorAmbient = targetOutAmb
    end
end
local function deepCopy(t)
    if type(t) ~= "table" then return t end
    local copy = {}
    for k, v in pairs(t) do
        copy[k] = deepCopy(v)
    end
    return copy
end
local function SaveConfig()
    if writefile then
        pcall(function()
            local toSave = deepCopy(Config)
            toSave.ProximityAP = false
            writefile(FileName, HttpService:JSONEncode(toSave))
        end)
    end
end
local function isMobyUser(player)
    if not player or not player.Character then return false end
    return player.Character:FindFirstChild("_moby_highlight") ~= nil
end
local HighlightName = "KaWaifu_NeonHighlight"
local function isKawaifuUser(player)
    if not player or not player.Character then return false end
    return player.Character:FindFirstChild(HighlightName) ~= nil
end
local function isAtlasUser(player)
    if not player then return false end
    local atlasFolder = workspace:FindFirstChild("AtlasESPFolder")
    if not atlasFolder then return false end
    local espFolder = atlasFolder:FindFirstChild(player.Name .. "_ESP")
    if not espFolder then return false end
    local hl = espFolder:FindFirstChildWhichIsA("Highlight")
    if not hl then return false end
    local fc = hl.FillColor
    return fc.R > 0.99 and math.abs(fc.G - 215/255) < 0.02 and fc.B < 0.01
end
local function isBraintopiaUser(player)
    if not player or not player.Character then return false end
    return player.Character:FindFirstChild("BT_ESP") ~= nil
end
local function isBlacklisted(player)
    if not player then return false end
    local name = player.Name:lower()
    for _, n in ipairs(Config.BlacklistedUsers) do
        if n:lower() == name then return true end
    end
    return false
end
_G.InvisStealAngle = Config.InvisStealAngle
_G.SinkSliderValue = Config.SinkSliderValue
_G.AutoRecoverLagback = Config.AutoRecoverLagback
_G.AutoInvisDuringSteal = Config.AutoInvisDuringSteal
_G.ShowServerPos = Config.ShowServerPos
_G.INVISIBLE_STEAL_KEY = Enum.KeyCode[Config.InvisToggleKey] or Enum.KeyCode.I
_G.invisibleStealEnabled = false
_G.RecoveryInProgress = false
local function getControls()
	local playerScripts = LocalPlayer:WaitForChild("PlayerScripts")
	local playerModule = require(playerScripts:WaitForChild("PlayerModule"))
	return playerModule:GetControls()
end
local Controls = getControls()
local function kickPlayer()
    game:Shutdown()
end
local function walkForward(seconds)
    local char = LocalPlayer.Character
    local hum = char:FindFirstChild("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local Controls = getControls()
    local lookVector = hrp.CFrame.LookVector
    Controls:Disable()
    local startTime = os.clock()
    local conn
    conn = RunService.RenderStepped:Connect(function()
        if os.clock() - startTime >= seconds then
            conn:Disconnect()
            hum:Move(Vector3.zero, false)
            Controls:Enable()
            return
        end
        hum:Move(lookVector, false)
    end)
end
local function findTpButton(parent)
    if not parent then return nil end
    local btn = parent:FindFirstChild("TeleportToClone", true)
    if btn then return btn end
    local function search(container)
        for _, child in ipairs(container:GetChildren()) do
            if child:IsA("TextButton") or child:IsA("ImageButton") or child:IsA("TextLabel") then
                local txt = (child.Text or ""):lower()
                if txt:find("clone") or txt:find("teleport") then
                    return child
                end
            end
            local found = search(child)
            if found then return found end
        end
        return nil
    end
    return search(parent)
end
local function instantClone(cloneSpeed, skipAutoTp)
    if _G.isCloning then return end
    _G.isCloning = true
    local ok, err = pcall(function()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not (char and hum) then error("No character") end
        local cloner =
            LocalPlayer.Backpack:FindFirstChild("Quantum Cloner")
            or char:FindFirstChild("Quantum Cloner")
        if not cloner then error("No Quantum Cloner") end
        pcall(function()
            hum:EquipTool(cloner)
        end)
        local cloneGap = tonumber(cloneSpeed) or 0.05
        if cloneGap < 0 then cloneGap = 0 end
        cloner:Activate()
        task.wait(0.015)
