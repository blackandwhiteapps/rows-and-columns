import 'dart:math';
import 'shape.dart';

class GameState {
  static const int gridSize = 10;
  List<List<bool>> grid;
  List<Shape> availableShapes;
  int score;
  bool isGameOver;
  String? gameOverMessage;
  Set<Point> clearingCells; // Cells that are being cleared (for animation)
  bool isClearing;
  List<int> rowsToClear; // Rows being cleared
  List<int> colsToClear; // Columns being cleared

  GameState({
    required this.grid,
    required this.availableShapes,
    this.score = 0,
    this.isGameOver = false,
    this.gameOverMessage,
    Set<Point>? clearingCells,
    this.isClearing = false,
    List<int>? rowsToClear,
    List<int>? colsToClear,
  }) : clearingCells = clearingCells ?? {},
       rowsToClear = rowsToClear ?? [],
       colsToClear = colsToClear ?? [];

  GameState copyWith({
    List<List<bool>>? grid,
    List<Shape>? availableShapes,
    int? score,
    bool? isGameOver,
    String? gameOverMessage,
    Set<Point>? clearingCells,
    bool? isClearing,
    List<int>? rowsToClear,
    List<int>? colsToClear,
  }) {
    return GameState(
      grid: grid ?? this.grid.map((row) => List<bool>.from(row)).toList(),
      availableShapes: availableShapes ?? List<Shape>.from(this.availableShapes),
      score: score ?? this.score,
      isGameOver: isGameOver ?? this.isGameOver,
      gameOverMessage: gameOverMessage ?? this.gameOverMessage,
      clearingCells: clearingCells ?? this.clearingCells,
      isClearing: isClearing ?? this.isClearing,
      rowsToClear: rowsToClear ?? this.rowsToClear,
      colsToClear: colsToClear ?? this.colsToClear,
    );
  }

  // Check if a shape can be placed at a given position
  bool canPlaceShape(Shape shape, Point position) {
    final cells = shape.getCellsAt(position);
    
    // Check if all cells are within bounds
    for (final cell in cells) {
      if (cell.x < 0 || cell.x >= gridSize || cell.y < 0 || cell.y >= gridSize) {
        return false;
      }
      // Check if cell is already occupied
      if (grid[cell.y][cell.x]) {
        return false;
      }
    }
    return true;
  }

  // Place a shape on the grid
  GameState placeShape(Shape shape, Point position) {
    if (!canPlaceShape(shape, position)) {
      return this;
    }

    final newGrid = grid.map((row) => List<bool>.from(row)).toList();
    final cells = shape.getCellsAt(position);
    
    for (final cell in cells) {
      newGrid[cell.y][cell.x] = true;
    }

    // Remove the placed shape from available shapes
    final newShapes = List<Shape>.from(availableShapes);
    newShapes.remove(shape);

    // Check for completed rows and columns
    final clearingInfo = _getClearingInfo(newGrid);
    // Calculate score: 10 points per row/column, plus bonus for multiple clears
    final baseScore = clearingInfo.clearedCount * 10;
    final totalClears = clearingInfo.rowsToClear.length + clearingInfo.colsToClear.length;
    // Bonus: +5 for each additional row/column beyond the first
    // 2 clears: +5 (one additional), 3 clears: +10 (two additional), etc.
    // For 4+ clears, use exponential scaling to really reward big combos
    int bonus = 0;
    if (totalClears >= 2) {
      if (totalClears >= 4) {
        // Exponential bonus for 4+ clears: 5 * (n-1) * (n-1) / 2
        // This gives: 4 clears = 5*3*3/2 = 22.5 -> 22, 5 clears = 5*4*4/2 = 40
        // Actually, let's use: 5 * (n-1) * (n-1) for more dramatic scaling
        bonus = 5 * (totalClears - 1) * (totalClears - 1);
      } else {
        // Linear bonus for 2-3 clears: +5 per additional row
        bonus = 5 * (totalClears - 1);
      }
    }
    final newScore = score + baseScore + bonus;

    // Check if we need new shapes
    GameState newState = copyWith(
      grid: newGrid,
      availableShapes: newShapes,
      score: newScore,
      clearingCells: clearingInfo.clearingCells,
      isClearing: clearingInfo.clearingCells.isNotEmpty,
      rowsToClear: clearingInfo.rowsToClear,
      colsToClear: clearingInfo.colsToClear,
    );

    // If all shapes are used, generate new ones
    if (newState.availableShapes.isEmpty) {
      newState = newState._generateNewShapes();
    }

    // Check for game over
    if (newState.availableShapes.isNotEmpty) {
      final canPlaceAny = newState.availableShapes.any((shape) {
        for (int y = 0; y < gridSize; y++) {
          for (int x = 0; x < gridSize; x++) {
            if (newState.canPlaceShape(shape, Point(x, y))) {
              return true;
            }
          }
        }
        return false;
      });

      if (!canPlaceAny) {
        newState = newState.copyWith(
          isGameOver: true,
          gameOverMessage: 'Game Over! Final Score: ${newState.score}',
        );
      }
    }

    return newState;
  }

  _ClearingInfo _getClearingInfo(List<List<bool>> gridToCheck) {
    final rowsToClear = <int>[];
    final colsToClear = <int>[];
    final clearingCells = <Point>{};

    // Check rows
    for (int y = 0; y < gridSize; y++) {
      bool isComplete = true;
      for (int x = 0; x < gridSize; x++) {
        if (!gridToCheck[y][x]) {
          isComplete = false;
          break;
        }
      }
      if (isComplete) {
        rowsToClear.add(y);
        // Add all cells in this row to clearing set
        for (int x = 0; x < gridSize; x++) {
          clearingCells.add(Point(x, y));
        }
      }
    }

    // Check columns
    for (int x = 0; x < gridSize; x++) {
      bool isComplete = true;
      for (int y = 0; y < gridSize; y++) {
        if (!gridToCheck[y][x]) {
          isComplete = false;
          break;
        }
      }
      if (isComplete) {
        colsToClear.add(x);
        // Add all cells in this column to clearing set
        for (int y = 0; y < gridSize; y++) {
          clearingCells.add(Point(x, y));
        }
      }
    }

    return _ClearingInfo(
      clearedCount: rowsToClear.length + colsToClear.length,
      clearingCells: clearingCells,
      rowsToClear: rowsToClear,
      colsToClear: colsToClear,
    );
  }

  // Finish clearing - actually remove the cells
  GameState finishClearing() {
    if (!isClearing) return this;

    final newGrid = grid.map((row) => List<bool>.from(row)).toList();
    
    // Clear all cells that were marked for clearing
    for (final cell in clearingCells) {
      newGrid[cell.y][cell.x] = false;
    }

    return copyWith(
      grid: newGrid,
      clearingCells: {},
      isClearing: false,
      rowsToClear: [],
      colsToClear: [],
    );
  }

  GameState _generateNewShapes() {
    final shapeGenerator = ShapeGenerator();
    final newShapes = shapeGenerator.generateThreePlaceableShapes(this);
    
    return copyWith(availableShapes: newShapes);
  }

  static GameState initial() {
    final emptyGrid = List.generate(
      gridSize,
      (_) => List.generate(gridSize, (_) => false),
    );

    final state = GameState(
      grid: emptyGrid,
      availableShapes: [],
    );

    return state._generateNewShapes();
  }
}

class _ClearingInfo {
  final int clearedCount;
  final Set<Point> clearingCells;
  final List<int> rowsToClear;
  final List<int> colsToClear;

  _ClearingInfo({
    required this.clearedCount,
    required this.clearingCells,
    required this.rowsToClear,
    required this.colsToClear,
  });
}

// Shape generator that creates predefined shapes
class ShapeGenerator {
  static final List<Shape> _allShapes = [
    // Single cell
    Shape(
      id: 'single',
      pattern: [
        [true]
      ],
    ),
    // Two cells horizontal
    Shape(
      id: 'line2h',
      pattern: [
        [true, true]
      ],
    ),
    // Two cells vertical
    Shape(
      id: 'line2v',
      pattern: [
        [true],
        [true]
      ],
    ),
    // Three cells horizontal
    Shape(
      id: 'line3h',
      pattern: [
        [true, true, true]
      ],
    ),
    // Three cells vertical
    Shape(
      id: 'line3v',
      pattern: [
        [true],
        [true],
        [true]
      ],
    ),
    // L shape
    Shape(
      id: 'l1',
      pattern: [
        [true, false],
        [true, true]
      ],
    ),
    // L shape rotated
    Shape(
      id: 'l2',
      pattern: [
        [false, true],
        [true, true]
      ],
    ),
    // L shape rotated
    Shape(
      id: 'l3',
      pattern: [
        [true, true],
        [true, false]
      ],
    ),
    // L shape rotated
    Shape(
      id: 'l4',
      pattern: [
        [true, true],
        [false, true]
      ],
    ),
    // T shape
    Shape(
      id: 't1',
      pattern: [
        [true, true, true],
        [false, true, false]
      ],
    ),
    // T shape rotated
    Shape(
      id: 't2',
      pattern: [
        [false, true],
        [true, true],
        [false, true]
      ],
    ),
    // T shape rotated
    Shape(
      id: 't3',
      pattern: [
        [false, true, false],
        [true, true, true]
      ],
    ),
    // T shape rotated
    Shape(
      id: 't4',
      pattern: [
        [true, false],
        [true, true],
        [true, false]
      ],
    ),
    // Square 2x2
    Shape(
      id: 'square',
      pattern: [
        [true, true],
        [true, true]
      ],
    ),
    // Z shape
    Shape(
      id: 'z1',
      pattern: [
        [true, true, false],
        [false, true, true]
      ],
    ),
    // Z shape rotated
    Shape(
      id: 'z2',
      pattern: [
        [false, true],
        [true, true],
        [true, false]
      ],
    ),
    // Four cells horizontal
    Shape(
      id: 'line4h',
      pattern: [
        [true, true, true, true]
      ],
    ),
    // Four cells vertical
    Shape(
      id: 'line4v',
      pattern: [
        [true],
        [true],
        [true],
        [true]
      ],
    ),
  ];

  List<Shape> generateThreePlaceableShapes(GameState state) {
    final random = Random();
    final maxAttempts = 1000;
    
    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      // Pick 3 random shapes
      final selectedShapes = <Shape>[];
      final usedIndices = <int>{};
      
      while (selectedShapes.length < 3 && usedIndices.length < _allShapes.length) {
        final index = random.nextInt(_allShapes.length);
        if (!usedIndices.contains(index)) {
          usedIndices.add(index);
          selectedShapes.add(_allShapes[index]);
        }
      }

      // Try to find positions for all 3 shapes
      final placements = _findPlacementsForShapes(selectedShapes, state);
      
      if (placements != null) {
        return selectedShapes;
      }
    }

    // Fallback: return simple shapes if we can't find a valid combination
    return [
      _allShapes[0], // single
      _allShapes[1], // line2h
      _allShapes[2], // line2v
    ];
  }

  List<Point>? _findPlacementsForShapes(List<Shape> shapes, GameState state) {
    // Try all possible positions for all shapes
    for (int y1 = 0; y1 < GameState.gridSize; y1++) {
      for (int x1 = 0; x1 < GameState.gridSize; x1++) {
        final pos1 = Point(x1, y1);
        if (!state.canPlaceShape(shapes[0], pos1)) continue;

        // Place first shape temporarily
        final tempGrid1 = state.grid.map((row) => List<bool>.from(row)).toList();
        for (final cell in shapes[0].getCellsAt(pos1)) {
          tempGrid1[cell.y][cell.x] = true;
        }
        final tempState1 = state.copyWith(grid: tempGrid1);

        for (int y2 = 0; y2 < GameState.gridSize; y2++) {
          for (int x2 = 0; x2 < GameState.gridSize; x2++) {
            final pos2 = Point(x2, y2);
            if (!tempState1.canPlaceShape(shapes[1], pos2)) continue;

            // Place second shape temporarily
            final tempGrid2 = tempState1.grid.map((row) => List<bool>.from(row)).toList();
            for (final cell in shapes[1].getCellsAt(pos2)) {
              tempGrid2[cell.y][cell.x] = true;
            }
            final tempState2 = tempState1.copyWith(grid: tempGrid2);

            for (int y3 = 0; y3 < GameState.gridSize; y3++) {
              for (int x3 = 0; x3 < GameState.gridSize; x3++) {
                final pos3 = Point(x3, y3);
                if (tempState2.canPlaceShape(shapes[2], pos3)) {
                  return [pos1, pos2, pos3];
                }
              }
            }
          }
        }
      }
    }

    return null;
  }
}

