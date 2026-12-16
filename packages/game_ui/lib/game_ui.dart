import 'package:flutter/material.dart';

class GameStatusView extends StatelessWidget {
  const GameStatusView({super.key, required this.message, this.retry});

  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (retry == null) ...[
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
          ],
          Text(message, textAlign: TextAlign.center),
          if (retry != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: retry, child: const Text('重试')),
          ],
        ],
      ),
    ),
  );
}
