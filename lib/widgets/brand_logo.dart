import 'package:material_ui/material_ui.dart';

/// Renders the Zewar Hisaab gold ring & diamond mark from bundled assets.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/logo_mark.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'Zewar Hisaab',
    );
  }
}
