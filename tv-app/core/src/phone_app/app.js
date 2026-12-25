'use strict'
// the phone side of the tv box: no framework, everything drawn with el() (text is always text)
const $ = id => document.getElementById(id)
const view = $('view'), sheet = $('sheet'), tabs = $('tabs'), mini = $('mini')
const store = {
  get(k) { try { return localStorage.getItem(k) } catch { return null } },
  set(k, v) { try { v === null ? localStorage.removeItem(k) : localStorage.setItem(k, v) } catch { } }
}
// in the android app the key lives in the app (the page's own storage goes with the address)
const app = window.TVApp
const keys = { get: () => app ? app.getKey() : store.get('tvkey') || '', set: k => app ? app.setKey(k || '') : store.set('tvkey', k) }
let key = keys.get(), tv = {}, page = 'home', seen = 0, online = true

const ICONS = {
  home: 'M4 11 12 4l8 7v8.5a.5.5 0 0 1-.5.5H15v-5.5H9V20H4.5a.5.5 0 0 1-.5-.5Z', search: 'M10.8 17.6a6.8 6.8 0 1 0 0-13.6 6.8 6.8 0 0 0 0 13.6ZM16 16l4.5 4.5',
  remote: 'M8 3h8a1.5 1.5 0 0 1 1.5 1.5v15A1.5 1.5 0 0 1 16 21H8a1.5 1.5 0 0 1-1.5-1.5v-15A1.5 1.5 0 0 1 8 3ZM12 10.4a2 2 0 1 0 0-4 2 2 0 0 0 0 4ZM10 14.5h.01M14 14.5h.01M10 17.7h.01M14 17.7h.01',
  keyboard: 'M4 6h16a1.5 1.5 0 0 1 1.5 1.5v9A1.5 1.5 0 0 1 20 18H4a1.5 1.5 0 0 1-1.5-1.5v-9A1.5 1.5 0 0 1 4 6ZM6.5 10h.01M10.2 10h.01M13.8 10h.01M17.5 10h.01M8 14.2h8',
  gear: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 9.2a2.2 2.2 0 1 0 0-4.4 2.2 2.2 0 0 0 0 4.4ZM9 19.2a2.2 2.2 0 1 0 0-4.4 2.2 2.2 0 0 0 0 4.4Z',
  back: 'M15 5l-7 7 7 7', up: 'M6 15l6-6 6 6', down: 'M6 9l6 6 6-6', left: 'M15 6l-6 6 6 6', right: 'M9 6l6 6-6 6', close: 'M6 6l12 12M18 6 6 18',
  plus: 'M12 5v14M5 12h14', check: 'M5 12.5l4.5 4.5L19 7.5', list: 'M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01', dots: 'M5 12h.01M12 12h.01M19 12h.01', menu: 'M5 7h14M5 12h14M5 17h14',
  subs: 'M4 5.5h16a1 1 0 0 1 1 1v11a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1v-11a1 1 0 0 1 1-1ZM6.5 14.5h5M14 14.5h3.5M6.5 11h2M11 11h6.5', sound: 'M4 9.5v5h3.5L12 18.5v-13L7.5 9.5ZM15.5 9a4 4 0 0 1 0 6M18 6.5a8 8 0 0 1 0 11',
  mute: 'M4 9.5v5h3.5L12 18.5v-13L7.5 9.5ZM16 9.5l5 5M21 9.5l-5 5', trash: 'M5 7h14M10 7V4.5h4V7M7 7l.8 12.5h8.4L17 7'
}
const FILLED = { play: 'M8 5.2v13.6a.7.7 0 0 0 1.07.6l10.7-6.8a.7.7 0 0 0 0-1.2L9.07 4.6A.7.7 0 0 0 8 5.2Z', pause: 'M7 5h3.4v14H7ZM13.6 5H17v14h-3.4Z', stop: 'M7 7h10v10H7Z', next: 'M6 5.6v12.8a.6.6 0 0 0 .94.5L15 13.3V18h2.6V6H15v4.7L6.94 5.1A.6.6 0 0 0 6 5.6Z' }
function icon(n) {
  const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), p = document.createElementNS('http://www.w3.org/2000/svg', 'path')
  s.setAttribute('viewBox', '0 0 24 24'); s.setAttribute('aria-hidden', 'true')
  if (FILLED[n]) s.setAttribute('class', 'f')
  p.setAttribute('d', FILLED[n] || ICONS[n]); s.append(p); return s
}
function el(tag, props, ...kids) {
  const e = document.createElement(tag)
  for (const k in props || {}) {
    const v = props[k]
    if (v === undefined || v === null || v === false) continue
    if (k === 'on') for (const n in v) e.addEventListener(n, v[n])
    else if (k === 'click') e.addEventListener('click', v)
    else if (k === 'class') e.className = v
    else if (k === 'value' || k === 'disabled' || k === 'hidden') e[k] = v
    else e.setAttribute(k, v === true ? '' : v)
  }
  e.append(...kids.flat().filter(k => k !== null && k !== undefined && k !== false))
  return e
}
const spin = () => el('div', { class: 'wait' }, el('span', { class: 'spin', role: 'status', 'aria-label': 'Loading' }))
let toastT
function toast(t) { const b = $('toast'); b.textContent = t; b.classList.add('on'); clearTimeout(toastT); toastT = setTimeout(() => b.classList.remove('on'), 3200) }
const buzz = () => { try { if (app) return app.tick();  navigator.vibrate && navigator.vibrate(8) } catch { } }

// ---- the tv
async function post(path, body, ms) {
  const c = new AbortController(), t = setTimeout(() => c.abort(), ms || 45000)
  let r
  try {
    r = await fetch(path, { method: 'POST', headers: { 'Content-Type': 'application/json', 'X-TV-Key': key }, body: JSON.stringify(body || {}), signal: c.signal })
  } catch { throw new Error('Can\'t reach the TV box. Is it on, and is this phone on the home Wi-Fi?') } finally { clearTimeout(t) }
  const v = await r.json().catch(() => ({}))
  if (r.status === 401) { key = ''; keys.set(null); pairPage(); throw new Error('This phone needs to connect again.') }
  if (!r.ok) throw new Error(v.error || 'That didn\'t work.')
  return v
}
const call = (method, args) => post('/api/call', { method, args: args || {} })
async function act(a, more) {
  buzz()
  try { const r = await post('/api/do', { act: a, ...more }); soon(); return r } catch (e) { toast(e.message); return null }
}
let pollT, polling = false
function soon() { clearTimeout(pollT); pollT = setTimeout(poll, 260) }
async function poll() {
  clearTimeout(pollT)
  if (!key || document.hidden) return
  if (!polling) {
    polling = true
    try { tv = await post('/api/state', {}, 6000) || {}; seen = Date.now(); online = true } catch { online = false }
    polling = false
    live()
  }
  pollT = setTimeout(poll, online ? 1000 : 3000)
}
document.addEventListener('visibilitychange', () => { if (!document.hidden) poll() })

// what the android app asks: its back and volume buttons
window.tvPlaying = () => !!(key && tv.playing)
window.tvBack = () => { if (T) { leaveTyper(); return true } if (stack.length) { history.back(); return true } if (key && page !== 'home') { go('home'); return true } return false }
window.tvVolume = d => {
  // from silence it comes up gently, not at the old level
  const v = Math.max(0, Math.min(100, tv.muted ? (d > 0 ? 15 : 0) : (tv.volume || 0) + d * 5))
  if (tv.muted && d < 0) return
  tv.volume = v; tv.muted = false; act('volume', { v }); toast('TV volume ' + Math.round(v)); live()
}

// ---- small helpers
const img = (u, size) => typeof u === 'string' ? u.replace(/\/t\/p\/[^/]+\//, '/t/p/' + size + '/') : null
function pic(url, size, title, extra) {
  const p = el('span', { class: 'pic' }), u = img(url, size)
  if (u) {
    const i = el('img', { alt: '', loading: 'lazy', decoding: 'async', src: u })
    i.addEventListener('load', () => i.classList.add('in')); i.addEventListener('error', () => { i.remove(); p.append(el('span', { class: 'none' }, title || '')) })
    p.append(i)
  } else p.append(el('span', { class: 'none' }, title || ''))
  if (extra && extra.progress > .01) { const b = el('i'); b.style.width = Math.min(100, extra.progress * 100) + '%'; p.append(el('span', { class: 'bar' }, b)) }
  if (extra && extra.watched) p.append(el('span', { class: 'done' }, icon('check')))
  return p
}
const time = s => { s = Math.max(0, Math.round(s || 0)); const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), x = String(s % 60).padStart(2, '0'); return h ? h + ':' + String(m).padStart(2, '0') + ':' + x : m + ':' + x }
const size = b => !b ? '' : b > 1e9 ? (b / 1e9).toFixed(1) + ' GB' : Math.round(b / 1e6) + ' MB'
const anime = i => i.originalLanguage === 'ja' && (i.genres || []).includes('Animation')
function card(i, wide) {
  const ep = i.kind === 'episode', t = ep ? i.showTitle || i.title : i.title || i.name
  const subT = ep ? 'S' + i.season + ' E' + i.episode : [i.year, anime(i) ? 'Anime' : i.kind === 'show' ? 'Show' : 'Movie'].filter(Boolean).join(' · ')
  return el('button', { class: 'card' + (wide ? ' wide' : ''), click: () => title(ep ? { kind: 'show', id: i.show, season: i.season, title: t, backdrop: i.backdrop, poster: i.poster } : i) },
    pic(wide ? i.still || i.backdrop : i.poster, wide ? 'w500' : 'w342', t, i), el('b', {}, t || ''), el('small', {}, subT))
}
const head = (t, ...r) => el('header', { class: 'top' }, el('h1', {}, t), ...r)
function empty(h, p, ...b) { return el('div', { class: 'empty' }, el('h2', {}, h), el('p', {}, p), ...b) }

// ---- pages
const TABS = [['home', 'Home', 'home'], ['search', 'Search', 'search'], ['remote', 'Remote', 'remote'], ['settings', 'Settings', 'gear']]
function go(p) {
  page = p; closeSheet(true); scrollTo(0, 0)
  tabs.hidden = false
  tabs.replaceChildren(...TABS.map(([id, label, ic]) => el('button', { class: id === p ? 'on' : '', 'aria-current': id === p ? 'page' : null, click: () => go(id) }, icon(ic), label)))
  ;({ home, search, remote, settings })[p](); live()
}
const setupBanner = () => el('button', { class: 'banner', click: () => go('remote') }, el('span', { class: 'm' }, el('b', {}, 'Finish setting up the TV'), el('small', {}, 'A few steps are waiting on the TV. Tap here to use the remote.')))

const ROWS = {
  you: null,
  movies: [['trending-movie', 'Trending'], ['popular-movie', 'Popular'], ['toprated-movie', 'Best rated'], ['genre-movie-28', 'Action'], ['genre-movie-35', 'Comedy'], ['genre-movie-878', 'Science fiction'], ['genre-movie-53', 'Thriller'], ['genre-movie-16', 'Animation']],
  shows: [['trending-tv', 'Trending'], ['popular-tv', 'Popular'], ['toprated-tv', 'Best rated'], ['genre-tv-18', 'Drama'], ['genre-tv-35', 'Comedy'], ['genre-tv-80', 'Crime'], ['genre-tv-10765', 'Sci-fi and fantasy']],
  anime: [['anime-tv', 'Popular series'], ['animetop-tv', 'Best rated series'], ['anime-movie', 'Popular films'], ['animetop-movie', 'Best rated films']]
}
const YOU = [['upnext', 'Up next', 1], ['continue', 'Continue watching', 1], ['library', 'Your Real-Debrid library'], ['trending-movie', 'Trending movies'], ['trending-tv', 'Trending shows'], ['anime-tv', 'Popular anime'], ['popular-movie', 'Popular movies'], ['popular-tv', 'Popular shows']]
let kind = 'you'
function home() {
  const body = el('div')
  const chips = el('div', { class: 'chips' })
  const draw = () => {
    chips.replaceChildren(...[['you', 'For you'], ['movies', 'Movies'], ['shows', 'Shows'], ['anime', 'Anime']].map(([k, t]) => el('button', { class: 'chip' + (k === kind ? ' on' : ''), 'aria-pressed': String(k === kind), click: () => { kind = k; draw() } }, t)))
    body.replaceChildren()
    rows(body, kind === 'you' ? YOU : ROWS[kind])
  }
  view.replaceChildren(head('Watch'), el('div', { id: 'setup' }), chips, body)
  draw()
}
function rows(body, list) {
  let shown = 0, left = list.length, err = ''
  for (const [id, label, wide] of list) {
    const strip = el('div', { class: 'strip' }), s = el('section', { hidden: true }, el('h2', {}, label), strip)
    body.append(s)
    call('home.row', { id }).then(d => { if (d && d.length) { strip.append(...d.slice(0, 20).map(i => card(i, wide))); s.hidden = false; shown++ } }).catch(e => { err = e.message }).finally(() => {
      wait.remove()
      if (!--left && !shown) body.append(empty(err ? 'Nothing loaded' : 'Nothing here yet', err || 'Try another tab.', el('p', {}, ' '), el('button', { class: 'pill', click: () => go('home') }, 'Try again')))
    })
  }
  const wait = spin(); body.append(wait)
}

let query = '', filter = 'all', found = [], searchT, searchN = 0
function search() {
  const out = el('div'), chips = el('div', { class: 'chips' })
  const input = el('input', { type: 'search', placeholder: 'Movies, shows, anime', 'aria-label': 'Search', autocomplete: 'off', autocorrect: 'off', spellcheck: 'false', enterkeyhint: 'search', value: query, on: { input() { query = input.value; clear.hidden = !query; clearTimeout(searchT); searchT = setTimeout(run, 320) }, keydown(e) { if (e.key === 'Enter') { input.blur(); clearTimeout(searchT); run() } } } })
  const clear = el('button', { hidden: !query, 'aria-label': 'Clear', click: () => { query = ''; input.value = ''; clear.hidden = true; found = []; draw(); input.focus() } }, icon('close'))
  const draw = () => {
    const f = { all: () => true, movie: i => i.kind === 'movie', show: i => i.kind === 'show', anime }
    chips.replaceChildren(...[['all', 'All'], ['movie', 'Movies'], ['show', 'Shows'], ['anime', 'Anime']].map(([k, t]) => el('button', { class: 'chip' + (k === filter ? ' on' : ''), 'aria-pressed': String(k === filter), click: () => { filter = k; draw() } }, t)))
    const l = found.filter(f[filter])
    if (!query.trim()) out.replaceChildren(empty('What are we watching?', 'Type a name, pick it, and it plays on the TV.'))
    else out.replaceChildren(l.length ? el('div', { class: 'grid' }, l.map(i => card(i))) : empty('Nothing found', filter === 'all' ? 'Check the spelling, or try the original title.' : 'Nothing of this kind. Try All.'))
  }
  const run = async () => {
    const q = query.trim(), n = ++searchN
    if (!q) { found = []; draw(); return }
    out.replaceChildren(spin())
    try {
      const d = await call('tmdb.search', { query: q })
      if (n !== searchN) return
      const s = d.filter(i => i.kind === 'show'), m = d.filter(i => i.kind === 'movie'), a = []
      for (let i = 0; i < Math.max(s.length, m.length); i++) { if (s[i]) a.push(s[i]); if (m[i]) a.push(m[i]) }
      // the exact name first
      const same = i => (i.title || '').toLowerCase() === q.toLowerCase() ? 0 : 1
      found = a.map((i, x) => [same(i), x, i]).sort((x, y) => x[0] - y[0] || x[1] - y[1]).map(x => x[2]); draw()
    } catch (e) { if (n === searchN) out.replaceChildren(empty('Search didn\'t work', e.message)) }
  }
  view.replaceChildren(el('div', { class: 'search' }, el('label', { class: 'field' }, icon('search'), input, clear)), chips, out)
  draw(); if (!query) input.focus()
}

// ---- a title
let sheets = 0
function openSheet(node) {
  sheet.replaceChildren(el('button', { class: 'x', 'aria-label': 'Close', click: () => history.back() }, icon('close')), node)
  sheet.hidden = false; sheet.scrollTop = 0; sheet.style.animation = 'none'; void sheet.offsetWidth; sheet.style.animation = ''
  document.body.style.overflow = 'hidden'
}
const stack = []
function push(draw) { stack.push(draw); history.pushState({ s: ++sheets }, ''); draw() }
function closeSheet(all) {
  if (all && stack.length) { const n = stack.length; stack.length = 0; skip = true; history.go(-n) } else stack.pop()
  if (stack.length) stack[stack.length - 1]()
  else { sheet.hidden = true; sheet.replaceChildren(); document.body.style.overflow = '' }
}
let skip = false
addEventListener('popstate', () => { if (skip) { skip = false; return } closeSheet() })

function title(i) {
  let d = null, season = i.season || 0
  push(function draw() {
    const kindOf = i.kind === 'movie' ? 'movie' : 'show', t = (d && d.title) || i.title || i.name || ''
    const back = img((d && d.backdrop) || i.backdrop || i.poster, 'w1280')
    const acts = el('div', { class: 'acts' }), eps = el('div'), more = el('div')
    openSheet(el('div', { class: 'in' }, el('div', { class: 'hero' }, back && el('img', { alt: '', src: back })),
      el('div', { class: 'body' }, el('h1', {}, t), el('div', { class: 'meta' }, ...(d ? [d.year, d.runtime && d.runtime + ' min', d.seasons && d.seasons.length > 1 && d.seasons.length + ' seasons', d.rating && '★ ' + d.rating, d.certification, (d.genres || []).slice(0, 3).join(', ')].filter(Boolean).map(x => el('span', {}, String(x))) : [])),
        acts, d ? el('p', { class: 'about' }, d.overview || '') : spin(), eps, more)))
    if (!d) {
      call('tmdb.details', { kind: kindOf, id: i.id }).then(v => { d = v; if (stack[stack.length - 1] === draw) draw() }).catch(e => { if (stack[stack.length - 1] === draw) more.replaceChildren(empty('Couldn\'t open this', e.message)) })
      return
    }
    const n = d.next || { season: 1, episode: 1 }
    const target = kindOf === 'movie' ? { kind: 'movie', tmdb: d.id } : { kind: 'show', tmdb: d.id, season: n.season, episode: n.episode }
    const resume = kindOf === 'movie' ? d.position > 60 && !d.completed : d.started
    const lib = el('button', { class: 'pill', 'aria-label': 'Add to your list' }, icon('plus'))
    let inLib = false
    const setLib = on => { inLib = on; lib.replaceChildren(icon(on ? 'check' : 'plus')); lib.setAttribute('aria-label', on ? 'Remove from your list' : 'Add to your list') }
    lib.onclick = async () => { const on = !inLib; setLib(on); try { await call('library.set', { kind: kindOf, tmdb: d.id, on }); toast(on ? 'Added to your list' : 'Removed from your list') } catch (e) { setLib(!on); toast(e.message) } }
    call('library.state', { kind: kindOf, tmdb: d.id }).then(r => setLib(!!r.inLibrary)).catch(() => { })
    acts.append(playButton(target, d, kindOf === 'movie' ? resume ? 'Continue on TV' : 'Play on TV' : (resume ? 'Continue' : 'Play') + ' S' + n.season + ' E' + n.episode),
      el('button', { class: 'pill', 'aria-label': 'Choose a version', click: () => versions(target, d) }, icon('list')), lib)
    if (kindOf === 'show' && d.seasons && d.seasons.length) {
      season = season || n.season || d.seasons[0].number
      const list = el('div'), chips = el('div', { class: 'chips' }); chips.style.margin = '0 -18px'
      const load = async () => {
        chips.replaceChildren(...d.seasons.map(s => el('button', { class: 'chip' + (s.number === season ? ' on' : ''), click: () => { season = s.number; load() } }, 'Season ' + s.number)))
        list.replaceChildren(spin()); const want = season
        try {
          const s = await call('tmdb.season', { show: d.id, season }); if (want !== season) return
          list.replaceChildren(...(s.episodes || []).map(e => {
            const g = { kind: 'show', tmdb: d.id, season: e.season, episode: e.episode }
            const p = pic(e.still, 'w300', 'Episode ' + e.episode, e)
            const b = el('button', { class: 'ep', click: () => playNow(g, d, b) }, p, el('span', { class: 'm' }, el('b', {}, e.episode + '. ' + (e.title || e.episodeTitle || e.name || 'Episode ' + e.episode)), el('small', {}, e.overview || '')))
            return el('div', { class: 'ep', style: 'padding:0' }, b, el('button', { class: 'more', 'aria-label': 'Choose a version of episode ' + e.episode, click: () => versions(g, d) }, icon('dots')))
          }))
        } catch (e) { list.replaceChildren(empty('Episodes didn\'t load', e.message)) }
      }
      eps.append(el('h2', { class: 'sec' }, 'Episodes'), chips, list); load()
    }
    if (d.more && d.more.length) { const s = el('div', { class: 'strip' }, d.more.slice(0, 15).map(x => card(x))); s.style.margin = '0 -18px'; more.append(el('h2', { class: 'sec' }, 'More like this'), s) }
  })
}
function playButton(target, d, label) {
  const b = el('button', { class: 'pill main', click: () => playNow(target, d, b) }, icon('play'), label)
  return b
}
const info = d => ({ kind: d.kind, id: d.id, title: d.title, backdrop: d.backdrop, poster: d.poster })
async function playNow(target, d, b) {
  if (tv.setup) { toast('Finish the setup on the TV first'); go('remote'); return }
  const kids = [...b.childNodes]; b.disabled = true
  if (b.classList.contains('pill')) b.replaceChildren(el('span', { class: 'spin' }), 'Finding the best version'); else toast('Finding the best version')
  const r = await act('play', { target, from: info(d) })
  b.disabled = false; b.replaceChildren(...kids)
  if (!r) return
  if (r.ok) { toast('Starting on the TV'); go('remote'); return }
  if (!r.sources) noSource(); else toast(r.hidden ? 'Only versions this TV can\'t play well were found. Tap the list button to see more.' : 'None of your sources has this one right now')
}
function noSource() {
  push(() => openSheet(el('div', { class: 'in' }, el('div', { style: 'padding-top:90px' }, empty('This isn\'t in your library yet',
    'The box plays what\'s in your Real-Debrid library, plus whatever your Stremio add-ons offer. No add-on is connected yet.'),
    el('div', { class: 'pad' }, el('button', { class: 'pill main full', click: () => go('settings') }, 'Connect an add-on'))))))
}
// what this box can't decode smoothly (no hevc / av1 / 4k in its chip)
const heavy = s => s.resolution > 1080 || /hevc|265|av1|vp9/i.test((s.codec || '') + ' ' + (s.filename || '')) || (s.hdr || []).length > 0
function versions(target, d) {
  push(() => {
    const box = el('div', {}, spin())
    openSheet(el('div', { class: 'in' }, el('div', { class: 'pad', style: 'padding-top:calc(var(--safe-t) + 70px)' }, el('h1', { style: 'font-size:27px' }, 'Choose a version'), el('p', { class: 'note' }, d.title + (target.season ? ' · S' + target.season + ' E' + target.episode : '')), box)))
    call('streams.list', { req: 'phone', ...target }).then(r => {
      const bad = (r.addons || []).filter(a => a.state === 'error').map(a => a.name)
      const l = r.streams.map(s => [heavy(s) ? 1 : 0, s.n, s]).sort((a, b) => a[0] - b[0] || a[1] - b[1]).map(x => x[2])
      box.replaceChildren(l.length ? el('div', { class: 'list' }, l.map(s => el('button', { class: 'row', click: async () => { if (tv.setup) { toast('Finish the setup on the TV first'); return } const x = await act('play', { target, list: r.list, n: s.n, from: info(d) }); if (x) { toast('Starting on the TV'); go('remote') } } },
        el('span', { class: 'q' }, s.resolution ? (s.resolution === 2160 ? '4K' : s.resolution + 'p') : '?'),
        el('span', { class: 'm' }, el('b', {}, [size(s.size), s.source, s.addon].filter(Boolean).join(' · ')), el('small', {}, s.filename || s.title || ''),
          heavy(s) ? el('span', { class: 'tag warn' }, 'Will probably stutter') : s.codec && el('span', { class: 'tag good' }, 'Plays well'), s.cached === true && el('span', { class: 'tag' }, 'Ready'), (s.languages || []).length > 0 && el('span', { class: 'tag' }, s.languages.slice(0, 4).map(lang).join(', ')))))) :
        empty('No version found', (r.addons || []).length ? 'None of your sources has this one right now.' : 'It\'s not in your Real-Debrid library, and no add-on is connected.', el('p', {}, ' '), !(r.addons || []).length && el('button', { class: 'pill main', click: () => go('settings') }, 'Connect an add-on')),
        bad.length ? el('p', { class: 'note' }, 'Didn\'t answer: ' + bad.join(', ')) : '')
    }).catch(e => box.replaceChildren(empty('That didn\'t work', e.message)))
  })
}

// ---- remote
let R = null
function remote() {
  const hold = (k, cls, label, body) => {
    let t, n
    const stop = () => { clearTimeout(t); n = 0 }
    const again = () => { act('key', { button: k }); t = setTimeout(again, n++ ? 150 : 420) }
    return el('button', { class: cls, 'aria-label': label, on: {
      pointerdown(e) { e.preventDefault(); stop(); /^(o)$/.test(cls) ? act('key', { button: k }) : again() }, pointerup: stop, pointercancel: stop, pointerleave: stop, contextmenu: e => e.preventDefault(),
      keydown(e) { if ((e.key === 'Enter' || e.key === ' ') && !e.repeat) { e.preventDefault(); act('key', { button: k }) } } } }, body)
  }
  const range = (label, step) => el('input', { type: 'range', min: 0, max: 1000, step: step || 1, 'aria-label': label })
  R = { img: el('img', { alt: '', hidden: true }), t: el('b'), s: el('span', { class: 'sub' }), pos: range('Position'), a: el('span'), b: el('span'), play: el('button', { class: 'big', 'aria-label': 'Play or pause', click: () => act('toggle') }), vol: range('Volume'), mute: el('button', { click: () => act('mute', { on: !tv.muted }) }), drag: 0, vdrag: 0 }
  R.now = el('div', { class: 'now' }, R.img, el('div', {}, R.t, R.s))
  R.next = el('button', { 'aria-label': 'Next episode', click: () => act('next') }, icon('next'))
  R.pos.addEventListener('input', () => { R.drag = Date.now(); R.pos.style.setProperty('--p', R.pos.value / 10 + '%'); R.a.textContent = time(tv.duration * R.pos.value / 1000) })
  R.pos.addEventListener('change', () => { R.drag = Date.now(); act('seekTo', { to: tv.duration * R.pos.value / 1000 }) })
  let vt = 0
  const setVol = () => { vt = Date.now(); act('volume', { v: R.vol.value / 10 }) }
  R.vol.addEventListener('input', () => { R.vdrag = Date.now(); R.vol.style.setProperty('--p', R.vol.value / 10 + '%'); if (Date.now() - vt > 250) setVol() })
  R.vol.addEventListener('change', setVol)
  R.quiet = el('p', { class: 'quiet' }, 'The sound is off. Tap the speaker to turn it on.')
  R.volBox = el('div', { class: 'vol' }, R.mute, R.vol)
  R.tracks = el('button', { class: 'pill full', click: tracks }, icon('subs'), 'Subtitles and language')
  R.playing = el('div', {}, el('div', { class: 'scrub' }, R.pos, el('div', { class: 'times' }, R.a, R.b)),
    el('div', { class: 'trans' }, el('button', { 'aria-label': 'Stop', click: () => act('stop') }, icon('stop')), el('button', { 'aria-label': 'Back 10 seconds', click: () => act('seek', { by: -10 }) }, '−10'), R.play, el('button', { 'aria-label': 'Forward 30 seconds', click: () => act('seek', { by: 30 }) }, '+30'), R.next),
    R.volBox, R.quiet, el('div', { class: 'pad subs' }, R.tracks))
  R.type = el('button', { class: 'banner', hidden: true, click: () => tv.typing && openTyper(tv.typing) }, icon('keyboard'), el('span', { class: 'm' }, el('b', {}, 'Type on your phone'), el('small', {}, 'The TV is waiting for some text.')))
  view.replaceChildren(head('Remote'), R.now, R.type, R.playing,
    el('div', { class: 'dpad' }, hold('UP', 'u', 'Up', icon('up')), hold('LEFT', 'l', 'Left', icon('left')), hold('OK', 'o', 'OK', 'OK'), hold('RIGHT', 'r', 'Right', icon('right')), hold('DOWN', 'd', 'Down', icon('down'))),
    el('div', { class: 'keys' }, el('button', { click: () => act('key', { button: 'BACK' }) }, icon('back'), 'Back'), el('button', { click: () => act('home') }, icon('home'), 'Home'), el('button', { click: () => act('key', { button: 'MENU' }) }, icon('menu'), 'Options')))
}
let S = null
function tracks() {
  push(function draw() {
    const body = el('div', { class: 'pad', style: 'padding-top:calc(var(--safe-t) + 54px)' })
    let all = null, open = false, was = '', count = -1, fetching = ''
    const row = (name, sub, on, click) => el('button', { class: 'row', 'aria-pressed': String(!!on), click }, el('span', { class: 'm' }, el('b', {}, name), sub && el('small', {}, sub)), on && el('span', { class: 'chk' }, icon('check')))
    const load = () => { count = (tv.subs || []).length; call('subs').then(v => { all = v.groups || [] }).catch(() => { all = all || [] }).finally(() => { was = ''; update() }) }
    const found = (x, l) => row(lang(l) || 'Unknown language', [x.provider, x.fit ? 'Fits this video' : x.made && 'Made for ' + x.made, x.hi && 'For the hard of hearing', x.translated && 'Machine translated'].filter(Boolean).join(' · '), false, () => {
      if (fetching) return
      fetching = x.key; toast('Getting these subtitles'); act('subPick', { key: x.key, track: x.track, lang: l }); setTimeout(() => { fetching = '' }, 1500)
    })
    const shift = d => { tv.subDelay = Math.max(-60, Math.min(60, Math.round(((tv.subDelay || 0) + d) * 10) / 10)); act('subDelay', { v: tv.subDelay }); update() }
    function update() {
      const subs = tv.subs || [], audio = tv.audio || []
      const now = JSON.stringify([tv.playing, subs, audio, tv.subDelay, tv.subSize, open])
      if (now === was) return
      was = now
      if (!tv.playing) { body.replaceChildren(empty('Nothing is playing', 'Subtitles and languages show up here while something plays.')); return }
      if (subs.length !== count) load()
      const on = subs.some(t => t.selected)
      const kindOf = t => [t.title, t.forced && 'Only foreign parts', t.sdh && 'For the hard of hearing', t.external ? 'Found online' : 'In the video'].filter(Boolean).join(' · ')
      const list = el('div', { class: 'list' }, row('Off', '', !on, () => act('sub', { id: 0 })), subs.map(t => row(lang(t.lang) || 'Subtitles ' + t.id, kindOf(t), t.selected, () => act('sub', { id: t.id }))))
      let rest = []
      if (!all) list.append(el('div', { class: 'row' }, el('span', { class: 'spin' }), el('span', { class: 'm' }, 'Looking for more online')))
      else for (const g of all) {
        const l = g.items.filter(x => x.track === undefined || x.track === null), n = g.mine ? 3 : 0
        list.append(...l.slice(0, n).map(x => found(x, g.lang)))
        if (l.length > n) rest.push([g.lang, l.slice(n)])
      }
      const more = rest.reduce((n, g) => n + g[1].length, 0)
      if (all && !subs.length && !more && !all.some(g => g.mine)) list.append(el('div', { class: 'row' }, el('span', { class: 'm' }, 'None found for this one')))
      const out = [el('h2', { class: 'sec' }, 'Subtitles'), list]
      if (more) {
        out.push(el('button', { class: 'pill full', style: 'margin-top:12px', 'aria-expanded': String(open), click: () => { open = !open; update() } }, open ? 'Show fewer' : 'All languages (' + more + ' more)'))
        if (open) for (const [l, x] of rest) out.push(el('h2', { class: 'sec small' }, lang(l) || 'Unknown language'), el('div', { class: 'list' }, x.map(i => found(i, l))))
      }
      if (on) {
        const d = tv.subDelay || 0
        out.push(el('h2', { class: 'sec' }, 'Timing'), el('div', { class: 'timing' },
          ...[-.5, -.1].map(v => el('button', { 'aria-label': 'Earlier by ' + -v + ' seconds', click: () => shift(v) }, '−' + -v)),
          el('b', {}, d ? (d > 0 ? '+' : '−') + Math.abs(d).toFixed(1) + ' s' : 'In step'),
          ...[.1, .5].map(v => el('button', { 'aria-label': 'Later by ' + v + ' seconds', click: () => shift(v) }, '+' + v))),
          el('p', { class: 'note' }, 'Words show up too early? Tap +. Too late? Tap −.'),
          el('button', { class: 'pill full', click: () => { act('subOther'); toast('Trying other subtitles') } }, 'These don\'t fit, try others'),
          el('h2', { class: 'sec' }, 'Text size'), el('div', { class: 'chips', style: 'padding:0' }, [[80, 'Small'], [100, 'Normal'], [125, 'Large'], [150, 'Larger']].map(([v, n]) => el('button', { class: 'chip' + (tv.subSize === v ? ' on' : ''), 'aria-pressed': String(tv.subSize === v), click: () => { tv.subSize = v; act('subSize', { v }); update() } }, n))))
      }
      if (audio.length) out.push(el('h2', { class: 'sec' }, 'Spoken language'), el('div', { class: 'list' }, audio.map(t => row(lang(t.lang) || t.title || 'Track ' + t.id, lang(t.lang) && t.title, t.selected, () => act('audio', { id: t.id })))))
      body.replaceChildren(...out)
    }
    openSheet(el('div', { class: 'in' }, body))
    S = { draw, update }; update()
  })
}

// ---- the tv asks for text: it's typed here, and shows there as it goes
const typer = $('typer')
let T = null, skipType = 0, quietUntil = 0
function typing() {
  const f = online ? tv.typing : null
  if (T && online && (!f || f.id !== T.id)) shutTyper()
  if (R && R.type) R.type.hidden = !f || !!T
  if (!f) return
  if (T) { T.update(f); return }
  if (f.id === skipType || (document.activeElement && document.activeElement.tagName === 'INPUT' && document.activeElement.type !== 'range')) return
  // someone looking around on the phone isn't interrupted by the tv's search page
  if (f.kind === 'search' && (page !== 'remote' || Date.now() < quietUntil)) return
  openTyper(f)
}
function shutTyper() { if (!T) return; T.input.blur(); T = null; typer.hidden = true; typer.replaceChildren(); live() }
function leaveTyper() { if (!T) return; skipType = T.id; if (T.kind === 'search') quietUntil = Date.now() + 3e5; shutTyper() }
function openTyper(f) {
  const t = { id: f.id, kind: f.kind, edit: 0, want: null, busy: false, sent: 0 }
  const input = t.input = el('input', { type: f.secret ? 'password' : 'text', maxlength: f.max || 200, placeholder: f.placeholder || '', 'aria-label': f.title || 'Text for the TV', autocomplete: 'off', autocorrect: 'off', spellcheck: 'false', autocapitalize: f.kind === 'name' ? 'words' : 'off', enterkeyhint: f.kind === 'search' ? 'search' : 'done', value: f.text || '' })
  const done = el('button', { class: 'pill main full', click: () => enter() }, f.kind === 'search' ? 'Search' : 'Done')
  const say = el('p', { class: 'note', role: 'status' })
  const usual = f.secret ? 'It goes to the TV when you tap Done, over your home network and not encrypted.' : 'It shows on the TV as you type.'
  const can = () => { done.disabled = t.waiting || (!f.empty && !input.value.trim()) }
  // one message at a time, always the whole text: nothing arrives out of order
  const pump = async () => {
    if (t.busy) return
    t.busy = true
    while (t.want) { const w = t.want; t.want = null; try { await post('/api/do', { act: 'type', id: t.id, ...w }, 8000) } catch (e) { toast(e.message); t.waiting = false; can(); break } }
    t.busy = false; soon()
  }
  const enter = () => {
    if (done.disabled) return
    buzz(); t.want = { text: input.value, enter: true }; t.sent = Date.now(); pump()
    if (t.kind === 'search') { skipType = t.id; shutTyper() } else { t.waiting = true; can() }
  }
  input.addEventListener('input', () => { t.edit = Date.now(); t.waiting = false; can(); if (!f.secret) { t.want = { text: input.value, enter: !!(t.want && t.want.enter) }; pump() } })
  input.addEventListener('keydown', e => { if (e.key === 'Enter' && e.keyCode !== 229) { e.preventDefault(); enter() } })
  t.update = n => {
    // changed on the tv itself meanwhile
    if (!f.secret && !t.want && !t.busy && Date.now() - t.edit > 2500 && Date.now() - t.sent > 2500 && n.text !== input.value) input.value = n.text || ''
    if (t.waiting && !n.busy && Date.now() - t.sent > 2000) t.waiting = false
    say.textContent = n.status || usual; say.classList.toggle('bad', !!n.status && !n.busy && !n.ok); can()
  }
  typer.replaceChildren(el('div', { class: 'card2', role: 'dialog', 'aria-label': f.title || 'Type for the TV' }, el('div', { class: 'top' }, el('h1', {}, f.title || 'Type for the TV'), el('button', { class: 'round', 'aria-label': 'Close', click: leaveTyper }, icon('close'))), el('label', { class: 'field' }, input), say, done))
  typer.hidden = false; T = t; t.update(f); buzz(); live()
  input.focus(); input.setSelectionRange(input.value.length, input.value.length)
  // the app brings the keyboard up by itself (a page may only do that right after a tap)
  if (app && app.keyboard) app.keyboard()
  // just opened: the cursor may have gone elsewhere as the app came up
  for (const ms of [250, 700]) setTimeout(() => { if (T === t && document.activeElement !== input && !typer.contains(document.activeElement)) input.focus() }, ms)
}
let names
function lang(l) { if (!l) return ''; try { names = names || new Intl.DisplayNames(['en'], { type: 'language' }); const n = names.of(l); return n && n !== l ? n : l.toUpperCase() } catch { return l.toUpperCase() } }

/// what changes every second
let typingNow = true
function live() {
  const on = !!tv.playing, setup = $('setup')
  if (typingNow) { typingNow = false; try { typing() } finally { typingNow = true } }
  if (S && stack[stack.length - 1] === S.draw) S.update()
  if (setup) { if (tv.setup && !setup.firstChild) setup.append(setupBanner()); else if (!tv.setup) setup.replaceChildren() }
  mini.hidden = !key || !on || page === 'remote' || !sheet.hidden
  if (!mini.hidden) {
    if (mini.dataset.k !== tv.title + tv.sub) {
      mini.dataset.k = tv.title + tv.sub
      mini.replaceChildren(el('img', { alt: '', src: img(tv.art, 'w300') || '/icon.png' }), el('button', { class: 't', click: () => go('remote') }, el('b', {}, tv.title || ''), el('small', {}, tv.sub || 'On the TV')), el('button', { class: 'go', 'aria-label': 'Play or pause', click: () => act('toggle') }), el('i'))
    }
    mini.querySelector('.go').replaceChildren(icon(tv.paused ? 'play' : 'pause')); mini.querySelector('i').style.width = tv.duration ? 100 * tv.position / tv.duration + '%' : 0
  }
  if (page !== 'remote' || !R) return
  R.now.classList.toggle('playing', on); R.playing.hidden = !on;
  const u = on && img(tv.art, 'w780'); R.img.hidden = !u; if (u && R.img.getAttribute('src') !== u) R.img.src = u
  R.t.textContent = !online ? 'Can\'t reach the TV box' : on ? tv.title || 'Playing' : tv.setup ? 'Let\'s set up the TV' : 'Nothing playing'
  R.s.textContent = !online ? 'Is it on, and is this phone on the home Wi-Fi?' : tv.problem ? tv.problem : on ? (tv.buffering || tv.state !== 'playing' ? 'Loading…' : tv.sub || '') : tv.setup ? 'Use the buttons below and look at the TV.' : 'Pick something in Search, or move around the TV with the buttons.'
  if (!on) return
  R.play.replaceChildren(icon(tv.paused ? 'play' : 'pause')); R.next.disabled = !tv.next; R.next.style.opacity = tv.next ? 1 : .35
  if (Date.now() - R.drag > 2500) { const p = tv.duration ? 1000 * tv.position / tv.duration : 0; R.pos.value = p; R.pos.style.setProperty('--p', p / 10 + '%'); R.a.textContent = time(tv.position) }
  R.b.textContent = time(tv.duration)
  if (Date.now() - R.vdrag > 2500) { R.vol.value = (tv.volume || 0) * 10; R.vol.style.setProperty('--p', (tv.muted ? 0 : tv.volume || 0) + '%') }
  R.volBox.classList.toggle('off', !!tv.muted); R.quiet.hidden = !tv.muted
  R.mute.setAttribute('aria-label', tv.muted ? 'Turn the sound on' : 'Mute')
  if (R.mute.dataset.m !== String(tv.muted)) { R.mute.dataset.m = tv.muted; R.mute.replaceChildren(icon(tv.muted ? 'mute' : 'sound')) }
}

// ---- settings
function settings() {
  const adds = el('div', {}, spin()), lib = el('div', { class: 'list' })
  const input = el('input', { type: 'url', placeholder: 'Paste the add-on link', 'aria-label': 'Add-on link', autocomplete: 'off', autocapitalize: 'off', spellcheck: 'false' })
  const add = el('button', { class: 'pill main full', style: 'margin-top:12px', click: async () => {
    const url = input.value.trim(); if (!url) { input.focus(); return }
    add.disabled = true; add.replaceChildren(el('span', { class: 'spin' }), 'Connecting')
    try { const r = await call('addons.add', { url }); input.value = ''; toast(r.name + ' is connected'); load() } catch (e) { toast(e.message) }
    add.disabled = false; add.replaceChildren('Connect')
  } }, 'Connect')
  const load = async () => {
    try {
      const l = await call('addons.list')
      adds.replaceChildren(l.length ? el('div', { class: 'list' }, l.map(a => {
        let sure = false
        const b = el('button', { class: 'round', 'aria-label': 'Remove ' + a.name, click: async () => { if (!sure) { sure = true; b.style.color = 'var(--warn)'; toast('Tap again to remove ' + a.name); setTimeout(() => { sure = false; b.style.color = '' }, 4000); return } try { await call('addons.remove', { id: a.id }); load() } catch (e) { toast(e.message) } } }, icon('trash'))
        return el('div', { class: 'row' }, el('span', { class: 'm' }, el('b', {}, a.name), el('small', {}, a.lastError || a.resources.join(', '))), b)
      })) : el('p', { class: 'note', style: 'margin-top:0' }, 'None yet. Without one, the box plays what\'s in your Real-Debrid library.'))
    } catch (e) { adds.replaceChildren(el('p', { class: 'note' }, e.message)) }
    try {
      const [s, a] = await Promise.all([call('library.status'), call('setup.accounts')]), rd = (a.debrids || []).find(x => x.id === 'realdebrid')
      const line = (t, sub, right) => el('div', { class: 'row' }, el('span', { class: 'm' }, el('b', {}, t), el('small', {}, sub)), right)
      lib.replaceChildren(line('Real-Debrid', rd && rd.set ? 'Connected' : 'Not connected'), line('Movie database', a.tmdb && a.tmdb.set ? a.tmdb.refused ? 'The key was refused' : 'Connected' : 'Not connected'),
        line('Your library', s.scanning ? 'Looking for videos…' : s.matched + ' of ' + s.files + ' videos recognised', el('button', { class: 'pill', style: 'height:42px;padding:0 17px;font-size:14px', click: async e => { e.target.disabled = true; try { await call('library.scan'); toast('Library is up to date') } catch (x) { toast(x.message) } load() } }, 'Refresh')))
    } catch { }
  }
  view.replaceChildren(head('Settings'), el('div', { class: 'pad' }, el('h2', { class: 'sec', style: 'margin-top:0' }, 'Connected'), lib, el('h2', { class: 'sec' }, 'Stremio add-ons'), adds, el('p', { class: 'note' }, 'In Stremio, open an add-on, choose Share or Configure, and copy its link. Add-ons are made by others: use ones you trust, for things you\'re allowed to watch.'), el('div', { class: 'field' }, input), add,
    el('h2', { class: 'sec' }, 'This phone'), el('div', { class: 'list' }, el('button', { class: 'row', click: () => { key = ''; keys.set(null); pairPage() } }, el('span', { class: 'm' }, el('b', {}, 'Disconnect this phone'))))))
  load()
}

// ---- connecting
function pairPage() {
  clearTimeout(pollT); stack.length = 0; sheet.hidden = true; document.body.style.overflow = ''; tabs.hidden = true; mini.hidden = true
  const err = el('div', { class: 'err', role: 'alert' })
  const first = () => {
    const b = el('button', { class: 'pill main full', click: async () => { b.disabled = true; try { await post('/api/pair', {}); second() } catch (e) { err.textContent = e.message } b.disabled = false } }, 'Show the code on the TV')
    view.replaceChildren(el('div', { class: 'pair' }, el('img', { src: '/icon.png', alt: '' }), el('h1', {}, 'Your TV, from your phone'), el('p', {}, 'Search for something and it plays on the TV. Turn the TV on first: a code will show up on it.'), err, b))
  }
  const second = () => {
    err.textContent = ''
    const c = el('input', { class: 'code', inputmode: 'numeric', maxlength: 4, autocomplete: 'one-time-code', 'aria-label': 'Code on the TV', placeholder: '····', on: { async input() {
      c.value = c.value.replace(/\D/g, ''); if (c.value.length < 4) return
      c.disabled = true
      try { const r = await post('/api/pair', { code: c.value }); key = r.key; keys.set(key); c.blur(); go('home'); poll() } catch (e) { err.textContent = e.message; c.value = ''; c.disabled = false; c.focus() }
    } } })
    view.replaceChildren(el('div', { class: 'pair' }, el('h1', {}, 'Type the code from the TV'), el('p', {}, 'Four numbers, in the middle of the screen.'), c, err, el('button', { class: 'pill full', click: first }, 'Start again')))
    c.focus()
  }
  first()
}
if (key) { go('home'); poll() } else pairPage()
