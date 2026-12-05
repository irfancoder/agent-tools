
## UI & Design Rules
- **Lead:** First UI item in `feature_list.json` is the `DESIGN.md` design ticket (`parallel_ok: false`); all UI features depend on it.
- **Builder:** Follow locked `apps/web/DESIGN.md` and `.agent/COMPONENTS.md`. Design ticket uses `/impeccable` (route its questions via `crew ask`).
- **Reviewer:** Check the gate's `impeccable detect` output (`detect` in its JSON) and desktop/375px/keyboard states during the Playwright walk.
