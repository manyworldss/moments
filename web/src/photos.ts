import index from './photos/index.json'

/**
 * Sport photos from Wikimedia Commons (npm run photos). They're public domain
 * or Creative Commons, so they live in git, and each one carries the credit
 * its licence asks for.
 */
const files = import.meta.glob<string>('./photos/*.webp', { eager: true, query: '?url', import: 'default' })

export type Photo = {
  src: string
  caption: string
  focus: string
  author: string
  license: string
  license_url?: string
  source: string
  /** "w:h", held between portrait 4:5 and wide 1.9:1 so the frame never gets silly. */
  aspect: string
}

type Entry = Omit<Photo, 'src' | 'aspect' | 'focus'> & { focus?: string; width: number; height: number }

export function photoFor(id: string): Photo | undefined {
  const src = files[`./photos/${id}.webp`]
  const e = (index as Record<string, Entry>)[id]
  if (!src || !e) return undefined
  const r = Math.min(1.9, Math.max(0.8, e.width / e.height))
  return { ...e, src, focus: e.focus ?? '50% 50%', aspect: `${r.toFixed(2)}:1` }
}
