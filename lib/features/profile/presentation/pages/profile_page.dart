import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dio/dio.dart';
import 'package:streamsync_lite/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:streamsync_lite/features/auth/presentation/pages/login_page.dart';
import 'package:streamsync_lite/core/theme/theme_manager.dart';
import 'package:streamsync_lite/core/network/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _testPushTitleController = TextEditingController();
  final _testPushBodyController = TextEditingController();
  late final ThemeManager _themeManager;
  final _apiService = ApiService();
  bool _isSendingPush = false;
  bool _isLoggingOut = false;
  bool _isUpdatingProfile = false;
  String? _userName;
  String? _userEmail;
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    _themeManager = ThemeManager.instance;
    _loadUserInfo();
    _loadThemeMode();
    _themeManager.addListener(_onThemeChanged);
  }

  void _onThemeChanged() {
    setState(() {
      _isDarkMode = _themeManager.isDarkMode;
    });
  }

  Future<void> _loadUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _userName = prefs.getString('user_name');
      _userEmail = prefs.getString('user_email');
    });
  }

  Future<void> _loadThemeMode() async {
    setState(() {
      _isDarkMode = _themeManager.isDarkMode;
    });
  }

  Future<void> _toggleTheme(bool value) async {
    if (value) {
      await _themeManager.setThemeMode(ThemeMode.dark);
    } else {
      await _themeManager.setThemeMode(ThemeMode.light);
    }
  }

  Future<void> _updateProfile(String name, String email) async {
    setState(() => _isUpdatingProfile = true);

    bool apiSuccess = false;

    // Try to update via API if available
    try {
      await _apiService.updateProfile(name: name, email: email);
      apiSuccess = true;
      debugPrint('Profile updated via API successfully');
    } on DioException catch (e) {
      // Check if it's a 404 (endpoint not available) - handle silently
      if (e.response?.statusCode == 404 || 
          e.error == 'ENDPOINT_NOT_AVAILABLE' ||
          e.type == DioExceptionType.badResponse) {
        // Endpoint not available - this is expected, just update locally
        debugPrint('Profile update endpoint not available, updating locally only');
      } else {
        // Other errors - log but continue with local update
        debugPrint('API update failed: ${e.message}');
      }
      // Continue with local update regardless
    } catch (e) {
      // Any other error - log but continue with local update
      final errorString = e.toString();
      if (!errorString.contains('404') && !errorString.contains('Not Found')) {
        debugPrint('API update error: $e');
      }
      // Continue with local update regardless
    }

    // Always update local storage (works offline too)
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', name);
      if (email.isNotEmpty) {
        await prefs.setString('user_email', email);
      }

      // Update UI
      setState(() {
        _userName = name;
        _userEmail = email.isNotEmpty ? email : _userEmail;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(apiSuccess
                ? 'Profile updated successfully!'
                : 'Profile updated locally (API endpoint not available)'),
            backgroundColor: apiSuccess ? Colors.green : Colors.orange,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating profile: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingProfile = false);
      }
    }
  }

  void _showEditProfileDialog(BuildContext context) {
    final nameController = TextEditingController(text: _userName ?? '');
    final emailController = TextEditingController(text: _userEmail ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        // backgroundColor: Colors.black,
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    prefixIcon: Icon(Icons.person),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter your name';
                    }
                    if (value.trim().length < 2) {
                      return 'Name must be at least 2 characters';
                    }
                    return null;
                  },
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email),
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter your email';
                    }
                    if (!value.contains('@') || !value.contains('.')) {
                      return 'Please enter a valid email';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isUpdatingProfile
                ? null
                : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _isUpdatingProfile
                ? null
                : () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pop(context);
                      _updateProfile(
                        nameController.text.trim(),
                        emailController.text.trim(),
                      );
                    }
                  },
            child: _isUpdatingProfile
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: _isLoggingOut
                ? null
                : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _isLoggingOut
                ? null
                : () {
                    Navigator.pop(context);
                    setState(() {
                      _isLoggingOut = true;
                    });
                    context.read<AuthBloc>().add(const LogoutRequested());
                  },
            child: const Text(
              'Logout',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  void _showProfileDetails(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      // backgroundColor: Colors.black,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.5,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Profile Details',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: CircleAvatar(
                  radius: 50,
                  backgroundColor: Theme.of(context).primaryColor,
                  child: Text(
                    (_userName?.substring(0, 1).toUpperCase() ?? 'U'),
                    style: const TextStyle(
                      fontSize: 40,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _buildDetailRow(Icons.person, 'Name', _userName ?? 'Not set'),
              const SizedBox(height: 16),
              _buildDetailRow(Icons.email, 'Email', _userEmail ?? 'Not set'),
              const SizedBox(height: 16),
              _buildDetailRow(Icons.palette, 'Theme', _isDarkMode ? 'Dark Mode' : 'Light Mode'),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _showEditProfileDialog(context);
                },
                icon: const Icon(Icons.edit),
                label: const Text('Edit Profile'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).primaryColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _sendTestPush() async {
    if (_testPushTitleController.text.isEmpty ||
        _testPushBodyController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both title and body')),
      );
      return;
    }

    setState(() => _isSendingPush = true);

    try {
      await _apiService.sendTestNotification(
        title: _testPushTitleController.text.trim(),
        body: _testPushBodyController.text.trim(),
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Test push sent successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        _testPushTitleController.clear();
        _testPushBodyController.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSendingPush = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthUnauthenticated) {
          // Reset logout state
          if (mounted) {
            setState(() {
              _isLoggingOut = false;
            });
          }
          // Navigate directly to login page
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(
              builder: (_) => const LoginPage(),
            ),
            (route) => false,
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Profile'),
        ),
        body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile Info - Tappable
          Card(
            child: InkWell(
              onTap: () {
                _showProfileDetails(context);
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: Theme.of(context).primaryColor,
                          child: Text(
                            (_userName?.substring(0, 1).toUpperCase() ?? 'U'),
                            style: const TextStyle(
                              fontSize: 24,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _userName ?? 'User',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _userEmail ?? '',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: Colors.grey[400],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Theme Toggle - Already interactive
          Card(
            child: InkWell(
              onTap: () {
                _toggleTheme(!_isDarkMode);
              },
              borderRadius: BorderRadius.circular(12),
              child: SwitchListTile(
                title: const Text('Dark Mode'),
                subtitle: const Text('Toggle app theme'),
                value: _isDarkMode,
                onChanged: _toggleTheme,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Test Push Section - Expandable
          Card(
            child: ExpansionTile(
              leading: const Icon(Icons.notifications_active),
              title: const Text(
                'Test Push Notification',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: const Text(
                'Send a test push notification to your device',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _testPushTitleController,
                        decoration: const InputDecoration(
                          labelText: 'Title',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.title),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _testPushBodyController,
                        decoration: const InputDecoration(
                          labelText: 'Body',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.text_fields),
                        ),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isSendingPush ? null : _sendTestPush,
                          icon: _isSendingPush
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.send),
                          label: Text(_isSendingPush ? 'Sending...' : 'Send Test Push'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Logout - Already interactive with confirmation
          Card(
            child: InkWell(
              onTap: _isLoggingOut
                  ? null
                  : () {
                      _showLogoutConfirmation(context);
                    },
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                leading: _isLoggingOut
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.red),
                        ),
                      )
                    : const Icon(Icons.logout, color: Colors.red),
                title: Text(
                  _isLoggingOut ? 'Logging out...' : 'Logout',
                  style: const TextStyle(color: Colors.red),
                ),
                trailing: _isLoggingOut
                    ? null
                    : const Icon(Icons.chevron_right, color: Colors.grey),
                enabled: !_isLoggingOut,
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _themeManager.removeListener(_onThemeChanged);
    _testPushTitleController.dispose();
    _testPushBodyController.dispose();
    super.dispose();
  }
}

