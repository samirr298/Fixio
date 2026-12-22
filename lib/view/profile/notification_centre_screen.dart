import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../booking/reschedule_cancel_booking_screen.dart';
import '../emergency/emergency_eta_estimate.dart';
import '../technician/technician_booking_requests_screen.dart';

class NotificationCentreScreen extends StatefulWidget {
  const NotificationCentreScreen({super.key});

  @override
  State<NotificationCentreScreen> createState() =>
      _NotificationCentreScreenState();
}

class _NotificationCentreScreenState extends State<NotificationCentreScreen> {
  bool _showUnreadOnly = false;
  bool _isMarkingAllRead = false;
  bool _isClearingAll = false;

  CollectionReference<Map<String, dynamic>> get _notifications =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser!.uid)
          .collection('notifications');

  Future<void> _markAllRead(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    if (_isMarkingAllRead || docs.isEmpty) return;
    setState(() => _isMarkingAllRead = true);
    try {
      for (var start = 0; start < docs.length; start += 450) {
        final batch = FirebaseFirestore.instance.batch();
        final end = (start + 450 < docs.length) ? start + 450 : docs.length;
        for (final doc in docs.sublist(start, end)) {
          if (doc.data()['read'] != true) {
            batch.update(doc.reference, {'read': true});
          }
        }
        await batch.commit();
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_friendlyFirestoreError(error))));
      }
    } finally {
      if (mounted) setState(() => _isMarkingAllRead = false);
    }
  }

  Future<void> _clearAll() async {
    if (_isClearingAll) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear notifications?'),
        content: const Text(
          'This removes all notifications from your notification centre.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isClearingAll = true);
    try {
      final docs = (await _notifications.get()).docs;
      if (docs.isEmpty) return;
      for (var start = 0; start < docs.length; start += 450) {
        final batch = FirebaseFirestore.instance.batch();
        final end = (start + 450 < docs.length) ? start + 450 : docs.length;
        for (final doc in docs.sublist(start, end)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Notifications cleared.')));
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_friendlyFirestoreError(error))));
      }
    } finally {
      if (mounted) setState(() => _isClearingAll = false);
    }
  }

  Future<void> _openNotification(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final data = doc.data();
    if (data['read'] != true) {
      try {
        await doc.reference.update({'read': true});
      } on FirebaseException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_friendlyFirestoreError(error))),
          );
        }
        return;
      }
    }

    if (!mounted) return;
    final bookingId = data['bookingId']?.toString();
    final eventType = (data['eventType'] ?? '').toString();
    if (bookingId != null && bookingId.isNotEmpty) {
      if (eventType == 'booking_offer') {
        final technicianId = FirebaseAuth.instance.currentUser?.uid;
        if (technicianId == null) return;
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Service Booking Offers')),
              body: TechnicianBookingRequestsScreen(technicianId: technicianId),
            ),
          ),
        );
      } else {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => RescheduleCancelBookingScreen(bookingId: bookingId),
          ),
        );
      }
      return;
    }

    final requestId =
        data['emergencyRequestId']?.toString() ?? data['requestId']?.toString();
    if (requestId != null && requestId.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => EmergencyEtaEstimateScreen(requestId: requestId),
        ),
      );
    }
  }

  String _friendlyFirestoreError(FirebaseException error) {
    if (error.code == 'permission-denied') {
      return 'You do not have permission to update these notifications.';
    }
    return 'Could not update notifications. Please try again.';
  }

  String _timestampLabel(dynamic value) {
    DateTime? date;
    if (value is Timestamp) date = value.toDate();
    if (value is DateTime) date = value;
    if (date == null) return '';

    final difference = DateTime.now().difference(date);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m ago';
    if (difference.inDays < 1) {
      return '${difference.inHours}h ago';
    }
    if (difference.inDays == 1) return 'Yesterday';
    return '${date.day}/${date.month}/${date.year}';
  }

  (IconData, Color) _notificationStyle(Map<String, dynamic> data) {
    final type = (data['type'] ?? data['eventType'] ?? '')
        .toString()
        .toLowerCase();
    if (type.contains('emergency') || type.contains('sos')) {
      return (Icons.emergency_rounded, const Color(0xFFDC2626));
    }
    if (type.contains('booking')) {
      return (Icons.calendar_month_rounded, const Color(0xFF2563EB));
    }
    if (type.contains('payment')) {
      return (Icons.payments_rounded, const Color(0xFF059669));
    }
    return (Icons.notifications_active_rounded, const Color(0xFF7C3AED));
  }

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      return const Scaffold(
        body: Center(child: Text('Sign in to view your notifications.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: Colors.white,
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Notification options',
            onSelected: (value) {
              if (value == 'clear') {
                _clearAll();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'clear',
                enabled: !_isClearingAll,
                child: Row(
                  children: [
                    const Icon(Icons.delete_outline, size: 20),
                    const SizedBox(width: 8),
                    Text(_isClearingAll ? 'Clearing…' : 'Clear all'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _notifications
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Notifications could not be loaded. Check your connection and try again.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final allDocs = snapshot.data?.docs ?? const [];
          final unreadDocs = allDocs
              .where((doc) => doc.data()['read'] != true)
              .toList();
          final visibleDocs = _showUnreadOnly ? unreadDocs : allDocs;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your updates',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            unreadDocs.isEmpty
                                ? 'You are all caught up'
                                : '${unreadDocs.length} unread update${unreadDocs.length == 1 ? '' : 's'}',
                            style: const TextStyle(color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: unreadDocs.isEmpty || _isMarkingAllRead
                          ? null
                          : () => _markAllRead(unreadDocs),
                      child: _isMarkingAllRead
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Mark all read'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('All')),
                    ButtonSegment(value: true, label: Text('Unread')),
                  ],
                  selected: {_showUnreadOnly},
                  onSelectionChanged: (selection) =>
                      setState(() => _showUnreadOnly = selection.first),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: visibleDocs.isEmpty
                    ? _EmptyNotifications(unreadOnly: _showUnreadOnly)
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: visibleDocs.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 9),
                        itemBuilder: (context, index) {
                          final doc = visibleDocs[index];
                          final data = doc.data();
                          final isUnread = data['read'] != true;
                          final (icon, color) = _notificationStyle(data);
                          final title = (data['title'] ?? 'Update').toString();
                          final message = (data['message'] ?? '').toString();

                          return Material(
                            color: isUnread
                                ? Colors.white
                                : const Color(0xFFFAFBFD),
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _openNotification(doc),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isUnread
                                        ? const Color(0xFFCBD9F7)
                                        : const Color(0xFFE7EAF0),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 22,
                                      backgroundColor: color.withValues(
                                        alpha: 0.1,
                                      ),
                                      child: Icon(icon, color: color, size: 21),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontWeight: isUnread
                                                        ? FontWeight.w800
                                                        : FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              if (isUnread)
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration:
                                                      const BoxDecoration(
                                                        color: Color(
                                                          0xFF2563EB,
                                                        ),
                                                        shape: BoxShape.circle,
                                                      ),
                                                ),
                                            ],
                                          ),
                                          if (message.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              message,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Color(0xFF475569),
                                                height: 1.35,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 7),
                                          Text(
                                            _timestampLabel(data['createdAt']),
                                            style: const TextStyle(
                                              color: Color(0xFF64748B),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications({required this.unreadOnly});

  final bool unreadOnly;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            unreadOnly
                ? Icons.mark_email_read_outlined
                : Icons.notifications_none_rounded,
            size: 48,
            color: const Color(0xFF94A3B8),
          ),
          const SizedBox(height: 12),
          Text(
            unreadOnly ? 'No unread notifications' : 'No notifications yet',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          const Text(
            'Important booking and service updates will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF64748B)),
          ),
        ],
      ),
    ),
  );
}
