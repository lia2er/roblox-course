=== Клієнт і сервер

# network | Хто що виконує | Сервер, клієнт і реплікація

Кожна гра в Roblox мережева, навіть якщо в ній один гравець. Працюють одночасно:

- **сервер** — комп’ютер Roblox, на якому живе справжній стан гри;
- **клієнт** — пристрій гравця. Показує світ, приймає натискання. Кожен гравець має свій.

`Script` виконується на сервері, `LocalScript` — на клієнті. Від місця залежить, хто бачить об’єкт і чи запуститься скрипт:

```text
ServerScriptService     скрипти сервера, клієнти їх не бачать
ServerStorage           заготовки, доступні лише серверу
ReplicatedStorage       спільне: модулі, RemoteEvent, заготовки
StarterPlayerScripts    LocalScript, копія кожному гравцеві
StarterGui              інтерфейс, копія в PlayerGui кожного
workspace               світ, його бачать усі
```

## Зміни йдуть лише в один бік

Усе, що змінив сервер, побачать усі. Те, що змінив клієнт, лишається тільки в нього. У прикладі нижче два скрипти, їх розділяють рядки `--//`. Запусти й порівняй, що бачать обидві сторони:

```luau play
World.part("Wall", 0, 4, 2, 12, 8, 1, nil, {BrickColor = BrickColor.new("Bright blue")})
--@@
--// Script: ServerScriptService
print("Сервер: стіна", workspace.Wall.BrickColor.Name)
task.wait(3)
print("Сервер: стіна досі", workspace.Wall.BrickColor.Name)

--// LocalScript: StarterPlayerScripts
task.wait(1)
workspace.Wall.BrickColor = BrickColor.new("Bright red")
print("Клієнт: у мене стіна", workspace.Wall.BrickColor.Name)
```

Стіна на твоєму екрані червона, але для сервера та інших гравців вона синя. Це захист: зламаний клієнт не може зіпсувати гру решті.

Є виняток: власний персонаж. Його рухом керує клієнт, і сервер ці рухи приймає.

## Що де робити

- **Сервер:** очки, гроші, здоров’я, покупки, збереження. Усе, на чому можна шахраювати.
- **Клієнт:** клавіші, інтерфейс, камера, звуки, візуальні ефекти.

У `LocalScript` гравець — це `game.Players.LocalPlayer`. На сервері `LocalPlayer` дорівнює `nil`, бо гравців там багато.

> У новіших проєктах замість `LocalScript` часто беруть `Script` з властивістю `RunContext = Client` у `ReplicatedStorage`. Правила для нього ті самі.

:::quiz
? `LocalScript` виконав `player.leaderstats.Coins.Value = 9999`. Що буде?
- Гравець розбагатів
+ Гравець бачить 9999 у себе, але на сервері нічого не змінилося
- Помилка
= Зміна клієнта на сервер не потрапляє. Під час покупки сервер перевірить власне значення.
:::

:::quiz
? Куди покласти меч-заготовку, яку видає лише сервер і про яку гравці не мають знати?
- ReplicatedStorage
- workspace
+ ServerStorage
= Вміст `ServerStorage` клієнтам не передається. `ReplicatedStorage` може переглянути будь-який клієнт.
:::

:::task ne-secret | Таємний прохід | 1 | LocalScript
Стіна `SecretWall` має стати прохідною (`CanCollide = false`) та напівпрозорою (`Transparency = 0.6`) **лише для цього гравця**. Код виконується на клієнті.
@world
World.part("SecretWall", 0, 5, 4, 10, 10, 1, Color3.fromRGB(99, 95, 98))
World.part("WallL", -15, 5, 4, 20, 10, 1)
World.part("WallR", 15, 5, 4, 20, 10, 1)
World.part("Treasure", 0, 1.5, -6, 3, 3, 3, Color3.fromRGB(245, 205, 48), {Material = "Neon"})
@start
-- LocalScript: виконується на пристрої гравця

@hint
Просто зміни властивості `workspace:WaitForChild("SecretWall")`. Оскільки це LocalScript, інші нічого не помітять.
@solution
local wall = workspace:WaitForChild("SecretWall")
wall.CanCollide = false
wall.Transparency = 0.6
@tests
local w = workspace.SecretWall
__test("Гравець бачить прохід", function()
  __eq(T.clientView(function() return w.CanCollide end), false, "CanCollide")
  __eq(T.clientView(function() return w.Transparency end), 0.6, "Transparency")
end)
__test("Для сервера стіна звичайна", function() __eq(w.CanCollide, true) __eq(w.Transparency, 0) end)
__test("Крізь неї можна пройти", function()
  T.put(nil, Vector3.new(0, 3.05, 8)) T.hold(0, -1) T.wait(0.8) T.hold()
  __ok(T.me().Character.HumanoidRootPart.Position.Z < 0, "Стіна не пустила")
end)
:::

# remotes | RemoteEvent | Розмова між клієнтом і сервером

Клієнт знає, що натиснуто клавішу. Сервер вирішує, що від цього станеться. Зв’язує їх `RemoteEvent`, який кладуть у `ReplicatedStorage`, щоб бачили обидві сторони.

Запусти, клацни у світ і кілька разів натисни `F`:

```luau play
World.new("RemoteEvent", {Name = "DropBall"}, game.ReplicatedStorage)
--@@
--// Script: ServerScriptService
local DropBall = game.ReplicatedStorage.DropBall

DropBall.OnServerEvent:Connect(function(player)
  print("Сервер: прохання від", player.Name)
  local ball = Instance.new("Part")
  ball.Shape = Enum.PartType.Ball
  ball.Size = Vector3.new(3, 3, 3)
  ball.BrickColor = BrickColor.random()
  ball.Position = player.Character.Head.Position + Vector3.new(0, 10, -8)
  ball.Parent = workspace
  game.Debris:AddItem(ball, 8)   -- прибрати через 8 секунд
end)

--// LocalScript: StarterPlayerScripts
local UserInputService = game:GetService("UserInputService")
local DropBall = game.ReplicatedStorage:WaitForChild("DropBall")

UserInputService.InputBegan:Connect(function(input, processed)
  if processed then return end   -- гравець друкує в чаті чи тисне кнопку
  if input.KeyCode == Enum.KeyCode.F then
    DropBall:FireServer()
  end
end)
```

## Три напрямки

```text
клієнт → сервер        remote:FireServer(дані)
                       remote.OnServerEvent:Connect(function(player, дані)

сервер → один гравець  remote:FireClient(player, дані)
сервер → усі           remote:FireAllClients(дані)
                       remote.OnClientEvent:Connect(function(дані)
```

На сервері першим параметром завжди приходить `player`. Його додає сам Roblox, підробити його неможливо. Решту надсилає клієнт, і вона **може бути якою завгодно**.

Якщо потрібна відповідь, є `RemoteFunction`: клієнт викликає `InvokeServer(...)` і чекає на результат.

```luau play
World.new("RemoteFunction", {Name = "GetPrice"}, game.ReplicatedStorage)
--@@
--// Script: ServerScriptService
local prices = {Sword = 60, Shield = 40}

game.ReplicatedStorage.GetPrice.OnServerInvoke = function(player, item)
  return prices[item]
end

--// LocalScript: StarterPlayerScripts
local GetPrice = game.ReplicatedStorage:WaitForChild("GetPrice")
print("Меч коштує", GetPrice:InvokeServer("Sword"))
print("Дракон коштує", GetPrice:InvokeServer("Dragon"))
```

## Не вір клієнтові

Шахраї вміють надсилати будь-які події з будь-якими даними. Тому клієнт **просить** («хочу купити меч»), а сервер **вирішує**: чи є такий товар, скільки він коштує насправді, чи вистачає грошей.

:::quiz
? Який обробник безпечніший?
- `function(player, item, price) coins.Value -= price end`
- `function(player, newCoins) coins.Value = newCoins end`
+ `function(player, item) local price = prices[item] ... end`
= Ціну має знати сервер. У першому варіанті шахрай надішле ціну 0 або від’ємну, у другому сам напише собі гроші.
:::

:::task re-shop | Магазин | 2
Клієнт надсилає подію `BuyItem` з назвою товару й ціною, яку він бачить на екрані. Ціна від клієнта може бути підробкою. Напиши серверну частину:

- товари й ціни: `Sword` — 60, `Shield` — 40;
- якщо такого товару немає або бракує монет, нічого не робити;
- інакше забрати монети й позначити покупку: `player:SetAttribute(item, true)`.
@world
World.stats({{"Coins", 100}})
World.new("RemoteEvent", {Name = "BuyItem"}, game.ReplicatedStorage)
@start
local BuyItem = game.ReplicatedStorage.BuyItem
local prices = {Sword = 60, Shield = 40}

BuyItem.OnServerEvent:Connect(function(player, item, clientPrice)

end)
@hint
Справжня ціна: `local price = prices[item]`. Для невідомого товару буде `nil`, тоді `return`.
@hint
Гроші: `player.leaderstats.Coins.Value`.
@solution
local BuyItem = game.ReplicatedStorage.BuyItem
local prices = {Sword = 60, Shield = 40}

BuyItem.OnServerEvent:Connect(function(player, item, clientPrice)
  local price = prices[item]
  if not price then return end

  local coins = player.leaderstats.Coins
  if coins.Value < price then return end

  coins.Value -= price
  player:SetAttribute(item, true)
end)
@tests
local r, me = game.ReplicatedStorage.BuyItem, T.me()
local function coins() return me.leaderstats.Coins.Value end
__test("Купівля меча: 100 → 40", function() T.server(r, me, "Sword", 60) __eq(coins(), 40, "Coins") __eq(me:GetAttribute("Sword"), true, "Атрибут Sword") end)
__test("Підроблена ціна не діє", function() T.server(r, me, "Shield", 1) __eq(coins(), 0, "Coins") end)
__test("Без грошей купити не можна", function()
  local p = T.join("Oryna") p.leaderstats.Coins.Value = 39
  T.server(r, p, "Shield", 40)
  __eq(p.leaderstats.Coins.Value, 39, "Coins") __eq(p:GetAttribute("Shield"), nil, "Атрибут Shield")
end)
__test("Невідомий товар і сміття не ламають скрипт", function()
  local before = T.errors()
  T.server(r, me, "Dragon", 0) T.server(r, me) T.server(r, me, {1, 2}) T.server(r, me, 42)
  __eq(T.errors(), before, "Помилок у скрипті") __eq(coins(), 0, "Coins")
end)
:::

:::task re-news | Новини від сервера | 2 | LocalScript
Напиши клієнтську частину:

1. коли приходить подія `Announce` з текстом, вивести `[Сервер] текст`;
2. **після** цього один раз повідомити сервер, що гравець готовий: подія `ClientReady` без даних.
@world
World.new("RemoteEvent", {Name = "Announce"}, game.ReplicatedStorage)
World.new("RemoteEvent", {Name = "ClientReady"}, game.ReplicatedStorage)
game.ReplicatedStorage.ClientReady.OnServerEvent:Connect(function(player)
  game.ReplicatedStorage.Announce:FireClient(player, "Вітаємо, " .. player.Name .. "!")
end)
@start
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Announce = ReplicatedStorage:WaitForChild("Announce")
local ClientReady = ReplicatedStorage:WaitForChild("ClientReady")

@hint
Події від сервера клієнт слухає через `Announce.OnClientEvent:Connect(function(text) ... end)`.
@hint
Надіслати на сервер: `ClientReady:FireServer()`.
@solution
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Announce = ReplicatedStorage:WaitForChild("Announce")
local ClientReady = ReplicatedStorage:WaitForChild("ClientReady")

Announce.OnClientEvent:Connect(function(text)
  print(`[Сервер] {text}`)
end)

ClientReady:FireServer()
@tests
local rs = game.ReplicatedStorage
__test("ClientReady надіслано рівно раз", function() __eq((T.sent(rs.ClientReady)), 1) end)
__test("Привітання від сервера виведено", function() __ok(T.printed("[Сервер] Вітаємо, Sova!"), "Такого рядка в Output немає") end)
__test("Наступні новини теж", function() T.client(rs.Announce, "Почався дощ") __ok(T.printed("[Сервер] Почався дощ"), "Такого рядка в Output немає") end)
:::

# gui | Інтерфейс | ScreenGui, UDim2, кнопки й лічильники

Інтерфейс — теж об’єкти. `ScreenGui` лежить у `StarterGui`, а кожен гравець отримує копію у своєму `PlayerGui`. Керує ним `LocalScript`.

```luau play LocalScript
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Parent = player:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Size = UDim2.fromOffset(260, 70)
button.Position = UDim2.fromScale(0.5, 0.8)
button.AnchorPoint = Vector2.new(0.5, 0.5)
button.BackgroundColor3 = Color3.fromRGB(28, 122, 60)
button.TextColor3 = Color3.new(1, 1, 1)
button.TextSize = 26
button.Text = "Натисни мене"
button.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = button

local clicks = 0
button.Activated:Connect(function()
  clicks += 1
  button.Text = `Натиснуто: {clicks}`
end)
```

`Activated` спрацьовує і від миші, і від дотику, і від геймпада, тож бери його замість `MouseButton1Click`.

## UDim2: частка плюс пікселі

Екрани різні, тому розмір і позиція складаються з двох частин:

```text
UDim2.new(0.5, -100, 0, 20)
          └ X ─────┘ └ Y ┘
X: 50% ширини екрана мінус 100 пікселів
Y: 0% висоти плюс 20 пікселів
```

Скорочення: `UDim2.fromScale(0.5, 0.8)` — лише частки, `UDim2.fromOffset(260, 70)` — лише пікселі. `AnchorPoint` каже, якою точкою елемент стає в цю позицію: (0, 0) — лівий верхній кут, (0.5, 0.5) — центр.

## Стежити за значенням

Інтерфейс не перевіряє число щосекунди, а чекає на подію `Changed`:

```text
coins.Changed:Connect(function(newValue) ... end)          IntValue та подібні
humanoid.HealthChanged:Connect(function(health) ... end)   здоров’я
part:GetPropertyChangedSignal("Color"):Connect(...)        будь-яка властивість
```

`Changed` не спрацює для початкового значення. Тому оновлення роблять функцією, яку під’єднують до події **і** викликають раз одразу.

:::quiz
? Кнопка має бути завжди в правому нижньому куті з відступом 20. Що підійде?
- `Position = UDim2.fromOffset(1900, 1060)`
+ `Position = UDim2.new(1, -20, 1, -20)` та `AnchorPoint = Vector2.new(1, 1)`
- `Position = UDim2.fromScale(1, 1)`
= Частка 1 — правий нижній кут будь-якого екрана, мінус 20 — відступ, а AnchorPoint (1, 1) прив’язує кнопку її власним правим нижнім кутом.
:::

:::task gu-coins | Лічильник монет | 1 | LocalScript
У гравця вже є `leaderstats.Coins` і напис `PlayerGui.Hud.CoinsLabel`. Зроби, щоб напис завжди показував `Монети: N`, починаючи з самого входу в гру. Запусти й позбирай монети.
@world
World.stats({{"Coins", 0}})
World.coinField(6)
World.hud({{"TextLabel", {Name = "CoinsLabel", Text = "...", Size = UDim2.fromOffset(230, 56), Position = UDim2.fromOffset(24, 24), BackgroundColor3 = Color3.fromRGB(30, 33, 40), TextColor3 = Color3.fromRGB(245, 205, 48), TextSize = 26, BorderSizePixel = 0}}})
@start
local player = game:GetService("Players").LocalPlayer

local label = player.PlayerGui:WaitForChild("Hud").CoinsLabel
local coins = player:WaitForChild("leaderstats"):WaitForChild("Coins")

@hint
Напиши функцію `update`, що задає `label.Text`.
@hint
`coins.Changed:Connect(update)`, а нижче просто `update()`.
@solution
local player = game:GetService("Players").LocalPlayer

local label = player.PlayerGui:WaitForChild("Hud").CoinsLabel
local coins = player:WaitForChild("leaderstats"):WaitForChild("Coins")

local function update()
  label.Text = `Монети: {coins.Value}`
end

coins.Changed:Connect(update)
update()
@tests
local label = T.me().PlayerGui.Hud.CoinsLabel
local function text() return T.clientView(function() return label.Text end) end
__test("Одразу «Монети: 0»", function() __eq(text(), "Монети: 0") end)
__test("Оновлюється після зміни", function() T.me().leaderstats.Coins.Value = 7 T.wait(0.1) __eq(text(), "Монети: 7") end)
__test("І ще раз", function() T.me().leaderstats.Coins.Value = 12 T.wait(0.1) __eq(text(), "Монети: 12") end)
:::

:::task gu-shop | Вікно магазину | 1 | LocalScript
Кнопка `Hud.OpenButton` має показувати вікно `Hud.Shop`, а повторне натискання — ховати. Заразом міняй напис на кнопці: `Магазин`, коли вікно сховане, і `Закрити`, коли відкрите.
@world
local gui = World.hud({{"TextButton", {Name = "OpenButton", Text = "Магазин", Size = UDim2.fromOffset(170, 54), Position = UDim2.new(1, -24, 1, -24), AnchorPoint = Vector2.new(1, 1), BackgroundColor3 = Color3.fromRGB(13, 105, 172), TextColor3 = Color3.new(1, 1, 1), TextSize = 22}}})
World.new("UICorner", {}, gui.OpenButton)
local shop = World.new("Frame", {Name = "Shop", Visible = false, Size = UDim2.fromScale(0.5, 0.55), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(30, 33, 40)}, gui)
World.new("UICorner", {}, shop)
World.new("TextLabel", {Name = "Title", Text = "Товари", Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), TextSize = 30}, shop)
@start
local player = game:GetService("Players").LocalPlayer
local hud = player.PlayerGui:WaitForChild("Hud")

hud.OpenButton.Activated:Connect(function()

end)
@hint
Перемкнути видимість: `shop.Visible = not shop.Visible`.
@solution
local player = game:GetService("Players").LocalPlayer
local hud = player.PlayerGui:WaitForChild("Hud")

hud.OpenButton.Activated:Connect(function()
  hud.Shop.Visible = not hud.Shop.Visible
  hud.OpenButton.Text = if hud.Shop.Visible then "Закрити" else "Магазин"
end)
@tests
local hud = T.me().PlayerGui.Hud
local function see() return T.clientView(function() return hud.Shop.Visible end), T.clientView(function() return hud.OpenButton.Text end) end
__test("Перше натискання відкриває", function() T.click(hud.OpenButton) local v, t = see() __eq(v, true, "Visible") __eq(t, "Закрити", "Text") end)
__test("Друге закриває", function() T.click(hud.OpenButton) local v, t = see() __eq(v, false, "Visible") __eq(t, "Магазин", "Text") end)
:::

:::task gu-health | Смуга здоров’я | 3 | LocalScript
Смужка `Hud.Bar.Fill` має показувати здоров’я: її розмір — `UDim2.fromScale(частка, 1)`, де частка — здоров’я, поділене на максимум. Після відродження персонаж новий, і смужка має працювати далі. Перевір на червоних плитах.
@world
local gui = World.hud()
local bar = World.new("Frame", {Name = "Bar", Size = UDim2.fromOffset(360, 30), Position = UDim2.new(0.5, 0, 1, -40), AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromRGB(60, 20, 20)}, gui)
World.new("Frame", {Name = "Fill", Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.fromRGB(75, 194, 95), BorderSizePixel = 0}, bar)
for i = 1, 3 do
  local p = World.part("Hurt", i * 8 - 16, 0.3, 6, 5, 0.6, 5, Color3.fromRGB(196, 40, 28))
  p.Touched:Connect(function(hit) local h = hit.Parent:FindFirstChildOfClass("Humanoid") if h then h:TakeDamage(8) end end)
end
@start
local player = game:GetService("Players").LocalPlayer
local fill = player.PlayerGui:WaitForChild("Hud").Bar.Fill

local function track(character)
  local humanoid = character:WaitForChild("Humanoid")

end

@hint
Усередині `track` зроби функцію `update` і під’єднай її до `humanoid.HealthChanged`.
@hint
Під’єднай `track` до `player.CharacterAdded`. Персонаж міг з’явитися ще до скрипту, тож перевір і його: `if player.Character then track(player.Character) end`.
@solution
local player = game:GetService("Players").LocalPlayer
local fill = player.PlayerGui:WaitForChild("Hud").Bar.Fill

local function track(character)
  local humanoid = character:WaitForChild("Humanoid")

  local function update()
    fill.Size = UDim2.fromScale(humanoid.Health / humanoid.MaxHealth, 1)
  end

  humanoid.HealthChanged:Connect(update)
  update()
end

player.CharacterAdded:Connect(track)
if player.Character then
  track(player.Character)
end
@tests
local fill = T.me().PlayerGui.Hud.Bar.Fill
local function part() return T.clientView(function() return fill.Size.X.Scale end) end
__test("Спершу смужка повна", function() __near(part(), 1, 0.01, "Частка") end)
__test("Після удару на 40 — 0.6", function() T.human():TakeDamage(40) T.wait(0.1) __near(part(), 0.6, 0.01, "Частка") end)
__test("Після відродження знову повна", function() T.human().Health = 0 T.wait(4) __near(part(), 1, 0.01, "Частка") end)
__test("І стежить за новим персонажем", function() T.human():TakeDamage(75) T.wait(0.1) __near(part(), 0.25, 0.01, "Частка") end)
:::

# input | Керування | Клавіші, спринт і ривок

Натискання ловить клієнт через `UserInputService`:

```luau play LocalScript
local UserInputService = game:GetService("UserInputService")

UserInputService.InputBegan:Connect(function(input, processed)
  if processed then return end
  if input.UserInputType == Enum.UserInputType.Keyboard then
    print("натиснуто", input.KeyCode.Name)
  elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
    print("клік мишею")
  end
end)

UserInputService.InputEnded:Connect(function(input)
  if input.KeyCode == Enum.KeyCode.G then
    print("G відпущено")
  end
end)
```

Другий параметр, `processed`, дорівнює `true`, якщо Roblox уже використав це натискання: гравець пише в чат або тисне кнопку інтерфейсу. Такі пропускаємо.

Перевірити, чи клавіша натиснута зараз: `UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)`.

## ContextActionService

Дію можна прив’язати до кількох клавіш і зняти, коли вона не потрібна. Якщо третім аргументом передати `true`, на телефоні з’явиться кнопка:

```luau play LocalScript
local ContextActionService = game:GetService("ContextActionService")

local function honk(name, state, input)
  if state == Enum.UserInputState.Begin then
    print("Біп!")
  end
end

ContextActionService:BindAction("Honk", honk, true, Enum.KeyCode.H, Enum.KeyCode.ButtonX)
```

> Більшість гравців Roblox — на телефонах. Для кожної клавіші продумай кнопку на екрані.

:::task in-sprint | Спринт | 2 | LocalScript
Поки затиснуто лівий `Shift`, швидкість персонажа 28, коли відпущено — 16. Скрипт має працювати й після відродження.
@world
for i = 1, 6 do World.part("Mark" .. i, 0, 0.1, 10 - i * 12, 14, 0.2, 1, Color3.fromRGB(245, 205, 48)) end
@start
local player = game:GetService("Players").LocalPlayer
local UserInputService = game:GetService("UserInputService")

local function setSpeed(speed)

end
@hint
Щоразу бери персонажа заново: `local character = player.Character`, потім `character:FindFirstChildOfClass("Humanoid")`.
@hint
Дві події: `InputBegan` та `InputEnded`, в обох перевірка `input.KeyCode == Enum.KeyCode.LeftShift`.
@solution
local player = game:GetService("Players").LocalPlayer
local UserInputService = game:GetService("UserInputService")

local function setSpeed(speed)
  local character = player.Character
  local humanoid = character and character:FindFirstChildOfClass("Humanoid")
  if humanoid then
    humanoid.WalkSpeed = speed
  end
end

UserInputService.InputBegan:Connect(function(input, processed)
  if input.KeyCode == Enum.KeyCode.LeftShift and not processed then
    setSpeed(28)
  end
end)

UserInputService.InputEnded:Connect(function(input)
  if input.KeyCode == Enum.KeyCode.LeftShift then
    setSpeed(16)
  end
end)
@tests
local function speed() return T.clientView(function() return T.human().WalkSpeed end) end
__test("Shift натиснуто → 28", function() T.key("LeftShift", true) __eq(speed(), 28, "WalkSpeed") end)
__test("Відпущено → 16", function() T.key("LeftShift", false) __eq(speed(), 16, "WalkSpeed") end)
__test("Інші клавіші не впливають", function() T.key("G", true) __eq(speed(), 16, "WalkSpeed") T.key("G", false) end)
__test("Після відродження теж працює", function() T.human().Health = 0 T.wait(4) T.key("LeftShift", true) __eq(speed(), 28, "WalkSpeed") end)
:::

:::task in-dash | Ривок | 3 | LocalScript
Клавіша `Q` кидає персонажа вперед: кореневій деталі задається швидкість `LookVector * 80`. Наступний ривок можливий не раніше ніж через 2 секунди.
@start
local player = game:GetService("Players").LocalPlayer
local UserInputService = game:GetService("UserInputService")

@hint
Куди дивиться персонаж: `root.CFrame.LookVector`. Швидкість: `root.AssemblyLinearVelocity`.
@hint
Для перезарядки запам’ятовуй час: `local last = -10`, а потім порівнюй `os.clock() - last < 2`.
@solution
local player = game:GetService("Players").LocalPlayer
local UserInputService = game:GetService("UserInputService")
local last = -10

UserInputService.InputBegan:Connect(function(input, processed)
  if processed or input.KeyCode ~= Enum.KeyCode.Q then return end
  if os.clock() - last < 2 then return end

  local character = player.Character
  local root = character and character:FindFirstChild("HumanoidRootPart")
  if not root then return end

  last = os.clock()
  root.AssemblyLinearVelocity = root.CFrame.LookVector * 80
end)
@tests
local function dash(wait)
  local a = T.me().Character.HumanoidRootPart.Position
  T.key("Q", true) T.key("Q", false) T.wait(wait or 0.5)
  return (T.me().Character.HumanoidRootPart.Position - a).Magnitude
end
__test("Q кидає вперед", function()
  local z = T.me().Character.HumanoidRootPart.Position.Z
  local d = dash()
  __ok(d > 10, "Персонаж зсунувся лише на " .. math.floor(d))
  __ok(T.me().Character.HumanoidRootPart.Position.Z < z, "Рух не вперед")
end)
__test("Перезарядка 2 секунди", function() T.wait(1) __ok(dash(0.3) < 4, "Ривок спрацював зарано") end)
__test("Потім можна знову", function() T.wait(1) __ok(dash() > 10, "Ривок не спрацював") end)
:::

:::studio Перевір мережу по-справжньому
- Під час гри в Studio перемкни вид кнопкою **Client / Server** і подивися, чим відрізняються світи.
- Повтори приклад зі стіною: `Script` у `ServerScriptService` і `LocalScript` у `StarterPlayerScripts`.
- Зроби `ScreenGui` вручну: `StarterGui` → **+** → ScreenGui → TextButton. Розташуй мишею й подивись, як змінюються Scale та Offset у Properties.
:::
