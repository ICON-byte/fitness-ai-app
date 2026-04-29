// screens/nutrition/nutrition_screen.dart – updated for light theme
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitness_ai_app/core/constants/app_colors.dart';
import 'package:fitness_ai_app/core/constants/app_text_styles.dart';
import 'package:fitness_ai_app/screens/progress/log_meal_screen.dart';
import 'package:fitness_ai_app/services/groq_service.dart';

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Map<String, dynamic>? _userProfile;
  String _dietaryPreference = 'balanced';
  String _fitnessGoal = 'general_fitness';
  String _aiMealPlan = 'Loading your personalised meal plan...';
  List<Map<String, dynamic>> _recentMeals = [];
  Map<String, dynamic> _todayNutrition = {
    'calories': 0,
    'protein': 0,
    'carbs': 0,
    'fat': 0,
  };
  int _dailyCalorieTarget = 2200;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNutritionData();
  }

  Future<void> _loadNutritionData() async {
    setState(() => _isLoading = true);
    final user = _auth.currentUser;
    if (user == null) return;

    await Future.wait([
      _fetchUserNutritionProfile(),
      _fetchTodayNutrition(),
      _fetchRecentMeals(),
    ]);

    await _generateOrRefreshMealPlan();
    setState(() => _isLoading = false);
  }

  Future<void> _fetchUserNutritionProfile() async {
    try {
      final doc = await _firestore.collection('users').doc(_auth.currentUser!.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        _userProfile = data;
        _dietaryPreference = data['dietaryPreference'] ?? 'balanced';
        
        final goals = data['fitnessGoal'];
        if (goals is List && goals.isNotEmpty) {
          _fitnessGoal = goals.first;
        } else if (goals is String) {
          _fitnessGoal = goals;
        } else {
          _fitnessGoal = 'general_fitness';
        }
        
        _dailyCalorieTarget = _calculateTargetCalories(
          data['activityLevel'] ?? 'moderate',
          _fitnessGoal,
        );
      }
    } catch (e) {
      debugPrint('Error fetching nutrition profile: $e');
    }
  }

  int _calculateTargetCalories(String activityLevel, String goal) {
    int baseCalories = 2200;
    if (activityLevel == 'sedentary') baseCalories = 2000;
    if (activityLevel == 'active') baseCalories = 2500;
    if (activityLevel == 'very_active') baseCalories = 2800;

    if (goal == 'weight_loss') return baseCalories - 500;
    if (goal == 'muscle_gain') return baseCalories + 300;
    return baseCalories;
  }

  Future<void> _fetchTodayNutrition() async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    try {
      final mealQuery = await _firestore
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .collection('mealLogs')
          .where('timestamp', isGreaterThanOrEqualTo: startOfDay)
          .where('timestamp', isLessThan: endOfDay)
          .get();

      int totalCalories = 0;
      int totalProtein = 0;
      int totalCarbs = 0;
      int totalFat = 0;

      for (var doc in mealQuery.docs) {
        final data = doc.data();
        totalCalories += (data['calories'] as num?)?.toInt() ?? 0;
        totalProtein += (data['protein'] as num?)?.toInt() ?? 0;
        totalCarbs += (data['carbs'] as num?)?.toInt() ?? 0;
        totalFat += (data['fat'] as num?)?.toInt() ?? 0;
      }

      setState(() {
        _todayNutrition = {
          'calories': totalCalories,
          'protein': totalProtein,
          'carbs': totalCarbs,
          'fat': totalFat,
        };
      });
    } catch (e) {
      debugPrint('Error fetching today\'s nutrition: $e');
    }
  }

  Future<void> _fetchRecentMeals() async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .collection('mealLogs')
          .orderBy('timestamp', descending: true)
          .limit(5)
          .get();

      final meals = query.docs.map((doc) {
        final data = doc.data();
        return {
          'mealName': data['mealName'] ?? 'Unknown meal',
          'calories': data['calories'] ?? 0,
          'timestamp': (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
        };
      }).toList();
      setState(() => _recentMeals = meals);
    } catch (e) {
      debugPrint('Error fetching recent meals: $e');
    }
  }

  Future<void> _generateOrRefreshMealPlan() async {
    if (_userProfile == null) {
      setState(() => _aiMealPlan = 'Complete your profile first to get a personalised meal plan.');
      return;
    }

    setState(() => _aiMealPlan = '🤖 Generating your AI meal plan...');

    try {
      final mealPlan = await GroqService.generateMealPlan(_userProfile!);
      setState(() => _aiMealPlan = mealPlan);
      await _saveMealPlanToFirestore(mealPlan);
    } catch (e) {
      debugPrint('Groq meal plan error: $e');
      setState(() => _aiMealPlan = 'Unable to generate meal plan. Please try again later.');
    }
  }

  Future<void> _saveMealPlanToFirestore(String plan) async {
    try {
      await _firestore
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .collection('mealPlans')
          .add({
        'planDescription': plan,
        'generatedAt': FieldValue.serverTimestamp(),
        'dietaryPreference': _dietaryPreference,
        'fitnessGoal': _fitnessGoal,
      });
    } catch (e) {
      debugPrint('Error saving meal plan to Firestore: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final remainingCalories = _dailyCalorieTarget - (_todayNutrition['calories'] ?? 0);

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: Scaffold(
        backgroundColor: AppColors.primary,
        appBar: AppBar(
          title: Text('Nutrition', style: TextStyle(color: AppColors.textPrimary)),
          backgroundColor: AppColors.primary,
          elevation: 0,
          iconTheme: IconThemeData(color: AppColors.textPrimary),
        ),
        body: RefreshIndicator(
          onRefresh: _loadNutritionData,
          color: AppColors.accent,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Today's Nutrition Summary Card
                Text(
                  "Today's Intake",
                  style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.surfaceLight),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildMacroCard('Calories', '${_todayNutrition['calories']}', 'of $_dailyCalorieTarget',
                              Icons.local_fire_department, Colors.orange),
                          _buildMacroCard('Protein', '${_todayNutrition['protein']}g', 'target ~${(_dailyCalorieTarget * 0.3 / 4).round()}g',
                              Icons.fitness_center, AppColors.accent),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildMacroCard('Carbs', '${_todayNutrition['carbs']}g', 'target ~${(_dailyCalorieTarget * 0.5 / 4).round()}g',
                              Icons.grain, Colors.lightBlue),
                          _buildMacroCard('Fat', '${_todayNutrition['fat']}g', 'target ~${(_dailyCalorieTarget * 0.2 / 9).round()}g',
                              Icons.water_drop, Colors.blueAccent),
                        ],
                      ),
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: (_todayNutrition['calories'] ?? 0) / _dailyCalorieTarget,
                        backgroundColor: AppColors.surfaceLight,
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accent),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        remainingCalories > 0
                            ? '$remainingCalories calories remaining'
                            : 'Calorie goal met! 🎉',
                        style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // AI Meal Plan Card
                Text(
                  "Today's AI Meal Plan",
                  style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.surfaceLight),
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
                            child: const Text(
                              'AI SUGGESTION',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: _generateOrRefreshMealPlan,
                            child: Icon(Icons.refresh, color: AppColors.accent, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _aiMealPlan,
                        style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary, height: 1.5),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const LogMealScreen()),
                            ).then((_) => _loadNutritionData());
                          },
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Log a Meal'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Recent Meals Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent Meals',
                      style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                    ),
                    TextButton(
                      onPressed: () {
                        // TODO: Navigate to full meal history
                      },
                      child: Text('View All', style: TextStyle(color: AppColors.accent)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _recentMeals.isEmpty
                    ? Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.surfaceLight),
                        ),
                        child: Center(
                          child: Text(
                            'No meals logged yet.\nTap "Log a Meal" to get started!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _recentMeals.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (ctx, index) {
                          final meal = _recentMeals[index];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.surfaceLight),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.accent.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(Icons.restaurant, color: AppColors.accent),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        meal['mealName'],
                                        style: AppTextStyles.bodyMedium.copyWith(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${meal['calories']} kcal',
                                        style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  _formatDate(meal['timestamp'] as DateTime),
                                  style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                const SizedBox(height: 24),

                // Quick tips card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.accent.withOpacity(0.1), AppColors.surface],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.accent.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.lightbulb, color: AppColors.accent, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hydration Tip',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Aim for 2-3 litres of water daily. Stay hydrated!',
                              style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMacroCard(String title, String value, String subtitle, IconData icon, Color iconColor) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(height: 4),
            Text(
              value,
              style: AppTextStyles.bodyLarge.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
            ),
            Text(
              subtitle,
              style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary, fontSize: 9),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    if (date.day == now.day && date.month == now.month && date.year == now.year) {
      return 'Today';
    }
    return '${date.day}/${date.month}';
  }
}