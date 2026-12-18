--!nonstrict
-- DevPanel: the dev tools (trimmed for the testing grounds)
-- F2, or the DEV button at the screen's top right. The server decides who may open it: the UserIds in
-- DemoConfig.DEV_IDS (the owner's among them) and anyone in Studio; for everyone else this module only hides the closed pads' prompts.
-- One panel docked to the right, cut from the Cloth kit. Six pages on its tabs (PROGRESS, GRANTS, SELF, THORN, SHOWCASE, FOES)
-- and a search line across the top that finds a tool on any page as you type. Above the search, the Target row
-- (2026-12-06): GRANTS, SELF, THORN and the Wall visits then act on that player (the server checks and logs it). The foot keeps the server's pulse and
-- your own frame rate, and says what the last tool did.
--   PROGRESS: your realm, hits and blooms, the next Wall, and the tools that move them ("prog": Studio or the owner).
--   GRANTS (DV2): free dev Seeds per layer, Seeds and Shards, path, realm, Insight, Walls, counters, Ember, grafts, Echo,
--     mark, traits, Full magic, the grimoire, Wall visits (tour, send, watch as a ghost), the log and the save ("grant": any
--     dev, on themselves or the Target; never the paid Seeds, the Shop or Robux).
--   SELF: heal, cannot be hurt, wound, fly, through walls, speed.
--   THORN: the Star (0-8, "DevSetStar"), the sword style ("DevSetStyle"), the thorn's Nature ("DevSetNature"),
--     and a power set into any of the eight lancets ("SetThorn").
--   SHOWCASE: an ability played on a clean stage: held dummies before you, the keys pressed for you.
--   FOES: the testing roster and allies set down before you, a guard broken, and them cleared.
-- Studio: player attribute DebugDev = a tool's label runs it; DebugDev = "tab:<NAME>" shows a page, "search:<text>" searches.
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Cloth = require(script.Parent.Cloth)
local State = require(script.Parent.State)
-- (module level: the SELF page's Fly reads DemoConfig.SA long before the THORN page is built)
local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))

local Ui = Kit.Ui
local C = Kit.C
local player = Players.LocalPlayer

local BRASS = Cloth.BRASS
local PANEL = Color3.fromRGB(11, 9, 10)
local FIELD = Color3.fromRGB(24, 18, 17)
-- a button's words and the wash over its plate, by state
local LOOK = {
	plain = { text = Cloth.BONE, wash = BRASS, clear = 1 },
	on = { text = C.GOLD, wash = C.EMBER, clear = 0.7 },
	danger = { text = Color3.fromRGB(244, 160, 142), wash = Ui.BLOOD, clear = 0.75 },
}
local TABS = { "PROGRESS", "GRANTS", "SELF", "THORN", "SHOWCASE", "FOES" }
-- the testing roster (decisions.md): the foes the FOES page offers, in this order
local ROSTER = { "Skeleton", "Raider", "GorranSergeant", "MercyBlade", "GreyKnight", "TownGuard", "Champion", "Warden" }

local WIDTH = 560

local DevPanel = {}

-- a dev's ghost (Walls.devSpectate, player attribute DevAway "ghost") is unseen on every screen, its own too
local function hideGhosts()
	local hidden: { [Instance]: boolean } = {}
	RunService.RenderStepped:Connect(function()
		for d in hidden do
			local p = Players:GetPlayerFromCharacter(d:FindFirstAncestorOfClass("Model"))
			if not d.Parent or not p or p:GetAttribute("DevAway") ~= "ghost" then
				hidden[d] = nil
				if d:IsA("BasePart") or d:IsA("Decal") then
					d.LocalTransparencyModifier = 0
				elseif d.Parent then
					(d :: any).Enabled = true
				end
			end
		end
		for _, p in Players:GetPlayers() do
			local c = p.Character
			if c and p:GetAttribute("DevAway") == "ghost" then
				for _, d in c:GetDescendants() do
					if d:IsA("BasePart") or d:IsA("Decal") then
						d.LocalTransparencyModifier = 1
						hidden[d] = true
					elseif (d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Light")) and (d :: any).Enabled then
						(d :: any).Enabled = false
						hidden[d] = true
					end
				end
			end
		end
	end)
end

function DevPanel.start()
	hideGhosts()
	local listing = State.request("Dev")
	if typeof(listing) ~= "table" then
		-- not yours to open, nor the closed pads' prompts (TestingGrounds marks them)
		local function shut(d: Instance)
			if d:IsA("ProximityPrompt") and d:GetAttribute("DevOnly") then
				d.Enabled = false
			end
		end
		workspace.DescendantAdded:Connect(shut)
		for _, d in workspace:GetDescendants() do
			shut(d)
		end
		return
	end

	local gui = Ui.screen("DemoDev", 60)
	local tabSeal = Ui.text({ ClassName = "TextButton", Size = UDim2.fromOffset(84, 28), Position = UDim2.new(1, -8, 0, 8), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = PANEL, BackgroundTransparency = 0.2, Font = Ui.SERIF_BOLD, TextSize = 17, TextColor3 = C.GOLD, Text = "DEV · F2", TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, AutoButtonColor = false, Parent = gui }, {})
	Ui.corner(3).Parent = tabSeal
	Ui.stroke(BRASS, 1, 0.45).Parent = tabSeal

	local root = Ui.make("Frame", { Size = UDim2.fromOffset(WIDTH, 600), Position = UDim2.new(1, -8, 0, 42), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = PANEL, BackgroundTransparency = 0.05, BorderSizePixel = 0, Active = true, Visible = false, Parent = gui })
	local scale = Instance.new("UIScale")
	scale.Parent = root
	Cloth.panel(root, { ZIndex = 0 })
	Cloth.title(root, { Size = UDim2.new(1, -100, 0, 30), Position = UDim2.fromOffset(22, 16), Font = Ui.TITLE, TextSize = 26, TextColor3 = C.GOLD, TextYAlignment = Enum.TextYAlignment.Center, Text = "Dev tools" })
	local close = Cloth.button(root, "Close", { Size = UDim2.fromOffset(80, 30), Position = UDim2.new(1, -102, 0, 16) })
	Cloth.rule(root, { Size = UDim2.new(1, -44, 0, 14), Position = UDim2.fromOffset(22, 50) })
	local searchBox = Ui.text({ ClassName = "TextBox", Size = UDim2.new(1, -44, 0, 34), Position = UDim2.fromOffset(22, 110), BackgroundColor3 = FIELD, BackgroundTransparency = 0, Font = Ui.SERIF, TextSize = 15, TextColor3 = C.BONE, PlaceholderText = "Find a tool on any page", PlaceholderColor3 = Cloth.ASH, Text = "", ClearTextOnFocus = false, TextYAlignment = Enum.TextYAlignment.Center, Parent = root }, {})
	Ui.corner(3).Parent = searchBox
	Ui.stroke(BRASS, 1, 0.6).Parent = searchBox
	Ui.padding(8).Parent = searchBox
	local body = Ui.make("Frame", { Size = UDim2.new(1, -36, 1, -280), Position = UDim2.fromOffset(22, 204), BackgroundTransparency = 1, ClipsDescendants = true, Parent = root })
	-- the foot: the server's pulse and the last word
	Cloth.rule(root, { Size = UDim2.new(1, -44, 0, 14), Position = UDim2.new(0, 22, 1, -74) })
	local pulse = Ui.text({ Size = UDim2.new(1, -44, 0, 20), Position = UDim2.new(0, 22, 1, -60), Font = Ui.SERIF, TextSize = 14, TextColor3 = Ui.PARCHMENT_DIM, Text = "", TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, TextYAlignment = Enum.TextYAlignment.Center, Parent = root })
	local status = Ui.text({ Size = UDim2.new(1, -44, 0, 22), Position = UDim2.new(0, 22, 1, -38), Font = Ui.SERIF, TextSize = 15, TextColor3 = C.GOLD, Text = "", TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, TextYAlignment = Enum.TextYAlignment.Center, Parent = root })
	local function say(text: string, colour: Color3?)
		status.Text = text
		status.TextColor3 = colour or C.GOLD
	end

	local open = false
	local current = "PROGRESS"
	local pages: { [string]: ScrollingFrame } = {}
	local tabButtons: { [string]: TextButton } = {}
	local refreshers: { [string]: { () -> () } } = {}
	local tools = {} -- every tool: { label, tab, section, run, keywords }
	local acts: { [string]: () -> () } = {}
	local recent: { any } = {}

	----- building blocks -----
	local function page(name: string): ScrollingFrame
		local p = Ui.make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5, ScrollBarImageColor3 = BRASS, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Visible = false, Parent = body }, {
			Ui.make("UIListLayout", { Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder }),
			Ui.make("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 8) }),
		})
		pages[name] = p
		refreshers[name] = {}
		return p
	end
	local orderN = 0
	local function nextOrder(): number
		orderN += 1
		return orderN
	end
	-- even columns of buttons
	local function grid(parent: Instance, cols: number, order: number?): Frame
		return Ui.make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order or 0, Parent = parent }, {
			Ui.make("UIGridLayout", { CellSize = UDim2.new(1 / cols, math.floor(-8 * (cols - 1) / cols), 0, 40), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
	end
	-- a section: a heading over a hairline, a short note, and its buttons (cols 0: a plain list of rows)
	local function section(p: Instance, title: string, note: string?, cols: number?): Frame
		local holder = Ui.make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(), Parent = p }, {
			Ui.make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		Cloth.title(holder, { Size = UDim2.new(1, 0, 0, 22), TextSize = 21, TextColor3 = BRASS, TextYAlignment = Enum.TextYAlignment.Center, Text = title, LayoutOrder = 0 })
		Ui.make("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = BRASS, BackgroundTransparency = 0.65, BorderSizePixel = 0, LayoutOrder = 1, Parent = holder })
		if note then
			Cloth.body(holder, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 14, TextColor3 = Ui.PARCHMENT_DIM, Text = note, LayoutOrder = 2 })
		end
		local flow
		if cols == 0 then
			flow = Ui.make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3, Parent = holder }, {
				Ui.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
		else
			flow = grid(holder, cols or 3, 3)
		end
		flow.Name = "Flow"
		holder:SetAttribute("Title", title)
		return flow
	end
	-- a button on the kit's plate; opts.on: lit, opts.danger: red
	local function chip(flow: Instance, label: string, run: (TextButton) -> (), opts: any?): TextButton
		opts = opts or {}
		local b = Ui.make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, LayoutOrder = opts.order or nextOrder(), Parent = flow })
		Cloth.plate(b, { Size = UDim2.fromScale(1, 1) })
		local wash = Ui.make("Frame", { Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromOffset(2, 2), BorderSizePixel = 0, ZIndex = 2, Parent = b })
		local stroke = Ui.stroke(BRASS, 1, 1)
		stroke.Parent = wash
		local text = Ui.text({ Name = "Label", Size = UDim2.new(1, -14, 1, 0), Position = UDim2.fromOffset(7, 0), Font = Ui.SERIF, TextSize = 14, Text = label, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 3, Parent = b })
		local over = false
		local function look()
			local l = LOOK[if opts.on and opts.on() then "on" elseif opts.danger then "danger" else "plain"]
			text.TextColor3 = if over then Color3.new(1, 1, 1) else l.text
			wash.BackgroundColor3, stroke.Color = l.wash, l.wash
			wash.BackgroundTransparency = l.clear - (if over then 0.18 else 0)
			stroke.Transparency = if over then 0 elseif l == LOOK.plain then 1 else 0.3
		end
		look()
		b.MouseEnter:Connect(function()
			over = true
			look()
		end)
		b.MouseLeave:Connect(function()
			over = false
			look()
		end)
		b.Activated:Connect(function()
			local ok, err = pcall(run, b)
			if not ok then
				say("That tool broke: " .. tostring(err):sub(1, 80), C.EMBER)
				warn("[Dev] " .. tostring(err))
			end
			look()
		end)
		b:SetAttribute("Look", true)
		b:GetAttributeChangedSignal("Look"):Connect(look)
		return b
	end
	-- a tool: a chip that's also found by the search and kept in "recent"
	local function tool(tab: string, flow: Instance, label: string, run: (TextButton?) -> (), opts: any?): TextButton
		opts = opts or {}
		local entry = { label = label, tab = tab, section = flow.Parent and flow.Parent:GetAttribute("Title") or "", run = run, keywords = (opts.keywords or ""):lower(), opts = opts }
		table.insert(tools, entry)
		local function go(b)
			run(b)
			if not opts.noRecent then
				for i = #recent, 1, -1 do
					if recent[i].label == label then
						table.remove(recent, i)
					end
				end
				table.insert(recent, 1, entry)
				while #recent > 6 do
					table.remove(recent)
				end
			end
		end
		local b = chip(flow, label, go, opts)
		acts[label] = function()
			go(b)
			b:SetAttribute("Look", not b:GetAttribute("Look")) -- (a run from search or Recent lights the chip on its page too)
		end
		return b
	end
	local function clear(flow: Instance)
		for _, c in flow:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
	end
	local function relook(flow: Instance)
		for _, c in flow:GetChildren() do
			if c:IsA("TextButton") then
				c:SetAttribute("Look", not c:GetAttribute("Look"))
			end
		end
	end
	-- the target picker (owner ask 2026-12-06): GRANTS, SELF, THORN and the Wall tools act on this player (nil: you).
	-- The server checks the dev and that the target is a live player here, and logs both
	local targetId: number? = nil
	local function who(): Player
		local t = targetId and Players:GetPlayerByUserId(targetId)
		return t or player
	end
	local NO_TARGET = { showcase = true, showcaseOp = true, showcaseEnd = true, foe = true, foeBreak = true, foesClear = true, ally = true, enemiesReset = true, permadeath = true, log = true, players = true, stats = true, prog = true }
	local function aim(payload: any)
		if targetId and typeof(payload) == "table" and payload.target == nil and not NO_TARGET[payload.to] then
			payload.target = targetId
		end
		return payload
	end
	local function dev(payload, done: string?): any
		local res = State.request("Dev", aim(payload))
		if res == false or res == nil then
			say("the server said no: " .. tostring(payload.to), C.EMBER)
		elseif typeof(res) == "table" and res.msg then
			say(res.msg, if res.ok == false then C.EMBER else C.GOLD)
		elseif done then
			say(done)
		end
		return res
	end
	-- a Request of its own (the THORN page's): says what came back
	local function ask(action: string, payload: any, done: string)
		local res = State.request(action, aim(payload))
		if res == false or res == nil then
			say("the server said no: " .. action, C.EMBER)
		else
			say(done)
		end
		return res
	end

	local armed: { [string]: number } = {}
	local function confirm(label: string): boolean
		-- (a danger tool asks twice: the second press within three seconds does it)
		if armed[label] and os.clock() - armed[label] < 3 then
			armed[label] = nil
			return true
		end
		armed[label] = os.clock()
		say("Press again to " .. label:lower() .. ".", C.EMBER)
		return false
	end

	----- PROGRESS: the realm, the counters and the next Wall (the player's mirrors; the rest is asked for) -----
	local Realm = require(script.Parent.Realm)
	local Walls = require(script.Parent.Walls)
	local progp = page("PROGRESS")
	local pathS = section(progp, "Your path", nil, 0)
	local realmLine = Cloth.title(pathS, { Size = UDim2.new(1, 0, 0, 26), TextSize = 24, LayoutOrder = 1 })
	local bars = {}
	local NAMES = { landed = "Hits", banks = "Blooms" } -- (the goal row's keys: Count_ and Goal_ mirrors)
	for i = 1, 2 do
		local holder = Ui.make("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = 1 + i, Parent = pathS })
		local text = Cloth.body(holder, { Size = UDim2.new(1, 0, 0, 20) })
		bars[i] = { text = text, holder = holder, bar = Cloth.bar(holder, 0, Ui.BLOOD, { Size = UDim2.new(1, 0, 0, 10), Position = UDim2.fromOffset(0, 22) }) }
	end
	local wallLine = Cloth.body(pathS, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextColor3 = C.GOLD, LayoutOrder = 4 })
	local restEnds, realm = 0, 0 -- (the saved realm: THORN and the showcase can fake the Star)
	local function drawProg()
		realmLine.Text = `Realm {realm}: {Realm.name(realm)}`
		local keys = Realm.keys()
		for i, b in bars do
			local k = keys[i]
			b.holder.Visible = k ~= nil
			if k then
				local n, goal = player:GetAttribute("Count_" .. k) or 0, player:GetAttribute("Goal_" .. k)
				b.text.Text = `{NAMES[k] or k}  {n} / {goal}`
				b.bar.set(n / goal, 1)
			end
		end
		local inside = Walls.ROOMS[player:GetAttribute("InTrial")]
		local wallKey = player:GetAttribute("WallNext")
		local room = wallKey and Walls.ROOMS[wallKey]
		local rest = math.ceil(restEnds - workspace:GetServerTimeNow())
		wallLine.Text = if inside then `You are inside {inside.name}.`
			elseif wallKey == "choice" then "Choose your path. Meditate at a brazier."
			elseif #keys == 0 or not room then "No Wall past II yet."
			elseif rest > 0 then string.format("Next Wall: %s. It rests for %d:%02d.", room.name, rest // 60, rest % 60)
			elseif player:GetAttribute("WallOpen") then `Next Wall: {room.name}. It is open: meditate at a brazier.`
			else `Next Wall: {room.name}. Closed until both bars are full.`
	end
	local function askRest()
		local wall = State.request("WallRest")
		if typeof(wall) == "table" then
			restEnds, realm = wall.next, wall.realm
		end
		drawProg()
	end
	table.insert(refreshers.PROGRESS, askRest)
	player.AttributeChanged:Connect(function(name)
		if string.match(name, "^Count_") or string.match(name, "^Goal_") or name == "WallOpen" or name == "WallNext" then
			drawProg()
		end
	end)
	player:GetAttributeChangedSignal("InTrial"):Connect(askRest) -- (a fail starts a rest)
	player:GetAttributeChangedSignal("Star"):Connect(askRest)
	local function prog(flow: Instance, label: string, payload: any, opts: any)
		payload.to = "prog"
		tool("PROGRESS", flow, label, function()
			if not opts.danger or confirm(label) then
				dev(payload)
				askRest()
			end
		end, opts)
	end
	local fillS = section(progp, "Fill the bars", nil, 2)
	prog(fillS, "Fill hits", { op = "fill", which = "landed", frac = 1 }, { keywords = "progress counter landed 120" })
	prog(fillS, "Fill blooms", { op = "fill", which = "banks", frac = 1 }, { keywords = "progress counter banks 30" })
	prog(fillS, "Fill both", { op = "fill", which = "both", frac = 1 }, { keywords = "progress counter landed banks" })
	prog(fillS, "Half of both", { op = "fill", which = "both", frac = 0.5 }, { keywords = "progress counter landed banks" })
	local wallS = section(progp, "The Wall", "Break gives free Seeds (each Wall once per account) and clears the Stain, like a real pass. All of this changes your real save.", 2)
	prog(wallS, "Clear the Wall's rest", { op = "rest" }, { keywords = "progress cooldown" })
	prog(wallS, "Win this Wall", { op = "win" }, { keywords = "progress trial pass inside" })
	prog(wallS, "Break the next Wall", { op = "break" }, { keywords = "progress realm eye pass", danger = true })
	prog(wallS, "Start over", { op = "fresh" }, { keywords = "progress fresh zero reset", danger = true })

	----- SELF -----
	local selfp = page("SELF")
	local bodyS = section(selfp, "Body", "Fly, Through walls and Speed work on your screen only.", 2)
	tool("SELF", bodyS, "Heal", function()
		dev({ to = "heal" }, "healed")
	end, { keywords = "health hp" })
	tool("SELF", bodyS, "Cannot be hurt", function()
		local on = who():GetAttribute("DevGod") ~= true
		dev({ to = "god", on = on }, if on then "nothing can hurt you" else "you can be hurt again")
	end, { keywords = "god invincible", on = function()
		return who():GetAttribute("DevGod") == true
	end })
	player:GetAttributeChangedSignal("DevGod"):Connect(function() -- (Kill turns it off)
		relook(bodyS)
	end)
	-- flying: the camera's way, faster with Shift; Space up, Ctrl down
	local flying, flyConn, flyParts = false, nil, nil
	local function setFly(on: boolean)
		flying = on
		if flyConn then
			flyConn:Disconnect()
			flyConn = nil
		end
		if flyParts then
			for _, x in flyParts do
				x:Destroy()
			end
			flyParts = nil
		end
		local character = player.Character
		local r = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not on or not r or not hum then
			if hum then
				hum:ChangeState(Enum.HumanoidStateType.Freefall)
			end
			flying = false
			return
		end
		local att = Instance.new("Attachment")
		att.Name = "DevFly"
		att.Parent = r
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.MaxForce = 1e7
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VectorVelocity = Vector3.zero
		lv.Parent = r
		if DemoConfig.SA then
			require(game:GetService("ReplicatedStorage").Demo.FightSim).claim(lv, "fly") -- (SA movement port: the step flies the body; the server checks you're a dev)
		end
		local ao = Instance.new("AlignOrientation")
		ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
		ao.Attachment0 = att
		ao.MaxTorque = 1e7
		ao.Responsiveness = 30
		ao.Enabled = not DemoConfig.SA -- (SA: the step's DemoFace turns the body)
		ao.Parent = r
		flyParts = { lv, ao, att }
		flyConn = RunService.RenderStepped:Connect(function()
			if not r.Parent then
				setFly(false)
				return
			end
			local cam = workspace.CurrentCamera.CFrame
			local d = Vector3.zero
			local k = UserInputService
			if k:IsKeyDown(Enum.KeyCode.W) then d += cam.LookVector end
			if k:IsKeyDown(Enum.KeyCode.S) then d -= cam.LookVector end
			if k:IsKeyDown(Enum.KeyCode.D) then d += cam.RightVector end
			if k:IsKeyDown(Enum.KeyCode.A) then d -= cam.RightVector end
			if k:IsKeyDown(Enum.KeyCode.Space) then d += Vector3.yAxis end
			if k:IsKeyDown(Enum.KeyCode.LeftControl) then d -= Vector3.yAxis end
			local speed = if k:IsKeyDown(Enum.KeyCode.LeftShift) then 170 else 60
			lv.VectorVelocity = if d.Magnitude > 0 then d.Unit * speed else Vector3.zero
			local flat = cam.LookVector * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.1 then
				ao.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit)
			end
		end)
	end
	tool("SELF", bodyS, "Fly", function()
		setFly(not flying)
		say(if flying then "flying: WASD, Space up, Ctrl down, Shift fast" else "on your feet")
	end, { keywords = "fly noclip move", on = function()
		return flying
	end })
	local ghost, ghostConn = false, nil
	local collide: { [BasePart]: boolean } = {}
	local function setGhost(on: boolean)
		ghost = on
		if ghostConn then
			ghostConn:Disconnect()
			ghostConn = nil
		end
		local character = player.Character
		if not character then
			ghost = false
			return
		end
		if on then
			for _, p in character:GetDescendants() do
				if p:IsA("BasePart") then
					collide[p] = p.CanCollide
				end
			end
			ghostConn = RunService.Stepped:Connect(function()
				for p in collide do
					if p.Parent then
						p.CanCollide = false
					end
				end
			end)
		else
			for p, was in collide do
				if p.Parent then
					p.CanCollide = was
				end
			end
			table.clear(collide)
		end
	end
	tool("SELF", bodyS, "Through walls", function()
		setGhost(not ghost)
		say(if ghost then "walls don't stop you" else "solid again")
	end, { keywords = "noclip ghost collide", on = function()
		return ghost
	end })
	player.CharacterAdded:Connect(function()
		setFly(false)
		setGhost(false)
	end)
	local speedS = section(selfp, "Speed", nil, 4)
	for _, k in { 1, 1.5, 2.5, 5 } do
		tool("SELF", speedS, "×" .. k, function()
			player:SetAttribute("DevSpeed", if k == 1 then nil else k)
			relook(speedS)
			say("walking at ×" .. k)
		end, { keywords = "speed run fast walk", on = function()
			return (player:GetAttribute("DevSpeed") or 1) == k
		end })
	end
	local hurtS = section(selfp, "Hurt", nil, 4)
	for _, n in { 10, 25, 100 } do
		tool("SELF", hurtS, "Wound " .. n, function()
			dev({ to = "wound", n = n }, "wounded " .. n)
		end, { keywords = "damage hurt hit wound" })
	end
	tool("SELF", hurtS, "Kill", function()
		if confirm("Kill") then
			dev({ to = "wound", kill = true }, "killed")
		end
	end, { keywords = "kill slay death damage", danger = true })
	-- permadeath (DemoServer): server-wide on/off, and the Stained Banner on yourself (Studio or the owner only)
	local demo = ReplicatedStorage:WaitForChild("Demo")
	local deathS = section(selfp, "Permadeath", "For the whole server. On: the first death stains your banner, the second wipes the save. Off: deaths change nothing.")
	local pdChip = tool("SELF", deathS, "Permadeath", function()
		local on = not demo:GetAttribute("Permadeath")
		dev({ to = "permadeath", on = on }, if on then "permadeath on" else "permadeath off")
	end, { keywords = "permadeath death wipe roguelike", on = function()
		return demo:GetAttribute("Permadeath") == true
	end })
	local function pdLook()
		pdChip.Label.Text = if demo:GetAttribute("Permadeath") then "Permadeath: ON" else "Permadeath: OFF"
		pdChip:SetAttribute("Look", not pdChip:GetAttribute("Look"))
	end
	pdLook()
	demo:GetAttributeChangedSignal("Permadeath"):Connect(pdLook)
	for _, on in { true, false } do
		tool("SELF", deathS, if on then "Give Stained Banner" else "Clear Stained Banner", function()
			dev({ to = "banner", on = on }, if on then "banner stained" else "banner cleared")
			relook(deathS)
		end, { keywords = "banner stained permadeath", on = function()
			return on and State.stained
		end })
	end
	table.insert(refreshers.SELF, function()
		relook(deathS)
	end)
	-- race (R1, race_lineage_plan 14): set by hand until the spins land; Mortal Guise: the owner in his player race
	-- (Studio or the owner only, DemoServer)
	local Rolls = require(demo:WaitForChild("Rolls"))
	local raceS = section(selfp, "Race", "Sets your race by hand. Mortal Guise: the Rootfather's Line fights in its player race.")
	local raceChips = {}
	for _, r in Rolls.RACES do
		table.insert(raceChips, tool("SELF", raceS, r.name, function()
			dev({ to = "race", race = r.key }, "race: " .. r.name)
		end, { keywords = "race bloodline " .. r.key, on = function()
			return who():GetAttribute("Race") == r.key
		end }))
	end
	if player.UserId == 398326308 then -- (the Line's owner: Demo.Line.USER_ID)
		table.insert(raceChips, tool("SELF", raceS, "Mortal Guise", function()
			local on = player:GetAttribute("Line") == true
			dev({ to = "guise", on = on }, if on then "mortal guise on: your player race" else "mortal guise off: the Line's kit")
		end, { keywords = "guise line rootfather mortal fairness", on = function()
			return player:GetAttribute("Line") ~= true
		end }))
		-- (the Guise's test path, pc_p3_spec 2.3: the Path mirror only, never the save; the toggle above climbs with none)
		for _, path in { "sword", "magic" } do
			table.insert(raceChips, tool("SELF", raceS, "Guise path: " .. path, function()
				dev({ to = "guise", on = true, path = path }, "mortal guise on, path: " .. path)
			end, { keywords = "guise path sword magic choice", on = function()
				return player:GetAttribute("Line") ~= true and player:GetAttribute("Path") == path
			end }))
		end
	end
	local function raceLook()
		for _, chip in raceChips do
			chip:SetAttribute("Look", not chip:GetAttribute("Look"))
		end
	end
	player:GetAttributeChangedSignal("Race"):Connect(raceLook)
	player:GetAttributeChangedSignal("Line"):Connect(raceLook)

	----- THORN: the Star, the style, the Nature, the eight lancets -----
	local Thorn = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("Thorn"))
	local thornp = page("THORN")
	local starS = section(thornp, "Star", "Look and power only; your real realm is on PROGRESS. The next real change puts your own Star back.")
	for n = 0, 8 do
		tool("THORN", starS, "Star " .. n, function()
			ask("DevSetStar", { n = n }, "Star " .. n)
		end, { keywords = "star rank form", on = function()
			return (who():GetAttribute("Star") or 0) == n
		end })
	end
	player:GetAttributeChangedSignal("Star"):Connect(function()
		relook(starS)
	end)
	-- the perception test (owner ask 2026-12-07): anyone here, you too, at Low, Mid or Max Star in one press
	local LEVELS = { { "Low", 0 }, { "Mid", 4 }, { "Max", 8 } }
	local seeS = section(thornp, "Perception test", "Low 0, Mid 4, Max 8. A weaker eye cannot follow a stronger fighter: 4 apart, their body flickers out while they act; 6 apart, it is unseen for the whole fight. Anyone fighting you always shows.", 4)
	local function drawSee(gone: Player?)
		clear(seeS)
		for _, p in Players:GetPlayers() do
			if p == gone then
				continue
			end
			chip(seeS, `{if p == player then "You" else p.Name} ({p:GetAttribute("Star") or 0})`, function() end)
			for _, lv in LEVELS do
				chip(seeS, lv[1], function()
					ask("DevSetStar", { n = lv[2], target = p.UserId }, `{p.Name}: Star {lv[2]}`)
				end, { on = function()
					return (p:GetAttribute("Star") or 0) == lv[2]
				end })
			end
		end
	end
	local seeWatch = {}
	local function watchSee(p: Player)
		seeWatch[p] = p:GetAttributeChangedSignal("Star"):Connect(function()
			drawSee()
		end)
		drawSee()
	end
	Players.PlayerAdded:Connect(watchSee)
	Players.PlayerRemoving:Connect(function(p)
		if seeWatch[p] then
			seeWatch[p]:Disconnect()
			seeWatch[p] = nil
		end
		drawSee(p)
	end)
	for _, p in Players:GetPlayers() do
		watchSee(p)
	end
	local styleS = section(thornp, "Sword style", "Stance, edge and finisher.", 2)
	for _, id in DemoConfig.STYLE_IDS do
		tool("THORN", styleS, DemoConfig.STYLE_TEXT[id].title, function()
			ask("DevSetStyle", { style = id }, "style: " .. DemoConfig.STYLE_TEXT[id].title)
			task.delay(0.3, relook, styleS)
		end, { keywords = "style stance sword " .. id, on = function()
			return DemoConfig.styleOf(who().Character) == id
		end })
	end
	local natureS = section(thornp, "Thorn's Nature", "Its colour, and what it costs and gives.", 2)
	for _, id in { "noble", "runaway", "blade", "upstart" } do
		local name = Thorn.NATURE[id].name
		tool("THORN", natureS, name, function()
			ask("DevSetNature", { nature = id }, "Nature: " .. name)
			task.delay(0.3, relook, natureS)
		end, { keywords = "nature colour color thorn " .. id, on = function()
			return Thorn.natureKey(who().Character, who()) == id
		end })
	end
	local lancetS = section(thornp, "Power slots", "Pick a bank and a key, then a power: it goes in there.", 0)
	local slotsLine = Ui.text({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Ui.SERIF, TextSize = 14, TextColor3 = C.BONE, Text = "", RichText = true, LayoutOrder = 0, Parent = lancetS })
	local pickBank, pickSlot = "offense", 1
	local pickFlow = grid(lancetS, 6, 1)
	local powersFlow = grid(lancetS, 3, 2)
	local drawLancets
	drawLancets = function()
		local parts = {}
		for _, bank in Thorn.BANKS do
			local names = {}
			for k, key in Thorn.KEYS do
				local def = Thorn.ABILITIES[who():GetAttribute(Thorn.slotAttr(bank, k)) or ""]
				table.insert(names, key .. " " .. (if def then def.name else "—"))
			end
			table.insert(parts, string.format("<font color=\"#A89260\">%s</font>  %s", string.upper(bank), table.concat(names, " · ")))
		end
		slotsLine.Text = table.concat(parts, "\n")
		clear(pickFlow)
		clear(powersFlow)
		for _, bank in Thorn.BANKS do
			chip(pickFlow, if bank == "offense" then "Offense" else "Support", function()
				pickBank = bank
				drawLancets()
			end, { on = function()
				return pickBank == bank
			end })
		end
		for k, key in Thorn.KEYS do
			chip(pickFlow, key, function()
				pickSlot = k
				drawLancets()
			end, { on = function()
				return pickSlot == k
			end })
		end
		for _, id in Thorn.knownIn(pickBank, who():GetAttribute("Star") or 0, nil) do
			local def = Thorn.ABILITIES[id]
			chip(powersFlow, def and def.name or id, function()
				ask("SetThorn", { bank = pickBank, slot = pickSlot, id = id }, (def and def.name or id) .. " set")
				task.delay(0.3, drawLancets)
			end, { on = function()
				return who():GetAttribute(Thorn.slotAttr(pickBank, pickSlot)) == id
			end })
		end
	end
	table.insert(refreshers.THORN, function()
		relook(styleS)
		relook(natureS)
		drawLancets()
	end)

	----- GRANTS (DV2, dv2_spec 3 and 5): the server checks every press (DemoServer "grant") -----
	local WeaveData = require(demo:WaitForChild("Weave"))
	local grantp = page("GRANTS")
	local showTab: (string) -> () = function() end -- (the tabs' show, set below)
	local LAYERS = { "race", "echo", "trait", "mark" }
	local LAYER_NAME = { race = "Race", echo = "Skill", trait = "Perks", mark = "Color" } -- (players' words, as on the spin screen)
	local bview: any = nil -- the last BloodView
	local function cell(flow: Instance, text: string): TextLabel
		return Ui.text({ Size = UDim2.fromScale(1, 1), Font = Ui.SERIF, TextSize = 14, TextColor3 = C.BONE, Text = text, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, LayoutOrder = nextOrder(), Parent = flow })
	end
	-- a field in the search box's look
	local function field(flow: Instance, hint: string): TextBox
		local f = Ui.text({ ClassName = "TextBox", Size = UDim2.fromScale(1, 1), BackgroundColor3 = FIELD, BackgroundTransparency = 0, Font = Ui.SERIF, TextSize = 15, TextColor3 = C.BONE, PlaceholderText = hint, PlaceholderColor3 = Cloth.ASH, Text = "", ClearTextOnFocus = false, TextYAlignment = Enum.TextYAlignment.Center, LayoutOrder = nextOrder(), Parent = flow }) :: any
		Ui.corner(3).Parent = f
		Ui.stroke(BRASS, 1, 0.6).Parent = f
		Ui.padding(8).Parent = f
		return f
	end
	local function num(box: TextBox): any
		return tonumber(box.Text) or box.Text -- (the server refuses what is not a whole number, with a sentence)
	end
	local drawGrants: () -> () = function() end
	local function askWeave()
		local w = State.request("Dev", aim({ to = "grant", what = "weave" }))
		return if typeof(w) == "table" and w.ok then w else nil
	end
	local weave: any = nil
	-- a GRANTS tool: payload (or a function giving it, nil to stop) sent as Dev { to = "grant" }
	local function gift(flow: Instance, label: string, payload: any, opts: any?): TextButton
		opts = opts or {}
		return tool("GRANTS", flow, label, function()
			if opts.danger and not confirm(label) then
				return
			end
			local p = if typeof(payload) == "function" then payload() else table.clone(payload)
			if not p then
				return
			end
			p.to = "grant"
			dev(p)
			if opts.weave then
				task.wait(0.3) -- (one grant every 0.25 s, reads too)
				weave = askWeave()
			end
			task.delay(0.2, drawGrants)
		end, opts)
	end

	-- 1. Spins: a column per layer
	local spinS = section(grantp, "Spins", "Free dev Seeds only: never the paid ones, the Shop or Robux. A dev spin is the normal Spin, so pity steps as usual.", 4)
	local spinInfo = {}
	for _, l in LAYERS do
		cell(spinS, LAYER_NAME[l]).TextColor3 = C.GOLD
	end
	for _, l in LAYERS do
		spinInfo[l] = cell(spinS, "")
		spinInfo[l].TextColor3 = Ui.PARCHMENT_DIM
	end
	for _, n in { 1, 5, 10 } do
		for _, l in LAYERS do
			gift(spinS, "+" .. n .. " " .. LAYER_NAME[l], { what = "seeds", layer = l, n = n }, { keywords = "spin seed free roll grant " .. l })
		end
	end
	for _, l in LAYERS do
		gift(spinS, "Reset pity · " .. LAYER_NAME[l], { what = "rolls", layer = l, pity = true }, { keywords = "spin pity roll " .. l })
	end
	for _, l in LAYERS do
		gift(spinS, "Clear waiting · " .. LAYER_NAME[l], { what = "rolls", layer = l, clear = true }, { keywords = "spin pending result roll " .. l })
	end
	for _, l in LAYERS do
		tool("GRANTS", spinS, "Open spins · " .. LAYER_NAME[l], function()
			require(script.Parent.Bloodline).open(l)
		end, { keywords = "spin screen ledger open " .. l })
	end
	local spinMore = section(grantp, "More spins", "Spin anywhere: no brazier needed. A fight, a hurt, a fall or a Wall still stops a spin.", 2)
	gift(spinMore, "+1 Seed of your choice", { what = "choice", n = 1 }, { keywords = "spin seed choice free grant" })
	gift(spinMore, "Spin anywhere", function()
		return { what = "anywhere", on = who():GetAttribute("DevAnywhere") ~= true }
	end, { keywords = "spin brazier hall anywhere", on = function()
		return who():GetAttribute("DevAnywhere") == true
	end })
	if RunService:IsStudio() then -- (a chosen result must never exist in a live server: Bloodline's DevSpin is Studio only)
		local pickS = section(grantp, "Spin a chosen result (Studio)", "A result's key, e.g. hedgekin or wren. Opens its spin screen and plays that result.", 2)
		local pickBox = field(pickS, "Result key")
		tool("GRANTS", pickS, "Spin this result", function()
			local key = pickBox.Text
			for _, l in LAYERS do
				if Rolls.BY[l][key] then
					require(script.Parent.Bloodline).open(l)
					task.wait(0.6)
					player:SetAttribute("DevSpin", key)
					return
				end
			end
			say("No result is called that.", C.EMBER)
		end, { keywords = "spin chosen result pend reveal" })
	end

	-- 2. Seeds and Shards, set exactly
	local setS = section(grantp, "Seeds and Shards", "Pick a layer, then set its free Seeds or its Shards exactly (they can go down).", 4)
	local setLayer = "race"
	for _, l in LAYERS do
		chip(setS, LAYER_NAME[l], function()
			setLayer = l
			relook(setS)
		end, { on = function()
			return setLayer == l
		end })
	end
	local seedsBox = field(setS, "Seeds")
	gift(setS, "Set Seeds", function()
		return { what = "rolls", layer = setLayer, seeds = num(seedsBox) }
	end, { keywords = "seeds free set exact" })
	local shardsBox = field(setS, "Shards")
	gift(setS, "Set Shards", function()
		return { what = "rolls", layer = setLayer, shards = num(shardsBox) }
	end, { keywords = "shards set exact exchange" })

	-- 3. Path and realm
	local pathG = section(grantp, "Path", "Wipes your counters, stage and weave, as a new path does. Magic is closed for players.", 2)
	gift(pathG, "Path: Sword", { what = "path", path = "sword" }, { keywords = "path sword choose", danger = true, weave = true })
	gift(pathG, "Path: Magic (Ember)", { what = "path", path = "magic", root = "ember" }, { keywords = "path magic lantern ember choose", danger = true, weave = true })
	gift(pathG, "Path: Magic (Sun)", { what = "path", path = "magic", root = "sun" }, { keywords = "path magic lantern sun choose", danger = true, weave = true })
	gift(pathG, "No path", { what = "path", path = "" }, { keywords = "path none clear", danger = true, weave = true })
	gift(pathG, "Full magic", { what = "fullmagic" }, { keywords = "magic all spells roots insight realm full access lantern", danger = true, weave = true })
	gift(pathG, "Grimoire out", { what = "grimoire", on = true }, { keywords = "grimoire book equip magic", on = function()
		return who():GetAttribute("Grimoire") == true
	end })
	gift(pathG, "Grimoire away", { what = "grimoire", on = false }, { keywords = "grimoire book unequip magic" })
	local realmG = section(grantp, "Realm", "Your real realm, with its Eyes as a load gives them (past II only on the sword). Star on THORN is look only; Break on PROGRESS is one Wall with its Seeds.", 3)
	for n = 0, 8 do
		gift(realmG, "Realm " .. n, { what = "realm", n = n }, { keywords = "realm eye tier star", danger = true })
	end

	-- 4. Magic: Insight per known spell, the Sun root (shown on the magic path)
	local magicG = section(grantp, "Magic", "Insight per spell you know: 0, 50 or 100.", 4)
	local spellCells = {}
	local spellIds = {}
	for id in WeaveData.BY do
		table.insert(spellIds, id)
	end
	table.sort(spellIds)
	for _, id in spellIds do
		local name = WeaveData.BY[id].name or id
		local row = { cell(magicG, name) }
		for _, n in { 0, 50, 100 } do
			table.insert(row, gift(magicG, name .. " " .. n, { what = "insight", id = id, n = n }, { keywords = "insight spell grasp magic " .. id, weave = true }))
		end
		spellCells[id] = row
	end
	gift(magicG, "Add the Sun root", { what = "root", root = "sun" }, { keywords = "root sun magic weave", weave = true })

	-- 5. Walls
	local wallG = section(grantp, "Walls", "Open: that Wall's rest is over. The Crossing's rest is on PROGRESS (Clear the Wall's rest).", 2)
	for _, key in { "thorn.t1", "thorn.t2", "sword.t3", "sword.t4", "magic.t3", "magic.t4" } do
		local room = Walls.ROOMS[key]
		gift(wallG, "Open " .. (if room then room.name else key), { what = "open", key = key }, { keywords = "wall rest cooldown open " .. key })
	end
	gift(wallG, "Go to the Crossing", { what = "choose" }, { keywords = "crossing path choice meditate" })

	-- 5b. Wall visits (owner ask 2026-12-06; DemoServer "walls", Walls.devTour/devSend/devSpectate). Room chips come
	-- from the server's list: only the rooms this place holds
	local visitG = section(grantp, "Wall visits", "Tour: you alone in an empty copy of the room; no trial, no foes. Send: the target into that Wall as a normal trial. Watch: you as an unseen ghost in the target's trial; no blow lands on you or from you. Leave brings you back.", 2)
	local function visit(label: string, payload: any, opts: any?)
		return tool("GRANTS", visitG, label, function()
			if opts and opts.danger and not confirm(label) then
				return
			end
			local p = table.clone(payload)
			p.to = "walls"
			dev(p)
		end, opts)
	end
	local camMode = "follow"
	visit("Watch the target", { op = "spectate" }, { keywords = "wall spectate ghost watch trial target" })
	visit("Leave", { op = "leave" }, { keywords = "wall tour spectate watch leave back home" })
	for _, m in { "follow", "free" } do
		tool("GRANTS", visitG, "Ghost camera: " .. m, function()
			camMode = m
			relook(visitG)
			say(if m == "free" then "free camera: WASD, E up, Q down, Shift fast, right mouse to look" else "the camera follows the target")
		end, { keywords = "ghost camera spectate free follow", on = function()
			return camMode == m
		end })
	end
	local visitRooms = false
	local function drawVisits()
		if visitRooms then
			return
		end
		task.wait(0.3) -- (the weave read just went: the server takes one dev verb every 0.1 s)
		local res = State.request("Dev", { to = "walls", op = "list" })
		if typeof(res) ~= "table" or typeof(res.rooms) ~= "table" then
			return
		end
		visitRooms = true
		for _, r in res.rooms do
			visit("Tour " .. r.name, { op = "tour", key = r.key }, { keywords = "wall tour visit realm room " .. r.key })
			if r.key ~= "choice" then -- (the Crossing is no trial: Walls.devSend refuses it)
				visit("Send into " .. r.name, { op = "send", key = r.key }, { keywords = "wall send trial target " .. r.key, danger = true })
			end
		end
	end
	-- the ghost's camera: on the target (follow), or flown by hand (free)
	local camOn, yaw, pitch = false, 0, 0
	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local k = UserInputService
		if player:GetAttribute("DevAway") ~= "ghost" then
			if camOn then
				camOn = false
				cam.CameraType = Enum.CameraType.Custom
				local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if h then
					cam.CameraSubject = h
				end
				k.MouseBehavior = Enum.MouseBehavior.Default
			end
			return
		end
		if not camOn then
			camOn = true
			pitch, yaw = cam.CFrame:ToEulerAnglesYXZ()
		end
		if camMode == "follow" then
			local t = Players:GetPlayerByUserId(player:GetAttribute("DevWatch") or 0)
			local h = t and t.Character and t.Character:FindFirstChildOfClass("Humanoid")
			cam.CameraType = Enum.CameraType.Custom
			if h and cam.CameraSubject ~= h then
				cam.CameraSubject = h
			end
			return
		end
		cam.CameraType = Enum.CameraType.Scriptable
		if k:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			k.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
			local d = k:GetMouseDelta()
			yaw -= d.X * 0.004
			pitch = math.clamp(pitch - d.Y * 0.004, -1.4, 1.4)
		else
			k.MouseBehavior = Enum.MouseBehavior.Default
		end
		local rot = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
		local move = Vector3.zero
		if not k:GetFocusedTextBox() then
			if k:IsKeyDown(Enum.KeyCode.W) then move += rot.LookVector end
			if k:IsKeyDown(Enum.KeyCode.S) then move -= rot.LookVector end
			if k:IsKeyDown(Enum.KeyCode.D) then move += rot.RightVector end
			if k:IsKeyDown(Enum.KeyCode.A) then move -= rot.RightVector end
			if k:IsKeyDown(Enum.KeyCode.E) then move += Vector3.yAxis end
			if k:IsKeyDown(Enum.KeyCode.Q) then move -= Vector3.yAxis end
		end
		local speed = if k:IsKeyDown(Enum.KeyCode.LeftShift) then 80 else 30
		cam.CFrame = CFrame.new(cam.CFrame.Position + move * speed * dt) * rot
	end)
	local inWallG = section(grantp, "Inside this Wall", "Only while you are inside a Wall. N: the number the tools use.", 3)
	local nBox = field(inWallG, "N")
	for _, w in { { "Fold to N", "fold" }, { "Heat N", "heat" }, { "Toll N", "toll" }, { "Lamps N", "lamps" } } do
		gift(inWallG, w[1], function()
			return { what = "wall", cmd = w[2], n = num(nBox) }
		end, { keywords = "wall trial inside " .. w[2] })
	end
	gift(inWallG, "Kill trial foes", { what = "wall", cmd = "kill" }, { keywords = "wall trial inside kill foes" })
	gift(inWallG, "Reflection to half", { what = "wall", cmd = "half" }, { keywords = "wall trial inside mirror reflection half" })

	-- 6. Counters, set exactly (0 to the goal; they can go down)
	local countG = section(grantp, "Counters", "Set each bar exactly; an empty field is left as it is.", 2)
	local countFlow = countG
	local countBoxes: { [string]: TextBox } = {}
	local countSet = grid(countG.Parent, 2, 4)
	gift(countSet, "Set counters", function()
		local first = true
		for k, box in countBoxes do
			if box.Text ~= "" then
				if not first then
					task.wait(0.3) -- (one grant every 0.25 s)
				end
				first = false
				dev({ to = "grant", what = "counter", which = k, n = num(box) })
			end
		end
		return nil
	end, { keywords = "counter hits blooms landed banks set exact progress" })
	local countKeys = ""
	local function drawCounters()
		local keys = Realm.keys()
		if table.concat(keys, ",") == countKeys then
			return
		end
		countKeys = table.concat(keys, ",")
		clear(countFlow)
		table.clear(countBoxes)
		for _, k in keys do
			countBoxes[k] = field(countFlow, (NAMES[k] or k) .. " (goal " .. tostring(player:GetAttribute("Goal_" .. k) or "?") .. ")")
		end
	end

	-- 7. Fighter
	local fightG = section(grantp, "Fighter", "Not in a fight, and not while hurt (outside Studio).", 3)
	gift(fightG, "Fill Ember", { what = "ember", full = true }, { keywords = "ember blood full" })
	gift(fightG, "Empty Ember", { what = "ember", full = false }, { keywords = "ember blood empty" })
	gift(fightG, "Ready riposte and Echo", { what = "ready" }, { keywords = "riposte echo cooldown ready" })

	-- 8. Grafts: a row per host
	local graftG = section(grantp, "Grafts", "The fit and open-host rules hold; no brazier needed.", 5)
	for _, h in Rolls.GRAFT_HOSTS do
		cell(graftG, h.name).TextColor3 = C.GOLD
		local n = 0
		for _, g in Rolls.GRAFTS do
			if Rolls.graftFits(g.key, h.key) then
				n += 1
				gift(graftG, g.name .. " on " .. h.name, { what = "graft", host = h.key, key = g.key }, { keywords = "graft " .. g.key .. " " .. h.key, on = function()
					return who():GetAttribute("Graft_" .. h.key) == g.key
				end })
			end
		end
		for _ = n + 1, 3 do
			cell(graftG, "")
		end
		gift(graftG, "Off: " .. h.name, { what = "graft", host = h.key, key = "" }, { keywords = "graft off remove " .. h.key })
	end

	-- 9. Echo, mark, traits
	local echoG = section(grantp, "Echo", nil, 3)
	for _, e in Rolls.ECHOES do
		gift(echoG, e.name, { what = "rolls", layer = "echo", echo = e.key }, { keywords = "echo skill " .. e.key, on = function()
			return who():GetAttribute("Echo") == e.key
		end })
	end
	gift(echoG, "Echo: None", { what = "rolls", layer = "echo", echo = "" }, { keywords = "echo skill none off" })
	gift(echoG, "Race: on SELF", function()
		searchBox.Text = ""
		showTab("SELF")
		return nil
	end, { keywords = "race bloodline self" })
	local markG = section(grantp, "Mark", nil, 3)
	for _, m in Rolls.MARKS do
		gift(markG, m.name, { what = "mark", key = m.key }, { keywords = "mark color colour " .. m.key, on = function()
			return who():GetAttribute("Mark") == m.key
		end })
	end
	gift(markG, "Mark: None", { what = "mark", key = "" }, { keywords = "mark color none off" })
	local traitG = section(grantp, "Traits", "A press wears it in the next open slot: one per family, 10 points.", 3)
	local traitKeys = {}
	for k, r in Rolls.BY.trait do
		if r.live ~= false then
			table.insert(traitKeys, k)
		end
	end
	table.sort(traitKeys)
	for _, k in traitKeys do
		gift(traitG, Rolls.BY.trait[k].name, { what = "trait", key = k }, { keywords = "trait perk " .. k, on = function()
			local t = bview and bview.layers.trait.traits
			return t ~= nil and table.find(t, k) ~= nil
		end })
	end
	gift(traitG, "Clear traits", { what = "trait", clear = true }, { keywords = "trait perk clear none", danger = true })

	-- 10. Log and your save
	local logG = section(grantp, "Log", "The last 20 dev actions in this server.", 0)
	local logText = Ui.text({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Ui.SERIF, TextSize = 14, TextColor3 = C.BONE, Text = "", LayoutOrder = 0, Parent = logG })
	local saveG = section(grantp, "Your save", "Read only: your own save, without the spin log, purchases or the Stain.", 2)
	local saveText = Ui.text({ ClassName = "TextBox", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = FIELD, BackgroundTransparency = 0, Font = Ui.SERIF, TextSize = 14, TextColor3 = C.BONE, Text = "", TextEditable = false, ClearTextOnFocus = false, Visible = false, Parent = saveG.Parent, LayoutOrder = 5 }) :: any
	Ui.padding(8).Parent = saveText
	local function drawLog()
		local rows = State.request("Dev", { to = "log" })
		local lines = {}
		for i, e in if typeof(rows) == "table" then rows else {} do
			if i > 20 then
				break
			end
			local who = function(id)
				return if id == player.UserId then "you" else tostring(id)
			end
			table.insert(lines, string.format("%s %s -> %s: %s %s %s", os.date("%H:%M", e.t), who(e.by), who(e.to), tostring(e.what), e.args or "", if e.ok then "ok" else "no"))
		end
		logText.Text = if #lines > 0 then table.concat(lines, "\n") else "Nothing yet."
	end
	tool("GRANTS", saveG, "Refresh the log", drawLog, { keywords = "log history dev" })
	gift(saveG, "Show my save", function()
		local res = State.request("Dev", aim({ to = "grant", what = "dump" }))
		if typeof(res) == "table" and res.ok then
			saveText.Text = string.sub(res.text, 1, 4000) .. (if #res.text > 4000 then " ..." else "")
			saveText.Visible = true
			say("your save, read only")
		else
			say(if typeof(res) == "table" and res.msg then res.msg else "the server said no: dump", C.EMBER)
		end
		return nil
	end, { keywords = "save dump json profile" })

	-- what the page shows: the Spins line, magic and in-Wall sections, lit chips
	drawGrants = function()
		local v = State.request("BloodView")
		bview = if typeof(v) == "table" then v else bview
		for _, l in LAYERS do
			local row = bview and bview.layers[l]
			spinInfo[l].Text = if row then string.format("Free %d · Paid %d\nShards %d", row.free, row.paid, row.shards) else ""
		end
		local magic = who():GetAttribute("Path") == "magic"
		magicG.Parent.Visible = magic
		for id, row in spellCells do
			local known = magic and weave ~= nil and table.find(weave.known, id) ~= nil
			for _, c in row do
				c.Visible = known
			end
		end
		inWallG.Parent.Visible = who():GetAttribute("InTrial") ~= nil
		drawCounters()
		for _, f in { spinMore, setS, echoG, markG, traitG, graftG } do
			relook(f)
		end
		drawLog()
	end
	table.insert(refreshers.GRANTS, function()
		weave = askWeave()
		drawGrants()
		drawVisits()
	end)
	for _, a in { "InTrial", "Path", "Echo", "Mark", "DevAnywhere" } do
		player:GetAttributeChangedSignal(a):Connect(function()
			if open and current == "GRANTS" then
				inWallG.Parent.Visible = who():GetAttribute("InTrial") ~= nil
				magicG.Parent.Visible = who():GetAttribute("Path") == "magic"
				for _, f in { spinMore, echoG, markG, graftG } do
					relook(f)
				end
			end
		end)
	end

	----- SHOWCASE: an ability on a clean stage, the keys pressed for you -----
	local showp = page("SHOWCASE")
	local showing = false
	local function press()
		return require(script.Parent.Controller).press
	end
	local function myRoot(): BasePart?
		local c = player.Character
		return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function face(m: Model?)
		local r = myRoot()
		local er = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and er then
			local to = (er.Position - r.Position) * Vector3.new(1, 0, 1)
			if to.Magnitude > 0.1 then
				r.CFrame = CFrame.lookAt(r.Position, r.Position + to.Unit)
			end
		end
	end
	local function show(flow: Instance, label: string, opts: any, steps: (dummies: { Model }, P: any, stage: any) -> ())
		tool("SHOWCASE", flow, label, function()
			if showing then
				say("One showing at a time.", C.EMBER)
				return
			end
			showing = true
			task.spawn(function()
				-- (the open ledger holds the controls: it steps aside for the showing, and comes back after)
				local wasOpen = open
				if wasOpen then
					open = false
					root.Visible = false
					State.pop("Dev")
				end
				if opts.at then
					-- (pass 13p: a showing that needs a place in the world is walked there first)
					local r, cf = myRoot(), opts.at()
					if r and cf and DemoConfig.SA then
						require(game:GetService("ReplicatedStorage").Demo.FightSim).kick("warp", cf.Position, 5)
						task.wait(1.2)
					elseif r and cf then
						r.AssemblyLinearVelocity = Vector3.zero
						r.CFrame = cf
						task.wait(1.2)
					end
				end
				local stage = dev({ to = "showcase", n = opts.n or 1, op = opts.op, thorn = opts.thorn, dist = opts.dist, stout = opts.stout, blood = opts.blood, star = opts.star, self = true }, "showing: " .. label)
				local dummies = typeof(stage) == "table" and stage.dummies or {}
				if typeof(stage) == "table" then
					press().rest()
					task.wait(0.5)
					face(dummies[1])
					local ok, err = pcall(steps, dummies, press(), stage)
					if not ok then
						warn("[Dev] the showcase broke: " .. tostring(err))
						say("the showing broke: " .. tostring(err):sub(1, 70), C.EMBER)
					end
					task.wait(opts.hold or 2)
					dev({ to = "showcaseEnd", self = true })
				end
				if wasOpen and not open then
					open = true
					root.Visible = true
					State.push("Dev")
				end
				showing = false
			end)
		end, { keywords = "showcase show ability animation demo " .. (opts.keywords or "") })
	end
	local motionS = section(showp, "Moving", "Space out of a slide leaps at its speed; Ctrl held at its end rolls you into a crouch.", 2)
	show(motionS, "A slide out of a run", { n = 0, blade = true, hold = 2 }, function(d, P)
		P.slide()
	end)
	show(motionS, "A slide, and the leap out of it", { n = 0, blade = true, hold = 2 }, function(d, P)
		P.slide(true)
	end)
	local bloodS = section(showp, "Blood and Rooted Drop", "With no blood left, a power takes the rest from your health. Rooted Drop: Ctrl in the air.", 2)
	show(bloodS, "Overdrawn: Thornlash with no blood", { thorn = "thornlash", blood = "empty", hold = 2, blade = true, keywords = "overdraw blood ember health" }, function(d, P, stage)
		task.wait(0.3)
		require(script.Parent.Rood).setBank(stage.bank)
		require(script.Parent.Thornwork).cast(stage.slot)
	end)
	show(bloodS, "Rooted Drop's slam", { n = 3, dist = 5, star = true, hold = 2.5, blade = true, keywords = "rooted drop slam landing ctrl" }, function(d, P)
		local r = myRoot()
		if r and DemoConfig.SA then
			require(game:GetService("ReplicatedStorage").Demo.FightSim).kick("warp", r.Position + Vector3.new(0, 26, 0), 5)
		elseif r then
			r.AssemblyLinearVelocity = Vector3.zero
			r.CFrame += Vector3.new(0, 26, 0)
		end
		task.wait(0.25)
		require(script.Parent.Thornwork).showDrop()
		task.wait(1.6)
	end)
	-- the thorn: every power there is, readied in its bank's first lancet for the showing and cast at them
	local Rood = require(script.Parent.Rood)
	for _, bank in Thorn.BANKS do
		local thornShowS = section(showp, "The thorn: " .. bank, "Every " .. bank .. " power, with its Star. Cast from your first slot; your own slots come back after.", 2)
		local ids = {}
		for _, set in Thorn.SET do
			for _, id in set[bank] or {} do
				if not table.find(ids, id) then
					table.insert(ids, id)
				end
			end
		end
		table.sort(ids, function(a, b)
			local da, db = Thorn.ABILITIES[a], Thorn.ABILITIES[b]
			return if (da.star or 0) ~= (db.star or 0) then (da.star or 0) < (db.star or 0) else a < b
		end)
		for _, id in ids do
			local def = Thorn.ABILITIES[id]
			show(thornShowS, (def.name or id) .. " ·" .. (def.star or 0), { thorn = id, hold = 3, blade = true, keywords = "thorn power lancet " .. bank .. " " .. id }, function(d, P, stage)
				task.wait(0.3)
				Rood.setBank(stage.bank)
				require(script.Parent.Thornwork).cast(stage.slot)
			end)
		end
	end

	----- FOES -----
	local foes = page("FOES")
	local held = false
	local how = section(foes, "How they come", "A foe comes twelve studs in front of you, facing you.", 2)
	tool("FOES", how, "Held (won't fight back)", function()
		held = not held
		say(if held then "the next ones stand and take it" else "the next ones fight")
	end, { keywords = "dummy passive", on = function()
		return held
	end })
	local kindsS = section(foes, "Kinds")
	for _, kind in ROSTER do
		if DemoConfig.ENEMIES[kind] then
			tool("FOES", kindsS, (kind:gsub("(%l)(%u)", "%1 %2")), function()
				dev({ to = "foe", kind = kind, held = held }, kind .. (if held then ", held" else ""))
			end, { keywords = "spawn enemy foe " .. kind:lower() })
		end
	end
	local alliesS = section(foes, "Allies", "On your side; they fight what you fight.", 2)
	for _, role in { "guard", "captain" } do
		tool("FOES", alliesS, "An ally: " .. role, function()
			dev({ to = "ally", role = role }, "an ally (" .. role .. ")")
		end, { keywords = "ally friend squad spawn " .. role })
	end
	local mine = section(foes, "The ones you made", nil, 2)
	tool("FOES", mine, "Break the nearest one's guard", function()
		dev({ to = "foeBreak" }, "guard broken")
	end, { keywords = "posture break riposte breaker" })
	tool("FOES", mine, "Clear them", function()
		dev({ to = "foesClear" }, "cleared")
	end, { keywords = "remove despawn", danger = true })

	----- the tabs, the search -----
	local results = page("SEARCH")
	local function show(name: string)
		current = name
		for n, p in pages do
			p.Visible = n == name
		end
		for _, b in tabButtons do
			b:SetAttribute("Look", not b:GetAttribute("Look"))
		end
		for _, f in refreshers[name] or {} do
			task.spawn(f)
		end
	end
	showTab = show
	-- the target row (above the search): you, then everyone else in this server
	local targetRow = Ui.make("ScrollingFrame", { Name = "Targets", Size = UDim2.new(1, -44, 0, 36), Position = UDim2.fromOffset(22, 68), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = BRASS, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), Parent = root }, {
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
	})
	local function drawTargets()
		clear(targetRow)
		Ui.text({ Size = UDim2.fromOffset(56, 30), Font = Ui.SERIF_BOLD, TextSize = 15, TextColor3 = BRASS, Text = "Target", TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, LayoutOrder = 0, Parent = targetRow })
		local list = Players:GetPlayers()
		table.sort(list, function(a, b)
			if a == player then
				return b ~= player
			elseif b == player then
				return false
			end
			return a.Name < b.Name
		end)
		for i, p in list do
			local id = if p == player then nil else p.UserId
			local b = chip(targetRow, if p == player then "You" else p.DisplayName, function()
				targetId = id
				drawTargets()
				say(if id then "Tools now act on " .. p.Name .. "." else "Tools act on you.")
				show(if current == "SEARCH" then "PROGRESS" else current)
			end, { order = i, on = function()
				return targetId == id
			end })
			b.Size = UDim2.fromOffset(112, 30)
		end
	end
	drawTargets()
	Players.PlayerAdded:Connect(drawTargets)
	Players.PlayerRemoving:Connect(function(p)
		if p.UserId == targetId then
			targetId = nil
			say("Your target left: tools act on you.", C.EMBER)
		end
		task.defer(drawTargets)
	end)
	local tabs = grid(root, #TABS)
	tabs.Position, tabs.Size = UDim2.fromOffset(22, 152), UDim2.new(1, -44, 0, 0)
	for _, name in TABS do
		tabButtons[name] = chip(tabs, name, function()
			searchBox.Text = ""
			show(name)
		end, { on = function()
			return current == name
		end })
		tabButtons[name].Label.TextWrapped = false -- (six tabs: PROGRESS and SHOWCASE run past the padding, never onto two lines)
	end
	local function search(text: string)
		local q = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
		if q == "" then
			show(if current == "SEARCH" then "PROGRESS" else current)
			return
		end
		for n, p in pages do
			p.Visible = n == "SEARCH"
		end
		current = "SEARCH"
		for _, b in tabButtons do
			b:SetAttribute("Look", not b:GetAttribute("Look"))
		end
		clear(results)
		-- found tools grouped under their page and section, so a result says where it lives
		local groups = {}
		local n = 0
		for _, e in tools do
			local hay = (e.label .. " " .. e.tab .. " " .. e.section .. " " .. e.keywords):lower()
			if hay:find(q, 1, true) then
				n += 1
				if n <= 40 then
					local where = e.tab .. " · " .. e.section
					groups[where] = groups[where] or section(results, where, nil, 2)
					chip(groups[where], e.label, function()
						acts[e.label]()
					end, e.opts)
				end
			end
		end
		if n == 0 then
			section(results, "Nothing called that")
		end
	end
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		search(searchBox.Text)
	end)
	searchBox.FocusLost:Connect(function(enter)
		if enter then
			-- Enter runs the first found (never a PROGRESS or GRANTS tool: those change the save, and take a click)
			for _, e in tools do
				local q = searchBox.Text:lower()
				if q ~= "" and e.tab ~= "PROGRESS" and e.tab ~= "GRANTS" and (e.label .. " " .. e.keywords):lower():find(q, 1, true) then
					acts[e.label]()
					break
				end
			end
		end
	end)

	----- open, close, the pulse -----
	local frames, frameT, myFps = 0, os.clock(), 60
	RunService.Heartbeat:Connect(function()
		frames += 1
		if os.clock() - frameT >= 1 then
			myFps = frames / (os.clock() - frameT)
			frames, frameT = 0, os.clock()
		end
	end)
	-- (the words never shrink below their size; the height is set by hand, or the scale would push the foot off the screen)
	local function fit()
		local view = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(view.Y / 820, 1, 1.25)
		root.Size = UDim2.fromOffset(math.min(WIDTH, view.X / scale.Scale - 16), (view.Y - 50) / scale.Scale)
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	local function setOpen(on: boolean)
		open = on
		root.Visible = on
		if on then
			State.push("Dev")
			show(current == "SEARCH" and "PROGRESS" or current)
		else
			State.pop("Dev")
			if searchBox:IsFocused() then
				searchBox:ReleaseFocus()
			end
			searchBox.Text = ""
		end
	end
	tabSeal.Activated:Connect(function()
		setOpen(not open)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	UserInputService.InputBegan:Connect(function(input)
		local box = UserInputService:GetFocusedTextBox()
		if input.KeyCode == Enum.KeyCode.F2 and (not box or box == searchBox) then
			setOpen(not open)
		end
	end)
	task.spawn(function() -- (the rest's clock, and the stain: it changes with no signal)
		while true do
			task.wait(1)
			if open and current == "PROGRESS" then
				drawProg()
			elseif open and current == "SELF" then
				relook(deathS)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			if open then
				local s = State.request("Dev", { to = "stats" })
				if typeof(s) == "table" then
					pulse.Text = string.format("server %d fps · %d player%s · up %dm · v%d · %d MB   ·   you %d fps", math.floor(s.fps or 0), s.players or 0, if s.players == 1 then "" else "s", (s.up or 0) // 60, s.version or 0, math.floor(s.mem or 0), math.floor(myFps))
				end
			end
		end
	end)
	-- Studio only, for testing without clicking: DebugDev = a tool's label, "tab:<NAME>", "search:<text>", "open"
	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("DebugDev"):Connect(function()
			local want = player:GetAttribute("DebugDev")
			player:SetAttribute("DebugDev", nil)
			if typeof(want) ~= "string" then
				return
			end
			if want == "open" then
				setOpen(true)
			elseif want == "close" then
				setOpen(false)
			elseif want:sub(1, 4) == "tab:" then
				setOpen(true)
				searchBox.Text = ""
				show(want:sub(5))
			elseif want:sub(1, 7) == "search:" then
				setOpen(true)
				searchBox.Text = want:sub(8)
			elseif acts[want] then
				acts[want]()
			end
		end)
	end
	show("PROGRESS")
end

return DevPanel
