// ABOUTME: About tab content — allergen reference table, data source credits, and app version.
// ABOUTME: Shows allergenicity index legend for all tracked allergens.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:udahni/core/constants/links.dart';
import 'package:udahni/core/helpers/allergen_type_helper.dart';
import 'package:udahni/core/helpers/severity_helper.dart';
import 'package:udahni/core/services/onboarding_service.dart';
import 'package:udahni/data/models/allergen.dart';
import 'package:udahni/data/government_sources.dart';
import 'package:udahni/presentation/viewmodels/home_view_model.dart';
import 'package:udahni/presentation/widgets/error_state.dart';
import 'package:udahni/presentation/widgets/external_link_tile.dart';

//--------------------------------------------------------------------------
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

//--------------------------------------------------------------------------
class _AboutScreenState extends State<AboutScreen> {
  String? _version;
  GovernmentSources? _governmentSources;

  @override
  void initState() {
    super.initState();
    _loadVersion();
    GovernmentSources.load().then((sources) {
      if (mounted) setState(() => _governmentSources = sources);
    });
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _version = info.version);
    } catch (_) {
      // App information stays available even when package metadata is unavailable.
    }
  }

  Future<void> _replayIntro() async {
    final service = context.read<OnboardingService>();
    final navigator = Navigator.of(context);
    await service.resetOnboarding();
    if (!mounted) return;
    unawaited(navigator.pushReplacementNamed('/onboarding'));
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HomeViewModel>();
    return _buildBody(context, viewModel);
  }

  //--------------------------------------------------------------------------
  Widget _buildBody(BuildContext context, HomeViewModel viewModel) {
    final allergens = viewModel.allergens;
    final colors = Theme.of(context).colorScheme;
    final mutedTextColor = colors.onSurfaceVariant;
    final overview = _buildInfoCard(
      context: context,
      icon: Icons.info_outline,
      title: 'O aplikaciji',
      content:
          'Ova aplikacija prikazuje otvorene podatke o koncentraciji polena u '
          'Srbiji. Cilj aplikacije je obrazovni — da omogući svim '
          'zainteresovanim građanima lak pristup ovim podacima.',
    );
    final independence = _buildInfoCard(
      context: context,
      icon: Icons.gavel,
      title: 'Napomena o nezavisnosti',
      content:
          'Aplikaciju razvija nezavisan izdavač Serbia Open Data i nije '
          'povezana ni sa jednim državnim organom, institucijom ili '
          'organizacijom. Podaci se preuzimaju od Agencije za zaštitu životne '
          'sredine i koriste se isključivo u informativne i obrazovne svrhe.',
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                    colors.primary.withValues(alpha: 0.12),
                    colors.surface,
                  ),
                  colors.surface,
                ],
              ),
            ),
            child: Column(
              children: [
                // logo
                Image.asset('assets/icon/icon.png', width: 80, height: 80),
                const SizedBox(height: 8.0),
                Text(
                  'Udahni',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 4),
                const Text('Serbia Open Data'),
                if (_governmentSources != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _governmentSources!.disclaimer,
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 4),
                const Text(
                  'Polen i alergeni u Srbiji',
                  textAlign: TextAlign.center,
                ),

                // version
                if (_version != null) ...[
                  const SizedBox(height: 4.0),
                  Text(
                    'Verzija $_version',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: mutedTextColor),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (MediaQuery.sizeOf(context).width >= 1024)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: overview),
                const SizedBox(width: 12),
                Expanded(child: independence),
              ],
            )
          else ...[
            overview,
            const SizedBox(height: 12),
            independence,
          ],
          const SizedBox(height: 12),
          // data source
          _buildInfoCard(
            context: context,
            title: 'Izvor podataka',
            content:
                'Aplikacija prikazuje dnevna merenja koncentracije polena po '
                'mernim stanicama i nedeljne sažetke, na osnovu podataka Agencije '
                'za zaštitu životne sredine (SEPA). '
                'Opis izvornog skupa dostupan je na portalu data.gov.rs.',
            icon: Icons.open_in_new,
            link: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final source
                    in _governmentSources?.sources ??
                        <({String label, String url})>[])
                  TextButton(
                    onPressed: () =>
                        ExternalLinkTile.open(context, Uri.parse(source.url)),
                    child: Text(source.label),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildActionCard(
            context: context,
            icon: Icons.apps,
            title: 'Sve aplikacije',
            subtitle: 'Serbia Open Data — sajt izdavača',
            onTap: () =>
                ExternalLinkTile.open(context, Uri.parse(Links.portfolio)),
          ),
          if (!kIsWeb) ...[
            const SizedBox(height: 12),
            _buildActionCard(
              context: context,
              icon: Icons.star_rate,
              title: 'Oceni aplikaciju',
              subtitle: 'Otvori Google Play prodavnicu',
              onTap: () =>
                  ExternalLinkTile.open(context, Uri.parse(Links.playStore)),
            ),
          ],
          const SizedBox(height: 12),
          _buildActionCard(
            context: context,
            icon: Icons.mail_outline,
            title: 'Pošalji povratnu informaciju',
            subtitle: Links.feedbackEmail,
            onTap: () => ExternalLinkTile.open(
              context,
              Links.feedback(version: _version),
            ),
          ),
          const SizedBox(height: 12),
          _buildActionCard(
            context: context,
            icon: Icons.privacy_tip_outlined,
            title: 'Politika privatnosti',
            subtitle: 'Otvori u pregledaču',
            onTap: () =>
                ExternalLinkTile.open(context, Uri.parse(Links.privacyPolicy)),
          ),
          const SizedBox(height: 12),
          _buildActionCard(
            context: context,
            icon: Icons.replay_outlined,
            title: 'Ponovi uvod',
            subtitle: 'Kratak vodič kroz aplikaciju',
            onTap: _replayIntro,
          ),
          const SizedBox(height: 24),

          // Allergens table
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Praćeni alergeni',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 12.0),
          if (viewModel.allergensError case final error?) ...[
            ErrorState(error: error, onRetry: viewModel.fetchAllergens),
            const SizedBox(height: 12),
          ],
          if (allergens != null)
            _buildAllergensTable(context, allergens)
          else if (viewModel.allergensError == null)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(
                  semanticsLabel: 'Učitavanje alergena',
                ),
              ),
            ),
        ],
      ),
    );
  }

  //--------------------------------------------------------------------------
  Widget _buildAllergensTable(BuildContext context, List<Allergen> allergens) {
    if (allergens.isEmpty) {
      return const Center(child: Text('Nema dostupnih alergena'));
    }

    final groupedAllergens = _groupAllergensByType(allergens);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 700;
        if (isCompact) {
          return _buildCompactAllergensList(context, groupedAllergens);
        }

        return _buildWideAllergensTable(
          context,
          groupedAllergens,
          constraints.maxWidth,
        );
      },
    );
  }

  //--------------------------------------------------------------------------
  Map<int, List<Allergen>> _groupAllergensByType(List<Allergen> allergens) {
    final sortedAllergens = allergens.toList()
      ..sort((a, b) {
        final typeCompare = a.type.compareTo(b.type);
        if (typeCompare != 0) return typeCompare;
        return a.allergenicityIndex.compareTo(b.allergenicityIndex);
      });

    final groupedAllergens = <int, List<Allergen>>{};
    for (final allergen in sortedAllergens) {
      groupedAllergens.putIfAbsent(allergen.type, () => []).add(allergen);
    }
    return groupedAllergens;
  }

  //--------------------------------------------------------------------------
  Widget _buildWideAllergensTable(
    BuildContext context,
    Map<int, List<Allergen>> groupedAllergens,
    double maxWidth,
  ) {
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: maxWidth - 32),
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Ime (Lat)')),
              DataColumn(label: Text('Ime (Sr)')),
              DataColumn(label: Text('Jačina alergena')),
            ],
            rows: [
              for (final typeId in groupedAllergens.keys.toList()..sort()) ...[
                DataRow(
                  color: WidgetStateProperty.all(
                    AllergenTypeHelper.getColorForType(typeId).withAlpha(30),
                  ),
                  cells: [
                    DataCell(
                      Row(
                        children: [
                          AllergenTypeHelper.getIconForType(typeId),
                          const SizedBox(width: 8),
                          Text(
                            AllergenTypeHelper.getLocalizedNameForType(typeId),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '(${groupedAllergens[typeId]!.length})',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontStyle: FontStyle.italic,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const DataCell(SizedBox()),
                    const DataCell(SizedBox()),
                  ],
                ),
                ...groupedAllergens[typeId]!.map(
                  (allergen) => DataRow(
                    cells: [
                      DataCell(
                        Text(
                          allergen.name,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontStyle: FontStyle.italic),
                        ),
                      ),
                      DataCell(
                        Text(
                          allergen.localizedName,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      DataCell(_buildAllergenicityChip(context, allergen)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  //--------------------------------------------------------------------------
  Widget _buildCompactAllergensList(
    BuildContext context,
    Map<int, List<Allergen>> groupedAllergens,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final typeId in groupedAllergens.keys.toList()..sort()) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AllergenTypeHelper.getIconForType(typeId),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AllergenTypeHelper.getLocalizedNameForType(typeId),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        '${groupedAllergens[typeId]!.length}',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...groupedAllergens[typeId]!.map(
                    (allergen) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    allergen.localizedName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    allergen.name,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          fontStyle: FontStyle.italic,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildAllergenicityChip(context, allergen),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  //--------------------------------------------------------------------------
  Widget _buildAllergenicityChip(BuildContext context, Allergen allergen) {
    final color = SeverityHelper.allergenicityColorForConcentration(
      allergenicityIndex: allergen.allergenicityIndex,
      concentration: 100,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(50),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        SeverityHelper.allergenicityLabel(allergen.allergenicityIndex),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  //--------------------------------------------------------------------------
  Widget _buildInfoCard({
    required BuildContext context,
    required String title,
    required String content,
    required IconData icon,
    Widget? link,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(content),
                  if (link != null) link,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        horizontalTitleGap: 12,
        minLeadingWidth: 28,
        iconColor: theme.colorScheme.primary,
        leading: Icon(icon, size: 28),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
