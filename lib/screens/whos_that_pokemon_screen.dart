import 'dart:async';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../providers/pokemon_provider.dart';
import '../services/local_multiplayer_service.dart';
import '../utils/app_colors.dart';

enum WtpMode { timeAttack, endless, firstGuess }

class WhosThatPokemonScreen extends StatefulWidget {
  final WtpMode mode;
  final int durationSeconds; // Used for timeAttack
  final int totalRounds; // Used for multiplayer firstGuess (0 = endless until host ends)
  final List<String> playerNames;
  final LocalMultiplayerService? multiplayerService;
  final int? localPlayerIndex;

  const WhosThatPokemonScreen({
    super.key,
    required this.mode,
    this.durationSeconds = 60,
    this.totalRounds = 10,
    this.playerNames = const ['Player 1'],
    this.multiplayerService,
    this.localPlayerIndex,
  });

  @override
  State<WhosThatPokemonScreen> createState() => _WhosThatPokemonScreenState();
}

class _WhosThatPokemonScreenState extends State<WhosThatPokemonScreen> {
  static const int _perPokemonSeconds = 10;
  static const Duration _revealDuration = Duration(milliseconds: 1400);
  // Max window after the 1st reported guess to wait for players who haven't reported image_loaded.
  static const int _stuckLoadWindowMs = 10000;

  final Random _random = Random();
  final TextEditingController _inputCtrl = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  final Stopwatch _reactionWatch = Stopwatch();
  final Stopwatch _hostClock = Stopwatch();

  StreamSubscription<Map<String, dynamic>>? _netSub;
  Timer? _timer;
  Timer? _advanceTimer;
  Timer? _resolutionTimer;

  bool _isLoading = true;
  String? _loadError;

  List<PokemonListItem> _sequence = [];
  int _seqIndex = 0; // Current round / Pokémon index
  int _score = 0;
  int _secondsLeft = 60;
  bool _revealed = false;
  bool _finished = false;
  bool _localGuessedThisRound = false;
  bool _stopwatchStartedForRound = false;
  int? _lastRoundWinnerIdx;
  int? _lastRoundElapsedMs;
  String? _bannerMessage;
  Color _bannerColor = Colors.greenAccent;

  // Multiplayer scoreboard: playerIndex -> score
  late List<int> _scores;
  final Set<int> _submittedFinalScores = {};
  final Map<int, int> _roundLoadTimesMs = {}; // playerIndex -> hostClock ms
  final Map<int, int> _roundClaimElapsedMs = {}; // playerIndex -> local elapsedMs
  int? _firstClaimHostTimeMs;
  String? _lastWaitingText;

  bool get _isNetworked => widget.multiplayerService != null;
  bool get _isHost => !_isNetworked || widget.multiplayerService!.isHosting;
  int get _me => widget.localPlayerIndex ?? 0;

  bool _isPlayerConnected(int playerIdx) {
    if (!_isNetworked || playerIdx == _me) return true;
    final name = widget.playerNames[playerIdx];
    return widget.multiplayerService!.players.any((p) => p.name == name);
  }

  PokemonListItem? get _currentPokemon =>
      (_seqIndex >= 0 && _seqIndex < _sequence.length)
          ? _sequence[_seqIndex]
          : null;

  @override
  void initState() {
    super.initState();
    _scores = List<int>.filled(widget.playerNames.length, 0);
    if (_isNetworked) {
      _netSub = widget.multiplayerService!.gameEvents.listen(_onNetworkEvent);
      widget.multiplayerService!.addListener(_onLobbyChanged);
    }

    if (_isHost) {
      _initMatch();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.multiplayerService!.sendGameEvent({
            'event': 'request_state',
            'game': 'wtp',
          });
        }
      });
    }
  }

  void _onLobbyChanged() {
    if (!mounted || !_isHost || widget.mode != WtpMode.firstGuess) return;
    if (_firstClaimHostTimeMs != null && !_revealed && !_finished) {
      _evaluateFirstGuessResolution();
    }
  }

  @override
  void dispose() {
    if (_isNetworked) {
      widget.multiplayerService!.removeListener(_onLobbyChanged);
    }
    _netSub?.cancel();
    _timer?.cancel();
    _advanceTimer?.cancel();
    _resolutionTimer?.cancel();
    _reactionWatch.stop();
    _hostClock.stop();
    _inputCtrl.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  String _alphaOnly(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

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

  Future<void> _initMatch() async {
    _timer?.cancel();
    _advanceTimer?.cancel();
    _resolutionTimer?.cancel();
    _resolutionTimer = null;

    setState(() {
      _isLoading = true;
      _loadError = null;
      _score = 0;
      _scores = List<int>.filled(widget.playerNames.length, 0);
      _submittedFinalScores.clear();
      _roundLoadTimesMs.clear();
      _roundClaimElapsedMs.clear();
      _firstClaimHostTimeMs = null;
      _lastWaitingText = null;
      _seqIndex = 0;
      _revealed = false;
      _finished = false;
      _localGuessedThisRound = false;
      _stopwatchStartedForRound = false;
      _lastRoundWinnerIdx = null;
      _lastRoundElapsedMs = null;
      _bannerMessage = null;
      _inputCtrl.clear();
    });

    try {
      final provider = context.read<PokemonProvider>();
      if (provider.allPokemonList.isEmpty) {
        await provider.searchPokemon('');
      }
      final pool = provider.allPokemonList
          .where((p) => p.id > 0 && p.id <= 1025)
          .toList();
      if (pool.isEmpty) {
        setState(() {
          _isLoading = false;
          _loadError = 'Could not load official Pokémon list.';
        });
        return;
      }

      pool.shuffle(_random);
      final count = widget.mode == WtpMode.firstGuess && widget.totalRounds > 0
          ? min(widget.totalRounds, pool.length)
          : min(120, pool.length);

      _sequence = pool.take(count).toList();
      _isLoading = false;

      if (_isNetworked) {
        _broadcastStartSequence();
      }

      _beginCurrentRoundOrTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Failed to load Pokémon: $e';
      });
    }
  }

  void _broadcastStartSequence() {
    if (!_isNetworked || !_isHost || _sequence.isEmpty) return;
    widget.multiplayerService!.sendGameEvent({
      'event': 'wtp_init',
      'mode': widget.mode.name,
      'durationSeconds': widget.durationSeconds,
      'totalRounds': widget.totalRounds,
      'seqIndex': _seqIndex,
      'secondsLeft': _secondsLeft,
      'scores': _scores,
      'finished': _finished,
      'sequence': _sequence
          .map((p) => {'id': p.id, 'name': p.name})
          .toList(),
    });
  }

  void _beginCurrentRoundOrTimer() {
    _resolutionTimer?.cancel();
    _resolutionTimer = null;
    _roundLoadTimesMs.clear();
    _roundClaimElapsedMs.clear();
    _firstClaimHostTimeMs = null;
    _lastWaitingText = null;
    _hostClock
      ..reset()
      ..start();

    setState(() {
      _revealed = false;
      _localGuessedThisRound = false;
      _stopwatchStartedForRound = false;
      _lastRoundWinnerIdx = null;
      _lastRoundElapsedMs = null;
      _inputCtrl.clear();
      _secondsLeft = widget.mode == WtpMode.timeAttack
          ? widget.durationSeconds
          : _perPokemonSeconds;
    });
    _reactionWatch.reset();
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocus.requestFocus();
    });
  }

  void _startTimer() {
    _timer?.cancel();
    if (_isNetworked && widget.mode == WtpMode.firstGuess && !_isHost) {
      return; // Host broadcasts ticking countdown for firstGuess.
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _finished) {
        timer.cancel();
        return;
      }
      if (widget.mode == WtpMode.firstGuess && _revealed) {
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _onTimerExpired();
      } else {
        setState(() => _secondsLeft--);
        if (_isNetworked && _isHost && widget.mode == WtpMode.firstGuess) {
          widget.multiplayerService!.sendGameEvent({
            'event': 'wtp_tick',
            'seqIndex': _seqIndex,
            'secondsLeft': _secondsLeft,
          });
        }
      }
    });
  }

  void _onTimerExpired() {
    if (widget.mode == WtpMode.timeAttack) {
      if (_isNetworked) {
        _finishNetworkTimeAttack();
      } else {
        setState(() {
          _finished = true;
          _revealed = true;
        });
      }
    } else if (widget.mode == WtpMode.endless) {
      setState(() {
        _finished = true;
        _revealed = true;
        _bannerMessage = "Time's up!";
        _bannerColor = Colors.redAccent;
      });
    } else if (widget.mode == WtpMode.firstGuess && _isHost) {
      if (_roundClaimElapsedMs.isNotEmpty) {
        _evaluateFirstGuessResolution();
      } else {
        _resolveFirstGuessRound(winnerIdx: null, elapsedMs: null);
      }
    }
  }

  void _finishNetworkTimeAttack() {
    setState(() {
      _finished = true;
      _revealed = true;
    });
    if (_isHost) {
      _scores[_me] = _score;
      _submittedFinalScores.add(_me);
      widget.multiplayerService!.sendGameEvent({
        'event': 'wtp_scores',
        'scores': _scores,
        'finished': true,
      });
    } else {
      widget.multiplayerService!.sendGameEvent({
        'event': 'wtp_final_score',
        'playerIndex': _me,
        'score': _score,
      });
    }
  }

  void _onInputChanged(String raw) {
    if (_finished || _revealed || _localGuessedThisRound) return;
    final current = _currentPokemon;
    if (current == null) return;

    final typed = _alphaOnly(raw);
    if (typed.isEmpty) return;

    final targetRaw = _alphaOnly(current.name);
    final targetFormatted = _alphaOnly(formatPokemonName(current.name));

    if (typed == targetRaw || typed == targetFormatted) {
      _onCorrectGuess();
    }
  }

  void _onCorrectGuess() {
    final elapsedMs = _reactionWatch.isRunning
        ? _reactionWatch.elapsedMilliseconds
        : 99999;
    _reactionWatch.stop();

    if (widget.mode == WtpMode.firstGuess && _isNetworked) {
      setState(() {
        _localGuessedThisRound = true;
        _bannerMessage =
            'Correct! (${(elapsedMs / 1000).toStringAsFixed(2)}s) Checking fastest...';
        _bannerColor = AppColors.accent;
      });
      if (_isHost) {
        _recordFirstGuessClaim(_me, elapsedMs);
      } else {
        widget.multiplayerService!.sendGameEvent({
          'event': 'wtp_guess_win',
          'round': _seqIndex,
          'playerIndex': _me,
          'elapsedMs': elapsedMs,
        });
      }
      return;
    }

    // Solo or multiplayer Time Attack: advance immediately after brief reveal!
    _score++;
    setState(() {
      _revealed = true;
      _bannerMessage = _formatName(_currentPokemon!.name);
      _bannerColor = Colors.greenAccent;
    });

    if (widget.mode == WtpMode.endless) {
      _timer?.cancel();
    }

    _advanceTimer?.cancel();
    _advanceTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted || _finished) return;
      if (_seqIndex + 1 >= _sequence.length) {
        if (_isNetworked && widget.mode == WtpMode.timeAttack) {
          _finishNetworkTimeAttack();
        } else {
          setState(() => _finished = true);
        }
        return;
      }
      setState(() {
        _seqIndex++;
        _revealed = false;
        _bannerMessage = null;
        _inputCtrl.clear();
        if (widget.mode == WtpMode.endless) {
          _secondsLeft = _perPokemonSeconds;
        }
      });
      if (widget.mode == WtpMode.endless) {
        _startTimer();
      }
      _inputFocus.requestFocus();
    });
  }

  void _recordImageLoaded(int playerIdx) {
    if (_revealed || _finished) return;
    if (playerIdx < 0 || playerIdx >= widget.playerNames.length) return;
    _roundLoadTimesMs.putIfAbsent(
      playerIdx,
      () => _hostClock.elapsedMilliseconds,
    );
    if (_firstClaimHostTimeMs != null) {
      _evaluateFirstGuessResolution();
    }
  }

  void _recordFirstGuessClaim(int playerIdx, int elapsedMs) {
    if (_revealed || _finished) return;
    if (playerIdx < 0 || playerIdx >= widget.playerNames.length) return;
    if (_roundClaimElapsedMs.containsKey(playerIdx)) return;

    final now = _hostClock.elapsedMilliseconds;
    _roundClaimElapsedMs[playerIdx] = elapsedMs;
    _firstClaimHostTimeMs ??= now;
    _roundLoadTimesMs.putIfAbsent(playerIdx, () => now);

    _resolutionTimer ??= Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _evaluateFirstGuessResolution(),
    );
    _evaluateFirstGuessResolution();
  }

  void _evaluateFirstGuessResolution() {
    if (!mounted || _revealed || _finished || _roundClaimElapsedMs.isEmpty) {
      return;
    }

    int bestPlayerIdx = _roundClaimElapsedMs.keys.first;
    int bestElapsedMs = _roundClaimElapsedMs[bestPlayerIdx]!;
    _roundClaimElapsedMs.forEach((pIdx, ms) {
      if (ms < bestElapsedMs) {
        bestElapsedMs = ms;
        bestPlayerIdx = pIdx;
      }
    });

    final now = _hostClock.elapsedMilliseconds;
    final firstClaimAt = _firstClaimHostTimeMs ?? now;
    final waitingFor = <int>[];

    for (int i = 0; i < widget.playerNames.length; i++) {
      if (_roundClaimElapsedMs.containsKey(i)) continue;

      final loadedAt = _roundLoadTimesMs[i];
      if (loadedAt != null) {
        if (!_isPlayerConnected(i)) continue; // Loaded then disconnected: no window.
        // Already loaded: wait only while they can mathematically beat bestElapsedMs.
        if (now < loadedAt + bestElapsedMs) {
          waitingFor.add(i);
        }
      } else {
        // Has not reported image_loaded yet (even if disconnected): allow up to 10s after 1st guess.
        if (now - firstClaimAt < _stuckLoadWindowMs) {
          waitingFor.add(i);
        }
      }
    }

    if (waitingFor.isEmpty) {
      _resolveFirstGuessRound(
        winnerIdx: bestPlayerIdx,
        elapsedMs: bestElapsedMs,
      );
      return;
    }

    final names = waitingFor.map((i) => widget.playerNames[i]).join(', ');
    final waitMsg = 'Waiting for $names...';
    if (waitMsg != _lastWaitingText) {
      _lastWaitingText = waitMsg;
      widget.multiplayerService?.sendGameEvent({
        'event': 'wtp_waiting',
        'seqIndex': _seqIndex,
        'message': waitMsg,
      });
      if (_localGuessedThisRound) {
        final myMs = _roundClaimElapsedMs[_me];
        setState(() {
          _bannerMessage = myMs != null
              ? 'Locked in (${(myMs / 1000).toStringAsFixed(2)}s) • $waitMsg'
              : waitMsg;
          _bannerColor = AppColors.accent;
        });
      }
    }
  }

  void _resolveFirstGuessRound({
    required int? winnerIdx,
    required int? elapsedMs,
  }) {
    _timer?.cancel();
    _resolutionTimer?.cancel();
    _resolutionTimer = null;
    _roundLoadTimesMs.clear();
    _roundClaimElapsedMs.clear();
    _firstClaimHostTimeMs = null;
    _lastWaitingText = null;

    if (winnerIdx != null) {
      _scores[winnerIdx]++;
    }

    final isLastRound =
        widget.totalRounds > 0 && _seqIndex + 1 >= _sequence.length;

    setState(() {
      _revealed = true;
      _lastRoundWinnerIdx = winnerIdx;
      _lastRoundElapsedMs = elapsedMs;
      if (winnerIdx != null && elapsedMs != null) {
        _bannerMessage =
            '${widget.playerNames[winnerIdx]} got it first! (${(elapsedMs / 1000).toStringAsFixed(2)}s)';
        _bannerColor = Colors.greenAccent;
      } else {
        _bannerMessage =
            "Time's up! It was ${_formatName(_currentPokemon!.name)}.";
        _bannerColor = Colors.amberAccent;
      }
    });

    widget.multiplayerService?.sendGameEvent({
      'event': 'wtp_round_result',
      'seqIndex': _seqIndex,
      'winnerIdx': winnerIdx,
      'elapsedMs': elapsedMs,
      'scores': _scores,
      'message': _bannerMessage,
    });

    _advanceTimer?.cancel();
    _advanceTimer = Timer(_revealDuration, () {
      if (!mounted) return;
      if (isLastRound) {
        setState(() => _finished = true);
        widget.multiplayerService?.sendGameEvent({
          'event': 'wtp_scores',
          'scores': _scores,
          'finished': true,
        });
        return;
      }
      setState(() {
        _seqIndex++;
        _revealed = false;
        _localGuessedThisRound = false;
        _stopwatchStartedForRound = false;
        _bannerMessage = null;
        _secondsLeft = _perPokemonSeconds;
        _inputCtrl.clear();
      });
      _reactionWatch.reset();
      _hostClock
        ..reset()
        ..start();
      _startTimer();
      widget.multiplayerService?.sendGameEvent({
        'event': 'wtp_next_round',
        'seqIndex': _seqIndex,
        'secondsLeft': _perPokemonSeconds,
        'scores': _scores,
      });
      _inputFocus.requestFocus();
    });
  }

  void _skipCurrent() {
    if (_finished || _revealed) return;
    if (widget.mode == WtpMode.firstGuess) return;
    if (_seqIndex + 1 >= _sequence.length) return;
    setState(() {
      _seqIndex++;
      _inputCtrl.clear();
      _bannerMessage = null;
      if (widget.mode == WtpMode.endless) {
        _secondsLeft = _perPokemonSeconds;
      }
    });
    if (widget.mode == WtpMode.endless) {
      _startTimer();
    }
    _inputFocus.requestFocus();
  }

  void _onNetworkEvent(Map<String, dynamic> payload) {
    if (!mounted) return;
    final event = payload['event'] as String?;

    if (_isHost) {
      if (event == 'request_state' && payload['game'] == 'wtp') {
        _broadcastStartSequence();
      } else if (event == 'wtp_image_loaded' &&
          widget.mode == WtpMode.firstGuess) {
        final round = payload['round'] as int?;
        final pIdx = payload['playerIndex'] as int?;
        if (round == _seqIndex && pIdx != null) {
          _recordImageLoaded(pIdx);
        }
      } else if (event == 'wtp_guess_win' &&
          widget.mode == WtpMode.firstGuess) {
        final round = payload['round'] as int?;
        final pIdx = payload['playerIndex'] as int?;
        final elapsedMs = payload['elapsedMs'] as int?;
        if (round == _seqIndex && pIdx != null && elapsedMs != null) {
          _recordFirstGuessClaim(pIdx, elapsedMs);
        }
      } else if (event == 'wtp_final_score' &&
          widget.mode == WtpMode.timeAttack) {
        final pIdx = payload['playerIndex'] as int?;
        final score = payload['score'] as int? ?? 0;
        if (pIdx != null && pIdx >= 0 && pIdx < _scores.length) {
          _scores[pIdx] = score;
          _submittedFinalScores.add(pIdx);
          setState(() {});
          widget.multiplayerService!.sendGameEvent({
            'event': 'wtp_scores',
            'scores': _scores,
            'finished': _finished,
          });
        }
      }
      return;
    }

    // Client handling
    switch (event) {
      case 'wtp_init':
        final rawSeq = payload['sequence'] as List? ?? [];
        final parsed = rawSeq
            .whereType<Map<String, dynamic>>()
            .map((e) => PokemonListItem(
                  name: e['name'] as String? ?? 'unknown',
                  url: 'https://pokeapi.co/api/v2/pokemon/${e['id'] ?? 1}/',
                ))
            .toList();
        if (parsed.isEmpty) return;
        final rawScores = payload['scores'] as List?;
        setState(() {
          _sequence = parsed;
          _seqIndex = payload['seqIndex'] as int? ?? 0;
          _secondsLeft = payload['secondsLeft'] as int? ??
              (widget.mode == WtpMode.timeAttack
                  ? widget.durationSeconds
                  : _perPokemonSeconds);
          if (rawScores != null) {
            _scores = rawScores.map((e) => (e as num).toInt()).toList();
          }
          _score = 0;
          _revealed = false;
          _finished = payload['finished'] as bool? ?? false;
          _localGuessedThisRound = false;
          _stopwatchStartedForRound = false;
          _bannerMessage = null;
          _isLoading = false;
          _inputCtrl.clear();
        });
        _reactionWatch.reset();
        if (widget.mode == WtpMode.timeAttack && !_finished) {
          _startTimer();
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _inputFocus.requestFocus();
        });
        break;

      case 'wtp_tick':
        if (widget.mode == WtpMode.firstGuess && !_revealed) {
          final s = payload['secondsLeft'] as int?;
          if (s != null) setState(() => _secondsLeft = s);
        }
        break;

      case 'wtp_waiting':
        if (widget.mode == WtpMode.firstGuess &&
            !_revealed &&
            _localGuessedThisRound &&
            payload['seqIndex'] == _seqIndex) {
          final waitMsg = payload['message'] as String?;
          if (waitMsg != null) {
            setState(() {
              _bannerMessage = waitMsg;
              _bannerColor = AppColors.accent;
            });
          }
        }
        break;

      case 'wtp_round_result':
        final rawScores = payload['scores'] as List?;
        final winnerIdx = payload['winnerIdx'] as int?;
        setState(() {
          _revealed = true;
          _lastRoundWinnerIdx = winnerIdx;
          _lastRoundElapsedMs = payload['elapsedMs'] as int?;
          _bannerMessage = payload['message'] as String?;
          _bannerColor =
              winnerIdx != null ? Colors.greenAccent : Colors.amberAccent;
          if (rawScores != null) {
            _scores = rawScores.map((e) => (e as num).toInt()).toList();
          }
        });
        break;

      case 'wtp_next_round':
        final rawScores = payload['scores'] as List?;
        setState(() {
          _seqIndex = payload['seqIndex'] as int? ?? (_seqIndex + 1);
          _secondsLeft = payload['secondsLeft'] as int? ?? _perPokemonSeconds;
          if (rawScores != null) {
            _scores = rawScores.map((e) => (e as num).toInt()).toList();
          }
          _revealed = false;
          _localGuessedThisRound = false;
          _stopwatchStartedForRound = false;
          _bannerMessage = null;
          _inputCtrl.clear();
        });
        _reactionWatch.reset();
        _inputFocus.requestFocus();
        break;

      case 'wtp_scores':
        final rawScores = payload['scores'] as List?;
        setState(() {
          if (rawScores != null) {
            _scores = rawScores.map((e) => (e as num).toInt()).toList();
          }
          if (payload['finished'] == true) {
            _finished = true;
          }
        });
        break;
    }
  }

  void _onSilhouetteReady() {
    if (_stopwatchStartedForRound || _revealed || _finished) return;
    _stopwatchStartedForRound = true;
    _reactionWatch
      ..reset()
      ..start();

    if (_isNetworked && widget.mode == WtpMode.firstGuess) {
      if (_isHost) {
        _recordImageLoaded(_me);
      } else {
        widget.multiplayerService!.sendGameEvent({
          'event': 'wtp_image_loaded',
          'round': _seqIndex,
          'playerIndex': _me,
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final timerColor = _secondsLeft <= 3
        ? Colors.redAccent
        : _secondsLeft <= 6
            ? Colors.amberAccent
            : AppColors.primary;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text("Who's That Pokémon?"),
        actions: [
          if (!_isLoading && !_finished)
            Container(
              margin: const EdgeInsets.only(right: 14),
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
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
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
                    : _buildPlayView(),
      ),
    );
  }

  Widget _buildPlayView() {
    final current = _currentPokemon;
    if (current == null) return const SizedBox.shrink();

    final artWidget = CachedNetworkImage(
      key: ValueKey('wtp_art_${current.id}_$_seqIndex'),
      imageUrl: _officialArtUrl(current.id),
      fit: BoxFit.contain,
      imageBuilder: (context, imageProvider) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _onSilhouetteReady();
        });
        return Image(image: imageProvider, fit: BoxFit.contain);
      },
      placeholder: (_, __) => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      errorWidget: (_, __, ___) => const Icon(
        Icons.catching_pokemon,
        color: Colors.grey,
        size: 96,
      ),
    );

    return Column(
      children: [
        // Score / Round bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.mode == WtpMode.firstGuess
                    ? 'Round ${_seqIndex + 1}${widget.totalRounds > 0 ? ' / ${widget.totalRounds}' : ''}'
                    : 'Guessed: $_score',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (widget.mode == WtpMode.endless && !_isNetworked)
                TextButton(
                  onPressed: () {
                    _timer?.cancel();
                    setState(() => _finished = true);
                  },
                  child: const Text(
                    'End Game',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                )
              else if (widget.mode != WtpMode.firstGuess)
                TextButton(
                  onPressed: _skipCurrent,
                  child: const Text('Skip'),
                ),
            ],
          ),
        ),

        // Multiplayer live scores strip for First Guess
        if (_isNetworked && widget.mode == WtpMode.firstGuess)
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: widget.playerNames.length,
              itemBuilder: (context, i) {
                final isRoundWinner = _revealed && _lastRoundWinnerIdx == i;
                return Container(
                  margin: const EdgeInsets.only(right: 8, top: 2, bottom: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isRoundWinner
                        ? Colors.greenAccent.withValues(alpha: 0.2)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: isRoundWinner
                          ? Colors.greenAccent
                          : Colors.grey[800]!,
                    ),
                  ),
                  child: Text(
                    '${widget.playerNames[i]}: ${_scores[i]}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
          ),

        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Spotlight container so dark silhouettes pop cleanly
                    Container(
                      width: 240,
                      height: 240,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            _revealed
                                ? AppColors.primary.withValues(alpha: 0.32)
                                : Colors.white.withValues(alpha: 0.28),
                            _revealed
                                ? AppColors.primary.withValues(alpha: 0.04)
                                : Colors.white.withValues(alpha: 0.04),
                          ],
                        ),
                        border: Border.all(
                          color: _revealed
                              ? Colors.greenAccent.withValues(alpha: 0.5)
                              : Colors.white.withValues(alpha: 0.16),
                          width: 2,
                        ),
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: _revealed
                            ? artWidget
                            : ColorFiltered(
                                colorFilter: const ColorFilter.mode(
                                  Color(0xFF0A0D18),
                                  BlendMode.srcIn,
                                ),
                                child: artWidget,
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_bannerMessage != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: _bannerColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _bannerColor.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          _bannerMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _bannerColor,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    else if (_revealed && _lastRoundElapsedMs != null)
                      const SizedBox(height: 8),
                    // No Submit button — auto-accepts the instant text matches!
                    TextField(
                      controller: _inputCtrl,
                      focusNode: _inputFocus,
                      enabled: !_revealed && !_localGuessedThisRound,
                      autofocus: true,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      onChanged: _onInputChanged,
                      decoration: InputDecoration(
                        hintText: 'Type the Pokémon name...',
                        hintStyle: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 16,
                          fontWeight: FontWeight.normal,
                        ),
                        filled: true,
                        fillColor: AppColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.grey[800]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.grey[800]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: AppColors.accent,
                            width: 1.8,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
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

  Widget _buildResultsView() {
    if (!_isNetworked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.45),
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$_score',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 56,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.mode == WtpMode.timeAttack
                      ? 'Pokémon guessed in ${widget.durationSeconds}s'
                      : 'Pokémon guessed in your streak',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[300], fontSize: 15),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisSize: MainAxisSize.min,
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
                      ),
                      onPressed: _initMatch,
                      icon: const Icon(Icons.replay_rounded),
                      label: const Text(
                        'Play Again',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Multiplayer leaderboard
    final ranked = List<int>.generate(widget.playerNames.length, (i) => i)
      ..sort((a, b) => _scores[b].compareTo(_scores[a]));

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFFFD600).withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.emoji_events_rounded,
                color: Color(0xFFFFD600),
                size: 52,
              ),
              const SizedBox(height: 8),
              Text(
                '${widget.playerNames[ranked.first]} Wins!',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (int r = 0; r < ranked.length; r++)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey[850]!),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 34,
                  child: Text(
                    r == 0
                        ? '🥇'
                        : r == 1
                            ? '🥈'
                            : r == 2
                                ? '🥉'
                                : '#${r + 1}',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
                Expanded(
                  child: Text(
                    widget.playerNames[ranked[r]],
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${_scores[ranked[r]]} pts',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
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
                onPressed: _initMatch,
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
}
