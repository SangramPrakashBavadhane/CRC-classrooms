import 'package:flutter/material.dart';

/// Rough placeholder page: shows "Hello, this page is of <title>" until built.
class StubFeaturePage extends StatelessWidget {
  final String pageTitle;
  final String powerName;
  final String plannedSummary;

  const StubFeaturePage({
    super.key,
    required this.pageTitle,
    required this.powerName,
    required this.plannedSummary,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(pageTitle)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Hello, this page is of $pageTitle',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Chip(label: Text('Power: $powerName')),
              const SizedBox(height: 12),
              Text(
                plannedSummary,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
