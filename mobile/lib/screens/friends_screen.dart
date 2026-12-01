
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _api = ApiService.instance;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _friends = [];
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _results = [];
  List<Map<String, dynamic>> _activities = [];

  bool _loading = true;
  bool _feedLoading = true;
  bool _searching = false;
  bool _working = false;

  String? _error;
  String? _feedError;

  @override
  void initState() {
    super.initState();
    _load();
    _loadFeed();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _convert(List<dynamic> data) {
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  String _name(Map<String, dynamic> user) {
    final first = user['firstName'] ?? '';
    final last = user['lastName'] ?? '';
    final full = '$first $last'.trim();

    return full.isEmpty
        ? '@${user['username'] ?? 'Étudiant'}'
        : full;
  }

  String _initial(Map<String, dynamic> user) {
    final name = _name(user).trim();
    return name.isEmpty ? '?' : name[0].toUpperCase();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final values = await Future.wait([
        _api.friends(),
        _api.friendRequests(),
      ]);

      if (!mounted) return;

      setState(() {
        _friends = _convert(values[0]);
        _requests = _convert(values[1]);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = _api.errMsg(e);
        _loading = false;
      });
    }
  }

  Future<void> _loadFeed() async {
    if (mounted) {
      setState(() {
        _feedLoading = true;
        _feedError = null;
      });
    }

    try {
      final data = await _api.activityFeed(take: 50);

      if (!mounted) return;

      setState(() {
        _activities = _convert(data);
        _feedLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _feedError = _api.errMsg(e);
        _feedLoading = false;
      });
    }
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();

    if (query.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Saisis au moins 2 caractères.'),
        ),
      );
      return;
    }

    setState(() => _searching = true);

    try {
      final data = await _api.searchUsers(query);

      if (!mounted) return;

      setState(() => _results = _convert(data));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_api.errMsg(e))),
      );
    } finally {
      if (mounted) {
        setState(() => _searching = false);
      }
    }
  }

  Future<void> _invite(Map<String, dynamic> user) async {
    if (_working) return;

    setState(() => _working = true);

    try {
      await _api.inviteFriend(user['username'].toString());

      if (!mounted) return;

      setState(() {
        _results.removeWhere((u) => u['id'] == user['id']);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invitation envoyée !')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_api.errMsg(e))),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _answer(
    Map<String, dynamic> request,
    bool accept,
  ) async {
    if (_working) return;

    setState(() => _working = true);

    try {
      final id = request['requestId'].toString();

      if (accept) {
        await _api.acceptFriend(id);
      } else {
        await _api.refuseFriend(id);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept ? 'Demande acceptée.' : 'Demande refusée.',
          ),
        ),
      );

      await _load();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_api.errMsg(e))),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _remove(Map<String, dynamic> friend) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cet ami ?'),
        content: Text(
          'Retirer ${_name(friend)} de ta liste d’amis ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted || _working) return;

    setState(() => _working = true);

    try {
      await _api.removeFriend(friend['id'].toString());

      if (!mounted) return;

      await _load();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ami supprimé.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_api.errMsg(e))),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _react(Map<String, dynamic> activity) async {
    final id = activity['id']?.toString();
    if (id == null) return;

    final current = activity['myReaction']?.toString();
    final next = current == 'like' ? 'love' : 'like';

    try {
      await _api.reactToActivity(id, next);
      await _loadFeed();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_api.errMsg(e))),
      );
    }
  }

  Future<void> _showComments(Map<String, dynamic> activity) async {
    final id = activity['id']?.toString();
    if (id == null) return;

    final controller = TextEditingController();
    List<Map<String, dynamic>> comments = [];
    bool loading = true;
    bool posting = false;
    String? error;

    try {
      comments = _convert(await _api.activityComments(id));
    } catch (e) {
      error = _api.errMsg(e);
    }

    loading = false;

    if (!mounted) {
      controller.dispose();
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> sendComment() async {
              final content = controller.text.trim();

              if (content.isEmpty || posting) return;

              setSheetState(() {
                posting = true;
                error = null;
              });

              try {
                await _api.addActivityComment(id, content);

                final updated = _convert(
                  await _api.activityComments(id),
                );

                if (!context.mounted) return;

                controller.clear();

                setSheetState(() {
                  comments = updated;
                  posting = false;
                });

                await _loadFeed();
              } catch (e) {
                if (!context.mounted) return;

                setSheetState(() {
                  error = _api.errMsg(e);
                  posting = false;
                });
              }
            }

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  MediaQuery.of(context).viewInsets.bottom + 20,
                ),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.65,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Commentaires',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (loading)
                        const Expanded(
                          child: Center(
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else
                        Expanded(
                          child: error != null && comments.isEmpty
                              ? Center(child: Text(error!))
                              : comments.isEmpty
                                  ? const Center(
                                      child: Text(
                                        'Aucun commentaire pour le moment.',
                                      ),
                                    )
                                  : ListView.builder(
                                      itemCount: comments.length,
                                      itemBuilder: (context, index) {
                                        final comment = comments[index];
                                        final user =
                                            comment['user'] is Map
                                                ? Map<String, dynamic>.from(
                                                    comment['user'] as Map,
                                                  )
                                                : <String, dynamic>{};

                                        return ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: CircleAvatar(
                                            child: Text(_initial(user)),
                                          ),
                                          title: Text(_name(user)),
                                          subtitle: Text(
                                            comment['content']?.toString() ?? '',
                                          ),
                                        );
                                      },
                                    ),
                        ),
                      if (error != null && comments.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: controller,
                              maxLength: 500,
                              decoration: const InputDecoration(
                                hintText: 'Écrire un commentaire...',
                                counterText: '',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: posting ? null : sendComment,
                            icon: posting
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    controller.dispose();
  }

  Widget _sectionTitle(String title, int count) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: kPrimary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                color: kPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _userTile(
    Map<String, dynamic> user, {
    required Widget trailing,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.15),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 5,
        ),
        leading: CircleAvatar(
          radius: 23,
          backgroundColor: kPrimary.withValues(alpha: 0.13),
          child: Text(
            _initial(user),
            style: const TextStyle(
              color: kPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          _name(user),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text('@${user['username'] ?? ''}'),
        trailing: trailing,
      ),
    );
  }

  Widget _friendsTab() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return _errorView(_error!, _load);
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: kGradient,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.people_alt_rounded,
                  color: Colors.white,
                  size: 30,
                ),
                SizedBox(height: 12),
                Text(
                  'Construis ta communauté',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Trouve des étudiants et progresse ensemble.',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Trouver des étudiants',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Rechercher par pseudo...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                onPressed: _searching ? null : _search,
                icon: _searching
                    ? const SizedBox(
                        height: 19,
                        width: 19,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.arrow_forward_rounded),
              ),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_results.isNotEmpty) ...[
            _sectionTitle('Résultats', _results.length),
            for (final user in _results)
              _userTile(
                user,
                trailing: IconButton(
                  tooltip: 'Inviter',
                  onPressed: _working ? null : () => _invite(user),
                  icon: const Icon(
                    Icons.person_add_alt_1_rounded,
                    color: kPrimary,
                  ),
                ),
              ),
          ],
          _sectionTitle('Demandes reçues', _requests.length),
          if (_requests.isEmpty)
            _emptyMessage(
              Icons.mark_email_read_outlined,
              'Aucune demande en attente.',
            )
          else
            for (final request in _requests)
              _userTile(
                request,
                trailing: Wrap(
                  spacing: 0,
                  children: [
                    IconButton(
                      tooltip: 'Accepter',
                      onPressed: _working
                          ? null
                          : () => _answer(request, true),
                      icon: const Icon(
                        Icons.check_circle_rounded,
                        color: Colors.green,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refuser',
                      onPressed: _working
                          ? null
                          : () => _answer(request, false),
                      icon: const Icon(
                        Icons.cancel_outlined,
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
              ),
          _sectionTitle('Mes amis', _friends.length),
          if (_friends.isEmpty)
            _emptyMessage(
              Icons.people_outline_rounded,
              'Tu n’as pas encore d’amis.',
            )
          else
            for (final friend in _friends)
              _userTile(
                friend,
                trailing: IconButton(
                  tooltip: 'Supprimer',
                  onPressed: _working ? null : () => _remove(friend),
                  icon: const Icon(
                    Icons.person_remove_outlined,
                    color: Colors.redAccent,
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _feedTab() {
    if (_feedLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_feedError != null) {
      return _errorView(_feedError!, _loadFeed);
    }

    return RefreshIndicator(
      onRefresh: _loadFeed,
      child: _activities.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 90),
                Icon(
                  Icons.dynamic_feed_rounded,
                  size: 65,
                  color: kPrimary.withValues(alpha: 0.45),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Ton actualité est encore vide',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Termine une session ou ajoute des amis pour voir leurs activités ici.',
                  textAlign: TextAlign.center,
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
              itemCount: _activities.length,
              itemBuilder: (context, index) {
                return _activityCard(_activities[index]);
              },
            ),
    );
  }

  Widget _activityCard(Map<String, dynamic> activity) {
    final user = activity['user'] is Map
        ? Map<String, dynamic>.from(activity['user'] as Map)
        : <String, dynamic>{};

    final type = activity['type'];
    final isChallenge = type == 1 || type == 'ChallengeShared';
    final myReaction = activity['myReaction']?.toString();
    final commentsCount = activity['commentsCount'] ?? 0;
    final reactions = activity['reactions'] is List
        ? (activity['reactions'] as List)
        : [];

    final reactionCount = reactions.fold<int>(0, (total, item) {
      if (item is Map) {
        return total + ((item['count'] as num?)?.toInt() ?? 0);
      }
      return total;
    });

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: kPrimary.withValues(alpha: 0.13),
                  child: Text(
                    _initial(user),
                    style: const TextStyle(
                      color: kPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _name(user),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '@${user['username'] ?? ''}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  _timeAgo(activity['createdAt']),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  isChallenge
                      ? Icons.emoji_events_rounded
                      : Icons.timer_rounded,
                  color: kPrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isChallenge
                        ? 'A partagé un défi'
                        : 'A terminé une session d’étude',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            if ((activity['message'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(activity['message'].toString()),
            ],
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 5),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _react(activity),
                  icon: Icon(
                    myReaction == 'love'
                        ? Icons.favorite
                        : Icons.thumb_up_alt_outlined,
                    color: myReaction == null ? null : Colors.pink,
                    size: 19,
                  ),
                  label: Text(
                    reactionCount > 0
                        ? '$reactionCount'
                        : 'J’aime',
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => _showComments(activity),
                  icon: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 19,
                  ),
                  label: Text('$commentsCount'),
                ),
                const Spacer(),
                const Icon(
                  Icons.public_rounded,
                  size: 17,
                  color: Colors.grey,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _timeAgo(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return '';

    final difference = DateTime.now().difference(date.toLocal());

    if (difference.inMinutes < 1) return 'À l’instant';
    if (difference.inMinutes < 60) {
      return 'Il y a ${difference.inMinutes} min';
    }
    if (difference.inHours < 24) {
      return 'Il y a ${difference.inHours} h';
    }
    if (difference.inDays < 7) {
      return 'Il y a ${difference.inDays} j';
    }

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}';
  }

  Widget _emptyMessage(IconData icon, String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        children: [
          Icon(icon, size: 32, color: Colors.grey),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _errorView(String message, VoidCallback retry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 45,
              color: Colors.grey,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: retry,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Communauté',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            IconButton(
              tooltip: 'Actualiser',
              onPressed: () {
                _load();
                _loadFeed();
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.dynamic_feed_rounded),
                text: 'Actualité',
              ),
              Tab(
                icon: Icon(Icons.people_alt_rounded),
                text: 'Mes amis',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _feedTab(),
            _friendsTab(),
          ],
        ),
      ),
    );
  }
}
