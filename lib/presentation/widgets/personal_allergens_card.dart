// ABOUTME: Lists the user's saved allergens and their station reading date.
// ABOUTME: Distinguishes missing readings from measured zero concentrations.

import 'package:flutter/material.dart';

class PersonalAllergensCard extends StatelessWidget {
  const PersonalAllergensCard({
    super.key,
    required this.items,
    required this.measurementDate,
    required this.isLoading,
    required this.onChooseAllergens,
  });

  final List<({String name, int? concentration})> items;
  final String? measurementDate;
  final bool isLoading;
  final VoidCallback onChooseAllergens;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Moji alergeni',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            if (items.isEmpty) ...[
              const Text('Niste izabrali alergene.'),
              TextButton(
                onPressed: onChooseAllergens,
                child: const Text('Izaberi alergene'),
              ),
            ] else ...[
              if (measurementDate != null) Text('Podaci od $measurementDate'),
              if (isLoading) const Text('Učitavanje podataka...'),
              for (final (:name, :concentration) in items) ...[
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: Text(name)),
                    if (!isLoading) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: Text(
                          concentration == null
                              ? 'Nema podataka'
                              : '$concentration zrna/m³',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
