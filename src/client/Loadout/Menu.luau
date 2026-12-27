--!strict
-- The loadout panel. It only asks: the server decides what a character carries.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local CombatLoadout = require(ReplicatedStorage.Simulation.Combat.Loadout)
local Config = require(ReplicatedStorage.Shared.Config.Loadout)
local LoadoutInfo = require(ReplicatedStorage.Shared.LoadoutInfo)
local Preview = require(script.Parent.Preview)

local player = Players.LocalPlayer

local ink = Color3.fromRGB(11, 19, 29)
local panelColor = Color3.fromRGB(22, 34, 48)
local white = Color3.fromRGB(247, 252, 255)
local muted = Color3.fromRGB(177, 197, 209)
local mint = Color3.fromRGB(84, 242, 206)

local WIDTH, HEIGHT = 960, 520
local SPIN = 0.6

type SlotName = "Primary" | "Sidearm" | "Gadget"
type Card = { name: string, button: TextButton, edge: UIStroke, check: TextLabel }

local weapons: { [string]: Combat.Weapon } = {}
for _, weapon in Combat.Weapons do
	weapons[weapon.name] = weapon
end

local Menu = {}
Menu.closed = function() end

local slots: { SlotName } = {}
for _, slot in { "Primary", "Sidearm", "Gadget" } :: { SlotName } do
	if #Config.Slots[slot] > 0 then
		table.insert(slots, slot)
	end
end

local function make(className: string, parent: Instance, properties: { [string]: any }): any
	local instance = Instance.new(className)
	for key, value in properties do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function text(parent: Instance, x: number, y: number, w: number, h: number, size: number): TextLabel
	return make("TextLabel", parent, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = size,
		TextColor3 = white,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Text = "",
	})
end

local function button(parent: Instance, x: number, y: number, w: number, h: number): TextButton
	local instance = make("TextButton", parent, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = panelColor,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = white,
		Text = "",
	})
	make("UICorner", instance, { CornerRadius = UDim.new(0, 4) })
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
local panel: Frame = make("Frame", gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(WIDTH, HEIGHT),
	BackgroundColor3 = ink,
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
})
local scale: UIScale = make("UIScale", panel, {})
text(panel, 24, 14, 300, 30, 24).Text = "LOADOUT"

-- Modal frees the mouse from the first-person lock while the panel is open.
local close = button(panel, WIDTH - 140, 12, 120, 44)
close.Text = "CLOSE"
close.Modal = true

local slotButtons: { [SlotName]: TextButton } = {}
local slotEdges: { [SlotName]: UIStroke } = {}
for index, slot in slots do
	local row = button(panel, 24, 68 + (index - 1) * 76, 170, 64)
	slotButtons[slot], slotEdges[slot] = row, edge(row)
end

local grid: Frame = make("Frame", panel, {
	Position = UDim2.fromOffset(212, 68),
	Size = UDim2.fromOffset(408, 430),
	BackgroundTransparency = 1,
})

local viewport: ViewportFrame = make("ViewportFrame", panel, {
	Position = UDim2.fromOffset(640, 68),
	Size = UDim2.fromOffset(296, 160),
	BackgroundColor3 = panelColor,
	BorderSizePixel = 0,
	Ambient = Color3.fromRGB(150, 160, 175),
	LightColor = white,
	LightDirection = Vector3.new(-1, -1, -0.4),
})
local tags = text(panel, 640, 236, 296, 18, 13)
tags.TextColor3 = mint
local line = text(panel, 640, 256, 296, 36, 14)
line.TextColor3 = muted
local sentence = text(panel, 640, 296, 296, 36, 14)
local stats = text(panel, 640, 336, 296, 20, 14)

local bars: { [string]: Frame } = {}
for index, key in { "close", "far", "reach", "handling" } do
	local y = 362 + (index - 1) * 20
	local name = text(panel, 640, y, 90, 16, 12)
	name.Text = string.upper(key)
	name.TextColor3 = muted
	local track = make("Frame", panel, {
		Position = UDim2.fromOffset(736, y + 5),
		Size = UDim2.fromOffset(200, 6),
		BackgroundColor3 = panelColor,
		BorderSizePixel = 0,
	})
	bars[key] = make("Frame", track, { BackgroundColor3 = white, BorderSizePixel = 0 })
end
local commit = button(panel, 640, 452, 296, 46)

local current: SlotName = slots[1]
local viewed = ""
local cards: { Card } = {}
local spinning: Preview.Preview? = nil
local angle = 0
local connections: { RBXScriptConnection } = {}

local function chosen(slot: SlotName): string
	local value = player:GetAttribute("LoadoutNext" .. slot)
	return if LoadoutInfo.isChoice(Config.Slots[slot], value) then value :: string else Config.Default[slot]
end

local function appliesNow(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or not root or not root:IsA("BasePart") or humanoid.Health <= 0 then
		return false
	end
	return not Config.AllWeapons and CombatLoadout.swapOpen(character, humanoid, root, time())
end

local function refresh()
	for slot, row in slotButtons do
		row.Text = `{string.upper(slot)}\n{string.upper(chosen(slot))}`
		slotEdges[slot].Enabled = slot == current
	end
	for _, card in cards do
		local picked = card.name == chosen(current)
		-- A check mark as well as the edge, so colour is not the only sign.
		card.check.Visible = picked
		card.edge.Enabled = picked or card.name == viewed
		card.edge.Color = if picked then mint else white
	end
	local when = if appliesNow() then "EQUIP" else "NEXT SPAWN"
	commit.Text = if viewed == chosen(current) then `CHOSEN  ({when})` else when
end

local function view(name: string)
	if viewed == name then
		return
	end
	viewed = name
	spinning = Preview.mount(viewport, name, 296, 160)
	local info = Config.Text[name]
	tags.Text = if info then table.concat(info.tags, "   ") else ""
	line.Text = if info then info.line else ""
	local weapon = weapons[name]
	sentence.Text = if weapon then LoadoutInfo.sentence(weapon, Combat.MaxHealth) else ""
	stats.Text = if weapon
		then `DAMAGE {weapon.damage}{if weapon.pellets > 1 then ` x{weapon.pellets}` else ""}    `
			.. `RPM {weapon.rpm}    MAG {weapon.magazine}`
		else ""
	local values = if weapon
		then LoadoutInfo.bars(weapon, Combat.Weapons :: { any }, Combat.MaxHealth)
		else nil
	for key, bar in bars do
		bar.Size = UDim2.fromScale(if values then (values :: any)[key] else 0, 1)
	end
	refresh()
end

local function showSlot(slot: SlotName)
	current = slot
	grid:ClearAllChildren()
	table.clear(cards)
	for index, name in Config.Slots[slot] do
		local card = button(grid, ((index - 1) % 2) * 208, math.floor((index - 1) / 2) * 144, 198, 134)
		local picture: ViewportFrame = make("ViewportFrame", card, {
			Position = UDim2.fromOffset(9, 8),
			Size = UDim2.fromOffset(180, 90),
			BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(170, 180, 195),
			LightColor = white,
		})
		Preview.mount(picture, name, 180, 90)
		local title = text(card, 9, 104, 150, 22, 15)
		title.Text = string.upper(name)
		local check = text(card, 170, 104, 22, 22, 18)
		check.Text = "✓"
		check.TextColor3 = mint
		table.insert(cards, { name = name, button = card, edge = edge(card), check = check })
		card.Activated:Connect(function()
			view(name)
		end)
		card.SelectionGained:Connect(function()
			view(name)
		end)
	end
	viewed = ""
	view(chosen(slot))
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		for _, card in cards do
			if card.name == viewed then
				GuiService.SelectedObject = card.button
			end
		end
	end
end

for slot, row in slotButtons do
	row.Activated:Connect(function()
		showSlot(slot)
	end)
end

commit.Activated:Connect(function()
	local remote = ReplicatedStorage:FindFirstChild("LoadoutRequest")
	if not remote or not remote:IsA("RemoteEvent") or viewed == "" then
		return
	end
	local wanted: { [SlotName]: string } =
		{ Primary = chosen("Primary"), Sidearm = chosen("Sidearm"), Gadget = chosen("Gadget") }
	wanted[current] = viewed
	remote:FireServer(wanted.Primary, wanted.Sidearm, wanted.Gadget)
end)

function Menu.isOpen(): boolean
	return gui.Enabled
end

local selectedBefore: GuiObject? = nil

function Menu.open()
	if gui.Enabled then
		return
	end
	selectedBefore = GuiService.SelectedObject
	gui.Enabled = true
	for _, slot in slots do
		table.insert(connections, player:GetAttributeChangedSignal("LoadoutNext" .. slot):Connect(refresh))
	end
	showSlot(current)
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
	showSlot(slots[(at - 1 + step) % #slots + 1])
end

local untilRefresh = 0
function Menu.step(dt: number, viewportSize: Vector2)
	scale.Scale = math.min(1, viewportSize.X / (WIDTH + 24), viewportSize.Y / (HEIGHT + 60))
	angle += dt * SPIN
	if spinning then
		Preview.aim(spinning, angle)
	end
	-- The free swap runs out on its own, so the button has to keep up.
	untilRefresh -= dt
	if untilRefresh <= 0 then
		untilRefresh = 0.25
		refresh()
	end
end

close.Activated:Connect(Menu.close)

return Menu
