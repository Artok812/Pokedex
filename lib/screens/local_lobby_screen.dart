import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/pokemon_provider.dart';
import '../services/local_multiplayer_service.dart';
import '../utils/app_colors.dart';
import 'atlas_game_screen.dart';
import 'stat_draft_game_screen.dart';
import 'trump_cards_game_screen.dart';
import 'whos_that_pokemon_screen.dart';

class LocalLobbyScreen extends StatefulWidget {
  const LocalLobbyScreen({super.key});

  @override
  State<LocalLobbyScreen> createState() => _LocalLobbyScreenState();
}

class _LocalLobbyScreenState extends State<LocalLobbyScreen> {
  final LocalMultiplayerService _service = LocalMultiplayerService();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _ipCtrl = TextEditingController();
  final TextEditingController _chatCtrl = TextEditingController();
  StreamSubscription<Map<String, dynamic>>? _gameEventSub;
  bool _isGameRouteOpen = false;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceChange);
    _gameEventSub = _service.gameEvents.listen(_handleGameEvent);
    _service.startDiscovery();
  }

  @override
  void dispose() {
    _gameEventSub?.cancel();
    _service.removeListener(_onServiceChange);
    _service.dispose();
    _nameCtrl.dispose();
    _ipCtrl.dispose();
    _chatCtrl.dispose();
    super.dispose();
  }

  void _handleGameEvent(Map<String, dynamic> payload) {
    if (!mounted) return;
    if (payload['event'] == 'start_game') {
      if (_isGameRouteOpen) return;
      final game = payload['game'] as String?;
      final rawPlayers = payload['players'];
      final names = rawPlayers is List
          ? rawPlayers.map((e) => e.toString()).toList()
          : _service.players.map((p) => p.name).toList();

      // Match by name so rejoining players keep their original slot index.
      int localIdx = names.indexWhere(
        (n) => n.trim().toLowerCase() == _service.localName.trim().toLowerCase(),
      );
      if (localIdx < 0) {
        localIdx = _service.players.indexWhere((p) => p.id == _service.localId);
      }

      if (game == 'atlas' && names.length >= 2) {
        _isGameRouteOpen = true;
        _service.setLocalInGame('atlas');
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AtlasGameScreen(
              playerNames: names,
              multiplayerService: _service,
              localPlayerIndex: localIdx >= 0 ? localIdx : 0,
            ),
          ),
        ).then((_) {
          _isGameRouteOpen = false;
          _service.setLocalInGame(null);
        });
      } else if (game == 'stat_draft' && names.isNotEmpty) {
        _isGameRouteOpen = true;
        _service.setLocalInGame('stat_draft');
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StatDraftGameScreen(
              playerNames: names,
              multiplayerService: _service,
              localPlayerIndex: localIdx >= 0 ? localIdx : 0,
            ),
          ),
        ).then((_) {
          _isGameRouteOpen = false;
          _service.setLocalInGame(null);
        });
      } else if (game == 'trump_cards' && names.length >= 2) {
        final cardsPerPlayer = (payload['cardsPerPlayer'] as num?)?.toInt() ?? 10;
        _isGameRouteOpen = true;
        _service.setLocalInGame('trump_cards');
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TrumpCardsGameScreen(
              playerNames: names,
              cardsPerPlayer: cardsPerPlayer,
              multiplayerService: _service,
              localPlayerIndex: localIdx >= 0 ? localIdx : 0,
            ),
          ),
        ).then((_) {
          _isGameRouteOpen = false;
          _service.setLocalInGame(null);
        });
      } else if (game == 'wtp' && names.isNotEmpty) {
        final modeName = payload['mode'] as String? ?? 'firstGuess';
        final mode = modeName == 'timeAttack'
            ? WtpMode.timeAttack
            : WtpMode.firstGuess;
        final durationSeconds =
            (payload['durationSeconds'] as num?)?.toInt() ?? 60;
        final totalRounds = (payload['totalRounds'] as num?)?.toInt() ?? 10;
        _isGameRouteOpen = true;
        _service.setLocalInGame('wtp');
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WhosThatPokemonScreen(
              mode: mode,
              durationSeconds: durationSeconds,
              totalRounds: totalRounds,
              playerNames: names,
              multiplayerService: _service,
              localPlayerIndex: localIdx >= 0 ? localIdx : 0,
            ),
          ),
        ).then((_) {
          _isGameRouteOpen = false;
          _service.setLocalInGame(null);
        });
      }
    }
  }

  /// Deterministic fingerprint of the local official Pokémon dataset (count + FNV-1a hash).
  Future<String> _computeLocalDataVersion() async {
    final provider = context.read<PokemonProvider>();
    if (provider.allPokemonList.isEmpty) {
      try {
        await provider.searchPokemon('');
      } catch (_) {}
    }
    final list = provider.allPokemonList.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    int hash = 0x811c9dc5;
    for (final p in list) {
      final entry = '${p.id}:${p.name.toLowerCase()};';
      for (int i = 0; i < entry.length; i++) {
        hash ^= entry.codeUnitAt(i);
        hash = (hash * 0x01000193) & 0xFFFFFFFF;
      }
    }
    return '${list.length}-${hash.toRadixString(16).padLeft(8, '0')}';
  }

  Future<void> _hostWithVersion() async {
    final version = await _computeLocalDataVersion();
    if (!mounted) return;
    await _service.hostLobby(_nameCtrl.text, dataVersion: version);
  }

  Future<void> _joinWithVersion(String address) async {
    final version = await _computeLocalDataVersion();
    if (!mounted) return;
    await _service.joinLobby(address, _nameCtrl.text, dataVersion: version);
  }

  bool _blockIfVersionMismatch() {
    if (!_service.hasDataVersionMismatch) return false;
    final mismatched = _service.mismatchedPlayers;
    final who = mismatched.isEmpty
        ? 'Some players'
        : mismatched.map((p) => p.name).join(', ');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.redAccent,
        content: Text(
          'Dataset mismatch ($who). Everyone must update their Pokémon data to the same version before playing.',
        ),
      ),
    );
    return true;
  }

  Future<void> _openWtpMultiplayerSetup() async {
    if (_blockIfVersionMismatch()) return;
    final names = _service.players.map((p) => p.name).toList();
    if (names.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Who's That Pokémon? needs at least 2 players in the lobby."),
        ),
      );
      return;
    }

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _WtpMultiplayerSetupDialog(),
    );
    if (result == null || !mounted) return;

    _service.setActiveGame('wtp', playerNames: names);
    _service.sendGameEvent({
      'event': 'start_game',
      'game': 'wtp',
      'players': names,
      'mode': result['mode'],
      'durationSeconds': result['durationSeconds'],
      'totalRounds': result['totalRounds'],
    });
  }

  Future<void> _openTrumpCardsSetup() async {
    if (_blockIfVersionMismatch()) return;
    final lobbyNames = _service.players.map((p) => p.name).toList();
    if (lobbyNames.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Trump Cards needs at least 2 players in the lobby.'),
        ),
      );
      return;
    }

    final provider = context.read<PokemonProvider>();
    if (provider.allPokemonList.isEmpty) {
      try {
        await provider.searchPokemon('');
      } catch (_) {}
    }
    final officialCount = provider.allPokemonList
        .where((p) => p.id > 0 && p.id <= 1025)
        .length;
    final totalAvailable = officialCount > 0 ? officialCount : 1025;

    if (!mounted) return;
    final result = await showDialog<Map<String, int>>(
      context: context,
      builder: (_) => _TrumpCardsSetupDialog(
        initialPlayers: lobbyNames.length,
        totalOfficialPokemon: totalAvailable,
      ),
    );
    if (result == null || !mounted) return;

    final userCount = result['players'] ?? lobbyNames.length;
    final cardsPerPlayer = result['cards'] ?? 10;
    final names = lobbyNames.take(userCount).toList();

    _service.setActiveGame('trump_cards', playerNames: names);
    _service.sendGameEvent({
      'event': 'start_game',
      'game': 'trump_cards',
      'players': names,
      'cardsPerPlayer': cardsPerPlayer,
    });
  }

  void _launchGameFromLobby(String game) {
    if (_blockIfVersionMismatch()) return;
    final names = _service.players.map((p) => p.name).toList();
    if (game == 'atlas' && names.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pokémon Atlas needs at least 2 players.'),
        ),
      );
      return;
    }
    _service.setActiveGame(game, playerNames: names);
    _service.sendGameEvent({
      'event': 'start_game',
      'game': game,
      'players': names,
    });
  }

  void _onServiceChange() {
    if (!mounted) return;
    // If host closed or connection dropped while inside a game, cleanly pop back to lobby.
    if (_isGameRouteOpen && _service.role == LocalLobbyRole.idle) {
      _isGameRouteOpen = false;
      Navigator.of(context).popUntil((route) => route.isFirst || route.settings.name == 'local_lobby');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Disconnected from host.')),
      );
    }
    setState(() {});
  }

  void _copyAddress(String address) {
    Clipboard.setData(ClipboardData(text: address));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied $address')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Local Multiplayer'),
        actions: [
          if (_service.isInLobby)
            TextButton.icon(
              onPressed: () => _service.disconnect(),
              icon: const Icon(
                Icons.logout_rounded,
                color: Colors.redAccent,
                size: 18,
              ),
              label: Text(
                _service.isHosting ? 'Close' : 'Leave',
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: _service.isInLobby ? _buildLobbyView() : _buildSetupView(),
      ),
    );
  }

  Widget _buildSetupView() {
    final isConnecting = _service.role == LocalLobbyRole.connecting;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[850]!, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.wifi_tethering_rounded, color: AppColors.primary),
                  SizedBox(width: 8),
                  Text(
                    'Wi-Fi / Hotspot Lobby',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Connect all devices to the same Wi-Fi or turn on a mobile hotspot on the host phone. No internet required.',
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameCtrl,
                style: const TextStyle(color: Colors.white),
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Your Name',
                  labelStyle: TextStyle(color: Colors.grey[400]),
                  hintText: 'Trainer',
                  hintStyle: TextStyle(color: Colors.grey[600]),
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_service.error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.redAccent.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              _service.error!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 13),
            ),
          ),
        ],
        const SizedBox(height: 16),
        // Host card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[850]!, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Host a Lobby',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Creates a local room on this device and displays your IP address for friends to join.',
                style: TextStyle(color: Colors.grey[400], fontSize: 12),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: isConnecting ? null : _hostWithVersion,
                icon: const Icon(Icons.router_rounded),
                label: const Text(
                  'Host Lobby',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Nearby lobbies auto-discovery card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[850]!, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.radar_rounded,
                    color: AppColors.accent,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Nearby Lobbies',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (_service.isDiscovering)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accent,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (_service.nearbyLobbies.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Searching for lobbies on your Wi-Fi or hotspot...',
                    style: TextStyle(color: Colors.grey[400], fontSize: 12),
                  ),
                )
              else
                ..._service.nearbyLobbies.map((lobby) {
                  final gameTag = lobby.activeGame == null
                      ? null
                      : lobby.activeGame == 'atlas'
                          ? 'In Atlas'
                          : lobby.activeGame == 'trump_cards'
                              ? 'In Trump'
                              : 'In Draft';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[800]!),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "${lobby.hostName}'s Lobby",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                gameTag != null
                                    ? '${lobby.playerCount} players • $gameTag'
                                    : '${lobby.playerCount} ${lobby.playerCount == 1 ? 'player' : 'players'}',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: Colors.black,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: isConnecting
                              ? null
                              : () => _joinWithVersion(lobby.address),
                          child: const Text(
                            'Join',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Manual IP fallback (collapsed by default)
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[850]!, width: 1.5),
          ),
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: Colors.white70,
            collapsedIconColor: Colors.grey,
            title: const Text(
              'Join by IP manually',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              TextField(
                controller: _ipCtrl,
                style: const TextStyle(color: Colors.white),
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.lan_rounded),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    side: BorderSide(
                      color: AppColors.accent.withValues(alpha: 0.6),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: isConnecting
                      ? null
                      : () => _joinWithVersion(_ipCtrl.text),
                  icon: isConnecting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.login_rounded),
                  label: Text(
                    isConnecting ? 'Connecting...' : 'Join Lobby',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLobbyView() {
    final address = _service.isHosting
        ? _service.primaryAddress
        : (_service.connectedAddress ?? '');

    return Column(
      children: [
        // Connection header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.greenAccent.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: Colors.greenAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _service.isHosting ? 'Hosting at $address' : 'Connected to $address',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      color: Colors.white70,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: 'Copy address',
                      onPressed: () => _copyAddress(address),
                    ),
                  ],
                ),
                if (_service.isHosting && _service.localIps.length > 1) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _service.localIps
                        .skip(1)
                        .map(
                          (ip) => ActionChip(
                            backgroundColor: AppColors.background,
                            label: Text(
                              '$ip:${_service.port}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                            onPressed: () =>
                                _copyAddress('$ip:${_service.port}'),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      '${_service.players.length} ${_service.players.length == 1 ? 'player' : 'players'}',
                      style: TextStyle(color: Colors.grey[400], fontSize: 12),
                    ),
                    const Spacer(),
                    if (_service.lastPingMs != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          '${_service.lastPingMs} ms',
                          style: const TextStyle(
                            color: Colors.greenAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: _service.sendPing,
                      icon: const Icon(Icons.speed_rounded, size: 15),
                      label: const Text('Ping', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Players strip
        SizedBox(
          height: 44,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _service.players.length,
            itemBuilder: (context, idx) {
              final p = _service.players[idx];
              final hostVer = _service.hostDataVersion ?? '';
              final isOutOfSync =
                  _service.hasDataVersionMismatch && p.dataVersion != hostVer;
              return Container(
                margin: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isOutOfSync
                      ? Colors.redAccent.withValues(alpha: 0.14)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: isOutOfSync
                        ? Colors.redAccent
                        : p.isHost
                            ? AppColors.primary
                            : Colors.grey[800]!,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isOutOfSync)
                      const Padding(
                        padding: EdgeInsets.only(right: 5),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          size: 14,
                          color: Colors.redAccent,
                        ),
                      )
                    else if (p.isHost)
                      const Padding(
                        padding: EdgeInsets.only(right: 5),
                        child: Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: AppColors.accent,
                        ),
                      ),
                    Text(
                      p.inGame == null
                          ? p.name
                          : '${p.name} • In ${p.inGame == 'atlas' ? 'Atlas' : p.inGame == 'trump_cards' ? 'Trump' : p.inGame == 'wtp' ? 'WTP' : 'Draft'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),

        // Rejoin active game banner if player left or rejoined mid-game
        if (_service.activeGame != null &&
            _service.activeGamePlayers.any(
              (n) =>
                  n.trim().toLowerCase() ==
                  _service.localName.trim().toLowerCase(),
            ))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  _handleGameEvent({
                    'event': 'start_game',
                    'game': _service.activeGame,
                    'players': _service.activeGamePlayers,
                    'rejoin': true,
                  });
                },
                icon: const Icon(Icons.replay_circle_filled_rounded, size: 18),
                label: Text(
                  'Rejoin ${_service.activeGame == 'atlas' ? 'Pokémon Atlas' : _service.activeGame == 'trump_cards' ? 'Trump Cards' : _service.activeGame == 'wtp' ? "Who's That Pokémon?" : 'Stat Draft'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),

        // Data version mismatch banner (locks all games until everyone matches)
        if (_service.hasDataVersionMismatch)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.redAccent.withValues(alpha: 0.65),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.sync_problem_rounded,
                  color: Colors.redAccent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    () {
                      final mismatched = _service.mismatchedPlayers;
                      final names = mismatched.map((p) => p.name).join(', ');
                      final isMeOutOfSync = mismatched.any(
                        (p) => p.id == _service.localId,
                      );
                      if (isMeOutOfSync) {
                        return 'Your Pokémon data version does not match the host. Please update your data before playing.';
                      }
                      return 'Dataset mismatch: $names ${mismatched.length == 1 ? 'has' : 'have'} a different Pokémon data version. Games are locked until everyone updates to the same version.';
                    }(),
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Launch games section (Host controls)
        if (_service.isHosting)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _service.players.length >= 2 &&
                                !_service.hasDataVersionMismatch
                            ? () => _launchGameFromLobby('atlas')
                            : null,
                        icon: const Icon(Icons.link_rounded, size: 18),
                        label: const Text(
                          'Play Atlas',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFD600),
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: !_service.hasDataVersionMismatch
                            ? () => _launchGameFromLobby('stat_draft')
                            : null,
                        icon: const Icon(Icons.bar_chart_rounded, size: 18),
                        label: const Text(
                          'Play Stat Draft',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE5C97B),
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _service.players.length >= 2 &&
                                !_service.hasDataVersionMismatch
                            ? _openTrumpCardsSetup
                            : null,
                        icon: const Icon(Icons.style_rounded, size: 18),
                        label: const Text(
                          'Trump Cards',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purpleAccent,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _service.players.length >= 2 &&
                                !_service.hasDataVersionMismatch
                            ? _openWtpMultiplayerSetup
                            : null,
                        icon: const Icon(Icons.help_outline_rounded, size: 18),
                        label: const Text(
                          "Who's That?",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

        // Live test chat / message log
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey[850]!),
            ),
            child: ListView.builder(
              itemCount: _service.messages.length,
              itemBuilder: (context, idx) {
                final m = _service.messages[idx];
                if (m.isSystem) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      m.text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(fontSize: 13),
                      children: [
                        TextSpan(
                          text: '${m.sender}: ',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextSpan(
                          text: m.text,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),

        // Send test message row
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatCtrl,
                  style: const TextStyle(color: Colors.white),
                  onSubmitted: (v) {
                    _service.sendChat(v);
                    _chatCtrl.clear();
                  },
                  decoration: InputDecoration(
                    hintText: 'Send a test message...',
                    hintStyle: TextStyle(color: Colors.grey[500]),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.black,
                ),
                icon: const Icon(Icons.send_rounded),
                onPressed: () {
                  _service.sendChat(_chatCtrl.text);
                  _chatCtrl.clear();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WtpMultiplayerSetupDialog extends StatefulWidget {
  const _WtpMultiplayerSetupDialog();

  @override
  State<_WtpMultiplayerSetupDialog> createState() =>
      _WtpMultiplayerSetupDialogState();
}

class _WtpMultiplayerSetupDialogState extends State<_WtpMultiplayerSetupDialog> {
  WtpMode _mode = WtpMode.firstGuess;
  final TextEditingController _valueCtrl = TextEditingController(text: '10');

  @override
  void dispose() {
    _valueCtrl.dispose();
    super.dispose();
  }

  void _start() {
    final parsed = int.tryParse(_valueCtrl.text.trim()) ??
        (_mode == WtpMode.timeAttack ? 60 : 10);
    Navigator.pop(context, {
      'mode': _mode.name,
      'durationSeconds': _mode == WtpMode.timeAttack ? parsed.clamp(10, 600) : 60,
      'totalRounds': _mode == WtpMode.firstGuess ? parsed.clamp(1, 50) : 10,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Who's That Pokémon?",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('First Guess')),
                      selected: _mode == WtpMode.firstGuess,
                      selectedColor: Colors.purpleAccent,
                      backgroundColor: AppColors.background,
                      labelStyle: TextStyle(
                        color: _mode == WtpMode.firstGuess
                            ? Colors.black
                            : Colors.white70,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) {
                        setState(() {
                          _mode = WtpMode.firstGuess;
                          _valueCtrl.text = '10';
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Time Attack')),
                      selected: _mode == WtpMode.timeAttack,
                      selectedColor: Colors.purpleAccent,
                      backgroundColor: AppColors.background,
                      labelStyle: TextStyle(
                        color: _mode == WtpMode.timeAttack
                            ? Colors.black
                            : Colors.white70,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) {
                        setState(() {
                          _mode = WtpMode.timeAttack;
                          _valueCtrl.text = '60';
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                _mode == WtpMode.firstGuess
                    ? 'Number of rounds (10s each, ping-fair timer)'
                    : 'Duration in seconds (same sequence for everyone)',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _valueCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(color: Colors.white, fontSize: 16),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purpleAccent,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                    onPressed: _start,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text(
                      'Start Game',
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
}

class _TrumpCardsSetupDialog extends StatefulWidget {
  final int initialPlayers;
  final int totalOfficialPokemon;

  const _TrumpCardsSetupDialog({
    required this.initialPlayers,
    required this.totalOfficialPokemon,
  });

  @override
  State<_TrumpCardsSetupDialog> createState() => _TrumpCardsSetupDialogState();
}

class _TrumpCardsSetupDialogState extends State<_TrumpCardsSetupDialog> {
  late final TextEditingController _playersCtrl;
  final TextEditingController _cardsCtrl = TextEditingController();
  String? _playersError;
  String? _cardsError;

  int get _parsedPlayers => int.tryParse(_playersCtrl.text.trim()) ?? 0;

  int get _maxCards {
    final p = _parsedPlayers;
    if (p <= 0) return widget.totalOfficialPokemon;
    return widget.totalOfficialPokemon ~/ p; // floor division
  }

  @override
  void initState() {
    super.initState();
    _playersCtrl = TextEditingController(text: '${widget.initialPlayers}');
  }

  @override
  void dispose() {
    _playersCtrl.dispose();
    _cardsCtrl.dispose();
    super.dispose();
  }

  void _validateAndStart() {
    final p = int.tryParse(_playersCtrl.text.trim());
    final maxP = widget.initialPlayers;
    String? pErr;
    if (p == null || p < 2) {
      pErr = 'Enter at least 2 players';
    } else if (p > maxP) {
      pErr = 'Only $maxP players are in the lobby';
    }

    final maxC = (p != null && p >= 2) ? (widget.totalOfficialPokemon ~/ p) : 0;
    final c = int.tryParse(_cardsCtrl.text.trim());
    String? cErr;
    if (c == null || c < 1) {
      cErr = 'Enter at least 1 card per player';
    } else if (maxC > 0 && c > maxC) {
      cErr = 'Maximum is $maxC cards per player';
    }

    if (pErr != null || cErr != null) {
      setState(() {
        _playersError = pErr;
        _cardsError = cErr;
      });
      return;
    }

    Navigator.pop(context, {'players': p!, 'cards': c!});
  }

  @override
  Widget build(BuildContext context) {
    final maxCardsHint = _parsedPlayers >= 2
        ? 'Max: $_maxCards cards per player'
        : 'Enter number of players first';

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Trump Cards Setup',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Number of users',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _playersCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(color: Colors.white, fontSize: 16),
                onChanged: (_) => setState(() {
                  _playersError = null;
                  _cardsError = null;
                }),
                decoration: InputDecoration(
                  hintText: '2 to ${widget.initialPlayers}',
                  hintStyle: TextStyle(color: Colors.grey[600]),
                  errorText: _playersError,
                  prefixIcon: const Icon(
                    Icons.groups_rounded,
                    color: Color(0xFFE5C97B),
                  ),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Cards per user',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _cardsCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(color: Colors.white, fontSize: 16),
                onChanged: (_) => setState(() => _cardsError = null),
                decoration: InputDecoration(
                  hintText: maxCardsHint,
                  hintStyle: TextStyle(color: Colors.grey[500]),
                  errorText: _cardsError,
                  prefixIcon: const Icon(
                    Icons.style_rounded,
                    color: Color(0xFFE5C97B),
                  ),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE5C97B),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                    onPressed: _validateAndStart,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text(
                      'Deal Cards',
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
}
