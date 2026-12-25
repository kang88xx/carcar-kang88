import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../shared/components.dart';

Future<void> showWidgetGuide(BuildContext context) {
  final platform = Theme.of(context).platform;
  final ios = platform == TargetPlatform.iOS;
  final android = platform == TargetPlatform.android;
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: MediaQuery.withClampedTextScaling(
        maxScaleFactor: headlineMaxTextScale,
        child: const KeepAllText('홈 화면에 주차 위치 두기'),
      ),
      scrollable: true,
      content: SizedBox(
        width: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!android) ...[
              const Text('iPhone·iPad', style: AppText.label),
              const SizedBox(height: 8),
              const GuideStep('1', '홈 화면의 빈 곳을 길게 눌러요.'),
              const GuideStep('2', '편집 → 위젯 추가를 눌러요.'),
              const GuideStep('3', '주디를 검색하고 소형 정사각형 위젯을 추가해요.'),
              const KeepAllText(
                'iOS·iPadOS 17 이상에서 사용할 수 있어요.',
                style: AppText.caption,
              ),
            ],
            if (!ios) ...[
              if (!android) const SizedBox(height: 20),
              const Text('Android', style: AppText.label),
              const SizedBox(height: 8),
              const GuideStep('1', '홈 화면의 빈 곳을 길게 눌러요.'),
              const GuideStep('2', '위젯 목록에서 주디를 찾아요.'),
              const GuideStep('3', '2×2 위젯을 길게 눌러 원하는 자리에 놓아요.'),
            ],
            if (android)
              const KeepAllText(
                'Android 위젯의 실제 크기와 모양은 홈 화면 앱에 따라 달라질 수 있어요.',
                style: AppText.caption,
              ),
            const SizedBox(height: 20),
            const KeepAllText(
              '위젯의 ‘주차 기록’을 누르면 앱에서 카메라가 열려요. 표지판을 찍고 위치를 확인한 뒤 저장하세요.',
            ),
            const SizedBox(height: 12),
            const KeepAllText(
              '다른 가족의 새 기록은 앱을 열면 위젯에 보여요.',
              style: AppText.caption,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('닫기'),
        ),
      ],
    ),
  );
}

/// One numbered step of a short how-to.
class GuideStep extends StatelessWidget {
  const GuideStep(this.number, this.text, {super.key});
  final String number, text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Palette.highlight,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            // Fixed: the circle does not grow with the text.
            textScaler: TextScaler.noScaling,
            style: AppText.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: Palette.ink,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: KeepAllText(text)),
      ],
    ),
  );
}
