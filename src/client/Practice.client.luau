--!strict
require(script.Parent.PracticeView).start()

if game:GetService("RunService"):IsStudio() then
	local input = game:GetService("UserInputService")
	input.InputBegan:Connect(function(key, handled)
		if handled or key.KeyCode ~= Enum.KeyCode.P or input:GetFocusedTextBox() then
			return
		end
		local toggle = game:GetService("ReplicatedStorage"):FindFirstChild("TogglePracticeBots")
		if toggle and toggle:IsA("RemoteEvent") then
			toggle:FireServer()
		end
	end)
end
