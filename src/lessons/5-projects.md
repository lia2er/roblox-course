=== Проєкти

# p-obby | Оббі | Контрольні точки, відродження і фініш

Оббі (від *obstacle course*) — смуга перешкод, найпопулярніший перший проєкт. Траса вже збудована: зелені контрольні точки `workspace.Checkpoints` з іменами `1`, `2`, `3`, лава й жовтий `Finish`. Напишемо логіку за три кроки.

:::task po-stage | Крок 1. Контрольні точки | 2
Коли гравець стає на точку, його `leaderstats.Stage` має дорівнювати номеру цієї точки. Зараховуй лише **наступну за порядком**: перестрибнути з 0 на 3 або повернутися з 2 на 1 не можна.
@world
World.stats({{"Stage", 0}, {"Wins", 0}})
World.obby()
@start
local Players = game:GetService("Players")

for _, point in workspace.Checkpoints:GetChildren() do
  local number = tonumber(point.Name)

end
@hint
Усередині циклу під’єднай `point.Touched` і знайди гравця через `GetPlayerFromCharacter`.
@hint
Умова: `if number == stage.Value + 1 then`.
@solution
local Players = game:GetService("Players")

for _, point in workspace.Checkpoints:GetChildren() do
  local number = tonumber(point.Name)

  point.Touched:Connect(function(hit)
    local player = Players:GetPlayerFromCharacter(hit.Parent)
    if not player then return end

    local stage = player.leaderstats.Stage
    if number == stage.Value + 1 then
      stage.Value = number
    end
  end)
end
@tests
local c = workspace.Checkpoints
local function stage() return T.me().leaderstats.Stage.Value end
__test("Перша точка", function() T.touch(c["1"]) __eq(stage(), 1, "Stage") end)
__test("Перестрибнути не можна", function() T.touch(c["3"]) __eq(stage(), 1, "Stage") end)
__test("Друга й третя", function() T.touch(c["2"]) __eq(stage(), 2, "Stage") T.touch(c["3"]) __eq(stage(), 3, "Stage") end)
__test("Назад не повертає", function() T.touch(c["1"]) __eq(stage(), 3, "Stage") end)
__test("Кожен гравець окремо", function() local p = T.join("Oryna") T.touch(c["1"], p) __eq(p.leaderstats.Stage.Value, 1) __eq(stage(), 3) end)
:::

:::task po-respawn | Крок 2. Відродження | 2
Після загибелі гравець має з’являтися на останній пройденій точці, трохи вище за неї: `point.CFrame + Vector3.new(0, 4, 0)`. Якщо `Stage` дорівнює 0, нехай усе буде як звичайно.
@world
World.stats({{"Stage", 0}, {"Wins", 0}})
World.obby()
for _, p in workspace.Lava:GetChildren() do p.Touched:Connect(function(hit) local h = hit.Parent:FindFirstChildOfClass("Humanoid") if h then h.Health = 0 end end) end
for _, p in workspace.Checkpoints:GetChildren() do p.Touched:Connect(function(hit) local pl = game.Players:GetPlayerFromCharacter(hit.Parent) if pl and tonumber(p.Name) == pl.leaderstats.Stage.Value + 1 then pl.leaderstats.Stage.Value += 1 end end) end
@start
local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)
  player.CharacterAdded:Connect(function(character)
    task.wait()   -- Roblox спершу сам ставить персонажа на SpawnLocation

  end)
end)
@hint
Точка: `workspace.Checkpoints:FindFirstChild(tostring(stage))`. Для 0 такої немає, буде `nil`.
@hint
Перемістити модель цілком: `character:PivotTo(cframe)`.
@solution
local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)
  player.CharacterAdded:Connect(function(character)
    task.wait()   -- Roblox спершу сам ставить персонажа на SpawnLocation

    local stage = player.leaderstats.Stage.Value
    local point = workspace.Checkpoints:FindFirstChild(tostring(stage))
    if point then
      character:PivotTo(point.CFrame + Vector3.new(0, 4, 0))
    end
  end)
end)
@tests
local c = workspace.Checkpoints
local function pos() return T.me().Character.HumanoidRootPart.Position end
local function dieAt(stage) T.me().leaderstats.Stage.Value = stage T.human().Health = 0 T.wait(3.8) __eq(T.human().Health, 100, "Здоров’я") end
__test("На початку — звичайна поява", function() __near(pos(), Vector3.new(0, 4, 20), 1.5, "Позиція") end)
__test("Stage 2 → друга точка", function() dieAt(2) __near(pos(), c["2"].Position + Vector3.new(0, 3.5, 0), 1.5, "Позиція") end)
__test("Stage 3 → третя точка", function() dieAt(3) __near(pos(), c["3"].Position + Vector3.new(0, 3.5, 0), 1.5, "Позиція") end)
__test("Stage 0 → початок", function() dieAt(0) __near(pos(), Vector3.new(0, 4, 20), 1.5, "Позиція") end)
:::

:::task po-finish | Крок 3. Фініш | 2
Коли гравець зі `Stage` 3 торкається `workspace.Finish`:

1. `leaderstats.Wins` зростає на 1;
2. `Stage` стає 0;
3. персонаж переноситься на старт: `workspace.SpawnLocation.CFrame + Vector3.new(0, 4, 0)`;
4. усім гравцям іде подія `Announce` з текстом `Sova проходить трасу!` (з іменем переможця).

Якщо `Stage` менший за 3, фініш не діє.
@world
World.stats({{"Stage", 0}, {"Wins", 0}})
World.obby()
World.new("RemoteEvent", {Name = "Announce"}, game.ReplicatedStorage)
@start
local Players = game:GetService("Players")
local Announce = game.ReplicatedStorage.Announce

workspace.Finish.Touched:Connect(function(hit)

end)
@hint
Якщо одразу обнулити `Stage`, наступні дотики в ту саму мить уже не пройдуть перевірку. Окремий debounce не потрібен.
@hint
Усім гравцям: `Announce:FireAllClients(text)`.
@solution
local Players = game:GetService("Players")
local Announce = game.ReplicatedStorage.Announce

workspace.Finish.Touched:Connect(function(hit)
  local player = Players:GetPlayerFromCharacter(hit.Parent)
  if not player then return end

  local stats = player.leaderstats
  if stats.Stage.Value < 3 then return end

  stats.Stage.Value = 0
  stats.Wins.Value += 1
  player.Character:PivotTo(workspace.SpawnLocation.CFrame + Vector3.new(0, 4, 0))
  Announce:FireAllClients(`{player.Name} проходить трасу!`)
end)
@tests
local me, r = T.me(), game.ReplicatedStorage.Announce
__test("Зарано: Stage 2", function() me.leaderstats.Stage.Value = 2 T.touch(workspace.Finish) __eq(me.leaderstats.Wins.Value, 0, "Wins") end)
__test("Перемога зараховується один раз", function()
  me.leaderstats.Stage.Value = 3
  T.on(workspace.Finish)
  __eq(me.leaderstats.Wins.Value, 1, "Wins") __eq(me.leaderstats.Stage.Value, 0, "Stage")
end)
__test("Персонаж на старті", function() __near(me.Character.HumanoidRootPart.Position, Vector3.new(0, 4.5, 20), 1.5, "Позиція") end)
__test("Усі отримали повідомлення", function()
  local log = T.log(r)
  __eq(#log, 1, "Повідомлень") __eq(log[1].args[1], "Sova проходить трасу!")
end)
:::

## Усе разом

Ось уся гра одним прикладом. Пройди її сам або сама, а потім зміни трасу чи додай четверту точку.

```luau play
World.stats({{"Stage", 0}, {"Wins", 0}})
World.obby()
for _, p in workspace.Lava:GetChildren() do p:AddTag("Lava") end
--@@
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local points = workspace.Checkpoints

for _, lava in CollectionService:GetTagged("Lava") do
  lava.Touched:Connect(function(hit)
    local humanoid = hit.Parent:FindFirstChildOfClass("Humanoid")
    if humanoid then humanoid.Health = 0 end
  end)
end

for _, point in points:GetChildren() do
  point.Touched:Connect(function(hit)
    local player = Players:GetPlayerFromCharacter(hit.Parent)
    if player and tonumber(point.Name) == player.leaderstats.Stage.Value + 1 then
      player.leaderstats.Stage.Value += 1
      print("Точка", point.Name)
    end
  end)
end

Players.PlayerAdded:Connect(function(player)
  player.CharacterAdded:Connect(function(character)
    task.wait()
    local point = points:FindFirstChild(tostring(player.leaderstats.Stage.Value))
    if point then character:PivotTo(point.CFrame + Vector3.new(0, 4, 0)) end
  end)
end)

workspace.Finish.Touched:Connect(function(hit)
  local player = Players:GetPlayerFromCharacter(hit.Parent)
  if not player or player.leaderstats.Stage.Value < 3 then return end
  player.leaderstats.Stage.Value = 0
  player.leaderstats.Wins.Value += 1
  player.Character:PivotTo(workspace.SpawnLocation.CFrame + Vector3.new(0, 4, 0))
  print(`{player.Name} проходить трасу!`)
end)
```

# p-coins | Збирач монет | Поява предметів, магазин покращень, інтерфейс

Другий проєкт — основа будь-якого «симулятора»: збирай, продавай, покращуй. Монети з’являються самі, за них купують швидкість, а зі швидкістю збирати легше.

:::task pc-spawn | Крок 1. Поява монет | 2
Кожні пів секунди додавай у `workspace.Coins` копію `ServerStorage.Coin` у випадковому місці: x від −25 до 25, z від −30 до 10, y = 2. Одночасно монет має бути не більше ніж 15.
@world
World.new("Folder", {Name = "Coins"}, workspace)
World.coin(0, 0, 0, game.ServerStorage)
@start
local template = game.ServerStorage.Coin
local folder = workspace.Coins

@hint
Скільки монет зараз: `#folder:GetChildren()`.
@hint
Випадкове ціле: `math.random(-25, 25)`.
@solution
local template = game.ServerStorage.Coin
local folder = workspace.Coins

while true do
  if #folder:GetChildren() < 15 then
    local coin = template:Clone()
    coin.Position = Vector3.new(math.random(-25, 25), 2, math.random(-30, 10))
    coin.Parent = folder
  end
  task.wait(0.5)
end
@tests
local f = workspace.Coins
__test("З’являються поступово", function() local n = #f:GetChildren() __ok(n <= 2, "Одразу " .. n .. " монет") T.wait(3) n = #f:GetChildren() __ok(n >= 5 and n <= 8, "За 3 секунди монет: " .. n) end)
__test("Не більше ніж 15", function() T.wait(12) __eq(#f:GetChildren(), 15, "Монет") end)
__test("У межах поля і в різних місцях", function()
  local xs = {}
  for _, c in f:GetChildren() do
    local p = c.Position
    __ok(p.X >= -25 and p.X <= 25 and p.Z >= -30 and p.Z <= 10 and math.abs(p.Y - 2) < 0.1, "Монета поза межами: " .. tostring(p))
    xs[p.X] = true
  end
  local n = 0 for _ in xs do n += 1 end
  __ok(n > 4, "Усі монети майже в одному місці")
end)
__test("Зібрані замінюються новими", function() for i, c in f:GetChildren() do if i <= 5 then c:Destroy() end end T.wait(4) __eq(#f:GetChildren(), 15, "Монет") end)
:::

:::task pc-collect | Крок 2. Збирання | 2
Монети додаються в `workspace.Coins` під час гри. Зроби так, щоб **кожна**, і наявна, і нова, після дотику гравця зникала, а він отримував +1 до `leaderstats.Coins`. Якщо гравець має атрибут `Multiplier`, додавай стільки, скільки в ньому.
@world
World.stats({{"Coins", 0}, {"Speed", 1}})
local f = World.new("Folder", {Name = "Coins"}, workspace)
for i = 1, 5 do World.coin(i * 6 - 18, 2, 6, f) end
task.spawn(function() while true do task.wait(2) if #f:GetChildren() < 10 then World.coin(math.random(-20, 20), 2, math.random(-20, 8), f) end end end)
@start
local Players = game:GetService("Players")
local folder = workspace.Coins

local function setup(coin)

end
@hint
Згадай пару з уроку про теги: цикл по наявних і подія для нових. Тут подія — `folder.ChildAdded`.
@hint
Множник: `player:GetAttribute("Multiplier") or 1`.
@solution
local Players = game:GetService("Players")
local folder = workspace.Coins

local function setup(coin)
  coin.Touched:Connect(function(hit)
    local player = Players:GetPlayerFromCharacter(hit.Parent)
    if not player then return end
    coin:Destroy()
    player.leaderstats.Coins.Value += player:GetAttribute("Multiplier") or 1
  end)
end

for _, coin in folder:GetChildren() do
  setup(coin)
end
folder.ChildAdded:Connect(setup)
@tests
local f, me = workspace.Coins, T.me()
local function coins() return me.leaderstats.Coins.Value end
__test("Наявна монета: +1 і зникає", function() local c = f:GetChildren()[1] T.on(c) __eq(coins(), 1, "Coins") __ok(c.Parent == nil, "Монета лишилася") end)
__test("Нова монета теж", function() local c = World.coin(0, 2, -40, f) T.wait(0.1) T.on(c) __eq(coins(), 2, "Coins") end)
__test("Множник 5", function() me:SetAttribute("Multiplier", 5) local c = World.coin(0, 2, -50, f) T.wait(0.1) T.on(c) __eq(coins(), 7, "Coins") end)
:::

:::task pc-upgrade | Крок 3. Магазин швидкості | 3
Клієнт надсилає подію `Upgrade` без даних. Напиши сервер:

- рівень швидкості — `leaderstats.Speed` (спершу 1), наступний коштує `10 * рівень` монет;
- якщо монет вистачає, забрати їх і підняти рівень на 1;
- швидкість персонажа: `16 + 4 * (рівень - 1)`. Вона має оновитися одразу й зберігатися після відродження.
@world
World.stats({{"Coins", 0}, {"Speed", 1}})
World.new("RemoteEvent", {Name = "Upgrade"}, game.ReplicatedStorage)
@start
local Players = game:GetService("Players")
local Upgrade = game.ReplicatedStorage.Upgrade

local function applySpeed(player)

end

@hint
`applySpeed` бере рівень з leaderstats і ставить `WalkSpeed`. Викликай її після покупки та в `CharacterAdded`.
@hint
Персонажа може не бути, тож перевіряй: `local character = player.Character`.
@solution
local Players = game:GetService("Players")
local Upgrade = game.ReplicatedStorage.Upgrade

local function applySpeed(player)
  local character = player.Character
  local humanoid = character and character:FindFirstChildOfClass("Humanoid")
  if humanoid then
    humanoid.WalkSpeed = 16 + 4 * (player.leaderstats.Speed.Value - 1)
  end
end

Players.PlayerAdded:Connect(function(player)
  player.CharacterAdded:Connect(function()
    applySpeed(player)
  end)
end)

Upgrade.OnServerEvent:Connect(function(player)
  local coins = player.leaderstats.Coins
  local level = player.leaderstats.Speed
  local price = 10 * level.Value

  if coins.Value < price then return end
  coins.Value -= price
  level.Value += 1
  applySpeed(player)
end)
@tests
local r, me = game.ReplicatedStorage.Upgrade, T.me()
local ls = me.leaderstats
__test("Без монет нічого не міняється", function() ls.Coins.Value = 9 T.server(r, me) __eq(ls.Speed.Value, 1, "Speed") __eq(ls.Coins.Value, 9, "Coins") end)
__test("Рівень 2 за 10 монет", function() ls.Coins.Value = 35 T.server(r, me) __eq(ls.Coins.Value, 25, "Coins") __eq(ls.Speed.Value, 2, "Speed") __eq(T.human().WalkSpeed, 20, "WalkSpeed") end)
__test("Рівень 3 уже за 20", function() T.server(r, me) __eq(ls.Coins.Value, 5, "Coins") __eq(T.human().WalkSpeed, 24, "WalkSpeed") end)
__test("Після відродження швидкість та сама", function() T.human().Health = 0 T.wait(4) __eq(T.human().Health, 100, "Здоров’я") __eq(T.human().WalkSpeed, 24, "WalkSpeed") end)
:::

## Усе разом

Сервер і клієнт в одному прикладі. Збирай монети й купуй швидкість кнопкою внизу.

```luau play
World.new("Folder", {Name = "Coins"}, workspace)
World.coin(0, 0, 0, game.ServerStorage)
World.new("RemoteEvent", {Name = "Upgrade"}, game.ReplicatedStorage)
--@@
--// Script: ServerScriptService
local Players = game:GetService("Players")
local folder = workspace.Coins

local function value(name, start, parent)
  local v = Instance.new("IntValue")
  v.Name, v.Value, v.Parent = name, start, parent
end

local function applySpeed(player)
  local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
  if humanoid then humanoid.WalkSpeed = 16 + 4 * (player.leaderstats.Speed.Value - 1) end
end

Players.PlayerAdded:Connect(function(player)
  local stats = Instance.new("Folder")
  stats.Name = "leaderstats"
  value("Coins", 0, stats)
  value("Speed", 1, stats)
  stats.Parent = player
  player.CharacterAdded:Connect(function() applySpeed(player) end)
end)

folder.ChildAdded:Connect(function(coin)
  coin.Touched:Connect(function(hit)
    local player = Players:GetPlayerFromCharacter(hit.Parent)
    if not player then return end
    coin:Destroy()
    player.leaderstats.Coins.Value += 1
  end)
end)

game.ReplicatedStorage.Upgrade.OnServerEvent:Connect(function(player)
  local stats = player.leaderstats
  local price = 10 * stats.Speed.Value
  if stats.Coins.Value < price then return end
  stats.Coins.Value -= price
  stats.Speed.Value += 1
  applySpeed(player)
end)

while true do
  if #folder:GetChildren() < 25 then
    local coin = game.ServerStorage.Coin:Clone()
    coin.Position = Vector3.new(math.random(-30, 30), 2, math.random(-35, 12))
    coin.Parent = folder
  end
  task.wait(0.3)
end

--// LocalScript: StarterPlayerScripts
local player = game:GetService("Players").LocalPlayer
local stats = player:WaitForChild("leaderstats")
local Upgrade = game.ReplicatedStorage:WaitForChild("Upgrade")

local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = player.PlayerGui

local button = Instance.new("TextButton")
button.Size = UDim2.fromOffset(330, 60)
button.Position = UDim2.new(0.5, 0, 1, -30)
button.AnchorPoint = Vector2.new(0.5, 1)
button.TextColor3 = Color3.new(1, 1, 1)
button.TextSize = 24
button.Parent = gui
Instance.new("UICorner", button)

local function update()
  local price = 10 * stats.Speed.Value
  local enough = stats.Coins.Value >= price
  button.Text = `Швидкість +4 за {price} монет`
  button.BackgroundColor3 = if enough then Color3.fromRGB(28, 122, 60) else Color3.fromRGB(90, 94, 104)
end

stats.Coins.Changed:Connect(update)
stats.Speed.Changed:Connect(update)
update()

button.Activated:Connect(function() Upgrade:FireServer() end)
```

# publish | Публікація | Перенести гру в Studio, показати друзям, випустити

Код із проєктів готовий до справжньої гри. Тут немає завдань з автоматичною перевіркою, лише кроки. Позначай зроблене.

:::studio Перенести оббі в Studio
- Створи гру з шаблону **Baseplate**, збудуй трасу з деталей і закріпи їх (`Anchored`).
- Склади контрольні точки в папку `Checkpoints` і назви їх `1`, `2`, `3`…
- Познач лаву тегом `Lava` унизу вікна Properties.
- Додай скрипт з `leaderstats` і скрипт «Усе разом» у `ServerScriptService`.
- Запусти гру з кількома гравцями: у списку режимів тестування обери сервер і кілька клієнтів.
:::

## Опублікувати

**File → Publish** зберігає гру на серверах Roblox. Спершу вона приватна, і це безпечно робити хоч щодня.

Далі правила залежать від того, хто зможе грати. Станом на грудень 2026 року:

- **Ранні тестувальники.** До 10 друзів близького віку через **File → Invite early testers**. Потрібна перевірка віку. До 9 років запрошувати не можна.
- **Гравці від 16 років.** Безкоштовно. Акаунт не молодший за 2 дні, пройдена перевірка віку і відповідь на запитання про вміст гри.
- **Усі, зокрема діти.** Підтверджений акаунт, двоетапна перевірка, повна анкета про вміст і одне з двох: підписка Roblox Plus чи Premium два місяці поспіль або поворотний внесок 1000 Robux за гру. Крім того, гра проходить період оцінювання на гравцях від 16 років.

Ці вимоги Roblox змінює часто, тож звіряйся з [офіційною сторінкою](https://create.roblox.com/docs/production/publishing/publish-games-and-places).

:::studio Випустити гру
- Опублікуй гру приватно й перевір, що збереження працює.
- Запроси друга й подивись, де він застрягає. Не підказуй.
- Перевір гру на телефоні: чи все натискається і чи читаються написи.
- Зроби іконку та опис і обери, кому гра доступна.
:::

## Що вивчати далі

- [Документація Roblox](https://create.roblox.com/docs): довідник з усіх класів і навчальні статті. Починай з неї щоразу, коли щось незрозуміло.
- **Заробіток.** Перепустки (Game Passes) купують раз, товари (Developer Products) — скільки завгодно. Покупку завжди підтверджує сервер.
- **Анімація, звук, частинки.** Їх у симуляторі немає, зате в Studio вони оживляють гру найшвидше.
- **Готовий код.** У [DevForum](https://devforum.roblox.com) шукай ProfileStore для надійного збереження.
- **Git і зручний редактор.** [Rojo](https://rojo.space) з’єднує Studio зі звичайними файлами та VS Code.
- **Мова.** [luau.org](https://luau.org) описує типи та всі можливості Luau.

> Не став безкоштовні моделі зі скриптами, яких не розумієш. У них буває прихований код, що краде гроші або псує гру. Відкрий кожен скрипт і прочитай.
