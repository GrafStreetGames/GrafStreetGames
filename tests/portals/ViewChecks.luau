--!strict
-- Checks that what portals show keeps up with characters. In a playtest, from the client's command bar:
--   print(require(game.ReplicatedStorage.ViewChecks)())
-- Place a pair of portals near yourself first: views only copy what is around their exits. Takes about 5 seconds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(): string
	local lines: { string } = {}
	local failed = 0
	local function check(name: string, ok: boolean, detail: string)
		failed += if ok then 0 else 1
		table.insert(lines, `{if ok then "pass" else "FAIL"}  {name}: {detail}`)
	end

	local prop = ReplicatedStorage:FindFirstChild("PortalTestProp") :: RemoteFunction
	local views: { Instance } = {}
	local inUse: { Instance } = {} -- the ones that look out of a portal, so they hold scenery
	for _, descendant in (Players.LocalPlayer :: any).PlayerGui:GetDescendants() do
		-- Other screens, such as the loadout menu, have ViewportFrames of their own.
		if descendant:IsA("ViewportFrame") and descendant:FindFirstAncestor("PortalWindow") then
			table.insert(views, descendant)
			if descendant:FindFirstChildWhichIsA("BasePart") then
				table.insert(inUse, descendant)
			end
		end
	end
	check("there are views", #views > 0, `{#views}`)
	local shown = 2 -- only views with a portal hold characters, and one pair is placed
	check("portals are placed", #inUse > 0, `{#inUse} views in use`)

	-- Copies of the test prop in every view.
	local function copies(): { BasePart }
		local found: { BasePart } = {}
		for _, view in views do
			for _, descendant in view:GetDescendants() do
				if descendant.Name == "PortalTestProp" and descendant:IsA("BasePart") then
					table.insert(found, descendant)
				end
			end
		end
		return found
	end
	local function after(action: string): { BasePart }
		prop:InvokeServer(action)
		task.wait(0.5)
		return copies()
	end

	for _, case in
		{
			{ "a weapon taken out shows", "equip", shown },
			{ "a weapon put away goes", "unequip", 0 },
			{ "taken out again", "equip", shown },
			{ "a dropped weapon shows once", "drop", #inUse },
			{ "a destroyed weapon goes", "destroy", 0 },
			{ "something welded on shows", "weld", shown },
		}
	do
		local count = #after(case[2] :: string)
		check(case[1] :: string, count == case[3], `{count} copies, wanted {case[3]}`)
	end
	local matching = 0
	for _, copy in after("recolour") do
		matching += if copy.Color == Color3.new(1, 0, 0) and copy.Transparency == 0.5 then 1 else 0
	end
	check("a new colour and transparency show", matching == shown, `{matching} copies match`)
	local left = #after("destroy")
	check("something destroyed on a character goes", left == 0, `{left} copies`)

	-- First person hides your own body from you, but it has to show through a portal.
	local character = Players.LocalPlayer.Character :: Model
	local hiddenHere = (character:FindFirstChild("Head") :: BasePart).LocalTransparencyModifier
	local hidden, bodies = 0, 0
	for _, view in views do
		local body = view:FindFirstChild(character.Name)
		bodies += if body then 1 else 0
		for _, descendant in if body then body:GetDescendants() else {} do
			if descendant:IsA("BasePart") and descendant.LocalTransparencyModifier > 0 then
				hidden += 1
			end
		end
	end
	check(
		"your own body shows in views",
		bodies == shown and hidden == 0,
		`{bodies} bodies, {hidden} hidden parts, head hidden from you by {hiddenHere}`
	)

	table.insert(lines, `{#lines - failed} passed, {failed} failed`)
	return table.concat(lines, "\n")
end
