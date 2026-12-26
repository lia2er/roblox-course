## Служби

```text
local Players = game:GetService("Players")

Players             гравці
ReplicatedStorage   спільне для обох сторін
ServerStorage       лише сервер
TweenService        плавні зміни
RunService          події кадрів
CollectionService   теги
DataStoreService    збереження
UserInputService    клавіші й миша
Debris              видалити згодом
```

## Об’єкти

```text
local p = Instance.new("Part")
p.Name = "Box"
p.Anchored = true
p.Parent = workspace

folder:FindFirstChild("Box")       або nil
folder:WaitForChild("Box")         чекає
folder:GetChildren()
folder:GetDescendants()
obj:IsA("BasePart")
obj:Clone()   obj:Destroy()
model:PivotTo(cframe)
```

## Простір

```text
Vector3.new(x, y, z)               Y — вгору
(a.Position - b.Position).Magnitude
part.Position += Vector3.new(0, 5, 0)

CFrame.new(x, y, z)
CFrame.lookAt(from, to)
CFrame.Angles(0, math.rad(90), 0)
cf * CFrame.new(0, 0, -5)          5 уперед
cf.LookVector

Color3.fromRGB(255, 200, 0)
Enum.Material.Neon
```

## Події

```text
part.Touched:Connect(function(hit) end)
signal:Once(fn)      signal:Wait()
local c = signal:Connect(fn)
c:Disconnect()

Players.PlayerAdded     PlayerRemoving
player.CharacterAdded
humanoid.Died           HealthChanged
value.Changed
obj:GetPropertyChangedSignal("Size")
prompt.Triggered        button.Activated
```

## Хто торкнувся

```text
local h = hit.Parent
  :FindFirstChildOfClass("Humanoid")

local player = Players
  :GetPlayerFromCharacter(hit.Parent)
```

## Час

```text
task.wait(1)
task.spawn(fn)      окремий потік
task.delay(2, fn)   згодом
os.clock()          для перезарядок

RunService.Heartbeat:Connect(
  function(dt) end)
```

## Humanoid

```text
Health  MaxHealth   100
WalkSpeed           16
JumpHeight          7.2
humanoid:TakeDamage(10)
humanoid:MoveTo(position)
```

## leaderstats

```text
Folder «leaderstats» у player
  IntValue «Coins»

player.leaderstats.Coins.Value += 1
```

## Плавна зміна

```text
local info = TweenInfo.new(
  1, Enum.EasingStyle.Quad,
  Enum.EasingDirection.Out,
  -1, true)      без кінця, туди й назад

TweenService:Create(part, info,
  {Position = goal}):Play()
```

## Сервер і клієнт

```text
Script        сервер
LocalScript   клієнт

remote:FireServer(...)
remote.OnServerEvent
  :Connect(function(player, ...) end)

remote:FireClient(player, ...)
remote:FireAllClients(...)
remote.OnClientEvent
  :Connect(function(...) end)
```

## Збереження

```text
local store = DataStoreService
  :GetDataStore("Coins")

local ok, data = pcall(function()
  return store:GetAsync(key)
end)

store:SetAsync(key, value)
store:UpdateAsync(key, function(old)
  return (old or 0) + 1
end)
game:BindToClose(fn)
```

## Інтерфейс

```text
ScreenGui → Frame, TextLabel, TextButton

UDim2.new(scaleX, px, scaleY, px)
UDim2.fromScale(0.5, 0.5)
UDim2.fromOffset(200, 50)
AnchorPoint = Vector2.new(0.5, 0.5)
```

## Теги й атрибути

```text
obj:SetAttribute("Damage", 25)
obj:GetAttribute("Damage")
obj:AddTag("Lava")

CollectionService:GetTagged("Lava")
CollectionService
  :GetInstanceAddedSignal("Lava")
```

## Luau

```text
x += 1            continue
`{name}: {hp}`
if a then b else c      як вираз
for i, v in list do
local n: number = 5
type Item = { name: string }
```
