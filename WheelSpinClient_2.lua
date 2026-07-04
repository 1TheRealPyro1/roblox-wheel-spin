--[[
	WheelSpinClient (v2)
	Builds the ENTIRE wheel UI itself - no manual GUI setup needed.
	Delete any WheelGui you made by hand in StarterGui; this replaces it.

	- Styled spinning wheel with coloured segments, pointer, hub
	- Free + paid spin buttons with hover states and disabled states
	- Live cooldown timer
	- Never soft-locks: watchdog resets the UI if the server doesn't reply,
	  and cancelled purchases unlock the buttons

	Install: StarterPlayer > StarterPlayerScripts, as a LocalScript.
--]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- THEME ---------------------------------------------------------------------

local COLORS = {
	panel     = Color3.fromRGB(15, 17, 26),
	panelEdge = Color3.fromRGB(45, 50, 70),
	wheelBg   = Color3.fromRGB(24, 28, 40),
	divider   = Color3.fromRGB(58, 64, 86),
	text      = Color3.fromRGB(231, 236, 243),
	subtext   = Color3.fromRGB(133, 146, 166),
	accent    = Color3.fromRGB(124, 92, 255),
	gold      = Color3.fromRGB(255, 180, 84),
	disabled  = Color3.fromRGB(58, 62, 78),
	good      = Color3.fromRGB(70, 209, 158),
}

-- REMOTES (with timeout so a missing server script shows a clear message) ----

local SpinRemote = ReplicatedStorage:WaitForChild("WheelSpinRemote", 15)
local DataRemote = ReplicatedStorage:WaitForChild("WheelSpinData", 15)

local function fatal(msg)
	local gui = Instance.new("ScreenGui")
	gui.Name = "WheelGui"
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(0, 420, 0, 40)
	label.Position = UDim2.new(0.5, -210, 0, 10)
	label.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.Text = msg
	label.Parent = gui
	gui.Parent = playerGui
end

if not SpinRemote or not DataRemote then
	fatal("WheelSpin: server script not running. Check ServerScriptService.")
	return
end

-- CONFIG FROM SERVER ---------------------------------------------------------

local config
do
	local ok, result = pcall(function()
		return DataRemote:InvokeServer("config")
	end)
	if ok then config = result end
end
if not config or not config.rewards or #config.rewards == 0 then
	fatal("WheelSpin: could not load wheel config from server.")
	return
end

local REWARDS = config.rewards
local SEGMENTS = #REWARDS
local STEP = 360 / SEGMENTS
local paidEnabled = config.paidEnabled

-- UI HELPERS ------------------------------------------------------------------

local function new(class, props, parent)
	local obj = Instance.new(class)
	for k, v in pairs(props) do
		obj[k] = v
	end
	obj.Parent = parent
	return obj
end

local function round(obj, radius)
	new("UICorner", { CornerRadius = UDim.new(0, radius) }, obj)
end

local function circle(obj)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, obj)
end

-- BUILD UI ---------------------------------------------------------------------

local old = playerGui:FindFirstChild("WheelGui")
if old then old:Destroy() end

local gui = new("ScreenGui", {
	Name = "WheelGui",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
}, playerGui)

local panel = new("Frame", {
	Size = UDim2.new(0, 380, 0, 540),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = COLORS.panel,
}, gui)
round(panel, 16)
new("UIStroke", { Color = COLORS.panelEdge, Thickness = 1.5 }, panel)

new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 34),
	Position = UDim2.new(0, 0, 0, 14),
	BackgroundTransparency = 1,
	Text = "LUCKY WHEEL",
	Font = Enum.Font.GothamBold,
	TextSize = 24,
	TextColor3 = COLORS.text,
}, panel)

-- Wheel ----------------------------------------------------------------------

local WHEEL_SIZE = 270
local wheel = new("Frame", {
	Name = "Wheel",
	Size = UDim2.new(0, WHEEL_SIZE, 0, WHEEL_SIZE),
	Position = UDim2.new(0.5, 0, 0, 62),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundColor3 = COLORS.wheelBg,
}, panel)
circle(wheel)
new("UIStroke", { Color = COLORS.gold, Thickness = 4 }, wheel)
new("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(Color3.fromRGB(32, 37, 52), Color3.fromRGB(20, 23, 33)),
}, wheel)

-- divider lines: one full-diameter line covers two segment boundaries
for i = 1, math.ceil(SEGMENTS / 2) do
	new("Frame", {
		Size = UDim2.new(0, 2, 1, -12),
		Position = UDim2.new(0.5, -1, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = COLORS.divider,
		BorderSizePixel = 0,
		Rotation = (STEP / 2) + (i - 1) * STEP,
		ZIndex = 2,
	}, wheel)
end

-- reward pills, one per segment, rotated around the wheel centre
for i, reward in ipairs(REWARDS) do
	local seg = new("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Rotation = (i - 1) * STEP,
		ZIndex = 3,
	}, wheel)

	local isJackpot = (reward.id == "jackpot")
	local pill = new("TextLabel", {
		Size = UDim2.new(0, 92, 0, 26),
		Position = UDim2.new(0.5, 0, 0, 16),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = reward.color or COLORS.accent,
		Text = reward.name,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = isJackpot and Color3.fromRGB(40, 28, 5) or Color3.new(1, 1, 1),
		ZIndex = 3,
	}, seg)
	round(pill, 13)
	new("UIStroke", { Color = Color3.fromRGB(10, 12, 18), Thickness = 1, Transparency = 0.4 }, pill)
end

-- centre hub
local hub = new("TextLabel", {
	Size = UDim2.new(0, 70, 0, 70),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(17, 19, 28),
	Text = "SPIN",
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = Color3.new(1, 1, 1),
	ZIndex = 5,
}, wheel)
circle(hub)
new("UIStroke", { Color = COLORS.gold, Thickness = 3 }, hub)

-- pointer (diamond) at the top of the wheel, outside the rotating frame
local pointer = new("Frame", {
	Size = UDim2.new(0, 20, 0, 20),
	Position = UDim2.new(0.5, 0, 0, 62 + 4),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = COLORS.gold,
	Rotation = 45,
	ZIndex = 6,
}, panel)
round(pointer, 4)
new("UIStroke", { Color = Color3.fromRGB(120, 82, 30), Thickness = 2 }, pointer)

-- Result + buttons + cooldown ---------------------------------------------------

local resultLabel = new("TextLabel", {
	Size = UDim2.new(1, -40, 0, 30),
	Position = UDim2.new(0.5, 0, 0, 348),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundTransparency = 1,
	Text = "Press FREE SPIN to try your luck!",
	Font = Enum.Font.GothamMedium,
	TextSize = 16,
	TextColor3 = COLORS.text,
	TextWrapped = true,
}, panel)

local function makeButton(text, color, x)
	local btn = new("TextButton", {
		Size = UDim2.new(0, 160, 0, 48),
		Position = UDim2.new(0, x, 0, 396),
		BackgroundColor3 = color,
		Text = text,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
	}, panel)
	round(btn, 10)
	return btn
end

local freeButton = makeButton("FREE SPIN", COLORS.accent, 24)
local buyButton = makeButton("BUY SPIN", COLORS.gold, 196)
buyButton.TextColor3 = Color3.fromRGB(40, 28, 5)

local cooldownLabel = new("TextLabel", {
	Size = UDim2.new(1, -40, 0, 22),
	Position = UDim2.new(0.5, 0, 0, 456),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundTransparency = 1,
	Text = "",
	Font = Enum.Font.Gotham,
	TextSize = 14,
	TextColor3 = COLORS.subtext,
}, panel)

local hintLabel = new("TextLabel", {
	Size = UDim2.new(1, -40, 0, 18),
	Position = UDim2.new(0.5, 0, 0, 484),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundTransparency = 1,
	Text = paidEnabled and "" or "Buy Spin coming soon",
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = COLORS.subtext,
}, panel)

-- CLOSE / REOPEN ---------------------------------------------------------------

local closeButton = new("TextButton", {
	Size = UDim2.new(0, 30, 0, 30),
	Position = UDim2.new(1, -12, 0, 12),
	AnchorPoint = Vector2.new(1, 0),
	BackgroundColor3 = Color3.fromRGB(200, 62, 62),
	Text = "X",
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = Color3.new(1, 1, 1),
	AutoButtonColor = true,
	ZIndex = 10,
}, panel)
round(closeButton, 8)

local openButton = new("TextButton", {
	Size = UDim2.new(0, 130, 0, 40),
	Position = UDim2.new(0.5, 0, 1, -20),
	AnchorPoint = Vector2.new(0.5, 1),
	BackgroundColor3 = COLORS.accent,
	Text = "LUCKY WHEEL",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.new(1, 1, 1),
	Visible = false,
}, gui)
round(openButton, 10)
new("UIStroke", { Color = COLORS.panelEdge, Thickness = 1 }, openButton)

closeButton.MouseButton1Click:Connect(function()
	panel.Visible = false
	openButton.Visible = true
end)

openButton.MouseButton1Click:Connect(function()
	panel.Visible = true
	openButton.Visible = false
end)

-- STATE -------------------------------------------------------------------------

local isSpinning = false
local nextFreeSpin = 0
local spinToken = 0
local lastAction = nil
local visualRng = Random.new()

local freeBase = COLORS.accent
local buyBase = COLORS.gold

local function freeAvailable()
	return os.time() >= nextFreeSpin
end

local function updateButtons()
	local freeOn = (not isSpinning) and freeAvailable()
	freeButton.Active = freeOn
	freeButton.BackgroundColor3 = freeOn and freeBase or COLORS.disabled
	freeButton.TextColor3 = freeOn and Color3.new(1, 1, 1) or COLORS.subtext

	local buyOn = (not isSpinning) and paidEnabled
	buyButton.Active = buyOn
	buyButton.BackgroundColor3 = buyOn and buyBase or COLORS.disabled
	buyButton.TextColor3 = buyOn and Color3.fromRGB(40, 28, 5) or COLORS.subtext
end

-- hover effects
local function addHover(btn, baseGetter)
	btn.MouseEnter:Connect(function()
		if not btn.Active then return end
		local base = baseGetter()
		TweenService:Create(btn, TweenInfo.new(0.12), {
			BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.15),
		}):Play()
	end)
	btn.MouseLeave:Connect(function()
		updateButtons()
	end)
end
addHover(freeButton, function() return freeBase end)
addHover(buyButton, function() return buyBase end)

-- SPIN ANIMATION -------------------------------------------------------------------

local function segmentIndex(rewardId)
	for i, r in ipairs(REWARDS) do
		if r.id == rewardId then return i end
	end
	return 1
end

local function animateTo(rewardId, onComplete)
	local index = segmentIndex(rewardId)
	local segmentAngle = (index - 1) * STEP
	-- small random offset so it doesn't land dead-centre every time
	local maxJitter = math.max(0, STEP / 2 - 8)
	local jitter = visualRng:NextNumber(-maxJitter, maxJitter)
	-- wheel rotation R puts segment (at angle A) under the top pointer when A + R = jitter
	local target = (5 * 360) + jitter - segmentAngle

	wheel.Rotation = wheel.Rotation % 360
	local tween = TweenService:Create(
		wheel,
		TweenInfo.new(4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Rotation = target }
	)
	tween.Completed:Once(function()
		wheel.Rotation = wheel.Rotation % 360
		if onComplete then onComplete() end
	end)
	tween:Play()
end

local function pulseResult()
	resultLabel.TextSize = 16
	local up = TweenService:Create(resultLabel, TweenInfo.new(0.12), { TextSize = 21 })
	local down = TweenService:Create(resultLabel, TweenInfo.new(0.18), { TextSize = 16 })
	up.Completed:Once(function() down:Play() end)
	up:Play()
end

-- SPIN FLOW ---------------------------------------------------------------------------

local function resetSpin(message)
	isSpinning = false
	lastAction = nil
	if message then
		resultLabel.Text = message
		resultLabel.TextColor3 = COLORS.subtext
	end
	updateButtons()
end

local function requestSpin(action)
	if isSpinning then return end
	if action == "freeSpin" and not freeAvailable() then return end
	if action == "paidSpin" and not paidEnabled then return end

	isSpinning = true
	lastAction = action
	spinToken = spinToken + 1
	local myToken = spinToken

	resultLabel.Text = "Spinning..."
	resultLabel.TextColor3 = COLORS.text
	updateButtons()
	SpinRemote:FireServer(action)

	-- watchdog: never soft-lock if the server doesn't reply
	task.delay(12, function()
		if isSpinning and spinToken == myToken then
			resetSpin("No response. Try again.")
		end
	end)
end

freeButton.MouseButton1Click:Connect(function() requestSpin("freeSpin") end)
buyButton.MouseButton1Click:Connect(function() requestSpin("paidSpin") end)

-- unlock if the player cancels the purchase prompt
MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
	if userId == player.UserId and not purchased and isSpinning and lastAction == "paidSpin" then
		resetSpin("Purchase cancelled.")
	end
end)

-- SERVER RESPONSES -----------------------------------------------------------------------

local ERROR_TEXT = {
	on_cooldown = "Free spin not ready yet.",
	no_product = "Paid spins are disabled (no product ID set).",
	prompt_failed = "Couldn't open the purchase prompt.",
	no_data = "Your data is still loading. Try again.",
}

SpinRemote.OnClientEvent:Connect(function(kind, payload)
	if kind == "spinResult" then
		spinToken = spinToken + 1 -- cancel watchdog
		nextFreeSpin = payload.nextFreeSpin or nextFreeSpin
		animateTo(payload.id, function()
			resultLabel.Text = "You won " .. payload.name .. "!"
			resultLabel.TextColor3 = (payload.id == "jackpot") and COLORS.gold or COLORS.good
			pulseResult()
			isSpinning = false
			lastAction = nil
			updateButtons()
		end)
	elseif kind == "spinError" then
		spinToken = spinToken + 1
		resetSpin(ERROR_TEXT[payload] or "Something went wrong. Try again.")
	end
end)

-- COOLDOWN TICKER ----------------------------------------------------------------------------

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

task.spawn(function()
	while gui.Parent do
		local remaining = nextFreeSpin - os.time()
		if remaining > 0 then
			cooldownLabel.Text = "Next free spin in " .. formatTime(remaining)
		else
			cooldownLabel.Text = "Free spin ready!"
		end
		if not isSpinning then
			updateButtons()
		end
		task.wait(0.5)
	end
end)

-- INITIAL STATE ---------------------------------------------------------------------------------

task.spawn(function()
	for _ = 1, 3 do
		local ok, state = pcall(function()
			return DataRemote:InvokeServer("state")
		end)
		if ok and state then
			nextFreeSpin = state.nextFreeSpin or 0
			updateButtons()
			return
		end
		task.wait(0.5)
	end
end)

updateButtons()
print("[WheelSpin] Client UI built.")
