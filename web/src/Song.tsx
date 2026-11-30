import { useEffect, useRef, useState } from 'react'
import type { Song } from './links'

/**
 * A song to play while reading. It streams Apple's 30-second preview, and
 * only when someone presses play, so nothing is fetched from Apple before
 * that. The full song is one tap away in Apple Music.
 */
export function SongPlayer({ song }: { song: Song }) {
  const audio = useRef<HTMLAudioElement>(null)
  const [playing, setPlaying] = useState(false)
  const [progress, setProgress] = useState(0)

  // Stop when the moment changes or the screen closes.
  useEffect(() => () => audio.current?.pause(), [])

  const toggle = () => {
    const a = audio.current
    if (!a) return
    if (a.paused) void a.play()
    else a.pause()
  }

  return (
    <section className="song" aria-label="Song">
      <button
        type="button"
        className="song__play"
        onClick={toggle}
        aria-label={playing ? `Pause ${song.title}` : `Play a preview of ${song.title}`}
      >
        <svg viewBox="0 0 40 40" width="40" height="40" aria-hidden="true">
          <circle cx="20" cy="20" r="18" className="song__track" />
          <circle cx="20" cy="20" r="18" className="song__ring" pathLength="100" style={{ strokeDashoffset: 100 - progress * 100 }} />
          {playing ? <path d="M15 13h3.5v14H15zM21.5 13H25v14h-3.5z" /> : <path d="M16 12.5 28 20l-12 7.5z" />}
        </svg>
      </button>
      <div className="song__text">
        <span className="song__title">{song.title}</span>
        <span className="song__artist">{song.artist}</span>
      </div>
      <a className="textlink song__link" href={song.url} target="_blank" rel="noopener noreferrer">
        Apple Music ↗
      </a>
      <audio
        ref={audio}
        src={song.preview}
        preload="none"
        onPlay={() => setPlaying(true)}
        onPause={() => setPlaying(false)}
        onEnded={() => setProgress(0)}
        onTimeUpdate={(e) => setProgress(e.currentTarget.currentTime / (e.currentTarget.duration || 30))}
      />
      <p className="song__note">30-second preview from Apple Music. It only loads when you press play.</p>
    </section>
  )
}
