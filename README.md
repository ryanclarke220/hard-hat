# Hard Hat

A Roblox digging game built around timed parries. Work in progress.

## Current status

- **Done:** Milestone 1, dig feel.
- **In progress:** Milestone 2, parrying. The Boulder comes first, then the Gas pocket.
- **Check first:** judge parry timing in the Roblox Player (60 FPS), not Studio, which runs at about 15 FPS on the development PC. In Studio, Shift+F5 stops the playtest.

## Status

- [x] **Milestone 1, dig feel:** One pit, a placeholder digger, server-side terrain carving, and instant swing, dust, sound and camera feedback.
- [ ] Milestones 2 to 6: see the build order in [GAME.md](GAME.md).

## How it is built

- Luau with strict typing, synced to Studio with Script Sync.
- The server decides every bite. The client only plays feedback early to hide network delay.
- Game rules that can be pure functions live in `src/Shared/Logic`, with tests in `src/Server/Tests/RunTests.luau`.

Built with help from Claude Code. Project rules are in [CLAUDE.md](CLAUDE.md).
