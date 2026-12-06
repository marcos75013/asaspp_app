import 'package:asaspp_app/features/dive_academy/presentation/dtr_calculation.dart';
import 'package:flutter_test/flutter_test.dart';

DtrCalculation compute({
  double depth = 24,
  double speed = 6,
  List<DtrStop> stops = const [DtrStop(6, 3)],
  int cylinderLitres = 12,
  int cylinders = 3,
  double pressure = 200,
  double reserve = 50,
}) => DtrCalculation.compute(
  depth: depth,
  speed: speed,
  stops: stops,
  cylinderLitres: cylinderLitres,
  cylinders: cylinders,
  startPressure: pressure,
  reservePressure: reserve,
);

void main() {
  test('Applique les coefficients du club et arrondit vers le haut', () {
    final a = DtrCalculation.clubDeparturePressure(
      minutes: 8,
      cylinderLitres: 12,
    );
    final b = DtrCalculation.clubDeparturePressure(
      minutes: 8,
      cylinderLitres: 15,
    );
    expect((a.raw, a.rounded), (74, 80));
    expect((b.raw, b.rounded), (66, 70));
    expect(
      DtrCalculation.clubDeparturePressure(
        minutes: 10,
        cylinderLitres: 15,
      ).rounded,
      70,
    );
    expect(
      () => DtrCalculation.clubDeparturePressure(
        minutes: double.nan,
        cylinderLitres: 12,
      ),
      throwsFormatException,
    );
  });

  test('Les paliers fournis et les déplacements composent la DTR', () {
    final result = compute();
    expect(result.travelMinutes, 4);
    expect(result.stopMinutes, 3);
    expect(result.totalMinutes, 7);
    expect(result.legs.map((leg) => leg.minutes), [3, 3, 1]);
    expect(compute(stops: []).totalMinutes, 4);
    expect(
      compute(depth: 16, speed: 8, stops: [DtrStop(5, 2.5)]).totalMinutes,
      4.5,
    );
  });

  test('La capacité et la réserve modifient le stock séparément', () {
    final a = compute();
    final b = compute(cylinderLitres: 15, cylinders: 2);
    expect(a.availableLitres, 5400);
    expect(b.availableLitres, 4500);
    expect(a.totalMinutes, b.totalMinutes);
    expect(compute(reserve: 200).availableLitres, 0);
  });

  test('Rejette une chronologie ou des pressions incohérentes', () {
    expect(() => compute(speed: 0), throwsFormatException);
    expect(() => compute(depth: double.nan), throwsFormatException);
    expect(
      () => compute(stops: [DtrStop(6, 2), DtrStop(9, 3)]),
      throwsFormatException,
    );
    expect(() => compute(stops: [DtrStop(6, 0)]), throwsFormatException);
    expect(() => compute(reserve: 210), throwsFormatException);
  });
}
