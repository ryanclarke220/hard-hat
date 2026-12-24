# Hard Hat

A Roblox digging game built around timed parries. Work in progress.

## Current status

- **Done:** Milestone 1, dig feel, and milestone 2, parrying. Visual polish comes later.
- **Next:** Milestone 3, shift loop.
- **Check first:** judge parry timing in the Roblox Player (60 FPS), not Studio, which runs at about 15 FPS on the development PC. In Studio, Shift+F5 stops the playtest.

## Status

- [x] **Milestone 1, dig feel:** One pit, a placeholder digger, server-side terrain carving, and instant swing, dust, sound and camera feedback.
- [x] **Milestone 2, parrying:** Boulder and Gas pocket hazards, server-judged timing with instant client prediction, hull, combo, and a ring that closes at the moment of impact.
- [ ] Milestones 3 to 6: see the build order in [GAME.md](GAME.md).

## How it is built

- Luau with strict typing, synced to Studio with Script Sync.
- The server decides every bite. The client only plays feedback early to hide network delay.
- Game rules that can be pure functions live in `src/Shared/Logic`, with tests in `src/Server/Tests/RunTests.luau`.

Built with help from Claude Code. Project rules are in [CLAUDE.md](CLAUDE.md).
