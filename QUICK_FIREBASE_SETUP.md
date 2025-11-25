# Quick Firebase Setup Guide

## ✅ What's Already Done

- FlutterFire CLI: ✅ Installed
- Firebase CLI: ✅ Installed

## 🚀 Next Steps

### 1. Login to Firebase

```bash
firebase login
```

This opens a browser - login with your Google account that has access to your Firebase project.

### 2. Run FlutterFire Configure

**Option A: Add to PATH for this session (PowerShell)**
```powershell
$env:Path += ";C:\Users\chauh\AppData\Local\Pub\Cache\bin"
flutterfire configure
```

**Option B: Use full path**
```powershell
C:\Users\chauh\AppData\Local\Pub\Cache\bin\flutterfire.bat configure
```

**Option C: Use dart pub global run**
```powershell
dart pub global run flutterfire_cli:flutterfire configure
```

### 3. During Configuration

When prompted:
1. **Select Firebase project**: Choose your existing project `fir-learn-be33e` (or create new)
2. **Select platforms**: 
   - ✅ Android
   - ✅ iOS (if needed)
   - ❌ Web (optional)

### 4. After Configuration

The command will create `lib/firebase_options.dart` automatically.

Then update `lib/main.dart`:

```dart
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart'; // Add this

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase with options
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  await configureDependencies();
  runApp(const App());
}
```

### 5. Test

Run the app - Firebase should initialize without errors!

## 🔧 Permanent PATH Setup (Optional)

To avoid typing the path each time:

1. Open System Properties → Environment Variables
2. Edit "Path" under User variables
3. Add: `C:\Users\chauh\AppData\Local\Pub\Cache\bin`
4. Restart PowerShell

Then you can just run `flutterfire configure` directly.

