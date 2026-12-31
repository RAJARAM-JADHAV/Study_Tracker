# Study Tracker

An offline-first **Flutter** Android app designed for **First Year Engineering (University of Mumbai — NEP 2020)** students. Built and packaged entirely in the cloud via **GitHub Actions** (no Android Studio required).

---

## Features

* **Home Dashboard:** Editable greeting (*Hello Mr/Mrs Name*), daily rotating quote, today's tasks & upcoming assignment alerts, **This Month** & **Overall** circular attendance gauges, and syllabus completion chart.
* **Smart Attendance Tracker:** Shows only today's timetable ordered by time slot, single-choice **Present / Absent** toggle (anti-spam `UNIQUE(slot_id, date)` constraint), one-off **Extra Lecture** option (doesn't alter the weekly schedule), and **Holiday** toggle with undo.
* **Syllabus Tracker & PYQ Checklist:** `Subject → Module → Topic` tree with live chapter, subject, and overall completion percentages. Pre-seeded for **Sem I & Sem II (MU NEP-2020)** with course-code auto-fill (e.g., `BSC101`, `BSC201`, `VSEC102`, `VSEC202`) plus per-module PYQ/question checklists.
* **Tasks & Assignments:** Daily tasks with start/end times; assignments linked to subjects with due dates, **Process / Done** status, and daily offline reminders **3–5 days before** submission.
* **Focus Timer:** Built-in **Stopwatch** and **Countdown Timer** that log daily and weekly focused study hours locally.
* **Settings & Offline Backup:** Editable name, **Sem I–VIII** dropdown, Light/Dark theme, configurable reminder days, local JSON **Backup/Restore**, and **Import/Export** for sharing timetables with friends.

---

## Tech Stack

* **Framework:** Flutter (Dart)
* **Local Storage:** SQLite (`sqflite`) & `shared_preferences`
* **Notifications:** `flutter_local_notifications` (offline)
* **Builds:** GitHub Actions Cloud APK Builds

---

## Milestones

- [ ] **M1:** Core data models, SQLite helper (anti-spam constraint), `pubspec.yaml`, and GitHub Actions workflow
- [ ] **M2:** Animated Material 3 theme, 5-tab navigation shell, and Home Dashboard
- [ ] **M3:** Attendance Tracker (today-only view, extra lectures, holiday toggle)
- [ ] **M4:** Syllabus Tracker with MU NEP-2020 Sem I & II seed data & PYQ checklists
- [ ] **M5:** Tasks, Assignments (3–5 day reminders), and Focus Timer
- [ ] **M6:** Settings, local Backup/Restore, and Timetable Import/Export
