import 'round.dart';

class Game {
  /// Points a team needs to win the partida.
  static const int targetScore = 100;

  /// Upper bound for a single mano. A mano scores the pips still held by the
  /// losing pareja, so part of the set is always on the table or in the
  /// winners' hands. An exhaustive search over every deal and every legal
  /// sequence of plays of a double-six set with 4 players gives 112 as the
  /// most the losers can be left holding when someone domina, and 107 when
  /// the game se tranca, so 112 bounds both. (168, the sum of all 28 fichas,
  /// was the old limit and cannot happen.) The search is in
  /// tool/reglas/max_mano.mjs: `node tool/reglas/max_mano.mjs` checks it.
  ///
  /// It only limits what can be entered: saved partidas with a bigger mano,
  /// which older versions accepted, still open as they were.
  static const int maxManoPoints = 112;

  final String team1Name;
  final String team2Name;
  final String team1Player1;
  final String team1Player2;
  final String team2Player1;
  final String team2Player2;
  final List<Round> rounds;
  final List<int> playingOrder; // [0-3] representing player IDs in order
  final int currentTurnIndex; // Index in playingOrder (0-3)

  Game({
    required this.team1Name,
    required this.team2Name,
    required this.team1Player1,
    required this.team1Player2,
    required this.team2Player1,
    required this.team2Player2,
    List<Round>? rounds,
    required this.playingOrder,
    this.currentTurnIndex = 0,
  }) : rounds = rounds ?? [];

  int get team1Score {
    return rounds
        .where((round) => round.losingTeamIndex == 1)
        .fold(0, (sum, round) => sum + round.points);
  }

  int get team2Score {
    return rounds
        .where((round) => round.losingTeamIndex == 0)
        .fold(0, (sum, round) => sum + round.points);
  }

  bool get isGameOver {
    return team1Score >= targetScore || team2Score >= targetScore;
  }

  /// 0 or 1 once the partida is over, null while it is still being played.
  int? get winningTeamIndex {
    if (!isGameOver) return null;
    return team1Score >= targetScore ? 0 : 1;
  }

  String? get winner {
    final index = winningTeamIndex;
    if (index == null) return null;
    return index == 0 ? team1Name : team2Name;
  }

  Map<String, dynamic> _getPlayerInfo(int playerId) {
    switch (playerId) {
      case 0:
        return {'name': team1Player1, 'team': team1Name, 'teamIndex': 0, 'playerIndex': 0};
      case 1:
        return {'name': team1Player2, 'team': team1Name, 'teamIndex': 0, 'playerIndex': 1};
      case 2:
        return {'name': team2Player1, 'team': team2Name, 'teamIndex': 1, 'playerIndex': 0};
      case 3:
        return {'name': team2Player2, 'team': team2Name, 'teamIndex': 1, 'playerIndex': 1};
      default:
        return {'name': '', 'team': '', 'teamIndex': 0, 'playerIndex': 0};
    }
  }

  String playerNameAt(int orderIndex) {
    final playerId = playingOrder[orderIndex];
    return _getPlayerInfo(playerId)['name'] as String;
  }

  String teamNameAt(int orderIndex) {
    final playerId = playingOrder[orderIndex];
    return _getPlayerInfo(playerId)['team'] as String;
  }

  int teamIndexAt(int orderIndex) {
    final playerId = playingOrder[orderIndex];
    return _getPlayerInfo(playerId)['teamIndex'] as int;
  }

  /// Index in [playingOrder] of the player who salió (put down the first
  /// ficha) in the mano at [manoIndex], 0-based, of [rounds].
  ///
  /// Nothing extra is stored: the salida moves one seat along [playingOrder]
  /// every mano and [currentTurnIndex] is who sale in the mano after the last
  /// one, so counting back gives every earlier salida. It stays right after
  /// undoing (the turn goes back with the mano) and after a revancha (the new
  /// partida starts at 0 with its own order).
  int starterOrderIndexOf(int manoIndex) {
    RangeError.checkValidIndex(manoIndex, rounds, 'manoIndex');
    // Dart's % never returns a negative value for a positive divisor.
    return (currentTurnIndex - rounds.length + manoIndex) % 4;
  }

  /// Name of the player who salió in the mano at [manoIndex], 0-based.
  String starterNameOf(int manoIndex) =>
      playerNameAt(starterOrderIndexOf(manoIndex));

  /// Number, 1-based, of the mano about to be played.
  int get nextManoNumber => rounds.length + 1;

  String get nextPlayerName => playerNameAt(currentTurnIndex);
  String get nextTeamName => teamNameAt(currentTurnIndex);
  int get nextTurnTeam => teamIndexAt(currentTurnIndex);

  int get nextTurnPlayer {
    final playerId = playingOrder[currentTurnIndex];
    return _getPlayerInfo(playerId)['playerIndex'] as int;
  }

  Game copyWith({
    String? team1Name,
    String? team2Name,
    String? team1Player1,
    String? team1Player2,
    String? team2Player1,
    String? team2Player2,
    List<Round>? rounds,
    List<int>? playingOrder,
    int? currentTurnIndex,
  }) {
    return Game(
      team1Name: team1Name ?? this.team1Name,
      team2Name: team2Name ?? this.team2Name,
      team1Player1: team1Player1 ?? this.team1Player1,
      team1Player2: team1Player2 ?? this.team1Player2,
      team2Player1: team2Player1 ?? this.team2Player1,
      team2Player2: team2Player2 ?? this.team2Player2,
      rounds: rounds ?? this.rounds,
      playingOrder: playingOrder ?? this.playingOrder,
      currentTurnIndex: currentTurnIndex ?? this.currentTurnIndex,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'team1Name': team1Name,
      'team2Name': team2Name,
      'team1Player1': team1Player1,
      'team1Player2': team1Player2,
      'team2Player1': team2Player1,
      'team2Player2': team2Player2,
      'rounds': rounds.map((r) => r.toJson()).toList(),
      'playingOrder': playingOrder,
      'currentTurnIndex': currentTurnIndex,
    };
  }

  factory Game.fromJson(Map<String, dynamic> json) {
    final rawOrder = json['playingOrder'];
    final parsedOrder = rawOrder is List<dynamic>
        ? rawOrder.whereType<int>().toList(growable: false)
        : const <int>[];
    final hasValidPlayers = parsedOrder.length == 4 &&
        parsedOrder.toSet().length == 4 &&
        parsedOrder.every((id) => id >= 0 && id <= 3);
    final alternatesTeams = hasValidPlayers &&
        List.generate(4, (index) {
          final currentTeam = parsedOrder[index] < 2 ? 0 : 1;
          final nextTeam = parsedOrder[(index + 1) % 4] < 2 ? 0 : 1;
          return currentTeam != nextTeam;
        }).every((isValid) => isValid);
    final playingOrder = alternatesTeams
        ? parsedOrder
        : const <int>[0, 2, 1, 3];
    final rawTurnIndex = json['currentTurnIndex'];
    final currentTurnIndex = rawTurnIndex is int &&
            rawTurnIndex >= 0 &&
            rawTurnIndex < playingOrder.length
        ? rawTurnIndex
        : 0;

    return Game(
      team1Name: json['team1Name'] as String,
      team2Name: json['team2Name'] as String,
      team1Player1: json['team1Player1'] as String,
      team1Player2: json['team1Player2'] as String,
      team2Player1: json['team2Player1'] as String,
      team2Player2: json['team2Player2'] as String,
      rounds: (json['rounds'] as List<dynamic>)
          .map((r) => Round.fromJson(r as Map<String, dynamic>))
          .toList(),
      playingOrder: playingOrder,
      currentTurnIndex: currentTurnIndex,
    );
  }
}
