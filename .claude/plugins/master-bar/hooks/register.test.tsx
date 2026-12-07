import { expect, mock, test } from "claude-code/testing"
import type { TestBody } from "claude-code/testing"

import { asStamp, cacheLabel, CACHE_TTL_MS, fillMode, isBusy, REWRITE_STALE_MS, ring, ringColor } from './register'

const BAR = {
  plugin: 'master-bar',
  component: 'AbovePrompt',
  props: {
    hasSurvey: false,
    isCollapsed: false,
    isWorking: false,
    maxRows: 3,
    bodyColumns: 100,
    scroll: { offset: 0, bodyRows: 3 },
    view: {},
  },
} as const

const USE = { input_tokens: 1, output_tokens: 1, cache_read_input_tokens: 0, cache_creation_input_tokens: 0 }

const USAGE = {
  startedAt: 0,
  context: { tokens: 96_000, window: 200_000, percent: 48 },
  rateLimits: [
    { kind: 'five_hour', percentUsed: 22 },
    { kind: 'seven_day', percentUsed: 93.5 },
  ],
}

test('helpers', () => {
  expect(ring(undefined)).toBe('○')
  expect(ring(0)).toBe('○')
  expect(ring(50)).toBe('◑')
  expect(ring(100)).toBe('●')
  expect(ring(140)).toBe('●')
  expect(ringColor(50)).toBe('success')
  expect(ringColor(75)).toBe('warning')
  expect(ringColor(95)).toBe('error')
  expect(cacheLabel(null, 0).text).toBe('cache cold')
  expect(cacheLabel(0, 1).text).toBe('cache warm 60m')
  expect(cacheLabel(0, 18 * 60_000).text).toBe('cache warm 42m')
  expect(cacheLabel(0, CACHE_TTL_MS).text).toBe('cache cold')
})

test('bar shows rings, cache, and Master prompt rewrites the draft, on terminal and desktop', async ($, on) => {
  const clock = mock.clock(on)
  on('session.usage', () => ({ value: USAGE }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  let draft = 'add dark mode'
  const filled: string[] = []
  const asked: string[] = []
  on('prompt.read', () => ({ value: { text: draft, cursor: draft.length } }))
  on('prompt.fill', (_, e) => {
    draft = e.text
    filled.push(e.text)
    return { isFilled: true, text: e.text }
  })
  on('model.complete', (_, e) => {
    asked.push(String(e.prompt))
    return { value: { isAnswered: true, text: '  Add a complete dark mode with tests.  ', usage: USE } }
  })

  await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })

  for (const surface of ['terminal', 'desktop'] as const) {
    draft = 'add dark mode'
    const ui = await $.ui.mount({ ...BAR, surface })
    expect((await ui.find({ type: 'Text', text: /ctx 48%/ }))?.text).toContain('ctx 48%')
    expect((await ui.find({ type: 'Text', text: /5h 22%/ }))?.text).toContain('5h 22%')
    expect((await ui.find({ type: 'Text', text: /7d 94%/ }))?.text).toContain('7d 94%')
    expect((await ui.find({ type: 'Text', text: /cache/ }))?.text).toContain('cache cold')

    await ui.press({ key: 'master-prompt' })
    await clock.settle() // the press starts the rewrite on a timer
    expect(filled.at(-1)).toBe('Add a complete dark mode with tests.')
    expect(asked.at(-1)).toContain('add dark mode')
    await ui.unmount()
  }
  await clock.advance(0)
})

test('empty draft makes no model call', async ($, on) => {
  const clock = mock.clock(on)
  let calls = 0
  on('session.usage', () => ({ value: USAGE }))
  on('prompt.read', () => ({ value: { text: '   ', cursor: 0 } }))
  on('ui.toast', () => ({ value: undefined }))
  on('model.complete', () => {
    calls += 1
    return { value: { isAnswered: true, text: 'x', usage: USE } }
  })
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  expect(calls).toBe(0)
  await ui.unmount()
})

test('a draft edited mid-rewrite is not overwritten', async ($, on) => {
  const clock = mock.clock(on)
  let reads = 0
  let fills = 0
  let calls = 0
  on('session.usage', () => ({ value: USAGE }))
  on('prompt.read', () => ({ value: { text: reads++ === 0 ? 'v1' : 'v2 typed meanwhile', cursor: 0 } }))
  on('prompt.fill', () => {
    fills += 1
    return { isFilled: true, text: "" }
  })
  on('ui.toast', () => ({ value: undefined }))
  on('model.complete', () => {
    calls += 1
    return { value: { isAnswered: true, text: 'rewrite', usage: USE } }
  })
  const ui = await $.ui.mount({ ...BAR, surface: 'terminal' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  expect(calls).toBe(1) // the rewrite really ran
  expect(fills).toBe(0)
  await ui.unmount()
})

test('cache counts down from the last main-loop request and goes cold', async ($, on) => {
  const clock = mock.clock(on)
  on('session.usage', () => ({ value: USAGE }))
  on('turn.step', async function* (_, e) {
    return { turnId: e.turnId, index: e.index, answer: '', toolUses: [], stopReason: 'end_turn', usage: null } as const
  })
  const step = $.turn.step({ turnId: 't1', index: 0, model: 'claude-opus-5-5', messageCount: 1 })
  for await (const _ of step) void _

  await clock.advance(18 * 60_000)
  const ui1 = await $.ui.mount({ ...BAR, surface: 'terminal' })
  expect((await ui1.find({ type: 'Text', text: /cache/ }))?.text).toContain('cache warm 42m')
  await ui1.unmount()

  await clock.advance(43 * 60_000)
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /cache/ }))?.text).toContain('cache cold')
  await ui.unmount()
})

test("another mod's band row (ponytail's) stays, below ours, on terminal and desktop", async ($, on) => {
  mock.clock(on)
  on('session.usage', () => ({ value: USAGE }))
  // Stands for what answers beneath master-bar: here, ponytail's band row.
  on('ui.render', ($, e) => {
    const { Text } = $.ui.resolve(e)
    return <Text>ponytail full $0.42</Text>
  })
  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...BAR, surface })
    expect((await ui.find({ type: 'Text', text: /ponytail full/ }))?.text).toContain('ponytail full')
    expect((await ui.find({ type: 'Text', text: /ctx 48%/ }))?.text).toContain('ctx 48%')
    await ui.unmount()
  }
})

// --- Sessions that already exist: state left by older code or a cut-off press ---

// Seeds master-bar's session state as an existing session holds it; other keys fall to the kit.
// A small versioned store for those keys, so the mod's own writes (with ifVersion) land as in a session.
const seed = (on: Parameters<TestBody>[1], values: Record<string, unknown>) => {
  const held = new Map(Object.entries(values).map(([k, v]) => [k, { value: v, version: 1 }]))
  on('state.get', ($, e, next) => {
    const h = e.plugin === 'master-bar' ? held.get(e.key) : undefined
    return h ? { value: h } : next(e)
  })
  on('state.set', ($, e, next) => {
    const h = e.plugin === 'master-bar' ? held.get(e.key) : undefined
    if (!h) return next(e)
    if (e.ifVersion !== undefined && e.ifVersion !== h.version) return { value: { isSet: false, version: h.version } }
    held.set(e.key, { value: e.value, version: h.version + 1 })
    return { value: { isSet: true, version: h.version + 1 } }
  })
  return held
}

const rewriteMocks = (on: Parameters<TestBody>[1]) => {
  const calls = { model: 0, fills: [] as string[] }
  on('session.usage', () => ({ value: USAGE }))
  on('ui.toast', () => ({ value: undefined }))
  on('prompt.read', () => ({ value: { text: 'fix the login bug', cursor: 0 } }))
  on('prompt.fill', (_, e) => {
    calls.fills.push(e.text)
    return { isFilled: true, text: e.text }
  })
  on('model.complete', () => {
    calls.model += 1
    return { value: { isAnswered: true, text: 'Fix the login bug and add a regression test.', usage: USE } }
  })
  return calls
}

test('upgrade helpers: wrong types read as unset, staleness is bounded', () => {
  expect(asStamp(5)).toBe(5)
  expect(asStamp('5')).toBe(null)
  expect(asStamp(NaN)).toBe(null)
  expect(asStamp(undefined)).toBe(null)
  expect(isBusy(null, 0)).toBe(false)
  expect(isBusy(true, 0)).toBe(false)
  expect(isBusy(1000, 1000)).toBe(true)
  expect(isBusy(0, REWRITE_STALE_MS)).toBe(false)
  expect(isBusy(5000, 0)).toBe(false) // a stamp from the future (clock reset) is not trusted
  expect(cacheLabel('garbage', 0).text).toBe('cache cold')
})

test('old-format session: a stuck isRewriting=true from older code does not block the button', async ($, on) => {
  const clock = mock.clock(on)
  seed(on, { isRewriting: true })
  const calls = rewriteMocks(on)
  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...BAR, surface })
    expect(await ui.find({ type: 'Button', text: /Master prompt/ })).toBeTruthy()
    await ui.press({ key: 'master-prompt' })
    await clock.settle()
    await ui.unmount()
  }
  expect(calls.model).toBe(2)
  expect(calls.fills.at(-1)).toBe('Fix the login bug and add a regression test.')
})

test('session left mid-rewrite long ago (cut-off press) recovers once the claim is stale', async ($, on) => {
  const clock = mock.clock(on)
  await clock.set(10 * REWRITE_STALE_MS)
  seed(on, { rewritingSince: 0 })
  const calls = rewriteMocks(on)
  const ui = await $.ui.mount({ ...BAR, surface: 'terminal' })
  expect(await ui.find({ type: 'Button', text: /Master prompt/ })).toBeTruthy()
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  expect(calls.model).toBe(1)
  await ui.unmount()
})

test('already-current session with a rewrite in flight is left alone: no second call', async ($, on) => {
  const clock = mock.clock(on)
  await clock.set(1_000_000)
  seed(on, { rewritingSince: 1_000_000 - 5_000 })
  const calls = rewriteMocks(on)
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  expect(await ui.find({ type: 'Button', text: /Rewriting/ })).toBeTruthy()
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  expect(calls.model).toBe(0)
  await ui.unmount()
})

test('malformed session state draws the bar instead of crashing', async ($, on) => {
  const clock = mock.clock(on)
  seed(on, { lastRequestAt: 'yesterday', model: 42, tick: 'x', rewritingSince: { bad: true } })
  const calls = rewriteMocks(on)
  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...BAR, surface })
    expect((await ui.find({ type: 'Text', text: /cache/ }))?.text).toContain('cache cold')
    expect((await ui.find({ type: 'Text', text: /ctx 48%/ }))?.text).toContain('ctx 48%')
    await ui.press({ key: 'master-prompt' })
    await clock.settle()
    await ui.unmount()
  }
  expect(calls.model).toBe(2) // a non-string model falls back to the default
})

test('a second press while a rewrite is still running starts no second rewrite', async ($, on) => {
  const clock = mock.clock(on)
  let calls = 0
  let release: () => void = () => {}
  on('session.usage', () => ({ value: USAGE }))
  on('ui.toast', () => ({ value: undefined }))
  on('prompt.read', () => ({ value: { text: 'draft', cursor: 0 } }))
  on('prompt.fill', (_, e) => ({ isFilled: true, text: e.text }))
  // The model is slow: it answers only when the test releases it.
  on('model.complete', async () => {
    calls += 1
    await new Promise<void>(r => (release = r))
    return { value: { isAnswered: true, text: 'better draft', usage: USE } }
  })
  const ui = await $.ui.mount({ ...BAR, surface: 'terminal' })
  const first = ui.press({ key: 'master-prompt' })
  await clock.settle()
  expect(calls).toBe(1)
  const second = ui.press({ key: 'master-prompt' })
  await clock.settle()
  expect(calls).toBe(1)
  release()
  await Promise.all([first, second])
  await clock.settle()
  expect(calls).toBe(1)
  await ui.unmount()
})

// --- App-hosted sessions (desktop app, claude.ai/code, mobile, cloud): the engine reads the
// app's draft as '' (`$.prompt.read()`), which made the old button stop at "Type a draft first". ---

const appHosted = (on: Parameters<TestBody>[1], opts: { model?: unknown; fill?: unknown } = {}) => {
  const seen = { model: [] as string[], fills: [] as { text: string; mode: string }[], sent: [] as string[], toasts: [] as string[], copied: [] as string[] }
  on('session.usage', () => ({ value: USAGE }))
  on('prompt.read', () => ({ value: { text: '', cursor: 0 } }))
  on('ui.toast', (_, e) => {
    seen.toasts.push(String((e as { text?: unknown }).text ?? e))
    return { value: undefined }
  })
  on('ui.copy', (_, e) => {
    seen.copied.push(e.text)
    return { value: { isCopied: true } }
  })
  on('prompt.fill', (_, e) => {
    seen.fills.push({ text: e.text, mode: e.mode ?? 'replace' })
    return (opts.fill as never) ?? { isFilled: true, text: e.text }
  })
  on('model.complete', (_, e) => {
    seen.model.push(String(e.prompt))
    return { value: (opts.model as never) ?? { isAnswered: true, text: 'Add a full dark mode with tests.', usage: USE } }
  })
  // What reaches the model when a prompt is let through.
  on('prompt.submit', (_, e) => {
    seen.sent.push(e.text)
    return { text: e.text }
  })
  return seen
}

const send = ($: Parameters<TestBody>[0], text: string, extra: Record<string, unknown> = {}) =>
  $.prompt.submit({ text, origin: { kind: 'sdk' }, wait: false, ...extra } as never)

test('app-hosted session: press arms, the sent draft comes back rewritten instead of reaching the model', async ($, on) => {
  const clock = mock.clock(on)
  const seen = appHosted(on)
  for (const surface of ['desktop', 'mobile'] as const) {
    const ui = await $.ui.mount({ ...BAR, surface })
    await ui.press({ key: 'master-prompt' })
    await clock.settle()
    expect(await ui.find({ type: 'Button', text: /Cancel Master prompt/ })).toBeTruthy()
    await ui.unmount()
    const result = await send($, 'add dark mode')
    await clock.settle()
    expect((result as { drop?: string }).drop).toBeTruthy()
  }
  expect(seen.sent).toEqual([]) // the drafts never went to the model as prompts
  expect(seen.model.length).toBe(2)
  expect(seen.model[0]).toContain('add dark mode')
  expect(seen.fills.at(-1)).toEqual({ text: 'Add a full dark mode with tests.', mode: 'append' })
  // Armed once per press: the next prompt goes through normally.
  await send($, 'thanks')
  await clock.settle()
  expect(seen.sent).toEqual(['thanks'])
})

test('pressing again cancels; an arm older than 10 minutes lapses', async ($, on) => {
  const clock = mock.clock(on)
  const seen = appHosted(on)
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await send($, 'one')
  await clock.settle()
  expect(seen.sent).toEqual(['one'])
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await clock.advance(11 * 60_000)
  await send($, 'two')
  await clock.settle()
  expect(seen.sent).toEqual(['one', 'two'])
  expect(seen.model.length).toBe(0)
  await ui.unmount()
})

test('while armed, slash commands, meta prompts and prompts with attachments pass through', async ($, on) => {
  const clock = mock.clock(on)
  const seen = appHosted(on)
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await send($, '/compact', { command: { name: 'compact', args: '' } })
  await send($, 'hidden', { isMeta: true })
  await send($, 'from a plugin', { origin: { kind: 'plugin', name: 'x' } })
  await clock.settle()
  expect(seen.sent).toEqual(['/compact', 'hidden', 'from a plugin'])
  await send($, 'with a picture', { attachments: [{ id: 'a', kind: 'image' }] })
  await clock.settle()
  expect(seen.sent.at(-1)).toBe('with a picture')
  expect(seen.toasts.some(t => /attachments/.test(t))).toBe(true)
  expect(seen.model.length).toBe(0)
  await ui.unmount()
})

test('a failed or timed-out rewrite says so and leaves the box alone', async ($, on) => {
  const clock = mock.clock(on)
  const seen = appHosted(on, { model: { isAnswered: false, reason: 'aborted', usage: USE } })
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await send($, 'draft')
  await clock.settle()
  expect(seen.fills.length).toBe(0)
  expect(seen.toasts.some(t => /timed out/.test(t))).toBe(true)
  expect(await ui.find({ type: 'Button', text: /^Master prompt$/ })).toBeTruthy() // not stuck on Rewriting…
  await ui.unmount()
})

test('a box that refuses the rewrite gets it on the clipboard instead', async ($, on) => {
  const clock = mock.clock(on)
  const seen = appHosted(on, { fill: { isFilled: false, refusal: 'no_composer', text: '', cursor: 0 } })
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await send($, 'draft')
  await clock.settle()
  expect(seen.copied).toEqual(['Add a full dark mode with tests.'])
  expect(seen.toasts.some(t => /clipboard/.test(t))).toBe(true)
  await ui.unmount()
})

test('fillMode never writes over a different draft', () => {
  expect(fillMode('abc', 'abc')).toBe('replace')
  expect(fillMode('', 'abc')).toBe('append')
  expect(fillMode('something else', 'abc')).toBe(null)
})
