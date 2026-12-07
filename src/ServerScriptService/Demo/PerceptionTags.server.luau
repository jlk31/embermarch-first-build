--!nonstrict
-- PerceptionTags
-- Stamps each NPC body with a `Realm` attribute (PerceptionConfig.REALM by its Kind; allies "Ally") as it arrives
-- in workspace.DemoRuntime. Clients read it to draw the perception gap. Nothing on the server reads it.
-- Watches from outside so Enemies stays untouched (perception_slice.md).
-- Container: ServerScriptService.Demo

local CFG = require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("PerceptionConfig"))

local function tag(m: Instance)
	if not m:IsA("Model") then
		return
	end
	-- (Kind is set just after the body is parented; bone piles never get one and are given up on)
	for _ = 1, 20 do
		local kind = m:GetAttribute("Kind") or (if m:GetAttribute("Ally") then "Ally" else nil)
		if kind then
			if m:GetAttribute("Realm") == nil then
				m:SetAttribute("Realm", CFG.REALM[kind] or CFG.DEFAULT_REALM)
			end
			return
		end
		task.wait(0.1)
		if not m.Parent then
			return
		end
	end
end

local runtime = workspace:WaitForChild("DemoRuntime")
runtime.ChildAdded:Connect(function(m)
	task.spawn(tag, m)
end)
for _, m in runtime:GetChildren() do
	task.spawn(tag, m)
end
