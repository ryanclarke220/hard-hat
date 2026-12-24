---
name: wrap-up
description: Test, check against GAME.md, update the README status, then commit and push once Ryan approves.
disable-model-invocation: true
---

1. **Test:** confirm the open place is **HardHat**, then run `Server/Tests/RunTests.luau` through the MCP in a fresh playtest. If Ryan is already playtesting, ask before stopping it. Report the passed and failed counts. If tests fail or can't run, say so and stop.
2. **Compare:** check the changes (`git status`, `git diff` and new files) against the `GAME.md` sections they touch. List any gaps, and anything not tested. Don't fix gaps without asking.
3. **README:** update the status in `README.md`. Only mark a milestone done if Ryan has confirmed it works in Studio.
4. **Show:** list the files to commit, the README change and the proposed commit message(s). Remind Ryan to press Ctrl+S if the place changed.
5. **Wait for Ryan's OK.** Then stage those files by name, commit, push, and confirm that `main` matches GitHub.

Follow the Git rules in `CLAUDE.md`.
