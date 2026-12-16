--!nonstrict
-- Thornwork
-- Your hands on the thorn (Story Bible, Part 12). The rood screen's four lancets are Z X C V, out of the
-- bank Tab shows (THORN: offense, BLOOM: support). A cast is drawn the instant you press it (ThornFx)
-- and the server referees it (ThornServer). And the vine in how you move (12.3), all of it unlocked:
--   Q in the air       Rootdash, or the Briar's Petalstep
--   RMB at a Hook Point  Vine Grapple: a rope at once, swung on while held, let go to fly on
--   Ctrl in the air    Rooted Drop
--   falling past a ledge  Ledge Snatch, by itself
--   a plain jump       a briar kicks off the ground (Controller.hop)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local Thorn = require(Demo:WaitForChild("Thorn"))
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local SA = DemoConfig.SA -- (SA movement port: the body's moves go through the step, Controller.SIM)
local Rolls = require(Demo:WaitForChild("Rolls"))
local Anim = require(Demo:WaitForChild("Anim"))

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Hud = require(script.Parent.Hud)
local CameraRig = require(script.Parent.CameraRig)
local Controller = require(script.Parent.Controller)
local Rood = require(script.Parent.Rood)
local ThornFx = require(script.Parent.ThornFx)

local player = Players.LocalPlayer
local Thornwork = {}

local function origin(): string?
	local c = player.Character
	return (c and c:GetAttribute("Origin")) or player:GetAttribute("Origin")
end
local function knows(id: string): boolean
	return Thorn.known(id, origin(), Thorn.raceOf(player)) -- (the def, the origin and your race decide; the server checks again)
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
-- (FloorMaterial flickers to Air under a crouch or on a step's edge; a short ray settles it)
local function grounded(humanoid: Humanoid): boolean
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		return true
	end
	local root = humanoid.RootPart
	return root ~= nil and math.abs(root.AssemblyLinearVelocity.Y) < 2 and Controller.worldRay(root.Position, Vector3.new(0, -3.4, 0)) ~= nil
end
-- (everyone else is told, so their screens draw it: Combat relays "Agile")
local function tell(kind: string, a: any?)
	State.combat("Agile", kind, a)
end

-- an animation if it can be had: its own name first (the new set, pass 8d), then the old rite it stands in for
local FALLBACK = {
	CastLash = "RiteLash", CastCut = "RiteLash", CastPull = "RiteLash", CastFan = "RiteCast", CastMend = "RiteCast",
	CastSlam = "RiteSlam", CastStomp = "RiteSlam", CastPlant = "RiteSlam", CastNova = "RiteRaise", CastStorm = "RiteRaise",
	CastWall = "RiteRaise", CastMantle = "RiteRaise",
}
-- pass 8g: each way out of the body has its own cast (the power's own anim is the first way's)
local WAY_ANIM = {
	CastLash = { back = "CastLashBack", blade = "CastLashBlade" },
	CastCut = { kick = "CastCutKick", blade = "CastCutBlade" },
	CastFan = { back = "CastFanBack" },
	CastPull = { back = "CastFanBack" },
	CastSlam = { kick = "CastSlamKick", blade = "CastSlamBlade" },
	CastStomp = { palm = "CastStompPalm", blade = "CastSlamBlade" },
	CastPlant = { kick = "CastSlamKick" },
	CastNova = { palm = "CastStompPalm" },
	CastWall = { kick = "CastSlamKick", blade = "CastSlamBlade" },
}
local animFolder = Demo:WaitForChild("Animations")
local function trackOf(animator: Animator, name: string): AnimationTrack?
	for _, n in { name, FALLBACK[name] } do
		if n and (DemoConfig.ANIM_IDS[n] or animFolder:FindFirstChild(n)) then
			return Anim.track(animator, n)
		end
	end
	return nil
end

-- an agility pose (pass 8d, Choreo's set): played if it can be had; a looped one is stopped by whoever began it
local function pose(name: string, fade: number?): AnimationTrack?
	local _, _, _, animator = Controller.body()
	local track = animator and trackOf(animator, name)
	if track then
		track:Play(fade or 0.08)
	end
	return track
end
local function unpose(track: AnimationTrack?, fade: number?)
	if track and track.IsPlaying then
		track:Stop(fade or 0.2)
	end
end

local function groundBelow(p: Vector3): Vector3
	local hit = Controller.worldRay(p + Vector3.new(0, 8, 0), Vector3.new(0, -60, 0))
	return if hit then hit.Position else p
end

----- The casts -----
local ready: { [string]: number } = {}
local lastWay: { [string]: string } = {}
local lash = { at = 0, ix = 0 }
local pending = nil -- a cast pressed a moment early, tried again for a breath

-- the Nature's speed on a cooldown (ThornServer.cast: def.cooldown * nature.cool)
local function natureCool(): number
	return (Thorn.natureOf(player.Character, player) or {}).cool or 1
end

Hud.thorn = function(bank: string, k: number): (string?, number, number, number)
	local id = player:GetAttribute(Thorn.slotAttr(bank, k))
	local def = id and Thorn.ABILITIES[id]
	local have = player:GetAttribute("Ember") or 0
	if not def then
		return id, 0, have, 0
	end
	local _, spare = Thorn.rest(player, def.cooldown * natureCool())
	return id, math.max(0, (ready[id] or 0) - spare - os.clock()), have, Thorn.cost(player, def)
end
-- (the phial's cost notch: the first lancet of the bank you have up)
Hud.spell = function(): (string?, number, number, number)
	return Hud.thorn(Rood.bank, 1)
end

-- where a cast lands, worked out as the server works it
local function targetOf(def, root: BasePart, aim: Vector3, dir: Vector3): Vector3
	if not def.range then
		return aim
	end
	if def.shape == "mine" and (aim - root.Position).Magnitude > def.range then
		return groundBelow(root.Position + dir * 2)
	end
	local off = flat(aim - root.Position)
	if off.Magnitude > def.range then
		off = off.Unit * def.range
	end
	return groundBelow(root.Position + off + Vector3.new(0, aim.Y - root.Position.Y, 0))
end

Thornwork.weaveCast = nil :: ((number) -> ())? -- (set by DemoClient.Weave: Z X C V while the Weave bank is up)

function Thornwork.cast(k: number)
	if Rood.bank == "weave" then
		if Thornwork.weaveCast then
			Thornwork.weaveCast(k)
		end
		return
	end
	local character, _, root, animator = Controller.body()
	if not character or not root or not animator then
		return
	end
	local id = player:GetAttribute(Thorn.slotAttr(Rood.bank, k))
	local def = id and Thorn.formed(Thorn.rowOf(player, id), player:GetAttribute("Star") or 0, Thorn.curveOf(player))
	if not def or (def.kind == "offense" and character:GetAttribute("Sheathed")) then
		Kit.sound("click", nil, 0.25, 0.5) -- (an empty or locked lancet; or the blade put away: no attacks, the thorn's neither)
		return
	end
	if not Controller.canAct() then
		pending = { k = k, t = os.clock() }
		return
	end
	pending = nil
	local cool = natureCool()
	local rest, spare = Thorn.rest(player, def.cooldown * cool)
	if os.clock() < (ready[id] or 0) - spare then
		Kit.sound("click", nil, 0.25, 0.6)
		return
	end
	-- (pass 26: past an empty pool, the body pays; never for a heal, as ThornServer.cast refuses it)
	if not DemoConfig.LINE.afford(player, Thorn.cost(player, def), def.heal ~= nil) then
		Kit.sound("click", nil, 0.25, 0.5)
		if Hud.emberShort then
			Hud.emberShort()
		end
		return
	end
	-- the lash's chain: the next crack within a breath of the last, three to a chain (as ThornServer counts)
	local chain = 1
	if def.chain then
		if os.clock() - lash.at < 1.25 and lash.ix < def.chain then
			chain = lash.ix + 1
		end
		lash.at, lash.ix = os.clock(), chain
	end
	if def.chain and chain >= def.chain then
		rest = Thorn.rest(player, def.chainCooldown * cool)
	end
	ready[id] = (if spare > 0 then math.max(os.clock(), ready[id] or 0) else os.clock()) + rest
	Controller.stopBlock()
	-- the way out of the body (Thorn.VARIANTS): never the same twice running, the blade only while one is drawn
	local way = nil
	local ways = Thorn.VARIANTS[id]
	if ways then
		local held = character:FindFirstChild("Weapon")
		local armed = not character:GetAttribute("Sheathed") and held ~= nil and held:FindFirstChild("Blade") ~= nil
		local pool = {}
		for _, w in ways do
			if (w ~= "blade" or armed) and (w ~= lastWay[id] or #ways == 1) then
				table.insert(pool, w)
			end
		end
		way = if #pool > 0 then pool[math.random(1, #pool)] else ways[1]
		-- (a Bloodmark's sprout spot, where this power can leave the body that way: looks only)
		local mark = Rolls.BY.mark[player:GetAttribute("Mark") or ""]
		if mark and table.find(ways, mark.sprout) and (mark.sprout ~= "blade" or armed) then
			way = mark.sprout
		end
		lastWay[id] = way
		local forced = player:GetAttribute("DebugWay") -- (Studio: try one way on purpose)
		if typeof(forced) == "string" and table.find(ways, forced) and game:GetService("RunService"):IsStudio() then
			way = forced
		end
	end
	local aim = Controller.aimPoint()
	local facing = flat(aim - root.Position)
	State.combat("Cast", id, aim, way)
	local length = math.max(0.4, def.windup + 0.3)
	local wayAnim = way and WAY_ANIM[def.anim] and WAY_ANIM[def.anim][way]
	local track = (wayAnim and trackOf(animator, wayAnim)) or trackOf(animator, def.anim)
	if track then
		track:Play(0.05, 1, if track.Length > 0 then track.Length / length else 1)
	end
	Controller.begin("spell", length, math.max(def.windup + 0.04, length * 0.7), track)
	if facing.Magnitude > 0.1 then
		CameraRig.faceOverride = facing -- (after begin, which clears it; the camera rig turns the body)
	end
	Rood.used(k)
	local from = root.Position + root.CFrame.LookVector * 1.2 + Vector3.new(0, 1.1, 0)
	local dir = flat(aim - from)
	dir = if dir.Magnitude > 0.5 then dir.Unit else flat(root.CFrame.LookVector).Unit
	ThornFx.cast(character, id, from, dir, targetOf(def, root, aim, dir), chain, true, way)
end

local KEYS = { [Enum.KeyCode.Z] = 1, [Enum.KeyCode.X] = 2, [Enum.KeyCode.C] = 3, [Enum.KeyCode.V] = 4 }
UserInputService.InputBegan:Connect(function(input, processed)
	local k = KEYS[input.KeyCode]
	if k and not processed and not UserInputService:GetFocusedTextBox() and Controller.free() then
		Thornwork.cast(k)
	end
end)

-- everyone's thorn, drawn on every screen
State.fxHandlers.Thorn = function(character, id, from, dir, target, chain, way)
	ThornFx.cast(character, id, from, dir, target, chain, nil, way)
end
State.fxHandlers.ThornHit = function(character, id, foe, final)
	ThornFx.hit(character, id, foe, final)
end
State.fxHandlers.ThornLand = function(character, id, what)
	ThornFx.land(character, id, what)
end
State.fxHandlers.Agile = function(character, kind, a)
	if character ~= player.Character then
		ThornFx.agile(character, kind, a)
	end
end

-- the thorn in a plain jump: a briar kicks off the ground out of the sole (Controller.jumpPress calls this)
Controller.hop = function()
	local character = Controller.body()
	if character then
		ThornFx.agile(character, "hop")
		tell("hop")
	end
end

----- Rootdash / Petalstep (Q in the air) -----
local dashed = false -- (once a leap)
Controller.claimQ = function(): boolean
	local character, humanoid, root = Controller.body()
	if not humanoid or not root or grounded(humanoid) or dashed or not Controller.canAct() or not Controller.dodgeReady() then
		return false
	end
	-- (the Briar's own blink: a Briar thorn blinks, the rest dash)
	local id = if knows("petalstep") and Thorn.natureKey(player.Character, player) == "noble" then "petalstep" elseif knows("rootdash") then "rootdash" else nil
	if not id then
		return false
	end
	dashed = true
	-- (one cooldown with the roll, spanning landings: Space+Q hammered can't chain dash, land, roll, dash)
	Controller.dodgeRest(2.2)
	pose("Blink", 0.04)
	local dir = flat(humanoid.MoveDirection)
	if dir.Magnitude < 0.1 then
		dir = flat(workspace.CurrentCamera.CFrame.LookVector)
	end
	dir = dir.Unit
	if id == "petalstep" then
		local from = root.Position
		local reach = Thorn.ABILITIES.petalstep.distance
		local hit = Controller.worldRay(from, dir * reach)
		local d = if hit then math.max(0, hit.Distance - 2) else reach
		if SA then
			Controller.SIM.kick("blink", from + dir * d, 5) -- (SA movement port: put there in the step, on both sides)
		else
		root.CFrame += dir * d
		root.AssemblyLinearVelocity = dir * 10 + Vector3.new(0, 8, 0)
		end
		ThornFx.agile(character, "petalstep", from)
		tell("petalstep", from)
	else
		Controller.push(dir, 7, 0.22, "tdash")
		ThornFx.agile(character, "dash", dir)
		tell("dash", dir)
	end
	return true
end

----- Rooted Drop (Ctrl in the air) -----
local drop = nil -- { t0 }
local grapple = nil -- { hook, at, rope, anchor, fx, t0, held, hold, target } (the swing, below; no drop out of it)
Controller.claimCtrl = function(): boolean
	local character, humanoid, root = Controller.body()
	if not humanoid or not root or grounded(humanoid) or drop or grapple or not knows("rooteddrop") or not Controller.canAct() then
		return false
	end
	if Controller.worldRay(root.Position, Vector3.new(0, -10, 0)) then
		return false -- (too near the ground to be worth it)
	end
	drop = { t0 = os.clock(), track = pose("DropDive", 0.1) }
	ThornFx.agile(character, "drop")
	tell("drop")
	return true
end

----- The grapple and the swing (RMB at a Hook Point) -----
local HOOK_RANGE, HOOK_AIM = 72, 50 -- (studs; how far off the cursor's ray, in degrees: a hook above the frame of a ground camera still counts)
local ROPE_MAX, REEL = 38, 16 -- (the longest swing, and how fast a farther hook reels you in to it: slow enough that gravity still swings you)
-- (studs/s: the swing's top speed, what a let-go carries on, and what the ground lets a reel drag you at)
local SWING_MAX, FLING_MAX, GROUND_MAX = 44, 34, 14

function Thornwork.busy(): boolean
	return grapple ~= nil or drop ~= nil
end

local function hookPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	return inst:IsA("Model") and (inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)) or nil
end

-- the Hook Point nearest the cursor, in reach and in sight
local function bestHook(root: BasePart): BasePart?
	local camera = workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local best, bestScore = nil, math.huge
	for _, inst in CollectionService:GetTagged("HookPoint") do
		local part = hookPart(inst)
		if part then
			local off = part.Position - root.Position
			local d = off.Magnitude
			if d > 6 and d < HOOK_RANGE then
				local miss = math.deg(math.acos(math.clamp(ray.Direction.Unit:Dot((part.Position - ray.Origin).Unit), -1, 1)))
				local score = miss * 8 + d * 2
				if miss < HOOK_AIM and score < bestScore then
					local from = root.Position + Vector3.new(0, 1.5, 0)
					local hit = Controller.worldRay(from, part.Position - from)
					if not hit or hit.Instance:IsDescendantOf(inst) or (hit.Position - part.Position).Magnitude < 2 then
						best, bestScore = part, score
					end
				end
			end
		end
	end
	return best
end

-- the mark on the hook you'd take: a gilt knot, and the key
local marker = Instance.new("BillboardGui")
marker.Name = "HookMark"
marker.Size = UDim2.fromOffset(46, 62)
marker.AlwaysOnTop = true
marker.LightInfluence = 0
marker.Enabled = false
marker.ResetOnSpawn = false
local knot = Instance.new("ImageLabel")
knot.BackgroundTransparency = 1
knot.Size = UDim2.fromOffset(40, 40)
knot.Position = UDim2.fromOffset(3, 0)
knot.Image = "rbxassetid://109015500613975"
knot.ImageColor3 = Color3.fromRGB(232, 196, 120)
knot.Parent = marker
local keyLabel = Instance.new("TextLabel")
keyLabel.BackgroundTransparency = 1
keyLabel.Size = UDim2.new(1, 0, 0, 18)
keyLabel.Position = UDim2.fromOffset(0, 42)
keyLabel.Font = Enum.Font.Fantasy
keyLabel.TextSize = 16
keyLabel.TextColor3 = Color3.fromRGB(236, 222, 190)
keyLabel.TextStrokeTransparency = 0.3
keyLabel.Text = "RMB"
keyLabel.Parent = marker
marker.Parent = player:WaitForChild("PlayerGui")
local shownHook: BasePart? = nil
local nextHookScan = 0

-- (fromAction: the Controller ended the swing's action itself, so there's nothing to retire)
local function endGrapple(fromAction: boolean?)
	local g = grapple
	grapple = nil
	if not g then
		return
	end
	for _, key in { "rope", "anchor" } do
		if g[key] then
			g[key]:Destroy()
		end
	end
	g.fx.on = false
	if SA then
		Controller.SIM.release("swing")
	end
	unpose(g.hold, 0.2)
	CameraRig.faceOverride = nil
	local body, humanoid = Controller.body()
	if humanoid and humanoid.PlatformStand and not (body and body:GetAttribute("Downed")) then -- (a downed body's ragdoll is the server's)
		humanoid.PlatformStand = false
		if humanoid.Health > 0 then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
	if not fromAction then
		Controller.begin("grapple", 0, 0) -- (a zero-length action retires the swing's next frame)
	end
end

Controller.claimRMB = function(): boolean
	local character, humanoid, root = Controller.body()
	local hook = shownHook
	if not hook or not root or not humanoid or grapple or not knows("grapple") or not Controller.free() or CameraRig.lockTarget then
		return false
	end
	local mover = root:FindFirstChild("DemoMove")
	if not mover then
		return false
	end
	Controller.stopBlock()
	-- the rope goes on at once, at the length it lands at: nothing sets your speed, gravity swings you.
	-- A hook past ROPE_MAX reels you in to it; from the ground it takes up enough that the arc's low point
	-- clears the ground you stand on, and you hop off it so the reel lifts rather than drags.
	local at = hook.Position
	local dist = (at - root.Position).Magnitude
	local fromGround = grounded(humanoid)
	-- the arc's low point hangs under the hook and must clear the ground there and where you stand (root 3.5 up)
	local under = Controller.worldRay(at - Vector3.new(0, 3, 0), Vector3.new(0, -80, 0))
	local floor = math.max(if under then under.Position.Y else at.Y - 80, groundBelow(root.Position).Y)
	-- (the low point hangs the root 6 up, feet a few studs clear: at 3.5 the whole arc scraped the floor)
	local clear = at.Y - floor - 6
	if clear < 6 then
		return false -- (too low to swing from)
	end
	local anchor = Instance.new("Attachment")
	anchor.Parent = hook
	anchor.WorldPosition = at
	local rope = Instance.new("RopeConstraint")
	rope.Attachment0 = mover
	rope.Attachment1 = anchor
	rope.Length = dist -- (not min(dist, ROPE_MAX) outright: that snaps you the difference in one step)
	rope.Restitution = 0
	rope.Enabled = not SA -- (SA: only its length is read here; the step holds the body to the hook, FightSim)
	rope.Parent = root
	-- the humanoid's air control brakes toward MoveDirection * WalkSpeed (zero here) and kills the pendulum:
	-- on the rope the body is only a weight (CameraRig still turns it upright each step)
	humanoid.PlatformStand = true
	if SA then
		Controller.SIM.kick("hook", at, 7) -- (the hop off the ground comes with it)
	elseif fromGround then
		root.AssemblyLinearVelocity += Vector3.new(0, 18, 0)
	end
	grapple = { hook = hook, at = at, rope = rope, anchor = anchor, target = math.max(4, math.min(dist, ROPE_MAX, clear)), fx = ThornFx.tether(character, at) or {}, t0 = os.clock(), held = true, ground = fromGround }
	Controller.begin("grapple", 8, 0, nil, function()
		endGrapple(true)
	end)
	grapple.hold = pose("GrappleHold", 0.1)
	dashed = false
	tell("grapple", at)
	return true
end
Controller.releaseRMB = function()
	if grapple then
		grapple.held = false
	end
end

----- Each frame -----
local snatchAt = 0

local function step(dt: number)
	local character, humanoid, root, animator = Controller.body()
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		endGrapple()
		unpose(drop and drop.track)
		drop = nil
		return
	end
	local onGround = grounded(humanoid)
	if onGround then
		dashed = false
	end

	-- a cast pressed during a swing goes as soon as the swing lets it
	if pending and os.clock() - pending.t < 0.35 and Controller.canAct() then
		Thornwork.cast(pending.k)
	elseif pending and os.clock() - pending.t >= 0.35 then
		pending = nil
	end

	-- the hook you'd take
	if os.clock() >= nextHookScan then
		nextHookScan = os.clock() + 0.1
		shownHook = if knows("grapple") and not grapple and Controller.free() and not CameraRig.lockTarget then bestHook(root) else nil
		marker.Adornee = shownHook
		marker.Enabled = shownHook ~= nil
	end
	if marker.Enabled then
		knot.Rotation = (os.clock() * 40) % 360
	end

	-- Rooted Drop: vines spear down and brake you, then you plunge and slam
	if drop then
		if onGround or os.clock() - drop.t0 > 3 then
			unpose(drop.track, 0.05)
			drop = nil
			pose("DropSlam", 0.03)
			local at = root.Position - Vector3.new(0, 3, 0)
			ThornFx.agile(character, "slam", at)
			tell("slam", at)
		else
			local v = if os.clock() - drop.t0 < 0.14 then Vector3.new(0, 2, 0) else Vector3.new(0, -120, 0)
			if SA then
				Controller.SIM.want("drop", v)
			else
				root.AssemblyLinearVelocity = v
			end
		end
	end

	-- the grapple: a pendulum on the vine while RMB is held; let go and you fly on at the speed you had
	if grapple then
		local g = grapple
		local t = os.clock() - g.t0
		local off = g.at - root.Position
		local dist = off.Magnitude
		local v = root.AssemblyLinearVelocity
		-- (the vine never runs through stone: a rope line cut by a wall's edge lets go instead of dragging you up its face)
		local cut = dist > 3 and Controller.worldRay(root.Position, off * ((dist - 2) / dist))
		if cut and (cut.Instance == g.hook or cut.Instance:IsDescendantOf(g.hook) or (cut.Position - g.at).Magnitude < 3) then
			cut = nil
		end
		if not g.hook.Parent or not g.rope.Parent or not Controller.free() or (cut and t > 0.15) then
			endGrapple()
		elseif not g.held and t > 0.2 then
			endGrapple()
			local h = flat(v)
			if h.Magnitude > FLING_MAX then
				h = h.Unit * FLING_MAX
			end
			local out = h + Vector3.new(0, if v.Y > 0 then math.min(FLING_MAX, v.Y + math.min(6, v.Y)) else v.Y, 0)
			if SA then
				Controller.SIM.kick("fling", out)
			else
				root.AssemblyLinearVelocity = out
			end
			Kit.sound("swing", root, 0.4, 0.8)
		elseif (onGround and t > 0.5 and dist < g.rope.Length - 0.5) or t > 8 then -- (landed: the rope's gone slack)
			endGrapple()
		else
			-- the reel: the body is drawn up the vine till it hangs at a length whose arc clears the ground (a winch
			-- couldn't lift a PlatformStand body off the floor, it dragged it); the rope only ever shortens behind it
			local reeling = dist > g.target + 0.5
			if reeling and dist > 1 then
				-- (the winch takes up over a third of a second and eases off over the last studs: no snap from rest, no
				-- stop dead under the hook that the taut rope then bounces)
				-- (off the ground the winch must lift you clear before the arc's low point drags you over the floor: a
				-- stronger reel there; hung in the air, a gentle one, so gravity still swings you)
				local want = if g.ground then math.min(REEL * 2 * math.min(1, 0.25 + t / 0.5), (dist - g.target) * 3)
					else math.min(REEL * math.min(1, 0.25 + t / 0.8), (dist - g.target) * 1.5)
				local along = v:Dot(off / dist)
				if along < want then
					v += off / dist * (want - along)
				end
				g.rope.Length = math.max(g.target, math.min(g.rope.Length, dist))
			end
			-- (W A S D pump along the swing only, and only below the hook: it swings, it doesn't fly)
			if dist > 1 and off.Y > 0 then
				local axis = off / dist
				local move = humanoid.MoveDirection
				v += (move - axis * move:Dot(axis)) * 18 * dt
			end
			-- a body on a vine: held under a top speed, carried (not dragged) while the reel lifts it off the ground,
			-- and a wall ahead takes the speed into it instead of the body slamming and jittering on it
			local h = flat(v)
			if onGround and h.Magnitude > GROUND_MAX then -- (reeling too: lifted off the floor first, never dragged along it)
				v = h.Unit * GROUND_MAX + Vector3.new(0, v.Y, 0)
			end
			if v.Magnitude > SWING_MAX then
				v = v.Unit * SWING_MAX
			end
			local wall = v.Magnitude > 1 and Controller.worldRay(root.Position, v * 0.1)
			-- (the hook itself isn't a wall: taking its normal off flipped the body up and down under it)
			if wall and (wall.Instance == g.hook or (wall.Position - g.at).Magnitude < 3) then
				wall = nil
			end
			if wall and math.abs(wall.Normal.Y) < 0.7 and v:Dot(wall.Normal) < 0 then
				v -= wall.Normal * v:Dot(wall.Normal)
			end
			if SA then
				Controller.SIM.want("swing", v)
			else
				root.AssemblyLinearVelocity = v
			end
			local face = flat(v)
			if face.Magnitude > 1 then
				CameraRig.faceOverride = face
			end
			g.fx.slack = g.rope.Length - dist
		end
	end

	-- Ledge Snatch: falling past a ledge you were going for, a vine catches it
	if not onGround and not grapple and not drop and root.AssemblyLinearVelocity.Y < -6
		and humanoid.MoveDirection.Magnitude > 0.3 and os.clock() > snatchAt and knows("ledgesnatch") and Controller.canAct()
		and os.clock() - (Controller.jumpAt or 0) >= 0.4 then -- (not the jump you just made: that's the vault's)
		snatchAt = os.clock() + 0.1
		if Controller.traverse(true) then
			local ledge = root.Position + flat(humanoid.MoveDirection).Unit * 2 + Vector3.new(0, 3, 0)
			ThornFx.agile(character, "snatch", ledge)
			pose("Snatch", 0.04)
			tell("snatch", ledge)
		end
	end
end

-- Studio only: test tools can't press Tab, so DebugThorn = "support:2" turns the rose and casts that lancet
if RunService:IsStudio() then
	player:GetAttributeChangedSignal("DebugThorn"):Connect(function()
		local v = player:GetAttribute("DebugThorn")
		local bank, k = nil, nil
		if typeof(v) == "string" then
			bank, k = v:match("^(%a+):(%d)$")
		end
		if bank then
			player:SetAttribute("DebugThorn", nil)
			Rood.setBank(bank)
			Thornwork.cast(tonumber(k))
		end
	end)
end

RunService.Heartbeat:Connect(function(dt)
	local ok, err = pcall(step, dt)
	if not ok then
		warn("[Thornwork] " .. tostring(err))
	end
end)

-- (pass 26, the dev panel's showcase) a Rooted Drop from where you hang, as if Ctrl were pressed in the air
function Thornwork.showDrop(): boolean
	return Controller.claimCtrl()
end

return Thornwork