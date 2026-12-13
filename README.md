# Gig Tasks

A task manager for gig workers, built for the Whatbytes Flutter Developer Intern assignment.

Create, edit, delete and complete tasks, filter by priority and status, with email/password accounts and a live Firestore backend that also works offline.

## Features

- Email/password sign up and login (Firebase Auth) with clear error messages
- Tasks with title, description, due date and priority (low / medium / high)
- Create, edit, delete (swipe left, with Undo), mark complete / incomplete
- Filter by priority and status, search by title
- List sorted by due date (earliest first) and grouped: Past due, Today, Tomorrow, This week, Later
- Offline support: Firestore's local cache keeps the app usable without a connection and syncs later
- Responsive Material 3 UI; forms stay centred on wide screens

## Setup

```bash
flutter pub get
dart pub global activate flutterfire_cli
flutterfire configure        # pick your Firebase project; generates lib/firebase_options.dart
flutter run
```

In the Firebase console enable **Authentication → Email/Password** and create a **Cloud Firestore** database. Publish `firestore.rules` so each user can only reach their own tasks.

```bash
flutter analyze
flutter test
```

## Architecture

Clean architecture per feature. Dependencies only point inward: presentation → domain ← data. The domain layer has no Flutter or Firebase imports.

```
lib/
  core/        theme, composition root (manual DI), Result/Failure types, validators, shared widgets
  features/
    auth/
      domain/        AppUser, AuthRepository (contract), use cases
      data/          FirebaseAuth data source, repository impl, error-code → message mapping
      presentation/  AuthBloc, welcome / login / sign-up pages
    tasks/
      domain/        Task, TaskFilter, TaskRepository (contract), use cases
      data/          Firestore data source, TaskModel, repository impl
      presentation/  TaskListBloc, TaskFormCubit, list / form pages, widgets
```

State management is `flutter_bloc`: a Bloc for the event-driven flows (auth, task list) and a Cubit for the simple save form.

### Data flow

1. `TaskListBloc` subscribes to `WatchTasks`, which streams Firestore `users/{uid}/tasks` ordered by `dueDate`.
2. The Bloc keeps the full list and applies filter + search on top; `visibleTasks` is derived state.
3. Add, edit, toggle and delete go through use cases. Firestore feeds the change back through the same stream, so the UI never edits the list by hand (delete is also applied optimistically so the swipe animation finishes cleanly).
4. Failures are mapped to a `Failure` in the data layer; the UI only shows a message.

### Decisions

- **Firestore with offline persistence** covers both "Firebase backend" and "local storage" without a second database to keep in sync.
- **Filtering happens in the Bloc, not in the query.** It is instant, needs no composite indexes, and is trivially unit-tested. With very large lists I would move filters server-side and paginate.
- **Writes don't wait forever offline.** A Firestore write only completes after server acknowledgement, so the data source stops waiting after 4 s and treats the write as queued locally.
- **Auth flow uses a state-driven gate instead of pushed routes**, so logging in or out swaps the whole tree and never leaves stale screens behind.
- The social sign-in buttons from the reference mockup are intentionally left out: the brief asks for email/password.

## Tests

- `TaskListBloc`: sorting, priority/status filters, search, failure, optimistic delete and rollback
- `AuthBloc`: authenticated / unauthenticated, wrong credentials, duplicate email
- `TaskFilter`, due-date grouping, and two widget tests

## Security rules

See `firestore.rules`: users can read and write only `users/{their uid}/tasks/*`.
