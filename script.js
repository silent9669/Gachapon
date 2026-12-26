const base = new URL('.', document.currentScript.src).href, vi = document.documentElement.lang === 'vi'
const motion = document.documentElement.classList.contains('motion')
const $ = (q, root = document) => root.querySelector(q), $$ = (q, root = document) => [...root.querySelectorAll(q)]
const clamp = (x, a = 0, b = 1) => Math.min(Math.max(x, a), b)
const span = (x, a, b) => clamp((x - a) / (b - a))
const out = x => 1 - (1 - x) ** 3, inOut = x => x < .5 ? 4 * x ** 3 : 1 - (-2 * x + 2) ** 3 / 2
const over = x => x <= 0 ? 0 : x >= 1 ? 1 : 1 + 2.7 * (x - 1) ** 3 + 1.7 * (x - 1) ** 2
const colors = ['#FF8373', '#FFC24B', '#7ED6C1', '#8FB8FF', '#C9B6FF']

// Capsules in the dome: circles in a unit circle with a floor, moved by Verlet steps.
const canvas = $('#balls'), pen = canvas.getContext('2d'), R = .172, FLOOR = .8
const balls = Array.from({ length: 19 }, (_, i) => {
  const x = ((i * 7) % 5 - 2) * .27 + (i % 2) * .05, y = -.55 - Math.floor(i / 4) * .36
  return { x, y, px: x, py: y, a: i * 1.7, c: colors[i % 5] }
})
let quiet = 0
function step() {
  let fastest = 0
  for (const b of balls) {
    const vx = clamp((b.x - b.px) * .992, -.07, .07), vy = clamp((b.y - b.py) * .992, -.07, .07)
    b.px = b.x; b.py = b.y; b.x += vx; b.y += vy + .0011; b.a += vx / R * .8
  }
  for (let round = 0; round < 7; round++) {
    for (let i = 0; i < balls.length; i++) for (let j = i + 1; j < balls.length; j++) {
      const p = balls[i], q = balls[j], dx = q.x - p.x, dy = q.y - p.y, d = Math.hypot(dx, dy) || 1e-4
      if (d < 2 * R) { const k = (2 * R - d) / d / 2; p.x -= dx * k; p.y -= dy * k; q.x += dx * k; q.y += dy * k }
    }
    for (const b of balls) {
      if (b.y > FLOOR - R) { b.y = FLOOR - R; b.px += (b.x - b.px) * .08 }
      const d = Math.hypot(b.x, b.y), wide = b.y < -.6 ? 9 : .95 - R
      if (d > wide) { b.x *= wide / d; b.y *= wide / d }
    }
  }
  for (const b of balls) fastest = Math.max(fastest, Math.hypot(b.x - b.px, b.y - b.py))
  quiet = fastest < .0016 ? quiet + 1 : 0
}
function paint() {
  const size = canvas.clientWidth * Math.min(devicePixelRatio, 2)
  if (canvas.width !== Math.round(size)) canvas.width = canvas.height = Math.round(size)
  const u = canvas.width / 2, r = R * u * .965
  pen.setTransform(1, 0, 0, 1, 0, 0); pen.clearRect(0, 0, canvas.width, canvas.height)
  for (const b of balls) {
    const x = u + b.x * u, y = u + b.y * u
    pen.setTransform(Math.cos(b.a), Math.sin(b.a), -Math.sin(b.a), Math.cos(b.a), x, y)
    const half = (from, to, fill) => { pen.fillStyle = fill; pen.beginPath(); pen.arc(0, 0, r, from, to); pen.closePath(); pen.fill() }
    half(.05, Math.PI - .05, b.c); half(Math.PI + .05, -.05, '#F9F6F1')
    pen.fillStyle = '#3E3E82'; pen.beginPath()
    for (let i = 0; i < 4; i++) { const a = i * Math.PI / 2, s = r * .34, cy = -r * .46; pen[i ? 'lineTo' : 'moveTo'](Math.cos(a) * s, cy + Math.sin(a) * s); pen.quadraticCurveTo(Math.cos(a + .785) * s * .22, cy + Math.sin(a + .785) * s * .22, Math.cos(a + 1.571) * s, cy + Math.sin(a + 1.571) * s) }
    pen.fill()
    pen.lineWidth = r * .09; pen.strokeStyle = '#1D1D47'; pen.lineJoin = 'round'
    pen.beginPath(); pen.moveTo(-r, 0); pen.lineTo(r, 0); pen.stroke()
    pen.setTransform(1, 0, 0, 1, x, y)
    pen.fillStyle = '#1D1D4738'; pen.beginPath(); pen.arc(0, 0, r, -.5, 2.2); pen.arc(-r * .22, -r * .26, r * 1.02, 1.95, -.25, true); pen.fill()
    pen.beginPath(); pen.arc(0, 0, r, 0, 7); pen.stroke()
    pen.strokeStyle = '#fff'; pen.lineWidth = r * .13; pen.lineCap = 'round'
    pen.beginPath(); pen.arc(0, 0, r * .72, Math.PI * 1.08, Math.PI * 1.32); pen.stroke()
  }
}
function stir(force) {
  for (const b of balls) { b.px = b.x - (Math.random() - .5) * force; b.py = b.y + Math.random() * force * .9 }
  quiet = 0; wake()
}

// Sakuga: every effect is a drawing for a step of its action, redrawn a few times a second like animation on twos.
const INK = '#1D1D47', CREAM = '#F9F6F1'
const noise = n => { const s = Math.sin(n * 127.1 + 311.7) * 43758.5453; return s - Math.floor(s) }
const spikes = (x, y, radius, count, depth, seed, squash = 1) => Array.from({ length: count * 2 }, (_, i) => {
  const a = (i + noise(seed + i) * .7) / count * Math.PI, l = radius * (i % 2 ? 1 - depth * (.55 + noise(seed + i * 3) * .45) : .82 + noise(seed + i * 7) * .36)
  return [x + Math.cos(a) * l, y + Math.sin(a) * l * squash]
})
function sakuga(canvas) {
  const g = canvas.getContext('2d')
  const shape = (points, fill) => { g.fillStyle = fill; g.beginPath(); points.forEach(p => g.lineTo(...p)); g.closePath(); g.fill() }
  const tool = {
    clear() {
      const scale = Math.min(devicePixelRatio, 1.5), w = Math.round(canvas.clientWidth * scale), h = Math.round(canvas.clientHeight * scale)
      if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h } else g.clearRect(0, 0, w, h)
      return [w, h, Math.hypot(w, h) / 2]
    },
    fill(color) { g.fillStyle = color; g.fillRect(0, 0, canvas.width, canvas.height) },
    // Focus lines: wedges from the edge toward the action.
    focus(x, y, inner, reach, count, seed, color, taper) {
      for (let i = 0; i < count; i++) {
        const a = (i + noise(seed + i)) / count * 6.283, w = (.004 + noise(seed + i * 5) ** 3 * .03), n = inner * (1 + noise(seed + i * 11) * .9)
        if (taper) { const m = (n + reach) / 2.2, far = reach * (.7 + noise(seed + i * 13) * .3); shape([[x + Math.cos(a) * n, y + Math.sin(a) * n], [x + Math.cos(a - w) * m, y + Math.sin(a - w) * m], [x + Math.cos(a) * far, y + Math.sin(a) * far], [x + Math.cos(a + w) * m, y + Math.sin(a + w) * m]], color); continue }
        shape([[x + Math.cos(a) * n, y + Math.sin(a) * n], [x + Math.cos(a - w) * reach, y + Math.sin(a - w) * reach], [x + Math.cos(a + w) * reach, y + Math.sin(a + w) * reach]], color)
      }
    },
    line(x, y, length, width, color) { shape([[x, y], [x + width, y + length * .3], [x, y + length], [x - width, y + length * .3]], color) },
    burst(x, y, radius, seed, color, count = 15, depth = .55) { shape(spikes(x, y, radius, count, depth, seed), color) },
    // A brushed shock ring, thick on one side.
    ring(x, y, radius, thick, seed, color) {
      g.fillStyle = color; g.beginPath()
      for (let i = 0; i <= 60; i++) { const a = i / 60 * 6.283, l = radius * (1 + (noise(seed + i % 60) - .5) * .05); g.lineTo(x + Math.cos(a) * l, y + Math.sin(a) * l * .86) }
      for (let i = 60; i >= 0; i--) { const a = i / 60 * 6.283, l = radius - thick * (.35 + .65 * Math.abs(Math.sin(a * .5 + seed))) * (.75 + noise(seed + 90 + i % 60) * .5); g.lineTo(x + Math.cos(a) * l, y + Math.sin(a) * l * .86) }
      g.fill('evenodd')
    },
    // Streaks thrown outward, long while fast and gone at the end.
    streaks(x, y, reach, t, count, seed, colors) {
      for (let i = 0; i < count; i++) {
        const a = noise(seed + i) * 6.283, far = reach * (.35 + noise(seed + i * 3) * .75) * out(t), long = reach * .34 * (1 - t) * (.4 + noise(seed + i * 9)), w = reach * .012 * (1 - t * .8) * (.6 + noise(seed + i * 4) * 1.6)
        const c = Math.cos(a), s = Math.sin(a), px = x + c * far, py = y + s * far
        shape([[px + c * w * 2, py + s * w * 2], [px - s * w, py + c * w], [px - c * long, py - s * long], [px + s * w, py - c * w]], colors[i % colors.length])
      }
    },
    bolt(x, y, a, length, seed, color, width) {
      const left = [], right = []
      for (let i = 0; i <= 7; i++) { const k = i / 7, l = length * k, o = (noise(seed + i) - .5) * length * .22 * (i ? 1 : 0), w = width * (1 - k) + 1, c = Math.cos(a), s = Math.sin(a); left.push([x + c * l - s * (o + w), y + s * l + c * (o + w)]); right.unshift([x + c * l - s * (o - w), y + s * l + c * (o - w)]) }
      shape([...left, ...right], color)
    },
    // Cel smoke: inked puffs that are eaten away from behind.
    smoke(x, y, reach, t, count, seed, lit, shade) {
      const puffs = Array.from({ length: count }, (_, i) => { const a = i / count * 6.283 + noise(seed + i) * .8, l = reach * (.25 + out(t) * (.55 + noise(seed + i * 2) * .35)); return [x + Math.cos(a) * l, y + Math.sin(a) * l * .8, reach * (.13 + noise(seed + i * 6) * .13) * Math.sin(Math.PI * clamp(t * .86 + .14)) ] })
      const dots = (dx, dy, grow, color) => { g.fillStyle = color; g.beginPath(); for (const [a, b, l] of puffs) { const k = Math.max(l * grow, 0); g.moveTo(a + dx * l + k, b + dy * l); g.arc(a + dx * l, b + dy * l, k, 0, 7) } g.fill() }
      dots(0, 0, 1.1, INK); dots(0, 0, 1, shade); dots(-.16, -.2, .78, lit)
    }
  }
  return tool
}
// One hit, t from 0 to 1: a white frame, an ink frame, then burst, ring, streaks and smoke.
function hit(fx, x, y, size, t, seed, main, back) {
  if (t <= 0 || t >= 1) return
  if (t < .06) { fx.burst(x, y, size * .9, seed, CREAM, 11, .7); fx.focus(x, y, size * .5, size * 2.6, 60, seed, CREAM, !back); return }
  if (t < .13) { if (back) fx.fill(CREAM); fx.focus(x, y, size * .42, size * 2.6, 90, seed + 7, INK, !back); fx.burst(x, y, size * .75, seed + 3, INK, 13, .6); fx.burst(x, y, size * .5, seed + 4, CREAM, 11, .6); return }
  const k = (t - .13) / .87
  if (k < .55) fx.focus(x, y, size * (.8 + k * 1.6), size * 2.8, 70, seed + Math.floor(k * 12) * 13, back ? '#F9F6F1c0' : '#F9F6F190', !back)
  fx.smoke(x, y, size * 1.25, k, 13, seed, CREAM, '#C9B6FF')
  if (k < .6) { const r = size * (.75 + out(k / .6) * .75); fx.ring(x, y, r * 1.16, size * .2 * (1 - k / .6), seed, INK); fx.ring(x, y, r * 1.13, size * .15 * (1 - k / .6), seed, main) }
  if (k < .32) { const s = seed + Math.floor(k * 14) * 5, r = size * (.55 + k * 1.2); fx.burst(x, y, r * 1.12, s, INK); fx.burst(x, y, r, s, main); fx.burst(x, y, r * .62, s + 2, CREAM, 12, .5) }
  if (k < .4) for (let i = 0; i < 5; i++) { const a = noise(seed + i * 17) * 6.283, s = seed + i * 9 + Math.floor(k * 14); fx.bolt(x, y, a, size * (1.1 + k), s, INK, size * .05); fx.bolt(x, y, a, size * (1.05 + k), s, CREAM, size * .026) }
  fx.streaks(x, y, size * 1.9, k, 34, seed, [CREAM, main, '#FFC24B', INK])
}
// Plays a hit over time at 15 drawings a second.
function strike(canvas, at, size, main, duration = 900, back = false) {
  const fx = sakuga(canvas), start = performance.now(), seed = Math.floor(Math.random() * 900); let last = -1
  const id = canvas.run = (canvas.run || 0) + 1
  const draw = now => {
    if (canvas.run !== id) return
    const t = (now - start) / duration, step = Math.floor(t * duration / 66)
    if (step !== last) { last = step; const [w, h] = fx.clear(); if (t < 1) hit(fx, w * at[0], h * at[1], Math.min(w, h) * size, clamp(step * 66 / duration + .03), seed, main, back) }
    if (t < 1) requestAnimationFrame(draw)
  }
  requestAnimationFrame(draw)
}

// The crank drops a capsule with one of the games in it.
const games = ['Genshin Impact', 'Honkai: Star Rail', 'Zenless Zone Zero', 'Honkai Impact 3rd', 'Petit Planet']
let turns = 0, scrollTurn = 0, next = Math.floor(Math.random() * 5)
const crank = $('#crank'), knob = $('svg', crank), prize = $('#prize'), won = $('#won')
crank.addEventListener('click', () => {
  const name = games[next % 5], from = turns * 360 + scrollTurn
  turns++; won.classList.remove('on')
  prize.style.setProperty('--c', colors[next++ % 5])
  if (!motion) { prize.style.opacity = 1; won.textContent = name; won.classList.add('on'); return }
  stir(.12)
  const lamps = $('.body'); lamps.classList.remove('lit'); void lamps.getBoundingClientRect(); lamps.classList.add('lit')
  strike($('#crank-fx'), [.5, .415], .15, colors[(next + 4) % 5], 700)
  setTimeout(() => strike($('#crank-fx'), [.5, .56], .19, colors[(next + 4) % 5], 900), 720)
  knob.animate([{ transform: `rotate(${from}deg)` }, { transform: `rotate(${from + 360}deg)` }], { duration: 700, easing: 'cubic-bezier(.5,0,.2,1)' })
  const drop = prize.animate([
    { opacity: 0, transform: 'translateY(-70%) rotate(-200deg)' }, { opacity: 1, transform: 'translateY(-55%) rotate(-140deg)', offset: .15 },
    { opacity: 1, transform: 'translateY(0) rotate(0)', offset: .55, easing: 'ease-out' }, { opacity: 1, transform: 'translateY(-16%) rotate(6deg)', offset: .75, easing: 'ease-in' },
    { opacity: 1, transform: 'none' }], { duration: 900, delay: 450, fill: 'both', easing: 'ease-in' })
  drop.finished.then(() => { won.textContent = name; won.classList.add('on') }).catch(() => {})
})

// The app on the MacBook: real pages, with the dock and Play button where the pictures have them.
const page = $('#page'), tabs = $$('.tab'), splash = $('#splash'), play = $('#play')
// Dock centers without a selected page, and how far that page's name pushes them apart, in 700ths of the width.
const dock = [199.2, 233.2, 262.2, 291.2, 320.8, 350.2, 384.2, 413.2, 443.2, 471.2, 500.4], push = { home: 9.8, genshin: 26, starrail: 27, zzz: 30.2, petitplanet: 20, honkai: 30, play: 19, dependencies: 21, support: 30 }
const installed = { zzz: 'Starting', petitplanet: 'Starting', genshin: 'Installing', starrail: 'Installing', honkai: 'Installing' }
let current = 'zzz', splashing
const about = {
  zzz: ['Five games, one Mac app', 'Install, update and play from the same window.', '#FF8373'],
  play: ['Settings that fit your Mac', 'Set graphics and frame limit per game, or let Optimize pick them from how the game ran.', '#7ED6C1'],
  support: ['See how it really ran', 'When you quit, Gachapon shows the frame rate it measured. Every session lands on one chart.', '#FFC24B'],
  home: ['Codes, pulls and play time', 'Home finds new redemption codes, tracks your pity and keeps your play time on your Mac.', '#8FB8FF'],
  dependencies: ['Wine without the work', 'Wine, DXMT and D3DMetal install inside the app, and one click updates them.', '#C9B6FF'],
  genshin: ['Five games, one Mac app', 'Games come from HoYoverse’s own servers.', '#8FB8FF'], starrail: ['Five games, one Mac app', 'Games come from HoYoverse’s own servers.', '#C9B6FF'],
  petitplanet: ['Five games, one Mac app', 'Games come from HoYoverse’s own servers.', '#7ED6C1'], honkai: ['Five games, one Mac app', 'Games come from HoYoverse’s own servers.', '#FFC24B']
}
if (vi) {
  const five = 'Năm game, một ứng dụng', servers = 'Game được tải từ máy chủ chính thức của HoYoverse.'
  const words = {
    zzz: [five, 'Cài đặt, cập nhật và chơi trong cùng một cửa sổ.'], play: ['Cài đặt hợp với máy Mac', 'Tự chỉnh từng game, hoặc để Tối ưu chọn theo cách game đã chạy.'],
    support: ['Biết game chạy thế nào', 'Thoát game là thấy tốc độ khung hình đo được, mọi phiên trên một biểu đồ.'], home: ['Mã quà, lượt quay, giờ chơi', 'Trang chủ tìm mã mới, theo dõi pity và lưu giờ chơi trên máy của bạn.'],
    dependencies: ['Không phải lo về Wine', 'Wine, DXMT và D3DMetal cài ngay trong ứng dụng, cập nhật bằng một lần bấm.'], genshin: [five, servers], starrail: [five, servers], petitplanet: [five, servers], honkai: [five, servers]
  }
  for (const id in words) about[id].splice(0, 2, ...words[id])
}
const title = $('#pop-title'), line = $('.words p'), tint = $('#tint')
let tearing = 0
// The page's color tears out from behind the MacBook, one drawing at a time.
function tear(color) {
  const stage = tint.parentElement, last = tint.dataset.color || '#FF8373', id = ++tearing
  tint.dataset.color = color
  if (!motion) { tint.style.background = color; return }
  $('.flood').style.background = last; tint.style.background = color; tint.style.clipPath = 'circle(0)'
  const w = stage.clientWidth, h = stage.clientHeight, start = performance.now(); let drawn = -1
  const draw = now => {
    if (id !== tearing) return
    const t = clamp((now - start) / 620), n = Math.floor(t * 11)
    if (n !== drawn) { drawn = n; tint.style.clipPath = t >= 1 ? 'none' : `polygon(${spikes(w / 2, h * .55, inOut(t) * Math.hypot(w, h) * .95, 24, .34, n * 31).map(q => `${q[0].toFixed(0)}px ${q[1].toFixed(0)}px`).join()})` }
    if (t < 1) requestAnimationFrame(draw)
  }
  requestAnimationFrame(draw)
}
function caption(id) {
  const [head, text, color] = about[id]
  for (const [el, value] of [[title, head], [line, text]]) if (el.textContent !== value) { el.textContent = value; if (motion) el.animate([{ opacity: 0, transform: 'translateY(.35em) skewX(-8deg)' }, { opacity: 1, transform: 'none' }], { duration: 260, easing: 'ease-out' }) }
  if ((tint.dataset.color || '#FF8373') !== color) tear(color)
}
function show(id) {
  const index = tabs.findIndex(tab => tab.dataset.page === id), s = push[id]
  tabs.forEach((tab, i) => {
    const middle = dock[i] + (i < index ? -s : i > index ? s : 0), half = i === index ? s + 13 : 13
    tab.style.left = `${(middle - half) / 7}%`; tab.style.width = `${half / 3.5}%`; if (tab.dataset.page) tab.setAttribute('aria-pressed', i === index)
  })
  play.hidden = !installed[id]; play.setAttribute('aria-label', installed[id] === 'Starting' ? 'Play' : 'Install')
  if (id !== current) {
    const next = new Image(); next.src = `${base}img/app/${id}.webp`
    next.decode().catch(() => {}).then(() => { if (current !== id) return; page.src = next.src; swap(id); page.alt = `Gachapon showing ${tabs[index].getAttribute('aria-label')}`; if (motion) page.animate([{ opacity: .8, transform: 'scale(1.03)' }, { opacity: 1, transform: 'none' }], { duration: 260, easing: 'ease-out' }) })
  }
  if (id !== current) { closeUp(); swap(); clearTimeout(splashing); splash.classList.remove('on'); caption(id) }
  current = id
}
tabs.forEach(tab => tab.addEventListener('click', () => tab.dataset.page ? show(tab.dataset.page) : sheets[tab.dataset.open]()))
function launch(id = current) {
  closeUp(); clearTimeout(splashing); splash.classList.remove('on'); void splash.offsetWidth
  $('strong', splash).textContent = tabs.find(tab => tab.dataset.page === id).getAttribute('aria-label'); $('span', splash).textContent = installed[id]
  splash.classList.add('on')
  if (motion) strike($('#play-fx'), [.5, .47], .42, colors[tabs.findIndex(tab => tab.dataset.page === id) % 5], 1000)
  splashing = setTimeout(() => { splash.classList.remove('on'); $('strong', splash).textContent = $('span', splash).textContent = '' }, 1500)
}
play.addEventListener('click', () => launch())

// Working controls over each picture. Positions are the picture's own, 1000 wide and 625 high.
let staged = false
const layer = $('#layer'), toast = $('#toast'), spots = {}, name = id => tabs.find(tab => tab.dataset.page === id).getAttribute('aria-label')
const make = (tag, props = {}, ...children) => { const el = Object.assign(document.createElement(tag), props); if (tag === 'button') el.type = 'button'; el.append(...children); return el }
let toasting
function say(text) { toast.textContent = text; toast.classList.add('on'); clearTimeout(toasting); toasting = setTimeout(() => toast.classList.remove('on'), 1500) }
// Game pages move: the recording loads once its page is on stage and fades in over the still.
const clip = $('#clip'), lights = $('#lights'), clips = {}
function load(id) { return clips[id] ||= fetch(`${base}video/${id}.mp4`).then(r => r.ok ? r.blob() : Promise.reject()).then(URL.createObjectURL).catch(() => { delete clips[id] }) }
async function film() {
  const id = current
  if (!motion || !staged || !installed[id] || navigator.connection?.saveData) { clip.pause(); return }
  const url = await load(id)
  if (!url || id !== current || !staged) return
  if (clip.src !== url) clip.src = url
  clip.play().then(() => { if (id === current) clip.classList.add('on') }).catch(() => {})
}
function swap(id) { clip.classList.remove('on'); clip.pause(); lights.hidden = !installed[id || current]; if (id) film(); for (const key in spots) spots[key].forEach(el => el.hidden = key !== id) }
function closeUp(kind = '.menu,.shade') { $$(kind, layer).forEach(el => el.remove()) }
function put(page, el, label, x, y, w, h) {
  el.setAttribute('aria-label', label); el.style.cssText = `left:${x / 10}%;top:${y / 6.25}%;` + (w ? `width:${w / 10}em;height:${h / 10}em` : '')
  el.hidden = page !== current; (spots[page] ||= []).push(el); layer.append(el); return el
}
const hot = (page, label, x, y, w, h, act, kind = '') => { const el = make('button', { className: `spot ${kind}` }); el.addEventListener('click', event => act(el, event)); return put(page, el, label, x, y, w, h) }
const link = (page, label, x, y, w, h, href) => put(page, make('a', { className: 'spot', href, target: '_blank', rel: 'noopener' }), label, x, y, w, h)
function toggle(label, on, act) {
  const el = make('button', { className: 'sw' }); el.setAttribute('role', 'switch'); el.setAttribute('aria-label', label); el.setAttribute('aria-checked', on)
  el.addEventListener('click', () => { on = !on; el.setAttribute('aria-checked', on); act?.(on) }); return el
}
const flip = (page, label, x, y, on) => put(page, toggle(label, on), label, x, y).classList.add('at')
// Fills up, then says what it did.
function work(el, doing, done, after) {
  if (el.classList.contains('busy') || el.classList.contains('done')) return
  el.replaceChildren(make('span', { textContent: doing })); el.classList.add('busy')
  setTimeout(() => { el.classList.replace('busy', 'done'); $('span', el).textContent = done; after?.() }, 950)
}
const task = (page, label, x, y, w, h, doing, done, message) => hot(page, label, x, y, w, h, el => work(el, doing, done, message && (() => say(message))))
function menu(el, options, act) {
  const open = $('.menu', layer)?.owner === el; closeUp('.menu'); if (open) return
  const box = el.getBoundingClientRect(), all = layer.getBoundingClientRect(), list = make('div', { className: 'menu', owner: el })
  for (const option of options) { const item = make('button', { textContent: option }); item.addEventListener('click', () => { closeUp('.menu'); act(option); el.focus({ preventScroll: true }) }); list.append(item) }
  const low = (box.bottom - all.top) / all.height > .6, y = low ? all.bottom - box.top : box.bottom - all.top
  list.style.cssText = `right:${clamp((all.right - box.right) / all.width * 100, 1, 80)}%;${low ? 'bottom' : 'top'}:${y / all.height * 100 + 1}%`
  layer.append(list)
}
function pick(page, label, x, y, w, options) {
  const el = hot(page, label, x, y, w, 20, () => menu(el, options, option => { text.textContent = `${option} ⌄` }), 'value'), text = make('span', { textContent: `${options[0]} ⌄` })
  el.append(text)
}
async function copy(text, event, message) {
  if (event.isTrusted) try { await navigator.clipboard.writeText(text) } catch { say('Your browser blocked copying'); return }
  say(message)
}
// Sheets
function sheet(title, ...rows) {
  closeUp()
  const back = document.activeElement, done = make('button', { className: 'main', textContent: 'Done' }), box = make('div', { className: 'sheet' }, make('h3', {}, title, done), ...rows), shade = make('div', { className: 'shade' }, box)
  const close = () => { shade.remove(); back?.focus?.({ preventScroll: true }) }
  box.setAttribute('role', 'dialog'); box.setAttribute('aria-label', title); done.setAttribute('aria-label', 'Done')
  done.addEventListener('click', close)
  shade.addEventListener('click', event => { if (event.target === shade) close() })
  shade.addEventListener('keydown', event => { if (event.key === 'Escape') close() })
  layer.append(shade); if (!automatic()) done.focus({ preventScroll: true })
}
const row = (label, end) => make('div', { className: 'row' }, make('span', { textContent: label }), end)
function choices(label, options, chosen, act) {
  const group = make('div', { className: 'choices' }); group.setAttribute('role', 'radiogroup'); group.setAttribute('aria-label', label)
  options.forEach(option => {
    const el = make('button', { textContent: option }); el.setAttribute('role', 'radio'); el.setAttribute('aria-label', option); el.setAttribute('aria-checked', option === chosen)
    el.addEventListener('click', () => { [...group.children].forEach(other => other.setAttribute('aria-checked', other === el)); act(option) }); group.append(el)
  })
  return group
}
const cycle = (label, options, start = options[0]) => { const el = make('button', { textContent: start }); el.setAttribute('aria-label', label); el.addEventListener('click', () => el.textContent = options[(options.indexOf(el.textContent) + 1) % options.length]); return el }
// The app's own presets: graphics, frame limit and super resolution.
const presets = { Automatic: ['High', '120', 'Off'], 'Frame rate': ['Low', '120', 'Balanced'], Balanced: ['Medium', '120', 'Quality'], 'Image quality': ['High', '120', 'Off'], Battery: ['Lowest', '30', 'Off'] }
const chosen = {}, themes = { Lilac: ['#caadf5', '#C9B6FF'], Coral: ['#ff9d90', '#FF8373'], Gold: ['#ffd27a', '#FFC24B'], Mint: ['#8fe0cd', '#7ED6C1'], Sky: ['#a5c6ff', '#8FB8FF'] }
let theme = 'Lilac'
const sheets = {
  optimize(id) {
    const values = presets[chosen[id] || 'Automatic'], cells = [cycle('Graphics', ['Lowest', 'Low', 'Medium', 'High'], values[0]), cycle('Frame limit', ['30', '40', '60', '90', '120'], values[1]), cycle('Super resolution', ['Off', 'Performance', 'Balanced', 'Quality'], values[2])]
    sheet(`Optimize ${name(id)}`, choices('Preset', Object.keys(presets), chosen[id] || 'Automatic', preset => { chosen[id] = preset; cells.forEach((cell, i) => cell.textContent = presets[preset][i]) }),
      row('Graphics', cells[0]), row('Frame limit', cells[1]), ...(id === 'zzz' ? [row('Super resolution', cells[2])] : []), row('Game Mode', toggle('Game Mode', true)))
  },
  diagnostics() {
    const logs = make('button', { textContent: 'Export' }); logs.addEventListener('click', () => work(logs, 'Exporting', 'Exported'))
    sheet('Diagnostics', row('Last crash', make('span', { textContent: 'None' })), row('Save session logs', toggle('Save session logs', true)), row('Diagnostic bundle', logs))
  },
  settings() {
    sheet('Settings', choices('Theme', Object.keys(themes), theme, value => { theme = value; $('.app').style.setProperty('--accent', themes[value][0]); tear(themes[value][1]) }),
      row('Language', cycle('Language', ['English', 'Tiếng Việt'])), row('Animated backgrounds', toggle('Animated backgrounds', true)), row('Interface sounds', toggle('Interface sounds', true)), row('Check for updates automatically', toggle('Check for updates automatically', true)))
  }
}
const five = ['genshin', 'starrail', 'zzz', 'petitplanet', 'honkai'], repo = 'https://github.com/silent9669/Gachapon'
// Play Settings
five.forEach((id, i) => hot('play', `Open ${name(id)}`, 118 + i * 191, 200, 182, 281, () => show(id), 'card'))
for (const [id, x] of [['genshin', 55], ['starrail', 246], ['honkai', 820]]) hot('play', `Install ${name(id)}`, x, 324, 43, 16, () => launch(id))
for (const [id, x] of [['zzz', 553], ['petitplanet', 744.5]]) hot('play', `Optimize ${name(id)}`, x, 324, 60, 16, () => sheets.optimize(id))
for (const [label, x, y, on] of [['Game Mode for games', 303, 409, 1], ['Discord status', 303, 473, 1], ['Save session logs', 303, 505, 1], ['Keep Mac awake', 631, 409, 1], ['Close apps over the game', 631, 441, 1], ['Hide other apps', 631, 505, 0], ['Hide Gachapon', 631, 537, 0], ['Show session summary', 959, 409, 1], ['Reopen closed apps', 959, 441, 1], ['Show Gachapon', 959, 473, 1]]) flip('play', label, x, y, !!on)
pick('play', 'Controller', 280, 441, 76, ['PlayStation', 'Automatic', 'Xbox']); pick('play', 'Quit apps', 620, 473, 50, ['None', 'Safari', 'Music'])
// Home
five.forEach((id, i) => hot('home', `Open ${name(id)}`, [46, 85, 124, 169, 214][i], 66, 36, 38, () => show(id)))
hot('home', 'Play Petit Planet', 60, 524, 59, 31, () => launch('petitplanet'))
;['YSUQJBOHAYII', 'QIZSPTZEZGVG', 'TsaritsasCallToArms', 'GS73XDGELU', 'AmongSnezhnaya', 'ULBBS93Q1I7R', 'BDDXLL2RKD9S'].forEach((code, i) => {
  const y = 373.5 + i * 26.4
  hot('home', `Copy ${code}`, 502, y, 228, 21, (el, event) => copy(code, event, `Copied ${code}`))
  link('home', `Redeem ${code}`, 641, y, 15, 15, `https://genshin.hoyoverse.com/en/gift?code=${code}`)
})
hot('home', 'Refresh codes', 656, 318, 15, 15, () => say('No new codes'))
hot('home', 'Optimize Zenless Zone Zero', 836, 185, 280, 20, () => sheets.optimize('zzz'))
hot('home', 'Open Wish History', 966, 318, 15, 15, () => say('Open Wishes in the game first'))
// Dependencies
for (const [label, x, y] of [['DXMT 0.80', 433, 137], ['DXMT 0.80 for Wine 11.0', 433, 172], ['D3DMetal patch 0.1.2', 925, 137], ['D3DMetal 4.0 beta 3', 925, 171]]) task('dependencies', `Use ${label}`, x, y, 34, 17, '', 'Next', `Your next game starts with ${label}`)
for (const [label, x, y] of [['Wine crypt32 fix', 427, 387], ['Genshin FPS unlocker', 919, 359]]) task('dependencies', `Set up ${label}`, x, y, 46, 16, 'Installing', 'Installed')
task('dependencies', 'Clean up storage', 942, 428, 64, 17, 'Cleaning', 'Clean'); flip('dependencies', 'Load shader cache before playing', 467, 478, true)
for (const [id, y] of [['zzz', 501.5], ['petitplanet', 525]]) task('dependencies', `Clear ${name(id)} shader cache`, 462, y, 40, 15, '', 'Cleared')
for (const [label, x, y] of [['DXMT 0.81', 466, 102], ['DXMT 0.80', 466, 137], ['DXMT 0.80 for Wine 11.0', 466, 172], ['D3DMetal patch 0.1.3', 957, 102], ['D3DMetal patch 0.1.2', 957, 137], ['D3DMetal 4.0 beta 3', 957, 171], ['Jadeite', 473, 287], ['Steam shim', 473, 337], ['Wine crypt32 fix', 473, 387], ['Wine surround audio', 965, 287], ['Genshin FPS unlocker', 965, 359]])
  hot('dependencies', `More for ${label}`, x, y, 18, 18, el => menu(el, ['Pin This Version', 'Check for Updates'], option => say(option[0] === 'P' ? `${label} stays on this version` : `${label} is up to date`)))
hot('dependencies', 'Update all', 957, 18, 20, 20, () => say('Everything is up to date')); hot('dependencies', 'Refresh', 981, 18, 20, 20, () => say('Everything is up to date'))
// Help and Performance
five.forEach((id, i) => hot('support', `Open ${name(id)}`, [40, 73, 107, 140, 174][i], 67, 28, 28, () => show(id)))
link('support', 'Search the Web', 111, 129, 169, 29, 'https://duckduckgo.com/?q=Gachapon+Mac+Zenless+Zone+Zero')
link('support', 'Known Issues', 111, 164, 169, 29, `${repo}/issues`); link('support', 'Report a Problem', 111, 198.5, 169, 29, `${repo}/issues/new`)
hot('support', 'Copy System Info', 111, 233.5, 169, 29, (el, event) => copy('Gachapon demo', event, 'Copied system info'))
hot('support', 'Optimize Zenless Zone Zero', 981, 18, 22, 22, () => sheets.optimize('zzz'))
// Game pages
for (const [id, chips] of [['zzz', [[874, 72], [938, 46], [981, 29]]], ['petitplanet', [[880, 71], [941, 40], [981, 29]]]]) {
  chips.forEach(([x, w], i) => hot(id, ['Graphics settings', 'Frame limit settings', 'Controller settings'][i], x, 18, w, 20, () => sheets.optimize(id)))
  hot(id, 'More', 852, 540, 30, 30, el => menu(el, ['Game Settings', 'Check for Updates', 'Verify Files'], option => option === 'Game Settings' ? sheets.optimize(id) : say(option === 'Verify Files' ? 'All game files are fine' : 'You have the latest version')))
}
layer.addEventListener('click', event => { if (!event.target.closest('.menu') && $('.menu', layer) && $('.menu', layer).owner !== event.target.closest('button')) closeUp('.menu') })
lights.hidden = false; show('zzz')

// The demo plays itself while the MacBook is on stage. Any click, tap or key inside it hands over the app;
// it starts again after 12 quiet seconds, unless it was paused.
const macbook = $('#mac'), cursor = $('#cursor'), demo = $('#demo')
const tab = id => () => tabs.find(t => t.dataset.page === id), spot = label => () => $(`#layer [aria-label="${label}"]:not([hidden])`)
// What the cursor clicks, and how long it stays there.
const tour = [[tab('play'), 1100], [spot('Hide other apps'), 500], [spot('Optimize Zenless Zone Zero'), 700], [spot('Frame rate'), 600], [spot('Image quality'), 600], [spot('Done'), 900],
  [tab('home'), 1100], [spot('Copy TsaritsasCallToArms'), 900], [tab('support'), 1700], [tab('dependencies'), 900], [spot('Use DXMT 0.80'), 1500], [tab('genshin'), 3200], [tab('starrail'), 2200], [tab('zzz'), 2600], [() => play, 1900]]
let paused = false, stop = 0, timer
const automatic = () => macbook.classList.contains('auto')
function point(target) {
  const box = target.getBoundingClientRect(), app = $('.app'), all = app.getBoundingClientRect(), k = app.offsetWidth / all.width
  cursor.style.left = `${(box.left + box.width / 2 - all.left) * k}px`; cursor.style.top = `${(box.top + box.height / 2 - all.top) * k}px`
}
function advance() {
  const [find, stay] = tour[stop++ % tour.length], target = find()
  // A page may still be decoding, or the visitor left it in another state: skip what isn't there.
  if (!target) { timer = setTimeout(advance, 60); return }
  point(target)
  timer = setTimeout(() => {
    cursor.classList.add('down'); setTimeout(() => cursor.classList.remove('down'), 130)
    target.click()
    timer = setTimeout(advance, stay)
  }, 420)
}
function run(on) {
  clearTimeout(timer); macbook.classList.toggle('auto', on)
  if (on) { closeUp(); stop = 0; timer = setTimeout(advance, 500) }
}
function onStage(on) { if (on !== staged) { staged = on; film(); run(on && !paused) } }
function takeOver() {
  if (!motion || paused) return
  run(false); timer = setTimeout(() => { if (staged && !paused) run(true) }, 12000)
}
for (const kind of ['pointerdown', 'keydown']) macbook.addEventListener(kind, takeOver)
macbook.addEventListener('pointermove', event => { if (automatic() && event.pointerType === 'mouse') takeOver() })
demo.addEventListener('click', () => { paused = !paused; demo.textContent = paused ? (vi ? 'Chạy tiếp' : 'Play demo') : vi ? 'Tạm dừng' : 'Pause demo'; run(!paused && staged) })
document.addEventListener('visibilitychange', () => { if (staged && !paused) run(!document.hidden) })
// One page at a time while the visitor is still at the top, so none is decoded in the middle of a scroll.
addEventListener('load', async () => { for (const tab of tabs.filter(t => t.dataset.page)) { const next = new Image(); next.src = `${base}img/app/${tab.dataset.page}.webp`; await next.decode().catch(() => {}) } })

$('#copy').addEventListener('click', async event => {
  const button = event.currentTarget
  try { await navigator.clipboard.writeText($('.brew code').textContent); button.textContent = vi ? 'Đã sao chép' : 'Copied' }
  catch { getSelection().selectAllChildren($('.brew code')); button.textContent = vi ? 'Nhấn ⌘C' : 'Press ⌘C' }
  setTimeout(() => button.textContent = vi ? 'Sao chép lệnh' : 'Copy commands', 2000)
})

// Scroll layers
const hero = $('.hero'), pop = $('#pop'), drifts = $$('[data-drift]'), layers = $$('[data-speed]')
const upper = $('.half.upper'), lower = $('.half.lower'), flystar = $('.flystar'), popCanvas = $('#pop-fx'), popFx = sakuga(popCanvas)
let popStep = -1
let y = scrollY, seen = y, mx = 0, my = 0, tx = 0, ty = 0, running = false

function place() {
  const vh = innerHeight, vw = innerWidth, vmin = Math.min(vw, vh), vmax = Math.max(vw, vh)
  if (y < hero.offsetHeight + 50) {
    for (const el of layers) {
      const s = +el.dataset.speed, back = el.classList.contains('machine') ? 0 : s
      // Far layers follow the scroll; near ones outrun it.
      const move = back > 1 ? -y * (back - 1) : y * (back ? .62 - back : 0) * (back === .2 ? 0 : 1)
      el.style.transform = `translate3d(${mx * (s + .1) * -26}px,${move + my * (s + .1) * -16}px,0)`
    }
    scrollTurn = y * .35; knob.style.transform = `rotate(${turns * 360 + scrollTurn}deg)`
  }
  const p = (y - pop.offsetTop) / (pop.offsetHeight - vh)
  if (p > -.6 && p < 1.3) {
    // Falls in, bounces twice, shakes, then opens along its seam.
    const fall = span(p, -.21, .035), hop = (a, b, h) => { const x = span(p, a, b); return h * 4 * x * (1 - x) }
    const lift = (1 - fall * fall) * vh * .95 + hop(.035, .12, vh * .15) + hop(.12, .165, vh * .04)
    const shake = span(p, .18, .34), rattle = p < .34 ? Math.sin(shake * 34) * shake * 11 : 0
    const open = over(span(p, .34, .46)) * .42 + inOut(span(p, .4, .72)) * 1.9
    const turn = -230 * (1 - out(span(p, -.21, .12))) + rattle, d = open * vmin * .46, sx = Math.sin(28 * Math.PI / 180), cx = Math.cos(28 * Math.PI / 180)
    upper.style.transform = `translate3d(${-sx * d * 1.25 - open * vw * .13}px,${-lift - cx * d}px,0) rotate(${turn - open * 22}deg) scale(${1 + open * .35})`
    lower.style.transform = `translate3d(${sx * d * 1.25 + open * vw * .13}px,${-lift + cx * d}px,0) rotate(${turn - open * 16}deg) scale(${1 + open * .35})`
    const flight = span(p, .34, .7)
    flystar.style.transform = `translate3d(${flight * vw * .3}px,${-lift - Math.sin(Math.PI * flight ** .7) * vh * .42 - flight * vh * .1}px,0) rotate(${flight * 540}deg) scale(${over(span(p, .34, .42)) * (1 - span(flight, .75, 1))})`
    // The effects are drawn for the scroll position: energy gathers while it shakes, then it bursts.
    const drawing = p > .68 || p < -.3 ? 0 : Math.round((p + .3) * 110) + 1
    if (drawing !== popStep) {
      popStep = drawing
      const [w, h, r] = popFx.clear(), x = w / 2, at = h * .52, size = Math.min(w, h) * .4
      if (drawing) {
        const charge = span(p, .17, .335)
        if (p < .035) {
          // Speed lines rush up past the falling capsule.
          for (let i = 0; i < 46; i++) { const lx = noise(i * 3) * w, len = h * (.12 + noise(i * 5) * .3), wide = w * (.0006 + noise(i * 7) ** 3 * .004), ly = h * 1.4 - ((noise(i * 9) + (p + .3) * (2.4 + noise(i) * 2)) % 1) * h * 1.9; popFx.line(lx, ly, len, wide, i % 6 ? '#5B5BAE' : '#FFC24B') }
        } else if (p < .15) {
          // Dust kicked up by the landing.
          const k = span(p, .035, .15); popFx.smoke(x, at + size * .62, size * 1.3, k, 9, 12, CREAM, '#C9B6FF'); popFx.ring(x, at + size * .6, size * (.6 + out(k) * 1.6), size * .08 * (1 - k), 5, '#6C6CC0')
        } else if (p < .335) {
          popFx.focus(x, at, r * (1.05 - charge * .5), r * 1.3, 40 + Math.round(charge * 70), drawing * 7, charge > .6 ? '#FFC24B' : '#6C6CC0')
          if (charge > .35) for (let i = 0; i < 6; i++) popFx.bolt(x + Math.cos(i * 1.05 + drawing) * size * .62, at + Math.sin(i * 1.05 + drawing) * size * .62, i * 1.05 + drawing, size * .7 * charge, drawing * 3 + i, CREAM, size * .025)
        } else hit(popFx, x, at, size, span(p, .335, .68) * .98 + .01, 40, '#FFC24B', true)
      }
    }
    pop.style.setProperty('--fade', p < .02 ? '40%' : '0%')
    pop.style.setProperty('--f', inOut(span(p, .37, .52)))
    pop.style.setProperty('--shot', over(span(p, .42, .6)))
    pop.style.setProperty('--see', p > -.5 ? 'visible' : 'hidden')
    pop.style.setProperty('--lid', over(span(p, .5, .68)))
    pop.style.setProperty('--w', out(span(p, .62, .72)))
    pop.style.setProperty('--ready', p > .62 ? 'visible' : 'hidden')
    onStage(p > .68 && p < 1.25)
  }
  for (const el of drifts) {
    const box = el.closest('section'), rel = (y + vh / 2 - box.offsetTop - box.offsetHeight / 2)
    if (Math.abs(rel) < box.offsetHeight) el.style.transform = `translate3d(0,${-rel * el.dataset.drift * .45}px,0) rotate(${rel * .03}deg)`
  }
}
function frame() {
  const gap = scrollY - y
  y = Math.abs(gap) < .4 ? scrollY : y + gap * .16
  mx += (tx - mx) * .07; my += (ty - my) * .07
  const heroOn = y < hero.offsetHeight, falling = heroOn && quiet < 40
  if (falling) { step(); step(); paint() }
  place()
  running = falling || y !== scrollY || Math.abs(tx - mx) + Math.abs(ty - my) > .003
  if (running) requestAnimationFrame(frame)
}
function wake() { if (!running && motion) { running = true; requestAnimationFrame(frame) } }

if (motion) {
  // The link lands where the lid is open.
  $('a[href="#pop"]').addEventListener('click', event => {
    event.preventDefault(); history.replaceState(null, '', '#pop')
    scrollTo({ top: pop.offsetTop + (pop.offsetHeight - innerHeight) * .82, behavior: 'smooth' })
  })
  addEventListener('scroll', () => {
    const jump = Math.abs(scrollY - seen); seen = scrollY
    if (jump > 24 && scrollY < hero.offsetHeight * .8 && quiet > 20) stir(Math.min(jump / 1800, .05))
    wake()
  }, { passive: true })
  addEventListener('resize', () => { quiet = 0; wake() })
  if (matchMedia('(hover: hover)').matches) addEventListener('pointermove', e => { tx = e.clientX / innerWidth * 2 - 1; ty = e.clientY / innerHeight * 2 - 1; wake() }, { passive: true })
  wake()
} else {
  for (let i = 0; i < 900; i++) step()
  paint(); addEventListener('resize', paint)
}
