import 'package:flutter/material.dart';
import '../../data/regions_catalog_data.dart';

/// A comprehensive interactive bottom sheet that lets users search and inspect all routes,
/// towns, and special landmarks for the selected region.
class LandmarksSheetWidget extends StatefulWidget {
  final RegionMapEntry region;
  final void Function(RegionLandmark landmark)? onLocateOnMap;

  const LandmarksSheetWidget({
    super.key,
    required this.region,
    this.onLocateOnMap,
  });

  @override
  State<LandmarksSheetWidget> createState() => LandmarksSheetWidgetState();
}

class LandmarksSheetWidgetState extends State<LandmarksSheetWidget> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<RegionLandmark> _getFilteredLandmarks() {
    final query = _searchController.text.trim().toLowerCase();
    return widget.region.landmarks.where((l) {
      // 1. Filter by category
      if (_selectedFilter == 'Cities & Towns') {
        if (l.type != 'City' && l.type != 'Town') return false;
      } else if (_selectedFilter == 'Routes') {
        if (l.type != 'Route' && !l.name.toLowerCase().contains('route')) {
          return false;
        }
      } else if (_selectedFilter == 'Special Places') {
        if (l.type == 'City' || l.type == 'Town') return false;
      }

      // 2. Search query match
      if (query.isNotEmpty) {
        final matchesName = l.name.toLowerCase().contains(query);
        final matchesCode = (l.code ?? '').toLowerCase().contains(query);
        final matchesDesc = l.description.toLowerCase().contains(query);
        final matchesAccess = (l.howToAccess ?? '').toLowerCase().contains(query);
        final matchesEncounters = (l.notableEncounters ?? '').toLowerCase().contains(query);
        if (!matchesName &&
            !matchesCode &&
            !matchesDesc &&
            !matchesAccess &&
            !matchesEncounters) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final region = widget.region;
    final filtered = _getFilteredLandmarks();

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: region.themeColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.explore_rounded,
                        color: region.themeColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${region.name} Location & Route Guide',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${region.landmarks.length} key locations • ${region.league}',
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white60),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search routes, towns, Fullmoon Island, Fuego...',
                  hintStyle:
                      const TextStyle(color: Colors.white38, fontSize: 13),
                  prefixIcon:
                      const Icon(Icons.search_rounded, color: Colors.white54, size: 18),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded,
                              color: Colors.white54, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: const Color(0xFF1E1E2E),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            // Category Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  'All',
                  'Special Places',
                  'Cities & Towns',
                  'Routes',
                ].map((category) {
                  final isSelected = _selectedFilter == category;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        category,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.white70,
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: region.themeColor.withValues(alpha: 0.35),
                      backgroundColor: const Color(0xFF1E1E2E),
                      side: BorderSide(
                        color: isSelected ? region.themeColor : Colors.white12,
                      ),
                      onSelected: (val) {
                        setState(() {
                          _selectedFilter = category;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 6),
            const Divider(color: Colors.white12, height: 1),

            // Landmarks and Locations List
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.search_off_rounded,
                              color: Colors.white38, size: 40),
                          const SizedBox(height: 8),
                          Text(
                            'No locations matching "${_searchController.text}"',
                            style: const TextStyle(
                                color: Colors.white60, fontSize: 13),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        16 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final l = filtered[index];
                        final isLeague = l.type == 'League';
                        final isIsland = l.type == 'Island';

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1A2A),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isLeague
                                  ? const Color(0xFFFFD600).withValues(alpha: 0.6)
                                  : (isIsland
                                      ? region.themeColor.withValues(alpha: 0.4)
                                      : Colors.white10),
                              width: isLeague ? 1.4 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Top Title Row
                              Row(
                                children: [
                                  // Code Badge if present (e.g. 'P', 'L', '12')
                                  if (l.code != null) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: region.themeColor,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        l.code!,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],

                                  Expanded(
                                    child: Text(
                                      l.name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),

                                  // Locate on Map button if coordinates are mapped
                                  if (l.mapX != null &&
                                      l.mapY != null &&
                                      widget.onLocateOnMap != null) ...[
                                    IconButton(
                                      icon: Icon(Icons.my_location_rounded,
                                          size: 18, color: region.themeColor),
                                      tooltip: 'Show on Map',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                          minWidth: 32, minHeight: 32),
                                      onPressed: () => widget.onLocateOnMap!(l),
                                    ),
                                    const SizedBox(width: 4),
                                  ],

                                  // Type Badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.black38,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: isLeague
                                            ? const Color(0xFFFFD600)
                                            : region.themeColor
                                                .withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Text(
                                      l.type,
                                      style: TextStyle(
                                        color: isLeague
                                            ? const Color(0xFFFFD600)
                                            : region.themeColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 6),
                              Text(
                                l.description,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),

                              // How to Access directions
                              if (l.howToAccess != null) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.08)),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.directions_rounded,
                                          size: 15, color: region.themeColor),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          l.howToAccess!,
                                          style: const TextStyle(
                                            color: Colors.white60,
                                            fontSize: 11.5,
                                            height: 1.3,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              // Notable Encounters
                              if (l.notableEncounters != null) ...[
                                const SizedBox(height: 6),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.catching_pokemon,
                                        size: 14, color: Color(0xFF81C784)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Encounters: ${l.notableEncounters!}',
                                        style: const TextStyle(
                                          color: Color(0xFFC8E6C9),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],

                              // Gym Badge info
                              if (l.gymBadge != null) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.stars_rounded,
                                        color: Color(0xFFFFD600), size: 14),
                                    const SizedBox(width: 6),
                                    Text(
                                      l.gymBadge!,
                                      style: const TextStyle(
                                        color: Color(0xFFFFD600),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
