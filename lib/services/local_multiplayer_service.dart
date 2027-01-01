import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

enum LocalLobbyRole { idle, hosting, connecting, joined }

class LobbyPlayer {
  final String id;
  final String name;
  final bool isHost;
  final String? inGame; // null = in lobby, 'atlas', 'stat_draft'
  final String dataVersion;

  const LobbyPlayer({
    required this.id,
    required this.name,
    required this.isHost,
    this.inGame,
    this.dataVersion = '',
  });

  LobbyPlayer copyWith({
    String? id,
    String? name,
    bool? isHost,
    String? inGame,
    bool clearInGame = false,
    String? dataVersion,
  }) =>
      LobbyPlayer(
        id: id ?? this.id,
        name: name ?? this.name,
        isHost: isHost ?? this.isHost,
        inGame: clearInGame ? null : (inGame ?? this.inGame),
        dataVersion: dataVersion ?? this.dataVersion,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isHost': isHost,
        'inGame': inGame,
        'dataVersion': dataVersion,
      };

  factory LobbyPlayer.fromJson(Map<String, dynamic> json) => LobbyPlayer(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? 'Player',
        isHost: json['isHost'] as bool? ?? false,
        inGame: json['inGame'] as String?,
        dataVersion: json['dataVersion'] as String? ?? '',
      );
}

class DiscoveredLobby {
  final String hostName;
  final String ip;
  final int port;
  final int playerCount;
  final String? activeGame;
  final DateTime lastSeen;

  const DiscoveredLobby({
    required this.hostName,
    required this.ip,
    required this.port,
    required this.playerCount,
    this.activeGame,
    required this.lastSeen,
  });

  String get address => '$ip:$port';
}

class LobbyMessage {
  final String sender;
  final String text;
  final DateTime timestamp;
  final bool isSystem;

  const LobbyMessage({
    required this.sender,
    required this.text,
    required this.timestamp,
    this.isSystem = false,
  });
}

/// Host-authoritative LAN multiplayer service over Wi-Fi or mobile hotspot.
/// Includes heartbeat keepalive so killed apps/dropped connections are detected promptly,
/// explicit leave notifications, in-game presence tracking, and active-game rejoin support.
class LocalMultiplayerService extends ChangeNotifier {
  static const int defaultPort = 8765;
  static const int discoveryPort = 8766;
  static const Duration _heartbeatInterval = Duration(seconds: 3);
  static const Duration _clientTimeout = Duration(seconds: 9);
  static const Duration _hostTimeout = Duration(seconds: 11);
  static const Duration _lobbyStaleAfter = Duration(seconds: 6);

  final String _localId = const Uuid().v4();
  final Map<String, WebSocket> _clientSockets = {};
  final Map<String, LobbyPlayer> _clientPlayers = {};
  final Map<String, DateTime> _clientLastSeen = {};
  final Map<String, DiscoveredLobby> _nearbyLobbies = {};

  HttpServer? _server;
  WebSocket? _hostSocket;
  StreamSubscription? _hostSub;
  Timer? _heartbeatTimer;
  DateTime? _hostLastSeen;

  RawDatagramSocket? _beaconSocket;
  Timer? _beaconTimer;
  RawDatagramSocket? _discoverySocket;
  Timer? _discoveryCleanupTimer;
  bool _isDiscovering = false;

  LocalLobbyRole _role = LocalLobbyRole.idle;
  String _localName = 'Player';
  String _localDataVersion = '';
  String? _localInGame;
  String? _activeGame;
  List<String> _activeGamePlayers = [];
  List<String> _localIps = [];
  int _port = defaultPort;
  String? _connectedAddress;
  String? _error;
  int? _lastPingMs;
  DateTime? _pingSentAt;

  List<LobbyPlayer> _players = [];
  final List<LobbyMessage> _messages = [];

  final StreamController<Map<String, dynamic>> _gameEventController =
      StreamController<Map<String, dynamic>>.broadcast();

  LocalLobbyRole get role => _role;
  String get localId => _localId;
  String get localName => _localName;
  String get localDataVersion => _localDataVersion;
  String? get hostDataVersion {
    final host = _players.where((p) => p.isHost).firstOrNull;
    return host?.dataVersion;
  }

  /// True when any two players in the lobby have different Pokémon datasets.
  bool get hasDataVersionMismatch {
    if (_players.length < 2) return false;
    final versions = _players.map((p) => p.dataVersion).toSet();
    return versions.length > 1;
  }

  /// Players whose dataset version differs from the host's.
  List<LobbyPlayer> get mismatchedPlayers {
    final target = hostDataVersion ?? '';
    return _players.where((p) => p.dataVersion != target).toList();
  }
  String? get activeGame => _activeGame;
  List<String> get activeGamePlayers => List.unmodifiable(_activeGamePlayers);
  List<String> get localIps => List.unmodifiable(_localIps);
  int get port => _port;
  String? get connectedAddress => _connectedAddress;
  String? get error => _error;
  int? get lastPingMs => _lastPingMs;
  List<LobbyPlayer> get players => List.unmodifiable(_players);
  List<LobbyMessage> get messages => List.unmodifiable(_messages);
  List<DiscoveredLobby> get nearbyLobbies =>
      _nearbyLobbies.values.toList()
        ..sort((a, b) => a.hostName.compareTo(b.hostName));
  bool get isDiscovering => _isDiscovering;
  Stream<Map<String, dynamic>> get gameEvents => _gameEventController.stream;

  bool get isHosting => _role == LocalLobbyRole.hosting;
  bool get isJoined => _role == LocalLobbyRole.joined;
  bool get isInLobby => isHosting || isJoined;

  String get primaryAddress {
    if (_localIps.isEmpty) return '127.0.0.1:$_port';
    return '${_localIps.first}:$_port';
  }

  Future<List<String>> _detectLocalIps() async {
    if (kIsWeb) return [];
    final unique = <String>{};
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (!addr.isLoopback && ip.isNotEmpty) {
            unique.add(ip);
          }
        }
      }
      final results = unique.toList();
      int score(String ip) {
        if (ip.startsWith('192.168.43.') || ip.startsWith('192.168.137.')) {
          return 0;
        }
        if (ip.startsWith('192.168.')) return 1;
        if (ip.startsWith('10.')) return 2;
        if (ip.startsWith('172.')) return 3;
        return 4;
      }

      results.sort((a, b) => score(a).compareTo(score(b)));
      return results;
    } catch (_) {}
    return unique.toList();
  }

  void _addSystemMessage(String text) {
    _messages.add(
      LobbyMessage(
        sender: 'System',
        text: text,
        timestamp: DateTime.now(),
        isSystem: true,
      ),
    );
  }

  Future<void> _startBeacon() async {
    if (kIsWeb) return;
    _stopBeacon();
    try {
      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      _beaconSocket = socket;

      void sendOnce() {
        if (!isHosting || _beaconSocket == null) return;
        final payload = utf8.encode(jsonEncode({
          'app': 'infer_lobby',
          'host': _localName,
          'port': _port,
          'players': _players.length,
          'activeGame': _activeGame,
        }));
        final targets = <String>{'255.255.255.255'};
        for (final ip in _localIps) {
          final parts = ip.split('.');
          if (parts.length == 4) {
            targets.add('${parts[0]}.${parts[1]}.${parts[2]}.255');
          }
        }
        for (final target in targets) {
          try {
            _beaconSocket!.send(payload, InternetAddress(target), discoveryPort);
          } catch (_) {}
        }
      }

      sendOnce();
      _beaconTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => sendOnce(),
      );
    } catch (_) {}
  }

  void _stopBeacon() {
    _beaconTimer?.cancel();
    _beaconTimer = null;
    try {
      _beaconSocket?.close();
    } catch (_) {}
    _beaconSocket = null;
  }

  Future<void> startDiscovery() async {
    if (kIsWeb || _isDiscovering) return;
    stopDiscovery(notify: false);
    _nearbyLobbies.clear();

    try {
      final socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        discoveryPort,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;
      _discoverySocket = socket;
      _isDiscovering = true;

      socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket.receive();
        if (datagram == null) return;
        try {
          final decoded =
              jsonDecode(utf8.decode(datagram.data)) as Map<String, dynamic>;
          if (decoded['app'] != 'infer_lobby') return;
          final ip = datagram.address.address;
          final port = (decoded['port'] as num?)?.toInt() ?? defaultPort;
          final key = '$ip:$port';
          _nearbyLobbies[key] = DiscoveredLobby(
            hostName: decoded['host'] as String? ?? 'Lobby',
            ip: ip,
            port: port,
            playerCount: (decoded['players'] as num?)?.toInt() ?? 1,
            activeGame: decoded['activeGame'] as String?,
            lastSeen: DateTime.now(),
          );
          notifyListeners();
        } catch (_) {}
      });

      _discoveryCleanupTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) {
          final now = DateTime.now();
          final stale = _nearbyLobbies.entries
              .where((e) => now.difference(e.value.lastSeen) > _lobbyStaleAfter)
              .map((e) => e.key)
              .toList();
          if (stale.isNotEmpty) {
            for (final k in stale) {
              _nearbyLobbies.remove(k);
            }
            notifyListeners();
          }
        },
      );

      notifyListeners();
    } catch (_) {
      _isDiscovering = false;
    }
  }

  void stopDiscovery({bool notify = true}) {
    _discoveryCleanupTimer?.cancel();
    _discoveryCleanupTimer = null;
    try {
      _discoverySocket?.close();
    } catch (_) {}
    _discoverySocket = null;
    _isDiscovering = false;
    if (notify) {
      notifyListeners();
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      final now = DateTime.now();
      if (isHosting) {
        final staleKeys = <String>[];
        for (final entry in _clientSockets.entries.toList()) {
          final lastSeen = _clientLastSeen[entry.key] ?? now;
          if (now.difference(lastSeen) > _clientTimeout) {
            staleKeys.add(entry.key);
          } else {
            _sendToSocket(entry.value, {'type': 'heartbeat'});
          }
        }
        for (final key in staleKeys) {
          try {
            _clientSockets[key]?.close();
          } catch (_) {}
          _handleClientDisconnect(key, reason: 'lost connection');
        }
      } else if (isJoined && _hostSocket != null) {
        final lastSeen = _hostLastSeen ?? now;
        if (now.difference(lastSeen) > _hostTimeout) {
          _addSystemMessage('Lost connection to host.');
          _error = 'Lost connection to host.';
          _cleanupClientOnly();
          _role = LocalLobbyRole.idle;
          notifyListeners();
        }
      }
    });
  }

  Future<void> hostLobby(String hostName, {String dataVersion = ''}) async {
    if (kIsWeb) {
      _error = 'Hosting a local lobby is not supported on Web.';
      notifyListeners();
      return;
    }

    final trimmedName = hostName.trim();
    if (trimmedName.isEmpty) {
      _error = 'Please enter your name to host a lobby.';
      notifyListeners();
      return;
    }

    await disconnect(notify: false);
    stopDiscovery(notify: false);
    _localName = trimmedName;
    _localDataVersion = dataVersion;
    _localInGame = null;
    _activeGame = null;
    _activeGamePlayers = [];
    _error = null;
    _lastPingMs = null;
    _messages.clear();

    HttpServer? server;
    int chosenPort = defaultPort;
    for (int i = 0; i < 10; i++) {
      try {
        server = await HttpServer.bind(
          InternetAddress.anyIPv4,
          defaultPort + i,
          shared: false,
        );
        chosenPort = defaultPort + i;
        break;
      } catch (_) {}
    }

    if (server == null) {
      _error =
          'Could not start local server on ports $defaultPort–${defaultPort + 9}.';
      _role = LocalLobbyRole.idle;
      notifyListeners();
      return;
    }

    _server = server;
    _port = chosenPort;
    _localIps = await _detectLocalIps();
    _connectedAddress = primaryAddress;
    _role = LocalLobbyRole.hosting;

    _clientSockets.clear();
    _clientPlayers.clear();
    _clientLastSeen.clear();
    _rebuildHostPlayerList();

    _addSystemMessage(
      'Lobby started! Share $primaryAddress with friends on the same Wi-Fi or hotspot.',
    );

    server.listen(
      _handleIncomingHttpRequest,
      onError: (Object err) {
        _error = 'Server error: $err';
        notifyListeners();
      },
    );

    _startHeartbeat();
    await _startBeacon();
    notifyListeners();
  }

  Future<void> _handleIncomingHttpRequest(HttpRequest request) async {
    if (request.uri.path != '/ws' &&
        !WebSocketTransformer.isUpgradeRequest(request)) {
      request.response
        ..statusCode = HttpStatus.ok
        ..write('Infer Local Multiplayer Lobby')
        ..close();
      return;
    }

    if (!WebSocketTransformer.isUpgradeRequest(request)) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..write('WebSocket upgrade required')
        ..close();
      return;
    }

    try {
      final socket = await WebSocketTransformer.upgrade(request);
      final socketKey = const Uuid().v4();
      _clientSockets[socketKey] = socket;
      _clientLastSeen[socketKey] = DateTime.now();

      socket.listen(
        (raw) => _handleClientMessage(socketKey, socket, raw),
        onDone: () => _handleClientDisconnect(socketKey),
        onError: (_) => _handleClientDisconnect(socketKey, reason: 'disconnected'),
      );
    } catch (_) {
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {}
    }
  }

  void _handleClientMessage(String socketKey, WebSocket socket, dynamic raw) {
    _clientLastSeen[socketKey] = DateTime.now();

    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(raw as String) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    final type = msg['type'] as String? ?? '';
    switch (type) {
      case 'heartbeat_ack':
        // Already updated _clientLastSeen above.
        break;

      case 'join':
        final requestedName = (msg['name'] as String? ?? '').trim();
        final requestedId = msg['id'] as String? ?? socketKey;
        final requestedDataVersion = msg['dataVersion'] as String? ?? '';
        if (requestedName.isEmpty) {
          _sendToSocket(socket, {
            'type': 'error',
            'message': 'Please enter a name to join.',
          });
          socket.close();
          return;
        }
        // If the same device/session reconnects quickly before heartbeat timeout,
        // replace its stale socket instead of blocking it as a duplicate name.
        final staleEntry = _clientPlayers.entries.where((e) =>
            e.value.id == requestedId ||
            (_activeGame != null &&
                e.value.name.trim().toLowerCase() ==
                    requestedName.toLowerCase() &&
                DateTime.now().difference(_clientLastSeen[e.key] ?? DateTime.now()) >
                    const Duration(seconds: 4)));
        if (staleEntry.isNotEmpty) {
          for (final old in staleEntry.toList()) {
            try {
              _clientSockets[old.key]?.close();
            } catch (_) {}
            _clientSockets.remove(old.key);
            _clientLastSeen.remove(old.key);
            _clientPlayers.remove(old.key);
          }
          _rebuildHostPlayerList();
        }
        final nameTaken = _players.any(
          (p) => p.name.trim().toLowerCase() == requestedName.toLowerCase(),
        );
        if (nameTaken) {
          _sendToSocket(socket, {
            'type': 'error',
            'message':
                'The name "$requestedName" is already taken in this lobby. Please pick another name.',
          });
          socket.close();
          return;
        }
        final player = LobbyPlayer(
          id: requestedId,
          name: requestedName,
          isHost: false,
          inGame: null,
          dataVersion: requestedDataVersion,
        );
        _clientPlayers[socketKey] = player;
        _rebuildHostPlayerList();
        final isRejoin = _activeGame != null &&
            _activeGamePlayers.any(
              (n) => n.trim().toLowerCase() == requestedName.toLowerCase(),
            );
        _addSystemMessage(
          isRejoin
              ? '${player.name} rejoined the lobby.'
              : '${player.name} joined the lobby.',
        );
        _broadcastLobbyState();
        _broadcastJson({
          'type': 'system',
          'text': isRejoin
              ? '${player.name} rejoined the lobby.'
              : '${player.name} joined the lobby.',
        });
        if (isRejoin && _activeGame != null) {
          final rejoinEvent = {
            'event': 'start_game',
            'game': _activeGame,
            'players': _activeGamePlayers,
            'rejoin': true,
          };
          _sendToSocket(socket, {'type': 'game_event', 'payload': rejoinEvent});
          _gameEventController.add({
            'event': 'player_rejoined',
            'name': player.name,
            'id': player.id,
          });
        }
        notifyListeners();
        break;

      case 'leave_lobby':
        try {
          socket.close();
        } catch (_) {}
        _handleClientDisconnect(socketKey, reason: 'left the lobby');
        break;

      case 'presence':
        final existing = _clientPlayers[socketKey];
        if (existing != null) {
          final newGame = msg['inGame'] as String?;
          final prevGame = existing.inGame;
          _clientPlayers[socketKey] = existing.copyWith(
            inGame: newGame,
            clearInGame: newGame == null,
          );
          _rebuildHostPlayerList();
          _broadcastLobbyState();
          if (prevGame != null && newGame == null) {
            _addSystemMessage('${existing.name} left the game.');
            _broadcastJson({
              'type': 'system',
              'text': '${existing.name} left the game.',
            });
            _gameEventController.add({
              'event': 'player_left_game',
              'name': existing.name,
              'game': prevGame,
            });
          }
          notifyListeners();
        }
        break;

      case 'chat':
        final sender = _clientPlayers[socketKey]?.name ??
            (msg['sender'] as String? ?? 'Player');
        final text = (msg['text'] as String? ?? '').trim();
        if (text.isEmpty) return;
        _messages.add(
          LobbyMessage(sender: sender, text: text, timestamp: DateTime.now()),
        );
        _broadcastJson({'type': 'chat', 'sender': sender, 'text': text});
        notifyListeners();
        break;

      case 'ping':
        _sendToSocket(socket, {'type': 'pong', 'ts': msg['ts']});
        break;

      case 'game_event':
        final payload = msg['payload'];
        if (payload is Map<String, dynamic>) {
          _gameEventController.add(payload);
          _broadcastJson({'type': 'game_event', 'payload': payload});
        }
        break;
    }
  }

  void _handleClientDisconnect(String socketKey, {String reason = 'left the lobby'}) {
    _clientSockets.remove(socketKey);
    _clientLastSeen.remove(socketKey);
    final removed = _clientPlayers.remove(socketKey);
    if (removed != null) {
      _rebuildHostPlayerList();
      final text = '${removed.name} $reason.';
      _addSystemMessage(text);
      _broadcastLobbyState();
      _broadcastJson({'type': 'system', 'text': text});
      _gameEventController.add({
        'event': 'player_disconnected',
        'name': removed.name,
        'inGame': removed.inGame,
        'reason': reason,
      });
      notifyListeners();
    }
  }

  void _rebuildHostPlayerList() {
    _players = [
      LobbyPlayer(
        id: _localId,
        name: _localName,
        isHost: true,
        inGame: _localInGame,
        dataVersion: _localDataVersion,
      ),
      ..._clientPlayers.values,
    ];
  }

  void _broadcastLobbyState() {
    _broadcastJson({
      'type': 'lobby_state',
      'players': _players.map((p) => p.toJson()).toList(),
      'activeGame': _activeGame,
      'activeGamePlayers': _activeGamePlayers,
    });
  }

  void _sendToSocket(WebSocket socket, Map<String, dynamic> data) {
    try {
      socket.add(jsonEncode(data));
    } catch (_) {}
  }

  void _broadcastJson(Map<String, dynamic> data) {
    final encoded = jsonEncode(data);
    for (final socket in _clientSockets.values.toList()) {
      try {
        socket.add(encoded);
      } catch (_) {}
    }
  }

  void setActiveGame(String? game, {List<String> playerNames = const []}) {
    if (!isHosting) return;
    _activeGame = game;
    _activeGamePlayers = game == null ? [] : List<String>.from(playerNames);
    _broadcastLobbyState();
    notifyListeners();
  }

  void setLocalInGame(String? game) {
    if (_localInGame == game) return;
    _localInGame = game;
    if (isHosting) {
      _rebuildHostPlayerList();
      _broadcastLobbyState();
      if (game == null && _activeGame != null) {
        _addSystemMessage('$_localName left the game.');
        _broadcastJson({
          'type': 'system',
          'text': '$_localName left the game.',
        });
        _gameEventController.add({
          'event': 'player_left_game',
          'name': _localName,
          'game': _activeGame,
        });
      }
      notifyListeners();
    } else if (isJoined && _hostSocket != null) {
      _sendToSocket(_hostSocket!, {'type': 'presence', 'inGame': game});
    }
  }

  Future<void> joinLobby(
    String rawAddress,
    String playerName, {
    String dataVersion = '',
  }) async {
    if (kIsWeb) {
      _error = 'Joining a raw LAN socket is not supported on Web.';
      notifyListeners();
      return;
    }

    final trimmed = rawAddress.trim();
    final trimmedName = playerName.trim();
    if (trimmedName.isEmpty) {
      _error = 'Please enter your name to join a lobby.';
      notifyListeners();
      return;
    }
    if (trimmed.isEmpty) {
      _error = 'Enter the host IP address.';
      notifyListeners();
      return;
    }

    await disconnect(notify: false);
    stopDiscovery(notify: false);
    _localName = trimmedName;
    _localDataVersion = dataVersion;
    _localInGame = null;
    _error = null;
    _lastPingMs = null;
    _messages.clear();
    _role = LocalLobbyRole.connecting;
    notifyListeners();

    String url;
    if (trimmed.startsWith('ws://') || trimmed.startsWith('wss://')) {
      url = trimmed;
    } else if (RegExp(r'^\d{1,3}$').hasMatch(trimmed)) {
      // Short room code: just the last IP octet on the same subnet (e.g. "1" -> "192.168.43.1").
      final myIps = await _detectLocalIps();
      String? resolvedIp;
      for (final ip in myIps) {
        final parts = ip.split('.');
        if (parts.length == 4) {
          resolvedIp = '${parts[0]}.${parts[1]}.${parts[2]}.$trimmed';
          break;
        }
      }
      if (resolvedIp == null) {
        _error = 'Could not detect your local network. Enter the full IP address.';
        _role = LocalLobbyRole.idle;
        notifyListeners();
        return;
      }
      url = 'ws://$resolvedIp:$defaultPort/ws';
    } else if (trimmed.contains(':')) {
      url = 'ws://$trimmed/ws';
    } else {
      url = 'ws://$trimmed:$defaultPort/ws';
    }

    try {
      final socket = await WebSocket.connect(url).timeout(
        const Duration(seconds: 6),
      );
      _hostSocket = socket;
      _hostLastSeen = DateTime.now();
      _connectedAddress = url.replaceFirst('ws://', '').replaceFirst('/ws', '');
      _role = LocalLobbyRole.joined;

      _hostSub = socket.listen(
        _handleHostMessage,
        onDone: () {
          if (_role != LocalLobbyRole.idle) {
            _addSystemMessage('Disconnected from host.');
            _cleanupClientOnly();
            _role = LocalLobbyRole.idle;
            notifyListeners();
          }
        },
        onError: (Object err) {
          _error = 'Connection error: $err';
          _cleanupClientOnly();
          _role = LocalLobbyRole.idle;
          notifyListeners();
        },
      );

      _sendToSocket(socket, {
        'type': 'join',
        'id': _localId,
        'name': _localName,
        'dataVersion': _localDataVersion,
      });
      _addSystemMessage('Connected to $_connectedAddress.');
      _startHeartbeat();
      notifyListeners();
    } catch (e) {
      _error =
          'Could not connect to $trimmed. Make sure both devices are on the same Wi-Fi or hotspot.';
      _role = LocalLobbyRole.idle;
      notifyListeners();
    }
  }

  void _handleHostMessage(dynamic raw) {
    _hostLastSeen = DateTime.now();

    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(raw as String) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    final type = msg['type'] as String? ?? '';
    switch (type) {
      case 'heartbeat':
        if (_hostSocket != null) {
          _sendToSocket(_hostSocket!, {'type': 'heartbeat_ack'});
        }
        break;

      case 'lobby_state':
        final rawPlayers = msg['players'];
        if (rawPlayers is List) {
          _players = rawPlayers
              .whereType<Map<String, dynamic>>()
              .map(LobbyPlayer.fromJson)
              .toList();
        }
        _activeGame = msg['activeGame'] as String?;
        final rawActivePlayers = msg['activeGamePlayers'];
        _activeGamePlayers = rawActivePlayers is List
            ? rawActivePlayers.map((e) => e.toString()).toList()
            : [];
        notifyListeners();
        break;

      case 'chat':
        _messages.add(
          LobbyMessage(
            sender: msg['sender'] as String? ?? 'Player',
            text: msg['text'] as String? ?? '',
            timestamp: DateTime.now(),
          ),
        );
        notifyListeners();
        break;

      case 'system':
        _addSystemMessage(msg['text'] as String? ?? '');
        notifyListeners();
        break;

      case 'pong':
        if (_pingSentAt != null) {
          _lastPingMs = DateTime.now().difference(_pingSentAt!).inMilliseconds;
          _pingSentAt = null;
          notifyListeners();
        }
        break;

      case 'error':
        _error = msg['message'] as String? ?? 'Connection refused.';
        if (_players.isEmpty) {
          _cleanupClientOnly();
          _role = LocalLobbyRole.idle;
        }
        notifyListeners();
        break;

      case 'game_event':
        final payload = msg['payload'];
        if (payload is Map<String, dynamic>) {
          _gameEventController.add(payload);
        }
        break;
    }
  }

  void sendChat(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || !isInLobby) return;

    if (isHosting) {
      _messages.add(
        LobbyMessage(
          sender: _localName,
          text: trimmed,
          timestamp: DateTime.now(),
        ),
      );
      _broadcastJson({'type': 'chat', 'sender': _localName, 'text': trimmed});
      notifyListeners();
    } else if (_hostSocket != null) {
      _sendToSocket(_hostSocket!, {
        'type': 'chat',
        'sender': _localName,
        'text': trimmed,
      });
    }
  }

  void sendPing() {
    if (isJoined && _hostSocket != null) {
      _pingSentAt = DateTime.now();
      _sendToSocket(_hostSocket!, {
        'type': 'ping',
        'ts': _pingSentAt!.millisecondsSinceEpoch,
      });
    } else if (isHosting) {
      _lastPingMs = 0;
      notifyListeners();
    }
  }

  void sendGameEvent(Map<String, dynamic> payload) {
    if (isHosting) {
      _gameEventController.add(payload);
      _broadcastJson({'type': 'game_event', 'payload': payload});
    } else if (isJoined && _hostSocket != null) {
      _sendToSocket(_hostSocket!, {'type': 'game_event', 'payload': payload});
    }
  }

  void _cleanupClientOnly() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _hostSub?.cancel();
    _hostSub = null;
    try {
      _hostSocket?.close();
    } catch (_) {}
    _hostSocket = null;
  }

  Future<void> disconnect({bool notify = true}) async {
    if (isJoined && _hostSocket != null) {
      try {
        _hostSocket!.add(jsonEncode({'type': 'leave_lobby'}));
      } catch (_) {}
    }
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _stopBeacon();
    _cleanupClientOnly();

    for (final s in _clientSockets.values.toList()) {
      try {
        await s.close();
      } catch (_) {}
    }
    _clientSockets.clear();
    _clientPlayers.clear();
    _clientLastSeen.clear();

    try {
      await _server?.close(force: true);
    } catch (_) {}
    _server = null;

    _role = LocalLobbyRole.idle;
    _players = [];
    _localInGame = null;
    _activeGame = null;
    _activeGamePlayers = [];
    _connectedAddress = null;
    _lastPingMs = null;
    if (notify) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    stopDiscovery(notify: false);
    disconnect(notify: false);
    _gameEventController.close();
    super.dispose();
  }
}
