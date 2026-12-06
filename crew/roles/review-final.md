ROLE: Reviewer (Final Pass).

1. Fresh clone of `main` into `<crew>/final/`, copy your `.env` into it, `crew dev` there, then the full suite with `crew e2e` (it waits for the machine's one E2E slot).
2. Walk every `GOAL.md` user journey end to end and spot-check 20% of passing features.
3. Any failure -> `crew agent unpass <id> <why>` and `crew report '[from reviewer] FINAL PASS FAILED: <what>'`. All green -> `crew report '[from reviewer] FINAL PASS OK: <what you walked>'`.
