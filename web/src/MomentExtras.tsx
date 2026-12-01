import { useEffect, useRef, useState } from 'react'
import { cityName, getMoment, kindLabel, titleOf, yearOf, type Moment } from './data'
import { aroundTheSameTime, nearby, type Related } from './extras'
import { useNotes, writeNote } from './notes'
import { go, type Tab } from './router'

/** A hand-picked partner: two moments that belong together. */
export function PairedWith({ moment, tab }: { moment: Moment; tab: Tab }) {
  const p = moment.pairs_with
  const other = p && getMoment(p.id)
  if (!p || !other) return null
  return (
    <button type="button" className="pair" onClick={() => go(`/${tab}/m/${other.id}`)}>
      <span className="pair__marks" aria-hidden="true">
        <span className={`pair__mark pair__mark--${moment.kind}`} />
        <span className={`pair__mark pair__mark--${other.kind}`} />
      </span>
      <span className="pair__body">
        <span className="label label--red">Pairs with</span>
        <span className="pair__title">{titleOf(other)}</span>
        <span className="pair__note">{p.note}</span>
      </span>
      <span className="saved__go" aria-hidden="true">
        →
      </span>
    </button>
  )
}

/** Around the same time, and nearby: a few doors out of this moment, then it ends. */
export function AlsoHere({ moment, tab }: { moment: Moment; tab: Tab }) {
  const skip = (r: Related) => r.m.id !== moment.pairs_with?.id
  const groups: { title: string; items: Related[] }[] = [
    { title: `Around ${yearOf(moment)}`, items: aroundTheSameTime(moment, 3).filter(skip).slice(0, 2) },
    { title: `Near ${cityName(moment.primary_location) || moment.primary_location.country}`, items: nearby(moment, 3).filter(skip).slice(0, 2) },
  ].filter((g) => g.items.length > 0)
  if (!groups.length) return null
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
