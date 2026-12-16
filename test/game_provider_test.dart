import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:domino_venezolano/models/game.dart';
import 'package:domino_venezolano/providers/game_provider.dart';

Future<GameProvider> _newGame() async {
  final provider = GameProvider();
  await provider.startNewGame(
    team1Name: 'Los A',
    team2Name: 'Los B',
    team1Player1: 'Ana',
    team1Player2: 'Alex',
    team2Player1: 'Beto',
    team2Player2: 'Bea',
    playingOrder: [0, 2, 1, 3],
  );
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Haptics go through the platform channel; answer it like a device would.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  group('addMano', () {
    test('adds the points to the winning team and keeps running totals',
        () async {
      final provider = await _newGame();

      expect(provider.addMano(1, 30), isTrue); // Los A ganan 30
      expect(provider.addMano(0, 12), isTrue); // Los B ganan 12

      final game = provider.currentGame!;
      expect(game.team1Score, 30);
      expect(game.team2Score, 12);
      expect(game.rounds.map((r) => [r.team1Total, r.team2Total]), [
        [30, 0],
        [30, 12],
      ]);
    });

    test('passes the salida to the next player every mano', () async {
      final provider = await _newGame();

      for (final expected in [1, 2, 3, 0, 1]) {
        provider.addMano(1, 5);
        expect(provider.currentGame!.currentTurnIndex, expected);
      }
    });

    test('accepts every score a real mano can reach, up to 112', () async {
      expect(Game.maxManoPoints, 112);
      final provider = await _newGame();

      // 107 is the most a mano closed by tranca can leave; the old 0-84
      // limit rejected it.
      expect(provider.addMano(0, 107), isTrue);
      expect(provider.currentGame!.team2Score, 107);

      final other = await _newGame();
      expect(other.addMano(1, 112), isTrue);
      expect(other.currentGame!.team1Score, 112);
    });

    test('rejects impossible input without touching the libreta', () async {
      final provider = await _newGame();

      // 113-168 used to be accepted (the old limit was the whole set).
      expect(provider.addMano(1, 113), isFalse);
      expect(provider.addMano(1, 168), isFalse);
      expect(provider.addMano(1, Game.maxManoPoints + 1), isFalse);
      expect(provider.addMano(1, -1), isFalse);
      expect(provider.addMano(2, 10), isFalse);
      expect(provider.currentGame!.rounds, isEmpty);
    });

    test('closes the partida at 100 and counts the win once', () async {
      final provider = await _newGame();

      provider.addMano(1, 60);
      provider.addMano(1, 40);

      expect(provider.currentGame!.isGameOver, isTrue);
      expect(provider.currentGame!.winningTeamIndex, 0);
      expect(provider.currentGame!.winner, 'Los A');
      expect(provider.team1Wins, 1);
      expect(provider.team2Wins, 0);

      // Nothing else can be anotated on a finished partida.
      expect(provider.addMano(0, 20), isFalse);
      expect(provider.team1Wins, 1);
    });
  });

  group('undoLastMano', () {
    test('removes the last mano and gives the salida back', () async {
      final provider = await _newGame();
      provider.addMano(1, 25);
      provider.addMano(0, 10);

      provider.undoLastMano();

      final game = provider.currentGame!;
      expect(game.rounds, hasLength(1));
      expect(game.team2Score, 0);
      expect(game.currentTurnIndex, 1);
    });

    test('undoing the winning mano rolls back the revancha scoreboard',
        () async {
      final provider = await _newGame();
      provider.addMano(0, 70);
      provider.addMano(0, 30);
      expect(provider.team2Wins, 1);

      provider.undoLastMano();

      expect(provider.currentGame!.isGameOver, isFalse);
      expect(provider.team2Wins, 0);
    });

    test('does nothing on an empty libreta', () async {
      final provider = await _newGame();
      provider.undoLastMano();
      expect(provider.currentGame!.rounds, isEmpty);
      expect(provider.currentGame!.currentTurnIndex, 0);
    });
  });

  group('revanchas and new games', () {
    test('a revancha keeps the match scoreboard, a new game clears it',
        () async {
      final provider = await _newGame();
      provider.addMano(1, 100);
      expect(provider.team1Wins, 1);

      await provider.startRevancha();
      expect(provider.team1Wins, 1);
      expect(provider.currentGame!.rounds, isEmpty);

      await provider.startNewGame(
        team1Name: 'X',
        team2Name: 'Y',
        team1Player1: '1',
        team1Player2: '2',
        team2Player1: '3',
        team2Player2: '4',
        playingOrder: [0, 2, 1, 3],
      );
      expect(provider.team1Wins, 0);
      expect(provider.team2Wins, 0);
    });

    test('resetGame clears the saved partida', () async {
      final provider = await _newGame();
      provider.addMano(1, 20);

      await provider.resetGame();

      expect(provider.hasGame, isFalse);
      final restored = GameProvider();
      expect(await restored.tryRestoreGame(), isFalse);
    });
  });

  group('persistence', () {
    test('a restored partida keeps manos, salidas, turn and revanchas',
        () async {
      final provider = await _newGame();
      provider.addMano(1, 100);
      await provider.startRevancha(playingOrder: [2, 0, 3, 1]);
      provider.addMano(0, 33);
      provider.addMano(1, 12);
      // addMano saves in the background; let it finish.
      await pumpEventQueue();

      final restored = GameProvider();
      expect(await restored.tryRestoreGame(), isTrue);

      final game = restored.currentGame!;
      expect(game.team2Score, 33);
      expect(game.team1Score, 12);
      expect(game.playingOrder, [2, 0, 3, 1]);
      expect(game.currentTurnIndex, 2);
      // Order [2, 0, 3, 1] is Beto, Ana, Bea, Alex.
      expect([game.starterNameOf(0), game.starterNameOf(1)], ['Beto', 'Ana']);
      expect(game.nextPlayerName, 'Bea');
      expect(restored.team1Wins, 1);
      expect(restored.isRestoring, isFalse);
      // Saves no longer carry the tranca flag.
      final saved = (await SharedPreferences.getInstance())
          .getString('saved_game')!;
      expect(saved, isNot(contains('isTranca')));
    });

    test('a partida saved by 3.0.x, trancas and 168 included, opens intact',
        () async {
      // Verbatim shape of a 3.0.x save: every mano has isTranca, and that
      // version accepted manos up to 168.
      const legacy = '{"team1Name":"Los A","team2Name":"Los B",'
          '"team1Player1":"Ana","team1Player2":"Alex",'
          '"team2Player1":"Beto","team2Player2":"Bea",'
          '"rounds":['
          '{"losingTeamIndex":1,"points":30,'
          '"timestamp":"2026-11-20T21:00:00.000","isTranca":false,'
          '"team1Total":30,"team2Total":0},'
          '{"losingTeamIndex":0,"points":45,'
          '"timestamp":"2026-11-20T21:10:00.000","isTranca":true,'
          '"team1Total":30,"team2Total":45},'
          '{"losingTeamIndex":1,"points":168,'
          '"timestamp":"2026-11-20T21:20:00.000","isTranca":false,'
          '"team1Total":198,"team2Total":45}],'
          '"playingOrder":[0,2,1,3],"currentTurnIndex":3}';
      SharedPreferences.setMockInitialValues({
        'saved_game': legacy,
        'saved_team1_wins': 2,
        'saved_team2_wins': 1,
      });

      final provider = GameProvider();
      expect(await provider.tryRestoreGame(), isTrue);

      final game = provider.currentGame!;
      expect(game.rounds.map((r) => r.points), [30, 45, 168]);
      expect(game.rounds.map((r) => [r.team1Total, r.team2Total]), [
        [30, 0],
        [30, 45],
        [198, 45],
      ]);
      expect(game.team1Score, 198);
      expect(game.team2Score, 45);
      expect(game.winner, 'Los A');
      expect(game.currentTurnIndex, 3);
      expect([for (var i = 0; i < 3; i++) game.starterNameOf(i)],
          ['Ana', 'Beto', 'Alex']);
      expect(provider.team1Wins, 2);
      expect(provider.team2Wins, 1);
    });

    test('a saved mano above 112 opens, but no new one can go over',
        () async {
      SharedPreferences.setMockInitialValues({
        'saved_game': jsonEncode({
          'team1Name': 'Los A',
          'team2Name': 'Los B',
          'team1Player1': 'Ana',
          'team1Player2': 'Alex',
          'team2Player1': 'Beto',
          'team2Player2': 'Bea',
          'rounds': [
            {
              'losingTeamIndex': 0,
              'points': 150,
              'timestamp': '2026-11-20T21:00:00.000',
              'team1Total': 0,
              'team2Total': 150,
            },
          ],
          'playingOrder': [0, 2, 1, 3],
          'currentTurnIndex': 1,
        }),
      });

      final provider = GameProvider();
      expect(await provider.tryRestoreGame(), isTrue);
      expect(provider.currentGame!.rounds.single.points, 150);
      expect(provider.currentGame!.team2Score, 150);

      // The limit is for input only.
      await provider.startRevancha();
      expect(provider.addMano(0, 150), isFalse);
      expect(provider.addMano(0, 112), isTrue);
    });

    test('a corrupt save is discarded instead of crashing', () async {
      SharedPreferences.setMockInitialValues({'saved_game': '{not json'});

      final provider = GameProvider();
      expect(await provider.tryRestoreGame(), isFalse);
      expect(provider.hasGame, isFalse);
      expect(provider.isRestoring, isFalse);
    });
  });
}
