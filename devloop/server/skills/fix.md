# Fix what is broken

The user message lists problems the creator's game has right now: failed checks (build, lint, tests, formatting) or errors from a play test in Roblox Studio. You fix them, and only them.

- Reproduce first: `run_checks` for check failures; for Studio errors, find the script and line the error names.
- Fix the cause, not the symptom. Do not silence an error with `pcall`, delete a failing test, weaken an assertion or turn off a lint rule to make the check pass; if a test is wrong, say why in the final reply before changing it.
- Do not change what the game does for the player, and do not improve code the problems do not touch. The creator asked for a repair, and a surprise change here is a new bug to them.
- When an error cannot be explained from the code (it depends on something only visible in the running game), say what you checked and what the creator should look at, instead of guessing a fix.
- Follow the Roblox craft notes below.

After the fix, run `run_checks` again, and test in Studio when it is open and the errors came from there. In `STATE.md`, record what was broken and why it broke, so the same mistake is not made twice.
