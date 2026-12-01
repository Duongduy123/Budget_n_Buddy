import 'package:flutter/material.dart';

import '../../../../core/design/design_tokens.dart';
import '../pages/buddy_chat_page.dart';

class BuddyChatSheet extends StatelessWidget {
  const BuddyChatSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const BuddyChatSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.88,
      decoration: const BoxDecoration(
        color: BbColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: const BuddyChatPage(embeddedInSheet: true),
    );
  }
}
