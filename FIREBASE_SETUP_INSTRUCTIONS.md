# Firebase Setup Instructions

## ✅ Prerequisites Installed

- ✅ FlutterFire CLI: Installed
- ✅ Firebase CLI: Installed

## Step 1: Login to Firebase

Before configuring, you need to login to Firebase:

```bash
firebase login
```

This will open a browser window for you to authenticate with your Google account.

## Step 2: Configure FlutterFire

The FlutterFire CLI is already installed, but you need to add it to your PATH or use the full path.

### Option A: Add to PATH (Recommended)

1. Add this to your Windows PATH environment variable:
   ```
   C:\Users\chauh\AppData\Local\Pub\Cache\bin
   ```

2. Restart your terminal/PowerShell

3. Then run:
   ```bash
   flutterfire configure
   ```

### Option B: Use Full Path

Run this command instead:
```bash
C:\Users\chauh\AppData\Local\Pub\Cache\bin\flutterfire.bat configure
```

### Option C: Use Dart Pub Global Run

```bash
dart pub global run flutterfire_cli:flutterfire configure
```

## Step 2: Run FlutterFire Configure

Now you can run:

```bash
# Add FlutterFire to PATH for this session
$env:Path += ";C:\Users\chauh\AppData\Local\Pub\Cache\bin"

# Run configure
flutterfire configure
```

Or use the full path:
```bash
C:\Users\chauh\AppData\Local\Pub\Cache\bin\flutterfire.bat configure
```

When you run `flutterfire configure`, it will:

1. **Ask for Firebase project**: 
   - If you have an existing project, select it
   - If not, you can create one at https://console.firebase.google.com/

2. **Select platforms**: Choose the platforms you want to configure
   - ✅ Android
   - ✅ iOS (if developing for iOS)
   - ✅ Web (if developing for web)

3. **Automatic setup**: It will:
   - Create `firebase_options.dart` file
   - Update Android configuration
   - Update iOS configuration (if selected)

## Step 3: Update main.dart

After configuration, update `main.dart`:

```dart
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart'; // Add this import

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

## Step 4: Verify Setup

1. Check that `firebase_options.dart` was created in `lib/` folder
2. Check Android configuration in `android/app/build.gradle`
3. Run the app - it should connect to Firebase

## Troubleshooting

### If flutterfire command not found:

1. Check PATH includes: `C:\Users\chauh\AppData\Local\Pub\Cache\bin`
2. Restart terminal after adding to PATH
3. Or use full path: `C:\Users\chauh\AppData\Local\Pub\Cache\bin\flutterfire.bat`

### If you don't have a Firebase project:

1. Go to https://console.firebase.google.com/
2. Click "Add project"
3. Follow the setup wizard
4. Note your project ID
5. Run `flutterfire configure` and select your project

### If configuration fails:

1. Make sure you're logged into Firebase CLI:
   ```bash
   firebase login
   ```

2. Or use FlutterFire CLI login:
   ```bash
   flutterfire login
   ```

## Quick Setup (If you have existing Firebase project)

If you already have a Firebase project (like `fir-learn-be33e` from your backend):

1. Run: `flutterfire configure`
2. Select your existing project: `fir-learn-be33e`
3. Select platforms: Android (and iOS if needed)
4. Done! `firebase_options.dart` will be created automatically

