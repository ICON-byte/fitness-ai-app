import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common/custom_text_field.dart';
import '../home/home_screen.dart';

class ProfileSetupScreen extends StatefulWidget {
  final String? fullName;
  final String? uid;
  const ProfileSetupScreen({super.key, this.fullName, this.uid});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  int _step = 0;
  bool _loading = false;

  // Step 1
  final _fullNameController = TextEditingController();
  final _ageController = TextEditingController();
  String? _gender;

  // Step 2
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  String? _activityLevel;

  // Step 3
  final List<String> _fitnessGoals = [];
  String? _dietaryPreference;

  @override
  void initState() {
    super.initState();
    if (widget.fullName != null) _fullNameController.text = widget.fullName!;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_step < 2) {
      setState(() => _step++);
    } else {
      _finishSetup();
    }
  }

  Future<void> _finishSetup() async {
    setState(() => _loading = true);
    try {
      String uid = widget.uid ?? '';
      if (uid.isEmpty) {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          throw Exception('No authenticated user found. Please log in again.');
        }
        uid = user.uid;
      }

      await FirestoreService.saveUserProfile(uid, {
        'fullName': _fullNameController.text.trim(),
        'age': int.tryParse(_ageController.text.trim()),
        'gender': _gender,
        'weightKg': double.tryParse(_weightController.text.trim()),
        'heightCm': double.tryParse(_heightController.text.trim()),
        'activityLevel': _activityLevel,
        'fitnessGoal': _fitnessGoals,
        'dietaryPreference': _dietaryPreference,
        'profileComplete': true,
      });
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  Widget _buildStepIndicator() {
    List<Widget> indicators = [];
    for (int i = 0; i < 3; i++) {
      if (_step > i) {
        indicators.add(
          Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.accent,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, color: Colors.white, size: 16),
          ),
        );
      } else if (_step == i) {
        indicators.add(
          Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.accent,
              shape: BoxShape.circle,
            ),
          ),
        );
      } else {
        indicators.add(
          Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.textSecondary),
              color: Colors.transparent,
              shape: BoxShape.circle,
            ),
          ),
        );
      }
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: indicators,
    );
  }

  Widget _buildGenderPills() {
    final genders = ['Male', 'Female', 'Other'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: genders.map((g) {
        final selected = _gender == g;
        return GestureDetector(
          onTap: () => setState(() => _gender = g),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.accent : AppColors.surfaceLight,
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.textSecondary,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              g,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildActivityLevelPills() {
    final levels = [
      'Sedentary',
      'Lightly Active',
      'Moderately Active',
      'Very Active',
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: levels.map((l) {
        final selected = _activityLevel == l;
        return GestureDetector(
          onTap: () => setState(() => _activityLevel = l),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.accent : AppColors.surfaceLight,
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.textSecondary,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              l,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFitnessGoalPills() {
    final goals = [
      'Lose Weight',
      'Build Muscle',
      'Improve Endurance',
      'Stay Healthy',
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: goals.map((g) {
        final selected = _fitnessGoals.contains(g);
        return GestureDetector(
          onTap: () => setState(() {
            if (selected) {
              _fitnessGoals.remove(g);
            } else {
              _fitnessGoals.add(g);
            }
          }),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.accent : AppColors.surfaceLight,
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.textSecondary,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              g,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDietaryPreferencePills() {
    final prefs = [
      'No Preference',
      'Vegetarian',
      'Vegan',
      'High Protein',
      'Low Carb',
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: prefs.map((p) {
        final selected = _dietaryPreference == p;
        return GestureDetector(
          onTap: () => setState(() => _dietaryPreference = p),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.accent : AppColors.surfaceLight,
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.textSecondary,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              p,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStepContent() {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tell Us About You', style: AppTextStyles.headingLarge.copyWith(color: AppColors.textPrimary)),
            const SizedBox(height: 24),
            CustomTextField(
              label: 'Full Name',
              controller: _fullNameController,
              icon: Icons.person_outline,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              label: 'Age',
              controller: _ageController,
              icon: Icons.cake_outlined,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildGenderPills(),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your Measurements', style: AppTextStyles.headingLarge.copyWith(color: AppColors.textPrimary)),
            const SizedBox(height: 24),
            CustomTextField(
              label: 'Weight (kg)',
              controller: _weightController,
              icon: Icons.monitor_weight_outlined,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              label: 'Height (cm)',
              controller: _heightController,
              icon: Icons.height_outlined,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildActivityLevelPills(),
          ],
        );
      case 2:
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your Goals', style: AppTextStyles.headingLarge.copyWith(color: AppColors.textPrimary)),
            const SizedBox(height: 24),
            _buildFitnessGoalPills(),
            const SizedBox(height: 16),
            _buildDietaryPreferencePills(),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildStepIndicator(),
                  const SizedBox(height: 32),
                  Expanded(
                    child: SingleChildScrollView(child: _buildStepContent()),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _nextStep,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        _step < 2 ? 'Next' : 'Finish Setup',
                        style: AppTextStyles.buttonText.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            Container(
              color: Colors.black.withOpacity(0.4),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}