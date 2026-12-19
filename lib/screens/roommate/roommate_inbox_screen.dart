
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

  final TextEditingController _searchController =
  TextEditingController();

  late final Stream<List<RoommateRequest>> _incoming;
  late final Stream<List<RoommateRequest>> _outgoing;

  String _searchQuery = '';

  static const Color _primary = Color(0xFF7057C5);
  static const Color _background = Color(0xFFF5F3FC);
  static const Color _softLavender = Color(0xFFEEE8FC);
  static const Color _textPrimary = Color(0xFF292638);
  static const Color _textSecondary = Color(0xFF777485);
  static const Color _border = Color(0xFFE8E5EF);

  @override
  void initState() {
    super.initState();

    _incoming = _requestService.watchIncomingRequests();
    _outgoing = _requestService.watchOutgoingRequests();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  // Kullanıcının baş harflerini oluştur.
  String _getInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return '?';

    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }

    return '${parts.first[0]}${parts.last[0]}'
        .toUpperCase();
  }

  // Üstteki karşılama alanı.
  Widget _buildHeader(int conversationCount) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFDCD2FA),
            Color(0xFFE1EAFE),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            top: -20,
            child: Icon(
              Icons.forum_outlined,
              size: 115,
              color: _primary.withValues(alpha: 0.12),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sohbetlerin',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF40346F),
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Tanış, konuş ve birlikte yaşamı planla.',
                style: TextStyle(
                  fontSize: 12,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline,
                      size: 15,
                      color: _primary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      '$conversationCount sohbet',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Arama kutusu.
  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() {
            _searchQuery = value.trim().toLowerCase();
          });
        },
        decoration: InputDecoration(
          hintText: 'Sohbet ara...',
          hintStyle: const TextStyle(
            color: _textSecondary,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search,
            color: _primary,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
            onPressed: () {
              _searchController.clear();
              setState(() {
                _searchQuery = '';
              });
            },
            icon: const Icon(Icons.close),
          )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 15,
          ),
        ),
      ),
    );
  }

  // Sohbet kartı.
  Widget _buildConversation(RoommateRequest request) {
    final name = _chatService.getOtherUserName(request);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _openChat(request),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: _softLavender,
                  borderRadius: BorderRadius.circular(18),
                ),
                alignment: Alignment.center,
                child: Text(
                  _getInitials(name),
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: _primary,
                  ),
                ),
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Row(
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 14,
                          color: _textSecondary,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Sohbeti aç',
                          style: TextStyle(
                            fontSize: 12,
                            color: _textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _softLavender,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.chevron_right,
                  color: _primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Boş sohbet ekranı.
  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 25,
        vertical: 35,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: _softLavender,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.forum_outlined,
              size: 35,
              color: _primary,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Henüz sohbetin yok',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Bir ev arkadaşıyla eşleştiğinde '
                'sohbetleriniz burada görünecek.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: _textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _openRequests,
            icon: const Icon(Icons.people_outline),
            label: const Text('İstekleri Gör'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 13,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Arama sonucu bulunamadığında.
  Widget _buildNoSearchResult() {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.search_off,
            size: 35,
            color: _textSecondary,
          ),
          SizedBox(height: 10),
          Text(
            'Sohbet bulunamadı.',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Başka bir isimle aramayı dene.',
            style: TextStyle(
              fontSize: 12,
              color: _textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,

      appBar: AppBar(
        title: const Text(
          'Mesajlar',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: _background,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            onPressed: _openRequests,
            icon: const Icon(
              Icons.person_add_alt_1_outlined,
              color: _primary,
            ),
            tooltip: 'Tanışma İstekleri',
          ),
          const SizedBox(width: 5),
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
                    child: Text(
                      'Sohbetler yüklenemedi.',
                    ),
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

                final filteredConversations =
                conversations.where((request) {
                  final name = _chatService
                      .getOtherUserName(request)
                      .toLowerCase();

                  return name.contains(_searchQuery);
                }).toList();

                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    18, 12, 18, 25,
                  ),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                    children: [
                      // Karşılama alanı
                      _buildHeader(conversations.length),

                      const SizedBox(height: 20),

                      // Arama alanı
                      _buildSearchField(),

                      const SizedBox(height: 22),

                      // Sohbet başlığı
                      Row(
                        children: [
                          const Text(
                            'Tüm sohbetler',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: _textPrimary,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${filteredConversations.length} kişi',
                            style: const TextStyle(
                              fontSize: 12,
                              color: _textSecondary,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 13),

                      // Sohbet listesi
                      if (conversations.isEmpty)
                        _buildEmptyState()
                      else if (filteredConversations.isEmpty)
                        _buildNoSearchResult()
                      else
                        ...filteredConversations.map(
                              (request) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: 11,
                            ),
                            child: _buildConversation(request),
                          ),
                        ),

                      const SizedBox(height: 20),

                      if (conversations.isNotEmpty)
                        const Row(
                          mainAxisAlignment:
                          MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 14,
                              color: _textSecondary,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Sohbetlerin burada seni bekliyor.',
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSecondary,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
