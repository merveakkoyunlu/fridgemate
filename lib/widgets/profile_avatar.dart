import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

class ProfileAvatar extends StatelessWidget {
  final Stream<Uint8List?>? photoStream;
  final double radius;
  final IconData fallbackIcon;
  final Color? backgroundColor;
  final Color? iconColor;

  const ProfileAvatar({
    super.key,
    required this.photoStream,
    this.radius = 23,
    this.fallbackIcon = Icons.person_outline,
    this.backgroundColor,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    Widget fallbackAvatar() {
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor ?? colors.primaryContainer,
        child: Icon(fallbackIcon, color: iconColor ?? colors.primary),
      );
    }

    if (photoStream == null) {
      return fallbackAvatar();
    }

    return StreamBuilder<Uint8List?>(
      stream: photoStream,
      builder: (context, snapshot) {
        final photo = snapshot.data;

        if (snapshot.hasError ||
            snapshot.connectionState == ConnectionState.waiting ||
            photo == null ||
            photo.isEmpty) {
          return fallbackAvatar();
        }

        return ClipOval(
          child: Image.memory(
            photo,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            gaplessPlayback: false,
            errorBuilder: (context, error, stackTrace) {
              return fallbackAvatar();
            },
          ),
        );
      },
    );
  }
}
