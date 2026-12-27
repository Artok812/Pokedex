import 'dart:async';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../providers/pokemon_provider.dart';
import '../utils/app_colors.dart';

class _StatDef {
  final String key;
  final String label;
  const _StatDef(this.key, this.label);
}

const List<_StatDef> _kStats = [
  _StatDef('hp', 'HP'),
  _StatDef('attack', 'ATK'),
  _StatDef('defense', 'DEF'),
  _StatDef('special-attack', 'SP. ATK'),
  _StatDef('special-defense', 'SP. DEF'),
  _StatDef('speed', 'SPEED'),
];

class _OptimalResult {
  final int maxBst;
  // statKey -> index of pokemon in player's 6-pokemon list
  final Map<String, int> assignment;
  const _OptimalResult({required this.maxBst, required this.assignment});
}

class _PlayerDraftState {
  final String name;
  final List<Pokemon> pokemon;
  // statKey -> pokemon index (0..5)
  final Map<String, int> picks = {};
  bool timedOut = false;
  late final _OptimalResult optimal;

  _PlayerDraftState({required this.name, required this.pokemon}) {
    optimal = _solveMaxBst(pokemon);
  }

  int get pickedBst {
    int total = 0;
    picks.forEach((statKey, pokeIdx) {
      total += pokemon[pokeIdx].stats[statKey] ?? 0;
    });
    return total;
  }

  double get closenessPct =>
      optimal.maxBst <= 0 ? 0.0 : (pickedBst / optimal.maxBst) * 100.0;

  static _OptimalResult _solveMaxBst(List<Pokemon> list) {
    final used = List<bool>.filled(6, false);
    final currentAssign = List<int>.filled(6, 0);
    int bestSum = -1;
    final bestAssign = List<int>.filled(6, 0);

    void permute(int statIdx, int currentSum) {
      if (statIdx == 6) {
        if (currentSum > bestSum) {
          bestSum = currentSum;
          for (int i = 0; i < 6; i++) {
            bestAssign[i] = currentAssign[i];
          }
        }
        return;
      }
      final statKey = _kStats[statIdx].key;
      for (int pIdx = 0; pIdx < 6; pIdx++) {
        if (used[pIdx]) continue;
        used[pIdx] = true;
        currentAssign[statIdx] = pIdx;
        permute(statIdx + 1, currentSum + (list[pIdx].stats[statKey] ?? 0));
        used[pIdx] = false;
      }
    }

    permute(0, 0);
    return _OptimalResult(
      maxBst: bestSum,
      assignment: {
        for (int i = 0; i < 6; i++) _kStats[i].key: bestAssign[i],
      },
    );
  }
}

class StatDraftGameScreen extends StatefulWidget {
  final List<String> playerNames;

  const StatDraftGameScreen({super.key, required this.playerNames});

  @override
  State<StatDraftGameScreen> createState() => _StatDraftGameScreenState();
}

class _StatDraftGameScreenState extends State<StatDraftGameScreen> {
  static const int _turnDurationSeconds = 120;
  final Random _random = Random();

  bool _isLoading = true;
  String? _loadError;

  List<_PlayerDraftState> _players = [];
  int _currentPlayerIndex = 0;
  int _currentPokemonStep = 0; // 0..5
  bool _showingHandoff = false;
  bool _finished = false;
  int? _expandedResultPlayerIdx;

  Timer? _timer;
  int _secondsLeft = _turnDurationSeconds;

  bool get _isSolo => widget.playerNames.length == 1;

  @override
  void initState() {
    super.initState();
    _initDraft();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTurnTimer() {
    _timer?.cancel();
    if (_isSolo) return;
    setState(() => _secondsLeft = _turnDurationSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _finished || _showingHandoff) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _handleTurnTimeout();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _handleTurnTimeout() {
    final player = _players[_currentPlayerIndex];
    player.timedOut = true;
    setState(() {
      if (_currentPlayerIndex < _players.length - 1) {
        _currentPlayerIndex++;
        _currentPokemonStep = 0;
        _showingHandoff = true;
      } else {
        _finished = true;
      }
    });
  }

  String _formatTimer(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String _officialArtUrl(int id) =>
      'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$id.png';

  String _formatName(String raw) {
    final formatted = formatPokemonName(raw);
    final idx = formatted.indexOf(RegExp(r'[a-zA-Z]'));
    if (idx == -1) return formatted;
    return formatted.substring(0, idx) +
        formatted[idx].toUpperCase() +
        formatted.substring(idx + 1);
  }

  Future<void> _initDraft() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
      _finished = false;
      _showingHandoff = false;
      _currentPlayerIndex = 0;
      _currentPokemonStep = 0;
      _expandedResultPlayerIdx = _isSolo ? 0 : null;
    });

    try {
      final provider = context.read<PokemonProvider>();
      if (provider.allPokemonList.isEmpty) {
        await provider.searchPokemon('');
      }
      final pool = provider.allPokemonList
          .where((p) => p.id > 0 && p.id <= 1025)
          .toList();

      if (pool.length < 6) {
        setState(() {
          _isLoading = false;
          _loadError = 'Not enough official Pokémon available to start.';
        });
        return;
      }

      final usedGlobalIds = <int>{};
      final drafts = <_PlayerDraftState>[];

      for (final name in widget.playerNames) {
        final chosenIds = <int>[];
        // Pick 6 distinct Pokémon (prefer globally unique across players when possible)
        var candidates =
            pool.where((p) => !usedGlobalIds.contains(p.id)).toList();
        if (candidates.length < 6) {
          candidates = List<PokemonListItem>.from(pool);
        }
        candidates.shuffle(_random);
        for (final c in candidates) {
          if (chosenIds.length == 6) break;
          chosenIds.add(c.id);
          usedGlobalIds.add(c.id);
        }

        final details = await Future.wait(
          chosenIds.map((id) => provider.fetchPokemonDetail(id)),
        );
        drafts.add(_PlayerDraftState(name: name, pokemon: details));
      }

      if (!mounted) return;
      _timer?.cancel();
      setState(() {
        _players = drafts;
        _isLoading = false;
      });
      _startTurnTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Failed to load Pokémon stats: $e';
      });
    }
  }

  void _pickStat(String statKey) {
    final player = _players[_currentPlayerIndex];
    if (player.picks.containsKey(statKey)) return;

    setState(() {
      player.picks[statKey] = _currentPokemonStep;
      if (_currentPokemonStep < 5) {
        _currentPokemonStep++;
      } else if (_currentPlayerIndex < _players.length - 1) {
        _timer?.cancel();
        _currentPlayerIndex++;
        _currentPokemonStep = 0;
        _showingHandoff = true;
      } else {
        _timer?.cancel();
        _finished = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Stat Draft'),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppColors.primary),
                    SizedBox(height: 12),
                    Text(
                      'Drafting random Pokémon...',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              )
            : _loadError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _loadError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  )
                : _finished
                    ? _buildResultsView()
                    : _showingHandoff
                        ? _buildHandoffView()
                        : _buildDraftStepView(),
      ),
    );
  }

  Widget _buildHandoffView() {
    final nextPlayer = _players[_currentPlayerIndex];
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.grey[850]!, width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.swap_horiz_rounded,
                color: AppColors.primary,
                size: 54,
              ),
              const SizedBox(height: 14),
              Text(
                'Pass to ${nextPlayer.name}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "You'll get 6 random Pokémon. Pick 1 hidden stat from each to get as close to your max BST as possible.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[400], fontSize: 13),
              ),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                onPressed: () {
                  setState(() => _showingHandoff = false);
                  _startTurnTimer();
                },
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  'Start ${nextPlayer.name}\'s Turn',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDraftStepView() {
    final player = _players[_currentPlayerIndex];
    final currentPokemon = player.pokemon[_currentPokemonStep];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (!_isSolo)
                Expanded(
                  child: Text(
                    player.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                const Text(
                  'Solo Draft',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (!_isSolo) ...[
                const SizedBox(width: 8),
                Builder(builder: (context) {
                  final Color timerColor = _secondsLeft <= 10
                      ? Colors.redAccent
                      : _secondsLeft <= 30
                          ? Colors.amberAccent
                          : AppColors.primary;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: timerColor.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.timer_rounded, size: 14, color: timerColor),
                        const SizedBox(width: 4),
                        Text(
                          _formatTimer(_secondsLeft),
                          style: TextStyle(
                            color: timerColor,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(width: 8),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.grey[800]!),
                ),
                child: Text(
                  'Pokémon ${_currentPokemonStep + 1} / 6',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Progress dots
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: List.generate(6, (i) {
              final done = i < _currentPokemonStep;
              final active = i == _currentPokemonStep;
              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(right: i == 5 ? 0 : 6),
                  decoration: BoxDecoration(
                    color: done
                        ? Colors.greenAccent
                        : active
                            ? AppColors.primary
                            : Colors.grey[800],
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              );
            }),
          ),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 200,
                      child: CachedNetworkImage(
                        key: ValueKey('draft_art_${currentPokemon.id}'),
                        imageUrl: _officialArtUrl(currentPokemon.id),
                        fit: BoxFit.contain,
                        placeholder: (_, __) => const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                          ),
                        ),
                        errorWidget: (_, __, ___) => const Icon(
                          Icons.catching_pokemon,
                          color: Colors.grey,
                          size: 96,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _formatName(currentPokemon.name),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Choose 1 stat to lock in for this Pokémon',
                      style: TextStyle(color: Colors.grey[400], fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 2.35,
                      ),
                      itemCount: _kStats.length,
                      itemBuilder: (context, index) {
                        final stat = _kStats[index];
                        final claimedByIdx = player.picks[stat.key];
                        final isLocked = claimedByIdx != null;
                        final claimedName = isLocked
                            ? _formatName(player.pokemon[claimedByIdx].name)
                            : null;

                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: isLocked ? null : () => _pickStat(stat.key),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isLocked
                                  ? AppColors.surface.withValues(alpha: 0.45)
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isLocked
                                    ? Colors.grey[850]!
                                    : AppColors.primary.withValues(alpha: 0.55),
                                width: isLocked ? 1 : 1.5,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  stat.label,
                                  style: TextStyle(
                                    color: isLocked
                                        ? Colors.grey[600]
                                        : Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                if (claimedName != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    claimedName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultsView() {
    final ranked = List<_PlayerDraftState>.from(_players)
      ..sort((a, b) {
        final pctCmp = b.closenessPct.compareTo(a.closenessPct);
        if (pctCmp != 0) return pctCmp;
        return b.pickedBst.compareTo(a.pickedBst);
      });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (_isSolo)
          _buildSoloHeader(ranked.first)
        else
          _buildMultiplayerHeader(ranked.first),
        const SizedBox(height: 16),
        ...List.generate(ranked.length, (rankIdx) {
          final player = ranked[rankIdx];
          final originalIdx = _players.indexOf(player);
          final isExpanded =
              _isSolo || _expandedResultPlayerIdx == originalIdx;
          final rank = rankIdx + 1;
          final Color rankColor = rank == 1
              ? const Color(0xFFFFD600)
              : rank == 2
                  ? const Color(0xFFC0C0C0)
                  : rank == 3
                      ? const Color(0xFFCD7F32)
                      : Colors.grey[400]!;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: !_isSolo && rank == 1
                    ? const Color(0xFFFFD600).withValues(alpha: 0.45)
                    : Colors.grey[850]!,
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                if (!_isSolo)
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() {
                      _expandedResultPlayerIdx =
                          isExpanded ? null : originalIdx;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 34,
                            child: Text(
                              '#$rank',
                              style: TextStyle(
                                color: rankColor,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  player.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  player.timedOut
                                      ? '${player.pickedBst} / ${player.optimal.maxBst} BST • Timed out'
                                      : '${player.pickedBst} / ${player.optimal.maxBst} BST',
                                  style: TextStyle(
                                    color: player.timedOut
                                        ? Colors.amberAccent
                                        : Colors.grey[400],
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${player.closenessPct.toStringAsFixed(1)}%',
                            style: TextStyle(
                              color: rank == 1
                                  ? AppColors.accent
                                  : Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            isExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: Colors.grey[500],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (isExpanded) _buildBreakdownTable(player),
              ],
            ),
          );
        }),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back to Games'),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              onPressed: _initDraft,
              icon: const Icon(Icons.replay_rounded),
              label: const Text(
                'Play Again',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSoloHeader(_PlayerDraftState player) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey[850]!, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            '${player.closenessPct.toStringAsFixed(1)}%',
            style: const TextStyle(
              color: AppColors.accent,
              fontSize: 44,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'of your maximum possible BST',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 6),
          Text(
            '${player.pickedBst} / ${player.optimal.maxBst} BST',
            style: TextStyle(color: Colors.grey[400], fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildMultiplayerHeader(_PlayerDraftState winner) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFFFD600).withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            color: Color(0xFFFFD600),
            size: 48,
          ),
          const SizedBox(height: 10),
          Text(
            '${winner.name} Wins!',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${winner.closenessPct.toStringAsFixed(1)}% of max BST (${winner.pickedBst} / ${winner.optimal.maxBst})',
            style: TextStyle(color: Colors.grey[400], fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownTable(_PlayerDraftState player) {
    return Padding(
      padding: EdgeInsets.fromLTRB(14, _isSolo ? 14 : 0, 14, 14),
      child: Column(
        children: [
          if (!_isSolo) Divider(color: Colors.grey[850], height: 1),
          const SizedBox(height: 10),
          const Row(
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  'STAT',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'YOUR PICK',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'OPTIMAL',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._kStats.map((stat) {
            final yourIdx = player.picks[stat.key];
            final yourPoke = yourIdx != null ? player.pokemon[yourIdx] : null;
            final yourVal = yourPoke != null ? (yourPoke.stats[stat.key] ?? 0) : 0;

            final optIdx = player.optimal.assignment[stat.key]!;
            final optPoke = player.pokemon[optIdx];
            final optVal = optPoke.stats[stat.key] ?? 0;

            final isOptimal = yourPoke != null && yourVal == optVal;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      stat.label,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      yourPoke != null
                          ? '${_formatName(yourPoke.name)} ($yourVal)'
                          : '— (0)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: yourPoke == null
                            ? Colors.redAccent
                            : isOptimal
                                ? Colors.greenAccent
                                : Colors.white,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${_formatName(optPoke.name)} ($optVal)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
