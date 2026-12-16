# 스니펫 AI (Snippet AI) — 멀티모달 팩트체크 & 뉴스 큐레이션 에이전트

**스니펫 AI(Snippet AI)**는 국내 주요 언론사의 실시간 뉴스를 병렬 수집·큐레이션하고, **Google Gemini 2.5 Flash**의 비전(Vision) 및 도구 호출(Function Calling) 기능을 결합해 **스크린샷·이미지 기반 멀티모달 팩트체크**와 자율형 뉴스 리서치를 수행하는 Flutter 모바일 AI 에이전트 애플리케이션입니다.

---

## 1. 서비스 개요 및 구성

### 서비스 개요
기존 모바일 뉴스 앱은 사용자가 직접 검색어를 입력하고 여러 기사를 번갈아 읽으며 사실 여부를 판단해야 하는 수동적 탐색 구조를 가지고 있습니다. **스니펫 AI**는 이 과정을 **자율형 모바일 AI 에이전트**로 전환하여, 사용자가 SNS나 메신저에서 접한 뉴스 캡처 이미지·통계 스크린샷을 첨부하거나 자연어로 질문하면 AI가 스스로 관련 언론 보도를 검색·대조하고 핵심 기사를 북마크까지 자동 정리해 주는 서비스입니다.

### 화면 및 기능 구성 (4개 핵심 탭)
| 탭 구성 | 주요 기능 | 세부 설명 |
| :--- | :--- | :--- |
| **홈** | 실시간 뉴스 큐레이션 & 통합 검색 | 연합뉴스, SBS, 한국경제 등 9개 주요 언론사의 공식 RSS 피드를 7개 카테고리(`전체`, `산업/테크`, `경제/증시`, `게임/콘텐츠`, `우주/과학`, `건강/라이프`, `국제/세계`)별로 병렬 수집하고, 실시간 키워드 통합 검색 및 기사 원문·취재 사진 파싱 제공 |
| **AI 에이전트** | 멀티모달 팩트체크 & 자율 실행 | 갤러리 스크린샷 첨부(`image_picker`) 시 이미지 속 주장·수치를 판독한 뒤 실시간 뉴스 검색·원문 읽기 도구를 연속 호출해 `[핵심 주장 / 언론 보도 교차 검증 / 팩트체크 판정]` 리포트 생성 및 중요 기사 자동 북마크 |
| **북마크** | 사용자 활동 통합 보관함 | AI 에이전트가 자동 저장한 기사 및 사용자가 직접 북마크·좋아요·댓글을 남긴 기사를 세그먼트 탭별로 분류 관리하고 상세 원문으로 즉시 이동 |
| **설정** | 계정·API 키 보안 및 앱 환경설정 | Google 로그인 및 게스트 둘러보기 전환, 기기 로컬 저장소 기반 Gemini API 키 등록 및 원클릭 초기화, 다크 모드 전환, 속보 알림 미리보기 제공 |

---

## 2. 서비스 개발 계획

* **1단계: 핵심 뉴스 엔진 구축 및 계층형 모듈화 (완료)**
  * 단일 파일(`main.dart`) 구조를 `screens`, `services`, `widgets`, `utils` 계층으로 분리하여 유지보수성과 기능 확장성 확보
  * 9개 주요 언론사 RSS 병렬 수집, 실시간 뉴스 통합 검색, HTML 본문 및 취재 이미지 자동 추출 파이프라인 구현
* **2단계: Function Calling 기반 자율형 AI 에이전트 탑재 (완료)**
  * Gemini 2.5 Flash API의 도구 호출(Function Calling)을 연동하여 AI가 상황에 따라 앱 내부 기능(`get_topic_news`, `search_news`, `read_article_detail`, `save_article_bookmark`, `get_saved_bookmarks`)을 최대 5단계 루프로 자율 조합 실행하도록 설계
  * 에이전트가 실행한 단계(`에이전트 검증 단계`)와 근거 기사 카드를 UI에 투명하게 시각화
* **3단계: 멀티모달 팩트체크 확장 및 API 키 보안 고도화 (완료)**
  * `image_picker` 기반 스크린샷 첨부 및 Base64 `inlineData` 멀티모달 입력 파이프라인 구축
  * BYOK(Bring Your Own Key) 방식을 적용해 API 키를 소스 코드가 아닌 기기 로컬 저장소(`SharedPreferences`)에만 보관하고, 설정 화면에서 언제든 **API 키 초기화**가 가능하도록 보안 강화
* **4단계: 향후 고도화 계획 (예정)**
  * 언론사별 논조 대조(`compareMediaPerspectives`) 기능을 에이전트 도구로 추가하여 동일 이슈에 대한 매체별 시각 차이 자동 브리핑
  * 음성 입력(STT) 및 음성 요약 브리핑(TTS)을 결합한 이동 중 핸즈프리 뉴스 에이전트 모드 지원

---

## 3. 아키텍처 설계안

### 전체 시스템 아키텍처
```text
+-------------------------------------------------------------------------+
|                    Presentation Layer (Flutter Cupertino UI)            |
|  [홈/검색 탭]          [AI 팩트체크 에이전트 탭]     [북마크/설정 탭]     |
|  HomeSearchScreen      AgentChatPage (ImagePicker)   Bookmark/Settings  |
+------------------------------------+------------------------------------+
                                     |
                                     v
+-------------------------------------------------------------------------+
|               Agent Orchestration Layer (NewsAgentService)              |
|  • Multimodal Input Encoder (Screenshot Image -> Base64 inlineData)     |
|  • Multi-Step Function Calling Loop (최대 5단계 자율 도구 실행 루프)     |
|  • Tool Registry:                                                       |
|    [get_topic_news] [search_news] [read_article_detail]                 |
|    [save_article_bookmark] [get_saved_bookmarks]                        |
+-------------------+---------------------------------+-------------------+
                    |                                 |
                    v                                 v
+-----------------------------------+ +-----------------------------------+
|   Domain & Data Layer (Local)     | |        External Cloud APIs        |
|  • NewsService                    | |  • Google Gemini 2.5 Flash API    |
|    - 9개 언론사 RSS 병렬 수집      | |    (Vision + Function Calling)    |
|    - 실시간 검색 & HTML 원문 파싱  | |  • 9개 주요 언론사 RSS / 웹 서버  |
|  • LocalStorageService            | |  • Google Sign-In OAuth           |
|    - API 키, 북마크, 활동 영구저장 | |                                   |
+-----------------------------------+ +-----------------------------------+
```

### 멀티모달 팩트체크 에이전트 실행 흐름
1. **멀티모달 입력 수집:** 사용자가 뉴스 캡처 이미지(스크린샷)를 첨부하고 전송하면 이미지를 Base64로 인코딩하여 텍스트 프롬프트와 함께 Gemini 2.5 Flash에 전달합니다.
2. **시각 판독 및 도구 선택:** 모델이 이미지 내 핵심 주장·날짜·수치를 추출한 뒤, 사실 검증을 위해 `search_news` 도구 호출(`functionCall`)을 반환합니다.
3. **실시간 보도 교차 검증:** 앱의 `NewsService`가 실시간 언론 보도를 검색해 결과(`functionResponse`)를 모델에 전달하며, 세부 수치 대조가 필요한 경우 `read_article_detail` 도구를 추가 호출해 기사 원문까지 확인합니다.
4. **구조화 판정 및 후속 실행:** 검증이 완료되면 `[이미지 속 핵심 주장 / 언론 보도 교차 검증 / 팩트체크 판정]` 형식의 요약 리포트와 함께 검증에 활용된 원문 기사 카드를 채팅 화면에 렌더링합니다.

---

## 4. 기대효과

* **정보 신뢰성 제고 및 허위·과장 정보 대응:** SNS나 메신저로 유포되는 단편적 캡처 이미지 한 장만으로도 공신력 있는 주요 언론사의 실제 보도와 즉시 대조할 수 있어, 사용자의 팩트체크 소요 시간을 획기적으로 단축합니다.
* **모바일 환경에 최적화된 Zero-Click 사용자 경험:** 작은 모바일 화면에서 여러 검색어를 입력하고 기사 링크를 일일이 여닫던 반복 조작을 자연어 및 이미지 기반의 단일 에이전트 대화 흐름으로 대체합니다.
* **플러그인형 에이전트 확장이 가능한 모듈 구조:** UI 계층과 에이전트 실행 루프(`NewsAgentService`), 데이터 수집 계층(`NewsService`)이 분리되어 있어 향후 새로운 분석 도구를 기존 화면 코드 수정 없이 손쉽게 추가할 수 있습니다.
* **안전한 오픈소스 배포 및 개인정보 보호:** 사용자의 Gemini API 키와 활동 기록이 외부 중계 서버가 아닌 기기 내부(`SharedPreferences`)에만 저장되고 원클릭 초기화가 가능해, GitHub 공개 및 포트폴리오 배포 시 보안 위험을 원천 차단합니다.

---

## 5. 기술 스택 및 프로젝트 구조

### 기술 스택
* **Framework & UI:** Flutter, Dart, Cupertino Design System
* **AI & Multimodal:** Google Gemini 2.5 Flash API (`generateContent`, Vision `inlineData`, Function Calling)
* **Networking & Parsing:** `http`, `xml` (RSS 파싱), `html` (기사 본문 및 취재 이미지 스크래핑)
* **Device & Auth:** `image_picker` (갤러리 스크린샷 첨부), `shared_preferences` (로컬 영구 저장), `google_sign_in`

### 디렉터리 구조
```text
lib/
├── main.dart                              # 앱 진입점, 인증(Google/게스트), 4개 하단 탭 내비게이션
├── utils/                                 # XML/HTML 파싱 및 공통 유틸리티
├── services/
│   ├── news_service.dart                  # 9개 언론사 RSS 병렬 수집, 실시간 검색, 원문/사진 파싱
│   ├── storage_service.dart               # SharedPreferences 기반 API 키, 북마크, 활동, 테마 저장
│   └── agent_service.dart                 # Gemini 2.5 Flash 멀티모달 비전 + Function Calling 루프
├── widgets/
│   └── news_widgets.dart                  # 공통 뉴스 카드, 썸네일, 상세 기사 뷰어
└── screens/
    ├── home_search_screen.dart            # 카테고리별 뉴스 피드 및 통합 검색 화면
    ├── agent_screen.dart                  # 멀티모달 팩트체크 AI 에이전트 채팅 및 이미지 첨부 화면
    └── bookmark_settings_screen.dart      # 북마크·좋아요·댓글 보관함 및 설정(API 키 초기화) 화면
```

---
