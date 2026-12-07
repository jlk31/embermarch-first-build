--!strict
-- Wind (client): the weather's breath on this screen. Workspace.GlobalWind bends the terrain's grass blades
-- (Terrain > Decoration must be ticked in Studio: it can't be set from a script), drives the dynamic clouds,
-- and carries Fire, Smoke and every ParticleEmitter with WindAffectsDrag and some Drag.
-- Embermarch's prevailing wind comes off the western sea (the map: work/worldmap): a steady westerly that
-- veers a little and gusts every so often, eased in and out. A scene can hold its own air with the workspace
-- attribute SceneWind (a Vector3: Vector3.zero for the Gallery's stillness, an updraft in a burning street).
-- The capes don't follow it (SmartBone's MatchWorkspaceWind is unfinished); they keep their own gentle wind.

local RunService = game:GetService("RunService")

local Wind = {}
Wind.BASE = 5 -- studs a second, the everyday breeze
Wind.GUST = 11 -- what a gust adds at its peak

local t0 = os.clock()
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.1 then
		return -- (ten times a second is plenty for the grass)
	end
	acc = 0
	local scene = workspace:GetAttribute("SceneWind")
	if typeof(scene) == "Vector3" then
		workspace.GlobalWind = scene
		return
	end
	local t = os.clock() - t0
	-- (westerly, veering a few degrees either way over minutes)
	local veer = math.noise(t * 0.01, 3.1) * 0.6
	local dir = Vector3.new(math.cos(veer), 0, math.sin(veer) + 0.25).Unit
	-- gusts: a slow noise above a threshold, so there are lulls between them
	local g = math.clamp((math.noise(t * 0.09, 7.7) + 0.15) * 1.8, 0, 1)
	local speed = Wind.BASE + Wind.GUST * g * g + math.sin(t * 0.6) * 0.6
	workspace.GlobalWind = dir * speed
end)

return Wind
