--!nonstrict
-- Realm
-- Your thorn's climb on the screen (P1, progression_plan 4.1, 6.1): the counter ticks under the banner as a thorn
-- lands or a bank is cast in a fight, the note when a power, foe or bloom stops counting, the banner when the Wall
-- opens, and the short moment of a new stage. Reads only the Player attributes Progress mirrors (the server owns the
-- numbers) and the Fx kind "Prog".
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")

local modules = script.Parent
local Kit = require(modules.Kit)
local State = require(modules.State)
local Hud = require(modules.Hud)

local Realm = {}

local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 200, 70) -- (the Veil's gold, as on the loading screen)

Realm.REALM = { [0] = "Dormant Seed", "Rooted", "Barbed", "Briar", "Ember-Thorn", "Binding Vine", "Full Bloom", "Hallowed Briar", "Thorn Crown" }
Realm.STAGE = { [0] = "Low", "High", "Peak" }
Realm.GOLD = GOLD
-- the chosen path's own names from Eye II up (pc_p3_spec 3.2, 3.8); the rest, and no path, keep the thorn names
Realm.BY_PATH = { sword = { [2] = "Kindling", [3] = "Kindled Blade", [4] = "Flare Edge" }, magic = { [3] = "Lone Lantern", [4] = "Noonglass" } } -- (magic: p5_spec owner call 9)
function Realm.name(realm: number): string
	local own = Realm.BY_PATH[player:GetAttribute("Path") or ""]
	return own and own[realm] or Realm.REALM[realm] or ""
end

local VARIETY = {
	power = "Try another power.",
	foe = "This foe no longer counts.",
	bloom = "Try another bloom.",
	cap = "Your thorn needs a breath. Fight on.",
}

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

-- what each counter counts, in words: a race has one power and one Art, the Rootfather's Line both banks (Progress).
-- The counters are the goal row's keys, mirrored as Count_<key> and Goal_<key>
local SWORD = { parries = "Perfect parries", ripostes = "Ripostes", heavies = "Heavy blows landed", chains = "Ledger chains" } -- (pc_p3_spec 6)
local MAGIC = { strong = "Strong spell hits", reactions = "Reactions", grasps = "Spells Grasped", blooms = "Spell grafts bloomed" } -- (p5_spec 6)
local WORDS = { landed = { "Power or Art used in a fight", "Thorn landed" }, banks = { "Art used in a fight", "Both banks" },
	parries = { SWORD.parries, SWORD.parries }, ripostes = { SWORD.ripostes, SWORD.ripostes }, heavies = { SWORD.heavies, SWORD.heavies }, chains = { SWORD.chains, SWORD.chains },
	strong = { MAGIC.strong, MAGIC.strong }, reactions = { MAGIC.reactions, MAGIC.reactions }, grasps = { MAGIC.grasps, MAGIC.grasps }, blooms = { MAGIC.blooms, MAGIC.blooms } }
local ORDER = { landed = 1, banks = 2, parries = 3, ripostes = 4, heavies = 5, chains = 6, strong = 7, reactions = 8, grasps = 9, blooms = 10 } -- (the rest after, by name)
function Realm.counter(key: string): string
	local w = WORDS[key]
	return if w then w[if player:GetAttribute("Line") then 2 else 1] else key
end

-- the row's keys, in the order they are shown ({} when nothing counts: past the last Wall, or waiting for the choice)
function Realm.keys(): { string }
	local out = {}
	for name in player:GetAttributes() do
		local k = string.match(name, "^Goal_(.+)$")
		if k then
			table.insert(out, k)
		end
	end
	table.sort(out, function(a, b)
		return (ORDER[a] or 99) < (ORDER[b] or 99) or ((ORDER[a] or 99) == (ORDER[b] or 99) and a < b)
	end)
	return out
end

-- the counters in short ("Power or Art 12/120  ·  Art 3/30"), "" when nothing counts
function Realm.counts(): string
	local out = {}
	for _, k in Realm.keys() do
		local label = string.gsub(Realm.counter(k), " used in a fight", "")
		table.insert(out, `{label} {player:GetAttribute("Count_" .. k) or 0}/{player:GetAttribute("Goal_" .. k)}`)
	end
	return table.concat(out, "  ·  ")
end

-- a counter tick: only upward, never on the first read (a join, a realm break's reset). Two up at once share the line
local lines: { string } = {}
local last: { [string]: number? } = {}
for name, v in player:GetAttributes() do
	if string.sub(name, 1, 6) == "Count_" then
		last[name] = v
	end
end
player.AttributeChanged:Connect(function(name: string)
	local k = string.match(name, "^Count_(.+)$")
	if not k then
		return
	end
	local n, was = player:GetAttribute(name), last[name]
	last[name] = n
	local goal = player:GetAttribute("Goal_" .. k)
	if n and was and goal and n > was then
		local label = Realm.counter(k)
		table.insert(lines, if n >= goal then label .. ": full" else `{label} {n}/{goal}`)
		if #lines == 1 then
			task.defer(function()
				local text = table.concat(lines, "  ·  ")
				Hud.xp(if #lines > 1 then string.gsub(text, " used in a fight", "") else text) -- (cut short: two fit)
				table.clear(lines)
			end)
		end
	end
end)

player:GetAttributeChangedSignal("Variety"):Connect(function()
	local why = VARIETY[player:GetAttribute("Variety")]
	if why then
		Hud.note(why)
	end
end)

player:GetAttributeChangedSignal("WallOpen"):Connect(function()
	if player:GetAttribute("WallOpen") == true then
		Hud.banner("The Wall is open", "Meditate at a brazier.", GOLD, 3)
	end
end)

-- on a new body, what to do next (once the title is gone; after a death, once Fx's banner is read)
local dead = false
local function guide(body: Model)
	local seconds = if dead then 9 else 3
	dead = false
	local hum = body:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.Died:Connect(function()
			dead = true
		end)
	end
	while player:GetAttribute("LoadingState") and not player:GetAttribute("VeilOpen") do
		task.wait(0.2)
	end
	task.wait(seconds)
	local wall = if player:GetAttribute("WallOpen") then State.request("WallRest") else nil -- (every counter full, but it may rest)
	local rest = if wall then wall.next - workspace:GetServerTimeNow() else 0
	if player.Character ~= body or player:GetAttribute("InHall") or player:GetAttribute("InTrial") then
		return
	elseif player:GetAttribute("WallNext") == "choice" then
		Hud.note("Choose your path. Meditate at a brazier.")
	elseif player:GetAttribute("WallOpen") then
		Hud.note(if rest > 0 then `The Wall rests. {math.ceil(rest / 60)} min.` else "The Wall is open. Meditate at the brazier.")
	elseif Realm.counts() ~= "" then
		Hud.note("Next: fight foes. " .. Realm.counts())
	end
end
player.CharacterAdded:Connect(guide)
if player.Character then
	task.spawn(guide, player.Character)
end

State.fxHandlers.Prog = function(kind: string, realm: number, stage: number)
	if kind ~= "stage" then
		return
	end
	local r = root()
	if r then
		Kit.spark(r.Position, GOLD, 16)
	end
	Kit.sound("flame")
	Hud.banner(Realm.name(realm) .. ": " .. (Realm.STAGE[stage] or ""), nil, GOLD, 2)
end

-- the Ember Core's eyes from the mirrors (EyePaths "thorn thorn", EyesEarly "2"), as EmberCoreFx.setEyes takes them
function Realm.eyes(): ({ string }, { number })
	local eyes, early = {}, {}
	for w in string.gmatch(player:GetAttribute("EyePaths") or "", "%a+") do
		table.insert(eyes, w)
	end
	for n in string.gmatch(player:GetAttribute("EyesEarly") or "", "%d+") do
		table.insert(early, tonumber(n))
	end
	return eyes, early
end

return Realm
