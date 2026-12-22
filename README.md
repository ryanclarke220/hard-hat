# Hard Hat

A Roblox digging game built around timed parries. Work in progress.

## Status

- [x] **Milestone 1, dig feel:** One pit, a placeholder digger, server-side terrain carving, and instant swing, dust, sound and camera feedback.
- [ ] Milestones 2 to 6: see the build order in [GAME.md](GAME.md).

## How it is built

- Luau with strict typing, synced to Studio with Script Sync.
- The server decides every bite. The client only plays feedback early to hide network delay.
- Game rules that can be pure functions live in `src/Shared/Logic`, with tests in `src/Server/Tests/RunTests.luau`.

Built with help from Claude Code. Project rules are in [CLAUDE.md](CLAUDE.md).
