import world from './world.json'
import { cityName, schedule } from './data'

/**
 * The welcome backdrop: a dotted world drifting past, with a flight path
 * through every moment's city in rotation order and a traveller moving along
 * it. Each city is labelled with the year it's set, so it reads as a trip
 * through places and time.
 */

const project = ([lat, lon]: [number, number]) =>
  [(lon + 180) / world.step, (world.north - lat) / world.step] as const

const stops = schedule.map((m) => {
  const [x, y] = project(m.primary_location.coordinates)
  return { id: m.id, x, y, label: `${cityName(m.primary_location) || m.primary_location.country} ${m.year_set}` }
})

// Labels are placed so they never overlap each other or another city's pin.
// Each one tries four spots around its pin; if none is free (Europe is
// crowded), the pin stays and the label is left out.
const CHAR = 0.92 // width of one label character in map units, with its tracking
const TEXT_H = 1.3
type Box = { x0: number; y0: number; x1: number; y1: number }
const hit = (a: Box, b: Box) => a.x0 < b.x1 && b.x0 < a.x1 && a.y0 < b.y1 && b.y0 < a.y1
const taken: Box[] = stops.map((s) => ({ x0: s.x - 1.7, y0: s.y - 1.7, x1: s.x + 1.7, y1: s.y + 1.7 }))
const labels = new Map<string, { x: number; y: number; end: boolean }>()
for (const s of stops) {
  const w = s.label.length * CHAR
  const spots = [
    { x: s.x + 1.9, y: s.y - 1.1, end: false },
    { x: s.x + 1.9, y: s.y + 2.3, end: false },
    { x: s.x - 1.9, y: s.y - 1.1, end: true },
    { x: s.x - 1.9, y: s.y + 2.3, end: true },
  ]
  for (const p of spots) {
    const x0 = p.end ? p.x - w : p.x
    const box = { x0: x0 - 0.3, y0: p.y - TEXT_H, x1: x0 + w + 0.3, y1: p.y + 0.3 }
    // The pin's own circle is allowed; everything else must be clear.
    const own = taken[stops.indexOf(s)]
    if (taken.some((b) => b !== own && hit(box, b))) continue
    taken.push(box)
    labels.set(s.id, p)
    break
  }
}

// Gentle arcs between stops, lifted like flight paths, closing the loop.
const route = stops
  .map((s, i) => {
    const n = stops[(i + 1) % stops.length]
    const mx = (s.x + n.x) / 2
    const my = (s.y + n.y) / 2 - Math.min(14, Math.abs(n.x - s.x) * 0.22 + 3)
    return `${i === 0 ? `M${s.x} ${s.y}` : ''}Q${mx.toFixed(1)} ${my.toFixed(1)} ${n.x} ${n.y}`
  })
  .join('')

function WorldSheet({ traveller }: { traveller: boolean }) {
  return (
    <svg className="drift__sheet" viewBox={`0 0 ${world.cols} ${world.rows}`} aria-hidden="true">
      <path className="drift__land" d={world.dots} />
      <path className="drift__route" d={route} />
      {stops.map((s) => (
        <g key={s.id} transform={`translate(${s.x} ${s.y})`}>
          <circle className="drift__ring" r="1.6" />
          <circle className="drift__pin" r="0.55" />
        </g>
      ))}
      {stops.map((s) => {
        const l = labels.get(s.id)
        return (
          l && (
            <text key={s.id} className="drift__label" x={l.x} y={l.y} textAnchor={l.end ? 'end' : 'start'}>
              {s.label}
            </text>
          )
        )
      })}
      {traveller && (
        <circle className="drift__traveller" r="0.7">
          <animateMotion dur="36s" repeatCount="indefinite" path={route} rotate="auto" />
        </circle>
      )}
    </svg>
  )
}

export function WorldDrift() {
  return (
    <div className="drift" aria-hidden="true">
      <div className="drift__strip">
        <WorldSheet traveller />
        <WorldSheet traveller={false} />
      </div>
    </div>
  )
}
