import 'package:flutter/material.dart';

class AppColors {
  // Light theme background colors
  static const Color primary = Color(0xFFF8F9FC);        // Main scaffold background (very light gray)
  static const Color surface = Color(0xFFFFFFFF);        // Card/sheet background (white)
  static const Color surfaceLight = Color(0xFFF1F3F7);   // Input fields, subtle dividers

  // Accent colors (blue primary, cyan secondary for actions/links)
  static const Color accent = Color(0xFF2469F5);          // Primary buttons, "Create Account", "Submit"
  static const Color accentSecondary = Color(0xFF06B6D4); // Secondary links, "Reset", "Sign in"

  // Text colors for readability on light backgrounds
  static const Color textPrimary = Color(0xFF1F2937);     // Dark gray, main text
  static const Color textSecondary = Color(0xFF6B7280);   // Medium gray, helper/label text

  // Status colors
  static const Color error = Color(0xFFEF4444);           // Red for error messages
  static const Color warning = Color(0xFFF59E0B);         // Amber for warnings
}