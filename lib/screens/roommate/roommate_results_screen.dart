
import 'package:material_ui/material_ui.dart';

import '../../algorithms/roommate_matching.dart';
import '../../algorithms/roommate_search_filter.dart';
import '../../data/turkey_locations.dart';

import '../../models/lifestyle_preferences.dart';
import '../../models/roommate_profile.dart';
import '../../models/roommate_request.dart';
import '../../models/roommate_search_preferences.dart';

import '../../services/roommate_service.dart';
import '../../services/roommate_request_service.dart';

import 'roommate_detail_screen.dart';

// Kullanıcı profili ve hesaplanan eşleşme sonucu
class _MatchedRoommate {
  final RoommateProfile profile;
  final RoommateMatchResult result;

  const _MatchedRoommate({
    required this.profile,
    required this.result,
  });
}

// Eşleşme sonuçları ve gönderilen isteklerin durumları
class _ResultsData {
  final List<_MatchedRoommate> matches;

  final Map<String, RoommateRequestStatus> requestStatuses;

  final RoommateSearchPreferences searchPreferences;

  const _ResultsData({
    required this.matches,
    required this.requestStatuses,
    required this.searchPreferences,
  });
}

class RoommateResultsScreen extends StatefulWidget {
  final LifestylePreferences preferences;

  const RoommateResultsScreen({
    super.key,
    required this.preferences,
  });

  @override
  State<RoommateResultsScreen> createState() =>
      _RoommateResultsScreenState();
}

class _RoommateResultsScreenState
    extends State<RoommateResultsScreen> {

  final RoommateService _roommateService =
  RoommateService();

  final RoommateRequestService _requestService =
  RoommateRequestService();

  late Future<_ResultsData> _matchesFuture;

  // Ek filtreler
  double _minimumScore = 0;
  bool _sameSmokingOnly = false;

  String? _sendingUserId;

  @override
  void initState() {
    super.initState();
    _matchesFuture = _findMatches();
  }

  // Kullanıcıları getirir, filtreler ve puanlarını hesaplar.
  Future<_ResultsData> _findMatches() async {

    // Kendi konum ve bütçe tercihlerimizi getir.
    final mySearchPreferences =
    await _roommateService.getSearchPreferences();

    if (mySearchPreferences == null) {
      throw StateError(
        'Arama tercihleri tamamlanmamış.',
      );
    }

    // Eşleşmeye açık kullanıcıları getir.
    final profiles =
    await _roommateService.getAvailableProfiles();

    final outgoingRequests =
    await _requestService.getOutgoingRequests();

    final matches = <_MatchedRoommate>[];

    for (final profile in profiles) {

      final candidatePreferences =
          profile.searchPreferences;

      // Arama tercihleri eksik kullanıcıları atla.
      if (candidatePreferences == null) {
        continue;
      }

      // YENİ: Konum, bütçe ve ev durumu kontrolü
      final isCompatible =
      RoommateSearchFilter.isCompatible(
        mySearchPreferences,
        candidatePreferences,
      );

      // Filtreyi geçemeyen kişileri listeleme.
      if (!isCompatible) {
        continue;
      }

      // Filtreyi geçen kişiler için yaşam uyumunu hesapla.
      final result = RoommateMatching.calculate(
        widget.preferences,
        profile.preferences,
      );

      matches.add(
        _MatchedRoommate(
          profile: profile,
          result: result,
        ),
      );
    }

    // Uyum puanına göre büyükten küçüğe sırala.
    matches.sort(
          (a, b) => b.result.score.compareTo(
        a.result.score,
      ),
    );

    // Gönderilen tanışma isteklerinin durumları
    final requestStatuses =
    <String, RoommateRequestStatus>{
      for (final request in outgoingRequests)
        request.receiverId: request.status,
    };

    return _ResultsData(
      matches: matches,
      requestStatuses: requestStatuses,
      searchPreferences: mySearchPreferences,
    );
  }

  // Minimum puan ve sigara filtrelerini uygular.
  List<_MatchedRoommate> _filterMatches(
      List<_MatchedRoommate> matches,
      ) {
    return matches.where((match) {

      final scoreMatches =
          match.result.score >= _minimumScore;

      final smokingMatches =
          !_sameSmokingOnly ||
              match.profile.preferences.smoking ==
                  widget.preferences.smoking;

      return scoreMatches && smokingMatches;

    }).toList();
  }

  // Ek filtreleri sıfırlar.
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
  Future<void> _sendRequest(
      _MatchedRoommate match,
      ) async {
    if (_sendingUserId != null) return;

    final receiverId = match.profile.uid;

    setState(() {
      _sendingUserId = receiverId;
    });

    try {
      await _requestService.sendRequest(
        receiverId: receiverId,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${match.profile.displayName} adlı '
                'kullanıcıya tanışma isteği gönderildi.',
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

  // Şehir ve ilçe bilgisini metne dönüştürür.
  String _getLocation(
      RoommateSearchPreferences preferences,
      ) {
    final city =
        TurkeyLocations.cities[preferences.cityCode] ??
            preferences.cityCode.toString();

    final district =
        preferences.district ?? 'Tüm ilçeler';

    return '$city, $district';
  }

  // Ev arama durumunu metne dönüştürür.
  String _getHousingStatus(
      HousingStatus status,
      ) {
    return status == HousingStatus.hasHome
        ? 'Evi var, ev arkadaşı arıyor.'
        : 'Ev ve ev arkadaşı arıyor.';
  }

  // Detaylı uyum analizi ekranını açar.
  void _openMatchDetail(
      _MatchedRoommate match,
      ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            RoommateDetailScreen(
              myPreferences: widget.preferences,
              profile: match.profile,
              result: match.result,
            ),
      ),
    );
  }

  // Tanışma isteği butonu
  Widget _buildRequestButton(
      _MatchedRoommate match,
      RoommateRequestStatus? status,
      ) {
    final isSending =
        _sendingUserId == match.profile.uid;

    String buttonText = 'Tanışma İsteği Gönder';

    IconData buttonIcon =
        Icons.person_add_outlined;

    if (isSending) {
      buttonText = 'İstek Gönderiliyor...';
      buttonIcon = Icons.hourglass_empty;
    } else if (
    status == RoommateRequestStatus.pending) {
      buttonText = 'İstek Gönderildi';
      buttonIcon = Icons.schedule;
    } else if (
    status == RoommateRequestStatus.accepted) {
      buttonText = 'İstek Kabul Edildi';
      buttonIcon = Icons.check_circle_outline;
    } else if (
    status == RoommateRequestStatus.rejected) {
      buttonText = 'İstek Reddedildi';
      buttonIcon = Icons.cancel_outlined;
    }

    return ElevatedButton.icon(
      onPressed:
      status != null || _sendingUserId != null
          ? null
          : () => _sendRequest(match),

      icon: Icon(buttonIcon),

      label: Text(buttonText),
    );
  }

  // YENİ: Kullanıcının arama tercihlerini gösterir.
  Widget _buildSearchSummary(
      RoommateSearchPreferences preferences,
      ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [
            const Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  color: Colors.teal,
                ),

                SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'Arama Kriterlerin',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Text(
              'Konum: ${_getLocation(preferences)}',
            ),

            const SizedBox(height: 6),

            Text(
              'Kira bütçesi: '
                  '${preferences.minBudget} - '
                  '${preferences.maxBudget} TL',
            ),

            const SizedBox(height: 6),

            Text(
              preferences.housingStatus ==
                  HousingStatus.hasHome
                  ? 'Evim var, ev arkadaşı arıyorum.'
                  : 'Ev ve ev arkadaşı arıyorum.',
            ),

            const SizedBox(height: 12),

            const Text(
              'Yalnızca konum, bütçe ve ev arama '
                  'durumuna uygun kişiler gösterilir.',

              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  // Ek filtreleme arayüzü
  Widget _buildFilters() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                const Icon(
                  Icons.tune,
                  color: Colors.teal,
                ),

                const SizedBox(width: 8),

                const Expanded(
                  child: Text(
                    'Ek Filtreler',

                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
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

            const Divider(),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,

              title: const Text(
                'Sigara tercihimle uyumlu',
              ),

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

  // Aday bilgilerini gösteren satır
  Widget _buildInfoRow(
      IconData icon,
      String text,
      ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),

      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: Colors.teal,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(text),
          ),
        ],
      ),
    );
  }

  // Her eşleşme için kullanıcı kartı
  Widget _buildMatchCard(
      _MatchedRoommate match,
      RoommateRequestStatus? requestStatus,
      ) {
    final score = match.result.score;
    final color = _getScoreColor(score);

    final candidate =
    match.profile.searchPreferences!;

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
                    crossAxisAlignment:
                    CrossAxisAlignment.start,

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

                        style: TextStyle(
                          color: color,
                        ),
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

            LinearProgressIndicator(
              value: score / 100,
              color: color,
            ),

            const SizedBox(height: 16),

            // YENİ: Adayın konum bilgisi
            _buildInfoRow(
              Icons.location_on_outlined,
              _getLocation(candidate),
            ),

            // YENİ: Adayın kira bütçesi
            _buildInfoRow(
              Icons.account_balance_wallet_outlined,
              '${candidate.minBudget} - '
                  '${candidate.maxBudget} TL / ay',
            ),

            // YENİ: Ev arama durumu
            _buildInfoRow(
              Icons.home_outlined,
              _getHousingStatus(
                candidate.housingStatus,
              ),
            ),

            const Divider(),

            const SizedBox(height: 8),

            // Detaylı uyum analizi
            OutlinedButton.icon(
              onPressed: () =>
                  _openMatchDetail(match),

              icon: const Icon(
                Icons.analytics_outlined,
              ),

              label: const Text(
                'Uyum Analizini Gör',
              ),
            ),

            const SizedBox(height: 8),

            // Tanışma isteği
            _buildRequestButton(
              match,
              requestStatus,
            ),
          ],
        ),
      ),
    );
  }

  // Eşleşme bulunamadığında gösterilir.
  Widget _buildEmptyState({
    required bool hasBaseMatches,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          children: [
            const Icon(
              Icons.search_off,
              size: 60,
              color: Colors.teal,
            ),

            const SizedBox(height: 16),

            const Text(
              'Uygun kullanıcı bulunamadı.',

              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),

              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 12),

            Text(
              hasBaseMatches
                  ? 'Seçtiğin ek filtrelere uygun '
                  'kullanıcı bulunamadı.'
                  : 'Konum, bütçe ve ev arama '
                  'tercihlerine uygun aday '
                  'henüz bulunmuyor. Arama '
                  'tercihlerini düzenleyebilirsin.',

              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            if (hasBaseMatches)
              TextButton(
                onPressed: _clearFilters,
                child: const Text(
                  'Ek Filtreleri Temizle',
                ),
              )
            else
              OutlinedButton(
                onPressed: () =>
                    Navigator.pop(context),

                child: const Text(
                  'Arama Tercihlerine Dön',
                ),
              ),

            TextButton(
              onPressed: _refreshMatches,
              child: const Text('Yenile'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Uyumlu Ev Arkadaşları',
        ),

        actions: [
          IconButton(
            onPressed: _sendingUserId != null
                ? null
                : _refreshMatches,

            icon: const Icon(Icons.refresh),

            tooltip: 'Sonuçları Yenile',
          ),
        ],
      ),

      body: SafeArea(
        child: FutureBuilder<_ResultsData>(
          future: _matchesFuture,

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
                      'Eşleşmeler yüklenemedi.',
                    ),

                    TextButton(
                      onPressed: _refreshMatches,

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
                  'Eşleşme verileri bulunamadı.',
                ),
              );
            }

            final matches = data.matches;

            final filteredMatches =
            _filterMatches(matches);

            return ListView(
              padding: const EdgeInsets.all(20),

              children: [
                const Text(
                  'Sana Uygun Kişiler',

                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  '${matches.length} uygun aday bulundu.',
                ),

                const SizedBox(height: 8),

                const Text(
                  'Adaylar yaşam alışkanlığı uyum '
                      'puanına göre sıralandı.',
                ),

                const SizedBox(height: 16),

                // Arama tercihleri
                _buildSearchSummary(
                  data.searchPreferences,
                ),

                const SizedBox(height: 16),

                if (matches.isNotEmpty) ...[
                  _buildFilters(),

                  const SizedBox(height: 16),

                  Text(
                    '${filteredMatches.length} / '
                        '${matches.length} kişi gösteriliyor.',

                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 16),
                ],

                // Uygun aday yoksa
                if (filteredMatches.isEmpty)
                  _buildEmptyState(
                    hasBaseMatches:
                    matches.isNotEmpty,
                  )
                else
                  ...filteredMatches.map(
                        (match) => _buildMatchCard(
                      match,
                      data.requestStatuses[
                      match.profile.uid],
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
