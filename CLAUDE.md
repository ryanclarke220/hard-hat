# Hard Hat: Project Rules

Solo Roblox digging game, also a public portfolio project. **Read the relevant sections of `GAME.md` before any gameplay work.** It holds the design, numbers, remotes and save schema.

## Who does what

- **Claude:** Luau code, game systems, remotes, saving, tests, debugging, Git, and 3D models in Blender (in a separate session from the code).
- **Ryan:** approving models, building in Studio, lighting, materials, UI polish, playtesting.
- Do not restyle, move or delete Ryan's builds or UI unless asked. Simple grey-box parts and plain functional UI are fine when a milestone needs them; say what you added.
- Models follow the Blender rules in `GAME.md` section 11. Save them in `art/`. Show Ryan preview renders, and get an OK before uploading to Roblox, because uploads are permanent.

## Working style

- Follow the build order in `GAME.md`, one milestone at a time, in small testable steps.
- For anything touching several files, give a short plan first.
- Do not add features outside the current scope. Suggest them instead.
- If the code needs to differ from `GAME.md`, say so and update `GAME.md` in the same change.
- Check the official docs at create.roblox.com when unsure about an API. Do not guess.
- End each task with what changed and **exact steps for Ryan to test it in Studio**.
- Explain non-obvious design choices briefly. Ryan needs to be able to explain this code in interviews.

## Working efficiently

- Search before reading whole files, then read only the part you need.
- Do not re-read files that have not changed.
- Fetch only the MCP output you need.
- Keep replies brief.
- Do not use subagents unless Ryan asks.
- When a task is finished, suggest starting a new conversation.

## Project layout

```
src/
  Server/                     -> ServerScriptService.Server
    Main.server.luau          starts the services
    RateLimiter.luau          per-player request limits
    Services/
      DataService.luau        load, save, session lock
      EconomyService.luau     cash and upgrades (the only code that changes cash)
      PitService.luau         plots, terrain fill and carve
      ShiftService.luau       shift state machine
      HazardService.luau      hazard timing and judging
      RollService.luau        variants, classes, pity
    Tests/
      RunTests.luau
  Shared/                     -> ReplicatedStorage.Shared
    Net.luau                  remote names and access
    Types.luau
    Config/                   all balance numbers and odds
    Logic/                    pure functions: parry judging, payouts, weighted rolls
  Client/                     -> StarterPlayer.StarterPlayerScripts.Client
    Main.local.luau           starts the controllers
    PlotFinder.luau           finds plots by tag and owner
    CarveLatency.luau         measures bite delay to time the swing
    Controllers/              Input, Dig, Arm, Camera, Hazard, Feedback, Ui
```

Create files when they are needed, not all up front.

## Script Sync (this project does not use Rojo)

Studio Script Sync links the three `src` folders to Studio in both directions.

| File | Becomes |
|---|---|
| `Name.luau` | ModuleScript |
| `Name.server.luau` | Script (server) |
| `Name.local.luau` | LocalScript |
| `Name.client.luau` | Script with Client RunContext. **Do not use here** |

- **Edit scripts as files in `src`.** Never create or edit script source through the Studio MCP, because the two can conflict.
- Do not use Rojo conventions such as `init.luau`, `default.project.json` or `.meta.json`.
- **Never put attributes or tags on scripts.** Script Sync ignores them and they can be lost. Tags on parts, models and UI are fine.
- Never delete or rename `src/Server`, `src/Shared` or `src/Client` while they are syncing.
- Only scripts and folders sync. The map, UI, tags and lighting live in the Roblox place, not in Git.

## Studio MCP

- Use it to inspect the place, run playtests, read output, and add grey-box parts or tags.
- Before changing anything, confirm the open place is **HardHat**.
- Tell Ryan what you changed in the place and remind him to press Ctrl+S.
- Ask before deleting anything in the place.

## Security rules

1. **The server decides everything that matters:** cash, prices, rewards, rolls, damage, cooldowns, timers and shift state.
2. Clients send requests, never results. Treat every remote argument as hostile.
3. Every `OnServerEvent` handler checks, in order: rate limit, argument types, finite numbers (reject NaN and infinity), known ids, player state, then ownership and cost.
4. Rejected requests change nothing. Do not kick for a single bad request, since lag can cause them.
5. Check and deduct cash in one step with no yielding in between. The same goes for paying out a shift.
6. All random rolls happen on the server, using the odds in `Shared/Config`.
7. Server-only code and data never go in `ReplicatedStorage`.
8. Never sell cash, luck or rolls for Robux.
9. Never commit secrets, API keys or cookies.

## Code rules

- Start every file with `--!strict`. Put shared types in `Types.luau`.
- One responsibility per module, with no circular requires. Services expose `Init()` and `Start()`.
- Find world and UI objects with `CollectionService` tags, never hardcoded Workspace paths. Handle objects being added and removed.
- No magic numbers. Balance values go in `Shared/Config`.
- Use the `task` library, not `wait`, `spawn` or `delay`.
- Create remotes on the server from `Net.luau`. Clients use `WaitForChild`.
- Clean up connections, tasks and per-player data on leave and when a shift ends.
- After any yield, check that the player and shift still exist.
- Wrap DataStore calls in `pcall` and follow the saving rules in `GAME.md`.
- Terrain is carved on the server only. The client handles instant visual and sound feedback.
- Use `PascalCase` for modules, functions and types, `camelCase` for variables, and `UPPER_SNAKE_CASE` for constants.
- Comments explain why, not what.

## Testing

- Put judging, payouts and odds in `Shared/Logic` as pure functions with tests in `Server/Tests/RunTests.luau`.
- Run the tests through the MCP in a fresh playtest, because `require` caches old module versions.
- Never report something as tested if it wasn't. Say what still needs a human check, especially game feel.
- Saving can only be tested with Studio API access turned on in the game's security settings.

## Git

- Work on `main`. Remote: `https://github.com/ryanclarke220/hard-hat.git`
- **Do not commit or push until Ryan confirms the feature works in Studio.** Then stage, commit and push.
- Show the list of files before committing. Stage files by name rather than using `git add .`.
- Use conventional commits: `feat:`, `fix:`, `chore:`, `docs:`, `refactor:`, `test:`. One logical change per commit.
- **Keep the `Co-Authored-By` line for Claude on commits it helped with.** Ryan wants AI use to be transparent.
- Commit with the configured Git email. Do not change it.
- `.rbxl` and `.rbxlx` files stay out of Git.
- Never force-push, rewrite pushed history or discard uncommitted work without asking.
- Keep `README.md` current as milestones land.
