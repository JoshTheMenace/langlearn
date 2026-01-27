# LangLearn - AI-Powered Language Learning App

## Project Overview

LangLearn is a next-generation language learning application built with Flutter (frontend) and Python/FastAPI (backend). It leverages AI for personalized, adaptive learning experiences with full observability via Comet Opik.

**Target**: Hackathon MVP - Simple, functional, well-tested

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    FLUTTER FRONTEND                          │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌─────────────┐  │
│  │  Study   │  │   Chat   │  │ Progress │  │  Settings   │  │
│  │  Screen  │  │  Screen  │  │  Screen  │  │   Screen    │  │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └──────┬──────┘  │
│       └─────────────┴─────────────┴────────────────┘        │
│                         │                                    │
│              ┌──────────┴──────────┐                        │
│              │   API Service Layer │                        │
│              └──────────┬──────────┘                        │
└─────────────────────────┼───────────────────────────────────┘
                          │ HTTP/REST
┌─────────────────────────┼───────────────────────────────────┐
│                    PYTHON BACKEND                            │
│              ┌──────────┴──────────┐                        │
│              │   FastAPI Router    │                        │
│              └──────────┬──────────┘                        │
│       ┌─────────────────┼─────────────────┐                 │
│       │                 │                 │                 │
│  ┌────┴────┐     ┌─────┴─────┐    ┌─────┴─────┐            │
│  │   SRS   │     │    AI     │    │  Learner  │            │
│  │ Engine  │     │   Layer   │    │   Model   │            │
│  └────┬────┘     └─────┬─────┘    └─────┬─────┘            │
│       │                │                │                   │
│       └────────────────┼────────────────┘                   │
│              ┌─────────┴─────────┐                          │
│              │   Comet Opik      │  ← LLM Observability     │
│              │   (Tracing)       │                          │
│              └─────────┬─────────┘                          │
│              ┌─────────┴─────────┐                          │
│              │     SQLite DB     │                          │
│              └───────────────────┘                          │
└─────────────────────────────────────────────────────────────┘
```

---

## The Four Pillars (Hackathon-Simplified)

### Pillar 1: Adaptive SRS Engine

**Goal**: Smart spaced repetition that goes beyond basic SM-2

**Hackathon Scope**:
- FSRS-lite algorithm (simplified Free Spaced Repetition Scheduler)
- Multi-signal tracking: correctness, response time, confidence
- Knowledge graph structure: words → related words → sentences

**Data Model**:
```python
class ReviewItem:
    id: str
    word: str
    reading: str  # pronunciation
    meaning: str
    example_sentence: str

class ReviewSignal:
    item_id: str
    correct: bool
    latency_ms: int
    context: str  # "isolated" | "sentence" | "listening"
    timestamp: datetime

class ItemSchedule:
    item_id: str
    difficulty: float  # 0.0-1.0
    stability: float   # days until 90% recall probability
    due_date: datetime
    review_count: int
```

**API Endpoints**:
```
GET  /api/srs/due          → Get items due for review
POST /api/srs/review       → Submit review result
GET  /api/srs/stats        → Get learning statistics
```

**Key Files**:
- `backend/app/srs/engine.py` - FSRS algorithm implementation
- `backend/app/srs/models.py` - Data models
- `backend/app/srs/router.py` - API endpoints
- `backend/tests/test_srs.py` - Unit tests

---

### Pillar 2: Generative AI Layer

**Goal**: LLM-powered content generation and tutoring

**Hackathon Scope**:
- Sentence generation constrained by user's known vocabulary
- Simple conversation practice (tutor mode)
- Error explanation when user makes mistakes
- Gemini API integration (fast, cost-effective)

**Core Functions**:
```python
@opik.track
async def generate_example_sentences(
    word: str,
    user_level: str,
    known_vocab: list[str],
    count: int = 3
) -> list[str]:
    """Generate contextual example sentences for a word."""
    pass

@opik.track
async def chat_with_tutor(
    message: str,
    conversation_history: list[dict],
    user_level: str,
    target_language: str
) -> TutorResponse:
    """AI tutor conversation with corrections."""
    pass

@opik.track
async def explain_error(
    user_input: str,
    correct_form: str,
    error_type: str
) -> ErrorExplanation:
    """Generate explanation for user's mistake."""
    pass
```

**API Endpoints**:
```
POST /api/ai/generate-sentences  → Generate example sentences
POST /api/ai/chat               → Chat with AI tutor
POST /api/ai/explain-error      → Get error explanation
```

**Key Files**:
- `backend/app/ai/service.py` - AI service with Opik tracing
- `backend/app/ai/prompts.py` - Prompt templates
- `backend/app/ai/router.py` - API endpoints
- `backend/tests/test_ai.py` - Unit tests (mocked LLM)

---

### Pillar 3: Learner Model

**Goal**: Track everything about the learner for personalization

**Hackathon Scope**:
- Knowledge state per item (probability of recall)
- Learning patterns (session length, time of day)
- Error history with categorization
- Simple event stream for analytics

**Data Model**:
```python
class LearnerProfile:
    user_id: str
    target_language: str
    current_level: str  # "beginner" | "intermediate" | "advanced"
    interests: list[str]
    daily_goal_minutes: int

class KnowledgeState:
    user_id: str
    item_id: str
    recall_probability: float
    last_reviewed: datetime
    times_correct: int
    times_incorrect: int
    avg_response_time_ms: int

class LearningEvent:
    user_id: str
    event_type: str  # "review" | "session_start" | "chat" | "error"
    data: dict
    timestamp: datetime
```

**API Endpoints**:
```
GET  /api/learner/profile       → Get learner profile
PUT  /api/learner/profile       → Update profile
GET  /api/learner/knowledge     → Get knowledge state
GET  /api/learner/analytics     → Get learning analytics
```

**Key Files**:
- `backend/app/learner/models.py` - Data models
- `backend/app/learner/service.py` - Business logic
- `backend/app/learner/router.py` - API endpoints
- `backend/tests/test_learner.py` - Unit tests

---

### Pillar 4: Context Engine (Simplified)

**Goal**: Smart notifications and study session optimization

**Hackathon Scope**:
- Optimal study time detection based on history
- Smart session length recommendations
- Streak tracking and motivation
- Due item notifications

**Data Model**:
```python
class StudySession:
    user_id: str
    started_at: datetime
    ended_at: datetime
    items_reviewed: int
    accuracy: float

class StudyRecommendation:
    optimal_time: str  # "morning" | "afternoon" | "evening"
    recommended_duration_minutes: int
    items_due: int
    streak_days: int
```

**API Endpoints**:
```
GET  /api/context/recommendation  → Get study recommendation
GET  /api/context/streak          → Get streak info
POST /api/context/session/start   → Start study session
POST /api/context/session/end     → End study session
```

**Key Files**:
- `backend/app/context/service.py` - Context analysis
- `backend/app/context/router.py` - API endpoints
- `backend/tests/test_context.py` - Unit tests

---

## Technology Stack

### Frontend (Flutter)
```yaml
dependencies:
  flutter: sdk
  # State Management
  flutter_riverpod: ^2.4.0

  # HTTP & API
  dio: ^5.4.0

  # Local Storage
  hive: ^2.2.3
  hive_flutter: ^1.1.0

  # UI Components
  google_fonts: ^6.1.0
  flutter_animate: ^4.5.0

  # Audio (for pronunciation)
  just_audio: ^0.9.36

dev_dependencies:
  flutter_test: sdk
  mockito: ^5.4.4
  build_runner: ^2.4.8
```

### Backend (Python)
```
# requirements.txt
fastapi>=0.109.0
uvicorn>=0.27.0
pydantic>=2.5.0
sqlalchemy>=2.0.0
aiosqlite>=0.19.0

# AI/LLM
google-generativeai>=0.3.0
opik>=1.9.0

# Testing
pytest>=8.0.0
pytest-asyncio>=0.23.0
pytest-cov>=4.1.0
httpx>=0.26.0  # For async test client
```

---

## Comet Opik Integration

### Setup
```python
# backend/app/core/opik_config.py
import opik

def configure_opik():
    """Configure Opik for LLM observability."""
    opik.configure(
        api_key=os.getenv("OPIK_API_KEY"),
        workspace=os.getenv("OPIK_WORKSPACE"),
        # Or for local: use_local=True
    )
```

### Usage Pattern
```python
# backend/app/ai/service.py
import opik
from opik import track

class AIService:

    @track(name="generate_sentences")
    async def generate_sentences(
        self,
        word: str,
        user_level: str,
        known_vocab: list[str]
    ) -> list[str]:
        """Generate sentences - automatically traced by Opik."""
        # LLM call here
        response = await self.llm.generate(...)
        return response.sentences

    @track(name="tutor_chat")
    async def chat(
        self,
        message: str,
        history: list[dict]
    ) -> str:
        """Chat response - traced with full context."""
        # All inputs/outputs logged to Opik
        response = await self.llm.chat(...)
        return response.text
```

### What Gets Traced
- All LLM API calls (input prompts, outputs, latency)
- Token usage and costs
- Error rates and types
- Response quality metrics
- User interaction patterns

### Dashboard Access
- Cloud: https://www.comet.com (free tier available)
- Self-hosted: `localhost:5173` after running `./opik.sh`

---

## Project Structure

```
langlearn/
├── lib/                          # Flutter frontend
│   ├── main.dart
│   ├── app/
│   │   ├── app.dart              # App configuration
│   │   └── router.dart           # Navigation
│   ├── features/
│   │   ├── study/                # Study/review feature
│   │   │   ├── screens/
│   │   │   ├── widgets/
│   │   │   ├── providers/
│   │   │   └── models/
│   │   ├── chat/                 # AI chat feature
│   │   ├── progress/             # Progress tracking
│   │   └── settings/             # User settings
│   ├── core/
│   │   ├── api/                  # API client
│   │   ├── theme/                # App theming
│   │   └── utils/                # Utilities
│   └── shared/
│       ├── widgets/              # Shared widgets
│       └── models/               # Shared models
│
├── test/                         # Flutter tests
│   ├── features/
│   │   ├── study/
│   │   ├── chat/
│   │   └── progress/
│   ├── core/
│   └── widget_test.dart
│
├── backend/                      # Python backend
│   ├── app/
│   │   ├── __init__.py
│   │   ├── main.py               # FastAPI app entry
│   │   ├── core/
│   │   │   ├── config.py         # Configuration
│   │   │   ├── database.py       # Database setup
│   │   │   └── opik_config.py    # Opik setup
│   │   ├── srs/                  # SRS Engine
│   │   │   ├── engine.py
│   │   │   ├── models.py
│   │   │   └── router.py
│   │   ├── ai/                   # AI Layer
│   │   │   ├── service.py
│   │   │   ├── prompts.py
│   │   │   └── router.py
│   │   ├── learner/              # Learner Model
│   │   │   ├── models.py
│   │   │   ├── service.py
│   │   │   └── router.py
│   │   └── context/              # Context Engine
│   │       ├── service.py
│   │       └── router.py
│   ├── tests/                    # Backend tests
│   │   ├── conftest.py
│   │   ├── test_srs.py
│   │   ├── test_ai.py
│   │   ├── test_learner.py
│   │   └── test_context.py
│   ├── requirements.txt
│   └── pytest.ini
│
├── pubspec.yaml                  # Flutter dependencies
├── claude.md                     # This file
├── QUESTIONS.md                  # Open questions
└── README.md                     # Project readme
```

---

## Test-First Development Plan

### Backend Tests (pytest)

**1. SRS Engine Tests** (`test_srs.py`)
```python
class TestFSRSEngine:
    def test_new_item_schedule(self):
        """New items should be scheduled for immediate review."""

    def test_correct_review_increases_interval(self):
        """Correct review should increase the next interval."""

    def test_incorrect_review_resets_interval(self):
        """Incorrect review should decrease/reset interval."""

    def test_response_time_affects_difficulty(self):
        """Slow responses should increase item difficulty."""

    def test_due_items_ordered_by_priority(self):
        """Due items should be ordered by overdue amount."""
```

**2. AI Service Tests** (`test_ai.py`)
```python
class TestAIService:
    def test_generate_sentences_respects_level(self):
        """Generated sentences should match user's level."""

    def test_generate_sentences_uses_known_vocab(self):
        """Sentences should only use known vocabulary + target."""

    def test_chat_maintains_context(self):
        """Chat should reference conversation history."""

    def test_error_explanation_is_helpful(self):
        """Error explanations should be clear and actionable."""
```

**3. Learner Model Tests** (`test_learner.py`)
```python
class TestLearnerModel:
    def test_knowledge_state_updates_on_review(self):
        """Knowledge state should update after review."""

    def test_recall_probability_decays_over_time(self):
        """Recall probability should decrease without review."""

    def test_analytics_calculates_correctly(self):
        """Analytics should aggregate data correctly."""
```

**4. Context Engine Tests** (`test_context.py`)
```python
class TestContextEngine:
    def test_optimal_time_detection(self):
        """Should detect user's optimal study time."""

    def test_session_duration_recommendation(self):
        """Should recommend appropriate session length."""

    def test_streak_tracking(self):
        """Should track consecutive study days."""
```

### Frontend Tests (Flutter)

**1. Widget Tests**
```dart
// test/features/study/study_card_test.dart
void main() {
  testWidgets('StudyCard shows word and meaning', (tester) async {
    // Test card displays correctly
  });

  testWidgets('StudyCard responds to tap', (tester) async {
    // Test interaction
  });
}
```

**2. Provider Tests**
```dart
// test/features/study/study_provider_test.dart
void main() {
  test('StudyProvider loads due items', () async {
    // Test state management
  });

  test('StudyProvider submits review', () async {
    // Test review submission
  });
}
```

**3. Integration Tests**
```dart
// integration_test/app_test.dart
void main() {
  testWidgets('Complete study flow', (tester) async {
    // Test full study session flow
  });
}
```

---

## Implementation Phases

### Phase 1: Foundation (Day 1 Morning)
- [ ] Set up backend project structure
- [ ] Set up database models
- [ ] Implement basic CRUD for vocabulary items
- [ ] Write tests for database operations
- [ ] Configure Opik integration

### Phase 2: SRS Engine (Day 1 Afternoon)
- [ ] Implement FSRS algorithm
- [ ] Create review endpoints
- [ ] Write comprehensive SRS tests
- [ ] Test with sample data

### Phase 3: AI Integration (Day 1 Evening)
- [ ] Set up Gemini API client
- [ ] Implement sentence generation
- [ ] Implement tutor chat
- [ ] Add Opik tracing to all AI calls
- [ ] Write AI service tests (mocked)

### Phase 4: Flutter Frontend (Day 2 Morning)
- [ ] Set up Flutter project structure
- [ ] Create study screen UI
- [ ] Implement API client
- [ ] Connect to backend
- [ ] Write widget tests

### Phase 5: Learner Model & Context (Day 2 Afternoon)
- [ ] Implement learner profile
- [ ] Add analytics endpoints
- [ ] Implement session tracking
- [ ] Write model tests

### Phase 6: Polish & Demo (Day 2 Evening)
- [ ] End-to-end testing
- [ ] Fix bugs
- [ ] Prepare demo data
- [ ] Create demo script

---

## API Quick Reference

### Base URL
- Local: `http://localhost:8000/api`
- All endpoints return JSON

### Authentication (Simplified for Hackathon)
- Use `X-User-ID` header for user identification
- No JWT/OAuth for MVP

### Common Response Format
```json
{
  "success": true,
  "data": { ... },
  "error": null
}
```

### Error Format
```json
{
  "success": false,
  "data": null,
  "error": {
    "code": "ITEM_NOT_FOUND",
    "message": "The requested item does not exist"
  }
}
```

---

## Environment Variables

### Backend
```bash
# .env
DATABASE_URL=sqlite+aiosqlite:///./langlearn.db
GEMINI_API_KEY=your-api-key-here
OPIK_API_KEY=your-opik-key  # Or use OPIK_USE_LOCAL=true
OPIK_WORKSPACE=your-workspace
DEBUG=true
```

### Frontend
```dart
// lib/core/config.dart
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8000/api',
);
```

---

## Running the App

### Backend
```bash
cd backend
python -m venv venv
source venv/bin/activate  # Windows: venv\Scripts\activate
pip install -r requirements.txt
uvicorn app.main:app --reload
```

### Frontend
```bash
flutter pub get
flutter run
```

### Tests
```bash
# Backend
cd backend
pytest -v --cov=app

# Frontend
flutter test
```

---

## Key Design Decisions

1. **SQLite for MVP**: Simple, no external database needed
2. **Riverpod for State**: Modern, testable state management
3. **FSRS-lite**: Proven algorithm, simpler than full FSRS
4. **Gemini API**: Fast, cost-effective for hackathon budget
5. **Opik Tracing**: Full observability without complex setup
6. **Test-First**: Every feature has tests before implementation

---

## Resources

- [Opik Documentation](https://www.comet.com/docs/opik/)
- [Opik GitHub](https://github.com/comet-ml/opik)
- [FSRS Algorithm](https://github.com/open-spaced-repetition/fsrs4anki)
- [Flutter Riverpod](https://riverpod.dev/)
- [FastAPI](https://fastapi.tiangolo.com/)
- [Gemini API](https://ai.google.dev/)
