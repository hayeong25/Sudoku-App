import 'package:flutter/services.dart';

abstract interface class GameStore {
  Future<String?> readSnapshot();
  Future<void> writeSnapshot(String snapshot);
  Future<void> resetSnapshot(String snapshot);
}

final class UnreadableSaveException implements Exception {
  const UnreadableSaveException();
}

final class PlatformGameStore implements GameStore {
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
}
