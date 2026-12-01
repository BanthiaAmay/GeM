import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gem/core/gem_categories.dart';
import 'package:gem/features/fact_deck.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  // The 2.5 MB category file cannot finish loading inside a widget test's
  // fake clock, so load it once here, on the real clock.
  await GemCategoryData.load();
  // The timed fact pop-up floats over whatever a test is about to tap.
  FactToast.debugDisabled = true;
  // Widget tests have no native audio: answer every audioplayers channel
  // (player event channels carry random ids) and pass all others through
  // unchanged, to a test's own mock or to the platform.
  const codec = StandardMethodCodec();
  binding.defaultBinaryMessenger.allMessagesHandler =
      (channel, handler, message) {
        if (channel.startsWith('xyz.luan/audioplayers')) {
          return Future.value(codec.encodeSuccessEnvelope(null));
        }
        if (handler != null) return handler(message);
        final reply = Completer<ByteData?>();
        ui.PlatformDispatcher.instance.sendPlatformMessage(
          channel,
          message,
          reply.complete,
        );
        return reply.future;
      };
  await testMain();
}
