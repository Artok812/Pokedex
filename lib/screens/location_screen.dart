import 'dart:async';
import 'package:flutter/material.dart';
import '../services/location_service.dart';
import '../services/region_map_service.dart';
import '../widgets/offline_image.dart';
import '../widgets/region_map_view.dart';
import 'pokemon_detail_screen.dart';
import '../utils/app_colors.dart';

class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String? _selectedGame;
  String? _selectedLocation;
  List<String> _locationsList = [];
  List<LocationEncounter> _encounters = [];

  List<SearchResultLocation> _allSearchLocations = [];
  List<SearchResultLocation> _searchResults = [];
  bool _isLoadingSearchIndex = true;
  bool _isLoadingLocations = false;
  bool _isLoadingEncounters = false;
  bool _isMapView = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSearchIndex();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadSearchIndex() async {
    try {
      final list = await LocationService.getOrPreloadSearchIndex();
      setState(() {
        _allSearchLocations = list;
        _isLoadingSearchIndex = false;
      });
    } catch (_) {
      setState(() {
        _isLoadingSearchIndex = false;
      });
    }
  }

  Future<void> _onGameSelected(String? game) async {
    if (game == null) return;
    setState(() {
      _selectedGame = game;
      _selectedLocation = null;
      _locationsList = [];
      _encounters = [];
      _isLoadingLocations = true;
      _error = null;
    });

    try {
      final region = LocationService.getRegionForVersion(game);
      if (region == null) {
        setState(() {
          _isLoadingLocations = false;
          _error = 'Could not find region for the selected game.';
        });
        return;
      }
      final locations = await LocationService.fetchLocationsForRegion(region);
      setState(() {
        _locationsList = locations;
        _isLoadingLocations = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingLocations = false;
        _error = 'Failed to load locations.';
      });
    }
  }

  Future<void> _onLocationSelected(String? location) async {
    if (location == null || _selectedGame == null) return;
    setState(() {
      _selectedLocation = location;
      _isLoadingEncounters = true;
      _encounters = [];
      _error = null;
    });

    try {
      final list = await LocationService.fetchEncountersForLocation(
        location,
        _selectedGame!,
      );
      setState(() {
        _encounters = list;
        _isLoadingEncounters = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingEncounters = false;
        _error = 'Failed to load encounters.';
      });
    }
  }

  void _onSearchChanged(String query) {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
      });
      return;
    }
    final lowerQuery = query.toLowerCase();
    final results =
        _allSearchLocations
            .where((loc) {
              final rawMatch = loc.locationName.toLowerCase().contains(
                lowerQuery,
              );
              final formattedName = LocationService.formatVersionName(
                loc.locationName,
              );
              final formattedMatch = formattedName.toLowerCase().contains(
                lowerQuery,
              );
              return rawMatch || formattedMatch;
            })
            .take(25)
            .toList();

    setState(() {
      _searchResults = results;
    });
  }

  Future<void> _handleSearchResultTap(SearchResultLocation result) async {
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _searchResults = [];
      _isLoadingLocations = true;
      _selectedGame = result.gameVersion;
      _selectedLocation = null;
      _encounters = [];
    });

    try {
      final locations = await LocationService.fetchLocationsForRegion(
        result.region,
      );
      setState(() {
        _locationsList = locations;
        _selectedLocation = result.locationName;
        _isLoadingLocations = false;
        _isLoadingEncounters = true;
      });

      final encounters = await LocationService.fetchEncountersForLocation(
        result.locationName,
        result.gameVersion,
      );

      setState(() {
        _encounters = encounters;
        _isLoadingEncounters = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingLocations = false;
        _isLoadingEncounters = false;
        _error = 'Failed to load details for search result.';
      });
    }
  }

  Color _getPhaseColor(String phase) {
    if (phase == 'Early Game') return const Color(0xFF00E676);
    if (phase == 'Mid Game') return const Color(0xFFFFD600);
    if (phase == 'Late Game') return const Color(0xFFFF5252);
    return Colors.blueAccent;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E2E),
        elevation: 0,
        title: const Text(
          'Locations',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: Icon(_isMapView ? Icons.list_alt_rounded : Icons.map_rounded),
            tooltip: _isMapView ? 'Switch to List View' : 'Switch to Interactive Map',
            onPressed: () {
              setState(() {
                _isMapView = !_isMapView;
              });
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Stack(
          children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Search Box
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[850]!),
                  ),
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText:
                          _isLoadingSearchIndex
                              ? 'Preloading search index...'
                              : 'Search location by name...',
                      hintStyle: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 14,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: Colors.grey[400],
                      ),
                      suffixIcon:
                          _searchController.text.isNotEmpty
                              ? IconButton(
                                icon: Icon(
                                  Icons.clear_rounded,
                                  color: Colors.grey[400],
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchResults = [];
                                  });
                                },
                              )
                              : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    enabled: !_isLoadingSearchIndex,
                    onChanged: _onSearchChanged,
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Dropdown Block
                Row(
                  children: [
                    // Game Dropdown
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedGame,
                        dropdownColor: const Color(0xFF1E1E2E),
                        decoration: InputDecoration(
                          labelText: 'Select Game',
                          labelStyle: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 12,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Colors.grey[850]!),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        items:
                            LocationService.allVersions.map((version) {
                              return DropdownMenuItem<String>(
                                value: version,
                                child: Text(
                                  LocationService.formatVersionName(version),
                                ),
                              );
                            }).toList(),
                        onChanged: _onGameSelected,
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Location Dropdown
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedLocation,
                        dropdownColor: const Color(0xFF1E1E2E),
                        decoration: InputDecoration(
                          labelText: 'Select Location',
                          labelStyle: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 12,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Colors.grey[850]!),
                          ),
                          disabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Colors.grey[900]!),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        style: TextStyle(
                          color:
                              _selectedGame == null
                                  ? Colors.grey[600]
                                  : Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        items:
                            _locationsList.isEmpty
                                ? null
                                : _locationsList.map((loc) {
                                  return DropdownMenuItem<String>(
                                    value: loc,
                                    child: Text(
                                      LocationService.formatVersionName(loc),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                        onChanged:
                            _selectedGame == null ? null : _onLocationSelected,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // 3. Encounters Header / Info
                if (_selectedLocation != null && !_isLoadingEncounters) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Wild Encounters (${_encounters.length})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],

                // 4. Main Body Content (Map or List)
                Expanded(
                  child: _isMapView
                      ? RegionMapView(
                          regionId: _selectedGame != null
                              ? RegionMapService.getRegionIdForGame(_selectedGame!)
                              : 'kanto',
                          selectedGame: _selectedGame,
                          initialSelectedLocation: _selectedLocation,
                          onPinSelected: (pin) {
                            if (_selectedGame != null && pin.pokeApiKeys.isNotEmpty) {
                              _onLocationSelected(pin.pokeApiKeys.first);
                            }
                          },
                        )
                      : _buildMainContent(),
                ),
              ],
            ),
          ),

          // 5. Overlay Search Results
          if (_searchResults.isNotEmpty)
            Positioned(
              left: 16,
              right: 16,
              top: 68,
              bottom: 80,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2E),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[800]!),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _searchResults.length,
                  separatorBuilder:
                      (context, index) =>
                          Divider(color: Colors.grey[900], height: 1),
                  itemBuilder: (context, index) {
                    final res = _searchResults[index];
                    return ListTile(
                      dense: true,
                      title: Text(
                        LocationService.formatVersionName(res.locationName),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        LocationService.formatVersionName(res.gameVersion),
                        style: TextStyle(color: Colors.grey[400], fontSize: 11),
                      ),
                      trailing: Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Colors.grey[600],
                        size: 12,
                      ),
                      onTap: () => _handleSearchResultTap(res),
                    );
                  },
                ),
              ),
            ),
        ],
        ),
      ),
    );
  }

  Widget _buildMainContent() {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.redAccent,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
        ),
      );
    }

    if (_isLoadingLocations || _isLoadingEncounters) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_selectedGame == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.map_outlined, color: Colors.grey[700], size: 54),
            const SizedBox(height: 12),
            const Text(
              'Select a game version to begin exploring catch locations.',
              style: TextStyle(color: Colors.white38, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (_selectedLocation == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.pin_drop_outlined, color: Colors.grey[700], size: 54),
            const SizedBox(height: 12),
            const Text(
              'Select a location or use search to view its wild encounters.',
              style: TextStyle(color: Colors.white38, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (_encounters.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off_rounded, color: Colors.grey[700], size: 54),
            const SizedBox(height: 12),
            const Text(
              'No wild Pokémon found in this location.',
              style: TextStyle(color: Colors.white38, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _encounters.length,
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final enc = _encounters[index];
        final formattedName =
            enc.pokemonName[0].toUpperCase() + enc.pokemonName.substring(1);
        final levelText =
            enc.minLevel == enc.maxLevel
                ? 'Lv. ${enc.minLevel}'
                : 'Lv. ${enc.minLevel} - ${enc.maxLevel}';
        final phaseColor = _getPhaseColor(enc.phase);

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: const Color(0xFF1E1E2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[850]!),
          ),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) =>
                          PokemonDetailScreen(initialPokemonId: enc.pokemonId),
                ),
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  // Pokemon Sprite Thumbnail
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: OfflineImage(
                      pokemonId: enc.pokemonId,
                      width: 44,
                      height: 44,
                    ),
                  ),
                  const SizedBox(width: 14),

                  // Encounter Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formattedName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Method: ${enc.method} | $levelText',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Progression Phase Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: phaseColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: phaseColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      enc.phase,
                      style: TextStyle(
                        color: phaseColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
