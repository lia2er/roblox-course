-- Навчальний симулятор Roblox. Частина 1: базові типи (Vector3, CFrame, Color3, Enum...).
-- Усі частини склеюються в один скрипт і виконуються до коду учня.

local host = __host
local floor, sqrt, sin, cos, abs, rad, deg = math.floor, math.sqrt, math.sin, math.cos, math.abs, math.rad, math.deg
local rawtype, rawtypeof = type, typeof
local fmt = string.format

local TYPENAME = {} -- метатаблиця -> назва типу

local function typeofX(v)
	if rawtype(v) == "table" then
		local mt = getmetatable(v)
		local name = rawtype(mt) == "table" and TYPENAME[mt]
		if name then return name end
	end
	return rawtypeof(v)
end
local function typeX(v)
	local t = typeofX(v)
	if rawtype(v) == "table" and t ~= "table" then return "userdata" end
	return rawtype(v)
end

local function num(n)
	if n ~= n or n == math.huge or n == -math.huge then return tostring(n) end
	if n == floor(n) and abs(n) < 1e15 then return fmt("%d", n) end
	local s = fmt("%.4f", n)
	s = string.gsub(s, "0+$", "")
	return (string.gsub(s, "%.$", ""))
end

local function expect(v, t, fname, n)
	local got = typeofX(v)
	if got ~= t then
		error(fmt("invalid argument #%d to '%s' (%s expected, got %s)", n, fname, t, got), 3)
	end
	return v
end

-- Значення незмінні: поля сховано під малими літерами, запис будь-якого поля дає помилку, як у Roblox.
local function valueType(name, fields, methods)
	local mt = {}
	TYPENAME[mt] = name
	mt.__index = function(v, k)
		local f = fields[k]
		if f then return f(v) end
		local m = methods[k]
		if m then return m end
		error(fmt("%s is not a valid member of %s", tostring(k), name), 2)
	end
	mt.__newindex = function(_, k)
		error(fmt("%s cannot be assigned to", tostring(k)), 2)
	end
	return mt
end

-- ---------------------------------------------------------------- Vector3

local V3mt, v3
local V3M = {}
V3mt = valueType("Vector3", {
	X = function(v) return v.x end,
	Y = function(v) return v.y end,
	Z = function(v) return v.z end,
	Magnitude = function(v) return sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end,
	Unit = function(v)
		local m = sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
		return v3(v.x / m, v.y / m, v.z / m)
	end,
}, V3M)
function v3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V3mt) end
function V3M.Dot(a, b) expect(b, "Vector3", "Dot", 1) return a.x * b.x + a.y * b.y + a.z * b.z end
function V3M.Cross(a, b)
	expect(b, "Vector3", "Cross", 1)
	return v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end
function V3M.Lerp(a, b, t)
	expect(b, "Vector3", "Lerp", 1)
	return v3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
end
function V3M.FuzzyEq(a, b, e) return (a - b).Magnitude <= (e or 1e-5) * (1 + a.Magnitude) end
V3mt.__add = function(a, b) expect(a, "Vector3", "add", 1) expect(b, "Vector3", "add", 2) return v3(a.x + b.x, a.y + b.y, a.z + b.z) end
V3mt.__sub = function(a, b) expect(a, "Vector3", "sub", 1) expect(b, "Vector3", "sub", 2) return v3(a.x - b.x, a.y - b.y, a.z - b.z) end
V3mt.__mul = function(a, b)
	if rawtype(a) == "number" then return v3(a * b.x, a * b.y, a * b.z) end
	if rawtype(b) == "number" then return v3(a.x * b, a.y * b, a.z * b) end
	expect(b, "Vector3", "mul", 2)
	return v3(a.x * b.x, a.y * b.y, a.z * b.z)
end
V3mt.__div = function(a, b)
	if rawtype(a) == "number" then return v3(a / b.x, a / b.y, a / b.z) end
	if rawtype(b) == "number" then return v3(a.x / b, a.y / b, a.z / b) end
	expect(b, "Vector3", "div", 2)
	return v3(a.x / b.x, a.y / b.y, a.z / b.z)
end
V3mt.__unm = function(a) return v3(-a.x, -a.y, -a.z) end
V3mt.__eq = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end
V3mt.__tostring = function(a) return num(a.x) .. ", " .. num(a.y) .. ", " .. num(a.z) end

local function optnum(v, fname, n)
	if v == nil then return 0 end
	return expect(v, "number", fname, n)
end
Vector3 = table.freeze({
	new = function(x, y, z) return v3(optnum(x, "new", 1), optnum(y, "new", 2), optnum(z, "new", 3)) end,
	zero = v3(0, 0, 0), one = v3(1, 1, 1),
	xAxis = v3(1, 0, 0), yAxis = v3(0, 1, 0), zAxis = v3(0, 0, 1),
})

-- ---------------------------------------------------------------- Vector2
local v2
do
local V2mt
V2mt = valueType("Vector2", {
	X = function(v) return v.x end, Y = function(v) return v.y end,
	Magnitude = function(v) return sqrt(v.x * v.x + v.y * v.y) end,
}, {})
function v2(x, y) return setmetatable({ x = x, y = y }, V2mt) end
V2mt.__add = function(a, b) return v2(a.x + b.x, a.y + b.y) end
V2mt.__sub = function(a, b) return v2(a.x - b.x, a.y - b.y) end
V2mt.__mul = function(a, b) return rawtype(b) == "number" and v2(a.x * b, a.y * b) or v2(a.x * b.x, a.y * b.y) end
V2mt.__eq = function(a, b) return a.x == b.x and a.y == b.y end
V2mt.__tostring = function(a) return num(a.x) .. ", " .. num(a.y) end
Vector2 = table.freeze({ new = function(x, y) return v2(x or 0, y or 0) end, zero = v2(0, 0), one = v2(1, 1) })
end

-- ---------------------------------------------------------------- CFrame
-- x y z — позиція, a..i — матриця повороту за рядками
local cf, cfpos, cfmul, cfinv, rx, ry, cforient, cflerp, cftoorient
do

local CFmt
local CFM = {}
CFmt = valueType("CFrame", {
	X = function(c) return c.x end, Y = function(c) return c.y end, Z = function(c) return c.z end,
	Position = function(c) return v3(c.x, c.y, c.z) end,
	Rotation = function(c) return cf(0, 0, 0, c.a, c.b, c.c, c.d, c.e, c.f, c.g, c.h, c.i) end,
	LookVector = function(c) return v3(-c.c, -c.f, -c.i) end,
	RightVector = function(c) return v3(c.a, c.d, c.g) end,
	UpVector = function(c) return v3(c.b, c.e, c.h) end,
	XVector = function(c) return v3(c.a, c.d, c.g) end,
	YVector = function(c) return v3(c.b, c.e, c.h) end,
	ZVector = function(c) return v3(c.c, c.f, c.i) end,
}, CFM)
function cf(x, y, z, a, b, c, d, e, f, g, h, i)
	return setmetatable({ x = x, y = y, z = z, a = a, b = b, c = c, d = d, e = e, f = f, g = g, h = h, i = i }, CFmt)
end
function cfpos(x, y, z) return cf(x, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1) end
function cfmul(p, q)
	return cf(
		p.x + p.a * q.x + p.b * q.y + p.c * q.z,
		p.y + p.d * q.x + p.e * q.y + p.f * q.z,
		p.z + p.g * q.x + p.h * q.y + p.i * q.z,
		p.a * q.a + p.b * q.d + p.c * q.g, p.a * q.b + p.b * q.e + p.c * q.h, p.a * q.c + p.b * q.f + p.c * q.i,
		p.d * q.a + p.e * q.d + p.f * q.g, p.d * q.b + p.e * q.e + p.f * q.h, p.d * q.c + p.e * q.f + p.f * q.i,
		p.g * q.a + p.h * q.d + p.i * q.g, p.g * q.b + p.h * q.e + p.i * q.h, p.g * q.c + p.h * q.f + p.i * q.i)
end
local function cfpoint(c, v)
	return v3(c.x + c.a * v.x + c.b * v.y + c.c * v.z, c.y + c.d * v.x + c.e * v.y + c.f * v.z, c.z + c.g * v.x + c.h * v.y + c.i * v.z)
end
function cfinv(c)
	local x, y, z = -c.x, -c.y, -c.z
	return cf(c.a * x + c.d * y + c.g * z, c.b * x + c.e * y + c.h * z, c.c * x + c.f * y + c.i * z,
		c.a, c.d, c.g, c.b, c.e, c.h, c.c, c.f, c.i)
end
function rx(t) local s, c = sin(t), cos(t) return cf(0, 0, 0, 1, 0, 0, 0, c, -s, 0, s, c) end
function ry(t) local s, c = sin(t), cos(t) return cf(0, 0, 0, c, 0, s, 0, 1, 0, -s, 0, c) end
local function rz(t) local s, c = sin(t), cos(t) return cf(0, 0, 0, c, -s, 0, s, c, 0, 0, 0, 1) end
local function cfangles(x, y, z) return cfmul(cfmul(rx(x), ry(y)), rz(z)) end
function cforient(x, y, z) return cfmul(cfmul(ry(y), rx(x)), rz(z)) end
local function cfaxis(u, t)
	local s, c = sin(t), cos(t)
	local k, x, y, z = 1 - c, u.x, u.y, u.z
	return cf(0, 0, 0, c + x * x * k, x * y * k - z * s, x * z * k + y * s,
		y * x * k + z * s, c + y * y * k, y * z * k - x * s,
		z * x * k - y * s, z * y * k + x * s, c + z * z * k)
end
local function cflook(p, target, up)
	local back = p - target
	if back.Magnitude < 1e-6 then return cfpos(p.x, p.y, p.z) end
	back = back.Unit
	local right = V3M.Cross(up or v3(0, 1, 0), back)
	if right.Magnitude < 1e-6 then right = v3(1, 0, 0) end
	right = right.Unit
	local u = V3M.Cross(back, right)
	return cf(p.x, p.y, p.z, right.x, u.x, back.x, right.y, u.y, back.y, right.z, u.z, back.z)
end
function cflerp(p, q, t)
	local rel = cfmul(cfinv(p), q)
	local tr = math.clamp((rel.a + rel.e + rel.i - 1) / 2, -1, 1)
	local angle = math.acos(tr)
	local axis = v3(rel.h - rel.f, rel.c - rel.g, rel.d - rel.b)
	if axis.Magnitude < 1e-6 then
		axis = if angle < 1 then v3(0, 1, 0)
			else v3(sqrt(math.max(0, (rel.a + 1) / 2)), sqrt(math.max(0, (rel.e + 1) / 2)), sqrt(math.max(0, (rel.i + 1) / 2)))
	end
	local r = cfmul(cf(0, 0, 0, p.a, p.b, p.c, p.d, p.e, p.f, p.g, p.h, p.i), cfaxis(axis.Unit, angle * t))
	return cf(p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t, p.z + (q.z - p.z) * t, r.a, r.b, r.c, r.d, r.e, r.f, r.g, r.h, r.i)
end
function cftoorient(c) return math.asin(math.clamp(-c.f, -1, 1)), math.atan2(c.c, c.i), math.atan2(c.d, c.e) end

function CFM.Inverse(c) return cfinv(c) end
function CFM.Lerp(c, g, t) return cflerp(c, expect(g, "CFrame", "Lerp", 1), t) end
function CFM.ToWorldSpace(c, o) return cfmul(c, o) end
function CFM.ToObjectSpace(c, o) return cfmul(cfinv(c), o) end
function CFM.PointToWorldSpace(c, p) return cfpoint(c, p) end
function CFM.PointToObjectSpace(c, p) return cfpoint(cfinv(c), p) end
function CFM.ToOrientation(c) return cftoorient(c) end
function CFM.GetComponents(c) return c.x, c.y, c.z, c.a, c.b, c.c, c.d, c.e, c.f, c.g, c.h, c.i end
CFmt.__mul = function(p, q)
	expect(p, "CFrame", "mul", 1)
	if typeofX(q) == "Vector3" then return cfpoint(p, q) end
	return cfmul(p, expect(q, "CFrame", "mul", 2))
end
CFmt.__add = function(p, v) expect(v, "Vector3", "add", 2) return cf(p.x + v.x, p.y + v.y, p.z + v.z, p.a, p.b, p.c, p.d, p.e, p.f, p.g, p.h, p.i) end
CFmt.__sub = function(p, v) expect(v, "Vector3", "sub", 2) return p + -v end
CFmt.__eq = function(p, q)
	for _, k in { "x", "y", "z", "a", "b", "c", "d", "e", "f", "g", "h", "i" } do
		if rawget(p, k) ~= rawget(q, k) then return false end
	end
	return true
end
CFmt.__tostring = function(c)
	local t = { CFM.GetComponents(c) }
	for i, n in t do t[i] = num(n) end
	return table.concat(t, ", ")
end
CFrame = table.freeze({
	new = function(x, y, z, ...)
		if x == nil then return cfpos(0, 0, 0) end
		if typeofX(x) == "Vector3" then
			if y ~= nil then return cflook(x, expect(y, "Vector3", "new", 2)) end
			return cfpos(x.x, x.y, x.z)
		end
		if select("#", ...) == 9 then return cf(x, y, z, ...) end
		return cfpos(expect(x, "number", "new", 1), optnum(y, "new", 2), optnum(z, "new", 3))
	end,
	lookAt = function(p, t, u) return cflook(expect(p, "Vector3", "lookAt", 1), expect(t, "Vector3", "lookAt", 2), u) end,
	Angles = function(x, y, z) return cfangles(x or 0, y or 0, z or 0) end,
	fromEulerAnglesXYZ = function(x, y, z) return cfangles(x, y, z) end,
	fromOrientation = function(x, y, z) return cforient(x, y, z) end,
	fromAxisAngle = function(u, t) return cfaxis(u.Unit, t) end,
	identity = cfpos(0, 0, 0),
})
end

-- ---------------------------------------------------------------- кольори та розміри GUI
local c3, rgb, nearestBrick, udim, u2
do

local C3mt
local C3M = {}
C3mt = valueType("Color3", { R = function(c) return c.r end, G = function(c) return c.g end, B = function(c) return c.b end }, C3M)
function c3(r, g, b) return setmetatable({ r = r, g = g, b = b }, C3mt) end
function C3M.Lerp(a, b, t) return c3(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t) end
function C3M.ToHex(c) return fmt("%02x%02x%02x", floor(c.r * 255 + 0.5), floor(c.g * 255 + 0.5), floor(c.b * 255 + 0.5)) end
C3mt.__eq = function(a, b) return abs(a.r - b.r) < 1e-4 and abs(a.g - b.g) < 1e-4 and abs(a.b - b.b) < 1e-4 end
C3mt.__tostring = function(c) return num(c.r) .. ", " .. num(c.g) .. ", " .. num(c.b) end
function rgb(r, g, b) return c3(r / 255, g / 255, b / 255) end
Color3 = table.freeze({
	new = function(r, g, b) return c3(r or 0, g or 0, b or 0) end,
	fromRGB = function(r, g, b) return rgb(r or 0, g or 0, b or 0) end,
	fromHex = function(s)
		local r, g, b = string.match(s, "^#?(%x%x)(%x%x)(%x%x)$")
		if not r then error("Unable to convert characters to hex value", 2) end
		return rgb(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
	end,
	fromHSV = function(h, s, v)
		local i = floor(h * 6)
		local f = h * 6 - i
		local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
		i = i % 6
		if i == 0 then return c3(v, t, p) elseif i == 1 then return c3(q, v, p) elseif i == 2 then return c3(p, v, t)
		elseif i == 3 then return c3(p, q, v) elseif i == 4 then return c3(t, p, v) end
		return c3(v, p, q)
	end,
})

local BRICKS = {
	{ "Medium stone grey", 163, 162, 165 }, { "White", 242, 243, 243 }, { "Really black", 17, 17, 17 }, { "Black", 27, 42, 53 },
	{ "Bright red", 196, 40, 28 }, { "Really red", 255, 0, 0 }, { "Bright blue", 13, 105, 172 }, { "Really blue", 0, 0, 255 },
	{ "Bright yellow", 245, 205, 48 }, { "New Yeller", 255, 255, 0 }, { "Bright green", 75, 151, 75 }, { "Lime green", 0, 255, 0 },
	{ "Dark green", 40, 127, 71 }, { "Bright orange", 218, 133, 65 }, { "Neon orange", 213, 115, 61 }, { "Bright violet", 107, 50, 124 },
	{ "Hot pink", 255, 0, 191 }, { "Cyan", 4, 175, 236 }, { "Toothpaste", 0, 255, 255 }, { "Gold", 239, 184, 56 },
	{ "Reddish brown", 105, 64, 40 }, { "Brown", 124, 92, 70 }, { "Dark stone grey", 99, 95, 98 }, { "Sand green", 120, 144, 130 },
}
local BCmt = valueType("BrickColor", {
	Name = function(b) return b.name end, Color = function(b) return b.color end,
	r = function(b) return b.color.r end, g = function(b) return b.color.g end, b = function(b) return b.color.b end,
}, {})
BCmt.__eq = function(a, b) return a.name == b.name end
BCmt.__tostring = function(b) return b.name end
local function brick(row) return setmetatable({ name = row[1], color = rgb(row[2], row[3], row[4]) }, BCmt) end
function nearestBrick(c)
	local best, bd = BRICKS[1], math.huge
	for _, row in BRICKS do
		local d = (row[2] / 255 - c.r) ^ 2 + (row[3] / 255 - c.g) ^ 2 + (row[4] / 255 - c.b) ^ 2
		if d < bd then best, bd = row, d end
	end
	return brick(best)
end
BrickColor = table.freeze({
	new = function(name, g, b)
		if typeofX(name) == "Color3" then return nearestBrick(name) end
		if rawtype(name) == "number" then return nearestBrick(c3(name, g, b)) end
		for _, row in BRICKS do if row[1] == name then return brick(row) end end
		return brick(BRICKS[1])
	end,
	random = function() return brick(BRICKS[math.random(#BRICKS)]) end,
})

local UDmt = valueType("UDim", { Scale = function(u) return u.s end, Offset = function(u) return u.o end }, {})
UDmt.__eq = function(a, b) return a.s == b.s and a.o == b.o end
UDmt.__tostring = function(u) return num(u.s) .. ", " .. num(u.o) end
function udim(s, o) return setmetatable({ s = s, o = o }, UDmt) end
UDim = table.freeze({ new = function(s, o) return udim(s or 0, o or 0) end })

local U2mt
local U2M = {}
U2mt = valueType("UDim2", {
	X = function(u) return udim(u.xs, u.xo) end, Y = function(u) return udim(u.ys, u.yo) end,
	Width = function(u) return udim(u.xs, u.xo) end, Height = function(u) return udim(u.ys, u.yo) end,
}, U2M)
function u2(xs, xo, ys, yo) return setmetatable({ xs = xs, xo = xo, ys = ys, yo = yo }, U2mt) end
function U2M.Lerp(a, b, t) return u2(a.xs + (b.xs - a.xs) * t, a.xo + (b.xo - a.xo) * t, a.ys + (b.ys - a.ys) * t, a.yo + (b.yo - a.yo) * t) end
U2mt.__add = function(a, b) return u2(a.xs + b.xs, a.xo + b.xo, a.ys + b.ys, a.yo + b.yo) end
U2mt.__sub = function(a, b) return u2(a.xs - b.xs, a.xo - b.xo, a.ys - b.ys, a.yo - b.yo) end
U2mt.__eq = function(a, b) return abs(a.xs - b.xs) < 1e-6 and a.xo == b.xo and abs(a.ys - b.ys) < 1e-6 and a.yo == b.yo end
U2mt.__tostring = function(u) return fmt("{%s, %s}, {%s, %s}", num(u.xs), num(u.xo), num(u.ys), num(u.yo)) end
UDim2 = table.freeze({
	new = function(xs, xo, ys, yo) return u2(xs or 0, xo or 0, ys or 0, yo or 0) end,
	fromScale = function(x, y) return u2(x or 0, 0, y or 0, 0) end,
	fromOffset = function(x, y) return u2(0, x or 0, 0, y or 0) end,
})
end

-- ---------------------------------------------------------------- Enum
local enums
do

local EImt = valueType("EnumItem", {
	Name = function(e) return e.name end, Value = function(e) return e.value end, EnumType = function(e) return e.enum end,
}, {})
EImt.__eq = function(a, b) return a.key == b.key end
EImt.__tostring = function(e) return e.key end
local function split(s) return string.split(s, " ") end
local ENUMS = {
	Material = split("Plastic SmoothPlastic Neon Wood WoodPlanks Marble Slate Concrete Granite Brick Pebble Cobblestone Metal DiamondPlate Foil Grass Ice Sand Fabric Glass ForceField Rock Snow Mud Ground Asphalt"),
	PartType = split("Ball Block Cylinder Wedge CornerWedge"),
	EasingStyle = split("Linear Sine Back Quad Quart Quint Bounce Elastic Exponential Circular Cubic"),
	EasingDirection = split("In Out InOut"),
	PlaybackState = split("Begin Delayed Playing Paused Completed Cancelled"),
	UserInputType = split("MouseButton1 MouseButton2 MouseButton3 MouseWheel MouseMovement Touch Keyboard Focus Gamepad1"),
	UserInputState = split("Begin Change End Cancel None"),
	ContextActionResult = split("Pass Sink"),
	KeyCode = split("Unknown A B C D E F G H I J K L M N O P Q R S T U V W X Y Z Zero One Two Three Four Five Six Seven Eight Nine Space Tab Return Escape Backspace LeftShift RightShift LeftControl RightControl LeftAlt RightAlt Up Down Left Right ButtonA ButtonB ButtonX ButtonY ButtonR1 ButtonL1 ButtonR2 ButtonL2"),
	Font = split("SourceSans SourceSansBold Gotham GothamBold GothamMedium GothamBlack Arial ArialBold FredokaOne LuckiestGuy Code BuilderSans BuilderSansBold Roboto"),
	TextXAlignment = split("Left Center Right"), TextYAlignment = split("Top Center Bottom"),
	HumanoidStateType = split("Running Jumping Freefall Landed Dead Seated Physics"),
	RaycastFilterType = split("Exclude Include"),
	RunContext = split("Legacy Server Client Plugin"),
	SortOrder = split("Name LayoutOrder"), FillDirection = split("Horizontal Vertical"),
	HorizontalAlignment = split("Center Left Right"), VerticalAlignment = split("Center Top Bottom"),
	ZIndexBehavior = split("Global Sibling"), ProximityPromptStyle = split("Default Custom"),
	AutomaticSize = split("None X Y XY"), ScaleType = split("Stretch Slice Tile Fit Crop"),
}
local EnumTmt = {}
TYPENAME[EnumTmt] = "Enum"
EnumTmt.__index = function(e, k)
	if k == "GetEnumItems" then
		return function() local out = {} for i, n in rawget(e, "order") do out[i] = rawget(e, "items")[n] end return out end
	end
	local it = rawget(e, "items")[k]
	if it then return it end
	error(fmt('%s is not a valid member of "Enum.%s"', tostring(k), rawget(e, "name")), 2)
end
EnumTmt.__tostring = function(e) return rawget(e, "name") end
enums = {}
for name, list in ENUMS do
	local e = setmetatable({ name = name, items = {}, order = list }, EnumTmt)
	for i, n in list do
		rawget(e, "items")[n] = setmetatable({ name = n, value = i - 1, enum = e, key = "Enum." .. name .. "." .. n }, EImt)
	end
	enums[name] = e
end
Enum = setmetatable({}, {
	__index = function(_, k)
		return enums[k] or error(fmt('%s is not a valid member of "Enum"', tostring(k)), 2)
	end,
	__newindex = function() error("Enum is read only", 2) end,
})
end

-- ---------------------------------------------------------------- інші прості типи
do

local TImt = valueType("TweenInfo", {
	Time = function(t) return t.time end, EasingStyle = function(t) return t.style end, EasingDirection = function(t) return t.dir end,
	RepeatCount = function(t) return t.rep end, Reverses = function(t) return t.rev end, DelayTime = function(t) return t.delay end,
}, {})
TweenInfo = table.freeze({
	new = function(time, style, dir, rep, rev, delay)
		if time ~= nil then expect(time, "number", "new", 1) end
		if style ~= nil then expect(style, "EnumItem", "new", 2) end
		if dir ~= nil then expect(dir, "EnumItem", "new", 3) end
		return setmetatable({
			time = time or 1, style = style or enums.EasingStyle.Quad, dir = dir or enums.EasingDirection.Out,
			rep = rep or 0, rev = rev or false, delay = delay or 0,
		}, TImt)
	end,
})

local RNmt = valueType("Random", {}, {
	NextInteger = function(r, a, b) return r.gen(a, b) end,
	NextNumber = function(r, a, b) a = a or 0 b = b or 1 return a + r.gen() * (b - a) end,
})
Random = table.freeze({
	new = function(seed)
		-- простий лінійний генератор: той самий seed дає ту саму послідовність
		local s = (seed or math.random(1, 2 ^ 30)) % 2147483647
		if s <= 0 then s += 2147483646 end
		local function nextNum() s = s * 48271 % 2147483647 return (s - 1) / 2147483646 end
		nextNum()
		return setmetatable({ gen = function(a, b)
			local x = nextNum()
			if a then return math.min(b, a + floor(x * (b - a + 1))) end
			return x
		end }, RNmt)
	end,
})

RaycastParams = { new = function() return { FilterDescendantsInstances = {}, FilterType = enums.RaycastFilterType.Exclude, IgnoreWater = false, RespectCanCollide = false } end }
end

