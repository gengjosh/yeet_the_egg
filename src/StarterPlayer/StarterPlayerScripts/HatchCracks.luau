--!strict
-- HatchCracks: the cracks in the egg, and the shell that breaks apart along them.
-- Eight starting points lie evenly over the whole egg, like the corners of a box.
-- From each one three thin jagged cracks, with side branches, grow toward its
-- neighbours: dark cuts that end in a point, with light deep inside. Stage 1 opens four
-- of them, two in front and two behind, stage 2 six, stage 3 all eight, and there the
-- arms meet. The six areas between them are the six pieces of
-- the broken shell.
--
-- To look at one without playing the show:
--   require(HatchCracks).preview(biomeIndex, rarity, height, cframe, 1 | 2 | 3 | "Broken")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local prop = require(script.Parent:WaitForChild("HatchProp"))

local HatchCracks = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local UP = Vector3.yAxis
local PLASTIC = Enum.Material.SmoothPlastic

-- THE SHELL'S REAL SURFACE, measured from the egg models (shell and raised pattern
-- together), because the eggs are neither ellipsoids nor alike. Radius holds the
-- distance from the egg's middle in Rows + 1 rows from tip to foot, Columns directions
-- each: A is 1.35 studs, every next letter (A to Z, a to z) 0.02 more. The eggs with
-- ledges are measured finer. A new egg model needs a new entry; without one the first
-- is used.
type Surface = { Size: Vector3, Radius: string, Rows: number, Columns: number }
local SURFACES: { [string]: Surface } = {
	EggBackyard = {
		Size = Vector3.new(3.416, 4.371, 3.416),
		Rows = 18,
		Columns = 24,
		Radius = "qqqqqqqqqqqqqqqqqqqqqqqqppppppppppppppppppppppppkmnnnmkklklkkklklmmklklkffhihffffffffffffhhhffffbaaaaaaacdaaaaaaabcaaaabXWWWWWVWWWWWVWYXWWVWWWWYSTTTTVSTTTTTSTVTTTSTWTTTRRRSRSRRRSTURRRSRRRTUTRRQRTRRRQRRRTTQRRRTSQRTRRRRSTSSSRUSSSTRSSSUURSSSSSTUUUUUTWWUUUTVUUWVTUUUWUWXXXZXWXXXXXWaXXXXWXXXZXbbbbebbbbbbbbdbbbbbdbbbbgffgfffffiiffffgfffhfgfflljkjjjjjkjjjjjmljjjjkjjmmmnmpppmnmmmmmpommmmnmmpppppprqppppppppppppppppqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq",
	},
	EggNeonCity = {
		Size = Vector3.new(3.416, 4.371, 3.416),
		Rows = 18,
		Columns = 24,
		Radius = "qqqqqqqqqqqqqqqqqqqqqqqqppppppppppppppppppppppppkklklkkknomkkklklkkklklkffffffffijffffffffffffffdaaaaaaaaaaaaaaaaaaaaaddYWWWWWVWWWWWZZZWZZZWWWZZWTWWWTSTWWWTVTWTWTVTWWWTTRVUVURRVSVRUUUVUUURUSRUUUURRRUUURURTRRRRRTRURRRRSSSSSRSSSVVUSSSSSUSVSSSTUUUUUTUUUUUTUUUUUTUUUUUWXXXXXWXXXXXWXXXXXWXXXXXbbbbbbbbbbbbbbbbbbbbbbbbjjjjjjjjjjjjjjjjjjjjjjjjjjjkjjjjjkjjjjjkjjjjjkjjmmmnmmmmmnmmmmmnmmmmmnmmppppppppppppppppppppppppqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq",
	},
	EggLavaCanyon = {
		Size = Vector3.new(3.428, 4.371, 3.473),
		Rows = 60,
		Columns = 48,
		Radius = "qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqpppppppppppppppppppppppppppppqqqqqqqqqqqqqqqqpppppppooooopooooooooooooppppppppppppppppppppppppppoouoonnnnnntnnnnnnnnnnoonqqooooooopoooppoooooooomnmmmmmmmmmmsmmmmmmmmmpqppppmnnntnnnnnnnntnnnnnnlmlrllkllllkkmkkkkkklnnrooooomlmmmmmmmmmmmmmmmmmkkjjpjlkjjjjipjjjjjjmmmmnonmmkkklqkkkkkllkrklkkkiiiiokkkkhhhhhnhhhihhkklomllljjjjpjjjjjjjjjnjiiihhgjmjkjiiffflfgfggggiijmkjjjhhhhohihiiihhiohhhhfffhhijhhgeefjdeeeeeeehkhhhifgfggmggggggggmgggffdddjgghgffccicccccdcdddjdgddeeeekeefeeeeeekeeeedcccieffedbbfaabbbbbbbbhbbcccccddjdffgfdddjdddcccaadaccdccZZfZZZZZZZZaagZaaaabbbgbbeffeecchbbbbbaZZfZZbYYYYYeXXXXYYZYYYeYYYZZZaagcaddedcagaaaaZZZYXXaXXXXXWWcWWWWZZZXXXdXXXYYYYZeecbcdcbZZfZZYYYYWWWcWWWWVVVVbVVVYYYYWWWXWWWXXXXXdedbbaaYYeYYXXXXVVVbVVVVUUUUaUUVXYYXVVVbVVVVWWWWcWccZZXXXXbXWWWVUUUWVUUUTTTTTYTVWXXWTUUaUUUUVVVVcVVcbVWWWWcWVVVUTTTTZTTTSSSSSYSSVWWVTTTTWTUUUUVVVaVVabZVVVaXUUUWVSTTYSSSSSRRRRXRUVVUSSSSYSTTTUUUUaUUUaZaaaaaUUWWVSSSYSSSRRRQQTXRTUURRRRRXSSSTTTTTZTTTTTTUUZZTVVWURRRXXRRRQQQQWQWQTTRRRRTVRRSSSTTTZTTSTTTTTTZTVVWUURRVUSQQQQQPVQWQQQQQQRWRRRRSSSSSYSSSSTTTTYSSUVWURRXRRWQQQQPVPQQWQQQQQQWQRRRUUSSYSSSSSSSSSYSSTUVTQRWQQQSQPPPVPPPQWQQQQVRQQRRUVUSYSSSSSSSSSYSSRUUTQQWQQQWQPPUTPPPPVQQQQWQQQRTUVUSYSSSSSSSSYSSSRUURQRVQQQQWVPVPPPPPQWWVQWQQQRTVWUYSSSSSSSSSYSSSRUSRRXRRRRQQWVVPPQQQQQSWWQQQRRUVWVYSSSSSSTSSXTSSSSRRRSRRRRRQSSVPPQQQQQQQQUQQRRUVWVYSSSSSSTTTZTTSSSRRRRXRRRRQTTVQQQQQQRRRRXRRRRSVWVXTTTSSTTTTZZTSSSSSSSYSSSRRTUUWQRRRRRRRRXRRSSSVWVTZTTTTTUTUZUZTTTSTTTZSSSSSUVUXRRRRSSSSSVSSSTTTUUUaUUUUUUUUUaUaUTTTTTTZTTTSVWVXSSSSSTSSTTYTTTUUUVVbVVUUUVVYVbVUaaUaUUUaUUTTVWWSYTTTTTTTTTZTUUUVVWVYVVVVVWYZYaWVVaaaababVVVUWWWTZUUUUUUUUUYUVVVWWWWWdWWWWZZaaXdWWWWWWWXcWWVVVXXUaVVVVVVVVWWbWWWXXXXXbYXXXYbcbYdXXXWXXXXdXXWWWWVVbWWWWWWWWWcZdXXYYZYeYYYYYZcdcfZYYYXYYYeYYYYXXXWdWXXXXYYXaaeXeYYZZaagaZZZZadddgaZZZYZZZfZZZZZYYYeYYYYZZZbccbZZgaaabbbbbbabbeeebbbaaabbbfaaaaaaaZfZZZZaaacdgdabehbccicccccccefidccbbbcciecccbbbbgaaaabbbbefhebccjjjdidddddddddgedddccddjggdddcccibbcccccdfggfcdddehleffeeeeffjfffeeedfekihheeeedfdddddeeeehkgeeffffgmgggggggggmgggfffgijkjigffffekefefffffiiffgggghhmhhhhhhhhhkhhhggghkknkjhhgggfhfgggggggggnghhhiiiiolliiiiijjoiiihhiilllliihhhhhnhhhhiiiiioiiijjjjmpmmmjjkkjjkjjjjjjjmmpjjjjiiiiiiiiijjjjjjjjjjkkknoqonkkkklllqkkkkkkkkqkkkkjjjjjpjkkkkkkkkmkklllloprpolllmmmlrlllllllmllllllkkknnnnnlllllllllmmmmppqppmnmnmmmmmmmmmmmsmmmmmmlmopppoommmmmnmmmmmnnptqqpnnnnnntnnnnnnnnnnnnnnmmmspqrqpnnnnmnnnnnooooopooooooooooonnnooooonnnonnqqqrrqqqnonoonoooooooppppoppppoooooooopoooooooootqrrrrqqooooooopooppppppppppppppppppppppppppooooorrrrrrppooopopppppqppppppppppqqppppppppppppppppppppppppppppppppqqpppqqqqqqqqqqpqqqqpqqqqpppppqppppppppppppqpppqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqpppppppqpppqqqpppqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq",
	},
	EggCyberTundra = {
		Size = Vector3.new(3.429, 4.435, 3.387),
		Rows = 60,
		Columns = 48,
		Radius = "qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqnoooooopppppppppppqqqqqrrrrrqqqpppppoooooooooonnmmmmnnnnnnnnnnnooooooooopoooooooonnmmmmmmmnmmmmmklllmmmmmllllmmmmmlllmmmnmmllllmmmllkkkkklllllkkjkkklmlllkkkklllkkjjjkkllkkjjjjkklkjjiiijjkkkkjjjjjkkllkkjjjkklkjiiiiijkkjiihhiijkjiihhhiijkjjjjiijkkllkjjjjjkkjihhhhhijjihgggghijihhggghhijjiiihhhinrnjihhijkklkjiiijhiihgffffghiihggffghijjihhffghijlhgffghpphgfeeefgkigeddddeghlgfeddefhoohgfddefggfieeeefggffedddefggedbbbbcemnfdcccdefhjieeccddeddddccdeeedddcccdeeddbaZZabdeegcbbbbddeeegcbbcccbbbfbbcbccbbbccccbbbaaZYYYabccbeaaaabbbcccdbbaabaZZaaaaaabaZZbbbaZaZYYYXXYYZaaZZcZZaZZZbaadcaZZaYXXYcaZYZZYYYZbaYYYXWWXWWXXXZZYYYYZYXXYZYYZdZZZZXWWXcZYXXYXXXYZZXWXWVVWWWWWWYYWWXbYXWWWYXXYZYYYYWVVWYYXWWYWWVVWWWVYUTTUVVVVVXXVVWYYWVUVXWWXWWWYYVUUVXXWVWXWUTTUUUVXTSSTVVUUVWWVUVWXVUUUWWWWUUUWXUTSTYVUUVXUSRRSSSUXTSSTVVUTUWVTTTYVTTTUWVUUSTTUVTRRSTTTTUWTRQQQQRTWSRRSUUSRSUUSSSXUSRSTVVTTRUSTTSQQRRRSSTUSPOPOOPRWSQQRTTRQQSSRRRUTRRRSVUSRQTRSSRQPTQQRRSSRONONNOQWRPPPRRPPPRRRQQRSRQQSTTRQPTQRRRPPTOOQQRRQONNMMNPVQOOPPPPOOQQQPQQRRQQRSSQPOSPQQQPPPNNPQRQPNMMLLMOTPONOOOONOPPPPQQQQQQQRSQPORPPPQPPONNOQRPONMMLLMOQPNNNNMNNNOOPPSPQRQPPQRQOORPPOPPPNMMNQRPNNMMLLMOPPNNNMMNMNNNOPTPQRQPPQSPOOOPOOPQSNMMNQRPNNMMLKMOPPNNMLLMMNNNOQSPQRQOOQSQOOPQOOPQTNMMNQRPNNMMLLMOPONNMKKMMNNNOQQQQSQOOQSQOOPQPOPRQNMMNQSPNNNMLLMOPOONMKKLNNNNOQRQRSQOOQSQPPQRPPQSQOMMNQRPOOONMLNPPPOOLKKLOONNOTRPQSPOOPSRPQRSQPQTROMMNQQPOOPOMMOTPPPPMKKLOPOOSQQPPRPOOPSQQQSTRQRTROMMNQPPPPQPNNPUQQQPMLKMOQPQPQQPPRPOOPRQPQSTRQRTVPNNOQPOPQSQPPQWRRSQNLLMPRQRPPPOPQQOOQQQPQSTRQRTTPONOQPOPQTSQQSXSSTQNMMNQTUPPPPPPQQPPQQPQRTTRRRTSQPOPQPOPRUUSRSWSSURONNORYRPPPPPPRRQQRQPQRTUSRSTSUQPRQPOPRUUTSTTTSUSPOOPSVSQQPPPQRRRRRQPRSUUTSTTSTRRSRPPPRVWUTTTTTUTQPPQTVTRQPPQRSSSSSQQRTVVUTUUSTTTUSQQQSVXVVTTUUVURQQRXVUSRQPRSTTTTSRQRVXWVVWUTTYVVSRRRTWYXVUUYVWUTSRTVVVTSQQSTUUVVTRRSWbXXXXVUUWXXUSSTUXZZWUUYWWVVTTXVWXVTRRTVWWXXUSSTXeZYZZXVWXdYVUUUWYaZWVVWXYWXWVZWXZXUTTUXYYaZVUUVZgbabbYXXZdaXVVWYZbaYWWXZZYYYYYXYaZWUUVYaacaXVVWZfcdddaZZaccZYYYabbaYYXZfbZabeZZacbYWWXadddbZXXXZfcdeebaZaccbaabbccaZYZaddccddbabddaYYacfdcbZXXXZfcdfebaaacddddeeddbZZZbgdddeecbbddbaabdecbbZXXYafddfdcbabdeeeghfeecaaacddddedcbbcecbbcedcbaZYYYbgeefdcbbcdhfghigffdcbcfdeddedcbbcedccdfdcaaaZYZcefffeddcdfjghiiiggfddgddedefecccdefeeffdbaaaaZadfghgeddeegmijjijiihfieddeeeiedcddegffggdbaaabbbehiigfeefginkkjjjkljlgeeeffgjfeddefhiiigecbaabcdgjkjhgffghjsqlkkkltnigfffghhlgffefgikkjhecbbbcdfjlnkihgghikmmllkllmmjhggghijnihggghjlnkhfdcccdegknrmkjiijklmlkkkkkllkjihhijlokiihijkmnligfeddefhlnqmlkkjkkkllkkjkkkkkkjjjklntmkjjkkmmnljhgfffghilnqmlkkkkkllkkjjjkkkkkkllmnuvonmmmllmmlkjihhhijklnqmllkkkkllkkkjkkkkkkkklmnoponmmllllmlkjjiiijjkmnrnmlllllmllkkkkkkkkkkklmmnonnmmlllmmmlkkjjjkklnrronmmmmmmmlllllllkkklllmmnonnmmmmmmmmmlllllllmosspooonnonnmmmmmmlllllmmmnnoonnnnmmnnnnnnmmmnnotuuuqppppooonnnnnnmmmmmnnnnooooooonnoooooppoppppxxxxwwwuqppppoooooooooooooooppppppppppppppqqtvwwqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq",
	},
	EggGlitchVoid = {
		Size = Vector3.new(3.831, 4.4, 3.429),
		Rows = 60,
		Columns = 48,
		Radius = "pppppppppppppppppppppppppppppppppppppppppppppppprqqqqqqqpppppppppooooooooooooooopppppppppqqqqqqqqqqqqpppppppooooooooooononooooooooooopppppppqqqqpppppppppoooooooonnnnnnnnnnnnnnnoooooooopppppppppppppppppoooonnnmmmlllllllllllmmmnnnooooppppppppppppppoonnnmmllkkkjjjjjjjjjjjjjkkkllmmnnnooppppponnnnnmmmllkkjjjiiihhhhhhhhhhhiiijjjkkllmmmnnnnnmmmmllllkkjjiiihhhgggggfgfggggghhhiiijjkkllllmmmlllkkkkjjjiihhgggffffeeeeeeeffffggghhiijjjkkkkllkkkkjjjiiihhggfeedddcccccccccdddeefgghhiiijjjkkkjjjiiihhggffeedccbbaaaaaaaaaaabbccdeeffgghhiiijjhhhhggffeeddccbbaaZZZYYYYYYYZZZaabbccddeeffgghhhgffffeeeddcbbaaZZYYXXXXWXWXXXXYYZZaabbcddeeefffffeeeeddccbbaaZYYRRRRRRRRRRRRRRRRRYYZaabbccddeeeeeddddcbVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVbcddddVUVVVVVVWWXXXXYYYYYYZZZZZZZZZYYYYYYXXXXWWVVVVVVUUTUTUUUUVVaVWWXXXXYYYYZdZYZYYYYXXXXWWVVVVUUUUTUTTSTSTTTTUUZUVVWWWWXXXXYcYXYXXXXWWWWVVUUUUTTTTSTSSRSRSSSSTTTTUUVVVVWWWWXWXWXWWWWVVVVUUTTTTSSSSRSROOONNNNNNNNNNNNMLLKJUUVUVUVUUJKLLMNNNNNNNNNNNNOOUUUUUUUUUUTSRQONLKJIHGGGGGGGHIJKLNOQRSTUUUUUUUUUdcccbbZZXWUSQPNMKKIHGGFFFFFGGHIKKMNPQSUWXZZbbccceddcbbZYWVTSQORMKJHHGFFEFEFFGHHJKQNOQSTVWYZbbcddeddcbaZYWVTRPORLJJHGFFEEEEEFFGHJJQMOPRTVWYZabcdddddcbaZYWVSRPORLJIHGFEEEEEEEFGHIJQMOPRSVWYZabcdgdcccbaYYVUSRPORLJIGGFEEDEDEEFGGIJPMOPRSUVYYabccgdcccbaYYVUSRPOMLIHFFDDEDEDEDDFFHILMOPRSUVYYabccccbbaZYFGFFFFFEEEEEDEDDDDEDDDDEDEEEEEFFFFFGFYZabbGGGHHIJKKMNPPRSUVWXYZZaaaaaZZYXWVUSRPPNMKKJIHHGGHGHHHIJKLMNPQSSUVXXZZabbbbbaZZXXVUSSQPNMLKJIHHHGHGHHIIJKLNNPQSTVWXYZaabbcbbaaZYXWVTSQPNNLKJIIHHGHGHHIIJKLNNPQSSUVWXYZaaabaaaZYXWVUSSQPNNLKJIIHHGcbbaaZYXVUSRGGGGGGGGGGGGHGGGGGGGGGGGGRSUVXYZaabbdddcbbZZXWVUSRPPNMLKKJJIJIJJKKLMNPPRSUVWXZZbbcddededcbaZYXVVTSQPONMLKKKJKJKKKLMNOPQSTVVXYeabcdedfefedchbZYWWUTRQPONMLLLKLKLLLMNOPQRTUWWYZgbcdefegfffedibaZXXVUSRQPONNMMLMLMMNNOPQRSUVXXZahcdefffhghgfedcbaYYWVTSRQPONNNMNMNNNOPQRSTVWYYabcdefghggggffeedcbaZXWUUSRQPPOONONOOPPQRSUUWXZabcdeeffggWWWWWWWWWWWWWWUUTSRRefgghggfeRRSTUUWWWWWWWWWWWWWQPQPPPPPPWXZabcdeffghhiiiiihhgffedcbaZXWPPPPPPQPUTUUVVWWXYZabhdefghhiijjkjniihhgfedcbaZYXWWVVUUTVVVVWWXYZaacciggghijjkkklkmkjjihggeeccaaZYXWWVVVXWXXYYZZabcdehfhhijkklllmlllkkjihhffddcbaZZYYXXWYYYYZZabbcdefghiijjkkkkkkkkkkkjjiihgfedcbbaZZYYYaZaabbcccddefffffffffffffffffffffffffeddcccbbaaZlkkkkkkjjjjiiihhhfgbfbbbcbbbfbgfhhhiiijjjjkkkkkklllllkkkkjjjjiiiihhhhghghghghhhhiiiijjjjkkkkllllmmmmmllllkkkkjjjiiiiihihihihiiiiijjjkkkkllllmmmmonnnnnnmmmlllkkkkjjjjjjijijjjjjjkkkklllmmmnnnnnnooooonnnnnnmmmmmlllllkkkkkkklllllmmmmmnnnnnnooooooooonnnnnnnmmmmmlllllllllllllllmmmmmnnnnnnnoooooooooooonnnnnmmmmmmlllllllllllmmmmmmnnnnnoooooooppppppoooooonnnnnmmmmmmmmmmmmmmmnnnnnoooooopppppqqqqqppppppoooooonnnnnnnnnnnnnnnooooooppppppqqqqqqqqqqqqqqqqppppppoooooooooooooppppppqqqqqqqqqqqqqqqqqqqpppppppppppppppppppppppppppppppppqqqqqqqqqqqqpppppppppppppppppppppppppppppppppppppppqqqqqqqqqqqqpppppppppppppppppppppppppppppppppqqqqqqqqqqqqqqqqqqqqqqpppppppppppppppppppqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq",
	},
}

local function surfaceOf(biomeIndex: number): Surface
	local biome: any = GameConfig.Biomes[biomeIndex]
	return SURFACES[biome and biome.EggAsset or ""] or SURFACES.EggBackyard
end

-- The point of the shell in this direction from its middle.
local function onShell(surface: Surface, way: Vector3): Vector3
	local rows, columns = surface.Rows, surface.Columns
	local function read(row: number, column: number): number
		local code = string.byte(surface.Radius, row * columns + column % columns + 1)
		return 1.35 + 0.02 * (if code >= 97 then code - 71 else code - 65)
	end
	local down = math.acos(math.clamp(way.Y, -1, 1)) / math.pi * rows
	local round = math.atan2(way.Z, way.X) / (math.pi * 2) * columns % columns
	local row, column = math.min(math.floor(down), rows - 1), math.floor(round)
	local a, b = down - row, round - column
	local upper = read(row, column) * (1 - b) + read(row, column + 1) * b
	local lower = read(row + 1, column) * (1 - b) + read(row + 1, column + 1) * b
	return way * (upper * (1 - a) + lower * a)
end

-- Straight out of the shell there.
local function outward(surface: Surface, way: Vector3): Vector3
	local side = way:Cross(if math.abs(way.Y) > 0.9 then Vector3.xAxis else UP).Unit
	local other = way:Cross(side)
	local function at(step: Vector3): Vector3
		return onShell(surface, (way + step * 0.12).Unit)
	end
	local out = (at(side) - at(-side)):Cross(at(other) - at(-other)).Unit
	return if out:Dot(way) < 0 then -out else out
end

-- Along the great circle from one direction to another, stepping aside by `off`.
local function between(from: Vector3, to: Vector3, s: number, off: number): Vector3
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1))
	local way = (from * math.sin((1 - s) * angle) + to * math.sin(s * angle)) / math.sin(angle)
	return (way + from:Cross(to).Unit * off).Unit
end

-- THE NET --------------------------------------------------------------------------
-- { slot around the egg, upper or lower half }. 1 and 2 are left and right of the
-- side that faces the camera, 1 to 4 alternate high and low all the way around.
local STARTS = { { 0, 1 }, { 1, -1 }, { 2, 1 }, { 3, -1 }, { 1, 1 }, { 0, -1 }, { 3, 1 }, { 2, -1 } }
local OPENS_IN = { 1, 1, 1, 1, 2, 2, 3, 3 } -- the stage in which each start opens
-- The six pieces, by their four corners.
local FACES = { { 1, 5, 3, 7 }, { 6, 2, 8, 4 }, { 1, 5, 2, 6 }, { 5, 3, 8, 2 }, { 3, 7, 4, 8 }, { 7, 1, 6, 4 } }
local STEPS = 4 -- straight stretches in a line from one start to the next
local APART = math.rad(50) -- the least angle between two starts, seen from the middle
-- How far an arm reaches at levels 0 to 3, by the stage its start opens in. At a
-- half it meets the arm from the other side.
local WIDE = 0.15 -- studs across a crack where it starts, on an egg as large as its model
local GLOW = 0.36 -- and how much of that is light
local REACH = { { 0, 0.27, 0.38, 0.5 }, { 0, 0, 0.36, 0.5 }, { 0, 0, 0, 0.5 } }

local function spread(yaw: number, random: Random): { Vector3 }
	local function pick(loose: number): { Vector3 }
		local ways = {}
		for index, start in STARTS do
			local around = yaw + (start[1] - 0.5) * math.pi / 2 + random:NextNumber(-loose, loose)
			local high = start[2] * math.rad(35) + random:NextNumber(-loose, loose)
			ways[index] = Vector3.new(math.cos(around) * math.cos(high), math.sin(high), math.sin(around) * math.cos(high))
		end
		return ways
	end
	for _ = 1, 20 do
		local ways, good = pick(0.24), true
		for a = 1, #ways do
			for b = a + 1, #ways do
				good = good and math.acos(math.clamp(ways[a]:Dot(ways[b]), -1, 1)) >= APART
			end
		end
		if good then
			return ways
		end
	end
	return pick(0) -- exactly even
end

-- Cracks for `egg`, which must be the egg of this biome. toward: from the egg to
-- the camera, in the world. fine = false is the cheap version for other players.
--   cracks.grow(level, color, speed)  opens them up to this stage (0 to 3, also in
--                                     between), at `speed` stages a second
--   cracks.step(dt)                   every frame, after the egg has moved
--   cracks.Light                      how far the light leaks out, 0 to 1
--   cracks.point(start)               where a start is in the world, and which way is out
--   cracks.touches(position)          is something on the shell in the way of a crack?
--   cracks.shatter(...)               breaks the shell; see there
function HatchCracks.new(egg: BasePart, biomeIndex: number, parent: Instance, toward: Vector3, fine: boolean, seed: number?): any
	local surface = surfaceOf(biomeIndex)
	local random = Random.new(seed or math.random(1, 1e6))
	local natural = egg.Size / surface.Size -- how much larger this egg is than its model
	local large = (natural.X * natural.Y * natural.Z) ^ (1 / 3)
	local facing = egg.CFrame:VectorToObjectSpace(toward)
	local starts = spread(math.atan2(facing.Z, facing.X), random)

	local folder = Instance.new("Folder")
	folder.Name = "Cracks"
	folder.Parent = parent
	local cracks: any = { Light = 0, Level = 0 }
	local goal, speed, color = 0, 4, WHITE
	local arms: { any } = {}

	-- One jagged crack that grows from its first point on: a dark cut with light deep
	-- inside. at: how far its start has to reach (see REACH) to get to each point.
	-- Every point is an attachment on the egg, turned so that its Y is out of the shell
	-- and the bands on both sides of it meet without a gap.
	local function crack(start: number, bends: { Vector3 }, reaches: { number }, wide: number, edge: string?)
		local ways: { Vector3 }, at: { number }, rough: { number } = {}, {}, {}
		-- A stretch that would cut through a ledge or float over a groove gets more points.
		local function add(from: Vector3, to: Vector3, s0: number, s1: number, r0: number, r1: number, deep: number)
			local a, b, off = onShell(surface, from), onShell(surface, to), 0
			for step = 1, 3 do
				off = math.max(off, (onShell(surface, from:Lerp(to, step / 4).Unit) - a:Lerp(b, step / 4)).Magnitude)
			end
			if deep > 0 and off > 0.03 then
				local way, s, r = (from + to).Unit, (s0 + s1) / 2, (r0 + r1) / 2
				add(from, way, s0, s, r0, r, deep - 1)
				add(way, to, s, s1, r, r1, deep - 1)
			else
				table.insert(ways, to)
				table.insert(at, s1)
				table.insert(rough, r1)
			end
		end
		ways[1], at[1], rough[1] = bends[1], reaches[1], 1
		for index = 2, #bends do
			add(bends[index - 1], bends[index], reaches[index - 1], reaches[index], rough[#rough], random:NextNumber(0.7, 1.2), if fine then 3 else 1)
		end
		local arm: any = { Start = start, At = at, Wide = wide, Edge = edge, Spots = {}, Turns = {}, Nodes = {}, Dark = {}, Light = {}, Rough = rough, Done = 0 }
		for index, way in ways do
			arm.Spots[index] = onShell(surface, way)
		end
		for index, way in ways do
			local along = arm.Spots[math.min(index + 1, #ways)] - arm.Spots[math.max(index - 1, 1)]
			local up = outward(surface, way)
			local side = along:Cross(up).Unit
			arm.Turns[index] = CFrame.fromMatrix(Vector3.zero, up:Cross(side), up, side)
			local node = Instance.new("Attachment")
			node.Name = "Crack"
			node.CFrame = arm.Turns[index] + arm.Spots[index] * natural
			node.Parent = egg
			arm.Nodes[index] = node
		end
		for index = 1, #ways - 1 do
			for layer, list in { arm.Dark, arm.Light } do
				local beam = Instance.new("Beam")
				beam.Name = if layer == 1 then "Cut" else "Light"
				beam.Attachment0, beam.Attachment1 = arm.Nodes[index], arm.Nodes[index + 1]
				beam.FaceCamera, beam.Segments, beam.Enabled = false, 1, false
				beam.Transparency = NumberSequence.new(0)
				beam.LightInfluence, beam.LightEmission, beam.Brightness = if layer == 1 then 1 else 0, 0, if layer == 1 then 1 else 1.6
				-- Drawn a hair nearer than it lies, so raised spots never cover it. More would
				-- lift it off the shell at the egg's outline.
				beam.ZOffset = (if layer == 1 then 0.035 else 0.05) * large
				beam.Parent = folder
				list[index] = beam
			end
		end
		table.insert(arms, arm)
	end

	-- Every line between two neighbours, as directions from one to the other. The shell
	-- breaks along its few bends; the crack drawn on it has more and sharper ones.
	local lines: { [string]: { Vector3 } } = {}
	local function onLine(line: { Vector3 }, s: number): Vector3
		local step = math.min(math.floor(s * STEPS), STEPS - 1)
		return line[step + 1]:Lerp(line[step + 2], s * STEPS - step).Unit
	end
	local function aside(way: Vector3, along: Vector3, off: number): Vector3
		return (way + way:Cross(along).Unit * off).Unit
	end
	local function draw(a: number, b: number)
		local key = a .. "-" .. b
		local line, flip = { starts[a] }, if random:NextNumber() < 0.5 then 1 else -1
		for index = 1, STEPS - 1 do
			local off = flip * (if index % 2 == 0 then -1 else 1) * random:NextNumber(0.1, 0.22)
			table.insert(line, between(starts[a], starts[b], (index + random:NextNumber(-0.22, 0.22)) / STEPS, off))
		end
		table.insert(line, starts[b])
		lines[key] = line
		local count = if fine then 6 else 3 -- bends in each half
		-- Each half of the line grows from its own end, and they meet in the middle.
		local meet = aside(line[STEPS // 2 + 1], line[STEPS // 2 + 2] - line[STEPS // 2], random:NextNumber(-0.03, 0.03))
		for _, start in { a, b } do
			local ways, at = { starts[start] }, { 0 }
			local zig = if random:NextNumber() < 0.5 then 1 else -1
			for index = 1, count do
				local s = (index + (if index < count then random:NextNumber(-0.3, 0.3) else 0)) / count * 0.5
				local way = onLine(line, if start == a then s else 1 - s)
				zig = if random:NextNumber() < 0.8 then -zig else zig
				table.insert(ways, if index == count then meet else aside(way, line[STEPS + 1] - line[1], zig * random:NextNumber(0.02, 0.06)))
				table.insert(at, s)
			end
			crack(start, ways, at, WIDE, key)
			-- Side branches, thinner, that split off and run out in a point.
			for branch = 1, if fine then 2 else 0 do
				local root = if branch == 1 then 3 else 5
				local from = ways[root]
				local along = (ways[root + 1] - ways[root - 1]).Unit
				local out = from:Cross(along).Unit * (if (branch == 1) == (zig > 0) then 1 else -1)
				local run = (along * 0.75 + out).Unit * random:NextNumber(0.2, 0.32) / branch ^ 0.5
				local twigs, reach = { from }, { at[root] }
				for step = 1, 3 do
					local bend = if step < 3 then (if step == 1 then 1 else -1) * random:NextNumber(0.02, 0.045) else 0
					table.insert(twigs, aside((from + run * step / 3).Unit, run, bend))
					table.insert(reach, at[root] + 0.04 * step)
				end
				crack(start, twigs, reach, WIDE * 0.55)
			end
		end
	end
	for _, face in FACES do
		for index = 1, 4 do
			local a, b = face[index], face[index % 4 + 1]
			if not lines[a .. "-" .. b] and not lines[b .. "-" .. a] then
				draw(a, b)
			end
		end
	end

	-- LIGHT leaks out of every open start in a soft beam.
	local shafts: { any } = {}
	for index, way in starts do
		local out = outward(surface, way)
		-- Bent sideways where it would point at the camera and hide the shell.
		local flat = facing.Unit
		local along = (out - flat * math.max(out:Dot(flat), 0) * 0.85).Unit
		local root, tip = Instance.new("Attachment"), Instance.new("Attachment")
		root.Parent, tip.Parent = egg, egg
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = root, tip
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.6, 0, 1
		beam.FaceCamera, beam.Enabled = true, false
		beam.Transparency = NumberSequence.new(0.45, 1)
		beam.Parent = egg
		shafts[index] = { Beam = beam, Root = root, Tip = tip, Spot = onShell(surface, way), Along = along * 5.5 * large, Out = out, Pop = 0 }
	end

	function cracks.grow(level: number, newColor: Color3, newSpeed: number?)
		if newColor ~= color then
			color = newColor
			local dark, bright = ColorSequence.new(color:Lerp(BLACK, 0.88)), ColorSequence.new(color)
			for _, arm in arms do
				for index, beam in arm.Dark do
					beam.Color, arm.Light[index].Color = dark, bright
				end
			end
			for _, shaft in shafts do
				shaft.Beam.Color = ColorSequence.new(color)
			end
		end
		goal, speed = math.clamp(level, 0, 3), newSpeed or 4
	end

	function cracks.point(start: number): (Vector3, Vector3)
		local shaft = shafts[(start - 1) % #shafts + 1]
		return egg.CFrame:PointToWorldSpace(shaft.Spot * (egg.Size / surface.Size)), egg.CFrame:VectorToWorldSpace(shaft.Out)
	end
	-- How many starts are open by now.
	function cracks.open(): number
		return if goal > 2 then 8 elseif goal > 1 then 6 elseif goal > 0 then 4 else 0
	end
	function cracks.touches(position: Vector3): boolean
		local way = (egg.CFrame:PointToObjectSpace(position) / (egg.Size / surface.Size)).Unit
		for _, arm in arms do
			for index, spot in arm.Spots do
				if arm.At[index] < arm.Done and way:Dot(spot.Unit) > 0.99 then
					return true
				end
			end
		end
		return false
	end

	local function reachOf(start: number): number
		local list = REACH[OPENS_IN[start]]
		local below = math.min(math.floor(cracks.Level), 2)
		return list[below + 1] + (list[below + 2] - list[below + 1]) * (cracks.Level - below)
	end
	-- Every crack is widest at its start and thins out to a point where it ends by now.
	-- When two have met they stay joined by a hair.
	local function spreadOut()
		local scale = egg.Size / surface.Size
		for _, arm in arms do
			local at, last = arm.At, #arm.At
			local reach = math.min(reachOf(arm.Start), at[last])
			if reach <= at[1] or reach == arm.Done then
				continue
			end
			arm.Done = reach
			local full = arm.Wide * (0.65 + 0.35 * reach / at[last]) * large
			local hair = if arm.Edge and reach >= at[last] then 0.22 else 0
			local function wideAt(index: number): number
				local left = 1 - math.min((at[index] - at[1]) / (reach - at[1]), 1)
				return full * math.max(left ^ 0.8, hair) * arm.Rough[index]
			end
			for index, beam in arm.Dark do
				if at[index] >= reach then
					break
				end
				local share = math.min((reach - at[index]) / (at[index + 1] - at[index]), 1)
				arm.Nodes[index + 1].Position = arm.Spots[index]:Lerp(arm.Spots[index + 1], share) * scale
				local light = arm.Light[index]
				beam.Width0, beam.Width1 = wideAt(index), wideAt(index + 1)
				light.Width0, light.Width1 = beam.Width0 * GLOW, beam.Width1 * GLOW
				beam.Enabled, light.Enabled = true, true
			end
		end
	end

	local sizeNow = egg.Size
	function cracks.step(dt: number)
		if cracks.Level ~= goal then
			cracks.Level = if goal > cracks.Level then math.min(cracks.Level + dt * speed, goal) else goal
			spreadOut()
		end
		-- The shell bulges and squashes; stay on it.
		local scale = egg.Size / surface.Size
		if egg.Size ~= sizeNow then
			sizeNow = egg.Size
			for _, arm in arms do
				for index, node in arm.Nodes do
					if arm.At[index] <= arm.Done then
						node.Position = arm.Spots[index] * scale
					end
				end
			end
		end
		for index, shaft in shafts do
			local open = cracks.Level > OPENS_IN[index] - 1
			if open and not shaft.Beam.Enabled then
				shaft.Beam.Enabled, shaft.Pop = true, 1
			end
			if open then
				shaft.Pop *= math.exp(-dt * 5)
				local strength = cracks.Light + shaft.Pop * 0.35
				shaft.Beam.Width0, shaft.Beam.Width1 = 0.22 * strength * large, 2.2 * strength * large
				shaft.Root.Position = shaft.Spot * scale
				shaft.Tip.Position = shaft.Spot * scale + shaft.Along
			end
		end
	end

	function cracks.destroy()
		folder:Destroy()
		for _, arm in arms do
			for _, node in arm.Nodes do
				node:Destroy()
			end
		end
	end

	-- THE SHELL BREAKS along those lines, into curved pieces that still have the
	-- crack on their edge. Hide the egg yourself. colors: the shell's own shades and,
	-- last, its pattern. force: studs a second. gap: moves them apart at once, for a
	-- look at them standing still. Returns step(dt).
	function cracks.shatter(colors: { Color3 }, force: number, gap: number): (number) -> ()
		if cracks.Level < 3 then
			cracks.Level, goal = 3, 3
			spreadOut()
		end
		local scale, frame = egg.Size / surface.Size, egg.CFrame
		local thick = 0.16 * large
		local chunks: { any } = {}
		local taken: { [string]: boolean } = {}
		for index, face in FACES do
			local border: { Vector3 }, edges: { [string]: boolean } = {}, {}
			local sum = Vector3.zero
			for corner = 1, 4 do
				local a, b = face[corner], face[corner % 4 + 1]
				local key = if lines[a .. "-" .. b] then a .. "-" .. b else b .. "-" .. a
				local line = lines[key]
				for step = 1, STEPS do
					table.insert(border, if line[1] == starts[a] then line[step] else line[STEPS + 2 - step])
				end
				if not taken[key] then
					taken[key], edges[key] = true, true
				end
				sum += starts[a]
			end
			local way = sum.Unit
			local middle = onShell(surface, way) * scale
			local chunk: any = { Parts = {}, Offsets = {}, Frame = frame * CFrame.new(middle), Age = 0, Life = 1.5 + random:NextNumber() * 0.5 }
			local function keep(part: BasePart, offset: CFrame)
				part.CFrame = chunk.Frame * offset
				part.Parent = folder
				table.insert(chunk.Parts, part)
				table.insert(chunk.Offsets, offset)
			end
			local function at(direction: Vector3): Vector3
				return onShell(surface, direction) * scale - middle
			end
			-- Any triangle is two wedges back to back along its longest side.
			local function triangle(a: Vector3, b: Vector3, c: Vector3)
				local ab, ac, bc = b - a, c - a, c - b
				if ab.Magnitude > ac.Magnitude and ab.Magnitude > bc.Magnitude then
					a, c = c, a
				elseif ac.Magnitude > bc.Magnitude then
					a, b = b, a
				end
				ab, ac, bc = b - a, c - a, c - b
				local right = ac:Cross(ab)
				if right.Magnitude < 1e-4 then
					return
				end
				right = right.Unit
				local up, back = bc:Cross(right).Unit, bc.Unit
				local high = math.abs(ab:Dot(up))
				local out = if right:Dot(a + middle) < 0 then -right else right
				local sunk = out * thick / 2 -- its outside lies exactly on the shell
				local tone = if random:NextNumber() < 0.18 then colors[#colors] else colors[random:NextInteger(1, math.max(#colors - 1, 1))]
				local one = prop(Vector3.new(thick, high, math.abs(ab:Dot(back))), tone, PLASTIC, true)
				local two = prop(Vector3.new(thick, high, math.abs(ac:Dot(back))), tone, PLASTIC, true)
				keep(one, CFrame.fromMatrix((a + b) / 2 - sunk, right, up, back))
				keep(two, CFrame.fromMatrix((a + c) / 2 - sunk, -right, up, -back))
			end
			local count = #border
			if fine then
				-- A smaller square inside, so the piece is round and not a pyramid.
				local inner: { Vector3 } = {}
				for corner = 1, 4 do
					inner[corner] = at((way * 0.55 + starts[face[corner]] * 0.45).Unit)
				end
				for corner = 1, 4 do
					local first, near, far = (corner - 1) * STEPS, inner[corner], inner[corner % 4 + 1]
					local half = STEPS // 2
					for step = 1, STEPS do
						triangle(if step <= half then near else far, at(border[first + step]), at(border[(first + step) % count + 1]))
					end
					triangle(near, at(border[first + half + 1]), far)
					triangle(Vector3.zero, near, far)
				end
			else
				for step = 1, count do
					triangle(Vector3.zero, at(border[step]), at(border[step % count + 1]))
				end
			end
			-- The cracks go along, straightened to the edge that broke there.
			chunk.Beams = {}
			for _, arm in arms do
				if arm.Edge and edges[arm.Edge] then
					local first, line = chunk.Offsets[1]:Inverse(), lines[arm.Edge]
					local ahead = line[1] == starts[arm.Start]
					for index, node in arm.Nodes do
						local spot = at(onLine(line, if ahead then arm.At[index] else 1 - arm.At[index]))
						node.CFrame = first * (arm.Turns[index] + spot)
						node.Parent = chunk.Parts[1]
					end
					for _, beam in arm.Light do
						beam.Width0 *= 0.6 -- straight edges side by side would look like a band
						beam.Width1 *= 0.6
					end
					table.move(arm.Dark, 1, #arm.Dark, #chunk.Beams + 1, chunk.Beams)
					table.move(arm.Light, 1, #arm.Light, #chunk.Beams + 1, chunk.Beams)
				end
			end
			local out = frame:VectorToWorldSpace(way)
			if out.Y < -0.75 then
				chunk.Speed, chunk.Spin = Vector3.zero, Vector3.zero -- the bottom stays lying there like a bowl
			else
				chunk.Speed = (out + UP * 0.5) * force * random:NextNumber(0.75, 1.15)
				chunk.Spin = random:NextUnitVector() * random:NextNumber(3, 7)
			end
			chunk.Frame += out * gap
			chunks[index] = chunk
		end
		for _, arm in arms do
			if not arm.Edge then
				for index, beam in arm.Dark do
					beam:Destroy()
					arm.Light[index]:Destroy()
				end
			end
		end

		local function show(dt: number)
			for index = #chunks, 1, -1 do
				local chunk = chunks[index]
				chunk.Age += dt
				if chunk.Age >= chunk.Life then
					for _, part in chunk.Parts do
						part:Destroy()
					end
					table.remove(chunks, index)
					continue
				end
				if chunk.Speed ~= Vector3.zero then
					chunk.Speed -= UP * 70 * dt
					local spot = chunk.Frame.Position + chunk.Speed * dt
					local floor = GameConfig.getGroundY(spot.X) + 0.9
					if spot.Y < floor and chunk.Speed.Y < 0 then
						spot = Vector3.new(spot.X, floor, spot.Z)
						chunk.Speed *= Vector3.new(0.6, -0.35, 0.6)
						chunk.Spin *= 0.5
					end
					local spin = chunk.Spin * dt
					chunk.Frame = CFrame.new(spot) * CFrame.Angles(spin.X, spin.Y, spin.Z) * chunk.Frame.Rotation
				end
				local spots = table.create(#chunk.Parts)
				for place, offset in chunk.Offsets do
					spots[place] = chunk.Frame * offset
				end
				workspace:BulkMoveTo(chunk.Parts, spots, Enum.BulkMoveMode.FireCFrameChanged)
				local left = (chunk.Life - chunk.Age) / 0.3
				if left < 1 then
					for _, part in chunk.Parts do
						part.Transparency = 1 - left
					end
					local clear = NumberSequence.new(1 - left)
					for _, beam in chunk.Beams do
						beam.Transparency = clear
					end
				end
			end
		end
		show(0)
		return show
	end
	return cracks
end

-- An egg to look at, standing still: no camera, no timing, no sound. cframe is the
-- egg's middle; it looks along its -Z, which is the side the show's camera sees.
-- stage: 1, 2, 3 or "Broken". Destroy the model it returns when you are done.
function HatchCracks.preview(biomeIndex: number, rarity: string, height: number, cframe: CFrame, stage: number | string): Model
	local PetFactory = require(Modules:WaitForChild("PetFactory")) :: any
	local HatchLook = require(script.Parent:WaitForChild("HatchLook")) :: any
	local model = Instance.new("Model")
	model.Name = "EggPreview"
	model.Parent = workspace
	local egg: BasePart = PetFactory.createEgg(GameConfig.Biomes[biomeIndex].Egg, biomeIndex)
	local bigger = height / egg.Size.Y
	egg.Size *= bigger
	for _, item in egg:GetDescendants() do
		if item:IsA("BasePart") then
			item.Size *= bigger
		elseif item:IsA("Weld") then
			item.C0 = item.C0.Rotation + item.C0.Position * bigger
		end
	end
	egg.CFrame = cframe
	egg.Parent = model
	local look = HatchLook.new(egg, model, 0)
	look.set(rarity)
	look.step(1)
	local cracks = HatchCracks.new(egg, biomeIndex, model, cframe.LookVector, true, 7)
	cracks.Light = 0.25
	cracks.grow(if type(stage) == "number" then stage else 3, GameConfig.Tiers[rarity].Color)
	cracks.step(5)
	if type(stage) == "number" then
		look.shed(cracks.touches)
		look.step(5)
	else
		look.destroy()
		cracks.shatter(HatchCracks.colors(egg), 0, height * 0.12)
		egg:Destroy()
	end
	return model
end

-- The shades of this egg's shell, and last the colour of its pattern.
function HatchCracks.colors(egg: BasePart): { Color3 }
	local layer = egg:FindFirstChild("Glow") :: BasePart?
	local shell = egg.Color
	return { shell, shell:Lerp(BLACK, 0.12), shell:Lerp(WHITE, 0.15), if layer then layer.Color else shell:Lerp(BLACK, 0.3) }
end

return HatchCracks
