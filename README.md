# Roblox: інтерактивний курс розробки ігор

**Відкрити курс: https://lia2er.github.io/roblox-course/**

19 уроків і 44 завдання українською: від першого скрипту до готових ігор «Оббі» та «Збирач монет». Код пишеш у браузері, запускаєш у маленькому 3D-світі й ходиш у ньому персонажем. Завдання перевіряються автоматично.

Основи мови зручно вивчити в [курсі Lua](https://lia2er.github.io/lua-course/).

Курс працює й без інтернету: завантаж `index.html` і відкрий його у браузері.

> Неофіційний навчальний проєкт, не пов’язаний з Roblox Corporation.

## Що всередині

- **Справжній Luau**, зібраний у WebAssembly, працює в окремому потоці.
- **Симулятор** (`src/sim`) написано на Luau. Він відтворює частину Roblox API: дерево об’єктів, події, `task`, фізику персонажа, `TweenService`, `RemoteEvent`, `DataStoreService`, GUI, теги й атрибути. Зміни клієнта не потрапляють на сервер, як у справжній грі.
- **3D-вигляд** (`src/viewer.js`) — WebGL2 без сторонніх бібліотек.

Симулятор спрощений: немає моделей, звуку, ландшафту й обмежень, а всі зіткнення рахуються як для прямокутних коробок.

## Як змінити курс

Уроки лежать у `src/lessons/*.md`, шпаргалка в `src/cheatsheet.md`. Після змін збери сторінку:

```sh
python3 build.py
```

Формат завдання:

```text
:::task ідентифікатор | Назва | складність 1–3 | тип і місце скрипту
Умова.
@world
World.part("Lava", 0, 0.5, 6, 8, 1, 8)     що вже є у світі
@start
-- початковий код
@hint
Підказка (їх може бути кілька)
@solution
-- розв’язок
@tests
__test("Гравець гине", function() T.on(workspace.Lava) __eq(T.human().Health, 0) end)
> double(4) => 8
:::
```

Тип і місце: `Script: Workspace.Lava`, `LocalScript`, `ModuleScript: ReplicatedStorage.Config` або `plain` (тести бачать локальні змінні скрипту). Без нього це `Script` у `ServerScriptService`. Можливості тестів (`T.wait`, `T.join`, `T.touch`, `T.key`, `T.click`…) описано в `src/sim/3-world.luau`.

Приклад у тексті: ` ```luau play ` запускає світ, ` ```luau ` — лише консоль. Код до рядка `--@@` готує світ і учневі не показується.

Щоб перевірити всі приклади й розв’язки, відкрий консоль розробника на сторінці курсу й виконай:

```js
(await robloxCourse.selftest()).problems   // має бути []
```

## Ліцензії вбудованого

- [Luau](https://luau.org) — MIT, `src/vendor/LICENSE-luau.txt`
- [luau-web](https://github.com/xNasuni/luau-web) 1.5.1 — MIT, `src/vendor/LICENSE-luau-web.txt`
- Шрифти Onest та JetBrains Mono — OFL 1.1, `src/fonts/LICENSE-*.txt`
