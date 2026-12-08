--!strict
-- DemoConfig
-- Everything tunable for the Thornmarch combat demo: origins and their outfits, weapons,
-- enemies, the player's body, and the published animation ids.
-- Container: ReplicatedStorage.Demo

local DemoConfig = {}

-- (2026-12-02) origins are parked: everything is open to everyone, the sword style and the thorn's colour are
-- the player's own choices, and no player sees an origin. NPCs still dress by theirs.
DemoConfig.ORIGINS_ON = false -- owner's maybe: flip to bring origins back
DemoConfig.PATHS_OPEN = { sword = true, magic = false } -- the Path Choice's altars that take a grasp (pc_p3_spec 2.2; magic: P5)

-- (SA, sa_spec 1 and 7) the switch: Server Authority on the place turns the SA path on. Set AuthorityMode back for the old path.
DemoConfig.SA = workspace.AuthorityMode == Enum.AuthorityMode.Server
-- (SA, sa_spec 2.1) fight time: time() is synced and rolled back on SA; the old path keeps os.clock
DemoConfig.clock = if DemoConfig.SA then time else os.clock

----- Animations -----
-- Publish each KeyframeSequence in ReplicatedStorage.Demo.Animations (right-click > Save to Roblox),
-- then paste its id here. Empty ids fall back to the local KeyframeSequence, which only plays in Studio.
DemoConfig.ANIM_IDS = { -- (pass 8d: every animation re-made through Choreo, ServerStorage.DemoTools; work/anims/ids.json)
	-- (pass 24a) Brawling: work/anims/ids_24a.json
	AIBackstep = "rbxassetid://102401871381634", -- (remaster: emb_assets/anims/remaster; was 74187037198315)
	AICheer = "rbxassetid://121267095822707", -- (remaster: emb_assets/anims/remaster; was 113185644457268)
	AICut1 = "rbxassetid://86122605474321", -- (remaster _r: emb_assets/anims/remaster; was 100677989661152)
	AICut2 = "rbxassetid://123520891242140", -- (remaster _r: emb_assets/anims/remaster; was 134917786673929)
	AIFear = "rbxassetid://118025657906824",
	AIHeavy = "rbxassetid://80534579948023", -- (remaster _r: emb_assets/anims/remaster; was 139165444844067)
	AIKick = "rbxassetid://85540604315621", -- (remaster _r: emb_assets/anims/remaster; was 100537745706067)
	AIKneel = "rbxassetid://83176479880361", -- (remaster: emb_assets/anims/remaster; was 81022495966607)
	AIKneelB = "rbxassetid://121434215111510", -- (remaster variant of AIKneel; new)
	AILean = "rbxassetid://120405811780323", -- (remaster: emb_assets/anims/remaster; was 133074847467848)
	AILeanB = "rbxassetid://74639782505265", -- (remaster variant of AILean; new)
	AILeap = "rbxassetid://138204128273024", -- (remaster: emb_assets/anims/remaster; was 135649210447607)
	AILook = "rbxassetid://127125493292825", -- (remaster: emb_assets/anims/remaster; was 136576225892158)
	AIPoint = "rbxassetid://114925625236345", -- (remaster: emb_assets/anims/remaster; was 112448353000722)
	AISalute = "rbxassetid://95665791297398", -- (remaster: emb_assets/anims/remaster; was 110219768559931)
	AISearch = "rbxassetid://130020587111263", -- (remaster: emb_assets/anims/remaster; was 131534391283481)
	AISearchB = "rbxassetid://131179273431167", -- (remaster variant of AISearch; new)
	AISharpen = "rbxassetid://103430515386797", -- (remaster: emb_assets/anims/remaster; was 118206032346633)
	AISharpenB = "rbxassetid://101887095971676", -- (remaster variant of AISharpen; new)
	AIShout = "rbxassetid://138014963614632", -- (remaster: emb_assets/anims/remaster; was 93171729908386)
	AISideL = "rbxassetid://83620673047941", -- (remaster: emb_assets/anims/remaster; was 103410769500037)
	AISideR = "rbxassetid://102185744862870", -- (remaster: emb_assets/anims/remaster; was 102901145609506)
	AISit = "rbxassetid://105915762774662", -- (remaster: emb_assets/anims/remaster; was 118538629021630)
	AISitB = "rbxassetid://105339994249012", -- (remaster variant of AISit; new)
	AIStanceGuard = "rbxassetid://104233838713771", -- (remaster _r: emb_assets/anims/remaster; was 115821806522012)
	AIStanceGuardB = "rbxassetid://122573518180841", -- (remaster variant of AIStanceGuard; new)
	AIStanceHigh = "rbxassetid://79129999213908",
	AIStanceLow = "rbxassetid://72033939018620", -- (remaster _r: emb_assets/anims/remaster; was 107416434626007)
	AIStanceLowB = "rbxassetid://95860554173849", -- (remaster variant of AIStanceLow; new)
	AIStanceSkel = "rbxassetid://122878690704343", -- (remaster _r: emb_assets/anims/remaster; was 72560328314575)
	AIStanceSkelB = "rbxassetid://132442905293862", -- (remaster variant of AIStanceSkel; new)
	AIStretch = "rbxassetid://82940707690760", -- (remaster: emb_assets/anims/remaster; was 100334172978802)
	AITalk = "rbxassetid://100854540783594",
	AITaunt = "rbxassetid://94383911165867", -- (remaster: emb_assets/anims/remaster; was 87561523775930)
	AIThrust = "rbxassetid://131762894498595", -- (remaster _r: emb_assets/anims/remaster; was 72433195962220)
	AIWarm = "rbxassetid://139404519213561", -- (remaster: emb_assets/anims/remaster; was 138721467006825)
	AIWarmB = "rbxassetid://121128505267110", -- (remaster variant of AIWarm; new)
	AIWarn = "rbxassetid://132115351750481",
	AIWave = "rbxassetid://131427808093078",
	AnnexHeadsman = "rbxassetid://78585183152574",
	Awaken = "rbxassetid://98972031381355",
	BBlock = "rbxassetid://82100171168250", -- (remaster; was 108104874897221, before that 106236046021723)
	BBlockOut = "rbxassetid://109652049277714", -- (remaster; was 80781497884269, before that 125138162358435)
	BHeavy = "rbxassetid://85210233394452", -- (remaster; was 76356827081831, before that 78626763695270)
	BHit = "rbxassetid://116586379358358", -- (remaster; was 124431160975495, before that 128618599005666)
	BHitB = "rbxassetid://129392245103509", -- (remaster; was 79463216902750, before that 92741358603063)
	BLight1 = "rbxassetid://85621517117273", -- (remaster; was 101634775150571)
	BLight1B = "rbxassetid://136982188917708", -- (remaster; was 121761975574865)
	BLight2 = "rbxassetid://101768551022753", -- (remaster; was 76069414406690)
	BLight2B = "rbxassetid://90359867215920", -- (remaster; was 95752619760523, before that 83755272337947)
	BLight3 = "rbxassetid://114750353351285", -- (remaster; was 96796874806232, before that 126447745594931)
	BParry = "rbxassetid://135394240405995", -- (remaster; was 118781537127637, before that 132281776151746)
	BRiposte = "rbxassetid://82357430715277", -- (remaster; was 78963454936245, before that 87583846056358)
	BStagger = "rbxassetid://116443149204708", -- (remaster; was 118964164887153, before that 131856961363226)
	Backstab = "rbxassetid://92055578599303", -- (remaster: emb_assets/anims/remaster; was 134547930325155)
	Bash = "rbxassetid://70374984712847", -- (remaster: emb_assets/anims/remaster; was 116284327404351)
	Blink = "rbxassetid://125438622631613", -- (remaster: emb_assets/anims/remaster; was 129284865170568)
	Block = "rbxassetid://94088421527388", -- (remaster: emb_assets/anims/remaster; was 116528662655685)
	BlockShield = "rbxassetid://92419975017834", -- (remaster: emb_assets/anims/remaster; was 106375108225892)
	BruiserRun = "rbxassetid://103627286092397", -- (remaster: emb_assets/anims/remaster; was 128401398732270, before that 140548146043985, before that 98532707230686)
	BruiserRunFree = "rbxassetid://73593112063428", -- (remaster: emb_assets/anims/remaster; was 107788220660145, before that 100985722045609, before that 94061960802619)
	BruiserRunG = "rbxassetid://84545452502090", -- (remaster: emb_assets/anims/remaster; was 109759591351682, before that 107799830365959, before that 102949966099576)
	BruiserRunS = "rbxassetid://107851158540496", -- (remaster: emb_assets/anims/remaster; was 124669704088831, before that 99823072381543, before that 140205049400811)
	BruiserStance = "rbxassetid://98598180308985", -- (remaster; was 109815562665427)
	BruiserWalk = "rbxassetid://135494993236507", -- (remaster: emb_assets/anims/remaster; was 105331462565854, before that 93195805714721, before that 101795998205490)
	BruiserWalkFree = "rbxassetid://135089531441826", -- (remaster: emb_assets/anims/remaster; was 97284317296009, before that 89402006919676, before that 79069742908455)
	BruiserWalkG = "rbxassetid://71886964792801", -- (remaster: emb_assets/anims/remaster; was 113295151173631, before that 102949117561366, before that 84586646959847)
	BruiserWalkS = "rbxassetid://88987194151396", -- (remaster: emb_assets/anims/remaster; was 121929531053565, before that 76515042170808, before that 95291348281804)
	Carry = "rbxassetid://81191528216956",
	CastCut = "rbxassetid://97440872141039", -- remaster (was 138676701779629)
	-- (pass 9b: Rootfist one-handed and the sword and rondel, work/anims/ids_9b.json)
	StillStance = "rbxassetid://86695639332983",
	-- (pass 11f: Rootfist's stances, the Rain as the critical, the ways in and out)
	BrambleArms = "rbxassetid://91547761266759",
	BrambleHeavy = "rbxassetid://98547050028796",
	BrambleIn = "rbxassetid://105556690861351",
	BrambleJab1 = "rbxassetid://132260148358719", -- (pass 13d; was 121322348612579)
	BrambleJab2 = "rbxassetid://98640674253758", -- (pass 13d; was 72543122852692)
	BrambleJab3 = "rbxassetid://114770451607229", -- (pass 13d; was 129768349341778)
	BrambleJab4 = "rbxassetid://115048177286387", -- (pass 13d; was 113677022723916)
	BrambleStance = "rbxassetid://88398595132013",
	RainLast = "rbxassetid://85821612711149", -- (pass 13e; was 114063577995646)
	-- (pass 13f) the Rootbreakers
	ReedBreaker = "rbxassetid://119230398907955",
	FellingBlow = "rbxassetid://71361934090453",
	WillowBreaker = "rbxassetid://125010297096858",
	BrambleBreaker = "rbxassetid://121580835528909",
	SkyBreaker = "rbxassetid://136216182501133",
	RampageKnee = "rbxassetid://124640179404487", -- (pass 13h)
	AirHammer = "rbxassetid://95940527831309", -- (pass 13i)
	KaelStance = "rbxassetid://137291982226308", -- (pass 13j: Brother Kael, the White Hand) (remaster; was 111379882512082)
	KaelStanceB = "rbxassetid://74826371398120", -- (remaster variant of KaelStance; new)
	KaelPalm1 = "rbxassetid://73572716684386", -- (remaster; was 83769880983532)
	KaelPalm2 = "rbxassetid://125602407357888", -- (remaster; was 81027587565071)
	KaelSmear = "rbxassetid://83515582730845", -- (remaster; was 78204910397624)
	KaelTurn = "rbxassetid://97464444575610", -- (remaster; was 111014872549355)
	KaelStep = "rbxassetid://126035862017916",
	RainLoop = "rbxassetid://82870314269106", -- (pass 13e; was 136795474149728)
	RainWind = "rbxassetid://107246935434079", -- (pass 13e; was 91359434210327)
	ReedIn = "rbxassetid://72752707953965",
	RootArms = "rbxassetid://107570695334200",
	RootHeavy = "rbxassetid://111455123811355", -- (pass 13d; was 132502024005433)
	RootIn = "rbxassetid://93900155535987",
	RootJab1 = "rbxassetid://84436668480152", -- (pass 13d; was 83519465260279)
	RootJab2 = "rbxassetid://107130874606162", -- (pass 13d; was 125615980707356)
	RootJab3 = "rbxassetid://83979981533560", -- (pass 13d; was 75945648566940)
	RootStance = "rbxassetid://82394994119669",
	SkyArms = "rbxassetid://134995805041788",
	SkyHeavy = "rbxassetid://115715842739736", -- (pass 13d; was 132690111368161)
	SkyIn = "rbxassetid://94156343335561",
	SkyJab1 = "rbxassetid://108565418899419", -- (pass 13d; was 122827370694139)
	SkyJab2 = "rbxassetid://137043968251181", -- (pass 13d; was 104471838843780)
	SkyJab3 = "rbxassetid://131262634296493",
	SkyStance = "rbxassetid://72395855811399",
	StanceEase = "rbxassetid://102316492996326",
	WillowArms = "rbxassetid://86949715169532",
	WillowHeavy = "rbxassetid://97076393285090", -- (pass 13d; was 129953151402850)
	WillowIn = "rbxassetid://138038302833358",
	WillowJab1 = "rbxassetid://109725089579917", -- (pass 13d; was 112549099063247)
	WillowJab2 = "rbxassetid://135292781622011", -- (pass 13d; was 98634276438267)
	WillowJab3 = "rbxassetid://82722439403495", -- (pass 13d; was 132356749738821)
	WillowStance = "rbxassetid://97184047957046",
	WillowThrow = "rbxassetid://115713370135310", -- (pass 13d; was 120896873276156)
	StillArms = "rbxassetid://119872401207723",
	Jab1 = "rbxassetid://96520415777875", -- (pass 13c: remade with weight; the old take 122581322884098)
	Jab2 = "rbxassetid://88438882764099", -- (13c; was 137119780598435)
	Jab3 = "rbxassetid://76685814944743", -- (13c; was 72527288486180)
	RushLoop = "rbxassetid://121043462322601",
	Straight = "rbxassetid://102690653260693", -- (13c; was 90838201038681)
	PalmGuard = "rbxassetid://132681621754895",
	PalmParry = "rbxassetid://78847434426468", -- (13c; was 91261587967773)
	OswyCatch = "rbxassetid://121012213109213", -- (pass 13a: Oakheart's end, the other hand comes out)
	-- (pass 13c: what a fist does to the body it lands on, played on the striker's screen)
	HitJab = "rbxassetid://92047493851922",
	HitBody = "rbxassetid://71334874970446",
	HitChin = "rbxassetid://114301718514775",
	HitHeavy = "rbxassetid://84842734724908",
	PalmRiposte = "rbxassetid://99384916385584", -- (13c; was 95036431311122)
	TwinStance = "rbxassetid://78258209551841", -- (remaster; was 75191534787602)
	TwinCut1 = "rbxassetid://85318431026818", -- remaster (was 71428527185272)
	TwinCut2 = "rbxassetid://138957825544589", -- remaster (was 86819038961861)
	TwinCut3 = "rbxassetid://131019939632106", -- remaster (was 138272485494549)
	TwinLunge = "rbxassetid://116372701775974", -- remaster (was 87625193254301)
	TwinCatch = "rbxassetid://131110864632481", -- remaster (was 95457079788738)
	TwinParry = "rbxassetid://98222783475364", -- remaster (was 92696427246195)
	TwinRiposte = "rbxassetid://126951259147462", -- remaster (was 104610192703976)
	-- (pass 8f: the chores, work/anims/ids_8f.json)
	AxeChop = "rbxassetid://90147378071319", -- (the swing brought in to the centre line: ids_8f_axe2.json)
	AxeHold = "rbxassetid://95323305986534",
	AxeRaise = "rbxassetid://100863681880160",
	CrateCarry = "rbxassetid://72691020806964",
	CrateLift = "rbxassetid://113549411899006",
	CrateSet = "rbxassetid://116071291538013",
	-- (pass 8g: the ways out of the body, work/anims/ids_8g.json)
	CastCutBlade = "rbxassetid://100987695219792", -- remaster (was 126343703766696)
	CastCutKick = "rbxassetid://104281281083972", -- remaster (was 83353164916351)
	CastFanBack = "rbxassetid://81719944001342", -- remaster (was 94684412450399)
	CastLashBack = "rbxassetid://139554106075907", -- remaster (was 115309359018442)
	CastLashBlade = "rbxassetid://97422342668051", -- remaster (was 131371276910762)
	CastSlamBlade = "rbxassetid://104702338092769", -- remaster (was 91646706287518)
	CastSlamKick = "rbxassetid://100467787401604", -- remaster (was 97371237441802)
	CastStompPalm = "rbxassetid://115201178393892", -- remaster (was 139595849127514)
	CastFan = "rbxassetid://108825901092334", -- remaster (was 79951280376471)
	CastLash = "rbxassetid://79089753338356", -- remaster (was 82005226748412)
	CastMantle = "rbxassetid://125159933486541", -- remaster (was 75522204901046)
	CastMend = "rbxassetid://123944070550222", -- remaster (was 140030127640976)
	CastNova = "rbxassetid://94399072917471", -- remaster (was 71931386649270)
	CastPlant = "rbxassetid://90439117436587", -- remaster (was 122681192364895)
	CastPull = "rbxassetid://111452372523565", -- remaster (was 109503390474979)
	CastSlam = "rbxassetid://138772974723370", -- remaster (was 113734605910653)
	CastStomp = "rbxassetid://117494600817189", -- remaster (was 103299049777195)
	CastStorm = "rbxassetid://92206814577059", -- remaster (was 131867727556848)
	CastWall = "rbxassetid://114302178497260", -- remaster (was 125410594137906)
	ChampStance = "rbxassetid://134852672099045", -- (remaster _r: emb_assets/anims/remaster; was 73387738734622)
	ChampStanceB = "rbxassetid://70877662244639", -- (remaster variant of ChampStance; new)
	Climb = "rbxassetid://132941020016954", -- (remaster _r: emb_assets/anims/remaster; was 99409808961724, before that 127979630429662)
	Death = "rbxassetid://134821265093497", -- (remaster: emb_assets/anims/remaster; was 94133231087102)
	DitchLimp = "rbxassetid://118964306625902",
	DitchShove = "rbxassetid://87074944324532",
	DitchTorch = "rbxassetid://114906435556513",
	Dodge = "rbxassetid://131607185912546", -- (remaster _r: emb_assets/anims/remaster; was 139844985229795, before that 79927258330049)
	DrawBlade = "rbxassetid://83369638265262", -- (remaster; was 118684881595244)
	DrawNoble = "rbxassetid://115651220781460",
	DrawRunaway = "rbxassetid://95849382443811",
	DrawUpstart = "rbxassetid://104275350350051",
	Drink = "rbxassetid://107165427146251", -- remaster (was 70921281551959)
	DropDive = "rbxassetid://126091845923204", -- (remaster: emb_assets/anims/remaster; was 81774327763034)
	DropSlam = "rbxassetid://81551582165859", -- (remaster: emb_assets/anims/remaster; was 111317273231631)
	EffigyLie = "rbxassetid://99203753601238",
	Fall = "rbxassetid://103043473526763", -- (remaster: emb_assets/anims/remaster; was 71531087073533)
	FallCaptain = "rbxassetid://113974512670343",
	FallGuardA = "rbxassetid://119068951212016",
	FallGuardB = "rbxassetid://75875262429055",
	FallHero = "rbxassetid://122924146965632",
	FolkAlarm = "rbxassetid://115215513571404",
	FolkBeg = "rbxassetid://91296015489780",
	FolkBehind = "rbxassetid://78331694117788",
	FolkBow = "rbxassetid://89317535405188",
	FolkBucket = "rbxassetid://111490331167369",
	FolkCarry = "rbxassetid://130595698911306",
	FolkChin = "rbxassetid://111737232766446",
	FolkChop = "rbxassetid://83589488125631",
	FolkClasp = "rbxassetid://94250536149831",
	FolkCook = "rbxassetid://140614913108597",
	FolkCower = "rbxassetid://123577637051231",
	FolkCrier = "rbxassetid://109606789650141",
	FolkDrink = "rbxassetid://103080628506945",
	FolkFlinch = "rbxassetid://113348554017755",
	FolkFolded = "rbxassetid://107287164905009",
	-- (pass 19e: the feast talks)
	SeatLaugh = "rbxassetid://116475177651076",
	SeatTalk = "rbxassetid://93170348952741",
	SeatToast = "rbxassetid://87167672273379",
	SeatTurn = "rbxassetid://99188305565690",
	-- (pass 20: the body in motion, Thornstride)
	CrouchDown = "rbxassetid://78341361411645", -- (remaster: emb_assets/anims/remaster; was 94158872864946)
	CrouchUp = "rbxassetid://97905899509345", -- (remaster: emb_assets/anims/remaster; was 137263565124636)
	JumpRun = "rbxassetid://125683232836723", -- (remaster: emb_assets/anims/remaster; was 97672196714745)
	JumpRunB = "rbxassetid://89438542691674", -- (remaster: emb_assets/anims/remaster; was 101142980182356)
	JumpStand = "rbxassetid://101559656302750", -- (remaster: emb_assets/anims/remaster; was 136069607081917)
	LandRoll = "rbxassetid://125845615899904", -- (remaster: emb_assets/anims/remaster; was 125818610192824)
	LandRun = "rbxassetid://71753681012045", -- (remaster: emb_assets/anims/remaster; was 71030207509189)
	LandSoft = "rbxassetid://136711217345882", -- (remaster: emb_assets/anims/remaster; was 109801687764558)
	SlideCrouch = "rbxassetid://99401159293633", -- (remaster: emb_assets/anims/remaster; was 111915139806221)
	SlideEnter = "rbxassetid://80736981484610", -- (remaster: emb_assets/anims/remaster; was 131279518625902)
	SlideLeap = "rbxassetid://91122158738383", -- (remaster: emb_assets/anims/remaster; was 89955884633349)
	SlideLoop = "rbxassetid://103814732757468", -- (remaster: emb_assets/anims/remaster; was 115457932449057)
	SlideRise = "rbxassetid://137329838597371", -- (remaster: emb_assets/anims/remaster; was 134474267740980)
	FolkFidgetLook = "rbxassetid://79508129729756",
	FolkFidgetNeck = "rbxassetid://119705087350775",
	FolkFidgetRub = "rbxassetid://94485207972887",
	FolkFidgetScratch = "rbxassetid://114354701677445",
	FolkFidgetShift = "rbxassetid://134717556557724",
	FolkFidgetSky = "rbxassetid://107709264779068",
	FolkFidgetStretch = "rbxassetid://77083497131125",
	FolkGesture = "rbxassetid://108133518382783",
	FolkHammer = "rbxassetid://81350034491484",
	-- (pass 29) the Lanternfall
	FolkJig = "rbxassetid://120925401471379",
	FolkClap = "rbxassetid://114716045379887",
	FolkFiddle = "rbxassetid://77340725503779",
	FolkDrum = "rbxassetid://99343683035836",
	FolkLanternLift = "rbxassetid://85290728432279",
	-- (pass 29) the Lanternfall
	FolkHarvest = "rbxassetid://138312774932962",
	FolkHawk = "rbxassetid://100009254792102",
	FolkHips = "rbxassetid://97606486649524",
	FolkHoe = "rbxassetid://74501177544704",
	FolkLaugh = "rbxassetid://136792112158923",
	FolkLookout = "rbxassetid://123494484373869",
	FolkMourn = "rbxassetid://133551050541507",
	FolkNod = "rbxassetid://127698818202980",
	FolkPlead = "rbxassetid://134331293956307",
	FolkPoint = "rbxassetid://138671741668777",
	FolkPray = "rbxassetid://126536856895338",
	FolkRun = "rbxassetid://79657791622435",
	FolkScratch = "rbxassetid://122667489830753",
	FolkScrub = "rbxassetid://118738823152846",
	FolkShake = "rbxassetid://124071071024236",
	FolkShrug = "rbxassetid://123888023951235",
	FolkSit = "rbxassetid://121635812355200",
	FolkSitDrink = "rbxassetid://131734279807778",
	FolkStartle = "rbxassetid://86253945158059",
	FolkStretchBack = "rbxassetid://93695151545398",
	FolkSweep = "rbxassetid://133929676342644",
	FolkWalk = "rbxassetid://97665231845564",
	FolkWalkDrunk = "rbxassetid://139218175480000",
	FolkWalkOld = "rbxassetid://92366977809587",
	FolkWeight = "rbxassetid://94533634811864",
	FolkWipe = "rbxassetid://87003562577113",
	GBlock = "rbxassetid://99699819161229", -- remaster (was 125167843576334)
	GHeavy = "rbxassetid://72207427457889", -- remaster (was 123644612138771)
	GLight1 = "rbxassetid://138853039095571", -- remaster (was 99270520730945)
	GLight1B = "rbxassetid://115729707349302", -- remaster (was 111806137594255)
	GLight2 = "rbxassetid://124541248923321", -- remaster (was 134870611607926)
	GLight3 = "rbxassetid://137551239425720", -- remaster (was 138201993742118)
	GParry = "rbxassetid://122967500876873", -- remaster (was 113108746808732)
	GRiposte = "rbxassetid://106626883797124", -- remaster (was 93182979401479)
	GateHeadsman = "rbxassetid://125484599346605",
	GateHero = "rbxassetid://106740489802850",
	GateStand = "rbxassetid://135595877565527",
	GateVarek = "rbxassetid://106173009704067",
	GestAttack = "rbxassetid://135854684379244", -- remaster (was 129686345508402)
	GestFollow = "rbxassetid://84546372528652", -- remaster (was 108840971512570)
	GestGo = "rbxassetid://99680178553768", -- remaster (was 87907229164373)
	GestGuard = "rbxassetid://127271138598178", -- remaster (was 95692192313756)
	GestHold = "rbxassetid://76227563782589", -- remaster (was 80813406694680)
	GestStand = "rbxassetid://120476668801204", -- remaster (was 114969493642764)
	Grapple = "rbxassetid://73714966715934",
	GrappleHold = "rbxassetid://95248714057116", -- (remaster: emb_assets/anims/remaster; was 97112250308552)
	GripBlade = "rbxassetid://107640194187854", -- (remaster: emb_assets/anims/remaster; was 109708966934459)
	GripNoble = "rbxassetid://119467699012174", -- (remaster: emb_assets/anims/remaster; was 78304050573507)
	GripRunaway = "rbxassetid://107250277901827", -- (remaster: emb_assets/anims/remaster; was 89872939757633)
	GripUpstart = "rbxassetid://116857858683273", -- (remaster: emb_assets/anims/remaster; was 134211528474789)
	HeadlessStagger = "rbxassetid://136484519589139",
	Heavy = "rbxassetid://140688301163037", -- (remaster: emb_assets/anims/remaster; was 87876305805408)
	HeirAlarmL = "rbxassetid://121194702387798",
	HeirAlarmR = "rbxassetid://120629894687399",
	HeirGripped = "rbxassetid://134676469672308",
	HeirTake = "rbxassetid://103201302571664",
	HeirWear = "rbxassetid://82070070631085",
	Hit = "rbxassetid://128150796253146", -- remaster (was 84924868909223)
	HitB = "rbxassetid://111684759847016", -- remaster (was 95591531068384)
	HoodReach = "rbxassetid://114121741277949",
	Idle = "rbxassetid://134583289577625", -- (remaster: emb_assets/anims/remaster; was 112271293247108)
	Jump = "rbxassetid://77972120698668",
	LadderClimb = "rbxassetid://127380348528994", -- (remaster: emb_assets/anims/remaster; was 77883195492186)
	Land = "rbxassetid://130270869593630", -- (remaster: emb_assets/anims/remaster; was 127593124787639)
	Light1 = "rbxassetid://100982480010866", -- (remaster: emb_assets/anims/remaster; was 136559339687487)
	Light1B = "rbxassetid://115916940043649", -- (remaster: emb_assets/anims/remaster; was 129386179478409)
	Light2 = "rbxassetid://134262121089689", -- (remaster: emb_assets/anims/remaster; was 104318000378145)
	Light2B = "rbxassetid://132423562004837", -- (remaster: emb_assets/anims/remaster; was 102001641831191)
	Light3 = "rbxassetid://97007943773639", -- (remaster: emb_assets/anims/remaster; was 126082617226108)
	PainterPaint = "rbxassetid://104617419265026",
	PainterPause = "rbxassetid://75078085800335",
	Parry = "rbxassetid://98026259073378", -- (remaster: emb_assets/anims/remaster; was 78911148408760)
	Riposte = "rbxassetid://123072227691340", -- remaster (was 121106187241505)
	RiseBonk = "rbxassetid://99553810310654",
	RiseCarry = "rbxassetid://73228113170487",
	RiseDazed = "rbxassetid://76096739365136",
	RiseGasp = "rbxassetid://76827733102777",
	RiseHang = "rbxassetid://95348169840822",
	RiseHangFeet = "rbxassetid://125261132705461",
	RiseLand = "rbxassetid://111089299401961",
	RiseLie = "rbxassetid://86746203893478",
	RiseSit = "rbxassetid://125103577514059",
	RiteCast = "rbxassetid://107965878063360",
	RiteLash = "rbxassetid://109034888416777",
	RiteRaise = "rbxassetid://123677914287455",
	RiteSlam = "rbxassetid://88077522659202",
	RiteVault = "rbxassetid://111085167300540",
	RunBlade = "rbxassetid://137698590054114",
	RunFree = "rbxassetid://112125482169483",
	RunG = "rbxassetid://117692415410572",
	RunNoble = "rbxassetid://78464584260043",
	RunRunaway = "rbxassetid://76020163491819",
	RunS = "rbxassetid://75337605140025",
	RunUpstart = "rbxassetid://115124603978262",
	ShHeavy = "rbxassetid://72888432478930", -- remaster (was 128773296732527)
	ShLight1 = "rbxassetid://130051398511755", -- remaster (was 86183799859615)
	ShLight1B = "rbxassetid://74467441048756", -- remaster (was 139622819191187)
	ShLight2 = "rbxassetid://78415354113319", -- remaster (was 105814957326467)
	ShLight3 = "rbxassetid://123546420470614", -- remaster (was 129647568555163)
	ShRiposte = "rbxassetid://80342143008087", -- remaster (was 103363101432258)
	Sit = "rbxassetid://103788839404261", -- (remaster: emb_assets/anims/remaster; was 134425142144438)
	SkelAttack1 = "rbxassetid://72832406675853", -- (remaster: emb_assets/anims/remaster; was 125179076289571)
	SkelAttack2 = "rbxassetid://108738321262468", -- (remaster: emb_assets/anims/remaster; was 129761947527883)
	Slide = "rbxassetid://109041368553945",
	Snatch = "rbxassetid://80877908233307", -- (remaster: emb_assets/anims/remaster; was 93470977217501)
	Sneak = "rbxassetid://75439553409576", -- (remaster: emb_assets/anims/remaster; was 98322812663475)
	SneakIdle = "rbxassetid://70909544088091", -- (remaster: emb_assets/anims/remaster; was 74120433793234)
	Stabbed = "rbxassetid://111715768014483", -- (remaster: emb_assets/anims/remaster; was 100405134537594)
	Stagger = "rbxassetid://108967247842411", -- remaster (was 103059637998120)
	StanceBlade = "rbxassetid://128542252872799",
	StanceCaldrellA = "rbxassetid://126951920744059", -- (remaster; was 127296236065774)
	StanceCaldrellAB = "rbxassetid://72507488076286", -- (remaster B variant of StanceCaldrellA; new)
	StanceCaldrellB = "rbxassetid://121617943654844", -- (remaster; was 130664572743951)
	StanceCaldrellBB = "rbxassetid://102065856192112", -- (remaster B variant of StanceCaldrellB; new)
	StanceG = "rbxassetid://98760040965524", -- (remaster; was 79548614061664)
	StanceGorranA = "rbxassetid://139044565497623",
	StanceGorranB = "rbxassetid://94416362867346",
	StanceL = "rbxassetid://79968441098487", -- (remaster; was 81229297424276)
	StanceLB = "rbxassetid://126632703675445", -- (remaster B variant of StanceL; new)
	StanceLeaderA = "rbxassetid://75318197783612", -- (remaster; was 119206646132490)
	StanceLeaderAB = "rbxassetid://84168426074853", -- (remaster B variant of StanceLeaderA; new)
	StanceNoble = "rbxassetid://132963821519923",
	StanceRaiderA = "rbxassetid://102394880496024", -- (remaster; was 91813835742544)
	StanceRaiderAB = "rbxassetid://135656524677534", -- (remaster B variant of StanceRaiderA; new)
	StanceRaiderB = "rbxassetid://127787690691205", -- (remaster; was 72966080479323)
	StanceRaiderBB = "rbxassetid://125279170119587", -- (remaster B variant of StanceRaiderB; new)
	StanceRunaway = "rbxassetid://140478096748587",
	StanceS = "rbxassetid://112666079908766", -- (remaster; was 136703472470896)
	StanceSh = "rbxassetid://133271952316169", -- (remaster; was 100456651205281)
	StanceSlaverA = "rbxassetid://104014490518361",
	StanceSlaverB = "rbxassetid://123315862406326", -- (remaster; was 123840775405203)
	StanceSlaverBB = "rbxassetid://112223387503280", -- (remaster B variant of StanceSlaverB; new)
	StanceTraitorA = "rbxassetid://123660471333390",
	StanceTraitorB = "rbxassetid://92568588494114", -- (remaster; was 111041704986757)
	StanceTraitorBB = "rbxassetid://131530107286521", -- (remaster B variant of StanceTraitorB; new)
	StanceUpstart = "rbxassetid://110001223717794",
	StanceWatchA = "rbxassetid://101903324694235", -- (remaster; was 128204795065882)
	StanceWatchAB = "rbxassetid://86358990061706", -- (remaster B variant of StanceWatchA; new)
	StanceWatchB = "rbxassetid://76918597588815", -- (remaster; was 93709564338969)
	StanceWatchBB = "rbxassetid://88986551027798", -- (remaster B variant of StanceWatchB; new)
	Stride = "rbxassetid://70820841708586",
	Swim = "rbxassetid://94614645131701", -- (remaster _r: emb_assets/anims/remaster; was 82846659274667, before that 133546286317212)
	SwimIdle = "rbxassetid://100612845125265", -- (remaster _r: emb_assets/anims/remaster; was 96126526135474, before that 103110106796892)
	Thrust = "rbxassetid://93122789756731", -- (remaster: emb_assets/anims/remaster; was 116535547851538)
	TuskBloodMoon = "rbxassetid://95922319398911",
	TuskCrescent = "rbxassetid://130177829576693",
	TuskGore = "rbxassetid://115681256530454", -- (remaster; was 113306266531035)
	TuskLeap = "rbxassetid://71750541151876", -- (remaster; was 77829326484874)
	TuskMoonCall = "rbxassetid://84698478577647",
	TuskOverhead = "rbxassetid://125637888978161", -- (remaster; was 77579557190758)
	TuskRoar = "rbxassetid://136647852669881", -- (remaster; was 85693993492580)
	TuskStance = "rbxassetid://126875766109890", -- (remaster; was 99410937373555)
	TuskStanceB = "rbxassetid://139117243274964", -- (remaster variant of TuskStance; new)
	TuskSweep = "rbxassetid://85483624428335", -- (remaster; was 82530326662589)
	TuskUpper = "rbxassetid://122875018567945", -- (remaster; was 80339864889931)
	TuskWalk = "rbxassetid://132580275938943", -- (remaster; was 80770645077084)
	TuskWalkB = "rbxassetid://108103858327104", -- (remaster variant of TuskWalk; new)
	VarekArc = "rbxassetid://105769566370767",
	VarekBlock = "rbxassetid://99584846516387", -- remaster (was 100932361077802)
	VarekLeap = "rbxassetid://112584610545802",
	VarekLunge = "rbxassetid://115381945164409",
	VarekStance = "rbxassetid://96909462728513", -- (remaster; was 133014647001770)
	VarekSweep = "rbxassetid://80745319003787", -- remaster (was 71868143236551)
	VarekThrust1 = "rbxassetid://76256139099216", -- remaster (was 120820346059559)
	VarekThrust2 = "rbxassetid://73623297940696", -- remaster (was 100878646747465)
	VarekVault = "rbxassetid://125007056524603", -- remaster (was 116062290415009)
	Vault = "rbxassetid://115992042181123", -- (remaster _r: emb_assets/anims/remaster; was 92428122032377, before that 80698885862482)
	VineDraw = "rbxassetid://103943584664323",
	VineSheathe = "rbxassetid://115938136803952",
	Walk = "rbxassetid://115287947642471", -- (remaster _r: emb_assets/anims/remaster; was 75624530509689)
	WalkBlade = "rbxassetid://74796813438396",
	WalkFree = "rbxassetid://72557093949619",
	WalkG = "rbxassetid://111441181623634",
	WalkNoble = "rbxassetid://82383671005391",
	WalkOld = "rbxassetid://101050167231875",
	WalkRunaway = "rbxassetid://119757510470436",
	WalkS = "rbxassetid://117785620245148",
	WalkUpstart = "rbxassetid://129667563120668",
}

----- Stuns: one clock for the client's stagger and the server's referee (F1) -----
DemoConfig.TIMING = {
	guardBroken = 1.4, -- a snapped guard: no blow, roll or guard till it's back (GuardBroken)
	parried = 0.9, -- a blow turned by a player: the striker's arm thrown wide this long
	hurtLight = 0.42, -- the flinch of a blow taken
	hurtHeavy = 0.9, -- the reel of a heavy one (25+)
	early = 0.15, -- roll and guard come back this much before blows do, out of any of the above
	buffer = 0.35, -- an input pressed this early fires on its first legal frame (spec's 0.2 is the floor)
}

----- Impact: how long a landed blow holds the blade (E1) -----
-- (pre: the beat the striker's client plays on its own guess; the rest wait for the server's word on the blow)
DemoConfig.FX = {
	hitstop = { pre = 0.04, light = 0.07, ender = 0.10, heavy = 0.12, charged = 0.16, parry = 0.14, riposte = 0.20 },
	-- (P8b) the most light any effect may give: Kit, Fx, ThornFx, ArtFx, EchoFx and SwordFx clamp to it.
	-- brightness and range: a PointLight's; life: the longest a flash may glow (s); emission: LightEmission for any
	-- spray bigger than a core; tell: a foe's wind-up keeps its own, brighter cap, so it reads as before
	light = { brightness = 1.5, range = 14, life = 1.2, emission = 0.5, tell = 4 },
}

----- The player's body -----
DemoConfig.PLAYER = {
	maxHealth = 100,
	walkSpeed = 15.2, -- (was 14: the owner wanted the walk a touch quicker; the gait's rate follows the speed)
	sprintSpeed = 21,
	sneakSpeed = 6.5, -- crouched (C)
	-- "bruiser": one heavy, low carriage for every origin at a walk, a run and standing (Bruiser*).
	-- "new": each origin's own walk (Walk*). "old": the run's stride at every pace, as it first was
	gait = "new", -- (was "bruiser": the backhand carriage is parked for a future dagger, owner 2026-12-07; each sword carries itself, Demo.SwordSets)
	dodgeDistance = 15,
	dodgeTime = 0.42,
	iframes = 0.22, -- invulnerable for this long at the start of a dodge
	flasks = 3,
	flaskHeal = 40,
	drinkTime = 1.4,
	respawnDelay = 4,
	spawnGrace = 5, -- seconds a fresh body can't be hurt (the SpawnGrace attribute; striking out ends it)
	slideSpeed = 28, -- a knee-slide launches at least this fast (or 1.25x your run)...
	slideTime = 1.05, -- ...eases off over this long, and stands you up at the end
	slideSteer = 70, -- degrees a second A/D bends it
	unarmedSpeed = 1.12, -- blade sheathed, you move this much faster
	swimSpeed = 11,
	bleedOut = 25, -- seconds a downed body lies before it dies
	combatLog = 20, -- permadeath: leaving while downed, or this many seconds after a blow (a foe's or a player's), is a death
	-- your guard: blocked blows strain it (by guardStrain x the blow), it snaps when full, and it
	-- eases back postureDelay seconds after the last strain (faster the healthier you are)
	maxPosture = 100,
	guardStrain = 2.2,
	postureRegen = 16,
	postureDelay = 1.4,
	parryEase = 25,
	-- no single blow takes more than blowCap of a body (a riposte on a snapped guard riposteCap), nor strains more
	-- than strainCap of the guard (a guard-breaker still snaps it): two or three clean hits kill, one button never does
	blowCap = 0.55,
	riposteCap = 0.45,
	strainCap = 0.7,
	-- rally: this share of a wound can be won back by landing blows within rallyTime seconds
	rallyShare = 0.25, -- (lower than before: face-tanking a trade with spam has to cost)
	rallyTime = 3,
	rallyPerHit = 0.25, -- of the damage you deal
}
-- the slide's slowdown (Controller's SLIDE; on SA GoServer models it too): DECEL studs/s/s on ground of grip 1
DemoConfig.SLIDE = {
	DECEL = 20,
	GRIP = { Mud = 0.35, Ice = 0.12, Glacier = 0.12, Snow = 0.45, Marble = 0.4, Slate = 0.75, Cobblestone = 0.75, Brick = 0.8, Pavement = 0.7, Concrete = 0.7, Granite = 0.75, Limestone = 0.8, Asphalt = 0.8, WoodPlanks = 0.6, Wood = 0.6, Plastic = 0.7, SmoothPlastic = 0.6, Grass = 1, LeafyGrass = 1.1, Ground = 0.9, Rock = 0.85, Basalt = 0.85, Sandstone = 0.9, Sand = 1.5, Salt = 1.2, Fabric = 1.3 },
}

----- Grips -----
-- the finishing rite each sword style performs over a downed body (an NPC's: its origin's): anim length (time),
-- the moment it kills (strike), how far from the body the gripper stands (distance)
DemoConfig.GRIPS = {
	noble = { name = "Gilded Mercy", anim = "GripNoble", time = 2.6, strike = 1.45, distance = 1.6 },
	runaway = { name = "Quick Mercy", anim = "GripRunaway", time = 2.8, strike = 1.9, distance = 1.3 },
	blade = { name = "Soldier's Mercy", anim = "GripBlade", time = 1.9, strike = 1.0, distance = 1.8 },
	upstart = { name = "Cutpurse's Farewell", anim = "GripUpstart", time = 2.4, strike = 1.15, distance = 1.4 },
}

----- Weapons -----
-- windup / active / recover are seconds and match the animations. reach is studs from the
-- character, arc is the swing's width in degrees. posture fills the target's posture bar.
export type Swing = {
	anim: string,
	windup: number,
	active: number,
	recover: number,
	damage: number,
	posture: number,
	reach: number,
	arc: number,
	knockback: number?,
	lunge: number?,
}

local function swing(anim: string, windup: number, active: number, recover: number, damage: number, posture: number, reach: number, arc: number, _stamina: number, extra: { [string]: any }?): Swing
	local s: any = { anim = anim, windup = windup, active = active, recover = recover, damage = damage, posture = posture, reach = reach, arc = arc }
	for k, v in extra or {} do
		s[k] = v
	end
	return s
end

----- Openings: the gap every committed blow leaves (emb_notes/combat_depth/openings.md) -----
-- An NPC's plan ends open: the server sets OpenUntil (server time) and OpenKind on its body. A player's blade
-- inside it is a counter-hit. (Players get openings of their own later: phase 3.)
DemoConfig.OPENINGS = {
	share = 0.6, -- an opening lasts this share of the blow's recover (a move's own `open` overrides it)
	minOpen = 0.3, -- no opening, and no player's recovery after a blow, is shorter than this
	whiff = { light = 0.1, ender = 0.25, heavy = 0.25 }, -- added when the blow met nothing (a roll through it counts)
	onBlock = { light = 0, ender = 0.15, heavy = 0.25 }, -- added when a guard met it (a guard-breaker: 0)
	grace = 0.15, -- the puncher's ping, as grace on the window's close, is capped at this
	-- a counter blow may have started at most this long before the opening did: about the foe's committed swing, so
	-- a blow thrown on the read of a whiff counts, one thrown into its windup does not (0.05 is too short to react to)
	early = 0.25,
	posture = 1.5, -- a counter-hit's posture...
	damage = 1.1, -- ...and damage
	flinch = 0.42, -- the one flinch it forces through hyper armour
	bossFlinch = 0.35,
}

-- one blow's opening: its base length (unscaled by the fighter's speed), the extra its outcome adds, and its kind
function DemoConfig.opening(def: any, outcome: string, ender: boolean?): (number, number, string)
	local O = DemoConfig.OPENINGS
	local kind = def.openKind or (if def.windup >= 0.6 or string.find(def.anim, "Heavy") then "heavy" elseif ender then "ender" else "light")
	local extra = if outcome == "miss" then def.whiff or O.whiff[kind]
		elseif outcome == "blocked" then (if def.guardBreak then 0 else def.onBlock or O.onBlock[kind])
		else 0
	return math.max(O.minOpen, def.open or def.recover * O.share), extra or 0, kind
end

-- the recovery a player's blow locks them in for after its active frames, whole and never under minOpen
-- (the client's lock and the server's referee both read this)
function DemoConfig.recovery(def: any): number
	return math.max(def.recover, DemoConfig.OPENINGS.minOpen)
end

DemoConfig.WEAPONS = {
	longsword = {
		name = "Longsword",
		blurb = "Quick and honest. Three fast cuts, a clean parry, and a thrust to finish a broken guard.",
		models = { right = "Longsword" },
		stance = "StanceL",
		lights = {
			swing("Light1", 0.34, 0.13, 0.48, 24, 14, 7.5, 120, 12, { alts = { "Light1B" } }),
			swing("Light2", 0.34, 0.13, 0.48, 24, 14, 7.5, 120, 12, { alts = { "Light2B" } }),
			swing("Light3", 0.42, 0.15, 0.62, 34, 24, 8, 80, 16, { knockback = 10, lunge = 4 }),
		},
		heavy = swing("Heavy", 0.6, 0.2, 0.7, 48, 40, 8.5, 90, 24, { charged = 1.5, lunge = 5 }),
		riposte = { anim = "Riposte", damage = 110, time = 1.1 },
		block = { anim = "Block", reduce = 0.6, parryWindow = 0.18 },
		parryAnim = "Parry",
		speedScale = 1,
	},
	swordshield = {
		name = "Sword and Shield",
		blurb = "Patient and safe. The shield drinks blows the sword could not, and a bash breaks guards.",
		models = { right = "Longsword", left = "Shield" },
		stance = "StanceS",
		lights = {
			swing("Light1", 0.32, 0.13, 0.5, 20, 12, 7.5, 110, 12, { alts = { "Light1B" } }),
			swing("Light2", 0.32, 0.13, 0.5, 20, 12, 7.5, 110, 12, { alts = { "Light2B" } }),
			swing("Light3", 0.42, 0.15, 0.64, 30, 22, 8, 80, 16, { knockback = 8, lunge = 4 }),
		},
		heavy = swing("Bash", 0.45, 0.18, 0.6, 14, 55, 6.5, 90, 22, { knockback = 14, lunge = 6 }),
		riposte = { anim = "Riposte", damage = 80, time = 1.1 },
		block = { anim = "BlockShield", reduce = 0.85, parryWindow = 0.2 },
		parryAnim = "Parry",
		speedScale = 0.95,
		run = "RunS", -- shield up while you move
	},
	greatsword = {
		name = "Greatsword",
		blurb = "Slow and terrible. Every swing is a commitment, and every hit a broken bone.",
		models = { right = "Greatsword" },
		stance = "StanceG",
		lights = {
			swing("GLight1", 0.48, 0.18, 0.6, 38, 26, 9.5, 140, 18, { alts = { "GLight1B" } }),
			swing("GLight2", 0.48, 0.18, 0.6, 38, 26, 9.5, 140, 18),
			swing("GLight3", 0.6, 0.2, 0.85, 56, 40, 10, 90, 24, { knockback = 16, lunge = 5 }),
		},
		heavy = swing("GHeavy", 0.9, 0.22, 0.9, 70, 60, 10, 70, 32, { charged = 1.7, lunge = 4 }),
		riposte = { anim = "GRiposte", damage = 150, time = 1.3 },
		block = { anim = "GBlock", reduce = 0.5, parryWindow = 0.15 },
		parryAnim = "GParry",
		speedScale = 0.9,
		run = "RunG", -- carried in both hands
	},
}
DemoConfig.WEAPON_IDS = { "longsword", "swordshield", "greatsword" }

-- Unique weapons are found, not chosen: each borrows a starting weapon's moves and changes its blade
-- and its bite. damageScale and postureScale multiply every blow; lifesteal is vigour back per hit
-- landed; parryHeal is vigour back per parry; aura lights the blade.
local function unique(base: string, fields: { [string]: any }): any
	local w = table.clone(DemoConfig.WEAPONS[base])
	for k, v in fields do
		w[k] = v
	end
	w.base = base
	w.unique = true
	return w
end
-- the weapon a body holds; inside a Wall a unique blade strikes with its starter type's numbers (progression_plan 5.1)
function DemoConfig.weaponOf(character: any, player: any): any
	local w: any = DemoConfig.WEAPONS[character:GetAttribute("Weapon")] or DemoConfig.WEAPONS.longsword
	return if w.base and player and player:GetAttribute("InTrial") then DemoConfig.WEAPONS[w.base] else w
end
DemoConfig.WEAPONS.varrishsabre = unique("longsword", {
	name = "The Varrish Sabre",
	blurb = "Kael Dorne's colours still hang from the hilt. It drinks: every cut you land gives a little of your blood back.",
	models = { right = "Sabre" },
	damageScale = 1.25,
	lifesteal = 3,
	aura = Color3.fromRGB(200, 28, 30),
})
DemoConfig.WEAPONS.gravecleaver = unique("greatsword", {
	name = "Gravewarden's Cleaver",
	blurb = "Pried from a risen hand. Heavy enough to break a guard just by leaning on it.",
	postureScale = 1.6,
	aura = Color3.fromRGB(196, 214, 200),
})
-- Hollowvow: Captain Varek's partisan, and no one else's (never found, never chosen). A long reach,
-- three quick points and a sweep, a leaping blow that splits the ground, the shaft held across to turn a cut.
DemoConfig.WEAPONS.varekspear = unique("longsword", {
	name = "Hollowvow",
	blurb = "Captain Varek's partisan. A crimson thread runs down the blade, and House Caldrell's arms hang upside down on its socket.",
	models = { right = "VarekSpear" },
	stance = "VarekStance",
	lights = {
		swing("VarekThrust1", 0.14, 0.12, 0.26, 16, 12, 10, 40, 12, { lunge = 3 }),
		swing("VarekThrust2", 0.16, 0.14, 0.26, 17, 12, 10, 40, 12, { lunge = 3 }),
		swing("VarekSweep", 0.2, 0.16, 0.34, 20, 18, 10, 150, 16, { knockback = 10 }),
	},
	heavy = swing("VarekVault", 0.58, 0.2, 0.37, 34, 34, 10.5, 60, 24, { lunge = 6 }),
	block = { anim = "VarekBlock", reduce = 0.8, parryWindow = 0.22 },
	parryAnim = "VarekBlock",
	npcOnly = true,
})
DemoConfig.WEAPONS.oathkeeper = unique("swordshield", {
	name = "Oathkeeper",
	blurb = "A gilded blade and a shield with a lantern burned into its face. Every blow you turn aside mends you.",
	damageScale = 1.1,
	parryHeal = 10,
	aura = Color3.fromRGB(255, 196, 90),
})
-- Sword and Rondel: a sword in the right hand, a rondel reversed in the left. The dagger catches, the sword
-- answers: `counter` is struck out of a parry by itself (Combat allows it for a moment after the parry it answers).
DemoConfig.WEAPONS.swordrondel = {
	name = "Sword and Rondel",
	short = "Rondel",
	blurb = "A sword in the right hand and a rondel held backwards in the left: the dagger catches the blow, the sword answers it, and every cut carries into the next.",
	models = { right = "Longsword", left = "Rondel" },
	offhand = { name = "Rondel", kind = "Dagger", desc = "A stiff thrusting dagger between two iron discs, held backwards along the forearm. It is for catching blades, and for the gap under the arm.", model = { "Weapons", "Rondel" } },
	stance = "TwinStance",
	lights = {
		swing("TwinCut1", 0.26, 0.12, 0.42, 20, 10, 7.5, 120, 0),
		swing("TwinCut2", 0.24, 0.16, 0.42, 22, 11, 7, 150, 0),
		swing("TwinCut3", 0.34, 0.16, 0.55, 30, 18, 8, 300, 0, { knockback = 8, lunge = 4 }),
	},
	heavy = swing("TwinLunge", 0.5, 0.16, 0.6, 48, 36, 9.5, 50, 0, { charged = 1.5, lunge = 8 }),
	counter = swing("TwinParry", 0.16, 0.1, 0.34, 34, 40, 7.5, 90, 0),
	riposte = { anim = "TwinRiposte", damage = 95, time = 1.15 },
	block = { anim = "TwinCatch", reduce = 0.75, parryWindow = 0.2 },
	parryAnim = "TwinParry",
	speedScale = 1.04,
}
-- the training pell that throws: how many in a winding, how often, how hard and how far (Missiles, server); its
-- arm's angles about the axle (0 straight out over the lane, 90 straight up): cocked at rest, where it lets go,
-- and how far it follows through
DemoConfig.SLINGPELL = { volley = 10, every = 1.8, wind = 0.38, speed = 46, range = 34, damage = 5, apples = 0.3, rest = 235, release = 70, follow = 25 }

----- Arts -----
-- Each origin knows two arts and everyone knows the Lantern's Flare; one is readied at a time
-- (key 1; key 2 is the ancestor Echo's, Rolls.ECHOES), chosen in the hall. shape: "wave" (a crescent that flies out along a line),
-- "ring" (a burst all round you), "cone" (a throw in front), "dash" (a cutting rush with i-frames),
-- "buff" (a blessing on your blade: damage multiplies blows, crit doubles your next one).
-- windup and time are seconds; anim plays stretched to time. reach/width/arc are studs and degrees.
local GOLD = Color3.fromRGB(255, 200, 96)
-- The origins' signature arts (Story Bible, Part 12.4): each origin's thorn has its own nature, and
-- its arts are that nature at work. Ids that an older life readied (Pocket Sand, Loaded Die, Whirlwind)
-- are gone: readyArts drops them.
local ROSE = Color3.fromRGB(230, 60, 70) -- the Heir's briar: white-and-crimson rose-thorn
local CHAIN = Color3.fromRGB(150, 70, 44) -- the Runaway's chain-root: black ivy and iron, rust-red sap
local BARK = Color3.fromRGB(255, 140, 60) -- the Sword-Seeker's ironbark: charred oak, forge-glow seams
DemoConfig.ARTS = {
	gildedcrescent = { name = "Rosewind Cut", origin = "noble", shape = "wave", reach = 26, width = 5, damage = 32, posture = 22, windup = 0.32, time = 0.8, cooldown = 6, anim = "Heavy", color = ROSE,
		desc = "A thorn-blade: the briar tears up out of the ground in a crescent and runs ahead of you, throwing up earth and embers, opening anything in its path at the weak point." },
	-- the breaker (A5): only out of a blow or a snapped guard, on Ember alone (no overdraw); a push that moves no one,
	-- or one a guard meets, leaves you open stunOnFail
	warcry = { name = "Ember Ward", origin = "noble", shape = "ring", reach = 14, damage = 0, posture = 45, breaker = true, cost = 40, push = 8, stunOnFail = 0.8, windup = 0.18, time = 0.5, cooldown = 16, anim = "Parry", color = ROSE,
		desc = "Only when struck or guard-broken, for 40 Ember: a thorn sigil blooms at your feet and throws everyone round you back. If it moves no one, or a guard meets it, you are left open." },
	chainlash = { name = "Shackle Snap", origin = "runaway", shape = "ring", reach = 10, damage = 14, posture = 34, knockback = 14, windup = 0.24, time = 0.6, cooldown = 10, anim = "Light1B", spin = true, color = CHAIN,
		desc = "A chain of iron braided with black ivy, wound round your wrist. Swing it round and shields and guards break on it." },
	drowningroot = { name = "Strangler Bind", origin = "runaway", shape = "grab", reach = 13, arc = 110, damage = 12, ticks = 3, hold = 3, posture = 14, windup = 0.3, time = 0.7, cooldown = 16, anim = "Bash", color = CHAIN,
		desc = "Chain-root seizes the nearest foe and squeezes: held and bleeding for three breaths. Big foes stagger in it." },
	oathbrand = { name = "Forgebrand Edge", origin = "blade", shape = "buff", buff = "damage", amount = 1.4, seconds = 8, windup = 0.25, time = 0.5, cooldown = 20, anim = "Parry", color = BARK,
		desc = "Ironbark wraps your blade and the forge-glow wakes in its seams: for eight breaths every blow lands burning." },
	shadowslip = { name = "Bark Ram", origin = "blade", shape = "dash", reach = 16, width = 4, damage = 26, posture = 32, windup = 0.08, time = 0.36, cooldown = 8, anim = "Light2B", color = BARK,
		desc = "A charge behind a shoulder of bark: whatever stands in the way is smashed through, barricade or man." },
	gildedlash = { name = "Gilded Lash", origin = "upstart", shape = "cone", reach = 12, arc = 70, damage = 18, posture = 26, windup = 0.18, time = 0.5, cooldown = 9, anim = "Bash", color = GOLD,
		desc = "A whip of gilt silk-thorn, out and back: it marks what it strikes, and marked things are easier to hit." },
	bannerbloom = { name = "Banner Bloom", origin = "upstart", shape = "ring", reach = 14, damage = 0, posture = 40, windup = 0.2, time = 0.5, cooldown = 16, anim = "Parry", color = GOLD,
		desc = "A banner-vine unfurls at your back, gold on the wind: those against you falter." },
	lanternflare = { name = "Thorn Nova", shape = "ring", reach = 11, damage = 20, posture = 20, windup = 0.34, time = 0.7, cooldown = 14, anim = "Parry", color = Color3.fromRGB(255, 150, 70),
		desc = "A ring of thorns bursts outward from you, burning: everything close is scorched. It costs." },
}
DemoConfig.ART_WAVE_SPEED = 46 -- studs a second a crescent flies
-- (Bark Plate is trimmed: a stale Art1/Art2 naming it reads as empty everywhere, and readyArts replaces it)
DemoConfig.ART_ORDER = { "gildedcrescent", "warcry", "chainlash", "drowningroot", "oathbrand", "shadowslip", "gildedlash", "bannerbloom", "lanternflare" }

-- the arts an origin knows, in journal order (with origins parked: every art). With a race (race_lineage_plan 4.1):
-- that race's one Art. race nil: every art (the Rootfather's Line)
function DemoConfig.knownArts(origin: string?, race: string?): { string }
	if race ~= nil then
		local own = (require(script.Parent.Rolls) :: any).BY.race[race]
		return if own then { own.art } else {}
	end
	local out = {}
	for _, id in DemoConfig.ART_ORDER do
		local art = DemoConfig.ARTS[id]
		if not DemoConfig.ORIGINS_ON or art.origin == nil or art.origin == origin then
			table.insert(out, id)
		end
	end
	return out
end

----- Origins and outfits -----
-- Each origin dresses the risen body differently. Clothes are classic 2D Shirt and Pants
-- textures, painted separately for every palette; accessories (pieces and toggles) are 3D meshes
-- from ReplicatedStorage.Demo.Assets.Clothes (each carries Limb and Offset attributes).
export type Palette = { name: string, cloak: Color3, shirt: string, pants: string }

local function art(id: number): string
	return "rbxassetid://" .. id
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- The four sword styles (keyed by the origins they were made for; a player picks one, an NPC fights in its
-- origin's). How each carries a blade: its draw (H; the sheathe is the same played backwards, and grab
-- is the second the hand closes on the hilt), its one-handed stance, and its run with the blade
-- out. Shields and greatswords keep their own stance and run; a greatsword is always drawn from the back.
-- edge: the swing's trail; spark: what flies off a hit (gilded, cold steel, rust and ember, ruby)
DemoConfig.STYLES = {
	noble = { draw = "DrawNoble", time = 1.35, grab = 0.3, stance = "StanceNoble", run = "RunNoble", edge = Color3.fromRGB(255, 214, 130), spark = Color3.fromRGB(255, 200, 110) },
	blade = { draw = "DrawBlade", time = 0.95, grab = 0.24, stance = "StanceBlade", run = "RunBlade", edge = Color3.fromRGB(205, 222, 240), spark = Color3.fromRGB(225, 238, 255) },
	runaway = { draw = "DrawRunaway", time = 1.0, grab = 0.18, stance = "StanceRunaway", run = "RunRunaway", edge = Color3.fromRGB(222, 118, 70), spark = Color3.fromRGB(255, 132, 58) },
	upstart = { draw = "DrawUpstart", time = 1.25, grab = 0.28, stance = "StanceUpstart", run = "RunUpstart", edge = Color3.fromRGB(255, 92, 104), spark = Color3.fromRGB(255, 170, 90) },
}
-- what a player is shown of each style, in this order
DemoConfig.STYLE_IDS = { "blade", "noble", "runaway", "upstart" }
DemoConfig.STYLE_TEXT = {
	blade = { title = "Soldier's Guard", blurb = "Plain and quick: a level guard, a cold steel edge, a short sure finish." },
	noble = { title = "High Guard", blurb = "Taught in the fencing hall: the blade carried high and gilded, an unhurried, formal finish." },
	runaway = { title = "Low Guard", blurb = "Learned the hard way: low and loose, rust and ember off the edge, a quick finish up close." },
	upstart = { title = "Flourish", blurb = "All swagger: a showman's carriage, a red edge, and a finish with a twirl." },
}

-- the sword style a body fights in: its own (Style, a player's choice), else its origin's (an NPC), else the blade's
function DemoConfig.styleOf(body: Instance?): string
	local s = body and (body:GetAttribute("Style") or body:GetAttribute("Origin"))
	return if type(s) == "string" and DemoConfig.STYLES[s] then s else "blade"
end

DemoConfig.ORIGINS = {
	runaway = {
		relic = "Shackle",
		pieces = {},
		palettes = {
			{ name = "Sackcloth", cloak = rgb(92, 80, 62), shirt = art(127787378172346), pants = art(71197259083737) },
			{ name = "River mud", cloak = rgb(58, 54, 46), shirt = art(85560523695160), pants = art(87301994069802) },
			{ name = "Faded rust", cloak = rgb(96, 58, 44), shirt = art(80818656673131), pants = art(104748224841955) },
		},
		toggles = {
			{ key = "shackle", label = "Broken shackle", pieces = { "Shackle" }, default = true },
		},
		cloaks = { "Tattered", "None" },
	},
	noble = {
		relic = "SignetRing",
		pieces = {},
		palettes = {
			{ name = "Caldrell blue", cloak = rgb(26, 34, 72), shirt = art(121733111644725), pants = art(85038104040057) },
			{ name = "Wine and gold", cloak = rgb(92, 22, 32), shirt = art(79582879736053), pants = art(107035000347364) },
			{ name = "Mourning black", cloak = rgb(20, 20, 24), shirt = art(72637326502135), pants = art(75500859080152) },
		},
		toggles = {
			{ key = "chain", label = "The heirloom", pieces = { "Heirloom" }, default = true },
		},
		cloaks = { "Long", "Short", "Half-cape", "Hooded", "Royal", "Swallowtail", "Tattered", "None" },
	},
	blade = {
		relic = "RustedSword",
		pieces = {},
		palettes = {
			{ name = "Field linen", cloak = rgb(74, 82, 52), shirt = art(95214406759009), pants = art(111822477197176) },
			{ name = "Muster grey", cloak = rgb(66, 70, 74), shirt = art(110413501931432), pants = art(99629511550353) },
			{ name = "Wold green", cloak = rgb(52, 66, 40), shirt = art(108514738292748), pants = art(120876745956265) },
		},
		toggles = {
			{ key = "bracers", label = "Leather bracers", pieces = { "BracerL", "BracerR" }, default = true },
		},
		cloaks = { "Short", "Long", "None" },
	},
	upstart = {
		relic = "Deed",
		pieces = {},
		palettes = {
			{ name = "Sellsword", cloak = rgb(112, 40, 40), shirt = art(97934064812650), pants = art(120187608683388) },
			{ name = "Coin and soot", cloak = rgb(150, 112, 44), shirt = art(137215727342487), pants = art(123742485832145) },
			{ name = "Barge oak", cloak = rgb(70, 52, 36), shirt = art(72910279932639), pants = art(89827018571732) },
		},
		toggles = {
			{ key = "pauldron", label = "Steel pauldron", pieces = { "Pauldron" }, default = true },
		},
		cloaks = { "Long", "Short", "None" },
	},
}
----- The household's men -----
-- House Caldrell's guard, no two turned out alike: painted (2D) armour in the house's blue, each
-- his own skin, face and hair, and what he straps on over it (3D pieces from Assets.Clothes, and a
-- kettle helm where helm is set). Outfit.household(body, n) dresses the n-th; the list wraps round.
DemoConfig.HOUSEHOLD = {
	{ name = "tabard and ring", shirt = art(86912342527769), pants = art(121791458884452), skin = 2, face = 5, hair = "HairCropped", hairColor = rgb(52, 40, 32), pieces = { "BracerL", "BracerR" }, helm = true },
	{ name = "quartered surcoat", shirt = art(95554679753053), pants = art(133937551098505), skin = 1, face = 8, hair = "HairTied", hairColor = rgb(136, 104, 62), pieces = { "Pauldron" } },
	{ name = "blue gambeson", shirt = art(101576474244000), pants = art(89964063155274), skin = 4, face = 7, hair = "HairCrest", hairColor = rgb(28, 24, 22), pieces = {} },
	{ name = "blued brigandine", shirt = art(101533432957504), pants = art(121791458884452), skin = 3, face = 6, hair = nil, hairColor = rgb(0, 0, 0), pieces = { "Pauldron", "BracerR" }, helm = true },
	{ name = "breastplate and sash", shirt = art(102148807212090), pants = art(133937551098505), skin = 5, face = 7, hair = "HairTied", hairColor = rgb(150, 148, 144), pieces = { "BracerL", "BracerR" } },
	{ name = "tabard, bare-headed", shirt = art(86912342527769), pants = art(89964063155274), skin = 6, face = 5, hair = "HairCropped", hairColor = rgb(20, 18, 18), pieces = { "Pauldron" } },
	{ name = "gambeson and helm", shirt = art(101576474244000), pants = art(121791458884452), skin = 1, face = 6, hair = nil, hairColor = rgb(0, 0, 0), pieces = { "BracerL" }, helm = true },
	{ name = "quartered, tied hair", shirt = art(95554679753053), pants = art(89964063155274), skin = 3, face = 8, hair = "HairCrest", hairColor = rgb(96, 60, 36), pieces = { "BracerL", "BracerR" } },
}

----- The body under the clothes -----
-- Players start from StarterPlayer.StarterCharacter (edit it head to toe in Studio), then pick
-- these in the Gallery's Portrait. Hair styles are meshes in ReplicatedStorage.Demo.Assets.Hair.
DemoConfig.LOOKS = {
	skins = {
		{ name = "Fair", color = rgb(234, 196, 164) },
		{ name = "Wind-burned", color = rgb(214, 160, 126) },
		{ name = "Olive", color = rgb(186, 142, 102) },
		{ name = "Bronze", color = rgb(148, 100, 66) },
		{ name = "Umber", color = rgb(104, 68, 46) },
		{ name = "Deep", color = rgb(70, 46, 32) },
	},
	-- living faces: the drawing, its closed lids, and its mouth parted on a breath (FaceRig plays them)
	faces = {
		{ name = "Heir", id = art(139381250167365), lids = art(135578542270109), breath = art(106859620132215), blank = art(75738553880024), worry = art(98978914481550) },
		{ name = "Veteran", id = art(124491725340892), lids = art(77286638955929), breath = art(82669121785172) },
		{ name = "Scarred", id = art(120564218696595), lids = art(133810272269122), breath = art(88915547982878) },
		{ name = "Fierce", id = art(105675107971959), lids = art(87589461206941), breath = art(85669169317791) },
		-- the household's men: plain soldiers' faces in the same hand (5 to 8; see HOUSEHOLD)
		{ name = "Guard, plain", id = art(89867942146075), lids = art(111265130272544), breath = art(131557653504046) },
		{ name = "Guard, stern", id = art(75620251491255), lids = art(109835972684058), breath = art(131557653504046) },
		{ name = "Guard, worn", id = art(97722102201889), lids = art(139901103677644), breath = art(131557653504046) },
		{ name = "Guard, young", id = art(120271927928457), lids = art(140725783006596), breath = art(131557653504046) },
		-- the common folk (9 to 14; see FOLK): the old, the gaunt, the cheerful, and the women's faces
		{ name = "Old man", id = art(136639885965495), lids = art(133597499538255), breath = art(80336433235591) },
		{ name = "Woman", id = art(74372811218428), lids = art(73828232209186), breath = art(80336433235591) },
		{ name = "Older woman", id = art(106462390125237), lids = art(83169564619244), breath = art(80336433235591) },
		{ name = "Gaunt", id = art(90140227829055), lids = art(103795702236835), breath = art(80336433235591) },
		{ name = "Cheerful", id = art(95475121085871), lids = art(103753404277724), breath = art(80336433235591) },
		{ name = "Young woman", id = art(70518932420945), lids = art(80025985658760), breath = art(80336433235591) },
	},
	hairs = {
		-- Accessories (AccessoryType Hair) from Assets.HairStyles, fitted to each head they go on. The first
		-- four are the old plain styles (kept at their places: the people you meet are dressed by number);
		-- hero styles are offered to the heir in the Portrait; folk = who in the valley may wear it.
		{ name = "Cropped", style = "Cropped", asset = "HairCropped", folk = "any" },
		{ name = "Tied back", style = "PonyLow", asset = "HairTied", folk = "woman" },
		{ name = "Warrior crest", style = "Mohawk", asset = "HairCrest", folk = "man" },
		{ name = "Shorn", style = "Buzz", folk = "man" },
		{ name = "Swept", style = "SideSwept", asset = "HairSwept", hero = true },
		{ name = "Wolf cut", style = "WolfCut", asset = "HairWolf", hero = true },
		{ name = "Curtain", style = "Curtains", asset = "HairCurtain", hero = true },
		{ name = "Prince's tail", style = "Prince", asset = "HairPrince", hero = true },
		{ name = "Crew cut", style = "Crew", hero = true, folk = "man" },
		{ name = "Side parting", style = "SidePart", hero = true, folk = "man" },
		{ name = "Slicked back", style = "SlickBack", hero = true, folk = "man" },
		{ name = "Tousled crop", style = "Textured", hero = true, folk = "man" },
		{ name = "Caesar", style = "Caesar", hero = true, folk = "man" },
		{ name = "Courtier's quiff", style = "Pompadour", hero = true },
		{ name = "Shaved sides", style = "Undercut", hero = true, folk = "man" },
		{ name = "Ridge", style = "Fauxhawk", hero = true },
		{ name = "Spiked", style = "Spiky", hero = true, folk = "man" },
		{ name = "Elfin crop", style = "Pixie", hero = true, folk = "woman" },
		{ name = "Receding", style = "Receding", hero = true, folk = "man" },
		{ name = "Monk's tonsure", style = "Tonsure", hero = true, folk = "man" },
		{ name = "Shaggy", style = "Shaggy", hero = true, folk = "man" },
		{ name = "Wavy", style = "Wavy", hero = true, folk = "woman" },
		{ name = "Bob", style = "Bob", hero = true, folk = "woman" },
		{ name = "Bob with fringe", style = "BobFringe", hero = true, folk = "woman" },
		{ name = "Mullet", style = "Mullet", hero = true, folk = "man" },
		{ name = "Bowl cut", style = "BowlCut", hero = true, folk = "man" },
		{ name = "Page", style = "Pageboy", hero = true, folk = "woman" },
		{ name = "Unkempt", style = "Messy", hero = true, folk = "man" },
		{ name = "Short curls", style = "CurlyShort", hero = true, folk = "man" },
		{ name = "Long, centre parted", style = "LongStraight", hero = true, folk = "woman" },
		{ name = "Long, side parted", style = "LongSidePart", hero = true, folk = "woman" },
		{ name = "Long waves", style = "LongWavy", hero = true, folk = "woman" },
		{ name = "Long curls", style = "LongCurly", hero = true, folk = "woman" },
		{ name = "Waist-length", style = "WaistLength", hero = true, folk = "woman" },
		{ name = "Windswept", style = "Windswept", hero = true },
		{ name = "Long, slicked", style = "SlickLong", hero = true },
		{ name = "Locks", style = "Dreads", hero = true },
		{ name = "Short locks", style = "ShortDreads", hero = true, folk = "man" },
		{ name = "Crown of curls", style = "Afro", hero = true },
		{ name = "Big curls", style = "BigCurls", hero = true, folk = "woman" },
		{ name = "High tail", style = "PonyHigh", hero = true, folk = "woman" },
		{ name = "Curled tail", style = "CurlyPony", hero = true, folk = "woman" },
		{ name = "Top knot", style = "TopKnot", hero = true },
		{ name = "Low bun", style = "LowBun", hero = true, folk = "woman" },
		{ name = "Swordsman's knot", style = "SamuraiKnot", hero = true },
		{ name = "Single braid", style = "Braid", hero = true, folk = "woman" },
		{ name = "Northman's braid", style = "VikingBraid", hero = true },
		{ name = "Half up", style = "HalfUp", hero = true, folk = "woman" },
		{ name = "Twin braids", style = "TwinBraids", hero = true, folk = "woman" },
		{ name = "Twin buns", style = "DoubleBuns", hero = true, folk = "woman" },
		{ name = "Braided crown", style = "CrownBraid", hero = true, folk = "woman" },
		{ name = "Warrior's braids", style = "WarriorBraids", hero = true },
		{ name = "Long with fringe", style = "LongFringe", hero = true, folk = "woman" },
		-- Captain Varek's own: the old cropped crest mesh, kept for him alone (DemoConfig.VAREK_HAIR)
		{ name = "Varek's crest", asset = "HairCrest" },
	},
	-- the house blue first (the default); the rest for a player to pick in the hall (only players read this list)
	hairColors = {
		{ name = "House blue", color = rgb(46, 86, 168) },
		{ name = "Black", color = rgb(24, 22, 22) },
		{ name = "Dark brown", color = rgb(58, 40, 30) },
		{ name = "Chestnut", color = rgb(104, 62, 38) },
		{ name = "Auburn", color = rgb(132, 54, 34) },
		{ name = "Fair", color = rgb(196, 160, 104) },
		{ name = "Ash grey", color = rgb(142, 138, 132) },
		{ name = "White", color = rgb(214, 210, 204) },
	},
}

DemoConfig.VAREK_HAIR = #DemoConfig.LOOKS.hairs
-- faces made of parts (the Portrait): each eye style is its whites/lines/brows, an iris the eye colour tints,
-- and closed lids for the blink; each mouth has its parted breath. (scratchpad face/paint_faces.py)
DemoConfig.LOOKS.eyes = {
	{ name = "Sharp", eyes = art(137716848677894), iris = art(126229902092072), lids = art(138827065281990) },
	{ name = "Soft", eyes = art(123284502665857), iris = art(72297499628337), lids = art(79779525518993) },
	{ name = "Hooded", eyes = art(120601851476518), iris = art(122375691801697), lids = art(127818857353922) },
	{ name = "Wide", eyes = art(103705697702110), iris = art(95702287737179), lids = art(136268983808899) },
	{ name = "Narrow", eyes = art(102569908180453), iris = art(99056849323963), lids = art(139007123648357) },
	{ name = "Tired", eyes = art(140603876160674), iris = art(90886107548927), lids = art(78066659270678) },
	{ name = "Fierce", eyes = art(96826299650789), iris = art(103286500995197), lids = art(71444431352258) },
	{ name = "Doe", eyes = art(135300384381480), iris = art(138681262748189), lids = art(91776858009937) },
}
DemoConfig.LOOKS.eyeColors = {
	{ name = "Grey-green", color = rgb(128, 150, 118) },
	{ name = "Brown", color = rgb(112, 74, 46) },
	{ name = "Hazel", color = rgb(150, 120, 62) },
	{ name = "Blue", color = rgb(80, 116, 168) },
	{ name = "Grey", color = rgb(142, 146, 152) },
	{ name = "Amber", color = rgb(200, 144, 60) },
	{ name = "Dark", color = rgb(52, 42, 40) },
	{ name = "Silver", color = rgb(196, 198, 204) },
}
DemoConfig.LOOKS.noses = {
	{ name = "Slight", id = art(109153648372717) },
	{ name = "Straight", id = art(136324237679436) },
	{ name = "Button", id = art(113522804193807) },
	{ name = "Hooked", id = art(127509212737789) },
	{ name = "Broad", id = art(70395530057384) },
}
DemoConfig.LOOKS.mouths = {
	{ name = "Neutral", id = art(114464914429091), breath = art(135727720415326) },
	{ name = "Faint smile", id = art(88844757311150), breath = art(102723168823757) },
	{ name = "Smirk", id = art(120179845926593), breath = art(116326246292516) },
	{ name = "Frown", id = art(91911807958058), breath = art(140566295184180) },
	{ name = "Stern", id = art(74011120457056), breath = art(110751837676072) },
	{ name = "Full", id = art(92182119319854), breath = art(105935889410748) },
	{ name = "Grin", id = art(132414103722748), breath = art(87585802195383) },
}

-- looks worn over a face for a scene (FaceRig.setMood): each is drawn for one drawing only (`face`)
DemoConfig.MOODS = {
	calm = { face = DemoConfig.LOOKS.faces[1].id, texture = "rbxassetid://83426992566143" }, -- the heir: mouth closed
	scream = { face = DemoConfig.LOOKS.faces[1].id, texture = "rbxassetid://106788296633690" }, -- the heir: his captain's name
	grin = { face = DemoConfig.LOOKS.faces[2].id, texture = "rbxassetid://116013319238340" }, -- Captain Varek's smile
}
DemoConfig.ORIGIN_IDS = { "runaway", "noble", "blade", "upstart" }
DemoConfig.ORIGIN_TEXT = { -- title, tagline
	runaway = { title = "The Runaway", tagline = "Escaped from the slave traders" },
	noble = { title = "The Fallen Noble", tagline = "Last of House Caldrell" },
	blade = { title = "The Blade-Seeker", tagline = "A commoner who would wield a sword" },
	upstart = { title = "The Upstart", tagline = "Would be lord of Thornmarch" },
}

-- cloak shapes: grid size, length in studs, how ragged the hem is
DemoConfig.CLOAKS = {
	Long = { rows = 7, cols = 5, length = 4.4, width = 2.3, tatter = 0 },
	Short = { rows = 5, cols = 5, length = 2.8, width = 2.2, tatter = 0.15 },
	Tattered = { rows = 6, cols = 5, length = 3.6, width = 2.2, tatter = 0.55 },
	Champion = { rows = 8, cols = 5, length = 4.8, width = 2.4, tatter = 0.2 },
	-- over the left shoulder only, to the hip (shift: how far off the middle of the back it hangs)
	["Half-cape"] = { rows = 5, cols = 4, length = 3.0, width = 1.5, tatter = 0, shift = -0.5, flare = 0.03 },
	-- long, with the hood thrown back on the shoulders
	Hooded = { rows = 7, cols = 5, length = 4.2, width = 2.3, tatter = 0.05, hood = true },
	-- to the heel and flared, hemmed in gold (trim: the hem's colour, over trimRows rows)
	Royal = { rows = 8, cols = 6, length = 4.9, width = 2.5, tatter = 0, flare = 0.11, trim = rgb(198, 162, 84), trimRows = 1 },
	-- split up the middle into two tails (split: how many rows up from the hem)
	Swallowtail = { rows = 7, cols = 6, length = 4.3, width = 2.3, tatter = 0, split = 3, flare = 0.09 },
}

----- Enemies -----
DemoConfig.ENEMIES = {
	Skeleton = {
		display = "Risen Bones",
		health = 70,
		posture = 50,
		walkSpeed = 10,
		runSpeed = 15,
		aggro = 48,
		leash = 120,
		weapon = "Longsword",
		rust = true,
		attacks = {
			swing("SkelAttack1", 0.6, 0.16, 0.65, 22, 0, 7.5, 100, 0),
			swing("SkelAttack2", 0.5, 0.2, 0.8, 28, 0, 9, 70, 0, { lunge = 8 }),
		},
		postureRegen = 8,
		staggerOnHit = true,
	},
	Champion = {
		boss = true, -- (the boss bar, its own way of fighting: Enemies)
		display = "The Varrish Champion",
		subtitle = "Undying Blade of Kael Dorne",
		health = 900,
		posture = 220,
		walkSpeed = 12,
		runSpeed = 19,
		aggro = 70,
		leash = 200,
		weapon = "Sabre",
		attacks = {
			swing("Light1", 0.32, 0.14, 0.3, 30, 0, 8, 120, 0),
			swing("Light2", 0.26, 0.14, 0.3, 30, 0, 8, 120, 0),
			swing("Light3", 0.36, 0.16, 0.5, 38, 0, 8.5, 90, 0, { lunge = 6 }),
			swing("Thrust", 0.62, 0.22, 0.7, 55, 0, 13, 40, 0, { lunge = 16, unblockable = true }),
			swing("Heavy", 0.95, 0.18, 0.55, 48, 0, 9, 100, 0, { lunge = 5, feint = true }),
		},
		postureRegen = 14,
		staggerOnHit = false,
		phaseTwo = 0.5,
	},
	-- House Gorran's men (the rival vassal), storming House Caldrell's castle: dark green and black,
	-- the boar on their tabards, kettle helms
	Raider = {
		display = "Gorran Raider",
		side = "gorran",
		voice = "raider",
		hunter = true, -- (comes for a fight; needs no line of sight to find one)
		leaps = true,
		health = 80,
		posture = 70,
		walkSpeed = 12,
		runSpeed = 16,
		aggro = 200,
		leash = 400,
		weapon = "Longsword",
		look = { origin = "blade", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 1, hair = 1, hairColor = 1 } },
		colour = Color3.fromRGB(34, 62, 38),
		attacks = {
			swing("Light1", 0.55, 0.16, 0.6, 22, 0, 7.5, 100, 0),
			swing("Light2", 0.5, 0.16, 0.7, 26, 0, 7.5, 100, 0, { lunge = 5 }),
			swing("Heavy", 0.8, 0.18, 0.8, 34, 0, 8.5, 80, 0, { lunge = 6 }),
		},
		postureRegen = 14,
		staggerOnHit = false,
	},
	-- the man who holds their watch-post on the east road (the prologue's errand): a raider and a half
	RaidSergeant = {
		display = "Gorran Sergeant",
		side = "gorran",
		voice = "raider",
		hunter = true,
		leaps = true,
		health = 150,
		posture = 95,
		walkSpeed = 12,
		runSpeed = 17,
		aggro = 200,
		leash = 400,
		weapon = "Longsword",
		look = { origin = "blade", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 4, face = 6, hair = 1, hairColor = 1 } },
		colour = Color3.fromRGB(34, 62, 38),
		attacks = {
			swing("Light1", 0.5, 0.16, 0.55, 14, 0, 7.5, 100, 0),
			swing("Light2", 0.45, 0.16, 0.6, 16, 0, 7.5, 100, 0, { lunge = 6 }),
			swing("Heavy", 0.75, 0.18, 0.8, 24, 0, 8.5, 80, 0, { lunge = 7 }),
		},
		postureRegen = 12,
	},
	-- the rival's champion at the gate (see TUSK below)
	RaidChampion = nil :: any,
	-- your own guards, turned: Caldrell blue, kettle helms
	Traitor = {
		display = "Caldrell Guard",
		side = "traitor",
		hunter = true,
		health = 80,
		posture = 70,
		walkSpeed = 13,
		runSpeed = 17,
		aggro = 220,
		leash = 420,
		focus = true,
		weapon = "Longsword",
		household = true, -- (each his own livery, hair and straps: DemoConfig.HOUSEHOLD)
		pieces = {},
		look = { origin = "noble", palette = 1, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 1, hair = 1, hairColor = 1 } },
		attacks = {
			swing("Light1", 0.5, 0.16, 0.6, 12, 0, 7.5, 100, 0),
			swing("Light2", 0.45, 0.16, 0.6, 14, 0, 7.5, 100, 0, { lunge = 5 }),
			swing("Thrust", 0.6, 0.2, 0.7, 16, 0, 9, 50, 0, { lunge = 8 }),
		},
		postureRegen = 12,
		staggerOnHit = false,
	},
	-- and the one who turned them
	TraitorCaptain = {
		display = "Captain Varek",
		side = "traitor",
		hunter = true,
		leader = true,
		temper = { aggression = 0.7, caution = 0.5, cunning = 1 },
		health = 140,
		posture = 100,
		walkSpeed = 13,
		runSpeed = 17,
		aggro = 220,
		leash = 420,
		focus = true,
		weapon = "VarekSpear",
		face = true,
		hair = Color3.fromRGB(120, 116, 110),
		pieces = {},
		bare = { "Brigandine" }, -- (his own painted shirt, no plate over it)
		look = { origin = "upstart", palette = 1, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 2, hair = DemoConfig.VAREK_HAIR, hairColor = 1 } },
		attacks = {
			swing("VarekThrust1", 0.42, 0.14, 0.5, 14, 0, 10, 50, 0),
			swing("VarekSweep", 0.45, 0.16, 0.55, 14, 0, 10, 150, 0),
			swing("VarekThrust2", 0.55, 0.2, 0.6, 20, 0, 11, 50, 0, { lunge = 10 }),
		},
		postureRegen = 16,
		staggerOnHit = false,
	},
}

-- Brannoc the Tusk, House Gorran's champion at the gate: heavy plate, a boar-tusked helm, and
-- Tuskmoon, a great maul with a crescent blade and a blood-moon stone in its head. His magic is
-- blood and moon. He can be killed, by your hand (Varek and the guards only ever wear him down).
--   overhead: the slow crushing blow. Parry it. It craters the ground and breaks what's near.
--   sweep: wide and level, can't be blocked. Roll through it. It smashes everything in its arc.
--   gore: a short charge behind the tusks.   upper: a rising blow that rips up the stones.
--   crescent: a blood crescent cut loose along the ground. Sidestep it.
--   moonfall: red moonlight falls where you stand, and round it. Get out of the rings.
--   bloodmoon: once (at moonAt of his health, or half a minute in): the moon rises red, a shockwave
--     throws you back, and from then on he's faster and calls the moon more often.
local TUSK = {
	overhead = swing("TuskOverhead", 1.0, 0.22, 0.95, 34, 0, 10.5, 60, 0, { lunge = 4, quake = 8 }),
	sweep = swing("TuskSweep", 0.85, 0.3, 0.9, 28, 0, 11.5, 200, 0, { lunge = 5, unblockable = true, wreck = 10 }),
	gore = swing("TuskGore", 0.5, 0.2, 0.75, 20, 0, 9, 60, 0, { lunge = 13 }),
	upper = swing("TuskUpper", 0.7, 0.2, 0.8, 24, 0, 10, 80, 0, { lunge = 3, quake = 5 }),
	crescent = swing("TuskCrescent", 0.9, 0.25, 0.8, 22, 0, 0, 0, 0, { cast = "crescent", speed = 62, range = 85, width = 4.5 }),
	moonfall = swing("TuskMoonCall", 1.3, 0.3, 1.0, 26, 0, 0, 0, 0, { cast = "moonfall", radius = 7, delay = 1.25 }),
	bloodmoon = swing("TuskBloodMoon", 1.6, 0.4, 0.8, 12, 0, 0, 0, 0, { cast = "bloodmoon", radius = 15 }),
}
DemoConfig.ENEMIES.RaidChampion = {
	display = "Brannoc the Tusk",
	subtitle = "Champion of House Gorran",
	side = "gorran",
	voice = "raider",
	hunter = true,
	duel = true, -- nobody else joins his fight until the raid says so
	noGuard = true,
	leaps = true,
	reach = 8.5,
	temper = { aggression = 1, caution = 0.1, cunning = 0.3 },
	health = 600,
	posture = 170,
	walkSpeed = 10,
	runSpeed = 14,
	aggro = 220,
	leash = 420,
	focus = true,
	moonAt = 0.8,
	scale = 1.25,
	champion = true,
	weapon = "Tuskmoon",
	stance = "TuskStance",
	walk = "TuskWalk",
	leapAnim = "TuskLeap",
	tauntAnim = "TuskRoar",
	look = { origin = "blade", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 3, face = 1, hair = 1, hairColor = 1 } },
	attacks = { TUSK.gore, TUSK.upper, TUSK.sweep, TUSK.overhead }, -- (the heaviest last)
	moves = TUSK,
	postureRegen = 22,
	staggerOnHit = false,
}

-- House Gorran's men at the old watch-post, five years on. It's a restricted place: they warn you
-- off before they draw. Same green and black; the sergeant gives the orders, and they lose heart
-- when he falls.
DemoConfig.ENEMIES.GorranSoldier = {
	display = "Gorran Soldier",
	side = "gorran",
	voice = "watch",
	sheathes = true, -- (blades stay put away until the alarm)
	leaps = true,
	health = 75,
	posture = 65,
	walkSpeed = 11,
	runSpeed = 17,
	aggro = 58,
	leash = 170,
	weapon = "Longsword",
	look = { origin = "blade", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 1, hair = 1, hairColor = 1 } },
	colour = Color3.fromRGB(34, 62, 38),
	attacks = {
		swing("Light1", 0.5, 0.16, 0.6, 11, 0, 7.5, 100, 0),
		swing("Light2", 0.46, 0.16, 0.65, 12, 0, 7.5, 100, 0, { lunge = 5 }),
		swing("Heavy", 0.78, 0.18, 0.8, 17, 0, 8.5, 80, 0, { lunge = 6 }),
	},
	postureRegen = 10,
	staggerOnHit = false,
}
-- a town's watch (Townsfolk): townsfolk with blades and kettle helms, grey tabards. They let anyone
-- into the town, and hunt whoever the folk report or they see do harm (an open AI zone)
DemoConfig.ENEMIES.TownGuard = {
	display = "Town Watch",
	side = "town",
	voice = "town",
	sheathes = true,
	leaps = true,
	health = 100,
	posture = 80,
	walkSpeed = 10,
	runSpeed = 17,
	aggro = 60,
	leash = 220,
	weapon = "Longsword",
	face = true,
	look = { origin = "blade", palette = 2, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 5, hair = 4, hairColor = 1 } },
	colour = Color3.fromRGB(70, 74, 84),
	attacks = {
		swing("Light1", 0.5, 0.16, 0.6, 22, 0, 7.5, 100, 0),
		swing("Light2", 0.46, 0.16, 0.65, 24, 0, 7.5, 100, 0, { lunge = 5 }),
		swing("Heavy", 0.78, 0.18, 0.8, 34, 0, 8.5, 80, 0, { lunge = 6 }),
	},
	postureRegen = 10,
	staggerOnHit = false,
}
DemoConfig.ENEMIES.GorranSergeant = {
	display = "Sergeant Odrick",
	side = "gorran",
	voice = "watch",
	sheathes = true,
	leader = true,
	health = 200,
	posture = 140,
	walkSpeed = 12,
	runSpeed = 17,
	aggro = 62,
	leash = 170,
	scale = 1.08,
	weapon = "Longsword",
	face = true,
	hair = Color3.fromRGB(70, 66, 62),
	pieces = { "Brigandine", "Pauldron" },
	cloak = Color3.fromRGB(24, 44, 28),
	look = { origin = "blade", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 3, face = 3, hair = 1, hairColor = 1 } },
	colour = Color3.fromRGB(34, 62, 38),
	attacks = {
		swing("Light1", 0.42, 0.14, 0.5, 26, 0, 8, 110, 0),
		swing("Light2", 0.4, 0.14, 0.5, 26, 0, 8, 110, 0),
		swing("Thrust", 0.55, 0.2, 0.6, 38, 0, 10, 50, 0, { lunge = 10 }),
	},
	postureRegen = 20,
	staggerOnHit = false,
	temper = { aggression = 0.75, caution = 0.5, cunning = 0.95 },
}

-- Behind the great door: Ser Aldren Grey, Ser Osmund's ancestor, who swore to keep the door three
-- hundred years ago and keeps it still, hollow in his grey harness. A boss (boss bar): the
-- Varrish Champion's way of fighting, heavier, and a second wind at half his strength.
DemoConfig.ENEMIES.Warden = {
	boss = true,
	display = "Ser Aldren Grey",
	subtitle = "The Hollow Warden of the Great Door",
	health = 1300,
	posture = 280,
	walkSpeed = 12,
	runSpeed = 18,
	aggro = 80,
	leash = 220,
	weapon = "Longsword",
	helm = true,
	pieces = { "Brigandine", "Pauldron" },
	cloak = Color3.fromRGB(46, 50, 58),
	colour = Color3.fromRGB(78, 84, 92),
	hair = Color3.fromRGB(30, 30, 32),
	look = { origin = "noble", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 1, face = 1, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.32, 0.14, 0.3, 32, 0, 8.5, 120, 0),
		swing("Light2", 0.26, 0.14, 0.3, 32, 0, 8.5, 120, 0),
		swing("Light3", 0.36, 0.16, 0.5, 40, 0, 9, 90, 0, { lunge = 7 }),
		swing("Thrust", 0.6, 0.22, 0.7, 58, 0, 13, 40, 0, { lunge = 18, unblockable = true }),
		swing("Heavy", 0.95, 0.18, 0.55, 52, 0, 9.5, 100, 0, { lunge = 6, feint = true }),
		-- his own: the shield driven into your guard (it breaks it), and the oath-strike: wide, unblockable
		swing("AIKick", 0.42, 0.16, 0.5, 24, 0, 7, 70, 0, { lunge = 6, guardBreak = true }),
		swing("Heavy", 0.85, 0.22, 0.8, 60, 0, 11.5, 220, 0, { lunge = 4, unblockable = true }),
	},
	plan = "warden",
	shield = true,
	summon = "GreyKnight",
	summonLine = "Brothers. Rise. The door is not yet kept.",
	postureRegen = 16,
	staggerOnHit = false,
	phaseTwo = 0.5,
}
-- the knights of House Grey who kept the door with him, called up when he falters
DemoConfig.ENEMIES.GreyKnight = {
	display = "Grey Knight",
	side = "dead",
	hunter = true,
	health = 110,
	posture = 90,
	walkSpeed = 12,
	runSpeed = 16,
	aggro = 120,
	leash = 160,
	weapon = "Longsword",
	helm = true,
	pieces = { "Gambeson" },
	colour = Color3.fromRGB(78, 84, 92),
	look = { origin = "noble", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 1, face = 1, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.5, 0.16, 0.6, 24, 0, 7.5, 100, 0),
		swing("Light2", 0.46, 0.16, 0.65, 26, 0, 7.5, 100, 0, { lunge = 5 }),
		swing("Heavy", 0.8, 0.18, 0.8, 36, 0, 8.5, 80, 0, { lunge = 6 }),
	},
	postureRegen = 10,
	staggerOnHit = false,
}

-- Midroa's slavers: sellswords gone bad, squatting in the ruins with their stock in cages. Blades
-- put away until the alarm, and no warnings: seen in their camp, you're fought (Folk: a watch whose
-- ZoneCore is the whole camp). Each face is their own (Folk dresses them in turn). The lieutenant
-- holds a camp: a slaver and a half, and the rest lose heart when he falls.
DemoConfig.ENEMIES.Slaver = {
	display = "Slaver",
	side = "slaver",
	voice = "slaver",
	sheathes = true,
	leaps = true,
	face = true,
	health = 70,
	posture = 60,
	walkSpeed = 11,
	runSpeed = 17,
	aggro = 56,
	leash = 160,
	weapon = "Longsword",
	look = { origin = "upstart", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 5, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.52, 0.16, 0.6, 10, 0, 7.5, 100, 0),
		swing("Light2", 0.48, 0.16, 0.65, 12, 0, 7.5, 100, 0, { lunge = 5 }),
		swing("Heavy", 0.8, 0.18, 0.8, 16, 0, 8.5, 80, 0, { lunge = 6 }),
	},
	postureRegen = 10,
	staggerOnHit = false,
	temper = { aggression = 0.6, caution = 0.45, cunning = 0.5 },
}
DemoConfig.ENEMIES.SlaverLieutenant = {
	display = "Slaver Lieutenant",
	side = "slaver",
	voice = "slaver",
	sheathes = true,
	leaps = true,
	leader = true,
	face = true,
	health = 150,
	posture = 105,
	walkSpeed = 12,
	runSpeed = 17,
	aggro = 60,
	leash = 170,
	scale = 1.06,
	weapon = "Longsword",
	hair = Color3.fromRGB(46, 36, 30),
	pieces = { "Brigandine", "Pauldron" },
	cloak = Color3.fromRGB(70, 26, 24),
	look = { origin = "upstart", palette = 1, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 3, face = 6, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.44, 0.14, 0.5, 13, 0, 8, 110, 0),
		swing("Light2", 0.42, 0.14, 0.5, 13, 0, 8, 110, 0),
		swing("Thrust", 0.56, 0.2, 0.6, 18, 0, 10, 50, 0, { lunge = 9 }),
		swing("Heavy", 0.82, 0.18, 0.75, 22, 0, 9, 80, 0, { lunge = 6 }),
	},
	postureRegen = 14,
	staggerOnHit = false,
	temper = { aggression = 0.7, caution = 0.5, cunning = 0.9 },
}

-- The wayfarers: sellswords and wanderers round a fire. Ask, and up to three will walk with you
-- and take your hand-signs. damage scales their weapon's own blows; routine is what each does at
-- the fire (warm, sit, sharpen, wander).
-- the Night of Thorns (Story Bible, Part 3): House Vennar's men took Caldrell that night, so the raiders wear
-- Vennar's gold and their champion is Vennar's hound; with them came the Pallid Choir's Scrapers,
-- chalk-white and faceless, with the flat blades they scrape faces off statues with
do
	local E = DemoConfig.ENEMIES
	local VENNAR = Color3.fromRGB(184, 146, 62)
	for kind, name in { Raider = "Vennar Soldier", RaidSergeant = "Vennar Sergeant", GorranSoldier = "Vennar Man-at-arms", GorranSergeant = "Vennar Serjeant" } do
		if E[kind] then
			E[kind].display = name
			E[kind].colour = VENNAR
		end
	end
	if E.RaidChampion then
		E.RaidChampion.subtitle = "Vennar's hound"
	end
	local scraper = table.clone(E.Raider)
	scraper.display = "Choir Scraper"
	scraper.voice = "raider"
	scraper.colour = Color3.fromRGB(228, 226, 218)
	scraper.hair = Color3.fromRGB(226, 224, 216)
	scraper.look = { origin = "runaway", palette = 2, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 1, face = 1, hair = 1, hairColor = 1 } }
	E.Scraper = scraper
end

DemoConfig.WAYFARERS = {
	-- the noble drifter: a lord of a house that lost everything to the Varrish, keeping the wayfarers' fire
	Osmund = {
		name = "Ser Osmund Grey",
		weapon = "longsword",
		health = 210,
		damage = 0.65,
		routine = "sit",
		hair = Color3.fromRGB(170, 166, 158),
		choice = { origin = "noble", palette = 3, toggles = {}, cloak = "Half-cape", weapon = "longsword", look = { skin = 2, face = 6, hair = 2, hairColor = 1 } },
		temper = { aggression = 0.5, caution = 0.7, cunning = 1 },
		hired = "I was a knight once. Let's see if I remember how.",
	},
	Ysolde = {
		name = "Ysolde Marr",
		weapon = "longsword",
		health = 190,
		damage = 0.6,
		routine = "warm",
		hair = Color3.fromRGB(122, 58, 40),
		choice = { origin = "upstart", palette = 3, toggles = { pauldron = true }, cloak = "Short", weapon = "longsword", look = { skin = 3, face = 3, hair = 2, hairColor = 1 } },
		temper = { aggression = 0.6, caution = 0.5, cunning = 0.9 },
	},
	Bram = {
		name = "Bram Holloway",
		weapon = "swordshield",
		health = 240,
		damage = 0.5,
		routine = "sit",
		hair = Color3.fromRGB(58, 46, 38),
		pieces = { "Gambeson" },
		choice = { origin = "blade", palette = 2, toggles = { bracers = true }, cloak = "None", weapon = "swordshield", look = { skin = 5, face = 2, hair = 1, hairColor = 1 } },
		temper = { aggression = 0.35, caution = 0.9, cunning = 0.5 },
	},
	Kessa = {
		name = "Kessa Vane",
		weapon = "greatsword",
		health = 170,
		damage = 0.55,
		routine = "sharpen",
		leaps = true,
		hair = Color3.fromRGB(206, 196, 176),
		choice = { origin = "runaway", palette = 3, toggles = {}, cloak = "Tattered", weapon = "greatsword", look = { skin = 1, face = 4, hair = 3, hairColor = 1 } },
		temper = { aggression = 0.95, caution = 0.2, cunning = 0.4 },
	},
	Tobin = {
		name = "Tobin Reed",
		weapon = "longsword",
		health = 150,
		damage = 0.6,
		routine = "wander",
		hair = Color3.fromRGB(150, 110, 60),
		choice = { origin = "blade", palette = 3, toggles = {}, cloak = "Short", weapon = "longsword", look = { skin = 2, face = 3, hair = 2, hairColor = 1 } },
		temper = { aggression = 0.5, caution = 0.5, cunning = 1 },
	},
}
DemoConfig.SQUAD_MAX = 3
-- swords for hire at the crossroads fire, the night of the raid (their names are placeholders)
DemoConfig.MERCENARIES = {
	Hale = {
		name = "Hale the Red",
		weapon = "greatsword",
		health = 180,
		damage = 0.6,
		routine = "sharpen",
		hair = Color3.fromRGB(150, 52, 34),
		choice = { origin = "upstart", palette = 2, toggles = { pauldron = true }, cloak = "Tattered", weapon = "greatsword", look = { skin = 2, face = 4, hair = 3, hairColor = 1 } },
		temper = { aggression = 0.9, caution = 0.3, cunning = 0.4 },
		price = 60, hired = "Sixty Bits a road, and I carry my own pack, not yours.",
	},
	Corwen = {
		name = "Corwen Ash",
		weapon = "swordshield",
		health = 230,
		damage = 0.5,
		routine = "warm",
		hair = Color3.fromRGB(40, 36, 34),
		pieces = { "Gambeson" },
		choice = { origin = "blade", palette = 1, toggles = { bracers = true }, cloak = "None", weapon = "swordshield", look = { skin = 4, face = 6, hair = 1, hairColor = 1 } },
		temper = { aggression = 0.4, caution = 0.9, cunning = 0.6 },
		price = 90, hired = "Ninety. I kept a mill-gate once; the mill's ash now. Lead on.",
	},
	Tam = {
		name = "Old Tam",
		weapon = "longsword",
		health = 160,
		damage = 0.6,
		routine = "sit",
		hair = Color3.fromRGB(190, 186, 176),
		choice = { origin = "blade", palette = 3, toggles = {}, cloak = "Short", weapon = "longsword", look = { skin = 3, face = 7, hair = 2, hairColor = 1 } },
		temper = { aggression = 0.5, caution = 0.6, cunning = 1 },
		price = 45, hired = "Forty-five, and a seat by a fire at the end of it. One more road, then.",
	},
}
-- the folk of the farms along that road
-- the common folk of a town (ServerScriptService.Demo.Townsfolk). Each trade: the clothes it might
-- wear (painted outfits below, or an origin's palette as "origin" .. n), the faces it might have
-- (LOOKS.faces), the tool in its hand, where it goes between work, its pace, how brave it is
DemoConfig.FOLK = {
	clothes = {
		habit = { shirt = art(125828229309053), pants = art(88868427371582) }, -- a friar's brown habit
		apron = { shirt = art(91004271460690), pants = art(117115459500287) }, -- a smith's leather apron
		kirtleGreen = { shirt = art(123316890970002), pants = art(72187630155069) },
		kirtleBlue = { shirt = art(131852824904969), pants = art(77836058085906) }, -- with a linen apron
		tunic = { shirt = art(102903466970855), pants = art(125338174503245) }, -- a merchant's russet
		smock = { shirt = art(73169799751464), pants = art(105072857318991) }, -- a serf's undyed smock
	},
	women = { [10] = true, [11] = true, [14] = true }, -- (the faces drawn as women's)
	guardFaces = { 5, 6, 7, 8, 12, 13 },
	names = {
		man = { "Osric", "Wat", "Hob", "Piers", "Alard", "Gil", "Hamon", "Jory", "Rafe", "Will", "Garrick", "Odo", "Simkin", "Ned", "Ulric", "Dunstan", "Elric", "Hugh", "Rowan", "Barnaby", "Colm", "Fennick" },
		woman = { "Agnes", "Maud", "Edith", "Alys", "Joan", "Wenna", "Beatrix", "Hild", "Rosamund", "Marion", "Elspeth", "Cecily", "Tilda", "Mabel", "Nell", "Aveline", "Brynn" },
	},
	hair = { rgb(52, 40, 32), rgb(30, 26, 24), rgb(96, 64, 40), rgb(150, 110, 64), rgb(120, 60, 36), rgb(70, 52, 40) },
	hairOld = { rgb(170, 168, 164), rgb(206, 204, 198), rgb(120, 116, 110) },
	roles = {
		serf = { clothes = { "smock", "runaway1", "runaway2", "runaway3" }, faces = { 12, 5, 7, 9, 13, 14 }, tool = "hoe", haunts = { "well", "gossip", "fieldedge" } },
		smith = { clothes = { "apron" }, faces = { 13, 6, 7 }, tool = "hammer", haunts = { "well", "alehouse" }, health = 60, courage = { 0.5, 1 } },
		merchant = { clothes = { "tunic", "upstart2", "upstart3", "kirtleBlue" }, faces = { 13, 10, 14, 8, 5 }, haunts = { "well", "market", "gossip" }, wander = 0.5 },
		washer = { clothes = { "kirtleBlue", "kirtleGreen" }, faces = { 11, 10, 14 }, haunts = { "well", "gossip", "bench" } },
		woodcutter = { clothes = { "blade3", "blade1", "smock" }, faces = { 6, 7, 12, 5 }, tool = "axe", haunts = { "alehouse", "well" }, health = 55, courage = { 0.4, 1 } },
		porter = { clothes = { "smock", "blade2", "runaway2" }, faces = { 5, 8, 13 }, haunts = { "well", "alehouse" } },
		water = { clothes = { "kirtleGreen", "smock" }, faces = { 14, 10, 8 }, tool = "bucket", haunts = { "well", "gossip" } },
		beggar = { clothes = { "runaway1", "runaway3" }, faces = { 9, 12 }, walk = "FolkWalkOld", old = true, speed = 6, wander = 0.2, courage = { 0.05, 0.4 } },
		friar = { clothes = { "habit" }, faces = { 9, 12, 6 }, haunts = { "shrine", "well", "bench" }, courage = { 0.4, 0.9 } },
		drunk = { clothes = { "blade2", "runaway2", "upstart3" }, faces = { 13, 7 }, tool = "mug", walk = "FolkWalkDrunk", haunts = { "well", "alehouse" }, speed = 7, wander = 1.2 },
		elder = { clothes = { "noble3", "blade2", "habit" }, faces = { 9, 11 }, walk = "FolkWalkOld", old = true, speed = 5.5, run = 11, haunts = { "well", "shrine", "bench" }, courage = { 0.1, 0.6 } },
		crier = { clothes = { "tunic", "noble2" }, faces = { 6, 5, 13 }, tool = "bell", haunts = { "well", "market", "alehouse" }, courage = { 0.3, 0.8 } },
		alewife = { clothes = { "kirtleGreen", "kirtleBlue" }, faces = { 11, 10, 14 }, tool = "broom", haunts = { "well", "gossip", "market" }, courage = { 0.3, 0.9 } },
		reaper = { clothes = { "smock", "kirtleGreen", "runaway1" }, faces = { 12, 5, 14, 9 }, tool = "sickle", haunts = { "well", "gossip", "fieldedge" } }, -- (Activity harvest: tuft by tuft through a CropPatch)
		cook = { clothes = { "apron", "kirtleBlue" }, faces = { 11, 13, 10, 6 }, tool = "pan", haunts = { "well", "alehouse", "gossip" }, courage = { 0.2, 0.8 } }, -- (Activity cook: a pan over a cookfire)
	},
}

----- Ember: the thorn's blood -----
-- Thorn casts burn Ember: a meter that fills as you fight (blows landed and taken) and creeps back on
-- its own only as far as one cast, so you're never left with nothing.
DemoConfig.EMBER = { max = 100, start = 100, onHit = 6, onHurt = 5, floor = 25, regen = 3 }

-- who may open the dev panel in the live game (DV2): UserIds, never names (a renamed name can be taken by someone
-- else). The owner adds the rest by hand. In Studio anyone may. The server decides; on the client this only says
-- whether a panel is worth drawing
DemoConfig.DEV_IDS = { 398326308 }
function DemoConfig.isDevId(userId: number): boolean
	return userId == 398326308 or table.find(DemoConfig.DEV_IDS, userId) ~= nil
end

-- AgentQuick (2026-12-07): an AI agent's 2-player Studio test skips the veil and the hall (DemoServer.spawnBody,
-- ReplicatedFirst.LoadingScreen inlines the same rule). Only in Studio, only StudioTestService's players (UserId < 0,
-- never live), only while the agent has set the Demo folder's AgentQuick in Edit
function DemoConfig.agentQuick(player: Player): boolean
	return game:GetService("RunService"):IsStudio() and player.UserId < 0 and script.Parent:GetAttribute("AgentQuick") == true
end
assert(not DemoConfig.agentQuick({ UserId = 398326308 } :: any), "[DemoConfig] agentQuick self-check: a real UserId never skips")

-- Castellan Varek, five years on: he holds Caldrell Keep for Gorran and walks its north wall. Out of
-- reach up there, and not a man to be killed in passing
do
	local v = table.clone(DemoConfig.ENEMIES.TraitorCaptain)
	v.side = "town"
	v.display = "Castellan Varek"
	v.hunter = false
	v.leader = false
	v.focus = false
	v.health = 5000
	v.aggro = 60
	v.sheathes = nil -- (a partisan isn't sheathed: he stands with it)
	v.voice = "town"
	DemoConfig.ENEMIES.Castellan = v
end

-- the sword kit: six found blades, the shortsword class, pauldron toggles (ReplicatedStorage.Demo.SwordKit)
require(script.Parent:WaitForChild("SwordKit"))(DemoConfig)
-- the shortsword's cuts, slowed to the same weight (in place: the kit's found shortswords share this table)
for i, t in { { 0.2, 0.12, 0.36 }, { 0.2, 0.12, 0.34 }, { 0.26, 0.14, 0.42 } } do
	local cut = DemoConfig.WEAPONS.shortsword.lights[i]
	cut.windup, cut.active, cut.recover = t[1], t[2], t[3]
end
-- the cape kit: ten dynamic SmartBone capes (ReplicatedStorage.Demo.CapeKit)
require(script.Parent:WaitForChild("CapeKit"))(DemoConfig)

-- The kit's steel blades are chosen in the Portrait like the old three. In a body that carries
-- the jewel (every life after the night of the raid: the "Thorned" attribute) a blade with a thorn
-- form is that form instead, and no one else ever holds a thorn blade (Outfit.form).
DemoConfig.THORN_FORMS = { marchwarden = "thornwright", fenwater = "briarfang", redfield = "rootbreaker" }

-- the shared numbers a body's attributes come to: vitals, mods, the Ember cost (ReplicatedStorage.Demo.Lineage)
DemoConfig.LINE = require(script.Parent:WaitForChild("Lineage"))
DemoConfig.WEAPON_IDS = { "marchwarden", "fenwater", "redfield", "longsword", "swordshield", "greatsword", "swordrondel" }
-- the capes a player may wear (CapeKit's CAPES; the named ones of Varek, the Tusk and the court are theirs alone): id, name
DemoConfig.PLAYER_CAPES = { { "None", "No cape" }, { "Wayfarer", "Wayfarer's cloak" }, { "Marcher", "Field cape" }, { "Pilgrim", "Hooded cloak" }, { "Courtier", "Half-cape" }, { "Swallowtail", "Swallowtail" }, { "Royal", "Royal cloak" }, { "Roadcloak", "Road cloak" }, { "Ditchrunner", "Burlap cape" } }
DemoConfig.WEAPONS.fenwater.short = "Fenwater"
DemoConfig.WEAPONS.redfield.short = "Redfield"

-- The Blender garments (Assets.Garments; Outfit.garment): the dyes they come in, what the folk wear by
-- their clothes key (FOLK.clothes / an origin's palette, "origin"), and what a player may paint on.
-- hood / coif: the chance it's worn up; apron: by trade. A woman's tunic is a kirtle; a man's kirtle a tunic.
DemoConfig.GARMENTS = {
	dyes = {
		undyed = Color3.fromRGB(176, 164, 140),
		russet = Color3.fromRGB(124, 72, 48),
		woad = Color3.fromRGB(72, 90, 114),
		madder = Color3.fromRGB(142, 60, 50),
		weld = Color3.fromRGB(152, 140, 74),
		oak = Color3.fromRGB(98, 78, 58),
		lichen = Color3.fromRGB(106, 114, 92),
		ash = Color3.fromRGB(88, 84, 80),
		grey = Color3.fromRGB(122, 116, 108),
		black = Color3.fromRGB(58, 54, 52),
	},
	folk = {
		tunic = { garment = "Tunic", dyes = { "russet", "woad", "oak", "undyed", "weld" }, hood = 0.2 },
		smock = { garment = "Tunic", dyes = { "undyed", "lichen", "oak", "ash" }, hood = 0.35 },
		apron = { garment = "Tunic", dyes = { "oak", "ash", "russet" }, hood = 0.1, apron = true },
		habit = { garment = "DarkRobe", dyes = { "grey", "oak", "black" }, hood = 0.5 },
		kirtleGreen = { garment = "Kirtle", dyes = { "lichen", "weld", "undyed" }, hood = 0.6 },
		kirtleBlue = { garment = "Kirtle", dyes = { "woad", "madder", "grey" }, hood = 0.6 },
		origin = { garment = "Tunic", dyes = { "russet", "oak", "ash", "woad", "madder", "undyed" }, hood = 0.2 },
	},
	aprons = { cook = true, alewife = true, washer = true, smith = true },
	-- the Portrait's "Over it" row: { label, garment or "None" }; a player's garment is dyed their palette's
	-- cloak colour, but for the dark ones
	player = { { "Your house's cloth", "None" }, { "The Ash Coat", "AshCoat" }, { "A dark robe", "DarkRobe" }, { "A plain tunic", "Tunic" } },
	dark = { AshCoat = true, DarkRobe = true },
	-- (pass 25d) over the garment: boots under a short one; a hat for some of the men whose hood is down
	hats = { chance = 0.45, straw = { farmer = true, carter = true, fisher = true, herder = true, porter = true, labourer = true, digger = true } },
}

-- (pass 25d) THE ARMOUR KIT (Assets.Outfit25.Armour, work/outfits25: Outfit.armour): what each kind of fighter wears, in
-- layers that never show through each other (a garment's body under armour that covers it is put away; the origin's
-- painted-on pieces come off). pieces: the kit's pieces by name (every part of each); wool: the dye of its wool (a
-- tabard, a brigandine's cover, a hat; "colour" is the kind's own def.colour); quilt: a gambeson's; trim: a tabard's border.
do
	local C = Color3.fromRGB
	local SLEEVES, MAIL = { "QuiltSleeveR", "QuiltSleeveL" }, { "MailSleeveR", "MailSleeveL" }
	local function with(...)
		local out = {}
		for _, list in { ... } do
			for _, p in list do
				table.insert(out, p)
			end
		end
		return out
	end
	local LEGS, BOOTS = { "BootR", "BootL", "GreaveR", "GreaveL" }, { "BootR", "BootL" }
	local LEATHER, STEEL = { "VambraceR", "VambraceL" }, { "SteelBracerR", "SteelBracerL" }
	local SHOULDERS = { "SpaulderR", "SpaulderL" }
	local CALDRELL, GOLD = C(40, 52, 104), C(190, 150, 70)
	-- (the painted clothes, work/outfits25/build/03_clothes2d.py; the charges on the tabards' roundels, white, tinted)
	local CL = { HoseBlack = "rbxassetid://128525439110320", HoseBrown = "rbxassetid://111229469049618", HoseGrey = "rbxassetid://72623021838068", HoseRed = "rbxassetid://102015610351440", LeatherBreeches = "rbxassetid://139839884402213", LegWraps = "rbxassetid://135250804218803", LegWrapsGreen = "rbxassetid://110568236127684", LinenRolled = "rbxassetid://124918966388457", LinenShirt = "rbxassetid://86735454212753", QuiltShirt = "rbxassetid://134046482281858", WoolShirtBlue = "rbxassetid://95904401780227", WoolShirtBrown = "rbxassetid://71609744515800", WoolShirtGreen = "rbxassetid://137052940789157", WoolShirtRed = "rbxassetid://128603196422921" }
	DemoConfig.CLOTHES = CL
	DemoConfig.ARMOUR_CHARGES = { Star = "rbxassetid://134766746593222", Sword = "rbxassetid://131608471840278", Eye = "rbxassetid://71425895738029", Tower = "rbxassetid://111650801811987", Caldrell = "rbxassetid://113721035357883" }
	DemoConfig.ARMOUR = {
		Raider = { pieces = with({ "Gambeson", "Tabard", "Belt", "KettleHat" }, SLEEVES, LEATHER, BOOTS), wool = "colour", quilt = C(150, 132, 104), trim = C(30, 26, 22), charge = "Star", chargeColour = C(214, 176, 96), shirt = CL.QuiltShirt, pants = CL.HoseBrown },
		RaidSergeant = { pieces = with({ "Brigandine", "Belt", "NasalHelm" }, SLEEVES, SHOULDERS, STEEL, LEGS), wool = "colour", quilt = C(140, 124, 100), shirt = CL.QuiltShirt, pants = CL.HoseBlack },
		GorranSoldier = { pieces = with({ "Hauberk", "Tabard", "Belt", "KettleHat", "MailCoif" }, MAIL, LEATHER, BOOTS), wool = "colour", trim = C(24, 44, 28), charge = "Star", chargeColour = C(214, 176, 96), shirt = CL.QuiltShirt, pants = CL.HoseGrey },
		GorranSergeant = { pieces = with({ "Brigandine", "Belt", "NasalHelm", "MailCoif" }, MAIL, SHOULDERS, STEEL, LEGS), wool = "colour", shirt = CL.QuiltShirt, pants = CL.HoseBlack },
		TownGuard = { pieces = with({ "Gambeson", "Tabard", "Belt", "KettleHat" }, SLEEVES, LEATHER, BOOTS), wool = "colour", quilt = C(170, 156, 128), trim = C(150, 120, 60), charge = "Tower", chargeColour = C(226, 220, 204), shirt = CL.QuiltShirt, pants = CL.HoseGrey },
		GreyKnight = { pieces = with({ "Hauberk", "Tabard", "Belt", "MailCoif", "NasalHelm" }, MAIL, SHOULDERS, STEEL, LEGS), wool = "colour", trim = C(26, 26, 28), charge = "Sword", chargeColour = C(226, 222, 214), shirt = CL.QuiltShirt, pants = CL.HoseBlack },
		Warden = { pieces = with({ "Brigandine", "Belt", "MailCoif", "KettleHat" }, MAIL, SHOULDERS, STEEL, LEGS), wool = C(58, 60, 66), shirt = CL.QuiltShirt, pants = CL.HoseBlack },
		Scraper = { pieces = with({ "Gambeson", "Tabard", "Belt", "Coif" }, SLEEVES, BOOTS), wool = "colour", quilt = C(214, 208, 194), trim = C(40, 36, 34), charge = "Eye", chargeColour = C(236, 232, 222), shirt = CL.LinenShirt, pants = CL.HoseGrey },
		Slaver = { pieces = with({ "Gambeson", "Belt", "FeltHat" }, LEATHER, BOOTS), quilt = C(122, 98, 72), wool = C(80, 62, 44), shirt = CL.WoolShirtBrown, pants = CL.LeatherBreeches },
		SlaverLieutenant = { pieces = with({ "Brigandine", "Belt" }, SHOULDERS, STEEL, LEGS), wool = C(70, 26, 24), shirt = CL.QuiltShirt, pants = CL.LeatherBreeches },
		Traitor = { pieces = with({ "Gambeson", "Tabard", "Belt", "KettleHat" }, SLEEVES, LEATHER, BOOTS), wool = CALDRELL, trim = GOLD, quilt = C(176, 164, 140), charge = "Caldrell", chargeColour = C(214, 176, 96), shirt = CL.QuiltShirt, pants = CL.HoseBrown },
		Ally = { pieces = with({ "Gambeson", "Tabard", "Belt", "KettleHat" }, SLEEVES, SHOULDERS, LEATHER, BOOTS), wool = CALDRELL, trim = GOLD, quilt = C(176, 164, 140), charge = "Caldrell", chargeColour = C(214, 176, 96), shirt = CL.QuiltShirt, pants = CL.HoseBrown },
		Hask = { pieces = with({ "Brigandine", "Belt" }, STEEL, BOOTS), wool = C(110, 30, 28), shirt = CL.WoolShirtRed, pants = CL.HoseBlack },
		HiredBlade = { pieces = with({ "Gambeson", "Belt", "NasalHelm" }, SLEEVES, LEATHER, BOOTS), quilt = C(96, 84, 70), shirt = CL.QuiltShirt, pants = CL.HoseBrown },
		MercyBlade = { pieces = with({ "Belt" }, LEATHER, BOOTS), shirt = CL.WoolShirtBrown, pants = CL.HoseBlack },
		Bailiff = { pieces = with({ "Gambeson", "Belt", "FeltHat" }, BOOTS), quilt = C(130, 110, 80), wool = C(60, 50, 40), shirt = CL.WoolShirtBrown, pants = CL.HoseBrown },
		SaltHand = { pieces = with({ "Belt", "StrawHat" }, LEATHER, BOOTS), shirt = CL.LinenRolled, pants = CL.LegWraps },
		SableDoorward = { pieces = with({ "Belt" }, LEATHER, BOOTS), shirt = CL.WoolShirtBlue, pants = CL.HoseBlack },
		SableDuel = { pieces = with({ "Belt" }, LEATHER, BOOTS), shirt = CL.WoolShirtBlue, pants = CL.HoseBlack },
		SableHunter = { pieces = with({ "Belt" }, LEATHER, BOOTS), shirt = CL.WoolShirtGreen, pants = CL.HoseBlack },
		SableMercy = { pieces = with({ "Belt" }, LEATHER, BOOTS), shirt = CL.WoolShirtBlue, pants = CL.HoseBlack },
		Foundling = { pieces = BOOTS, keep = true, shirt = CL.LinenRolled, pants = CL.LegWraps },
		ShipBoy = { pieces = with({ "StrawHat" }, BOOTS), keep = true, shirt = CL.LinenRolled, pants = CL.LegWraps },
		TollClerk = { pieces = with({ "Belt", "FeltHat" }, BOOTS), wool = C(64, 70, 82), shirt = CL.WoolShirtBlue, pants = CL.HoseGrey },
		Merrow = { pieces = with({ "Belt", "FeltHat" }, STEEL, BOOTS), wool = C(40, 44, 52), shirt = CL.WoolShirtBlue, pants = CL.HoseBlack },
		Pell = { pieces = with({ "Belt", "FeltHat" }, BOOTS), wool = C(92, 64, 40), shirt = CL.WoolShirtGreen, pants = CL.HoseBrown },
	}
end
-- (pass 9g-1) A QUIET MERCY (bible 17): the Mercy as Sable has made it, a knife for hire. Grey habit, hood up, a rondel;
-- it closes fast and throws leaf-bladed knives while it comes (`knives`: Mercy, through Missiles). Its own side: the
-- watch leaves it be (it is no raider), the folk run from it; it hunts players (AI.HUNTS_PLAYERS).
-- (pass 9g-2) THE GATEKEEPER'S TOLL (bible 17.5, the Contract Board's first mark): Toll-Lord Bertram Hask, his hired
-- blades and his clerk, a watch at the Saltgrave bridge (workspace.HaskToll; Folk spawns them from its markers). Side
-- "hired": they fight you only once their watch has seen you off or hunts you (AI zones), like Midroa's slavers.
DemoConfig.ENEMIES.Hask = {
	display = "Toll-Lord Bertram Hask",
	subtitle = "the Gatekeeper",
	side = "hired",
	voice = "slaver",
	sheathes = true,
	face = true,
	leader = true,
	health = 170,
	posture = 100,
	walkSpeed = 8,
	runSpeed = 14,
	aggro = 60,
	leash = 140,
	scale = 1.08,
	weapon = "Longsword_noble",
	hair = Color3.fromRGB(118, 92, 66),
	pieces = { "Brigandine" },
	cloak = Color3.fromRGB(92, 66, 22),
	look = { origin = "noble", palette = 1, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 1, face = 6, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.56, 0.16, 0.6, 11, 0, 8, 100, 0),
		swing("Heavy", 0.9, 0.2, 0.9, 18, 0, 9, 80, 0, { lunge = 5 }),
	},
	postureRegen = 8,
	staggerOnHit = false,
	temper = { aggression = 0.35, caution = 0.8, cunning = 0.4 },
}
DemoConfig.ENEMIES.HiredBlade = {
	display = "Hask's Man",
	side = "hired",
	voice = "slaver",
	sheathes = true,
	leaps = true,
	face = true,
	health = 85,
	posture = 65,
	walkSpeed = 11,
	runSpeed = 17,
	aggro = 60,
	leash = 160,
	weapon = "Longsword",
	look = { origin = "upstart", palette = 2, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 3, face = 5, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.5, 0.16, 0.6, 11, 0, 7.5, 100, 0),
		swing("Light2", 0.48, 0.16, 0.65, 12, 0, 7.5, 100, 0, { lunge = 5 }),
		swing("Heavy", 0.8, 0.18, 0.8, 16, 0, 8.5, 80, 0, { lunge = 6 }),
	},
	postureRegen = 10,
	staggerOnHit = false,
	temper = { aggression = 0.6, caution = 0.45, cunning = 0.5 },
}
-- (his clerk: a boy with a penknife, who keeps the ledger. The Writ calls him innocent: MercyData.INNOCENT_KINDS)
DemoConfig.ENEMIES.TollClerk = {
	display = "Toll Clerk",
	side = "hired",
	face = true,
	health = 35,
	posture = 20,
	walkSpeed = 10,
	runSpeed = 16,
	aggro = 40,
	leash = 60,
	scale = 0.86,
	pieces = {},
	look = { origin = "runaway", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 3, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.6, 0.14, 0.8, 3, 0, 5, 80, 0),
	},
	postureRegen = 6,
	staggerOnHit = false,
	temper = { aggression = 0.1, caution = 1, cunning = 0.2 },
}

-- (pass 9g-8) THE CONTRACT BOARD IN FULL (bible 17.5): two more marks, each a watch of its own like Hask's (Folk spawns
-- them from markers in workspace.PellHouse and workspace.MerrowCog). Side "hired". The children in each are innocent
-- (MercyData.INNOCENT_KINDS): strike one with the contract in hand and the Writ is broken.
-- Reeve Odo Pell, "the Fat Ledger": sells the parish's orphans to Salt & Sail. His bailiffs; the foundlings in his yard.
DemoConfig.ENEMIES.Pell = {
	display = "Reeve Odo Pell",
	subtitle = "the Fat Ledger",
	side = "hired",
	voice = "slaver",
	sheathes = true,
	face = true,
	leader = true,
	health = 190,
	posture = 110,
	walkSpeed = 7,
	runSpeed = 12,
	aggro = 60,
	leash = 140,
	scale = 1.14,
	weapon = "Rondel",
	pieces = {},
	look = { origin = "noble", palette = 3, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 8, hair = 2, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.6, 0.16, 0.65, 10, 0, 6.5, 100, 0),
		swing("Heavy", 0.95, 0.2, 0.95, 17, 0, 7.5, 80, 0, { lunge = 4 }),
	},
	postureRegen = 8,
	staggerOnHit = false,
	temper = { aggression = 0.3, caution = 0.85, cunning = 0.5 },
}
DemoConfig.ENEMIES.Bailiff = {
	display = "Pell's Bailiff",
	side = "hired",
	voice = "slaver",
	sheathes = true,
	face = true,
	health = 90,
	posture = 70,
	walkSpeed = 11,
	runSpeed = 17,
	aggro = 60,
	leash = 160,
	weapon = "Longsword",
	look = { origin = "upstart", palette = 4, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 3, face = 5, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.5, 0.16, 0.6, 11, 0, 7.5, 100, 0),
		swing("Light2", 0.48, 0.16, 0.65, 12, 0, 7.5, 100, 0, { lunge = 5 }),
		swing("Heavy", 0.8, 0.18, 0.8, 16, 0, 8.5, 80, 0, { lunge = 6 }),
	},
	postureRegen = 10,
	staggerOnHit = false,
	temper = { aggression = 0.6, caution = 0.45, cunning = 0.5 },
}
DemoConfig.ENEMIES.Foundling = {
	display = "A Foundling",
	side = "hired",
	face = true,
	health = 30,
	posture = 15,
	walkSpeed = 10,
	runSpeed = 15,
	aggro = 30,
	leash = 40,
	scale = 0.72,
	pieces = {},
	look = { origin = "runaway", palette = 1, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 1, face = 2, hair = 3, hairColor = 2 } },
	attacks = {
		swing("Light1", 0.7, 0.14, 0.9, 2, 0, 4.5, 60, 0),
	},
	postureRegen = 5,
	staggerOnHit = false,
	temper = { aggression = 0.05, caution = 1, cunning = 0.1 },
}
-- Captain Gaunt Merrow, "the Tide-Reeve" (bible Part 8: sun-leather skin, white eyebrows, a thin braid, calm pale eyes;
-- he treats people like cargo and speaks kindly to his parrot): the Salt & Sail slaver, Act II's boss. His hands; his
-- ship's boy, bought off a Tithe cart.
DemoConfig.ENEMIES.Merrow = {
	display = "Captain Gaunt Merrow",
	subtitle = "the Tide-Reeve",
	side = "hired",
	voice = "slaver",
	sheathes = true,
	face = true,
	leader = true,
	health = 240,
	posture = 130,
	walkSpeed = 9,
	runSpeed = 16,
	aggro = 60,
	leash = 120,
	scale = 1.04,
	weapon = "Longsword_noble",
	hair = Color3.fromRGB(226, 222, 212),
	pieces = {},
	look = { origin = "upstart", palette = 2, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 4, face = 12, hair = 4, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.5, 0.15, 0.55, 13, 0, 8, 100, 0),
		swing("Light2", 0.48, 0.15, 0.6, 14, 0, 8, 100, 0, { lunge = 5 }),
		swing("Heavy", 0.85, 0.2, 0.85, 22, 0, 9, 75, 0, { lunge = 6 }),
	},
	postureRegen = 11,
	staggerOnHit = false,
	temper = { aggression = 0.5, caution = 0.6, cunning = 0.7 },
}
DemoConfig.ENEMIES.SaltHand = {
	display = "Salt & Sail Hand",
	side = "hired",
	voice = "slaver",
	sheathes = true,
	leaps = true,
	face = true,
	health = 95,
	posture = 70,
	walkSpeed = 12,
	runSpeed = 18,
	aggro = 60,
	leash = 120,
	weapon = "Longsword",
	look = { origin = "runaway", palette = 4, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 4, face = 6, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.48, 0.15, 0.6, 12, 0, 7.5, 100, 0),
		swing("Light2", 0.46, 0.15, 0.62, 12, 0, 7.5, 100, 0, { lunge = 5 }),
		swing("Heavy", 0.8, 0.18, 0.8, 17, 0, 8.5, 80, 0, { lunge = 6 }),
	},
	postureRegen = 10,
	staggerOnHit = false,
	temper = { aggression = 0.65, caution = 0.4, cunning = 0.5 },
}
DemoConfig.ENEMIES.ShipBoy = {
	display = "The Ship's Boy",
	side = "hired",
	face = true,
	health = 32,
	posture = 16,
	walkSpeed = 10,
	runSpeed = 16,
	aggro = 30,
	leash = 40,
	scale = 0.8,
	pieces = {},
	look = { origin = "runaway", palette = 2, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 3, face = 3, hair = 2, hairColor = 3 } },
	attacks = {
		swing("Light1", 0.65, 0.14, 0.85, 3, 0, 5, 70, 0),
	},
	postureRegen = 5,
	staggerOnHit = false,
	temper = { aggression = 0.05, caution = 1, cunning = 0.2 },
}

DemoConfig.ENEMIES.MercyBlade = {
	display = "A Quiet Mercy",
	side = "mercy",
	focus = true, -- (it's here for you: it fights no one else, and nobody else fights it)
	leaps = true,
	health = 130,
	posture = 100,
	walkSpeed = 13,
	runSpeed = 19,
	aggro = 120,
	leash = 300,
	weapon = "Rondel",
	pieces = {},
	look = { origin = "runaway", palette = 2, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 3, hair = 1, hairColor = 1 } },
	attacks = {
		swing("Light1", 0.4, 0.12, 0.45, 22, 0, 6.5, 90, 0, { lunge = 6 }),
		swing("Light2", 0.38, 0.12, 0.5, 24, 0, 6.5, 90, 0, { lunge = 6 }),
		swing("Heavy", 0.7, 0.16, 0.7, 34, 0, 7.5, 70, 0, { lunge = 9 }),
	},
	postureRegen = 14,
	staggerOnHit = false,
	temper = { aggression = 0.7, caution = 0.5, cunning = 0.8 },
	knives = { every = 3.2, near = 9, far = 34, damage = 18, speed = 95, wind = 0.45 },
}

-- (pass 9g-4) SABLE'S MERCIES (bible 17.2; chapter 3, The Contract): the guild as Sable made it, at their counting in the
-- Ledger Bay (workspace.LedgerBay; Folk spawns them from its markers). Under their watch they fight you only once it has
-- seen you off or hunts you (AI zones). A Thorn's face can be taken and worn (Thornveil); the Doorward is a Rose, a
-- notable: only the Runaway's Masquerade can borrow his.
do
	local t = table.clone(DemoConfig.ENEMIES.MercyBlade)
	t.display = "Sable's Thorn"
	t.focus = nil
	t.aggro = 60
	t.leash = 120
	DemoConfig.ENEMIES.SableMercy = t
	local d = table.clone(DemoConfig.ENEMIES.MercyBlade)
	d.display = "Brother Coll"
	d.subtitle = "Sable's Doorward"
	d.focus = nil
	d.leader = true
	d.health = 220
	d.posture = 120
	d.aggro = 60
	d.leash = 120
	d.scale = 1.06
	d.look = { origin = "upstart", palette = 2, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 1, face = 8, hair = 1, hairColor = 1 } }
	d.temper = { aggression = 0.5, caution = 0.7, cunning = 0.9 }
	DemoConfig.ENEMIES.SableDoorward = d
	-- (pass 9g-5) Sable's hunters (chapter 5, the Purge): sent down to the Stillwater for the Remnant. Each works alone (AI:
	-- what one sees, the others don't learn, and none calls the rest), and sees you only close by: they're there for
	-- someone else. Their thorn painted black on the grey.
	local h = table.clone(t)
	h.display = "Sable's Hunter"
	h.focus = true
	h.alone = true
	h.aggro = 14
	h.leash = 220
	h.health = 120
	DemoConfig.ENEMIES.SableHunter = h
	-- (pass 9g-6) SABLE himself, in the Grey Duel (chapter 6): he comes down to the Stillwater alone and puts out the
	-- lights. Quick, a rondel and his knives; in the dark he's a shadow (Shadowed: only Thornsight shows him plain)
	local s = table.clone(DemoConfig.ENEMIES.MercyBlade)
	s.display = "Sable"
	s.subtitle = "the Ledgerless"
	s.hunter = true
	s.focus = true
	s.health = 900
	s.posture = 240
	s.postureRegen = 18
	s.walkSpeed = 14
	s.runSpeed = 20
	s.aggro = 120
	s.leash = 220
	s.look = { origin = "runaway", palette = 2, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 1, face = 11, hair = 11, hairColor = 1 } }
	s.attacks = {
		swing("Light1", 0.36, 0.11, 0.42, 13, 0, 6.5, 90, 0, { lunge = 7 }),
		swing("Light2", 0.34, 0.11, 0.45, 14, 0, 6.5, 90, 0, { lunge = 7 }),
		swing("Heavy", 0.62, 0.16, 0.65, 22, 0, 7.5, 70, 0, { lunge = 10 }),
	}
	s.temper = { aggression = 0.75, caution = 0.6, cunning = 1 }
	DemoConfig.ENEMIES.SableDuel = s
end

-- (combat_depth) each fighter's rank, 1-5: how well it thinks (veteran_ai.md 4.1); Enemies sets it as `Rank`. Unlisted: 2.
-- Its realm (how fast it is to the eye) stays PerceptionConfig.REALM, stamped as `Realm` by PerceptionTags.
for kind, rank in { Skeleton = 1, ShipBoy = 1, TollClerk = 1, RaidSergeant = 3, GorranSergeant = 3, GreyKnight = 3, SableDoorward = 3,
	MercyBlade = 4, SableDuel = 4, TraitorCaptain = 4, Champion = 5, Warden = 5, RaidChampion = 5 } do
	DemoConfig.ENEMIES[kind].rank = rank
end

-- (pass 9g-6) THORNSIGHT (bible 12.8 #1): K toggles it, only while crouched (gamepad: d-pad left); standing up ends it. The screen grey-green, every guard's sight drawn on
-- the ground (red where they see, amber at the edges, green behind; crouched, the quiet cone), their footsteps as
-- ripples. Free standing still; drains Ember while you move (a second), and the Ember floor doesn't top it up.
DemoConfig.THORNSIGHT = {
	drain = 1.2,
	range = 90, -- (how far off guards are drawn)
	cone = "rbxassetid://86908543321463",
	coneQuiet = "rbxassetid://103403827909183",
}

-- (pass 13k) BROTHER KAEL, the Unbent (bible 21.1): the sixth Knot (Orchard, the Whitewashed Grove). Bare hands: the lead
-- palm with no wind-up, the rear palm behind it, and THE WHITE HAND, laid over your face and drawn down it - it can't be
-- blocked, and it holds you while it draws (`hold`). Each blow's `mark`: the chalk it leaves on you (Orchard). Only ever
-- made on his own body (Enemies.spawnBody); `floor`: he can't be killed in the grove - at a tenth he yields.
DemoConfig.ENEMIES.Kael = {
	display = "Brother Kael",
	subtitle = "the Unbent",
	side = "choir",
	hunter = true,
	focus = true, -- (here for you, and only you: he never gives ground to heal)
	undying = true,
	silent = true, -- (he speaks when he chooses: Orchard)
	steady = true, -- (a palm you turn staggers him; it doesn't break him)
	plan = "kael",
	health = 860,
	posture = 220,
	postureRegen = 20,
	floor = 0.1,
	walkSpeed = 13,
	runSpeed = 18,
	aggro = 120,
	leash = 200,
	reach = 6.5,
	stance = "KaelStance",
	blockAnim = "KaelTurn",
	tauntAnim = "KaelStance", -- (his taunt is to stand quite still and look at you)
	temper = { aggression = 0.75, caution = 0.65, cunning = 0.9 },
	look = { origin = "blade", palette = 1, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 1, hair = 1, hairColor = 1 } },
	attacks = {
		swing("KaelPalm1", 0.3, 0.12, 0.32, 11, 0, 6.5, 70, 0, { lunge = 4, mark = 1 }),
		swing("KaelPalm2", 0.42, 0.16, 0.42, 16, 0, 7, 70, 0, { lunge = 6, mark = 1 }),
		swing("KaelSmear", 0.62, 0.2, 0.75, 9, 0, 6.5, 60, 0, { lunge = 7, unblockable = true, mark = 2, hold = true }),
	},
	staggerOnHit = false,
}

-- (pass 25d) the townsfolk's painted clothes, by their clothes key (FOLK.clothes): the shirt's sleeves and the legs
do
	local CL = DemoConfig.CLOTHES
	for key, c in { apron = { CL.LinenRolled, CL.LeatherBreeches }, smock = { CL.LinenShirt, CL.LegWraps }, tunic = { CL.WoolShirtBrown, CL.HoseGrey },
		kirtleGreen = { CL.LinenShirt, CL.LegWrapsGreen }, habit = { CL.WoolShirtBrown, CL.HoseBlack }, kirtleBlue = { CL.LinenShirt, CL.HoseGrey } } do
		local f = DemoConfig.FOLK and DemoConfig.FOLK.clothes and DemoConfig.FOLK.clothes[key]
		if f then
			f.shirt, f.pants = c[1], c[2]
		end
	end
end

-- the player's blows play 10% quicker than their tables were written (the owner: "a little" faster). Done once
-- here so the client's swing and the server's referee read the same numbers; NPCs built from a weapon
-- (Enemies.blowsOf) divide it back out, so their timings stay as they were
DemoConfig.PLAYER_SWING = 0.9
do
	local done = {}
	for _, w in DemoConfig.WEAPONS do
		for _, s in { w.heavy, w.counter, table.unpack(w.lights or {}) } do
			if type(s) == "table" and s.windup and not done[s] then
				done[s] = true
				local k = DemoConfig.PLAYER_SWING
				s.windup, s.active, s.recover = s.windup * k, s.active * k, s.recover * k
			end
		end
	end
end

return DemoConfig
