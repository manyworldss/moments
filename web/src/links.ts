import links from './links.json'

/** Outside links and songs for a moment, built by scripts/build-links.mjs. */
export type Song = { title: string; artist: string; apple_id: number; preview: string; url: string }
export type Links = { tmdb?: number; imdb?: string | null; song?: Song }

export function linksFor(id: string): Links {
  return (links as Record<string, Links>)[id] ?? {}
}
