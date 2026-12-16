// Revancha: everybody stays in their chair and only who sale is picked, so
// the saved order must be the old table turned, never mirrored.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:domino_venezolano/providers/game_provider.dart';
import 'package:domino_venezolano/providers/theme_provider.dart';
import 'package:domino_venezolano/screens/turn_order_screen.dart';

const _names = ['Ana', 'Alex', 'Beto', 'Bea'];

/// Table as sat in the first partida: Ana, Beto, Alex, Bea.
const _order = [0, 2, 1, 3];

/// A finished partida, as when the victory dialog offers the revancha.
Future<GameProvider> _finishedPartida() async {
  final provider = GameProvider();
  await provider.startNewGame(
    team1Name: 'Los A',
    team2Name: 'Los B',
    team1Player1: 'Ana',
    team1Player2: 'Alex',
    team2Player1: 'Beto',
    team2Player2: 'Bea',
    playingOrder: _order,
  );
  provider.addMano(1, 60);
  provider.addMano(1, 45);
  return provider;
}

Future<void> _openRevancha(WidgetTester tester, GameProvider provider) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<GameProvider>.value(value: provider),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: MaterialApp(
        home: TurnOrderScreen(
          team1Name: 'Los A',
          team2Name: 'Los B',
          team1Player1: 'Ana',
          team1Player2: 'Alex',
          team2Player1: 'Beto',
          team2Player2: 'Bea',
          initialPlayingOrder: provider.currentGame!.playingOrder,
          isRematch: true,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _start(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('start-game')));
  await tester.tap(find.byKey(const Key('start-game')));
  // The screen is the home route here, so it stays up; let the start finish.
  await tester.pump();
  await tester.pump();
}

/// Text shown on the seat at [seat] of the drawn table.
Finder _onSeat(int seat, String text) => find.descendant(
      of: find.byKey(Key('seat-$seat')),
      matching: find.text(text),
    );

/// Who salió in each of 5 manos anotated in a row.
List<String> _fiveSalidas(GameProvider provider) {
  for (var i = 0; i < 5; i++) {
    provider.addMano(i % 2, 5);
  }
  final game = provider.currentGame!;
  return [for (var i = 0; i < 5; i++) game.starterNameOf(i)];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  testWidgets('by default the same player as last partida sale',
      (tester) async {
    final provider = await _finishedPartida();
    await _openRevancha(tester, provider);

    expect(find.text('¿Quién sale?'), findsOneWidget);
    expect(_onSeat(0, '1º · SALE'), findsOneWidget);
    expect(_onSeat(0, 'Ana'), findsOneWidget);
    // Nothing to clear while only picking the salida.
    expect(find.byTooltip('Quitar equipo'), findsNothing);

    await _start(tester);
    expect(provider.currentGame!.playingOrder, _order);
    expect(provider.currentGame!.rounds, isEmpty);
  });

  for (var starterSeat = 0; starterSeat < 4; starterSeat++) {
    final starterId = _order[starterSeat];
    final starter = _names[starterId];

    for (final tapSeat in [false, true]) {
      testWidgets(
          'one tap on $starter (${tapSeat ? 'en la mesa' : 'en su ficha'}) '
          'turns the table without moving anyone', (tester) async {
        final provider = await _finishedPartida();
        await _openRevancha(tester, provider);

        final target = tapSeat
            ? find.byKey(Key('seat-$starterSeat'))
            : find.byKey(Key('player-$starterId'));
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pump();

        // Nobody changed chairs; only the labels turned.
        for (var seat = 0; seat < 4; seat++) {
          expect(_onSeat(seat, _names[_order[seat]]), findsOneWidget);
          final rank = (seat - starterSeat) % 4;
          expect(
            _onSeat(seat, rank == 0 ? '1º · SALE' : '${rank + 1}º'),
            findsOneWidget,
            reason: 'asiento $seat',
          );
        }
        expect(find.text('Sale $starter'), findsOneWidget);

        await _start(tester);
        final rotated = [
          for (var i = 0; i < 4; i++) _order[(starterSeat + i) % 4],
        ];
        expect(provider.currentGame!.playingOrder, rotated);
        expect(provider.currentGame!.nextPlayerName, starter);
        expect(_fiveSalidas(provider), [
          for (var i = 0; i < 5; i++) _names[rotated[i % 4]],
        ]);
        // The scoreboard of the first partida is kept.
        expect(provider.team1Wins, 1);
      });
    }
  }

  testWidgets('"Cambiar puestos" keeps the way the table goes round',
      (tester) async {
    final provider = await _finishedPartida();
    await _openRevancha(tester, provider);

    await tester.ensureVisible(find.byKey(const Key('change-seats')));
    await tester.tap(find.byKey(const Key('change-seats')));
    await tester.pump();
    expect(find.text('¿Quién sale?'), findsNothing);

    // Beto to the top seat. Bea goes in front of him, and Alex, who sat
    // after Beto, still sits after him: the table turns, it is not mirrored
    // (before the fix it became Beto, Ana, Bea, Alex).
    await tester.ensureVisible(find.byKey(const Key('player-2')));
    await tester.tap(find.byKey(const Key('player-2')));
    await tester.ensureVisible(find.byKey(const Key('seat-0')));
    await tester.tap(find.byKey(const Key('seat-0')));
    await tester.pump();
    const moved = ['Beto', 'Alex', 'Bea', 'Ana'];
    for (var seat = 0; seat < 4; seat++) {
      expect(_onSeat(seat, moved[seat]), findsOneWidget, reason: 'asiento $seat');
    }
    // Ana still sale, now from the left seat.
    expect(_onSeat(3, '1º · SALE'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('seats-done')));
    await tester.tap(find.byKey(const Key('seats-done')));
    await tester.pump();
    expect(find.text('¿Quién sale?'), findsOneWidget);

    // Back to picking who sale: Bea.
    await tester.ensureVisible(find.byKey(const Key('player-3')));
    await tester.tap(find.byKey(const Key('player-3')));
    await tester.pump();
    expect(_onSeat(2, '1º · SALE'), findsOneWidget);

    await _start(tester);
    // Bea, Ana, Beto, Alex: the old table turned to start at Bea.
    expect(provider.currentGame!.playingOrder, [3, 0, 2, 1]);
    expect(_fiveSalidas(provider), ['Bea', 'Ana', 'Beto', 'Alex', 'Bea']);
  });

  testWidgets('seats cannot be left half empty when done moving',
      (tester) async {
    final provider = await _finishedPartida();
    await _openRevancha(tester, provider);

    await tester.ensureVisible(find.byKey(const Key('change-seats')));
    await tester.tap(find.byKey(const Key('change-seats')));
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('Quitar equipo').first);
    await tester.tap(find.byTooltip('Quitar equipo').first);
    await tester.pump();

    final done =
        tester.widget<ButtonStyleButton>(find.byKey(const Key('seats-done')));
    expect(done.onPressed, isNull);
    expect(find.text('UBICA A LOS 4 JUGADORES'), findsOneWidget);
  });

  testWidgets('a first partida still seats players one by one',
      (tester) async {
    final provider = GameProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: provider),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ],
        child: const MaterialApp(
          home: TurnOrderScreen(
            team1Name: 'Los A',
            team2Name: 'Los B',
            team1Player1: 'Ana',
            team1Player2: 'Alex',
            team2Player1: 'Beto',
            team2Player2: 'Bea',
          ),
        ),
      ),
    );
    expect(find.text('¿Quién sale?'), findsNothing);
    expect(find.byKey(const Key('change-seats')), findsNothing);
    expect(_onSeat(0, '1º · SALE'), findsOneWidget);
  });
}
