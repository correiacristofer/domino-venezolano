class Round {
  final int losingTeamIndex; // 0 or 1 - team that LOST the mano
  final int points; // Points the LOSING team had
  final DateTime timestamp;
  final int team1Total; // Running total for team 1 after this mano
  final int team2Total; // Running total for team 2 after this mano

  Round({
    required this.losingTeamIndex,
    required this.points,
    required this.timestamp,
    required this.team1Total,
    required this.team2Total,
  });

  Map<String, dynamic> toJson() {
    return {
      'losingTeamIndex': losingTeamIndex,
      'points': points,
      'timestamp': timestamp.toIso8601String(),
      'team1Total': team1Total,
      'team2Total': team2Total,
    };
  }

  /// Saves from 3.0.x also carry `isTranca`; it is ignored, since who lost
  /// and how many points is all the libreta needs. [points] is not checked
  /// against Game.maxManoPoints, so older manos above it still open.
  factory Round.fromJson(Map<String, dynamic> json) {
    return Round(
      losingTeamIndex: json['losingTeamIndex'] as int,
      points: json['points'] as int,
      timestamp: DateTime.parse(json['timestamp'] as String),
      team1Total: json['team1Total'] as int,
      team2Total: json['team2Total'] as int,
    );
  }
}
