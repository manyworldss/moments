/**
 * Film stills from TMDB (npm run stills). Each one is a hashed file served
 * from our own site; the browser only fetches it when its frame is shown.
 * The image files are kept out of git (see .gitignore) and reach Railway
 * through .railwayignore.
 */
const files = import.meta.glob<string>('./stills/*.webp', { eager: true, query: '?url', import: 'default' })

export function stillFor(id: string): string | undefined {
  return files[`./stills/${id}.webp`]
}
