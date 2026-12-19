import 'package:material_ui/material_ui.dart';

import '../../models/roommate_request.dart';
import '../../services/roommate_request_service.dart';
import '../../services/roommate_chat_service.dart';

import 'roommate_chat_screen.dart';
import 'roommate_requests_screen.dart';

class RoommateInboxScreen extends StatefulWidget {
  const RoommateInboxScreen({super.key});

  @override
  State<RoommateInboxScreen> createState() =>
      _RoommateInboxScreenState();
}

class _RoommateInboxScreenState
    extends State<RoommateInboxScreen> {

  final _requestService = RoommateRequestService();
  final _chatService = RoommateChatService();

  late final Stream<List<RoommateRequest>> _incoming;
  late final Stream<List<RoommateRequest>> _outgoing;

  @override
  void initState() {
    super.initState();

    _incoming = _requestService.watchIncomingRequests();
    _outgoing = _requestService.watchOutgoingRequests();
  }

  // Sohbet ekranını aç.
  void _openChat(RoommateRequest request) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoommateChatScreen(
          request: request,
        ),
      ),
    );
  }

  // Tanışma isteklerini aç.
  void _openRequests() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const RoommateRequestsScreen(),
      ),
    );
  }

  // Sohbet listesindeki kullanıcı satırı.
  Widget _buildConversation(RoommateRequest request) {
    final theme = Theme.of(context);
    final name = _chatService.getOtherUserName(request);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 8,
      ),

      leading: CircleAvatar(
        radius: 24,
        backgroundColor: theme.colorScheme.primaryContainer,
        foregroundColor: theme.colorScheme.onPrimaryContainer,

        child: Text(
          name.trim().isEmpty
              ? '?'
              : name.trim()[0].toUpperCase(),
        ),
      ),

      title: Text(
        name,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
        ),
      ),

      subtitle: const Text('Sohbeti aç'),

      trailing: const Icon(Icons.chevron_right),

      onTap: () => _openChat(request),
    );
  }

  // Henüz sohbet bulunmuyorsa.
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 44,
            color: Theme.of(context)
                .colorScheme.onSurfaceVariant,
          ),

          const SizedBox(height: 12),

          const Text('Henüz sohbetin yok.'),

          TextButton(
            onPressed: _openRequests,
            child: const Text('İstekleri Gör'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mesajlar'),

        actions: [
          IconButton(
            onPressed: _openRequests,
            icon: const Icon(Icons.person_add_outlined),
            tooltip: 'Tanışma İstekleri',
          ),
        ],
      ),

      body: SafeArea(
        child: StreamBuilder<List<RoommateRequest>>(
          stream: _incoming,

          builder: (context, incomingSnapshot) {
            return StreamBuilder<List<RoommateRequest>>(
              stream: _outgoing,

              builder: (context, outgoingSnapshot) {

                if (incomingSnapshot.hasError ||
                    outgoingSnapshot.hasError) {
                  return const Center(
                    child: Text('Sohbetler yüklenemedi.'),
                  );
                }

                if (!incomingSnapshot.hasData ||
                    !outgoingSnapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                final conversations = [
                  ...incomingSnapshot.data!,
                  ...outgoingSnapshot.data!,
                ].where(
                      (request) => request.isAccepted,
                ).toList();

                conversations.sort((a, b) {
                  final first = a.createdAt ??
                      DateTime.fromMillisecondsSinceEpoch(0);

                  final second = b.createdAt ??
                      DateTime.fromMillisecondsSinceEpoch(0);

                  return second.compareTo(first);
                });

                if (conversations.isEmpty) {
                  return _buildEmptyState();
                }

                return ListView.separated(
                  itemCount: conversations.length,

                  separatorBuilder: (_, _) =>
                  const Divider(
                    height: 1,
                    indent: 80,
                  ),

                  itemBuilder: (context, index) {
                    return _buildConversation(
                      conversations[index],
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}