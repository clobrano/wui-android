# PRD Clarifying Questions: WUI Android

> Please answer the questions below by editing this file directly (write your answers after each question).
> When done, let the assistant know so it can generate the PRD.

---

## 1. Target User & Use Case

**Q1.** Who is the primary user of this app?
- A) Power user who already uses Taskwarrior/WUI on desktop and wants mobile parity
- B) New Taskwarrior user who wants a mobile-first experience
- C) Both equally

**Your answer:** C

---

**Q2.** How do you expect to have the `task` binary available on Android?
- A) Via **Termux** — the app will call out to Termux's `task` binary using inter-process communication or a shared storage path
- B) Via **a bundled/sideloaded binary** — the APK ships with a compiled ARM `task` binary it runs internally
- C) I'm open to either; please recommend the best approach
- D) Other (describe below)

**Your answer:** B

---

## 2. Feature Scope

**Q3.** WUI has many features. For the Android version, which of the following should be included at launch (check all that apply, or just say "all"):
- A) Task list with configurable columns and color-coded urgency/priority/due status
- B) Multiple named tabs/sections with per-tab Taskwarrior filter strings
- C) Project and tag **grouping views** with completion percentages
- D) Task **detail view** showing all metadata, annotations, and dependencies
- E) Inline task **creation and modification** using Taskwarrior syntax
- F) **Date picker** (calendar UI for due/scheduled fields)
- G) **Multi-select** and batch operations (done/delete/annotate multiple tasks at once)
- H) **Filter/search bar** with history (raw Taskwarrior filter syntax)
- I) **Annotation management** with link opening
- J) **Undo** (last operation)
- K) **Markdown export** of tasks to clipboard
- L) **Google Calendar sync**
- M) **Custom commands** (user-defined actions mapped to gestures/buttons)
- N) **Theme/color customization**

**Your answer:** A,B,C,D,E,F,H,J,M

---

**Q4.** For task creation and modification, which input style do you prefer?
- A) **Raw Taskwarrior syntax** — a single text field where the user types `Buy milk due:tomorrow +shopping`, just like WUI/CLI (power-user style)
- B) **Guided form** — separate fields for description, project, tags, priority, due date (more beginner-friendly)
- C) **Both** — raw syntax by default, with a "form mode" toggle

**Your answer:** C

---

**Q5.** For the filter/search bar, same question:
- A) Raw Taskwarrior filter syntax only (e.g., `status:pending +work project:home`)
- B) Guided filter builder UI
- C) Both

**Your answer:** C

---

## 3. Data & Sync

**Q6.** Where should Taskwarrior data live on the device?
- A) Default Taskwarrior location (`~/.task` in Termux home)
- B) A configurable path (user sets it in app settings)
- C) Both (default with override)

**Your answer:** C

---

**Q7.** Should the app support syncing tasks with a **Taskwarrior Sync Server** (taskd / Taskchampion sync)?
- A) Yes, it's important — users may want to sync between desktop and Android
- B) No, local-only is fine for now (can be added later)
- C) Not sure

**Your answer:** B

---

## 4. UI / UX

**Q8.** WUI is keyboard-driven. On Android, how should the main task actions be triggered?
- A) **Swipe gestures** (swipe right = complete, swipe left = delete, long-press = multi-select)
- B) **Floating Action Button (FAB)** for new task, **tap** to open detail, **contextual action bar** for other actions
- C) **Bottom sheet action menu** on long-press or tap
- D) A mix of the above (describe which combination)

**Your answer:** A

---

**Q9.** Which visual style / design system?
- A) **Material Design 3** (standard Android look, Google-standard widgets)
- B) **Custom dark theme** inspired by WUI's terminal aesthetics (monospace font, dark background, minimal chrome)
- C) Both — Material Design with a dark mode that mimics WUI's terminal feel

**Your answer:** A

---

**Q10.** Should the app support **tablets / landscape mode** with a persistent sidebar (task list + detail side-by-side)?
- A) Yes
- B) No, phone portrait only for now
- C) Nice to have but not required at launch

**Your answer:** C

---

## 5. Technical

**Q11.** Framework preference — Flutter is a strong choice for Android APK development. Do you have a preference or constraint?
- A) **Flutter** (Dart) — single codebase, good performance, rich ecosystem
- B) **Jetpack Compose** (Kotlin) — native Android, best platform integration, no cross-platform overhead
- C) **React Native** — if you have web/JS experience to share
- D) No preference, choose the best fit for the requirements

**Your answer:** A

---

**Q12.** Should the app include a **settings/configuration screen** equivalent to WUI's `config.yaml`?
- A) Yes — expose key settings: task binary path, taskrc path, tab definitions, column layout, theme
- B) Minimal settings only — binary path and data path are enough for now
- C) No settings screen at launch; use sensible defaults

**Your answer:** A

---

**Q13.** The WUI config allows **custom commands** (user-defined actions with Taskwarrior templates). Should the Android app support this?
- A) Yes
- B) No, not needed on mobile
- C) Maybe later

**Your answer:** C

---

## 6. Non-Goals / Scope Limits

**Q14.** Are there any WUI features you explicitly want to **exclude** from the Android app?
(e.g., Google Calendar sync, custom commands, UDA support, Markdown export, etc.)

**Your answer:** not now

---

**Q15.** Any other requirements, constraints, or notes not covered above?

**Your answer:** no

---

*Once you've answered, reply in the chat and the PRD will be generated.*
