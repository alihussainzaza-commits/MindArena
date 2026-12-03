# MindArena — Project Brief for Claude (read this first)

> This file is the single source of truth for building MindArena in Xcode. It was compiled from
> the team's **Design Document** (S3-G1, submitted 24/10/2026), the **final Figma prototype**
> (`Prototype_final 1.fig`, 201 screens), the **updated feature list** (Word doc, combined features)
> and the **IT8108 Project Demonstration brief**. Where these disagree, the order of authority is:
> **updated feature list (Word) > Figma prototype > Design Document**.
>
> Companion files:
> - `docs/SCREENS.md` — every Figma screen, its full layer/text content, and every prototype link (what you tap → where it goes). **Before building or changing any screen, search it for `## <ScreenName>` and match the content.**
> - `docs/assets/` — `logo.svg`, `atlas-neutral|happy|thinking|defeated.svg` (bot mascot), `AppIcon-1024.png`, all exported from the Figma file.

---

## 1. Project snapshot

| | |
|---|---|
| App | **MindArena** — "Think. Play. Rise." A multiplayer knowledge & challenge platform |
| Course | IT8108 Mobile Programming, Bahrain Polytechnic, Semester A 2026-2027, Section 3, Group **S3-G1** |
| Tutor | Ghassan AlShajjar (course coordinator: Haetham Alhaddad) |
| Stack (mandatory) | **Swift + SwiftUI, Xcode 26/27, iOS 26.0+** (iOS 27 SDK recommended), **iPhone AND iPad** |
| Backend (mandatory) | **Firebase** (Auth, Firestore, Realtime Database, Analytics). **Cloudinary for media only.** Anything else (Supabase, AWS, etc.) needs the tutor's permission |
| Architecture | **MVVM**, SwiftUI state (`@State`, `@Observable`, `@Environment`, `@Bindable`) |
| Submission | **Public GitHub repo** (or Xcode project) on Moodle by **Thu 31 Dec 2026, 11:55 PM** |
| Demo | **2, 3 or 4 Jan 2027** (group slot on Moodle). 60 min: 5 setup, 5 PPT, **30 live demo in iOS Simulator**, 20 Q&A. Screen recordings are not allowed |
| Weight | 60% of the course. Must pass. No resit this semester (repeat assessment is in February). Late by under 3 days is capped at 60%; later than that gets 0 |

### Team (latest IDs, from the Word doc)
| Name | ID |
|---|---|
| Ali Hussain Mohammed (Saleh) | 202401564 |
| Hamza Rasheed Mohammed (Banan) | 202401493 |
| Abdullah Abuhassira | 202402043 |
| Yousif Husain Kadhem | 202401175 |
| Mohamed Naeem Marhoon | 202401161 *(the Design Doc and Figma say 202301161; confirm which is correct)* |

---

## 2. Assessment requirements (non-negotiable checklist)

Every one of these is graded. Do not break them.

- [ ] App has a **name and app icon/logo** (use `docs/assets/AppIcon-1024.png` / `logo.svg`).
- [ ] **Launch/splash screen** that shows the branding and logo (Info.plist `UILaunchScreen` with the background colour + logo image, plus an optional short SwiftUI splash view).
- [ ] Follows **Apple HIG** for usability and **accessibility** (Dynamic Type, VoiceOver labels, 44pt hit targets, never use colour as the only signal).
- [ ] Uses **SwiftUI `List` / `LazyVGrid` / `Form` inside `NavigationStack`** for lists and structured forms.
- [ ] **Enough test data** to demo every core feature (see §11 seed data).
- [ ] **Builds with zero warnings and zero errors.** Treat warnings as errors and fix them right away.
- [ ] **Light AND dark mode** (system support). The Figma file is dark only, so light mode needs a palette too. See §8.
- [ ] Works **seamlessly on iPhone and iPad**: adaptive layouts (stacks, grids, size classes) on both, in UI and in functionality.
- [ ] Data is stored in **Firebase**. Local storage (`@AppStorage`/UserDefaults, SwiftData, .plist) only for preferences, temporary data and session management.
- [ ] **README.md** in the repo, kept up to date and shown during the demo (graded for clarity, completeness and accuracy). It must document any third-party libraries and setup steps.
- [ ] Clean **git history with meaningful commit messages** from every member.
- [ ] Each main feature must be demoed and linked to development decisions and tools. **Every member must be able to explain their own code** (MVVM, state management, backend integration, design choices, challenges they hit).
- [ ] Use course-consistent tools and patterns. Any extra library must be justified and documented. **Quality over quantity**: the brief says outright that apps with too many features suffer.

---

## 3. Final feature list (10 combined features, current authority)

| # | Feature (as written in the Word doc) | Developer | Tester | Roles | Advanced |
|---|---|---|---|---|---|
| F1 | Login/Sign up and role-based screens | **Yousif** | Hamza | All roles | |
| F2 | Browse challenge categories + XP and levels (how XP is earned, what each level unlocks) | **Yousif** | Abdullah | Player | |
| F3 | Multiplayer quiz rooms and room hosting (create and host rooms for games) | **Ali** | Mohamed Naeem | Player, Challenge Host, Quiz Creator | |
| F4 | Tournaments (setup, "Publish tournament", joining and play) | **Ali** | Yousif | Player, Challenge Host | |
| F5 | Timed competitions and disconnection handling/reconnect | **Abdullah** | Ali | Player, Challenge Host | |
| F6 | Admin question review and notifications list (badges, review results) | **Abdullah** | Hamza | Admin; notifications for all roles | |
| F7 | AI-generated questions and custom quiz | **Hamza** | Yousif | Quiz Creator | |
| F8 | Leaderboards | **Hamza** | Mohamed Naeem | Player | |
| F9 | Intelligent bot opponent | **Mohamed Naeem** | Abdullah | Player | **Yes, the advanced feature** |
| F10 | Achievement badges and progress history | **Mohamed Naeem** | Ali | Player | |

**How this maps to the 15 features in the Design Document:**
F1 = old 1 + 2 · F2 = old 3 (+ new XP/levels explainer) · F3 = old 4 + 5 (room part) · F4 = old 5 (tournament setup) + 12 · F5 = old 6 + 14 · F6 = old 15 + notification centre · F7 = old 7 + 8 · F8 = old 9 · F9 = old 10 · F10 = old 11 + 13.

**Ownership changed for some screens.** The Figma screen names still carry the *old* designer's name (e.g. `Tournament_listing_Mohamed`, `Timed_live_quiz_Ali`, `Achievements_and_progress_history_Abdullah`). Use the table above, not the Figma suffix, to decide who owns the code. The mapping is in §10.

---

## 4. Problem, users and purpose (for README/PPT and design decisions)

- **Problem:** People scroll passively. Quiz apps are either too hard for beginners or too easy for experts, use a fixed question pool that gets repetitive, and cover one subject, so users juggle several apps.
- **Target users:** ages **14–36** who enjoy knowledge games, from casual to competitive, plus quiz creators such as teachers who need easy creation tools. Stakeholders: schools, clubs, parents, the AI provider, App Store policy.
- **Purpose:** learning first, entertainment second (agreed with the tutor). English only, non-religious content.
- **Research basis:** active recall / retrieval practice (McDermott 2021), dynamic difficulty adjustment (Ang & Mitchell 2017), gamification has a moderate positive effect on performance (Zeng et al. 2024).
- **SDGs:** 4 Quality Education, 9 Innovation, 10 Reduced Inequalities (accessibility).
- **Competitive edge:** vs Kahoot (more than speed, adds tournaments), Blooket (learning over luck, plus rankings and badges), Quizizz/Wayground (competitive play, an AI opponent and admin-verified questions).
- **Innovation points (from the design doc):**
  1. Two-step AI content check: the creator reviews every AI draft, then the admin approves with a checklist and gives feedback when rejecting.
  2. An adaptive bot is always available, so nobody waits for players.
  3. XP, levels, badges and history give every player a personal goal.
  4. Guests join in seconds with a code and still get an authenticated (anonymous) session, so scores and reconnect still work.
- **Tutor interview decisions:** guests may join with a code but every user must be authenticated. Reconnect can be automatic or manual as long as the user is told beforehand. Questions may include text, image, audio or video. Answering can be real-time or turn-based. Tournaments are sets of challenges and can use brackets. The intelligent opponent can be a bot or rule-based system; it is the advanced feature. **Everything is stored in an online DB.** An API is fine for AI. **Each role gets its own views.**

---

## 5. Roles & permissions

| Role | How you get it | Home tab bar (4 tabs) | Can do |
|---|---|---|---|
| **Guest** | "Join with a game code" on Welcome → room code + nickname → **Firebase Anonymous Auth** | (no tabs; straight into the lobby) | Play in that room only. Prompted after the match to create an account and keep progress (link the anonymous account) |
| **Player** | Default sign-up | **Play · Tournaments · Progress · Profile** | Play multiplayer, bot, tournaments, categories; leaderboard; badges; history; friends (extra) |
| **Quiz Creator** | Sign-up → "Build question sets" → **request pending admin approval** (they can use the player account meanwhile) | **Quizzes · Events · Insights · Profile** | Create and edit quizzes, AI generation, submit for review, offer published quizzes to host events |
| **Challenge Host** | Sign-up → "Run games & events" → **request pending admin approval** | **Rooms · Events · Insights · Profile** | Create game rooms and tournaments from **approved/published quizzes only**, run live games (pause, skip, remove player, end), manage registrations |
| **Admin** | **Invitation only, never through public sign-up** | **Review · Reports · Activity · Profile** | Approve or reject questions (question by question), moderate reports, manage roles and categories, audit log |

- The role is read from the user's Firestore profile after login. The app shows that role's home and **hides or blocks other roles' screens** (check this in the view models too, not only in the UI).
- Sign-up screen radio cards: Player "Play and compete" / Quiz creator "Build question sets" / Challenge host "Run games & events" / Admin, with the note "Admin access requires an invitation". The button text follows the choice ("Sign up as Player"). There is a terms checkbox.

---

## 6. Feature specs & business rules

Rules quoted from prototype screens are design decisions. Implement them as written. Items marked **(proposed)** are not specified anywhere; they are sensible defaults the team should confirm.

### F1 — Auth & role-based screens (Yousif)
Screens: `Welcome`, `Login` (+ password visible, invalid credentials), `Sign_up_and_role_selection` (+ creator/host request variants, duplicate email), `Guest_join`, `Password_reset`, `Reset_email_sent`, `Role_request_pending|approved|declined`, the four role `*_Profile` screens, `Account_details`, `Account_saved`, `Security_and_sessions`, `Other_sessions_signed_out`, `Delete_account_confirmation`, `Account_deleted`, `Privacy_terms_help`, `Accessibility_settings` (+ variants), `Practice_age_preferences`.
- Welcome: logo, "MindArena", "Think. Play. Rise.", chips (Live rooms / AI rival / Tournaments), buttons **Sign up** (primary), **Login** (secondary), and the link "Join with a game code".
- Login: email and password with a Show toggle, "Forgot password?", "New to MindArena? Sign up". Info card: you'll land on your role's dashboard.
- Validation: display name **2–30 chars**; valid and unique email; **password ≥ 8 chars**; a changed email is used only after verification.
- Password reset: the confirmation text is the **same whether or not the account exists** (privacy). Use Firebase `sendPasswordReset`.
- Guest: a **6-character room code** + nickname → anonymous auth → the lobby. Error states (`Room_code_error`): room full (wait), already started (reconnect only if you were in it), closed (ask the host). "Your nickname has been kept."
- Delete account: the profile is removed and historical standings show "Deleted player" (anonymised). Re-authenticate first.
- Profile (shared): user card (name, role, email), Notifications, Settings (privacy, accessibility, preferences), Sign out. Player adds Level/XP/rank, an achievements card, Account details, Leaderboard. Host adds hosting defaults. Creator adds quiz stats (published/draft/in review). Admin adds security and 2FA, users & roles, active sessions.
- Accessibility settings: Reduced motion, Sound effects, Text size, Age range. Age ranges are **14–17, 18–24, 25–36, 37–63, 64+**. Age only adjusts *recommended practice difficulty*, never competition scoring, and no birth date is stored. Store these in `@AppStorage` and mirror them to the profile.

### F2 — Browse categories + XP & levels (Yousif)
Screens: `Player_game_selection` (+ New player variant), `All_categories`, `Category_quizzes`, `No_search_results`, `Challenge_difficulty` (+ Easy/Hard), mini-games `Memory_*`, `Creativity_*`, `Language_*`.
- Player home "What will you play?": welcome card (Level, XP, weekly rank), game modes (**Multiplayer · Bot opponent · Tournaments**), a categories grid, the next event line, and "Friends & direct challenges".
- **5 categories** (each has a colour token):
  - Reasoning: "Patterns, logic and number sequences"
  - Memory: "Flip cards and find matching pairs"
  - Creativity: "Build ideas through short prompts"
  - Language: "Words, meanings and sentence order"
  - General knowledge: "Science, history and geography"
- Difficulty: **Easy "Build confidence" / Medium "A balanced challenge" / Hard "Push your limits"**. A quiz is 10 questions at 20 s each by default.
- Category game types in the prototype: Reasoning and General knowledge use MCQ quizzes. **Memory** is a card-matching grid ("Tap two cards. Matching pairs stay face up; different cards turn back over", Easy = 2 pairs, no timer). **Creativity** asks for three ideas in a text field and rewards completion; there is no AI judgement. **Language** is word ordering (tap words into order, with feedback and a hint).
- XP observed in the prototype: multiplayer match **+180 XP** (8/10, 2nd of 4), personal best +220, bot practice **+60**, memory/creativity/language practice **+40–60**, tournament champion **+500 bonus**.
- **(proposed) XP formula:** multiplayer = 15 × correct + placement bonus (1st 80, 2nd 60, 3rd 40, 4th+ 20). Practice/bot = 5 × correct + 20. Mini-game completion = 40 (60 if perfect).
- Level display: "Level 7 · Curious Challenger • 2,460 XP • 540 XP to Level 8" (so Level 8 = 3,000 XP).
- **(proposed) level table** (consistent with the prototype numbers): L1 0 · L2 100 · L3 300 · L4 600 · L5 1,000 · L6 1,500 · L7 2,100 · L8 3,000 · L9 4,000 · L10 5,200 · L11 6,600 · L12 8,200.
  Titles: L1–2 Newcomer, L3–4 Quick Learner, L5–6 Sharp Thinker, **L7–8 Curious Challenger**, L9–10 Arena Strategist, L11+ MindArena Master.
- **"What each level unlocks" is not designed in Figma.** The Word doc needs an explainer screen. The prototype says badges "do not unlock competitive advantages", so keep unlocks cosmetic or convenience only (proposed: titles, profile accent colours, Hard difficulty recommended from L5, hosting a private friend challenge from L3). **Ask the team before building.**

### F3 — Multiplayer rooms & room hosting (Ali)
Screens: `Multiplayer_room_browser` (+ category tabs), `Join_room_code`, `Room_code_error`, `Multiplayer_room_lobby`, `Player_ready`, `Host_game_room_settings`, `Host_lobby`, `Share_room_code`, `Live_host_management`, `Host_game_paused`, `Remove_player_confirmation`, `End_game_confirmation`, `Match_results_and_feedback`, `Answer_review`, `Host_match_results`, `Challenge_Host_dashboard`, `Locked_answer_feedback`.
- Browser: search by room name or code; category filter tabs (All rooms / Reasoning / Memory …); "Open rooms" list with Refresh. Each room card shows name, category, number of questions, time per question, host, players count/max and status, with **Join room**. Also "Enter room code", "Create room" and "Invite friends".
- Lobby: room code with copy/invite link, host + category, players n/max, player list with level and ready status, **I'm ready**, **Leave room**. Note shown: "If disconnected, your spot is held for 45 seconds."
- Host "Create a game room": Game room / Tournament toggle, room name, **published quiz picker**, player limit (e.g. 4), visibility (Public/Private), answer timer (e.g. 20 s), start mode ("Host starts"), shuffle answers, allow spectators, preview "Room preview · MIND42", then **Create room & open lobby**. The app generates the 6-char code.
- **Minimum 2 players.** The host starts once everyone is ready. Questions go to everyone at the same time; players answer at different times; scores update live.
- Live host management: current question with the correct answer (host only), time left, answered n/m, **Pause game** (the timer freezes and submitted answers are kept), **Skip question**, **Manage players / Remove** (the removed player can't rejoin, and earned points stay in standings), **End game for everyone** (final standings use earned points; can't be resumed). If **the host disconnects, the game pauses for 45 s**; if they don't return it ends with scores saved.
- Results: points, correct x/10, XP earned, any badge unlocked, final standings, a strength tip ("Your strength: number sequences…"), **Play again**, **Review answers**.

### F4 — Tournaments (Ali)
Screens: `Create_game_or_tournament`, `Tournament_listing` (+ My events / Completed), `Tournament_registration`, `Tournament_details_and_progression`, `Full_tournament_bracket`, `Tournament_match_lobby`, `Tournament_live_question` (+ answer states, timeout), `Tournament_round_result`, `Withdraw_tournament_confirmation`, `Host_event_management`, `Host_registrations`, `Host_full_bracket`, `Host_quiz_submissions`, `Cancel_event_confirmation`, `Event_cancelled`, `Event_quiz_declined`, `Challenge_Host_Tournaments` (+ Live/Upcoming/Completed), `Quiz_Creator_Tournaments`, `Creator_event_submission`, `Admin_Tournaments` (+ Reported/Resolved), `Report_evidence`, `Moderation_confirmation`, `Host_restricted`, `Report_dismissed`.
- Setup: event name, published quiz, player limit (e.g. 32), visibility, **format: Knockout** (single elimination), answer timer, start date/time, shuffle answers, allow spectators. A live rule summary ("32 players → 5 knockout rounds"; rounds = ⌈log2(n)⌉), then **Publish tournament**.
- Listing tabs: **Upcoming · My events · Completed**. A featured card (name, category, host, schedule in the user's **local time zone**, entries, reward), then "More to compete in".
- Rules: 10 questions per round, 20 s each. **Winners advance; ties are broken by total answer time.** **Check in** before your match or take a **no-show loss**. **Withdrawing before check-in frees the place**; leaving once a round starts counts as a no-show. **Byes** fill incomplete brackets. **If fewer than 2 players register, the host cancels and everyone is notified.** The champion gets the **Campus Champion badge + 500 XP**. A disconnected player has 45 s; otherwise the opponent advances and earned points are kept.
- Creators can offer **published** quizzes to events. The host accepts or declines (declining doesn't change publish status).
- Admin oversight is about fair play, not registrations: reports, evidence review, **Warn host / Restrict (blocks new hosting for 24 h; scores are not erased) / Dismiss**. Every action needs evidence and a reason and goes in the audit log.
- Bracket view: the player's branch is highlighted; later rounds show as locked; adjacent winners meet.

### F5 — Timed competition + disconnection/reconnect (Abdullah)
Screens: `Timed_live_quiz`, `Player_answer_selected_A–D`, `Player_incorrect_answer`, `Locked_answer_feedback`, `Timed_question_timeout`, `Connection_lost_and_reconnect`, `Rejoined_current_question`, `Reconnect_timeout`.
- The live question view has question n/total, a countdown, score, progress bar, question card (type + text), 4 answer options (A–D, selected shows a mark), **Submit**, and "2 of 4 players answered". The host sets the timer per room.
- When the timer ends, answers lock; there's correct/incorrect feedback; correct answers earn points.
- **Scoring: Easy 200 / Medium 400 / Hard 600 base points. A correct answer within 10 s adds +50. Unanswered = 0.** The timer is set separately from difficulty.
- Disconnect: before the game, tell the user they can rejoin. Watch connectivity continuously (`NWPathMonitor` plus Firebase RTDB `.info/connected`). On loss, show "Connection interrupted" with a reconnecting status, "your spot is reserved for **45 seconds**", the last question reached and the saved score, **Try reconnecting now**, and **Leave game**. On return the player joins the **current** question; missed questions get 0 and saved answers are kept. After 45 s they're marked as **left**, their points stay in the room standings, and the game continues for everyone else.
- Implement presence with **Realtime Database `onDisconnect()`** (write a `disconnectedAt` timestamp). Clients/host treat a player as left when `now - disconnectedAt > 45 s`.

### F6 — Admin question review + notifications (Abdullah)
Screens: `Admin_dashboard`, `Admin_review_queue`, `Admin_question_review`, `Question_approved`, `Question_rejection_feedback`, `Question_rejected`, `Admin_Progress` (activity/audit), `User_role_management`, `Category_management`, `Edit_category`, `Report_question`, `Report_submitted`, `Notification_centre`, `Creator_notifications`, `Host_notifications`, `Admin_notifications`.
- Queue tabs: **Pending (n) · Approved · Rejected**. Each item shows its source ("AI-ASSISTED · REASONING · MEDIUM" or creator-made), the question, options, explanation and any media.
- Quality checklist: *Answer and explanation verified · Clear wording and appropriate difficulty · No duplicate or inappropriate content.* **Feedback is required to reject**; rejection is blocked if feedback is empty.
- **Review happens per question. A quiz publishes only when every question is approved**; a partial approval doesn't publish it. A rejected question goes back to the creator with feedback; approved ones keep their status.
- Notify the creator on approve or reject. **Audit log** for every decision: reviewer, reason, timestamp.
- Players can **report a published question** (incorrect, unclear, inappropriate). Their score isn't affected. The admin can remove it from future matches.
- Category management: deactivating a category hides it from discovery but keeps history.
- **Notification centre (all roles)**, stored in Firestore `users/{uid}/notifications`:
  - Player: achievements, room invitations, tournament reminders
  - Creator: review results
  - Host: registrations and quiz submissions
  - Admin: queue and reports
  - Optional: local notifications for reminders (UserNotifications)

### F7 — AI questions + custom quiz (Hamza)
Screens: `Quiz_Creator_dashboard`, `My_quizzes`, `Custom_quiz_editor`, `Quiz_correct_answer_A/B/D`, `Quiz_difficulty`, `Question_media`, `Media_added`, `Quiz_preview`, `Quiz_submitted`, `Rejected_quiz_feedback`, `Delete_quiz`, `Quiz_deleted`, `AI_question_generation_and_preview`, `AI_regenerated_preview`, `AI_service_failure`, `Quiz_Creator_Progress`.
- Editor: title, category picker, difficulty, time per question, questions "n of m", question text, **4 answer options with the correct one marked**, explanation, **one media attachment per question (image/audio/video) with a required text alternative**, Add question, Preview quiz, **Save draft**, **Submit for review**.
- AI studio: describe the questions, difficulty, count → **Generate questions**. Preview "1 of 5" labelled "AI Draft – Not yet added" with the question, options, answer and explanation. Actions: **Edit question / Regenerate / Discard / Add this question to quiz**. "AI-generated questions are drafts, never published automatically." On failure the topic, settings and existing drafts are kept (`AI_service_failure`).
- **AI implementation:** prefer **Firebase AI Logic** (`import FirebaseAILogic`, `FirebaseAI.firebaseAI(backend: .googleAI())`, `generateContent`). It's part of Firebase, so it fits the brief and **keeps API keys out of the public repo**. Ask for JSON output (structured output / response schema) like `[{text, options[4], correctIndex, explanation, difficulty}]`, then validate and decode. Look up the current model name in the Firebase docs; don't hard-code a stale one.
- Status flow: `draft → inReview → (approved → published) | returned(draft)`. **Editing a published quiz creates a new draft revision**; the approved version stays live until the revision is approved. Deleting is permanent, but **a published quiz used by events is archived instead**.

### F8 — Leaderboards (Hamza)
Screens: `Leaderboard_and_rankings`, `All_time_rankings`, `Friends_rankings`, `Reasoning_rankings`.
- Tabs: **Weekly · All time · Friends**, plus **Filter by category**. The user's own card ("#12 Alex Morgan (you) • 2,460 XP this week • ↑3 places • 180 XP to reach #11"), Top players, and "Week of Oct 19–25 • **Resets Sunday at 11:59 PM**".
- **Ranked by multiplayer + tournament XP. Bot practice is excluded.** Keep `weeklyXP`, `totalXP` and `categoryXP[cat]` on the user doc; query with `order(by:).limit(…)`. Reset weekly by storing `weekId` and treating XP with an old `weekId` as 0, so no server job is needed.

### F9 — Intelligent bot opponent "Atlas" (Mohamed Naeem) — ADVANCED FEATURE
Screens: `Intelligent_bot_opponent` (+ Easy/Hard), `Adaptive_bot_live_challenge`, `Bot_answer_selected_A–D`, `Bot_answer_feedback`, `Bot_incorrect_answer`, `Bot_question_timeout`, `Bot_match_results`, `Bot_practice_history`.
- Setup "Meet your AI rival": category dropdown, starting difficulty **Easy / Adaptive / Hard**, practice set card (set, question count, time per question), a rewards note ("Practice XP and accuracy badges are separate from multiplayer rankings"), **Start bot challenge**, **View previous bot matches**.
- Live "Alex vs. Atlas": your score, Atlas score, time left, an adaptive difficulty card ("You've answered 3 in a row correctly. Atlas will raise the difficulty…"), question n/10 + category, options, "Atlas has answered. Can you beat its time?", Submit, "Practice mode • No impact on multiplayer rank". The mascot changes expression (`atlas-thinking` while answering, `happy` when it wins a point, `defeated` when it loses, `neutral` otherwise).
- **Adaptive rule (from the prototype):** fast, accurate answers raise the next difficulty (3 correct in a row → up one level); **two missed answers lower it.** Atlas adjusts its **accuracy and response time** to the level, using the same timer and scoring as timed competitions.
- **(proposed) bot parameters:** Easy: 55% accuracy, answers in 9–14 s · Medium: 70%, 6–10 s · Hard: 85%, 3–7 s. Sample the answer time from the range and decide correctness from the accuracy. Make it a pure, unit-tested `BotEngine` struct (great for the Q&A).
- Results: you vs Atlas, totals, x/10 correct, **+60 practice XP**, "Practice XP saved · Multiplayer rank unchanged", an adaptive insight, Review answers / Another bot challenge / View practice history.

### F10 — Achievement badges + progress history (Mohamed Naeem)
Screens: `Achievements_and_progress_history`, `Achievement_badges`, `Full_match_history`, `Past_game_details`, `Bot_practice_history`, `Memory_challenge_result`.
- **The 12 badges ("Small wins. Big progress."):**

  | Badge | Requirement |
  |---|---|
  | First Win | Win your first multiplayer match |
  | Quick Thinker | 5 correct answers, each under 10 s |
  | Curious Mind | Complete 5 practice matches |
  | Ten Wins | 10 multiplayer wins (shows progress, e.g. 7/10) |
  | Perfect Round | Answer all 10 quiz questions correctly |
  | On a Roll | Win 3 multiplayer matches in a row |
  | Memory Master | Complete a memory set without a mismatch |
  | Word Wizard | Win 5 language challenges |
  | Logic Expert | Complete 10 hard reasoning sets |
  | Explorer | Finish a challenge in all 5 categories |
  | Comeback | Win after trailing at the halfway point |
  | Campus Champion | Win the Campus Cup tournament |

  **Practice can earn:** Quick Thinker, Curious Mind, Perfect Round, Memory Master, Logic Expert, Explorer. **Win badges need multiplayer.** Badges give no competitive advantage.
- Check badges after **every** game (a pure `BadgeEvaluator`), write `users/{uid}/badges/{badgeId}`, then push a notification and show an unlock banner.
- Progress screen: Level + title, XP bar, "3 of 12 earned", "Next badge: Ten Wins", **Recent history** (e.g. "Mind Sprint · 2nd of 4", "Memory Match · 1st of 6", "Atlas bot · Practice"), and a "View all" link to full history. History stores date, mode, placement, points, correct/total, XP.

### Extras in the prototype that are NOT among the 10 features
`Friends_and_challenges`, `Friend_requests`, `Friend_challenge_invitation`, host/creator/admin **Insights** screens, `Category_management`, `User_role_management`, the report/moderation flow, `Security_and_sessions`, `Practice_age_preferences`, `Settings_*`. Build these **only after** the 10 core features work end-to-end. Simplified or static versions are fine. **Don't start an extra without the team agreeing** (the brief rewards quality over quantity). The memory/creativity/language mini-games are part of F2 (category browsing), but a minimal version of each is enough.

---

## 7. Navigation map (from the prototype links)

```
Welcome ─ Sign up ─▶ Sign_up_and_role_selection ─(Player)─▶ Player home (New player)
        │                                         └(Creator/Host)─▶ Role_request_pending
        ├ Login ─▶ role home (Player/Creator/Host/Admin)  ├ Forgot password ─▶ Password_reset ─▶ Reset_email_sent
        └ Join with a game code ─▶ Guest_join ─▶ Multiplayer_room_lobby (or Room_code_error)

PLAYER  TabView: Play | Tournaments | Progress | Profile
  Play: Player_game_selection
    ├ Multiplayer ─▶ Multiplayer_room_browser ─▶ Join room / Enter code ─▶ Lobby ─▶ I'm ready ─▶ Timed_live_quiz
    │                                         └▶ (lost connection) Connection_lost_and_reconnect ─▶ Rejoined / Reconnect_timeout
    │      Timed_live_quiz ─▶ answer states / timeout ─▶ Match_results_and_feedback ─▶ Answer_review | Play again
    ├ Bot opponent ─▶ Intelligent_bot_opponent ─▶ Adaptive_bot_live_challenge ─▶ Bot_match_results
    ├ Tournaments ─▶ Tournament_listing
    ├ Category (Reasoning) ─▶ Category_quizzes ─▶ Challenge_difficulty ─▶ lobby
    ├ Memory ─▶ Memory_reveal_* ─▶ Memory_challenge_result · Creativity ─▶ Creativity_challenge ─▶ feedback · Language ─▶ Language_ordering ─▶ feedback
    ├ View all ─▶ All_categories
    └ Friends & direct challenges ─▶ Friends_and_challenges
  Tournaments: Tournament_listing ─▶ Tournament_registration ─▶ Tournament_details_and_progression ─▶ Full bracket | Join next match lobby ─▶ Tournament_live_question ─▶ Tournament_round_result | Withdraw
  Progress: Achievements_and_progress_history ─▶ Achievement_badges | Full_match_history ─▶ Past_game_details | Leaderboard (tap rank) | Bot_practice_history
  Profile: Player_Profile ─▶ Account_details | Notification_centre | Accessibility_settings | Sign out

QUIZ CREATOR  Quizzes | Events | Insights | Profile
  Quiz_Creator_dashboard ─▶ Create quiz ─▶ Custom_quiz_editor ─▶ Save draft (My_quizzes) | Submit for review (Quiz_submitted)
                         ─▶ Generate with AI ─▶ AI_question_generation_and_preview
  Events: Quiz_Creator_Tournaments (offer published quiz to an event) · Insights: Quiz_Creator_Progress

CHALLENGE HOST  Rooms | Events | Insights | Profile
  Challenge_Host_dashboard ─▶ Create game or tournament ─▶ Host_game_room_settings ⇄ Create_game_or_tournament (toggle)
                           ─▶ Manage live game ─▶ Live_host_management (pause/skip/remove/end)
                           ─▶ Event ─▶ Host_event_management ─▶ registrations, bracket, quiz submissions, cancel

ADMIN  Review | Reports | Activity | Profile
  Admin_dashboard ─▶ Review submissions ─▶ Admin_review_queue ─▶ Admin_question_review ─▶ approved / rejection feedback
                  ─▶ Reports ─▶ Admin_Tournaments ─▶ Report_evidence ─▶ warn / restrict / dismiss
                  ─▶ User & role requests ─▶ User_role_management · Activity ─▶ Admin_Progress (audit log)
```
`docs/SCREENS.md` has the exact links for every screen.

**iPad:** use `TabView` with `.tabViewStyle(.sidebarAdaptable)` so it becomes a sidebar on iPad, and `NavigationStack` (or `NavigationSplitView` for list→detail such as the review queue, quiz library and tournament list). Cap readable content width (~700 pt) on wide screens and use `LazyVGrid` with adaptive columns for categories, metrics and rooms. Check `horizontalSizeClass`. Test every screen on an iPad simulator in both orientations.

---

## 8. Design system ("Night Court" theme from Figma)

**Look:** a deep green-black background, cards one step lighter, cream text, an orange primary CTA, lime accents (active tab, links), and a soft pastel colour per category. The Figma frame is 402×874 pt; content width is 358, so the **horizontal page padding is 22 pt**.

### Colour tokens (Figma variables → Asset Catalog colour sets)
Create these as **named colours in `Assets.xcassets` with Any + Dark appearances**. Never hard-code hex in views; use `Color.ma.bgBase` etc. via an extension.

| Token | Dark (Figma, authoritative) | Light **(proposed, check contrast)** | Use |
|---|---|---|---|
| bg/base | `#0C1F1D` | `#FFF6E6` | screen background |
| bg/surface | `#15332F` | `#FFFFFF` | list items, inputs, tab bar |
| bg/highlight | `#1E4540` | `#F3EAD8` | featured/info cards |
| bg/selected | `#24504A` | `#E3EFEA` | selected option/tab |
| bg/disabled | `#1A3632` | `#ECE6DA` | disabled controls |
| brand/primary | `#FF6A3D` | `#E8552A` | primary buttons, key highlights |
| brand/accent | `#D9F45B` | `#4F6E00` *(as text)*; keep `#D9F45B` as a fill | active tab, links, accents |
| text/primary | `#FFF6E6` | `#0C1F1D` | main text |
| text/muted | `#A9C4BD` | `#4A6560` | secondary text |
| text/on-primary | `#1F0C04` | `#1F0C04` | text on orange |
| text/link | `#D9F45B` | `#4F6E00` | links |
| text/error | `#FF8A80` | `#C62828` | errors |
| text/warning · feedback/warning | `#FFB020` | `#A86500` | warnings |
| border/ink | `#2E5E57` | `#D6CDBB` | card/input borders (1 pt) |
| border/soft | `#24504A` | `#E6DED0` | dividers |
| feedback/correct | `#4ADE80` | `#1E8E4A` | correct answer |
| feedback/wrong | `#FF6B6B` | `#D23C3C` | wrong answer |
| category/reasoning | `#6EA8FF` | `#2F6FD6` | |
| category/memory | `#C59BFF` | `#7B4FD1` | |
| category/creativity | `#FF8FB1` | `#D14A78` | |
| category/language | `#5FE0C8` | `#13917C` | |
| category/general | `#FFC857` | `#B07A00` | |

Category icon tiles use the category colour as the tile fill with a dark glyph. Correct/wrong states always pair colour with an **icon and text** ("Correct!", ✓/✗), as the prototype's accessibility note requires.

### Shape & spacing (Figma variables + measured)
- Radius tokens: **sm 8, md 14, lg 18, full 999**. Measured: buttons, inputs, list items, metrics = **14**; cards = **18** (hero cards 22–24); icon tiles 10–12; chips are capsules; segmented tabs 8.
- Stroke: **1 pt `border/ink`** on surface cards and inputs (2 pt for emphasis).
- Heights: button **46** (large 54), input **44–48**, list item **58–68**, metric tile **77**, tab bar **70**, icon tile 32–44.
- Stack spacing used most: 8, 5, 12, 6, 10, 4, 14, 16. Card padding: 14 (also 16 and 12). Page padding: 22.
- Shadow/effect styles: `Lift/card`, `Lift/modal`, `Glow/primary` (soft glow under primary CTA). Keep them subtle.

### Typography
Figma uses **Inter** for nearly all UI text, **Bricolage Grotesque ExtraBold** for display (the "MindArena" wordmark at 42, the H1 style at 28, scores/stats at 24–32) and has **DM Sans** body styles defined.
**Recommendation:** use the **system font (SF Pro)** with Dynamic Type text styles for all UI text (HIG, accessibility, no licensing). Optionally bundle **Bricolage Grotesque** (OFL) **only** for the wordmark and big score numbers via `Font.custom(_, size:, relativeTo:)` so it still scales.

| Figma usage | Size/weight | SwiftUI |
|---|---|---|
| Wordmark | 42 ExtraBold (Bricolage) | custom, `relativeTo: .largeTitle` |
| Page title ("What will you play?") | 26–27 SemiBold/Bold | `.title.weight(.semibold)` |
| Big stat / score | 24–32 SemiBold | `.title2`/`.largeTitle` + `.monospacedDigit()` |
| Section heading | 17 SemiBold | `.headline` |
| List title / card title | 15 Medium/SemiBold | `.subheadline.weight(.medium)` |
| Body / descriptions | 13–15 Regular, muted | `.subheadline` / `.footnote` |
| Context label ("PLAYER · ALEX MORGAN") | 11 SemiBold, ALL CAPS, muted | `.caption2.weight(.semibold)` + `.textCase(.uppercase)` |
| Tab label | 11 (Bold when active, in accent) | system tab bar |

### Recurring components (build once in `DesignSystem/`)
- **ScreenHeader**: uppercase context label "ROLE · NAME" (or "‹ Back") + big page title. Every screen uses it.
- **PrimaryButton** (orange fill, on-primary text, optional leading icon), **SecondaryButton** (surface + 1 pt border), **TextLink** (accent).
- **CardView** (highlight fill, r18, title + muted body + optional action).
- **ListRow**: icon tile (category colour, r10–12) + title + muted supporting detail + trailing action text "Browse ›".
- **MetricTile**: big number + muted label + small icon, bordered, r14 (dashboards use 3 in a row).
- **Chip** (capsule, surface, border), **SegmentedTabs** (Weekly/All time/Friends, Pending/Approved/Rejected…), **AnswerOptionButton** (A–D, states: idle/selected/correct/wrong/locked), **CountdownView**, **ProgressBar**, **AvatarInitials** (e.g. "SP"), **AtlasView** (mascot with 4 moods), **EmptyStateView**, **ConfirmationView** (destructive confirm screens).

### Icon map (Figma icon → SF Symbol)
users→`person.2` · userplus→`person.badge.plus` · user→`person` · bot→`cpu` (or the Atlas image) · trophy→`trophy` · crown→`crown` · medal→`medal` · star→`star` · flame→`flame` · zap→`bolt` · target→`target` · puzzle (Reasoning)→`puzzlepiece` · layers (Memory)→`square.stack.3d.up` · bulb (Creativity)→`lightbulb` · book (Language)→`book` · globe (General)→`globe` · layout-grid (Play tab)→`square.grid.2x2` · chart (Progress/Insights)→`chart.bar` · sparkles (AI)→`sparkles` · clipboard→`list.clipboard` · pencil→`pencil` · plus→`plus` · eye→`eye` · lock→`lock` · shield→`checkmark.shield` · flag→`flag` · bell→`bell` · clock→`clock` · calendar→`calendar` · mail→`envelope` · send→`paperplane` · share→`square.and.arrow.up` · copy→`doc.on.doc` · hash→`number` · search→`magnifyingglass` · login→`rectangle.portrait.and.arrow.right` · logout→`rectangle.portrait.and.arrow.forward` · rotate→`arrow.clockwise` · play→`play.fill` · pause→`pause.fill` · skip→`forward.end` · stop→`stop.fill` · wifioff→`wifi.slash` · check→`checkmark` · checkc→`checkmark.circle.fill` · x→`xmark` · xc→`xmark.circle.fill` · trash→`trash` · info→`info.circle` · help→`questionmark.circle` · sliders→`slider.horizontal.3` · image→`photo` · grid→`square.grid.3x3` · arrowl/arrowr→`chevron.left`/`chevron.right`.

### Brand assets
- `logo.svg` (shield mark, orange + cream): add it to Assets with **Preserve Vector Data** and use it on Welcome, Login and the launch screen. It was exported automatically from Figma, so compare it with the Figma frame and re-export from Figma if anything looks off.
- `AppIcon-1024.png`: logo on `#0C1F1D`. Put it in the AppIcon set (single 1024 size). For iOS 26 Liquid Glass icons, the team can optionally rebuild it in Icon Composer.
- `atlas-*.svg`: the bot mascot in 4 moods.

---

## 9. Architecture & code conventions

- **MVVM.** Views are dumb. Each feature has `@Observable @MainActor final class XxxViewModel`. Services sit behind **protocols** so you can use mock implementations in previews and tests. Inject shared state with `.environment(...)`: an `@Observable SessionStore` (current user, role, auth state) and an `AppRouter` (`NavigationPath` per tab).
- Swift 6 strict concurrency, `async/await`, no completion-handler pyramids. Firestore listeners wrapped in `AsyncStream` or managed in the VM with `ListenerRegistration` removed in `deinit`/`onDisappear`.
- **No warnings.** No force unwraps in production paths. Every user-facing error gets a friendly message (the prototype has error/empty screens for most flows; use them).
- Every view gets a `#Preview` with mock data (light + dark, iPhone + iPad).
- Accessibility: `accessibilityLabel` on icon-only buttons, `.accessibilityElement(children: .combine)` on cards, Dynamic Type up to accessibility sizes without truncating key info, respect `reduceMotion`.
- Code comments are short and explain *why*. Each feature folder gets a header comment naming its developer (helps in the demo Q&A).
- **Keep it explainable:** every member must be able to walk through their feature's View → ViewModel → Service → Firebase path. Prefer clear code to clever code.

### Suggested project structure
```
MindArena/
  App/            MindArenaApp.swift, AppDelegate (Firebase configure), RootView (auth/role switch), SplashView
  Core/
    Models/       User, Role, Quiz, Question, Room, RoomPlayer, Answer, Tournament, Match, Badge, HistoryEntry, Notification, Report, AuditEntry, Category
    Services/     AuthService, UserService, QuizService, RoomService, PresenceService (RTDB), TournamentService,
                  LeaderboardService, BadgeService, NotificationService, ReviewService, AIQuestionService, MediaService (Cloudinary)
    Engine/       ScoringEngine, XPEngine (levels), BotEngine, BadgeEvaluator, BracketBuilder   ← pure & unit-tested
    Utilities/    RoomCodeGenerator, Validators, Date+Week, NetworkMonitor
  DesignSystem/   Colors (asset extension), Typography, Spacing, components listed in §8
  Features/
    Auth/            (Yousif)      Welcome, Login, SignUp, GuestJoin, PasswordReset, RolePending
    Profile/         (Yousif)      role profiles, account, settings, accessibility, age prefs
    Home/Categories/ (Yousif)      PlayerHome, AllCategories, CategoryQuizzes, Difficulty, LevelsInfo, MiniGames/{Memory,Creativity,Language}
    Rooms/           (Ali)         RoomBrowser, JoinCode, Lobby, HostRoomSettings, HostLobby, LiveHostManagement, Results, AnswerReview, HostDashboard
    Tournaments/     (Ali)         CreateTournament, Listing, Registration, Details, Bracket, MatchLobby, RoundResult, HostEventManagement, CreatorEventSubmission, AdminOversight
    LiveGame/        (Abdullah)    TimedQuestionView, AnswerFeedback, Timeout, ConnectionLost, Rejoined, ReconnectTimeout
    AdminReview/     (Abdullah)    AdminDashboard, ReviewQueue, QuestionReview, Activity/Audit, Roles, Categories, Reports
    Notifications/   (Abdullah)    NotificationCentre (all roles)
    QuizCreator/     (Hamza)       CreatorDashboard, MyQuizzes, QuizEditor, QuestionMedia, AIStudio, Preview, Submitted, Feedback
    Leaderboard/     (Hamza)
    Bot/             (Mohamed)     BotSetup, BotMatch, BotResults, BotHistory
    Progress/        (Mohamed)     ProgressHome, Badges, MatchHistory, PastGameDetails
  Resources/      Assets.xcassets, GoogleService-Info.plist (see security note), SeedData.json
MindArenaTests/   ScoringEngineTests, BotEngineTests, BadgeEvaluatorTests, XPEngineTests, BracketBuilderTests
```
Ownership by folder keeps git conflicts low and makes "who built what" obvious in the demo. **Shared code (`Core/`, `DesignSystem/`, `App/`) should be agreed early and changed carefully.**

### Packages (Swift Package Manager only)
`firebase-ios-sdk`: FirebaseAuth, FirebaseFirestore, FirebaseDatabase, FirebaseAnalytics, FirebaseAILogic (+ FirebaseAppCheck, which Firebase recommends for protecting AI Logic; in the Simulator use the App Check debug provider). Cloudinary: either the official `cloudinary_ios` SDK, or a plain `URLSession` multipart upload to an **unsigned upload preset** (simpler to explain; no secret in the app). Avoid other third-party libraries unless needed, and document any you add in the README.

### Security / public repo
The repo must be **public**. Never commit secret keys (Cloudinary API secret, raw Gemini/OpenAI keys). `GoogleService-Info.plist` is not a secret, but lock things down with **Firestore/RTDB security rules** (role-based) and App Check. Use Firebase AI Logic instead of a raw AI key. If any key must exist locally, put it in a git-ignored `Secrets.xcconfig` and describe it in the README.

---

## 10. Data model (Firestore + RTDB) — proposed

```
users/{uid}
  displayName, email, role: "player"|"quizCreator"|"challengeHost"|"admin", isGuest: Bool,
  pendingRoleRequest: "quizCreator"|"challengeHost"|nil, createdAt,
  level, totalXP, weeklyXP, weekId ("2026-W49"), categoryXP: {reasoning: Int, …},
  stats: {matchesPlayed, wins, winStreak, practiceMatches, correctAnswers, quickAnswers, hardReasoningSets, categoriesCompleted: [..]},
  prefs: {ageRange, reducedMotion, soundOn, textSize}, friends: [uid] (extra)
users/{uid}/badges/{badgeId}        earnedAt
users/{uid}/history/{entryId}       mode: multiplayer|bot|tournament|memory|creativity|language, title, placement, playersCount,
                                    points, correct, total, xp, category, difficulty, playedAt, roomId?
users/{uid}/notifications/{id}      type, title, body, createdAt, read, deepLink
roleRequests/{id}                   uid, requestedRole, status: pending|approved|declined, reviewedBy, reviewedAt
categories/{id}                     name, description, colorToken, icon, isActive
quizzes/{quizId}                    title, category, difficulty, timePerQuestion, creatorId, creatorName,
                                    status: draft|inReview|published|archived, questionCount, revisionOf?, createdAt, updatedAt,
                                    stats: {plays, avgAccuracy, rating}
quizzes/{quizId}/questions/{qid}    text, options[4], correctIndex, explanation, difficulty, source: creator|ai,
                                    media: {url, type: image|audio|video, altText}?, reviewStatus: pending|approved|rejected,
                                    reviewFeedback?, reviewedBy?, reviewedAt?
rooms/{roomId}                      code (6 chars, unique), name, hostId, quizId, category, maxPlayers, visibility, timerSeconds,
                                    shuffleAnswers, allowSpectators, status: lobby|live|paused|ended,
                                    currentQuestionIndex, questionStartedAt, pausedAt?, tournamentMatchId?
rooms/{roomId}/players/{uid}        nickname, level, isReady, score, correctCount, status: connected|disconnected|left|removed
rooms/{roomId}/answers/{uid_qIndex} uid, questionIndex, choiceIndex, answeredAt, timeTakenMs, isCorrect, points
tournaments/{id}                    name, hostId, quizId, category, maxPlayers, format: "knockout", timerSeconds, startAt,
                                    visibility, status: scheduled|registrationOpen|live|completed|cancelled, rounds, rewardXP: 500, badgeId
tournaments/{id}/registrations/{uid} registeredAt, checkedIn, withdrawn
tournaments/{id}/matches/{matchId}  round, slot, playerA, playerB, roomId?, winner?, scoreA, scoreB, totalTimeA, totalTimeB, isBye
eventSubmissions/{id}               quizId, creatorId, tournamentId, status: pending|accepted|declined, feedback?
reports/{id}                        type: question|room, targetRef, reporterId, reason, details, status: open|resolved|dismissed, action?
auditLog/{id}                       actorId, action, targetRef, reason, createdAt
botMatches → stored as users/{uid}/history with mode "bot" (excluded from leaderboards)

RTDB: /presence/{roomId}/{uid} = {online: true, lastSeen}  with onDisconnect → {online:false, disconnectedAt: ServerValue.timestamp}
```
- Live game sync: everyone listens to `rooms/{roomId}` and `players`. The **host's device drives** question progression (`currentQuestionIndex`, `questionStartedAt`). Clients compute the countdown from `questionStartedAt` + `timerSeconds`, so timers agree. Score each answer on submit (time from `questionStartedAt`).
- Leaderboards: query `users` ordered by `weeklyXP` (filtered by `weekId`), `totalXP` or `categoryXP.x`.

### Screen → final owner mapping (where it differs from the Figma suffix)
- Figma `*_Mohamed` tournament screens (`Tournament_*`, `Full_tournament_bracket`, `Host_event_management`, `Host_registrations`, `Host_full_bracket`, `Create_game_or_tournament`, `*_Tournaments`, `Withdraw_*`, `Creator_event_submission`) → **Ali (F4)**
- Figma `Timed_live_quiz_Ali`, `Player_answer_*`, `Player_incorrect_answer`, `Timed_question_timeout`, `Locked_answer_feedback` → **Abdullah (F5)**
- Figma `Achievements_and_progress_history_Abdullah`, `Full_match_history`, `Past_game_details`, `Bot_practice_history` → **Mohamed Naeem (F10)**
- Figma `Notification_centre_Yousif`, `*_notifications_Yousif` → **Abdullah (F6, notifications list)**
- Figma `Memory_*_Mohamed` (memory mini-game) → **Yousif (F2, categories)**, unless the team decides otherwise
- Everything else: same owner as the Figma suffix.

---

## 11. Demo test data (seed it; the brief requires sufficient test data)

Use the prototype's own personas and content so the demo matches the Figma screens. Build a **debug-only "Seed demo data"** action (or a script) that writes these to Firestore. Create the Auth accounts by hand in the Firebase console and record the demo passwords **only** in a private place, not in the public repo.

| Persona | Role | Email (suggested) | Notes |
|---|---|---|---|
| Alex Morgan | Player | alex.morgan@mindarena.app | Level 7 "Curious Challenger", 2,460 XP, weekly rank #12, badges First Win + Quick Thinker (+1), 7/10 wins toward Ten Wins |
| Sam Patel, Jo Chen, Lee Kim, Mia Torres, Noah Ali | Players | … | leaderboard: Sam 8,420 · Mia 8,180 · Jo 7,940 · Lee 7,610 · Noah 7,220 XP |
| Nina Park | Quiz Creator | nina.park@mindarena.app | 12 published, 3 drafts, 2 in review |
| Maya Singh | Challenge Host | maya.singh@mindarena.app | live room MIND42, 2 scheduled events |
| Taylor Brooks | Admin | taylor.brooks@mindarena.app | 18 to review, 3 reports |

Content:
- Quizzes: **Mind Sprint** (Reasoning, Medium, 10 Q, published), **Mind Sprint · Extension** (Reasoning, 4 Q, draft, AI-assisted), **Pattern Builder** (Reasoning, Easy, 8 Q), **Word Masters** (Language, 12 Q, in review), **Memory Match** (Memory, returned: "add an explanation to question 6").
- Sample questions: "What comes next in the sequence? 2, 4, 8, 16, ?" (24 / 30 / **32** / 64; "Each number doubles") and "3, 6, 12, 24, ?" (36 / 42 / **48** / 60). Write **at least 10 real questions per category** so every mode is playable.
- Room **MIND42**: "Mind Sprint", Reasoning, 4 players max, 20 s, hosted by Maya.
- Tournaments: **Campus Cup** (Reasoning, 32 places, 24 registered, knockout, Oct 24 6:00 PM → **move the dates to the demo week, 2–4 Jan 2027**), **Weekend Brain Bowl** (General knowledge, 8/32), **Word Masters** (Language).
- Results to show: Sam 1,380 · Alex 1,240 · Jo 1,090 · Lee 980.
- For a live multiplayer demo in the Simulator, run **two simulators** (e.g. iPhone + iPad) signed in as different users, or include a debug "simulate other players" option. Plan this early, because a multiplayer demo needs more than one client.

---

## 12. Known inconsistencies & open decisions (ask the team, don't guess)

1. **Mohamed Naeem's ID:** 202401161 (Word) vs 202301161 (Design Doc / Figma).
2. **Testers changed** between the Design Doc and the Word doc (e.g. Login was tested by Ali, now Hamza). The Word doc is current.
3. **Light mode isn't designed** (Figma is dark only) but it's required, so the light palette in §8 is a proposal. The Accessibility screen copy mentions "Navy text, soft backgrounds and amber highlights", which seems left over from an older theme; update the copy to match.
4. **"What each level unlocks"** (F2) has no Figma screen and no defined rules. See the proposal in F2.
5. **XP formula, level thresholds and bot parameters** are proposals derived from prototype numbers.
6. **Extras** (friends, insights screens, reports moderation, category/role management, age preferences) are in the Figma but not in the 10 features. Agree the scope first.
7. Design Doc "App Purpose" mentions **Tic-Tac-Toe**, team points and **200/400/600-point questions**. The 200/400/600 scoring is kept; **Tic-Tac-Toe and team play appear nowhere else** (not in the features or Figma), so skip them unless the team says otherwise.
8. Feature 4 in the design doc lists Quiz Creator as a role for multiplayer rooms; the Word doc lists "Player, Challenge Host, Quiz Creator". Creators don't host rooms in the Figma. Treat creators as content providers only.
9. Questions "can include images, audio, video" (tutor). The prototype allows **one attachment per question** with a text alternative. Upload via Cloudinary and store the URL in Firestore.

---

## 13. README.md must include (keep it updated)
App name + logo, one-paragraph description, team table (name, ID, features developed/tested), the 10-feature table, roles and demo accounts (emails only; give passwords to the tutor privately), tech stack (Swift/SwiftUI, iOS 26, MVVM, Firebase services used and why, Cloudinary, Firebase AI Logic), setup steps (clone, add `GoogleService-Info.plist`, SPM resolve, any `Secrets.xcconfig`, seed data), architecture overview and folder map, Firebase data model summary, testing notes, known limitations, design references (Figma link: https://www.figma.com/design/dowAK2fb6Pp2bbqOXOpcQA/), and credits/third-party libraries.

---

## 14. Build phases (5 phases; all 5 members work in every phase)

> **CURRENT PHASE: 1**  ← the team updates this line when a phase is signed off.
> **Claude: only do work that belongs to the current phase.** If a request reaches into a later phase, say so and ask first. Never build "the whole app" in one go.

Each member's Claude works **only inside that member's feature folders** (§9). `App/`, `Core/` and `DesignSystem/` are shared: change them only in Phase 1 step 0, or after telling the team. Every phase ends with a **merge to `main`, a clean build with zero warnings, and a short demo to the tutor**.

### Phase 1 — Foundation + every screen as clickable UI with mock data *(≈ 3–8 Dec)*
**Step 0 (Ali, alone, done before anyone else starts):** create the Xcode project (iOS 26, iPhone + iPad), the GitHub repo + README stub + `.gitignore` (which **must** contain `CLAUDE.md` and `docs/`, see §16), the folder structure from §9, colour assets (light + dark), `DesignSystem` components from §8, all `Core/Models` structs, **service protocols with `Mock…Service` implementations returning the seed data from §11**, `SessionStore` (with a debug role switcher), `RootView` → the 4 role `TabView`s with placeholder tabs, app icon, launch screen. **Firebase is ALREADY connected** (SPM packages, `GoogleService-Info.plist`, `FirebaseApp.configure()` in the app delegate). Keep all of that and don't remove, re-add or reconfigure it. In Phase 1, though, **views and view models use only the mock services**; no Firestore/Auth calls in feature code yet. Ali pushes it to `main` and adds the other 4 as collaborators; then everyone clones it and starts their own branch (§16). While Ali does Step 0, the others install Xcode, send Ali their GitHub usernames, and study their screens in the Figma / `docs/SCREENS.md`.
**Merge order at the end of Phase 1:** Ali first (his room/host screens plus the shell), then the others one at a time, building `main` after each merge.
**Then, in parallel (UI only, using mock services, every screen navigable, every screen with a `#Preview` in light/dark, iPhone/iPad):**
| Member | Builds |
|---|---|
| Yousif | Splash, Welcome, Login, Sign up + role selection, Guest join, Password reset, Role pending, Player home (game selection), All categories, Category quizzes, Difficulty, Levels/XP explainer, 4 role Profiles + Account/Settings |
| Ali | Room browser, Join code, Lobby, Host room settings, Host lobby/share code, Live host management, Match results, Answer review, Host dashboard, Create tournament, Tournament listing, Registration, Details, Bracket, Host event management |
| Abdullah | Timed live question (all answer states, timeout), Connection lost / Rejoined / Reconnect timeout, Admin dashboard, Review queue, Question review, Approved/Rejected screens, Notification centre (all roles) |
| Hamza | Creator dashboard, My quizzes, Quiz editor, Question media, Quiz preview/submitted/feedback, AI studio (mock AI output), AI failure, Leaderboard (Weekly/All time/Friends/Category) |
| Mohamed | Bot setup, Bot live match (Atlas moods, mock bot), Bot results, Bot history, Progress home, Badges, Full match history, Past game details |
**Tutor demo:** the whole app clickable for all 4 roles, matching the Figma, in light + dark, on iPhone + iPad.

### Phase 2 — Firebase: real accounts and real data *(≈ 9–13 Dec)*
Step 0 (Yousif, early in the phase): *(the Firebase project, SDK packages and config file are already set up)* check that the Email/Password and Anonymous sign-in providers, Firestore and Realtime Database are enabled in the console; then Auth (email/password + anonymous guest), `users` profile + role routing, security rules skeleton. Then each member replaces their mock service with a Firestore one:
| Member | Does |
|---|---|
| Yousif | Sign up/login/logout/reset, guest anonymous auth, role requests, profile edit, categories from Firestore, XP/level read |
| Ali | Create/list/join rooms by code (`rooms`, `players`), ready state, create/list/register tournaments |
| Abdullah | Question review queue reads/writes (approve/reject with feedback), audit log, notifications collection + list |
| Hamza | Quiz + questions CRUD (draft/submit), Cloudinary media upload, leaderboard queries |
| Mohamed | History entries + badges collections, progress screen from real data, bot match results saved |
Plus the **debug "Seed demo data"** action (whoever finishes first; everyone adds their own collections' seed data).
**Tutor demo:** real sign-up by role, data persists in Firestore (show the console), guest join by code.

### Phase 3 — Core game logic & real-time *(≈ 14–19 Dec)*
| Member | Does |
|---|---|
| Yousif | Memory / Creativity / Language mini-games, `XPEngine` (levels), difficulty selection feeding the game |
| Ali | Live room sync (host drives questions via Firestore listeners), host controls (pause/skip/remove/end), `BracketBuilder`, tournament rounds advancing |
| Abdullah | Synced countdown timer, answer locking, `ScoringEngine` (200/400/600, +50 under 10 s), RTDB presence + 45 s reconnect window |
| Hamza | AI question generation via Firebase AI Logic (JSON → drafts), regenerate/discard/add, quiz status flow (draft→review→published) |
| Mohamed | `BotEngine` (accuracy + response time per level, adaptive up/down) — **the advanced feature**, `BadgeEvaluator` |
Unit tests for every `Core/Engine` type.
**Tutor demo:** a real multiplayer match on 2 simulators, the adaptive bot, AI-generated questions going through review.

### Phase 4 — Integration, polish & adaptivity *(≈ 20–25 Dec)*
Connect the features end to end: after every game → XP + history + badge check + notifications + leaderboard update; approved questions become playable in rooms/tournaments/bot; tournament champion reward.
| Member | Does |
|---|---|
| Yousif | Role guarding, accessibility settings applied app-wide, light/dark audit of the whole app |
| Ali | Tournament end-to-end (check-in, no-shows, byes, champion reward), iPad layouts for rooms/tournaments |
| Abdullah | Notifications triggered across features, reconnect in tournament matches, iPad review queue (split view) |
| Hamza | Leaderboard weekly reset + category filter, editing published quizzes (revision draft), iPad editor layout |
| Mohamed | Rewards wired into every game mode, practice vs multiplayer separation, iPad progress layout |
Everyone: empty/error/loading states, VoiceOver labels, Dynamic Type, fix all warnings. Extras (friends, insights, reports) **only if all of the above is done**.
**Tutor demo:** the full journey for every role, on iPad too, in light + dark.

### Phase 5 — Testing, documentation & demo prep *(≈ 26–31 Dec; submit by Thu 31 Dec 11:55 PM)*
Each **tester** (per §3) tests their assigned feature and logs bugs; the developer fixes them. Final seed data (dates moved to 2–4 Jan 2027), zero-warning build, README complete (§13), PPT on the course template, a 30-minute demo script with each member presenting their own features, rehearsal in the Simulator, final push + Moodle submission.
| Member | Tests | Also owns |
|---|---|---|
| Yousif | F4 Tournaments, F7 AI/quiz | README |
| Ali | F5 Timed/reconnect, F10 Badges/history | Demo script |
| Abdullah | F2 Categories/XP, F9 Bot | Seed data final pass |
| Hamza | F1 Auth/roles, F6 Review/notifications | PPT |
| Mohamed | F3 Rooms, F8 Leaderboards | Final build check + submission |

---

## 15. Working rules for Claude in this repo
- Read this file, then the relevant `## Screen` block in `docs/SCREENS.md` **before** writing a view. Match the copy, the order of elements and the navigation targets.
- Reuse `DesignSystem` components. If a pattern appears twice, make it a component.
- Keep business rules in `Core/Engine` (pure Swift, unit-tested), not in views.
- After changes, **build and make sure there are no warnings**. Check previews in light and dark, and on iPhone and iPad.
- Don't add third-party packages, new backend services or extra features without asking. Don't commit secrets.
- When a rule here is marked **(proposed)** or listed in §12, ask before treating it as final.
- Write commit messages in the imperative with the feature tag, e.g. `F5: add 45s reconnect window with RTDB presence`.

---

## 16. Git workflow & what stays out of the repo
- **`CLAUDE.md` and `docs/` are local-only and must never be committed.** They're shared with the team privately (not through GitHub). `.gitignore` must contain:
  ```
  CLAUDE.md
  docs/
  ```
  If either ever shows up in `git status` as staged or tracked, stop and tell the user (fix with `git rm --cached CLAUDE.md -r docs/`). Anything the app needs from `docs/assets/` (logo, app icon, Atlas images) gets **copied into `Assets.xcassets`**; the app must never reference `docs/`.
- One public repo, one branch per person per phase: `phase1/ali`, `phase1/yousif`, `phase1/abdullah`, `phase1/hamza`, `phase1/mohamed` (then `phase2/…`, etc.).
- **Claude: commit only to the current user's own branch. Never commit to `main`, never push, never merge, never force-push.** The user pushes and opens the Pull Request themselves.
- Commit small and often (a screen or two per commit). Each person commits under their own GitHub email so the history shows who built what.
- Merge into `main` only through a Pull Request, reviewed by that feature's tester (§3), one PR at a time, building `main` after each merge. Then everyone runs `git checkout main && git pull`, switches back to their branch, and runs `git merge main`.
- Don't change the `.xcodeproj` settings, add packages, or edit shared folders (`App/`, `Core/`, `DesignSystem/`) on a personal branch without telling the team. Adding files inside your own feature folder is fine.
