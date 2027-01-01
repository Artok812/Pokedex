import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/app_colors.dart';
import 'atlas_game_screen.dart';
import 'stat_draft_game_screen.dart';
import 'whos_that_pokemon_screen.dart';
import 'local_lobby_screen.dart';
import 'home_screen.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  void _openWtpSoloSetup(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const _WtpSoloSetupDialog(),
    );
  }

  void _openAtlasSetup(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const _GameSetupDialog(
        title: 'Pokémon Atlas',
        minPlayers: 2,
        accentColor: AppColors.primary,
        isAtlas: true,
      ),
    );
  }

  void _openStatDraftSetup(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const _GameSetupDialog(
        title: 'Stat Draft',
        minPlayers: 1,
        accentColor: Color(0xFFFFD600),
        isAtlas: false,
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
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white, size: 28),
          onPressed: () => HomeScreen.scaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text('Games'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Local Multiplayer Lobby (top of list)
          _GameCard(
            title: 'Local Multiplayer Lobby',
            description:
                'Host or join a room over Wi-Fi or mobile hotspot (no internet required). Launch Atlas or Stat Draft right from the lobby.',
            icon: Icons.wifi_tethering_rounded,
            accentColor: Colors.greenAccent,
            trailingIcon: Icons.chevron_right_rounded,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                settings: const RouteSettings(name: 'local_lobby'),
                builder: (_) => const LocalLobbyScreen(),
              ),
            ),
          ),
          const SizedBox(height: 14),
          // 2. Pokémon Atlas
          _GameCard(
            title: 'Pokémon Atlas',
            description:
                'Chain official Pokémon by their last and first letters. Play with 2 or more players.',
            icon: Icons.link_rounded,
            accentColor: AppColors.primary,
            trailingIcon: Icons.play_arrow_rounded,
            onTap: () => _openAtlasSetup(context),
          ),
          const SizedBox(height: 14),
          // 3. Stat Draft
          _GameCard(
            title: 'Stat Draft',
            description:
                'Pick 1 hidden stat from each of 6 random Pokémon. Get as close to your max possible BST as you can!',
            icon: Icons.bar_chart_rounded,
            accentColor: const Color(0xFFFFD600),
            trailingIcon: Icons.play_arrow_rounded,
            onTap: () => _openStatDraftSetup(context),
          ),
          const SizedBox(height: 14),
          // 4. Who's That Pokémon? (Solo)
          _GameCard(
            title: "Who's That Pokémon?",
            description:
                'Guess official Pokémon from their silhouettes with instant auto-accept! Time Attack or 10s Endless.',
            icon: Icons.help_outline_rounded,
            accentColor: Colors.purpleAccent,
            trailingIcon: Icons.play_arrow_rounded,
            onTap: () => _openWtpSoloSetup(context),
          ),
        ],
      ),
    );
  }
}

class _WtpSoloSetupDialog extends StatefulWidget {
  const _WtpSoloSetupDialog();

  @override
  State<_WtpSoloSetupDialog> createState() => _WtpSoloSetupDialogState();
}

class _WtpSoloSetupDialogState extends State<_WtpSoloSetupDialog> {
  WtpMode _mode = WtpMode.timeAttack;
  final TextEditingController _secondsCtrl = TextEditingController(text: '60');

  @override
  void dispose() {
    _secondsCtrl.dispose();
    super.dispose();
  }

  void _start() {
    final secs = int.tryParse(_secondsCtrl.text.trim()) ?? 60;
    final clampedSecs = secs < 10 ? 10 : secs;
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WhosThatPokemonScreen(
          mode: _mode,
          durationSeconds: clampedSecs,
        ),
      ),
    );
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
                      onSelected: (_) =>
                          setState(() => _mode = WtpMode.timeAttack),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Endless (10s)')),
                      selected: _mode == WtpMode.endless,
                      selectedColor: Colors.purpleAccent,
                      backgroundColor: AppColors.background,
                      labelStyle: TextStyle(
                        color: _mode == WtpMode.endless
                            ? Colors.black
                            : Colors.white70,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => setState(() => _mode = WtpMode.endless),
                    ),
                  ),
                ],
              ),
              if (_mode == WtpMode.timeAttack) ...[
                const SizedBox(height: 14),
                const Text(
                  'Duration (seconds)',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _secondsCtrl,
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
              ] else ...[
                const SizedBox(height: 12),
                Text(
                  'You get 10 seconds per silhouette. Guess as many in a row as you can!',
                  style: TextStyle(color: Colors.grey[400], fontSize: 12),
                ),
              ],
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
                      'Start',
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

class _GameCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color accentColor;
  final IconData trailingIcon;
  final VoidCallback onTap;

  const _GameCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.trailingIcon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.surface,
            Color.lerp(AppColors.surface, accentColor, 0.1)!,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey[850]!, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Icon(icon, color: accentColor, size: 30),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(trailingIcon, color: accentColor, size: 30),
            ],
          ),
        ),
      ),
    );
  }
}

class _GameSetupDialog extends StatefulWidget {
  final String title;
  final int minPlayers;
  final Color accentColor;
  final bool isAtlas;

  const _GameSetupDialog({
    required this.title,
    required this.minPlayers,
    required this.accentColor,
    required this.isAtlas,
  });

  @override
  State<_GameSetupDialog> createState() => _GameSetupDialogState();
}

class _GameSetupDialogState extends State<_GameSetupDialog> {
  late int _playerCount;
  late final TextEditingController _countCtrl;
  final List<TextEditingController> _nameControllers = [];
  String? _countError;

  @override
  void initState() {
    super.initState();
    _playerCount = widget.minPlayers;
    _countCtrl = TextEditingController(text: '$_playerCount');
    _syncNameControllers(_playerCount);
  }

  @override
  void dispose() {
    _countCtrl.dispose();
    for (final c in _nameControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncNameControllers(int count) {
    while (_nameControllers.length < count) {
      _nameControllers.add(TextEditingController());
    }
  }

  void _onCountChanged(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed < widget.minPlayers) {
      setState(() {
        _countError = 'Enter at least ${widget.minPlayers} players';
      });
      return;
    }
    setState(() {
      _countError = null;
      _playerCount = parsed;
      _syncNameControllers(parsed);
    });
  }

  void _startGame() {
    final parsed = int.tryParse(_countCtrl.text.trim());
    if (parsed == null || parsed < widget.minPlayers) {
      setState(() {
        _countError = 'Enter at least ${widget.minPlayers} players';
      });
      return;
    }

    final names = parsed == 1
        ? <String>['Player 1']
        : List.generate(parsed, (i) {
            final typed = i < _nameControllers.length
                ? _nameControllers[i].text.trim()
                : '';
            return typed.isEmpty ? 'Player ${i + 1}' : typed;
          });

    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => widget.isAtlas
            ? AtlasGameScreen(playerNames: names)
            : StatDraftGameScreen(playerNames: names),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showNames = _playerCount > 1;

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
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
                'Number of players',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _countCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                onChanged: _onCountChanged,
                decoration: InputDecoration(
                  hintText: 'Minimum ${widget.minPlayers}',
                  hintStyle: TextStyle(color: Colors.grey[600]),
                  errorText: _countError,
                  prefixIcon: Icon(
                    Icons.groups_rounded,
                    color: widget.accentColor,
                  ),
                  filled: true,
                  fillColor: AppColors.background,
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
              if (showNames) ...[
                const SizedBox(height: 16),
                const Text(
                  'Player Names',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _playerCount,
                    itemBuilder: (context, i) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TextField(
                          controller: _nameControllers[i],
                          style: const TextStyle(color: Colors.white),
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            hintText: 'Player ${i + 1}',
                            hintStyle: TextStyle(color: Colors.grey[600]),
                            prefixIcon: Icon(
                              Icons.person_outline_rounded,
                              color: Colors.grey[500],
                              size: 20,
                            ),
                            filled: true,
                            fillColor: AppColors.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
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
                      backgroundColor: widget.accentColor,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                    onPressed: _countError == null ? _startGame : null,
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
