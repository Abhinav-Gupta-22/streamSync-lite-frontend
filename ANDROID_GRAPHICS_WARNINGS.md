# Android Graphics Buffer Warnings

## What You're Seeing

These are **harmless system-level warnings** from Android's graphics system:

```
E/gralloc4: ERROR: Format allocation info not found for format: 38
E/GraphicBufferAllocator: Failed to allocate (4 x 4) layerCount 1 format 56
```

## Why They Happen

- Common on Android emulators (especially older ones)
- Android graphics system trying different buffer formats
- System falls back to supported formats automatically
- **Does NOT affect app functionality**

## Are They a Problem?

**No!** These are:
- ✅ System-level warnings, not app errors
- ✅ Automatically handled by Android
- ✅ Don't affect app performance or functionality
- ✅ Common on emulators

## How to Reduce Them (Optional)

### 1. Use a Physical Device
Physical devices typically show fewer of these warnings.

### 2. Update Android Emulator
Use a newer Android emulator image (API 30+).

### 3. Filter Logs in Android Studio
In Logcat, add a filter to hide these:
- Filter by: `package:mine` or `tag:^((?!gralloc|GraphicBuffer).)*$`

### 4. Ignore Them
They're harmless - you can safely ignore them. Your app is working correctly!

## Verify App is Working

Check for these in your logs instead:
- ✅ `Firebase initialized successfully`
- ✅ `FCM token registered: ...`
- ✅ App UI loads correctly
- ✅ No actual app crashes or errors

## Summary

**These warnings are normal and can be ignored.** Your app is functioning correctly. Firebase is configured, and push notifications should work!

