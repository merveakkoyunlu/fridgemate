import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fridgemate/algorithms/fairness_score.dart';
import 'package:fridgemate/widgets/fairness_score_card.dart';

FairnessScoreResult _createResult({
  bool hasData = true,
  bool hasMembers = true,
}) {
  return FairnessScoreResult(
    houseId: 'house-1',
    referenceTime: DateTime(2026, 12, 12, 12),
    weekStart: DateTime(2026, 12, 7),
    weekEndExclusive: DateTime(2026, 12, 14),
    totalCompletedWeight: hasData && hasMembers ? 12 : 0,
    score: hasData && hasMembers ? 100 * (2 / 3) : null,
    members: hasMembers
        ? [
            FairnessMemberResult(
              userId: 'A',
              displayName: 'Uye A',
              completedWeight: hasData ? 8 : 0,
              actualShare: hasData ? 8 / 12 : null,
              idealShare: 1 / 3,
            ),
            FairnessMemberResult(
              userId: 'B',
              displayName: 'Uye B',
              completedWeight: hasData ? 4 : 0,
              actualShare: hasData ? 4 / 12 : null,
              idealShare: 1 / 3,
            ),
            FairnessMemberResult(
              userId: 'C',
              displayName: 'Uye C',
              completedWeight: 0,
              actualShare: hasData ? 0.0 : null,
              idealShare: 1 / 3,
            ),
          ]
        : [],
  );
}

Future<void> _pumpCard(
  WidgetTester tester, {
  required FairnessScoreResult result,
  String? currentUserId,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: FairnessScoreCard(
            result: result,
            currentUserId: currentUserId,
          ),
        ),
      ),
    ),
  );

  await tester.pump();
}

void main() {
  group('FairnessScoreCard', () {
    testWidgets('Kart basligi dogru gosterilir', (tester) async {
      await _pumpCard(tester, result: _createResult());

      expect(find.text('Haftalık Adalet Skoru'), findsOneWidget);

      expect(find.byKey(const ValueKey('fairness-score-card')), findsOneWidget);
    });

    testWidgets('Haftalik tarih araligi dogru gosterilir', (tester) async {
      await _pumpCard(tester, result: _createResult());

      expect(find.text('07.12.2026 – 13.12.2026'), findsOneWidget);
    });

    testWidgets('Adalet skoru yuzdelik olarak gosterilir', (tester) async {
      await _pumpCard(tester, result: _createResult());

      final scoreFinder = find.byKey(const ValueKey('fairness-score-value'));

      expect(scoreFinder, findsOneWidget);

      final scoreText = tester.widget<Text>(scoreFinder);

      expect(scoreText.data, '%66,7');

      expect(find.text('Haftalık katkı dengesi'), findsOneWidget);
    });

    testWidgets('Toplam ve ideal katki puanlari gosterilir', (tester) async {
      await _pumpCard(tester, result: _createResult());

      expect(find.text('Toplam katkı'), findsOneWidget);

      expect(find.text('12 puan'), findsOneWidget);

      expect(find.text('İdeal kişi başı katkı'), findsOneWidget);

      expect(find.text('4 puan'), findsNWidgets(2));
    });

    testWidgets('Butun ev uyeleri gosterilir', (tester) async {
      await _pumpCard(tester, result: _createResult());

      expect(find.text('Uye A'), findsOneWidget);
      expect(find.text('Uye B'), findsOneWidget);
      expect(find.text('Uye C'), findsOneWidget);

      for (final userId in ['A', 'B', 'C']) {
        expect(find.byKey(ValueKey('fairness-member-$userId')), findsOneWidget);
      }
    });

    testWidgets('Mevcut kullanici Siz etiketiyle gosterilir', (tester) async {
      await _pumpCard(tester, result: _createResult(), currentUserId: 'A');

      expect(find.text('Uye A (Siz)'), findsOneWidget);

      expect(find.text('Uye B (Siz)'), findsNothing);

      expect(find.text('Uye C (Siz)'), findsNothing);
    });

    testWidgets('Uye bazli gercek ve ideal katki oranlari dogrudur', (
      tester,
    ) async {
      await _pumpCard(tester, result: _createResult());

      expect(find.text('Gerçek: %66,7'), findsOneWidget);

      expect(find.text('Gerçek: %33,3'), findsOneWidget);

      expect(find.text('Gerçek: %0'), findsOneWidget);

      expect(find.text('İdeal: %33,3'), findsNWidgets(3));
    });

    testWidgets('Tamamlanan gorev yoksa Veri Yok gosterilir', (tester) async {
      await _pumpCard(tester, result: _createResult(hasData: false));

      expect(find.text('Veri Yok'), findsOneWidget);

      expect(
        find.text('Bu hafta henüz tamamlanan görev bulunmuyor.'),
        findsOneWidget,
      );

      expect(find.byKey(const ValueKey('fairness-score-value')), findsNothing);

      expect(find.text('Gerçek: —'), findsNWidgets(3));

      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('Ev uyesi yoksa uygun mesaj gosterilir', (tester) async {
      await _pumpCard(
        tester,
        result: _createResult(hasData: false, hasMembers: false),
      );

      expect(find.text('Veri Yok'), findsOneWidget);

      expect(find.text('Henüz ev üyesi bilgisi bulunmuyor.'), findsOneWidget);

      expect(find.text('Gösterilecek ev üyesi bulunmuyor.'), findsOneWidget);
    });

    testWidgets('Katki gostergelerinin degerleri dogrudur', (tester) async {
      await _pumpCard(tester, result: _createResult());

      final indicators = tester
          .widgetList<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          )
          .toList();

      expect(indicators, hasLength(4));

      expect(indicators[0].value, closeTo(2 / 3, 0.001));

      expect(indicators[1].value, closeTo(8 / 12, 0.001));

      expect(indicators[2].value, closeTo(4 / 12, 0.001));

      expect(indicators[3].value, 0);
    });

    testWidgets('Algoritma aciklamasi kullaniciya gosterilir', (tester) async {
      await _pumpCard(tester, result: _createResult());

      expect(
        find.textContaining('100 puan eşit katkıyı ifade eder.'),
        findsOneWidget,
      );

      expect(
        find.textContaining('Katkı çubuklarındaki çizgi ideal payı gösterir.'),
        findsOneWidget,
      );
    });

    testWidgets('Kart olusturulurken arayuz hatasi olusmaz', (tester) async {
      await _pumpCard(tester, result: _createResult(), currentUserId: 'A');

      expect(tester.takeException(), isNull);
    });
  });
}
