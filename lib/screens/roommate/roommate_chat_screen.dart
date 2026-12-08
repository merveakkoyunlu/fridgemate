import 'package:material_ui/material_ui.dart';

import '../../models/roommate_message.dart';
import '../../models/roommate_request.dart';
import '../../services/roommate_chat_service.dart';

class RoommateChatScreen extends StatefulWidget {
  final RoommateRequest request;

  const RoommateChatScreen({super.key, required this.request});

  @override
  State<RoommateChatScreen> createState() => _RoommateChatScreenState();
}

class _RoommateChatScreenState extends State<RoommateChatScreen> {
  final RoommateChatService _chatService = RoommateChatService();

  final TextEditingController _messageController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  late Stream<List<RoommateMessage>> _messageStream;

  late String _currentUserId;
  late String _otherUserName;

  bool _isSending = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initializeChat();
  }

  // Sohbet bilgilerini hazırla.
  void _initializeChat() {
    try {
      _currentUserId = _chatService.currentUserId;

      _otherUserName = _chatService.getOtherUserName(widget.request);

      _messageStream = _chatService.watchMessages(widget.request);

      _hasError = false;
    } catch (e) {
      debugPrint('Sohbet başlatma hatası: $e');
      _hasError = true;
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Mesaj gönderme işlemi
  Future<void> _sendMessage() async {
    if (_isSending) return;

    final message = _messageController.text.trim();

    if (message.isEmpty) return;

    if (message.length > RoommateChatService.maxMessageLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mesaj en fazla 1000 karakter olabilir.')),
      );

      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      await _chatService.sendMessage(request: widget.request, text: message);

      if (!mounted) return;

      _messageController.clear();

      // Yeni gönderilen mesajın bulunduğu konuma git.
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (!mounted) return;

      debugPrint('Mesaj gönderme hatası: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mesaj gönderilemedi. Tekrar deneyin.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // Mesaj saatini biçimlendir.
  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) {
      return 'Bekliyor...';
    }

    final localTime = dateTime.toLocal();

    final hour = localTime.hour.toString().padLeft(2, '0');

    final minute = localTime.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  // Mesaj balonunu oluştur.
  Widget _buildMessageBubble(RoommateMessage message) {
    final isMine = message.isSentBy(_currentUserId);

    final theme = Theme.of(context);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,

      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),

        margin: const EdgeInsets.symmetric(vertical: 5),

        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),

        decoration: BoxDecoration(
          color: isMine
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceContainerHighest,

          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),

            bottomLeft: Radius.circular(isMine ? 16 : 4),

            bottomRight: Radius.circular(isMine ? 4 : 16),
          ),
        ),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          crossAxisAlignment: CrossAxisAlignment.end,

          children: [
            SelectableText(
              message.text,

              style: TextStyle(
                fontSize: 15,

                color: isMine
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurface,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              _formatTime(message.createdAt),

              style: TextStyle(
                fontSize: 11,

                color: isMine
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Henüz mesaj yoksa gösterilecek ekran
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(Icons.chat_bubble_outline, size: 70, color: Colors.teal),

            const SizedBox(height: 16),

            const Text(
              'Tanışmaya hazır mısın?',

              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),

              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 8),

            Text(
              '$_otherUserName ile sohbet başlatmak '
              'için ilk mesajını gönder.',

              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // Mesajları gerçek zamanlı görüntüler.
  Widget _buildMessages() {
    return StreamBuilder<List<RoommateMessage>>(
      stream: _messageStream,

      builder: (context, snapshot) {
        // Bağlantı veya yetki hatası
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                const Icon(Icons.error_outline, size: 48),

                const SizedBox(height: 12),

                const Text('Mesajlar yüklenemedi.'),

                TextButton(
                  onPressed: () {
                    setState(() {
                      _initializeChat();
                    });
                  },

                  child: const Text('Tekrar Dene'),
                ),
              ],
            ),
          );
        }

        // Yükleme durumu
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final messages = snapshot.data ?? [];

        if (messages.isEmpty) {
          return _buildEmptyState();
        }

        return ListView.builder(
          controller: _scrollController,

          // En yeni mesajlar ekranın altında görünür.
          reverse: true,

          padding: const EdgeInsets.all(16),

          itemCount: messages.length,

          itemBuilder: (context, index) {
            return _buildMessageBubble(messages[index]);
          },
        );
      },
    );
  }

  // Mesaj yazma ve gönderme alanı
  Widget _buildMessageInput() {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: theme.colorScheme.surface,

        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,

        children: [
          Expanded(
            child: TextField(
              controller: _messageController,

              enabled: !_isSending,

              minLines: 1,
              maxLines: 4,

              maxLength: RoommateChatService.maxMessageLength,

              textCapitalization: TextCapitalization.sentences,

              onChanged: (_) {
                setState(() {});
              },

              decoration: InputDecoration(
                hintText: 'Mesajını yaz...',

                counterText: '',

                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),

                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          ),

          const SizedBox(width: 8),

          IconButton(
            tooltip: 'Mesaj Gönder',

            onPressed: _isSending || _messageController.text.trim().isEmpty
                ? null
                : _sendMessage,

            icon: _isSending
                ? const SizedBox(
                    width: 22,
                    height: 22,

                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded),

            style: IconButton.styleFrom(
              backgroundColor: theme.colorScheme.primary,

              foregroundColor: theme.colorScheme.onPrimary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Kullanıcının sohbete erişim yetkisi yoksa
    if (_hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sohbet')),

        body: const Center(child: Text('Bu sohbete erişilemiyor.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.teal.shade50,

              child: Text(
                _otherUserName.trim().isEmpty
                    ? '?'
                    : _otherUserName.trim().substring(0, 1).toUpperCase(),

                style: const TextStyle(
                  color: Colors.teal,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    _otherUserName,

                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const Text(
                    'Tanışma isteği kabul edildi',

                    style: TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),

      body: SafeArea(
        child: Column(
          children: [
            // Bilgilendirme alanı
            Container(
              width: double.infinity,

              padding: const EdgeInsets.all(12),

              color: Colors.teal.shade50,

              child: const Text(
                'Birbirinizi tanıyabilir ve '
                'anlaşırsanız ev davet kodunuzu '
                'buradan paylaşabilirsiniz.',

                textAlign: TextAlign.center,

                style: TextStyle(fontSize: 12, color: Colors.black87),
              ),
            ),

            // Mesaj geçmişi
            Expanded(child: _buildMessages()),

            // Mesaj yazma alanı
            _buildMessageInput(),
          ],
        ),
      ),
    );
  }
}
