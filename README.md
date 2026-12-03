# Reaper

On macOS, VS Code can stay in the Dock as "Running in Background" after you quit it. This happens when it started processes that detach themselves, such as the [Turborepo](https://turbo.build) daemon.

Reaper starts a small watcher when VS Code starts. When VS Code quits, the watcher asks Launch Services which processes still belong to VS Code's coalition and stops them, so the app really quits.

macOS only.

## Install

```sh
yarn install
yarn install-local
```
