=== Справжня гра

# modules | Модулі | ModuleScript, спільні налаштування і порядок у коді

Коли скриптів десятки, ті самі ціни й функції починають копіювати. `ModuleScript` зберігає їх в одному місці: він повертає таблицю, а інші скрипти отримують її через `require`.

```luau play
--// ModuleScript: ReplicatedStorage.Config
local Config = {}

Config.StartSpeed = 24
Config.Colors = {
  Lava = Color3.fromRGB(230, 80, 30),
  Safe = Color3.fromRGB(75, 151, 75),
}

function Config.describe(name)
  return `{name}: швидкість {Config.StartSpeed}`
end

return Config

--// Script: ServerScriptService
local Config = require(game.ReplicatedStorage.Config)

workspace.Baseplate.Color = Config.Colors.Safe
game.Players.PlayerAdded:Connect(function(player)
  print(Config.describe(player.Name))
  player.CharacterAdded:Connect(function(character)
    character:WaitForChild("Humanoid").WalkSpeed = Config.StartSpeed
  end)
end)
```

Код модуля виконується один раз на кожному боці, далі всі отримують ту саму таблицю. Але сервер і клієнт мають **різні** копії: якщо сервер змінить `Config.StartSpeed`, клієнт цього не помітить.

## Куди покласти

- `ReplicatedStorage` — те, що потрібне обом: ціни, назви, формули.
- `ServerStorage` або `ServerScriptService` — логіка сервера: гроші, збереження, антишахрайство. Клієнт такого коду не побачить.

Зручна звичка: один модуль на систему (`Shop`, `Rounds`, `Data`), а в `Script` лише кілька рядків, що їх запускають.

:::quiz
? Сервер зробив `require(Config)` і змінив у ньому `Config.Price = 5`. Що отримає LocalScript після свого `require`?
- 5
+ Початкове значення з коду модуля
- Помилку
= Таблиці модулів між сервером і клієнтом не синхронізуються. Для цього потрібні RemoteEvent, атрибути або об’єкти-значення.
:::

:::task mo-shop | Каталог товарів | 1 | ModuleScript: ReplicatedStorage.ShopConfig
Допиши модуль: `ShopConfig.getPrice(name)` повертає ціну товару зі списку `items` або `nil`, якщо такого немає.
@start
local ShopConfig = {}

ShopConfig.items = {
  {name = "Sword", price = 60},
  {name = "Shield", price = 40},
  {name = "Potion", price = 15},
}

-- додай функцію getPrice
@hint
Перебери `ShopConfig.items` і порівнюй `item.name` з `name`.
@hint
Модуль має закінчуватися рядком `return ShopConfig`.
@solution
local ShopConfig = {}

ShopConfig.items = {
  {name = "Sword", price = 60},
  {name = "Shield", price = 40},
  {name = "Potion", price = 15},
}

function ShopConfig.getPrice(name)
  for _, item in ShopConfig.items do
    if item.name == name then
      return item.price
    end
  end
  return nil
end

return ShopConfig
@tests
local function M() return require(game.ReplicatedStorage.ShopConfig) end
__test("require повертає таблицю", function() __eq(type(M()), "table") end)
> M().getPrice("Shield") => 40
> M().getPrice("Potion") => 15
> M().getPrice("Dragon") => nil
__test("Нові товари теж знаходяться", function() table.insert(M().items, {name = "Bow", price = 75}) __eq(M().getPrice("Bow"), 75) end)
:::

:::task mo-wallet | Гаманець | 2 | ModuleScript: ServerStorage.Wallet
Напиши серверний модуль, що зберігає гроші гравців у локальній таблиці:

- `Wallet.get(player)` — скільки є (спершу 0);
- `Wallet.add(player, amount)` — додати;
- `Wallet.spend(player, amount)` — якщо вистачає, забрати й повернути `true`, інакше нічого не міняти й повернути `false`.

Коли гравець виходить, його запис треба видалити, щоб не накопичувати сміття в пам’яті.
@start
local Players = game:GetService("Players")

local Wallet = {}
local balances = {}   -- [player] = гроші

return Wallet
@hint
`function Wallet.get(player) return balances[player] or 0 end`
@hint
Вихід гравця — подія `Players.PlayerRemoving`.
@solution
local Players = game:GetService("Players")

local Wallet = {}
local balances = {}   -- [player] = гроші

function Wallet.get(player)
  return balances[player] or 0
end

function Wallet.add(player, amount)
  balances[player] = Wallet.get(player) + amount
end

function Wallet.spend(player, amount)
  if Wallet.get(player) < amount then
    return false
  end
  balances[player] = Wallet.get(player) - amount
  return true
end

Players.PlayerRemoving:Connect(function(player)
  balances[player] = nil
end)

return Wallet
@tests
local W = require(game.ServerStorage.Wallet)
local me = T.me()
__test("Спершу 0", function() __eq(W.get(me), 0) end)
__test("add додає", function() W.add(me, 50) W.add(me, 25) __eq(W.get(me), 75) end)
__test("spend забирає, якщо вистачає", function() __eq(W.spend(me, 70), true) __eq(W.get(me), 5) end)
__test("і відмовляє, якщо ні", function() __eq(W.spend(me, 6), false) __eq(W.get(me), 5) end)
__test("Гравці незалежні", function()
  local p = T.join("Oryna")
  W.add(p, 10)
  __eq(W.get(me), 5) __eq(W.get(p), 10)
  T.leave(p)
  __eq(W.get(p), 0, "Після виходу Oryna")
end)
:::

# data | Збереження | DataStoreService, pcall і втрачений прогрес

Коли гравець виходить, усе про нього зникає. Щоб прогрес лишився, його записують у сховище. Працює воно лише на сервері, а кожен запис має ключ. Найчастіше це `UserId`: він не змінюється, на відміну від імені.

```luau play
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("Visits")

Players.PlayerAdded:Connect(function(player)
  local key = "player_" .. player.UserId

  local ok, result = pcall(function()
    return store:UpdateAsync(key, function(old)
      return (old or 0) + 1
    end)
  end)

  if ok then
    print(`{player.Name}: візит № {result}`)
  else
    warn("Сховище не відповіло:", result)
  end
end)
```

## Чому pcall

Методи з `Async` у назві звертаються через мережу до серверів Roblox, а мережа інколи підводить. Тоді метод викликає помилку, і без `pcall` скрипт зупиниться на півдорозі.

```text
store:GetAsync(key)              прочитати (nil, якщо запису немає)
store:SetAsync(key, value)       записати поверх
store:UpdateAsync(key, fn)       прочитати, змінити у fn і записати
store:IncrementAsync(key, n)     додати до числа
```

`UpdateAsync` безпечніший за пару Get і Set: якщо два сервери пишуть одночасно, дані не загубляться.

Зберігати можна числа, рядки, `true`/`false` і таблиці з них. Об’єкти (`Instance`, `Vector3`) — ні, їх розкладають на числа.

## Найдорожча помилка

Сховище не відповіло під час входу, гра вирішила «монет 0», гравець вийшов, і цей 0 **записався поверх** справжніх монет. Тому запам’ятовуй, чи вдалося завантажити, і не зберігай, якщо ні.

Зберігають у двох випадках: коли гравець виходить (`PlayerRemoving`) і коли зупиняється сервер (`game:BindToClose`).

> У Studio сховище спершу вимкнене. Опублікуй гру, потім **File → Experience Settings → Security → Enable Studio Access to API Services**. Для тестів краще мати окрему копію гри, щоб не зіпсувати дані справжніх гравців.

:::quiz
? `GetAsync` повернув `nil` без помилки. Що це означає?
- Сховище зламане
+ Для цього ключа ще нічого не записано: гравець новий
- Треба повторити запит
= Збій мережі — це помилка, яку ловить `pcall`. А `nil` — нормальна відповідь для нового ключа.
:::

:::task da-load | Завантаження | 2
Коли гравець заходить, створи `leaderstats` з `Coins` і завантаж значення зі сховища `Coins` за ключем `player_<UserId>`. Для нового гравця — 0. Якщо сховище не відповіло, теж лиши 0 та виведи попередження через `warn`: скрипт падати не має.
@world
World.options.noPlayer = true
@start
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("Coins")

Players.PlayerAdded:Connect(function(player)
  local stats = Instance.new("Folder")
  stats.Name = "leaderstats"
  stats.Parent = player

  local coins = Instance.new("IntValue")
  coins.Name = "Coins"
  coins.Parent = stats

  -- завантаж збережене значення
end)
@hint
`local ok, saved = pcall(function() return store:GetAsync("player_" .. player.UserId) end)`
@hint
Якщо `ok`, то `coins.Value = saved or 0`, інакше `warn(saved)`.
@solution
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("Coins")

Players.PlayerAdded:Connect(function(player)
  local stats = Instance.new("Folder")
  stats.Name = "leaderstats"
  stats.Parent = player

  local coins = Instance.new("IntValue")
  coins.Name = "Coins"
  coins.Parent = stats

  local ok, saved = pcall(function()
    return store:GetAsync("player_" .. player.UserId)
  end)

  if ok then
    coins.Value = saved or 0
  else
    warn("Не вдалося завантажити монети:", saved)
  end
end)
@tests
local function join(name, id) local p = T.join(name, id) T.wait(0.5) return p end
__test("Старий гравець отримує свої 250", function() T.data("Coins").player_77 = 250 __eq(join("Oryna", 77).leaderstats.Coins.Value, 250, "Coins") end)
__test("Новий починає з 0", function() __eq(join("Max", 78).leaderstats.Coins.Value, 0, "Coins") end)
__test("Збій сховища не ламає вхід", function()
  T.data("Coins").player_79 = 500
  T.failData(1)
  local before, lines = T.errors(), #T.output()
  local p = join("Levko", 79)
  __eq(T.errors(), before, "Помилок у скрипті")
  __eq(p.leaderstats.Coins.Value, 0, "Coins")
  __ok(#T.output() > lines, "Немає попередження про збій")
end)
__test("Після збою наступні заходять нормально", function() __eq(join("Oryna2", 77).leaderstats.Coins.Value, 250, "Coins") end)
:::

:::task da-save | Збереження | 3
Завантаження вже працює: якщо воно вдалося, гравець має атрибут `Loaded = true`. Допиши збереження у сховище `Coins` за ключем `player_<UserId>`:

- коли гравець виходить і коли зупиняється сервер;
- якщо запис не вдався, спробуй ще, загалом до 3 разів;
- якщо `Loaded` не `true`, не зберігай нічого.
@world
World.options.noPlayer = true
World.stats({{"Coins", 10}})
game.Players.PlayerAdded:Connect(function(p) p:SetAttribute("Loaded", true) end)
@start
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("Coins")

local function save(player)

end

Players.PlayerRemoving:Connect(save)

game:BindToClose(function()

end)
@hint
Спершу запам’ятай усе потрібне в змінні: `local value = player.leaderstats.Coins.Value`. Під час очікування сховища гравець уже може зникнути.
@hint
Спроби: `for attempt = 1, 3 do local ok, err = pcall(...) if ok then return end task.wait(0.5) end`.
@hint
У `BindToClose` пройди по `Players:GetPlayers()` і виклич `save` для кожного.
@solution
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("Coins")

local function save(player)
  if not player:GetAttribute("Loaded") then return end

  local key = "player_" .. player.UserId
  local value = player.leaderstats.Coins.Value

  for attempt = 1, 3 do
    local ok, err = pcall(function()
      store:SetAsync(key, value)
    end)
    if ok then return end
    warn(`Спроба {attempt} не вдалася: {err}`)
    task.wait(0.5)
  end
end

Players.PlayerRemoving:Connect(save)

game:BindToClose(function()
  for _, player in Players:GetPlayers() do
    save(player)
  end
end)
@tests
local d = T.data("Coins")
__test("Зберігає під час виходу", function() local p = T.join("Oryna", 77) p.leaderstats.Coins.Value = 42 T.leave(p) T.wait(1) __eq(d.player_77, 42, "У сховищі") end)
__test("Два збої поспіль не заважають", function() local p = T.join("Max", 78) p.leaderstats.Coins.Value = 7 T.failData(2) T.leave(p) T.wait(4) __eq(d.player_78, 7, "У сховищі") end)
__test("Не більше трьох спроб", function() local p = T.join("Ira", 81) T.failData(50) local n = T.dataCalls() T.leave(p) T.wait(8) T.failData(0) __eq(T.dataCalls() - n, 3, "Спроб") end)
__test("Без Loaded нічого не перезаписує", function()
  d.player_79 = 500
  local p = T.join("Levko", 79) p:SetAttribute("Loaded", false) p.leaderstats.Coins.Value = 0
  T.leave(p) T.wait(1)
  __eq(d.player_79, 500, "У сховищі")
end)
__test("Зберігає всіх, коли сервер зупиняється", function()
  local a, b = T.join("A", 90), T.join("B", 91)
  a.leaderstats.Coins.Value = 1 b.leaderstats.Coins.Value = 2
  T.close() T.wait(2)
  __eq(d.player_90, 1, "Гравець A") __eq(d.player_91, 2, "Гравець B")
end)
:::

# tags | Теги й атрибути | Один скрипт на сотню пасток

Сто деталей лави зі скриптом у кожній — це сто копій коду. Краще позначити деталі **тегом**, а код написати один раз:

```luau play
for i = 1, 5 do
  local p = World.part("Bounce" .. i, i * 7 - 21, 0.5, 6 - i % 2 * 6, 5, 1, 5, Color3.fromRGB(107, 50, 124))
  p:AddTag("Bouncer")
  p:SetAttribute("Power", 40 + i * 15)
end
--@@
local CollectionService = game:GetService("CollectionService")

local function setup(pad)
  pad.Touched:Connect(function(hit)
    local root = hit.Parent:FindFirstChild("HumanoidRootPart")
    if root then
      root.AssemblyLinearVelocity = Vector3.new(0, pad:GetAttribute("Power"), 0)
    end
  end)
end

for _, pad in CollectionService:GetTagged("Bouncer") do
  setup(pad)
end
CollectionService:GetInstanceAddedSignal("Bouncer"):Connect(setup)
```

Останній рядок важливий: він подбає про деталі, які з’являться **пізніше**. Пара «пройти по наявних і підписатися на нові» трапляється в Roblox постійно.

**Атрибут** — власна властивість, яку ти додаєш об’єкту. Тут сила батута своя в кожного, а код спільний. У Studio теги й атрибути додають унизу вікна Properties, без коду, тож рівні може будувати людина, яка не програмує.

```text
object:SetAttribute("Damage", 25)
object:GetAttribute("Damage")               nil, якщо немає
object:GetAttributeChangedSignal("Damage")
object:AddTag("Lava")   object:HasTag("Lava")
```

:::task ta-lava | Уся лава разом | 2
Деталі з тегом `Lava` мають завдавати шкоди (`humanoid:TakeDamage`) на величину атрибута `Damage`. Якщо атрибута немає, шкода 100. Лава може з’являтися і під час гри.
@world
local red = Color3.fromRGB(230, 80, 30)
for i = 1, 3 do
  local p = World.part("Lava" .. i, i * 9 - 18, 0.3, 5, 6, 0.6, 6, red, {Material = "Neon"})
  p:AddTag("Lava")
  if i < 3 then p:SetAttribute("Damage", i * 10) end
end
World.part("Floor", 0, 0.3, -6, 20, 0.6, 6)
@start
local CollectionService = game:GetService("CollectionService")

local function setup(part)

end
@hint
Значення за замовчуванням: `part:GetAttribute("Damage") or 100`.
@hint
Не забудь два кроки: цикл по `GetTagged("Lava")` і `GetInstanceAddedSignal("Lava")`.
@solution
local CollectionService = game:GetService("CollectionService")

local function setup(part)
  part.Touched:Connect(function(hit)
    local humanoid = hit.Parent:FindFirstChildOfClass("Humanoid")
    if humanoid then
      humanoid:TakeDamage(part:GetAttribute("Damage") or 100)
    end
  end)
end

for _, part in CollectionService:GetTagged("Lava") do
  setup(part)
end
CollectionService:GetInstanceAddedSignal("Lava"):Connect(setup)
@tests
local function hp() return T.human().Health end
__test("Шкода з атрибута", function() T.touch(workspace.Lava1) __eq(hp(), 90, "Здоров’я") T.touch(workspace.Lava2) __eq(hp(), 70, "Здоров’я") end)
__test("Звичайна підлога безпечна", function() T.touch(workspace.Floor) __eq(hp(), 70, "Здоров’я") end)
__test("Без атрибута — 100", function() T.touch(workspace.Lava3) __eq(hp(), 0, "Здоров’я") T.wait(4) end)
__test("Нова лава теж працює", function()
  local p = World.part("New", 0, 0.3, -20, 6, 0.6, 6)
  p:SetAttribute("Damage", 35) p:AddTag("Lava") T.wait(0.1)
  T.touch(p) __eq(hp(), 65, "Здоров’я")
end)
:::

:::task ta-spin | Усе крутиться | 2
Одним з’єднанням з `Heartbeat` обертай навколо осі Y усі деталі з тегом `Spin`. Швидкість у градусах за секунду — в атрибуті `Speed`.
@world
for i = 1, 4 do
  local p = World.part("Spin" .. i, i * 8 - 20, 3, 3, 6, 1, 2, Color3.fromHSV(i / 5, 0.7, 0.9))
  p:AddTag("Spin")
  p:SetAttribute("Speed", i * 45)
end
@start
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

@hint
Усередині обробника `Heartbeat` перебирай `CollectionService:GetTagged("Spin")`.
@solution
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

RunService.Heartbeat:Connect(function(dt)
  for _, part in CollectionService:GetTagged("Spin") do
    local angle = math.rad(part:GetAttribute("Speed")) * dt
    part.CFrame *= CFrame.Angles(0, angle, 0)
  end
end)
@tests
local function turn(p, t)
  local a = p.CFrame.LookVector
  T.wait(t)
  return math.deg(math.acos(math.clamp(a:Dot(p.CFrame.LookVector), -1, 1)))
end
__test("Spin1: 45° за секунду", function() __near(turn(workspace.Spin1, 1), 45, 2, "Кут") end)
__test("Spin4: 180° за секунду", function() __near(turn(workspace.Spin4, 0.5), 90, 4, "Кут") end)
__test("Знято тег — зупинилось", function() workspace.Spin1:RemoveTag("Spin") __near(turn(workspace.Spin1, 0.5), 0, 0.5, "Кут") end)
__test("Одне з’єднання на всіх", function() __eq(T.connections(game:GetService("RunService"), "Heartbeat"), 1, "З’єднань") end)
:::

# safety | Безпека і швидкодія | Шахраї, витоки пам’яті, типові помилки

Код `LocalScript` повністю в руках гравця. Він може його прочитати, змінити й викликати будь-який `RemoteEvent` скільки завгодно разів. Захищає лише сервер.

## Що перевіряти на сервері

1. **Тип.** Замість предмета може прийти число, `nil` або таблиця: `if typeof(item) ~= "Instance" then return end`.
2. **Чи існує.** Предмет справді лежить там, де має: `item:IsDescendantOf(workspace.Coins)`.
3. **Чи можливо.** Гравець поруч, живий, має гроші.
4. **Чи не зачасто.** Перезарядку рахує сервер, а не клієнт.

І ніколи не приймай від клієнта результат: кількість монет, шкоду, ціну, переможця.

## Витоки пам’яті

Таблиці, де ключем є гравець, треба чистити в `PlayerRemoving`. З’єднання зникають самі, коли знищено об’єкт. Але якщо ти щоразу під’єднуєшся до чогось довговічного (`RunService`, `workspace`), від’єднуй вручну:

```luau
local RunService = game:GetService("RunService")
local connection
local frames = 0

connection = RunService.Heartbeat:Connect(function()
  frames += 1
  if frames == 30 then
    connection:Disconnect()
    print("Досить")
  end
end)
```

## Швидкодія

- Знищуй непотрібне через `Destroy()`, а тимчасове — через `Debris:AddItem(об’єкт, секунди)`.
- Не шукай щокадру те, що можна знайти один раз і запам’ятати.
- Замість «перевіряти в циклі» чекай на подію.
- Візуальні ефекти роби на клієнтах, а не на сервері.

:::quiz
? Клієнт надсилає `Hit:FireServer(enemy, damage)`. Що тут не так?
- Забагато аргументів
+ Шкоду має визначати сервер, а не клієнт
- Треба RemoteFunction
= Шахрай надішле `damage = 1e9`. Нехай клієнт повідомляє лише намір («атакую ворога»), а сервер перевіряє відстань, зброю і сам рахує шкоду.
:::

:::task sa-coin | Залатати дірку | 3
Клієнт повідомляє, що підібрав монету. Скрипт довіряє йому в усьому, і шахраї цим користуються. Перепиши обробник:

- перший аргумент має бути монетою з папки `workspace.Coins`, інакше ігнорувати;
- персонаж має бути не далі ніж за 12 студів від неї;
- тоді монету знищити й додати рівно 1. Аргумент `amount` ігнорувати.
@world
World.stats({{"Coins", 0}})
World.new("RemoteEvent", {Name = "CollectCoin"}, game.ReplicatedStorage)
local f = World.new("Folder", {Name = "Coins"}, workspace)
World.coin(4, 2, 18, f).Name = "Near"
World.coin(-4, 2, 18, f).Name = "Near2"
World.coin(0, 2, -60, f).Name = "Far"
@start
local CollectCoin = game.ReplicatedStorage.CollectCoin

CollectCoin.OnServerEvent:Connect(function(player, coin, amount)
  player.leaderstats.Coins.Value += amount
  coin:Destroy()
end)
@hint
Спершу тип: `if typeof(coin) ~= "Instance" then return end`. Лише потім можна викликати методи.
@hint
Папка: `coin:IsDescendantOf(workspace.Coins)`.
@hint
Відстань: `(player.Character:GetPivot().Position - coin.Position).Magnitude`. Персонажа може не бути.
@solution
local CollectCoin = game.ReplicatedStorage.CollectCoin

CollectCoin.OnServerEvent:Connect(function(player, coin)
  if typeof(coin) ~= "Instance" then return end
  if not coin:IsDescendantOf(workspace.Coins) then return end

  local character = player.Character
  if not character then return end

  local distance = (character:GetPivot().Position - coin.Position).Magnitude
  if distance > 12 then return end

  coin:Destroy()
  player.leaderstats.Coins.Value += 1
end)
@tests
local r, me, f = game.ReplicatedStorage.CollectCoin, T.me(), workspace.Coins
local function coins() return me.leaderstats.Coins.Value end
__test("Чесна монета: +1", function() T.server(r, me, f.Near, 1) __eq(coins(), 1, "Coins") __ok(not f:FindFirstChild("Near"), "Монета лишилася") end)
__test("amount ігнорується", function() T.server(r, me, f.Near2, 9999) __eq(coins(), 2, "Coins") end)
__test("Далека монета не зараховується", function() T.server(r, me, f.Far, 1) __eq(coins(), 2, "Coins") __ok(f:FindFirstChild("Far"), "Монету знищено") end)
__test("Чужі об’єкти не чіпає", function() T.server(r, me, workspace.SpawnLocation, 1) __eq(coins(), 2, "Coins") __ok(workspace:FindFirstChild("SpawnLocation"), "SpawnLocation знищено!") end)
__test("Сміття не спричиняє помилок", function()
  local before = T.errors()
  T.server(r, me) T.server(r, me, "монета") T.server(r, me, {}) T.server(r, me, 5, 5)
  __eq(T.errors(), before, "Помилок у скрипті") __eq(coins(), 2, "Coins")
end)
:::

:::task sa-cooldown | Перезарядка на сервері | 2
Подія `Attack` має спрацьовувати для кожного гравця не частіше ніж раз на 0.5 секунди. Дозволена атака збільшує `leaderstats.Hits` на 1. Дані гравця, який вийшов, видаляй з таблиці.
@world
World.stats({{"Hits", 0}})
World.new("RemoteEvent", {Name = "Attack"}, game.ReplicatedStorage)
@start
local Players = game:GetService("Players")
local Attack = game.ReplicatedStorage.Attack

local lastAttack = {}   -- [player] = час останньої атаки

@hint
Поточний час: `os.clock()`. Якщо запису ще немає, вважай, що остання атака була дуже давно: `lastAttack[player] or -math.huge`.
@solution
local Players = game:GetService("Players")
local Attack = game.ReplicatedStorage.Attack

local lastAttack = {}   -- [player] = час останньої атаки

Attack.OnServerEvent:Connect(function(player)
  local now = os.clock()
  if now - (lastAttack[player] or -math.huge) < 0.5 then return end
  lastAttack[player] = now
  player.leaderstats.Hits.Value += 1
end)

Players.PlayerRemoving:Connect(function(player)
  lastAttack[player] = nil
end)
@tests
local r, me = game.ReplicatedStorage.Attack, T.me()
local function hits(p) return (p or me).leaderstats.Hits.Value end
__test("Перша атака зараховується", function() T.server(r, me) __eq(hits(), 1, "Hits") end)
__test("Одразу друга — ні", function() T.server(r, me) __eq(hits(), 1, "Hits") end)
__test("Через пів секунди — так", function() T.wait(0.5) T.server(r, me) __eq(hits(), 2, "Hits") end)
__test("Гравці не заважають одне одному", function() local p = T.join("Oryna") T.server(r, p) __eq(hits(p), 1, "Hits в Oryna") end)
__test("Є прибирання після виходу", function() __ok(T.connections(game.Players, "PlayerRemoving") > 0, "Немає обробника PlayerRemoving") end)
:::

:::studio
- Відкрий свою гру й знайди всі `OnServerEvent`. Для кожного дай відповідь: що буде, якщо надіслати сміття?
- У Properties додай деталі тег і атрибут, а потім прочитай їх скриптом.
- Опублікуй гру (вона приватна), увімкни доступ Studio до API й перевір, що монети зберігаються між запусками.
:::
