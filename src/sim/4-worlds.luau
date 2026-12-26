-- ================================================================ готові заготовки для завдань

-- кожному гравцеві таблиця лідерів з указаними числами
function World.stats(list)
	game.Players.PlayerAdded:Connect(function(player)
		local ls = World.new("Folder", { Name = "leaderstats" }, player)
		for _, s in list do World.new("IntValue", { Name = s[1], Value = s[2] }, ls) end
	end)
end

function World.coin(x, y, z, parent)
	return World.part("Coin", x, y, z, 0.4, 2.4, 2.4, Color3.fromRGB(245, 205, 48), { Shape = Enum.PartType.Cylinder, Parent = parent, CanCollide = false })
end

-- монети, які вже вміють зараховуватися (для уроків, де це не головне)
function World.coinField(n)
	local f = World.new("Folder", { Name = "Coins" }, workspace)
	for i = 1, n or 6 do
		local coin = World.coin((i - (n or 6) / 2) * 5 - 2.5, 2.2, 6 - i % 2 * 6, f)
		coin.Touched:Connect(function(hit)
			local player = game.Players:GetPlayerFromCharacter(hit.Parent)
			if player then
				coin:Destroy()
				player.leaderstats.Coins.Value += 1
			end
		end)
	end
end

function World.hud(items)
	local gui = World.new("ScreenGui", { Name = "Hud", ResetOnSpawn = false }, game.StarterGui)
	for _, it in items or {} do World.new(it[1], it[2], gui) end
	return gui
end

-- смуга перешкод: старт, лава, три контрольні точки, фініш
function World.obby()
	local red, grey = Color3.fromRGB(196, 40, 28), Color3.fromRGB(120, 126, 138)
	local course = World.new("Folder", { Name = "Obby" }, workspace)
	local checks = World.new("Folder", { Name = "Checkpoints" }, workspace)
	local lava = World.new("Folder", { Name = "Lava" }, workspace)
	local function block(name, x, y, z, sx, sy, sz, c, props)
		props = props or {}
		props.Parent = props.Parent or course
		return World.part(name, x, y, z, sx, sy, sz, c, props)
	end
	local function check(n, x, y, z) block(tostring(n), x, y, z, 8, 1, 8, Color3.fromRGB(75, 151, 75), { Parent = checks }) end
	block("Step", 0, 1, 10, 6, 2, 4, grey)
	block("Step", 0, 2, 3, 6, 4, 4, grey)
	block("Step", 0, 3, -4, 6, 6, 4, grey)
	check(1, 0, 6, -13)
	block("Beam", 0, 6, -23, 3, 1, 10, grey)
	block("LavaBlock", 0, 6.8, -23, 3, 0.7, 1.2, red, { Parent = lava, Material = "Neon" })
	check(2, 0, 6, -33)
	block("Jump", 9, 7, -35, 4, 1, 4, grey)
	block("Jump", 17, 8, -33, 4, 1, 4, grey)
	check(3, 27, 9, -33)
	block("Beam", 27, 9, -20, 4, 1, 16, grey)
	block("LavaBlock", 27, 9.8, -23, 4, 0.7, 1.2, red, { Parent = lava, Material = "Neon" })
	block("LavaBlock", 27, 9.8, -16, 4, 0.7, 1.2, red, { Parent = lava, Material = "Neon" })
	World.part("Finish", 27, 9, -8, 8, 1, 8, Color3.fromRGB(245, 205, 48), { Material = "Neon" })
	World.part("LavaFloor", 10, 0.1, -20, 70, 0.4, 46, red, { Parent = lava, Material = "Neon" })
end
