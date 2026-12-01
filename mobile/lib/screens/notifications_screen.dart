
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _loading = true;
  bool _unreadOnly = false;
  List<dynamic> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _loading = true);

    try {
      final result = await ApiService.instance.notifications(
        unreadOnly: _unreadOnly,
        take: 50,
      );

      if (!mounted) return;

      setState(() {
        _notifications = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur de chargement : $e'),
        ),
      );
    }
  }

  Future<void> _markAsRead(String id) async {
    try {
      await ApiService.instance.markNotificationAsRead(id);
      await _loadNotifications();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      await ApiService.instance.markAllNotificationsAsRead();
      await _loadNotifications();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _deleteNotification(String id) async {
    try {
      await ApiService.instance.deleteNotification(id);
      await _loadNotifications();
    } catch (e) {
      _showError(e);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Erreur : $error')),
    );
  }

  IconData _iconForType(dynamic type) {
    switch (type.toString()) {
      case '0':
      case 'StudyReminder':
        return Icons.menu_book_outlined;
      case '1':
      case 'TaskReminder':
        return Icons.event_note;
      case '2':
      case 'PomodoroFinished':
        return Icons.timer_outlined;
      case '3':
      case 'FriendInvitation':
        return Icons.person_add_alt_1;
      case '4':
      case 'StudyRoomParticipant':
        return Icons.groups_outlined;
      case '5':
      case 'LeaderboardUpdate':
        return Icons.leaderboard_outlined;
      case '6':
      case 'ChallengeFinished':
        return Icons.emoji_events_outlined;
      case '7':
      case 'AchievementUnlocked':
        return Icons.workspace_premium_outlined;
      case '8':
      case 'DailyStreakReminder':
        return Icons.local_fire_department_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  String _dateLabel(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return '';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} à '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Tout marquer comme lu',
            onPressed: _notifications.isEmpty
                ? null
                : _markAllAsRead,
            icon: const Icon(Icons.done_all),
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loadNotifications,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Toutes'),
                  icon: Icon(Icons.notifications_outlined),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Non lues'),
                  icon: Icon(Icons.mark_email_unread_outlined),
                ),
              ],
              selected: {_unreadOnly},
              onSelectionChanged: (selection) {
                setState(() => _unreadOnly = selection.first);
                _loadNotifications();
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
              child: CircularProgressIndicator(),
            )
                : _notifications.isEmpty
                ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    size: 56,
                  ),
                  SizedBox(height: 12),
                  Text('Aucune notification'),
                ],
              ),
            )
                : RefreshIndicator(
              onRefresh: _loadNotifications,
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: _notifications.length,
                separatorBuilder: (_, __) =>
                const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item =
                  Map<String, dynamic>.from(
                    _notifications[index] as Map,
                  );

                  final id = item['id']?.toString() ?? '';
                  final title =
                      item['title']?.toString() ?? '';
                  final message =
                      item['message']?.toString() ?? '';
                  final type = item['type'];
                  final readAt = item['readAt'];
                  final isRead = readAt != null;

                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Icon(_iconForType(type)),
                      ),
                      title: Text(
                        title,
                        style: TextStyle(
                          fontWeight: isRead
                              ? FontWeight.normal
                              : FontWeight.bold,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(message),
                          const SizedBox(height: 6),
                          Text(
                            _dateLabel(item['createdAt']),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall,
                          ),
                          if (!isRead)
                            const Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: Text(
                                'Non lue',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'read' &&
                              id.isNotEmpty) {
                            _markAsRead(id);
                          } else if (action == 'delete' &&
                              id.isNotEmpty) {
                            _deleteNotification(id);
                          }
                        },
                        itemBuilder: (_) => [
                          if (!isRead)
                            const PopupMenuItem(
                              value: 'read',
                              child: Text('Marquer comme lue'),
                            ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Supprimer'),
                          ),
                        ],
                      ),
                      onTap: !isRead && id.isNotEmpty
                          ? () => _markAsRead(id)
                          : null,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

