// lib/widgets/ai_insight_card.dart – updated for light theme
import 'package:flutter/material.dart';
import '../../services/groq_service.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';

class AIInsightCard extends StatefulWidget {
  final Map<String, dynamic> userProfile;
  const AIInsightCard({super.key, required this.userProfile});

  @override
  State<AIInsightCard> createState() => _AIInsightCardState();
}

class _AIInsightCardState extends State<AIInsightCard> {
  String _insight = '';
  bool _loading = false;

  Future<void> _loadInsight() async {
    setState(() => _loading = true);
    try {
      final result = await GroqService.generateFitnessInsight(widget.userProfile);
      setState(() => _insight = result);
    } catch (e) {
      setState(() => _insight = 'Failed to load insight. Please try again.');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.surfaceLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, color: AppColors.accent),
                const SizedBox(width: 8),
                Text(
                  'AI Fitness Insight',
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.refresh, color: AppColors.accent),
                  onPressed: _loading ? null : _loadInsight,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              Center(
                child: CircularProgressIndicator(color: AppColors.accent),
              )
            else if (_insight.isEmpty)
              Text(
                'Tap refresh to get a personalized insight.',
                style: TextStyle(color: AppColors.textSecondary),
              )
            else
              Text(
                _insight,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary),
              ),
          ],
        ),
      ),
    );
  }
}