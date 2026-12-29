import { expect, test } from 'claude-code/testing'

const PANE = {
  plugin: 'review-notes',
  component: 'Pane',
  requestId: 'review-notes',
  props: {
    title: 'Review notes',
    isFocused: true,
    bodyColumns: 80,
    placement: 'inline',
    scroll: { offset: 0, bodyRows: 20 },
    view: {},
  },
} as const

const FILES = [
  { name: 'old.md', kind: 'file', size: 10, mtimeMs: 1_000, isLink: false },
  { name: 'new.md', kind: 'file', size: 10, mtimeMs: 2_000_000_000_000, isLink: false },
  { name: 'skip.txt', kind: 'file', size: 10, mtimeMs: 3_000, isLink: false },
] as const

type Mounted = { findAll: (q: { type: string }) => Promise<{ key?: string }[]> }
const fileKeys = async (ui: Mounted) =>
  (await ui.findAll({ type: 'Button' })).map(row => row.key).filter(key => key?.startsWith('file-'))

test('loads a picked review into the prompt, and deletes one after confirming', async ($, on) => {
  const filled: string[] = []
  const ran: string[][] = []
  on('command.register', () => ({ value: { command: 'review-notes' } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('env.get', (_, e) => ({ value: e.name === 'HOME' ? '/home/me' : undefined }))
  on('fs.exists', () => ({ value: true }))
  on('fs.list', () => ({ value: FILES }))
  on('fs.read', () => ({ value: '  # Review\nfix this  \n' }))
  on('process.run', (_, e) => {
    ran.push([...e.argv])
    return { value: { exitCode: 0, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }
  })
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('ui.close', () => ({ value: undefined }))
  on('ui.toast', () => ({ value: undefined }))
  on('prompt.fill', (_, e) => {
    filled.push(e.text)
    return { isFilled: true }
  })

  await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })
  await $.command.run({ command: 'review-notes', args: '--dir ~/notes' })

  const ui = await $.ui.mount({ ...PANE, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /Reviews in/ }))?.text).toBe('Reviews in /home/me/notes (2 files)')

  await ui.press({ key: 'menu-0' })
  expect(await fileKeys(ui)).toEqual(['file-new.md', 'file-old.md'])

  await ui.input({ key: 'filter', text: 'old', kind: 'change' })
  expect(await fileKeys(ui)).toEqual(['file-old.md'])
  await ui.input({ key: 'filter', text: 'old' })
  expect(filled).toEqual(['# Review\nfix this'])
  await ui.unmount()

  await $.command.run({ command: 'review-notes', args: '--dir ~/notes' })
  const again = await $.ui.mount({ ...PANE, surface: 'terminal' })
  await again.press({ key: 'menu-2' })
  await again.press({ key: 'file-new.md' })
  await again.press({ key: 'yes' })
  expect(ran).toContainEqual(['rm', '-f', '--', '/home/me/notes/new.md'])
  await again.unmount()
})
