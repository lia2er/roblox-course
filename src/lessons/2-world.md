=== Світ, що реагує

# events | Події | Touched, Connect, перевірка гравця і debounce

Гра більшість часу чекає: на дотик, натискання, появу гравця. Кожна така мить — **подія**. До неї під’єднують функцію, і Roblox викличе її сам.

```luau play
World.part("Pad", 0, 0.5, 6, 8, 1, 8, Color3.fromRGB(13, 105, 172))
--@@
local pad = workspace.Pad

local function onTouched(hit)
  print("Торкнулося:", hit.Name)
end

pad.Touched:Connect(onTouched)   -- функцію передаємо без дужок
```

Стань на синю плиту й подивись в Output. Рядків буде багато: персонаж складається з частин, і кожна нога, рука чи тулуб торкається окремо.

## Хто торкнувся

`hit` — це деталь. Щоб дізнатися, чи належить вона персонажу, шукаємо поруч `Humanoid`. Він є в кожного персонажа й відповідає за здоров’я та рух.

```luau play
World.part("Heal", 0, 0.5, 6, 6, 1, 6, Color3.fromRGB(75, 151, 75))
local ball = World.part("Ball", 0, 14, 6, 2, 2, 2, Color3.fromRGB(196, 40, 28), {Shape = "Ball", Anchored = false})
--@@
workspace.Heal.Touched:Connect(function(hit)
  local character = hit.Parent
  local humanoid = character:FindFirstChildOfClass("Humanoid")
  if not humanoid then
    print("Це не гравець, а", hit.Name)
    return
  end
  humanoid.Health -= 5
  print("Здоров’я:", humanoid.Health)
end)
```

## Debounce: не частіше ніж треба

Щоб дія не повторювалася десятки разів за секунду, вішають прапорець. `task.wait(1)` ставить функцію на паузу на секунду, решта гри працює далі.

```luau play
World.part("Button", 0, 0.5, 6, 4, 1, 4, Color3.fromRGB(245, 205, 48))
--@@
local busy = false

workspace.Button.Touched:Connect(function(hit)
  if busy or not hit.Parent:FindFirstChildOfClass("Humanoid") then return end
  busy = true

  print("Клац!")
  workspace.Button.Color = Color3.fromRGB(75, 151, 75)
  task.wait(1)
  workspace.Button.Color = Color3.fromRGB(245, 205, 48)

  busy = false
end)
```

## Від’єднати

`Connect` повертає з’єднання: `local c = part.Touched:Connect(f)`, а потім `c:Disconnect()`. Якщо подія потрібна лише раз, бери `Once` замість `Connect`.

:::quiz
? У чому помилка: `part.Touched:Connect(explode())`?
- Має бути `part.Touched.Connect`
+ Функцію викликано одразу, а в Connect передано її результат
- Бракує `hit`
= Дужки викликають функцію негайно. Потрібно `Connect(explode)`.
:::

:::task ev-lava | Лава | 1 | Script: Workspace.Lava
Скрипт лежить усередині деталі `Lava`, тому `script.Parent` — це сама лава. Зроби так, щоб персонаж, який її торкнувся, втрачав усе здоров’я. На інші деталі лава не реагує, і помилок бути не повинно.
@world
World.part("Lava", 0, 0.3, 4, 24, 0.6, 8, Color3.fromRGB(230, 80, 30), {Material = "Neon"})
World.part("Rock", 6, 10, 4, 2, 2, 2, nil, {Anchored = false})
@start
local lava = script.Parent

lava.Touched:Connect(function(hit)

end)
@hint
Знайди Humanoid: `hit.Parent:FindFirstChildOfClass("Humanoid")`.
@hint
Якщо знайшовся, постав `humanoid.Health = 0`.
@solution
local lava = script.Parent

lava.Touched:Connect(function(hit)
  local humanoid = hit.Parent:FindFirstChildOfClass("Humanoid")
  if humanoid then
    humanoid.Health = 0
  end
end)
@tests
__test("Гравець гине від дотику", function() T.on(workspace.Lava) __eq(T.human().Health, 0) end)
__test("Після відродження лава діє знову", function() T.wait(4) __eq(T.human().Health, 100) T.on(workspace.Lava) __eq(T.human().Health, 0) end)
__test("Камінь не ламає скрипт", function()
  T.touchWith(workspace.Lava, workspace.Rock)
  __ok(workspace.Rock.Parent == workspace, "Камінь мав лишитися")
end)
:::

:::task ev-door | Кнопка і двері | 2
Коли гравець стає на `Button`, двері `Door` на 2 секунди відчиняються: стають прозорими (`Transparency = 0.7`) й прохідними (`CanCollide = false`). Потім усе повертається. Поки двері відчинені, нові дотики не мають нічого міняти.
@world
World.part("Button", 0, 0.3, 8, 5, 0.6, 5, Color3.fromRGB(245, 205, 48))
World.part("Door", 0, 5, -2, 8, 10, 1, Color3.fromRGB(105, 64, 40))
World.part("WallL", -14, 5, -2, 20, 10, 1)
World.part("WallR", 14, 5, -2, 20, 10, 1)
@start
local button = workspace.Button
local door = workspace.Door

button.Touched:Connect(function(hit)

end)
@hint
Потрібен прапорець `local open = false` поза функцією.
@hint
Порядок: перевірити прапорець і Humanoid → `open = true` → відчинити → `task.wait(2)` → зачинити → `open = false`.
@solution
local button = workspace.Button
local door = workspace.Door
local open = false

button.Touched:Connect(function(hit)
  if open or not hit.Parent:FindFirstChildOfClass("Humanoid") then return end
  open = true

  door.Transparency = 0.7
  door.CanCollide = false
  task.wait(2)
  door.Transparency = 0
  door.CanCollide = true

  open = false
end)
@tests
local d = workspace.Door
__test("Спершу зачинено", function() __eq(d.CanCollide, true) end)
__test("Від дотику відчиняються", function()
  T.touch(workspace.Button)
  __eq(d.CanCollide, false, "CanCollide")
  __eq(d.Transparency, 0.7, "Transparency")
end)
__test("Повторний дотик не продовжує час", function()
  T.wait(1) T.touch(workspace.Button) T.wait(1.1)
  __eq(d.CanCollide, true, "За 2 секунди CanCollide")
  T.wait(1.2)
  __eq(d.CanCollide, true, "Згодом CanCollide")
end)
__test("Можна відчинити ще раз", function() T.touch(workspace.Button) __eq(d.CanCollide, false) T.wait(2.2) __eq(d.CanCollide, true) end)
__test("На предмети не реагує", function() T.touchWith(workspace.Button, workspace.WallL) __eq(d.CanCollide, true) end)
:::

:::task ev-jump | Батут | 2
Батут `Trampoline` має підкидати персонажа. Коли його торкається гравець, задай швидкість кореневій деталі персонажа (`HumanoidRootPart`): `AssemblyLinearVelocity = Vector3.new(0, 90, 0)`.
@world
World.part("Trampoline", 0, 0.5, 6, 8, 1, 8, Color3.fromRGB(107, 50, 124))
World.part("Shelf", 0, 14, -4, 12, 1, 8, Color3.fromRGB(245, 205, 48))
@start
workspace.Trampoline.Touched:Connect(function(hit)

end)
@hint
Корінь персонажа: `hit.Parent:FindFirstChild("HumanoidRootPart")`. Для звичайних деталей він буде `nil`.
@solution
workspace.Trampoline.Touched:Connect(function(hit)
  local root = hit.Parent:FindFirstChild("HumanoidRootPart")
  if root then
    root.AssemblyLinearVelocity = Vector3.new(0, 90, 0)
  end
end)
@tests
__test("Підкидає високо", function()
  T.on(workspace.Trampoline)
  local top = 0
  for _ = 1, 40 do T.wait(0.03) top = math.max(top, T.me().Character.HumanoidRootPart.Position.Y) end
  __ok(top > 15, "Найвища точка лише " .. math.floor(top))
end)
__test("На предмети реагує без помилок", function() T.touchWith(workspace.Trampoline, workspace.Shelf) end)
:::

# players | Гравці | PlayerAdded, персонаж і таблиця лідерів

Гравець і його персонаж — різні об’єкти. `Player` живе у службі `Players`, поки людина в грі. Персонаж (`Character`) — модель у `workspace`, яка гине й з’являється знову.

```luau play
local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)
  print(`{player.Name} заходить у гру`)

  player.CharacterAdded:Connect(function(character)
    print("Новий персонаж")
    local humanoid = character:WaitForChild("Humanoid")
    humanoid.Died:Connect(function()
      print("Загинув, скоро відродиться")
    end)
  end)
end)

task.wait(4)
workspace.Sova.Humanoid.Health = 0   -- Sova — ім’я гравця в симуляторі
```

`game:GetService("Players")` — правильний спосіб дістати службу. `WaitForChild` чекає, доки об’єкт з’явиться.

Швидкість ходьби, висота стрибка й здоров’я належать `Humanoid`. Після відродження він **новий**, тому такі налаштування роблять у `CharacterAdded`.

## Від деталі до гравця

У події `Touched` є деталь, а щоб нарахувати очки, потрібен гравець:

```text
hit                              нога
hit.Parent                       персонаж
Players:GetPlayerFromCharacter(hit.Parent)   гравець або nil
```

## leaderstats

Якщо покласти у гравця папку з іменем саме `leaderstats`, Roblox покаже її вміст у таблиці праворуч угорі:

```luau play
local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)
  local stats = Instance.new("Folder")
  stats.Name = "leaderstats"
  stats.Parent = player

  local points = Instance.new("IntValue")
  points.Name = "Points"
  points.Value = 0
  points.Parent = stats

  while player.Parent do
    task.wait(1)
    points.Value += 1
  end
end)
```

`IntValue` — об’єкт, що зберігає ціле число. Саме число лежить у `.Value`.

:::quiz
? Код `player.leaderstats.Points += 1` дає помилку. Чому?
- `+=` не працює в Roblox
+ `Points` — це об’єкт IntValue, а число лежить у `Points.Value`
- Спершу потрібен `WaitForChild`
= Додати 1 до об’єкта не можна. Правильно: `player.leaderstats.Points.Value += 1`.
:::

:::task pl-stats | Таблиця лідерів | 1
Кожному гравцеві, який заходить, створи `leaderstats` з двома `IntValue`: `Coins` зі значенням 0 та `Level` зі значенням 1.
@start
local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)

end)
@hint
Спершу папка: `Instance.new("Folder")`, ім’я точно `leaderstats`, батько — `player`.
@hint
Два значення з батьком `stats`.
@solution
local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)
  local stats = Instance.new("Folder")
  stats.Name = "leaderstats"

  local coins = Instance.new("IntValue")
  coins.Name = "Coins"
  coins.Parent = stats

  local level = Instance.new("IntValue")
  level.Name = "Level"
  level.Value = 1
  level.Parent = stats

  stats.Parent = player
end)
@tests
__test("Перший гравець має Coins = 0 та Level = 1", function()
  local ls = T.me():FindFirstChild("leaderstats")
  __ok(ls, "Немає leaderstats")
  __ok(ls:FindFirstChild("Coins") and ls:FindFirstChild("Level"), "Бракує Coins або Level")
  __eq(ls.Coins.Value, 0, "Coins") __eq(ls.Level.Value, 1, "Level")
end)
__test("Другий гравець має власну таблицю", function()
  local p = T.join("Oryna")
  __ok(p:FindFirstChild("leaderstats"), "У Oryna немає leaderstats")
  p.leaderstats.Coins.Value = 9
  __eq(T.me().leaderstats.Coins.Value, 0)
end)
:::

:::task pl-coins | Монети | 2
У папці `workspace.Coins` лежать монети. Коли гравець торкається монети, вона зникає, а його `leaderstats.Coins` зростає рівно на 1. Таблиця лідерів уже створена.
@world
World.stats({{"Coins", 0}})
local f = World.new("Folder", {Name = "Coins"}, workspace)
for i = 1, 6 do World.coin(i * 5 - 17, 2.2, 8 - i * 3, f) end
@start
local Players = game:GetService("Players")

for _, coin in workspace.Coins:GetChildren() do

end
@hint
У циклі під’єднай `coin.Touched`. Усередині: `local player = Players:GetPlayerFromCharacter(hit.Parent)`.
@hint
Якщо гравця знайдено, спершу `coin:Destroy()`, потім додай 1 до `player.leaderstats.Coins.Value`. Знищений об’єкт більше не надсилає подій, тож подвійного зарахування не буде.
@solution
local Players = game:GetService("Players")

for _, coin in workspace.Coins:GetChildren() do
  coin.Touched:Connect(function(hit)
    local player = Players:GetPlayerFromCharacter(hit.Parent)
    if not player then return end
    coin:Destroy()
    player.leaderstats.Coins.Value += 1
  end)
end
@tests
local coins = workspace.Coins
__test("Монета зникає і дає +1", function()
  T.on(coins:GetChildren()[1])
  __eq(#coins:GetChildren(), 5, "Монет лишилося")
  __eq(T.me().leaderstats.Coins.Value, 1, "Coins")
end)
__test("Наступна теж", function() T.on(coins:GetChildren()[1]) __eq(T.me().leaderstats.Coins.Value, 2, "Coins") end)
__test("Чужа монета мені не зараховується", function()
  local p = T.join("Oryna")
  T.on(coins:GetChildren()[1], p)
  __eq(p.leaderstats.Coins.Value, 1, "Coins в Oryna")
  __eq(T.me().leaderstats.Coins.Value, 2, "Мої Coins")
end)
__test("Предмети монет не збирають", function() T.touchWith(coins:GetChildren()[1], workspace.SpawnLocation) __eq(#coins:GetChildren(), 3) end)
:::

:::task pl-speed | Швидкі ноги | 1
Зроби так, щоб усі гравці завжди бігали зі швидкістю 30 (звичайна — 16), зокрема й після відродження.
@start
local Players = game:GetService("Players")

@hint
Швидкість — це `WalkSpeed` у Humanoid. Після відродження Humanoid новий.
@hint
Усередині `PlayerAdded` під’єднай `player.CharacterAdded`.
@solution
local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)
  player.CharacterAdded:Connect(function(character)
    character:WaitForChild("Humanoid").WalkSpeed = 30
  end)
end)
@tests
__test("Швидкість 30", function() __eq(T.human().WalkSpeed, 30) end)
__test("Після відродження теж 30", function() T.human().Health = 0 T.wait(4) __eq(T.human().Health, 100, "Здоров’я") __eq(T.human().WalkSpeed, 30) end)
__test("Працює для інших гравців", function() __eq(T.human(T.join("Oryna")).WalkSpeed, 30) end)
:::

# time | Час і цикли | task.wait, task.spawn, Heartbeat

Скрипти працюють паралельно з грою. `task.wait(n)` зупиняє **лише поточний потік** і повертає, скільки минуло насправді.

```luau play
World.part("Light", 0, 6, 4, 3, 3, 3, Color3.fromRGB(196, 40, 28), {Material = "Neon"})
--@@
local colors = {
  Color3.fromRGB(196, 40, 28),
  Color3.fromRGB(245, 205, 48),
  Color3.fromRGB(75, 151, 75),
}

while true do
  for _, color in colors do
    workspace.Light.Color = color
    task.wait(0.8)
  end
end
```

Нескінченний цикл — звична річ, якщо в ньому є `task.wait`. Без паузи скрипт захопить керування, і Roblox зупинить його з помилкою `Script timeout: exhausted allowed execution time`. Можеш прибрати `task.wait` вище й перевірити.

## Кілька справ одночасно

Після `while true do` код не виконається ніколи. Щоб робити дві справи, запускай їх в окремих потоках:

```luau
task.spawn(function()
  for i = 1, 3 do
    print("перший", i)
    task.wait(0.5)
  end
end)

task.delay(1.2, function() print("рівно за 1.2 с") end)

print("Основний потік не чекає")
```

`task.spawn` починає одразу, `task.delay` — через заданий час. Старі `wait`, `spawn` і `delay` ще трапляються в чужому коді, але менш точні: бери версії з `task`.

## Кожен кадр

Для плавного руху є подія `Heartbeat` служби `RunService`. Вона спрацьовує щокадру й передає `dt` — скільки секунд минуло від попереднього. Множ на `dt`, і швидкість не залежатиме від частоти кадрів.

```luau play
World.part("Cube", 0, 5, 4, 4, 4, 4, Color3.fromRGB(13, 105, 172))
--@@
local RunService = game:GetService("RunService")
local cube = workspace.Cube
local t = 0

RunService.Heartbeat:Connect(function(dt)
  t += dt
  cube.Position = Vector3.new(0, 5 + math.sin(t * 2) * 2, 4)
end)
```

:::quiz
? Що станеться, якщо написати `cube.CFrame *= CFrame.Angles(0, 0.1, 0)` у Heartbeat без `dt`?
- Помилка
+ Швидкість обертання залежатиме від частоти кадрів
- Куб не обертатиметься
= На сервері з 60 кадрами за секунду вийде вдвічі швидше, ніж з 30. З `dt` швидкість однакова завжди.
:::

:::task ti-platform | Зникома платформа | 2
Платформа `Platform` має по колу бути 2 секунди видимою, потім 2 секунди зниклою. Коли її немає, `Transparency = 1` і `CanCollide = false`.
@world
World.part("Platform", 0, 5, 4, 8, 1, 8, Color3.fromRGB(75, 151, 75))
World.part("Tower", 0, 2.5, 12, 6, 5, 4)
World.part("Goal", 0, 2.5, -6, 6, 5, 6, Color3.fromRGB(245, 205, 48))
@start
local platform = workspace.Platform

@hint
`while true do`, а всередині: пауза, сховати, пауза, показати.
@solution
local platform = workspace.Platform

while true do
  task.wait(2)
  platform.Transparency = 1
  platform.CanCollide = false
  task.wait(2)
  platform.Transparency = 0
  platform.CanCollide = true
end
@tests
local p = workspace.Platform
__test("Спершу видима", function() __eq(p.CanCollide, true) __eq(p.Transparency, 0) end)
__test("За 2 секунди зникає", function() T.wait(2.2) __eq(p.CanCollide, false, "CanCollide") __eq(p.Transparency, 1, "Transparency") end)
__test("Ще за 2 повертається", function() T.wait(2) __eq(p.CanCollide, true, "CanCollide") __eq(p.Transparency, 0, "Transparency") end)
__test("І так по колу", function() T.wait(2) __eq(p.CanCollide, false) T.wait(2) __eq(p.CanCollide, true) end)
:::

:::task ti-start | Зворотний відлік | 1
Виведи відлік `5`, `4`, `3`, `2`, `1` з паузою в 1 секунду, а потім `Старт!` і знищ бар’єр `workspace.Gate`.
@world
World.part("Gate", 0, 4, 8, 30, 8, 1, Color3.fromRGB(196, 40, 28), {Transparency = 0.4})
@start
local gate = workspace.Gate

@hint
Цикл із від’ємним кроком: `for i = 5, 1, -1 do`.
@solution
local gate = workspace.Gate

for i = 5, 1, -1 do
  print(i)
  task.wait(1)
end

print("Старт!")
gate:Destroy()
@tests
__test("Відлік іде поступово", function()
  __ok(T.printed("5"), "Немає 5")
  __ok(not T.printed("3"), "3 з’явилося одразу, без паузи")
  T.wait(2.2)
  __ok(T.printed("3"), "За 2 секунди мало бути 3")
end)
__test("До старту бар’єр стоїть", function() __ok(workspace:FindFirstChild("Gate"), "Бар’єр зник зарано") end)
__test("Наприкінці «Старт!» і бар’єра немає", function()
  T.wait(3.2)
  __ok(T.printed("Старт!"), "Немає рядка «Старт!»")
  __ok(not workspace:FindFirstChild("Gate"), "Бар’єр досі на місці")
end)
:::

:::task ti-spin | Млин | 2
Лопать `Blade` має безперервно обертатися навколо осі Y зі швидкістю 90 градусів за секунду. Скористайся `Heartbeat`.
@world
World.part("Pole", 0, 3, 4, 1, 6, 1)
World.part("Blade", 0, 6.5, 4, 16, 1, 2, Color3.fromRGB(196, 40, 28))
@start
local RunService = game:GetService("RunService")
local blade = workspace.Blade

RunService.Heartbeat:Connect(function(dt)

end)
@hint
За один кадр треба повернути на `math.rad(90) * dt`.
@hint
`blade.CFrame *= CFrame.Angles(0, кут, 0)`
@solution
local RunService = game:GetService("RunService")
local blade = workspace.Blade

RunService.Heartbeat:Connect(function(dt)
  blade.CFrame *= CFrame.Angles(0, math.rad(90) * dt, 0)
end)
@tests
local b = workspace.Blade
__test("За секунду — чверть оберту", function()
  local before = b.CFrame.LookVector
  T.wait(1)
  __near(math.deg(math.acos(math.clamp(before:Dot(b.CFrame.LookVector), -1, 1))), 90, 3, "Кут")
end)
__test("Лопать лишається на місці", function() __near(b.Position, Vector3.new(0, 6.5, 4), 0.05) end)
__test("Обертається навколо вертикалі", function() __near(b.CFrame.UpVector, Vector3.new(0, 1, 0), 0.01) end)
:::

# tween | Плавний рух | TweenService і ProximityPrompt

Рухати щось плавно вручну незручно. `TweenService` сам змінює властивості від поточного значення до заданого:

```luau play
World.part("Lift", 0, 0.5, 5, 8, 1, 8, Color3.fromRGB(13, 105, 172))
--@@
local TweenService = game:GetService("TweenService")
local lift = workspace.Lift

local info = TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local goal = {
  Position = Vector3.new(0, 10, 5),
  Color = Color3.fromRGB(245, 205, 48),
}

local tween = TweenService:Create(lift, info, goal)
task.wait(1)
tween:Play()

tween.Completed:Wait()   -- чекаємо, доки завершиться
print("Приїхали")
```

`TweenInfo.new(час, стиль, напрямок, повтори, назад, затримка)`. Повтори `-1` означають «без кінця», `true` на п’ятому місці — після кожного разу повертатися назад.

Спробуй інші стилі: `Bounce`, `Elastic`, `Back`, `Linear`.

> Персонаж, що стоїть на закріпленій деталі, не їде разом з нею, коли її рухає твін. Вертикальний ліфт його підніме, а з горизонтальної платформи він поступово з’їде. Для таких платформ у Roblox беруть фізичні обмеження на зразок `PrismaticConstraint`.

## ProximityPrompt

Підказка «натисни E» — готовий об’єкт. Поклади його в деталь і слухай подію `Triggered`, яка одразу передає гравця:

```luau play
World.part("Chest", 0, 1.5, 6, 4, 3, 3, Color3.fromRGB(124, 92, 70))
--@@
local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Відкрити"
prompt.ObjectText = "Скриня"
prompt.Parent = workspace.Chest

prompt.Triggered:Connect(function(player)
  print(`{player.Name} відкриває скриню`)
  workspace.Chest.Color = Color3.fromRGB(245, 205, 48)
end)
```

:::quiz
? Що означає `TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1, true)`?
- Рух за 1 секунду, один раз
- Рух без кінця в один бік
+ Рух туди й назад без кінця, по секунді в кожен бік
= `-1` — нескінченні повтори, `true` — повертатися назад.
:::

:::task tw-door | Двері, що їдуть угору | 2
У дверях `Door` є `Prompt` (ProximityPrompt). Перше натискання плавно, за 1 секунду, піднімає двері на 9 студів, наступне опускає назад, і так по черзі.
@world
local d = World.part("Door", 0, 5, 4, 8, 10, 1, Color3.fromRGB(105, 64, 40))
World.new("ProximityPrompt", {Name = "Prompt", ActionText = "Відчинити", MaxActivationDistance = 12}, d)
World.part("WallL", -14, 5, 4, 20, 10, 1)
World.part("WallR", 14, 5, 4, 20, 10, 1)
@start
local TweenService = game:GetService("TweenService")
local door = workspace.Door
local info = TweenInfo.new(1)

local closed = door.Position
local opened = closed + Vector3.new(0, 9, 0)
local isOpen = false

door.Prompt.Triggered:Connect(function(player)

end)
@hint
Переверни прапорець: `isOpen = not isOpen`. Мета залежить від нього: `if isOpen then opened else closed`.
@hint
`TweenService:Create(door, info, {Position = goal}):Play()`
@solution
local TweenService = game:GetService("TweenService")
local door = workspace.Door
local info = TweenInfo.new(1)

local closed = door.Position
local opened = closed + Vector3.new(0, 9, 0)
local isOpen = false

door.Prompt.Triggered:Connect(function(player)
  isOpen = not isOpen
  local goal = if isOpen then opened else closed
  TweenService:Create(door, info, {Position = goal}):Play()
end)
@tests
local d = workspace.Door
__test("Рух плавний, не стрибком", function()
  T.prompt(d.Prompt) T.wait(0.3)
  local y = d.Position.Y
  __ok(y > 5.2 and y < 13.8, "За 0,35 с висота вже " .. math.floor(y * 10) / 10)
end)
__test("За секунду двері вгорі", function() T.wait(0.9) __near(d.Position, Vector3.new(0, 14, 4), 0.05) end)
__test("Друге натискання опускає", function() T.prompt(d.Prompt) T.wait(1.2) __near(d.Position, Vector3.new(0, 5, 4), 0.05) end)
__test("Третє знову піднімає", function() T.prompt(d.Prompt) T.wait(1.2) __near(d.Position, Vector3.new(0, 14, 4), 0.05) end)
:::

:::task tw-saw | Пилка | 2
Пилка `Saw` має без зупинки їздити вздовж осі X: від свого місця на 20 студів праворуч за 2 секунди й назад. Зроби це **одним** твіном, без циклів.
@world
World.part("Saw", -10, 1.5, 5, 3, 3, 1, Color3.fromRGB(196, 40, 28), {Material = "Neon"})
World.part("Rail", 0, 0.1, 5, 24, 0.2, 0.5)
@start
local TweenService = game:GetService("TweenService")
local saw = workspace.Saw

@hint
Повтори `-1` і повернення `true` — четвертий і п’ятий аргументи `TweenInfo.new`.
@hint
Для рівномірного руху підійде `Enum.EasingStyle.Linear`. Мета: `saw.Position + Vector3.new(20, 0, 0)`.
@solution
local TweenService = game:GetService("TweenService")
local saw = workspace.Saw

local info = TweenInfo.new(2, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, true)
local goal = {Position = saw.Position + Vector3.new(20, 0, 0)}

TweenService:Create(saw, info, goal):Play()
@tests
local s = workspace.Saw
__test("За 2 секунди праворуч", function() T.wait(1.8) __near(s.Position, Vector3.new(10, 1.5, 5), 1) end)
__test("За 4 — знову на початку", function() T.wait(2) __near(s.Position, Vector3.new(-10, 1.5, 5), 1) end)
__test("Рух не зупиняється", function() T.wait(10) __near(s.Position, Vector3.new(10, 1.5, 5), 1) end)
:::

:::studio
- Постав двері з `ProximityPrompt` у своїй грі й перенеси туди скрипт з завдання.
- Поміняй `EasingStyle` на `Bounce` і порівняй.
- Збережи гру: **File → Save to File** або **Publish** (вона лишиться приватною).
:::
