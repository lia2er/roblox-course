-- ================================================================ планувальник потоків

local now = 0
local ctx = "server" -- хто зараз виконує код: server або client
local ctxOf = setmetatable({}, { __mode = "k" })
local timers, seq = {}, 0
local running = coroutine.running

local function errText(e) return if rawtype(e) == "string" then e else tostring(e) end
local errorCount = 0
local function report(e) errorCount += 1 host("err", errText(e)) end

local function resume(co, ...)
	local prev = ctx
	ctx = ctxOf[co] or prev
	local ok, e = coroutine.resume(co, ...)
	ctx = prev
	if not ok then report(e) end
	return ok
end
local function start(fn, c, ...)
	local co = if rawtype(fn) == "thread" then fn else coroutine.create(fn)
	ctxOf[co] = ctxOf[co] or c or ctx
	resume(co, ...)
	return co
end
local function at(t, fn, c, ...)
	seq += 1
	local item = { t = t, seq = seq, fn = fn, c = c or ctx, args = table.pack(...) }
	table.insert(timers, item)
	return item
end
local function runTimers()
	if #timers == 0 then return end
	local due, rest = {}, {}
	for _, it in timers do table.insert(if it.t <= now + 1e-9 then due else rest, it) end
	if #due == 0 then return end
	timers = rest
	table.sort(due, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.seq < b.seq end)
	for _, it in due do
		if it.dead then continue end
		if it.co then
			if coroutine.status(it.co) == "suspended" then resume(it.co, now - it.since) end
		else
			it.co2 = start(it.fn, it.c, table.unpack(it.args, 1, it.args.n))
		end
	end
end
local function sleep(t)
	local co = running()
	ctxOf[co] = ctxOf[co] or ctx
	seq += 1
	table.insert(timers, { t = now + math.max(t or 0, 0.001), seq = seq, co = co, since = now })
	return coroutine.yield()
end
local function needFn(f, name)
	if rawtype(f) ~= "function" and rawtype(f) ~= "thread" then
		error(fmt("invalid argument #1 to '%s' (function or thread expected, got %s)", name, typeofX(f)), 3)
	end
end

task = table.freeze({
	wait = function(t)
		if t ~= nil then expect(t, "number", "wait", 1) end
		return sleep(t)
	end,
	spawn = function(f, ...) needFn(f, "spawn") return start(f, nil, ...) end,
	defer = function(f, ...) needFn(f, "defer") at(now, f, nil, ...) end,
	delay = function(t, f, ...)
		expect(t, "number", "delay", 1)
		if rawtype(f) ~= "function" and rawtype(f) ~= "thread" then
			error("invalid argument #2 to 'delay' (function or thread expected, got " .. typeofX(f) .. ")", 2)
		end
		local co = if rawtype(f) == "thread" then f else coroutine.create(f)
		ctxOf[co] = ctx
		at(now + t, co, nil, ...)
		return co
	end,
	cancel = function(co)
		expect(co, "thread", "cancel", 1)
		for _, it in timers do if it.co == co or it.fn == co then it.dead = true end end
		if coroutine.status(co) == "suspended" then coroutine.close(co) end
	end,
})
wait = function(t) return sleep(t or 0.03), now end
spawn = function(f) at(now, f) end
delay = function(t, f) at(now + t, f) end
time = function() return now end
tick = function() return 1767225600 + now end
os = setmetatable({ clock = function() return now end, time = function() return 1767225600 + floor(now) end }, { __index = os })

local showDepth
local function show(v, depth)
	if rawtype(v) == "string" then return '"' .. v .. '"' end
	if rawtype(v) ~= "table" or typeofX(v) ~= "table" then return tostring(v) end
	local mt = getmetatable(v)
	if rawtype(mt) == "table" and mt.__tostring then return tostring(v) end
	depth = depth or 0
	if depth > 3 then return "{...}" end
	local parts, n = {}, #v
	for i = 1, math.min(n, 40) do table.insert(parts, show(v[i], depth + 1)) end
	local keys = {}
	for k in v do if not (rawtype(k) == "number" and k >= 1 and k <= n and k == floor(k)) then table.insert(keys, k) end end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, k in keys do
		local ks = if rawtype(k) == "string" and string.match(k, "^[%a_][%w_]*$") then k else "[" .. show(k, depth + 1) .. "]"
		table.insert(parts, ks .. " = " .. show(v[k], depth + 1))
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

local outputLog = {}
local function emit(kind, ...)
	local t = table.pack(...)
	for i = 1, t.n do t[i] = if rawtype(t[i]) == "string" then t[i] else show(t[i]) end
	local s = table.concat(t, " ")
	if #outputLog < 5000 then table.insert(outputLog, s) end
	host(kind, s)
end
print = function(...) emit("out", ...) end
warn = function(...) emit("warn", ...) end

-- ================================================================ сигнали

local SignalM, SignalMt, ConnMt = {}, {}, {}
TYPENAME[SignalMt] = "RBXScriptSignal"
TYPENAME[ConnMt] = "RBXScriptConnection"
local ConnM = {}
function ConnM.Disconnect(c) c.Connected = false end
ConnMt.__index = ConnM
SignalMt.__index = function(s, k)
	return SignalM[k] or error(fmt("%s is not a valid member of RBXScriptSignal", tostring(k)), 2)
end
SignalMt.__tostring = function(s) return "Signal " .. rawget(s, "name") end

local function newSignal(name) return setmetatable({ name = name, conns = {} }, SignalMt) end
local function connect(s, fn, once)
	if rawtype(fn) ~= "function" then
		error("Attempt to connect failed: Passed value is not a function", 3)
	end
	local c = setmetatable({ Connected = true, fn = fn, ctx = ctx, once = once }, ConnMt)
	table.insert(rawget(s, "conns"), c)
	local hook = rawget(s, "onConnect")
	if hook then hook(c) end
	return c
end
function SignalM.Connect(s, fn) return connect(s, fn) end
function SignalM.Once(s, fn) return connect(s, fn, true) end
function SignalM.Wait(s)
	local co = running()
	ctxOf[co] = ctxOf[co] or ctx
	table.insert(rawget(s, "conns"), setmetatable({ Connected = true, co = co, ctx = ctx, once = true }, ConnMt))
	return coroutine.yield()
end
-- scope: nil — почують усі, "server"/"client" — лише слухачі з того боку
local function fire(s, scope, ...)
	if not s then return end
	local conns = rawget(s, "conns")
	if #conns == 0 then return end
	local copy, keep = table.clone(conns), {}
	for _, c in copy do
		if c.Connected and (scope == nil or c.ctx == scope) then
			if c.once then c.Connected = false end
			if c.co then
				if coroutine.status(c.co) == "suspended" then resume(c.co, ...) end
			else
				start(c.fn, c.ctx, ...)
			end
		end
	end
	for _, c in rawget(s, "conns") do if c.Connected then table.insert(keep, c) end end
	s.conns = keep
end

-- ================================================================ класи

local classes = {}
local function class(name, base, def)
	local c = { name = name, base = base, props = {}, methods = {}, events = {}, abstract = def.abstract, is = { [name] = true } }
	if base then
		local b = classes[base]
		for _, k in { "props", "methods", "events", "is" } do for n, v in b[k] do c[k][n] = v end end
	end
	for k, v in def.props or {} do c.props[k] = v end
	for _, e in def.events or {} do c.events[e] = true end
	classes[name] = c
	return c
end

local D = setmetatable({}, { __mode = "k" }) -- об'єкт -> внутрішній запис
local InstMt = {}
TYPENAME[InstMt] = "Instance"
local nextId = 0
local treeDirty, guiDirty, worldDirty, worldVersion = true, true, true, 0
local dirtyParts = {}
local world = {} -- усі BasePart усередині Workspace

local function view(r, k)
	if ctx == "client" and r.c then
		local v = r.c[k]
		if v ~= nil then return v end
	end
	return r.p[k]
end

local function fullName(r)
	local parts = {}
	while r and r.class.name ~= "DataModel" do
		table.insert(parts, 1, r.p.Name)
		r = r.parent
	end
	return table.concat(parts, ".")
end

local function hidden(r)
	return (ctx == "server" and r.clientOnly) or (ctx == "client" and r.gone)
end
local function kids(r)
	local out = {}
	if ctx == "client" and r.serverOnlyContent then return out end
	for _, k in r.children do if not hidden(k) then table.insert(out, k) end end
	return out
end
local function childNamed(r, name)
	if ctx == "client" and r.serverOnlyContent then return nil end
	for _, k in r.children do if k.p.Name == name and not hidden(k) then return k end end
	return nil
end

local function signal(r, name)
	local s = r.sig[name]
	if not s then
		s = newSignal(name)
		r.sig[name] = s
	end
	return s
end

local function under(r, a)
	while r do
		if r == a then return true end
		r = r.parent
	end
	return false
end

local game_, workspace_, players_, tagSignal
local localPlayer -- запис локального гравця

local function touchPart(r)
	r.bb = nil
	r.asleep = nil
	worldVersion += 1
	dirtyParts[r] = true
end

-- Чи «належить» об'єкт клієнту: такі зміни не вважаються локальною підміною.
local function clientOwned(r)
	if r.clientOnly or r.charOf == localPlayer and r.class.is.BasePart then return true end
	local a = r
	while a do
		if a.class.name == "PlayerGui" or a.class.name == "Camera" or a.clientOnly then return true end
		a = a.parent
	end
	return false
end

local function changed(r, k, scope)
	if r.class.is.BasePart then touchPart(r) end
	if r.class.is.GuiBase then guiDirty = true end
	if k == "Name" then treeDirty = true end
	local s = r.sig["prop:" .. k]
	if s then fire(s, scope) end
	local ch = r.sig.Changed
	if ch then
		if r.class.is.ValueBase then
			if k == "Value" then fire(ch, scope, view(r, "Value")) end
		else fire(ch, scope, k) end
	end
end

local function store(r, k, v)
	if ctx == "client" and not clientOwned(r) then
		if view(r, k) == v then return end
		r.c = r.c or {}
		r.c[k] = v
		changed(r, k, "client")
		return
	end
	if r.c then r.c[k] = nil end
	local old = r.p[k]
	if old == v and typeofX(old) == typeofX(v) then return end
	r.p[k] = v
	changed(r, k)
end

local function convert(r, k, v, t)
	local got = typeofX(v)
	if t == "any" then return v end
	if t == got then return v end
	if t == "string" and got == "number" then return num(v) end
	if t == "Instance" and v == nil then return nil end
	if t == "BrickColor" and got == "string" then return BrickColor.new(v) end
	local en = string.match(t, "^Enum%.(%w+)$")
	if en then
		if got == "EnumItem" and v.enum == enums[en] then return v end
		if got == "string" then
			local it = rawget(enums[en], "items")[v]
			if it then return it end
		end
		error(fmt("Unable to assign property %s. EnumItem of type %s expected, got %s", k, en, if got == "EnumItem" then tostring(v) else got), 3)
	end
	error(fmt("Unable to assign property %s. %s expected, got %s", k, t, got), 3)
end

local setParent, destroy, remoteSignal, setHealth

InstMt.__index = function(o, k)
	local r = D[o]
	local cl = r.class
	if k == "Parent" then
		local p = r.parent
		return if p and not (ctx == "client" and r.gone) then p.obj else nil
	elseif k == "ClassName" then return cl.name end
	local prop = cl.props[k]
	if prop then
		if prop.get then return prop.get(r) end
		return view(r, k)
	end
	local m = cl.methods[k]
	if m then return m end
	if cl.events[k] then return if cl.is.RemoteEvent then remoteSignal(r, k) else signal(r, k) end
	local c = rawtype(k) == "string" and childNamed(r, k)
	if c then return c.obj end
	error(fmt('%s is not a valid member of %s "%s"', tostring(k), cl.name, fullName(r)), 2)
end
InstMt.__newindex = function(o, k, v)
	local r = D[o]
	if k == "Parent" then
		if v ~= nil and typeofX(v) ~= "Instance" then
			error(fmt("Unable to assign property Parent. Instance expected, got %s", typeofX(v)), 2)
		end
		if r.destroyed or r.locked then
			error(fmt("The Parent property of %s is locked, current parent: %s, new parent %s", r.p.Name,
				if r.parent then r.parent.p.Name else "NULL", if v then v.Name else "NULL"), 2)
		end
		local p = v and D[v]
		if p and under(p, r) then
			error(fmt("Attempt to set %s as its own parent", r.p.Name), 2)
		end
		setParent(r, p)
		return
	end
	local prop = r.class.props[k]
	if not prop then
		error(fmt('%s is not a valid member of %s "%s"', tostring(k), r.class.name, fullName(r)), 2)
	end
	if prop.readonly then error(fmt("Unable to assign property %s. Property is read only", k), 2) end
	v = convert(r, k, v, prop[1])
	if prop.set then prop.set(r, v) else store(r, k, v) end
end
InstMt.__tostring = function(o) return D[o].p.Name end
InstMt.__eq = function(a, b) return rawequal(a, b) end
-- тексти помилок як у Roblox: «on Instance and number», а не «on table and number»
for _, op in { "add", "sub", "mul", "div", "mod", "pow", "idiv" } do
	InstMt["__" .. op] = function(a, b) error(fmt("attempt to perform arithmetic (%s) on %s and %s", op, typeofX(a), typeofX(b)), 2) end
end
InstMt.__unm = function(a) error("attempt to perform arithmetic (unm) on Instance", 2) end
InstMt.__concat = function(a, b) error(fmt("attempt to concatenate %s with %s", typeofX(a), typeofX(b)), 2) end
InstMt.__len = function(a) error("attempt to get length of an Instance value", 2) end
InstMt.__call = function(a) error("attempt to call an Instance value", 2) end

local function create(name)
	local cl = classes[name]
	nextId += 1
	local obj = setmetatable({}, InstMt)
	local r = { id = nextId, obj = obj, class = cl, p = {}, children = {}, sig = {}, clientOnly = ctx == "client" or nil }
	for k, d in cl.props do r.p[k] = d[2] end
	r.p.Name = cl.defaultName or name
	D[obj] = r
	return r
end
local function make(name, props, parent)
	local r = create(name)
	for k, v in props or {} do r.p[k] = v end
	if parent then setParent(r, parent) end
	return r
end

local function eachDescendant(r, fn)
	for _, c in r.children do
		fn(c)
		eachDescendant(c, fn)
	end
end

local function setInWorld(r, yes)
	if r.class.is.BasePart then
		if yes then world[r] = true else world[r] = nil end
		worldDirty = true
		touchPart(r)
	end
	for _, c in r.children do setInWorld(c, yes) end
end

function setParent(r, p)
	local old = r.parent
	if old == p then return end
	if ctx == "client" and not r.clientOnly and not clientOwned(r) then
		if p == nil then -- клієнт прибрав серверний об'єкт лише в себе
			r.gone = true
			setInWorld(r, false)
			treeDirty = true
			return
		end
	end
	if old then
		local i = table.find(old.children, r)
		if i then table.remove(old.children, i) end
		r.parent = nil
		fire(old.sig.ChildRemoved, nil, r.obj)
	end
	r.parent = p
	treeDirty = true
	guiDirty = true
	local inside = p ~= nil and workspace_ ~= nil and under(p, workspace_)
	if p then table.insert(p.children, r) end
	if inside ~= (r.inWorld or false) then
		r.inWorld = inside
		setInWorld(r, inside)
	end
	if p then
		fire(p.sig.ChildAdded, nil, r.obj)
		local a = p
		while a do
			if a.sig.DescendantAdded then
				fire(a.sig.DescendantAdded, nil, r.obj)
				eachDescendant(r, function(c) fire(a.sig.DescendantAdded, nil, c.obj) end)
			end
			a = a.parent
		end
		if tagSignal then
			tagSignal(r)
			eachDescendant(r, tagSignal)
		end
	end
	fire(r.sig.AncestryChanged, nil, r.obj, p and p.obj)
	local s = r.sig["prop:Parent"]
	if s then fire(s) end
end

function destroy(r)
	if r.destroyed or r.locked then return end
	if ctx == "client" and not r.clientOnly and not clientOwned(r) then
		setParent(r, nil)
		return
	end
	fire(r.sig.Destroying)
	setParent(r, nil)
	r.destroyed = true
	for _, c in table.clone(r.children) do destroy(c) end
	for _, s in r.sig do
		for _, c in rawget(s, "conns") do c.Connected = false end
		s.conns = {}
	end
end

-- ================================================================ методи Instance

local function P(t, default, extra)
	local d = { t, default }
	for k, v in extra or {} do d[k] = v end
	return d
end
local function self_(o, name)
	if typeofX(o) ~= "Instance" then
		error(fmt("Expected ':' not '.' calling member function %s", name), 3)
	end
	return D[o]
end
local function str(v, name)
	if rawtype(v) ~= "string" then error(fmt("invalid argument #1 to '%s' (string expected, got %s)", name, typeofX(v)), 3) end
	return v
end

class("Instance", nil, {
	abstract = true,
	props = { Name = P("string", "Instance"), Archivable = P("boolean", true) },
	events = { "ChildAdded", "ChildRemoved", "DescendantAdded", "DescendantRemoving", "AncestryChanged", "Changed", "Destroying", "AttributeChanged" },
})
local IM = classes.Instance.methods

function IM.FindFirstChild(o, name, recursive)
	local r = self_(o, "FindFirstChild")
	str(name, "FindFirstChild")
	local c = childNamed(r, name)
	if c then return c.obj end
	if recursive then
		for _, k in kids(r) do
			local f = IM.FindFirstChild(k.obj, name, true)
			if f then return f end
		end
	end
	return nil
end
function IM.FindFirstChildOfClass(o, cn)
	for _, c in kids(self_(o, "FindFirstChildOfClass")) do if c.class.name == cn then return c.obj end end
	return nil
end
function IM.FindFirstChildWhichIsA(o, cn, recursive)
	for _, c in kids(self_(o, "FindFirstChildWhichIsA")) do
		if c.class.is[cn] then return c.obj end
		if recursive then
			local f = IM.FindFirstChildWhichIsA(c.obj, cn, true)
			if f then return f end
		end
	end
	return nil
end
function IM.FindFirstAncestor(o, name)
	local r = self_(o, "FindFirstAncestor").parent
	while r do if r.p.Name == name then return r.obj end r = r.parent end
	return nil
end
function IM.FindFirstAncestorOfClass(o, cn)
	local r = self_(o, "FindFirstAncestorOfClass").parent
	while r do if r.class.name == cn then return r.obj end r = r.parent end
	return nil
end
function IM.FindFirstAncestorWhichIsA(o, cn)
	local r = self_(o, "FindFirstAncestorWhichIsA").parent
	while r do if r.class.is[cn] then return r.obj end r = r.parent end
	return nil
end
function IM.WaitForChild(o, name, timeout)
	local r = self_(o, "WaitForChild")
	str(name, "WaitForChild")
	local t0, warned = now, false
	while true do
		local c = childNamed(r, name)
		if c then return c.obj end
		if timeout and now - t0 >= timeout then return nil end
		if not timeout and not warned and now - t0 > 5 then
			warned = true
			host("warn", fmt("Infinite yield possible on '%s:WaitForChild(\"%s\")'", fullName(r), name))
		end
		sleep(0)
	end
end
function IM.GetChildren(o)
	local out = {}
	for i, c in kids(self_(o, "GetChildren")) do out[i] = c.obj end
	return out
end
function IM.GetDescendants(o)
	local out = {}
	local function walk(r) for _, c in kids(r) do table.insert(out, c.obj) walk(c) end end
	walk(self_(o, "GetDescendants"))
	return out
end
function IM.IsA(o, cn) return self_(o, "IsA").class.is[cn] == true end
function IM.IsDescendantOf(o, a)
	local r = self_(o, "IsDescendantOf")
	return a ~= nil and r ~= D[a] and under(r, D[a])
end
function IM.IsAncestorOf(o, b) return b ~= nil and IM.IsDescendantOf(b, o) end
function IM.GetFullName(o) return fullName(self_(o, "GetFullName")) end
function IM.Destroy(o) destroy(self_(o, "Destroy")) end
function IM.Remove(o) setParent(self_(o, "Remove"), nil) end
function IM.ClearAllChildren(o) for _, c in table.clone(self_(o, "ClearAllChildren").children) do destroy(c) end end
local function clone(r, map)
	if not r.p.Archivable then return nil end
	local n = create(r.class.name)
	map[r] = n
	for k in r.class.props do n.p[k] = view(r, k) end
	n.p.Name = r.p.Name
	n.attrs = r.attrs and table.clone(r.attrs)
	n.tags = r.tags and table.clone(r.tags)
	n.loader = r.loader
	for _, c in kids(r) do
		local k = clone(c, map)
		if k then setParent(k, n) end
	end
	return n
end
function IM.Clone(o)
	local map = {}
	local n = clone(self_(o, "Clone"), map)
	if not n then return nil end
	for _, copy in map do -- посилання на кшталт PrimaryPart мають вести на копію
		for k, d in copy.class.props do
			local v = copy.p[k]
			if d[1] == "Instance" and v and map[D[v]] then copy.p[k] = map[D[v]].obj end
		end
	end
	return n.obj
end
function IM.GetPropertyChangedSignal(o, k)
	local r = self_(o, "GetPropertyChangedSignal")
	if k ~= "Parent" and not r.class.props[str(k, "GetPropertyChangedSignal")] then
		error(fmt("%s is not a valid property name.", k), 2)
	end
	return signal(r, "prop:" .. k)
end
function IM.SetAttribute(o, k, v)
	local r = self_(o, "SetAttribute")
	str(k, "SetAttribute")
	local t = typeofX(v)
	if t == "table" or t == "Instance" or t == "function" then error(fmt("%s is not a supported attribute type", t), 2) end
	r.attrs = r.attrs or {}
	if r.attrs[k] == v then return end
	r.attrs[k] = v
	treeDirty = true
	fire(r.sig["attr:" .. k])
	fire(r.sig.AttributeChanged, nil, k)
end
function IM.GetAttribute(o, k)
	local r = self_(o, "GetAttribute")
	return r.attrs and r.attrs[str(k, "GetAttribute")]
end
function IM.GetAttributes(o) return table.clone(self_(o, "GetAttributes").attrs or {}) end
function IM.GetAttributeChangedSignal(o, k) return signal(self_(o, "GetAttributeChangedSignal"), "attr:" .. k) end

Instance = table.freeze({
	new = function(cn, parent)
		if rawtype(cn) ~= "string" then error("invalid argument #1 to 'new' (string expected, got " .. typeofX(cn) .. ")", 2) end
		local cl = classes[cn]
		if not cl or cl.abstract then error(fmt('Unable to create an Instance of type "%s"', cn), 2) end
		local r = create(cn)
		if parent ~= nil then r.obj.Parent = parent end
		return r.obj
	end,
})

-- ================================================================ 3D-об'єкти

local stone = rgb(163, 162, 165)
class("PVInstance", "Instance", { abstract = true })
local function moveCf(r, c) store(r, "CFrame", c) end
class("BasePart", "PVInstance", {
	abstract = true,
	props = {
		CFrame = P("CFrame", cfpos(0, 0, 0)), Size = P("Vector3", v3(4, 1, 2), { set = function(r, v)
			store(r, "Size", v3(math.max(v.x, 0.05), math.max(v.y, 0.05), math.max(v.z, 0.05)))
		end }),
		Color = P("Color3", stone), Material = P("Enum.Material", enums.Material.Plastic),
		Transparency = P("number", 0), Reflectance = P("number", 0), CastShadow = P("boolean", true),
		Anchored = P("boolean", false), CanCollide = P("boolean", true), CanTouch = P("boolean", true), CanQuery = P("boolean", true),
		Massless = P("boolean", false), Locked = P("boolean", false),
		Position = P("Vector3", nil, { get = function(r) local c = view(r, "CFrame") return v3(c.x, c.y, c.z) end,
			set = function(r, v) local c = view(r, "CFrame") moveCf(r, cf(v.x, v.y, v.z, c.a, c.b, c.c, c.d, c.e, c.f, c.g, c.h, c.i)) end }),
		Orientation = P("Vector3", nil, { get = function(r) local x, y, z = cftoorient(view(r, "CFrame")) return v3(deg(x), deg(y), deg(z)) end,
			set = function(r, v) local c = view(r, "CFrame") local o = cforient(rad(v.x), rad(v.y), rad(v.z)) moveCf(r, cf(c.x, c.y, c.z, o.a, o.b, o.c, o.d, o.e, o.f, o.g, o.h, o.i)) end }),
		Rotation = P("Vector3", nil, { get = function(r) local x, y, z = cftoorient(view(r, "CFrame")) return v3(deg(x), deg(y), deg(z)) end,
			set = function(r, v) r.obj.Orientation = v end }),
		BrickColor = P("BrickColor", nil, { get = function(r) return nearestBrick(view(r, "Color")) end, set = function(r, v) store(r, "Color", v.color) end }),
		AssemblyLinearVelocity = P("Vector3", nil, { get = function(r) return v3(r.vx or 0, r.vy or 0, r.vz or 0) end,
			set = function(r, v) r.vx, r.vy, r.vz = v.x, v.y, v.z r.asleep = nil r.pushed = true end }),
		Mass = P("number", nil, { readonly = true, get = function(r) local s = view(r, "Size") return s.x * s.y * s.z * 0.7 end }),
	},
	events = { "Touched", "TouchEnded" },
})
local BPM = classes.BasePart.methods
function BPM.GetPivot(o) return o.CFrame end
function BPM.PivotTo(o, c) o.CFrame = expect(c, "CFrame", "PivotTo", 1) end
function BPM.GetMass(o) return o.Mass end
function BPM.ApplyImpulse(o, v)
	local r = self_(o, "ApplyImpulse")
	local m = math.max(r.obj.Mass, 0.01)
	r.vx, r.vy, r.vz = (r.vx or 0) + v.x / m, (r.vy or 0) + v.y / m, (r.vz or 0) + v.z / m
	r.asleep, r.pushed = nil, true
end
class("Part", "BasePart", { props = { Shape = P("Enum.PartType", enums.PartType.Block) } })
class("WedgePart", "BasePart", {})
class("MeshPart", "BasePart", {})
class("SpawnLocation", "Part", { props = { Duration = P("number", 0), Enabled = P("boolean", true), Neutral = P("boolean", true), Size = P("Vector3", v3(12, 1, 12)) } })
classes.Part.props.Size = P("Vector3", v3(4, 1, 2), { set = classes.BasePart.props.Size.set })

class("Model", "PVInstance", { props = { PrimaryPart = P("Instance", nil) } })
local MM = classes.Model.methods
local function modelParts(r)
	local out = {}
	eachDescendant(r, function(c) if c.class.is.BasePart then table.insert(out, c) end end)
	return out
end
local function pivotPart(r)
	local pp = r.p.PrimaryPart
	return if pp then D[pp] else modelParts(r)[1]
end
function MM.GetPivot(o)
	local p = pivotPart(self_(o, "GetPivot"))
	return if p then view(p, "CFrame") else cfpos(0, 0, 0)
end
function MM.PivotTo(o, c)
	local r = self_(o, "PivotTo")
	expect(c, "CFrame", "PivotTo", 1)
	local p = pivotPart(r)
	if not p then return end
	local inv = cfinv(view(p, "CFrame"))
	for _, q in modelParts(r) do moveCf(q, cfmul(c, cfmul(inv, view(q, "CFrame")))) end
end
function MM.SetPrimaryPartCFrame(o, c) MM.PivotTo(o, c) end
function MM.MoveTo(o, v)
	local p = MM.GetPivot(o)
	MM.PivotTo(o, p - p.Position + v)
end
function MM.GetExtentsSize(o)
	local lo, hi = v3(1e9, 1e9, 1e9), v3(-1e9, -1e9, -1e9)
	for _, q in modelParts(self_(o, "GetExtentsSize")) do
		local c, s = view(q, "CFrame"), view(q, "Size")
		lo = v3(math.min(lo.x, c.x - s.x / 2), math.min(lo.y, c.y - s.y / 2), math.min(lo.z, c.z - s.z / 2))
		hi = v3(math.max(hi.x, c.x + s.x / 2), math.max(hi.y, c.y + s.y / 2), math.max(hi.z, c.z + s.z / 2))
	end
	return hi - lo
end
class("Folder", "Instance", {})
class("Configuration", "Instance", {})
class("Attachment", "Instance", { props = { CFrame = P("CFrame", cfpos(0, 0, 0)), Position = P("Vector3", v3(0, 0, 0)) } })
class("Camera", "PVInstance", { props = { CFrame = P("CFrame", cfpos(0, 10, 20)), FieldOfView = P("number", 70), CameraSubject = P("Instance", nil), ViewportSize = P("Vector2", v2(960, 540)) } })

-- Ефекти: у симуляторі їх не видно, але властивості можна читати й міняти.
do
class("Light", "Instance", { abstract = true, props = { Brightness = P("number", 1), Color = P("Color3", c3(1, 1, 1)), Enabled = P("boolean", true), Shadows = P("boolean", false) } })
class("PointLight", "Light", { props = { Range = P("number", 8) } })
class("SpotLight", "Light", { props = { Range = P("number", 16), Angle = P("number", 90) } })
class("ParticleEmitter", "Instance", { props = { Enabled = P("boolean", true), Rate = P("number", 20), Texture = P("string", ""), Color = P("any", nil) } })
classes.ParticleEmitter.methods.Emit = function(o, n) D[o].emitted = (D[o].emitted or 0) + (n or 16) end
class("Fire", "Instance", { props = { Enabled = P("boolean", true), Size = P("number", 5), Heat = P("number", 9) } })
class("Highlight", "Instance", { props = { FillColor = P("Color3", c3(1, 0, 0)), OutlineColor = P("Color3", c3(1, 1, 1)), FillTransparency = P("number", 0.5), Enabled = P("boolean", true), Adornee = P("Instance", nil) } })
class("Sound", "Instance", {
	props = { SoundId = P("string", ""), Volume = P("number", 0.5), Looped = P("boolean", false), PlaybackSpeed = P("number", 1), Playing = P("boolean", false), IsPlaying = P("boolean", false, { readonly = true }) },
	events = { "Ended", "Played" },
})
classes.Sound.methods.Play = function(o) local r = D[o] r.played = (r.played or 0) + 1 r.p.IsPlaying = true r.p.Playing = true fire(r.sig.Played) at(now + 1, function() r.p.IsPlaying = r.p.Looped r.p.Playing = r.p.Looped if not r.p.Looped then fire(r.sig.Ended) end end) end
classes.Sound.methods.Stop = function(o) local r = D[o] r.p.IsPlaying = false r.p.Playing = false end
end

-- ================================================================ значення, скрипти, віддалені події
local deliver, onlyFrom
do

class("ValueBase", "Instance", { abstract = true })
for name, d in { IntValue = { "number", 0 }, NumberValue = { "number", 0 }, StringValue = { "string", "" }, BoolValue = { "boolean", false },
	ObjectValue = { "Instance", nil }, Color3Value = { "Color3", c3(0, 0, 0) }, Vector3Value = { "Vector3", v3(0, 0, 0) }, CFrameValue = { "CFrame", cfpos(0, 0, 0) } } do
	local c = class(name, "ValueBase", { props = { Value = P(d[1], d[2]) } })
	c.defaultName = "Value"
	if name == "IntValue" then c.props.Value.set = function(r, v) store(r, "Value", if v >= 0 then floor(v + 0.5) else -floor(-v + 0.5)) end end
end
class("LuaSourceContainer", "Instance", { abstract = true })
class("Script", "LuaSourceContainer", { props = { Enabled = P("boolean", true), Disabled = P("boolean", false), RunContext = P("Enum.RunContext", enums.RunContext.Legacy) } })
class("LocalScript", "Script", {})
class("ModuleScript", "LuaSourceContainer", {})

-- Дані між сервером і клієнтом копіюються: функції та метатаблиці мережею не передаються.
local function pack(v, seen)
	if rawtype(v) == "table" and typeofX(v) == "table" then
		local out = {}
		for k, x in v do out[k] = pack(x) end
		return out
	elseif rawtype(v) == "function" or rawtype(v) == "thread" then return nil end
	return v
end
local function packAll(...)
	local t = table.pack(...)
	for i = 1, t.n do t[i] = pack(t[i]) end
	return t
end
local NET = 0.05 -- затримка мережі в секундах

function remoteSignal(r, name)
	local s = signal(r, name)
	if not rawget(s, "onConnect") then
		s.queue = {}
		s.onConnect = function()
			local q = rawget(s, "queue")
			s.queue = {}
			for _, a in q do at(now, function() fire(s, nil, table.unpack(a, 1, a.n)) end) end
		end
	end
	return s
end
function deliver(r, name, scope, args)
	at(now + NET, function()
		local s = remoteSignal(r, name)
		if #rawget(s, "conns") == 0 then table.insert(rawget(s, "queue"), args) return end
		fire(s, scope, table.unpack(args, 1, args.n))
	end)
end
function onlyFrom(side, name)
	if ctx ~= side then error(fmt("%s can only be called from the %s", name, side), 3) end
end
class("RemoteEvent", "Instance", { events = { "OnServerEvent", "OnClientEvent" } })
local REM = classes.RemoteEvent.methods
function REM.FireServer(o, ...)
	onlyFrom("client", "FireServer")
	local r = self_(o, "FireServer")
	r.sent = (r.sent or 0) + 1
	r.last = packAll(...)
	deliver(r, "OnServerEvent", "server", table.pack(localPlayer.obj, table.unpack(r.last, 1, r.last.n)))
end
local function toClient(r, plr, args)
	r.log = r.log or {}
	table.insert(r.log, { player = plr, args = args })
	if D[plr] == localPlayer then deliver(r, "OnClientEvent", "client", args) end
end
function REM.FireClient(o, plr, ...)
	onlyFrom("server", "FireClient")
	if typeofX(plr) ~= "Instance" or D[plr].class.name ~= "Player" then error("FireClient: player argument must be a Player object", 2) end
	toClient(self_(o, "FireClient"), plr, packAll(...))
end
function REM.FireAllClients(o, ...)
	onlyFrom("server", "FireAllClients")
	for _, p in players_.children do if p.class.name == "Player" then toClient(self_(o, "FireAllClients"), p.obj, packAll(...)) end end
end
class("RemoteFunction", "Instance", { props = { OnServerInvoke = P("any", nil), OnClientInvoke = P("any", nil) } })
local function invoke(r, plr, ...)
	local args = packAll(...)
	local co, result = running(), nil
	ctxOf[co] = ctxOf[co] or ctx
	at(now + NET, function()
		while not r.p.OnServerInvoke do sleep(0) end
		result = table.pack(pcall(r.p.OnServerInvoke, plr, table.unpack(args, 1, args.n)))
		at(now + NET, function() resume(co) end)
	end, "server")
	coroutine.yield()
	if not result[1] then error(result[2], 0) end
	local out = packAll(table.unpack(result, 2, result.n))
	return table.unpack(out, 1, out.n)
end
classes.RemoteFunction.methods.InvokeServer = function(o, ...)
	onlyFrom("client", "InvokeServer")
	return invoke(self_(o, "InvokeServer"), localPlayer.obj, ...)
end
class("BindableEvent", "Instance", { events = { "Event" } })
classes.BindableEvent.methods.Fire = function(o, ...) fire(D[o].sig.Event, nil, ...) end
end

-- ================================================================ взаємодія та GUI
do

class("ClickDetector", "Instance", { props = { MaxActivationDistance = P("number", 32) }, events = { "MouseClick", "MouseHoverEnter", "MouseHoverLeave" } })
class("ProximityPrompt", "Instance", {
	props = { ActionText = P("string", "Interact"), ObjectText = P("string", ""), KeyboardKeyCode = P("Enum.KeyCode", enums.KeyCode.E), HoldDuration = P("number", 0),
		MaxActivationDistance = P("number", 10), Enabled = P("boolean", true), RequiresLineOfSight = P("boolean", true) },
	events = { "Triggered", "TriggerEnded", "PromptShown", "PromptHidden" },
})
class("GuiBase", "Instance", { abstract = true })
class("ScreenGui", "GuiBase", { props = { Enabled = P("boolean", true), ResetOnSpawn = P("boolean", true), DisplayOrder = P("number", 0), IgnoreGuiInset = P("boolean", false), ZIndexBehavior = P("Enum.ZIndexBehavior", enums.ZIndexBehavior.Sibling) } })
class("GuiObject", "GuiBase", {
	abstract = true,
	props = { Position = P("UDim2", u2(0, 0, 0, 0)), Size = P("UDim2", u2(0, 100, 0, 100)), AnchorPoint = P("Vector2", v2(0, 0)), Visible = P("boolean", true),
		BackgroundColor3 = P("Color3", rgb(163, 162, 165)), BackgroundTransparency = P("number", 0), BorderSizePixel = P("number", 1), BorderColor3 = P("Color3", rgb(27, 42, 53)), ZIndex = P("number", 1),
		LayoutOrder = P("number", 0), Rotation = P("number", 0), ClipsDescendants = P("boolean", false), Active = P("boolean", false) },
	events = { "MouseEnter", "MouseLeave" },
})
local TEXT = { Text = P("string", "Label"), TextColor3 = P("Color3", rgb(27, 42, 53)), TextSize = P("number", 14), TextScaled = P("boolean", false), TextTransparency = P("number", 0), TextWrapped = P("boolean", false),
	Font = P("Enum.Font", enums.Font.SourceSans), RichText = P("boolean", false), TextXAlignment = P("Enum.TextXAlignment", enums.TextXAlignment.Center), TextYAlignment = P("Enum.TextYAlignment", enums.TextYAlignment.Center) }
class("Frame", "GuiObject", {})
class("ScrollingFrame", "GuiObject", {})
class("ImageLabel", "GuiObject", { props = { Image = P("string", "") } })
class("GuiLabel", "GuiObject", { abstract = true })
class("TextLabel", "GuiLabel", { props = TEXT })
class("GuiButton", "GuiObject", { abstract = true, props = { AutoButtonColor = P("boolean", true) }, events = { "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up" } })
class("TextButton", "GuiButton", { props = TEXT })
classes.TextButton.props.Text = P("string", "Button")
class("ImageButton", "GuiButton", { props = { Image = P("string", "") } })
class("UIComponent", "GuiBase", { abstract = true })
class("UICorner", "UIComponent", { props = { CornerRadius = P("UDim", udim(0, 8)) } })
class("UIStroke", "UIComponent", { props = { Color = P("Color3", c3(0, 0, 0)), Thickness = P("number", 1), Transparency = P("number", 0) } })
class("UIPadding", "UIComponent", {})
class("UIListLayout", "UIComponent", { props = { Padding = P("UDim", udim(0, 0)), FillDirection = P("Enum.FillDirection", enums.FillDirection.Vertical), SortOrder = P("Enum.SortOrder", enums.SortOrder.LayoutOrder),
	HorizontalAlignment = P("Enum.HorizontalAlignment", enums.HorizontalAlignment.Left), VerticalAlignment = P("Enum.VerticalAlignment", enums.VerticalAlignment.Top) } })
end

-- ================================================================ гравці

class("Humanoid", "Instance", {
	props = {
		Health = P("number", 100, { set = function(r, v) setHealth(r, v) end }), MaxHealth = P("number", 100), WalkSpeed = P("number", 16), JumpPower = P("number", 50), JumpHeight = P("number", 7.2),
		UseJumpPower = P("boolean", false), Jump = P("boolean", false), MoveDirection = P("Vector3", v3(0, 0, 0), { readonly = true }), AutoRotate = P("boolean", true), DisplayName = P("string", ""),
		RootPart = P("Instance", nil, { readonly = true }), Sit = P("boolean", false), HipHeight = P("number", 0),
	},
	events = { "Died", "HealthChanged", "Running", "Jumping", "StateChanged", "MoveToFinished", "Touched" },
})
function setHealth(r, v)
	local max = view(r, "MaxHealth")
	v = math.clamp(v, 0, max)
	local old = r.p.Health
	if v == old or r.dead then return end
	r.p.Health = v
	changed(r, "Health")
	fire(r.sig.HealthChanged, nil, v)
	if v <= 0 and not r.dead then
		r.dead = true
		if r.onDied then r.onDied() end
		fire(r.sig.Died)
	end
end
local HM = classes.Humanoid.methods
function HM.TakeDamage(o, n)
	local r = self_(o, "TakeDamage")
	expect(n, "number", "TakeDamage", 1)
	setHealth(r, r.p.Health - n)
end
function HM.MoveTo(o, v) local r = self_(o, "MoveTo") r.goal = expect(v, "Vector3", "MoveTo", 1) r.goalAt = now end
function HM.ChangeState(o, s) if s.name == "Jumping" then D[o].p.Jump = true elseif s.name == "Dead" then setHealth(D[o], 0) end end
function HM.GetState(o) local r = D[o] return enums.HumanoidStateType[if r.dead then "Dead" elseif r.grounded == false then "Freefall" else "Running"] end

class("PlayerGui", "Instance", {})
class("Backpack", "Instance", {})
class("PlayerScripts", "Instance", {})
class("Player", "Instance", {
	abstract = true,
	props = { UserId = P("number", 0, { readonly = true }), DisplayName = P("string", ""), Character = P("Instance", nil), AccountAge = P("number", 100, { readonly = true }), RespawnLocation = P("Instance", nil), Team = P("Instance", nil) },
	events = { "CharacterAdded", "CharacterRemoving", "CharacterAppearanceLoaded", "Chatted", "Idled" },
})

-- ================================================================ служби

class("DataModel", "Instance", { abstract = true, props = { PlaceId = P("number", 0), JobId = P("string", "") } })
class("Workspace", "Model", { abstract = true, props = { Gravity = P("number", 196.2), FallenPartsDestroyHeight = P("number", -60), CurrentCamera = P("Instance", nil), DistributedGameTime = P("number", 0, { get = function() return now end }) } })
class("Players", "Instance", { abstract = true, events = { "PlayerAdded", "PlayerRemoving" }, props = { RespawnTime = P("number", 3), CharacterAutoLoads = P("boolean", true), MaxPlayers = P("number", 12),
	LocalPlayer = P("Instance", nil, { readonly = true, get = function() return if ctx == "client" and localPlayer then localPlayer.obj else nil end }) } })
class("Lighting", "Instance", { abstract = true, props = { ClockTime = P("number", 14), Brightness = P("number", 2), Ambient = P("Color3", rgb(70, 70, 70)), OutdoorAmbient = P("Color3", rgb(128, 128, 128)), FogEnd = P("number", 100000),
	TimeOfDay = P("string", nil, { get = function(r) local t = view(r, "ClockTime") return fmt("%02d:%02d:00", floor(t), floor(t % 1 * 60)) end, set = function(r, v) local h, m = string.match(v, "(%d+):(%d+)") store(r, "ClockTime", tonumber(h) + tonumber(m) / 60) end }) } })
for _, n in { "ReplicatedStorage", "ReplicatedFirst", "ServerStorage", "ServerScriptService", "StarterGui", "StarterPack", "StarterPlayer", "StarterPlayerScripts", "StarterCharacterScripts", "SoundService", "Teams" } do
	class(n, "Instance", { abstract = true })
end
for k, v in { CharacterWalkSpeed = 16, CharacterJumpHeight = 7.2, CharacterJumpPower = 50 } do classes.StarterPlayer.props[k] = P("number", v) end

game_ = make("DataModel", { Name = "Game" })
local services = {}
local function service(name, extra)
	local r = make(name, extra, game_)
	r.locked = true
	services[name] = r
	return r
end
workspace_ = service("Workspace")
players_ = service("Players")
local lighting_ = service("Lighting")
for _, n in { "ReplicatedFirst", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPack", "StarterPlayer", "SoundService", "Teams" } do service(n) end
services.ServerStorage.serverOnlyContent = true
services.ServerScriptService.serverOnlyContent = true
local sps = make("StarterPlayerScripts", nil, services.StarterPlayer)
make("StarterCharacterScripts", nil, services.StarterPlayer)
workspace_.p.CurrentCamera = make("Camera", nil, workspace_).obj

local function defService(name, def)
	def.abstract = true
	class(name, "Instance", def)
	service(name)
	return classes[name].methods
end
local DMM = classes.DataModel.methods
function DMM.GetService(o, name)
	self_(o, "GetService")
	str(name, "GetService")
	local s = services[name]
	if not s then error(fmt("'%s' is not a valid Service name", name), 2) end
	return s.obj
end
DMM.FindService = function(_, n) return services[n] and services[n].obj end
local closers = {}
function DMM.BindToClose(_, fn) onlyFrom("server", "BindToClose") table.insert(closers, fn) end
game = game_.obj
workspace = workspace_.obj
Game, Workspace = game, workspace

-- ---------------------------------------------------------------- Players
do
local PM = classes.Players.methods
function PM.GetPlayers()
	local out = {}
	for _, p in players_.children do if p.class.name == "Player" then table.insert(out, p.obj) end end
	return out
end
function PM.GetPlayerFromCharacter(_, ch)
	if ch == nil then return nil end
	for _, p in players_.children do if p.p.Character == ch then return p.obj end end
	return nil
end
function PM.GetPlayerByUserId(_, id) for _, p in players_.children do if p.p.UserId == id then return p.obj end end return nil end
end

-- ---------------------------------------------------------------- дрібні служби
local runService
do
local RSM = defService("RunService", { events = { "Heartbeat", "Stepped", "RenderStepped", "PreRender", "PreSimulation", "PostSimulation", "PreAnimation" } })
function RSM.IsServer() return ctx == "server" end
function RSM.IsClient() return ctx == "client" end
function RSM.IsStudio() return true end
function RSM.IsRunning() return true end
runService = services.RunService

local DBM = defService("Debris", {})
function DBM.AddItem(_, inst, t)
	local r = self_(inst, "AddItem")
	at(now + (t or 10), function() destroy(r) end)
end

local CSM = defService("CollectionService", {})
local tagSig = { add = {}, remove = {} }
local function tagList(r) return r.tags or {} end
function tagSignal(r)
	for t in tagList(r) do
		if tagSig.add[t] and not r.tagged then fire(tagSig.add[t], nil, r.obj) end
	end
end
function CSM.AddTag(_, o, t)
	local r = self_(o, "AddTag")
	r.tags = r.tags or {}
	if r.tags[t] then return end
	r.tags[t] = true
	treeDirty = true
	if under(r, game_) and tagSig.add[t] then fire(tagSig.add[t], nil, o) end
end
function CSM.RemoveTag(_, o, t)
	local r = self_(o, "RemoveTag")
	if r.tags and r.tags[t] then
		r.tags[t] = nil
		if tagSig.remove[t] then fire(tagSig.remove[t], nil, o) end
	end
end
function CSM.HasTag(_, o, t) return tagList(D[o])[t] == true end
function CSM.GetTags(_, o) local out = {} for t in tagList(D[o]) do table.insert(out, t) end return out end
function CSM.GetTagged(_, t)
	local out = {}
	eachDescendant(game_, function(r) if tagList(r)[t] and not hidden(r) then table.insert(out, r.obj) end end)
	return out
end
function CSM.GetInstanceAddedSignal(_, t) tagSig.add[t] = tagSig.add[t] or newSignal("InstanceAdded") return tagSig.add[t] end
function CSM.GetInstanceRemovedSignal(_, t) tagSig.remove[t] = tagSig.remove[t] or newSignal("InstanceRemoved") return tagSig.remove[t] end
IM.AddTag = function(o, t) CSM.AddTag(nil, o, t) end
IM.RemoveTag = function(o, t) CSM.RemoveTag(nil, o, t) end
IM.HasTag = function(o, t) return CSM.HasTag(nil, o, t) end
IM.GetTags = function(o) return CSM.GetTags(nil, o) end
for _, c in classes do for k, m in IM do if not c.methods[k] then c.methods[k] = m end end end
end

-- ---------------------------------------------------------------- TweenService
local tweens, stepTweens
do

local EASE = {
	Linear = function(t) return t end, Sine = function(t) return 1 - cos(t * math.pi / 2) end, Quad = function(t) return t * t end, Cubic = function(t) return t ^ 3 end,
	Quart = function(t) return t ^ 4 end, Quint = function(t) return t ^ 5 end, Exponential = function(t) return if t == 0 then 0 else 2 ^ (10 * (t - 1)) end,
	Circular = function(t) return 1 - sqrt(1 - t * t) end, Back = function(t) return t * t * (2.70158 * t - 1.70158) end,
	Elastic = function(t) return if t == 0 or t == 1 then t else -(2 ^ (10 * (t - 1))) * sin((t - 1.075) * 2 * math.pi / 0.3) end,
	Bounce = function(t)
		t = 1 - t
		local v
		if t < 1 / 2.75 then v = 7.5625 * t * t elseif t < 2 / 2.75 then t -= 1.5 / 2.75 v = 7.5625 * t * t + 0.75
		elseif t < 2.5 / 2.75 then t -= 2.25 / 2.75 v = 7.5625 * t * t + 0.9375 else t -= 2.625 / 2.75 v = 7.5625 * t * t + 0.984375 end
		return 1 - v
	end,
}
local function ease(style, dir, t)
	local f = EASE[style]
	if dir == "In" then return f(t) elseif dir == "Out" then return 1 - f(1 - t) end
	return if t < 0.5 then f(t * 2) / 2 else 1 - f((1 - t) * 2) / 2
end
local function lerp(a, b, t)
	if rawtype(a) == "number" then return a + (b - a) * t end
	if typeofX(a) == "CFrame" then return cflerp(a, b, t) end
	return a:Lerp(b, t)
end
local LERPABLE = { number = true, Vector3 = true, CFrame = true, Color3 = true, UDim2 = true }
class("TweenBase", "Instance", { abstract = true, props = { PlaybackState = P("Enum.PlaybackState", enums.PlaybackState.Begin, { readonly = true }) }, events = { "Completed" } })
class("Tween", "TweenBase", { abstract = true, props = { Instance = P("Instance", nil, { readonly = true }), TweenInfo = P("TweenInfo", nil, { readonly = true }) } })
tweens = {}
local TWM = classes.Tween.methods
local TSM = defService("TweenService", {})
function TSM.Create(o, inst, info, goals)
	if typeofX(o) ~= "Instance" then error("Expected ':' not '.' calling member function Create", 2) end
	expect(inst, "Instance", "Create", 1)
	expect(info, "TweenInfo", "Create", 2)
	expect(goals, "table", "Create", 3)
	local r = D[inst]
	for k, v in goals do
		local prop = r.class.props[k]
		if not prop then error(fmt("TweenService:Create no property named '%s' for object '%s'", tostring(k), r.p.Name), 2) end
		local cur = inst[k]
		if not LERPABLE[typeofX(cur)] or typeofX(cur) ~= typeofX(v) then
			error(fmt("TweenService:Create property named '%s' on object '%s' is not a tweenable type or got the wrong type (%s expected, got %s)", k, r.p.Name, typeofX(cur), typeofX(v)), 2)
		end
	end
	local t = make("Tween", { Instance = inst, TweenInfo = info })
	t.goals, t.info, t.target, t.ctx = goals, info, r, ctx
	return t.obj
end
function TSM.GetValue(_, a, style, dir) return ease(style.name, dir.name, a) end
function TWM.Play(o)
	local t = self_(o, "Play")
	for i = #tweens, 1, -1 do -- новий твін перехоплює ті самі властивості
		local w = tweens[i]
		if w ~= t and w.target == t.target then
			for k in t.goals do if w.goals[k] ~= nil then table.remove(tweens, i) w.p.PlaybackState = enums.PlaybackState.Cancelled break end end
		end
	end
	if t.p.PlaybackState ~= enums.PlaybackState.Paused then
		t.from, t.elapsed = {}, 0
		for k in t.goals do t.from[k] = t.target.obj[k] end
	end
	t.p.PlaybackState = enums.PlaybackState.Playing
	if not table.find(tweens, t) then table.insert(tweens, t) end
end
local function stopTween(t, state)
	local i = table.find(tweens, t)
	if i then table.remove(tweens, i) end
	t.p.PlaybackState = enums.PlaybackState[state]
end
function TWM.Pause(o) stopTween(D[o], "Paused") end
function TWM.Cancel(o) stopTween(D[o], "Cancelled") fire(D[o].sig.Completed, nil, enums.PlaybackState.Cancelled) end
function stepTweens(dt)
	for _, t in table.clone(tweens) do
		if t.target.destroyed then stopTween(t, "Cancelled") continue end
		t.elapsed += dt
		local info = t.info
		local e = t.elapsed - info.delay
		if e < 0 then continue end
		local cycle = math.max(info.time, 1e-6) * (if info.rev then 2 else 1)
		local n = floor(e / cycle)
		local done = info.rep >= 0 and n > info.rep
		local a = if done then (if info.rev then 0 else 1) else (e % cycle) / math.max(info.time, 1e-6)
		if a > 1 then a = 2 - a end
		local k = ease(info.style.name, info.dir.name, a)
		local prev = ctx
		ctx = t.ctx
		for prop, goal in t.goals do t.target.obj[prop] = if k == 1 then goal else lerp(t.from[prop], goal, k) end
		ctx = prev
		if done then
			stopTween(t, "Completed")
			fire(t.sig.Completed, nil, enums.PlaybackState.Completed)
		end
	end
end
end

local stores, dsFail, dsCalls = {}, 0, 0
-- ---------------------------------------------------------------- DataStoreService
do

class("GlobalDataStore", "Instance", { abstract = true })
class("DataStore", "GlobalDataStore", { abstract = true })
local DSM = defService("DataStoreService", {})
function DSM.GetDataStore(_, name)
	if ctx == "client" then error("DataStore can't be accessed from client", 2) end
	str(name, "GetDataStore")
	stores[name] = stores[name] or {}
	local r = make("DataStore", { Name = name })
	r.data = stores[name]
	return r.obj
end
local function dsCopy(v, path)
	local t = typeofX(v)
	if t == "table" then
		local out = {}
		for k, x in v do out[k] = dsCopy(x) end
		return out
	elseif t ~= "number" and t ~= "string" and t ~= "boolean" and t ~= "nil" then
		error("104: Cannot store " .. t .. " in data store. Data stores can only accept valid UTF-8 characters.", 0)
	end
	return v
end
local function dsOp(o, key, name)
	local r = self_(o, name)
	if rawtype(key) == "number" then key = tostring(key) end
	if rawtype(key) ~= "string" then error(fmt("invalid argument #1 to '%s' (string expected, got %s)", name, typeofX(key)), 3) end
	sleep(0.12)
	dsCalls += 1
	if dsFail > 0 then
		dsFail -= 1
		error("502: API Services rejected request with error. HTTP 500 (Internal Server Error)", 0)
	end
	return r.data, key
end
local DOM = classes.DataStore.methods
for _, n in { "GetAsync", "SetAsync", "UpdateAsync", "IncrementAsync", "RemoveAsync" } do DOM[n] = nil end
function DOM.GetAsync(o, key) local d, k = dsOp(o, key, "GetAsync") return dsCopy(d[k]) end
function DOM.SetAsync(o, key, v)
	if v == nil then error("Argument 2 missing or nil", 2) end
	local copy = dsCopy(v)
	local d, k = dsOp(o, key, "SetAsync")
	d[k] = copy
end
function DOM.UpdateAsync(o, key, fn)
	local d, k = dsOp(o, key, "UpdateAsync")
	local v = fn(dsCopy(d[k]))
	if v == nil then return nil end
	d[k] = dsCopy(v)
	return dsCopy(v)
end
function DOM.IncrementAsync(o, key, n) local d, k = dsOp(o, key, "IncrementAsync") d[k] = (d[k] or 0) + (n or 1) return d[k] end
function DOM.RemoveAsync(o, key) local d, k = dsOp(o, key, "RemoveAsync") local old = d[k] d[k] = nil return old end
end

-- ---------------------------------------------------------------- ввід
local inputEvent
do

local UIM = defService("UserInputService", { events = { "InputBegan", "InputEnded", "InputChanged", "JumpRequest" }, props = { TouchEnabled = P("boolean", false), KeyboardEnabled = P("boolean", true), MouseEnabled = P("boolean", true) } })
local keysDown, bound = {}, {}
function UIM.IsKeyDown(_, k) expect(k, "EnumItem", "IsKeyDown", 1) return keysDown[k.name] == true end
local CAM = defService("ContextActionService", {})
function CAM.BindAction(_, name, fn, _button, ...)
	onlyFrom("client", "BindAction")
	table.insert(bound, { name = name, fn = fn, keys = { ... } })
end
function CAM.UnbindAction(_, name) for i = #bound, 1, -1 do if bound[i].name == name then table.remove(bound, i) end end end
local InputMt = valueType("InputObject", { KeyCode = function(i) return i.key end, UserInputType = function(i) return i.kind end, UserInputState = function(i) return i.state end, Position = function(i) return v3(0, 0, 0) end }, {})
function inputEvent(keyName, kind, down)
	if keyName then
		if (keysDown[keyName] or false) == down then return end
		keysDown[keyName] = down
	end
	local prev = ctx
	ctx = "client"
	local key = enums.KeyCode[keyName or "Unknown"]
	local input = setmetatable({ key = key, kind = enums.UserInputType[kind], state = enums.UserInputState[if down then "Begin" else "End"] }, InputMt)
	local used = false
	for _, b in table.clone(bound) do
		if keyName and table.find(b.keys, key) then
			used = true
			start(b.fn, "client", b.name, input.state, input)
		end
	end
	fire(services.UserInputService.sig[if down then "InputBegan" else "InputEnded"], "client", input, used)
	ctx = prev
end
end

local HSM = defService("HttpService", {})
function HSM.GenerateGUID(_, braces)
	local s = string.gsub("xxxxxxxx-xxxx-4xxx-8xxx-xxxxxxxxxxxx", "x", function() return fmt("%x", math.random(0, 15)) end)
	return if braces == false then s else "{" .. s .. "}"
end

-- служби створено після загального розсилання методів, тому додаємо їх ще раз
for _, c in classes do for k, m in IM do if not c.methods[k] then c.methods[k] = m end end end
