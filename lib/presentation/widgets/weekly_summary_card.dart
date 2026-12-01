// ABOUTME: Presents a station's weekly pollen category or latest measured status.
// ABOUTME: Labels the reporting period and identifies historical measurements.

import 'package:flutter/material.dart';

/// Presentational card showing a station's pollen category and reporting period.
class WeeklySummaryCard extends StatelessWidget {
  const WeeklySummaryCard({
    super.key,
    required this.locationName,
    required this.overallStatus,
    required this.statusColor,
    required this.weekOrDateLabel,
    required this.isShowingHistoricalData,
    required this.isWeeklySummary,
  });

  final String locationName;
  final String overallStatus;
  final Color statusColor;
  final String weekOrDateLabel;
  final bool isShowingHistoricalData;
  final bool isWeeklySummary;

  @override
  Widget build(BuildContext context) {
    final foreground = statusColor.computeLuminance() > 0.179
        ? Colors.black
        : Colors.white;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [statusColor, statusColor.withAlpha(179)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: statusColor.withAlpha(77),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isWeeklySummary
                          ? 'Nedeljni pregled'
                          : 'Poslednje merenje',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      locationName,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          weekOrDateLabel,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(color: foreground),
                        ),
                        if (isShowingHistoricalData) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.history,
                                  size: 12,
                                  color: foreground,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Istorijski podaci',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: foreground),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.eco, color: foreground, size: 32),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Ukupna kategorija rizika: $overallStatus',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
