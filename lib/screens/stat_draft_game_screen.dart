import 'dart:async';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../providers/pokemon_provider.dart';
import '../services/local_multiplayer_service.dart';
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
  final Map<String, int> picks;
  bool timedOut;
  final _OptimalResult optimal;

  _PlayerDraftState({
    required this.name,
    required this.pokemon,
    Map<String, int>? picks,
    this.timedOut = false,
    _OptimalResult? optimal,
  })  : picks = picks ?? {},
        optimal = optimal ?? _solveMaxBst(pokemon);

  int get pickedBst {
    int total = 0;
    picks.forEach((statKey, pokeIdx) {
      total += pokemon[pokeIdx].stats[statKey] ?? 0;
    });
    return total;
  }

  double get closenessPct =>
      optimal.maxBst <= 0 ? 0.0 : (pickedBst / optimal.maxBst) * 100.0;

  Map<String, dynamic> toNetworkJson() => {
        'name': name,
        'timedOut': timedOut,
        'picks': picks,
        'maxBst': optimal.maxBst,
        'optimalAssignment': optimal.assignment,
        'pokemon': pokemon
            .map((p) => {
                  'id': p.id,
                  'name': p.name,
                  'stats': p.stats,
                })
            .toList(),
      };

  factory _PlayerDraftState.fromNetworkJson(Map<String, dynamic> json) {
    final rawPokemon = json['pokemon'] as List? ?? [];
    final pokeList = rawPokemon.whereType<Map<String, dynamic>>().map((p) {
      final id = p['id'] as int? ?? 1;
      final name = p['name'] as String? ?? 'unknown';
      final rawStats = p['stats'] as Map<String, dynamic>? ?? {};
      final stats = rawStats.map(
        (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
      );
      return Pokemon(
        id: id,
        speciesId: id,
        name: name,
        types: const [],
        stats: stats,
        spriteUrl: '',
        artworkUrl: '',
        shinyArtworkUrl: '',
        homeArtworkUrl: '',
        abilities: const [],
        moves: const [],
        height: 0,
        weight: 0,
      );
    }).toList();

    final rawPicks = json['picks'] as Map<String, dynamic>? ?? {};
    final picks = rawPicks.map(
      (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
    );

    final rawOpt = json['optimalAssignment'] as Map<String, dynamic>? ?? {};
    final optAssign = rawOpt.map(
      (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
    );

    return _PlayerDraftState(
      name: json['name'] as String? ?? 'Player',
      pokemon: pokeList,
      picks: picks,
      timedOut: json['timedOut'] as bool? ?? false,
      optimal: _OptimalResult(
        maxBst: (json['maxBst'] as num?)?.toInt() ?? 0,
        assignment: optAssign,
      ),
    );
  }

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
  final LocalMultiplayerService? multiplayerService;
  final int? localPlayerIndex;

  const StatDraftGameScreen({
    super.key,
    required this.playerNames,
    this.multiplayerService,
    this.localPlayerIndex,
  });

  @override
  State<StatDraftGameScreen> createState() => _StatDraftGameScreenState();
}

class _StatDraftGameScreenState extends State<StatDraftGameScreen> {
  static const int _turnDurationSeconds = 120;
  final Random _random = Random();

  StreamSubscription<Map<String, dynamic>>? _netSub;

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
  bool get _isNetworked => widget.multiplayerService != null;
  bool get _isHost =>
      !_isNetworked || widget.multiplayerService!.isHosting;
  bool get _isMyTurn =>
      !_isNetworked || _currentPlayerIndex == widget.localPlayerIndex;

  @override
  void initState() {
    super.initState();
    if (_isNetworked) {
      _netSub = widget.multiplayerService!.gameEvents.listen(_onNetworkEvent);
    }
    if (_isHost) {
      _initDraft();
    } else {
      _isLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isNetworked) {
          widget.multiplayerService!.sendGameEvent({
            'event': 'request_state',
            'game': 'stat_draft',
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _netSub?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  void _broadcastState() {
    if (!_isNetworked || !_isHost || _players.isEmpty) return;
    widget.multiplayerService!.sendGameEvent({
      'event': 'draft_state',
      'currentPlayerIndex': _currentPlayerIndex,
      'currentPokemonStep': _currentPokemonStep,
      'showingHandoff': _showingHandoff,
      'finished': _finished,
      'secondsLeft': _secondsLeft,
      'players': _players.map((p) => p.toNetworkJson()).toList(),
    });
  }

  void _onNetworkEvent(Map<String, dynamic> payload) {
    if (!mounted) return;
    final event = payload['event'] as String?;

    if (_isHost) {
      if (event == 'request_state' && payload['game'] == 'stat_draft') {
        _broadcastState();
      } else if (event == 'draft_pick') {
        final playerIndex = payload['playerIndex'] as int?;
        final statKey = payload['statKey'] as String?;
        if (playerIndex == _currentPlayerIndex &&
            statKey != null &&
            !_showingHandoff &&
            !_finished) {
          _applyStatPick(statKey);
        }
      } else if (event == 'draft_start_turn') {
        final playerIndex = payload['playerIndex'] as int?;
        if (playerIndex == _currentPlayerIndex && _showingHandoff) {
          setState(() => _showingHandoff = false);
          _startTurnTimer();
          _broadcastState();
        }
      } else if (event == 'player_rejoined' ||
          event == 'player_left_game' ||
          event == 'player_disconnected') {
        final name = payload['name'] as String? ?? 'Player';
        final msg = event == 'player_rejoined'
            ? '$name rejoined the game!'
            : event == 'player_left_game'
                ? '$name left the game.'
                : '$name disconnected.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
        );
        _broadcastState();
      }
      return;
    }

    // Client handling
    if (event == 'draft_state') {
      final rawPlayers = payload['players'];
      if (rawPlayers is! List) return;
      final parsedPlayers = rawPlayers
          .whereType<Map<String, dynamic>>()
          .map(_PlayerDraftState.fromNetworkJson)
          .toList();
      if (parsedPlayers.isEmpty) return;

      setState(() {
        _isLoading = false;
        _players = parsedPlayers;
        _currentPlayerIndex = payload['currentPlayerIndex'] as int? ?? 0;
        _currentPokemonStep = payload['currentPokemonStep'] as int? ?? 0;
        _showingHandoff = payload['showingHandoff'] as bool? ?? false;
        _finished = payload['finished'] as bool? ?? false;
        _secondsLeft = payload['secondsLeft'] as int? ?? _turnDurationSeconds;
      });
    }
  }

  void _startTurnTimer() {
    if (!_isHost) return;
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
        _broadcastState();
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
    _broadcastState();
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
      _broadcastState();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Failed to load Pokémon stats: $e';
      });
    }
  }

  void _pickStat(String statKey) {
    if (!_isMyTurn) return;
    final player = _players[_currentPlayerIndex];
    if (player.picks.containsKey(statKey)) return;

    if (!_isHost) {
      widget.multiplayerService!.sendGameEvent({
        'event': 'draft_pick',
        'playerIndex': widget.localPlayerIndex,
        'statKey': statKey,
      });
      return;
    }

    _applyStatPick(statKey);
  }

  void _applyStatPick(String statKey) {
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
    _broadcastState();
  }

  void _startNextPlayerTurn() {
    if (!_isMyTurn) return;
    if (!_isHost) {
      widget.multiplayerService!.sendGameEvent({
        'event': 'draft_start_turn',
        'playerIndex': widget.localPlayerIndex,
      });
      return;
    }
    setState(() => _showingHandoff = false);
    _startTurnTimer();
    _broadcastState();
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
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: AppColors.primary),
                    const SizedBox(height: 12),
                    Text(
                      _isHost
                          ? 'Drafting random Pokémon...'
                          : 'Syncing with host...',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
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
    final canStart = _isMyTurn;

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
                canStart
                    ? "${nextPlayer.name}'s Turn"
                    : 'Waiting for ${nextPlayer.name}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                canStart
                    ? "You'll get 6 random Pokémon. Pick 1 hidden stat from each to get as close to your max BST as possible."
                    : 'You will spectate ${nextPlayer.name}\'s draft live once they start.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[400], fontSize: 13),
              ),
              if (canStart) ...[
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
                  onPressed: _startNextPlayerTurn,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    "Start ${nextPlayer.name}'s Turn",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDraftStepView() {
    final player = _players[_currentPlayerIndex];
    final currentPokemon = player.pokemon[_currentPokemonStep];
    final spectating = _isNetworked && !_isMyTurn;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (!_isSolo)
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          player.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (spectating) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: AppColors.accent.withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Text(
                            'SPECTATING',
                            style: TextStyle(
                              color: AppColors.accent,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ],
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
        // Progress bar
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
                      spectating
                          ? 'Watching ${player.name} choose a stat...'
                          : 'Choose 1 stat to lock in for this Pokémon',
                      style: TextStyle(
                        color: spectating ? AppColors.accent : Colors.grey[400],
                        fontSize: 13,
                        fontWeight:
                            spectating ? FontWeight.w600 : FontWeight.normal,
                      ),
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
                        final canTap = !isLocked && _isMyTurn;
                        final claimedName = isLocked
                            ? _formatName(player.pokemon[claimedByIdx].name)
                            : null;

                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: canTap ? () => _pickStat(stat.key) : null,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isLocked || spectating
                                  ? AppColors.surface.withValues(alpha: 0.45)
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isLocked || spectating
                                    ? Colors.grey[850]!
                                    : AppColors.primary.withValues(alpha: 0.55),
                                width: isLocked || spectating ? 1 : 1.5,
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
                                        : spectating
                                            ? Colors.white60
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
          final medal = rank == 1
              ? '🥇'
              : rank == 2
                  ? '🥈'
                  : rank == 3
                      ? '🥉'
                      : '#$rank';
          final Color rankColor = rank == 1
              ? const Color(0xFFFFD600)
              : rank == 2
                  ? const Color(0xFFC0C0C0)
                  : rank == 3
                      ? const Color(0xFFCD7F32)
                      : AppColors.primary;
          final barValue = (player.closenessPct / 100.0).clamp(0.0, 1.0);

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.surface,
                  Color.lerp(
                    AppColors.surface,
                    rankColor,
                    !_isSolo && rank == 1 ? 0.12 : 0.04,
                  )!,
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: !_isSolo && rank == 1
                    ? const Color(0xFFFFD600).withValues(alpha: 0.5)
                    : Colors.grey[850]!,
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                if (!_isSolo)
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => setState(() {
                      _expandedResultPlayerIdx =
                          isExpanded ? null : originalIdx;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 34,
                                child: Text(
                                  medal,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: rankColor,
                                    fontSize: rank <= 3 ? 20 : 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        player.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (player.timedOut) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.timer_off_rounded,
                                        size: 14,
                                        color: Colors.amberAccent,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Text(
                                '${player.closenessPct.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  color: rankColor,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                isExpanded
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                color: Colors.grey[500],
                                size: 20,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: barValue,
                                    minHeight: 7,
                                    backgroundColor: Colors.black38,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      rankColor,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '${player.pickedBst}/${player.optimal.maxBst}',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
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
              child: Text(_isNetworked ? 'Back to Lobby' : 'Back to Games'),
            ),
            if (_isHost) ...[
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
          ],
        ),
      ],
    );
  }

  Widget _buildSoloHeader(_PlayerDraftState player) {
    final pct = (player.closenessPct / 100.0).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.surface,
            Color.lerp(AppColors.surface, AppColors.primary, 0.14)!,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.4),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 112,
                  height: 112,
                  child: CircularProgressIndicator(
                    value: pct,
                    strokeWidth: 9,
                    strokeCap: StrokeCap.round,
                    backgroundColor: Colors.white10,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.accent,
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${player.closenessPct.toStringAsFixed(0)}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${player.pickedBst}/${player.optimal.maxBst}',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMultiplayerHeader(_PlayerDraftState winner) {
    final pct = (winner.closenessPct / 100.0).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.surface,
            Color.lerp(AppColors.surface, const Color(0xFFFFD600), 0.16)!,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFFD600).withValues(alpha: 0.5),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            height: 82,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 82,
                  height: 82,
                  child: CircularProgressIndicator(
                    value: pct,
                    strokeWidth: 7,
                    strokeCap: StrokeCap.round,
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFFFD600),
                    ),
                  ),
                ),
                const Icon(
                  Icons.emoji_events_rounded,
                  color: Color(0xFFFFD600),
                  size: 36,
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  winner.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      '${winner.closenessPct.toStringAsFixed(1)}%',
                      style: const TextStyle(
                        color: Color(0xFFFFD600),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${winner.pickedBst}/${winner.optimal.maxBst}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _shortStatLabel(String key) {
    switch (key) {
      case 'hp':
        return 'HP';
      case 'attack':
        return 'ATK';
      case 'defense':
        return 'DEF';
      case 'special-attack':
        return 'SPA';
      case 'special-defense':
        return 'SPD';
      case 'speed':
        return 'SPE';
      default:
        return key.toUpperCase();
    }
  }

  Widget _miniPokeChip(Pokemon? pokemon, int value, Color badgeColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (pokemon != null)
            SizedBox(
              width: 34,
              height: 34,
              child: CachedNetworkImage(
                imageUrl: _officialArtUrl(pokemon.id),
                fit: BoxFit.contain,
                errorWidget: (_, __, ___) => const Icon(
                  Icons.catching_pokemon,
                  color: Colors.grey,
                  size: 20,
                ),
              ),
            )
          else
            const SizedBox(
              width: 34,
              height: 34,
              child: Icon(
                Icons.timer_off_rounded,
                color: Colors.redAccent,
                size: 18,
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              '$value',
              style: TextStyle(
                color: badgeColor,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownTable(_PlayerDraftState player) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12, _isSolo ? 12 : 0, 12, 12),
      child: Column(
        children: [
          if (!_isSolo) Divider(color: Colors.grey[850], height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              const SizedBox(width: 48),
              Expanded(
                child: Text(
                  'PICKED',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Text(
                  'BEST',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._kStats.map((stat) {
            final yourIdx = player.picks[stat.key];
            final yourPoke = yourIdx != null ? player.pokemon[yourIdx] : null;
            final yourVal =
                yourPoke != null ? (yourPoke.stats[stat.key] ?? 0) : 0;

            final optIdx = player.optimal.assignment[stat.key]!;
            final optPoke = player.pokemon[optIdx];
            final optVal = optPoke.stats[stat.key] ?? 0;

            final isOptimal = yourPoke != null && yourVal == optVal;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _shortStatLabel(stat.key),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _miniPokeChip(
                      yourPoke,
                      yourVal,
                      yourPoke == null
                          ? Colors.redAccent
                          : isOptimal
                              ? Colors.greenAccent
                              : Colors.white70,
                    ),
                  ),
                  SizedBox(
                    width: 24,
                    child: Icon(
                      isOptimal
                          ? Icons.check_circle_rounded
                          : Icons.chevron_right_rounded,
                      size: 16,
                      color: isOptimal ? Colors.greenAccent : Colors.grey[600],
                    ),
                  ),
                  Expanded(
                    child: _miniPokeChip(
                      optPoke,
                      optVal,
                      const Color(0xFFFFD600),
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
