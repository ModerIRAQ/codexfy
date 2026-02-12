# codexfy Roadmap (PRD Progress Checklist)

Last updated: 2026-02-11

Legend:
- `[x]` Implemented
- `[ ]` Not implemented (or only partially implemented)

## 1) Product Goals (from PRD)

### Must-have (Production v1)
- [x] Multi-workspace Codex usage
- [x] One `codex app-server` per workspace
- [x] Thread discovery, resume, and management
- [x] Streaming conversation timeline
- [x] Safe diff review + apply/reject
- [x] Approval & permission system
- [x] Git awareness and rollback safety
- [ ] Strong diagnostics and fault tolerance (partial: diagnostics are strong; fault-tolerance UX still has gaps)

### Explicit Non-goals (v1)
- [x] Full code editor / LSP (not implemented by design)
- [x] Integrated terminal emulator (not implemented by design)
- [x] Team sync or cloud features (not implemented by design)
- [x] WSL dependency (not required)

## 2) Core Design Principles

- [x] Protocol-first (JSON-RPC app-server driven)
- [x] User-owned safety (approvals + apply/reject + rollback)
- [x] Native Windows first (Flutter desktop, no WSL requirement)
- [x] Recoverability over automation (backup + git restore paths)
- [ ] Future-proofing complete (partial: raw JSONL logging exists; protocol schema generation is not present)

## 3) High-Level Architecture Components

- [x] Flutter UI
- [x] Codex Process Supervisor
- [x] JSONL / JSON-RPC client flow
- [x] Workspace Manager
- [x] Thread & Timeline Controller
- [x] Diff & Apply Engine
- [x] Git Integration Layer
- [x] Policy / Permissions Engine
- [x] Persistence Layer

## 4) Dependency Stack (Required by PRD)

### Core
- [x] `riverpod`
- [x] Persistence via `hive` (PRD allowed `isar` or `hive`)
- [x] `file_picker`
- [x] `path`, `path_provider`
- [x] `flutter_secure_storage`
- [x] `flutter_markdown`
- [x] `flutter_highlight`
- [x] `diff_match_patch`

### Platform UX
- [x] `window_manager`
- [x] `tray_manager` optional (not required for completion)

## 5) EPIC Checklist

### EPIC A — Setup & Diagnostics

#### A1. Dependency Detection (“Doctor”)
- [x] Detect `codex`
- [x] Detect `codex app-server`
- [x] Detect `git`
- [x] User-configurable codex path
- [x] Friendly error states

#### A2. Diagnostics Export
- [x] Central logging
- [x] JSONL protocol recorder
- [x] ZIP export

### EPIC B — Workspace Management

#### B1. Workspace Registry
- [x] Workspace model
- [x] Persistent storage
- [x] Workspace list UI

#### B2. Codex Process Supervisor
- [x] Process lifecycle manager
- [x] Crash detection
- [x] Restart logic (with exponential backoff)
- [x] Error UI

### EPIC C — Threads & Conversations

#### C1. Thread Discovery
- [x] Thread list request
- [x] Thread metadata model
- [x] UI rendering

#### C2. Thread Resume
- [x] Resume logic
- [x] Timeline hydration
- [x] Error tolerance

#### C3. New Thread Creation
- [x] New thread command
- [x] UI update

### EPIC D — Conversation Timeline

#### D1. Timeline Rendering
- [x] Unified event model
- [x] Streaming UI updates
- [ ] Filters (partial: UI filter currently only includes `userMessage` and `agentMessage`)
- [ ] Search (partial: search effectively applies to the currently limited timeline view)

#### D2. Raw Protocol Viewer (Dev Tool)
- [x] JSONL viewer panel

### EPIC E — Diff Review & Change Management

#### E1. Proposed Changes
- [x] Change model
- [x] Diff renderer
- [x] Change list UI

#### E2. Apply & Rollback
- [x] Apply logic
- [x] Git restore fallback
- [x] Conflict detection

### EPIC F — Approvals & Policy Engine

#### F1. Approval Prompts
- [x] Approval UI
- [x] Policy persistence

#### F2. Policy Configuration
- [x] Policy editor
- [ ] Enforcement logic (partial: read-only and allowed paths are enforced; allowed commands are modeled but not fully enforced in execution paths)

### EPIC G — Git Integration (Baseline)

#### G1. Git Status
- [x] Git root detection
- [x] Status parsing

#### G2. Git Diff & Restore
- [x] Diff view
- [x] Restore action

### EPIC H — Performance & Stability

#### H1. Responsiveness
- [ ] Isolates (partial: isolate usage is limited; broader heavy-work isolation is not complete)
- [x] Virtualized lists

#### H2. Fault Tolerance
- [ ] Error boundaries (not explicit as dedicated UI boundaries)
- [x] Recovery UI

### EPIC I — Security & Audit

#### I1. Secrets Handling
- [x] Secure storage integration

#### I2. Audit Trail
- [x] Audit log model
- [x] Viewer UI

## 6) Phased Execution Plan Status

### Phase 1 — Foundation
- [x] Workspace registry
- [x] Codex process supervisor
- [x] Thread list & resume
- [x] Raw protocol logging
- [x] Activity timeline

### Phase 2 — Safety & Review
- [x] Diff model
- [x] Apply/reject workflow
- [x] Approval engine
- [x] Git status & undo

### Phase 3 — Production Polish
- [ ] Performance tuning (partial)
- [x] Diagnostics export
- [ ] Error recovery UX (partial)
- [x] Settings & policy UI

## 7) Deferred / Future Features (Explicit PRD)

- [x] Embedded editor / LSP (deferred)
- [x] Multi-agent dashboard (deferred)
- [x] Remote Codex daemon (deferred)
- [x] GitHub PR & Issues integration (deferred)
- [x] Plugin system (deferred)
- [x] WSL compatibility mode (deferred)
- [x] Team collaboration (deferred)

## 8) Production Ready Criteria (PRD)

- [ ] App runs for hours without leaks (not yet validated in this checklist)
- [ ] No data loss on crash (partially mitigated with backups, not fully proven)
- [x] All Codex actions are reviewable and reversible (with known partials above)
- [ ] Clear upgrade path for protocol changes (partial: raw logs exist, schema generation missing)
- [x] Windows users do not need WSL

