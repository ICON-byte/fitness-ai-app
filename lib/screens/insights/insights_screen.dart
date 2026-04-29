// screens/insights/insights_screen.dart – updated for light theme
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitness_ai_app/core/constants/app_colors.dart';
import 'package:fitness_ai_app/core/constants/app_text_styles.dart';
import 'package:fitness_ai_app/services/groq_service.dart';
import 'package:intl/intl.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Map<String, dynamic>? _userProfile;
  List<Map<String, dynamic>> _insights = [];
  Map<String, dynamic> _latestInsight = {};
  Map<String, dynamic> _weeklyStats = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInsights();
  }

  Future<void> _loadInsights() async {
    setState(() => _isLoading = true);
    final user = _auth.currentUser;
    if (user == null) return;

    await Future.wait([
      _fetchUserProfile(),
      _fetchAllInsights(),
      _fetchWeeklyStats(),
    ]);

    if (_insights.isEmpty && _userProfile != null) {
      await _generateNewInsight();
    }

    setState(() => _isLoading = false);
  }

  Future<void> _fetchUserProfile() async {
    try {
      final doc = await _firestore.collection('users').doc(_auth.currentUser!.uid).get();
      if (doc.exists) {
        _userProfile = doc.data();
      }
    } catch (e) {
      debugPrint('Error fetching profile for insights: $e');
    }
  }

  Future<void> _fetchAllInsights() async {
    try {
      final query = await _firestore
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .collection('insights')
          .orderBy('createdAt', descending: true)
          .get();

      final fetchedInsights = query.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'message': data['message'] ?? 'No message',
          'type': data['type'] ?? 'general',
          'createdAt': (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        };
      }).toList();

      setState(() {
        _insights = fetchedInsights;
        if (fetchedInsights.isNotEmpty) {
          _latestInsight = fetchedInsights.first;
        }
      });
    } catch (e) {
      debugPrint('Error fetching insights: $e');
    }
  }

  Future<void> _fetchWeeklyStats() async {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));

    try {
      final workoutQuery = await _firestore
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .collection('workoutLogs')
          .where('timestamp', isGreaterThanOrEqualTo: weekAgo)
          .get();

      final workoutCount = workoutQuery.docs.length;
      int totalCaloriesBurned = 0;
      for (var doc in workoutQuery.docs) {
        totalCaloriesBurned += (doc.data()['caloriesBurned'] as num?)?.toInt() ?? 0;
      }

      final mealQuery = await _firestore
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .collection('mealLogs')
          .where('timestamp', isGreaterThanOrEqualTo: weekAgo)
          .get();

      int totalCaloriesConsumed = 0;
      for (var doc in mealQuery.docs) {
        totalCaloriesConsumed += (doc.data()['calories'] as num?)?.toInt() ?? 0;
      }

      final waterQuery = await _firestore
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .collection('waterLogs')
          .where('timestamp', isGreaterThanOrEqualTo: weekAgo)
          .get();

      int totalWater = 0;
      for (var doc in waterQuery.docs) {
        totalWater += (doc.data()['amountMl'] as num?)?.toInt() ?? 0;
      }

      setState(() {
        _weeklyStats = {
          'workoutCount': workoutCount,
          'totalCaloriesBurned': totalCaloriesBurned,
          'totalCaloriesConsumed': totalCaloriesConsumed,
          'averageCaloriesPerDay': (totalCaloriesConsumed / 7).round(),
          'totalWaterMl': totalWater,
          'averageWaterPerDay': (totalWater / 7).round(),
          'activeDays': workoutQuery.docs.map((e) => (e.data()['timestamp'] as Timestamp).toDate().day).toSet().length,
        };
      });
    } catch (e) {
      debugPrint('Error fetching weekly stats: $e');
    }
  }

  Future<void> _generateNewInsight() async {
    if (_userProfile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complete your profile first to get AI insights.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final dataForAi = {
        'profile': _userProfile,
        'weeklyStats': _weeklyStats,
        'currentDate': DateTime.now().toIso8601String(),
      };

      final insightMessage = await GroqService.generateFitnessInsight(dataForAi);

      final user = _auth.currentUser!;
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('insights')
          .add({
        'message': insightMessage,
        'type': 'generated',
        'createdAt': FieldValue.serverTimestamp(),
      });

      await _loadInsights();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New AI insight generated!')),
      );
    } catch (e) {
      debugPrint('Groq insight generation error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to generate insight: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: Scaffold(
        backgroundColor: AppColors.primary,
        appBar: AppBar(
          title: Text('AI Insights', style: TextStyle(color: AppColors.textPrimary)),
          backgroundColor: AppColors.primary,
          elevation: 0,
          iconTheme: IconThemeData(color: AppColors.textPrimary),
          actions: [
            IconButton(
              icon: Icon(Icons.refresh, color: AppColors.accent),
              onPressed: _loadInsights,
              tooltip: 'Refresh insights',
            ),
            IconButton(
              icon: Icon(Icons.auto_awesome, color: AppColors.accent),
              onPressed: _generateNewInsight,
              tooltip: 'Generate new AI insight',
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _loadInsights,
          color: AppColors.accent,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Latest insight (featured)
                if (_latestInsight.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.accent.withOpacity(0.1), AppColors.surface],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.accent.withOpacity(0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.psychology, color: AppColors.accent, size: 22),
                            const SizedBox(width: 8),
                            Text(
                              'Latest AI Insight',
                              style: AppTextStyles.labelText.copyWith(color: AppColors.accent),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _latestInsight['message'],
                          style: AppTextStyles.bodyLarge.copyWith(
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          DateFormat('MMM d, yyyy - hh:mm a').format(_latestInsight['createdAt']),
                          style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 32),

                // Weekly progress summary
                Text(
                  'Weekly Progress',
                  style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.surfaceLight),
                  ),
                  child: Column(
                    children: [
                      _buildStatRow(Icons.fitness_center, 'Workouts this week', _weeklyStats['workoutCount']?.toString() ?? '0', 'sessions'),
                      Divider(color: AppColors.surfaceLight, height: 24),
                      _buildStatRow(Icons.local_fire_department, 'Calories consumed (7d)', _weeklyStats['totalCaloriesConsumed']?.toString() ?? '0', 'kcal'),
                      _buildStatRow(Icons.water_drop, 'Water intake (7d)', _weeklyStats['totalWaterMl']?.toString() ?? '0', 'ml'),
                      Divider(color: AppColors.surfaceLight, height: 24),
                      _buildStatRow(Icons.calendar_today, 'Active days', _weeklyStats['activeDays']?.toString() ?? '0', 'days'),
                      _buildStatRow(Icons.bar_chart, 'Avg daily calories', _weeklyStats['averageCaloriesPerDay']?.toString() ?? '0', 'kcal'),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // All insights history
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Insights History',
                      style: AppTextStyles.headingSmall.copyWith(color: AppColors.textPrimary),
                    ),
                    if (_insights.length > 1)
                      TextButton(
                        onPressed: () {
                          // Optionally show a dialog with full history
                        },
                        child: Text(
                          'See all',
                          style: TextStyle(color: AppColors.accent),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _insights.isEmpty
                    ? Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.surfaceLight),
                        ),
                        child: Center(
                          child: Text(
                            'No insights yet.\nTap the ✨ button to generate your first AI insight!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _insights.length > 5 ? 5 : _insights.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (ctx, index) {
                          final insight = _insights[index];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.surfaceLight),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.lightbulb, color: AppColors.accent, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        insight['message'],
                                        style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  DateFormat('MMM d, yyyy').format(insight['createdAt']),
                                  style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatRow(IconData icon, String label, String value, String unit) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, color: AppColors.accent, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary),
            ),
          ),
          Text(
            value,
            style: AppTextStyles.bodyLarge.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            unit,
            style: AppTextStyles.labelText.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}