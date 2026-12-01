import { useCallback, useEffect, useLayoutEffect, useRef, useState, type PointerEvent as RPointerEvent } from 'react'
import world from './world.json'
import { AppHeader, TabBar } from './components'
import { cityName, dayPick, kindLabel, readPassport, schedule, titleOf, yearOf, type Kind, type Moment } from './data'
import { go } from './router'

/**
 * The world map: every moment as a pin on the dotted world from the welcome.
 * Drag to pan, pinch or scroll to zoom, tap a pin (or a card below) to pick a
 * moment, then open it. Drawn by us from Natural Earth, so no map service and
 * no key.
 */

const WW = world.cols // world width in map units (2° each)
const WH = world.rows
const toMap = ([lat, lon]: [number, number]) => ({ x: (lon + 180) / world.step, y: (world.north - lat) / world.step })
const toGeo = (x: number, y: number) => ({ lat: world.north - y * world.step, lon: x * world.step - 180 })

const pins = schedule.map((m) => ({ m, ...toMap(m.primary_location.coordinates) }))
type Pin = (typeof pins)[number]

/** Pins closer than this many screen pixels are drawn as one numbered marker. */
const MERGE_PX = 36

type Group = { x: number; y: number; items: Pin[] }

/** Merge pins that would overlap at this zoom. Recomputed as you zoom, so they split apart when there's room. */
function groupPins(list: Pin[], u: number): Group[] {
  const groups: Group[] = []
  for (const p of list) {
    const g = groups.find((g) => Math.hypot(g.x - p.x, g.y - p.y) / u < MERGE_PX)
    if (!g) {
      groups.push({ x: p.x, y: p.y, items: [p] })
      continue
    }
    g.items.push(p)
    g.x = g.items.reduce((a, q) => a + q.x, 0) / g.items.length
    g.y = g.items.reduce((a, q) => a + q.y, 0) / g.items.length
  }
  return groups
}

/** The closest two pins in a group, in map units. */
function nearest(items: Pin[]): number {
  let d = Infinity
  for (let i = 0; i < items.length; i++)
    for (let j = i + 1; j < items.length; j++) d = Math.min(d, Math.hypot(items[i].x - items[j].x, items[i].y - items[j].y))
  return d
}

/** Labels run right from each pin. Drop any that would overlap one already placed; the picked pin's label goes first. */
function pickLabels(groups: Group[], u: number, selected: string | null): Set<Group> {
  const chars = (g: Group) =>
    g.items.length > 1
      ? [...new Set(g.items.map((p) => placeName(p.m)))].join(' / ').length + 4
      : `${placeName(g.items[0].m)} ${yearOf(g.items[0].m)}`.length
  const has = (g: Group) => Number(g.items.some((p) => p.m.id === selected))
  const placed: { x0: number; x1: number; y0: number; y1: number }[] = []
  const keep = new Set<Group>()
  for (const g of [...groups].sort((a, b) => has(b) - has(a))) {
    const box = { x0: g.x / u - 8, x1: g.x / u + 14 + chars(g) * 7.5, y0: g.y / u - 10, y1: g.y / u + 8 }
    if (placed.some((b) => box.x0 < b.x1 && box.x1 > b.x0 && box.y0 < b.y1 && box.y1 > b.y0)) continue
    placed.push(box)
    keep.add(g)
  }
  return keep
}

const placeName = (m: Moment) => cityName(m.primary_location) || m.primary_location.country

/** Where the map is looking: centre in map units, and map units per screen pixel. */
type View = { cx: number; cy: number; u: number }
type Size = { w: number; h: number }

const MIN_U = 0.035 // most zoomed in: a 2° dot is about 11px

function maxU({ w, h }: Size) {
  // Most zoomed out: the world just covers the frame.
  return Math.min(WW / w, WH / h)
}

function clamp(v: View, size: Size): View {
  const u = Math.min(maxU(size), Math.max(MIN_U, v.u))
  const hw = (size.w * u) / 2
  const hh = (size.h * u) / 2
  return {
    u,
    cx: Math.min(WW - hw, Math.max(hw, v.cx)),
    cy: Math.min(WH - hh, Math.max(hh, v.cy)),
  }
}

type Filter = 'all' | Kind

export function Explore({ focus }: { focus?: string }) {
  const [filter, setFilter] = useState<Filter>('all')
  const [selected, setSelected] = useState<string | null>(focus ?? null)
  // Moments in the same place (too close to split even fully zoomed in): the tray shows just these.
  const [place, setPlace] = useState<string[] | null>(null)
  const [size, setSize] = useState<Size | null>(null)
  const [view, setView] = useState<View | null>(null)

  const frame = useRef<HTMLDivElement>(null)
  const tray = useRef<HTMLDivElement>(null)
  const viewRef = useRef(view)
  const sizeRef = useRef(size)
  const anim = useRef(0)
  useLayoutEffect(() => {
    viewRef.current = view
    sizeRef.current = size
  })

  const shown = pins.filter((p) => filter === 'all' || p.m.kind === filter)

  // Measure the frame; the first measure sets the opening view.
  useLayoutEffect(() => {
    const el = frame.current
    if (!el) return
    const ro = new ResizeObserver(([entry]) => {
      const s = { w: entry.contentRect.width, h: entry.contentRect.height }
      if (s.w < 1 || s.h < 1) return
      setSize(s)
      setView((v) => {
        if (v) return clamp(v, s)
        // Open on the moment asked for, else today's.
        const target = pins.find((p) => p.m.id === focus) ?? dayPick(pins, new Date())
        return clamp({ cx: target.x, cy: target.y, u: focus ? 0.08 : maxU(s) }, s)
      })
    })
    ro.observe(el)
    return () => ro.disconnect()
  }, [focus])

  const setClamped = useCallback((v: View) => {
    const s = sizeRef.current
    if (s) setView(clamp(v, s))
  }, [])

  // Glide to a point. Instant when motion is reduced.
  const flyTo = useCallback(
    (to: Partial<View>) => {
      const from = viewRef.current
      if (!from) return
      const target = { ...from, ...to }
      cancelAnimationFrame(anim.current)
      if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return setClamped(target)
      const t0 = performance.now()
      const step = (t: number) => {
        const k = Math.min(1, (t - t0) / 650)
        const e = 1 - (1 - k) ** 3
        setClamped({
          cx: from.cx + (target.cx - from.cx) * e,
          cy: from.cy + (target.cy - from.cy) * e,
          u: from.u * (target.u / from.u) ** e,
        })
        if (k < 1) anim.current = requestAnimationFrame(step)
      }
      anim.current = requestAnimationFrame(step)
    },
    [setClamped],
  )

  const zoomAt = useCallback(
    (factor: number, px?: number, py?: number) => {
      const v = viewRef.current
      const s = sizeRef.current
      if (!v || !s) return
      const ox = (px ?? s.w / 2) - s.w / 2
      const oy = (py ?? s.h / 2) - s.h / 2
      const u = Math.min(maxU(s), Math.max(MIN_U, v.u * factor))
      // Keep the point under the cursor where it is.
      setClamped({ u, cx: v.cx + ox * (v.u - u), cy: v.cy + oy * (v.u - u) })
    },
    [setClamped],
  )

  // Scroll-wheel and trackpad zoom (needs a non-passive listener).
  useEffect(() => {
    const el = frame.current
    if (!el) return
    const onWheel = (e: WheelEvent) => {
      e.preventDefault()
      cancelAnimationFrame(anim.current)
      const r = el.getBoundingClientRect()
      zoomAt(Math.exp(e.deltaY * 0.0022), e.clientX - r.left, e.clientY - r.top)
    }
    el.addEventListener('wheel', onWheel, { passive: false })
    return () => el.removeEventListener('wheel', onWheel)
  }, [zoomAt])

  // ── Drag, pinch, tap ───────────────────────────────────
  const touches = useRef(new Map<number, { x: number; y: number }>())
  const gesture = useRef<{ view: View; mid: { x: number; y: number }; dist: number; moved: boolean } | null>(null)

  const local = (e: RPointerEvent) => {
    const r = frame.current!.getBoundingClientRect()
    return { x: e.clientX - r.left, y: e.clientY - r.top }
  }
  const startGesture = () => {
    const pts = [...touches.current.values()]
    const mid = { x: pts.reduce((a, p) => a + p.x, 0) / pts.length, y: pts.reduce((a, p) => a + p.y, 0) / pts.length }
    const dist = pts.length > 1 ? Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y) : 0
    gesture.current = { view: viewRef.current!, mid, dist, moved: gesture.current?.moved ?? false }
  }

  const onDown = (e: RPointerEvent) => {
    if (!viewRef.current) return
    cancelAnimationFrame(anim.current)
    e.currentTarget.setPointerCapture(e.pointerId)
    if (touches.current.size === 0) gesture.current = null
    touches.current.set(e.pointerId, local(e))
    startGesture()
  }
  const onMove = (e: RPointerEvent) => {
    const g = gesture.current
    const s = sizeRef.current
    if (!g || !s || !touches.current.has(e.pointerId)) return
    touches.current.set(e.pointerId, local(e))
    const pts = [...touches.current.values()]
    const mid = { x: pts.reduce((a, p) => a + p.x, 0) / pts.length, y: pts.reduce((a, p) => a + p.y, 0) / pts.length }
    const dist = pts.length > 1 ? Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y) : 0
    if (Math.hypot(mid.x - g.mid.x, mid.y - g.mid.y) > 6 || pts.length > 1) g.moved = true
    if (!g.moved) return
    const u = Math.min(maxU(s), Math.max(MIN_U, g.dist && dist ? g.view.u * (g.dist / dist) : g.view.u))
    // The map point that was under the starting midpoint stays under the fingers.
    const wx = g.view.cx + (g.mid.x - s.w / 2) * g.view.u
    const wy = g.view.cy + (g.mid.y - s.h / 2) * g.view.u
    setClamped({ u, cx: wx - (mid.x - s.w / 2) * u, cy: wy - (mid.y - s.h / 2) * u })
  }
  const onUp = (e: RPointerEvent) => {
    const g = gesture.current
    const p = local(e)
    touches.current.delete(e.pointerId)
    if (touches.current.size > 0) return startGesture()
    if (!g || g.moved) return
    const v = viewRef.current
    const s = sizeRef.current
    if (!v || !s) return
    // A tap: pick the nearest pin within a finger's reach, or clear.
    const wx = v.cx + (p.x - s.w / 2) * v.u
    const wy = v.cy + (p.y - s.h / 2) * v.u
    let best: { g: Group; d: number } | null = null
    for (const g of groupPins(shown, v.u)) {
      const d = Math.hypot(g.x - wx, g.y - wy) / v.u
      if (d < 26 && (!best || d < best.d)) best = { g, d }
    }
    if (!best) {
      setSelected(null)
      setPlace(null)
      return
    }
    const hit = best.g
    if (hit.items.length === 1) {
      setSelected(hit.items[0].m.id)
      return
    }
    const gap = nearest(hit.items)
    if (gap / MIN_U < MERGE_PX) {
      // Same place, e.g. two London moments: list them in the tray.
      setPlace(hit.items.map((p) => p.m.id))
      setSelected(hit.items[0].m.id)
      flyTo({ cx: hit.x, cy: hit.y, u: Math.min(v.u, 0.12) })
    } else {
      // Close but separate places: zoom in until they split.
      flyTo({ cx: hit.x, cy: hit.y, u: Math.max(MIN_U, gap / (MERGE_PX * 1.6)) })
    }
  }

  // Keep the picked card in view in the tray.
  useEffect(() => {
    const el = tray.current?.querySelector<HTMLElement>(`[data-id="${selected}"]`)
    const t = tray.current
    if (!el || !t) return
    t.scrollTo({ left: el.offsetLeft - (t.clientWidth - el.clientWidth) / 2, behavior: 'smooth' })
  }, [selected, filter])

  const pick = (p: Pin) => {
    setSelected(p.m.id)
    const v = viewRef.current
    // Close enough that it stands apart from its neighbours.
    const others = shown.filter((q) => q !== p).map((q) => Math.hypot(q.x - p.x, q.y - p.y))
    const gap = Math.min(...others.filter((d) => d / MIN_U >= MERGE_PX))
    const fit = Number.isFinite(gap) ? gap / (MERGE_PX * 1.6) : 0.12
    flyTo({ cx: p.x, cy: p.y, u: Math.max(MIN_U, Math.min(v ? v.u : 0.12, 0.12, fit)) })
  }

  const visibleSelected = shown.some((p) => p.m.id === selected) ? selected : null
  const inTray = place ? shown.filter((p) => place.includes(p.m.id)) : shown
  const stamps = readPassport()

  let svg = null
  if (view && size) {
    const u = view.u
    const vb = [view.cx - (size.w * u) / 2, view.cy - (size.h * u) / 2, size.w * u, size.h * u]
    const centre = toGeo(view.cx, view.cy)
    const close = u < 0.16
    const groups = groupPins(shown, u)
    const labelled = pickLabels(groups, u, visibleSelected)
    svg = (
      <>
        <svg className="explore__svg" viewBox={vb.join(' ')} aria-hidden="true">
          <g className="explore__grid">
            {[...Array(13).keys()].map((i) => (
              <line key={`v${i}`} x1={i * 15} x2={i * 15} y1={0} y2={WH} vectorEffect="non-scaling-stroke" />
            ))}
            {[75, 60, 45, 30, 15, 0, -15, -30, -45].map((lat) => {
              const y = (world.north - lat) / world.step
              return <line key={lat} x1={0} x2={WW} y1={y} y2={y} vectorEffect="non-scaling-stroke" className={lat === 0 ? 'is-equator' : ''} />
            })}
          </g>
          <path className="explore__land" d={world.dots} />
          {groups.map((g) => {
            if (g.items.length > 1) {
              const on = g.items.some((p) => p.m.id === visibleSelected)
              const names = [...new Set(g.items.map((p) => placeName(p.m).toUpperCase()))]
              return (
                <g key={g.items.map((p) => p.m.id).join()} transform={`translate(${g.x} ${g.y})`} className={`explore__cluster${on ? ' is-on' : ''}`}>
                  {on && <circle className="explore__halo" r={18 * u} />}
                  <circle r={10 * u} strokeWidth={2 * u} />
                  <text className="explore__count" fontSize={10 * u} dy={3.5 * u}>
                    {g.items.length}
                  </text>
                  {(close || on) && labelled.has(g) && (
                    <text x={14 * u} y={4 * u} fontSize={11 * u} strokeWidth={3 * u} className="explore__label">
                      {names.length === 1 ? `${names[0]} · ${g.items.length} MOMENTS` : names.join(' / ')}
                    </text>
                  )}
                </g>
              )
            }
            const [p] = g.items
            const on = p.m.id === visibleSelected
            const r = (on ? 7 : 5) * u
            return (
              <g key={p.m.id} transform={`translate(${p.x} ${p.y})`} className={`explore__pin is-${p.m.kind}${on ? ' is-on' : ''}${stamps[p.m.id] ? ' is-stamped' : ''}`}>
                {on && <circle className="explore__halo" r={16 * u} />}
                {p.m.kind === 'film' ? (
                  <circle r={r} strokeWidth={2 * u} />
                ) : (
                  <rect
                    x={-r * 0.9}
                    y={-r * 0.9}
                    width={r * 1.8}
                    height={r * 1.8}
                    rx={p.m.kind === 'music' ? r * 0.35 : 0}
                    transform={p.m.kind === 'sport' ? 'rotate(45)' : undefined}
                    strokeWidth={2 * u}
                  />
                )}
                {(close || on) && labelled.has(g) && (
                  <text x={11 * u} y={4 * u} fontSize={11 * u} strokeWidth={3 * u} className="explore__label">
                    {placeName(p.m).toUpperCase()} {yearOf(p.m)}
                  </text>
                )}
              </g>
            )
          })}
        </svg>
        <span className="explore__readout" aria-hidden="true">
          {Math.abs(centre.lat).toFixed(1)}°{centre.lat >= 0 ? 'N' : 'S'} {Math.abs(centre.lon).toFixed(1)}°
          {centre.lon >= 0 ? 'E' : 'W'}
        </span>
      </>
    )
  }

  return (
    <div className="screen screen--fill">
      <AppHeader where="The world map" />

      <div className="explore">
        <div className="explore__filters" role="group" aria-label="Show">
          {(['all', 'film', 'sport', 'music'] as const).map((f) => (
            <button key={f} type="button" className={`chip chip--${f}`} aria-pressed={filter === f} onClick={() => setFilter(f)}>
              {f === 'all' ? 'All' : kindLabel[f]}
            </button>
          ))}
        </div>

        <div
          ref={frame}
          className="explore__frame"
          onPointerDown={onDown}
          onPointerMove={onMove}
          onPointerUp={onUp}
          onPointerCancel={onUp}
        >
          {svg}
        </div>

        <div className="explore__zoom">
          <button type="button" className="round-btn round-btn--sm" onClick={() => zoomAt(0.6)} aria-label="Zoom in">
            +
          </button>
          <button type="button" className="round-btn round-btn--sm" onClick={() => zoomAt(1 / 0.6)} aria-label="Zoom out">
            −
          </button>
        </div>

        <div className="explore__tray" ref={tray}>
          {place && (
            <button type="button" className="mapcard mapcard--back" onClick={() => setPlace(null)}>
              <span className="mapcard__kind">{placeName(inTray[0]?.m ?? shown[0].m)}</span>
              <span className="mapcard__title">{inTray.length} moments here</span>
              <span className="mapcard__where">Show all →</span>
            </button>
          )}
          {inTray.map((p) => (
            <Card key={p.m.id} m={p.m} on={p.m.id === visibleSelected} stamped={!!stamps[p.m.id]} onPick={() => pick(p)} />
          ))}
        </div>
      </div>

      <TabBar active="map" stamps={Object.keys(stamps).length} />
    </div>
  )
}

function Card({ m, on, stamped, onPick }: { m: Moment; on: boolean; stamped: boolean; onPick: () => void }) {
  return (
    <div className={`mapcard${on ? ' is-on' : ''}`} data-id={m.id}>
      <button type="button" className="mapcard__pick" onClick={onPick}>
        <span className={`mapcard__kind is-${m.kind}`}>
          <span className={`mapcard__shape is-${m.kind}`} aria-hidden="true" />
          {kindLabel[m.kind]}
          {stamped ? ' · Stamped' : ''}
        </span>
        <span className="mapcard__title">{titleOf(m)}</span>
        <span className="mapcard__where">
          {cityName(m.primary_location) || m.primary_location.country} / {yearOf(m)}
        </span>
      </button>
      {on && (
        <button type="button" className="mapcard__open" onClick={() => go(`/map/m/${m.id}`)}>
          Open →
        </button>
      )}
    </div>
  )
}
