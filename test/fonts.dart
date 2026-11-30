import 'dart:io';

import 'package:flutter/services.dart';

/// Loads real fonts so widget tests measure text like a phone does (the default
/// test font is much wider and causes false overflows).
///
/// The app uses the platform font (San Francisco on iOS). Flutter asks for it as
/// CupertinoSystemText / CupertinoSystemDisplay; on a Mac we borrow the system's
/// SF font for local test renders only. It is never bundled with the app.
Future<void> loadAppFonts() async {
  const sf = '/System/Library/Fonts/SFNS.ttf';
  if (File(sf).existsSync()) {
    for (final family in ['CupertinoSystemText', 'CupertinoSystemDisplay']) {
      await (FontLoader(family)..addFont(_file(sf))).load();
    }
  }
  await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
        rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
      ))
      .load();
  final root = Platform.environment['FLUTTER_ROOT']!;
  await (FontLoader('MaterialIcons')..addFont(
        _file(
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ),
      ))
      .load();
}

Future<ByteData> _file(String path) =>
    File(path).readAsBytes().then((b) => ByteData.view(b.buffer));
