import 'package:material_ui/material_ui.dart';

import '../algorithms/fairness_score.dart';
import 'fairness_score_card.dart';

class FairnessScoreSection extends StatefulWidget {
  final String houseId;
  final String currentUserId;

  final Stream<FairnessScoreResult> Function(String houseId) watchFairnessScore;

  const FairnessScoreSection({
    super.key,
    required this.houseId,
    required this.currentUserId,
    required this.watchFairnessScore,
  });

  @override
  State<FairnessScoreSection> createState() => _FairnessScoreSectionState();
}

class _FairnessScoreSectionState extends State<FairnessScoreSection> {
  late Stream<FairnessScoreResult> _scoreStream;

  // ==================================================
  // 1. VERI AKISINI BASLATMA
  // ==================================================

  @override
  void initState() {
    super.initState();

    _initializeStream();
  }

  void _initializeStream() {
    try {
      _scoreStream = widget.watchFairnessScore(widget.houseId);
    } catch (error, stackTrace) {
      _scoreStream = Stream<FairnessScoreResult>.error(error, stackTrace);
    }
  }

  // Ev veya veri kaynagi degisirse eski akis kullanilmaz.
  @override
  void didUpdateWidget(covariant FairnessScoreSection oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.houseId != widget.houseId ||
        oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.watchFairnessScore != widget.watchFairnessScore) {
      _initializeStream();
    }
  }

  // ==================================================
  // 2. YENIDEN BAGLANMA
  // ==================================================

  void _retry() {
    setState(() {
      _initializeStream();
    });
  }

  // ==================================================
  // 3. YUKLENME DURUMU
  // ==================================================

  Widget _buildLoading(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      key: const ValueKey('fairness-score-loading'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              'Haftalık Adalet Skoru',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 24),

            const CircularProgressIndicator(),

            const SizedBox(height: 16),

            Text(
              'Haftalık katkılar hesaplanıyor...',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // 4. HATA DURUMU
  // ==================================================

  Widget _buildError(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      key: const ValueKey('fairness-score-error'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error, size: 40),

            const SizedBox(height: 12),

            Text(
              'Adalet Skoru Yüklenemedi',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 8),

            Text(
              'Haftalık katkı bilgileri alınamadı. '
              'Lütfen bağlantınızı kontrol edip tekrar deneyin.',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            FilledButton.icon(
              key: const ValueKey('fairness-score-retry'),
              onPressed: _retry,
              icon: const Icon(Icons.refresh),
              label: const Text('Tekrar Dene'),
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // 5. CANLI ADALET SKORU
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<FairnessScoreResult>(
      key: ObjectKey(_scoreStream),
      stream: _scoreStream,

      builder: (context, snapshot) {
        // Veri kaynaginda hata olusmasi.
        if (snapshot.hasError) {
          return _buildError(context);
        }

        // Ilk verinin beklenmesi.
        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.none) {
          return _buildLoading(context);
        }

        final result = snapshot.data;

        // Veri akisi sonuc uretmeden kapandiysa.
        if (result == null) {
          return _buildError(context);
        }

        // Farkli eve ait sonuclar gosterilmez.
        if (result.houseId != widget.houseId) {
          return _buildError(context);
        }

        // Basarili sonuc veya veri yok durumu.
        return FairnessScoreCard(
          result: result,
          currentUserId: widget.currentUserId,
        );
      },
    );
  }
}
