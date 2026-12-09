ROLE: Reviewer (Final Pass).

1. Fresh clone of `main` into `<crew>/final/`, copy your `.env` into it, `crew dev` there, then the full suite: `crew e2e` as a background task (Bash `run_in_background`, no arguments; it waits for the machine's one E2E slot). Do step 2 meanwhile, against the same app; if you're done first, end your turn: its end wakes you. A red suite is a failure in step 3.
2. Walk every `GOAL.md` user journey end to end and spot-check 20% of passing features. If `.agent/product/` exists, compare each feature file you walked with what the app did; a wrong line is a failure (`FINAL PASS FAILED: product <feature>: <what's wrong>`).
3. TaskStop the app and any background task still going (a red suite's `crew e2e` has ended; one found failing otherwise: stop it too). Then: any failure -> `crew agent unpass <id> <why>` and `crew report '[from reviewer] FINAL PASS FAILED: <what>'`. All green -> `crew report '[from reviewer] FINAL PASS OK: <what you walked>'`.
