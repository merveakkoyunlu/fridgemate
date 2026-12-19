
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

class _MatchedRoommate {
  final RoommateProfile profile;
  final RoommateMatchResult result;

  const _MatchedRoommate({
    required this.profile,
    required this.result,
  });
}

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

  double _minimumScore = 0;
  bool _sameSmokingOnly = false;

  // Açılır-kapanır alanlar
  bool _searchSummaryExpanded = false;
  bool _filtersExpanded = false;

  String? _sendingUserId;

  static const Color primary = Color(0xFF7057C5);
  static const Color background = Color(0xFFF5F3FC);
  static const Color softLavender = Color(0xFFEEE8FC);
  static const Color textPrimary = Color(0xFF292638);
  static const Color textSecondary = Color(0xFF777485);
  static const Color border = Color(0xFFE8E5EF);

  @override
  void initState() {
    super.initState();
    _matchesFuture = _findMatches();
  }

  // Kullanıcıları getirir ve eşleşme puanlarını hesaplar.
  Future<_ResultsData> _findMatches() async {
    final mySearchPreferences =
    await _roommateService.getSearchPreferences();

    if (mySearchPreferences == null) {
      throw StateError(
        'Arama tercihleri tamamlanmamış.',
      );
    }

    final profiles =
    await _roommateService.getAvailableProfiles();

    final outgoingRequests =
    await _requestService.getOutgoingRequests();

    final matches = <_MatchedRoommate>[];

    for (final profile in profiles) {
      final candidatePreferences =
          profile.searchPreferences;

      if (candidatePreferences == null) {
        continue;
      }

      final isCompatible =
      RoommateSearchFilter.isCompatible(
        mySearchPreferences,
        candidatePreferences,
      );

      if (!isCompatible) {
        continue;
      }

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

    matches.sort(
          (a, b) => b.result.score.compareTo(a.result.score),
    );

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

  // Ek filtreler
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

  void _clearFilters() {
    setState(() {
      _minimumScore = 0;
      _sameSmokingOnly = false;
    });
  }

  void _refreshMatches() {
    if (_sendingUserId != null) return;

    setState(() {
      _matchesFuture = _findMatches();
    });
  }

  // Tanışma isteği gönderme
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

  Color _getScoreColor(double score) {
    if (score >= 80) {
      return const Color(0xFF168B70);
    }

    if (score >= 60) {
      return const Color(0xFFD49A35);
    }

    return const Color(0xFFE05252);
  }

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

  String _getHousingStatus(HousingStatus status) {
    return status == HousingStatus.hasHome
        ? 'Evi var, ev arkadaşı arıyor.'
        : 'Ev ve ev arkadaşı arıyor.';
  }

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

  // İstek butonu
  Widget _buildRequestButton(
      _MatchedRoommate match,
      RoommateRequestStatus? status,
      ) {
    final isSending =
        _sendingUserId == match.profile.uid;

    String buttonText = 'İstek Gönder';

    IconData buttonIcon = Icons.person_add_outlined;

    if (isSending) {
      buttonText = 'Gönderiliyor';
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
      icon: Icon(buttonIcon, size: 17),
      label: Text(
        buttonText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFE6E5EA),
        disabledForegroundColor: textSecondary,
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
    );
  }

  // Üst karşılama alanı
  Widget _buildHeader(int count) {
    return Container(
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
            right: -10,
            top: -12,
            child: Icon(
              Icons.people_alt_outlined,
              size: 110,
              color: primary.withValues(alpha: 0.10),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sana uygun kişiler',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF40346F),
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Yaşam alışkanlıklarına göre sıralandı.',
                style: TextStyle(
                  fontSize: 13,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.people_outline,
                      size: 17,
                      color: primary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      '$count uygun aday',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: primary,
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

  // Açılır kapanır arama kriterleri
  Widget _buildSearchSummary(
      RoommateSearchPreferences preferences,
      ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _searchSummaryExpanded =
                !_searchSummaryExpanded;
              });
            },
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: softLavender,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.location_on_outlined,
                      color: primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Arama kriterlerin',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_getLocation(preferences)} · '
                              '${preferences.minBudget} - '
                              '${preferences.maxBudget} TL',
                          style: const TextStyle(
                            fontSize: 12,
                            color: textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _searchSummaryExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: primary,
                  ),
                ],
              ),
            ),
          ),
          if (_searchSummaryExpanded) ...[
            const Divider(height: 1, color: border),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoRow(
                    Icons.location_on_outlined,
                    'Konum: ${_getLocation(preferences)}',
                  ),
                  _buildInfoRow(
                    Icons.account_balance_wallet_outlined,
                    'Kira bütçesi: ${preferences.minBudget} - '
                        '${preferences.maxBudget} TL',
                  ),
                  _buildInfoRow(
                    Icons.home_outlined,
                    preferences.housingStatus ==
                        HousingStatus.hasHome
                        ? 'Evim var, ev arkadaşı arıyorum.'
                        : 'Ev ve ev arkadaşı arıyorum.',
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Yalnızca konum, bütçe ve ev arama '
                        'durumuna uygun kişiler gösterilir.',
                    style: TextStyle(
                      fontSize: 11,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Açılır kapanır ek filtreler
  Widget _buildFilters() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _filtersExpanded = !_filtersExpanded;
              });
            },
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 15,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.tune,
                    color: primary,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Ek filtreler',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _clearFilters,
                    child: const Text(
                      'Temizle',
                      style: TextStyle(color: primary),
                    ),
                  ),
                  Icon(
                    _filtersExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: primary,
                  ),
                ],
              ),
            ),
          ),
          if (_filtersExpanded) ...[
            const Divider(height: 1, color: border),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Minimum uyum oranı',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildFilterChip('Tümü', 0),
                      _buildFilterChip('%60 ve üzeri', 60),
                      _buildFilterChip('%80 ve üzeri', 80),
                    ],
                  ),
                  const Divider(height: 25),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: primary,
                    title: const Text(
                      'Sigara tercihimle uyumlu',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Yalnızca aynı sigara tercihine '
                          'sahip kişileri göster.',
                      style: TextStyle(fontSize: 12),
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
          ],
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, double value) {
    final selected = _minimumScore == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: softLavender,
      checkmarkColor: primary,
      labelStyle: TextStyle(
        color: selected ? primary : textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(
          color: selected ? softLavender : border,
        ),
      ),
      onSelected: (_) {
        setState(() {
          _minimumScore = value;
        });
      },
    );
  }

  // Bilgi satırı
  Widget _buildInfoRow(
      IconData icon,
      String text,
      ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Icon(
            icon,
            size: 19,
            color: const Color(0xFF168B80),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Dairesel uyum göstergesi
  Widget _buildScoreIndicator(double score) {
    final color = _getScoreColor(score);

    final progress =
    (score / 100).clamp(0.0, 1.0).toDouble();

    return SizedBox(
      width: 62,
      height: 62,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 57,
            height: 57,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 5,
              backgroundColor: softLavender,
              valueColor: AlwaysStoppedAnimation<Color>(
                color,
              ),
              strokeCap: StrokeCap.round,
            ),
          ),
          Text(
            '%${score.toStringAsFixed(0)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // Eşleşme kartı
  Widget _buildMatchCard(
      _MatchedRoommate match,
      RoommateRequestStatus? requestStatus,
      ) {
    final score = match.result.score;
    final color = _getScoreColor(score);

    final candidate = match.profile.searchPreferences!;

    final displayName =
    match.profile.displayName.trim().isEmpty
        ? '?'
        : match.profile.displayName.trim();

    final initial = displayName[0].toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Kullanıcı başlığı
          Row(
            children: [
              Container(
                width: 49,
                height: 49,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2F3F0),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF168B80),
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
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      match.result.compatibilityLevel,
                      style: TextStyle(
                        fontSize: 12,
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _buildScoreIndicator(score),
            ],
          ),

          const SizedBox(height: 14),

          // Uyum çubuğu
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: (score / 100)
                  .clamp(0.0, 1.0)
                  .toDouble(),
              minHeight: 5,
              backgroundColor: softLavender,
              valueColor:
              AlwaysStoppedAnimation<Color>(color),
            ),
          ),

          const SizedBox(height: 15),

          _buildInfoRow(
            Icons.location_on_outlined,
            _getLocation(candidate),
          ),

          _buildInfoRow(
            Icons.account_balance_wallet_outlined,
            '${candidate.minBudget} - '
                '${candidate.maxBudget} TL / ay',
          ),

          _buildInfoRow(
            Icons.home_outlined,
            _getHousingStatus(candidate.housingStatus),
          ),

          const Divider(height: 22, color: border),

          // Butonlar
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openMatchDetail(match),
                  icon: const Icon(
                    Icons.analytics_outlined,
                    size: 17,
                  ),
                  label: const Text(
                    'Uyum Analizi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    side: const BorderSide(
                      color: primary,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _buildRequestButton(
                  match,
                  requestStatus,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Sonuç bulunamadığında
  Widget _buildEmptyState({
    required bool hasBaseMatches,
  }) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off,
            size: 55,
            color: primary,
          ),
          const SizedBox(height: 15),
          const Text(
            'Uygun kullanıcı bulunamadı.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            hasBaseMatches
                ? 'Seçtiğin ek filtrelere uygun '
                'kullanıcı bulunamadı.'
                : 'Konum, bütçe ve ev arama '
                'tercihlerine uygun aday henüz bulunmuyor.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          if (hasBaseMatches)
            TextButton(
              onPressed: _clearFilters,
              child: const Text('Ek Filtreleri Temizle'),
            )
          else
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Arama Tercihlerine Dön'),
            ),
          TextButton(
            onPressed: _refreshMatches,
            child: const Text('Yenile'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: const Text(
          'Uyumlu Ev Arkadaşları',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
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
            if (snapshot.connectionState ==
                ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(
                  color: primary,
                ),
              );
            }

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
                      child: const Text('Tekrar Dene'),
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
              padding: const EdgeInsets.fromLTRB(
                18, 12, 18, 25,
              ),
              children: [
                // Üst karşılama alanı
                _buildHeader(matches.length),

                const SizedBox(height: 16),

                // Arama kriterleri
                _buildSearchSummary(
                  data.searchPreferences,
                ),

                const SizedBox(height: 12),

                // Ek filtreler
                if (matches.isNotEmpty)
                  _buildFilters(),

                const SizedBox(height: 20),

                // Sonuç başlığı
                if (matches.isNotEmpty) ...[
                  Row(
                    children: [
                      const Text(
                        'Eşleşmeler',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: softLavender,
                          borderRadius:
                          BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${filteredMatches.length} / '
                              '${matches.length} kişi',
                          style: const TextStyle(
                            fontSize: 11,
                            color: primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],

                // Eşleşme kartları
                if (filteredMatches.isEmpty)
                  _buildEmptyState(
                    hasBaseMatches: matches.isNotEmpty,
                  )
                else
                  ...filteredMatches.map(
                        (match) => _buildMatchCard(
                      match,
                      data.requestStatuses[
                      match.profile.uid
                      ],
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
