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

// --- Sessions whose prompt box the engine cannot reach (a cloud session shown in an app):
// `$.prompt.read()` answers '' there, so Master prompt works in the bar's own draft field. ---

const LONG_DRAFT = [
  'Refactor the parser:',
  '```ts',
  'const x = a < b && c > d ? "q\'uote" : `tpl ${y}`',
  '```',
  'Ünïcödé — emoji 🔥 & <tags> \\ backslash',
  ...Array.from({ length: 400 }, (_, i) => `line ${i}: keep every character`),
].join('\n')

const unreachableBox = (on: Parameters<TestBody>[1], opts: { model?: unknown; slow?: boolean } = {}) => {
  const seen = {
    model: [] as string[], fills: 0, submits: [] as { text: string; asUser?: boolean }[],
    toasts: [] as string[], copied: [] as string[], release: () => {},
  }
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
    seen.fills += 1
    return { isFilled: false, refusal: 'no_composer', text: '', cursor: 0 }
  })
  // Anything sent to the conversation would pass here.
  on('prompt.submit', (_, e) => {
    seen.submits.push({ text: e.text, asUser: (e.origin as { asUser?: boolean }).asUser })
    return { text: e.text }
  })
  on('model.complete', async (_, e) => {
    seen.model.push(String(e.prompt))
    if (opts.slow) await new Promise<void>(r => (seen.release = r))
    return { value: (opts.model as never) ?? { isAnswered: true, text: '  Improved: ' + 'x'.repeat(50) + '\n```ts\nkept()\n```  ', usage: USE } }
  })
  return seen
}

const fieldValue = async (ui: { find: (q: { type: string }) => Promise<{ props: Record<string, unknown> } | undefined> }) =>
  (await ui.find({ type: 'Input' }))?.props.value

test('unreachable prompt box: Master prompt opens the draft field and rewrites it in place, on every app surface', async ($, on) => {
  const clock = mock.clock(on)
  const seen = unreachableBox(on)
  for (const surface of ['desktop', 'mobile', 'vscode'] as const) {
    const ui = await $.ui.mount({ ...BAR, surface })
    expect(await ui.find({ type: 'Input' })).toBeUndefined()
    await ui.press({ key: 'master-prompt' })
    await clock.settle()
    expect(await ui.find({ type: 'Input' })).toBeTruthy()
    await ui.input({ key: 'master-draft', text: LONG_DRAFT, kind: 'change' })
    await ui.press({ key: 'master-rewrite' })
    await clock.settle()
    // The whole draft went to the model, byte for byte, and only the field changed.
    expect(seen.model.at(-1)).toBe(`<draft>\n${LONG_DRAFT}\n</draft>`)
    expect(await fieldValue(ui)).toBe('Improved: ' + 'x'.repeat(50) + '\n```ts\nkept()\n```')
    await ui.press({ key: 'master-close' })
    await clock.settle()
    await ui.unmount()
  }
  expect(seen.model.length).toBe(3)
  expect(seen.submits).toEqual([]) // nothing posted to the conversation
  expect(seen.fills).toBe(0)
})

test('Enter in the field rewrites too; Master prompt with the field open rewrites the field', async ($, on) => {
  const clock = mock.clock(on)
  const seen = unreachableBox(on)
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await ui.input({ key: 'master-draft', text: 'draft one' }) // submit = Enter
  await clock.settle()
  expect(seen.model).toEqual(['<draft>\ndraft one\n</draft>'])
  await ui.input({ key: 'master-draft', text: 'draft two', kind: 'change' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  expect(seen.model.at(-1)).toBe('<draft>\ndraft two\n</draft>')
  expect(seen.submits).toEqual([])
  await ui.unmount()
})

test('empty or whitespace-only field: a hint, never a request', async ($, on) => {
  const clock = mock.clock(on)
  const seen = unreachableBox(on)
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await ui.press({ key: 'master-rewrite' })
  await ui.input({ key: 'master-draft', text: '   \n\t ', kind: 'change' })
  await ui.press({ key: 'master-rewrite' })
  await clock.settle()
  expect(seen.model.length).toBe(0)
  expect(seen.toasts.some(t => /draft in the field first/.test(t))).toBe(true)
  await ui.unmount()
})

for (const [name, reply, message] of [
  ['an API error', { isAnswered: false, reason: 'api-error', status: 529, error: 'overloaded', usage: USE }, /failed/],
  ['a timeout', { isAnswered: false, reason: 'aborted', usage: USE }, /timed out/],
  ['a reply cut off at the cap', { isAnswered: true, text: 'half a rew', usage: { ...USE, output_tokens: 8000 } }, /cut off/],
  ['an empty reply', { isAnswered: true, text: '   ', usage: USE }, /empty reply/],
] as const) {
  test(`${name} keeps the draft exactly, says so, and frees the button`, async ($, on) => {
    const clock = mock.clock(on)
    const seen = unreachableBox(on, { model: reply })
    const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
    await ui.press({ key: 'master-prompt' })
    await clock.settle()
    await ui.input({ key: 'master-draft', text: 'my precious draft', kind: 'change' })
    await ui.press({ key: 'master-rewrite' })
    await clock.settle()
    expect(await fieldValue(ui)).toBe('my precious draft')
    expect(seen.toasts.some(t => message.test(t))).toBe(true)
    expect(await ui.find({ type: 'Button', text: /^Rewrite$/ })).toBeTruthy()
    expect(await ui.find({ type: 'Button', text: /^Undo$/ })).toBeUndefined()
    await ui.unmount()
  })
}

test('Undo brings the original draft back after a rewrite', async ($, on) => {
  const clock = mock.clock(on)
  unreachableBox(on, { model: { isAnswered: true, text: 'better', usage: USE } })
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await ui.input({ key: 'master-draft', text: 'original', kind: 'change' })
  await ui.press({ key: 'master-rewrite' })
  await clock.settle()
  expect(await fieldValue(ui)).toBe('better')
  await ui.press({ key: 'master-undo' })
  await clock.settle()
  expect(await fieldValue(ui)).toBe('original')
  expect(await ui.find({ type: 'Button', text: /^Undo$/ })).toBeUndefined()
  await ui.unmount()
})

test('clicks while a rewrite is in flight start no second request', async ($, on) => {
  const clock = mock.clock(on)
  const seen = unreachableBox(on, { slow: true })
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await ui.input({ key: 'master-draft', text: 'draft', kind: 'change' })
  const first = ui.press({ key: 'master-rewrite' })
  await clock.settle()
  expect(await ui.find({ type: 'Button', text: /Rewriting/ })).toBeTruthy()
  await ui.press({ key: 'master-rewrite' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  expect(seen.model.length).toBe(1)
  seen.release()
  await first
  await clock.settle()
  expect(seen.model.length).toBe(1)
  await ui.unmount()
})

test('typing over the draft during a rewrite keeps the new typing; the rewrite goes to the clipboard', async ($, on) => {
  const clock = mock.clock(on)
  const seen = unreachableBox(on, { slow: true, model: { isAnswered: true, text: 'better', usage: USE } })
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await ui.input({ key: 'master-draft', text: 'v1', kind: 'change' })
  const pressed = ui.press({ key: 'master-rewrite' })
  await clock.settle()
  await ui.input({ key: 'master-draft', text: 'v2 typed meanwhile', kind: 'change' })
  seen.release()
  await pressed
  await clock.settle()
  expect(await fieldValue(ui)).toBe('v2 typed meanwhile')
  expect(seen.copied).toEqual(['better'])
  await ui.unmount()
})

test('Send posts the edited draft as the person\'s own prompt and closes the field; Copy copies it', async ($, on) => {
  const clock = mock.clock(on)
  const seen = unreachableBox(on, { model: { isAnswered: true, text: 'better', usage: USE } })
  const ui = await $.ui.mount({ ...BAR, surface: 'desktop' })
  await ui.press({ key: 'master-prompt' })
  await clock.settle()
  await ui.input({ key: 'master-draft', text: 'draft', kind: 'change' })
  await ui.press({ key: 'master-rewrite' })
  await clock.settle()
  await ui.input({ key: 'master-draft', text: 'better, edited by me', kind: 'change' })
  await ui.press({ key: 'master-copy' })
  expect(seen.copied).toEqual(['better, edited by me'])
  expect(seen.submits).toEqual([])
  await ui.press({ key: 'master-send' })
  await clock.settle()
  expect(seen.submits).toEqual([{ text: 'better, edited by me', asUser: true }])
  expect(await ui.find({ type: 'Input' })).toBeUndefined()
  await ui.unmount()
})

test('reachable prompt box (this kind of session): in-place rewrite in the box, no field, nothing sent', async ($, on) => {
  const clock = mock.clock(on)
  let box = 'add dark mode'
  const fills: { text: string; mode?: string }[] = []
  let submits = 0
  on('session.usage', () => ({ value: USAGE }))
  on('ui.toast', () => ({ value: undefined }))
  on('prompt.read', () => ({ value: { text: box, cursor: box.length } }))
  on('prompt.fill', (_, e) => {
    fills.push({ text: e.text, mode: e.mode })
    box = e.text
    return { isFilled: true, text: e.text }
  })
  on('prompt.submit', (_, e) => {
    submits += 1
    return { text: e.text }
  })
  on('model.complete', () => ({ value: { isAnswered: true, text: 'Add a full dark mode.', usage: USE } }))
  for (const surface of ['terminal', 'desktop'] as const) {
    box = 'add dark mode'
    const ui = await $.ui.mount({ ...BAR, surface })
    await ui.press({ key: 'master-prompt' })
    await clock.settle()
    expect(await ui.find({ type: 'Input' })).toBeUndefined()
    await ui.unmount()
  }
  expect(fills).toEqual([
    { text: 'Add a full dark mode.', mode: 'replace' },
    { text: 'Add a full dark mode.', mode: 'replace' },
  ])
  expect(submits).toBe(0)
})

test('fillMode never writes over a different draft', () => {
  expect(fillMode('abc', 'abc')).toBe('replace')
  expect(fillMode('', 'abc')).toBe('append')
  expect(fillMode('something else', 'abc')).toBe(null)
})
