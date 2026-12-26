=== Знайомство

# start | Як влаштована гра | Studio, Explorer, скрипти і цей симулятор

Гра в Roblox — це дерево об’єктів. Підлога, дерева, гравці, звуки, скрипти: усе це вузли одного дерева, і ти можеш створювати, шукати й міняти їх кодом. Мова коду — **Luau**, діалект Lua.

Справжні ігри роблять у програмі **Roblox Studio**. Чотири вікна, які знадобляться найперше:

- **3D-вигляд** — світ, у якому можна рухати камеру й деталі.
- **Explorer** — те саме дерево об’єктів списком.
- **Properties** — властивості вибраного об’єкта: колір, розмір, позиція.
- **Output** — повідомлення `print` та помилки.

У курсі є маленька модель усього цього. Натисни **Грати**, клацни у світ і походи: `WASD` або стрілки — рух, пробіл — стрибок, миша обертає камеру.

```luau play
print("Світ завантажено")

workspace.Baseplate.Color = Color3.fromRGB(86, 125, 70)
workspace.SpawnLocation.Color = Color3.fromRGB(245, 205, 48)
```

`workspace` — вузол, у якому лежить усе видиме. `Baseplate` (підлога) і `SpawnLocation` (місце появи) вже є, як у шаблоні Studio. Відкрий **Explorer** під світом і знайди їх.

## Як читати рядок коду

`workspace.Baseplate.Color` — це шлях: узяти `workspace`, у ньому об’єкт `Baseplate`, а в нього властивість `Color`. Праворуч від `=` стоїть нове значення.

Великі й малі літери важливі. Спробуй запустити код з одруком і прочитай, що напише Output:

```luau play err
workspace.Baseplate.color = Color3.fromRGB(255, 0, 0)
```

> Симулятор повторює найуживаніше з Roblox, але він спрощений: немає готових моделей, звуків, ландшафту, а фізика рахує все як прямокутні коробки. Код із курсу працює і в Studio, але деякі приклади спираються на деталі, які вже стоять у світі. Подивись їхні назви в Explorer і створи такі самі.

:::quiz
? Де в Studio подивитися, який об’єкт у якому лежить?
- Properties
+ Explorer
- Output
= Explorer показує дерево. Properties — властивості одного вибраного об’єкта, Output — повідомлення.
:::

:::task start-hello | Перший скрипт | 1
Напиши скрипт, який:

1. виводить у Output текст `Сервер запущено`;
2. робить підлогу (`Baseplate`) пісочною: `Color3.fromRGB(215, 197, 154)`.
@start
-- Script у ServerScriptService виконується на початку гри

@hint
Текст виводить `print("...")`.
@hint
Колір змінюють присвоєнням: `workspace.Baseplate.Color = ...`
@solution
print("Сервер запущено")
workspace.Baseplate.Color = Color3.fromRGB(215, 197, 154)
@tests
__test("У Output є «Сервер запущено»", function() __ok(T.printed("Сервер запущено"), "Такого рядка немає") end)
__test("Підлога пісочного кольору", function() __eq(workspace.Baseplate.Color, Color3.fromRGB(215, 197, 154)) end)
:::

:::task start-fix | Читаємо помилки | 1
Скрипт мав зробити куб `Box` червоним і напівпрозорим, але не працює. Запускай, читай пояснення в Output, виправляй.
@world
World.part("Box", 0, 3, 5, 6, 6, 6, Color3.fromRGB(163, 162, 165))
@start
workspace.box.Color = Color3.fromRGB(255, 0, 0)
workspace.Box.Transparency = "половина"
@hint
Подивись в Explorer, як точно називається куб.
@hint
`Transparency` — це число від 0 (непрозорий) до 1 (невидимий).
@solution
workspace.Box.Color = Color3.fromRGB(255, 0, 0)
workspace.Box.Transparency = 0.5
@tests
__test("Куб червоний", function() __eq(workspace.Box.Color, Color3.fromRGB(255, 0, 0)) end)
__test("Куб напівпрозорий", function() local t = workspace.Box.Transparency __ok(t >= 0.3 and t <= 0.7, "Зараз Transparency = " .. t) end)
:::

:::studio Встанови Studio
- Завантаж Studio зі сторінки [create.roblox.com](https://create.roblox.com) і ввійди в акаунт. Офіційно вона є для Windows та macOS. На Linux її запускають через неофіційну програму [Vinegar](https://vinegarhq.org), яка після оновлень Roblox часом ламається.
- Створи гру з шаблону **Baseplate**.
- Знайди вікна Explorer, Properties та Output.
- У Explorer наведи на `ServerScriptService`, натисни **+** і додай **Script**. Встав код з першого завдання.
- Натисни **Play** або `F5` і знайди свій текст в Output. Зупинити гру: `Shift+F5`.
:::

# luau | Luau після Lua | Що нового в мові, якщо ти знаєш Lua

Luau виріс із Lua 5.1, тож змінні, цикли, функції й таблиці ті самі. Ось чим він зручніший.

## Скорочене присвоєння і continue

```luau
local coins = 10
coins += 5
coins *= 2
print(coins)

for i = 1, 6 do
  if i % 2 == 0 then continue end   -- пропустити крок
  print("непарне", i)
end
```

## Рядки зі вставками

У зворотних лапках вирази пишуть просто всередині тексту, у фігурних дужках:

```luau
local name, hp = "Sova", 72.456
print(`{name} має {math.floor(hp)} здоров’я`)
print(`Через рік буде {2026 + 1}`)
```

## Вибір в один рядок

```luau
local hp = 15
local state = if hp > 50 then "добре" elseif hp > 0 then "погано" else "кінець"
print(state)
```

## Перебір без pairs

`for ... in` приймає таблицю напряму. Для списку в першій змінній буде номер, для словника — ключ.

```luau
local inventory = {"меч", "щит", "зілля"}
for i, item in inventory do
  print(i, item)
end

print(table.find(inventory, "щит"))    -- номер елемента або nil
print(math.clamp(130, 0, 100))         -- втиснути число в межі
print(math.round(2.6))
```

## Типи

Після імені можна вказати тип. Під час гри це ні на що не впливає, але Studio підкреслить помилку ще до запуску і точніше підкаже методи.

```luau
local function heal(hp: number, amount: number): number
  return math.min(hp + amount, 100)
end

type Item = { name: string, price: number }
local sword: Item = { name = "Меч", price = 50 }

print(heal(90, 30), sword.name)
```

## Чого немає

Оператора `goto`. Окремого типу для цілих чисел теж немає: усі числа дробові, а `10 / 2` друкується як `5`.

:::quiz
? Що виведе ``print(`{1 + 1} монети`)``?
- {1 + 1} монети
+ 2 монети
- Помилку
= Усе у фігурних дужках обчислюється. У звичайних лапках `"..."` текст лишився б як є.
:::

:::task lu-damage | Удар | 1 | plain
Функція `applyDamage(health, damage)` повертає здоров’я після удару. Воно не може стати меншим за 0 або більшим за 100 (від’ємний удар лікує).
@start
local function applyDamage(health, damage)

end

print(applyDamage(100, 30))
print(applyDamage(20, 50))
@hint
Подивись на `math.clamp(число, від, до)`.
@solution
local function applyDamage(health, damage)
  return math.clamp(health - damage, 0, 100)
end

print(applyDamage(100, 30))
print(applyDamage(20, 50))
@tests
> applyDamage(100, 30) => 70
> applyDamage(20, 50) => 0
> applyDamage(90, -30) => 100
> applyDamage(50, 0) => 50
:::

:::task lu-label | Табличка гравця | 1 | plain
Функція `label(name, level, coins)` повертає рядок на зразок `Sova [7]: 120 монет`. Скористайся рядком зі вставками.
@start
local function label(name: string, level: number, coins: number): string

end

print(label("Sova", 7, 120))
@hint
Зворотна лапка зазвичай на клавіші зліва від 1, в англійській розкладці.
@solution
local function label(name: string, level: number, coins: number): string
  return `{name} [{level}]: {coins} монет`
end

print(label("Sova", 7, 120))
@tests
> label("Sova", 7, 120) => "Sova [7]: 120 монет"
> label("Max", 1, 0) => "Max [1]: 0 монет"
__test("Використано рядок зі вставками", function() __ok(string.find(__src, "`", 1, true), "Спробуй зворотні лапки") end)
:::

:::task lu-loot | Рідкісна здобич | 2 | plain
Функція `rareNames(items)` отримує список предметів `{name = ..., rarity = ...}` і повертає список **назв** тих, у кого `rarity` не менша за 3. Порядок збережи.
@start
local function rareNames(items)
  local result = {}

  return result
end

local bag = {
  {name = "Камінь", rarity = 1},
  {name = "Корона", rarity = 5},
  {name = "Лук", rarity = 3},
}
print(rareNames(bag))
@hint
Усередині `for _, item in items do` пропускай звичайні предмети: `if item.rarity < 3 then continue end`.
@hint
Додати в кінець списку: `table.insert(result, item.name)`.
@solution
local function rareNames(items)
  local result = {}
  for _, item in items do
    if item.rarity < 3 then continue end
    table.insert(result, item.name)
  end
  return result
end

local bag = {
  {name = "Камінь", rarity = 1},
  {name = "Корона", rarity = 5},
  {name = "Лук", rarity = 3},
}
print(rareNames(bag))
@tests
> rareNames(bag) => {"Корона", "Лук"}
> rareNames({}) => {}
> rareNames({{name = "Пил", rarity = 2}}) => {}
:::

# instances | Об’єкти | Instance.new, властивості, пошук і клонування

Кожен вузол дерева — це **Instance**. У нього є клас (`Part`, `Folder`, `Script`…), ім’я, батько й властивості. Створимо деталь:

```luau play
local part = Instance.new("Part")
part.Name = "Platform"
part.Size = Vector3.new(8, 1, 8)
part.Position = Vector3.new(0, 4, 4)
part.Color = Color3.fromRGB(13, 105, 172)
part.Material = Enum.Material.Neon
part.Anchored = true
part.Parent = workspace   -- тепер її видно
```

Поки `Parent` порожній, об’єкт існує лише в пам’яті. Його задають **останнім**, коли все налаштовано.

`Anchored = true` закріплює деталь у повітрі. Прибери цей рядок і запусти: вона впаде.

## Знайти об’єкт

```luau play
local folder = Instance.new("Folder")
folder.Name = "Targets"
folder.Parent = workspace

for i = 1, 3 do
  local p = Instance.new("Part")
  p.Name = "Target" .. i
  p.Position = Vector3.new(i * 5 - 10, 3, 5)
  p.Anchored = true
  p.Parent = folder
end

print(folder.Target2.Position)                 -- через крапку: має існувати
print(folder:FindFirstChild("Target9"))        -- nil, якщо немає
print(#folder:GetChildren())

for _, child in folder:GetChildren() do
  if child:IsA("BasePart") then
    child.Color = Color3.fromRGB(196, 40, 28)
  end
end
```

`IsA` перевіряє клас. `BasePart` — спільний предок усіх деталей: `Part`, `WedgePart`, `MeshPart`, `SpawnLocation`.

> Крапка для дитини, якої немає, дає помилку. Якщо не певен, що об’єкт існує, бери `FindFirstChild` і перевіряй на `nil`.

## Клонувати й видалити

Заготовки тримають у `ServerStorage`: там їх не видно, і клієнти їх не завантажують.

```luau play
local crate = Instance.new("Part")
crate.Size = Vector3.new(3, 3, 3)
crate.Color = Color3.fromRGB(124, 92, 70)
crate.Parent = game.ServerStorage

for i = 1, 6 do
  local copy = crate:Clone()
  copy.Position = Vector3.new(0, 4 * i, 4)   -- не закріплені, тож впадуть стосом
  copy.Parent = workspace
end

workspace.SpawnLocation:Destroy()   -- прибрати назавжди
```

:::quiz
? Скрипт створив `Part`, задав колір і розмір, але у світі нічого не видно, помилок немає. Чому?
- Бракує `Anchored`
+ Не задано `Parent`
- Колір збігся з небом
= Без батька об’єкт не входить у дерево гри. Без `Anchored` деталь з’явилася б, просто впала б.
:::

:::task in-lamp | Лампа | 1
Створи в `workspace` деталь:

- ім’я `Lamp`;
- розмір 2 × 2 × 2, позиція (0, 6, 5);
- колір `Color3.fromRGB(255, 220, 120)`, матеріал `Neon`;
- вона має висіти в повітрі.
@start
local lamp = Instance.new("Part")

@hint
Щоб деталь висіла, потрібне `Anchored = true`.
@hint
Матеріал: `Enum.Material.Neon`. І не забудь про `Parent`.
@solution
local lamp = Instance.new("Part")
lamp.Name = "Lamp"
lamp.Size = Vector3.new(2, 2, 2)
lamp.Position = Vector3.new(0, 6, 5)
lamp.Color = Color3.fromRGB(255, 220, 120)
lamp.Material = Enum.Material.Neon
lamp.Anchored = true
lamp.Parent = workspace
@tests
__test("У workspace є деталь Lamp", function() T.find("Workspace.Lamp", "Part") end)
__test("Розмір 2 × 2 × 2", function() __eq(T.find("Workspace.Lamp").Size, Vector3.new(2, 2, 2)) end)
__test("Колір і матеріал", function()
  __eq(T.find("Workspace.Lamp").Color, Color3.fromRGB(255, 220, 120), "Color")
  __eq(T.find("Workspace.Lamp").Material, Enum.Material.Neon, "Material")
end)
__test("Висить на місці й через секунду", function() T.wait(1) __near(T.find("Workspace.Lamp").Position, Vector3.new(0, 6, 5)) end)
:::

:::task in-paint | Пофарбувати паркан | 1
У `workspace.Fence` лежать дошки (деталі) та ще дещо. Пофарбуй усі **деталі** в `Color3.fromRGB(105, 64, 40)`. Інші об’єкти не мають властивості `Color`, тож їх треба оминути.
@world
local f = World.new("Folder", {Name = "Fence"}, workspace)
for i = 1, 7 do World.part("Board" .. i, i * 3 - 12, 2.5, 4, 2, 5, 0.5, Color3.fromRGB(242, 243, 243), {Parent = f}) end
World.new("StringValue", {Name = "Owner", Value = "Дід Панас"}, f)
World.new("Folder", {Name = "Tools"}, f)
@start
for _, child in workspace.Fence:GetChildren() do

end
@hint
Перевірка класу: `if child:IsA("BasePart") then ... end`.
@solution
for _, child in workspace.Fence:GetChildren() do
  if child:IsA("BasePart") then
    child.Color = Color3.fromRGB(105, 64, 40)
  end
end
@tests
__test("Усі сім дощок пофарбовано", function()
  for i = 1, 7 do __eq(workspace.Fence["Board" .. i].Color, Color3.fromRGB(105, 64, 40), "Board" .. i) end
end)
__test("Інші об’єкти на місці", function() T.find("Workspace.Fence.Owner") T.find("Workspace.Fence.Tools") end)
:::

:::task in-clone | Ряд ящиків | 2
У `ServerStorage` лежить заготовка `Crate`. Створи п’ять копій у `workspace` з іменами `Crate1` … `Crate5`. Вони мають стояти в ряд з кроком 5: x = −10, −5, 0, 5, 10, а y = 2, z = 4. Заготовка має лишитися в `ServerStorage`.
@world
World.part("Crate", 0, 0, 0, 4, 4, 4, Color3.fromRGB(124, 92, 70), {Parent = game.ServerStorage})
@start
local template = game.ServerStorage.Crate

@hint
Копія: `local copy = template:Clone()`. Вона не має батька, доки його не задати.
@hint
Для `i` від 1 до 5 координата x дорівнює `i * 5 - 15`.
@solution
local template = game.ServerStorage.Crate

for i = 1, 5 do
  local copy = template:Clone()
  copy.Name = "Crate" .. i
  copy.Position = Vector3.new(i * 5 - 15, 2, 4)
  copy.Parent = workspace
end
@tests
__test("П’ять ящиків у workspace", function() for i = 1, 5 do T.find("Workspace.Crate" .. i, "Part") end end)
__test("Стоять у ряд", function()
  for i = 1, 5 do __near(workspace["Crate" .. i].Position, Vector3.new(i * 5 - 15, 2, 4), 0.1, "Crate" .. i) end
end)
__test("Заготовка на місці", function() T.find("ServerStorage.Crate") end)
:::

:::studio
- Додай у `workspace` деталь через вкладку **Model** або **+** в Explorer і зміни їй колір та матеріал у Properties.
- Запусти гру, додай скрипт, що створює деталь, і переконайся: після зупинки вона зникає. Усе, що зробив код, існує лише під час гри.
:::

# space | Простір | Vector3, CFrame і розташування деталей

Відстань у Roblox міряють у **студах** (studs). Персонаж заввишки приблизно 5 студів. Осі: X — праворуч, Y — вгору, Z — на глядача. «Вперед» — це **−Z**, туди й дивиться гравець після появи.

`Position` — це **центр** деталі. Щоб куб заввишки 4 стояв на підлозі (y = 0), його центр має бути на висоті 2.

```luau play
for i = 1, 5 do
  local height = i * 2
  local pillar = Instance.new("Part")
  pillar.Size = Vector3.new(3, height, 3)
  pillar.Position = Vector3.new(i * 5 - 15, height / 2, 3)
  pillar.Color = Color3.fromHSV(i / 6, 0.7, 0.9)
  pillar.Anchored = true
  pillar.Parent = workspace
end
```

## Дії з векторами

```luau
local a = Vector3.new(0, 5, 0)
local b = Vector3.new(3, 5, 4)

print(a + b)
print(b * 2)
print((b - a).Magnitude)   -- відстань між точками
print((b - a).Unit)        -- напрямок, довжина 1
```

Вектор незмінний: `part.Position.Y = 10` дасть помилку. Пиши `part.Position += Vector3.new(0, 10, 0)`.

## CFrame: позиція разом з поворотом

`CFrame` зберігає і місце, і напрямок. Множення `A * B` означає «стати в A, а далі зробити B **відносно себе**»:

```luau play
local function block(cframe, color)
  local p = Instance.new("Part")
  p.Size = Vector3.new(4, 2, 6)
  p.CFrame = cframe
  p.Color = color
  p.Anchored = true
  p.Parent = workspace
end

local base = CFrame.new(-6, 2, 4) * CFrame.Angles(0, math.rad(45), 0)
block(base, Color3.fromRGB(245, 205, 48))

-- 9 студів уперед відносно жовтого, а не світу
block(base * CFrame.new(0, 0, -9), Color3.fromRGB(196, 40, 28))
```

Кути задають у радіанах, `math.rad` переводить з градусів. Ще два корисні прийоми:

- `CFrame.lookAt(звідки, куди)` — стати в точку й дивитися на іншу;
- `part.CFrame.LookVector` — куди дивиться деталь.

:::quiz
? Деталь розміром 4 × 10 × 4 має стояти на підлозі (y = 0). Яка в неї координата Y?
- 0
+ 5
- 10
= Позиція вказує на центр, тож половина висоти.
:::

:::task sp-stairs | Сходи вгору | 2
Побудуй 10 сходинок `Step1` … `Step10` розміром 6 × 1 × 3. Перша: позиція (0, 0.5, 10). Кожна наступна вища на 1 і далі на 3 (z зменшується). Коли все готово, натисни «Грати» й піднімися.
@start
for i = 1, 10 do
  local step = Instance.new("Part")

end
@hint
Висота сходинки `i`: `i - 0.5`. Глибина: `13 - i * 3`.
@hint
Не забудь `Anchored`, інакше сходи посиплються.
@solution
for i = 1, 10 do
  local step = Instance.new("Part")
  step.Name = "Step" .. i
  step.Size = Vector3.new(6, 1, 3)
  step.Position = Vector3.new(0, i - 0.5, 13 - i * 3)
  step.Anchored = true
  step.Parent = workspace
end
@tests
__test("Є всі десять сходинок", function() for i = 1, 10 do T.find("Workspace.Step" .. i, "Part") end end)
__test("Перша й остання на своїх місцях", function()
  __near(T.find("Workspace.Step1").Position, Vector3.new(0, 0.5, 10), 0.1, "Step1")
  __near(T.find("Workspace.Step10").Position, Vector3.new(0, 9.5, -17), 0.1, "Step10")
end)
__test("Гравець може піднятися", function()
  T.put(nil, Vector3.new(0, 3.05, 14))
  T.hold(0, -1) T.wait(1.9) T.hold()
  local y = T.me().Character.HumanoidRootPart.Position.Y
  __ok(y > 11, "Дійшов лише до висоти " .. math.floor(y - 3))
end)
:::

:::task sp-near | Чи близько | 1 | plain
Функція `isNear(a, b, radius)` отримує дві деталі й повертає `true`, якщо відстань між їхніми центрами не більша за `radius`.
@start
local function isNear(a, b, radius)

end

local p, q = Instance.new("Part"), Instance.new("Part")
p.Position = Vector3.new(0, 0, 0)
q.Position = Vector3.new(6, 0, 8)
print(isNear(p, q, 12))
@hint
Різниця позицій — теж вектор, а його довжина — `.Magnitude`.
@solution
local function isNear(a, b, radius)
  return (a.Position - b.Position).Magnitude <= radius
end

local p, q = Instance.new("Part"), Instance.new("Part")
p.Position = Vector3.new(0, 0, 0)
q.Position = Vector3.new(6, 0, 8)
print(isNear(p, q, 12))
@tests
> isNear(p, q, 12) => true
> isNear(p, q, 9) => false
> isNear(p, q, 10) => true
> isNear(p, p, 0) => true
:::

:::task sp-ring | Кам’яне коло | 3
Постав 12 каменів `Stone1` … `Stone12` розміром 3 × 8 × 1.5 по колу радіуса 15 з центром у точці (0, 4, −6). Кожен має бути повернутий **обличчям до центру**.
@start
local center = Vector3.new(0, 4, -6)
local radius = 15

for i = 1, 12 do

end
@hint
Кут для каменя: `math.rad(i * 30)`, бо 360 / 12 = 30.
@hint
Точка на колі: `center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)`.
@hint
Поворот до центру: `stone.CFrame = CFrame.lookAt(position, center)`.
@solution
local center = Vector3.new(0, 4, -6)
local radius = 15

for i = 1, 12 do
  local a = math.rad(i * 30)
  local position = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)

  local stone = Instance.new("Part")
  stone.Name = "Stone" .. i
  stone.Size = Vector3.new(3, 8, 1.5)
  stone.CFrame = CFrame.lookAt(position, center)
  stone.Anchored = true
  stone.Parent = workspace
end
@tests
local c = Vector3.new(0, 4, -6)
__test("Дванадцять каменів", function() for i = 1, 12 do T.find("Workspace.Stone" .. i, "Part") end end)
__test("Усі на відстані 15 від центру", function()
  for i = 1, 12 do __near((T.find("Workspace.Stone" .. i).Position - c).Magnitude, 15, 0.1, "Stone" .. i) end
end)
__test("Камені не стоять один в одному", function()
  for i = 1, 11 do
    local d = (T.find("Workspace.Stone" .. i).Position - T.find("Workspace.Stone" .. i + 1).Position).Magnitude
    __near(d, 7.76, 0.1, "Відстань між сусідами")
  end
end)
__test("Усі дивляться на центр", function()
  for i = 1, 12 do
    local s = T.find("Workspace.Stone" .. i)
    local dot = s.CFrame.LookVector:Dot((c - s.Position).Unit)
    __ok(math.abs(dot) > 0.99, "Stone" .. i .. " повернуто не туди")
  end
end)
:::
