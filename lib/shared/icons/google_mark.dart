import 'package:flutter/widgets.dart';

/// Google "G" 표시 — 연결된 계정 줄의 앞 아이콘. lucide 에 브랜드 로고가 없어 그린다. 모양은 그루 SSO 로그인 단추의
/// `GoogleIcon`(24 칸 격자 svg 네 조각)과 같다. 크기는 앞 자리 아이콘(22)에 고정이고 글자 배율을 받지 않는다(틀 —
/// 글자 크기는 내용만 커진다). 장식이라 읽지 않는다 — 뜻은 줄 제목("Google")이 말한다.
class PGoogleMark extends StatelessWidget {
  const PGoogleMark({super.key});

  /// 한 변 — List 앞 자리 아이콘 크기(list.yaml icon.size 22). 간격 토큰에 없는 값이라 스펙 값 그대로.
  static const double size = 22;

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: CustomPaint(
      key: ValueKey('google-mark'),
      size: Size.square(size),
      painter: GoogleMarkPainter(),
    ),
  );
}

/// [PGoogleMark] 의 그림 — 24 칸 격자의 네 조각(파랑 · 초록 · 노랑 · 빨강)을 [size] 에 맞춰 늘린다.
@visibleForTesting
class GoogleMarkPainter extends CustomPainter {
  const GoogleMarkPainter();

  // 상표라 원래 네 색 그대로다(토큰 규칙 밖, 기관 색 표와 같은 남의 표시) — 라이트 · 다크 같은 색, SSO `GoogleIcon` 과 같은 취지.
  static const blue = Color(0xFF4285F4);
  static const green = Color(0xFF34A853);
  static const yellow = Color(0xFFFBBC05);
  static const red = Color(0xFFEA4335);

  static Path _blue() => Path()
    ..moveTo(22.56, 12.25)
    ..cubicTo(22.56, 11.47, 22.49, 10.72, 22.36, 10.0)
    ..lineTo(12.0, 10.0)
    ..lineTo(12.0, 14.26)
    ..lineTo(17.92, 14.26)
    ..cubicTo(17.66, 15.63, 16.88, 16.79, 15.71, 17.57)
    ..lineTo(15.71, 20.34)
    ..lineTo(19.28, 20.34)
    ..cubicTo(21.36, 18.42, 22.56, 15.6, 22.56, 12.25)
    ..close();

  static Path _green() => Path()
    ..moveTo(12.0, 23.0)
    ..cubicTo(14.97, 23.0, 17.46, 22.02, 19.28, 20.34)
    ..lineTo(15.71, 17.57)
    ..cubicTo(14.73, 18.23, 13.48, 18.63, 12.0, 18.63)
    ..cubicTo(9.14, 18.63, 6.71, 16.7, 5.84, 14.1)
    ..lineTo(2.18, 14.1)
    ..lineTo(2.18, 16.94)
    ..cubicTo(3.99, 20.53, 7.7, 23.0, 12.0, 23.0)
    ..close();

  static Path _yellow() => Path()
    ..moveTo(5.84, 14.09)
    ..cubicTo(5.62, 13.43, 5.49, 12.73, 5.49, 12.0)
    ..cubicTo(5.49, 11.27, 5.62, 10.57, 5.84, 9.91)
    ..lineTo(5.84, 7.07)
    ..lineTo(2.18, 7.07)
    ..cubicTo(1.43, 8.55, 1.0, 10.22, 1.0, 12.0)
    ..cubicTo(1.0, 13.78, 1.43, 15.45, 2.18, 16.93)
    ..lineTo(5.03, 14.71)
    ..lineTo(5.84, 14.09)
    ..close();

  static Path _red() => Path()
    ..moveTo(12.0, 5.38)
    ..cubicTo(13.62, 5.38, 15.06, 5.94, 16.21, 7.02)
    ..lineTo(19.36, 3.87)
    ..cubicTo(17.45, 2.09, 14.97, 1.0, 12.0, 1.0)
    ..cubicTo(7.7, 1.0, 3.99, 3.47, 2.18, 7.07)
    ..lineTo(5.84, 9.91)
    ..cubicTo(6.71, 7.31, 9.14, 5.38, 12.0, 5.38)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24, size.height / 24);
    final paint = Paint()..isAntiAlias = true;
    for (final (path, brand) in [
      (_blue(), blue),
      (_green(), green),
      (_yellow(), yellow),
      (_red(), red),
    ]) {
      canvas.drawPath(path, paint..color = brand);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GoogleMarkPainter old) => false;
}
