import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:domino_venezolano/models/game.dart';
import 'package:domino_venezolano/providers/game_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Invalid saved seating falls back to a valid alternating order', () {
    final game = Game.fromJson({
      'team1Name': 'Equipo 1',
      'team2Name': 'Equipo 2',
      'team1Player1': 'A',
      'team1Player2': 'B',
      'team2Player1': 'C',
      'team2Player2': 'D',
      'rounds': <Object>[],
      'playingOrder': [0, 1, 2, 3],
      'currentTurnIndex': 99,
    });

    expect(game.playingOrder, [0, 2, 1, 3]);
    expect(game.currentTurnIndex, 0);
  });

  test('Rematch keeps the teams but accepts a newly configured order',
      () async {
    final provider = GameProvider();
    await provider.startNewGame(
      team1Name: 'Equipo 1',
      team2Name: 'Equipo 2',
      team1Player1: 'A',
      team1Player2: 'B',
      team2Player1: 'C',
      team2Player2: 'D',
      playingOrder: [0, 2, 1, 3],
    );
    await provider.startRevancha(playingOrder: [2, 0, 3, 1]);

    expect(provider.currentGame?.team1Name, 'Equipo 1');
    expect(provider.currentGame?.team2Name, 'Equipo 2');
    expect(provider.currentGame?.rounds, isEmpty);
    expect(provider.currentGame?.playingOrder, [2, 0, 3, 1]);
  });

  group('who salió in each mano', () {
    // Order [0, 2, 1, 3] is A, C, B, D.
    Future<GameProvider> newGame(List<int> order) async {
      final provider = GameProvider();
      await provider.startNewGame(
        team1Name: 'Equipo 1',
        team2Name: 'Equipo 2',
        team1Player1: 'A',
        team1Player2: 'B',
        team2Player1: 'C',
        team2Player2: 'D',
        playingOrder: order,
      );
      return provider;
    }

    List<String> starters(Game game) =>
        [for (var i = 0; i < game.rounds.length; i++) game.starterNameOf(i)];

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    });

    test('a new partida: mano 1 is next and the first seat sale', () async {
      final game = (await newGame([0, 2, 1, 3])).currentGame!;
      expect(game.nextManoNumber, 1);
      expect(game.nextPlayerName, 'A');
      expect(() => game.starterNameOf(0), throwsRangeError);
    });

    test('the salida goes round the table, past four manos', () async {
      final provider = await newGame([0, 2, 1, 3]);
      for (var i = 0; i < 6; i++) {
        provider.addMano(i % 2, 5);
      }
      final game = provider.currentGame!;
      expect(starters(game), ['A', 'C', 'B', 'D', 'A', 'C']);
      expect(game.nextManoNumber, 7);
      expect(game.nextPlayerName, 'B');
      expect(() => game.starterNameOf(6), throwsRangeError);
      expect(() => game.starterNameOf(-1), throwsRangeError);
    });

    test('undoing keeps every earlier salida', () async {
      final provider = await newGame([0, 2, 1, 3]);
      for (var i = 0; i < 5; i++) {
        provider.addMano(i % 2, 5);
      }
      provider.undoLastMano();
      provider.undoLastMano();

      final game = provider.currentGame!;
      expect(starters(game), ['A', 'C', 'B']);
      expect(game.nextManoNumber, 4);
      expect(game.nextPlayerName, 'D');

      // Anotating again gives the same salida the undone mano had.
      provider.addMano(0, 5);
      expect(starters(provider.currentGame!), ['A', 'C', 'B', 'D']);
    });

    test('a revancha with another order starts its own count', () async {
      final provider = await newGame([0, 2, 1, 3]);
      provider.addMano(1, 60);
      provider.addMano(1, 40);
      expect(provider.currentGame!.isGameOver, isTrue);

      // [3, 1, 2, 0] is D, B, C, A.
      await provider.startRevancha(playingOrder: [3, 1, 2, 0]);
      expect(provider.currentGame!.nextManoNumber, 1);
      expect(provider.currentGame!.nextPlayerName, 'D');
      for (var i = 0; i < 5; i++) {
        provider.addMano(i % 2, 5);
      }
      expect(starters(provider.currentGame!), ['D', 'B', 'C', 'A', 'D']);
    });

    test('a restored partida gives the same salidas', () async {
      final provider = await newGame([2, 0, 3, 1]);
      for (var i = 0; i < 5; i++) {
        provider.addMano(i % 2, 5);
      }
      final before = starters(provider.currentGame!);
      await pumpEventQueue();

      final restored = GameProvider();
      expect(await restored.tryRestoreGame(), isTrue);
      // [2, 0, 3, 1] is C, A, D, B.
      expect(before, ['C', 'A', 'D', 'B', 'C']);
      expect(starters(restored.currentGame!), before);
      expect(restored.currentGame!.nextPlayerName, 'A');

      // Same from the JSON alone, without the provider.
      final fromJson = Game.fromJson(
          jsonDecode(jsonEncode(provider.currentGame!.toJson()))
              as Map<String, dynamic>);
      expect(starters(fromJson), before);
    });
  });
}
