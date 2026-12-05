import 'package:material_ui/material_ui.dart';

import '../../algorithms/roommate_matching.dart';
import '../../models/lifestyle_preferences.dart';
import '../../models/roommate_profile.dart';
import '../../models/roommate_request.dart';
import '../../services/roommate_service.dart';
import '../../services/roommate_request_service.dart';
import 'roommate_detail_screen.dart';

// Kullanıcı profili ve hesaplanan eşleşme sonucu
class _MatchedRoommate {
  final RoommateProfile profile;
  final RoommateMatchResult result;

  const _MatchedRoommate({required this.profile, required this.result});
}

// Eşleşme sonuçları ve gönderilen isteklerin durumları
class _ResultsData {
  final List<_MatchedRoommate> matches;
  final Map<String, RoommateRequestStatus> requestStatuses;

  const _ResultsData({required this.matches, required this.requestStatuses});
}

class RoommateResultsScreen extends StatefulWidget {
  final LifestylePreferences preferences;

  const RoommateResultsScreen({super.key, required this.preferences});

  @override
  State<RoommateResultsScreen> createState() => _RoommateResultsScreenState();
}

class _RoommateResultsScreenState extends State<RoommateResultsScreen> {
  final RoommateService _roommateService = RoommateService();

  final RoommateRequestService _requestService = RoommateRequestService();

  late Future<_ResultsData> _matchesFuture;

  // Filtre değişkenleri
  double _minimumScore = 0;
  bool _sameSmokingOnly = false;

  // İstek gönderilen kullanıcının UID bilgisi
  String? _sendingUserId;

  @override
  void initState() {
    super.initState();

    _matchesFuture = _findMatches();
  }

  // Kullanıcıları getirir ve uyum puanlarını hesaplar.
  Future<_ResultsData> _findMatches() async {
    final profiles = await _roommateService.getAvailableProfiles();

    final outgoingRequests = await _requestService.getOutgoingRequests();

    final matches = <_MatchedRoommate>[];

    for (final profile in profiles) {
      final result = RoommateMatching.calculate(
        widget.preferences,
        profile.preferences,
      );

      matches.add(_MatchedRoommate(profile: profile, result: result));
    }

    // Uyum puanına göre büyükten küçüğe sırala.
    matches.sort((a, b) => b.result.score.compareTo(a.result.score));

    // Gönderilen istekleri kullanıcı UID'sine göre tut.
    final requestStatuses = <String, RoommateRequestStatus>{
      for (final request in outgoingRequests)
        request.receiverId: request.status,
    };

    return _ResultsData(matches: matches, requestStatuses: requestStatuses);
  }

  // Kullanıcının belirlediği filtreleri uygular.
  List<_MatchedRoommate> _filterMatches(List<_MatchedRoommate> matches) {
    return matches.where((match) {
      final scoreMatches = match.result.score >= _minimumScore;

      final smokingMatches =
          !_sameSmokingOnly ||
          match.profile.preferences.smoking == widget.preferences.smoking;

      return scoreMatches && smokingMatches;
    }).toList();
  }

  // Filtreleri sıfırlar.
  void _clearFilters() {
    setState(() {
      _minimumScore = 0;
      _sameSmokingOnly = false;
    });
  }

  // Eşleşme sonuçlarını yeniler.
  void _refreshMatches() {
    if (_sendingUserId != null) return;

    setState(() {
      _matchesFuture = _findMatches();
    });
  }

  // Tanışma isteği gönderir.
  Future<void> _sendRequest(_MatchedRoommate match) async {
    if (_sendingUserId != null) return;

    final receiverId = match.profile.uid;

    setState(() {
      _sendingUserId = receiverId;
    });

    try {
      await _requestService.sendRequest(receiverId: receiverId);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${match.profile.displayName} adlı kullanıcıya '
            'tanışma isteği gönderildi.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      debugPrint('Tanışma isteği hatası: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tanışma isteği gönderilemedi. '
            'Lütfen tekrar deneyin.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _sendingUserId = null;

          // Firestore'daki güncel istek durumlarını al.
          _matchesFuture = _findMatches();
        });
      }
    }
  }

  // Uyum puanına göre renk belirler.
  Color _getScoreColor(double score) {
    if (score >= 80) {
      return Colors.teal;
    }

    if (score >= 60) {
      return Colors.orange;
    }

    return Colors.red;
  }

  // Detaylı uyum analizi ekranını açar.
  void _openMatchDetail(_MatchedRoommate match) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RoommateDetailScreen(
          myPreferences: widget.preferences,
          profile: match.profile,
          result: match.result,
        ),
      ),
    );
  }

  // Tanışma isteği butonunu oluşturur.
  Widget _buildRequestButton(
    _MatchedRoommate match,
    RoommateRequestStatus? status,
  ) {
    final isSending = _sendingUserId == match.profile.uid;

    String buttonText = 'Tanışma İsteği Gönder';
    IconData buttonIcon = Icons.person_add_outlined;

    if (isSending) {
      buttonText = 'İstek Gönderiliyor...';
      buttonIcon = Icons.hourglass_empty;
    } else if (status == RoommateRequestStatus.pending) {
      buttonText = 'İstek Gönderildi';
      buttonIcon = Icons.schedule;
    } else if (status == RoommateRequestStatus.accepted) {
      buttonText = 'İstek Kabul Edildi';
      buttonIcon = Icons.check_circle_outline;
    } else if (status == RoommateRequestStatus.rejected) {
      buttonText = 'İstek Reddedildi';
      buttonIcon = Icons.cancel_outlined;
    }

    return ElevatedButton.icon(
      onPressed: status != null || _sendingUserId != null
          ? null
          : () => _sendRequest(match),

      icon: Icon(buttonIcon),

      label: Text(buttonText),
    );
  }

  // Filtreleme arayüzü
  Widget _buildFilters() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                const Icon(Icons.tune, color: Colors.teal),

                const SizedBox(width: 8),

                const Expanded(
                  child: Text(
                    'Filtreler',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),

                TextButton(
                  onPressed: _clearFilters,
                  child: const Text('Temizle'),
                ),
              ],
            ),

            const SizedBox(height: 12),

            const Text('Minimum uyum oranı'),

            const SizedBox(height: 8),

            Wrap(
              spacing: 8,
              runSpacing: 8,

              children: [
                ChoiceChip(
                  label: const Text('Tümü'),
                  selected: _minimumScore == 0,

                  onSelected: (_) {
                    setState(() {
                      _minimumScore = 0;
                    });
                  },
                ),

                ChoiceChip(
                  label: const Text('%60 ve üzeri'),
                  selected: _minimumScore == 60,

                  onSelected: (_) {
                    setState(() {
                      _minimumScore = 60;
                    });
                  },
                ),

                ChoiceChip(
                  label: const Text('%80 ve üzeri'),
                  selected: _minimumScore == 80,

                  onSelected: (_) {
                    setState(() {
                      _minimumScore = 80;
                    });
                  },
                ),
              ],
            ),

            const SizedBox(height: 12),

            const Divider(),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,

              title: const Text('Sigara tercihimle uyumlu'),

              subtitle: const Text(
                'Yalnızca aynı sigara tercihine '
                'sahip kişileri göster.',
              ),

              value: _sameSmokingOnly,

              onChanged: (value) {
                setState(() {
                  _sameSmokingOnly = value;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  // Her eşleşme için kullanıcı kartı oluşturur.
  Widget _buildMatchCard(
    _MatchedRoommate match,
    RoommateRequestStatus? requestStatus,
  ) {
    final score = match.result.score;
    final color = _getScoreColor(score);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: Colors.teal.shade50,

                  child: Text(
                    match.profile.displayName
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
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        match.profile.displayName,

                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      Text(
                        match.result.compatibilityLevel,

                        style: TextStyle(color: color),
                      ),
                    ],
                  ),
                ),

                Text(
                  '%${score.toStringAsFixed(2)}',

                  style: TextStyle(
                    fontSize: 22,
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            LinearProgressIndicator(value: score / 100, color: color),

            const SizedBox(height: 16),

            // Detaylı uyum analizi butonu
            OutlinedButton.icon(
              onPressed: () => _openMatchDetail(match),

              icon: const Icon(Icons.analytics_outlined),

              label: const Text('Uyum Analizini Gör'),
            ),

            const SizedBox(height: 8),

            // Tanışma isteği butonu
            _buildRequestButton(match, requestStatus),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Uyumlu Ev Arkadaşları'),

        actions: [
          IconButton(
            onPressed: _sendingUserId != null ? null : _refreshMatches,

            icon: const Icon(Icons.refresh),

            tooltip: 'Sonuçları Yenile',
          ),
        ],
      ),

      body: SafeArea(
        child: FutureBuilder<_ResultsData>(
          future: _matchesFuture,

          builder: (context, snapshot) {
            // Yüklenme durumu
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            // Hata durumu
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    const Icon(Icons.error_outline, size: 50),

                    const SizedBox(height: 12),

                    const Text('Eşleşmeler yüklenemedi.'),

                    TextButton(
                      onPressed: _refreshMatches,
                      child: const Text('Tekrar Dene'),
                    ),
                  ],
                ),
              );
            }

            final data = snapshot.data;

            if (data == null || data.matches.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      const Icon(
                        Icons.people_outline,
                        size: 70,
                        color: Colors.teal,
                      ),

                      const SizedBox(height: 16),

                      const Text(
                        'Henüz eşleşme bulunamadı.',

                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),

                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Diğer kullanıcılar eşleşmeye '
                        'katıldığında burada görünecek.',

                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 16),

                      ElevatedButton(
                        onPressed: _refreshMatches,
                        child: const Text('Yenile'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final matches = data.matches;

            final filteredMatches = _filterMatches(matches);

            return ListView(
              padding: const EdgeInsets.all(20),

              children: [
                const Text(
                  'Sana Uygun Kişiler',

                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 8),

                Text('${matches.length} eşleşme bulundu.'),

                const SizedBox(height: 8),

                const Text('Sonuçlar uyum puanına göre sıralandı.'),

                const SizedBox(height: 20),

                _buildFilters(),

                const SizedBox(height: 16),

                Text(
                  '${filteredMatches.length} / '
                  '${matches.length} kişi gösteriliyor.',

                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 16),

                if (filteredMatches.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),

                      child: Column(
                        children: [
                          const Icon(
                            Icons.search_off,
                            size: 48,
                            color: Colors.grey,
                          ),

                          const SizedBox(height: 12),

                          const Text(
                            'Filtrelerine uygun '
                            'kullanıcı bulunamadı.',

                            textAlign: TextAlign.center,
                          ),

                          const SizedBox(height: 12),

                          TextButton(
                            onPressed: _clearFilters,

                            child: const Text('Filtreleri Temizle'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...filteredMatches.map(
                    (match) => _buildMatchCard(
                      match,
                      data.requestStatuses[match.profile.uid],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
