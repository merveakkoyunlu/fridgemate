import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fridgemate/algorithms/fairness_score.dart';
import 'package:fridgemate/widgets/fairness_score_card.dart';
import 'package:fridgemate/widgets/fairness_score_section.dart';

FairnessScoreResult _createResult({
  String houseId = 'house-1',
  bool hasData = true,
  bool balanced = false,
}) {
  final firstWeight = hasData ? 4 : 0;
  final secondWeight = hasData && balanced ? 4 : 0;

  final totalWeight = firstWeight + secondWeight;

  return FairnessScoreResult(
    houseId: houseId,
    referenceTime: DateTime(2026, 12, 12, 12),
    weekStart: DateTime(2026, 12, 7),
    weekEndExclusive: DateTime(2026, 12, 14),
    totalCompletedWeight: totalWeight,
    score: hasData ? (balanced ? 100.0 : 50.0) : null,
    members: [
      FairnessMemberResult(
        userId: 'A',
        displayName: 'Uye A',
        completedWeight: firstWeight,
        actualShare: totalWeight == 0 ? null : firstWeight / totalWeight,
        idealShare: 0.5,
      ),
      FairnessMemberResult(
        userId: 'B',
        displayName: 'Uye B',
        completedWeight: secondWeight,
        actualShare: totalWeight == 0 ? null : secondWeight / totalWeight,
        idealShare: 0.5,
      ),
    ],
  );
}

class _ScoreSource {
  int cancelCount = 0;

  late final StreamController<FairnessScoreResult> controller =
      StreamController<FairnessScoreResult>.broadcast(
        onCancel: () {
          cancelCount++;
        },
      );

  Stream<FairnessScoreResult> get stream => controller.stream;

  void emit(FairnessScoreResult result) {
    controller.add(result);
  }

  void emitError(Object error) {
    controller.addError(error);
  }

  void close() {
    if (!controller.isClosed) {
      unawaited(controller.close());
    }
  }
}

class _Fixture {
  final sources = <_ScoreSource>[];

  final requestedHouseIds = <String>[];

  _ScoreSource createSource() {
    final source = _ScoreSource();

    sources.add(source);

    return source;
  }

  Stream<FairnessScoreResult> watch(String houseId) {
    final index = requestedHouseIds.length;

    requestedHouseIds.add(houseId);

    if (index >= sources.length) {
      throw StateError('Test veri kaynagi bulunamadi.');
    }

    return sources[index].stream;
  }

  Future<void> mount(
    WidgetTester tester, {
    String houseId = 'house-1',
    String currentUserId = 'A',
    Stream<FairnessScoreResult> Function(String)? watchFairnessScore,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: FairnessScoreSection(
              houseId: houseId,
              currentUserId: currentUserId,
              watchFairnessScore: watchFairnessScore ?? watch,
            ),
          ),
        ),
      ),
    );

    await tester.pump();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());

    await tester.pump();
  }

  Future<void> dispose(WidgetTester tester) async {
    await unmount(tester);

    for (final source in sources) {
      source.close();
    }

    await tester.pump();
  }
}

void _sectionTest(
  String description,
  Future<void> Function(WidgetTester tester, _Fixture fixture) body,
) {
  testWidgets(description, (tester) async {
    final fixture = _Fixture();

    try {
      await body(tester, fixture);
    } finally {
      await fixture.dispose(tester);
    }
  });
}

void main() {
  group('FairnessScoreSection', () {
    _sectionTest('Ilk veri gelene kadar yuklenme gosterilir', (
      tester,
      fixture,
    ) async {
      fixture.createSource();

      await fixture.mount(tester);

      expect(
        find.byKey(const ValueKey('fairness-score-loading')),
        findsOneWidget,
      );

      expect(find.text('Haftalık katkılar hesaplanıyor...'), findsOneWidget);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      expect(find.byType(FairnessScoreCard), findsNothing);

      expect(fixture.requestedHouseIds, ['house-1']);
    });

    _sectionTest('Basarili sonuc geldiginde adalet karti gosterilir', (
      tester,
      fixture,
    ) async {
      final source = fixture.createSource();

      await fixture.mount(tester);

      source.emit(_createResult());

      await tester.pump();

      expect(find.byType(FairnessScoreCard), findsOneWidget);

      expect(find.text('%50'), findsOneWidget);

      expect(find.text('Uye A (Siz)'), findsOneWidget);

      expect(
        find.byKey(const ValueKey('fairness-score-loading')),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    });

    _sectionTest('Tamamlanan gorev yoksa Veri Yok gosterilir', (
      tester,
      fixture,
    ) async {
      final source = fixture.createSource();

      await fixture.mount(tester);

      source.emit(_createResult(hasData: false));

      await tester.pump();

      expect(find.byType(FairnessScoreCard), findsOneWidget);

      expect(find.text('Veri Yok'), findsOneWidget);

      expect(
        find.text('Bu hafta henüz tamamlanan görev bulunmuyor.'),
        findsOneWidget,
      );

      expect(find.byKey(const ValueKey('fairness-score-value')), findsNothing);
    });

    _sectionTest('Yeni veri geldiginde skor anlik guncellenir', (
      tester,
      fixture,
    ) async {
      final source = fixture.createSource();

      await fixture.mount(tester);

      source.emit(_createResult());

      await tester.pump();

      expect(find.text('%50'), findsOneWidget);

      source.emit(_createResult(balanced: true));

      await tester.pump();

      expect(find.text('%100'), findsOneWidget);

      expect(find.text('%50'), findsNothing);

      expect(fixture.requestedHouseIds, ['house-1']);

      expect(tester.takeException(), isNull);
    });

    _sectionTest('Veri kaynagi hatasi ve tekrar baglanma calisir', (
      tester,
      fixture,
    ) async {
      final firstSource = fixture.createSource();
      final secondSource = fixture.createSource();

      await fixture.mount(tester);

      firstSource.emitError(StateError('Firebase baglanti hatasi'));

      await tester.pump();

      expect(
        find.byKey(const ValueKey('fairness-score-error')),
        findsOneWidget,
      );

      expect(find.text('Adalet Skoru Yüklenemedi'), findsOneWidget);

      final retryFinder = find.byKey(const ValueKey('fairness-score-retry'));

      expect(retryFinder, findsOneWidget);

      await tester.ensureVisible(retryFinder);
      await tester.tap(retryFinder);
      await tester.pump();

      expect(firstSource.cancelCount, 1);

      expect(fixture.requestedHouseIds, ['house-1', 'house-1']);

      expect(
        find.byKey(const ValueKey('fairness-score-loading')),
        findsOneWidget,
      );

      secondSource.emit(_createResult(balanced: true));

      await tester.pump();

      expect(find.text('%100'), findsOneWidget);

      expect(find.byKey(const ValueKey('fairness-score-error')), findsNothing);
    });

    _sectionTest('Veri gelmeden akis kapanirsa hata gosterilir', (
      tester,
      fixture,
    ) async {
      final source = fixture.createSource();

      await fixture.mount(tester);

      source.close();

      await tester.pump();

      expect(
        find.byKey(const ValueKey('fairness-score-error')),
        findsOneWidget,
      );

      expect(find.byType(FairnessScoreCard), findsNothing);
    });

    _sectionTest('Farkli eve ait sonuc gosterilmez', (tester, fixture) async {
      final source = fixture.createSource();

      await fixture.mount(tester);

      source.emit(_createResult(houseId: 'house-2'));

      await tester.pump();

      expect(
        find.byKey(const ValueKey('fairness-score-error')),
        findsOneWidget,
      );

      expect(find.byType(FairnessScoreCard), findsNothing);
    });

    _sectionTest('Veri akisi olusturma hatasi yakalanir', (
      tester,
      fixture,
    ) async {
      await fixture.mount(
        tester,
        watchFairnessScore: (_) {
          throw StateError('Veri akisi olusturulamadi.');
        },
      );

      expect(
        find.byKey(const ValueKey('fairness-score-error')),
        findsOneWidget,
      );

      expect(find.text('Adalet Skoru Yüklenemedi'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    _sectionTest('Ev degistiginde eski abonelik kapatilir', (
      tester,
      fixture,
    ) async {
      final firstSource = fixture.createSource();
      final secondSource = fixture.createSource();

      await fixture.mount(tester);

      firstSource.emit(_createResult());

      await tester.pump();

      expect(find.text('%50'), findsOneWidget);

      await fixture.mount(tester, houseId: 'house-2');

      expect(firstSource.cancelCount, 1);

      expect(fixture.requestedHouseIds, ['house-1', 'house-2']);

      expect(
        find.byKey(const ValueKey('fairness-score-loading')),
        findsOneWidget,
      );

      expect(find.text('%50'), findsNothing);

      firstSource.emit(_createResult(balanced: true));

      await tester.pump();

      expect(find.byType(FairnessScoreCard), findsNothing);

      secondSource.emit(_createResult(houseId: 'house-2', balanced: true));

      await tester.pump();

      expect(find.text('%100'), findsOneWidget);
    });

    _sectionTest('Ekran kapatildiginda abonelik iptal edilir', (
      tester,
      fixture,
    ) async {
      final source = fixture.createSource();

      await fixture.mount(tester);

      source.emit(_createResult());

      await tester.pump();

      expect(find.byType(FairnessScoreCard), findsOneWidget);

      await fixture.unmount(tester);

      expect(source.cancelCount, 1);

      source.emit(_createResult(balanced: true));

      await tester.pump();

      expect(find.byType(FairnessScoreCard), findsNothing);

      expect(tester.takeException(), isNull);
    });

    _sectionTest('Ayni ekran yeniden olusturulunca gereksiz abonelik acilmaz', (
      tester,
      fixture,
    ) async {
      final source = fixture.createSource();

      await fixture.mount(tester);

      source.emit(_createResult());

      await tester.pump();

      expect(find.text('%50'), findsOneWidget);

      await fixture.mount(tester);
      await fixture.mount(tester);

      expect(fixture.requestedHouseIds, ['house-1']);

      expect(source.cancelCount, 0);

      expect(find.text('%50'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });
  });
}
