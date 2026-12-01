import { useEffect, useState, useSyncExternalStore } from 'react'
import { AppHeader, TabBar } from './components'
import { KINDS, listOf, readPassport, titleOf, yearOf, type Moment } from './data'
import linksData from './links.json'
import { back, go } from './router'

/**
 * Save one: six well-known films from one year (or one kind of film in one
 * decade). Keep one; the rest go. The point is the rush of memories from
 * seeing them together, so posters are shown in their own colours.
 */

type Film = { id: number; t: string; y: number; g: number[]; p: string }
type Kept = { id: number; t: string; y: number; p: string; at: string }
type Round = { key: string; title: string; films: Film[] }

const FIRST = 1960
const LAST = new Date().getFullYear() - 1

const GENRES: { id: number; name: string }[] = [
  { id: 35, name: 'Comedy' },
  { id: 27, name: 'Horror' },
  { id: 878, name: 'Sci-fi' },
  { id: 16, name: 'Animation' },
  { id: 28, name: 'Action' },
  { id: 10749, name: 'Romance' },
  { id: 80, name: 'Crime' },
  { id: 10751, name: 'Family' },
  { id: 53, name: 'Thriller' },
  { id: 18, name: 'Drama' },
]

const poster = (p: string, size = 'w342') => `https://image.tmdb.org/t/p/${size}${p}`

// Films we have a moment for, by TMDB id.
const momentByTmdb = new Map<number, string>(
  Object.entries(linksData as Record<string, { tmdb?: number }>)
    .filter(([, l]) => l.tmdb)
    .map(([id, l]) => [l.tmdb as number, id]),
)

// The film list is large, so it loads only when Save one opens.
let films: Film[] | null = null
function useFilms(): Film[] | null {
  const [list, setList] = useState(films)
  useEffect(() => {
    if (films) return
    import('./saveone.json').then((m) => {
      films = m.default as Film[]
      setList(films)
    })
  }, [])
  return list
}

function pickSix(pool: Film[]): Film[] {
  const top = pool.slice(0, 18)
  for (let i = top.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1))
    ;[top[i], top[j]] = [top[j], top[i]]
  }
  return top.slice(0, 6)
}

function yearRound(all: Film[], y: number): Round {
  return { key: `y${y}`, title: String(y), films: pickSix(all.filter((f) => f.y === y)) }
}

// A film's place in its year's list (0 = most voted). The list is stored in that order.
const ranks = new WeakMap<Film, number>()
function rankOf(all: Film[], f: Film): number {
  if (!ranks.has(f)) all.forEach((x, i) => ranks.set(x, i > 0 && all[i - 1].y === x.y ? (ranks.get(all[i - 1]) ?? 0) + 1 : 0))
  return ranks.get(f) ?? 99
}

function genreRound(all: Film[], g: number, decade: number): Round {
  const name = GENRES.find((x) => x.id === g)?.name ?? ''
  // Most-voted first across the decade, so the best-known come up.
  const pool = all.filter((f) => f.g.includes(g) && f.y >= decade && f.y < decade + 10)
  const ranked = [...pool].sort((a, b) => rankOf(all, a) - rankOf(all, b))
  return { key: `g${g}-${decade}`, title: `${name}, ${decade}s`, films: pickSix(ranked.slice(0, 30)) }
}

// ── What you've kept, on this device ───────────────────────

const KEPT = 'moments.kept'
const CHANGED = 'moments:kept'
const readKept = (): Kept[] => {
  try {
    const v = JSON.parse(localStorage.getItem(KEPT) ?? '[]')
    return Array.isArray(v) ? v : []
  } catch {
    return []
  }
}
let keptCache = readKept()
const subscribeKept = (fn: () => void) => {
  const update = () => {
    keptCache = readKept()
    fn()
  }
  window.addEventListener(CHANGED, update)
  return () => window.removeEventListener(CHANGED, update)
}
const useKept = () => useSyncExternalStore(subscribeKept, () => keptCache)
function keep(f: Film) {
  const next = [{ id: f.id, t: f.t, y: f.y, p: f.p, at: new Date().toISOString() }, ...readKept().filter((k) => k.id !== f.id)]
  try {
    localStorage.setItem(KEPT, JSON.stringify(next.slice(0, 200)))
  } catch {
    // Private mode: kept until the page closes.
  }
  keptCache = next
  window.dispatchEvent(new Event(CHANGED))
}

// ── Screens ────────────────────────────────────────────────

type Mode = { by: 'year'; year: number } | { by: 'genre'; genre: number; decade: number }

const randomYear = () => FIRST + Math.floor(Math.random() * (LAST - FIRST + 1))

export function SaveOne() {
  const all = useFilms()
  const kept = useKept()
  const [mode, setMode] = useState<Mode | null>(null)

  return (
    <div className="screen">
      <AppHeader where="Save one" onBack={() => (mode ? setMode(null) : back('/today'))} />
      <main className="today saveone">
        {!all ? (
          <p className="saveone__loading label">Loading films…</p>
        ) : mode ? (
          <Play all={all} mode={mode} setMode={setMode} />
        ) : (
          <Start kept={kept} onStart={setMode} />
        )}
      </main>
      <TabBar active="today" stamps={Object.keys(readPassport()).length} />
    </div>
  )
}

function Start({ kept, onStart }: { kept: Kept[]; onStart: (m: Mode) => void }) {
  const [year, setYear] = useState(1994)
  const decade = () => 1960 + 10 * Math.floor(Math.random() * Math.floor((LAST - 1960) / 10 + 1))
  return (
    <>
      <h2 className="headline">Save one.</h2>
      <p className="saveone__lede">
        Six films from one year. You can keep one, and the rest go. Take your time; half the fun is remembering where you
        were when you saw them.
      </p>

      <section className="saveone__mode">
        <span className="label">By year</span>
        <div className="saveone__year">
          <button type="button" className="round-btn" aria-label="Earlier year" onClick={() => setYear((y) => Math.max(FIRST, y - 1))}>
            ←
          </button>
          <input
            className="saveone__yearnum"
            type="number"
            inputMode="numeric"
            min={FIRST}
            max={LAST}
            value={year}
            aria-label="Year"
            onChange={(e) => setYear(Math.min(LAST, Math.max(FIRST, Number(e.target.value) || FIRST)))}
          />
          <button type="button" className="round-btn" aria-label="Later year" onClick={() => setYear((y) => Math.min(LAST, y + 1))}>
            →
          </button>
        </div>
        <div className="pill-row">
          <button type="button" className="pill pill--filled" onClick={() => onStart({ by: 'year', year })}>
            Start in {year}
          </button>
          <button type="button" className="pill" onClick={() => onStart({ by: 'year', year: randomYear() })}>
            Surprise me
          </button>
        </div>
      </section>

      <section className="saveone__mode">
        <span className="label">By kind of film</span>
        <div className="chips saveone__genres">
          {GENRES.map((g) => (
            <button key={g.id} type="button" className="chip" onClick={() => onStart({ by: 'genre', genre: g.id, decade: decade() })}>
              {g.name}
            </button>
          ))}
        </div>
      </section>

      {kept.length > 0 && (
        <section className="saveone__shelf">
          <span className="label">Your shelf · {kept.length}</span>
          <ul className="shelf">
            {kept.map((k) => (
              <li key={k.id}>
                <a href={`https://letterboxd.com/tmdb/${k.id}/`} target="_blank" rel="noreferrer" className="shelf__item">
                  <img src={poster(k.p, 'w185')} alt={`${k.t} (${k.y})`} loading="lazy" />
                </a>
              </li>
            ))}
          </ul>
          <p className="saveone__note">Saved on this device only. Tap a poster to open it on Letterboxd.</p>
        </section>
      )}

      <p className="saveone__credit">Posters and film data from TMDB.</p>
    </>
  )
}

/** Moments of ours from the same year, as a nudge back into the app. */
function alsoThen(y: number): Moment | undefined {
  return KINDS.flatMap(listOf).find((m) => yearOf(m) === y)
}

function Play({ all, mode, setMode }: { all: Film[]; mode: Mode; setMode: (m: Mode) => void }) {
  const make = () =>
    mode.by === 'year' ? yearRound(all, mode.year) : genreRound(all, mode.genre, mode.decade)
  const [round, setRound] = useState<Round>(make)
  const [chosen, setChosen] = useState<Film | null>(null)
  const [count, setCount] = useState(1)
  const modeKey = mode.by === 'year' ? `y${mode.year}` : `g${mode.genre}-${mode.decade}`

  // A new round whenever the year or decade changes.
  const [shownKey, setShownKey] = useState(modeKey)
  if (shownKey !== modeKey) {
    setShownKey(modeKey)
    setRound(make())
    setChosen(null)
    setCount((c) => c + 1)
  }

  const pick = (f: Film) => {
    if (chosen) return
    setChosen(f)
    keep(f)
  }

  const next = () => {
    if (mode.by === 'year') setMode({ ...mode, year: mode.year >= LAST ? FIRST : mode.year + 1 })
    else setMode({ ...mode, decade: mode.decade + 10 > LAST ? 1960 : mode.decade + 10 })
  }
  const prev = () => {
    if (mode.by === 'year') setMode({ ...mode, year: Math.max(FIRST, mode.year - 1) })
    else setMode({ ...mode, decade: Math.max(1960, mode.decade - 10) })
  }
  const again = () => {
    setRound(make())
    setChosen(null)
  }

  const year = mode.by === 'year' ? mode.year : null
  const ours = year ? alsoThen(year) : undefined
  const moment = chosen ? momentByTmdb.get(chosen.id) : undefined

  return (
    <>
      <div className="today__eyebrow">
        <span className="label">Round {count}</span>
        <span className="label label--red">{chosen ? 'Saved' : 'Pick one'}</span>
      </div>
      <h2 className="saveone__title">{round.title}</h2>

      <ul className={`posters${chosen ? ' is-chosen' : ''}`}>
        {round.films.map((f) => (
          <li key={f.id}>
            <button
              type="button"
              className={`poster${chosen?.id === f.id ? ' is-kept' : ''}`}
              onClick={() => pick(f)}
              disabled={!!chosen}
              aria-label={`Save ${f.t} (${f.y})`}
            >
              <img src={poster(f.p)} alt="" />
              <span className="poster__name">
                {f.t}
                {mode.by === 'genre' && <span className="poster__year"> · {f.y}</span>}
              </span>
              {chosen?.id === f.id && <span className="poster__stamp">Saved</span>}
            </button>
          </li>
        ))}
      </ul>

      {chosen && (
        <div className="saveone__after">
          <p className="saveone__line">
            You saved <strong>{chosen.t}</strong>. It’s on your shelf.
          </p>
          {moment && (
            <button type="button" className="textlink" onClick={() => go(`/today/m/${moment}`)}>
              There’s a moment for {chosen.t} →
            </button>
          )}
        </div>
      )}

      <div className="pill-row">
        <button type="button" className="pill" onClick={prev}>
          ← {mode.by === 'year' ? 'Year before' : 'Decade before'}
        </button>
        <button type="button" className="pill pill--filled" onClick={next}>
          {mode.by === 'year' ? 'Next year' : 'Next decade'} →
        </button>
      </div>
      {!chosen && (
        <button type="button" className="textlink saveone__again" onClick={again}>
          Show me six others
        </button>
      )}
      {chosen && (
        <button type="button" className="textlink saveone__again" onClick={again}>
          Six more from {round.title}
        </button>
      )}

      {ours && (
        <button type="button" className="onthisday" onClick={() => go(`/today/m/${ours.id}`)}>
          <span className="label label--red">Also in {year}</span>
          <span className="onthisday__title">{titleOf(ours)}</span>
        </button>
      )}

      <p className="saveone__credit">Posters and film data from TMDB.</p>
    </>
  )
}
