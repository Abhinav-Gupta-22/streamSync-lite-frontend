# Push Notifications Setup Guide

## ✅ Implementation Complete

Push notifications are now fully implemented with:
- ✅ Backend-only sending via Firebase Admin SDK
- ✅ Client persists notifications locally
- ✅ Badge counts support
- ✅ Swipe-delete functionality
- ✅ Offline-first architecture

## 🔧 Setup Steps

### 1. Backend Firebase Configuration

The backend needs Firebase Admin SDK credentials. **DO NOT** put the service account JSON file in the frontend!

1. Get your Firebase service account JSON (from Firebase Console)
2. Extract values to backend `.env` file:

```env
FIREBASE_PROJECT_ID=your-project-id
FIREBASE_PRIVATE_KEY_ID=your-private-key-id
FIREBASE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\nYour key here\n-----END PRIVATE KEY-----\n"
FIREBASE_CLIENT_EMAIL=firebase-adminsdk-xxxxx@your-project.iam.gserviceaccount.com
FIREBASE_CLIENT_ID=your-client-id
FIREBASE_AUTH_URI=https://accounts.google.com/o/oauth2/auth
FIREBASE_TOKEN_URI=https://oauth2.googleapis.com/token
```

### 2. Frontend Firebase Configuration

1. Run FlutterFire CLI:
```bash
cd frontend
flutterfire configure
```

2. This will create `firebase_options.dart` automatically

3. Update `main.dart` to use it:
```dart
import 'firebase_options.dart';

await Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

### 3. Android Configuration

Add to `android/app/src/main/AndroidManifest.xml`:

```xml
<manifest>
  <application>
    <!-- Add this inside <application> -->
    <meta-data
      android:name="com.google.firebase.messaging.default_notification_channel_id"
      android:value="streamsync_channel" />
  </application>
</manifest>
```

### 4. iOS Configuration

1. Enable Push Notifications capability in Xcode
2. Add to `ios/Runner/Info.plist`:
```xml
<key>FirebaseAppDelegateProxyEnabled</key>
<false/>
```

## 🚀 How It Works

### Flow

1. **User Logs In** → FCM token is registered with backend
2. **Backend Sends Notification** → Uses Firebase Admin SDK
3. **Client Receives** → Saves to local database immediately
4. **UI Updates** → Badge count updates, notification appears
5. **User Actions** → Swipe-delete, mark as read (all saved locally, synced in background)

### Features

- **Offline-First**: Notifications cached locally, work offline
- **Badge Counts**: Fast local queries for unread count
- **Swipe-Delete**: Soft delete, syncs with backend
- **Auto-Sync**: When online, syncs all pending actions

## 🧪 Testing

### Test Push Notification

1. Login to the app
2. Go to Profile page
3. Use "Send Test Push" feature
4. Notification should appear immediately
5. Check notifications page - should be saved locally

### Verify FCM Token Registration

Check backend logs when user logs in:
- Should see FCM token registration
- Token saved in `fcm_tokens` table

### Test Offline

1. Load notifications (they're cached)
2. Turn off internet
3. Swipe-delete a notification
4. Turn internet back on
5. Delete action syncs automatically

## 📝 Notes

- **Security**: Never commit Firebase service account JSON to git
- **Badge Counts**: iOS shows badge automatically, Android depends on launcher
- **Background Messages**: Handled automatically by Firebase SDK
- **Token Refresh**: Automatically handled when token changes

## 🔍 Troubleshooting

### No Notifications Appearing

1. Check Firebase is initialized in `main.dart`
2. Verify FCM token is registered (check backend logs)
3. Check notification permissions are granted
4. Verify backend Firebase credentials are correct

### Badge Count Not Updating

- Badge counts are local queries (fast)
- Update happens automatically when notifications change
- iOS: Badge updates automatically
- Android: Depends on launcher support

### Notifications Not Persisting

- Check local database is initialized
- Verify `NotificationsRepository` is being used
- Check logs for database errors

