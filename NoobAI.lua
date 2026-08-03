--=====================================================================--
--  NoobAI
--
--  PLACE THIS *INSIDE* THE "noob" MODEL.
--  Insert a normal  Script  (NOT a LocalScript), then in Properties set:
--
--        RunContext  =  Client
--
--  (A LocalScript inside Workspace never runs — that's why it did nothing.)
--=====================================================================--

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace        = game:GetService("Workspace")
local Debris           = game:GetService("Debris")

--=============================== CONFIG ==============================--
local STARE_TIMER        = 30    -- invisible countdown. Looking at it RESTARTS this.
local STARE_DOT          = 0.94  -- how centered it must be on screen (lower = easier to "look at")

local VISIBLE_DEATH_TIME = 15    -- visible + door OPEN this long = you die
local DOOR_REMOVE_TIME   = 10    -- door held shut this long = noob disappears
local DOOR_HURT_AFTER    = 12    -- door shut longer than this starts hurting you

local LOOK_DAMAGE_PER_SEC = 20   -- damage/sec while looking at a VISIBLE noob
local DOOR_DAMAGE_PER_SEC = 8    -- damage/sec from camping the door too long

local CLOSE_ANGLE = -47          -- degrees to swing shut (RIGHT). Flip to 47 if it goes the wrong way.
local DOOR_SPEED  = 240          -- swing speed, degrees/sec

local DEATH_SOUND_ID = "rbxassetid://139162107746216"

local DEBUG = true               -- on-screen timers so you can actually see it working
--=====================================================================--

-- Works whether this sits inside "noob" or anywhere else in Workspace.
local noob = script.Parent
if noob == nil or noob.Name:lower() ~= "noob" then
	noob = Workspace:FindFirstChild("noob", true) or script.Parent
end

repeat task.wait() until Players.LocalPlayer
local player = Players.LocalPlayer

-- find the hinge anywhere in Workspace; the door is whatever model holds it
local hinge
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") and d.Name:upper() == "HINGE" then
		hinge = d
		break
	end
end
if not hinge then
	warn("[NoobAI] No part named HINGE found in Workspace — door is disabled.")
end

local door = hinge and (hinge.Parent:IsA("Model") and hinge.Parent or hinge) or nil

--=========================== NOOB VISIBILITY =========================--
-- The model starts invisible in Studio, so we DON'T read current transparency
-- as the "visible" value (that would make it invisible forever).
local noobParts = {}
for _, p in ipairs(noob:GetDescendants()) do
	if p:IsA("BasePart") or p:IsA("Decal") or p:IsA("Texture") then
		table.insert(noobParts, p)
	end
end

local function setNoobVisible(vis)
	for _, p in ipairs(noobParts) do
		p.Transparency = vis and 0 or 1
	end
end

--============================ DOOR PIVOT =============================--
local doorOpenPivot, hingeCF
if door then
	doorOpenPivot = door:GetPivot()
	hingeCF = hinge.CFrame
end

local function applyDoorAngle(deg)
	if not door then return end
	local rot = hingeCF * CFrame.Angles(0, math.rad(deg), 0) * hingeCF:Inverse()
	door:PivotTo(rot * doorOpenPivot)
end

--============================== STATE ================================--
local noobVisible    = false
local stareTimer     = STARE_TIMER
local visibleTimer   = 0
local doorClosed     = false
local doorClosedTime = 0
local doorTarget     = 0
local doorAngle      = 0
local dead           = false

setNoobVisible(false)
applyDoorAngle(0)

local function resetRound()
	noobVisible    = false
	stareTimer     = STARE_TIMER
	visibleTimer   = 0
	doorClosedTime = 0
	dead           = false
	setNoobVisible(false)
end

local function die()
	if dead then return end
	dead = true

	local s = Instance.new("Sound")
	s.SoundId = DEATH_SOUND_ID
	s.Volume  = 1
	s.Parent  = Workspace
	s:Play()
	Debris:AddItem(s, 10)

	local char = player.Character
	local hum  = char and char:FindFirstChildWhichIsA("Humanoid")
	if hum then
		hum.Health = 0
	end
end

--============================== DEBUG GUI ============================--
local label
if DEBUG then
	local gui = Instance.new("ScreenGui")
	gui.Name = "NoobDebug"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(320, 90)
	label.Position = UDim2.fromOffset(10, 10)
	label.BackgroundTransparency = 0.4
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Font = Enum.Font.Code
	label.TextSize = 16
	label.Parent = gui
end

--============================== INPUT ================================--
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.E then
		doorClosed = not doorClosed
		doorTarget = doorClosed and CLOSE_ANGLE or 0
	end
end)

player.CharacterAdded:Connect(resetRound)

--=============================== LOOP ================================--
RunService.Heartbeat:Connect(function(dt)
	local char = player.Character
	local hum  = char and char:FindFirstChildWhichIsA("Humanoid")
	if not hum or hum.Health <= 0 then return end

	-- swing door toward target angle
	if doorAngle ~= doorTarget then
		local step = DOOR_SPEED * dt
		if math.abs(doorTarget - doorAngle) <= step then
			doorAngle = doorTarget
		else
			doorAngle += (doorTarget > doorAngle) and step or -step
		end
		applyDoorAngle(doorAngle)
	end

	-- are we looking at the noob?
	local cam    = Workspace.CurrentCamera
	local toNoob = noob:GetPivot().Position - cam.CFrame.Position
	local looking = toNoob.Magnitude > 0
		and cam.CFrame.LookVector:Dot(toNoob.Unit) >= STARE_DOT

	-- door timers
	if doorClosed then
		doorClosedTime += dt
		if doorClosedTime > DOOR_HURT_AFTER then
			hum:TakeDamage(DOOR_DAMAGE_PER_SEC * dt)
		end
		if noobVisible and doorClosedTime >= DOOR_REMOVE_TIME then
			resetRound()
			return
		end
	else
		doorClosedTime = 0
	end

	if not noobVisible then
		-- INVISIBLE: staring at it restarts the 30s. Ignore it and it shows up.
		if looking then
			stareTimer = STARE_TIMER
		elseif not doorClosed then           -- timer pauses while the door is shut
			stareTimer -= dt
		end
		if stareTimer <= 0 then
			noobVisible  = true
			visibleTimer = 0
			setNoobVisible(true)
		end
	else
		-- VISIBLE: looking hurts. Shut the door or die.
		if looking then
			hum:TakeDamage(LOOK_DAMAGE_PER_SEC * dt)
		end
		if not doorClosed then
			visibleTimer += dt
			if visibleTimer >= VISIBLE_DEATH_TIME then
				die()
			end
		end
	end

	if label then
		label.Text = string.format(
			"noob: %s\nstare timer: %.1f\ndeath timer: %.1f / %d\ndoor: %s (%.1fs)",
			noobVisible and "VISIBLE" or "hidden",
			stareTimer,
			visibleTimer, VISIBLE_DEATH_TIME,
			doorClosed and "CLOSED" or "open",
			doorClosedTime
		)
	end
end)
