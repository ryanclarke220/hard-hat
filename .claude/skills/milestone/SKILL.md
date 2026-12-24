---
name: milestone
description: Plan one milestone from GAME.md and wait for approval before building.
argument-hint: <number>
disable-model-invocation: true
---

Plan milestone $ARGUMENTS. If no number was given, ask for one. Do not build anything yet.

1. List the headings in `GAME.md`. Read only this milestone's row in the build order and the sections it needs.
2. Confirm the Studio MCP is connected and the open place is **HardHat**. If not, tell Ryan and stop.
3. Search `src` for the code this milestone touches, and read only that.
4. Write a short plan:
   - What is in and out of scope
   - Files to add or change, and any parts to add to the place
   - Small build steps, in order
   - "Done when" checks: the one from `GAME.md`, split into what Claude can test and what Ryan must judge
   - Any conflict with `GAME.md`, or decision Ryan needs to make
5. Wait for Ryan to approve the plan before changing any files or the place.
