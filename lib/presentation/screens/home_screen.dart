// ABOUTME: Home tab content — daily pollen snapshot with location selector and allergen cards.
// ABOUTME: Handles off-season dialog and shows a first-visit hint card.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:udahni/core/errors/app_error.dart';
import 'package:udahni/core/helpers/level_helper.dart';
import 'package:udahni/core/helpers/severity_helper.dart';
import 'package:udahni/core/services/onboarding_service.dart';
import 'package:udahni/data/models/allergen.dart';
import 'package:udahni/data/models/concentrations.dart';
import 'package:udahni/presentation/screens/profile_settings_screen.dart';
import 'package:udahni/presentation/viewmodels/home_view_model.dart';
import 'package:udahni/presentation/viewmodels/personal_allergen_view_model.dart';
import 'package:udahni/presentation/widgets/empty_state.dart';
import 'package:udahni/presentation/widgets/error_state.dart';
import 'package:udahni/presentation/widgets/hint_card.dart';
import 'package:udahni/presentation/widgets/loading_state.dart';
import 'package:udahni/presentation/widgets/location_selector_card.dart';
import 'package:udahni/presentation/widgets/personal_allergens_card.dart';
import 'package:udahni/presentation/widgets/today_snapshot_card.dart';
import 'package:udahni/presentation/widgets/top_allergens_card.dart';
import 'package:udahni/presentation/widgets/weekly_summary_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const double _sectionSpacing = 16;
  bool _showHint = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final viewModel = context.read<HomeViewModel>();
      if (viewModel.shouldShowOffSeasonDialog) {
        _showOffSeasonDialog(context);
        viewModel.hasShownOffSeasonMessage = true;
      }
      final service = context.read<OnboardingService>();
      final visited = await service.hasVisitedScreen(OnboardingService.homeKey);
      if (!mounted) return;
      if (!visited) setState(() => _showHint = true);
    });
  }

  void _dismissHint() async {
    final service = context.read<OnboardingService>();
    await service.markScreenVisited(OnboardingService.homeKey);
    if (mounted) setState(() => _showHint = false);
  }

  void _showOffSeasonDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        title: const Text('Obaveštenje o sezoni'),
        content: const Text(
          'Sezona praćenja polena je završena.\n\n'
          'Novi ciklus praćenja počinje u februaru naredne godine.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: const Text('U redu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HomeViewModel>();

    return Stack(
      children: [
        _buildContent(context, viewModel),
        if (_showHint)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: HintCard(
              message:
                  'Odaberite lokaciju koja vam je najbliža i pratite nivoe '
                  'ozbiljnosti peludi za svaki dan.',
              onDismiss: _dismissHint,
            ),
          ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, HomeViewModel viewModel) {
    final hasLocations = viewModel.locations?.isNotEmpty ?? false;
    final hasReading = viewModel.concentrations?.isNotEmpty ?? false;
    if (viewModel.isLoading && !hasLocations) {
      return const LoadingState();
    }

    if (viewModel.error != null && !hasLocations) {
      return ErrorState(
        error: viewModel.error!,
        onRetry: viewModel.loadInitialData,
      );
    }

    if (viewModel.locations == null || viewModel.locations!.isEmpty) {
      return const EmptyState(title: 'Nema dostupnih lokacija.');
    }

    final isWaitingForStationData =
        viewModel.isLoadingPollenData &&
        viewModel.concentrations == null &&
        (viewModel.siteData == null || viewModel.siteData!.isEmpty);

    final measurementDate = viewModel.selectedDate;
    final personalAllergenIds = context
        .watch<PersonalAllergenViewModel>()
        .selectedAllergenIds;
    final allergensById = {
      for (final allergen in viewModel.allergens ?? const <Allergen>[])
        allergen.id: allergen,
    };
    final concentrationsByAllergenId = {
      for (final reading
          in viewModel.concentrations ?? const <Concentrations>[])
        reading.allergenId: reading.value,
    };
    return RefreshIndicator(
      onRefresh: viewModel.error != null
          ? viewModel.loadInitialData
          : viewModel.fetchPollenData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LocationSelectorCard(
              locations: viewModel.locations!,
              selectedLocation: viewModel.selectedLocation,
              isMyLocationLoading: viewModel.isLocatingNearestLocation,
              onLocationChanged: viewModel.selectLocation,
              onMyLocationPressed: () async {
                try {
                  final nearestLocation = await viewModel
                      .selectNearestLocationFromDevice();
                  if (!context.mounted) return;
                  if (viewModel.selectedLocation?.id != nearestLocation.id) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Izabrana je najbliža lokacija: ${nearestLocation.name}',
                      ),
                    ),
                  );
                } catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        error is AppError
                            ? error.userMessage
                            : error.toString().replaceFirst('Exception: ', ''),
                      ),
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: _sectionSpacing),

            if (viewModel.error case final error?) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(error.userMessage),
                trailing: TextButton(
                  onPressed: viewModel.isLoading
                      ? null
                      : viewModel.loadInitialData,
                  child: const Text('Pokušaj ponovo'),
                ),
              ),
              const SizedBox(height: _sectionSpacing),
            ],

            if (viewModel.isLoading ||
                (viewModel.isLoadingPollenData && hasReading))
              const LinearProgressIndicator(),

            if (viewModel.isShowingSavedReading) ...[
              const Text('Sačuvano merenje'),
              const SizedBox(height: _sectionSpacing),
            ],

            if (!viewModel.isLoading &&
                !viewModel.isLoadingPollenData &&
                !hasReading) ...[
              const EmptyState(title: 'Nema merenja za izabranu stanicu.'),
              const SizedBox(height: _sectionSpacing),
            ],

            if (isWaitingForStationData)
              const LoadingState(
                message: 'Učitavanje podataka za izabranu lokaciju...',
              ),

            if (viewModel.selectedLocation != null &&
                (viewModel.concentrations != null &&
                        viewModel.concentrations!.isNotEmpty ||
                    viewModel.siteData != null &&
                        viewModel.siteData!.isNotEmpty)) ...[
              _buildWeeklySummaryCard(context, viewModel),
              const SizedBox(height: _sectionSpacing),
            ],

            if (hasReading && measurementDate != null) ...[
              TodaySnapshotCard(
                items: _buildSnapshotItems(viewModel),
                measurementDate: measurementDate,
                isHistorical:
                    viewModel.isShowingHistoricalData &&
                    (viewModel.siteData?.isNotEmpty ?? false),
              ),
              const SizedBox(height: _sectionSpacing),
            ],

            PersonalAllergensCard(
              items: [
                for (final id in personalAllergenIds)
                  (
                    name: allergensById[id]?.localizedName ?? 'Alergen #$id',
                    concentration: concentrationsByAllergenId[id],
                  ),
              ],
              measurementDate: measurementDate,
              isLoading:
                  measurementDate == null &&
                  (viewModel.isLoading || viewModel.isLoadingPollenData),
              onChooseAllergens: () => ProfileSettingsScreen.open(context),
            ),
            const SizedBox(height: _sectionSpacing),

            if (hasReading) ...[
              _buildTopAllergensSection(
                viewModel,
                allergensById,
                personalAllergenIds,
              ),
              const SizedBox(height: _sectionSpacing),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklySummaryCard(
    BuildContext context,
    HomeViewModel viewModel,
  ) {
    final hasWeeklySummary =
        viewModel.siteData != null && viewModel.siteData!.isNotEmpty;
    final overallStatus = hasWeeklySummary
        ? viewModel.fiveTierLevel
        : viewModel.getOverallStatus();

    final statusColor = hasWeeklySummary
        ? viewModel.getFiveTierColor()
        : viewModel.getOverallStatusColor();

    final weekOrDateLabel = hasWeeklySummary
        ? 'Nedelja ${viewModel.siteData!.first.week}'
        : viewModel.selectedDate ?? 'N/A';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            IconButton(
              icon: const Icon(Icons.info_outline),
              iconSize: 18,
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Nivoi ozbiljnosti'),
                    content: const Text(
                      'Svaki nivo ozbiljnosti je označen bojom:\n\n'
                      '● Siva — nema koncentracije\n'
                      '● Zelena — nizak nivo\n'
                      '● Narandžasta — srednji nivo\n'
                      '● Crvena — visok nivo\n\n'
                      'Prikazana boja odgovara ukupnom statusu za izabranu stanicu.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('U redu'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        WeeklySummaryCard(
          locationName: viewModel.selectedLocation!.name,
          overallStatus: overallStatus,
          statusColor: statusColor,
          weekOrDateLabel: weekOrDateLabel,
          isWeeklySummary: hasWeeklySummary,
          isShowingHistoricalData:
              !hasWeeklySummary && viewModel.isShowingHistoricalData,
        ),
      ],
    );
  }

  List<SnapshotColumnItem> _buildSnapshotItems(HomeViewModel viewModel) {
    final typeData = viewModel.typeDataMap;
    SnapshotColumnItem item(int type, IconData icon, String label) {
      final data = typeData[type];
      return SnapshotColumnItem(
        icon: icon,
        label: label,
        color: data?.color ?? Colors.grey,
        readingLabel: switch (data) {
          null => 'Nema merenja',
          TypeSeverityData(concentration: 0) => '0 zrna/m³',
          TypeSeverityData(:final severity) => severity,
        },
      );
    }

    return [
      item(1, Icons.park, 'Drveće'),
      item(2, Icons.grass, 'Trave'),
      item(3, Icons.eco, 'Korovi'),
    ];
  }

  Widget _buildTopAllergensSection(
    HomeViewModel viewModel,
    Map<int, Allergen> allergensById,
    Set<int> personalAllergenIds,
  ) {
    if (allergensById.isEmpty) {
      return const SizedBox.shrink();
    }

    final activeConcentrations = viewModel.concentrations!
        .where(
          (conc) =>
              conc.value > 0 && allergensById.containsKey(conc.allergenId),
        )
        .toList();

    if (activeConcentrations.isEmpty) {
      return const SizedBox.shrink();
    }

    activeConcentrations.sort((a, b) => b.value.compareTo(a.value));
    final topAllergens = activeConcentrations.take(5).toList();

    final maxValue = topAllergens.isNotEmpty
        ? topAllergens.first.value.toDouble()
        : 1.0;

    final trendMap = <int, int>{};
    if (viewModel.siteData != null) {
      for (var site in viewModel.siteData!) {
        trendMap[site.allergenId] = site.trend;
      }
    }

    final items = topAllergens.asMap().entries.map((entry) {
      final index = entry.key + 1;
      final conc = entry.value;
      final allergen = allergensById[conc.allergenId]!;
      final color = SeverityHelper.allergenicityColorForConcentration(
        allergenicityIndex: allergen.allergenicityIndex,
        concentration: conc.value,
      );
      final severityLabel = SeverityHelper.concentrationLabel(conc.value);
      final trend = trendMap[allergen.id];
      final trendIcon = trend != null ? LevelHelper.trendToIcon(trend) : null;

      return TopAllergenItem(
        index: index,
        name: allergen.localizedName,
        allergenicityLabel: allergen.allergenicityDisplayLocalized,
        color: color,
        value: conc.value,
        severityLabel: severityLabel,
        trendIcon: trendIcon,
        isPersonal: personalAllergenIds.contains(allergen.id),
      );
    }).toList();

    return TopAllergensCard(
      items: items,
      maxValue: maxValue,
      showTrendHint:
          viewModel.siteData != null && viewModel.siteData!.isNotEmpty,
    );
  }
}
