import { useEffect, useMemo, useState, type CSSProperties, type ReactNode } from 'react'
import { ratioValue, type SportMoment } from './data'
import { go, type Tab } from './router'
import { toggleSaved, useSaved } from './saved'
import { THEME } from './theme'

export function AppHeader({ where, onBack, trailing }: { where: string; onBack?: () => void; trailing?: ReactNode }) {
  return (
    <header className="app-header">
      <div className="app-header__lead">
        {onBack && (
          <button type="button" className="round-btn round-btn--sm" onClick={onBack} aria-label="Back">
            <svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true">
              <path d="M10 3 5 8l5 5" fill="none" stroke="currentColor" strokeWidth="1.8" />
            </svg>
          </button>
        )}
        <div>
          <h1 className="wordmark">MOMENTS</h1>
          <div className="app-header__where">{where}</div>
        </div>
      </div>
      {trailing ?? <ThemeToggle />}
    </header>
  )
}

function isDark() {
  return document.documentElement.dataset.theme !== 'light'
}

function ThemeToggle() {
  const [dark, setDark] = useState(isDark)
  const toggle = () => {
    const next = dark ? 'light' : 'dark'
    document.documentElement.dataset.theme = next
    try {
      localStorage.setItem(THEME, next)
    } catch {
      // Private mode: the choice lasts until the page closes.
    }
    setDark(!dark)
  }
  return (
    <button
      type="button"
      className="round-btn round-btn--sm theme-btn"
      onClick={toggle}
      aria-label={dark ? 'Switch to light mode' : 'Switch to dark mode'}
    >
      <svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true">
        <circle cx="8" cy="8" r="6" fill="none" stroke="currentColor" strokeWidth="1.5" />
        <path d="M8 2a6 6 0 0 1 0 12z" fill="currentColor" />
      </svg>
    </button>
  )
}

type Develop = 'hold' | 'run' | undefined

export function FilmFrame({
  aspect,
  still,
  focus = '50% 50%',
  alt,
  develop,
  credit = 'Image from TMDB',
  showRatio = true,
}: {
  aspect: string
  /** The line under the image: who it's from. */
  credit?: ReactNode
  /** Film frames show their aspect ratio; photos don't need to. */
  showRatio?: boolean
  still?: string
  /** Where the still is anchored in the frame, as CSS object-position. */
  focus?: string
  alt?: string
  /** During an arrival: 'hold' keeps the frame dark, 'run' develops it from ASCII. */
  develop?: Develop
}) {
  // Tap the still to compare the filtered look with the original.
  const [raw, setRaw] = useState(false)
  const shape = { aspectRatio: String(ratioValue(aspect)) }
  if (!still) {
    return (
      <div className="frame">
        <div className="frame__image" style={shape} role="img" aria-label={`Frame placeholder at ${aspect}`}>
          <span className="frame__ratio">{aspect}</span>
        </div>
      </div>
    )
  }
  return (
    <div className="frame">
      <StillFilter />
      <button
        type="button"
        className={`frame__image frame__image--still${raw ? ' is-raw' : ''}`}
        style={shape}
        onClick={() => setRaw(!raw)}
        aria-pressed={raw}
        aria-label={raw ? 'Show the filtered still' : 'Show the original still'}
      >
        <img
          src={still}
          alt={alt ?? ''}
          decoding="async"
          className={develop ? `is-${develop}` : undefined}
          style={{ objectPosition: focus, transformOrigin: focus }}
        />
        {develop && <AsciiDevelop src={still} ratio={ratioValue(aspect)} run={develop === 'run'} />}
        {(showRatio || raw) && <span className="frame__ratio">{raw ? 'Original' : aspect}</span>}
      </button>
      <div className="frame__foot">
        <span className="frame__credit">{credit}</span>
        <button type="button" className="frame__toggle" onClick={() => setRaw(!raw)} aria-pressed={raw}>
          <svg viewBox="0 0 16 16" width="13" height="13" aria-hidden="true">
            <circle cx="8" cy="8" r="6" fill="none" stroke="currentColor" strokeWidth="1.5" />
            <path d="M8 2a6 6 0 0 1 0 12z" fill="currentColor" />
          </svg>
          {raw ? 'Moments colours' : 'Original colours'}
        </button>
      </div>
    </div>
  )
}

// Dark to light. Drawn light on dark, so a bright pixel gets a dense character.
const RAMP = ' .:-=+*#%@'
// Coarse to fine, then the photo fades in over the finest pass.
const PASSES = [{ cols: 20, at: 0 }, { cols: 40, at: 260 }, { cols: 80, at: 520 }]

/** The still drawn as text in our mono font, sharpening over three passes. */
function AsciiDevelop({ src, ratio, run }: { src: string; ratio: number; run: boolean }) {
  const [img, setImg] = useState<HTMLImageElement | null>(null)
  const [pass, setPass] = useState(-1)

  useEffect(() => {
    const i = new Image()
    i.onload = () => setImg(i)
    i.src = src
  }, [src])

  useEffect(() => {
    if (!run || !img) return
    const timers = PASSES.map((p, k) => setTimeout(() => setPass(k), p.at))
    return () => timers.forEach(clearTimeout)
  }, [run, img])

  const text = useMemo(() => (img && pass >= 0 ? toAscii(img, PASSES[pass].cols, ratio) : ''), [img, pass, ratio])
  if (!text) return null
  return (
    <pre className="ascii" style={{ '--cols': PASSES[pass].cols } as CSSProperties} aria-hidden="true">
      {text}
    </pre>
  )
}

function toAscii(img: HTMLImageElement, cols: number, ratio: number) {
  // A mono character is about 0.6 wide for 1 tall, so fewer rows than columns.
  const rows = Math.max(1, Math.round((cols * 0.6) / ratio))
  const c = document.createElement('canvas')
  c.width = cols
  c.height = rows
  const ctx = c.getContext('2d', { willReadFrequently: true })
  if (!ctx) return ''
  // Crop like object-fit: cover.
  const src = img.width / img.height
  const sw = src > ratio ? img.height * ratio : img.width
  const sh = src > ratio ? img.height : img.width / ratio
  ctx.drawImage(img, (img.width - sw) / 2, (img.height - sh) / 2, sw, sh, 0, 0, cols, rows)
  const px = ctx.getImageData(0, 0, cols, rows).data
  let out = ''
  for (let y = 0; y < rows; y++) {
    for (let x = 0; x < cols; x++) {
      const k = (y * cols + x) * 4
      const l = (0.2126 * px[k] + 0.7152 * px[k + 1] + 0.0722 * px[k + 2]) / 255
      out += RAMP[Math.min(RAMP.length - 1, Math.floor(l * RAMP.length))]
    }
    out += '\n'
  }
  return out
}

/**
 * The house look for stills: greyscale mapped onto three of our own colours
 * (near-black, the frame red, paper), so every film reads as part of one set.
 */
export function StillFilter() {
  return (
    <svg width="0" height="0" style={{ position: 'absolute' }} aria-hidden="true">
      <filter id="still-tone" colorInterpolationFilters="sRGB">
        <feColorMatrix type="saturate" values="0" />
        <feComponentTransfer>
          <feFuncR type="table" tableValues="0.06 0.56 0.94" />
          <feFuncG type="table" tableValues="0.05 0.24 0.92" />
          <feFuncB type="table" tableValues="0.04 0.19 0.85" />
        </feComponentTransfer>
      </filter>
    </svg>
  )
}

/** The sport counterpart of the film frame: a stadium board, letters flipping in. */
export function Scoreboard({ board, kind = 'sport' }: { board: SportMoment['event']['board']; kind?: 'sport' | 'music' }) {
  return (
    <div className="frame">
      <div className={`board board--${kind}`} role="img" aria-label={`${board.top}: ${board.score}. ${board.bottom}`}>
        <span className="board__top" aria-hidden="true">
          {board.top}
        </span>
        <span className="board__score" aria-hidden="true" style={{ '--len': board.score.length } as CSSProperties}>
          {[...board.score].map((c, i) => (
            <span key={i} className="board__cell" style={{ animationDelay: `${200 + i * 70}ms` }}>
              {c === ' ' ? ' ' : c}
            </span>
          ))}
        </span>
        <span className="board__bottom" aria-hidden="true">
          {board.bottom}
        </span>
      </div>
    </div>
  )
}

export function Fields({ rows }: { rows: { label: string; value: string; title?: boolean }[] }) {
  return (
    <dl className="fields">
      {rows.map((r) => (
        <div key={r.label} className={r.title ? 'field field--title' : 'field'}>
          <dt>{r.label}</dt>
          <dd>{r.value}</dd>
        </div>
      ))}
    </dl>
  )
}

const TABS: { tab: Tab; label: string }[] = [
  { tab: 'today', label: 'Today' },
  { tab: 'map', label: 'Map' },
  { tab: 'passport', label: 'Passport' },
]

export function TabBar({ active, stamps = 0 }: { active: Tab; stamps?: number }) {
  return (
    <nav className="tabbar" aria-label="Main">
      {TABS.map(({ tab, label }) => (
        <button
          key={tab}
          type="button"
          className="tab"
          aria-current={active === tab ? 'page' : undefined}
          onClick={() => go(`/${tab}`)}
        >
          <span className={`tab__dot tab__dot--${tab}`} aria-hidden="true">
            {tab === 'passport' && stamps > 0 ? stamps : null}
          </span>
          {label}
        </button>
      ))}
    </nav>
  )
}

/** The heart: saves a moment to the Saved list in the passport. */
export function SaveButton({ id, title }: { id: string; title: string }) {
  const saved = useSaved().includes(id)
  return (
    <button
      type="button"
      className={`round-btn save-btn${saved ? ' is-saved' : ''}`}
      onClick={() => toggleSaved(id)}
      aria-pressed={saved}
      aria-label={saved ? `Remove ${title} from Saved` : `Save ${title}`}
    >
      <svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true">
        <path d="M12 20.5s-7.5-4.6-7.5-10.2A4.3 4.3 0 0 1 12 7.6a4.3 4.3 0 0 1 7.5 2.7c0 5.6-7.5 10.2-7.5 10.2z" />
      </svg>
    </button>
  )
}
