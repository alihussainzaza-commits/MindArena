<p align="center">
  <img src="MindArena/Assets.xcassets/BrandLogo.imageset/BrandLogo_light.svg" width="130" alt="MindArena logo">
</p>

<h1 align="center">MindArena</h1>
<p align="center">Think. Play. Rise.</p>

MindArena is a multiplayer quiz app for iPhone and iPad. Players practise alone, play live against friends, join knockout tournaments and challenge Atlas, a bot that adapts to them. Quiz creators write questions or make them with AI, hosts run games and events, and an admin checks every question before anyone can play it.

IT8108 Mobile Programming, group S3-G1.

<p align="center">
  <img src="Screenshots/home.png" width="200" alt="Play home with the level header and Atlas">
  <img src="Screenshots/category.png" width="200" alt="The Memory category in dark mode">
  <img src="Screenshots/question.png" width="200" alt="A question against Atlas">
  <img src="Screenshots/results.png" width="200" alt="The podium after a game">
</p>

## Team

| Name | ID | Developed | Tested |
|---|---|---|---|
| Yousif Husain Kadhem | 202401175 | F1, F2 | F4, F7 |
| Ali Hussain Mohammed | 202401564 | F3, F4 | F5, F10 |
| Abdullah Abuhassira | 202402043 | F5, F6 | F2, F9 |
| Hamza Rasheed Mohammed | 202401493 | F7, F8 | F1, F6 |
| Mohamed Naeem Marhoon | 202401161 | F9, F10 | F3, F8 |

## Features

| # | Feature | What it does |
|---|---|---|
| F1 | Login, sign up and roles | Accounts, guests with a room code, password reset, and different screens for each role |
| F2 | Categories, XP and levels | 5 categories, 3 mini-games, and 12 levels that each unlock something |
| F3 | Multiplayer rooms | Rooms with a 6-character code. Any player can open one for up to 20 people, hosts for up to 100. Hosts can play or only monitor |
| F4 | Tournaments | Knockout events that start and move to the next round by themselves, with a live bracket |
| F5 | Timed play and reconnecting | The same timer on every phone, and 45 seconds to come back after losing the connection |
| F6 | Question review and notifications | Admins approve or reject questions and handle reports |
| F7 | Custom quizzes and AI questions | A quiz editor with images, audio and video, and questions made with Gemini |
| F8 | Leaderboards | Weekly, all time and per category |
| F9 | Atlas, the bot (advanced feature) | Rates the player during the match and changes its accuracy, speed and question difficulty |
| F10 | Badges and history | 12 achievement badges with bronze, silver and gold, 4 weekly challenges and past games |

### Levels

Every level has its own title, badge and unlock. Anything locked can't be used before that level. No level gives more points in a match.

| Level | XP | Title | Unlocks |
|---|---|---|---|
| 1 | 0 | Newcomer | Quick mixes, mini-games, Atlas, rooms and tournaments |
| 2 | 100 | Rising Rookie | Green background |
| 3 | 300 | Quick Learner | Sunset background |
| 4 | 600 | Problem Solver | Marathon mix, 20 questions |
| 5 | 1,000 | Sharp Thinker | Avatar colours |
| 6 | 1,500 | Puzzle Breaker | Teal background |
| 7 | 2,100 | Curious Challenger | Ocean background |
| 8 | 3,000 | Deep Thinker | Speed round, half the time to answer |
| 9 | 4,000 | Arena Strategist | Gold background |
| 10 | 5,200 | Grand Tactician | Violet and Rose backgrounds |
| 11 | 6,600 | Mastermind | Gold ring around the avatar |
| 12 | 8,200 | MindArena Master | Crown next to the name in lobbies |

| Game | XP |
|---|---|
| Multiplayer and tournament matches | 15 per correct answer, plus 80, 60, 40 or 20 for the place. A draw gives 70. No XP without a right answer |
| Tournament champion | 500 extra |
| Atlas and practice quizzes | 5 per correct answer, plus 20 |
| Mini-games | 40, or 60 without a mistake |
| Weekly challenges | 100, 150 or 200 each, plus 200 for finishing all 4 |

Playing the same quiz again gives less XP: 50% the second time, 25% the third time and 10% after that. Tournaments and random mixes always give the full XP.

Practice XP counts for levels but not for the weekly leaderboard.

## Roles and demo accounts

Everyone signs up as a player. Players can apply to be a Quiz Creator or Challenge Host in their profile, and an admin decides.

| Role | Can do | Demo account |
|---|---|---|
| Player | Play, practise, open and join rooms, join tournaments | alex.morgan@mindarena.app |
| Quiz Creator | Also write quizzes and send them for review | nina.park@mindarena.app |
| Challenge Host | Also run bigger rooms and create tournaments | maya.singh@mindarena.app |
| Admin | Review questions, reports and role requests, and run Demo mode | taylor.brooks@mindarena.app |
| Guest | Join one room with a code, no account needed | |

The tutor gets the passwords privately. Creator and host accounts need the admin's approval.

## Technology

| Used | For |
|---|---|
| Swift and SwiftUI, iOS 26.2 or later | The whole app, on iPhone and iPad |
| Firebase Authentication | Accounts, guests and password reset |
| Cloud Firestore | Users, quizzes, rooms, tournaments and live updates |
| Firebase Realtime Database | Who is online in a room, because it notices when a phone disconnects |
| Firebase AI Logic (Gemini) | Question drafts, without a secret key in the app |
| Cloudinary | Images, audio and video in questions |
| Swift Testing | Unit tests |

Third-party library: [firebase-ios-sdk](https://github.com/firebase/firebase-ios-sdk) 13.2 or later, added with Swift Package Manager. Cloudinary is called with `URLSession` and an unsigned upload preset, so it needs no library.

## Setup

1. Clone the repo and open `MindArena.xcodeproj` in Xcode.
2. Wait until Swift Package Manager has downloaded Firebase.
3. `GoogleService-Info.plist` is already in the project. To use your own Firebase project, replace it, turn on Email/Password and Anonymous sign in, and create a Firestore and a Realtime Database.
4. Publish `firestore.rules` in Firestore and `database.rules.json` in the Realtime Database.
5. Choose the `MindArena` scheme and an iPhone or iPad simulator, then press Run.
6. For AI questions, a new simulator prints an App Check debug token in the console. Add it in Firebase under App Check > Manage debug tokens.
7. For the demo data, sign in as the admin in a debug build, then Profile > Seed demo data.
8. To show full rooms and tournaments with few people, turn on Profile > Demo mode as the admin. Demo players join and answer by themselves. Turn it off afterwards.

There are no secret keys in the repo.

## How the code is organised

The app uses MVVM. A view shows the data, its `@Observable` view model holds the state, and a service reads and writes Firebase. Every service has a protocol and a mock version, so previews and tests work without a connection.

```
MindArena/
  App/            Start of the app, the signed-in session and the settings
  Core/
    Models/       The data types
    Engine/       The rules: XP, levels, badges, bot, scoring, brackets, question pool
    Services/     Firebase, Cloudinary, AI, sounds and the sample data
  DesignSystem/   Colours, text styles, backgrounds and shared components
  Features/       One folder for each part of the app
MindArenaTests/   Unit tests
```

- **Live games:** the host's phone moves to the next question and saves the start time. Every phone counts down from that time with the server's clock, so the timers match.
- **Tournaments:** no server is needed. Each phone works out the bracket from the start time, the registrations and the saved answers, so everyone gets the same result.
- **Atlas:** it keeps a rating of the player, like in chess. Quick correct answers raise it, mistakes lower it, and Atlas gets better or worse with it. It also makes believable mistakes.
- **Random questions:** 816 questions are in the app, and approved quiz questions are added to them. Ones the player just had come last.
- **Weekly challenges:** 4 a week from about 170 challenges of 32 kinds, the same for every player. One needs a multiplayer or tournament match. A week never has two of the same kind, the same kind never comes two weeks in a row, and every kind comes once every 8 weeks. Progress is counted from the history.

## Data in Firestore

| Collection | Contains |
|---|---|
| `users/{uid}` | Name, role, XP, level and settings. Below it: `history`, `badges`, `progress` and `notifications` |
| `quizzes/{id}/questions` | Quizzes with their questions and review status |
| `rooms/{id}` | Settings and current question. Below it: `players` and `answers` |
| `tournaments/{id}/registrations` | Events and who takes part |
| `tournamentPlays/{id}` | One player's answers in one match |
| `categories`, `roleRequests`, `reports`, `auditLog` | Categories, requests for a role, reported questions and the admin's decisions |
| `config/demo` | The Demo mode switches |

The Realtime Database only has `presence/{roomId}/{uid}`.

## Testing

There are 377 unit test cases. They cover XP and levels, every unlock, badges and their colours, rankings, Atlas, the brackets, whole tournaments with 2 to 32 players, the demo players, the question pool, the weekly challenges, quiz checks, accounts, the admin review, AI answers, readable colours and how Atlas chooses his moves.

To run them, open Product > Test Plan > Edit Test Plan, add `MindArenaTests`, then press Cmd + U. Live games were also tried by hand on several simulators.

## Known limitations

- XP is written by the phone. The rules limit how much can be added, but only a server could fully stop cheating.
- The host's phone has to stay connected during a live room. If it's away for more than 45 seconds, the game ends with the points earned so far.
- There are no push notifications. News from other players is in the app's notification list, and only game starts and tournament reminders use iOS alerts.
- A tournament that uses one quiz repeats its questions in every round. A random mix doesn't.
- The free AI plan is sometimes busy. The app then tries a second model.

## Design

- Atlas and the other characters are drawn with SwiftUI shapes, so every part can move. `AtlasDirector` decides what Atlas plays.
- With Reduced motion on, in the app or in iOS, movements are replaced by simple fades.
- [Figma prototype](https://www.figma.com/design/dowAK2fb6Pp2bbqOXOpcQA/)
- Icons are Apple's SF Symbols.
