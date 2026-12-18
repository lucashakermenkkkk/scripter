--!strict
-- The secrets of 46. (Yes, they are readable from the client — dataminers are
-- part of the fun. The server still enforces every one of them.)
--   * the target word has 46 letters and there are 46 rarity levels
--   * 46 hidden runes: 6 in the hub + 5 on every island
--   * minute :46 of every hour resonates (+1 forged level, x1.46 egg luck)
--   * selling exactly 46 ores pays x4.6
--   * rebirth 46 opens the Omega Egg, the Apeiron Rift and the Forty-Six skill
--   * the unique pet multiplies every stat by 10^46

return table.freeze({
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
