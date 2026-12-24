---
name: systematic-debugging
description: Use when the cause of a bug, test failure or unexpected behaviour is not obvious, or when a fix has already failed.
---

# Systematic Debugging

Find the cause before changing code. A fix you cannot explain usually moves the problem somewhere else.

1. **Reproduce it.** Get the smallest reliable trigger, and read the whole error. If it will not reproduce, collect more evidence rather than guessing.
2. **Narrow it down.** Look at recent changes, and compare with a similar case that works. In a system with several parts, log what crosses each boundary once and see where it goes wrong. Trace a bad value back to where it starts.
3. **Test one explanation.** State what you think is wrong and what you would see if you were right. Check that with the cheapest experiment, changing one thing at a time.
4. **Fix the cause.** Add a test that fails without the fix where that is practical (`mvp:test-driven-development`). Confirm the original symptom is gone and nothing nearby broke.

When there are several plausible causes, or the search means reading a lot of logs or code, send a subagent after each one and keep only the findings.

**If two or three fixes have failed, stop adding more.** Your picture of the system is probably wrong. Go back to the evidence and question the design. Bring the user in if the real fix is a design change.

If it is urgent, a workaround is fine. Call it one, and say what is still unknown.

## Techniques in this directory

- `root-cause-tracing.md` — trace a bad value back through the call stack
- `defense-in-depth.md` — add validation at several layers once the cause is known
- `condition-based-waiting.md` — replace arbitrary timeouts with condition polling
- `find-polluter.sh` — find which test pollutes shared state
