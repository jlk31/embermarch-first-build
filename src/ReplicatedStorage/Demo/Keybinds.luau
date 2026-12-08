--!nonstrict
-- Keybinds (shared): every rebindable key in one place. Client input reads binds here (key, is, down, slotOf,
-- bindAction); the server validates a player's saved binds with clean() (Request "Binds", DemoServer). A save keeps
-- only the binds that differ from DEFAULTS, in data.settings.binds (Profile). Esc, LMB/RMB, WASD, E and the dev keys
-- are fixed and never in ALLOW.
-- Container: ReplicatedStorage.Demo

local Keybinds = {}

Keybinds.SLOTS = 9 -- thorn and spell slots, both paths (one path per life): 1-5 then Z X C V

-- { action, Controls page words }, in page order
Keybinds.ORDER = {
	{ "Slot1", "Slot 1: a thorn power, or a spell" }, { "Slot2", "Slot 2" }, { "Slot3", "Slot 3" }, { "Slot4", "Slot 4" }, { "Slot5", "Slot 5" },
	{ "Slot6", "Slot 6" }, { "Slot7", "Slot 7" }, { "Slot8", "Slot 8" }, { "Slot9", "Slot 9" },
	{ "Bank", "Turn the bank (Thorn, Bloom). Magic: the Weave alone" },
	{ "Art", "Your Art" }, { "Echo", "Your Skill, the ancestor Echo" },
	{ "Heavy", "Heavy blow. Hold it to charge." }, { "Dodge", "Roll" }, { "Breath", "Sword, Eye II: Ember Breath" },
	{ "Jump", "Jump, vault, climb" }, { "Sprint", "Sprint (or W twice)" }, { "Crouch", "Crouch. In a sprint: slide." },
	{ "Sheathe", "Draw or put away the blade" }, { "Flask", "Drink a flask" }, { "LockOn", "Lock on (MMB too)" },
	{ "Thornsight", "Thornsight, while you crouch" }, { "Grimoire", "Magic: take out the grimoire" }, { "Read", "Magic: read the grimoire" },
	{ "Finish", "Finish a downed body" }, { "Signs", "Hold for the sign wheel" }, { "Menu", "Menu" },
}

Keybinds.DEFAULTS = {
	Slot1 = "One", Slot2 = "Two", Slot3 = "Three", Slot4 = "Four", Slot5 = "Five",
	Slot6 = "Z", Slot7 = "X", Slot8 = "C", Slot9 = "V",
	Art = "Six", Echo = "Seven", -- (were 1 and 2: the slots took the number row)
	Heavy = "F", Dodge = "Q", Breath = "B", Jump = "Space", Sprint = "LeftShift", Crouch = "LeftControl",
	Sheathe = "H", Flask = "R", LockOn = "T", Bank = "Tab", Thornsight = "K", Grimoire = "J", Read = "L",
	Finish = "G", Signs = "N", Menu = "M",
}

-- keys a bind may use (W A S D move, E uses prompts, I O zoom, Esc / Slash / Return / F-keys belong to Roblox or dev)
Keybinds.ALLOW = {}
for _, k in { "B", "C", "F", "G", "H", "J", "K", "L", "M", "N", "P", "Q", "R", "T", "U", "V", "X", "Y", "Z",
	"One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero",
	"Tab", "LeftShift", "LeftControl", "Space", "Backquote", "Minus", "Equals", "LeftBracket", "RightBracket",
	"Semicolon", "Quote", "Comma", "Period", "BackSlash" } do
	Keybinds.ALLOW[k] = true
end

local SHORT = { One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
	LeftShift = "Shift", LeftControl = "Ctrl", Backquote = "`", Minus = "-", Equals = "=", LeftBracket = "[", RightBracket = "]",
	Semicolon = ";", Quote = "'", Comma = ",", Period = ".", BackSlash = "\\" }

-- a raw binds table made safe: { action = KeyCode name } holding only the binds that differ from DEFAULTS, or nil, why
function Keybinds.clean(raw: any): ({ [string]: string }?, string?)
	if typeof(raw) ~= "table" then
		return nil, "not a table"
	end
	local out, n = {}, 0
	for a, v in raw do
		n += 1
		if n > 40 then
			return nil, "too many"
		end
		if typeof(a) ~= "string" or Keybinds.DEFAULTS[a] == nil then
			return nil, "unknown action"
		end
		if typeof(v) ~= "string" or #v > 24 or not Keybinds.ALLOW[v] then
			return nil, "key not allowed"
		end
		if v ~= Keybinds.DEFAULTS[a] then
			out[a] = v
		end
	end
	local seen = {}
	for a, d in Keybinds.DEFAULTS do
		local v = out[a] or d
		if seen[v] then
			return nil, "two actions on one key"
		end
		seen[v] = true
	end
	return out
end

Keybinds.binds = table.clone(Keybinds.DEFAULTS) -- (this client's: action -> KeyCode name)
Keybinds.changed = Instance.new("BindableEvent")

-- the saved overrides on (a bad table, or nil: the defaults)
function Keybinds.apply(raw: any)
	local over = Keybinds.clean(raw) or {}
	for a, d in Keybinds.DEFAULTS do
		Keybinds.binds[a] = over[a] or d
	end
	Keybinds.changed:Fire()
end

-- the overrides to save after `action` goes on `key`: the action that held it takes the old key (a swap)
function Keybinds.with(action: string, key: string): { [string]: string }
	local b = table.clone(Keybinds.binds)
	for a, v in b do
		if v == key and a ~= action then
			b[a] = b[action]
		end
	end
	b[action] = key
	return Keybinds.clean(b) or {}
end

function Keybinds.overrides(): { [string]: string }
	return Keybinds.clean(Keybinds.binds) or {}
end

function Keybinds.key(action: string): Enum.KeyCode
	return (Enum.KeyCode :: any)[Keybinds.binds[action]]
end

function Keybinds.is(key: Enum.KeyCode, action: string): boolean
	return key.Name == Keybinds.binds[action]
end

function Keybinds.down(action: string): boolean
	return game:GetService("UserInputService"):IsKeyDown(Keybinds.key(action))
end

-- the slot (1..SLOTS) a key casts, or nil
function Keybinds.slotOf(key: Enum.KeyCode): number?
	for i = 1, Keybinds.SLOTS do
		if Keybinds.binds["Slot" .. i] == key.Name then
			return i
		end
	end
	return nil
end

-- the short name a screen shows: "1", "Z", "Shift"
function Keybinds.label(action: string): string
	local name = Keybinds.binds[action] or "?"
	return SHORT[name] or name
end
function Keybinds.labelOf(name: string): string
	return SHORT[name] or name
end

-- a ContextActionService action on a bind, bound again whenever the binds change (extra: fixed keys kept with it)
function Keybinds.bindAction(name: string, action: string, priority: number?, fn: any, ...: Enum.KeyCode)
	local CAS = game:GetService("ContextActionService")
	local extra = { ... }
	local function bind()
		if priority then
			CAS:BindActionAtPriority(name, fn, false, priority, Keybinds.key(action), table.unpack(extra))
		else
			CAS:BindAction(name, fn, false, Keybinds.key(action), table.unpack(extra))
		end
	end
	bind()
	return Keybinds.changed.Event:Connect(function()
		if CAS:GetBoundActionInfo(name).inputTypes ~= nil then -- (still bound: SwordPath unbinds Breath below Realm II)
			bind()
		end
	end)
end

-- the Fight InputContext's keyed actions (Server Authority) follow the binds
function Keybinds.syncFight(ctx: Instance)
	local function sync()
		for action, child in { Heavy = "Heavy", Dodge = "Roll", Breath = "Breath" } do
			local b = ctx:FindFirstChild(child) and ctx[child]:FindFirstChild("Key")
			if b and b:IsA("InputBinding") then
				b.KeyCode = Keybinds.key(action)
			end
		end
	end
	sync()
	Keybinds.changed.Event:Connect(sync)
end

do -- self-check
	local ok = Keybinds.clean(Keybinds.DEFAULTS)
	assert(ok and next(ok) == nil, "[Keybinds] defaults clean to no overrides")
	local n = 0
	for a, v in Keybinds.DEFAULTS do
		n += 1
		assert(Keybinds.ALLOW[v] and (Enum.KeyCode :: any)[v], "[Keybinds] default " .. a)
	end
	assert(#Keybinds.ORDER == n, "[Keybinds] every action on the page")
	assert(Keybinds.clean({ Slot1 = "Z" }) == nil, "[Keybinds] a duplicate is refused")
	assert(Keybinds.clean({ Slot1 = "Z", Slot6 = "One" }).Slot6 == "One", "[Keybinds] a swap is fine")
	assert(Keybinds.clean({ Nope = "P" }) == nil and Keybinds.clean({ Slot1 = "Escape" }) == nil and Keybinds.clean({ Slot1 = "W" }) == nil, "[Keybinds] bad action or key")
	assert(Keybinds.clean("x") == nil and Keybinds.clean({ Slot1 = 5 }) == nil, "[Keybinds] bad types")
	local big = {}
	for i = 1, 50 do
		big[i] = "P"
	end
	assert(Keybinds.clean(big) == nil, "[Keybinds] size cap")
end

return Keybinds
