import 'dart:async';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../providers/pokemon_provider.dart';
import '../services/local_multiplayer_service.dart';
import '../utils/app_colors.dart';

class AtlasGameScreen extends StatefulWidget {
  final List<String> playerNames;
  final LocalMultiplayerService? multiplayerService;
  final int? localPlayerIndex;

  const AtlasGameScreen({
    super.key,
    required this.playerNames,
    this.multiplayerService,
    this.localPlayerIndex,
  });

  @override
  State<AtlasGameScreen> createState() => _AtlasGameScreenState();
}

class _AtlasGameScreenState extends State<AtlasGameScreen> {
  static const int _turnDurationSeconds = 30;

  final Random _random = Random();
  final TextEditingController _inputCtrl = TextEditingController();
  final FocusNode _inputFocus = FocusNode();

  StreamSubscription<Map<String, dynamic>>? _netSub;

  List<PokemonListItem> _officialPool = [];
  Map<String, PokemonListItem> _lookupByNormalized = {};
  final Set<int> _usedIds = {};

  PokemonListItem? _beforePreviousPokemon;
  PokemonListItem? _currentPokemon;

  late List<bool> _eliminated;
  final List<int> _eliminationOrder = [];
  int _currentPlayerIndex = 0;
  int? _pendingTimeoutPlayerIndex;

  int _secondsLeft = _turnDurationSeconds;
  Timer? _timer;

  bool _isLoading = true;
  String? _loadError;
  String? _feedbackMessage;
  Color _feedbackColor = Colors.orangeAccent;
  int _chainCount = 0;
  int? _winnerIndex;

  bool get _isNetworked => widget.multiplayerService != null;
  bool get _isHost => !_isNetworked || widget.multiplayerService!.isHosting;
  bool get _isMyTurn =>
      !_isNetworked || _currentPlayerIndex == widget.localPlayerIndex;

  List<int> get _activePlayerIndices {
    final result = <int>[];
    for (int i = 0; i < widget.playerNames.length; i++) {
      if (!_eliminated[i]) result.add(i);
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    _eliminated = List.filled(widget.playerNames.length, false);

    if (_isNetworked) {
      _netSub = widget.multiplayerService!.gameEvents.listen(_onNetworkEvent);
    }

    if (_isHost) {
      _initGame();
    } else {
      _isLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isNetworked) {
          widget.multiplayerService!.sendGameEvent({
            'event': 'request_state',
            'game': 'atlas',
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _netSub?.cancel();
    _timer?.cancel();
    _inputCtrl.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  String _colorToKey(Color color) {
    if (color == Colors.redAccent) return 'red';
    if (color == Colors.greenAccent) return 'green';
    if (color == Colors.amberAccent) return 'amber';
    return 'orange';
  }

  Color _keyToColor(String? key) {
    switch (key) {
      case 'red':
        return Colors.redAccent;
      case 'green':
        return Colors.greenAccent;
      case 'amber':
        return Colors.amberAccent;
      default:
        return Colors.orangeAccent;
    }
  }

  void _broadcastState() {
    if (!_isNetworked || !_isHost || _currentPokemon == null) return;
    widget.multiplayerService!.sendGameEvent({
      'event': 'atlas_state',
      'currentId': _currentPokemon!.id,
      'currentName': _currentPokemon!.name,
      'beforePrevId': _beforePreviousPokemon?.id,
      'beforePrevName': _beforePreviousPokemon?.name,
      'currentPlayerIndex': _currentPlayerIndex,
      'eliminated': _eliminated,
      'eliminationOrder': _eliminationOrder,
      'pendingTimeoutPlayerIndex': _pendingTimeoutPlayerIndex,
      'secondsLeft': _secondsLeft,
      'chainCount': _chainCount,
      'winnerIndex': _winnerIndex,
      'feedbackMessage': _feedbackMessage,
      'feedbackColor': _colorToKey(_feedbackColor),
    });
  }

  void _onNetworkEvent(Map<String, dynamic> payload) {
    if (!mounted) return;
    final event = payload['event'] as String?;

    if (_isHost) {
      if (event == 'request_state' && payload['game'] == 'atlas') {
        _broadcastState();
      } else if (event == 'atlas_submit') {
        final playerIndex = payload['playerIndex'] as int?;
        final text = payload['text'] as String? ?? '';
        if (playerIndex == _currentPlayerIndex) {
          _processSubmission(text, fromRemote: true);
        }
      } else if (event == 'atlas_forfeit') {
        final playerIndex = payload['playerIndex'] as int?;
        if (playerIndex == _currentPlayerIndex) {
          _executeForfeit(playerIndex!);
        }
      } else if (event == 'player_rejoined') {
        final name = payload['name'] as String? ?? 'Player';
        setState(() {
          _feedbackMessage = '$name rejoined the game!';
          _feedbackColor = Colors.greenAccent;
        });
        _broadcastState();
      } else if (event == 'player_left_game') {
        final name = payload['name'] as String? ?? 'Player';
        setState(() {
          _feedbackMessage = '$name left the game.';
          _feedbackColor = Colors.orangeAccent;
        });
        _broadcastState();
      } else if (event == 'player_disconnected') {
        final name = payload['name'] as String? ?? 'Player';
        final reason = payload['reason'] as String? ?? 'disconnected';
        setState(() {
          _feedbackMessage = '$name $reason.';
          _feedbackColor = Colors.redAccent;
        });
        _broadcastState();
      }
      return;
    }

    // Client handling
    if (event == 'atlas_state') {
      final prevTurn = _currentPlayerIndex;
      final currentId = payload['currentId'] as int?;
      final currentName = payload['currentName'] as String?;
      if (currentId == null || currentName == null) return;

      final beforeId = payload['beforePrevId'] as int?;
      final beforeName = payload['beforePrevName'] as String?;
      final rawElim = payload['eliminated'];
      final rawOrder = payload['eliminationOrder'];
      final newTurn = payload['currentPlayerIndex'] as int? ?? 0;

      setState(() {
        _isLoading = false;
        _currentPokemon = PokemonListItem(
          name: currentName,
          url: 'https://pokeapi.co/api/v2/pokemon/$currentId/',
        );
        _beforePreviousPokemon =
            (beforeId != null && beforeName != null)
                ? PokemonListItem(
                  name: beforeName,
                  url: 'https://pokeapi.co/api/v2/pokemon/$beforeId/',
                )
                : null;
        _currentPlayerIndex = newTurn;
        if (rawElim is List) {
          _eliminated = rawElim.map((e) => e == true).toList();
        }
        if (rawOrder is List) {
          _eliminationOrder
            ..clear()
            ..addAll(rawOrder.whereType<int>());
        }
        _pendingTimeoutPlayerIndex =
            payload['pendingTimeoutPlayerIndex'] as int?;
        _secondsLeft = payload['secondsLeft'] as int? ?? _turnDurationSeconds;
        _chainCount = payload['chainCount'] as int? ?? 0;
        _winnerIndex = payload['winnerIndex'] as int?;
        _feedbackMessage = payload['feedbackMessage'] as String?;
        _feedbackColor = _keyToColor(payload['feedbackColor'] as String?);
        if (prevTurn != newTurn) {
          _inputCtrl.clear();
        }
      });

      if (prevTurn != newTurn && newTurn == widget.localPlayerIndex) {
        _inputFocus.requestFocus();
      }
    } else if (event == 'atlas_feedback') {
      final targetPlayer = payload['playerIndex'] as int?;
      if (targetPlayer == widget.localPlayerIndex || targetPlayer == null) {
        setState(() {
          _feedbackMessage = payload['message'] as String?;
          _feedbackColor = _keyToColor(payload['color'] as String?);
        });
      }
    }
  }

  String _alphaOnly(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');

  String _officialArtUrl(int id) =>
      'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$id.png';

  String _lastLetterOf(PokemonListItem p) {
    final alpha = _alphaOnly(formatPokemonName(p.name));
    return alpha.isEmpty ? 'a' : alpha[alpha.length - 1];
  }

  String _firstLetterOf(PokemonListItem p) {
    final alpha = _alphaOnly(formatPokemonName(p.name));
    return alpha.isEmpty ? 'a' : alpha[0];
  }

  Future<void> _initGame() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final provider = context.read<PokemonProvider>();
      if (provider.allPokemonList.isEmpty) {
        await provider.searchPokemon('');
      }
      final pool =
          provider.allPokemonList
              .where(
                (p) =>
                    p.id > 0 && p.id <= 1025 && _alphaOnly(p.name).isNotEmpty,
              )
              .toList();

      if (pool.isEmpty) {
        setState(() {
          _isLoading = false;
          _loadError = 'Could not load official Pokémon list.';
        });
        return;
      }

      final lookup = <String, PokemonListItem>{};
      for (final p in pool) {
        lookup[_alphaOnly(p.name)] = p;
        lookup[_alphaOnly(formatPokemonName(p.name))] = p;
      }

      _officialPool = pool;
      _lookupByNormalized = lookup;
      _startFreshGame();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Failed to load official Pokémon: $e';
      });
    }
  }

  void _startFreshGame() {
    _timer?.cancel();
    _usedIds.clear();
    _eliminated = List.filled(widget.playerNames.length, false);
    _eliminationOrder.clear();
    _currentPlayerIndex = 0;
    _pendingTimeoutPlayerIndex = null;
    _beforePreviousPokemon = null;
    _winnerIndex = null;
    _chainCount = 0;
    _feedbackMessage = null;
    _inputCtrl.clear();

    final starter = _pickRandomUnused();
    _currentPokemon = starter;
    if (starter != null) {
      _usedIds.add(starter.id);
    }
    _isLoading = false;
    setState(() {});
    _startTurnTimer();
    _broadcastState();
  }

  PokemonListItem? _pickRandomUnused() {
    final unused =
        _officialPool.where((p) => !_usedIds.contains(p.id)).toList();
    if (unused.isEmpty) {
      _usedIds.clear();
      return _officialPool.isEmpty
          ? null
          : _officialPool[_random.nextInt(_officialPool.length)];
    }
    return unused[_random.nextInt(unused.length)];
  }

  bool _hasLegalMoveForLetter(String letter) {
    final target = letter.toLowerCase();
    return _officialPool.any(
      (p) => !_usedIds.contains(p.id) && _firstLetterOf(p) == target,
    );
  }

  void _startTurnTimer() {
    if (!_isHost) return;
    _timer?.cancel();
    setState(() => _secondsLeft = _turnDurationSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _winnerIndex != null) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _handleTimeout();
      } else {
        setState(() => _secondsLeft--);
        _broadcastState();
      }
    });
  }

  int _nextActivePlayerAfter(int index) {
    final n = widget.playerNames.length;
    for (int offset = 1; offset <= n; offset++) {
      final candidate = (index + offset) % n;
      if (!_eliminated[candidate]) {
        return candidate;
      }
    }
    return index;
  }

  void _giveNewRandomPokemon(String message) {
    final next = _pickRandomUnused();
    if (next == null) return;
    _usedIds.add(next.id);
    setState(() {
      _beforePreviousPokemon = _currentPokemon;
      _currentPokemon = next;
      _pendingTimeoutPlayerIndex = null;
      _feedbackMessage = message;
      _feedbackColor = Colors.amberAccent;
      _inputCtrl.clear();
    });
    _startTurnTimer();
    _broadcastState();
  }

  void _handleTimeout({bool isPass = false}) {
    _pendingTimeoutPlayerIndex ??= _currentPlayerIndex;
    final nextPlayer = _nextActivePlayerAfter(_currentPlayerIndex);

    if (nextPlayer == _pendingTimeoutPlayerIndex) {
      _currentPlayerIndex = nextPlayer;
      _giveNewRandomPokemon(
        'Nobody could answer! New random Pokémon for ${widget.playerNames[nextPlayer]}.',
      );
      return;
    }

    final timedOutName = widget.playerNames[_pendingTimeoutPlayerIndex!];
    final prefix = isPass ? 'Skipped!' : "Time's up!";
    setState(() {
      _currentPlayerIndex = nextPlayer;
      _feedbackMessage =
          '$prefix Pass to ${widget.playerNames[nextPlayer]} — answer to eliminate $timedOutName!';
      _feedbackColor = Colors.amberAccent;
      _inputCtrl.clear();
    });
    _startTurnTimer();
    _broadcastState();
  }

  void _submitAnswer() {
    if (_currentPokemon == null || _winnerIndex != null || !_isMyTurn) return;
    final rawInput = _inputCtrl.text.trim();

    if (!_isHost) {
      widget.multiplayerService!.sendGameEvent({
        'event': 'atlas_submit',
        'playerIndex': widget.localPlayerIndex,
        'text': rawInput,
      });
      return;
    }

    _processSubmission(rawInput, fromRemote: false);
  }

  void _sendValidationFeedback(
    String message,
    Color color, {
    required bool fromRemote,
  }) {
    if (fromRemote && _isNetworked) {
      widget.multiplayerService!.sendGameEvent({
        'event': 'atlas_feedback',
        'playerIndex': _currentPlayerIndex,
        'message': message,
        'color': _colorToKey(color),
      });
    } else {
      setState(() {
        _feedbackMessage = message;
        _feedbackColor = color;
      });
    }
  }

  void _processSubmission(String rawInput, {required bool fromRemote}) {
    if (_currentPokemon == null || _winnerIndex != null) return;
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      _timer?.cancel();
      _handleTimeout(isPass: true);
      return;
    }

    final normalized = _alphaOnly(trimmed);
    final match = _lookupByNormalized[normalized];

    if (match == null) {
      _sendValidationFeedback(
        '"$trimmed" is not a recognized official Pokémon. Keep trying!',
        Colors.redAccent,
        fromRemote: fromRemote,
      );
      return;
    }

    final requiredLetter = _lastLetterOf(_currentPokemon!);
    final startsWith = _firstLetterOf(match);
    if (startsWith != requiredLetter) {
      _sendValidationFeedback(
        '${formatPokemonName(match.name)} starts with "${startsWith.toUpperCase()}", not "${requiredLetter.toUpperCase()}". Keep trying!',
        Colors.redAccent,
        fromRemote: fromRemote,
      );
      return;
    }

    if (_usedIds.contains(match.id)) {
      _sendValidationFeedback(
        '${formatPokemonName(match.name)} has already been used! Try another.',
        Colors.orangeAccent,
        fromRemote: fromRemote,
      );
      return;
    }

    // Valid answer!
    _timer?.cancel();
    _usedIds.add(match.id);
    _chainCount++;

    String? statusNote;
    if (_pendingTimeoutPlayerIndex != null) {
      final outIdx = _pendingTimeoutPlayerIndex!;
      _eliminated[outIdx] = true;
      _eliminationOrder.add(outIdx);
      statusNote = '${widget.playerNames[outIdx]} was eliminated!';
      _pendingTimeoutPlayerIndex = null;
    }

    final active = _activePlayerIndices;
    if (active.length == 1) {
      setState(() {
        _beforePreviousPokemon = _currentPokemon;
        _currentPokemon = match;
        _winnerIndex = active.first;
        _feedbackMessage = statusNote;
        _feedbackColor = Colors.greenAccent;
        _inputCtrl.clear();
      });
      _broadcastState();
      return;
    }

    final nextLetter = _lastLetterOf(match);
    PokemonListItem nextCurrent = match;
    PokemonListItem? nextBeforePrev = _currentPokemon;
    String? feedback = statusNote;
    Color feedbackColor = Colors.greenAccent;

    if (!_hasLegalMoveForLetter(nextLetter)) {
      final replacement = _pickRandomUnused();
      if (replacement != null) {
        _usedIds.add(replacement.id);
        nextBeforePrev = match;
        nextCurrent = replacement;
        final noMoveMsg =
            'No legal Pokémon left starting with "${nextLetter.toUpperCase()}"! Continuing with a random Pokémon.';
        feedback = statusNote != null ? '$statusNote\n$noMoveMsg' : noMoveMsg;
        feedbackColor = Colors.amberAccent;
      }
    }

    setState(() {
      _beforePreviousPokemon = nextBeforePrev;
      _currentPokemon = nextCurrent;
      _currentPlayerIndex = _nextActivePlayerAfter(_currentPlayerIndex);
      _feedbackMessage = feedback;
      _feedbackColor = feedbackColor;
      _inputCtrl.clear();
    });
    _startTurnTimer();
    _broadcastState();
    if (_isMyTurn) {
      _inputFocus.requestFocus();
    }
  }

  void _forfeitCurrentPlayer() {
    if (_winnerIndex != null || !_isMyTurn) return;
    final playerName = widget.playerNames[_currentPlayerIndex];
    showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              'Forfeit?',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              '$playerName will be eliminated from the game.',
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  'Forfeit',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
    ).then((confirmed) {
      if (confirmed != true || !mounted || _winnerIndex != null) return;
      if (!_isHost) {
        widget.multiplayerService!.sendGameEvent({
          'event': 'atlas_forfeit',
          'playerIndex': widget.localPlayerIndex,
        });
        return;
      }
      _executeForfeit(_currentPlayerIndex);
    });
  }

  void _executeForfeit(int outIdx) {
    if (_winnerIndex != null) return;
    _timer?.cancel();
    final playerName = widget.playerNames[outIdx];
    _eliminated[outIdx] = true;
    _eliminationOrder.add(outIdx);
    if (_pendingTimeoutPlayerIndex == outIdx) {
      _pendingTimeoutPlayerIndex = null;
    }

    final active = _activePlayerIndices;
    if (active.length == 1) {
      setState(() {
        _winnerIndex = active.first;
        _feedbackMessage = '$playerName forfeited!';
        _feedbackColor = Colors.redAccent;
        _inputCtrl.clear();
      });
      _broadcastState();
      return;
    }

    final nextPlayer = _nextActivePlayerAfter(outIdx);
    setState(() {
      _currentPlayerIndex = nextPlayer;
      _feedbackMessage = '$playerName forfeited!';
      _feedbackColor = Colors.redAccent;
      _inputCtrl.clear();
    });
    _startTurnTimer();
    _broadcastState();
  }

  Widget _buildHighlightedName(PokemonListItem pokemon) {
    final rawFormatted = formatPokemonName(pokemon.name);
    final firstIdx = rawFormatted.indexOf(RegExp(r'[a-zA-Z]'));
    final formatted =
        firstIdx == -1
            ? rawFormatted
            : rawFormatted.substring(0, firstIdx) +
                rawFormatted[firstIdx].toUpperCase() +
                rawFormatted.substring(firstIdx + 1);
    final lastIdx = formatted.lastIndexOf(RegExp(r'[a-zA-Z]'));

    if (lastIdx == -1) {
      return Text(
        formatted,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.bold,
        ),
      );
    }

    const highlightStyle = TextStyle(
      color: AppColors.accent,
      fontWeight: FontWeight.w900,
      fontSize: 32,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.accent,
      decorationThickness: 2,
    );

    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
        ),
        children: [
          if (lastIdx > 0) TextSpan(text: formatted.substring(0, lastIdx)),
          TextSpan(
            text: formatted[lastIdx].toUpperCase(),
            style: highlightStyle,
          ),
          if (lastIdx < formatted.length - 1)
            TextSpan(text: formatted.substring(lastIdx + 1)),
        ],
      ),
    );
  }

  Widget _buildStopwatch() {
    final progress = _secondsLeft / _turnDurationSeconds;
    final Color ringColor =
        _secondsLeft <= 5
            ? Colors.redAccent
            : _secondsLeft <= 10
            ? Colors.amberAccent
            : AppColors.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ringColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 3,
                  backgroundColor: Colors.white12,
                  valueColor: AlwaysStoppedAnimation<Color>(ringColor),
                ),
                Icon(Icons.timer_rounded, size: 14, color: ringColor),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${_secondsLeft.toString().padLeft(2, '0')}s',
            style: TextStyle(
              color: ringColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBeforePreviousCard() {
    final prev = _beforePreviousPokemon;
    if (prev == null) {
      return const SizedBox(width: 112, height: 64);
    }

    return Container(
      constraints: const BoxConstraints(maxWidth: 165),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 38,
            height: 38,
            child: CachedNetworkImage(
              imageUrl: _officialArtUrl(prev.id),
              fit: BoxFit.contain,
              errorWidget:
                  (_, __, ___) => const Icon(
                    Icons.catching_pokemon,
                    color: Colors.grey,
                    size: 22,
                  ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'BEFORE',
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.6,
                  ),
                ),
                Text(
                  formatPokemonName(prev.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Pokémon Atlas'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                'Chain: $_chainCount',
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child:
            _isLoading
                ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppColors.primary),
                      SizedBox(height: 12),
                      Text(
                        'Syncing with host...',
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
                : _winnerIndex != null
                ? _buildWinnerView()
                : _buildGameView(),
      ),
    );
  }

  String _ordinal(int rank) {
    switch (rank) {
      case 1:
        return '1st';
      case 2:
        return '2nd';
      case 3:
        return '3rd';
      default:
        return '${rank}th';
    }
  }

  Widget _buildWinnerView() {
    final winnerName = widget.playerNames[_winnerIndex!];
    final showStandings = widget.playerNames.length > 2;
    final runnersUp = _eliminationOrder.reversed.toList();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFFFD600).withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.emoji_events_rounded,
                color: Color(0xFFFFD600),
                size: 64,
              ),
              const SizedBox(height: 16),
              Text(
                '$winnerName Wins!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Total chain: $_chainCount Pokémon',
                style: TextStyle(color: Colors.grey[400], fontSize: 14),
              ),
              if (showStandings && runnersUp.isNotEmpty) ...[
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxWidth: 280),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[850]!),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(runnersUp.length, (i) {
                      final rank = i + 2;
                      final name = widget.playerNames[runnersUp[i]];
                      final Color rankColor =
                          rank == 2
                              ? const Color(0xFFC0C0C0)
                              : rank == 3
                              ? const Color(0xFFCD7F32)
                              : Colors.grey[400]!;
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: i == runnersUp.length - 1 ? 0 : 8,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 38,
                              child: Text(
                                _ordinal(rank),
                                style: TextStyle(
                                  color: rankColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      _isNetworked ? 'Back to Lobby' : 'Back to Games',
                    ),
                  ),
                  if (_isHost) ...[
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: _startFreshGame,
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
          ),
        ),
      ),
    );
  }

  Widget _buildGameView() {
    final current = _currentPokemon!;
    final requiredLetter = _lastLetterOf(current).toUpperCase();
    final turnName = widget.playerNames[_currentPlayerIndex];

    return Column(
      children: [
        // Top row: Before-previous Pokémon (left), Forfeit (center), Stopwatch (right)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildBeforePreviousCard(),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: BorderSide(
                    color: Colors.redAccent.withValues(
                      alpha: _isMyTurn ? 0.5 : 0.2,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isMyTurn ? _forfeitCurrentPlayer : null,
                icon: const Icon(Icons.flag_outlined, size: 16),
                label: const Text(
                  'Forfeit',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              _buildStopwatch(),
            ],
          ),
        ),

        // Turn indicators
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: List.generate(widget.playerNames.length, (i) {
              final isTurn = i == _currentPlayerIndex;
              final isOut = _eliminated[i];
              final isPending = i == _pendingTimeoutPlayerIndex;

              final Color borderColor =
                  isOut
                      ? Colors.grey[850]!
                      : isPending
                      ? Colors.amberAccent
                      : isTurn
                      ? AppColors.primary
                      : Colors.grey[800]!;

              return Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color:
                      isTurn
                          ? AppColors.primary.withValues(alpha: 0.2)
                          : AppColors.surface,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: borderColor,
                    width: isTurn ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isOut)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.close_rounded,
                          size: 13,
                          color: Colors.redAccent,
                        ),
                      )
                    else if (isPending)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          size: 13,
                          color: Colors.amberAccent,
                        ),
                      ),
                    Text(
                      widget.playerNames[i],
                      style: TextStyle(
                        color:
                            isOut
                                ? Colors.grey[600]
                                : isTurn
                                ? Colors.white
                                : Colors.white70,
                        fontSize: 12,
                        fontWeight: isTurn ? FontWeight.bold : FontWeight.w500,
                        decoration: isOut ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),

        // Center area: Current (previous) Pokémon + input + submit
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 200,
                      child: CachedNetworkImage(
                        key: ValueKey('atlas_art_${current.id}'),
                        imageUrl: _officialArtUrl(current.id),
                        fit: BoxFit.contain,
                        placeholder:
                            (_, __) => const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                            ),
                        errorWidget:
                            (_, __, ___) => const Icon(
                              Icons.catching_pokemon,
                              color: Colors.grey,
                              size: 96,
                            ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildHighlightedName(current),
                    const SizedBox(height: 6),
                    Text(
                      _isMyTurn
                          ? '$turnName, enter a Pokémon starting with "$requiredLetter"'
                          : "Waiting for $turnName's move...",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _isMyTurn ? Colors.grey[400] : AppColors.accent,
                        fontSize: 13,
                        fontWeight:
                            _isMyTurn ? FontWeight.normal : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_feedbackMessage != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: _feedbackColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _feedbackColor.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          _feedbackMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _feedbackColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    TextField(
                      controller: _inputCtrl,
                      focusNode: _inputFocus,
                      enabled: _isMyTurn,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                      textInputAction: TextInputAction.done,
                      textCapitalization: TextCapitalization.words,
                      onSubmitted: (_) => _submitAnswer(),
                      decoration: InputDecoration(
                        hintText:
                            _isMyTurn
                                ? 'Type a Pokémon starting with $requiredLetter...'
                                : 'Waiting for $turnName...',
                        hintStyle: TextStyle(color: Colors.grey[500]),
                        filled: true,
                        fillColor: AppColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: Colors.grey[800]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: Colors.grey[800]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _isMyTurn ? _submitAnswer : null,
                        child: const Text(
                          'Submit',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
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
}
