import links from './links.json'

/** Outside links and songs for a moment, built by scripts/build-links.mjs. */
/**
 * A song preview. From Apple (a fixed preview link) or Deezer (`deezer` is a
 * track id; its preview links expire, so a fresh one is fetched through our
 * server when the moment opens).
 */
export type Song = { title: string; artist: string; url: string; apple_id?: number; preview?: string; deezer?: number
  /** The album it's from: name, cover art URL, year. */
  album?: string; art?: string; year?: string }
export type Links = { tmdb?: number; imdb?: string | null; song?: Song }

export function linksFor(id: string): Links {
  return (links as Record<string, Links>)[id] ?? {}
}
