# EcoSnap

**Smart Recycling Reward and Waste Classification System**

EcoSnap gives recycling points only for items that are checked. A resident photographs one item, Google Gemini identifies its category and quantity, and the points are released after a partner branch confirms the drop-off.

## Contents

- [Features](#features)
- [Tech stack](#tech-stack)
- [Project structure](#project-structure)
- [Getting started](#getting-started)
- [Testing](#testing)
- [Deployment](#deployment)

## Features

| Residents (Android app) | Admins and branch managers (website) |
| --- | --- |
| Photograph an item and get it classified by AI | Review photos the AI was unsure about |
| Book a 30-minute drop-off slot at a branch | Confirm or reject items at drop-off |
| Redeem points for vouchers | Manage rewards, locations and schedules |
| Track recycling impact and history | Moderate the community and handle reports |
| Join the recycling community | Manage the assistant's FAQ answers |
| Ask the recycling assistant | View analytics, the audit log and exports |

## Tech stack

| Layer | Technology |
| --- | --- |
| App and website | Flutter (Android and web) |
| Backend | Node.js, Express 5 |
| Database | MySQL, hosted on TiDB Cloud |
| Hosting | Render |
| AI | Google Gemini |
| Photos | ImageKit |
| Notifications | Firebase Cloud Messaging |
| Email | Google Apps Script (live server), Nodemailer SMTP (local development) |
| Maps | OpenStreetMap |
| Security | JSON Web Tokens, bcrypt, Helmet, rate limiting, Zod validation |
| Testing | Jest, Supertest, flutter_test |

## Project structure

```
EcoSnap/
├── backend/                      Node.js / Express API
│   ├── database/
│   │   ├── schema.sql            database tables
│   │   └── seed.sql              categories, settings, rewards and tips
│   ├── scripts/                  seed data (admin, FAQ, locations, demo) and test helpers
│   ├── src/
│   │   ├── config/               environment, database, Firebase and start-up migrations
│   │   ├── routes/               API endpoints (auth, submissions, schedules, rewards, chat, community, admin)
│   │   ├── services/             business logic and database queries
│   │   ├── middleware/           login checks, roles, rate limits, validation and photo upload
│   │   ├── jobs/                 daily reminders and booking maintenance every 10 minutes
│   │   ├── prompts/              Gemini prompts for classification and the assistant
│   │   ├── queue/                limits how many photos are sent to Gemini at once
│   │   ├── utils/                shared helpers
│   │   ├── app.js                Express app
│   │   └── server.js             starts the server and the scheduled jobs
│   └── tests/
│       ├── unit/                 service tests
│       ├── integration/          API tests
│       └── helpers/              test database and setup
│
└── mobile/                       Flutter app (Android) and admin website (web)
    ├── android/                  Android project and Firebase config
    ├── web/                      website shell
    ├── test/                     Flutter tests
    └── lib/
        ├── main.dart             app entry point
        ├── app.dart              chooses the resident app or the admin website
        ├── core/                 server address, API client, token storage, theme
        ├── shared/               models, utilities and widgets used across features
        └── features/
            ├── auth/             sign up, login, email verification, password reset
            ├── home/             home screen and recycling impact
            ├── submission/       photograph an item and see the AI result
            ├── history/          past submissions
            ├── schedule/         book and manage drop-offs
            ├── rewards/          vouchers and redemptions
            ├── community/        posts, comments, likes, follows and leaderboard
            ├── chat/             recycling assistant
            ├── guide/            recycling guide and tips
            ├── locations/        map of drop-off branches
            ├── notifications/    in-app and push notifications
            ├── profile/          profile and settings
            └── admin/            admin and branch website: review, schedules, rewards,
                                  locations, users, community, assistant, analytics, audit, export
```

## Getting started

**Requirements:** Node.js 24+, MySQL 8, Flutter SDK, and API keys for Gemini and ImageKit.

**1. Backend**
```bash
cd backend
npm install
cp .env.example .env
mysql -u root -p < database/schema.sql
mysql -u root -p < database/seed.sql
node scripts/seed-admin.js admin@example.com "YourStrongPassword"
npm run dev
```

**2. App and website**

Set the server address in `mobile/lib/core/config/api_config.dart`, then:
```bash
cd mobile
flutter pub get
flutter run                              # Android app
flutter run -d chrome --web-port 5000    # admin website
```

## Testing

```bash
cd backend && npm test
cd mobile && flutter test
```

## Deployment

The backend runs on Render at `https://ecosnap-lmmv.onrender.com/api`, with the database on TiDB Cloud. Both are on free plans, so the server sleeps after 15 minutes without traffic.

