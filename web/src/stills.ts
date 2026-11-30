/**
 * Film stills from TMDB (npm run stills). For now they only show on the local
 * dev server, so they can be tried out before going on the public site.
 *
 * The glob is lazy and sits behind the DEV check, so a production build drops
 * it and bundles no images. In dev, Vite serves each file at its source path.
 */
const have: Set<string> = import.meta.env.DEV
  ? new Set(Object.keys(import.meta.glob('./stills/*.webp', { query: '?url' })))
  : new Set()

export function stillFor(id: string): string | undefined {
  const key = `./stills/${id}.webp`
  return have.has(key) ? `/src/stills/${id}.webp` : undefined
}
