--!strict
-- The Word Forge: players assemble a word from letter tiles they found while
-- mining. The closer the word is to the 46-letter TARGET, the higher the Greek
-- rarity level inscribed on the chosen pet. Typing the exact word (Portuguese
-- or English spelling) grants the
-- unique pet — but only to the very first player in the whole game.

export type Letter = {
	char: string,
	label: string,
	weight: number, -- relative drop weight (0 = never drops randomly)
}

-- Weights mirror how often each letter appears in the target word, so a full
-- set of drops naturally trends toward what the word needs. "ó" never drops at
-- random: it comes from Secret ores and from finding all 46 runes.
local letters: { Letter } = {
	{ char = "o", label = "O", weight = 8 },
	{ char = "c", label = "C", weight = 7 },
	{ char = "i", label = "I", weight = 6 },
	{ char = "n", label = "N", weight = 3 },
	{ char = "u", label = "U", weight = 3 },
	{ char = "l", label = "L", weight = 3 },
	{ char = "s", label = "S", weight = 3 },
	{ char = "p", label = "P", weight = 2 },
	{ char = "m", label = "M", weight = 2 },
	{ char = "t", label = "T", weight = 2 },
	{ char = "r", label = "R", weight = 2 },
	{ char = "a", label = "A", weight = 2 },
	{ char = "e", label = "E", weight = 1 },
	{ char = "v", label = "V", weight = 1 },
	{ char = "ó", label = "Ó", weight = 0 },
}

local byChar: { [string]: Letter } = {}
for _, letter in letters do
	byChar[letter.char] = letter
end

return table.freeze({
	TARGET = "pneumoultramicroscopicossilicovulcanoconiótico",
	TARGET_LENGTH = 46,
	-- The same word in English (45 letters, no accent): spelling either one
	-- exactly wins the unique pet, and closeness counts towards the nearest.
	TARGET_ENGLISH = "pneumonoultramicroscopicsilicovolcanoconiosis",
	letters = letters,
	byChar = byChar,
	SPECIAL_LETTER = "ó",
	MAX_INPUT = 46, -- letters per inscription
	MAX_FORGED_LEVEL = 45, -- level 46 belongs to the unique pet alone
	LEVEL_CURVE = 2, -- level = 1 + floor(44 * closeness ^ LEVEL_CURVE)
	RESONANCE_MINUTE = 46, -- forging at minute :46 of any hour adds +1 level
	FORGE_DISTANCE = 20, -- studs from the forge altar
	UNIQUE_STORE = "PixelMines_Unique_v1",
	UNIQUE_KEY = "pneumo",
	ANNOUNCE_TOPIC = "PixelMinesAnnounce",
})
