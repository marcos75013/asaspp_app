import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:asaspp_app/features/quiz/presentation/widgets/quiz_score_ring.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Le tracé du score est continu à 0, 40 et 100 %', (tester) async {
    const track = Color(0xff343c51);
    for (final score in [0, 40, 100]) {
      await tester.pumpWidget(
        Center(
          child: SizedBox.square(
            dimension: 150,
            child: QuizScoreRing(
              score: score,
              track: track,
              accent: Colors.teal,
            ),
          ),
        ),
      );
      final painter = tester
          .widget<CustomPaint>(find.byType(CustomPaint))
          .painter!;
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        painter.paint(Canvas(recorder), const Size.square(150));
        final picture = recorder.endRecording();
        final image = await picture.toImage(150, 150);
        final pixels = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        for (var degree = 1; degree < 360; degree++) {
          if ((degree - score * 3.6).abs() < 2) continue;
          final radians = degree * math.pi / 180;
          for (final radius in [67, 70, 73]) {
            final x = (75 + radius * math.sin(radians)).floor();
            final y = (75 - radius * math.cos(radians)).floor();
            final rgba = pixels.getUint32((y * 150 + x) * 4);
            expect(rgba & 255, 255);
            expect(rgba, isNot(0xffffffff));
            expect(rgba == 0x343c51ff, degree > score * 3.6);
          }
        }
        image.dispose();
        picture.dispose();
      });
    }
  });
}
