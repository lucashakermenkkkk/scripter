--!nocheck
-- Integration: boots the real server (src/server/init.server) on the fake
-- engine and plays a full session: join, mine, sell, shop, hatch, equip,
-- fuse, forge (including the one-time unique word), skills, rebirth, runes,
-- rewards, codes, leave/rejoin persistence.
return function(t, Shim)
	local it, expect = t.it, t.expect
	local task = require("@lune/task")
	local Engine = require("../lib/Engine")
	local roblox = Shim.roblox
	local process_env_verbose = require("@lune/process").env.VERBOSE == "1"

	Engine.boot(Shim)

	local function system(name)
		return Shim.require(`src/server/Systems/{name}.luau`)
	end
	local DataService = system("DataService")
	local WorldService = system("WorldService")
	local EventService = system("EventService")
	local StatsService = system("StatsService")
	local WordForge = Shim.require("src/shared/Config/WordForge.luau")
	local Pets = Shim.require("src/shared/Config/Pets.luau")
	local Secrets = Shim.require("src/shared/Config/Secrets.luau")
	local Formulas = Shim.require("src/shared/Util/Formulas.luau")

	local alice

	local function failures()
		local list = {}
		for _, line in Engine.warnings do
			if string.find(line, "failed", 1, true) or string.find(line, "error", 1, true) then
				table.insert(list, line)
			end
		end
		return list
	end

	local function profile(player)
		return DataService.get(player)
	end

	local function nearestNode(player)
		local zone = WorldService.zone(player)
		local folder = WorldService.anchors().folder:FindFirstChild(zone)
		local nodes = folder and folder:FindFirstChild("Nodes")
		local root = Engine.root(player)
		local best, bestDistance = nil, math.huge
		for _, model in nodes:GetChildren() do
			local main = model.PrimaryPart
			local d = (main.CFrame.Position - root.CFrame.Position).Magnitude
			if d < bestDistance then
				best, bestDistance = model, d
			end
		end
		return best
	end

	it("boots every system without errors", function()
		task.wait(0.2)
		local errs = failures()
		if #errs > 0 then
			error(table.concat(errs, "\n"))
		end
		expect(WorldService.anchors() ~= nil).toBeTruthy()
	end)

	it("loads a new player, spawns them on Pixel Meadows", function()
		alice = Engine.addPlayer(4601, "Alice")
		expect(Engine.waitFor(function()
			return profile(alice) ~= nil
		end, 3)).toBeTruthy()
		expect(Engine.waitFor(function()
			return alice:GetAttribute("Zone") == "meadow"
		end, 3)).toBeTruthy()
		expect(alice:FindFirstChild("leaderstats") ~= nil).toBeTruthy()
		local sawFull = false
		for _, entry in Engine.clientLog do
			if entry.name == "Data" and entry.player == alice and entry.args[1] == "full" then
				sawFull = true
			end
		end
		expect(sawFull).toBeTruthy()
	end)

	it("mines a node until it breaks and fills the bag", function()
		local model = nearestNode(alice)
		expect(model ~= nil).toBeTruthy()
		Engine.moveTo(alice, model.PrimaryPart.CFrame.Position + roblox.Vector3.new(4, 0, 0))
		local id = model:GetAttribute("NodeId")
		local before = profile(alice).oreCount
		for _ = 1, 400 do
			if model.Parent == nil then
				break
			end
			Engine.fire(alice, "MineHit", id)
			task.wait(0.05)
		end
		expect(model.Parent == nil).toBeTruthy()
		expect(profile(alice).oreCount).toBeGreaterThan(before)
		expect(Engine.lastClient("OreMined", alice) ~= nil).toBeTruthy()
		expect(profile(alice).tutorial).toBe(2)
	end)

	it("rejects hits from far away and malformed ids", function()
		local model = nearestNode(alice)
		local id = model:GetAttribute("NodeId")
		local hp = model:GetAttribute("HP")
		Engine.moveTo(alice, model.PrimaryPart.CFrame.Position + roblox.Vector3.new(200, 0, 0))
		Engine.fire(alice, "MineHit", id)
		Engine.fire(alice, "MineHit", "lol")
		Engine.fire(alice, "MineHit", 0 / 0)
		Engine.fire(alice, "MineHit", { 1 })
		expect(model:GetAttribute("HP")).toBe(hp)
	end)

	it("sells on the pad, not from afar", function()
		Engine.fire(alice, "Sell")
		expect(profile(alice).coins).toBe(0)
		local pad = WorldService.anchors().sellPads[1]
		for _, candidate in WorldService.anchors().sellPads do
			if candidate:GetAttribute("Zone") == "meadow" then
				pad = candidate
			end
		end
		Engine.moveTo(alice, pad.CFrame.Position)
		task.wait(0.8)
		Engine.fire(alice, "Sell")
		expect(profile(alice).coins).toBeGreaterThan(0)
		expect(profile(alice).oreCount).toBe(0)
		expect(profile(alice).tutorial).toBe(3)
	end)

	it("sells tools for coins, only from unlocked worlds", function()
		Engine.fire(alice, "BuyPickaxe", 3)
		expect(profile(alice).pickaxe).toBe(1)
		Engine.fire(alice, "AdminCommand", "coins", 1e7)
		Engine.fire(alice, "BuyPickaxe", 6) -- Dusty Dunes is still locked
		expect(profile(alice).pickaxe).toBe(1)
		Engine.fire(alice, "BuyPickaxe", 2)
		Engine.fire(alice, "BuyBackpack", 2)
		expect(profile(alice).pickaxe).toBe(2)
		expect(profile(alice).backpack).toBe(2)
		expect(profile(alice).tutorial).toBe(5)
		task.wait(0.4)
		expect(StatsService.get(alice).damage).toBeGreaterThan(1)
	end)

	it("hatches an egg at the stand and equips the best pet", function()
		local ok, message = Engine.invoke(alice, "HatchEgg", "meadow_egg", 1)
		expect(ok).toBe(false) -- too far
		Engine.moveTo(alice, WorldService.anchors().eggs.meadow_egg)
		local ok2, results = Engine.invoke(alice, "HatchEgg", "meadow_egg", 1)
		expect(ok2).toBe(true)
		expect(#results).toBe(1)
		expect(#profile(alice).pets).toBe(1)
		-- the hatched pet is equipped straight away (free slot)
		expect(#profile(alice).equipped).toBe(1)
		expect(profile(alice).equipped[1]).toBe(results[1].uid)
		-- ...so the tutorial must not ask to equip it
		expect(profile(alice).tutorial).toBe(7)
		local ok3 = Engine.invoke(alice, "HatchEgg", "meadow_egg", 3)
		expect(ok3).toBe(false) -- no Triple Hatch pass
		local ok4 = Engine.invoke(alice, "HatchEgg", "omega_egg", 1)
		expect(ok4).toBe(false) -- wrong place + rebirth gate
		Engine.fire(alice, "EquipBest")
		expect(#profile(alice).equipped).toBe(1)
		expect(alice:GetAttribute("EquippedPets") ~= nil).toBeTruthy()
		expect(profile(alice).tutorial).toBe(7)
		task.wait(0.4)
		expect(StatsService.get(alice).petBoost).toBeGreaterThan(0)
	end)

	it("fuses five identical pets into a golden one", function()
		-- the hatch test above may already have rolled a fox: count it so the
		-- result does not depend on that roll
		local before = 0
		for _, pet in profile(alice).pets do
			if pet.petId == "fox" and pet.tier == 0 then
				before += 1
			end
		end
		for _ = 1, 5 do
			Engine.fire(alice, "AdminCommand", "pet", "fox")
		end
		local foxUid
		for _, pet in profile(alice).pets do
			if pet.petId == "fox" then
				foxUid = pet.uid
			end
		end
		Engine.fire(alice, "FusePets", foxUid)
		local golden, normals = 0, 0
		for _, pet in profile(alice).pets do
			if pet.petId == "fox" then
				if pet.tier == 1 then
					golden += 1
				else
					normals += 1
				end
			end
		end
		expect(golden).toBe(1)
		expect(normals).toBe(before)
	end)

	it("keeps Huge pets locked, big when fused, and replicates their size", function()
		task.wait(2)
		Engine.fire(alice, "AdminCommand", "pet", "owl", 0, 7, 2)
		local huge
		for _, pet in profile(alice).pets do
			if pet.petId == "owl" and pet.size == 2 then
				huge = pet
			end
		end
		expect(huge ~= nil).toBeTruthy()
		expect(huge.locked).toBe(true)
		local count = #profile(alice).pets
		Engine.fire(alice, "DeletePet", huge.uid)
		expect(#profile(alice).pets).toBe(count)
		Engine.fire(alice, "EquipBest")
		expect(string.find(alice:GetAttribute("EquippedPets"), '["owl",0,7,2]', 1, true) ~= nil).toBeTruthy()
		for _ = 1, 4 do
			Engine.fire(alice, "AdminCommand", "pet", "owl", 0, 7, 0)
			task.wait(0.3)
		end
		Engine.fire(alice, "FusePets", huge.uid)
		local golden
		for _, pet in profile(alice).pets do
			if pet.petId == "owl" and pet.tier == 1 then
				golden = pet
			end
		end
		expect(golden ~= nil).toBeTruthy()
		expect(golden.size).toBe(2)
	end)

	it("unlocks the next world and travels through the hub", function()
		Engine.fire(alice, "UnlockWorld", "frost")
		expect(profile(alice).worlds.frost).toBe(nil) -- needs canyon first + rebirth
		Engine.fire(alice, "UnlockWorld", "canyon")
		expect(profile(alice).worlds.canyon).toBe(true)
		expect(alice:GetAttribute("Zone")).toBe("canyon")
		expect(profile(alice).tutorial).toBe(8)
		Engine.fire(alice, "Travel", "apeiron")
		expect(alice:GetAttribute("Zone")).toBe("canyon")
		task.wait(1.1)
		Engine.fire(alice, "Travel", "hub")
		expect(alice:GetAttribute("Zone")).toBe("hub")
	end)

	it("inscribes a near-miss word on a pet at the Word Forge", function()
		local pet = profile(alice).pets[1]
		local typo = "pneumoultramicroscopicossilicovulcanoconiotico" -- o instead of ó
		Engine.fire(alice, "AdminCommand", "letters", typo)
		local far = Engine.invoke(alice, "Inscribe", pet.uid, typo)
		expect(far.ok).toBe(false) -- not at the forge
		Engine.moveTo(alice, WorldService.anchors().forge)
		local result = Engine.invoke(alice, "Inscribe", pet.uid, typo)
		if not result.ok then
			error(result.message)
		end
		local expected = Formulas.forgedLevel(Formulas.closeness(typo), 0)
		expect(result.level >= expected).toBeTruthy()
		expect(pet.level).toBe(result.level)
		expect(profile(alice).bestForged).toBe(result.level)
		task.wait(2.1) -- Inscribe is rate limited
		local again = Engine.invoke(alice, "Inscribe", pet.uid, "zzz")
		expect(again.ok).toBe(false)
	end)

	it("grants the unique pet to the FIRST exact word only", function()
		local bob = Engine.addPlayer(4602, "Bob")
		expect(Engine.waitFor(function()
			return profile(bob) ~= nil and bob:GetAttribute("Zone") ~= nil
		end, 3)).toBeTruthy()
		-- Alice wins with the English spelling, Bob arrives late with the other
		Engine.fire(alice, "AdminCommand", "letters", WordForge.TARGET_ENGLISH)
		task.wait(2.1)
		local pet = profile(alice).pets[2]
		local result = Engine.invoke(alice, "Inscribe", pet.uid, string.upper(WordForge.TARGET_ENGLISH))
		expect(result.ok).toBe(true)
		expect(result.unique).toBe(true)
		local found = nil
		for _, p in profile(alice).pets do
			if p.petId == Pets.UNIQUE_PET then
				found = p
			end
		end
		expect(found ~= nil).toBeTruthy()
		expect(found.level).toBe(46)
		expect(found.soulbound).toBe(true)
		expect(EventService.state().uniqueOwner).toBe("Alice")
		expect(#Engine.published).toBeGreaterThan(0)
		task.wait(0.5)
		expect(StatsService.get(alice).omni).toBe(1e46)

		-- Bob types the same word later: no unique pet, level 45 instead
		Engine.fire(bob, "AdminCommand", "pet", "bunny")
		Engine.fire(bob, "AdminCommand", "letters", WordForge.TARGET)
		Engine.fire(bob, "Travel", "hub")
		Engine.moveTo(bob, WorldService.anchors().forge)
		local bobPet = profile(bob).pets[1]
		local second = Engine.invoke(bob, "Inscribe", bobPet.uid, WordForge.TARGET)
		expect(second.ok).toBe(true)
		expect(second.unique).toBe(false)
		expect(second.level).toBe(WordForge.MAX_FORGED_LEVEL)
		for _, p in profile(bob).pets do
			expect(p.petId ~= Pets.UNIQUE_PET).toBeTruthy()
		end

		-- the unique pet can never be deleted or fused
		Engine.fire(alice, "DeletePet", found.uid)
		Engine.fire(alice, "FusePets", found.uid)
		Engine.fire(alice, "LockPet", found.uid, false)
		local still = false
		for _, p in profile(alice).pets do
			if p.uid == found.uid then
				still = p.locked
			end
		end
		expect(still).toBe(true)
		Engine.removePlayer(bob)
	end)

	it("spends rebirth points on the skill tree and rebirths", function()
		Engine.fire(alice, "UpgradeSkill", "sharp")
		expect(profile(alice).skills.sharp).toBe(nil) -- no points yet
		local cost = Formulas.rebirthCost(0)
		Engine.fire(alice, "AdminCommand", "coins", cost)
		local gems = profile(alice).gems
		Engine.fire(alice, "Rebirth")
		expect(profile(alice).rebirths).toBe(1)
		expect(profile(alice).coins).toBe(0)
		expect(profile(alice).pickaxe).toBe(1)
		expect(profile(alice).gems).toBeGreaterThan(gems)
		Engine.fire(alice, "UpgradeSkill", "sharp")
		expect(profile(alice).skills.sharp).toBe(1)
	end)

	it("reads a hidden rune and pays the secret", function()
		local prompt
		for _, d in WorldService.anchors().folder:GetDescendants() do
			if d:IsA("ProximityPrompt") and d:GetAttribute("Action") == "Rune" then
				if d.Parent:GetAttribute("Zone") == "hub" then
					prompt = d
					break
				end
			end
		end
		expect(prompt ~= nil).toBeTruthy()
		local gems = profile(alice).gems
		prompt.Triggered:Fire(alice) -- too far: ignored
		task.wait(0.6) -- per-player prompt cooldown
		expect(next(profile(alice).runes) == nil).toBeTruthy()
		Engine.moveTo(alice, prompt.Parent.CFrame.Position)
		prompt.Triggered:Fire(alice)
		task.wait(0.1)
		local count = 0
		for _ in profile(alice).runes do
			count += 1
		end
		expect(count).toBe(1)
		expect(profile(alice).secrets.first_rune).toBe(true)
		expect(profile(alice).gems).toBe(gems + Secrets.RUNE_GEMS * 2)
	end)

	it("sells exactly 46 ores for x4.6 and finds the secret", function()
		local p = profile(alice)
		p.ores = { stone = 46 }
		p.oreCount = 46
		local pad
		for _, candidate in WorldService.anchors().sellPads do
			if candidate:GetAttribute("Zone") == "meadow" then
				pad = candidate
			end
		end
		Engine.fire(alice, "Travel", "meadow")
		Engine.moveTo(alice, pad.CFrame.Position)
		task.wait(0.8)
		Engine.fire(alice, "Sell")
		local sold = Engine.lastClient("Sold", alice)
		expect(sold[2]).toBe(46)
		expect(sold[3]).toBe(true)
		task.wait(0.1)
		expect(profile(alice).secrets.lucky_sell).toBe(true)
	end)

	it("claims daily rewards and redeems codes once", function()
		local gems = profile(alice).gems
		Engine.fire(alice, "ClaimDaily")
		expect(profile(alice).gems).toBe(gems + 25)
		Engine.fire(alice, "ClaimDaily")
		expect(profile(alice).gems).toBe(gems + 25)
		local ok = Engine.invoke(alice, "RedeemCode", "release")
		local ok2, why = Engine.invoke(alice, "RedeemCode", "RELEASE")
		local ok3 = Engine.invoke(alice, "RedeemCode", "nope")
		expect(ok).toBe(true)
		expect(ok2).toBe(false)
		expect(why).toBe("Already redeemed")
		expect(ok3).toBe(false)
	end)

	it("flags VIP owners for the chat tag (Studio-simulated pass)", function()
		expect(alice:GetAttribute("VIP")).toBe(nil)
		StatsService.refresh(alice)
		local before = StatsService.get(alice).coinMultiplier
		Engine.fire(alice, "AdminCommand", "simulate", "vip")
		expect(alice:GetAttribute("VIP")).toBe(true)
		StatsService.refresh(alice)
		expect(StatsService.get(alice).coinMultiplier > before).toBe(true) -- +25% VIP coins
	end)

	it("keeps paid luck away from players with restricted paid random items", function()
		local Monetization = system("MonetizationService")
		local Shop = Shim.require("src/shared/Config/Shop.luau")
		Engine.paidRandomRestricted = true
		local kid = Engine.addPlayer(4699, "Kid")
		expect(Engine.waitFor(function()
			return profile(kid) ~= nil and kid:GetAttribute("PaidRandomAllowed") == false
		end, 3)).toBeTruthy()
		Engine.paidRandomRestricted = false
		expect(alice:GetAttribute("PaidRandomAllowed")).toBe(true)

		for _, key in { "luckyHatch", "serverLuck", "coinsSmall", "coinsLarge", "potionKit" } do
			local item = Shop.passByKey[key] or Shop.productByKey[key]
			expect(Monetization.allowed(kid, item)).toBe(false)
			expect(Monetization.allowed(alice, item)).toBe(true)
		end
		expect(Monetization.allowed(kid, Shop.passByKey.vip)).toBe(true)
		expect(Monetization.allowed(kid, Shop.productByKey.gems100)).toBe(true)

		-- the pass and somebody else's Server Luck do nothing for them
		local luckBefore = StatsService.get(kid).luck
		local aliceBefore = StatsService.get(alice).luck
		expect(Monetization.simulate(kid, "serverLuck")).toBe(false)
		Monetization.simulate(kid, "luckyHatch")
		expect(Monetization.simulate(alice, "serverLuck")).toBe(true)
		task.wait(0.4)
		expect(StatsService.get(kid).luck).toBe(luckBefore)
		expect(StatsService.get(alice).luck).toBe(aliceBefore * 2)

		-- no luck potion for gems, other potions still sell
		profile(kid).gems = 1000
		Engine.fire(kid, "BuyPotion", "luck2x")
		expect(profile(kid).gems).toBe(1000)
		Engine.fire(kid, "BuyPotion", "power2x")
		expect(profile(kid).gems).toBe(1000 - Shop.potionById.power2x.gemPrice)
		Engine.removePlayer(kid)
	end)

	it("spawns everyone on the shared R15 rig at R6 height and respawns the dead", function()
		local body = Engine.avatarRules.AvatarRules.AvatarBodyRules
		expect(body.AvatarType).toBe(roblox.Enum.GameAvatarType.R15)
		expect(body.CustomWorldHeight).toBe(roblox.NumberRange.new(5, 5))
		local animation = Engine.avatarRules.AvatarRules.AvatarAnimationRules
		expect(animation.AnimationPacksMode).toBe(roblox.Enum.AvatarSettingsAnimationPacksMode.StandardR15)
		local players = Engine.dataModel:GetService("Players")
		expect(players.CharacterAutoLoads).toBe(false)
		players.RespawnTime = 0.1
		local old = alice.Character
		old:FindFirstChildOfClass("Humanoid").Health = 0
		expect(Engine.waitFor(function()
			return alice.Character ~= old
		end, 3)).toBeTruthy()
	end)

	it("puts every pickaxe tier in the player's hand", function()
		local Tools = Shim.require("src/shared/Config/Tools.luau")
		local owned = profile(alice).pickaxe
		for tier = 1, #Tools.pickaxes do
			profile(alice).pickaxe = tier
			system("ToolService").sync(alice)
			local held = {}
			for _, child in alice.Character:GetChildren() do
				if child:IsA("Tool") then
					table.insert(held, child)
				end
			end
			expect(#held).toBe(1)
			expect(held[1]:GetAttribute("Tier")).toBe(tier)
			expect(held[1]:FindFirstChild("Handle") ~= nil).toBeTruthy()
		end
		profile(alice).pickaxe = owned
	end)

	it("schedules events and gives every one its own sky", function()
		expect(EventService.state().nextEventAt).toBeGreaterThan(os.time() - 1)
		local Rewards = Shim.require("src/shared/Config/Rewards.luau")
		for _, event in Rewards.events do
			for _, key in { "clockTime", "fog", "sky", "tint", "ambient", "atmosphereDensity" } do
				expect(event.mood[key] ~= nil).toBeTruthy()
			end
		end
	end)

	it("saves on leave (serializable, lock released) and restores on rejoin", function()
		local coins = profile(alice).coins
		local pets = #profile(alice).pets
		Engine.removePlayer(alice)
		task.wait(0.2)
		local record = Engine.stores.PixelMines_Profiles_v1.data["u_4601"]
		expect(record ~= nil).toBeTruthy()
		expect(record.lock).toBe(nil)
		expect(record.data.coins).toBe(coins)
		local again = Engine.addPlayer(4601, "Alice")
		expect(Engine.waitFor(function()
			return profile(again) ~= nil
		end, 3)).toBeTruthy()
		expect(#profile(again).pets).toBe(pets)
		expect(profile(again).rebirths).toBe(1)
		Engine.removePlayer(again)
	end)

	it("finished without server errors", function()
		task.wait(0.3)
		local errs = failures()
		for _, line in Shim.errors do
			table.insert(errs, "[thread] " .. line)
		end
		Engine.stop()
		if process_env_verbose then
			for _, line in Engine.warnings do
				print("    [warn]", line)
			end
		end
		if #errs > 0 then
			error(table.concat(errs, "\n"))
		end
	end)
end
