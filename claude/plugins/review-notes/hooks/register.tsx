import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { ReviewFile, View } from '../types'

const PANE = 'review-notes'
const MENU = { kind: 'menu' } as const

const dir = atom({ plugin: 'review-notes', key: 'dir' } as const, '')
const files = atom({ plugin: 'review-notes', key: 'files' } as const, [], { shape: 'files-1' })
const view = atom({ plugin: 'review-notes', key: 'view' } as const, MENU as View, { shape: 'view-1' })
const filter = atom({ plugin: 'review-notes', key: 'filter' } as const, '')

const SHORTCUTS = [
  'Neovim review workflow:',
  '  <leader>rf  Pick/create review file',
  '  <leader>ra  Add selected lines + comment',
  '  <leader>rv  Open current review file',
  '  <leader>rt  Toggle comments visibility',
  '',
  'Doom Emacs review workflow:',
  '  SPC r f     Pick/create review file',
  '  SPC r a     Add snippet + comment',
  '  SPC r v     Open current review file',
  '  SPC r t     Toggle comments visibility',
  '  SPC r r     Rotate layout',
  '',
  'Claude Code:',
  '  /review-notes [dir]        Manage review notes',
  '  /review-notes --dir [dir]  Manage notes in another directory',
  '  REVIEW_NOTES_DIR=/path     Default directory override',
]

function parseDir(args: string, home: string, envDir: string | undefined): string {
  let d = args.trim()
  if (d.startsWith('--dir=')) d = d.slice('--dir='.length).trim()
  else if (d.startsWith('--dir ')) d = d.slice('--dir '.length).trim()
  else if (d.startsWith('dir=')) d = d.slice('dir='.length).trim()

  if ((d.startsWith('"') && d.endsWith('"')) || (d.startsWith("'") && d.endsWith("'"))) {
    d = d.slice(1, -1)
  }

  d = d || envDir || `${home}/.review-notes`
  if (d === '~') d = home
  else if (d.startsWith('~/')) d = `${home}/${d.slice(2)}`

  return d.replace(/\/+$/, '') || '/'
}

async function refresh($: EngineInterface) {
  const d = await read($, dir)
  const entries = await $.fs.list(d).catch(() => [])
  const list: ReviewFile[] = entries
    .filter(entry => entry.kind === 'file' && entry.name.endsWith('.md'))
    .map(entry => {
      const stamp = new Date(entry.mtimeMs).toISOString().slice(0, 16).replace('T', ' ')
      return { name: entry.name, path: `${d}/${entry.name}`, mtimeMs: entry.mtimeMs, label: `${entry.name}  ·  ${stamp}` }
    })
    .sort((a, b) => b.mtimeMs - a.mtimeMs || a.name.localeCompare(b.name))
  await update($, files, () => list)
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({
      name: 'review-notes',
      description: 'Manage review notes',
      argumentHint: '[--dir <dir>]',
    })

    return next(e)
  })

  on('command.run', { command: 'review-notes' }, async ($, e) => {
    const home = (await $.env.get('HOME')) ?? ''
    const d = parseDir(e.args, home, await $.env.get('REVIEW_NOTES_DIR'))
    if (!(await $.fs.exists(d))) await $.process.run(['mkdir', '-p', d])

    await update($, dir, () => d)
    await update($, view, () => MENU)
    await update($, filter, () => '')
    await refresh($)
    await $.ui.open({ id: PANE, title: 'Review notes', focus: true, closeOnEscape: true, rows: 20 })

    return {}
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const elements = $.ui.resolve(e)
    const { Box, Text, Button } = elements
    // mobile has no Input: the list is still pickable there, just unfiltered
    const Input = 'Input' in elements ? elements.Input : undefined
    const d = await read($, dir)
    const list = await read($, files)
    const v = await read($, view)
    const close = () => $.ui.close({ id: PANE })
    const show = (next: View) => update($, view, () => next)
    const back = (
      <Button key="back" plain dimColor onPress={() => show(MENU)}>
        ← Back
      </Button>
    )

    const loadFile = async (file: ReviewFile) => {
      const text = (await $.fs.read(file.path)).trim()
      await close()
      const filled = await $.prompt.fill({ text })
      $.ui.toast(filled.isFilled ? `Loaded ${file.name} into prompt` : `Could not fill the prompt with ${file.name}`)
    }

    const remove = async (paths: string[]) => {
      if (paths.length > 0) await $.process.run(['rm', '-f', '--', ...paths])
      await refresh($)
    }

    if (v.kind === 'menu') {
      const menu: [string, () => unknown][] = [
        ['Load review into prompt', () => (update($, filter, () => ''), show({ kind: 'pick', purpose: 'load' }))],
        ['Editor shortcuts', () => show({ kind: 'shortcuts' })],
        ['Delete one review file', () => (update($, filter, () => ''), show({ kind: 'pick', purpose: 'delete' }))],
        ['Delete ALL review files', () => (list.length === 0 ? $.ui.toast('No files to delete') : show({ kind: 'confirm-all' }))],
        ['Done', close],
      ]
      return (
        <Box flexDirection="column">
          <Text dimColor>
            Reviews in {d} ({list.length} files)
          </Text>
          {menu.map(([label, act], i) => (
            <Button key={`menu-${i}`} plain hotkey={String(i + 1)} autoFocus={i === 0 ? true : undefined} onPress={() => void act()}>
              {label}
            </Button>
          ))}
        </Box>
      )
    }

    if (v.kind === 'shortcuts') {
      return (
        <Box flexDirection="column">
          {SHORTCUTS.map(line => (
            <Text>{line || ' '}</Text>
          ))}
          <Text dimColor>  Current dir: {d}</Text>
          {back}
        </Box>
      )
    }

    if (v.kind === 'confirm-one' || v.kind === 'confirm-all') {
      const question =
        v.kind === 'confirm-one' ? `Delete ${v.file.path}?` : `Permanently delete ${list.length} file(s) in ${d}?`
      const yes = async () => {
        await remove(v.kind === 'confirm-one' ? [v.file.path] : list.map(file => file.path))
        $.ui.toast(v.kind === 'confirm-one' ? `Deleted ${v.file.name}` : 'Deleted all review files')
        await show(MENU)
      }
      return (
        <Box flexDirection="column">
          <Text color="red">{question}</Text>
          <Box flexDirection="row" gap={2}>
            <Button key="yes" hotkey="y" onPress={() => void yes()}>
              Yes, delete
            </Button>
            <Button key="no" hotkey="n" autoFocus onPress={() => void show(MENU)}>
              No
            </Button>
          </Box>
        </Box>
      )
    }

    // pick: filterable list of review files, newest first
    const query = (await read($, filter)).toLowerCase()
    const shown = list.filter(file => file.name.toLowerCase().includes(query))
    const pick = (file: ReviewFile) =>
      v.purpose === 'load' ? void loadFile(file) : void show({ kind: 'confirm-one', file })
    const room = Math.max(1, (e.viewport?.rows ?? 20) - 5)

    return (
      <Box flexDirection="column">
        <Text dimColor>{v.purpose === 'load' ? 'Load which review?' : 'Delete which review?'}</Text>
        {Input && (
          <Input
            key="filter"
            label="Filter: "
            placeholder="type to filter"
            submitLabel={v.purpose === 'load' ? 'load first' : 'delete first'}
            value={query}
            autoFocus
            onInput={value => void update($, filter, () => value)}
            onSubmit={() => shown[0] && pick(shown[0])}
          />
        )}
        {list.length === 0 && <Text dimColor>No review files found.</Text>}
        {list.length > 0 && shown.length === 0 && <Text dimColor>No match.</Text>}
        {shown.slice(0, room).map(file => (
          <Button key={`file-${file.name}`} plain onPress={() => pick(file)}>
            {file.name} <Text dimColor>· {file.label.split('·')[1]?.trim()}</Text>
          </Button>
        ))}
        {shown.length > room && <Text dimColor>… {shown.length - room} more, filter to narrow</Text>}
        {back}
      </Box>
    )
  })
}
