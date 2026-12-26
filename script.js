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
      const d = Math.hypot(b.x, b.y), wide = b.y < -.6 ? 9 : .985 - R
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
  strike($('#crank-fx'), [.5, .375], .17, colors[(next + 4) % 5], 700)
  setTimeout(() => strike($('#crank-fx'), [.5, .64], .2, colors[(next + 4) % 5], 900), 720)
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
const dock = [199.2, 233.2, 262.2, 291.2, 320.8, 350.2, 384.2, 413.2, 443.2], push = { home: 9.8, genshin: 26, starrail: 27, zzz: 30.2, petitplanet: 20, honkai: 30, play: 19, dependencies: 21, support: 30 }
const installed = { zzz: 'Starting', petitplanet: 'Starting', genshin: 'Installing', starrail: 'Installing', honkai: 'Installing' }
let current = 'zzz', splashing
function show(id) {
  const index = tabs.findIndex(tab => tab.dataset.page === id), s = push[id]
  tabs.forEach((tab, i) => {
    const middle = dock[i] + (i < index ? -s : i > index ? s : 0), half = i === index ? s + 13 : 13
    tab.style.left = `${(middle - half) / 7}%`; tab.style.width = `${half / 3.5}%`; tab.setAttribute('aria-pressed', i === index)
  })
  play.hidden = !installed[id]; play.setAttribute('aria-label', installed[id] === 'Starting' ? 'Play' : 'Install')
  if (id !== current) {
    const next = new Image(); next.src = `img/app/${id}.webp`
    next.decode().catch(() => {}).then(() => { if (current !== id) return; page.src = next.src; page.alt = `Gachapon showing ${tabs[index].getAttribute('aria-label')}`; if (motion) page.animate([{ opacity: .35, transform: 'scale(1.03)' }, { opacity: 1, transform: 'none' }], { duration: 260, easing: 'ease-out' }) })
  }
  if (id !== current) { clearTimeout(splashing); splash.classList.remove('on') }
  current = id
}
tabs.forEach(tab => tab.addEventListener('click', () => show(tab.dataset.page)))
play.addEventListener('click', () => {
  clearTimeout(splashing); splash.classList.remove('on'); void splash.offsetWidth
  $('strong', splash).textContent = tabs.find(tab => tab.dataset.page === current).getAttribute('aria-label'); $('span', splash).textContent = installed[current]
  splash.classList.add('on')
  if (motion) strike($('#play-fx'), [.5, .47], .42, colors[tabs.findIndex(tab => tab.dataset.page === current) % 5], 1300)
  splashing = setTimeout(() => { splash.classList.remove('on'); $('strong', splash).textContent = $('span', splash).textContent = '' }, 2100)
})
show('zzz')
// One page at a time while the visitor is still at the top, so none is decoded in the middle of a scroll.
addEventListener('load', async () => { for (const tab of tabs) { const next = new Image(); next.src = `img/app/${tab.dataset.page}.webp`; await next.decode().catch(() => {}) } })

$('#copy').addEventListener('click', async event => {
  const button = event.currentTarget
  try { await navigator.clipboard.writeText($('.brew code').textContent); button.textContent = 'Copied' }
  catch { getSelection().selectAllChildren($('.brew code')); button.textContent = 'Press ⌘C' }
  setTimeout(() => button.textContent = 'Copy commands', 2000)
})

// Scroll layers
const hero = $('.hero'), pop = $('#pop'), features = $('.features'), scenes = $$('.scene'), drifts = $$('[data-drift]'), layers = $$('[data-speed]')
const edges = $$('.edge'), upper = $('.half.upper'), lower = $('.half.lower'), flystar = $('.flystar'), popCanvas = $('#pop-fx'), popFx = sakuga(popCanvas)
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
  }
  // The first feature opens over the pinned capsule scene, so the stages overlap by one screen.
  const q = (y - features.offsetTop) / (features.offsetHeight - vh) * scenes.length
  if (q > -.3 && q < scenes.length + 1) scenes.forEach((scene, i) => {
    const t = q - i, opened = inOut(span(t, 0, .42)), last = i === scenes.length - 1
    scene.style.setProperty('--t', last ? Math.min(span(t, 0, 1.25), .72) : span(t, 0, 1.25))
    // The next color tears in along a jagged edge that is redrawn as it grows.
    const x = (i % 2 ? .18 : .82) * vw, seed = i * 50 + Math.round(opened * 22), reach = Math.hypot(vw, vh) * 1.35
    const tear = (radius, s) => opened <= 0 ? 'circle(0)' : opened >= 1 ? 'inset(0)' : `polygon(${spikes(x, vh, radius, 26, .3, s).map(q => `${q[0].toFixed(0)}px ${q[1].toFixed(0)}px`).join()})`
    const shown = `${opened > 0 ? seed : 'off'}${opened >= 1}`
    if (scene.dataset.cut !== shown) { scene.dataset.cut = shown; scene.style.clipPath = tear(opened * reach, seed); edges[i].style.clipPath = opened >= 1 ? 'circle(0)' : tear(opened * reach * 1.08 + 30, seed) }
  })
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
  // The first feature is fully open a little after its section starts.
  $('a[href="#features"]').addEventListener('click', event => {
    event.preventDefault(); history.replaceState(null, '', '#features')
    scrollTo({ top: features.offsetTop + (features.offsetHeight - innerHeight) * .15, behavior: 'smooth' })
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
