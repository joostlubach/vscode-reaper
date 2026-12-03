import { spawn } from 'child_process'
import * as vscode from 'vscode'

export function activate(context: vscode.ExtensionContext) {
  if (process.platform !== 'darwin') { return }

  // Detached, so the watcher outlives the extension host and also covers crashes.
  const watcher = spawn('/bin/sh', [context.asAbsolutePath('reaper.sh'), String(process.pid)], {
    detached: true,
    stdio:    'ignore',
  })
  watcher.unref()
}

export function deactivate() {}
