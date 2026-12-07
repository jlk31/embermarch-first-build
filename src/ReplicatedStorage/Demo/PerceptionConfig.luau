--!nonstrict
-- PerceptionConfig
-- The perception gap's knobs (emb_notes/combat_depth/perception.md; the slice: perception_slice.md).
-- Read by ServerScriptService.Demo.PerceptionTags (NPC realms) and DemoClient.Perception (what you see).
-- Container: ReplicatedStorage.Demo

return {
	ON = true, -- false: everyone is Clear on every screen

	-- an NPC's realm by its Kind (allies: "Ally"); the server stamps it as the model's `Realm` attribute at spawn.
	-- shortcut: lives here, not in DemoConfig.ENEMIES rows, so the slice never touches Enemies; move to a `realm`
	-- field on each row (with veteran_ai's `rank`) when Phase 0 step 3 lands.
	REALM = {
		Warden = 6,
		Champion = 6,
		RaidChampion = 6,
		GreyKnight = 5,
		Kael = 5,
		SableDuel = 5,
		Castellan = 4,
		RaidSergeant = 3,
		GorranSergeant = 3,
	},
	DEFAULT_REALM = 1,

	-- gap = their realm - your sight (your Star until Eyes exist)
	BLUR_GAP = 2, -- 2-3: Blur (body shows, afterimages at each action's start and end)
	FLICKER_GAP = 4, -- 4-5: Flicker (body hidden while it acts; hits and openings still show it)
	UNSEEN_GAP = 6, -- 6+: Unseen (hidden for the whole exchange, hits too; only afterimages, sparks and blood)

	TAIL = 0.4, -- the body shows again this long after its last action ends
	UNSEEN_TAIL = 1.2, -- Unseen: this long after its last action or hit (the gaps between blows stay hidden)
	MAX_ACTION = 2, -- (s) an action track hides at most this long, however long it says it is
	GHOST_GAP = 0.33, -- at most one afterimage per fighter this often (no strobing: WCAG 3 flashes a second)
	GHOST_FADE = 0.45,
	GHOST_ALPHA = 0.55,
	GHOST_COLOR = Color3.fromRGB(118, 120, 128), -- smoke grey: never white/amber/red (telegraphs) or ember-gold (openings)
	GHOST_CAP = { 12, 20, 30 }, -- live ghost parts by Perf.tier

	-- engaged with you = capped at Blur (body always shows)
	ENGAGE_RANGE = 14, -- an NPC this near you
	PVP_ENGAGE_RANGE = 18, -- another player this near you (was 30: watchers stood inside it, owner ask 2026-12-07)
	ENGAGE_HOLD = 3, -- (s) after a Telegraph names you as its target, or a blow lands between you and them
}
