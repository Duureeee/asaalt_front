import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme.dart';
import '../../widgets/common.dart';
import 'consent_screen.dart';
import 'phone_screen.dart';

/// "01 Welcome": the first screen a new user sees.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height * 0.66,
            child: ShaderMask(
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.6, 1],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: const PhotoBackdrop(
                asset: 'assets/welcome.jpg',
                fallback: _NightArt(),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(child: _content(context)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(children: [AppLogo(), SizedBox(width: 10), _Name()]),
          const Spacer(),
          Text.rich(
            const TextSpan(
              children: [
                TextSpan(text: 'Машинаа хүйтэнд\nурьдчилан '),
                TextSpan(
                  text: 'халаагаарай.',
                  style: TextStyle(color: AppColors.accent),
                ),
              ],
            ),
            style: AppText.display.copyWith(fontSize: 33),
          ),
          const SizedBox(height: 12),
          const Text(
            'Алсаас асаах, байршил, хулгайн эсрэг дохиолол — '
            'нэг аппликейшнд.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 14.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          const _Feature(
            icon: LucideIcons.power,
            color: AppColors.accent,
            background: AppColors.accentSoft,
            text: 'Хаанаас ч алсаас асаана',
          ),
          const _Feature(
            icon: LucideIcons.snowflake,
            color: AppColors.blue,
            background: AppColors.blueSoft,
            text: '−25°-аас хүйтэнд автоматаар',
          ),
          const _Feature(
            icon: LucideIcons.shieldCheck,
            color: AppColors.green,
            background: AppColors.greenSoft,
            text: 'Интернэтгүй үед SMS-ээр ажиллана',
          ),
          const SizedBox(height: 22),
          GradientButton(
            label: 'Эхлэх',
            trailingIcon: LucideIcons.arrowRight,
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const ConsentScreen())),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const PhoneScreen())),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text('Надад бүртгэл бий'),
          ),
        ],
      ),
    );
  }
}

/// Orange rounded square with the power sign.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: kAccentGradient,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(
        LucideIcons.power,
        color: AppColors.onAccent,
        size: size * 0.55,
      ),
    );
  }
}

class _Name extends StatelessWidget {
  const _Name();

  @override
  Widget build(BuildContext context) => const Text(
    'Асаалт',
    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
  );
}

/// Stand-in for the design's night photo: tail-light glow and the car.
class _NightArt extends StatelessWidget {
  const _NightArt();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1A2330), Color(0xFF0E1319)],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.2, 0.15),
              radius: 0.7,
              colors: [Color(0x55FF3B30), Color(0x00FF3B30)],
            ),
          ),
        ),
        Align(
          alignment: const Alignment(0.35, 0.05),
          child: FractionallySizedBox(
            widthFactor: 0.95,
            child: Opacity(
              opacity: 0.8,
              child: RotatedBox(
                quarterTurns: 1,
                child: Image.asset('assets/car_top.png', fit: BoxFit.contain),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
  });
  final IconData icon;
  final Color color;
  final Color background;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          TileIcon(icon, color: color, background: background, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
