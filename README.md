# StreamSync Lite Frontend

Flutter mobile application for StreamSync Lite.

## 📋 Table of Contents

- [Overview](#overview)
- [Tech Stack](#tech-stack)
- [Architecture](#architecture)
- [Project Structure](#project-structure)
- [Setup](#setup)
- [Building](#building)
- [Testing](#testing)
- [Features](#features)

## 🎯 Overview

Flutter app with:
- **MVVM + BLoC** architecture
- **Offline-first** local database (Drift)
- **Push notifications** via Firebase Messaging
- **YouTube video** streaming
- **Test Push** feature in Profile

## 🛠️ Tech Stack

- **Framework**: Flutter 3.0+
- **State Management**: BLoC pattern
- **Local Database**: Drift (SQLite)
- **Networking**: Dio with interceptors
- **DI**: GetIt + Injectable
- **Push Notifications**: Firebase Messaging
- **Video Player**: youtube_player_flutter
- **Code Generation**: Freezed, json_serializable, Retrofit

## 🏗️ Architecture

### MVVM + BLoC Pattern

```
┌─────────────────────────────────────────┐
│          Presentation Layer             │
│  ┌──────────┐  ┌──────────┐           │
│  │  Pages   │  │ Widgets  │           │
│  └────┬─────┘  └────┬─────┘           │
│       │             │                  │
│       └──────┬──────┘                  │
│              │                         │
│       ┌──────▼──────┐                  │
│       │    BLoC     │                  │
│       │  (State)    │                  │
│       └──────┬──────┘                  │
└──────────────┼─────────────────────────┘
               │
┌──────────────▼─────────────────────────┐
│          Repository Layer               │
│  ┌──────────────────────────┐         │
│  │   Repository Interface   │         │
│  └───────┬────────┬─────────┘         │
│          │        │                   │
│    ┌─────▼────┐ ┌─▼────────┐         │
│    │  Local   │ │  Remote  │         │
│    │Datasource│ │Datasource│         │
│    └─────┬────┘ └─┬────────┘         │
└──────────┼─────────┼──────────────────┘
           │         │
    ┌──────▼──┐ ┌────▼──────┐
    │  Drift  │ │    Dio    │
    │   DB    │ │   API     │
    └─────────┘ └───────────┘
```

### Feature Structure

Each feature follows this structure:
```
features/
└── feature_name/
    ├── data/
    │   ├── datasources/      # Remote & local data sources
    │   ├── models/           # Data models
    │   └── repositories/     # Repository implementations
    ├── domain/
    │   └── entities/         # Business entities
    └── presentation/
        ├── bloc/            # BLoC state management
        ├── pages/           # Screen widgets
        └── widgets/         # Feature-specific widgets
```

## 📁 Project Structure

```
frontend/
├── lib/
│   ├── core/
│   │   ├── constants/       # API constants, app constants
│   │   ├── di/             # Dependency injection setup
│   │   ├── errors/         # Failure classes
│   │   ├── theme/          # App theme configuration
│   │   └── utils/          # Utility functions
│   ├── data/
│   │   ├── datasources/    # API clients, local DB access
│   │   ├── models/         # Data models (JSON serializable)
│   │   ├── repositories/   # Repository implementations
│   │   └── database/       # Drift database setup
│   ├── features/
│   │   ├── auth/          # Authentication feature
│   │   ├── home/          # Home feed feature
│   │   ├── notifications/ # Notifications feature
│   │   ├── profile/       # Profile & Test Push
│   │   ├── video_player/  # Video playback
│   │   └── downloads/     # Cached videos
│   ├── presentation/
│   │   └── app.dart       # Main app widget
│   └── main.dart          # Entry point
├── pubspec.yaml
├── analysis_options.yaml
└── README.md
```

## 🚀 Setup

### Prerequisites

- Flutter SDK 3.0+
- Dart 3.0+
- Android Studio / Xcode (for mobile builds)
- Firebase project setup

### Installation

```bash
# Install Flutter dependencies
flutter pub get

# Generate code (models, injectable, freezed)
flutter pub run build_runner build --delete-conflicting-outputs

# For watch mode (auto-generate on save)
flutter pub run build_runner watch --delete-conflicting-outputs
```

### Firebase Setup

1. **Create Firebase Project**
   - Go to [Firebase Console](https://console.firebase.google.com)
   - Create new project
   - Enable Cloud Messaging

2. **Android Setup**
   ```bash
   # Add Android app to Firebase
   # Download google-services.json
   # Place in android/app/
   ```

3. **iOS Setup**
   ```bash
   # Add iOS app to Firebase
   # Download GoogleService-Info.plist
   # Place in ios/Runner/
   ```

4. **Initialize Firebase in App**
   ```dart
   // Already done in main.dart
   await Firebase.initializeApp();
   ```

### Configuration

Update API base URL in `lib/core/constants/api_constants.dart`:

```dart
static const String baseUrl = 'https://your-backend-url.com/api';
```

## 📱 Features

### 1. Authentication
- Splash screen
- Register/Login screens
- Auto FCM token registration
- JWT token management

### 2. Home Feed
- YouTube video feed
- Pull-to-refresh
- Favorite toggle
- Video card UI

### 3. Video Player
- YouTube embedded player
- Play/pause/seek controls
- Progress tracking
- Resume last position

### 4. Notifications
- Tab badge with unread count
- Notification list
- Swipe-to-delete
- Tap to mark read

### 5. Profile / Test Push
- User profile display
- Theme toggle
- Logout
- **Test Push UI**: Title/Body input fields, "Send Test Push" button

### 6. Downloads/Cache
- Cached video metadata
- Clear cache option

## 🏗️ Building

### Development

```bash
# Run on connected device/emulator
flutter run

# Run on specific device
flutter run -d <device-id>

# Hot reload: Press 'r' in terminal
# Hot restart: Press 'R' in terminal
```

### Release Builds

#### Android APK
```bash
flutter build apk --release

# Output: build/app/outputs/flutter-apk/app-release.apk
```

#### Android App Bundle (for Play Store)
```bash
flutter build appbundle --release

# Output: build/app/outputs/bundle/release/app-release.aab
```

#### iOS (requires Mac)
```bash
flutter build ios --release
# Then archive and upload via Xcode
```

## 🧪 Testing

```bash
# Run all tests
flutter test

# Run with coverage
flutter test --coverage

# Run specific test file
flutter test test/features/auth/bloc/auth_bloc_test.dart
```

### Test Structure

```
test/
├── features/
│   ├── auth/
│   │   ├── bloc/
│   │   └── pages/
│   └── home/
├── core/
└── mocks/
```

## 📦 Offline-First Architecture

### Local Database (Drift)

- **Videos**: Cached video metadata
- **Progress**: Video watch progress
- **Favorites**: User favorite videos
- **Notifications**: Received notifications
- **Pending Actions**: Queued sync operations

### Sync Strategy

1. **Read**: Check local DB first, fetch from API if needed
2. **Write**: Save to local DB immediately (optimistic UI)
3. **Sync**: Background sync when online
4. **Conflict Resolution**: Last-Write-Wins by `updatedAt`

### Sync Queue

Actions queued when offline:
- Progress updates
- Favorite toggles
- Notification deletions

On reconnect, batch sync all pending actions.

## 🔔 Push Notifications

### Setup

1. **FCM Token Registration**
   - Automatic on login
   - Refresh token on app start
   - Send to backend: `POST /users/:id/fcmToken`

2. **Background Messages**
   ```dart
   FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
   ```

3. **Foreground Messages**
   - Show local notification
   - Update badge count
   - Refresh notification list

### Test Push Flow

1. User navigates to Profile > Test area
2. Enters Title and Body
3. Clicks "Send Test Push"
4. App calls `POST /api/notifications/send-test`
5. Backend creates notification and sends push
6. User receives push notification on device

## 🎨 UI/UX

- Material Design 3
- Dark mode support
- Responsive layouts
- Accessibility labels
- Smooth animations

## 🔒 Security

- ✅ No FCM server keys in client
- ✅ JWT token stored securely
- ✅ API communication over HTTPS
- ✅ Input validation
- ✅ Secure storage for sensitive data

## 📝 Code Generation

Run build_runner after adding:
- New models (json_serializable)
- New repositories (injectable)
- New BLoC events/states (freezed)

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

## 🐛 Debugging

```bash
# Debug mode with verbose logging
flutter run --verbose

# Check device logs
flutter logs

# Analyze code
flutter analyze
```

## 📄 License

Hackathon project - See main README.
