class MatchAction {
  const MatchAction({
    required this.side,
    required this.stat,
    required this.player,
    this.count = 1,
  });

  factory MatchAction.fromJson(Map<String, dynamic> json) => MatchAction(
    side: json['side'] as int,
    stat: json['stat'] as String,
    player: json['player'] as String,
    count: json['count'] as int? ?? 1,
  );

  final int side;
  final String stat;
  final String player;
  final int count;

  Map<String, Object> toJson() => {
    'side': side,
    'stat': stat,
    'player': player,
    'count': count,
  };
}
