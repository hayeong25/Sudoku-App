import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

abstract interface class GameStore {
  Future<String?> readSnapshot();
  Future<void> writeSnapshot(String snapshot);
  Future<void> resetSnapshot(String snapshot);
}

abstract interface class GameProfileStore {
  Future<String?> readProfile();
  Future<void> writeProfile(String profile);
}

String gameSnapshotFingerprint(String snapshot) =>
    sha256.convert(utf8.encode(snapshot)).toString();

final class UnreadableSaveException implements Exception {
  const UnreadableSaveException();
}

final class PlatformGameStore implements GameStore, GameProfileStore {
  const PlatformGameStore();

  static const _channel = MethodChannel('dev.sudoku.offline/game_store');

  @override
  Future<String?> readSnapshot() async {
    try {
      return await _channel.invokeMethod<String>('readSnapshot');
    } on PlatformException catch (error) {
      if (error.code == 'unreadable_save') {
        throw const UnreadableSaveException();
      }
      rethrow;
    }
  }

  @override
  Future<void> writeSnapshot(String snapshot) =>
      _channel.invokeMethod<void>('writeSnapshot', snapshot);

  @override
  Future<void> resetSnapshot(String snapshot) =>
      _channel.invokeMethod<void>('resetSnapshot', snapshot);

  @override
  Future<String?> readProfile() => _channel.invokeMethod<String>('readProfile');

  @override
  Future<void> writeProfile(String profile) =>
      _channel.invokeMethod<void>('writeProfile', profile);
}
