/* Web Worker: рушій Luau + симулятор Roblox. Окремий потік, щоб зациклений скрипт не підвісив сторінку.
   Режими:  live — світ живе в реальному часі,  check — швидкий прогін тестів у віртуальному часі. */
(() => {
  let simSource = '';
  let current = null; // { id, L, step, timer }
  const send = (m) => self.postMessage(m);

  const MARK = /^--\/\/ (Script|LocalScript|ModuleScript): (\S+)\s*$/;

  /** Ділить текст на скрипти за рядками «--// Script: шлях». Номери рядків зберігаються. */
  function splitScripts(code, kind, path) {
    const parts = [];
    let cur = { kind, path, from: 0, lines: [] };
    code.split('\n').forEach((line, i) => {
      const m = line.match(MARK);
      if (m) { parts.push(cur); cur = { kind: m[1], path: m[2], from: i + 1, lines: [], marked: true }; }
      else cur.lines.push(line);
    });
    parts.push(cur);
    return parts;
  }
  const head = (p) => `__script(${JSON.stringify(p.kind)}, ${JSON.stringify(p.path)}, function(script, typeof, type) `;

  function buildChunk(parts, tail) {
    let out = '';
    for (const p of parts) {
      const text = p.lines.join('\n');
      // Рядок з позначкою займає «end) __script(...» попередньої та наступної частини.
      if (!text.trim() && parts.length > 1) out += (p.marked ? '\n' : '') + '\n'.repeat(Math.max(0, p.lines.length));
      else out += head(p) + (p.marked ? '\n' : '') + text + '\n' + (p === parts.at(-1) ? tail : '') + ' end) ';
    }
    return out;
  }

  const first = (r) => (Array.isArray(r) ? r[0] : r);

  async function boot({ id, code, kind, path, world, tests, plain }) {
    const flushOut = [];
    let testing = false;
    const host = (what, text) => {
      text = String(text);
      if (what === 'pass') send({ type: 'test', id, ok: true, name: text });
      else if (what === 'fail' || what === 'crash') {
        const [name, msg] = text.split('\0');
        send({ type: 'test', id, ok: false, name, msg, crashed: what === 'crash' });
      } else if (!testing || what === 'err') send({ type: 'log', id, kind: what, text });
      return true;
    };
    const L = await self.LuauState.createAsync({ __host: host, __src: code });
    const load = async (text, name) => {
      const f = L.loadstring(text, name);
      if (typeof f === 'string') throw { stage: name, message: f };
      return f;
    };
    await (await load(simSource, '=sim'))();
    const G = (n) => L.env.global.get(n);
    if (world) await (await load(world, '=world'))();

    const parts = splitScripts(code, kind, path);
    for (const p of parts) if (p.lines.join('').trim()) await load('\n'.repeat(p.from) + p.lines.join('\n'), '=Script');
    const tail = plain && tests ? `__plain(function() ${tests}\nend)` : '';
    const setPlain = await load('__plain = function(f) __host("phase", "tests") f() __done = true end', '=sim');
    await setPlain();
    let main;
    try { main = await load(buildChunk(parts, tail), '=Script'); } catch (e) {
      throw plain && tests ? { stage: 'append', message: e.message } : e;
    }
    await main();
    send({ type: 'start', id });
    await G('__start')();
    return { L, G, load, setTesting: () => { testing = true; } };
  }

  async function check(job) {
    const { id, tests, plain } = job;
    const t0 = performance.now();
    const vm = await boot(job);
    try {
      const wait = vm.G('T').get ? vm.G('T').get('wait') : null;
      if (plain) {
        for (let i = 0; i < 100 && !vm.G('__done'); i++) await wait(0.1);
      } else {
        await wait(0.2);
        const run = await vm.load(tests, '=tests');
        vm.setTesting();
        await run();
      }
    } finally { vm.L.destroy(); }
    send({ type: 'done', id, ms: performance.now() - t0 });
  }

  async function live(job) {
    const { id, scene } = job;
    const vm = await boot(job);
    const step = vm.G('__step');
    const active = vm.G('__active');
    const me = { id, input: [], stop: false };
    current = me;
    if (scene) send({ type: 'frame', id, data: first(await vm.G('__full')()) });
    let last = performance.now();
    let busy = false;
    const tick = async () => {
      if (busy) return;
      if (me.stop) { clearInterval(me.timer); vm.L.destroy(); return; }
      busy = true;
      const t = performance.now();
      const dt = Math.min(0.1, (t - last) / 1000);
      last = t;
      try {
        const data = first(await step(dt, me.input.splice(0).join('\n')));
        if (me.stop) { /* завершиться наступним тактом */ }
        else if (scene) send({ type: 'frame', id, data });
        else {
          send({ type: 'frame', id, data: '' });
          if (!first(await active())) { me.stop = true; send({ type: 'done', id }); }
        }
      } catch (e) {
        me.stop = true;
        send({ type: 'done', id, error: { stage: '=sim', message: String((e && e.message) || e) } });
      }
      busy = false;
    };
    me.timer = setInterval(tick, 16);
  }

  let chain = Promise.resolve();
  self.onmessage = ({ data }) => {
    if (data.type === 'init') { simSource = data.sim; chain = chain.then(() => self.LuauState.createAsync()).then((L) => { L.destroy(); send({ type: 'ready' }); }, (e) => send({ type: 'fatal', message: String((e && e.message) || e) })); return; }
    if (data.type === 'input') { if (current && current.id === data.id) current.input.push(data.line); return; }
    if (data.type === 'stop') { if (current) { current.stop = true; current = null; } return; }
    if (current) { current.stop = true; current = null; }
    chain = chain.then(() => (data.type === 'live' ? live(data) : check(data))).catch((e) => {
      send({ type: 'done', id: data.id, error: { stage: (e && e.stage) || '=sim', message: String((e && e.message) || e) } });
    });
  };
})();
