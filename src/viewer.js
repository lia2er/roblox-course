/* 3D-вигляд світу: WebGL2, тіні, камера за персонажем, GUI поверх зображення. Без сторонніх бібліотек. */
const Viewer = (() => {
  'use strict';

  // ---------- матриці (за стовпцями, як у WebGL)
  const mul = (a, b) => {
    const o = new Float32Array(16);
    for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) o[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3];
    return o;
  };
  const persp = (fov, asp, n, f) => { const t = 1 / Math.tan(fov / 2); return new Float32Array([t / asp, 0, 0, 0, 0, t, 0, 0, 0, 0, (f + n) / (n - f), -1, 0, 0, 2 * f * n / (n - f), 0]); };
  const ortho = (s, n, f) => new Float32Array([1 / s, 0, 0, 0, 0, 1 / s, 0, 0, 0, 0, 2 / (n - f), 0, 0, 0, (f + n) / (n - f), 1]);
  const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const norm = (a) => { const l = Math.hypot(...a) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };
  const look = (eye, at) => {
    const z = norm(sub(eye, at)), x = norm(cross([0, 1, 0], z)), y = cross(z, x);
    return new Float32Array([x[0], y[0], z[0], 0, x[1], y[1], z[1], 0, x[2], y[2], z[2], 0, -dot(x, eye), -dot(y, eye), -dot(z, eye), 1]);
  };

  // ---------- форми розміром 1×1×1
  function quads(list) {
    const v = [];
    for (const [n, a, b, c, d] of list) for (const p of d ? [a, b, c, a, c, d] : [a, b, c]) v.push(...p, ...n);
    return new Float32Array(v);
  }
  const h = 0.5;
  const cube = () => quads([
    [[0, 0, 1], [-h, -h, h], [h, -h, h], [h, h, h], [-h, h, h]], [[0, 0, -1], [h, -h, -h], [-h, -h, -h], [-h, h, -h], [h, h, -h]],
    [[1, 0, 0], [h, -h, h], [h, -h, -h], [h, h, -h], [h, h, h]], [[-1, 0, 0], [-h, -h, -h], [-h, -h, h], [-h, h, h], [-h, h, -h]],
    [[0, 1, 0], [-h, h, h], [h, h, h], [h, h, -h], [-h, h, -h]], [[0, -1, 0], [-h, -h, -h], [h, -h, -h], [h, -h, h], [-h, -h, h]]]);
  const wedge = () => { const s = Math.SQRT1_2; return quads([
    [[0, 0, 1], [-h, -h, h], [h, -h, h], [h, h, h], [-h, h, h]], [[0, -1, 0], [-h, -h, -h], [h, -h, -h], [h, -h, h], [-h, -h, h]],
    [[0, s, -s], [h, -h, -h], [-h, -h, -h], [-h, h, h], [h, h, h]], [[1, 0, 0], [h, -h, h], [h, -h, -h], [h, h, h]], [[-1, 0, 0], [-h, -h, -h], [-h, -h, h], [-h, h, h]]]); };
  const sphere = () => {
    const v = [], R = 14, S = 22, p = (i, j) => { const a = i / R * Math.PI, b = j / S * 2 * Math.PI; return [Math.sin(a) * Math.cos(b), Math.cos(a), Math.sin(a) * Math.sin(b)]; };
    for (let i = 0; i < R; i++) for (let j = 0; j < S; j++) for (const q of [p(i, j), p(i, j + 1), p(i + 1, j + 1), p(i, j), p(i + 1, j + 1), p(i + 1, j)]) v.push(q[0] / 2, q[1] / 2, q[2] / 2, ...q);
    return new Float32Array(v);
  };
  const cylinder = () => { // вісь уздовж X, як у Roblox
    const v = [], S = 28;
    for (let j = 0; j < S; j++) {
      const a = j / S * 2 * Math.PI, b = (j + 1) / S * 2 * Math.PI, A = [Math.cos(a), Math.sin(a)], B = [Math.cos(b), Math.sin(b)];
      const P = (x, c) => [x, c[0] / 2, c[1] / 2];
      for (const [p, c] of [[P(-h, A), A], [P(h, A), A], [P(h, B), B], [P(-h, A), A], [P(h, B), B], [P(-h, B), B]]) v.push(...p, 0, ...c);
      v.push(h, 0, 0, 1, 0, 0, ...P(h, B), 1, 0, 0, ...P(h, A), 1, 0, 0, -h, 0, 0, -1, 0, 0, ...P(-h, A), -1, 0, 0, ...P(-h, B), -1, 0, 0);
    }
    return new Float32Array(v);
  };

  const VS = `#version 300 es
  layout(location=0) in vec3 p; layout(location=1) in vec3 n;
  uniform mat4 VP, LP; uniform mat3 R; uniform vec3 S, T;
  out vec3 wp, wn, lp; out vec3 sp; flat out vec3 ln;
  void main(){ wp = R*(p*S)+T; wn = R*normalize(n/S); lp = p; ln = n; vec4 q = LP*vec4(wp+wn*.06,1.); sp = q.xyz*.5+.5; gl_Position = VP*vec4(wp,1.); }`;
  const FS = `#version 300 es
  precision highp float; precision highp sampler2DShadow;
  in vec3 wp, wn, lp; in vec3 sp; flat in vec3 ln;
  uniform vec4 col; uniform int mat, shape; uniform vec3 S, sun, sunCol, amb, sky, eye; uniform sampler2DShadow sh; uniform float fog;
  out vec4 o;
  float shade(){ if(sp.x<0.||sp.x>1.||sp.y<0.||sp.y>1.||sp.z>1.) return 1.; float s=0.; vec2 e=vec2(1./2048.);
    for(int i=-1;i<=1;i++) for(int j=-1;j<=1;j++) s+=texture(sh,vec3(sp.xy+vec2(i,j)*e,sp.z-.0009)); return s/9.; }
  void main(){
    vec3 N=normalize(wn), b=col.rgb; float dist=length(eye-wp);
    if(mat==3){ vec2 g=wp.xz/4.; vec2 q=abs(fract(g-.5)-.5)/fwidth(g); float l=1.-min(min(q.x,q.y),1.); b=mix(b,b*.8,l*clamp(1.-dist/160.,0.,1.)); vec2 g2=wp.xz/16.; vec2 q2=abs(fract(g2-.5)-.5)/fwidth(g2); b=mix(b,b*.72,(1.-min(min(q2.x,q2.y),1.))*clamp(1.-dist/300.,0.,1.)); }
    else if(shape==0){ vec3 e=(.5-abs(lp))*S; e+=abs(ln)*9.; float m=min(e.x,min(e.y,e.z)); float w=max(fwidth(m),.001); b*=mix(.8,1.,smoothstep(.03,.03+w*1.5,m)); }
    if(mat==4 && ln.z<-.5){ vec2 u=lp.xy; float k=min(length((u-vec2(.17,.1))/vec2(.75,1.3)),length((u-vec2(-.17,.1))/vec2(.75,1.3))); float r=abs(length(u-vec2(0.,-.02))-.27); float sm=(u.y<-.12)?r:1.; b=mix(vec3(.1),b,smoothstep(.055,.075,k)*smoothstep(.022,.04,sm)); }
    vec3 c;
    if(mat==1) c=b*1.12+.06;
    else { float d=max(dot(N,sun),0.)*shade(); c=b*(amb*(.78+.22*N.y)+sunCol*d); if(mat==2){ vec3 V=normalize(eye-wp); c+=pow(max(dot(reflect(-sun,N),V),0.),40.)*.6; } }
    float f=1.-exp(-pow(dist*fog,2.)); o=vec4(mix(c,sky,f),col.a);
  }`;
  const VD = `#version 300 es
  layout(location=0) in vec3 p; uniform mat4 VP; uniform mat3 R; uniform vec3 S, T; void main(){ gl_Position=VP*vec4(R*(p*S)+T,1.); }`;
  const FD = `#version 300 es
  precision mediump float; void main(){}`;
  const VSky = `#version 300 es
  out float y; void main(){ vec2 p=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.); y=p.y; gl_Position=vec4(p,.9999,1.); }`;
  const FSky = `#version 300 es
  precision mediump float; in float y; uniform vec3 a, b; uniform float hz; out vec4 o; void main(){ o=vec4(mix(a,b,clamp((y-hz)*.9+.1,0.,1.)),1.); }`;

  const KEYS = { Space: 'Space', ShiftLeft: 'LeftShift', ShiftRight: 'RightShift', ControlLeft: 'LeftControl', Tab: 'Tab', Enter: 'Return', ArrowUp: 'Up', ArrowDown: 'Down', ArrowLeft: 'Left', ArrowRight: 'Right' };
  'Zero One Two Three Four Five Six Seven Eight Nine'.split(' ').forEach((n, i) => { KEYS['Digit' + i] = n; });
  for (const c of 'ABCDEFGHIJKLMNOPQRSTUVWXYZ') KEYS['Key' + c] = c;
  const MOVE = { KeyW: [0, 1], ArrowUp: [0, 1], KeyS: [0, -1], ArrowDown: [0, -1], KeyA: [-1, 0], ArrowLeft: [-1, 0], KeyD: [1, 0], ArrowRight: [1, 0] };
  const mk = (cls, tag = 'div') => { const e = document.createElement(tag); e.className = cls; return e; };
  const mix = (a, b, t) => a.map((x, i) => x + (b[i] - x) * t);

  return class Viewer {
    constructor({ scenic = false, onInput = () => {} } = {}) {
      this.scenic = scenic;
      this.onInput = onInput;
      this.parts = new Map();
      this.target = [0, 3, 20];
      this.smooth = [0, 3, 20];
      this.yaw = 0; this.pitch = 0.32; this.dist = 20;
      this.clock = 14;
      this.held = new Set();
      this.stick = [0, 0];
      this.el = mk('viewer');
      this.canvas = mk('view-canvas', 'canvas');
      this.el.append(this.canvas);
      this.gl = this.canvas.getContext('webgl2', { antialias: true, alpha: false, powerPreference: 'low-power' });
      if (this.gl) this.setup();
      if (!scenic) this.overlay();
      this.loop = this.loop.bind(this);
      this.seen = true;
      new IntersectionObserver((es) => { this.seen = es.at(-1).isIntersecting; }).observe(this.el);
    }

    setup() {
      const gl = this.gl;
      const prog = (vs, fs) => {
        const p = gl.createProgram();
        for (const [t, s] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]]) {
          const sh = gl.createShader(t);
          gl.shaderSource(sh, s); gl.compileShader(sh);
          if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(sh));
          gl.attachShader(p, sh);
        }
        gl.linkProgram(p);
        const u = {};
        for (let i = 0; i < gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); i++) { const n = gl.getActiveUniform(p, i).name; u[n] = gl.getUniformLocation(p, n); }
        return { p, u };
      };
      this.main = prog(VS, FS); this.depth = prog(VD, FD); this.skyP = prog(VSky, FSky);
      this.meshes = [cube(), sphere(), cylinder(), wedge()].map((data) => {
        const vao = gl.createVertexArray(); gl.bindVertexArray(vao);
        gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, data, gl.STATIC_DRAW);
        for (const i of [0, 1]) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, 3, gl.FLOAT, false, 24, i * 12); }
        return { vao, n: data.length / 6 };
      });
      this.empty = gl.createVertexArray();
      this.shadow = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D, this.shadow);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.DEPTH_COMPONENT24, 2048, 2048, 0, gl.DEPTH_COMPONENT, gl.UNSIGNED_INT, null);
      for (const [k, v] of [[gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
      this.fbo = gl.createFramebuffer();
      gl.bindFramebuffer(gl.FRAMEBUFFER, this.fbo);
      gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, this.shadow, 0);
      gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    }

    // ---------- керування і написи поверх
    overlay() {
      const el = this.el;
      el.tabIndex = 0;
      el.setAttribute('role', 'application');
      el.setAttribute('aria-label', 'Ігровий світ. WASD або стрілки — рух, пробіл — стрибок, Esc — вийти');
      this.gui = mk('v-gui'); this.board = mk('v-board'); this.prompt = mk('v-prompt'); this.hp = mk('v-hp'); this.tip = mk('v-tip');
      this.tip.textContent = 'Клацни сюди, щоб керувати: WASD, пробіл, миша';
      this.pad = mk('v-pad'); this.knob = mk('v-knob'); this.pad.append(this.knob);
      this.jumpBtn = mk('v-jump', 'button'); this.jumpBtn.type = 'button'; this.jumpBtn.textContent = 'Стрибок'; this.jumpBtn.tabIndex = -1;
      el.append(this.gui, this.board, this.hp, this.prompt, this.tip, this.pad, this.jumpBtn);

      el.addEventListener('keydown', (e) => {
        if (e.key === 'Escape') { el.blur(); return; }
        if (!KEYS[e.code] || e.ctrlKey && e.code !== 'ControlLeft' || e.metaKey || e.code === 'Tab') return;
        e.preventDefault();
        if (e.repeat) return;
        this.held.add(e.code);
        this.onInput(`k ${KEYS[e.code]} 1`);
        this.sendMove(true);
      });
      const up = (code) => { if (this.held.delete(code)) { this.onInput(`k ${KEYS[code]} 0`); this.sendMove(true); } };
      el.addEventListener('keyup', (e) => up(e.code));
      el.addEventListener('blur', () => { for (const c of [...this.held]) up(c); });
      el.addEventListener('focus', () => el.classList.add('used'));

      let drag = null;
      this.canvas.addEventListener('pointerdown', (e) => { el.focus({ preventScroll: true }); drag = { x: e.clientX, y: e.clientY, moved: 0 }; this.canvas.setPointerCapture(e.pointerId); });
      this.canvas.addEventListener('pointermove', (e) => {
        if (!drag) return;
        const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
        drag.moved += Math.abs(dx) + Math.abs(dy); drag.x = e.clientX; drag.y = e.clientY;
        this.yaw -= dx * 0.008; this.pitch = Math.max(-0.2, Math.min(1.45, this.pitch + dy * 0.006));
      });
      this.canvas.addEventListener('pointerup', (e) => {
        if (drag && drag.moved < 6) { const r = this.ray(e); this.onInput('r ' + [...r.o, ...r.d].map((x) => x.toFixed(4)).join(' ')); }
        drag = null;
      });
      this.canvas.addEventListener('pointercancel', () => { drag = null; });
      el.addEventListener('wheel', (e) => { if (document.activeElement !== el) return; e.preventDefault(); this.dist = Math.max(6, Math.min(90, this.dist * Math.exp(e.deltaY * 0.001))); }, { passive: false });

      const stick = (e) => {
        const b = this.pad.getBoundingClientRect(), x = (e.clientX - b.left) / b.width * 2 - 1, y = (e.clientY - b.top) / b.height * 2 - 1, l = Math.max(1, Math.hypot(x, y));
        this.stick = [x / l, -y / l]; this.knob.style.transform = `translate(${x / l * 32}px, ${y / l * 32}px)`;
      };
      this.pad.addEventListener('pointerdown', (e) => { this.pad.setPointerCapture(e.pointerId); this.padOn = true; stick(e); });
      this.pad.addEventListener('pointermove', (e) => { if (this.padOn) stick(e); });
      for (const n of ['pointerup', 'pointercancel']) this.pad.addEventListener(n, () => { this.padOn = false; this.stick = [0, 0]; this.knob.style.transform = ''; });
      this.jumpBtn.addEventListener('pointerdown', (e) => { e.preventDefault(); this.touchJump = true; this.sendMove(true); });
      for (const n of ['pointerup', 'pointerleave', 'pointercancel']) this.jumpBtn.addEventListener(n, () => { this.touchJump = false; this.sendMove(true); });
    }
    sendMove(force) {
      let x = this.stick[0], y = this.stick[1];
      for (const c of this.held) if (MOVE[c]) { x += MOVE[c][0]; y += MOVE[c][1]; }
      const s = Math.sin(this.yaw), c = Math.cos(this.yaw);
      const line = `m ${(x * c - y * s).toFixed(3)} ${(-x * s - y * c).toFixed(3)} ${this.held.has('Space') || this.touchJump ? 1 : 0}`;
      if (line !== this.lastMove) { this.lastMove = line; this.onInput(line); }
    }
    ray(e) {
      const b = this.canvas.getBoundingClientRect(), x = (e.clientX - b.left) / b.width * 2 - 1, y = 1 - (e.clientY - b.top) / b.height * 2;
      const eye = this.eye, z = norm(sub(this.at, eye)), r = norm(cross(z, [0, 1, 0])), u = cross(r, z), t = Math.tan(0.6);
      return { o: eye, d: norm([0, 1, 2].map((i) => z[i] + r[i] * x * t * b.width / b.height + u[i] * y * t)) };
    }

    // ---------- дані з симулятора
    reset() {
      this.parts.clear(); this.held.clear(); this.lastMove = null; this.clock = 14; this.yaw = 0; this.pitch = 0.32; this.dist = 20; this.fresh = true;
      this.el.classList.remove('used');
      for (const x of [this.gui, this.board, this.prompt, this.hp]) if (x) x.replaceChildren();
      if (this.hp) this.hp.hidden = true;
    }
    apply(text) {
      if (!text) return;
      for (const line of text.split('\n')) {
        const tag = line[0], body = line.slice(2);
        if (tag === 'P') {
          const a = body.split(' ').map(Number);
          this.parts.set(a[0], { shape: a[1], T: a.slice(2, 5), R: new Float32Array([a[5], a[8], a[11], a[6], a[9], a[12], a[7], a[10], a[13]]), S: a.slice(14, 17), c: a.slice(17, 20), t: a[20], m: a[21] });
        } else if (tag === 'R') this.parts.delete(+body);
        else if (tag === 'C') this.target = body.split(' ').map(Number);
        else if (tag === 'A') this.clock = +body;
        else if (tag === 'G') this.drawGui(JSON.parse(body));
        else if (tag === 'L') this.drawBoard(JSON.parse(body));
        else if (tag === 'K') this.drawPrompts(JSON.parse(body));
        else if (tag === 'H') { const [v, m] = JSON.parse(body); this.hp.hidden = v >= m; this.hp.innerHTML = `<i style="width:${Math.max(0, v / m * 100)}%"></i>`; }
        else if (tag === 'E') this.onTree?.(JSON.parse(body));
      }
    }
    drawBoard(rows) {
      this.board.replaceChildren();
      if (!rows.length || !rows[0].s?.length) return;
      const t = mk('', 'table'), cell = (tag, s) => { const c = mk('', tag); c.textContent = s; return c; };
      const head = mk('', 'tr'); head.append(cell('th', 'Гравець'), ...rows[0].s.map((s) => cell('th', s[0]))); t.append(head);
      for (const r of rows) { const tr = mk('', 'tr'); tr.append(cell('td', r.n), ...r.s.map((s) => cell('td', s[1]))); t.append(tr); }
      this.board.append(t);
    }
    drawPrompts(list) {
      this.prompt.replaceChildren(...list.map((p) => {
        const b = mk('', 'button'); b.type = 'button'; b.tabIndex = -1;
        const k = mk('', 'kbd'); k.textContent = p.k;
        const s = mk('', 'span'); s.textContent = p.a + (p.o ? ` · ${p.o}` : '');
        b.append(k, s); b.addEventListener('click', () => this.onInput(`p ${p.i}`));
        return b;
      }));
    }
    drawGui(screens) {
      const make = (n, inList) => {
        const e = mk('g-' + n.c + (n.btn ? ' g-btn' : ''), n.btn ? 'button' : 'div'), s = e.style;
        if (n.btn) { e.type = 'button'; e.tabIndex = -1; e.addEventListener('click', () => this.onInput(`g ${n.i}`)); }
        const len = (sc, of) => `calc(${sc * 100}% + ${of}px)`;
        s.width = len(n.s[0], n.s[1]); s.height = len(n.s[2], n.s[3]);
        if (inList) { s.position = 'relative'; s.order = n.o; }
        else { s.left = len(n.p[0], n.p[1]); s.top = len(n.p[2], n.p[3]); }
        s.transform = `translate(${-n.a[0] * 100}%, ${-n.a[1] * 100}%)` + (n.r ? ` rotate(${n.r}deg)` : '');
        s.background = `color-mix(in srgb, ${n.b} ${(1 - n.bt) * 100}%, transparent)`;
        if (n.bw > 0 && n.bt < 1) s.outline = `${n.bw}px solid rgb(27 42 53 / ${1 - n.bt})`;
        s.zIndex = n.z; if (!n.v) s.display = 'none'; if (n.cl) s.overflow = 'hidden';
        if (n.t != null) {
          const t = mk('g-text', 'span'); t.textContent = n.t; e.append(t);
          s.color = n.f; s.fontSize = n.ts + 'px'; s.fontWeight = n.bold ? 700 : 500; if (n.tt) t.style.opacity = 1 - n.tt;
          s.justifyContent = { Left: 'flex-start', Right: 'flex-end' }[n.x] || 'center';
          if (n.sc) e.dataset.fit = 1;
        }
        const list = n.k.find((k) => k.list);
        for (const k of n.k) {
          if (k.rad) { s.borderRadius = k.rad[0] ? `min(${k.rad[0] * 100}cqmin, 999px)` : k.rad[1] + 'px'; if (k.rad[0] >= 0.5) s.borderRadius = '999px'; s.outline = 'none'; }
          else if (k.stroke) s.boxShadow = `0 0 0 ${k.stroke[1]}px ${k.stroke[0]}`;
          else if (k.p) e.append(make(k, list));
        }
        if (list) { const [dir, , gap, hx, vy] = list.list, f = { Center: 'center', Right: 'flex-end', Bottom: 'flex-end' }; const row = dir === 'Horizontal';
          Object.assign(s, { display: n.v ? 'flex' : 'none', flexDirection: row ? 'row' : 'column', gap: gap + 'px', justifyContent: f[row ? hx : vy] || 'flex-start', alignItems: f[row ? vy : hx] || 'flex-start' }); }
        return e;
      };
      this.gui.replaceChildren(...screens.map((scr) => { const d = mk('g-screen'); d.append(...scr.k.filter((k) => k.p).map((k) => make(k))); return d; }));
      for (const e of this.gui.querySelectorAll('[data-fit]')) { const n = e.textContent.length || 1; e.style.fontSize = Math.max(8, Math.min(100, e.clientHeight * 0.72, e.clientWidth / n * 1.75)) + 'px'; }
    }

    // ---------- малювання
    start() { if (!this.on && this.gl) { this.on = true; requestAnimationFrame(this.loop); } }
    stop() { this.on = false; }
    loop(t) {
      if (!this.on) return;
      requestAnimationFrame(this.loop);
      if (!this.seen || !this.el.isConnected) return;
      if (!this.scenic) this.sendMove();
      this.draw(t);
    }
    draw(t = 0) {
      const gl = this.gl, cv = this.canvas;
      if (!gl) return;
      const k = Math.min(devicePixelRatio || 1, 2), w = Math.max(1, Math.round(cv.clientWidth * k)), hh = Math.max(1, Math.round(cv.clientHeight * k));
      if (cv.width !== w || cv.height !== hh) { cv.width = w; cv.height = hh; }
      if (this.gui && this.guiW !== cv.clientWidth) { // уявний екран 960 пікселів завширшки, на телефоні менший, щоб написи читались
        const z = Math.max(cv.clientWidth / 960, 0.6);
        this.guiW = cv.clientWidth;
        Object.assign(this.gui.style, { width: cv.clientWidth / z + 'px', height: cv.clientHeight / z + 'px', transform: `scale(${z})` });
      }
      const f = this.fresh ? 1 : 0.25; this.fresh = false;
      this.smooth = mix(this.smooth, this.target, f);
      const at = this.scenic ? this.target : [this.smooth[0], this.smooth[1] + 1.5, this.smooth[2]];
      const cp = Math.cos(this.pitch);
      let eye = [at[0] + Math.sin(this.yaw) * cp * this.dist, at[1] + Math.sin(this.pitch) * this.dist, at[2] + Math.cos(this.yaw) * cp * this.dist];
      if (eye[1] < 0.6 && at[1] > 0) eye[1] = 0.6;
      this.eye = eye; this.at = at;

      const ang = (this.clock - 6) / 12 * Math.PI, el = Math.sin(ang), day = Math.max(0, Math.min(1, el * 2.4 + 0.15)), dusk = Math.max(0, 1 - Math.abs(el) * 3.2) * 0.8;
      const sun = norm(el > -0.05 ? [Math.cos(ang) * 0.8 + 0.25, Math.max(el, 0.12) + 0.2, 0.95] : [0.3, 0.8, 0.4]);
      const low = this.back || mix(mix([0.05, 0.06, 0.13], [0.74, 0.86, 0.96], day), [0.98, 0.62, 0.4], dusk), high = this.back || mix([0.02, 0.03, 0.08], [0.33, 0.6, 0.9], day);
      const amb = mix([0.2, 0.23, 0.36], [0.7, 0.72, 0.77], day), sunCol = mix([0.12, 0.14, 0.24], mix([0.58, 0.55, 0.48], [0.7, 0.42, 0.22], dusk), day);

      const list = [...this.parts.values()].filter((p) => p.t < 0.99);
      const solid = list.filter((p) => p.t < 0.02 && p.m !== 2), glass = list.filter((p) => !(p.t < 0.02 && p.m !== 2));
      const dd = (p) => (p.T[0] - eye[0]) ** 2 + (p.T[1] - eye[1]) ** 2 + (p.T[2] - eye[2]) ** 2;
      glass.sort((a, b) => dd(b) - dd(a));

      const range = this.shadowRange || 60, c = at.map((x) => Math.round(x / 2) * 2);
      const LP = mul(ortho(range, 1, 400), look([c[0] + sun[0] * 200, c[1] + sun[1] * 200, c[2] + sun[2] * 200], c));
      const put = (u, p) => { gl.uniformMatrix3fv(u.R, false, p.R); gl.uniform3fv(u.S, p.S); gl.uniform3fv(u.T, p.T); const m = this.meshes[p.shape]; gl.bindVertexArray(m.vao); gl.drawArrays(gl.TRIANGLES, 0, m.n); };

      gl.enable(gl.DEPTH_TEST); gl.enable(gl.CULL_FACE); gl.disable(gl.BLEND); gl.depthMask(true);
      gl.bindFramebuffer(gl.FRAMEBUFFER, this.fbo); gl.viewport(0, 0, 2048, 2048); gl.clear(gl.DEPTH_BUFFER_BIT);
      gl.useProgram(this.depth.p); gl.uniformMatrix4fv(this.depth.u.VP, false, LP);
      gl.disable(gl.CULL_FACE);
      for (const p of solid) if (p.m !== 3) put(this.depth.u, p);
      gl.enable(gl.CULL_FACE);

      gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, w, hh); gl.clear(gl.DEPTH_BUFFER_BIT);
      gl.depthMask(false); gl.useProgram(this.skyP.p); gl.uniform3fv(this.skyP.u.a, low); gl.uniform3fv(this.skyP.u.b, high); gl.uniform1f(this.skyP.u.hz, Math.tan(this.pitch) / Math.tan(0.6)); gl.bindVertexArray(this.empty); gl.drawArrays(gl.TRIANGLES, 0, 3); gl.depthMask(true);

      const u = this.main.u; gl.useProgram(this.main.p);
      gl.uniformMatrix4fv(u.VP, false, mul(persp(1.2, w / hh, 0.5, 900), look(eye, at))); gl.uniformMatrix4fv(u.LP, false, LP);
      gl.uniform3fv(u.sun, sun); gl.uniform3fv(u.sunCol, sunCol); gl.uniform3fv(u.amb, amb); gl.uniform3fv(u.sky, low); gl.uniform3fv(u.eye, eye); gl.uniform1f(u.fog, this.scenic ? 0 : 0.0042);
      gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, this.shadow); gl.uniform1i(u.sh, 0);
      const paint = (p) => { gl.uniform4f(u.col, p.c[0], p.c[1], p.c[2], 1 - Math.max(p.t, p.m === 2 ? 0.45 : 0)); gl.uniform1i(u.mat, p.m); gl.uniform1i(u.shape, p.shape); put(u, p); };
      solid.forEach(paint);
      gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA); gl.depthMask(false);
      glass.forEach(paint);
      gl.depthMask(true);
    }
  };
})();
