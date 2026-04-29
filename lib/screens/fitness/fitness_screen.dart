// screens/fitness/fitness_screen.dart – updated for light theme
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitness_ai_app/core/constants/app_colors.dart';
import 'package:fitness_ai_app/core/constants/app_text_styles.dart';
import 'package:fitness_ai_app/screens/progress/log_workout_screen.dart';
import 'package:fitness_ai_app/services/groq_service.dart';

class FitnessScreen extends StatefulWidget {
  const FitnessScreen({super.key});

  @override
  State<FitnessScreen> createState() => _FitnessScreenState();
}

class _FitnessScreenState extends State<FitnessScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Map<String, dynamic>? _userProfile;
  String _fitnessGoal = 'general_fitness';
  String _activityLevel = 'moderate';
  String _aiWorkoutPlan = 'Loading your personalised plan...';
  List<Map<String, dynamic>> _recentWorkouts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFitnessData();
  }

  Future<void> _loadFitnessData() async {
    setState(() => _isLoading = true);
    final user = _auth.currentUser;
    if (user == null) return;

    await Future.wait([
      _fetchUserFitnessProfile(),
      _fetchRecentWorkouts(),
    ]);

    await _generateOrRefreshWorkoutPlan();
    setState(() => _isLoading = false);
  }

  Future<void> _fetchUserFitnessProfile() async {
    try {
      final doc = await _firestore.collection('users').doc(_auth.currentUser!.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        _userProfile = data;
        final goals = data['fitnessGoal'];
        if (goals is List && goals.isNotEmpty) {
          _fitnessGoal = goals.first;
        } else if (goals is String) {
          _fitnessGoal = goals;
        } else {
          _fitnessGoal = 'general_fitness';
        }
        _activityLevel = data['activityLevel'] ?? 'moderate';
      }
    } catch (e) {
      debugPrint('Error fetching fitness profile: $e');
    }
  }

  Future<void> _fetchRecentWorkouts() async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .collection('workoutLogs')
          .orderBy('timestamp', descending: true)
          .limit(5)
          .get();

      final workouts = query.docs.map((doc) {
        final data = doc.data();
        return {
          'workoutName': data['workoutName'] ?? 'Unknown',
          'durationMinutes': data['durationMinutes'] ?? 0,
          'caloriesBurned': data['caloriesBurned'] ?? 0,
          'date': (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
        };
      }).toList();
      setState(() => _recentWorkouts = workouts);
    } catch (e) {
      debugPrint('Error fetching recent workouts: $e');
    }
  }

  Future<void> _generateOrRefreshWorkoutPlan() async {
    if (_userProfile == null) {
      setState(() => _aiWorkoutPlan = 'Complete your profile first to get a personalised plan.');
      return;
    }

    setState(() => _aiWorkoutPlan = '🤖 Generating your AI workout plan...');

    try {
      final plan = await GroqService.generateWorkoutPlan(_userProfile!);
      setState(() => _aiWorkoutPlan = plan);
      await _savePlanToFirestore(plan);
    } catch (e) {
      debugPrint('Groq workout plan error: $e');
      setState(() => _aiWorkoutPlan = 'Unable to generate plan. Please try again later.');
    }
  }

  Future<void> _savePlanToFirestore(String plan) async {
    try {
      await _firestore
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .collection('workoutPlans')
          .add({
        'planDescription': plan,
        'generatedAt': FieldValue.serverTimestamp(),
        'fitnessGoal': _fitnessGoal,
        'activityLevel': _activityLevel,
      });
    } catch (e) {
      debugPrint('Error saving plan to Firestore: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: Scaffold(
        backgroundColor: AppColors.primary,
        appBar: AppBar(
          title: Text('Fitness', style: TextStyle(color: AppColors.textPrimary)),
          backgroundColor: AppColors.primary,
          elevation: 0,
          iconTheme: IconThemeData(color: AppColors.textPrimary),
        ),
        body: RefreshIndicator(
          onRefresh: _loadFitnessData,
          color: AppColors.accent,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Today's AI Workout Plan Card
                Text(
                  "Today's AI Workout Plan",
                  style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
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
                            child: const Text(
                              'AI GENERATED',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: _generateOrRefreshWorkoutPlan,
                            child: Icon(Icons.refresh, color: AppColors.accent, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _aiWorkoutPlan,
                        style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary, height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const LogWorkoutScreen()),
                            ).then((_) => _loadFitnessData());
                          },
                          icon: const Icon(Icons.fitness_center, size: 18),
                          label: const Text('Log This Workout'),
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

                // Recent Workouts Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent Workouts',
                      style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                    ),
                    TextButton(
                      onPressed: () {
                        // TODO: Navigate to full workout history
                      },
                      child: Text('View All', style: TextStyle(color: AppColors.accent)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _recentWorkouts.isEmpty
                    ? Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.surfaceLight),
                        ),
                        child: Center(
                          child: Text(
                            'No workouts logged yet.\nTap "Log Workout" to get started!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _recentWorkouts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (ctx, index) {
                          final workout = _recentWorkouts[index];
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
                                  child: Icon(Icons.fitness_center, color: AppColors.accent),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        workout['workoutName'],
                                        style: AppTextStyles.bodyMedium.copyWith(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${workout['durationMinutes']} min • ${workout['caloriesBurned']} kcal',
                                        style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  _formatDate(workout['date']),
                                  style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                const SizedBox(height: 32),

                // AI Exercise Recommendations
                Text(
                  'Recommended Exercises',
                  style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 110,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    itemCount: _getRecommendedExercises().length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (ctx, index) {
                      final exercise = _getRecommendedExercises()[index];
                      return Container(
                        width: 140,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.surfaceLight),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(exercise['icon'], color: AppColors.accent, size: 32),
                            const SizedBox(height: 8),
                            Text(
                              exercise['name'],
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              exercise['sets'],
                              style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      );
                    },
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

  List<Map<String, dynamic>> _getRecommendedExercises() {
    return [
      {'icon': Icons.directions_run, 'name': 'Jumping Jacks', 'sets': '3 x 30s'},
      {'icon': Icons.fitness_center, 'name': 'Push-ups', 'sets': '3 x 12'},
      {'icon': Icons.accessibility_new, 'name': 'Squats', 'sets': '3 x 15'},
      {'icon': Icons.directions_walk, 'name': 'Lunges', 'sets': '3 x 10 each leg'},
    ];
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    if (date.day == now.day && date.month == now.month && date.year == now.year) {
      return 'Today';
    }
    return '${date.day}/${date.month}';
  }
}