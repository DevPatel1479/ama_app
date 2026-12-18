import 'package:ama_legal_solutions/screens/features/profile/user_account_screen.dart';
import 'package:flutter/material.dart';

class ProfileScreenHelper {
  static Widget getScreen(
    BuildContext context,
    String name,
    String email,
    String profilePhoto,
    String phone,
    String role,
  ) {
    return UserAccountScreen(
      name: name,
      email: email,
      profilePhoto: profilePhoto,
      phone: phone,
      role: role,
    );
  }
}
