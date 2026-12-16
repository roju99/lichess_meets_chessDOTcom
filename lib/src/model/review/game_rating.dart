import 'dart:convert';
import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/common/speed.dart';
import 'package:lichess_mobile/src/model/review/move_classification.dart';

/// The game rating ("Spielbewertung"): the chess.com rating of the players who typically play like
/// this, estimated from the accuracy and the errors of one game (parameters v3, calibrated on
/// chess.com games).
///
/// A rough estimate (on the test data, about 320 points from the real rating on average), so it is
/// shown as a range, marked as an estimate.
typedef GameRatingEstimate = ({int value, int low, int high});

/// Half the width of the range shown around the estimate, about the mean error of the estimate.
const kGameRatingSpread = 350;

/// The parameters calibrated on chess.com games (`assets/schach/spielbewertung.json`, v3).
final gameRatingModelProvider = FutureProvider<GameRatingModel>((ref) async {
  final json = await rootBundle.loadString('assets/schach/spielbewertung.json');
  return GameRatingModel.fromJson(jsonDecode(json) as Map<String, dynamic>);
}, name: 'GameRatingModelProvider');

class GameRatingModel(
  final Map<String, _SpeedModel> _models,
  final List<double> _accuracyCoef,
  final double _factor,
  final double _offset,
) {
  factory fromJson(Map<String, dynamic> json) {
    List<double> doubles(Object? list) => [
      for (final c in list! as List<dynamic>) (c as num).toDouble(),
    ];
    final rating = json['spielbewertung_chesscom'] as Map<String, dynamic>;
    final models = <String, _SpeedModel>{};
    for (final key in ['Blitz', 'Rapid']) {
      final m = rating[key] as Map<String, dynamic>?;
      if (m == null) continue;
      final table = m['tabelle'] as Map<String, dynamic>;
      models[key] = _SpeedModel(
        coef: doubles(m['coef']),
        scores: doubles(table['score']),
        ratings: doubles(table['wertung']),
      );
    }
    final conversion = rating['umrechnung'] as Map<String, dynamic>;
    return GameRatingModel(
      models,
      doubles((json['genauigkeit_chesscom'] as Map<String, dynamic>)['coef']),
      (conversion['faktor'] as num).toDouble(),
      (conversion['offset'] as num).toDouble(),
    );
  }

  /// The accuracy of [side] on the chess.com scale, from its Lichess [accuracy] and its errors.
  ///
  /// For a game too short for the full formula (fewer than 10 moves), the simple conversion.
  double chessComAccuracy({
    required Side side,
    required double accuracy,
    required List<int> cps,
    required List<ClassifiedMove> moves,
  }) {
    final features = _features(side: side, accuracy: accuracy, cps: cps, moves: moves);
    if (features == null) return (0.658 * accuracy + 20.1).clamp(0, 100);
    return _dot(features, _accuracyCoef).clamp(0, 100);
  }

  /// Estimates the game rating of [side] on the chess.com scale, or null for a game too short to
  /// judge (fewer than 10 moves of that side).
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
    final features = _features(side: side, accuracy: accuracy, cps: cps, moves: moves);
    if (features == null) return null;
    final lichessRating = model.interpolate(_dot(features, model.coef));
    final value = (_factor * lichessRating + _offset).clamp(100, 3000);
    final rounded = (value / 50).round() * 50;
    return (
      value: rounded,
      low: math.max(100, rounded - kGameRatingSpread),
      high: rounded + kGameRatingSpread,
    );
  }

  static double _dot(List<double> features, List<double> coef) {
    var sum = 0.0;
    for (var k = 0; k < features.length && k < coef.length; k++) {
      sum += features[k] * coef[k];
    }
    return sum;
  }

  /// The features of the models (`merkmale` in the parameters), or null for fewer than 10 moves.
  static List<double>? _features({
    required Side side,
    required double accuracy,
    required List<int> cps,
    required List<ClassifiedMove> moves,
  }) {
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
      // Win % lost (on -1 to 1): a blunder from 15 points, a mistake from 10 points of Win %.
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
    return [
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
