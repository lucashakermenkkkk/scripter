--!strict
-- The secrets of 46. (Yes, they are readable from the client — dataminers are
-- part of the fun. The server still enforces every one of them.)
--   * the target word has 46 letters and there are 46 rarity levels
--   * 46 hidden runes: 6 in the hub + 5 on every island
--   * minute :46 of every hour resonates (+1 forged level, x1.46 egg luck)
--   * selling exactly 46 ores pays x4.6
--   * rebirth 46 opens the Omega Egg, the Apeiron Rift and the Forty-Six skill
--   * the unique pet multiplies every stat by 10^46

export type Secret = { id: string, name: string, hint: string }

-- Named secrets (each pays RUNE_GEMS gems). Names show as "???" until found;
-- hints are always visible as teasers.
local list: { Secret } = {
	{ id = "first_rune", name = "Rune Reader", hint = "Some stones whisper when you get close." },
	{ id = "all_runes", name = "The 46 Runes", hint = "6 in the hub, 5 on every island." },
	{ id = "lucky_sell", name = "Forty-Six", hint = "Sell a bag holding a very specific number of ores." },
	{
		id = "resonance",
		name = "Resonance",
		hint = "The forge hums louder at a certain minute of every hour.",
	},
	{ id = "resonance_hatch", name = "Lucky Minute", hint = "Eggs feel it too." },
	{ id = "hatch46", name = "Hatchling Horde", hint = "Keep hatching. Count carefully." },
	{ id = "inscribe46", name = "Scribe of 46", hint = "Inscribe again, and again, and again..." },
	{ id = "long_word", name = "Full Length", hint = "Forge a word as long as the real one." },
	{ id = "playtime46", name = "Devoted", hint = "Stay a while. A specific while." },
	{ id = "rebirth46", name = "Reborn 46", hint = "The Omega Egg waits for the patient." },
	{ id = "the_word", name = "THE WORD", hint = "Only one may ever find this." },
}
local secretById: { [string]: Secret } = {}
for _, secret in list do
	secretById[secret.id] = secret
end

return table.freeze({
	list = list,
	byId = secretById,
	RUNE_COUNT = 46,
	RUNES_IN_HUB = 6,
	RUNES_PER_WORLD = 5,
	RUNE_SEED = 46,
	RUNE_GEMS = 46,
	RUNE_REACH = 12,
	RESONANCE_MINUTE = 46,
	RESONANCE_LUCK = 1.46,
	LUCKY_SELL_COUNT = 46,
	LUCKY_SELL_MULTIPLIER = 4.6,
})
