// ABOUTME: Provides a searchable, accessible list of pollen stations.
// ABOUTME: Returns the selected location to the screen that opened the list.

import 'package:flutter/material.dart';
import 'package:udahni/data/models/locations.dart';
import 'package:udahni/presentation/widgets/empty_state.dart';

class StationListScreen extends StatefulWidget {
  final List<Locations> locations;

  const StationListScreen({super.key, required this.locations});

  @override
  State<StationListScreen> createState() => _StationListScreenState();
}

class _StationListScreenState extends State<StationListScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchableName(_searchController.text.trim());
    final results = widget.locations
        .where((location) => _searchableName(location.name).contains(query))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Stanice')),
      body: SafeArea(
        child: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: 'Pretraži stanice',
                    hintText: 'Unesite naziv stanice',
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Obriši pretragu',
                            onPressed: () {
                              setState(_searchController.clear);
                              _searchFocus.requestFocus();
                            },
                            icon: const Icon(Icons.clear),
                          ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text('Broj stanica: ${results.length}'),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: results.isEmpty
                    ? EmptyState(
                        title: widget.locations.isEmpty
                            ? 'Nema dostupnih stanica.'
                            : 'Nema pronađenih stanica.',
                        subtitle: widget.locations.isEmpty
                            ? null
                            : 'Pokušajte sa drugim nazivom ili obrišite pretragu.',
                        icon: Icons.location_on_outlined,
                      )
                    : ListView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        children: [
                          for (final location in results)
                            Semantics(
                              key: ValueKey(location.id),
                              button: true,
                              child: ListTile(
                                minTileHeight: 64,
                                leading: const Icon(Icons.location_on_outlined),
                                title: Text(location.name),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => Navigator.pop(context, location),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _searchableName(String name) {
  const replacements = {
    'č': 'c',
    'ć': 'c',
    'š': 's',
    'ž': 'z',
    'đ': 'dj',
    'а': 'a',
    'б': 'b',
    'в': 'v',
    'г': 'g',
    'д': 'd',
    'ђ': 'dj',
    'е': 'e',
    'ж': 'z',
    'з': 'z',
    'и': 'i',
    'ј': 'j',
    'к': 'k',
    'л': 'l',
    'љ': 'lj',
    'м': 'm',
    'н': 'n',
    'њ': 'nj',
    'о': 'o',
    'п': 'p',
    'р': 'r',
    'с': 's',
    'т': 't',
    'ћ': 'c',
    'у': 'u',
    'ф': 'f',
    'х': 'h',
    'ц': 'c',
    'ч': 'c',
    'џ': 'dz',
    'ш': 's',
  };
  return name.toLowerCase().split('').map((letter) {
    return replacements[letter] ?? letter;
  }).join();
}
