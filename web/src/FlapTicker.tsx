import { useEffect, useState, type CSSProperties } from 'react'
import { KINDS, listOf, cityName, yearOf } from './data'

/** Real places and years from the catalogue, one after another on a flap board. */
const STOPS = KINDS.flatMap(listOf)
  .map((m) => `${(cityName(m.primary_location) || m.primary_location.country).replace(/,.*$/, '')} ${yearOf(m)}`.toUpperCase())
  .filter((s) => s.length <= 16)
  .sort(() => 0.5 - Math.random())
const WIDTH = Math.max(...STOPS.map((s) => s.length))
const FLAPS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'

export function FlapTicker() {
  const [n, setN] = useState(0)
  const [tick, setTick] = useState(99)
  const still = window.matchMedia('(prefers-reduced-motion: reduce)').matches

  useEffect(() => {
    if (still) return
    const every = setInterval(() => {
      setN((v) => (v + 1) % STOPS.length)
      setTick(0)
    }, 2800)
    return () => clearInterval(every)
  }, [still])

  useEffect(() => {
    if (tick > 30) return
    const t = setTimeout(() => setTick((v) => v + 1), 40)
    return () => clearTimeout(t)
  }, [tick])

  const pad = Math.floor((WIDTH - STOPS[n].length) / 2)
  const text = (' '.repeat(pad) + STOPS[n]).padEnd(WIDTH)
  return (
    <div className="ticker" aria-label={`Now departing: ${STOPS[n]}`} role="img" style={{ '--cells': WIDTH } as CSSProperties}>
      {[...text].map((c, i) => {
        const landed = tick >= i * 1.2 + 4
        const ch = landed || c === ' ' ? c : FLAPS[(tick * 7 + i * 13) % FLAPS.length]
        return (
          <span key={i} className={`ticker__cell${c === ' ' ? ' is-blank' : ''}`}>
            {ch}
          </span>
        )
      })}
    </div>
  )
}
