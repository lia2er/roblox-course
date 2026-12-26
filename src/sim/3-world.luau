-- ================================================================ фізика (спрощена: усе — прямокутні коробки)

local function box(r)
	local b = r.bb
	if not b then
		local c, s = view(r, "CFrame"), view(r, "Size")
		local hx = (abs(c.a) * s.x + abs(c.b) * s.y + abs(c.c) * s.z) / 2
		local hy = (abs(c.d) * s.x + abs(c.e) * s.y + abs(c.f) * s.z) / 2
		local hz = (abs(c.g) * s.x + abs(c.h) * s.y + abs(c.i) * s.z) / 2
		b = { c.x - hx, c.y - hy, c.z - hz, c.x + hx, c.y + hy, c.z + hz }
		r.bb = b
	end
	return b
end

local solids = {} -- усе у світі, крім тіл персонажів
local function refreshWorld()
	if not worldDirty then return end
	worldDirty = false
	solids = {}
	for r in world do if not r.charOf then table.insert(solids, r) end end
	table.sort(solids, function(a, b) return a.id < b.id end)
end

-- найвища опора під коробкою між висотами from та to
local function support(x1, z1, x2, z2, from, to, skip)
	local best, top = nil, -math.huge
	for _, s in solids do
		if s ~= skip and not s.gone and view(s, "CanCollide") then
			local b = box(s)
			if b[4] > x1 and b[1] < x2 and b[6] > z1 and b[3] < z2 and b[5] <= from + 0.02 and b[5] >= to and b[5] > top then best, top = s, b[5] end
		end
	end
	return best, top
end
local function blocker(x1, y1, z1, x2, y2, z2, skip)
	for _, s in solids do
		if s ~= skip and not s.gone and view(s, "CanCollide") then
			local b = box(s)
			if b[4] > x1 and b[1] < x2 and b[5] > y1 and b[2] < y2 and b[6] > z1 and b[3] < z2 then return s, b end
		end
	end
	return nil
end

local function setCf(r, c) -- рух від фізики не викликає сигналів зміни властивостей
	r.p.CFrame = c
	r.bb = nil
	dirtyParts[r] = true
end

local function stepLoose(dt)
	local g, floorY = workspace_.p.Gravity, workspace_.p.FallenPartsDestroyHeight
	for _, r in table.clone(solids) do
		if view(r, "Anchored") or r.destroyed or r.asleep == worldVersion then continue end
		local c = r.p.CFrame
		local b = box(r)
		local h = (b[5] - b[2]) / 2
		r.vy = math.max((r.vy or 0) - g * dt, -150)
		local vx, vz = r.vx or 0, r.vz or 0
		local x, y, z = c.x, c.y, c.z
		if vx ~= 0 or vz ~= 0 then
			local nx, nz = vx * dt, vz * dt
			if view(r, "CanCollide") and blocker(b[1] + nx, b[2] + 0.05, b[3] + nz, b[4] + nx, b[5], b[6] + nz, r) then vx, vz = 0, 0 else x += nx z += nz end
		end
		local ny = y + r.vy * dt
		local rest = false
		if view(r, "CanCollide") and r.vy <= 0 then
			local s, top = support(b[1], b[3], b[4], b[6], b[2], ny - h, r)
			if s then
				ny = top + h
				r.vy = 0
				rest = true
				local k = math.max(0, 1 - 6 * dt)
				vx *= k
				vz *= k
				if abs(vx) + abs(vz) < 0.05 then vx, vz = 0, 0 end
			end
		end
		r.vx, r.vz = vx, vz
		if x ~= c.x or ny ~= c.y or z ~= c.z then setCf(r, cf(x, ny, z, c.a, c.b, c.c, c.d, c.e, c.f, c.g, c.h, c.i)) end
		if rest and vx == 0 and vz == 0 then r.asleep = worldVersion end
		if ny < floorY then
			local prev = ctx
			ctx = "server"
			destroy(r)
			ctx = prev
		end
	end
end

-- ================================================================ персонажі

local LIMBS = { -- назва, розмір, зсув від центру тіла, точка підвісу, колір
	{ "Head", v3(1.2, 1.2, 1.2), 0, 1.6, 0, rgb(245, 205, 48) },
	{ "Torso", v3(2, 2, 1), 0, 0, 0, rgb(13, 105, 172) },
	{ "Left Arm", v3(1, 2, 1), -1.5, 0, 1, rgb(245, 205, 48) },
	{ "Right Arm", v3(1, 2, 1), 1.5, 0, -1, rgb(245, 205, 48) },
	{ "Left Leg", v3(1, 2, 1), -0.5, -2, -1, rgb(75, 151, 75) },
	{ "Right Leg", v3(1, 2, 1), 0.5, -2, 1, rgb(75, 151, 75) },
}
local bodies = {} -- запис гравця -> стан тіла
local controls = { x = 0, z = 0, jump = false }

local function spawnPoint(plr)
	local s = plr.p.RespawnLocation and D[plr.p.RespawnLocation]
	if not (s and s.inWorld) then
		s = nil
		for _, r in solids do if r.class.name == "SpawnLocation" and r.p.Enabled then s = r break end end
	end
	if not s then return cfpos(0, 3, 0) end
	local c = view(s, "CFrame")
	return cf(c.x, box(s)[5] + 3, c.z, c.a, c.b, c.c, c.d, c.e, c.f, c.g, c.h, c.i)
end

local function pose(b, yaw, dt, moving)
	local root = b.root
	local c = root.p.CFrame
	b.phase = if moving then b.phase + dt * 11 else b.phase * math.max(0, 1 - 12 * dt)
	local swing = if b.grounded then sin(b.phase) * 0.75 else 0
	for i, L in LIMBS do
		local limb = b.limbs[i]
		if limb.destroyed then continue end
		local o
		if L[5] == 0 then o = cfpos(L[3], L[4], 0)
		else
			local a = if not b.grounded and i <= 4 then 2.8 else swing * L[5]
			o = cfmul(cfmul(cfpos(L[3], L[4] + 1, 0), rx(a)), cfpos(0, -1, 0))
		end
		setCf(limb, cfmul(c, o))
	end
end

local loadCharacter
local function die(plr, b)
	b.dead = true
	for _, limb in b.limbs do
		if limb.destroyed then continue end
		limb.charOf = nil
		limb.vx, limb.vy, limb.vz = math.random(-6, 6), math.random(15, 30), math.random(-6, 6)
	end
	worldDirty = true
	if players_.p.CharacterAutoLoads then
		at(now + players_.p.RespawnTime, function() if plr.parent and bodies[plr] == b then loadCharacter(plr) end end, "server")
	end
end

local function resetGui(plr)
	local pg = plr.gui
	for _, g in table.clone(pg.children) do if g.fromStarter and g.p.ResetOnSpawn then destroy(g) end end
	for _, g in services.StarterGui.children do
		if g.class.is.ScreenGui and not (g.p.ResetOnSpawn == false and childNamed(pg, g.p.Name)) then
			local n = clone(g, {})
			n.fromStarter = true
			setParent(n, pg)
		end
	end
end

function loadCharacter(plr)
	local prev = ctx
	ctx = "server"
	refreshWorld()
	if plr.p.Character then
		fire(plr.sig.CharacterRemoving, nil, plr.p.Character)
		destroy(D[plr.p.Character])
	end
	local m = make("Model", { Name = plr.p.Name })
	m.charOf = plr
	local at0 = spawnPoint(plr)
	local root = make("Part", { Name = "HumanoidRootPart", Size = v3(2, 2, 1), Transparency = 1, CanCollide = false, CFrame = at0 }, m)
	local limbs = {}
	for i, L in LIMBS do
		limbs[i] = make("Part", { Name = L[1], Size = L[2], Color = L[6], CFrame = cfmul(at0, cfpos(L[3], L[4], 0)) }, m)
		limbs[i].charOf = plr
	end
	root.charOf = plr
	m.p.PrimaryPart = root.obj
	local sp = services.StarterPlayer.p
	local hum = make("Humanoid", { WalkSpeed = sp.CharacterWalkSpeed, JumpHeight = sp.CharacterJumpHeight, JumpPower = sp.CharacterJumpPower, DisplayName = plr.p.DisplayName, RootPart = root.obj }, m)
	local b = { model = m, root = root, hum = hum, limbs = limbs, vy = 0, phase = 0, grounded = true, touching = {}, step = 0 }
	hum.onDied = function() die(plr, b) end
	bodies[plr] = b
	if plr.gui then resetGui(plr) end
	setParent(m, workspace_)
	plr.p.Character = m.obj
	changed(plr, "Character")
	fire(plr.sig.CharacterAdded, nil, m.obj)
	fire(plr.sig.CharacterAppearanceLoaded, nil, m.obj)
	ctx = prev
	return m.obj
end
classes.Player.methods.LoadCharacter = function(o) loadCharacter(self_(o, "LoadCharacter")) end
classes.Player.methods.LoadCharacterAsync = classes.Player.methods.LoadCharacter

local removePlayer
classes.Player.methods.Kick = function(o, msg)
	local r = self_(o, "Kick")
	r.kicked = msg or ""
	host("warn", fmt("Гравця %s від'єднано: %s", r.p.Name, msg or "You have been kicked from the game"))
	removePlayer(r)
end

local function addPlayer(name, isLocal, id)
	local prev = ctx
	ctx = "server"
	local plr = make("Player", { Name = name, DisplayName = name, UserId = id or 1000 + nextId })
	plr.gui = make("PlayerGui", nil, plr)
	make("Backpack", nil, plr)
	plr.scripts = make("PlayerScripts", nil, plr)
	if isLocal then localPlayer = plr end
	setParent(plr, players_)
	fire(players_.sig.PlayerAdded, nil, plr.obj)
	if players_.p.CharacterAutoLoads and plr.parent then loadCharacter(plr) end
	ctx = prev
	return plr
end
function removePlayer(plr)
	local prev = ctx
	ctx = "server"
	fire(players_.sig.PlayerRemoving, nil, plr.obj)
	if plr.p.Character then destroy(D[plr.p.Character]) end
	bodies[plr] = nil
	destroy(plr)
	ctx = prev
end

local W, FEET, TOP = 0.95, 3, 2.2
local function stepBody(plr, b, dt)
	local root, hum = b.root, b.hum
	if b.dead or root.destroyed or root.p.Anchored then return end
	local c = root.p.CFrame
	local x, y, z = c.x, c.y, c.z
	local dx, dz, jump = 0, 0, false
	if plr == localPlayer and (controls.x ~= 0 or controls.z ~= 0 or controls.jump) then
		dx, dz, jump = controls.x, controls.z, controls.jump
		hum.goal = nil
	elseif hum.goal then
		dx, dz = hum.goal.x - x, hum.goal.z - z
		if dx * dx + dz * dz < 0.5 or now - hum.goalAt > 8 then
			local ok = dx * dx + dz * dz < 0.5
			hum.goal = nil
			dx, dz = 0, 0
			fire(hum.sig.MoveToFinished, nil, ok)
		end
	end
	if hum.p.Jump then jump = true hum.p.Jump = false end
	local len = sqrt(dx * dx + dz * dz)
	if len > 0 then dx /= len dz /= len end
	hum.p.MoveDirection = v3(dx, 0, dz)
	local speed = view(hum, "WalkSpeed")
	local moving = len > 0 and speed > 0
	-- удар, поштовх чи задана скрипту швидкість
	local px, pz = root.vx or 0, root.vz or 0
	if root.pushed then b.vy = root.vy root.pushed = nil root.vy = 0 b.grounded = false end
	root.vx, root.vz = px * math.max(0, 1 - 3 * dt), pz * math.max(0, 1 - 3 * dt)
	if abs(px) + abs(pz) < 0.1 then px, pz, root.vx, root.vz = 0, 0, 0, 0 end

	local inside = blocker(x - W, y - FEET + 0.05, z - W, x + W, y + TOP, z + W)
	if inside then -- щось з'явилося просто в персонажі: виштовхуємо нагору
		local top = box(inside)[5]
		if top - (y - FEET) < 5 then y = top + FEET b.vy = math.max(b.vy, 0) end
	end
	local function try(nx, nz)
		local s, bb = blocker(nx - W, y - FEET + 0.05, nz - W, nx + W, y + TOP, nz + W)
		if not s then return true end
		local up = bb[5] - (y - FEET)
		if up <= 1.55 and b.grounded and not blocker(nx - W, bb[5] + 0.05, nz - W, nx + W, bb[5] + FEET + TOP, nz + W) then
			y = bb[5] + FEET -- низьку сходинку персонаж долає сам
			return true
		end
		if not view(s, "Anchored") then
			s.vx, s.vz, s.asleep = dx * speed * 0.8, dz * speed * 0.8, nil
			worldVersion += 1
		end
		return false
	end
	local vx, vz = dx * speed + px, dz * speed + pz
	if vx ~= 0 and try(x + vx * dt, z) then x += vx * dt end
	if vz ~= 0 and try(x, z + vz * dt) then z += vz * dt end

	local g = workspace_.p.Gravity
	if jump and b.grounded then
		b.vy = if hum.p.UseJumpPower then view(hum, "JumpPower") else sqrt(2 * g * math.max(view(hum, "JumpHeight"), 0))
		b.grounded = false
		fire(hum.sig.Jumping, nil, true)
	end
	b.vy = math.max(b.vy - g * dt, -140)
	local ny = y + b.vy * dt
	if b.vy <= 0 then
		local s, top = support(x - W, z - W, x + W, z + W, y - FEET + 0.05, ny - FEET)
		if s then ny = top + FEET b.vy = 0 end
		b.grounded = s ~= nil
	else
		local s = blocker(x - W, y, z - W, x + W, ny + TOP, z + W)
		if s then b.vy = 0 ny = y end
	end
	hum.grounded = b.grounded
	local rot = c
	if moving and hum.p.AutoRotate then
		local want, have = math.atan2(-dx, -dz), math.atan2(c.c, c.i)
		local diff = (want - have + math.pi) % (2 * math.pi) - math.pi
		rot = ry(have + diff * math.min(1, dt * 14))
	end
	setCf(root, cf(x, ny, z, rot.a, rot.b, rot.c, rot.d, rot.e, rot.f, rot.g, rot.h, rot.i))
	pose(b, 0, dt, moving)
	b.moving = moving
	if ny < workspace_.p.FallenPartsDestroyHeight then setHealth(hum, 0) end
end

-- Дотики: ноги, тулуб і голова торкаються окремо, тому Touched спрацьовує кілька разів, як у справжньому Roblox.
local function limbFire(b, s, limb, on)
	if limb.destroyed or s.destroyed then return end
	fire(s.sig[if on then "Touched" else "TouchEnded"], nil, limb.obj)
	if not s.destroyed then fire(limb.sig[if on then "Touched" else "TouchEnded"], nil, s.obj) end
	if on then fire(b.hum.sig.Touched, nil, s.obj, limb.obj) end
end
local function stepTouch(b, dt)
	if b.dead or b.root.destroyed then return end
	local c = b.root.p.CFrame
	local x1, x2, z1, z2 = c.x - W - 0.1, c.x + W + 0.1, c.z - W - 0.1, c.z + W + 0.1
	local feet = c.y - FEET
	local seen = {}
	b.step += if b.moving then dt else 0
	local restep = b.step > 0.3
	if restep then b.step = 0 end
	for _, s in table.clone(solids) do
		if b.dead then return end
		if s.destroyed or s.gone or not view(s, "CanTouch") then continue end
		local q = box(s)
		if q[4] > x1 and q[1] < x2 and q[6] > z1 and q[3] < z2 and q[5] > feet - 0.1 and q[2] < feet + FEET + TOP + 0.1 then
			seen[s] = true
			local limbs = b.limbs
			if not b.touching[s] then
				b.touching[s] = true
				if q[2] < feet + 2 then limbFire(b, s, limbs[5], true) limbFire(b, s, limbs[6], true) end
				if q[5] > feet + 2 and q[2] < feet + 4 then limbFire(b, s, limbs[2], true) limbFire(b, s, b.root, true) end
				if q[5] > feet + 4 then limbFire(b, s, limbs[1], true) end
			elseif restep and q[2] < feet + 2 then
				limbFire(b, s, limbs[5], false)
				limbFire(b, s, limbs[5], true)
			end
		end
	end
	for s in b.touching do
		if not seen[s] then
			b.touching[s] = nil
			limbFire(b, s, b.limbs[5], false)
			limbFire(b, s, b.limbs[6], false)
		end
	end
end
local loosePairs = {}
local function stepLooseTouch()
	for _, r in solids do
		if r.destroyed or view(r, "Anchored") or (r.asleep and r.touchedAt == worldVersion) then continue end
		r.touchedAt = worldVersion
		local a = box(r)
		local old, cur = loosePairs[r] or {}, {}
		for _, s in solids do
			if s == r or not (s.sig.Touched or r.sig.Touched) or not view(s, "CanTouch") or not view(r, "CanTouch") then continue end
			local q = box(s)
			if q[4] > a[1] - 0.05 and q[1] < a[4] + 0.05 and q[5] > a[2] - 0.05 and q[2] < a[5] + 0.05 and q[6] > a[3] - 0.05 and q[3] < a[6] + 0.05 then
				cur[s] = true
				if not old[s] then
					fire(s.sig.Touched, nil, r.obj)
					fire(r.sig.Touched, nil, s.obj)
				end
			end
		end
		loosePairs[r] = cur
	end
end

-- ---------------------------------------------------------------- промені

local function rayPart(r, o, d)
	local c, s = view(r, "CFrame"), view(r, "Size")
	local ox, oy, oz = o.x - c.x, o.y - c.y, o.z - c.z
	local L = { { ox * c.a + oy * c.d + oz * c.g, d.x * c.a + d.y * c.d + d.z * c.g, s.x / 2 }, { ox * c.b + oy * c.e + oz * c.h, d.x * c.b + d.y * c.e + d.z * c.h, s.y / 2 }, { ox * c.c + oy * c.f + oz * c.i, d.x * c.c + d.y * c.f + d.z * c.i, s.z / 2 } }
	local t0, t1, axis = 0, 1, 0
	for i, a in L do
		if abs(a[2]) < 1e-9 then
			if abs(a[1]) > a[3] then return nil end
		else
			local p, q = (-a[3] - a[1]) / a[2], (a[3] - a[1]) / a[2]
			if p > q then p, q = q, p end
			if p > t0 then t0, axis = p, i end
			t1 = math.min(t1, q)
			if t0 > t1 then return nil end
		end
	end
	if axis == 0 then return nil end
	local sgn = if L[axis][2] > 0 then -1 else 1
	local n = if axis == 1 then v3(c.a, c.d, c.g) elseif axis == 2 then v3(c.b, c.e, c.h) else v3(c.c, c.f, c.i)
	return t0, n * sgn
end
local function castRay(o, d, skip)
	local best, hit, normal = 2, nil, nil
	for r in world do
		if view(r, "CanQuery") and not r.gone and not (skip and skip(r)) then
			local t, n = rayPart(r, o, d)
			if t and t < best then best, hit, normal = t, r, n end
		end
	end
	return hit, best, normal
end
classes.Workspace.methods.Raycast = function(_, o, d, params)
	expect(o, "Vector3", "Raycast", 1)
	expect(d, "Vector3", "Raycast", 2)
	local list = params and params.FilterDescendantsInstances or {}
	local include = params and params.FilterType == enums.RaycastFilterType.Include
	local hit, t, n = castRay(o, d, function(r)
		local listed = false
		for _, i in list do if under(r, D[i]) then listed = true end end
		return listed ~= (include or false)
	end)
	if not hit then return nil end
	return { Instance = hit.obj, Position = o + d * t, Normal = n, Distance = d.Magnitude * t, Material = hit.p.Material }
end

-- ================================================================ крок симуляції

local function prompts()
	local b = localPlayer and bodies[localPlayer]
	local out = {}
	if not b or b.dead then return out end
	local p = b.root.p.CFrame
	eachDescendant(workspace_, function(r)
		if r.class.name == "ProximityPrompt" and view(r, "Enabled") and r.parent.class.is.BasePart then
			local q = box(r.parent)
			local dx = math.max(q[1] - p.x, 0, p.x - q[4])
			local dy = math.max(q[2] - p.y, 0, p.y - q[5])
			local dz = math.max(q[3] - p.z, 0, p.z - q[6])
			if sqrt(dx * dx + dy * dy + dz * dz) <= r.p.MaxActivationDistance then table.insert(out, r) end
		end
	end)
	return out
end

local frames = 0
local function step(dt)
	now += dt
	frames += 1
	refreshWorld()
	local prev = ctx
	ctx = "server"
	runTimers()
	fire(runService.sig.Stepped, nil, now, dt)
	fire(runService.sig.PreSimulation, nil, dt)
	fire(runService.sig.RenderStepped, "client", dt)
	fire(runService.sig.PreRender, "client", dt)
	stepTweens(dt)
	refreshWorld()
	ctx = "client" -- персонажем і фізикою поруч керує клієнт
	stepLoose(dt)
	for plr, b in table.clone(bodies) do stepBody(plr, b, dt) end
	ctx = "server"
	refreshWorld()
	for _, b in table.clone(bodies) do stepTouch(b, dt) end
	stepLooseTouch()
	fire(runService.sig.PostSimulation, nil, dt)
	fire(runService.sig.Heartbeat, nil, dt)
	controls.jump = controls.hold or false
	ctx = prev
end

-- ================================================================ зображення світу для сторінки

local function jstr(s)
	s = string.gsub(s, '[%c"\\]', function(ch) return fmt("\\u%04x", string.byte(ch)) end)
	return '"' .. s .. '"'
end
local function json(v)
	local t = rawtype(v)
	if t == "string" then return jstr(v) end
	if t == "number" then return if v ~= v or abs(v) == math.huge then "0" else fmt("%.5g", v) end
	if t ~= "table" then return tostring(v) end
	local parts = {}
	if #v > 0 or next(v) == nil then
		for i, x in v do parts[i] = json(x) end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	for k, x in v do table.insert(parts, jstr(k) .. ":" .. json(x)) end
	return "{" .. table.concat(parts, ",") .. "}"
end

local SHAPES = { Block = 0, Ball = 1, Cylinder = 2, Wedge = 3, CornerWedge = 3 }
local MATS = { Neon = 1, Glass = 2, ForceField = 2 }
local function partLine(r)
	local c, s, k = view(r, "CFrame"), view(r, "Size"), view(r, "Color")
	local shape = if r.class.name == "WedgePart" then 3 elseif r.class.is.Part then SHAPES[view(r, "Shape").name] else 0
	local mat = MATS[view(r, "Material").name] or 0
	if r.p.Name == "Head" and s.x < 2 then mat = 4 elseif s.x >= 100 and s.z >= 100 then mat = 3 end
	return fmt("P %d %d %.3f %.3f %.3f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.3f %.3f %.3f %.3f %.3f %.3f %.3f %d",
		r.id, shape, c.x, c.y, c.z, c.a, c.b, c.c, c.d, c.e, c.f, c.g, c.h, c.i, s.x, s.y, s.z, k.r, k.g, k.b, view(r, "Transparency"), mat)
end

local HIDE = { StarterPlayerScripts = true, StarterCharacterScripts = true, Camera = true, Backpack = true, PlayerScripts = true }
local SHOWN = { "Workspace", "Players", "Lighting", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPlayer" }
local function tree()
	local count = 0
	local function node(r)
		count += 1
		local n = { i = r.id, n = r.p.Name, c = r.class.name }
		if r.class.is.ValueBase then n.v = show(r.p.Value) end
		if r.clientOnly then n.l = 1 end
		if r.gone then n.g = 1 end
		if r.attrs and next(r.attrs) then n.a = show(r.attrs) end
		if r.tags and next(r.tags) then local t = {} for k in r.tags do table.insert(t, k) end n.t = table.concat(t, ", ") end
		local k = {}
		for _, c in r.children do
			if HIDE[c.class.name] and #c.children == 0 or count > 160 then continue end
			table.insert(k, node(c))
		end
		if #k > 0 then n.k = k end
		return n
	end
	local out = {}
	for _, name in SHOWN do
		local s = services[name]
		if name == "Workspace" or #s.children > 0 and not (name == "StarterPlayer" and #sps.children == 0) then table.insert(out, node(s)) end
	end
	return out
end

local function guiNode(r)
	local n = { i = r.id, c = r.class.name }
	local function u(v) return { v.xs, v.xo, v.ys, v.yo } end
	if r.class.is.GuiObject then
		n.p, n.s = u(view(r, "Position")), u(view(r, "Size"))
		local a = view(r, "AnchorPoint")
		n.a = { a.x, a.y }
		n.b, n.bt = "#" .. view(r, "BackgroundColor3"):ToHex(), view(r, "BackgroundTransparency")
		n.bw, n.z, n.r, n.o, n.v = view(r, "BorderSizePixel"), view(r, "ZIndex"), view(r, "Rotation"), view(r, "LayoutOrder"), view(r, "Visible")
		n.cl = view(r, "ClipsDescendants")
		if r.class.props.Text then
			n.t, n.f, n.ts, n.sc = view(r, "Text"), "#" .. view(r, "TextColor3"):ToHex(), view(r, "TextSize"), view(r, "TextScaled")
			n.x, n.tt = view(r, "TextXAlignment").name, view(r, "TextTransparency")
			n.bold = string.find(view(r, "Font").name, "Bold") ~= nil or string.find(view(r, "Font").name, "Black") ~= nil or string.find(view(r, "Font").name, "One") ~= nil
		end
		if r.class.is.GuiButton then n.btn = true end
	elseif r.class.name == "UICorner" then
		local k = view(r, "CornerRadius")
		n.rad = { k.s, k.o }
	elseif r.class.name == "UIStroke" then n.stroke = { "#" .. view(r, "Color"):ToHex(), view(r, "Thickness") }
	elseif r.class.name == "UIListLayout" then
		local k = view(r, "Padding")
		n.list = { view(r, "FillDirection").name, k.s, k.o, view(r, "HorizontalAlignment").name, view(r, "VerticalAlignment").name }
	end
	local k = {}
	for _, c in r.children do if c.class.is.GuiBase and not c.gone then table.insert(k, guiNode(c)) end end
	n.k = k
	return n
end

local last = {}
local function diff(tag, s, out)
	if last[tag] ~= s then
		last[tag] = s
		table.insert(out, tag .. " " .. s)
	end
end
local function frame(full)
	local prev = ctx
	ctx = "client"
	local out = {}
	for r in if full then world else dirtyParts do
		table.insert(out, if r.inWorld ~= false and world[r] and not r.gone and not r.destroyed then partLine(r) else "R " .. r.id)
	end
	dirtyParts = {}
	local b = localPlayer and bodies[localPlayer]
	if b then
		local c = b.root.p.CFrame
		table.insert(out, fmt("C %.3f %.3f %.3f", c.x, c.y, c.z))
		diff("H", json({ b.hum.p.Health, b.hum.p.MaxHealth }), out)
	end
	if guiDirty and localPlayer then
		guiDirty = false
		local g = {}
		for _, s in localPlayer.gui.children do if s.class.name == "ScreenGui" and view(s, "Enabled") and not s.gone then table.insert(g, guiNode(s)) end end
		diff("G", json(g), out)
	end
	if frames % 6 == 0 or full then
		local board = {}
		for _, p in players_.children do
			local ls = childNamed(p, "leaderstats")
			if ls then
				local cols = {}
				for _, v in ls.children do if v.class.is.ValueBase then table.insert(cols, { v.p.Name, tostring(v.p.Value) }) end end
				table.insert(board, { n = p.p.Name, s = cols })
			end
		end
		diff("L", json(board), out)
		local ps = {}
		for _, r in prompts() do table.insert(ps, { i = r.id, a = view(r, "ActionText"), o = view(r, "ObjectText"), k = view(r, "KeyboardKeyCode").name }) end
		diff("K", json(ps), out)
		diff("A", fmt("%.2f", view(lighting_, "ClockTime")), out)
	end
	if (treeDirty and frames % 12 == 0) or full then
		treeDirty = false
		ctx = "server"
		diff("E", json(tree()), out)
	end
	ctx = prev
	return table.concat(out, "\n")
end

-- ================================================================ запуск скриптів

local scripts = {}
local function resolve(path)
	local r = game_
	for _, name in string.split(path, ".") do
		if name == "game" then continue end
		local c = childNamed(r, name)
		if not c then error(fmt("Не знайдено %s для скрипту", path), 0) end
		r = c
	end
	return r
end
function __script(kind, path, fn) table.insert(scripts, { kind = kind, path = path, fn = fn }) end

function require(m)
	if typeofX(m) ~= "Instance" or D[m].class.name ~= "ModuleScript" then
		error("Attempted to call require with invalid argument(s).", 2)
	end
	local r = D[m]
	if r.loaded then return r.value end
	if not r.loader then error("Module code did not return exactly one value", 2) end
	local out = table.pack(pcall(r.loader, m, typeofX, typeX))
	if not out[1] then
		host("err", errText(out[2]))
		error("Requested module experienced an error while loading", 2)
	end
	if out.n ~= 2 or out[2] == nil then error("Module code did not return exactly one value", 2) end
	r.loaded, r.value = true, out[2]
	return r.value
end

-- Основа шаблону Baseplate: підлога й точка появи.
make("Part", { Name = "Baseplate", Size = v3(512, 16, 512), CFrame = cfpos(0, -8, 0), Anchored = true, Color = rgb(99, 122, 103), Locked = true }, workspace_)
local spawnPad = make("SpawnLocation", { Size = v3(8, 1, 8), CFrame = cfpos(0, 0.5, 20), Anchored = true, Color = rgb(163, 162, 165) }, workspace_)

local options = {}
World = { options = options }
function World.part(name, x, y, z, sx, sy, sz, color, props)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Anchored = name, v3(sx or 4, sy or 1, sz or 4), v3(x, y, z), true
	if color then p.Color = color end
	local parent = workspace
	for k, v in props or {} do if k == "Parent" then parent = v else p[k] = v end end
	p.Parent = parent
	return p
end
function World.new(class, props, parent)
	local o = Instance.new(class)
	for k, v in props or {} do o[k] = v end
	o.Parent = parent
	return o
end

local function runScript(s, container)
	local parent = container or resolve(s.path)
	local r = make(s.kind, { Name = if s.kind == "LocalScript" then "LocalScript" else "Script" }, parent)
	r.clientOnly = nil
	start(s.fn, if s.kind == "LocalScript" then "client" else "server", r.obj, typeofX, typeX)
end
local function startClient()
	for _, s in scripts do
		if s.kind == "LocalScript" then
			local gui = string.match(s.path, "^StarterGui%.?(.*)$")
			local c
			if gui then
				c = localPlayer.gui
				for _, n in string.split(gui, ".") do if n ~= "" then c = childNamed(c, n) or error("Не знайдено " .. s.path, 0) end end
			elseif string.match(s.path, "StarterCharacterScripts") then c = D[localPlayer.p.Character]
			else c = localPlayer.scripts end
			runScript(s, c)
		end
	end
end

function __start(name)
	refreshWorld()
	for _, s in scripts do -- модулі мають існувати до першого require
		if s.kind == "ModuleScript" then
			local parent, mod = string.match(s.path, "^(.*)%.([^%.]+)$")
			local r = make("ModuleScript", { Name = mod }, resolve(parent))
			r.loader = s.fn
		end
	end
	for _, s in scripts do if s.kind == "Script" then runScript(s) end end
	refreshWorld()
	if not options.noPlayer then
		addPlayer(name or "Sova", true)
		startClient()
	end
end

function __active() -- чи є ще на що чекати
	for _, t in timers do if not t.dead then return true end end
	return #tweens > 0
end

function __step(dt, input)
	if input and input ~= "" then
		for _, line in string.split(input, "\n") do
			local a = string.split(line, " ")
			if a[1] == "m" then
				controls.x, controls.z, controls.hold = tonumber(a[2]), tonumber(a[3]), a[4] == "1"
				if a[4] == "1" then controls.jump = true end
			elseif a[1] == "k" then inputEvent(a[2], "Keyboard", a[3] == "1")
				if a[3] == "1" then for _, r in prompts() do if view(r, "KeyboardKeyCode").name == a[2] then fire(r.sig.Triggered, nil, localPlayer.obj) end end end
			elseif a[1] == "p" then
				for _, r in prompts() do if r.id == tonumber(a[2]) then fire(r.sig.Triggered, nil, localPlayer.obj) end end
			elseif a[1] == "g" then
				eachDescendant(localPlayer.gui, function(r)
					if r.id == tonumber(a[2]) and r.class.is.GuiButton then
						fire(r.sig.MouseButton1Click, "client")
						fire(r.sig.Activated, "client")
					end
				end)
			elseif a[1] == "r" then
				inputEvent(nil, "MouseButton1", true)
				local hit = castRay(v3(tonumber(a[2]), tonumber(a[3]), tonumber(a[4])), v3(tonumber(a[5]), tonumber(a[6]), tonumber(a[7])) * 500, function(r) return r.charOf == localPlayer end)
				local cd = hit and hit.obj:FindFirstChildOfClass("ClickDetector")
				local b = bodies[localPlayer]
				if cd and b and (b.root.p.CFrame.Position - view(hit, "CFrame").Position).Magnitude <= cd.MaxActivationDistance then fire(D[cd].sig.MouseClick, nil, localPlayer.obj) end
			end
		end
	end
	while dt > 1e-6 do
		step(math.min(dt, 1 / 60))
		dt -= 1 / 60
	end
	return frame(false)
end
function __full() return frame(true) end

-- ================================================================ перевірки

local Failure = {}
local function fail(msg) error(setmetatable({ msg = msg }, Failure), 0) end
local function same(a, b, depth)
	if a == b then return true end
	depth = depth or 0
	local ta, tb = typeofX(a), typeofX(b)
	if ta ~= tb then return false end
	if ta == "number" then return abs(a - b) < 1e-6 end
	if ta == "Vector3" then return (a - b).Magnitude < 1e-3 end
	if ta ~= "table" or depth > 12 then return false end
	for k, v in a do if not same(v, b[k], depth + 1) then return false end end
	for k in b do if a[k] == nil then return false end end
	return true
end
function __test(name, fn)
	local ok, e = pcall(fn)
	if ok then host("pass", name)
	elseif rawtype(e) == "table" and getmetatable(e) == Failure then host("fail", name .. "\0" .. e.msg)
	else host("crash", name .. "\0" .. errText(e)) end
end
function __ok(c, msg) if not c then fail(msg or "Умова не виконана") end return c end
function __eq(got, want, what)
	if not same(got, want) then fail((if what then what .. ": " else "") .. "очікувалось " .. show(want) .. ", а вийшло " .. show(got)) end
end
function __near(got, want, eps, what)
	local d = if typeofX(got) ~= typeofX(want) then math.huge elseif rawtype(got) == "number" then abs(got - want) else (got - want).Magnitude
	if d > (eps or 0.05) then fail((if what then what .. ": " else "") .. "очікувалось приблизно " .. show(want) .. ", а вийшло " .. show(got)) end
end
function __case(name, f, g)
	__test(name, function()
		local got, want = table.pack(f()), table.pack(g())
		for i = 1, math.max(want.n, 1) do
			if not same(got[i], want[i]) then
				local function list(t, n) local p = {} for j = 1, math.max(n, 1) do p[j] = show(t[j]) end return table.concat(p, ", ") end
				fail("очікувалось " .. list(want, want.n) .. ", а вийшло " .. list(got, want.n))
			end
		end
	end)
end

-- Що можуть робити тести: крутити час, додавати гравців, натискати кнопки.
T = {}
function T.wait(sec) for _ = 1, math.max(1, math.ceil((sec or 0) * 60 - 0.001)) do step(1 / 60) end end
function T.find(path, cn)
	local r = game_
	for _, name in string.split(path, ".") do
		r = childNamed(r, name)
		if not r then fail("Не знайдено " .. path) end
	end
	if cn and not r.class.is[cn] then fail(path .. " має бути " .. cn .. ", а це " .. r.class.name) end
	return r.obj
end
function T.me() return localPlayer.obj end
function T.join(name, id) local p = addPlayer(name, false, id) T.wait(0.1) return p.obj end
function T.leave(p) removePlayer(D[p]) T.wait(0.1) end
function T.human(p) return (p or localPlayer.obj).Character.Humanoid end
function T.put(p, v) (p or localPlayer.obj).Character:PivotTo(CFrame.new(v)) end
function T.on(part, p) -- поставити гравця на деталь
	local b = box(D[part])
	T.put(p, v3((b[1] + b[4]) / 2, b[5] + 3.02, (b[3] + b[6]) / 2))
	T.wait(0.1)
end
function T.away(p) T.put(p, v3(150, 3.02, 150)) T.wait(0.1) end
function T.touch(part, p)
	fire(D[part].sig.Touched, nil, (p or localPlayer.obj).Character["Left Leg"])
	T.wait(0.05)
end
function T.touchWith(part, other) fire(D[part].sig.Touched, nil, other) T.wait(0.05) end
function T.click(btn) fire(D[btn].sig.MouseButton1Click, "client") fire(D[btn].sig.Activated, "client") T.wait(0.15) end
function T.prompt(pr, p) fire(D[pr].sig.Triggered, nil, p or localPlayer.obj) T.wait(0.05) end
function T.key(name, down) inputEvent(name, "Keyboard", down) T.wait(0.05) end
function T.hold(x, z) controls.x, controls.z = x or 0, z or 0 end
function T.server(remote, p, ...) -- подія від клієнта, зокрема від чужого чи зламаного
	deliver(D[remote], "OnServerEvent", "server", table.pack(p or localPlayer.obj, ...))
	T.wait(0.15)
end
function T.client(remote, ...) deliver(D[remote], "OnClientEvent", "client", table.pack(...)) T.wait(0.15) end
function T.sent(remote) local r = D[remote] return r.sent or 0, r.last end
function T.log(remote) return D[remote].log or {} end
function T.serverView(f) local p = ctx ctx = "server" local a = table.pack(pcall(f)) ctx = p if not a[1] then error(a[2], 0) end return a[2] end
function T.clientView(f) local p = ctx ctx = "client" local a = table.pack(pcall(f)) ctx = p if not a[1] then error(a[2], 0) end return a[2] end
function T.spawn(f, side) start(f, side or "server") T.wait(0.05) end
function T.data(name) stores[name] = stores[name] or {} return stores[name] end
function T.failData(n) dsFail = n end
function T.dataCalls() return dsCalls end
function T.close() for _, f in closers do start(f, "server") end T.wait(1) end
function T.output() return outputLog end
function T.errors() return errorCount end
function T.printed(text) for _, l in outputLog do if string.find(l, text, 1, true) then return true end end return false end
function T.count(part) local n = 0 for _, c in rawget(signal(D[part], "Touched"), "conns") do if c.Connected then n += 1 end end return n end
function T.connections(o, ev) local s = D[o].sig[ev] return if s then #rawget(s, "conns") else 0 end
function T.played(sound) return D[sound].played or 0 end
