import { useEffect, useState, type CSSProperties, type ReactNode } from 'react'
import { CityMap } from './CityMap'
import { StillFilter } from './components'
import { films, ratioValue } from './data'
import { stillFor } from './stills'
import { FlapTicker } from './FlapTicker'
import { WorldDrift } from './WorldDrift'

/**
 * First-run welcome. One idea per screen, each one showing the thing it
 * describes: the daily moment, the map, the frame. Take a trip opens
 * today's moment, which arrives on a departure board.
 */

const MAP_DEMO = 'in-the-mood-for-love-hong-kong-2000'
// One film per ratio, narrowest first, from the films in the app.
const RATIO_FILMS = (() => {
  const seen = new Set<string>()
  return films
    .map((m) => ({ id: m.id, title: m.film.title, ratio: m.film.aspect_ratio, r: ratioValue(m.film.aspect_ratio), still: stillFor(m.id) }))
    .sort((a, b) => a.r - b.r || Number(!a.still) - Number(!b.still))
    .filter((f) => !seen.has(f.ratio) && seen.add(f.ratio))
})()
const stagger = (n: number) => ({ '--n': n }) as CSSProperties

type Step = {
  eyebrow: string
  title: ReactNode
  body: string
  visual?: ReactNode
  cta: string
}

const steps: Step[] = [
  {
    eyebrow: 'One a day',
    title: <>One moment.<br />One place.<br />One year.</>,
    body: 'Each day, Moments shows one moment from film, sport or music, and the place and year it happened. Everyone sees the same moment on the same day.',
    visual: <DayCounter />,
    cta: 'Next',
  },
  {
    eyebrow: 'Every moment has a place',
    title: <>Find where<br />it happens.</>,
    body: 'Each moment is shown on a map of the city where it happened, along with its coordinates.',
    visual: <CityMap momentId={MAP_DEMO} label="Hong Kong, 1962" />,
    cta: 'Next',
  },
  {
    eyebrow: 'See it as it was shot',
    title: <>The shape<br />of the frame.</>,
    body: 'Each film is shown in the shape it was shot in, from 1.66:1 for In the Mood for Love to 2.76:1 for Sinners.',
    visual: <RatioMorph />,
    cta: 'Next',
  },
  {
    eyebrow: 'Privacy',
    title: <>Nothing to<br />sign up for.</>,
    body: 'You don’t need an account, and nothing is tracked. Your passport is saved on this phone only.',
    visual: <Ticket />,
    cta: 'Take me there',
  },
]

export function Welcome({ onDone, start = -1 }: { onDone: () => void; start?: number }) {
  // -1 is the title card; 0.. are the steps.
  const [i, setI] = useState(Math.min(start, steps.length - 1))
  const next = () => (i < steps.length - 1 ? setI(i + 1) : onDone())

  if (i === -1) {
    return (
      <div className="welcome welcome--title" key="title">
        <WorldDrift />
        <div className="welcome__top">
          <h1 className="welcome__mark">
            <span className="welcome__mark-dot" aria-hidden="true" />
            Moments
          </h1>
          <span className="label">{todayLabel()}</span>
        </div>
        <div className="welcome__hero">
          <span className="label welcome__kicker">Now departing</span>
          <FlapTicker />
          <h2 className="welcome__headline">Film, sport and music, pinned to the place it happened.</h2>
          <p className="welcome__tagline">One moment a day. A short read, a map, and a guess.</p>
          <button type="button" className="pill pill--filled welcome__begin" onClick={next}>
            Take a trip
            <span aria-hidden="true">→</span>
          </button>
        </div>
      </div>
    )
  }

  const step = steps[i]
  return (
    <div className="welcome" key={i}>
      <div className="welcome__top">
        <span className="label">
          {String(i + 1).padStart(2, '0')} / {String(steps.length).padStart(2, '0')}
        </span>
        <button type="button" className="welcome__skip label" onClick={onDone}>
          Skip
        </button>
      </div>

      <div className="welcome__body">
        <span className="label label--red welcome__in" style={stagger(0)}>
          {step.eyebrow}
        </span>
        <h2 className="welcome__title welcome__in" style={stagger(1)}>
          {step.title}
        </h2>
        {step.visual && (
          <div className="welcome__visual welcome__in" style={stagger(2)}>
            {step.visual}
          </div>
        )}
        <p className="welcome__text welcome__in" style={stagger(3)}>
          {step.body}
        </p>
      </div>

      <div className="welcome__foot">
        <div className="welcome__ticks" aria-hidden="true">
          {steps.map((_, k) => (
            <span key={k} className={k <= i ? 'is-on' : undefined} />
          ))}
        </div>
        <button type="button" className={`pill${i === steps.length - 1 ? ' pill--filled' : ''}`} onClick={next}>
          {step.cta}
        </button>
      </div>
    </div>
  )
}

function todayLabel() {
  return new Date().toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' })
}

/** Today's date, and the dates around it, on a strip like a reel counter. */
function DayCounter() {
  const [days] = useState(() => {
    const today = new Date()
    return [-2, -1, 0, 1, 2].map((d) => {
      const x = new Date(today)
      x.setDate(today.getDate() + d)
      return { d, label: x.toLocaleDateString('en-US', { month: 'short', day: 'numeric' }) }
    })
  })
  return (
    <div className="daystrip" role="img" aria-label="A new moment every day">
      {days.map(({ d, label }) => (
        <div key={d} className={`daystrip__day${d === 0 ? ' is-today' : ''}`}>
          <span className="daystrip__date">{label}</span>
          <span className="daystrip__cell" />
          <span className="daystrip__tag">{d === 0 ? 'Today' : d < 0 ? 'Gone' : 'Soon'}</span>
        </div>
      ))}
    </div>
  )
}

/**
 * One frame cycling through films in the app, each at its own ratio,
 * letterboxed the way a projector would. Uses the stills where they're
 * available (the dev server for now) and the placeholder light otherwise.
 */
function RatioMorph() {
  const [k, setK] = useState(0)
  useEffect(() => {
    const t = setInterval(() => setK((v) => (v + 1) % RATIO_FILMS.length), 2200)
    return () => clearInterval(t)
  }, [])
  const film = RATIO_FILMS[k]
  const base = RATIO_FILMS[0].r
  const bar = (Math.max(0, 1 - base / film.r) / 2) * 100
  const clip = { clipPath: `inset(${bar}% 0 ${bar}% 0)` }
  return (
    <div
      className="ratiomorph"
      style={{ aspectRatio: String(base) }}
      role="img"
      aria-label={`${film.title} at ${film.ratio}, one of the films changing between aspect ratios`}
    >
      <StillFilter />
      <div className="ratiomorph__screen" style={clip} />
      {RATIO_FILMS.map((f, i) =>
        f.still ? (
          <img
            key={f.id}
            className={`ratiomorph__still${i === k ? ' is-on' : ''}`}
            src={f.still}
            alt=""
            style={clip}
            decoding="async"
          />
        ) : null,
      )}
      <span className="frame__ratio ratiomorph__label" style={{ bottom: `calc(${bar}% + 8px)` }}>
        {film.ratio} · {film.title}
      </span>
    </div>
  )
}

/** A cinema ticket stub for the privacy promise. */
function Ticket() {
  return (
    <div className="ticket" role="img" aria-label="Admit one. No account, no tracking.">
      <span className="ticket__admit">Admit one</span>
      <span className="ticket__terms">No account · No tracking</span>
      <span className="ticket__no">No. 000001</span>
    </div>
  )
}
