import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../constants/colors.dart';
import '../constants/app_constants.dart';

class AuthFooter extends StatelessWidget {
  const AuthFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [veryDarkPurple.withValues(alpha: 0.8), darkPurple.withValues(alpha: 0.8)],
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          return Row(
            mainAxisAlignment: isMobile ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
            children: [
              if (!isMobile)
                Text(
                  AppConstants.copyright,
                  style: TextStyle(color: vibrantOrange, fontWeight: FontWeight.w500),
                ),
              Wrap(
                spacing: 8,
                children: [
                  _socialIcon(FontAwesomeIcons.instagram, vibrantOrange),
                  _socialIcon(FontAwesomeIcons.whatsapp, vibrantOrange),
                  _socialIcon(FontAwesomeIcons.facebook, const Color(0xFF9B7FD9)), // Very visible light purple
                  _socialIcon(FontAwesomeIcons.tiktok, Colors.white),
                  _socialIcon(FontAwesomeIcons.youtube, Colors.white),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _socialIcon(IconData icon, Color color) {
    return IconButton(
      icon: FaIcon(icon, color: color, size: 20),
      onPressed: () {},
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      padding: EdgeInsets.zero,
    );
  }
}