(() => {
'use strict';

const $ = (sel, el = document) => el.querySelector(sel);
const src = (id) => document.getElementById(id).textContent;

/** Створює елемент: h('p', {class: 'x', onclick: fn}, 'текст', вузол) */
function h(tag, props, ...kids) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue;
    if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
    else if (k === 'html') el.innerHTML = v;
    else el.setAttribute(k, v === true ? '' : v);
  }
  el.append(...kids.flat(Infinity).filter((x) => x != null && x !== false));
  return el;
}
const esc = (s) => s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const say = (msg) => { $('#live').textContent = msg; };

/** 1 завдання, 2 завдання, 5 завдань */
function plural(n, one, few, many) {
  const a = n % 10, b = n % 100;
  if (a === 1 && b !== 11) return one;
  if (a >= 2 && a <= 4 && (b < 12 || b > 14)) return few;
  return many;
}

// ================================================================ збереження

const KEY = 'roblox-interactive-course';
const store = { solved: {}, quiz: {}, drafts: {}, studio: {}, theme: null, last: null, play: null };
let canSave = true;
try { Object.assign(store, JSON.parse(localStorage.getItem(KEY) || '{}')); } catch { canSave = false; }
function save() {
  try { localStorage.setItem(KEY, JSON.stringify(store)); } catch { canSave = false; }
}
save();

// ================================================================ розбір уроків

const COLORS = ['#e0412f', '#f5cd30', '#4ba84b', '#2f8fd8', '#e08a3c'];

function parseCourse(text) {
  const chapters = [];
  let lesson = null;
  for (const line of text.split('\n')) {
    let m;
    if ((m = line.match(/^=== (\S.*)$/))) {
      chapters.push({ title: m[1], lessons: [], color: COLORS[chapters.length % COLORS.length] });
      lesson = null;
    } else if ((m = line.match(/^# ([\w-]+) \| (.+?) \| (.+)$/))) {
      lesson = { id: m[1], title: m[2], summary: m[3], chapter: chapters.at(-1), lines: [] };
      chapters.at(-1).lessons.push(lesson);
    } else if (lesson) lesson.lines.push(line);
  }
  for (const l of chapters.flatMap((c) => c.lessons)) {
    l.blocks = parseBlocks(l.lines);
    l.tasks = l.blocks.filter((b) => b.type === 'task');
    l.checks = l.blocks.filter((b) => b.type === 'studio').flatMap((b, i) => b.items.map((_, j) => `${l.id}/${i}/${j}`));
    delete l.lines;
  }
  return chapters;
}

function parseBlocks(lines) {
  const blocks = [];
  let md = [];
  const flush = () => { if (md.join('').trim()) blocks.push({ type: 'md', text: md.join('\n') }); md = []; };
  for (let i = 0; i < lines.length; i++) {
    const m = lines[i].match(/^:::(quiz|task|studio)\s*(.*)$/);
    if (!m) { md.push(lines[i]); continue; }
    flush();
    const body = [];
    while (++i < lines.length && lines[i] !== ':::') body.push(lines[i]);
    if (m[1] === 'quiz') blocks.push(parseQuiz(body));
    else if (m[1] === 'task') blocks.push(parseTask(m[2], body));
    else blocks.push({ type: 'studio', title: m[2], items: body.filter((l) => l.startsWith('- ')).map((l) => l.slice(2)) });
  }
  flush();
  return blocks;
}

function parseQuiz(lines) {
  const q = { type: 'quiz', question: '', options: [], because: '' };
  for (const l of lines) {
    const rest = l.slice(2);
    if (l.startsWith('? ')) q.question = rest;
    else if (l.startsWith('+ ')) q.options.push({ text: rest, right: true });
    else if (l.startsWith('- ')) q.options.push({ text: rest });
    else if (l.startsWith('= ')) q.because = rest;
  }
  return q;
}

/** «Script: Workspace.Lava» → тип і місце скрипту */
function parsePlace(s) {
  const m = (s || '').match(/(LocalScript|ModuleScript|Script)(?::\s*(\S+))?/);
  const kind = m ? m[1] : 'Script';
  return { kind, path: (m && m[2]) || (kind === 'LocalScript' ? 'StarterPlayer.StarterPlayerScripts' : 'ServerScriptService') };
}

function parseTask(head, lines) {
  const [id, title, level, mode = ''] = head.split('|').map((s) => s.trim());
  const t = { type: 'task', id, title, level: +level, plain: /\bplain\b/.test(mode), ...parsePlace(mode), desc: [], world: [], start: [], hints: [], solution: [], tests: [] };
  let into = t.desc;
  for (const l of lines) {
    const m = l.match(/^@(world|start|hint|solution|tests)$/);
    if (!m) { into.push(l); continue; }
    if (m[1] === 'hint') { into = []; t.hints.push(into); } else into = t[m[1]];
  }
  t.desc = t.desc.join('\n');
  t.world = t.world.join('\n');
  t.start = t.start.join('\n').trimEnd() + '\n';
  t.solution = t.solution.join('\n').trimEnd();
  t.hints = t.hints.map((x) => x.join('\n').trim());
  t.tests = t.tests.map(compileTest).join('\n');
  return t;
}

const luaStr = (s) => '"' + s.replace(/[\\"]/g, '\\$&').replace(/\n/g, '\\n') + '"';
/** Скорочений запис перевірок:  > вираз => очікуване */
function compileTest(line) {
  if (!line.startsWith('> ')) return line;
  const at = line.lastIndexOf(' => ');
  const got = line.slice(2, at), want = line.slice(at + 4);
  return `__case(${luaStr(got + ' → ' + want)}, function() return ${got} end, function() return ${want} end)`;
}

const chapters = parseCourse(src('src-lessons'));
const lessons = chapters.flatMap((c) => c.lessons);
const allTasks = lessons.flatMap((l) => l.tasks);

// ================================================================ цеглинка поступу

/** Цеглинка, що наповнюється кольором розділу: f від 0 до 1. */
function brick(size, f, color) {
  const t = document.createElement('template');
  t.innerHTML = `<svg width="${size}" height="${size}" viewBox="0 0 24 24" aria-hidden="true" class="brick">
    <path class="b-shell" d="M5 7V4.6h5V7h4V4.6h5V7h1.5a1.5 1.5 0 0 1 1.5 1.5v10a1.5 1.5 0 0 1-1.5 1.5h-17A1.5 1.5 0 0 1 2 18.500v-10A1.500 1.500 0 0 1 3.500 7z"/>
    <path class="b-fill" fill="${color}" d="M5 7V4.6h5V7h4V4.6h5V7h1.5a1.5 1.5 0 0 1 1.5 1.5v10a1.5 1.5 0 0 1-1.5 1.5h-17A1.5 1.5 0 0 1 2 18.500v-10A1.500 1.500 0 0 1 3.500 7z"/></svg>`;
  const svg = t.content.firstChild;
  const fill = $('.b-fill', svg);
  svg.setPhase = (x) => { fill.style.clipPath = `inset(${(x >= 1 ? 0 : x <= 0 ? 100 : 82 - x * 60).toFixed(1)}% 0 0 0)`; };
  svg.setPhase(f);
  return svg;
}
const solvedIn = (tasks) => tasks.filter((t) => store.solved[t.id]).length;
const lessonTotal = (l) => (l.tasks.length ? l.tasks.length : l.checks.length);
const lessonDone = (l) => (l.tasks.length ? solvedIn(l.tasks) : l.checks.filter((k) => store.studio[k]).length);
const phaseOf = (l) => (lessonTotal(l) ? lessonDone(l) / lessonTotal(l) : 0);
const countText = (l) => `${lessonDone(l)} з ${lessonTotal(l)}`;

// ================================================================ виконання Luau

const TIME_LIMIT = 6000;
let engineUrl = null;
async function engine() {
  if (engineUrl) return engineUrl;
  if (typeof DecompressionStream === 'undefined') throw new Error('Браузер застарий. Онови його, щоб запускати код');
  const bin = atob(src('src-engine').trim());
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  const js = await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
  engineUrl = URL.createObjectURL(new Blob([js, '\n;\n', src('src-worker')], { type: 'text/javascript' }));
  return engineUrl;
}

/** Один потік з рушієм. Для гри й для перевірок потоки окремі. */
class Runner {
  constructor() { this.worker = null; this.job = null; this.seq = 0; }
  async spawn() {
    const url = await engine();
    if (this.worker) return;
    const w = this.worker = new Worker(url);
    w.onmessage = ({ data }) => { if (this.worker === w) this.on(data); };
    w.onerror = (e) => { if (this.worker === w) { this.kill(); this.finish({ kind: 'engine', message: e.message || 'не вдалося запустити потік' }); } };
    w.postMessage({ type: 'init', sim: src('src-sim') });
  }
  kill() { this.worker?.terminate(); this.worker = null; }
  watch() {
    clearTimeout(this.job.dog);
    this.job.dog = setTimeout(() => { this.kill(); this.finish({ kind: 'timeout' }); }, TIME_LIMIT);
  }
  on(d) {
    const j = this.job;
    if (d.type === 'fatal') { this.kill(); return this.finish({ kind: 'engine', message: d.message }); }
    if (!j || d.id !== j.id) return;
    if (d.type === 'start' || d.type === 'frame') { this.watch(); if (d.type === 'frame') j.onFrame?.(d.data); }
    else if (d.type === 'log') { j.logs.push(d); j.onLog?.(d); }
    else if (d.type === 'test') j.tests.push(d);
    else if (d.type === 'done') {
      let e = null;
      if (d.error) {
        const m = d.error.message;
        e = /^=(Script)$/.test(d.error.stage) ? { kind: 'syntax', message: m } : d.error.stage === 'append' ? { kind: 'append', message: m } : { kind: 'engine', message: m };
        if (/Aborted/.test(m)) this.kill();
      }
      this.finish(e);
    }
  }
  finish(error) {
    const j = this.job;
    if (!j) return;
    this.job = null;
    clearTimeout(j.dog);
    j.resolve({ error, logs: j.logs, tests: j.tests });
  }
  async run(job) {
    if (this.job) this.finish({ kind: 'stopped' });
    const me = { ...job, id: ++this.seq, logs: [], tests: [] };
    const done = new Promise((r) => { me.resolve = r; });
    this.job = me;
    try { await this.spawn(); } catch (e) { this.finish({ kind: 'engine', message: e.message }); return done; }
    if (this.job !== me) return done;
    const { onLog, onFrame, resolve, logs, tests: _t, dog, ...plain } = me;
    this.worker.postMessage({ ...plain, tests: job.tests || '' });
    me.dog = setTimeout(() => { this.kill(); this.finish({ kind: 'timeout' }); }, 15000);
    return done;
  }
  input(line) { if (this.job) this.worker?.postMessage({ type: 'input', id: this.job.id, line }); }
  stop() {
    if (!this.job) return;
    this.worker?.postMessage({ type: 'stop' });
    this.finish({ kind: 'stopped' });
  }
}
const player = new Runner();
const checker = new Runner();

// ================================================================ пояснення помилок

const TYPES = { nil: 'nil', number: 'число', string: 'рядок', boolean: 'логічне значення', table: 'таблиця', function: 'функція', Instance: 'об’єкт', EnumItem: 'значення Enum', thread: 'потік' };
const ty = (t) => TYPES[t] || `\`${t}\``;
const OPS = { add: 'додавання', sub: 'віднімання', mul: 'множення', div: 'ділення', unm: 'мінус', mod: 'остача', pow: 'степінь', idiv: 'ділення' };

const RULES = [
  [/^(.+?) is not a valid member of "Enum\.(\w+)"/, (m) => `У \`Enum.${m[2]}\` немає варіанта \`${m[1]}\`. Перевір назву.`],
  [/^(.+?) is not a valid member of (Workspace|Folder|Model|ReplicatedStorage|ServerStorage|PlayerGui|ScreenGui|Player|DataModel|Players|StarterGui) "(.*?)"/, (m) => `Усередині \`${m[3] || 'game'}\` немає нічого з назвою \`${m[1]}\`. Перевір написання в Explorer. Якщо об’єкт з’являється пізніше, чекай на нього через \`WaitForChild\`.`],
  [/^(.+?) is not a valid member of (\w+) "(.*?)"/, (m) => `У \`${m[2]}\` немає властивості чи дочірнього об’єкта \`${m[1]}\`. Перевір написання: великі й малі літери різні.`],
  [/^(.+?) is not a valid member of (\w+)/, (m) => `У \`${m[2]}\` немає поля \`${m[1]}\`. Перевір написання.`],
  [/Unable to assign property (\w+)\. Property is read only/, (m) => `\`${m[1]}\` можна лише читати.`],
  [/Unable to assign property (\w+)\. (.+?) expected, got (\S+)/, (m) => `У \`${m[1]}\` записують ${ty(m[2].replace('EnumItem of type ', 'Enum.'))}, а тут ${ty(m[3])}.` + (m[2] === 'Vector3' ? ' Приклад: `Vector3.new(4, 1, 2)`.' : m[2] === 'Color3' ? ' Приклад: `Color3.fromRGB(255, 0, 0)`.' : '')],
  [/^([XYZRGB]) cannot be assigned to/, (m) => `Окрему координату змінити не можна: \`Vector3\`, \`CFrame\` і \`Color3\` незмінні. Створи нове значення, наприклад \`part.Position += Vector3.new(0, 5, 0)\`.`],
  [/attempt to index nil with '(.+?)'/, (m) => `Ліворуч від \`${m[1]}\` стоїть \`nil\`, тобто об’єкта немає. Часта причина: \`FindFirstChild\` нічого не знайшов або змінну ще не заповнено.`],
  [/attempt to index (\w+) with '(.+?)'/, (m) => `Спроба взяти \`${m[2]}\` зі значення, яке не є об’єктом чи таблицею: це ${ty(m[1])}.`],
  [/attempt to call missing method '(.+?)' of (\w+)/, (m) => `Методу \`${m[1]}\` не існує. Перевір назву.`],
  [/attempt to call a nil value/, () => 'Викликано функцію, якої немає. Перевір, чи її оголошено вище і чи збігається назва.'],
  [/attempt to call an? (\w+) value/, (m) => `Після значення стоять дужки виклику, але це ${ty(m[1])}, а не функція.`],
  [/attempt to perform arithmetic \((\w+)\) on (\w+)(?: and (\w+))?/, (m) => `Не вийде обчислити (${OPS[m[1]] || m[1]}): ${ty(m[2])}${m[3] ? ` і ${ty(m[3])}` : ''}.` + ([m[2], m[3]].includes('nil') ? ' Якесь зі значень порожнє.' : [m[2], m[3]].includes('Instance') || [m[2], m[3]].includes('userdata') ? ' Можливо, забуто `.Value`.' : '')],
  [/attempt to concatenate (\w+) with (\w+)/, (m) => `Оператор \`..\` склеює лише рядки й числа, а тут ${ty(m[1])} і ${ty(m[2])}. Допоможе \`tostring(...)\` або рядок зі вставками.`],
  [/attempt to compare (.+?) (?:<|<=|>|>=|==) (.+)/, (m) => `Порівнюються різні типи: ${ty(m[1])} і ${ty(m[2])}. Для значень на зразок \`IntValue\` потрібне \`.Value\`.`],
  [/Expected 'end' \(to close '(\w+)' at (line|column) (\d+)\)/, (m) => (m[2] === 'line' ? `Блок \`${m[1]}\` з рядка ${m[3]} не закрито: бракує \`end\`.` : `Блок \`${m[1]}\` не закрито: бракує \`end\`.`) + ' Функція всередині `Connect(...)` закривається через `end)`.'],
  [/Expected '\)' \(to close '\('/, () => 'Не закрито круглу дужку. Після `Connect(function() ... ` має стояти `end)`.'],
  [/Expected '}'/, () => 'Не закрито фігурну дужку або між елементами таблиці бракує коми.'],
  [/Expected 'then'/, () => 'Після умови в `if` потрібне слово `then`. А порівнюють через `==`.'],
  [/Expected 'do'/, () => 'Після заголовка `for` чи `while` потрібне слово `do`.'],
  [/got Unicode character/, () => 'Тут символ, який не дозволено поза лапками. Імена пишуть латиницею, а лапки мають бути прямими: `"`.'],
  [/Expected <eof>, got 'end'/, () => 'Зайвий `end`: закрито більше блоків, ніж відкрито.'],
  [/Expected identifier when parsing expression, got <eof>/, () => 'Код обірвався: чогось бракує наприкінці, наприклад значення після `=`.'],
  [/Expected identifier/, () => 'Lua чекала на ім’я або значення. Часто причина трохи раніше: зайвий або пропущений знак.'],
  [/Incomplete statement/, () => 'Рядок не схожий на команду. Команда — це присвоєння (`x = 1`) або виклик (`f()`).'],
  [/Malformed string/, () => 'Рядок не закрито: бракує лапок наприкінці.'],
  [/Unexpected '!='/, () => 'У Luau «не дорівнює» пишуть як `~=`.'],
  [/Unable to create an Instance of type "(.+?)"/, (m) => `Класу \`${m[1]}\` не існує, його не можна створити вручну або його немає в симуляторі. Перевір назву.`],
  [/(\w+) can only be called from the (client|server)/, (m) => `\`${m[1]}\` викликають лише ${m[2] === 'client' ? 'з `LocalScript`, на боці гравця' : 'зі звичайного `Script`, на сервері'}.`],
  [/DataStore can't be accessed from client/, () => 'Сховище доступне лише серверу. Перенеси цей код у `Script`.'],
  [/The Parent property of (.+?) is locked/, (m) => `\`${m[1]}\` уже знищено через \`Destroy()\`, повернути його не можна. Створи або клонуй новий об’єкт.`],
  [/Expected ':' not '\.' calling member function (\w+)/, (m) => `Метод \`${m[1]}\` викликають через двокрапку: \`об’єкт:${m[1]}()\`.`],
  [/Passed value is not a function/, () => '`Connect` чекає на саму функцію. Передай її без дужок: `Connect(onTouch)`, а не `Connect(onTouch())`.'],
  [/invalid argument #(\d+) to '(\w+)' \((.+?) expected, got (\w+)\)/, (m) => `Аргумент № ${m[1]} для \`${m[2]}\` має бути ${ty(m[3])}, а отримано ${ty(m[4])}.`],
  [/missing argument #(\d+) to '(\w+)'/, (m) => `Функції \`${m[2]}\` не передали аргумент № ${m[1]}.`],
  [/no property named '(.+?)' for object/, (m) => `Анімувати \`${m[1]}\` не вийде: такої властивості немає.`],
  [/is not a tweenable type/, () => 'Плавно змінювати можна числа, `Vector3`, `CFrame`, `Color3` та `UDim2`, і тип має збігатися.'],
  [/^502:/, () => 'Сервіс збереження тимчасово не відповів. Таке буває, тому виклики сховища загортають у `pcall`.'],
  [/^104: Cannot store/, () => 'У сховище можна записати лише числа, рядки, `true`/`false` і таблиці з них.'],
  [/Module code did not return exactly one value/, () => 'Модуль має закінчуватися одним `return`, зазвичай `return M`.'],
  [/readonly table/, () => 'Цю таблицю не можна змінювати.'],
  [/stack overflow/, () => 'Функція викликає сама себе без кінця.'],
  [/Infinite yield possible on '(.+?):WaitForChild\("(.+?)"\)'/, (m) => `Скрипт досі чекає, доки в \`${m[1]}\` з’явиться \`${m[2]}\`. Перевір назву.`],
  [/is not a valid Service name/, () => 'Такої служби немає. Перевір назву в `GetService`.'],
  [/cannot resume dead coroutine/, () => 'Цей потік уже завершився.'],
];

/** Розбирає повідомлення: номер рядка, текст, пояснення. */
function explain(message, code = '') {
  const total = code.split('\n').length;
  const m = message.match(/^(Script|tests|world|sim):(\d+): ([\s\S]*)$/);
  const text = m ? m[3] : message;
  const line = m && m[1] === 'Script' && +m[2] <= total ? +m[2] : null;
  let why = '';
  for (const [re, fn] of RULES) {
    const hit = text.match(re);
    if (hit) { why = fn(hit); break; }
  }
  return { line, text, why };
}

function errorView(error, code, editor) {
  const view = (msg, why) => h('div', { class: 'err' }, h('p', { class: 'msg' }, msg), why && h('p', { class: 'why', html: inline(why) }));
  if (error.kind === 'timeout') return view('Script timeout: exhausted allowed execution time', 'Скрипт не віддає керування. Найчастіше це нескінченний цикл без паузи: додай усередину `task.wait()`.');
  if (/Content Security Policy|unsafe-eval/i.test(error.message || '')) return view('Це вікно не дозволяє запускати WebAssembly', 'Код тут не працюватиме. Відкрий сторінку у звичайному браузері: Firefox, Chrome, Edge чи Safari.');
  if (error.kind === 'engine') return view(error.message, 'Це збій самого курсу, а не твого коду. Онови сторінку; код завдань збережено.');
  if (error.kind === 'append') return view('Перевірку не вдалося під’єднати до скрипту', 'Прибери `return` в кінці, поза функціями.');
  const e = explain(error.message, code);
  if (e.line) editor?.markError(e.line);
  return view((e.line ? `Рядок ${e.line}: ` : '') + e.text, e.why);
}

// ================================================================ розмітка тексту

function inline(s) {
  return s.split(/(``.+?``|`[^`]+`)/).map((part) => {
    if (part.length > 4 && part.startsWith('``')) return `<code>${esc(part.slice(2, -2))}</code>`;
    if (part.length > 2 && part.startsWith('`') && part.endsWith('`')) return `<code>${esc(part.slice(1, -1))}</code>`;
    return esc(part)
      .replace(/\[([^\]]+)\]\((https?:[^)]+)\)/g, '<a href="$2" target="_blank" rel="noopener">$1</a>')
      .replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>')
      .replace(/\*(\S.*?)\*/g, '<em>$1</em>');
  }).join('');
}

function renderMd(text) {
  const out = [];
  const lines = text.split('\n');
  for (let i = 0; i < lines.length;) {
    const l = lines[i];
    if (!l.trim()) { i++; continue; }
    const take = (re, strip) => {
      const got = [];
      while (i < lines.length && re.test(lines[i])) got.push(lines[i++].replace(strip, ''));
      return got;
    };
    if (l.startsWith('```')) {
      const info = l.slice(3).trim(), code = [];
      while (++i < lines.length && !lines[i].startsWith('```')) code.push(lines[i]);
      i++;
      out.push(info.startsWith('luau') ? exampleCard(code.join('\n'), info) : h('pre', { class: 'plain', tabindex: 0 }, code.join('\n')));
    } else if (l.startsWith('## ')) { out.push(h('h2', { html: inline(l.slice(3)) })); i++; }
    else if (l.startsWith('> ')) out.push(h('aside', { class: 'note' }, h('p', { html: inline(take(/^> /, '> ').join(' ')) })));
    else if (/^- /.test(l)) out.push(h('ul', null, take(/^- /, '- ').map((x) => h('li', { html: inline(x) }))));
    else if (/^\d+\. /.test(l)) out.push(h('ol', null, take(/^\d+\. /, /^\d+\. /).map((x) => h('li', { html: inline(x) }))));
    else out.push(h('p', { html: inline(take(/^(?!```|## |> |- |\d+\. )\S/, '').join(' ')) }));
  }
  return out;
}

// ================================================================ редактор

const KEYWORDS = new Set('and break continue do else elseif end for function if in local not or repeat return then until while export type'.split(' '));
const GLOBALS = new Set('game workspace script task Instance Vector3 Vector2 CFrame Color3 BrickColor UDim2 UDim Enum TweenInfo Random RaycastParams math string table coroutine os'.split(' '));
const TOKEN = /(--\[(=*)\[[\s\S]*?(?:\]\2\]|$)|--[^\n]*)|(\[(=*)\[[\s\S]*?(?:\]\4\]|$)|"(?:\\[\s\S]|[^"\\\n])*"?|`(?:\\[\s\S]|[^`\\])*`?|'(?:\\[\s\S]|[^'\\\n])*'?)|(\b0[xX][\da-fA-F]+|\b\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)|([A-Za-z_]\w*)/g;

function highlight(code) {
  let html = '', at = 0;
  for (const m of code.matchAll(TOKEN)) {
    html += esc(code.slice(at, m.index));
    at = m.index + m[0].length;
    let cls = '';
    if (m[1]) cls = 'c';
    else if (m[3]) cls = 's';
    else if (m[5]) cls = 'n';
    else if (KEYWORDS.has(m[0]) && !(m[0] === 'type' && code[at] === '(')) cls = 'k';
    else if (m[0] === 'true' || m[0] === 'false' || m[0] === 'nil') cls = 'n';
    else if (GLOBALS.has(m[0]) && code[m.index - 1] !== '.' && code[m.index - 1] !== ':') cls = 'g';
    else if (/^\s*[({"[]/.test(code.slice(at, at + 3)) && code[at] === '(') cls = 'f';
    html += cls ? `<span class="${cls}">${esc(m[0])}</span>` : esc(m[0]);
  }
  return html + esc(code.slice(at));
}

const OPENS = /(\b(then|do|else|repeat)|[{(]|\bfunction\b[^()]*\([^()]*\))\s*(--.*)?$/;

function createEditor({ value, label, onRun, onInput }) {
  const pre = h('pre', { 'aria-hidden': 'true' });
  const area = h('textarea', {
    spellcheck: 'false', autocapitalize: 'off', autocomplete: 'off', autocorrect: 'off', wrap: 'off',
    'aria-label': `${label}. Tab робить відступ, Esc і потім Tab переходить далі`,
  });
  const gutter = h('div', { class: 'gutter', 'aria-hidden': 'true' });
  const el = h('div', { class: 'ed' }, gutter, h('div', { class: 'ed-scroll' }, h('div', { class: 'ed-stack' }, pre, area)));
  let bad = null, leaving = false;

  function paint() {
    pre.innerHTML = highlight(area.value) + '\n';
    const n = area.value.split('\n').length;
    gutter.innerHTML = Array.from({ length: n }, (_, i) => `<span${i + 1 === bad ? ' class="bad"' : ''}>${i + 1}</span>`).join('');
  }
  function insert(text) {
    // execCommand зберігає історію скасування (Ctrl+Z)
    if (!document.execCommand('insertText', false, text)) {
      area.setRangeText(text, area.selectionStart, area.selectionEnd, 'end');
      area.dispatchEvent(new Event('input'));
    }
  }
  /** Застосовує fn до кожного виділеного рядка. */
  function eachLine(fn) {
    const v = area.value, a = area.selectionStart, b = area.selectionEnd;
    const from = v.lastIndexOf('\n', a - 1) + 1;
    let to = v.indexOf('\n', b > a && v[b - 1] === '\n' ? b - 1 : b);
    if (to < 0) to = v.length;
    const lines = v.slice(from, to).split('\n');
    const changed = fn(lines).join('\n');
    area.setSelectionRange(from, to);
    insert(changed);
    if (lines.length > 1) area.setSelectionRange(from, from + changed.length);
    else {
      const pos = Math.max(from, a + changed.length - (to - from));
      area.setSelectionRange(pos, pos);
    }
  }

  area.addEventListener('input', () => { bad = null; paint(); onInput?.(area.value); });
  area.addEventListener('blur', () => { leaving = false; });
  area.addEventListener('keydown', (e) => {
    const mod = e.ctrlKey || e.metaKey;
    const { selectionStart: a, selectionEnd: b, value: v } = area;
    if (e.key === 'Escape') { leaving = true; return; }
    if (e.key === 'Enter' && mod) { e.preventDefault(); onRun(); return; }
    if (mod && (e.code === 'Slash' || e.key === '/')) {
      e.preventDefault();
      eachLine((ls) => {
        const off = ls.every((l) => !l.trim() || /^\s*--/.test(l));
        return ls.map((l) => (!l.trim() ? l : off ? l.replace(/^(\s*)-- ?/, '$1') : l.replace(/^(\s*)/, '$1-- ')));
      });
      return;
    }
    if (e.key === 'Tab' && !leaving && !mod) {
      e.preventDefault();
      if (e.shiftKey) eachLine((ls) => ls.map((l) => l.replace(/^ {1,2}/, '')));
      else if (v.slice(a, b).includes('\n')) eachLine((ls) => ls.map((l) => (l ? '  ' + l : l)));
      else insert('  ');
      return;
    }
    if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) {
      e.preventDefault();
      const line = v.slice(v.lastIndexOf('\n', a - 1) + 1, a);
      insert('\n' + line.match(/^\s*/)[0] + (OPENS.test(line) ? '  ' : ''));
      return;
    }
    if (e.key === 'Backspace' && a === b && !mod) {
      const line = v.slice(v.lastIndexOf('\n', a - 1) + 1, a);
      if (line.length >= 2 && /^ +$/.test(line) && line.length % 2 === 0) {
        e.preventDefault();
        area.setSelectionRange(a - 2, a);
        document.execCommand('delete');
      }
    }
    if (e.key !== 'Shift' && e.key !== 'Tab') leaving = false;
  });

  area.value = value;
  paint();
  return {
    el,
    get value() { return area.value; },
    set value(v) { area.value = v; bad = null; paint(); },
    markError(line) { bad = line; paint(); },
    clearError() { bad = null; paint(); },
  };
}

// ================================================================ консоль і Explorer

function createConsole(getCode, editor) {
  const list = h('div', { class: 'console', tabindex: 0, role: 'log', 'aria-label': 'Output' });
  let prev = null, count = 0;
  return {
    el: list,
    clear() { list.replaceChildren(); prev = null; count = 0; },
    get empty() { return !list.childElementCount; },
    add({ kind, text }) {
      if (prev && prev.kind === kind && prev.text === text) {
        prev.n += 1;
        prev.badge.textContent = `×${prev.n}`; prev.badge.hidden = false;
        return;
      }
      if (++count > 400) list.firstChild.remove();
      const badge = h('span', { class: 'times', hidden: true });
      let row;
      if (kind === 'err') {
        const e = explain(text, getCode());
        if (e.line) editor.markError(e.line);
        row = h('div', { class: 'row bad' }, h('span', null, (e.line ? `Рядок ${e.line}: ` : '') + e.text), badge, e.why && h('p', { html: inline(e.why) }));
      } else if (kind === 'warn') {
        const e = explain(text);
        row = h('div', { class: 'row warn' }, h('span', null, text), badge, e.why && h('p', { html: inline(e.why) }));
      } else row = h('div', { class: 'row' }, h('span', null, text), badge);
      prev = { kind, text, n: 1, badge };
      const stick = list.scrollTop + list.clientHeight > list.scrollHeight - 30;
      list.append(row);
      if (stick) list.scrollTop = list.scrollHeight;
    },
  };
}

function createExplorer() {
  const body = h('div', { class: 'tree' });
  const open = new Map();
  const el = h('details', { class: 'explorer' }, h('summary', null, 'Explorer'), body);
  let data = null;
  const node = (n, depth) => {
    const label = [h('b', null, n.n), h('span', { class: 'cls' }, n.c === n.n ? '' : n.c), n.v != null && h('span', { class: 'val' }, `= ${n.v}`),
      n.a && h('span', { class: 'val' }, n.a), n.t && h('span', { class: 'tag' }, `# ${n.t}`), n.l && h('span', { class: 'tag' }, 'лише в клієнта'), n.g && h('span', { class: 'tag' }, 'клієнт не бачить')];
    if (!n.k) return h('div', { class: 'leaf' }, label);
    const isOpen = open.has(n.i) ? open.get(n.i) : depth < 1 && !n.k.some((k) => k.c === 'Humanoid');
    const d = h('details', { open: isOpen }, h('summary', null, label), h('div', { class: 'kids' }, n.k.map((k) => node(k, depth + 1))));
    d.addEventListener('toggle', () => open.set(n.i, d.open));
    return d;
  };
  const paint = () => { if (data && el.open) body.replaceChildren(...data.map((n) => node(n, 0))); };
  el.addEventListener('toggle', paint);
  return { el, set(x) { data = x; paint(); }, clear() { data = null; open.clear(); body.replaceChildren(); } };
}

// ================================================================ сцена з грою (одна на всю сторінку)

let stage = null; // { viewer, owner }
function getViewer() {
  if (!stage) stage = { viewer: new Viewer({ onInput: (l) => player.input(l) }) };
  return stage.viewer;
}

/** Панель запуску під редактором: консоль, світ, Explorer. */
function createRunPanel(editor, spec) {
  const box = h('div', { class: 'result', hidden: true });
  const slot = h('div', { class: 'slot' });
  const con = createConsole(() => editor.value, editor);
  const explorer = createExplorer();
  let live = false;
  const panel = {
    el: box,
    onState: null,
    get live() { return live; },
    async play(scene) {
      const code = editor.value;
      editor.clearError();
      con.clear(); explorer.clear();
      box.hidden = false;
      let viewer = null;
      if (scene) {
        viewer = getViewer();
        stage.owner?.release();
        stage.owner = panel;
        viewer.reset();
        slot.replaceChildren(viewer.el);
        viewer.onTree = (t) => explorer.set(t);
        viewer.start();
      } else slot.replaceChildren();
      box.replaceChildren(slot, con.el, ...(scene ? [explorer.el] : []));
      if (scene && !viewer.gl) slot.replaceChildren(h('p', { class: 'empty' }, 'Браузер не підтримує WebGL2, тому світу не видно. Код і перевірки працюють.'));
      live = true;
      panel.onState?.(true);
      let shown = false;
      const r = await player.run({
        type: 'live', code, kind: spec.kind, path: spec.path, world: spec.world, scene,
        onLog: con.add,
        onFrame: (f) => { if (viewer && stage.owner === panel) viewer.apply(f); if (scene && !shown) { shown = true; viewer.el.focus({ preventScroll: true }); viewer.el.classList.remove('used'); } },
      });
      live = false;
      panel.onState?.(false);
      if (scene) { viewer.stop(); if (r.error && r.error.kind !== 'stopped') slot.replaceChildren(); }
      if (r.error && r.error.kind !== 'stopped') box.insertBefore(errorView(r.error, code, editor), con.el.nextSibling);
      else if (!scene && con.empty) box.append(h('p', { class: 'empty' }, 'Скрипт виконався, але нічого не вивів.'));
      if (r.error && r.error.kind !== 'stopped') say('Помилка у скрипті');
    },
    stop() { if (live) player.stop(); },
    release() { // сцену забирає інша картка
      if (live) player.stop();
      slot.replaceChildren();
      if (con.empty) box.hidden = true;
    },
    show(nodes) { panel.stop(); if (stage?.owner === panel) { stage.owner = null; stage.viewer.stop(); } box.hidden = false; box.replaceChildren(...nodes.filter(Boolean)); },
    clear() { panel.stop(); box.hidden = true; box.replaceChildren(); },
  };
  return panel;
}

const placeLabel = (s) => h('div', { class: 'place' }, h('b', null, s.kind === 'ModuleScript' ? s.path.split('.').pop() : s.kind), h('span', null, s.kind === 'ModuleScript' ? `ModuleScript у ${s.path.split('.').slice(0, -1).join('.')}` : `у ${s.path.replace('StarterPlayer.', '')}`));

function playButton(panel, scene) {
  const b = h('button', { class: 'btn' + (scene ? ' play' : ' main'), type: 'button', onclick: () => (panel.live ? panel.stop() : panel.play(scene)) });
  const label = (on) => { b.textContent = on ? 'Зупинити' : scene ? 'Грати' : 'Запустити'; b.classList.toggle('on', on); };
  label(false);
  panel.onState = label;
  return b;
}

// ================================================================ приклад, пісочниця, питання, чеклист

function exampleCard(text, info = '', opts = {}) {
  const at = text.indexOf('\n--@@\n');
  const world = at >= 0 ? text.slice(0, at) : '';
  const code = at >= 0 ? text.slice(at + 6) : text;
  const scene = /\bplay\b/.test(info);
  const spec = { ...parsePlace(info), world };
  const resetBtn = h('button', {
    class: 'btn quiet', type: 'button', hidden: !opts.onInput,
    onclick: () => { editor.value = code; opts.onInput?.(code); resetBtn.hidden = !opts.onInput; panel.clear(); },
  }, 'Скинути');
  const editor = createEditor({
    value: opts.value ?? code, label: 'Приклад коду', onRun: () => { panel.stop(); panel.play(scene); },
    onInput: (v) => { resetBtn.hidden = false; opts.onInput?.(v); },
  });
  const panel = createRunPanel(editor, spec);
  const marked = /^--\/\/ /m.test(code);
  return h('div', { class: 'box' }, scene && !marked && placeLabel(spec), editor.el,
    h('div', { class: 'bar' }, playButton(panel, scene), resetBtn, h('span', { class: 'kbd' }, 'Ctrl+Enter')), panel.el);
}

function quizCard(q, key) {
  const because = h('p', { class: 'because', html: inline(q.because), hidden: true });
  const buttons = q.options.map((o, i) => h('button', { type: 'button', onclick: () => pick(i), html: `<span>${inline(o.text)}</span>` }));
  function pick(i, silent) {
    const right = q.options[i].right;
    buttons[i].classList.add(right ? 'right' : 'wrong');
    if (!right) { buttons[i].disabled = true; if (!silent) say('Неправильно, спробуй ще'); return; }
    buttons.forEach((b) => { b.disabled = true; });
    because.hidden = false;
    if (!silent) { store.quiz[key] = 1; save(); say('Правильно'); }
  }
  if (store.quiz[key]) pick(q.options.findIndex((o) => o.right), true);
  return h('div', { class: 'quiz' }, h('fieldset', null, h('legend', { html: inline(q.question) }), buttons), because);
}

function studioCard(b, key, onChange) {
  return h('section', { class: 'studio' }, h('h3', null, b.title || 'Тепер у Studio'),
    h('ul', null, b.items.map((it, j) => {
      const id = `${key}/${j}`;
      const box = h('input', { type: 'checkbox', onchange: () => { if (box.checked) store.studio[id] = 1; else delete store.studio[id]; save(); onChange(); } });
      box.checked = !!store.studio[id];
      return h('li', null, h('label', null, box, h('span', { html: inline(it) })));
    })));
}

// ================================================================ завдання

const LEVELS = ['', 'розминка', 'треба подумати', 'виклик'];

function taskCard(task, onSolved) {
  const help = h('div');
  const state = h('span', { class: 'state', hidden: !store.solved[task.id] }, '✓ Розв’язано');
  let shown = 0, timer;

  const checkBtn = h('button', { class: 'btn main', type: 'button', onclick: () => check() }, 'Перевірити');
  const hintBtn = h('button', { class: 'btn', type: 'button', onclick: nextHint });
  const solBtn = h('button', { class: 'btn', type: 'button', 'aria-expanded': 'false', onclick: toggleSolution }, 'Розв’язок');
  const resetBtn = h('button', { class: 'btn quiet', type: 'button', onclick: reset, hidden: store.drafts[task.id] == null }, 'Почати спочатку');
  const hintList = h('ol');
  const hintBox = h('div', { class: 'help' }, h('h4', null, 'Підказки'), hintList);
  const solBox = h('div', { class: 'help' }, h('h4', null, 'Один з можливих розв’язків'), h('pre', { tabindex: 0, html: highlight(task.solution) }));

  const editor = createEditor({
    value: store.drafts[task.id] ?? task.start,
    label: `Код завдання «${task.title}»`,
    onRun: () => check(),
    onInput: (v) => {
      resetBtn.hidden = false;
      store.drafts[task.id] = v;
      clearTimeout(timer);
      timer = setTimeout(save, 300);
    },
  });
  const panel = createRunPanel(editor, task);
  const scene = !task.plain && task.kind !== 'ModuleScript';

  function labelHint() {
    hintBtn.disabled = shown >= task.hints.length;
    hintBtn.textContent = hintBtn.disabled ? 'Підказок більше немає' : `Підказка ${shown + 1} з ${task.hints.length}`;
  }
  function nextHint() {
    if (!shown) help.prepend(hintBox);
    hintList.append(h('li', { html: inline(task.hints[shown++]) }));
    labelHint();
    say('Підказку додано');
  }
  function toggleSolution() {
    const open = !solBox.isConnected;
    if (open) help.append(solBox); else solBox.remove();
    solBtn.setAttribute('aria-expanded', open);
    solBtn.textContent = open ? 'Сховати розв’язок' : 'Розв’язок';
  }
  function reset() {
    if (!confirm('Замінити твій код початковим?')) return;
    delete store.drafts[task.id];
    save();
    editor.value = task.start;
    resetBtn.hidden = true;
    panel.clear();
  }
  function testRow(t, code) {
    let why = t.msg || '';
    if (t.crashed) {
      const e = explain(why, code);
      why = (e.line ? `Рядок ${e.line}: ` : '') + e.text + (e.why ? `. ${e.why}` : '');
    }
    why = why.charAt(0).toUpperCase() + why.slice(1);
    return h('li', { class: t.ok ? 'pass' : 'fail' },
      h('span', { class: 'mark', 'aria-label': t.ok ? 'пройдено' : 'не пройдено' }, t.ok ? '✓' : '✗'),
      h('span', { class: 'name' + (/\(.*\) → /.test(t.name) ? ' code' : '') }, t.name),
      !t.ok && h('p', { class: 'why', html: t.crashed ? inline(why) : esc(why) }));
  }
  async function check() {
    const code = editor.value;
    checkBtn.disabled = true;
    editor.clearError();
    const r = await checker.run({ type: 'check', code, kind: task.kind, path: task.path, world: task.world, tests: task.tests, plain: task.plain });
    checkBtn.disabled = false;
    if (r.error?.kind === 'stopped') return;
    const passed = r.tests.filter((t) => t.ok).length;
    const good = !r.error && r.tests.length > 0 && passed === r.tests.length;
    const con = createConsole(() => code, editor);
    r.logs.slice(0, 200).forEach(con.add);
    const out = [];
    if (good) {
      out.push(h('p', { class: 'verdict good' }, 'Усі перевірки пройдено'));
      if (!store.solved[task.id]) { store.solved[task.id] = 1; save(); state.hidden = false; onSolved(); }
    } else if (r.tests.length) out.push(h('p', { class: 'verdict part' }, `Пройдено ${passed} з ${r.tests.length}`));
    if (r.error) out.push(errorView(r.error, code, editor));
    if (r.tests.length) out.push(h('ul', { class: 'tests' }, r.tests.map((t) => testRow(t, code))));
    if (!con.empty) out.push(h('p', { class: 'cap' }, 'Output'), con.el);
    if (!good && !r.error && !r.tests.length && con.empty) out.push(h('p', { class: 'empty' }, 'Перевірка не дала результату. Подивись, чи скрипт доходить до кінця.'));
    panel.show(out);
    say(good ? 'Усі перевірки пройдено' : r.error ? 'Помилка у скрипті' : `Пройдено ${passed} з ${r.tests.length} перевірок`);
  }

  labelHint();
  return h('section', { class: 'task', id: task.id, 'aria-label': `Завдання: ${task.title}` },
    h('header', null, h('h3', null, task.title), h('span', { class: 'level' }, LEVELS[task.level]), state),
    renderMd(task.desc),
    h('div', { class: 'box' }, !task.plain && placeLabel(task), editor.el,
      h('div', { class: 'bar' }, checkBtn, scene && playButton(panel, true), hintBtn, solBtn, resetBtn),
      panel.el, help));
}

// ================================================================ сторінки

function lessonPage(lesson) {
  const i = lessons.indexOf(lesson), prev = lessons[i - 1], next = lessons[i + 1];
  store.last = lesson.id;
  save();
  const big = brick(52, phaseOf(lesson), lesson.chapter.color);
  const count = h('span', null, countText(lesson));
  const refresh = () => {
    big.setPhase(phaseOf(lesson));
    count.textContent = countText(lesson);
    sideBricks.get(lesson.id)?.setPhase(phaseOf(lesson));
    updateSideCount();
  };
  let q = 0, s = 0;
  return h('article', { class: 'col' },
    h('header', { class: 'lesson-head' },
      h('p', { class: 'where' }, `${lesson.chapter.title}, урок ${i + 1} з ${lessons.length}`),
      h('h1', null, lesson.title),
      h('p', { class: 'sum' }, lesson.summary),
      h('div', { class: 'phase', role: 'group', 'aria-label': lesson.tasks.length ? 'Розв’язано завдань' : 'Виконано кроків' }, big, count)),
    h('div', { class: 'prose' }, lesson.blocks.map((b) =>
      b.type === 'md' ? renderMd(b.text)
        : b.type === 'quiz' ? quizCard(b, `${lesson.id}/${q++}`)
        : b.type === 'studio' ? studioCard(b, `${lesson.id}/${s++}`, refresh)
        : taskCard(b, refresh))),
    h('nav', { class: 'pager', 'aria-label': 'Сусідні уроки' },
      prev && h('a', { href: `#/${prev.id}` }, h('small', null, 'Назад'), prev.title),
      next ? h('a', { class: 'next', href: `#/${next.id}` }, h('small', null, 'Далі'), next.title)
        : h('a', { class: 'next', href: '#/' }, h('small', null, 'Кінець курсу'), 'До змісту')));
}

/** Вежа на головній: одна сходинка на завдання. Розв’язані кольорові, решта прозорі. */
let tower = null;
function towerView() {
  if (!tower) {
    tower = new Viewer({ scenic: true });
    tower.back = [0.121, 0.133, 0.157];
    tower.shadowRange = 26;
    tower.pitch = 0.36; tower.dist = 37; tower.yaw = 0.7;
  }
  if (!tower.gl) return null;
  tower.parts.clear();
  const rot = (a) => { const s = Math.sin(a), c = Math.cos(a); return new Float32Array([c, 0, -s, 0, 1, 0, s, 0, c]); };
  const hex = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16) / 255);
  const add = (id, T, S, c, a = 0, t = 0, m = 0, shape = 0) => tower.parts.set(id, { shape, T, R: rot(a), S, c, t, m });
  add(-1, [0, -0.5, 0], [21, 1, 21], [0.3, 0.42, 0.31]);
  add(-2, [0, 9.5, 0], [19, 2.6, 2.6], [0.55, 0.57, 0.62], 0, 0, 0, 2);
  tower.parts.get(-2).R = new Float32Array([0, 1, 0, -1, 0, 0, 0, 0, 1]);
  let lastDone = null;
  allTasks.forEach((t, i) => {
    const a = i * 0.42, y = 0.4 + i * 0.355, ch = lessons.find((l) => l.tasks.includes(t)).chapter;
    const T = [Math.sin(a) * 5.4, y, Math.cos(a) * 5.4], done = store.solved[t.id];
    if (done) lastDone = [T, a];
    add(i, T, [3.1, 0.5, 5.2], done ? hex(ch.color) : [0.62, 0.65, 0.72], a, done ? 0 : 0.8);
  });
  const [p, a] = lastDone || [[0, 0, 8.6], 0];
  const at = lastDone ? p : [Math.sin(0.1) * 9, 0, Math.cos(0.1) * 9], s = 0.62, f = a + Math.PI / 2;
  const limb = (id, x, y, S, c, m = 0) => add(id, [at[0] + Math.cos(f) * x * s, at[1] + 0.25 + (y + 3) * s, at[2] - Math.sin(f) * x * s], S.map((v) => v * s), c, f, 0, m);
  limb(901, 0, 1.6, [1.2, 1.2, 1.2], [0.96, 0.8, 0.19], 4); limb(902, 0, 0, [2, 2, 1], [0.05, 0.41, 0.67]);
  limb(903, -1.5, 0, [1, 2, 1], [0.96, 0.8, 0.19]); limb(904, 1.5, 0, [1, 2, 1], [0.96, 0.8, 0.19]);
  limb(905, -0.5, -2, [1, 2, 1], [0.29, 0.59, 0.29]); limb(906, 0.5, -2, [1, 2, 1], [0.29, 0.59, 0.29]);
  tower.target = [0, 9.2, 0];
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const base = tower.loop0 || (tower.loop0 = tower.draw.bind(tower));
  tower.draw = (t) => { if (!calm) tower.yaw = 0.7 + t * 0.00012; base(t); };
  tower.start();
  return tower.el;
}

function homePage() {
  const done = solvedIn(allTasks);
  const target = lessons.find((l) => l.id === store.last);
  let art = null;
  try { art = towerView(); } catch { art = null; }
  return h('div', { class: 'col home' },
    h('section', { class: 'hero' },
      h('div', null,
        h('h1', null, 'Створюй ігри в Roblox'),
        h('p', null, 'Скрипти на Luau, маленький Roblox просто в браузері та завдання з автоматичною перевіркою. Пишеш код, натискаєш «Грати» і ходиш своїм світом.'),
        h('a', { class: 'btn main', href: `#/${(target || lessons[0]).id}` }, target ? `Продовжити: ${target.title}` : 'Почати перший урок')),
      h('figure', null, art, h('figcaption', null, `${done} з ${allTasks.length} ${plural(allTasks.length, 'завдання', 'завдань', 'завдань')}: стільки сходинок у вежі`))),
    h('p', { class: 'before' }, 'Курс розрахований на тих, хто знає основи: змінні, умови, цикли, функції, таблиці. Якщо ще ні, почни з ', h('a', { href: 'https://lia2er.github.io/lua-course/' }, 'курсу Lua'), '.'),
    chapters.map((c) => [
      h('h2', null, c.title),
      h('ul', { class: 'rows' }, c.lessons.map((l) => h('li', null,
        h('a', { href: `#/${l.id}` }, brick(28, phaseOf(l), c.color),
          h('span', null, h('b', null, l.title), h('span', { class: 'd' }, l.summary)),
          h('span', { class: 'cnt', 'aria-label': `виконано ${countText(l)}` }, countText(l))))))]),
    h('footer', null,
      h('p', null, canSave ? 'Прогрес і код зберігаються в цьому браузері.' : 'Браузер не дозволяє зберігати дані, тож прогрес зникне після закриття сторінки.'),
      h('p', { html: inline('Неофіційний навчальний проєкт, не пов’язаний з Roblox Corporation. Код виконує справжній [Luau](https://luau.org) (© Roblox Corporation та Lua.org, MIT) через [luau-web](https://github.com/xNasuni/luau-web) (© xNasuni, MIT), а світ навколо нього — спрощений симулятор. Шрифти Onest і JetBrains Mono — OFL 1.1.') }),
      h('button', { class: 'btn quiet', type: 'button', onclick: wipe }, 'Стерти весь прогрес')));
}

function wipe() {
  if (!confirm('Стерти всі розв’язки та прогрес? Скасувати це не можна.')) return;
  Object.assign(store, { solved: {}, quiz: {}, drafts: {}, studio: {}, last: null });
  save();
  buildSidebar();
  route();
}

const PLAY = `-- Пісочниця: код збережеться. Натисни «Грати» і походи світом
local colors = {
  Color3.fromRGB(196, 40, 28), Color3.fromRGB(245, 205, 48),
  Color3.fromRGB(75, 151, 75), Color3.fromRGB(13, 105, 172),
}

for i = 1, 24 do
  local step = Instance.new("Part")
  step.Name = "Step" .. i
  step.Size = Vector3.new(6, 1, 4)
  step.Anchored = true
  step.Color = colors[(i - 1) % #colors + 1]

  local angle = math.rad(i * 25)
  step.CFrame = CFrame.Angles(0, angle, 0) * CFrame.new(0, i, -14)
  step.Parent = workspace
end
`;

function playPage() {
  let timer;
  return h('div', { class: 'col' },
    h('header', { class: 'lesson-head' }, h('h1', null, 'Пісочниця'), h('p', { class: 'sum' }, 'Порожній світ для власних експериментів. Скрипт виконується на сервері.')),
    exampleCard(PLAY, 'luau play', { value: store.play ?? PLAY, onInput: (v) => { store.play = v; clearTimeout(timer); timer = setTimeout(save, 300); } }),
    h('div', { class: 'prose' }, renderMd('Щоб додати ще скрипти, почни рядок з позначки. Усе після неї піде в окремий скрипт:\n\n```text\n--// LocalScript: StarterPlayerScripts\n--// Script: Workspace.Baseplate\n--// ModuleScript: ReplicatedStorage.Config\n```')));
}

function cheatPage() {
  const sections = src('src-cheatsheet').trim().split(/^(?=## )/m);
  return h('div', { class: 'col cheat' },
    h('header', { class: 'lesson-head' }, h('h1', null, 'Шпаргалка'), h('p', { class: 'sum' }, 'Найпотрібніше з Roblox API на одній сторінці.')),
    h('div', { class: 'grid' }, sections.map((s) => h('section', null, renderMd(s)))));
}

// ================================================================ бокова панель, маршрути, тема

const sideBricks = new Map();
const ICONS = {
  play: '<path d="M4 4l5 5-5 5M11 15h6"/>',
  cheat: '<path d="M5 3h8l3 3v11H5zM8 9h5M8 12h5"/>',
  theme: '<circle cx="10" cy="10" r="6.5"/><path d="M10 3.5a6.5 6.5 0 0 1 0 13z" fill="currentColor"/>',
};
const icon = (n) => { const t = document.createElement('template'); t.innerHTML = `<svg class="ico" viewBox="0 0 20 20" aria-hidden="true">${ICONS[n]}</svg>`; return t.content.firstChild; };

function updateSideCount() {
  $('#side-count').textContent = `${solvedIn(allTasks)} з ${allTasks.length} ${plural(allTasks.length, 'завдання', 'завдань', 'завдань')} розв’язано`;
}
function buildSidebar() {
  sideBricks.clear();
  const link = (href, lead, text) => h('a', { class: 'side-link', href }, lead, h('span', null, text));
  $('#sidebar').replaceChildren(
    h('div', { class: 'side-head' }, h('a', { href: '#/' }, 'Roblox-курс'), h('small', { id: 'side-count' })),
    h('nav', { class: 'side-nav', 'aria-label': 'Уроки' }, chapters.map((c) => [
      h('h2', null, c.title),
      h('ul', null, c.lessons.map((l) => {
        const b = brick(22, phaseOf(l), c.color);
        sideBricks.set(l.id, b);
        return h('li', null, link(`#/${l.id}`, b, l.title));
      }))])),
    h('div', { class: 'side-foot' },
      link('#/play', icon('play'), 'Пісочниця'),
      link('#/cheatsheet', icon('cheat'), 'Шпаргалка'),
      h('button', { class: 'side-link', type: 'button', onclick: toggleTheme }, icon('theme'), h('span', { id: 'theme-label' }))));
  updateSideCount();
  applyTheme();
}

const systemDark = matchMedia('(prefers-color-scheme: dark)');
const isDark = () => (store.theme ? store.theme === 'dark' : systemDark.matches);
function applyTheme() {
  document.documentElement.dataset.theme = isDark() ? 'dark' : 'light';
  const label = $('#theme-label');
  if (label) label.textContent = isDark() ? 'Світла тема' : 'Темна тема';
}
function toggleTheme() { store.theme = isDark() ? 'light' : 'dark'; save(); applyTheme(); }
systemDark.addEventListener('change', applyTheme);

function setMenu(open) {
  document.body.classList.toggle('menu-open', open);
  $('#menu-btn').setAttribute('aria-expanded', open);
  if (open) $('#sidebar a').focus();
}
$('#menu-btn').addEventListener('click', () => setMenu(!document.body.classList.contains('menu-open')));
$('#scrim').addEventListener('click', () => setMenu(false));
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape' && document.body.classList.contains('menu-open')) { setMenu(false); $('#menu-btn').focus(); }
});

let firstRoute = true;
function route() {
  player.stop();
  stage?.viewer.stop();
  tower?.stop();
  if (stage) stage.owner = null;
  const id = location.hash.replace(/^#\/?/, '');
  const lesson = lessons.find((l) => l.id === id);
  const page = lesson ? lessonPage(lesson) : id === 'play' ? playPage() : id === 'cheatsheet' ? cheatPage() : homePage();
  const title = lesson?.title || { play: 'Пісочниця', cheatsheet: 'Шпаргалка' }[id];
  document.title = title ? `${title} · Roblox-курс` : 'Roblox: інтерактивний курс розробки ігор';
  $('#main').replaceChildren(page);
  for (const a of document.querySelectorAll('#sidebar .side-link[href]')) {
    if (a.getAttribute('href') === `#/${id}` && id) { a.setAttribute('aria-current', 'page'); a.scrollIntoView({ block: 'nearest' }); }
    else a.removeAttribute('aria-current');
  }
  setMenu(false);
  if (!firstRoute) { scrollTo(0, 0); $('#main').focus({ preventScroll: true }); }
  firstRoute = false;
}
$('.skip').addEventListener('click', (e) => { e.preventDefault(); $('#main').focus(); });
addEventListener('hashchange', route);
addEventListener('pagehide', save);

// ================================================================ самоперевірка курсу

/** Для редагування уроків: у консолі браузера виконай  await robloxCourse.selftest() */
window.robloxCourse = {
  async selftest(only) {
    const problems = [], examples = [];
    for (const l of lessons) {
      if (only && l.id !== only) continue;
      for (const b of l.blocks) {
        const md = b.type === 'md' ? b.text : b.type === 'task' ? b.desc : '';
        for (const m of md.matchAll(/^```(luau.*)\n([\s\S]*?)^```$/gm)) {
          const at = m[2].indexOf('\n--@@\n');
          const world = at >= 0 ? m[2].slice(0, at) : '', code = at >= 0 ? m[2].slice(at + 6) : m[2];
          const r = await checker.run({ type: 'check', code, ...parsePlace(m[1]), world, tests: 'T.wait(8)' });
          const errs = r.logs.filter((x) => x.kind === 'err');
          if (!!(r.error || errs.length) !== m[1].includes('err')) problems.push({ lesson: l.id, example: code.slice(0, 90), error: r.error || errs });
          examples.push({ lesson: l.id, code, output: r.logs.map((x) => (x.kind === 'out' ? '' : `[${x.kind}] `) + x.text).join(' ⏎ '), error: r.error?.message });
        }
        if (b.type === 'quiz' && (b.options.filter((o) => o.right).length !== 1 || !b.because)) problems.push({ lesson: l.id, quiz: b.question });
        if (b.type !== 'task') continue;
        const go = (code) => checker.run({ type: 'check', code, kind: b.kind, path: b.path, world: b.world, tests: b.tests, plain: b.plain });
        const sol = await go(b.solution);
        const failed = sol.tests.filter((t) => !t.ok), errs = sol.logs.filter((x) => x.kind === 'err');
        if (sol.error || failed.length || !sol.tests.length || errs.length) problems.push({ task: b.id, solutionFails: sol.error || (failed.length ? failed : errs), n: sol.tests.length });
        const st = await go(b.start);
        if (!st.error && st.tests.length && st.tests.every((t) => t.ok)) problems.push({ task: b.id, starterPasses: true });
      }
    }
    return { lessons: lessons.length, tasks: allTasks.length, problems, examples };
  },
  check: (job) => checker.run({ type: 'check', kind: 'Script', path: 'ServerScriptService', ...job }),
  explain, player, stage: () => stage,
};

buildSidebar();
route();
player.spawn().catch(() => {});
})();
