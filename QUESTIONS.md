# Open Questions & Clarifications Needed

## Resolved Questions

| Question | Answer |
|----------|--------|
| Target language? | Generic - support any language |
| Need separate backend? | No - all-in-Flutter |
| Opik integration? | Yes - REST API directly from Flutter (sponsor requirement) |
| SRS algorithm? | FSRS via dart-fsrs package |
| Audio/voice? | Yes - Gemini Live API for realtime voice + TTS |
| Vocabulary source? | Download when user selects language |

---

## Remaining Questions

### API Keys & Accounts (Need Before Development)

1. **Gemini API Key**
   - Do you have one from [AI Studio](https://aistudio.google.com/app/apikey)?
   - Or should we use Firebase AI Logic (requires Firebase project)?

2. **Opik/Comet Account**
   - Do you have an account at [comet.com](https://www.comet.com)?
   - Need API key and workspace name for tracing

3. **Firebase Project**
   - Gemini Live API works best through Firebase AI Logic
   - Do you have a Firebase project, or should we create one?

### Vocabulary Data

4. **Vocabulary source for MVP**
   - Option A: Create a simple JSON file with ~50-100 words per language
   - Option B: Use an existing open-source word list (e.g., from Tatoeba, Wiktionary)
   - Option C: Generate vocabulary on-demand with Gemini
   - Which approach do you prefer?

5. **Initial languages for demo**
   - Should we pre-create vocab packs for specific languages?
   - Suggested: Spanish, French, Japanese (diverse scripts)

### Testing Scope

6. **Test coverage expectations**
   - Unit tests for all business logic? (SRS, Learner, Context)
   - Widget tests for UI components?
   - Integration tests for full flows?
   - All of the above?

7. **Mocked vs Real AI in tests**
   - Mock all Gemini calls for speed/cost? (Recommended)
   - Some real calls for validation?

### UI/UX

8. **Design style preference**
   - Material 3 default?
   - Custom theme colors?
   - Any reference apps you like?

---

## Assumptions (Will Proceed Unless You Say Otherwise)

1. **Material 3 Design** - Using Flutter's default Material 3 theming
2. **Mock AI in Tests** - All Gemini calls mocked for test speed
3. **80%+ Test Coverage** - On core business logic (SRS, Learner, Context)
4. **Spanish as Demo Language** - First vocab pack created for Spanish
5. **~100 Vocabulary Items** - Per language pack for MVP
6. **SQLite + Hive** - For local storage (no cloud sync for MVP)

---

## Action Items for You

Before I can start implementation, please provide:

- [ ] Gemini API key (or confirm Firebase project setup)
- [ ] Opik API key + workspace name
- [ ] Vocabulary preference (A, B, or C from question 4)
- [ ] Any test coverage preferences

Once I have these, I can begin Phase 1 (Foundation setup).
