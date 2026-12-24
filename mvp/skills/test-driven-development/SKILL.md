---
name: test-driven-development
description: Use when adding or changing logic whose behaviour a test can pin down, and when fixing a bug that can be reproduced. Not for styling, copy, configuration or throwaway code.
---

# Test-Driven Development

For logic, write the test first and watch it fail. A test you have never seen fail may not be testing anything.

1. **Red.** Write one test for the next behaviour. Run it, and check it fails because the behaviour is missing, not because of a typo or setup error.
2. **Green.** Write the simplest code that passes. Run it with its neighbours.
3. **Tidy.** Clean up with the tests green, then take the next behaviour.

For a bug, the first test reproduces it.

If code already exists without a test, keep the code. Add the test, then break the behaviour for a moment to see the test fail.

## Where it fits

- **Yes:** business rules, parsing, state, data access, API behaviour, regressions.
- **Usually not:** layout and styling (check them in a browser), copy, configuration, generated code, prototypes. Test the logic behind a UI, not its appearance.

Follow the project's existing test style and coverage. If it has no tests, add them where a mistake would be costly.

## Good tests

- Each checks one behaviour, through the public interface, with a name that says what should happen.
- They use real code. Mock only what is slow, external or nondeterministic.
- They would survive a refactor that keeps behaviour the same.

`writing-good-tests.md` goes deeper on mocks and test design.
