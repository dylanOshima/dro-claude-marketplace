---
name: verification-before-completion
description: Use when reporting that work is done, fixed or passing, especially when relaying results from subagents. Keeps claims tied to what was actually run.
---

# Verification Before Completion

Say only what you know from this session, and say how you know it.

- **Check the claim itself.** A bug is fixed when the original symptom is gone. A build works when the build ran. A passing linter says nothing about either.
- **Use real numbers.** Quote test counts, timings and coverage only from output you have seen, and name the command. If you did not run it, say so.
- **Check where it will be used.** The usual misses are at the edges: the deployed site, the real device, the browser, the merged branch. If you could not check there, say that.
- **Relay, don't upgrade.** A subagent's report is its claim. Check the merged result once, and pass on what it said it did not check.

One check of the final state is enough. Do not re-run what you have already seen pass on the same code.
