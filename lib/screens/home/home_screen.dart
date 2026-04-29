// home_screen.dart – with Groq AI integration, updated for light theme
import 'package:fitness_ai_app/screens/workout_plan/workout_plan_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitness_ai_app/widgets/common/bottom_nav_bar.dart';
import 'package:fitness_ai_app/screens/fitness/fitness_screen.dart';
import 'package:fitness_ai_app/screens/nutrition/nutrition_screen.dart';
import 'package:fitness_ai_app/screens/insights/insights_screen.dart';
import 'package:fitness_ai_app/screens/profile/profile_setup_screen.dart';
import 'package:fitness_ai_app/screens/progress/log_workout_screen.dart';
import 'package:fitness_ai_app/screens/progress/log_meal_screen.dart';
import 'package:fitness_ai_app/widgets/common/ai_chat_bottom_sheet.dart';
import 'package:fitness_ai_app/services/groq_service.dart';
import 'package:fitness_ai_app/core/constants/app_colors.dart';
import 'package:fitness_ai_app/core/constants/app_text_styles.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          HomeTab(),
          FitnessScreen(),
          NutritionScreen(),
          InsightsScreen(),
        ],
      ),
      bottomNavigationBar: BottomNavBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
      ),
    );
  }
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _currentUser;
  String _userName = '';
  bool _profileComplete = false;
  String _aiInsight = 'Loading your personalized insight...';
  Map<String, dynamic> _todayStats = {
    'calories': 0,
    'workoutsCompleted': 0,
    'waterMl': 0,
  };
  int _streakDays = 0;
  bool _isLoading = true;
  Map<String, dynamic>? _userProfile;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    _currentUser = _auth.currentUser;
    if (_currentUser == null) return;

    await Future.wait([
      _fetchUserProfile(),
      _fetchTodayStats(),
      _fetchStreak(),
    ]);

    await _generateAiInsight();
    setState(() => _isLoading = false);
  }

  Future<void> _fetchUserProfile() async {
    try {
      final doc = await _firestore.collection('users').doc(_currentUser!.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        _userName = data['fullName'] ?? data['name'] ?? 'User';
        _profileComplete = data.containsKey('fitnessGoal') &&
            data.containsKey('activityLevel') &&
            data.containsKey('dietaryPreference');
        _userProfile = data;
      } else {
        _userName = 'User';
        _profileComplete = false;
        _userProfile = null;
      }
    } catch (e) {
      debugPrint('Error fetching profile: $e');
      _userName = 'User';
    }
  }

  Future<void> _fetchTodayStats() async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    try {
      final workoutQuery = await _firestore
          .collection('users')
          .doc(_currentUser!.uid)
          .collection('workoutLogs')
          .where('timestamp', isGreaterThanOrEqualTo: startOfDay)
          .where('timestamp', isLessThan: endOfDay)
          .get();

      int workoutsDone = workoutQuery.docs.length;
      int caloriesBurned = 0;
      for (var doc in workoutQuery.docs) {
        final burned = doc.data()['caloriesBurned'];
        if (burned is int) {
          caloriesBurned += burned;
        } else if (burned is num) caloriesBurned += burned.toInt();
      }

      final mealQuery = await _firestore
          .collection('users')
          .doc(_currentUser!.uid)
          .collection('mealLogs')
          .where('timestamp', isGreaterThanOrEqualTo: startOfDay)
          .where('timestamp', isLessThan: endOfDay)
          .get();

      int caloriesConsumed = 0;
      for (var doc in mealQuery.docs) {
        final cals = doc.data()['calories'];
        if (cals is int) {
          caloriesConsumed += cals;
        } else if (cals is num) caloriesConsumed += cals.toInt();
      }

      final waterQuery = await _firestore
          .collection('users')
          .doc(_currentUser!.uid)
          .collection('waterLogs')
          .where('timestamp', isGreaterThanOrEqualTo: startOfDay)
          .where('timestamp', isLessThan: endOfDay)
          .get();

      int totalWater = 0;
      for (var doc in waterQuery.docs) {
        final water = doc.data()['amountMl'];
        if (water is int) {
          totalWater += water;
        } else if (water is num) totalWater += water.toInt();
      }

      setState(() {
        _todayStats = {
          'calories': caloriesConsumed,
          'caloriesBurned': caloriesBurned,
          'workoutsCompleted': workoutsDone,
          'waterMl': totalWater,
        };
      });
    } catch (e) {
      debugPrint('Error fetching stats: $e');
    }
  }

  Future<void> _generateAiInsight() async {
    if (!_profileComplete || _userProfile == null) {
      setState(() {
        _aiInsight = '⚠️ Please complete your Smart Profile to get personalised AI insights.';
      });
      return;
    }

    setState(() => _aiInsight = '🤖 Generating AI insight...');

    try {
      final dataForAi = {
        'profile': _userProfile,
        'todayStats': _todayStats,
        'streakDays': _streakDays,
        'greeting': _getGreeting(),
      };

      final insight = await GroqService.generateFitnessInsight(dataForAi);
      setState(() => _aiInsight = insight);
    } catch (e) {
      setState(() => _aiInsight = 'Unable to generate insight. Please try again later.');
      debugPrint('Groq insight error: $e');
    }
  }

  Future<void> _fetchStreak() async {
    try {
      final now = DateTime.now();
      int streak = 0;
      for (int i = 0; i < 30; i++) {
        final day = now.subtract(Duration(days: i));
        final start = DateTime(day.year, day.month, day.day);
        final end = start.add(const Duration(days: 1));

        final workoutLogs = await _firestore
            .collection('users')
            .doc(_currentUser!.uid)
            .collection('workoutLogs')
            .where('timestamp', isGreaterThanOrEqualTo: start)
            .where('timestamp', isLessThan: end)
            .limit(1)
            .get();

        final mealLogs = await _firestore
            .collection('users')
            .doc(_currentUser!.uid)
            .collection('mealLogs')
            .where('timestamp', isGreaterThanOrEqualTo: start)
            .where('timestamp', isLessThan: end)
            .limit(1)
            .get();

        if (workoutLogs.docs.isNotEmpty || mealLogs.docs.isNotEmpty) {
          streak++;
        } else {
          break;
        }
      }
      setState(() => _streakDays = streak);
    } catch (e) {
      debugPrint('Error calculating streak: $e');
    }
  }

  void _openAiChat() {
    showAIChat(context);
  }

  Future<void> _generateWorkoutPlan() async {
    if (_userProfile == null || !_profileComplete) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please complete your profile first')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutPlanScreen(userProfile: _userProfile!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateString = '${_weekday(now.weekday)}, ${_month(now.month)} ${now.day}, ${now.year}';
    final greeting = _getGreeting();

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadDashboardData,
          color: AppColors.accent,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$greeting, $_userName 👋',
                            style: AppTextStyles.headingSmall.copyWith(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dateString,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.chat_bubble_outline, color: AppColors.accent),
                      onPressed: _openAiChat,
                      tooltip: 'Ask AI Coach',
                    ),
                    IconButton(
                      icon: Icon(Icons.notifications_none, color: AppColors.textPrimary),
                      onPressed: () {},
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Streak and profile status row
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.local_fire_department, color: AppColors.accent, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            '$_streakDays day streak',
                            style: TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (!_profileComplete)
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
                          ).then((_) => _loadDashboardData());
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 16),
                              const SizedBox(width: 4),
                              Text(
                                'Complete Profile',
                                style: TextStyle(
                                  color: AppColors.warning,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),

                // Horizontal progress cards
                Row(
                  children: [
                    _buildProgressCard(
                      icon: Icons.local_fire_department,
                      value: '${_todayStats['calories']} / ${_getDailyCalorieTarget()}',
                      label: 'Calories (in / target)',
                    ),
                    const SizedBox(width: 12),
                    _buildProgressCard(
                      icon: Icons.fitness_center,
                      value: '${_todayStats['workoutsCompleted']}',
                      label: 'Workouts Done',
                    ),
                    const SizedBox(width: 12),
                    _buildProgressCard(
                      icon: Icons.water_drop,
                      value: '${_todayStats['waterMl']}ml',
                      label: 'Water Intake',
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // AI Recommendation Card
                Row(
                  children: [
                    Text(
                      "Today's AI Recommendation",
                      style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                    ),
                    const Spacer(),
                    if (_profileComplete)
                      IconButton(
                        icon: Icon(Icons.refresh, color: AppColors.accent, size: 20),
                        onPressed: _generateAiInsight,
                        tooltip: 'Refresh insight',
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'AI INSIGHT',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: _generateWorkoutPlan,
                            child: Row(
                              children: [
                                Text(
                                  'Full Plan',
                                  style: TextStyle(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(Icons.auto_awesome, color: AppColors.accent, size: 14),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _aiInsight,
                        style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Quick Log Actions
                Text(
                  'Quick Log',
                  style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildQuickLogButton(
                        icon: Icons.fitness_center,
                        label: 'Log Workout',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const LogWorkoutScreen()),
                          ).then((_) => _loadDashboardData());
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildQuickLogButton(
                        icon: Icons.restaurant,
                        label: 'Log Meal',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const LogMealScreen()),
                          ).then((_) => _loadDashboardData());
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildQuickLogButton(
                        icon: Icons.water_drop,
                        label: 'Log Water',
                        onTap: () => _showWaterDialog(),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildQuickLogButton(
                        icon: Icons.monitor_weight,
                        label: 'Update Weight',
                        onTap: () => _showWeightDialog(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Incomplete profile reminder
                if (!_profileComplete)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.warning.withOpacity(0.9), AppColors.warning.withOpacity(0.7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '🚀 Unlock AI-powered plans',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Complete your Smart Profile to get personalised workout & meal recommendations.',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
                            ).then((_) => _loadDashboardData());
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.warning,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          child: const Text('Complete Profile Now'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressCard({required IconData icon, required String value, required String label}) {
    return Expanded(
      child: Card(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.surfaceLight, width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppColors.accent, size: 28),
              const SizedBox(height: 8),
              Text(
                value,
                style: AppTextStyles.bodyLarge.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
                softWrap: true,
                maxLines: 2,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: AppTextStyles.labelText.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
                overflow: TextOverflow.ellipsis,
                softWrap: true,
                maxLines: 2,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickLogButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.surfaceLight, width: 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.accent, size: 22),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showWaterDialog() async {
    final amount = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Add Water', style: TextStyle(color: AppColors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('How much water did you drink?', style: TextStyle(color: AppColors.textPrimary)),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _waterAmountButton(250, '250 ml'),
                _waterAmountButton(500, '500 ml'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _waterAmountButton(750, '750 ml'),
                _waterAmountButton(1000, '1 L'),
              ],
            ),
          ],
        ),
      ),
    );
    if (amount != null && amount > 0) {
      await _saveWaterLog(amount);
      await _fetchTodayStats();
      setState(() {});
    }
  }

  Widget _waterAmountButton(int ml, String label) {
    return ElevatedButton(
      onPressed: () => Navigator.pop(context, ml),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.surfaceLight,
        foregroundColor: AppColors.textPrimary,
      ),
      child: Text(label),
    );
  }

  Future<void> _saveWaterLog(int amountMl) async {
    if (_currentUser == null) return;
    await _firestore
        .collection('users')
        .doc(_currentUser!.uid)
        .collection('waterLogs')
        .add({
      'amountMl': amountMl,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _showWeightDialog() async {
    final weightController = TextEditingController();
    final result = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Update Weight', style: TextStyle(color: AppColors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Enter your current weight in kg', style: TextStyle(color: AppColors.textPrimary)),
            const SizedBox(height: 12),
            TextField(
              controller: weightController,
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'e.g., 72.5',
                hintStyle: TextStyle(color: AppColors.textSecondary),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                suffixText: 'kg',
                suffixStyle: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              final double? weight = double.tryParse(weightController.text);
              if (weight != null && weight > 0) Navigator.pop(context, weight);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent),
            child: Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (result != null) {
      await _firestore.collection('users').doc(_currentUser!.uid).update({
        'currentWeightKg': result,
        'lastWeightUpdate': FieldValue.serverTimestamp(),
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Weight updated successfully'), backgroundColor: AppColors.accent),
      );
    }
  }

  int _getDailyCalorieTarget() => 2200;

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _weekday(int w) => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][w - 1];
  String _month(int m) => const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][m - 1];
}