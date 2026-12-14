import 'package:flutter/material.dart';

import '../config/theme.dart';

/// The Minna Ride mark: a rounded square with a car, plus the wordmark.
class MinnaLogo extends StatelessWidget {
  const MinnaLogo({super.key, this.size = 88, this.onGreen = true, this.showText = true});

  final double size;
  final bool onGreen;
  final bool showText;

  @override
  Widget build(BuildContext context) {
    final fg = onGreen ? Colors.white : AppColors.black;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: onGreen ? Colors.white : AppColors.green,
            borderRadius: BorderRadius.circular(size * 0.3),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 24, offset: const Offset(0, 10))],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(Icons.local_taxi_rounded, size: size * 0.56, color: onGreen ? AppColors.green : Colors.white),
              Positioned(
                right: size * 0.16,
                top: size * 0.16,
                child: Container(
                  width: size * 0.14,
                  height: size * 0.14,
                  decoration: BoxDecoration(color: onGreen ? AppColors.black : Colors.white, shape: BoxShape.circle),
                ),
              ),
            ],
          ),
        ),
        if (showText) ...[
          SizedBox(height: size * 0.22),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'Minna', style: TextStyle(color: fg)),
              TextSpan(text: ' Ride', style: TextStyle(color: onGreen ? AppColors.black : AppColors.green)),
            ]),
            style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w900, letterSpacing: -0.5),
          ),
        ],
      ],
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.loading = false, this.color, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: loading ? null : onPressed,
      style: color == null ? null : ElevatedButton.styleFrom(backgroundColor: color),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: loading
            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 22), const SizedBox(width: 8)],
                  Text(label),
                ],
              ),
      ),
    );
  }
}

/// Network photo with an initials fallback (works offline too).
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.url = '', this.radius = 26});

  final String name;
  final String url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();
    // The built-in demo avatars ship with the app, so they show instantly and offline.
    final bundled = RegExp(r'/static/avatars/([a-z0-9_]+\.png)$').firstMatch(url);
    final ImageProvider? image = url.isEmpty
        ? null
        : bundled != null
            ? AssetImage('assets/avatars/${bundled.group(1)}')
            : url.startsWith('http')
                ? NetworkImage(url)
                : null;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.greenLight,
      foregroundImage: image,
      onForegroundImageError: image == null ? null : (_, _) {},
      child: Text(initials, style: TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.w800, fontSize: radius * 0.6)),
    );
  }
}

class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.value, this.onChanged, this.size = 40});

  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (i) {
        final filled = i < value;
        return GestureDetector(
          onTap: onChanged == null ? null : () => onChanged!(i + 1),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AnimatedScale(
              scale: filled ? 1.0 : 0.88,
              duration: const Duration(milliseconds: 180),
              child: Icon(filled ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: size, color: filled ? AppColors.amber : AppColors.grey200),
            ),
          ),
        );
      }),
    );
  }
}

/// White rounded panel that sits on top of the map.
class SheetCard extends StatelessWidget {
  const SheetCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 10, 20, 20)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 24, offset: const Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: AppColors.grey200, borderRadius: BorderRadius.circular(3)),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Round white floating button used over the map.
class MapFab extends StatelessWidget {
  const MapFab({super.key, required this.icon, required this.onTap, this.color = Colors.white, this.iconColor = AppColors.black});

  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(12), child: Icon(icon, color: iconColor)),
      ),
    );
  }
}

/// Pickup / drop-off rows joined by a dotted line.
class RouteSummary extends StatelessWidget {
  const RouteSummary({super.key, required this.pickup, required this.dropoff, this.onPickupTap, this.onDropoffTap, this.dense = false});

  final String pickup;
  final String dropoff;
  final VoidCallback? onPickupTap;
  final VoidCallback? onDropoffTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: dense ? 14 : 15.5, fontWeight: FontWeight.w600);
    Widget row(IconData? icon, Color color, bool square, String label, String text, VoidCallback? onTap) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: dense ? 6 : 10),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    shape: square ? BoxShape.rectangle : BoxShape.circle,
                    borderRadius: square ? BorderRadius.circular(2) : null,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!dense) Text(label, style: const TextStyle(fontSize: 12, color: AppColors.grey600)),
                      Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (onTap != null) const Icon(Icons.chevron_right_rounded, color: AppColors.grey400),
              ],
            ),
          ),
        );

    return Stack(
      children: [
        Positioned(
          left: 5.5,
          top: dense ? 22 : 30,
          bottom: dense ? 22 : 30,
          child: Container(width: 1.5, color: AppColors.grey200),
        ),
        Column(
          children: [
            row(null, AppColors.green, false, 'Pickup', pickup, onPickupTap),
            row(null, AppColors.black, true, 'Drop-off', dropoff, onDropoffTap),
          ],
        ),
      ],
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            ?trailing,
          ],
        ),
      );
}

void showSnack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}
