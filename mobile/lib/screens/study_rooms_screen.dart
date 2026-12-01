
import 'dart:async';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/study_room_hub_service.dart';

class StudyRoomsScreen extends StatefulWidget {
  const StudyRoomsScreen({super.key});

  @override
  State<StudyRoomsScreen> createState() => _StudyRoomsScreenState();
}

class _StudyRoomsScreenState extends State<StudyRoomsScreen> {
  final ApiService _api = ApiService.instance;

  List<dynamic> _rooms = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    try {
      final rooms = await _api.studyRooms();

      if (!mounted) return;

      setState(() {
        _rooms = rooms;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = _api.errMsg(e, 'Impossible de charger les salons.');
      });
    }
  }

  Future<void> _createRoom() async {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    bool isPrivate = true;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, updateDialog) => AlertDialog(
          title: const Text('Créer un salon'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Nom du salon',
                    prefixIcon: Icon(Icons.groups),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  maxLength: 300,
                  decoration: const InputDecoration(
                    labelText: 'Description (optionnelle)',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Salon privé'),
                  subtitle: Text(
                    isPrivate
                        ? 'Accès avec un code'
                        : 'Visible par tous',
                  ),
                  value: isPrivate,
                  onChanged: (value) {
                    updateDialog(() => isPrivate = value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty) return;

                Navigator.pop(ctx, {
                  'name': nameController.text.trim(),
                  'description': descriptionController.text.trim(),
                  'isPrivate': isPrivate,
                });
              },
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );

    nameController.dispose();
    descriptionController.dispose();

    if (result == null) return;

    try {
      final room = await _api.createStudyRoom(
        name: result['name'] as String,
        description: result['description'] as String,
        isPrivate: result['isPrivate'] as bool,
      );

      await _loadRooms();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Salon créé ! Code : ${room['code'] ?? ''}',
          ),
          duration: const Duration(seconds: 6),
        ),
      );

      await _openRoom(room);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _api.errMsg(e, 'Impossible de créer le salon.'),
          ),
        ),
      );
    }
  }

  Future<void> _joinByCode() async {
    final controller = TextEditingController();

    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rejoindre un salon'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.characters,
          maxLength: 8,
          decoration: const InputDecoration(
            labelText: 'Code du salon',
            prefixIcon: Icon(Icons.key),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(
                  ctx,
                  controller.text.trim().toUpperCase(),
                );
              }
            },
            child: const Text('Rejoindre'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (code == null) return;

    try {
      final room = await _api.joinStudyRoom(code: code);

      if (!mounted) return;

      await _openRoom(room);
      await _loadRooms();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _api.errMsg(
              e,
              'Code invalide ou salon introuvable.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _openRoom(Map<String, dynamic> room) async {
    final id = room['id']?.toString();

    if (id == null || id.isEmpty) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudyRoomDetailScreen(
          roomId: id,
          roomName: room['name']?.toString() ?? 'Salon',
        ),
      ),
    );

    if (mounted) {
      await _loadRooms();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Salons d’étude'),
        actions: [
          IconButton(
            onPressed: _loadRooms,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadRooms,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.groups, size: 38),
                    const SizedBox(height: 10),
                    const Text(
                      'Étudions ensemble !',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Crée un salon, retrouve d’autres étudiants '
                          'et échange avec eux en direct.',
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _createRoom,
                        icon: const Icon(Icons.add),
                        label: const Text('Créer un salon'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _joinByCode,
                        icon: const Icon(Icons.key),
                        label: const Text('Rejoindre avec un code'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Salons publics',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Center(
                child: Column(
                  children: [
                    Text(_error!),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _loadRooms,
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              )
            else if (_rooms.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'Aucun salon public pour le moment.',
                      ),
                    ),
                  ),
                )
              else
                ..._rooms.map((room) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.menu_book),
                      ),
                      title: Text(
                        room['name']?.toString() ?? 'Salon',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        '${room['description'] ?? 'Salon d’étude'}\n'
                            '${room['memberCount'] ?? 0} participant(s)',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () async {
                        try {
                          final joined = await _api.joinStudyRoom(
                            roomId: room['id'].toString(),
                          );

                          if (!mounted) return;

                          await _openRoom(joined);
                        } catch (e) {
                          if (!mounted) return;

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                _api.errMsg(
                                  e,
                                  'Impossible de rejoindre.',
                                ),
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  );
                }),
          ],
        ),
      ),
    );
  }
}

// ==================================================
// DÉTAIL DU SALON : PARTICIPANTS ET CHAT SIGNALR
// ==================================================

class StudyRoomDetailScreen extends StatefulWidget {
  final String roomId;
  final String roomName;

  const StudyRoomDetailScreen({
    super.key,
    required this.roomId,
    required this.roomName,
  });

  @override
  State<StudyRoomDetailScreen> createState() =>
      _StudyRoomDetailScreenState();
}

class _StudyRoomDetailScreenState
    extends State<StudyRoomDetailScreen> {
  final ApiService _api = ApiService.instance;
  final StudyRoomHubService _hub = StudyRoomHubService();

  final TextEditingController _messageController =
  TextEditingController();

  final ScrollController _scrollController = ScrollController();

  Map<String, dynamic>? _room;
  List<dynamic> _messages = [];

  bool _loading = true;
  bool _connected = false;
  bool _sending = false;
  bool _leaving = false;

  int _myStatus = 0;

  String? _myUserId;
  String? _error;

  Timer? _membersRefreshTimer;

  @override
  void initState() {
    super.initState();
    _loadRoom();
  }

  @override
  void dispose() {
    _membersRefreshTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    _hub.disconnect();
    super.dispose();
  }

  // Charge le salon, les messages et le profil utilisateur.
  Future<void> _loadRoom() async {
    try {
      final results = await Future.wait<dynamic>([
        _api.studyRoom(widget.roomId),
        _api.studyRoomMessages(widget.roomId),
        _api.profile(),
      ]);

      final room = Map<String, dynamic>.from(
        results[0] as Map,
      );

      final messages = List<dynamic>.from(
        results[1] as List,
      );

      final profile = Map<String, dynamic>.from(
        results[2] as Map,
      );

      if (!mounted) return;

      _myUserId = profile['id']?.toString();

      final status = _findMyStatus(room);

      setState(() {
        _room = room;
        _messages = messages;
        _loading = false;
        _error = null;

        if (status != null) {
          _myStatus = status;
        }
      });

      await _connectHub();

      _membersRefreshTimer ??= Timer.periodic(
        const Duration(seconds: 10),
            (_) => _refreshMembers(),
      );

      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = _api.errMsg(
          e,
          'Impossible de charger le salon.',
        );
      });
    }
  }

  // Retrouve le statut de l'utilisateur connecté.
  int? _findMyStatus(Map<String, dynamic> room) {
    final members = room['members'] as List? ?? [];

    for (final member in members) {
      if (member is! Map) continue;

      if (member['userId']?.toString() == _myUserId) {
        final status = (member['status'] as num?)?.toInt();

        if (status == 0 || status == 1) {
          return status;
        }
      }
    }

    return null;
  }

  // Connexion au Hub SignalR.
  Future<void> _connectHub() async {
    try {
      _hub.onMessage((arguments) {
        if (!mounted || arguments == null || arguments.isEmpty) {
          return;
        }

        final raw = arguments.first;

        if (raw is! Map) return;

        final message = Map<String, dynamic>.from(raw);

        setState(() {
          _messages.add(message);
        });

        _scrollToBottom();
      });

      _hub.onMemberConnected((arguments) {
        if (!mounted) return;
        _refreshMembers();
      });

      _hub.onMemberStatusChanged((arguments) {
        if (!mounted || arguments == null || arguments.isEmpty) {
          return;
        }

        final raw = arguments.first;

        if (raw is! Map || _room == null) return;

        final update = Map<String, dynamic>.from(raw);

        final userId = update['userId']?.toString();

        if (userId == null) return;

        final currentMembers =
            _room!['members'] as List? ?? [];

        final updatedMembers = currentMembers.map((member) {
          final item = Map<String, dynamic>.from(
            member as Map,
          );

          if (item['userId']?.toString() == userId) {
            item['status'] = update['status'];
            item['totalStudySeconds'] =
            update['totalStudySeconds'];
            item['lastSeenAt'] = update['lastSeenAt'];
          }

          return item;
        }).toList();

        final status = (update['status'] as num?)?.toInt();

        setState(() {
          _room = {
            ..._room!,
            'members': updatedMembers,
          };

          if (userId == _myUserId &&
              (status == 0 || status == 1)) {
            _myStatus = status!;
          }
        });
      });

      await _hub.connect();

      await _hub.joinRoom(widget.roomId);

      // JoinRoom place le participant en mode étude.
      await _refreshMembers();

      if (!mounted) return;

      setState(() {
        _connected = true;
        _myStatus = 0;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _connected = false;
        _error = 'Chat indisponible : ${e.toString()}';
      });
    }
  }

  // Actualise les participants depuis le backend.
  Future<void> _refreshMembers() async {
    if (!mounted) return;

    try {
      final room = await _api.studyRoom(widget.roomId);

      if (!mounted) return;

      final status = _findMyStatus(room);

      setState(() {
        _room = room;

        if (status != null) {
          _myStatus = status;
        }
      });
    } catch (_) {}
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // Envoie un message dans le chat.
  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();

    if (content.isEmpty || _sending) return;

    if (!_connected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Chat non connecté. Réessaie.',
          ),
        ),
      );
      return;
    }

    setState(() => _sending = true);

    try {
      await _hub.sendMessage(
        widget.roomId,
        content,
      );

      _messageController.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _api.errMsg(
                e,
                'Impossible d’envoyer le message.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  // Change le statut de l'utilisateur.
  Future<void> _changeStatus(int? value) async {
    if (value == null || !_connected) return;

    try {
      await _hub.updateStatus(
        widget.roomId,
        value,
      );

      if (!mounted) return;

      setState(() {
        _myStatus = value;
      });

      await _refreshMembers();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _api.errMsg(
              e,
              'Impossible de changer le statut.',
            ),
          ),
        ),
      );
    }
  }

  // Actualise le salon et ses messages.
  Future<void> _refreshRoom() async {
    try {
      final room = await _api.studyRoom(widget.roomId);
      final messages =
      await _api.studyRoomMessages(widget.roomId);

      if (!mounted) return;

      final status = _findMyStatus(room);

      setState(() {
        _room = room;
        _messages = messages;

        if (status != null) {
          _myStatus = status;
        }
      });

      _scrollToBottom();
    } catch (_) {}
  }

  // Quitte le salon.
  Future<void> _leaveRoom() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quitter le salon ?'),
        content: const Text(
          'Tu ne feras plus partie de ce salon.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Quitter'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _leaving = true);

    try {
      if (_hub.isConnected) {
        await _hub.leaveRoom(widget.roomId);
      }

      await _api.leaveStudyRoom(widget.roomId);

      await _hub.disconnect();

      if (!mounted) return;

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      setState(() => _leaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _api.errMsg(
              e,
              'Impossible de quitter le salon.',
            ),
          ),
        ),
      );
    }
  }

  String _statusLabel(dynamic status) {
    switch ((status as num?)?.toInt()) {
      case 0:
        return 'En étude';
      case 1:
        return 'En pause';
      case 2:
        return 'Hors ligne';
      default:
        return 'Inconnu';
    }
  }

  Color _statusColor(dynamic status) {
    switch ((status as num?)?.toInt()) {
      case 0:
        return Colors.green;
      case 1:
        return Colors.orange;
      case 2:
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  String _formatDuration(dynamic seconds) {
    final total = (seconds as num?)?.toInt() ?? 0;

    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;

    if (hours > 0) {
      return '${hours}h ${minutes}min';
    }

    return '$minutes min';
  }

  @override
  Widget build(BuildContext context) {
    final members = _room?['members'] as List? ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.roomName),
        actions: [
          IconButton(
            onPressed: _refreshRoom,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
          ),
          IconButton(
            onPressed: _leaving ? null : _leaveRoom,
            icon: const Icon(Icons.exit_to_app),
            tooltip: 'Quitter le salon',
          ),
        ],
      ),
      body: _loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : _error != null && _room == null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(_error!),
        ),
      )
          : Column(
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: Colors.orange,
                ),
              ),
            ),
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.people),
                      const SizedBox(width: 8),
                      Text(
                        'Participants (${members.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: _connected
                            ? Colors.green
                            : Colors.grey,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _connected
                            ? 'Connecté'
                            : 'Déconnecté',
                        style: const TextStyle(
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 110,
                    child: ListView(
                      children: members.map<Widget>(
                            (member) {
                          final status =
                          member['status'];

                          final username =
                              member['username']
                                  ?.toString() ??
                                  'Étudiant';

                          return ListTile(
                            dense: true,
                            contentPadding:
                            EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 17,
                              child: Text(
                                username.isNotEmpty
                                    ? username
                                    .substring(0, 1)
                                    .toUpperCase()
                                    : '?',
                              ),
                            ),
                            title: Text(username),
                            subtitle: Text(
                              '${_statusLabel(status)} · '
                                  '${_formatDuration(member['totalStudySeconds'])}',
                              style: TextStyle(
                                color:
                                _statusColor(status),
                              ),
                            ),
                          );
                        },
                      ).toList(),
                    ),
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: _myStatus,
                    decoration:
                    const InputDecoration(
                      labelText: 'Mon statut',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 0,
                        child: Text('En étude'),
                      ),
                      DropdownMenuItem(
                        value: 1,
                        child: Text('En pause'),
                      ),
                    ],
                    onChanged:
                    _connected ? _changeStatus : null,
                  ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Discussion',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
              ),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];

                return Align(
                  alignment: Alignment.centerLeft,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Text(
                            message['username']
                                ?.toString() ??
                                'Utilisateur',
                            style: const TextStyle(
                              fontWeight:
                              FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            message['content']
                                ?.toString() ??
                                '',
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      maxLength: 1000,
                      decoration:
                      const InputDecoration(
                        hintText: 'Écrire un message...',
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) =>
                          _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed:
                    _sending ? null : _sendMessage,
                    icon: _sending
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
