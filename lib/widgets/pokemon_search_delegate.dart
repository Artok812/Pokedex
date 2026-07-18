import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../providers/pokemon_provider.dart';
import 'offline_image.dart';

class PokemonSearchDelegate extends SearchDelegate<Pokemon?> {
  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.copyWith(
      appBarTheme: theme.appBarTheme.copyWith(
        backgroundColor: const Color(0xFF1E1E2E),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: InputBorder.none,
        hintStyle: TextStyle(color: Colors.grey),
      ),
    );
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear, color: Colors.grey),
          onPressed: () {
            query = '';
          },
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back, color: Colors.white),
      onPressed: () {
        close(context, null);
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return _buildSearchResults(context);
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    if (query.isEmpty) {
      return Container(
        color: const Color(0xFF121212),
        child: const Center(
          child: Text(
            'Type a Pokémon name to search...',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }
    return _buildSearchResults(context);
  }

  Widget _buildSearchResults(BuildContext context) {
    return Container(
      color: const Color(0xFF121212),
      child: FutureBuilder<List<PokemonListItem>>(
        future: context.read<PokemonProvider>().searchPokemon(query),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFFFD600)),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error: ${snapshot.error}',
                style: const TextStyle(color: Colors.redAccent),
              ),
            );
          }

          final results = snapshot.data ?? [];
          if (results.isEmpty) {
            return const Center(
              child: Text(
                'No Pokémon found.',
                style: TextStyle(color: Colors.grey),
              ),
            );
          }

          return ListView.builder(
            itemCount: results.length,
            itemBuilder: (context, index) {
              final pokemonItem = results[index];
              return ListTile(
                leading: OfflineImage(
                  pokemonId: pokemonItem.id,
                  width: 40,
                  height: 40,
                ),
                title: Text(
                  pokemonItem.displayName,
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  pokemonItem.pokedexNumber,
                  style: const TextStyle(color: Colors.grey),
                ),
                onTap: () async {
                  // Fetch full pokemon detail
                  showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (c) => const Center(child: CircularProgressIndicator(color: Color(0xFFFFD600))),
                  );

                  try {
                    final fullPokemon = await context.read<PokemonProvider>().fetchPokemonDetail(pokemonItem.id);
                    if (context.mounted) {
                      Navigator.pop(context); // Close loading dialog
                      close(context, fullPokemon); // Return pokemon to caller
                    }
                  } catch (e) {
                    if (context.mounted) {
                      Navigator.pop(context); // Close loading
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to load details: $e')),
                      );
                    }
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}
