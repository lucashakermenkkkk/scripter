--!nocheck
-- Integration: boots the real client (src/client/init.client) for a player
-- on top of the real server, then drives the UI like a player would: open
-- every screen, buy through the shop, hatch from the egg stand, equip from
-- the pet inventory, inscribe at the Word Forge, toggle settings and replay
-- every visual effect. Instance property names are validated by Lune's
-- reflection database and every thread error is captured.
return function(t, Shim)
	local it, expect = t.it, t.expect
	local task = require("@lune/task")
	local Engine = require("../lib/Engine")
	local roblox = Shim.roblox

	Engine.boot(Shim)

	local Worlds = Shim.require("src/shared/Config/Worlds.luau")
	local Eggs = Shim.require("src/shared/Config/Eggs.luau")
	local DataService = Shim.require("src/server/Systems/DataService.luau")
	local WorldService = Shim.require("src/server/Systems/WorldService.luau")

	local player, gui, State, Windows
	local errorsBefore = #Shim.errors
	local warningsBefore = #Engine.warnings

	local function profile()
		return DataService.get(player)
	end

	local function newWarnings()
		local list = {}
		for i = warningsBefore + 1, #Engine.warnings do
			table.insert(list, Engine.warnings[i])
		end
		return list
	end

	it("boots the client and receives the first snapshot", function()
		player = Engine.addPlayer(9001, "Pixel", function(p)
			gui = Engine.bootClient(p)
			-- scenes hide the HUD the tests below click on; they get their own test
			Shim.require("src/client/Controllers/CutsceneController.luau").enabled = false
		end)
		State = Shim.require("src/client/State.luau")
		Windows = Shim.require("src/client/UI/Windows.luau")
		expect(Engine.waitFor(function()
			return State.profile ~= nil and State.stats ~= nil
		end, 4)).toBeTruthy()
		for _, name in { "HUD", "Menus", "Notifications", "Effects", "Tutorial", "ZoneTitle" } do
			expect(gui:FindFirstChild(name) ~= nil).toBeTruthy()
		end
		local menu = gui.HUD.Root.Menu
		expect(#menu:GetChildren() >= 11).toBeTruthy()
	end)

	it("opens every screen without build errors", function()
		local eggId = Eggs.list[1].id
		local screens = {
			{ "Shop", "pickaxe" },
			{ "Shop", "backpack" },
			{ "Pets" },
			{ "Egg", eggId },
			{ "Forge" },
			{ "Skills" },
			{ "Rebirth" },
			{ "Quests" },
			{ "Rewards" },
			{ "Rewards", "gifts" },
			{ "Rewards", "codes" },
			{ "Worlds", "canyon" },
			{ "Secrets" },
			{ "Store", "vip" },
			{ "Settings" },
			{ "Admin" },
		}
		for _, args in screens do
			Windows.open(table.unpack(args))
			task.wait(0.03)
			expect(Windows.current()).toBe(args[1])
			local frame = gui.Menus.Holder:FindFirstChild(args[1])
			expect(frame ~= nil).toBeTruthy()
		end
		Windows.close()
		expect(Windows.current()).toBe(nil)
		local list = newWarnings()
		if #list > 0 then
			error(table.concat(list, "\n"))
		end
	end)

	it("uses the admin panel and the shop through real buttons", function()
		Windows.open("Admin")
		Engine.click(Engine.findButton(gui.Menus, "%+1M coins"))
		expect(Engine.waitFor(function()
			return State.profile.coins >= 1_000_000
		end, 2)).toBeTruthy()

		Windows.open("Shop", "pickaxe")
		task.wait(0.05)
		local buy = Engine.findButton(gui.Menus, "^%$ 50$") -- the second pickaxe
		expect(buy ~= nil).toBeTruthy()
		Engine.click(buy)
		expect(Engine.waitFor(function()
			return profile().pickaxe == 2 and State.profile.pickaxe == 2
		end, 2)).toBeTruthy()
		Windows.close()
	end)

	it("hatches from the egg screen and shows the reveal", function()
		local world = Worlds.byId[WorldService.zone(player)] or Worlds.list[1]
		local eggId = world.eggId
		Engine.moveTo(player, WorldService.anchors().eggs[eggId])
		task.wait(0.6)
		Windows.open("Egg", eggId)
		local pets = #profile().pets
		Engine.click(Engine.findButton(gui.Menus, "HATCH x1"))
		expect(Engine.waitFor(function()
			return #profile().pets == pets + 1
		end, 3)).toBeTruthy()
		expect(Engine.waitFor(function()
			return gui:FindFirstChild("Reveal") ~= nil
		end, 2)).toBeTruthy()
		Windows.close()
	end)

	it("equips from the pet inventory and spawns a follower", function()
		Windows.open("Pets")
		task.wait(0.05)
		local card
		for _, d in gui.Menus.Holder.Pets:GetDescendants() do
			if d:IsA("TextButton") and d.Text == "" and not d:FindFirstChild("Face") then
				card = d
				break
			end
		end
		expect(card ~= nil).toBeTruthy()
		Engine.click(card)
		-- a freshly hatched pet is already equipped (free slot): then the
		-- card offers UNEQUIP instead
		local equip = Engine.findButton(gui.Menus, "^EQUIP$")
		if equip then
			Engine.click(equip)
		else
			expect(Engine.findButton(gui.Menus, "^UNEQUIP$") ~= nil).toBeTruthy()
		end
		expect(Engine.waitFor(function()
			return #profile().equipped >= 1
		end, 2)).toBeTruthy()
		-- followers are culled beyond 220 studs from the camera, and earlier
		-- tests teleport the player while the fake camera stays put: bring the
		-- camera to the character first
		local workspace = Engine.dataModel:GetService("Workspace")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and workspace.CurrentCamera then
			workspace.CurrentCamera.CFrame = root.CFrame * roblox.CFrame.new(0, 6, 14)
		end
		Engine.changed(player, "EquippedPets", true)
		expect(Engine.waitFor(function()
			local folder = workspace:FindFirstChild("ClientPets")
			return folder ~= nil and #folder:GetChildren() >= 1
		end, 2)).toBeTruthy()
		Windows.close()
	end)

	it("previews and inscribes a near-miss word at the forge", function()
		local word = "pneumoultramicroscopicossilicovulcanoconiotico" -- no accent: 45/46
		Engine.fire(player, "AdminCommand", "letters", word)
		Engine.fire(player, "Travel", Worlds.HUB_ID)
		task.wait(0.6)
		Engine.moveTo(player, WorldService.anchors().forge)
		task.wait(0.6)
		Windows.open("Forge")
		task.wait(0.05)
		local forge = gui.Menus.Holder:FindFirstChild("Forge")
		local input = forge:FindFirstChild("Word", true)
		input.Text = word
		Engine.changed(input, "Text")
		-- pick the first pet in the picker
		local row
		for _, d in forge:GetDescendants() do
			if d:IsA("TextButton") and d.Text == "" and not d:FindFirstChild("Face") then
				row = d
			end
		end
		expect(row ~= nil).toBeTruthy()
		Engine.click(row)
		local uid = State.profile.pets[1].uid
		Engine.click(Engine.findButton(forge, "INSCRIBE"))
		expect(Engine.waitFor(function()
			for _, pet in profile().pets do
				if pet.level >= 40 then
					return true
				end
			end
			return false
		end, 3)).toBeTruthy()
		expect(uid ~= nil).toBeTruthy()
		Windows.close()
	end)

	it("saves settings from the settings screen", function()
		Windows.open("Settings")
		task.wait(0.05)
		local on = Engine.findButton(gui.Menus, "^ON$")
		expect(on ~= nil).toBeTruthy()
		Engine.click(on)
		expect(Engine.waitFor(function()
			local s = profile().settings
			return s.music == false or s.sfx == false
		end, 2)).toBeTruthy()
		Windows.close()
	end)

	it("plays every effect, toast and announcement", function()
		local Net = Engine.Net
		local origin = roblox.Vector3.new(0, 5, 0)
		Net.event("Effect").OnClientEvent:Fire("Break", origin, "meteor")
		Net.event("Effect").OnClientEvent:Fire("Crit", origin)
		Net.event("Effect").OnClientEvent:Fire("Rebirth", 3)
		Net.event("Effect").OnClientEvent:Fire("Secret", "the_word")
		Net.event("Effect").OnClientEvent:Fire("Rune", 4, 12)
		Net.event("Effect").OnClientEvent:Fire("Teleport", "hub")
		Net.event("Effect").OnClientEvent:Fire("Purchase", "pickaxe", 2)
		Net.event("Effect").OnClientEvent:Fire("BagFull")
		Net.event("Effect").OnClientEvent:Fire("PromptPass", "autoMine")
		task.wait(0.05)
		expect(Windows.current()).toBe("Store")
		Net.event("Effect").OnClientEvent:Fire("PromptUnlock", "canyon")
		task.wait(0.05)
		expect(Windows.current()).toBe("Worlds")
		Windows.close()
		Net.event("OreMined").OnClientEvent:Fire("meteor", 0, 5, { "p", "ó" }, origin, 1000)
		Net.event("Sold").OnClientEvent:Fire(46_000, 46, true, false)
		Net.event("Sold").OnClientEvent:Fire(500, 10, false, true)
		Net.event("Announce").OnClientEvent:Fire("Pixel forged an APEIRON pet!", roblox.Color3.new(1, 1, 0))
		Net.event("Notify").OnClientEvent:Fire("Hello", "rare")
		Net.event("ServerState").OnClientEvent:Fire({
			event = "golden",
			eventEndsAt = os.time() + 60,
			serverLuckEndsAt = os.time() + 30,
			uniqueOwner = "Somebody",
		})
		task.wait(1.2)
		expect(gui.EventBanner.Root.EventBanner.Visible).toBe(true)
		-- any open window has to cover the banner
		expect(gui.EventBanner.DisplayOrder < gui.Menus.DisplayOrder).toBeTruthy()
	end)

	it("shows the next thing to save for once the tutorial is over", function()
		local Tools = Shim.require("src/shared/Config/Tools.luau")
		local p = profile()
		local DataService = Shim.require("src/server/Systems/DataService.luau")
		p.tutorial, p.coins = 8, 1
		for _, key in { "tutorial", "coins" } do
			DataService.markDirty(player, key)
		end
		local function text()
			local all = {}
			for _, d in gui.Tutorial.Root.Banner:GetDescendants() do
				if d:IsA("TextLabel") then
					table.insert(all, d.Text)
				end
			end
			return table.concat(all, " ")
		end
		local pick, bag = Tools.pickaxes[p.pickaxe + 1], Tools.backpacks[p.backpack + 1]
		local cheapest = if bag.price < pick.price then bag else pick
		expect(Engine.waitFor(function()
			return string.find(text(), "NEXT", 1, true) ~= nil
				and string.find(text(), cheapest.name, 1, true) ~= nil
		end, 2)).toBeTruthy()
		p.coins = 1e6
		DataService.markDirty(player, "coins")
		expect(Engine.waitFor(function()
			return string.find(text(), "BUY", 1, true) ~= nil
		end, 2)).toBeTruthy()
	end)

	it("plays every camera scene and always brings the HUD back", function()
		local Scenes = Shim.require("src/shared/Config/Scenes.luau")
		local Cutscene = Shim.require("src/client/Controllers/CutsceneController.luau")
		local Net = Shim.require("src/shared/Net.luau")
		Windows.close()
		Cutscene.speed = 40
		local zones = { "hub" }
		for _, world in Worlds.list do
			table.insert(zones, world.id)
		end
		for _, zone in zones do
			expect(#Scenes[zone] >= 2).toBeTruthy()
			gui.HUD.Enabled = true
			task.spawn(Cutscene.play, zone)
			expect(gui.HUD.Enabled).toBe(false)
			expect(gui:FindFirstChild("Cutscene") ~= nil).toBeTruthy()
			expect(Engine.waitFor(function()
				return not Cutscene.isActive()
			end, 3)).toBeTruthy()
			expect(gui.HUD.Enabled).toBe(true)
			expect(gui:FindFirstChild("Cutscene")).toBe(nil)
		end
		-- SKIP ends a slow scene at once
		Cutscene.speed = 0.1
		task.spawn(Cutscene.play, "meadow")
		task.wait(0.1)
		Engine.click(Engine.findButton(gui.Cutscene, "SKIP"))
		expect(Engine.waitFor(function()
			return not Cutscene.isActive()
		end, 1)).toBeTruthy()
		expect(gui.HUD.Enabled).toBe(true)
		-- the server remembers it, and ignores made-up zones
		Net.event("SceneSeen"):FireServer("canyon")
		Net.event("SceneSeen"):FireServer("nowhere")
		expect(Engine.waitFor(function()
			return profile().scenes.canyon == true
		end, 1)).toBeTruthy()
		expect(profile().scenes.nowhere).toBe(nil)
	end)

	it("leaves without client or server errors", function()
		Windows.close()
		Engine.stopClient()
		Engine.removePlayer(player)
		task.wait(0.2)
		local errors = {}
		for i = errorsBefore + 1, #Shim.errors do
			table.insert(errors, Shim.errors[i])
		end
		for _, line in newWarnings() do
			if string.find(line, "failed", 1, true) or string.find(line, "error", 1, true) then
				table.insert(errors, line)
			end
		end
		if #errors > 0 then
			error(table.concat(errors, "\n"))
		end
	end)
end
