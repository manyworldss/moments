import { useEffect, useRef, useState } from 'react'
import { cityName, kindLabel, titleOf, yearOf, type Moment } from './data'
import { aroundTheSameTime, nearby, type Related } from './extras'
import { useNotes, writeNote } from './notes'
import { go, type Tab } from './router'

/** Around the same time, and nearby: a few doors out of this moment, then it ends. */
export function AlsoHere({ moment, tab }: { moment: Moment; tab: Tab }) {
  const groups: { title: string; items: Related[] }[] = [
    { title: `Around ${yearOf(moment)}`, items: aroundTheSameTime(moment) },
    { title: `Near ${cityName(moment.primary_location) || moment.primary_location.country}`, items: nearby(moment) },
  ]
  return (
    <section className="also" aria-label="Related moments">
      {groups.map((g) => (
        <div key={g.title} className="also__group">
          <span className="label">{g.title}</span>
          <ul className="saved">
            {g.items.map(({ m, note }) => (
              <li key={m.id}>
                <button type="button" className="saved__row" onClick={() => go(`/${tab}/m/${m.id}`)}>
                  <span className={`saved__kind saved__kind--${m.kind}`}>
                    {kindLabel[m.kind]} · {note}
                  </span>
                  <span className="saved__title">{titleOf(m)}</span>
                  <span className="saved__where">
                    {cityName(m.primary_location) || m.primary_location.country} / {yearOf(m)}
                  </span>
                  <span className="saved__go" aria-hidden="true">
                    →
                  </span>
                </button>
              </li>
            ))}
          </ul>
        </div>
      ))}
    </section>
  )
}

/** A private note: where you were when you saw it, or when it happened. */
export function WhereWereYou({ moment }: { moment: Moment }) {
  const saved = useNotes()[moment.id]?.text ?? ''
  const [text, setText] = useState(saved)
  const box = useRef<HTMLTextAreaElement>(null)
  // Whitespace alone counts as no note.
  const pending = text !== saved && !(text.trim() === '' && saved === '')

  // Save a moment after typing stops.
  useEffect(() => {
    if (!pending) return
    const t = setTimeout(() => writeNote(moment.id, text), 500)
    return () => clearTimeout(t)
  }, [pending, text, moment.id])

  // Grow with the text.
  useEffect(() => {
    const el = box.current
    if (!el) return
    el.style.height = 'auto'
    el.style.height = `${el.scrollHeight}px`
  }, [text])

  const prompt =
    moment.kind === 'film'
      ? 'Where were you when you first saw it, and who were you with?'
      : 'Where were you when it happened, or when you first saw it?'

  return (
    <section className="where" aria-label="Where were you?">
      <label className="label" htmlFor={`note-${moment.id}`}>
        Where were you?
      </label>
      <textarea
        id={`note-${moment.id}`}
        ref={box}
        className="where__box"
        rows={2}
        value={text}
        placeholder={prompt}
        onChange={(e) => setText(e.target.value)}
      />
      <p className="where__status" aria-live="polite">
        {pending ? 'Saving…' : saved.trim() ? 'Saved on this device only.' : 'Only you can see this. It stays on this device.'}
      </p>
    </section>
  )
}
