import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

// creates multiple audio players for sound-effects with multiple android-safe fallbacks (android is silly)
// creates a new player for each play request, and disposes it on completion, to allow overlapping sounds

class SfxManager {
  SfxManager._();
  static final SfxManager instance = SfxManager._();

  Future<void> playAsset(String assetPath, {double volume = 1.0}) async {
    return runZonedGuarded(() async {
      final player = AudioPlayer();
      player.setVolume(volume);

      Future<void> _safeDispose() async {
        try {
          await player.dispose();
        } catch (_) {}
      }

      // Ensure we always dispose on completion
      StreamSubscription<void>? completeSub;
      completeSub = player.onPlayerComplete.listen((_) async {
        await _safeDispose();
        try { await completeSub?.cancel(); } catch (_) {}
      });

      // Normalize: AssetSource expects a path relative to `assets/` in pubspec
      String normalized = assetPath;
      if (normalized.startsWith('assets/')) normalized = normalized.substring(7);

      //Different fixes for various bugs i was encountering:
      // Try AssetSource first
      try {
        await player.play(AssetSource(normalized));
        return;
      } catch (_) {
        // continue to fallbacks
      }

      // Try BytesSource using rootBundle
      try {
        final data = await rootBundle.load(assetPath);
        final bytes = data.buffer.asUint8List();
        await player.play(BytesSource(bytes));
        return;
      } catch (_) {
        // continue to file fallback
      }

      try {
        final data = await rootBundle.load(assetPath);
        final bytes = data.buffer.asUint8List();
        final tmpDir = Directory.systemTemp;
        final tmpFile = File(p.join(tmpDir.path, 'sfx_${DateTime.now().millisecondsSinceEpoch}${p.extension(assetPath)}'));
        await tmpFile.writeAsBytes(bytes, flush: true);
        await player.play(DeviceFileSource(tmpFile.path));
        // schedule cleanup
        Future.delayed(const Duration(seconds: 8), () async { try { await tmpFile.delete(); } catch (_) {} });
        return;
      } catch (_) {
        try { await completeSub?.cancel(); } catch (_) {}
        await _safeDispose();
        return;
      }
    }, (error, stack) {
      // swallow unexpected async errors coming from platform/channel callbacks
    });
  }

  Future<void> playBytes(Uint8List bytes, {double volume = 1.0}) async {
    return runZonedGuarded(() async {
      final player = AudioPlayer();
      player.setVolume(volume);
      Future<void> _safeDispose() async {
        try { await player.dispose(); } catch (_) {}
      }
      StreamSubscription<void>? completeSub;
      completeSub = player.onPlayerComplete.listen((_) async { await _safeDispose(); try { await completeSub?.cancel(); } catch (_) {} });
      try {
        await player.play(BytesSource(bytes));
      } catch (_) {
        try { await completeSub?.cancel(); } catch (_) {}
        await _safeDispose();
      }
    }, (error, stack) {
      // swallow unexpected async errors coming from platform/channel callbacks
    });
  }

  Future<void> playNetwork(String url, {double volume = 1.0}) async {
    return runZonedGuarded(() async {
      final player = AudioPlayer();
      player.setVolume(volume);
      Future<void> _safeDispose() async { try { await player.dispose(); } catch (_) {} }
      StreamSubscription<void>? completeSub;
      completeSub = player.onPlayerComplete.listen((_) async { await _safeDispose(); try { await completeSub?.cancel(); } catch (_) {} });
      try {
        await player.play(UrlSource(url));
      } catch (_) {
        try { await completeSub?.cancel(); } catch (_) {}
        await _safeDispose();
      }
    }, (error, stack) {
      // swallow unexpected async errors coming from platform/channel callbacks
    });
  }
}
