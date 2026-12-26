import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

/// Sound and touch. Each sound has three takes at slightly different pitch and
/// the same take never plays twice in a row. Silent until [init] has run, so
/// tests never touch the audio plugin. A sound that fails must never stop play.
abstract final class Sfx {
  static const _prefsKey = 'moat_sound';
  static const _takes = 3;

  static final ValueNotifier<bool> on = ValueNotifier(true);
  static final Random _rnd = Random();
  static final Map<String, int> _last = {};
  static final List<AudioPlayer> _pool = [];
  static AudioPlayer? _room;
  static int _next = 0;
  static bool _ready = false;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    on.value = prefs.getBool(_prefsKey) ?? true;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(
          respectSilence: true,
          focus: AudioContextConfigFocus.mixWithOthers,
        ).build(),
      );
      for (var i = 0; i < 5; i++) {
        _pool.add(AudioPlayer()..setReleaseMode(ReleaseMode.stop));
      }
      _ready = true;
    } catch (e) {
      debugPrint('sound off: $e');
    }
  }

  static Future<void> toggle() async {
    on.value = !on.value;
    if (!on.value) await _room?.stop();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, on.value);
    if (on.value) play('key');
  }

  static void play(String name, {double volume = 0.8}) {
    if (!_ready || !on.value) return;
    var take = _rnd.nextInt(_takes);
    if (take == _last[name]) take = (take + 1) % _takes;
    _last[name] = take;
    final player = _pool[_next++ % _pool.length];
    player.play(AssetSource('sfx/$name$take.wav'), volume: volume).catchError((Object e) {
      debugPrint('sfx $name: $e');
    });
  }

  /// The room itself: hum, faint rain, a clock. Started by the first tap,
  /// because browsers refuse sound before one.
  static void room() {
    if (!_ready || !on.value || _room?.state == PlayerState.playing) return;
    final p = _room ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
    p.play(AssetSource('sfx/room.wav'), volume: 0.18).catchError((Object e) {
      debugPrint('room: $e');
    });
  }

  static void thump() => HapticFeedback.heavyImpact();
  static void tap() => HapticFeedback.selectionClick();
}
