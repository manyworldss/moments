import rawFilms from '../../data/moments.json'
import rawMusic from '../../data/music.json'
import rawSports from '../../data/sports.json'
import rotation from '../../data/rotation.json'

export type Location = {
  city: string
  country: string
  region?: string
  coordinates: [number, number]
  role?: string
}

type Base = {
  id: string
  primary_location: Location
  additional_locations: Location[]
  year_set: number | null
  location_thesis: string
  category: 'cultural_classic' | 'hidden_gem'
  /** Written to try the design, not yet checked or rewritten by the editor. */
  draft?: boolean
  /** The short read: two or three paragraphs, about 150 to 200 words. */
  read?: string[]
  /** The read is drafted and not yet checked. */
  read_draft?: boolean
  /** A hand-picked partner moment, shown as a pair. */
  pairs_with?: { id: string; note: string }
  facts: {
    historical_context: string
    cultural_moment: string
    why_it_matters: string
    formal_innovation?: string
  }
}

export type FilmMoment = Base & {
  kind: 'film'
  year_released: number
  film: {
    title: string
    director: string
    runtime_minutes: number
    language: string
    aspect_ratio: string
    poster_url: string | null
    still_urls: string[]
  }
}

export type SportMoment = Base & {
  kind: 'sport'
  /** The day it happened, YYYY-MM-DD. */
  date: string
  event: {
    title: string
    sport: string
    competition: string
    venue: string
    people: string[]
    /** What the scoreboard shows: a heading, the big line, a footer. */
    board: { top: string; score: string; bottom: string }
  }
}

/** A performance: a set, a show, a song tied to a place and a day. */
export type MusicMoment = Base & {
  kind: 'music'
  /** The day it happened, YYYY-MM-DD. */
  date: string
  event: {
    title: string
    genre: string
    /** The festival, tour or show it was part of. */
    competition: string
    venue: string
    people: string[]
    /** What the board shows: a heading, the big line, a footer. */
    board: { top: string; score: string; bottom: string }
    /** "Released" when `date` is a release date rather than the day of the moment itself. */
    date_label?: string
  }
}

export type Moment = FilmMoment | SportMoment | MusicMoment
export type Kind = Moment['kind']

// Film moments predate the `kind` field, so it's added here.
const all: Moment[] = [
  ...(rawFilms as unknown as Omit<FilmMoment, 'kind'>[]).map((m) => ({ ...m, kind: 'film' as const })),
  ...(rawSports as unknown as SportMoment[]),
  ...(rawMusic as unknown as MusicMoment[]),
]
const byId = new Map(all.map((m) => [m.id, m]))

export function getMoment(id: string): Moment | undefined {
  const m = byId.get(id)
  return m && isComplete(m) ? m : undefined
}

function isComplete(m: Moment): boolean {
  return m.year_set !== null && m.location_thesis.trim() !== ''
}

/** Every moment in editorial order. Only complete ones (with a year and a thesis) make the rotation. */
export const schedule: Moment[] = rotation.order
  .map((id) => byId.get(id))
  .filter((m): m is Moment => !!m && isComplete(m))

export const films = schedule.filter((m) => m.kind === 'film')
export const sports = schedule.filter((m) => m.kind === 'sport')
export const music = schedule.filter((m) => m.kind === 'music')
export const KINDS: Kind[] = ['film', 'sport', 'music']
export const listOf = (kind: Kind): Moment[] => ({ film: films, sport: sports, music })[kind]

/** Whole days between the rotation's start date and the viewer's local today. */
export function daysSinceStart(today: Date): number {
  const [y, mo, d] = rotation.start_date.split('-').map(Number)
  const start = Date.UTC(y, mo - 1, d)
  const now = Date.UTC(today.getFullYear(), today.getMonth(), today.getDate())
  return Math.floor((now - start) / 86_400_000)
}

/** The moment for today in a list, plus any steps taken with Another. Same for everyone on the same date. */
export function dayPick<T>(list: T[], today: Date, offset = 0): T {
  const n = list.length
  return list[(((daysSinceStart(today) + offset) % n) + n) % n]
}

export const categoryLabel: Record<Moment['category'], string> = {
  cultural_classic: 'Cultural classic',
  hidden_gem: 'Hidden gem',
}

export const kindLabel: Record<Kind, string> = { film: 'Film', sport: 'Sport', music: 'Music' }

export function titleOf(m: Moment): string {
  return m.kind === 'film' ? m.film.title : m.event.title
}

export function yearOf(m: Moment): number {
  return m.year_set ?? (m.kind === 'film' ? m.year_released : Number(m.date.slice(0, 4)))
}

/** "1936-08-03" → "3 Aug 1936" */
export function formatDay(iso: string): string {
  // Some moments only know the year.
  if (/^\d{4}$/.test(iso)) return iso
  const [y, mo, d] = iso.split('-').map(Number)
  return new Date(Date.UTC(y, mo - 1, d)).toLocaleDateString('en-GB', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
    timeZone: 'UTC',
  })
}

/** [22.3193, 114.1694] → "22.319°N 114.169°E" */
export function formatCoords([lat, lon]: [number, number]): string {
  const f = (v: number, pos: string, neg: string) => `${Math.abs(v).toFixed(3)}°${v >= 0 ? pos : neg}`
  return `${f(lat, 'N', 'S')} ${f(lon, 'E', 'W')}`
}

/** "2.35:1" → 2.35 */
export function ratioValue(aspect: string): number {
  const [w, h = '1'] = aspect.split(':')
  const r = Number(w) / Number(h)
  return Number.isFinite(r) && r > 0 ? r : 1.85
}

/** The city as shown: notes in brackets dropped; empty when the data has no real city ("(Unnamed)"). */
export function cityName(loc: Location): string {
  return loc.city.replace(/\s*\(.*\)/, '').trim()
}

/** "Clarksdale, USA", or just "West Africa" when there's no city. */
export function placeLabel(loc: Location, sep = ', '): string {
  const city = cityName(loc)
  return city ? `${city}${sep}${loc.country}` : loc.country
}

// ── Passport: the moments this device has opened ──────────

const PASSPORT = 'moments.passport'

/** id → the date it was first opened (YYYY-MM-DD). */
export function readPassport(): Record<string, string> {
  try {
    return JSON.parse(localStorage.getItem(PASSPORT) ?? '{}') as Record<string, string>
  } catch {
    return {}
  }
}

export function stamp(id: string, on: Date) {
  const book = readPassport()
  if (book[id]) return
  const pad = (n: number) => String(n).padStart(2, '0')
  book[id] = `${on.getFullYear()}-${pad(on.getMonth() + 1)}-${pad(on.getDate())}`
  try {
    localStorage.setItem(PASSPORT, JSON.stringify(book))
  } catch {
    // Private mode: the passport just doesn't keep.
  }
}
