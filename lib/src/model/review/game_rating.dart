import 'dart:convert';
import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/common/speed.dart';
import 'package:lichess_mobile/src/model/review/move_classification.dart';

/// The game rating ("Spielbewertung"): the rating of the players who typically play like this,
/// estimated from the accuracy and the errors of one game.
///
/// A rough estimate (on the Lichess test data, 80 % of the estimates are within ±500 of the real
/// rating), so it is shown as a range, marked as an estimate.
typedef GameRatingEstimate = ({int value, int low, int high});

/// Half the width of the range shown around the estimate, about the mean error of the estimate.
const kGameRatingSpread = 400;

/// The parameters calibrated on Lichess games (`assets/schach/spielbewertung.json`).
final gameRatingModelProvider = FutureProvider<GameRatingModel>((ref) async {
  final json = await rootBundle.loadString('assets/schach/spielbewertung.json');
  return GameRatingModel.fromJson(jsonDecode(json) as Map<String, dynamic>);
}, name: 'GameRatingModelProvider');

class GameRatingModel(final Map<String, _SpeedModel> _models) {
  factory fromJson(Map<String, dynamic> json) {
    final models = <String, _SpeedModel>{};
    for (final key in ['Blitz', 'Rapid']) {
      final m = json[key] as Map<String, dynamic>?;
      if (m == null) continue;
      final table = m['tabelle'] as Map<String, dynamic>;
      models[key] = _SpeedModel(
        coef: [for (final c in m['coef'] as List<dynamic>) (c as num).toDouble()],
        scores: [for (final c in table['score'] as List<dynamic>) (c as num).toDouble()],
        ratings: [for (final c in table['wertung'] as List<dynamic>) (c as num).toDouble()],
      );
    }
    return GameRatingModel(models);
  }

  /// Estimates the game rating of [side], or null for a game too short to judge (fewer than 10
  /// moves of that side).
  GameRatingEstimate? estimate({
    required Speed speed,
    required Side side,
    required double accuracy,
    required List<int> cps,
    required List<ClassifiedMove> moves,
  }) {
    final model =
        _models[speed == Speed.bullet || speed == Speed.blitz || speed == Speed.ultraBullet
            ? 'Blitz'
            : 'Rapid'] ??
        _models.values.firstOrNull;
    if (model == null) return null;

    final losses = <int>[];
    final evalsBefore = <int>[];
    var blunders = 0;
    var mistakes = 0;
    for (final m in moves) {
      if (m.side != side) continue;
      final i = m.ply - 1;
      if (i + 1 >= cps.length) break;
      final before = side == Side.white ? cps[i] : -cps[i];
      final after = side == Side.white ? cps[i + 1] : -cps[i + 1];
      losses.add(math.max(0, before - after));
      evalsBefore.add(before);
      // The Lichess judgements, from the drop in winning chances (-1 to 1).
      double wc(int cp) => 2 / (1 + math.exp(-0.00368208 * cp)) - 1;
      final drop = wc(before) - wc(after);
      if (drop >= 0.3) {
        blunders++;
      } else if (drop >= 0.2) {
        mistakes++;
      }
    }
    final n = losses.length;
    if (n < 10) return null;
    double mean(Iterable<int> xs) => xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;
    final balanced = [
      for (var k = 0; k < n; k++)
        if (evalsBefore[k].abs() <= 300) losses[k],
    ];
    final a = accuracy / 100;
    final features = [
      1.0,
      a,
      a * a,
      a * a * a,
      blunders / n,
      mistakes / n,
      math.log(1 + mean(losses)),
      math.log(n),
      losses.where((l) => l >= 100).length / n,
      losses.where((l) => l >= 300).length / n,
      math.log(1 + mean(losses.take(10))),
      math.log(1 + mean(balanced)),
      balanced.length / n,
    ];
    var score = 0.0;
    for (var k = 0; k < features.length && k < model.coef.length; k++) {
      score += features[k] * model.coef[k];
    }
    final value = model.interpolate(score);
    final rounded = (value / 50).round() * 50;
    return (
      value: rounded,
      low: math.max(100, rounded - kGameRatingSpread),
      high: rounded + kGameRatingSpread,
    );
  }
}

class _SpeedModel({
  required final List<double> coef,
  required final List<double> scores,
  required final List<double> ratings,
}) {
  /// Linear interpolation of [score] in the table, clamped to its ends.
  double interpolate(double score) {
    if (score <= scores.first) return ratings.first;
    if (score >= scores.last) return ratings.last;
    for (var i = 0; i + 1 < scores.length; i++) {
      if (score <= scores[i + 1]) {
        final t = (score - scores[i]) / (scores[i + 1] - scores[i]);
        return ratings[i] + t * (ratings[i + 1] - ratings[i]);
      }
    }
    return ratings.last;
  }
}
