export type ReviewFile = { name: string; path: string; label: string; mtimeMs: number }

export type View =
  | { kind: 'menu' }
  | { kind: 'pick'; purpose: 'load' | 'delete' }
  | { kind: 'confirm-one'; file: ReviewFile }
  | { kind: 'confirm-all' }
  | { kind: 'shortcuts' }

declare module 'claude-code' {
  interface PluginState {
    'review-notes': {
      dir: string
      files: Shaped<ReviewFile[]>
      view: Shaped<View>
      filter: string
    }
  }
}
