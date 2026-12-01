import { useEffect, useState, type CSSProperties } from 'react'

const FLAPS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
const TICK = 45

/** A split-flap board. Each cell spins through letters, then lands, left to right. */
export function DepartureBoard({
  city,
  year,
  kind,
  leaving,
  onSkip,
}: {
  city: string
  year: string
  kind: string
  leaving: boolean
  onSkip: () => void
}) {
  const [tick, setTick] = useState(0)
  useEffect(() => {
    const t = setInterval(() => setTick((v) => v + 1), TICK)
    return () => clearInterval(t)
  }, [])

  const rows = [
    { label: 'Now arriving', text: city.toUpperCase(), start: 6 },
    { label: 'Year', text: year, start: 12 },
  ]
  const width = Math.max(10, ...rows.map((r) => r.text.length))

  return (
    <button
      type="button"
      className={`board-arrive${leaving ? ' is-leaving' : ''}`}
      onClick={onSkip}
      tabIndex={leaving ? -1 : undefined}
      aria-label={`Arriving in ${city}, ${year}. Tap to skip.`}
      style={{ '--cells': width } as CSSProperties}
    >
      <span className="board-arrive__kind label">{kind}</span>
      {rows.map((r) => (
        <span key={r.label} className="board-arrive__row" aria-hidden="true">
          <span className="board-arrive__label label">{r.label}</span>
          <span className="board-arrive__cells">
            {Array.from({ length: width }, (_, i) => {
              const target = r.text[i] ?? ' '
              const landed = tick >= r.start + i * 1.4
              const spin = FLAPS[(tick * 7 + i * 13) % FLAPS.length]
              const ch = landed || target === ' ' ? target : tick < r.start - 4 ? ' ' : spin
              return (
                <span key={i} className={`flap${landed ? ' is-landed' : ''}`}>
                  {ch === ' ' ? ' ' : ch}
                </span>
              )
            })}
          </span>
        </span>
      ))}
      <span className="board-arrive__skip label">Tap to skip</span>
    </button>
  )
}

/** Text that types itself in when its screen is arriving, plain text otherwise. */
export function TypeIn({ text, from = 0 }: { text: string; from?: number }) {
  return (
    <span className="typein">
      <span className="sr-only">{text}</span>
      {[...text].map((c, i) => (
        <span key={i} aria-hidden="true" className="typein__c" style={{ '--i': i + from } as CSSProperties}>
          {c}
        </span>
      ))}
    </span>
  )
}
