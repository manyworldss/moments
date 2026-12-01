/**
 * Film stills from TMDB (npm run stills). Each one is a hashed file served
 * from our own site; the browser only fetches it when its frame is shown.
 * The image files are kept out of git (see .gitignore). A deploy from this
 * machine uploads them; a build from GitHub downloads them (npm run fetch-stills).
 */
const files = import.meta.glob<string>('./stills/*.webp', { eager: true, query: '?url', import: 'default' })

export function stillFor(id: string): string | undefined {
  return files[`./stills/${id}.webp`]
}

/**
 * Where each still is anchored when the frame crops it (CSS object-position).
 * The slow push-in zooms toward the same point, so what matters stays in view.
 * Stills not listed are centred.
 */
const FOCUS: Record<string, string> = {
  // Keeps all three soldiers in the 2.39:1 frame, including the highest one.
  'dune-part-two-liwa-2024': '50% 30%',
}

export function focusFor(id: string): string {
  return FOCUS[id] ?? '50% 50%'
}
