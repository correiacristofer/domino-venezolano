import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:domino_venezolano/main.dart';
import 'package:domino_venezolano/providers/game_provider.dart';
import 'package:domino_venezolano/screens/game_screen.dart';
import 'package:domino_venezolano/screens/team_setup_screen.dart';

Map<String, Object> _round(int losingTeamIndex, int points, int t1, int t2) => {
      'losingTeamIndex': losingTeamIndex,
      'points': points,
      'timestamp': '2026-11-07T10:00:00.000',
      'team1Total': t1,
      'team2Total': t2,
    };

/// A partida saved by a previous session, so the app opens straight into it.
Map<String, Object> _savedPrefs(
  List<Map<String, Object>> rounds, {
  int team1Wins = 0,
}) =>
    {
      'saved_team1_wins': team1Wins,
      'saved_game': jsonEncode({
        'team1Name': 'Los A',
        'team2Name': 'Los B',
        'team1Player1': 'Ana',
        'team1Player2': 'Alex',
        'team2Player1': 'Beto',
        'team2Player2': 'Bea',
        'rounds': rounds,
        'playingOrder': [0, 2, 1, 3],
        'currentTurnIndex': rounds.length % 4,
      }),
    };

Future<void> _openApp(WidgetTester tester) async {
  await tester.pumpWidget(const DominoVenezolanoApp());
  await tester.pumpAndSettle();
}

/// Lets snackbars and delayed phrases expire so no timer outlives the test.
Future<void> _drainTimers(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  testWidgets('starting a game leaves only the game on the stack',
      (tester) async {
    await _openApp(tester);

    final fields = find.byType(TextFormField);
    const names = ['Los A', 'Ana', 'Alex', 'Los B', 'Beto', 'Bea'];
    for (var i = 0; i < names.length; i++) {
      await tester.enterText(fields.at(i), names[i]);
    }
    await tester.ensureVisible(find.text('CONTINUAR →'));
    await tester.tap(find.text('CONTINUAR →'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('player-0')));
    await tester.tap(find.byKey(const Key('seat-0')));
    await tester.tap(find.byKey(const Key('player-2')));
    await tester.tap(find.byKey(const Key('seat-1')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('start-game')));
    await tester.tap(find.byKey(const Key('start-game')));
    await tester.pumpAndSettle();

    // Before the fix a second GameScreen (and later a stale setup screen)
    // sat underneath, so "back" could reopen setup and wipe the partida.
    expect(find.byType(GameScreen), findsOneWidget);
    final navigator = Navigator.of(tester.element(find.byType(GameScreen)));
    expect(navigator.canPop(), isFalse);

    await tester.tap(find.text('Nueva partida'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Nueva partida').last);
    await tester.pumpAndSettle();

    expect(find.byType(TeamSetupScreen), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(TeamSetupScreen))).canPop(),
      isFalse,
    );
  });

  testWidgets('every mano says who salió and the header who sale next',
      (tester) async {
    final handle = tester.ensureSemantics();
    SharedPreferences.setMockInitialValues(_savedPrefs([
      _round(1, 30, 30, 0),
      _round(0, 12, 30, 12),
    ]));
    await _openApp(tester);

    // Order [0, 2, 1, 3] is Ana, Beto, Alex, Bea.
    expect(find.text('Mano 3 · Sale Alex', findRichText: true), findsOneWidget);
    expect(find.text('Salió Ana', findRichText: true), findsOneWidget);
    expect(find.text('Salió Beto', findRichText: true), findsOneWidget);
    expect(
      find.bySemanticsLabel('Mano 1. Salió Ana. Ganador: Los A, con 30 '
          'puntos. Perdedor: Los B. Total: Los A 30, Los B 0.'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Mano 3. Sale Alex.'), findsOneWidget);
    // No trace of the old tranca option.
    expect(find.textContaining('ranca'), findsNothing);

    await tester.tap(find.byKey(const Key('team-panel-0')));
    await tester.pumpAndSettle();
    expect(find.text('Mano 3 · salió Alex'), findsOneWidget);
    expect(find.textContaining('Rango'), findsNothing);
    expect(find.textContaining('ranca'), findsNothing);
    await tester.enterText(find.byKey(const Key('points-field')), '45');
    await tester.tap(find.byKey(const Key('submit-mano')));
    await tester.pumpAndSettle();

    expect(find.text('+45'), findsOneWidget);
    expect(find.text('Salió Alex', findRichText: true), findsOneWidget);
    expect(find.text('Mano 4 · Sale Bea', findRichText: true), findsOneWidget);
    await _drainTimers(tester);
    handle.dispose();
  });

  testWidgets('a finished partida announces no next mano', (tester) async {
    SharedPreferences.setMockInitialValues(_savedPrefs(
      [_round(1, 60, 60, 0), _round(1, 45, 105, 0)],
      team1Wins: 1,
    ));
    await tester.pumpWidget(const DominoVenezolanoApp());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byKey(const Key('next-salida')), findsNothing);
    expect(find.textContaining('Mano 3'), findsNothing);
    expect(find.text('Salió Beto', findRichText: true), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('points above 112 are rejected with a useful message',
      (tester) async {
    SharedPreferences.setMockInitialValues(_savedPrefs([]));
    await _openApp(tester);

    await tester.tap(find.byKey(const Key('team-panel-1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('points-field')), '113');
    await tester.tap(find.byKey(const Key('submit-mano')));
    await tester.pumpAndSettle();

    expect(
      find.text('Una mano no puede pasar de 112 puntos. Revisa la cuenta.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('points-field')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('points-field')), '168');
    await tester.tap(find.byKey(const Key('submit-mano')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('points-field')), findsOneWidget);
    expect(find.text('+168'), findsNothing);

    // 112 is the most a real mano can score.
    await tester.enterText(find.byKey(const Key('points-field')), '112');
    await tester.tap(find.byKey(const Key('submit-mano')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('points-field')), findsNothing);
    expect(find.text('+112'), findsOneWidget);
    await _drainTimers(tester);
  });

  testWidgets('a double tap on the panel leaves the dialog open',
      (tester) async {
    SharedPreferences.setMockInitialValues(_savedPrefs([]));
    await _openApp(tester);

    await tester.tap(find.byKey(const Key('team-panel-0')));
    await tester.pump(const Duration(milliseconds: 80));
    // The second tap lands on the barrier the dialog just put there.
    await tester.tap(find.byKey(const Key('team-panel-0')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('points-field')), findsOneWidget);

    // Tapping outside does not throw away what was typed either.
    await tester.enterText(find.byKey(const Key('points-field')), '23');
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('points-field')), findsOneWidget);
    expect(find.text('23'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('points-field')), findsNothing);
    expect(find.textContaining('Toca el equipo que ganó la mano'),
        findsOneWidget);
  });

  testWidgets('the mano that closed the partida can be corrected',
      (tester) async {
    SharedPreferences.setMockInitialValues(_savedPrefs(
      [_round(1, 60, 60, 0), _round(1, 45, 105, 0)],
      team1Wins: 1,
    ));
    await tester.pumpWidget(const DominoVenezolanoApp());
    // Confetti keeps animating, so step time instead of settling.
    Future<void> step() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await step();
    final correct = find.byKey(const Key('correct-last-mano'));
    expect(correct, findsOneWidget);

    // Cancelling keeps the result on screen.
    await tester.ensureVisible(correct);
    await tester.tap(correct);
    await step();
    expect(find.text('¿Borrar la mano 2?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await step();
    expect(find.text('Revancha · elegir salida'), findsOneWidget);
    expect(find.text('+45'), findsOneWidget);

    // Confirming deletes it and the partida goes on.
    await tester.ensureVisible(correct);
    await tester.tap(correct);
    await step();
    await tester.tap(find.byKey(const Key('confirm-undo')));
    await step();
    expect(find.text('Revancha · elegir salida'), findsNothing);
    expect(find.text('+45'), findsNothing);
    expect(find.text('+60'), findsOneWidget);
    expect(find.text('Mano 2 · Sale Beto', findRichText: true), findsOneWidget);
    final provider =
        tester.element(find.byType(GameScreen)).read<GameProvider>();
    expect(provider.currentGame!.isGameOver, isFalse);
    expect(provider.team1Wins, 0);
    // The revanchas pill goes with the win it counted.
    expect(find.text('Partidas: 1 - 0'), findsNothing);

    // Anotating the right number closes the partida again.
    await tester.tap(find.byKey(const Key('team-panel-0')));
    await step();
    await tester.enterText(find.byKey(const Key('points-field')), '40');
    await tester.tap(find.byKey(const Key('submit-mano')));
    await step();
    expect(find.text('Revancha · elegir salida'), findsOneWidget);
    expect(find.text('Ganador: Los A'), findsOneWidget);
    expect(provider.team1Wins, 1);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a rejected number stays selected with the keyboard open',
      (tester) async {
    SharedPreferences.setMockInitialValues(_savedPrefs([]));
    await _openApp(tester);

    await tester.tap(find.byKey(const Key('team-panel-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('points-field')), '168');
    // "Done" on the phone keyboard, not the Anotar button.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final field = tester.widget<EditableText>(find.descendant(
      of: find.byKey(const Key('points-field')),
      matching: find.byType(EditableText),
    ));
    expect(field.focusNode.hasFocus, isTrue);
    expect(
      field.controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 3),
    );
  });

  testWidgets('deleting the last mano asks first', (tester) async {
    SharedPreferences.setMockInitialValues(_savedPrefs([_round(1, 60, 60, 0)]));
    await _openApp(tester);
    expect(find.text('+60'), findsOneWidget);

    await tester.tap(find.byKey(const Key('undo-mano')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('+60'), findsOneWidget);

    await tester.tap(find.byKey(const Key('undo-mano')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-undo')));
    await tester.pumpAndSettle();
    expect(find.text('+60'), findsNothing);
    expect(
      find.textContaining('Toca el equipo que ganó la mano'),
      findsOneWidget,
    );
  });

  testWidgets('backing out of a revancha brings the result back',
      (tester) async {
    SharedPreferences.setMockInitialValues(_savedPrefs(
      [_round(1, 60, 60, 0), _round(1, 45, 105, 0)],
      team1Wins: 1,
    ));
    await tester.pumpWidget(const DominoVenezolanoApp());
    // Confetti keeps animating, so step time instead of settling.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Revancha · elegir salida'), findsOneWidget);

    await tester.tap(find.text('Revancha · elegir salida'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('COMENZAR REVANCHA'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Revancha · elegir salida'), findsOneWidget);

    await tester.tap(find.text('Revancha · elegir salida'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.byKey(const Key('start-game')));
    await tester.tap(find.byKey(const Key('start-game')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Partidas: 1 - 0'), findsOneWidget);
    expect(
      find.textContaining('Toca el equipo que ganó la mano'),
      findsOneWidget,
    );
    expect(
      Navigator.of(tester.element(find.byType(GameScreen))).canPop(),
      isFalse,
    );
    await tester.pump(const Duration(seconds: 10));
  });

  for (final size in const [Size(800, 360), Size(320, 568), Size(1024, 768)]) {
    testWidgets('game screen lays out without overflow at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(_savedPrefs([
        for (var i = 0; i < 6; i++) _round(i % 2, 10, 0, 0),
      ]));

      await _openApp(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('LA LIBRETA'), findsOneWidget);
    });
  }

  testWidgets('theme follows the system until the user picks one',
      (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await _openApp(tester);
    final context = tester.element(find.byType(TeamSetupScreen));
    expect(Theme.of(context).brightness, Brightness.dark);

    await tester.tap(find.byTooltip('Usar tema claro'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(TeamSetupScreen))).brightness,
      Brightness.light,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'light');
  });
}
