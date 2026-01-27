# Open Questions & Clarifications Needed

## Target Language

1. **Which language(s) should be supported initially?**
   - Japanese (as implied by examples in spec)?
   - Spanish, French, other languages?
   - Should the architecture support multiple languages from the start?

2. **What script systems need support?**
   - Latin alphabet only?
   - CJK characters (Chinese, Japanese, Korean)?
   - Arabic/Hebrew (RTL support)?

## Content & Data

3. **Where does the initial vocabulary/content come from?**
   - Pre-seeded database with common words?
   - User-imported content (Anki decks, CSV)?
   - AI-generated on demand?
   - Combination?

4. **What level of content is needed for MVP demo?**
   - Number of vocabulary items (50? 100? 500?)
   - Should we use real language data or placeholder?

## AI Integration

5. **Gemini API specifics:**
   - Which Gemini model? (gemini-pro, gemini-1.5-flash, etc.)
   - Do you have an API key ready?
   - Budget constraints for API calls during hackathon?

6. **AI feature priority for hackathon:**
   - All three features (sentences, chat, error explanation)?
   - Or focus on one/two for polish?

## User Experience

7. **Audio/pronunciation:**
   - Text-to-speech for word pronunciation?
   - Voice input for speaking practice?
   - Neither (text only for MVP)?

8. **User onboarding:**
   - Full placement test?
   - Simple level selection?
   - Skip entirely (assume beginner)?

## Opik Integration

9. **Opik deployment preference:**
   - Comet.com cloud (simpler, requires account)?
   - Self-hosted locally (more control, more setup)?
   - Do you have a Comet account/API key?

10. **What metrics matter most for demo?**
    - Latency tracking?
    - Token usage/cost?
    - User satisfaction scores?
    - Error rates?

## Testing Scope

11. **What level of test coverage is expected?**
    - Unit tests for all business logic?
    - Integration tests for API endpoints?
    - End-to-end tests for critical paths?
    - All of the above?

12. **Should tests use real AI or mocked responses?**
    - Mocked for speed/cost?
    - Some real calls for validation?

## Deployment & Demo

13. **How will the app be demonstrated?**
    - Local development only?
    - Deployed to cloud (which provider)?
    - Physical device or emulator?

14. **Demo scenario:**
    - Pre-configured user with progress history?
    - Fresh user going through onboarding?
    - Both?

## Technical Decisions

15. **Backend database:**
    - SQLite as specified (simplest)?
    - PostgreSQL if cloud deployment needed?
    - Firebase if real-time sync desired?

16. **State management preference:**
    - Riverpod (as suggested)?
    - Provider (simpler)?
    - BLoC (if you're familiar)?
    - GetX (rapid development)?

---

## Assumptions Made (Confirm or Correct)

Based on the spec, I'm assuming:

1. **Japanese is the primary target language** - Examples use Japanese
2. **Single user for MVP** - No auth system needed
3. **SQLite database** - Simple, local storage
4. **Gemini API** - For AI features
5. **Opik cloud** - For observability (free tier)
6. **Mobile-first** - Flutter Android as primary target
7. **~100 vocabulary items** - Enough for demo
8. **Mocked AI in tests** - Real AI for integration tests only
9. **Test coverage: 80%+** - For core business logic
10. **2-day hackathon timeline** - Prioritize working MVP over features

---

## Priority Decisions Needed

### Must Decide Before Starting:

| Question | Options | Recommendation |
|----------|---------|----------------|
| Target language | Japanese / Spanish / Generic | Japanese (matches spec examples) |
| Gemini model | gemini-1.5-flash / gemini-pro | gemini-1.5-flash (faster, cheaper) |
| Opik setup | Cloud / Local | Cloud (simpler) |
| Audio features | Yes / No | No (simplify MVP) |
| Placement test | Full / Simple / None | Simple (3 questions) |

### Can Decide During Development:

- Exact UI styling
- Animation details
- Specific prompt tuning
- Analytics dashboard layout

---

## Action Items After Answers

Once questions are answered, I will:

1. Finalize database schema
2. Create seed data for chosen language
3. Configure API keys in environment
4. Begin test-first implementation

Please review and provide answers to prioritized questions (especially #1, #5, #6, #9).
