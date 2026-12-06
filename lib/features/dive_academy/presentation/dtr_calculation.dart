class DtrStop {
  const DtrStop(this.depth, this.minutes);

  final double depth;
  final double minutes;
}

class DtrLeg {
  const DtrLeg(this.from, this.to, this.minutes, {this.isStop = false});

  final double from, to, minutes;
  final bool isStop;
}

/// Arithmetic on an exercise timeline supplied by the learner.
class DtrCalculation {
  DtrCalculation._(
    this.legs,
    this.travelMinutes,
    this.stopMinutes,
    this.availableLitres,
  );

  final List<DtrLeg> legs;
  final double travelMinutes, stopMinutes, availableLitres;

  double get totalMinutes => travelMinutes + stopMinutes;

  static const maxClubDtrMinutes = 100;

  static ({int rate, double raw, int rounded}) clubDeparturePressure({
    required double minutes,
    required int cylinderLitres,
  }) {
    final barsPerMinute = switch (cylinderLitres) {
      12 => 3,
      15 => 2,
      _ => throw ArgumentError.value(cylinderLitres),
    };
    final raw = minutes * barsPerMinute + 50;
    if (!minutes.isFinite || minutes <= 0 || minutes > maxClubDtrMinutes) {
      throw const FormatException('Vérifie la DTR du scénario.');
    }
    return (rate: barsPerMinute, raw: raw, rounded: (raw / 10).ceil() * 10);
  }

  static DtrCalculation compute({
    required double depth,
    required double speed,
    required List<DtrStop> stops,
    required int cylinderLitres,
    required int cylinders,
    required double startPressure,
    required double reservePressure,
  }) {
    if (!depth.isFinite ||
        depth <= 0 ||
        depth > 120 ||
        !speed.isFinite ||
        speed <= 0 ||
        speed > 60) {
      throw const FormatException(
        'Vérifie la profondeur et la vitesse du scénario.',
      );
    }
    if (!const [12, 15].contains(cylinderLitres) ||
        cylinders < 1 ||
        cylinders > 3 ||
        !startPressure.isFinite ||
        !reservePressure.isFinite ||
        reservePressure < 0 ||
        startPressure < reservePressure ||
        startPressure > 350) {
      throw const FormatException(
        'Vérifie les blocs et les pressions. La réserve doit être comprise entre 0 et la pression de départ.',
      );
    }
    final legs = <DtrLeg>[];
    var previous = depth;
    var travel = 0.0;
    var stopTime = 0.0;
    for (final stop in stops) {
      if (!stop.depth.isFinite ||
          stop.depth <= 0 ||
          stop.depth >= previous ||
          !stop.minutes.isFinite ||
          stop.minutes <= 0 ||
          stop.minutes > 120) {
        throw const FormatException(
          'Place les paliers du plus profond au moins profond, avec une durée positive.',
        );
      }
      final minutes = (previous - stop.depth) / speed;
      if (!minutes.isFinite) {
        throw const FormatException('Vérifie la vitesse du scénario.');
      }
      legs.add(DtrLeg(previous, stop.depth, minutes));
      legs.add(DtrLeg(stop.depth, stop.depth, stop.minutes, isStop: true));
      travel += minutes;
      stopTime += stop.minutes;
      previous = stop.depth;
    }
    final lastLeg = previous / speed;
    travel += lastLeg;
    if (!travel.isFinite || travel + stopTime > 1440) {
      throw const FormatException(
        'La chronologie de cet exercice doit tenir dans une journée.',
      );
    }
    legs.add(DtrLeg(previous, 0, lastLeg));
    return DtrCalculation._(
      List.unmodifiable(legs),
      travel,
      stopTime,
      cylinders * cylinderLitres * (startPressure - reservePressure),
    );
  }
}
