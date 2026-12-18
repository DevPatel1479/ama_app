import 'package:ama_legal_solutions/screens/features/casedesk/client_case_desk_screen.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

String normalizeUrl(String url) {
  if (url.startsWith('http://') || url.startsWith('https://')) {
    return url;
  }

  if (url.startsWith('www.')) {
    return 'https://$url';
  }

  return 'https://$url';
}

Future<void> openBlog({String? matchedText}) async {
  final Uri blogUri = Uri.parse("https://www.amalegalsolutions.com/blog");
  if (matchedText != null) {
    final Uri matchedTextUri = Uri.parse(normalizeUrl(matchedText));

    if (!await launchUrl(
      matchedTextUri,
      mode: LaunchMode.externalApplication,
    )) {
      debugPrint("Could not open blog link");
    }
  } else if (!await launchUrl(blogUri, mode: LaunchMode.externalApplication)) {
    debugPrint("Could not open blog link");
  }
}

class DarkOverViewCaseDeskScreen extends StatelessWidget {
  const DarkOverViewCaseDeskScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ClientCaseDeskScreen(isDark: true);
  }
}

class BlinkingDot extends StatefulWidget {
  const BlinkingDot({super.key, this.size = 10});

  final double size;

  @override
  State<BlinkingDot> createState() => _BlinkingDotState();
}

class _BlinkingDotState extends State<BlinkingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: const BoxDecoration(
          color: Color(0xFFF2CE63),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
