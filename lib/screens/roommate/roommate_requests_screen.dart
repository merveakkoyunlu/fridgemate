
import 'package:material_ui/material_ui.dart';

import '../../models/roommate_request.dart';
import '../../services/roommate_request_service.dart';

import 'roommate_chat_screen.dart';

// Gelen ve gönderilen istekleri birlikte tutar.
class _RequestsData {
  final List<RoommateRequest> incoming;
  final List<RoommateRequest> outgoing;

  const _RequestsData({
    required this.incoming,
    required this.outgoing,
  });
}

class RoommateRequestsScreen extends StatefulWidget {
  const RoommateRequestsScreen({super.key});

  @override
  State<RoommateRequestsScreen> createState() =>
      _RoommateRequestsScreenState();
}

class _RoommateRequestsScreenState
    extends State<RoommateRequestsScreen> {
  final RoommateRequestService _requestService =
  RoommateRequestService();

  late Future<_RequestsData> _requestsFuture;

  String? _processingRequestId;

  @override
  void initState() {
    super.initState();
    _requestsFuture = _loadRequests();
  }

  // Gelen ve gönderilen istekleri getirir.
  Future<_RequestsData> _loadRequests() async {
    final results = await Future.wait([
      _requestService.getIncomingRequests(),
      _requestService.getOutgoingRequests(),
    ]);

    return _RequestsData(
      incoming: results[0],
      outgoing: results[1],
    );
  }

  // İstek listesini yeniler.
  void _refreshRequests() {
    if (_processingRequestId != null) return;

    setState(() {
      _requestsFuture = _loadRequests();
    });
  }

  // Kabul, ret ve iptal işlemlerini yönetir.
  Future<void> _processRequest({
    required String requestId,
    required Future<void> Function() action,
    required String successMessage,
  }) async {
    if (_processingRequestId != null) return;

    setState(() {
      _processingRequestId = requestId;
    });

    try {
      await action();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
    } catch (e) {
      if (!mounted) return;

      debugPrint('Tanışma isteği işlem hatası: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'İşlem gerçekleştirilemedi. Tekrar deneyin.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _processingRequestId = null;
          _requestsFuture = _loadRequests();
        });
      }
    }
  }

  // İsteği kabul eder.
  Future<void> _acceptRequest(
      RoommateRequest request,
      ) {
    return _processRequest(
      requestId: request.id,
      action: () =>
          _requestService.acceptRequest(request.id),
      successMessage: 'Tanışma isteği kabul edildi.',
    );
  }

  // İsteği reddeder.
  Future<void> _rejectRequest(
      RoommateRequest request,
      ) {
    return _processRequest(
      requestId: request.id,
      action: () =>
          _requestService.rejectRequest(request.id),
      successMessage: 'Tanışma isteği reddedildi.',
    );
  }

  // Gönderilen isteği iptal eder.
  Future<void> _cancelRequest(
      RoommateRequest request,
      ) {
    return _processRequest(
      requestId: request.id,
      action: () =>
          _requestService.cancelRequest(request.id),
      successMessage: 'Tanışma isteği iptal edildi.',
    );
  }

  // YENİ: Kabul edilen istek için sohbet ekranını açar.
  void _openChat(RoommateRequest request) {
    if (!request.isAccepted ||
        _processingRequestId != null) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RoommateChatScreen(
          request: request,
        ),
      ),
    );
  }

  // İstek durumuna göre renk belirler.
  Color _getStatusColor(
      RoommateRequestStatus status,
      ) {
    switch (status) {
      case RoommateRequestStatus.pending:
        return Colors.orange;

      case RoommateRequestStatus.accepted:
        return Colors.teal;

      case RoommateRequestStatus.rejected:
        return Colors.red;
    }
  }

  // Her tanışma isteği için kart oluşturur.
  Widget _buildRequestCard(
      RoommateRequest request, {
        required bool isIncoming,
      }) {
    final name = isIncoming
        ? request.senderName
        : request.receiverName;

    final color = _getStatusColor(request.status);

    final isProcessing =
        _processingRequestId == request.id;

    final isBusy =
        _processingRequestId != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.stretch,

          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor:
                  Colors.teal.shade50,

                  child: Text(
                    name.trim().isEmpty
                        ? '?'
                        : name
                        .trim()
                        .substring(0, 1)
                        .toUpperCase(),

                    style: const TextStyle(
                      fontSize: 22,
                      color: Colors.teal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [
                      Text(
                        name,

                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),

                      Text(
                        isIncoming
                            ? 'Gelen tanışma isteği'
                            : 'Gönderilen tanışma isteği',
                      ),

                      const SizedBox(height: 6),

                      Text(
                        request.statusLabel,

                        style: TextStyle(
                          color: color,
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // BEKLEYEN İSTEKLER
            if (request.isPending) ...[
              const SizedBox(height: 16),

              if (isProcessing)
                const Center(
                  child: CircularProgressIndicator(),
                )
              else if (isIncoming)
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isBusy
                            ? null
                            : () =>
                            _acceptRequest(request),

                        child: const Text('Kabul Et'),
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: OutlinedButton(
                        onPressed: isBusy
                            ? null
                            : () =>
                            _rejectRequest(request),

                        child: const Text('Reddet'),
                      ),
                    ),
                  ],
                )
              else
                OutlinedButton(
                  onPressed: isBusy
                      ? null
                      : () => _cancelRequest(request),

                  child: const Text(
                    'İsteği İptal Et',
                  ),
                ),
            ],

            // KABUL EDİLEN İSTEKLER
            if (request.isAccepted) ...[
              const SizedBox(height: 16),

              const Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    color: Colors.teal,
                  ),

                  SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      'Tanışma isteği kabul edildi.',

                      style: TextStyle(
                        color: Colors.teal,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              const Text(
                'Artık birbirinizle mesajlaşabilir '
                    've ev arkadaşlığı hakkında '
                    'konuşabilirsiniz.',
              ),

              const SizedBox(height: 16),

              // YENİ: Mesajlaşma butonu
              ElevatedButton.icon(
                onPressed: isBusy
                    ? null
                    : () => _openChat(request),

                icon: const Icon(
                  Icons.chat_bubble_outline,
                ),

                label: const Text('Mesajlaş'),

                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(14),
                ),
              ),
            ],

            // REDDEDİLEN İSTEKLER
            if (request.isRejected) ...[
              const SizedBox(height: 16),

              const Text(
                'Tanışma isteği reddedildi.',

                style: TextStyle(color: Colors.red),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Gelen veya gönderilen istek listesini oluşturur.
  Widget _buildRequestList(
      List<RoommateRequest> requests, {
        required bool isIncoming,
      }) {
    if (requests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),

          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              const Icon(
                Icons.inbox_outlined,
                size: 70,
                color: Colors.teal,
              ),

              const SizedBox(height: 16),

              Text(
                isIncoming
                    ? 'Henüz gelen isteğin yok.'
                    : 'Henüz gönderilen isteğin yok.',

                textAlign: TextAlign.center,

                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              TextButton(
                onPressed: _refreshRequests,
                child: const Text('Yenile'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),

      itemCount: requests.length,

      itemBuilder: (context, index) {
        return _buildRequestCard(
          requests[index],
          isIncoming: isIncoming,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,

      child: Scaffold(
        appBar: AppBar(
          title: const Text('Tanışma İstekleri'),

          actions: [
            IconButton(
              onPressed:
              _processingRequestId != null
                  ? null
                  : _refreshRequests,

              icon: const Icon(Icons.refresh),

              tooltip: 'İstekleri Yenile',
            ),
          ],

          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.inbox_outlined),
                text: 'Gelen',
              ),

              Tab(
                icon: Icon(Icons.send_outlined),
                text: 'Gönderilen',
              ),
            ],
          ),
        ),

        body: SafeArea(
          child: FutureBuilder<_RequestsData>(
            future: _requestsFuture,

            builder: (context, snapshot) {
              // Yükleme durumu
              if (snapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              // Hata durumu
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 50,
                      ),

                      const SizedBox(height: 12),

                      const Text(
                        'İstekler yüklenemedi.',
                      ),

                      TextButton(
                        onPressed: _refreshRequests,

                        child: const Text(
                          'Tekrar Dene',
                        ),
                      ),
                    ],
                  ),
                );
              }

              final data = snapshot.data;

              if (data == null) {
                return const Center(
                  child: Text(
                    'İstek bilgisi bulunamadı.',
                  ),
                );
              }

              return TabBarView(
                children: [
                  _buildRequestList(
                    data.incoming,
                    isIncoming: true,
                  ),

                  _buildRequestList(
                    data.outgoing,
                    isIncoming: false,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
