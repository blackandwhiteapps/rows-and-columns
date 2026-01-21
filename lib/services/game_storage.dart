import 'package:hive_flutter/hive_flutter.dart';
import '../models/game_state.dart';
import '../models/shape.dart';

class GameStorage {
  static const String _boxName = 'gameState';
  static const String _key = 'currentGame';

  static Future<void> init() async {
    await Hive.initFlutter();
  }

  static Future<void> saveGameState(GameState state) async {
    // Don't save if game is over or currently clearing
    if (state.isGameOver || state.isClearing) {
      return;
    }

    final box = await Hive.openBox(_boxName);
    final data = _serializeGameState(state);
    await box.put(_key, data);
  }

  static Future<GameState?> loadGameState() async {
    try {
      final box = await Hive.openBox(_boxName);
      final data = box.get(_key);
      if (data != null) {
        return _deserializeGameState(Map<String, dynamic>.from(data as Map));
      }
    } catch (e) {
      // If loading fails, return null to start fresh
      // Error is silently handled to allow fresh game start
    }
    return null;
  }

  static Future<void> clearGameState() async {
    final box = await Hive.openBox(_boxName);
    await box.delete(_key);
  }

  static Map<String, dynamic> _serializeGameState(GameState state) {
    return {
      'grid': state.grid.map((row) => row.map((cell) => cell ? 1 : 0).toList()).toList(),
      'availableShapes': state.availableShapes.map((shape) => {
        'id': shape.id,
        'pattern': shape.pattern.map((row) => row.map((cell) => cell ? 1 : 0).toList()).toList(),
      }).toList(),
      'score': state.score,
      'isGameOver': state.isGameOver,
      'gameOverMessage': state.gameOverMessage,
    };
  }

  static GameState _deserializeGameState(Map<String, dynamic> data) {
    // Deserialize grid
    final gridData = data['grid'] as List;
    final grid = gridData.map((row) => 
      (row as List).map((cell) => cell == 1).toList()
    ).toList();

    // Deserialize shapes
    final shapesData = data['availableShapes'] as List;
    final availableShapes = shapesData.map((shapeData) {
      final patternData = shapeData['pattern'] as List;
      final pattern = patternData.map((row) => 
        (row as List).map((cell) => cell == 1).toList()
      ).toList();
      return Shape(
        id: shapeData['id'] as String,
        pattern: pattern,
      );
    }).toList();

    return GameState(
      grid: grid,
      availableShapes: availableShapes,
      score: data['score'] as int? ?? 0,
      isGameOver: data['isGameOver'] as bool? ?? false,
      gameOverMessage: data['gameOverMessage'] as String?,
    );
  }
}

