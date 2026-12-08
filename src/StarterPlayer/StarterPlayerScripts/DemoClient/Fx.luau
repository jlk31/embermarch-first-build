--!nonstrict
-- Fx
-- Turns the server's word into something you can see and hear: the glint before an enemy
-- swings (red when it can't be blocked), parries, rolls through a blade, bone piles leaping into
-- skeletons, skeletons bursting into bones, the Champion's arrival and fall, blows on players (PvP),
-- and the NPCs' kicks, slams, shoves and barks.

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local DemoConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("DemoConfig"))
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local CameraRig = require(script.Parent.CameraRig)
local Hud = require(script.Parent.Hud)
local Controller = require(script.Parent.Controller)
local Rubble = require(script.Parent.Debris) -- (the pooled chunks; `Debris` here is the service)
require(script.Parent.SwordSfx) -- (registers the SK_ takes used below; polish 2)
local Cloth = require(script.Parent.Cloth)

local Fx = {}
Fx.died = Instance.new("BindableEvent")

local player = Players.LocalPlayer
local C = Kit.C
local Ui = Kit.Ui
local STAR = Kit.ART.flare
local LIGHT = DemoConfig.FX.light -- (P8b: the effect light limits)

local function mine(character: Instance?): boolean
	return character ~= nil and character == player.Character
end

local function rootOf(model: Instance?): BasePart?
	return model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function visibleParts(model: Model): { BasePart }
	local out = {}
	for _, folderName in { "Bones", "Armour", "Weapon" } do
		local f = model:FindFirstChild(folderName)
		if f then
			for _, part in f:GetChildren() do
				if part:IsA("BasePart") and part.Transparency < 1 then
					table.insert(out, part)
				end
			end
		end
	end
	return out
end

-- a star of light at an attachment, the classic warning before a blow
local function glint(at: Attachment, color: Color3, size: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = STAR
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(0.3, size * 1.3), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.32)
	emitter.Speed = NumberRange.new(0)
	emitter.Rotation = NumberRange.new(0, 90)
	emitter.RotSpeed = NumberRange.new(180)
	emitter.Rate = 0
	emitter.LockedToPart = true
	emitter.ZOffset = 2
	emitter.Parent = at
	emitter:Emit(2)
	Debris:AddItem(emitter, 0.6)
end

-- a fading ghost of your body where the blade passed through
local function afterimage(character: Model)
	for _, name in { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local ghost = Instance.new("Part")
			ghost.Anchored = true
			ghost.CanCollide = false
			ghost.CanQuery = false
			ghost.CanTouch = false
			ghost.Size = if name == "Head" then Vector3.new(1.2, 1.2, 1.2) else part.Size
			ghost.CFrame = part.CFrame
			ghost.Material = Enum.Material.ForceField -- (P8b: Neon is for small cores only)
			ghost.Color = C.SOUL
			ghost.Transparency = 0.55
			ghost.Parent = workspace.CurrentCamera
			Kit.tween(ghost, 0.45, { Transparency = 1, Size = ghost.Size * 1.08 })
			Debris:AddItem(ghost, 0.5)
		end
	end
end

-- a blow turned on a raised guard (NPCs; players come through Blocked)
local function guarded(model: Model?)
	local root = rootOf(model)
	if root then
		local at = root.Position + root.CFrame.LookVector * 1.6 + Vector3.new(0, 0.8, 0)
		Kit.steel(at, 8, 26)
		Kit.flash(at, Color3.fromRGB(255, 220, 170), 1.6, 7, 0.12)
		Kit.others("clash", root, 0.4, 0.9 + math.random() * 0.2)
	end
end

local handlers = {}

function handlers.Damage(model: Model, amount: number, kind: string, by: number?, art: string?)
	if not model then
		return
	end
	if art and by == player.UserId then
		Controller.artHit(model, art)
	end
	Hud.enemyHit(model)
	local root = rootOf(model)
	if not root then
		return
	end
	if amount > 0 then
		Hud.number(root.Position + Vector3.new(0, 2.6, 0), amount, kind)
	end
	local recent = Controller.recentHits[model]
	local atk = by and by ~= player.UserId and game:GetService("Players"):GetPlayerByUserId(by)
	if atk and game:GetService("Players"):GetPlayerFromCharacter(model) and (require(script.Parent.SwordSfx) :: any).pfx(atk.Character) then
		return -- (polish 3: somebody's kit-sword blow rings once, its own take in Hurt / SwordSfx.others; the old "slice" here doubled it)
	end
	if not recent or os.clock() - recent > 0.5 then
		-- (a blow of yours the server is telling you of, or somebody else's: theirs is only heard)
		Controller.impact(model, root.Position + Vector3.new(0, 0.6, 0), false, kind == "crit", by ~= player.UserId)
	end
end

----- The parry window's shine -----
-- One cue per blade, made the first time it swings and kept on it: a beam hilt to tip, a light at the
-- tip and two layered glints. It ramps up to peak the moment your parry window opens (your own
-- weapon's block.parryWindow before contact), holds through the window, and dies at contact.
local WHITE = Color3.fromRGB(255, 244, 214)
local RED = Color3.fromRGB(255, 40, 30)
local AMBER = Color3.fromRGB(255, 170, 60) -- (a guard-breaker: blockable, but the guard snaps; parry or roll)
-- strong keys: a weak Instance key drops whenever Lua lets go of the wrapper, so every wind-up built a new cue
local cues: { [BasePart]: any } = {}
local function cueOf(blade: BasePart)
	local cue = cues[blade]
	if cue and cue.beam.Parent then
		return cue
	end
	local bottom, top = blade:FindFirstChild("TrailBottom"), blade:FindFirstChild("TrailTop")
	if not (bottom and top and bottom:IsA("Attachment") and top:IsA("Attachment")) then
		return nil
	end
	local beam = Instance.new("Beam")
	-- (polish 12-08: the shine sits on the outer edge, inside the steel, and doesn't bloom; still the PvP read)
	beam.Attachment0, beam.Attachment1 = blade:FindFirstChild("TrailCoreIn") or bottom, top
	beam.LightEmission, beam.LightInfluence = 0.4, 0
	beam.Texture = ""
	beam.FaceCamera = true
	beam.ZOffset = 1
	beam.Width0, beam.Width1 = 0.08, 0.04
	beam.Enabled = false
	beam.Parent = blade
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Shadows, light.Enabled = 6, 0, false, false
	light.Parent = top
	local function layer(size: number, rot: number, fade: number): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = STAR
		e.LightEmission, e.LightInfluence = 0.5, 0
		e.Rate = 0
		e.LockedToPart = true
		e.ZOffset = 2
		e.Speed = NumberRange.new(0)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(0.3, size * 1.3), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(fade, 1)
		e.Rotation = NumberRange.new(rot)
		e.RotSpeed = NumberRange.new(90)
		e.Lifetime = NumberRange.new(0.4)
		e.Parent = top
		return e
	end
	-- (a large soft core under a small hard star turned across it)
	cue = { beam = beam, light = light, core = layer(0.8, 0, 0.45), star = layer(0.8, 45, 0), token = 0 }
	cues[blade] = cue
	local function drop()
		if cues[blade] == cue then
			cues[blade] = nil
		end
	end
	blade.Destroying:Once(drop)
	blade.AncestryChanged:Connect(function(_, parent)
		if not parent then
			drop()
		end
	end)
	return cue
end

-- plays the cue; returns the seconds until its ramp begins
local function shine(cue, unblockable: boolean, windup: number, tint: Color3?): number
	cue.token += 1
	local token = cue.token
	local character = player.Character
	local weapon = DemoConfig.WEAPONS[character and character:GetAttribute("Weapon") or ""] or DemoConfig.WEAPONS.longsword
	local window = weapon and weapon.block and weapon.block.parryWindow or 0.2
	local ramp = if unblockable then 0.35 else 0.15
	local fade = if unblockable then 0.5 else 0.3
	local peak = if unblockable then LIGHT.tell * 1.5 else LIGHT.tell -- (unblockable keeps a brighter step, not only its colour)
	local color = if tint then tint elseif unblockable then RED else WHITE
	local now0 = os.clock()
	local hit = now0 + windup
	local open = hit - window
	local from = open - ramp
	cue.beam.Color = ColorSequence.new(color)
	cue.light.Color = color
	cue.light.Range = if unblockable then 10 else 6
	cue.core.Color = ColorSequence.new(color)
	cue.star.Color = ColorSequence.new(color)
	local glinted = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if cue.token ~= token or not cue.beam.Parent then
			conn:Disconnect()
			return
		end
		local now = os.clock()
		local k, band = 0, nil
		if now >= hit then
			local v = (now - hit) / fade
			if v >= 1 then
				cue.beam.Enabled, cue.light.Enabled = false, false
				conn:Disconnect()
				return
			end
			k = 2 ^ (-10 * v) -- (Expo-Out)
		elseif now >= open then
			k = 1
		elseif now >= from then
			local u = (now - from) / ramp
			k = u * u -- (Quad-In, peaking as the window opens)
			band = if unblockable then nil else 0.1 + 0.8 * u
		end
		if now >= open and not glinted then
			glinted = true
			cue.core:Emit(1)
			cue.star:Emit(1)
		end
		cue.beam.Enabled = k > 0.01
		cue.light.Enabled = k > 0.01
		cue.light.Brightness = math.min(k * peak, 1.2)
		if band then
			-- (a bright band running hilt to tip over a faint blade)
			local lo, hi = 1 - k * 0.3, 1 - k * 0.7
			cue.beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, lo),
				NumberSequenceKeypoint.new(band - 0.08, lo),
				NumberSequenceKeypoint.new(band, hi),
				NumberSequenceKeypoint.new(band + 0.08, lo),
				NumberSequenceKeypoint.new(1, lo),
			})
		else
			cue.beam.Transparency = NumberSequence.new(1 - k * 0.7)
		end
	end)
	return math.max(0, from - now0)
end

function handlers.Telegraph(model: Model, cueKind: any, windup: number?, target: Model?)
	local unblockable = cueKind == true
	local tint = if unblockable then RED elseif cueKind == "break" then AMBER else WHITE
	local held = model and model:FindFirstChild("Weapon")
	local blade = held and held:FindFirstChild("Blade")
	local tip = blade and blade:FindFirstChild("TrailTop")
	local root = rootOf(model)
	-- (wound up at you from outside 120 degrees of the camera's forward: the screen's edge on its side
	-- says so at once, in the cue's colour; one in front has its glint and nothing more)
	local cam = workspace.CurrentCamera
	local you = mine(target) and rootOf(target)
	if root and cam and you then
		local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		local d = (root.Position - you.Position) * Vector3.new(1, 0, 1) -- (from you, not the lens: a foe at your back stands in front of the camera)
		if look.Magnitude > 0.01 and d.Magnitude > 0.01 then
			local a = math.deg(math.atan2(d:Dot(cam.CFrame.RightVector), d:Dot(look.Unit)))
			if math.abs(a) > 60 then
				Hud.edge(if math.abs(a) > 135 then 2 elseif a > 0 then 4 else 3, tint)
			end
		end
	end
	local function warnDrum()
		if unblockable and root then
			(require(script.Parent.SwordSfx) :: any).skill("unblockable", root, 0.8) -- (polish 12-08: its own stinger, not a drum)
			Hud.hurt(0) -- a red breath at the screen's edge: don't guard, move
		end
	end
	local cue = if blade and blade:IsA("BasePart") and typeof(windup) == "number" and windup > 0 then cueOf(blade) else nil
	if cue then
		task.delay(shine(cue, unblockable, windup :: number, tint), warnDrum)
		return
	end
	-- (no windup or no trail attachments: the old glint)
	windup = windup or 0
	local function show()
		if tip then
			glint(tip, tint, if unblockable then 3.2 else 2.2)
		elseif root then
			Kit.spark(root.Position + Vector3.new(0, 2.5, 0), C.BONE, 6, 4)
		end
		warnDrum()
	end
	task.delay(math.max(0, (windup :: number) * 0.3), show)
end

function handlers.Parry(character: Model, attacker: Model)
	if mine(character) then
		Controller.parried()
	else
		local root = rootOf(character)
		if root then
			local at = root.Position + Vector3.new(0, 1, 0) + root.CFrame.LookVector * 1.5
			Kit.steel(root.Position + Vector3.new(0, 1, 0), 14, 36)
			Kit.parryFx(at)
			Kit.flash(at, Color3.fromRGB(255, 236, 200), 3, 10, 0.16, LIGHT.tell) -- (the attacker's parry read, as bright as the defender's)
			if not (require(script.Parent.SwordSfx) :: any).others(character, "parry", root, 0.6) then
				Kit.sound("clash", root, 0.4, 1.2)
			end
		end
	end
	if attacker then
		if mine(character) then
			Controller.check(attacker, 0.2) -- (the man whose blade you turned, stopped dead for a beat)
		end
		Kit.highlight(attacker, Color3.fromRGB(255, 244, 222), 0.25)
	end
end

-- (PvP) your blow was parried by another player: staggered, your blade held a beat by the server
-- (also your own breaker art that moved no one or was met: `hold` is its stagger)
function handlers.Parried(attacker: Model, defender: Model?, hold: number?)
	-- (the clash itself is the defender's Parry, sent to every screen: this is only the stagger)
	if mine(attacker) then
		Controller.deflected(hold, defender ~= nil)
	end
end

-- (PvP) a player riposted through another player's broken guard
function handlers.Riposted(victim: Model, attacker: Model)
	local root = rootOf(victim)
	if root then
		Kit.steel(root.Position + Vector3.new(0, 1, 0), 20, 40)
		if not (require(script.Parent.SwordSfx) :: any).others(attacker, "hit_flesh", root, 0.8) then -- (polish 2: the blade's own bite; the crit stinger comes with its Damage)
			Kit.sound("clangBig", root, 0.7, 0.9)
		end
	end
	if mine(attacker) or mine(victim) then
		CameraRig.shake(0.3)
	end
end

function handlers.Blocked(character: Model, attacker: Model, taken: number, breaks: boolean?)
	if mine(character) then
		Controller.blocked(taken, breaks)
		local root = rootOf(character)
		if root then
			local at = root.Position + root.CFrame.LookVector * 1.6 + Vector3.new(0, 0.8, 0)
			if not breaks then -- (Controller.blocked plays the guard break itself)
				Kit.flash(at, Color3.fromRGB(255, 220, 170), 1.6, 7, 0.12)
			end
		end
		local from = rootOf(attacker)
		if from then
			Hud.hitFrom(from.Position, true)
		end
	elseif os.clock() - (Controller.brokeAt[character] or -math.huge) > 0.1 then
		guarded(character) -- (another player's guard, struck by you or anyone; the blow that snapped it rang in Broken)
	end
end

function handlers.Hurt(character: Model, attacker: Model, damage: number, downing: boolean?)
	local root = rootOf(character)
	Controller.hurtBy = { attacker, os.clock() } -- (Controller.hurt sounds the blade that struck you)
	if root then
		Kit.blood(root.Position + Vector3.new(0, 0.5, 0), nil, 8)
		if not mine(character) and not mine(attacker) and not (require(script.Parent.SwordSfx) :: any).others(attacker, "hit_flesh", root, 0.6) then -- (your own blow already rang in Controller.impact: a second take here broke its no-repeat)
			Kit.others("slice", root, 0.3, 1.1)
		end
	end
	if mine(character) then
		Controller.hurt(damage)
		local from = rootOf(attacker)
		if from and not downing then -- (a blow that downs you: the downed screen says it all)
			Hud.hitFrom(from.Position)
		end
	end
	-- (PvP: the number and impact over the struck player come with the server's Damage, not here)
end

-- (pass 26) blood drawn past an empty pool: the vines take it from the body
function handlers.Overdraw(character: Model, take: number)
	local root = rootOf(character)
	if root then
		Kit.blood(root.Position + Vector3.new(0, 0.6, 0), nil, math.clamp(math.floor(4 + take / 3), 4, 16))
		Kit.sound("SK_thornguard", root, 0.35) -- (polish 2: was grind, the "tombstone")
	end
	if mine(character) then
		Hud.emberShort()
	end
end

function handlers.Dodged()
	local character = player.Character
	if character then
		afterimage(character)
		Kit.sound("whoosh", rootOf(character), 0.45, 1.25)
	end
end

local brokenHinted = false
function handlers.Broken(model: Model)
	local root = rootOf(model)
	if not root then
		return -- (nil: a foe not streamed here, as in another player's Wall)
	end
	Controller.brokeAt[model] = os.clock() -- (riposteTarget's clock for another player's snapped guard)
	if mine(model) then
		Controller.guardBroken() -- (a second snap inside the first changes no attribute: this is how we hear it)
	end
	Kit.steel(root.Position + Vector3.new(0, 1, 0), 24, 40)
	if not mine(model) then -- (our own snap rings in Controller's guardBroken: one ring, not two)
		(require(script.Parent.SwordSfx) :: any).skill("guard_break", root, 0.85) -- (polish 2: was clangBig + SwordClash)
	end
	CameraRig.shake(0.25)
	if not brokenHinted and not mine(model) then
		brokenHinted = true
		Hud.note("A broken guard. Close in and strike to riposte.", C.GOLD)
	end
end

function handlers.Rise(model: Model, pile: Model, duration: number)
	if not model or not pile then
		return
	end
	local targets = {}
	for _, part in visibleParts(model) do
		targets[part.Name] = part
	end
	for _, folderName in { "Bones", "Armour", "Weapon" } do
		local f = model:FindFirstChild(folderName)
		if f then
			for _, part in f:GetChildren() do
				targets[part.Name] = part
			end
		end
	end
	local root = rootOf(model)
	if root then
		Kit.sound("bone", root, 0.7, 0.7)
		Kit.puff(root.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(90, 84, 78), 12, 1.4)
	end
	local i = 0
	for _, bone in pile:GetChildren() do
		local target = targets[bone.Name]
		if not bone:IsA("BasePart") or not target then
			continue
		end
		i += 1
		local flyer = bone:Clone()
		flyer.Parent = workspace.CurrentCamera
		bone.LocalTransparencyModifier = 1
		local delay = i * 0.07
		task.delay(delay, function()
			local mid = flyer.CFrame:Lerp(target.CFrame, 0.5) + Vector3.new(0, 2.5, 0)
			Kit.tween(flyer, duration * 0.3, { CFrame = mid * CFrame.Angles(math.random() * 3, math.random() * 3, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.wait(duration * 0.3)
			Kit.tween(flyer, duration * 0.3, { CFrame = target.CFrame }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			task.wait(duration * 0.3)
			Kit.sound("bone", flyer, 0.35, 1.2)
			-- hold the bone in place until the server's skeleton shows, then let go
			local t0 = os.clock()
			while flyer.Parent and target.Parent and target.Transparency >= 1 and os.clock() - t0 < 1.5 do
				flyer.CFrame = target.CFrame
				task.wait()
			end
			flyer:Destroy()
		end)
	end
end

function handlers.Shatter(model: Model)
	if not model then
		return
	end
	local root = rootOf(model)
	local center = if root then root.Position else model:GetPivot().Position
	Kit.sound("boneBig", root, 0.9, 0.9)
	Kit.puff(center, C.BONE, 14, 1.2)
	for _, part in visibleParts(model) do
		local piece = part:Clone()
		piece:ClearAllChildren()
		piece.Anchored = false
		piece.CanCollide = true
		piece.CanQuery = false
		piece.Massless = false
		piece.CFrame = part.CFrame
		piece.Parent = workspace
		local away = (part.Position - center)
		local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
		piece.AssemblyLinearVelocity = dir * (8 + math.random() * 10) + Vector3.new(0, 12 + math.random() * 10, 0)
		piece.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 20
		task.delay(4 + math.random(), function()
			Kit.tween(piece, 1.5, { Transparency = 1 })
		end)
		Debris:AddItem(piece, 7)
	end
end

function handlers.BossStart(model: Model, name: string, subtitle: string)
	Hud.boss(model, name, subtitle)
	CameraRig.shake(0.3)
	-- (a few frames on: the boss's body arriving is already that frame's work)
	task.delay(0.1, function()
		Hud.banner(name, subtitle, C.BONE, 2.6)
		Kit.sound("drum", nil, 0.8, 0.8)
	end)
	task.delay(0.2, function()
		Kit.stopLoop("wind", 2)
		Kit.loop("bossMusic", 0.55 * State.settings.music, 2)
	end)
end

function handlers.BossPhase(model: Model)
	local torso = model and model:FindFirstChild("Torso")
	if torso then
		Kit.flame(torso, 0.7, { tint = Color3.fromRGB(190, 30, 30), rate = 1.5 })
		Kit.spark(torso.Position, C.BLOOD, 40, 40, 0.6)
	end
	Kit.sound("boom", nil, 0.9, 0.8)
	CameraRig.shake(0.6)
	Hud.note("The Champion's oath burns. It moves faster now.", C.EMBER)
end

function handlers.BossEnd(won: boolean, name: string?)
	Hud.boss(nil)
	Kit.stopLoop("bossMusic", if won then 4 else 1.5)
	Kit.loop("wind", 0.25 * State.settings.music, 3)
	if won then
		Hud.banner("CHAMPION FELLED", "The crossing holds. For now.", C.GOLD, 4.5)
		Kit.sound("bell", nil, 0.7)
	end
end

function handlers.Healed(character: Model)
	local root = rootOf(character)
	if root then
		Kit.spark(root.Position, C.SOUL, 20, 8, 0.4)
		Kit.sound("flame", root, 0.4, 1.2)
	end
end

-- a blade in the back: no cry, only cloth and a breath going out
local stabTold = false
function handlers.Backstab(attacker: Model, victim: Model)
	if mine(attacker) and not stabTold then
		stabTold = true
		task.delay(1.2, function()
			Cloth.note("He's down, not dead. Grip him [G] to finish it.", C.GOLD, 3)
		end)
	end
	local torso = victim and victim:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		Kit.sound("cloth", torso, 0.5, 0.8)
		task.delay(0.42, function()
			if torso.Parent then
				Kit.sound("bone", torso, 0.3, 0.6)
				Kit.puff(torso.Position, Color3.fromRGB(120, 20, 24), 3, 0.5)
			end
		end)
	end
end

local wasDowned = false -- (this body went down before it died: Downed already played the heartbeat)
local stained = false -- (the first death stained the banner: said once, on the next body)
local ended = false -- (the line ended: the new start is named on the next body)
player.CharacterAdded:Connect(function()
	wasDowned = false
	if stained then
		stained = false
		-- (no next Wall, or only the Path Choice, which never clears it: there is none to break yet)
		local wallKey = player:GetAttribute("WallNext")
		local clear = if wallKey and wallKey ~= "choice" then "Break your next Wall to clear it." else "The next Wall is not open yet. The stain stays."
		task.delay(2.5, Hud.banner, "Your banner is stained.", "Die again and you begin from nothing. " .. clear, Color3.fromRGB(196, 52, 48), 4.5)
	end
	if ended then
		ended = false
		task.delay(2.5, Hud.banner, "A new line begins.", "Only your spins came with you.", Color3.fromRGB(196, 52, 48), 4)
	end
end)

function handlers.Died(kind: string?)
	stained = kind == "stained"
	ended = kind == "end"
	State.inControl = false
	Hud.downed(nil)
	Hud.died(kind)
	if not wasDowned then
		Kit.sound("heartbeat", nil, 0.8, 0.7)
	end
	Kit.stopLoop("bossMusic", 1)
	Fx.died:Fire()
end

function handlers.Art(character: Model, id: string, target: Model?)
	local art = DemoConfig.ARTS[id]
	-- your own arts play the moment you cast them, except one that seizes a foe the server chose
	if not mine(character) or (art and art.shape == "grab") then
		Controller.artFx(character, id, target)
	end
end

----- The downed: prompts on other bodies, and what carrying and gripping look like -----
local prompts: { [Model]: { ProximityPrompt } } = {}

local function clearPrompts(model: Model)
	for _, p in prompts[model] or {} do
		p:Destroy()
	end
	prompts[model] = nil
end

local function offerPrompts(model: Model)
	local torso = model and model:FindFirstChild("Torso")
	if mine(model) or prompts[model] or not torso or not model:GetAttribute("Downed") then
		return
	end
	local rite = DemoConfig.GRIPS[DemoConfig.styleOf(player.Character)]
	local list = {}
	local specs = { { "Grip  ·  " .. rite.name, require(game:GetService("ReplicatedStorage").Demo.Keybinds).key("Finish"), 0.7 } }
	for _, spec in specs do
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = spec[1]
		prompt.ObjectText = "Downed"
		prompt.KeyboardKeyCode = spec[2]
		prompt.HoldDuration = spec[3]
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = torso
		prompt.Triggered:Connect(function()
			State.request("Grip", model)
		end)
		table.insert(list, prompt)
	end
	prompts[model] = list
end

-- the server tags every downed body: offer the prompts the moment one exists (or streams in), and
-- take them away when it rises, dies, or streams out
CollectionService:GetInstanceAddedSignal("DemoDowned"):Connect(offerPrompts)
CollectionService:GetInstanceRemovedSignal("DemoDowned"):Connect(clearPrompts)
local function offerAll()
	for model in prompts do
		clearPrompts(model)
	end
	for _, model in CollectionService:GetTagged("DemoDowned") do
		offerPrompts(model)
	end
end
task.defer(offerAll)
-- a new body may fight in another style, with its own rite
player.CharacterAdded:Connect(function()
	task.delay(0.3, offerAll) -- (off the arrival frame, which has enough to do)
end)

function handlers.Downed(model: Model)
	local torso = model and model:FindFirstChild("Torso")
	if torso then
		Kit.sound("thud", torso, 0.7, 0.8)
		Kit.puff(torso.Position - Vector3.new(0, 1, 0), Color3.fromRGB(90, 80, 74), 6, 0.8)
	end
	if mine(model) then
		wasDowned = true
		Controller.downed(true)
		Hud.downed(model:GetAttribute("BleedEnd"))
		Kit.sound("heartbeat", nil, 0.7, 0.8)
	else
		offerPrompts(model)
	end
end

function handlers.Revived(model: Model)
	clearPrompts(model)
	local root = rootOf(model)
	if root then
		Kit.spark(root.Position, C.SOUL, 40, 10, 0.5)
		Kit.sound("flame", root, 0.6, 0.9)
	end
	if mine(model) then
		wasDowned = false
		Controller.downed(false)
		Hud.downed(nil)
		if not player:GetAttribute("InTrial") then -- (a fall in a Wall: its own banner says why you failed)
			Hud.banner("RISEN AGAIN", "The flame would not let you go.", C.SOUL, 3)
		end
	end
end

function handlers.Grip(gripper: Model, target: Model, style: string)
	clearPrompts(target)
	if mine(gripper) then
		Controller.grip(style)
	elseif mine(target) then
		local rite = DemoConfig.GRIPS[style] or DemoConfig.GRIPS.blade
		Hud.gripped(`{gripper.Name} performs {rite.name}`)
	end
end

-- the stroke of each style's rite looks and sounds its own
function handlers.GripStrike(gripper: Model, target: Model, style: string)
	local torso = target and target:FindFirstChild("Torso") :: BasePart?
	if not torso then
		return
	end
	local at = torso.Position
	if style == "noble" then
		Kit.spark(at, C.GOLD, 40, 22, 0.5)
		Kit.sound("bell", torso, 0.5, 0.8)
		Kit.sound("steel", torso, 0.6, 0.9)
	elseif style == "runaway" then
		Kit.spark(at + Vector3.new(0, 0.6, 0), Color3.fromRGB(170, 170, 176), 24, 14, 0.3)
		Kit.sound("SK_guard_break", torso, 0.6) -- (polish 2: was grind, the "tombstone")
	elseif style == "upstart" then
		Kit.spark(at, C.GOLD, 8, 6, 0.2)
		Kit.puff(at, C.BLOOD, 6, 0.4)
		Kit.sound("swing", torso, 0.6, 1.4)
		task.delay(0.6, function()
			Kit.sound("bell", torso, 0.3, 2)
		end)
	else
		Kit.puff(at, C.BLOOD, 10, 0.6)
		Kit.spark(at, C.EMBER, 16, 16, 0.3)
		Kit.sound("boneBig", torso, 0.7, 0.9)
	end
	if mine(gripper) then
		CameraRig.shake(0.35)
		CameraRig.punch(0.8)
	end
end

-- Caedmon's blood: the blow that should have put you down doesn't, once a life
function handlers.FirstFlame(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		Kit.spark(root.Position, C.GOLD, 30, 18, 0.5)
		Kit.sound("bell", root, 0.7, 0.8)
	end
	if mine(character) then
		CameraRig.shake(0.4)
		Hud.banner("The First Flame", "it does not go out. Not this once.", C.GOLD, 2.2)
	end
end

----- The NPCs' blows and words (moved from DemoClient.Folk) -----
local barks: { [Model]: BillboardGui } = {}
local playerGui = player:WaitForChild("PlayerGui")

-- a line over the head of whoever spoke
function handlers.Bark(model: Model, text: string)
	if player.Character and player.Character:GetAttribute("Downed") then
		return -- (no taunts over you while you're down: one cue on screen at a time)
	end
	local head = model and model:FindFirstChild("Head")
	local camera = workspace.CurrentCamera
	if not head or (head.Position - camera.CFrame.Position).Magnitude > 110 then
		return
	end
	if barks[model] then
		barks[model]:Destroy()
	end
	local bb = Ui.make("BillboardGui", { Size = UDim2.fromOffset(300, 46), StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0), AlwaysOnTop = true, MaxDistance = 120, LightInfluence = 0, ResetOnSpawn = false, Adornee = head, Parent = playerGui })
	local label = Ui.text({ Size = UDim2.fromScale(1, 1), TextSize = 17, TextColor3 = C.BONE, TextStrokeTransparency = 0.3, TextTransparency = 1, Text = text, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Bottom, Parent = bb })
	local face = Font.fromEnum(Ui.SERIF)
	face.Style = Enum.FontStyle.Italic
	label.FontFace = face
	barks[model] = bb
	Kit.tween(label, 0.2, { TextTransparency = 0 })
	task.delay(2.2 + #text * 0.035, function()
		if bb.Parent then
			Kit.tween(label, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
			Debris:AddItem(bb, 0.55)
			if barks[model] == bb then
				barks[model] = nil
			end
		end
	end)
end

-- a sword raised against you: the scrape of it, a glint
function handlers.SteelOut(model: Model)
	local held = model and model:FindFirstChild("Weapon")
	local blade = held and held:FindFirstChild("Blade")
	if blade and blade:IsA("BasePart") then
		Kit.sound("steel", blade, 0.55, 0.85 + math.random() * 0.2)
		Kit.spark(blade.Position + blade.CFrame.UpVector * 1.2, C.BONE, 4, 3, 0.18)
	end
end

handlers.Guarded = guarded

function handlers.Kick(model: Model, victim: Model?)
	local root = rootOf(victim)
	if root then
		Kit.sound("thud", root, 0.7, 1.1)
		Kit.puff(root.Position, Color3.fromRGB(120, 110, 100), 5, 0.6)
	end
end

-- a kick or a slam that throws you back (`up`: a thorn's own lift, which may be straight up)
function handlers.Shove(from: Vector3, power: number, up: number?)
	local root = rootOf(player.Character)
	if root then
		local away = (root.Position - from) * Vector3.new(1, 0, 1)
		if (away.Magnitude > 0.1 or up) and not DemoConfig.SA then -- (SA-J: on SA the server's step throws the body, FightSim.shove)
			root.AssemblyLinearVelocity = (if away.Magnitude > 0.1 then away.Unit * power else Vector3.zero) + Vector3.new(0, up or 16, 0)
		end
		CameraRig.shake(0.35)
	end
end

function handlers.Slam(model: Model, at: Vector3)
	-- (the crater brings its own dust, boom and shake, scaled by how near you stand)
	Rubble.crater(at - Vector3.new(0, 2.4, 0), 3, { life = 5 })
	Kit.spark(at - Vector3.new(0, 2, 0), C.EMBER, 14, 22, 0.3)
end

function handlers.Fell(model: Model)
	local root = rootOf(model)
	if root then
		Kit.sound("thud", root, 0.6, 0.8)
		task.delay(0.9, function()
			if root.Parent then
				Rubble.crater(root.Position - Vector3.new(0, 2.2, 0), 1.8, { life = 4, chunks = 3, quiet = true })
			end
		end)
	end
end

function handlers.Alarm(at: Vector3)
	local root = rootOf(player.Character)
	if root and (root.Position - at).Magnitude < 260 then
		Kit.sound("bell", nil, 0.5, 0.7)
		task.delay(0.5, Kit.sound, "bell", nil, 0.45, 0.7)
		Kit.sound("drum", nil, 0.6, 0.9)
	end
end

----- Ground and walls broken (the server's Wreck, the boss's Quake and Sweep) -----
function handlers.Wreck(part: BasePart, origin: Vector3, power: number)
	if part and part:IsA("BasePart") then
		Rubble.shatter(part, origin or part.Position, power or 30)
	end
end

function handlers.WreckRestore()
	Rubble.clear()
end

function handlers.Quake(at: Vector3, radius: number)
	Rubble.crater(at, radius, { life = 8 })
end

function handlers.Sweep(model: Model, wreck: number)
	local root = rootOf(model)
	if root and wreck and wreck > 0 then
		Rubble.rupture(root.Position, root.CFrame.LookVector, wreck)
	end
end

-- the server moves your body this way (a grip, a backstab) rather than writing its CFrame itself
function handlers.Place(cf: CFrame)
	local character = player.Character
	local root = rootOf(character)
	if not character or not root then
		return
	end
	character:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	CameraRig.snapTrail()
end

----- Openings (combat_depth/openings.md) -----
-- A body that has spent its blow and stands open: a dull gold rim runs over it once and its armour gives a dry tick.
-- Not white, amber or red (those are telegraphs) and darker than the spark's gold. The tick carries it without colour.
local OPEN_GOLD = Color3.fromRGB(168, 132, 58)
function handlers.Opening(model: Model, _len: number, kind: string?, extra: boolean?)
	local root = rootOf(model)
	if not root then
		return
	end
	local t = if kind == "heavy" or extra then 0.18 else 0.12
	local h = Instance.new("Highlight")
	h.FillColor, h.OutlineColor = OPEN_GOLD, OPEN_GOLD
	h.FillTransparency, h.OutlineTransparency = 0.82, 0.1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
	Kit.tween(h, t, { FillTransparency = 1, OutlineTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(h, t + 0.05)
	Kit.tail(Kit.sound("steel", root, 0.35, 1.75), 0.06, 0.06)
end

-- a blow into an opening: a bigger burst of the hit's own spark, and a crack with a ring under it
function handlers.Counter(model: Model, _by: number?)
	local root = rootOf(model)
	if not root then
		return
	end
	Kit.spark(root.Position + Vector3.new(0, 0.8, 0), C.GOLD, 14, 34, 0.5)
	Kit.sound("slice2", root, 0.7, 0.75)
	Kit.tail(Kit.sound("ring2", root, 0.45, 1.15), 0.25, 0.35)
end

Fx.handlers = handlers

State.fxRemote.OnClientEvent:Connect(function(kind, ...)
	local handler = handlers[kind] or State.fxHandlers[kind]
	if handler then
		local ok, err = pcall(handler, ...)
		if not ok and (...) ~= nil then -- (nil: its model is streamed out here)
			warn("[Demo] fx", kind, err)
		end
	end
end)

if DemoConfig.SA then
	-- (SA7) the unreliable cosmetics channel (the Agile relay), drawn by the same handlers; and the duel predictor
	task.spawn(function()
		local fxU = State.fxRemote.Parent:WaitForChild("FxU") :: UnreliableRemoteEvent
		fxU.OnClientEvent:Connect(function(kind, ...)
			local handler = handlers[kind] or State.fxHandlers[kind]
			if handler then
				local ok, err = pcall(handler, ...)
				if not ok and (...) ~= nil then
					warn("[Demo] fxU", kind, err)
				end
			end
		end)
	end)
	require(script.Parent.Duel)
end

require(script.Parent.Perception) -- PERCEPTION SLICE HOOK (emb_notes/combat_depth/perception_slice.md): starts the perception gap

return Fx