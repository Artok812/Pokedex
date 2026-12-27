import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../providers/pokemon_provider.dart';
import '../services/local_multiplayer_service.dart';
import '../utils/app_colors.dart';
import '../widgets/trump_card_widget.dart';

enum _TrumpPhase { calling, responding, reveal, finished }

class TrumpCardsGameScreen extends StatefulWidget {
  final List<String> playerNames;
  final int cardsPerPlayer;
  final LocalMultiplayerService multiplayerService;
  final int localPlayerIndex;

  const TrumpCardsGameScreen({
    super.key,
    required this.playerNames,
    required this.cardsPerPlayer,
    required this.multiplayerService,
    required this.localPlayerIndex,
  });

  @override
  State<TrumpCardsGameScreen> createState() => _TrumpCardsGameScreenState();
}

class _TrumpCardsGameScreenState extends State<TrumpCardsGameScreen> {
  static const int _callDurationSeconds = 30;

  final Random _random = Random();
  StreamSubscription<Map<String, dynamic>>? _netSub;
  Timer? _callTimer;

  bool _isLoading = true;
  String? _loadError;

  late int _initialCardsPerPlayer;
  List<List<TrumpCardData>> _hands = [];
  List<TrumpCardData> _tiePot = [];
  Map<int, TrumpCardData> _playedCards = {};

  _TrumpPhase _phase = _TrumpPhase.calling;
  int _callerIndex = 0;
  TrumpStatKey? _calledStat;
  int? _roundWinnerIndex;
  bool _roundWasTie = false;
  int? _matchWinnerIndex;
  int _roundNumber = 1;
  int _selectedHandIdx = 0;
  TrumpStatKey? _selectedCallStat;
  int _secondsLeft = _callDurationSeconds;
  String? _statusMessage;

  // Freeform tabletop transforms for Final-3 cards (keyed by card.id).
  final Map<int, Offset> _cardPositions = {};
  final Map<int, double> _cardScales = {};
  final List<int> _cardZOrder = [];
  int? _gestureCardId;
  Offset? _gestureStartFocal;
  Offset? _gestureStartPos;
  double? _gestureStartScale;

  bool get _isHost => widget.multiplayerService.isHosting;
  int get _me => widget.localPlayerIndex;

  List<TrumpCardData> get _myHand =>
      (_me >= 0 && _me < _hands.length) ? _hands[_me] : const [];

  bool get _inFinalThreeMode =>
      _initialCardsPerPlayer >= 4 && _myHand.length <= 3 && _myHand.isNotEmpty;

  bool get _isCaller => _callerIndex == _me;

  bool get _haveIPlayed => _playedCards.containsKey(_me);

  List<int> get _activePlayerIndices {
    final result = <int>[];
    for (int i = 0; i < _hands.length; i++) {
      if (_hands[i].isNotEmpty) result.add(i);
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    _initialCardsPerPlayer = widget.cardsPerPlayer;
    _hands = List.generate(widget.playerNames.length, (_) => []);
    _netSub = widget.multiplayerService.gameEvents.listen(_onNetworkEvent);

    if (_isHost) {
      _dealNewMatch();
    } else {
      // Request latest state immediately so rejoining clients never get stuck loading.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.multiplayerService.sendGameEvent({
            'event': 'request_state',
            'game': 'trump_cards',
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _callTimer?.cancel();
    _netSub?.cancel();
    super.dispose();
  }

  String _formatName(String raw) {
    final formatted = formatPokemonName(raw);
    final idx = formatted.indexOf(RegExp(r'[a-zA-Z]'));
    if (idx == -1) return formatted;
    return formatted.substring(0, idx) +
        formatted[idx].toUpperCase() +
        formatted.substring(idx + 1);
  }

  void _startCallTimer() {
    if (!_isHost) return;
    _callTimer?.cancel();
    setState(() => _secondsLeft = _callDurationSeconds);
    _callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _phase != _TrumpPhase.calling) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _autoCallOnTimeout();
      } else {
        setState(() => _secondsLeft--);
        _broadcastState();
      }
    });
  }

  void _autoCallOnTimeout() {
    final timedOutIdx = _callerIndex;
    final timedOutName = widget.playerNames[timedOutIdx];
    final callerHand = _hands[timedOutIdx];
    if (callerHand.isNotEmpty) {
      final forfeitedCard = callerHand.removeAt(0);
      _tiePot.add(forfeitedCard);
    }

    final active = _activePlayerIndices;
    if (active.length <= 1) {
      setState(() {
        _matchWinnerIndex = active.isEmpty ? timedOutIdx : active.first;
        _statusMessage = '$timedOutName ran out of time!';
        _phase = _TrumpPhase.finished;
      });
      _broadcastState();
      return;
    }

    // Pick a random next caller who is NOT the player who timed out.
    final others = active.where((i) => i != timedOutIdx).toList();
    final nextCaller = others.isNotEmpty
        ? others[_random.nextInt(others.length)]
        : active.first;

    setState(() {
      _callerIndex = nextCaller;
      _calledStat = null;
      _playedCards = {};
      _selectedHandIdx = 0;
      _selectedCallStat = null;
      _statusMessage =
          '$timedOutName ran out of time! Their card is in the pot (${_tiePot.length}). ${widget.playerNames[nextCaller]} calls next!';
      _phase = _TrumpPhase.calling;
    });
    _startCallTimer();
    _broadcastState();
  }

  Future<void> _dealNewMatch() async {
    _callTimer?.cancel();
    setState(() {
      _isLoading = true;
      _loadError = null;
      _selectedHandIdx = 0;
      _selectedCallStat = null;
    });

    try {
      final provider = context.read<PokemonProvider>();
      if (provider.allPokemonList.isEmpty) {
        await provider.searchPokemon('');
      }
      final pool = provider.allPokemonList
          .where((p) => p.id > 0 && p.id <= 1025)
          .toList();

      final totalNeeded = widget.playerNames.length * widget.cardsPerPlayer;
      if (pool.length < totalNeeded) {
        setState(() {
          _isLoading = false;
          _loadError =
              'Not enough official Pokémon (${pool.length}) for $totalNeeded cards.';
        });
        return;
      }

      pool.shuffle(_random);
      final chosen = pool.take(totalNeeded).toList();

      final allCards = <TrumpCardData>[];
      const chunkSize = 20;
      for (int i = 0; i < chosen.length; i += chunkSize) {
        final slice = chosen.sublist(i, min(i + chunkSize, chosen.length));
        final details = await Future.wait(
          slice.map((item) => provider.fetchPokemonDetail(item.id)),
        );
        for (final p in details) {
          allCards.add(
            TrumpCardData(
              id: p.id,
              name: p.name,
              types: p.types,
              stats: p.stats,
              height: p.height,
              weight: p.weight,
            ),
          );
        }
      }

      final dealtHands = List.generate(
        widget.playerNames.length,
        (i) => allCards.sublist(
          i * widget.cardsPerPlayer,
          (i + 1) * widget.cardsPerPlayer,
        ),
      );

      if (!mounted) return;
      final firstCaller = _random.nextInt(widget.playerNames.length);
      setState(() {
        _initialCardsPerPlayer = widget.cardsPerPlayer;
        _hands = dealtHands;
        _tiePot = [];
        _playedCards = {};
        _phase = _TrumpPhase.calling;
        _callerIndex = firstCaller;
        _calledStat = null;
        _roundWinnerIndex = null;
        _roundWasTie = false;
        _matchWinnerIndex = null;
        _roundNumber = 1;
        _selectedHandIdx = 0;
        _selectedCallStat = null;
        _statusMessage =
            '${widget.playerNames[firstCaller]} goes first!';
        _isLoading = false;
      });
      _startCallTimer();
      _broadcastState();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Failed to deal cards: $e';
      });
    }
  }

  void _broadcastState() {
    if (!_isHost || _hands.isEmpty) return;
    widget.multiplayerService.sendGameEvent({
      'event': 'trump_state',
      'initialCardsPerPlayer': _initialCardsPerPlayer,
      'phase': _phase.name,
      'callerIndex': _callerIndex,
      'calledStat': _calledStat?.key,
      'roundWinnerIndex': _roundWinnerIndex,
      'roundWasTie': _roundWasTie,
      'matchWinnerIndex': _matchWinnerIndex,
      'roundNumber': _roundNumber,
      'secondsLeft': _secondsLeft,
      'statusMessage': _statusMessage,
      'hands': _hands
          .map((hand) => hand.map((c) => c.toJson()).toList())
          .toList(),
      'tiePot': _tiePot.map((c) => c.toJson()).toList(),
      'playedCards': _playedCards.map(
        (k, v) => MapEntry(k.toString(), v.toJson()),
      ),
    });
  }

  void _onNetworkEvent(Map<String, dynamic> payload) {
    if (!mounted) return;
    final event = payload['event'] as String?;

    if (_isHost) {
      if (event == 'request_state' && payload['game'] == 'trump_cards') {
        _broadcastState();
      } else if (event == 'trump_call') {
        final playerIdx = payload['playerIndex'] as int?;
        final cardIdx = payload['cardIndex'] as int? ?? 0;
        final stat = TrumpStatKey.fromKey(payload['stat'] as String?);
        if (playerIdx == _callerIndex &&
            stat != null &&
            _phase == _TrumpPhase.calling) {
          _applyCall(playerIdx!, cardIdx, stat);
        }
      } else if (event == 'trump_play') {
        final playerIdx = payload['playerIndex'] as int?;
        final cardIdx = payload['cardIndex'] as int? ?? 0;
        if (playerIdx != null && _phase == _TrumpPhase.responding) {
          _applyPlay(playerIdx, cardIdx);
        }
      } else if (event == 'player_rejoined') {
        final name = payload['name'] as String? ?? 'Player';
        setState(() => _statusMessage = '$name rejoined the game!');
        _broadcastState();
      } else if (event == 'player_left_game' ||
          event == 'player_disconnected') {
        final name = payload['name'] as String? ?? 'Player';
        setState(
          () => _statusMessage = event == 'player_left_game'
              ? '$name left the game.'
              : '$name disconnected.',
        );
        _broadcastState();
      }
      return;
    }

    // Client handling
    if (event == 'trump_state') {
      final rawHands = payload['hands'] as List? ?? [];
      final rawPot = payload['tiePot'] as List? ?? [];
      final rawPlayed = payload['playedCards'] as Map<String, dynamic>? ?? {};
      final phaseName = payload['phase'] as String? ?? 'calling';

      final parsedPhase = _TrumpPhase.values.firstWhere(
        (p) => p.name == phaseName,
        orElse: () => _TrumpPhase.calling,
      );

      final parsedHands = rawHands
          .whereType<List>()
          .map(
            (list) => list
                .whereType<Map<String, dynamic>>()
                .map(TrumpCardData.fromJson)
                .toList(),
          )
          .toList();

      final parsedPot = rawPot
          .whereType<Map<String, dynamic>>()
          .map(TrumpCardData.fromJson)
          .toList();

      final parsedPlayed = <int, TrumpCardData>{};
      rawPlayed.forEach((k, v) {
        final idx = int.tryParse(k);
        if (idx != null && v is Map<String, dynamic>) {
          parsedPlayed[idx] = TrumpCardData.fromJson(v);
        }
      });

      final prevPhase = _phase;
      setState(() {
        _isLoading = false;
        _initialCardsPerPlayer =
            payload['initialCardsPerPlayer'] as int? ?? _initialCardsPerPlayer;
        _hands = parsedHands;
        _tiePot = parsedPot;
        _playedCards = parsedPlayed;
        _phase = parsedPhase;
        _callerIndex = payload['callerIndex'] as int? ?? 0;
        _calledStat = TrumpStatKey.fromKey(payload['calledStat'] as String?);
        _roundWinnerIndex = payload['roundWinnerIndex'] as int?;
        _roundWasTie = payload['roundWasTie'] as bool? ?? false;
        _matchWinnerIndex = payload['matchWinnerIndex'] as int?;
        _roundNumber = payload['roundNumber'] as int? ?? 1;
        _secondsLeft = payload['secondsLeft'] as int? ?? _callDurationSeconds;
        _statusMessage = payload['statusMessage'] as String?;
        if (prevPhase != _TrumpPhase.calling &&
            parsedPhase == _TrumpPhase.calling) {
          _selectedCallStat = null;
          _selectedHandIdx = 0;
        }
        if (_myHand.isNotEmpty) {
          _selectedHandIdx = _selectedHandIdx.clamp(0, _myHand.length - 1);
        } else {
          _selectedHandIdx = 0;
        }
      });
    }
  }

  void _onStatTapped(int cardIdx, TrumpStatKey stat) {
    if (_myHand.isEmpty) return;
    final safeIdx = _inFinalThreeMode ? cardIdx.clamp(0, _myHand.length - 1) : 0;

    if (_phase == _TrumpPhase.calling && _isCaller) {
      // Select first and show "Play Pokémon (stat value)" confirmation button!
      setState(() {
        _selectedHandIdx = safeIdx;
        _selectedCallStat = stat;
      });
    } else if (_phase == _TrumpPhase.responding && !_haveIPlayed) {
      setState(() {
        _selectedHandIdx = safeIdx;
      });
    }
  }

  void _confirmCall() {
    if (_phase != _TrumpPhase.calling || !_isCaller || _selectedCallStat == null) {
      return;
    }
    if (_myHand.isEmpty) return;
    final cardIdx = _inFinalThreeMode
        ? _selectedHandIdx.clamp(0, _myHand.length - 1)
        : 0;
    final stat = _selectedCallStat!;

    if (_isHost) {
      _applyCall(_me, cardIdx, stat);
    } else {
      widget.multiplayerService.sendGameEvent({
        'event': 'trump_call',
        'playerIndex': _me,
        'cardIndex': cardIdx,
        'stat': stat.key,
      });
    }
    setState(() => _selectedCallStat = null);
  }

  void _submitResponseCard(int cardIdx) {
    if (_myHand.isEmpty || _haveIPlayed || _phase != _TrumpPhase.responding) {
      return;
    }
    final safeIdx = _inFinalThreeMode ? cardIdx.clamp(0, _myHand.length - 1) : 0;
    if (_isHost) {
      _applyPlay(_me, safeIdx);
    } else {
      widget.multiplayerService.sendGameEvent({
        'event': 'trump_play',
        'playerIndex': _me,
        'cardIndex': safeIdx,
      });
    }
  }

  void _applyCall(
    int playerIdx,
    int rawCardIdx,
    TrumpStatKey stat, {
    String? prefixMessage,
  }) {
    _callTimer?.cancel();
    final hand = _hands[playerIdx];
    if (hand.isEmpty) return;
    final allowPick = _initialCardsPerPlayer >= 4 && hand.length <= 3;
    final idx = allowPick ? rawCardIdx.clamp(0, hand.length - 1) : 0;
    final card = hand.removeAt(idx);

    final valStr = card.formattedValueFor(stat);
    final newPlayed = <int, TrumpCardData>{playerIdx: card};

    // Auto-play the top card for any active player who has NO choice (not in Final-3 mode).
    for (int i = 0; i < _hands.length; i++) {
      if (i == playerIdx) continue;
      final otherHand = _hands[i];
      if (otherHand.isEmpty) continue;
      final canChoose = _initialCardsPerPlayer >= 4 && otherHand.length <= 3;
      if (!canChoose) {
        newPlayed[i] = otherHand.removeAt(0);
      }
    }

    setState(() {
      _calledStat = stat;
      _playedCards = newPlayed;
      _roundWinnerIndex = null;
      _roundWasTie = false;
      _selectedCallStat = null;
      _statusMessage = prefixMessage ??
          '${widget.playerNames[playerIdx]} chose ${stat.label}: $valStr';
      _phase = _TrumpPhase.responding;
    });

    _checkIfRoundComplete();
    _broadcastState();
  }

  void _applyPlay(int playerIdx, int rawCardIdx) {
    if (_playedCards.containsKey(playerIdx)) return;
    final hand = _hands[playerIdx];
    if (hand.isEmpty) return;
    final allowPick = _initialCardsPerPlayer >= 4 && hand.length <= 3;
    final idx = allowPick ? rawCardIdx.clamp(0, hand.length - 1) : 0;
    final card = hand.removeAt(idx);

    setState(() {
      _playedCards[playerIdx] = card;
    });

    _checkIfRoundComplete();
    _broadcastState();
  }

  int _compareValues(num a, num b, TrumpStatKey stat) {
    // Lower weight wins; all other stats higher wins.
    if (stat == TrumpStatKey.weight) {
      return b.compareTo(a);
    }
    return a.compareTo(b);
  }

  void _checkIfRoundComplete() {
    for (int i = 0; i < _hands.length; i++) {
      if (!_playedCards.containsKey(i) && _hands[i].isNotEmpty) {
        return;
      }
    }

    final stat = _calledStat;
    if (stat == null || _playedCards.isEmpty) return;

    num? bestVal;
    final winners = <int>[];
    _playedCards.forEach((pIdx, card) {
      final v = card.valueFor(stat);
      if (bestVal == null || _compareValues(v, bestVal!, stat) > 0) {
        bestVal = v;
        winners
          ..clear()
          ..add(pIdx);
      } else if (v == bestVal) {
        winners.add(pIdx);
      }
    });

    final allPlayedCards = _playedCards.values.toList();

    if (winners.length > 1) {
      _tiePot.addAll(allPlayedCards);
      int nextCaller = _callerIndex;
      if (_hands[nextCaller].isEmpty) {
        final active = _activePlayerIndices;
        if (active.isNotEmpty) nextCaller = active.first;
      }
      setState(() {
        _roundWasTie = true;
        _roundWinnerIndex = null;
        _callerIndex = nextCaller;
        _statusMessage =
            'Tie on ${stat.label}! ${_tiePot.length} cards in the pot!';
        _phase = _TrumpPhase.reveal;
      });
    } else {
      final winner = winners.first;
      final wonCards = [..._tiePot, ...allPlayedCards];
      _tiePot.clear();
      _hands[winner].addAll(wonCards);

      final active = _activePlayerIndices;
      setState(() {
        _roundWasTie = false;
        _roundWinnerIndex = winner;
        _callerIndex = winner;
        _statusMessage =
            '${widget.playerNames[winner]} won ${wonCards.length} cards!';
        if (active.length <= 1) {
          _matchWinnerIndex = active.isEmpty ? winner : active.first;
          _phase = _TrumpPhase.finished;
        } else {
          _phase = _TrumpPhase.reveal;
        }
      });
    }
  }

  void _nextRound() {
    if (!_isHost || _phase != _TrumpPhase.reveal) return;
    final active = _activePlayerIndices;
    if (active.length <= 1) {
      setState(() {
        _matchWinnerIndex = active.isEmpty ? _callerIndex : active.first;
        _phase = _TrumpPhase.finished;
      });
      _broadcastState();
      return;
    }

    int caller = _callerIndex;
    if (_hands[caller].isEmpty) {
      caller = active.first;
    }

    setState(() {
      _callerIndex = caller;
      _calledStat = null;
      _playedCards = {};
      _roundWinnerIndex = null;
      _roundWasTie = false;
      _roundNumber++;
      _selectedHandIdx = 0;
      _selectedCallStat = null;
      _statusMessage = null;
      _phase = _TrumpPhase.calling;
    });
    _startCallTimer();
    _broadcastState();
  }

  @override
  Widget build(BuildContext context) {
    final timerColor = _secondsLeft <= 5
        ? Colors.redAccent
        : _secondsLeft <= 10
            ? Colors.amberAccent
            : AppColors.primary;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Trump Cards • R$_roundNumber'),
        actions: [
          if (_phase == _TrumpPhase.calling && !_isLoading)
            Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: timerColor.withValues(alpha: 0.55)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer_rounded, size: 14, color: timerColor),
                  const SizedBox(width: 4),
                  Text(
                    '${_secondsLeft}s',
                    style: TextStyle(
                      color: timerColor,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          if (_tiePot.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD600).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: const Color(0xFFFFD600).withValues(alpha: 0.5),
                ),
              ),
              child: Center(
                child: Text(
                  'Pot: ${_tiePot.length}',
                  style: const TextStyle(
                    color: Color(0xFFFFD600),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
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
                          ? 'Shuffling & dealing cards...'
                          : 'Waiting for host to deal...',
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
                : _phase == _TrumpPhase.finished
                    ? _buildWinnerView()
                    : Column(
                        children: [
                          _buildPlayerStrip(),
                          if (_statusMessage != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.accent.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Text(
                                  _statusMessage!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          Expanded(
                            child: _phase == _TrumpPhase.reveal
                                ? _buildRevealView()
                                : _buildHandView(),
                          ),
                        ],
                      ),
      ),
    );
  }

  Widget _buildPlayerStrip() {
    return SizedBox(
      height: 46,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: widget.playerNames.length,
        itemBuilder: (context, i) {
          final count = i < _hands.length ? _hands[i].length : 0;
          final isCaller = i == _callerIndex && _phase != _TrumpPhase.finished;
          final hasPlayed = _playedCards.containsKey(i);
          final isEliminated = count == 0 && !hasPlayed;

          return Container(
            margin: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isCaller
                  ? const Color(0xFFFFD600).withValues(alpha: 0.16)
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(
                color: isEliminated
                    ? Colors.grey[850]!
                    : isCaller
                        ? const Color(0xFFFFD600)
                        : hasPlayed
                            ? Colors.greenAccent.withValues(alpha: 0.6)
                            : Colors.grey[800]!,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasPlayed)
                  const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 13,
                      color: Colors.greenAccent,
                    ),
                  ),
                Text(
                  '${widget.playerNames[i]} ($count)',
                  style: TextStyle(
                    color: isEliminated ? Colors.grey[600] : Colors.white,
                    fontSize: 12,
                    fontWeight: isCaller ? FontWeight.bold : FontWeight.w500,
                    decoration:
                        isEliminated ? TextDecoration.lineThrough : null,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _ensureFreeformLayout(List<TrumpCardData> cards, Size area) {
    final ids = cards.map((c) => c.id).toSet();
    _cardZOrder.removeWhere((id) => !ids.contains(id));
    for (final c in cards) {
      if (!_cardZOrder.contains(c.id)) {
        _cardZOrder.add(c.id);
      }
    }

    const baseWidth = 148.0;
    const baseHeight = baseWidth / 0.75;
    final count = cards.length;
    final gap = count > 2 ? 10.0 : 20.0;
    final totalW = (count * baseWidth) + ((count - 1) * gap);
    final startX = ((area.width - totalW) / 2).clamp(6.0, area.width);
    final startY = ((area.height - baseHeight) / 2).clamp(8.0, area.height);

    for (int i = 0; i < cards.length; i++) {
      final id = cards[i].id;
      _cardPositions.putIfAbsent(
        id,
        () => Offset(startX + i * (baseWidth + gap), startY),
      );
      _cardScales.putIfAbsent(id, () => 1.0);
    }
  }

  void _bringToFront(int cardId) {
    _cardZOrder.remove(cardId);
    _cardZOrder.add(cardId);
  }

  Widget _buildFreeformCardsTable({
    required List<TrumpCardData> cards,
    required int activeIdx,
    required bool isMyCall,
    required bool isMyReply,
  }) {
    const baseWidth = 148.0;
    const baseHeight = baseWidth / 0.75;

    return LayoutBuilder(
      builder: (context, constraints) {
        final area = Size(constraints.maxWidth, constraints.maxHeight);
        _ensureFreeformLayout(cards, area);

        final ordered = _cardZOrder
            .map((id) => cards.indexWhere((c) => c.id == id))
            .where((idx) => idx >= 0)
            .toList();

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: ordered.map((i) {
            final card = cards[i];
            final pos = _cardPositions[card.id] ?? Offset.zero;
            final scale = _cardScales[card.id] ?? 1.0;
            final isSelected = i == activeIdx;

            return Positioned(
              left: pos.dx,
              top: pos.dy,
              width: baseWidth * scale,
              height: baseHeight * scale,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _bringToFront(card.id);
                    _selectedHandIdx = i;
                  });
                },
                onScaleStart: (details) {
                  _gestureCardId = card.id;
                  _gestureStartFocal = details.focalPoint;
                  _gestureStartPos = _cardPositions[card.id] ?? Offset.zero;
                  _gestureStartScale = _cardScales[card.id] ?? 1.0;
                  setState(() {
                    _bringToFront(card.id);
                    _selectedHandIdx = i;
                  });
                },
                onScaleUpdate: (details) {
                  if (_gestureCardId != card.id ||
                      _gestureStartFocal == null ||
                      _gestureStartPos == null ||
                      _gestureStartScale == null) {
                    return;
                  }
                  final nextScale =
                      (_gestureStartScale! * details.scale).clamp(0.6, 2.2);
                  final delta = details.focalPoint - _gestureStartFocal!;
                  final maxW = area.width - (baseWidth * nextScale) * 0.3;
                  final maxH = area.height - (baseHeight * nextScale) * 0.3;
                  final nextX =
                      (_gestureStartPos!.dx + delta.dx).clamp(-baseWidth * 0.5, maxW);
                  final nextY =
                      (_gestureStartPos!.dy + delta.dy).clamp(-baseHeight * 0.4, maxH);
                  setState(() {
                    _cardScales[card.id] = nextScale;
                    _cardPositions[card.id] = Offset(nextX, nextY);
                  });
                },
                onScaleEnd: (_) {
                  _gestureCardId = null;
                  _gestureStartFocal = null;
                  _gestureStartPos = null;
                  _gestureStartScale = null;
                },
                child: Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.accent
                          : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: isSelected ? 12 : 6,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TrumpCardWidget(
                    card: card,
                    displayName: _formatName(card.name),
                    highlightedStat: isMyCall && isSelected
                        ? _selectedCallStat
                        : _phase == _TrumpPhase.responding
                            ? _calledStat
                            : null,
                    interactive: isMyCall || isMyReply,
                    onStatTap: (isMyCall || isMyReply)
                        ? (stat) {
                            _bringToFront(card.id);
                            _onStatTapped(i, stat);
                          }
                        : null,
                    onCardTap: () {
                      setState(() {
                        _bringToFront(card.id);
                        _selectedHandIdx = i;
                      });
                    },
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildHandView() {
    // If I already played this round (including caller during responding),
    // keep showing the exact card I played instead of peeking at my next card!
    if (_haveIPlayed && _phase == _TrumpPhase.responding) {
      final playedCard = _playedCards[_me]!;
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Text(
              'Waiting for other players to respond...',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[400], fontSize: 13),
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: TrumpCardWidget(
                    card: playedCard,
                    displayName: _formatName(playedCard.name),
                    highlightedStat: _calledStat,
                    interactive: false,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (_myHand.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'You are out of cards. Spectating...',
            style: TextStyle(color: Colors.grey[400], fontSize: 15),
          ),
        ),
      );
    }

    final isMyCall = _phase == _TrumpPhase.calling && _isCaller;
    final isMyReply = _phase == _TrumpPhase.responding && !_haveIPlayed;
    final activeIdx = _inFinalThreeMode
        ? _selectedHandIdx.clamp(0, _myHand.length - 1)
        : 0;
    final activeCard = _myHand[activeIdx];

    String promptText;
    if (isMyCall) {
      promptText = _inFinalThreeMode
          ? 'Drag anywhere • Pinch to resize • Tap a stat to pick'
          : 'Tap any stat (or HT / WT) on your card to select it!';
    } else if (isMyReply && _calledStat != null) {
      promptText = _inFinalThreeMode
          ? 'Drag anywhere • Pinch to resize • Choose a card for ${_calledStat!.label}'
          : 'Waiting for round to resolve on ${_calledStat!.label}...';
    } else {
      promptText =
          'Waiting for ${widget.playerNames[_callerIndex]} to call a stat...';
    }

    final visibleCards = _inFinalThreeMode ? _myHand : [_myHand.first];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: Text(
            promptText,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: (isMyCall || isMyReply) ? AppColors.accent : Colors.grey[400],
              fontSize: 12,
              fontWeight:
                  (isMyCall || isMyReply) ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
        Expanded(
          child: visibleCards.length == 1
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TrumpCardWidget(
                        card: visibleCards.first,
                        displayName: _formatName(visibleCards.first.name),
                        highlightedStat: isMyCall
                            ? _selectedCallStat
                            : _phase == _TrumpPhase.responding
                                ? _calledStat
                                : null,
                        interactive: isMyCall || isMyReply,
                        onStatTap: (isMyCall || isMyReply)
                            ? (stat) => _onStatTapped(0, stat)
                            : null,
                        onCardTap: null,
                      ),
                    ),
                  ),
                )
              : _buildFreeformCardsTable(
                  cards: visibleCards,
                  activeIdx: activeIdx,
                  isMyCall: isMyCall,
                  isMyReply: isMyReply,
                ),
        ),
        if (isMyCall && _selectedCallStat != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _confirmCall,
                icon: const Icon(Icons.style_rounded),
                label: Text(
                  'Play ${_formatName(activeCard.name)} (${_selectedCallStat!.label}: ${activeCard.formattedValueFor(_selectedCallStat!)})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          )
        else if (isMyReply && _inFinalThreeMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => _submitResponseCard(activeIdx),
                icon: const Icon(Icons.style_rounded),
                label: Text(
                  'Play ${_formatName(activeCard.name)} (${_calledStat?.label ?? ''}: ${_calledStat != null ? activeCard.formattedValueFor(_calledStat!) : ''})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRevealView() {
    final stat = _calledStat;
    final entries = _playedCards.entries.toList()
      ..sort((a, b) {
        if (stat == null) return a.key.compareTo(b.key);
        return _compareValues(
          b.value.valueFor(stat),
          a.value.valueFor(stat),
          stat,
        );
      });

    return Column(
      children: [
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.67,
            ),
            itemCount: entries.length,
            itemBuilder: (context, idx) {
              final pIdx = entries[idx].key;
              final card = entries[idx].value;
              final isWinner = !_roundWasTie && _roundWinnerIndex == pIdx;

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isWinner)
                          const Padding(
                            padding: EdgeInsets.only(right: 4),
                            child: Icon(
                              Icons.emoji_events_rounded,
                              size: 15,
                              color: Color(0xFFFFD600),
                            ),
                          ),
                        Flexible(
                          child: Text(
                            widget.playerNames[pIdx],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isWinner
                                  ? const Color(0xFFFFD600)
                                  : Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TrumpCardWidget(
                      card: card,
                      displayName: _formatName(card.name),
                      highlightedStat: stat,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (_isHost)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _nextRound,
                icon: const Icon(Icons.arrow_forward_rounded),
                label: Text(
                  _roundWasTie ? 'Call Tie-Breaker' : 'Next Round',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              'Waiting for host to start next round...',
              style: TextStyle(color: Colors.grey[400], fontSize: 13),
            ),
          ),
      ],
    );
  }

  Widget _buildWinnerView() {
    final winnerName = _matchWinnerIndex != null
        ? widget.playerNames[_matchWinnerIndex!]
        : 'Winner';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFFFD600).withValues(alpha: 0.55),
              width: 1.5,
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
              const SizedBox(height: 14),
              Text(
                '$winnerName Wins!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$_roundNumber rounds played',
                style: TextStyle(color: Colors.grey[400], fontSize: 14),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to Lobby'),
                  ),
                  if (_isHost) ...[
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: _dealNewMatch,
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
}
