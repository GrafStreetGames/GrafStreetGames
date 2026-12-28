--!strict
-- The loadout panel: the weapon on a wide stage with a strip of choices under it.
-- It only asks: the server decides what a character carries.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Config = require(ReplicatedStorage.Shared.Config.Loadout)
local DeathCard = require(script.Parent.Parent.Match.DeathCard)
local LoadoutInfo = require(ReplicatedStorage.Shared.LoadoutInfo)
local Preview = require(script.Parent.Preview)
local Specials = require(ReplicatedStorage.Shared.Config.Specials)
local UiTheme = require(script.Parent.Parent.UiTheme)

local player = Players.LocalPlayer

local Colors = UiTheme.Colors
local ink = Colors.Navy
local panelColor = Colors.NavyPanel
local white = Colors.White
local muted = Colors.Muted
local mint = Colors.Cyan
local lime = Colors.Lime
local orange = Colors.Orange
local grey = Colors.Track

local SWING_SPEED = 0.7
local RESEND_AFTER = 0.5
local SEND_GAP = 0.3

type SlotName = Config.Slot
type Kit = { [SlotName]: string }
type Card = { name: string, button: TextButton, edge: UIStroke, tag: TextLabel }

local ALL_SLOTS: { SlotName } = { "Primary", "Sidearm", "Special", "Gadget" }
local KEYS: { [SlotName]: string } = { Primary = "1", Sidearm = "2", Special = "3", Gadget = "C" }

local weapons: { [string]: Combat.Weapon } = {}
-- Keep the gun comparison scale independent of melee reach and explosive damage.
local guns: { LoadoutInfo.Weapon } = {}
for _, weapon in Combat.Weapons do
	weapons[weapon.name] = weapon
	if not table.find(Config.Slots.Special, weapon.name) then
		table.insert(guns, weapon)
	end
end

-- A slot with one item is not a choice: it is named, never opened.
local slots: { SlotName } = {}
local fixed: { SlotName } = {}
for _, slot in ALL_SLOTS do
	if #Config.Slots[slot] > 1 then
		table.insert(slots, slot)
	elseif #Config.Slots[slot] == 1 then
		table.insert(fixed, slot)
	end
end

local Menu = {}
Menu.closed = function() end

local function make(className: string, parent: Instance, properties: { [string]: any }): any
	local instance = Instance.new(className)
	for key, value in properties do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function text(parent: Instance, size: number, header: boolean?): TextLabel
	return make("TextLabel", parent, {
		BackgroundTransparency = 1,
		Font = if header then UiTheme.Fonts.Header else UiTheme.Fonts.Label,
		TextSize = size,
		TextColor3 = white,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Text = "",
	})
end

local function place(object: GuiObject, x: number, y: number, w: number, h: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(w, h)
end

-- AutoButtonColor darkens into the panel, so hover and press lighten instead.
local function paint(target: TextButton, color: Color3)
	target:SetAttribute("Base", color)
	local lift = if target:GetAttribute("Pressed")
		then 0.25
		elseif target:GetAttribute("Hover") then 0.14
		else 0
	target.BackgroundColor3 = color:Lerp(white, lift)
end

local function button(parent: Instance): TextButton
	local instance: TextButton = make("TextButton", parent, {
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = UiTheme.Fonts.Header,
		TextSize = 15,
		TextColor3 = white,
		Text = "",
	})
	make("UICorner", instance, { CornerRadius = UDim.new(0, 5) })
	local function set(key: string, value: boolean)
		instance:SetAttribute(key, value)
		paint(instance, instance:GetAttribute("Base") :: Color3)
	end
	instance.MouseEnter:Connect(function()
		set("Hover", true)
	end)
	instance.MouseLeave:Connect(function()
		set("Pressed", false)
		set("Hover", false)
	end)
	instance.MouseButton1Down:Connect(function()
		set("Pressed", true)
	end)
	instance.MouseButton1Up:Connect(function()
		set("Pressed", false)
	end)
	paint(instance, panelColor)
	return instance
end

local function edge(parent: Instance): UIStroke
	return make("UIStroke", parent, {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Thickness = 2,
		Color = mint,
		Enabled = false,
	})
end

local gui: ScreenGui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
	Name = "LoadoutMenu",
	ResetOnSpawn = false,
	DisplayOrder = 10,
	Enabled = false,
})
make("Frame", gui, {
	Name = "Scrim",
	BackgroundColor3 = ink,
	BackgroundTransparency = 0.38,
	Size = UDim2.fromScale(1, 1),
	BorderSizePixel = 0,
})
local panel: Frame = make("Frame", gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = ink,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	SelectionGroup = true,
	SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
	SelectionBehaviorDown = Enum.SelectionBehavior.Stop,
	SelectionBehaviorLeft = Enum.SelectionBehavior.Stop,
	SelectionBehaviorRight = Enum.SelectionBehavior.Stop,
})
UiTheme.stylePanel(panel, mint, 0.08, 6, 2)
UiTheme.topBar(panel, mint, 3)
local scale: UIScale = make("UIScale", panel, {})

local heading = text(panel, 24, true)
heading.Text = "LOADOUT"
heading.TextColor3 = mint

-- Modal frees the mouse from the first-person lock while the panel is open.
local close = button(panel)
close.Text = "CLOSE"
close.Modal = true

local tabs: { [SlotName]: TextButton } = {}
local tabEdges: { [SlotName]: UIStroke } = {}
for _, slot in slots do
	tabs[slot] = button(panel)
	tabEdges[slot] = edge(tabs[slot])
end
local standard: { [SlotName]: TextLabel } = {}
for _, slot in fixed do
	local label = text(panel, 13)
	label.TextColor3 = muted
	label.TextXAlignment = Enum.TextXAlignment.Center
	standard[slot] = label
end

local viewport: ViewportFrame = make("ViewportFrame", panel, {
	BackgroundColor3 = Colors.Track,
	BorderSizePixel = 0,
	Ambient = Color3.fromRGB(150, 175, 200),
	LightColor = white,
	LightDirection = Vector3.new(-1, -1, -0.4),
})
UiTheme.corner(viewport, 5)
UiTheme.stroke(viewport, mint, 1.2, 0.4)
local title = text(panel, 30, true)
local tags = text(panel, 13, true)
tags.TextColor3 = mint
local stats = text(panel, 15, true)
stats.TextXAlignment = Enum.TextXAlignment.Right
local headline = text(panel, 21, true)
local line = text(panel, 15)
line.TextColor3 = muted
local status = text(panel, 15)
status.TextColor3 = muted

local barKeys = { "speed", "rate", "range", "handling" }
local barNames = { "KILL SPEED", "FIRE RATE", "RANGE", "HANDLING" }
local bars: { [string]: { name: TextLabel, track: Frame, fill: Frame, value: TextLabel } } = {}
for index, key in barKeys do
	local name = text(panel, 13, true)
	name.Text = barNames[index]
	name.TextColor3 = muted
	local track: Frame = make("Frame", panel, { BackgroundColor3 = Colors.Track, BorderSizePixel = 0 })
	UiTheme.corner(track, 3)
	local fill: Frame = make("Frame", track, { BackgroundColor3 = mint, BorderSizePixel = 0 })
	UiTheme.corner(fill, 3)
	local value = text(panel, 16, true)
	value.TextColor3 = mint
	bars[key] = { name = name, track = track, fill = fill, value = value }
end

local grid: Frame = make("Frame", panel, { BackgroundTransparency = 1 })
local commit = button(panel)
commit.TextSize = 18

local current: SlotName = slots[1]
local viewed = ""
local activated = ""
local cards: { Card } = {}
local spinning: Preview.Preview? = nil
local clock = 0
local compact = false
local shortened = false
local connections: { RBXScriptConnection } = {}

-- The kit the server accepted, including changes made between lives.
local function confirmed(slot: SlotName): string
	local value = player:GetAttribute("LoadoutNext" .. slot)
	return if LoadoutInfo.isChoice(Config.Slots[slot], value) then value :: string else Config.Default[slot]
end

-- Preview the request while the server confirms it.
local pending: Kit? = nil
local sentAt = -math.huge
local tries = 0

function Menu.next(slot: SlotName): string
	return if pending then pending[slot] else confirmed(slot)
end

local function living(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not character
		or not humanoid
		or not root
		or not root:IsA("BasePart")
		or humanoid.Health <= 0
		or root:GetAttribute("CombatHealth") == 0
	then
		return nil, nil, nil
	end
	return character, humanoid, root
end

-- What the living character holds in this slot.
function Menu.carried(slot: SlotName): string?
	local character = living()
	local value = character and character:GetAttribute("Loadout" .. slot)
	if type(value) == "number" then
		local weapon = Combat.Weapons[value]
		return if weapon then weapon.name else nil
	end
	return if type(value) == "string" then value else nil
end

-- This deadline applies to editing the kit, never switching held weapons.
function Menu.cooldown(): number
	local readyAt = player:GetAttribute("LoadoutReadyAt")
	if not readyAt then
		return 0
	end
	local remaining = LoadoutInfo.cooldownRemaining(Workspace:GetServerTimeNow(), readyAt)
	return if remaining > 0 and living() then math.ceil(remaining) else 0
end

-- Sends the newest choice only, never faster than the server listens.
function Menu.pump(now: number)
	local wanted = pending
	if not wanted then
		return
	end
	local done = true
	for _, slot in ALL_SLOTS do
		done = done and confirmed(slot) == wanted[slot]
	end
	if done or tries >= 6 or Menu.cooldown() > 0 then
		pending = nil
		return
	end
	if now - sentAt < (if tries == 0 then SEND_GAP else RESEND_AFTER) then
		return
	end
	local remote = ReplicatedStorage:FindFirstChild("LoadoutRequest")
	if remote and remote:IsA("RemoteEvent") then
		sentAt = now
		tries += 1
		remote:FireServer(wanted.Primary, wanted.Sidearm, wanted.Special, wanted.Gadget)
	end
end

local closeOn: { slot: SlotName, name: string, untilTime: number }? = nil
local said = ""

-- Whether pressing the button would change anything, and what it says.
local function action(): (boolean, string)
	local remaining = Menu.cooldown()
	if remaining > 0 then
		return false, `CHANGE IN {remaining}s`
	end
	if living() then
		if Config.AllWeapons then
			return false, "ALL WEAPONS ACTIVE"
		end
		if pending then
			return false, "EQUIPPING..."
		end
		if viewed == Menu.carried(current) and viewed == Menu.next(current) then
			return false, "EQUIPPED"
		end
		return true, "EQUIP NOW"
	end
	if viewed ~= Menu.next(current) then
		return true, "USE NEXT SPAWN"
	end
	return false, "READY FOR NEXT SPAWN"
end

-- Keep the fixed sidearm in its physical second slot, but skip it on gamepad.
local function layoutTabs()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local count = #slots + #fixed
	if touch and #Config.Slots.Gadget > 0 then
		count -= 1
	end
	local x = if compact then 12 else 168
	local right = if compact then 548 else 836
	local stride = math.floor((right - x) / math.max(1, count))
	for _, slot in ALL_SLOTS do
		local tab = tabs[slot] or standard[slot]
		if tab then
			tab.Visible = slot ~= "Gadget" or not touch
			if tab.Visible then
				place(tab, x, if compact then 4 else 12, stride - 8, if compact then 48 else 44)
				tab.TextSize = if compact then 13 else 15
				x += stride
			end
		end
	end
end

local function refresh()
	-- "Set for your next spawn" is over once it is in their hands.
	if said ~= "" and living() then
		said = ""
	end
	local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	for _, slot in ALL_SLOTS do
		local tab = tabs[slot]
		local label = tab or standard[slot]
		if label then
			local key = if keyboard and not Config.AllWeapons then `[{KEYS[slot]}]  ` else ""
			label.Text = `{key}{string.upper(slot)}\n{string.upper(Menu.next(slot))}`
		end
		if tab then
			tabEdges[slot].Enabled = slot == current
			tab.TextColor3 = if slot == current then mint else white
			paint(tab, if slot == current then panelColor else ink)
		end
	end

	local nextName = Menu.next(current)
	local held = Menu.carried(current)
	for _, card in cards do
		local isNext = card.name == nextName
		local isHeld = card.name == held
		-- Words as well as colour.
		card.tag.Text = if isHeld and isNext
			then "✓ IN HAND"
			elseif isHeld then "IN HAND"
			elseif isNext and living() then "EQUIPPING"
			elseif isNext then "✓ NEXT SPAWN"
			else ""
		card.tag.TextColor3 = if isHeld then lime elseif isNext then orange else white
		card.edge.Enabled = card.name == viewed
		card.edge.Color = if isHeld then lime elseif card.name == viewed then mint else orange
		paint(card.button, if card.name == viewed then panelColor:Lerp(mint, 0.1) else panelColor)
	end

	local enabled, label = action()
	commit.Text = label
	commit.TextColor3 = if enabled then Colors.Ink elseif Menu.cooldown() > 0 then orange else muted
	paint(commit, if enabled then lime else grey)

	status.Text = if said ~= ""
		then said
		elseif UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "A SELECT    B CLOSE"
			.. (if #slots > 1 then "    L1/R1 SLOT" else "")
		else ""
end

local function view(name: string)
	if viewed == name then
		return
	end
	viewed = name
	said = ""
	spinning = Preview.mount(viewport, name)
	title.Text = string.upper(name)
	local info = Config.Text[name]
	tags.Text = if info then table.concat(info.tags, "   ") else ""
	local weapon = weapons[name]
	-- Keep the special's defining trade-off visible even in the one-line phone layout.
	line.Text = if weapon and info then info.line else ""
	local details: { { string } }? = nil
	local values: LoadoutInfo.Bars? = nil
	if weapon and name == "Katana" then
		local blade = Specials.Katana
		headline.Text =
			`{math.ceil(Combat.MaxHealth / weapon.damage)} strikes to defeat a player within {blade.reach} studs`
		stats.Text = "NO AMMO NEEDED"
		details = {
			{ "DAMAGE", tostring(weapon.damage) },
			{ "SWING ARC", `{blade.arc}\u{00B0}` },
			{ "BETWEEN STRIKES", string.format("%.2f s", 60 / weapon.rpm) },
			{ "DRAW TIME", `{weapon.equipTime} s` },
		}
	elseif weapon and name == "RPG" then
		local rocket = Specials.RPG
		headline.Text = `{rocket.radius}-stud blast radius. Breaks cover on impact.`
		if weapon.regen and weapon.regen > 0 then
			headline.Text = `{rocket.radius}-stud blast radius. Regain 1 rocket every {weapon.regen}s.`
		end
		stats.Text = `MAX {weapon.magazine + weapon.reserve} ROCKETS`
		details = {
			{ "MAX DAMAGE", tostring(weapon.damage) },
			{ "BLAST RADIUS", `{rocket.radius} studs` },
			{ "ROCKET SPEED", `{rocket.speed} studs/s` },
			{ "RELOAD TIME", `{weapon.reloadTime} s` },
		}
	elseif weapon then
		headline.Text = LoadoutInfo.sentence(weapon, Combat.MaxHealth)
		stats.Text = `DAMAGE {weapon.damage}{if weapon.pellets > 1 then ` x{weapon.pellets}` else ""}    `
			.. `RPM {weapon.rpm}    MAG {weapon.magazine}`
		values = LoadoutInfo.bars(weapon, guns, Combat.MaxHealth)
	else
		headline.Text = if info then info.line else ""
		stats.Text = ""
	end
	for index, key in barKeys do
		local bar = bars[key]
		local detail = if details then details[index] else nil
		bar.name.Text = if detail then detail[1] else barNames[index]
		bar.value.Text = if detail then detail[2] else ""
		bar.value.Visible = detail ~= nil and not compact
		bar.track.Visible = values ~= nil and not compact
		bar.name.Visible = bar.value.Visible or bar.track.Visible
		bar.fill.Size = UDim2.fromScale(if values then (values :: any)[key] else 0, 1)
	end
	refresh()
end

local function press()
	local enabled = action()
	if not enabled or viewed == "" then
		return
	end
	local wanted: Kit = {}
	for _, slot in ALL_SLOTS do
		wanted[slot] = Menu.next(slot)
	end
	wanted[current] = viewed
	pending, tries = wanted, 0
	if living() then
		-- Close once it is really in their hands.
		closeOn = { slot = current, name = viewed, untilTime = os.clock() + 2 }
		said = ""
	else
		said = `{string.upper(viewed)} IS SET FOR YOUR NEXT SPAWN`
	end
	Menu.pump(os.clock())
	refresh()
end

local function focus()
	if not gui.Enabled or UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
		return
	end
	for _, card in cards do
		if card.name == viewed then
			GuiService.SelectedObject = card.button
		end
	end
end

local function layoutCards()
	local count = #cards
	if count == 0 then
		return
	end
	local width, height = grid.Size.X.Offset, grid.Size.Y.Offset
	-- Few choices do not stretch into wide slabs.
	local each = math.min(math.floor((width - (count - 1) * 8) / count), if compact then 160 else 220)
	for index, card in cards do
		place(card.button, (index - 1) * (each + 8), 0, each, height)
		local picture = card.button:FindFirstChildOfClass("ViewportFrame")
		if picture then
			place(picture, 4, 2, each - 8, height - 44)
			Preview.mount(picture, card.name, true)
		end
		local name = card.button:FindFirstChild("Name") :: TextLabel
		place(name, 8, height - 40, each - 12, 20)
		place(card.tag, 8, height - 20, each - 12, 16)
	end
end

local function showSlot(slot: SlotName)
	current = slot
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(panel) then
		GuiService.SelectedObject = nil
	end
	grid:ClearAllChildren()
	table.clear(cards)
	for _, name in Config.Slots[slot] do
		local card = button(grid)
		make("ViewportFrame", card, {
			BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(170, 180, 195),
			LightColor = white,
		})
		local label = text(card, 16)
		label.Name = "Name"
		label.Text = string.upper(name)
		local tag = text(card, 14)
		table.insert(cards, { name = name, button = card, edge = edge(card), tag = tag })
		card.SelectionGained:Connect(function()
			view(name)
		end)
		card.Activated:Connect(function(input: InputObject)
			-- A on a focused card, or a second click, takes it.
			local pad = input.UserInputType.Name:find("Gamepad") ~= nil
			local again = activated == name
			view(name)
			activated = name
			if pad or again then
				press()
			end
		end)
	end
	layoutCards()
	viewed = ""
	activated = ""
	view(Menu.next(slot))
	focus()
end

local function layout(small: boolean, short: boolean)
	compact, shortened = small, short
	local designs = LoadoutInfo.Menu
	local design = if short then designs.short elseif small then designs.compact else designs.wide
	panel.Size = UDim2.fromOffset(design.X, design.Y)
	heading.Visible = not small
	line.Visible = not small
	stats.Visible = not small
	tags.Visible = not small
	layoutTabs()
	viewport.Visible = not short
	if small then
		place(close, 548, 4, 100, 48)
		place(viewport, 408, 56, 240, 82)
		place(title, 12, 56, 388, 24)
		title.TextSize = 20
		place(headline, 12, 84, 388, 54)
		headline.TextSize = 16
		place(grid, 12, 144, 636, 82)
		place(status, 12, 232, 320, 48)
		place(commit, 348, 232, 300, 48)
		headline.TextSize = 16
		if short then
			-- One line of words over the cards, which keep their own pictures.
			place(title, 12, 56, 150, 28)
			place(headline, 170, 56, 478, 28)
			headline.TextSize = 13
			place(grid, 12, 86, 636, 82)
			place(status, 12, 172, 320, 48)
			place(commit, 348, 172, 300, 48)
		end
	else
		place(heading, 24, 12, 140, 44)
		place(close, 836, 12, 100, 44)
		place(viewport, 24, 68, 912, 206)
		place(title, 40, 76, 300, 36)
		title.TextSize = 30
		place(tags, 40, 112, 300, 18)
		place(stats, 540, 76, 380, 22)
		place(headline, 24, 282, 912, 28)
		headline.TextSize = 22
		place(line, 24, 312, 912, 22)
		for index, key in barKeys do
			local x = 24 + (index - 1) * 232
			place(bars[key].name, x, 340, 216, 18)
			place(bars[key].track, x, 362, 216, 6)
			place(bars[key].value, x, 357, 216, 21)
		end
		place(grid, 24, 380, 912, 100)
		place(status, 24, 488, 596, 44)
		place(commit, 636, 488, 300, 44)
	end
	layoutCards()
	local was = viewed
	if was ~= "" then
		viewed = ""
		view(was)
		focus()
	end
end

for slot, tab in tabs do
	tab.Activated:Connect(function()
		showSlot(slot)
	end)
end
commit.Activated:Connect(press)

function Menu.isOpen(): boolean
	return gui.Enabled
end

local selectedBefore: GuiObject? = nil
-- The life the panel was opened in, or nil if it was opened while dead.
local openedIn: Model? = nil
local laidOut = false

local function fit()
	local size = gui.AbsoluteSize
	if size.X <= 0 then
		return
	end
	-- While dead, the match's death card keeps the bottom of the screen.
	local camera = Workspace.CurrentCamera
	local at = player:GetAttribute("RespawnAt")
	local reserved = if camera
			and type(at) == "number"
			and at > 0
		then DeathCard.space(camera.ViewportSize)
		else 0
	local small, short, factor = LoadoutInfo.menuFit(size, reserved)
	if not laidOut or small ~= compact or short ~= shortened then
		laidOut = true
		layout(small, short)
	end
	scale.Scale = factor
	panel.Position = UDim2.new(0.5, 0, 0.5, -reserved / 2)
end

function Menu.open()
	if gui.Enabled then
		return
	end
	selectedBefore = GuiService.SelectedObject
	said, closeOn = "", nil
	openedIn = living()
	gui.Enabled = true
	for _, slot in ALL_SLOTS do
		table.insert(connections, player:GetAttributeChangedSignal("LoadoutNext" .. slot):Connect(refresh))
	end
	table.insert(connections, player:GetAttributeChangedSignal("LoadoutReadyAt"):Connect(refresh))
	table.insert(
		connections,
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			local selected = GuiService.SelectedObject
			if
				UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad
				and selected
				and selected:IsDescendantOf(panel)
			then
				GuiService.SelectedObject = nil
			end
			layoutTabs()
			if not tabs[current].Visible then
				showSlot(slots[1])
			end
			focus()
			refresh()
		end)
	)
	fit()
	layoutTabs()
	showSlot(slots[1])
end

function Menu.close()
	if not gui.Enabled then
		return
	end
	gui.Enabled = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	GuiService.SelectedObject = selectedBefore
	Menu.closed()
end

-- Moves to the next or previous slot, for the shoulder buttons.
function Menu.turn(step: number)
	local at = table.find(slots, current) or 1
	repeat
		at = (at - 1 + step) % #slots + 1
	until tabs[slots[at]].Visible or slots[at] == current
	showSlot(slots[at])
end

local untilRefresh = 0
local lastSeconds = 0
function Menu.step(dt: number)
	-- A new life starts with a clear view, whatever was left open.
	local life = living()
	if life and life ~= openedIn then
		closeOn = nil
		Menu.close()
		return
	end
	fit()
	clock += dt
	if spinning then
		Preview.aim(spinning, math.sin(clock * SWING_SPEED) * Preview.SWING)
	end
	local wait = closeOn
	if wait and Menu.carried(wait.slot) == wait.name then
		closeOn = nil
		Menu.close()
		return
	elseif wait and os.clock() > wait.untilTime then
		closeOn = nil
	end
	-- Refresh the countdown and re-enable the button as soon as the deadline passes.
	untilRefresh -= dt
	local seconds = Menu.cooldown()
	if untilRefresh <= 0 or seconds ~= lastSeconds then
		lastSeconds = seconds
		untilRefresh = 0.2
		refresh()
	end
end

close.Activated:Connect(Menu.close)

return Menu
