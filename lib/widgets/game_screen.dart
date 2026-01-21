import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/game_state.dart';
import '../models/shape.dart';
import '../services/game_storage.dart';
import 'game_grid.dart';
import 'draggable_shape.dart';
import 'water_drop_effect.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late GameState gameState = GameState.initial(); // Initialize with default state
  Shape? draggedShape;
  Point? dragPosition;
  bool isDragging = false;
  Offset? dragOffset;
  double get cellSize {
    // Calculate cell size based on available screen width
    final screenWidth = MediaQuery.of(context).size.width;
    final availableWidth = screenWidth - 16.0; // Account for padding
    return (availableWidth / GameState.gridSize).floorToDouble();
  }
  final List<int> _activeWaterDrops = []; // Track active water drop effects

  @override
  void initState() {
    super.initState();
    _loadGameState();
  }

  Future<void> _loadGameState() async {
    final savedState = await GameStorage.loadGameState();
    if (mounted) {
      setState(() {
        gameState = savedState ?? GameState.initial();
      });
    }
  }

  void _restartGame() async {
    await GameStorage.clearGameState();
    setState(() {
      gameState = GameState.initial();
      draggedShape = null;
      dragPosition = null;
      isDragging = false;
      dragOffset = null;
    });
  }

  Point? _getGridPosition(Offset localPosition, double cellSize) {
    final gridX = (localPosition.dx / cellSize).floor();
    final gridY = (localPosition.dy / cellSize).floor();
    
    if (gridX >= 0 && gridX < GameState.gridSize &&
        gridY >= 0 && gridY < GameState.gridSize) {
      return Point(gridX, gridY);
    }
    return null;
  }

  void _onShapeDragStart(Shape shape, Offset position) {
    HapticFeedback.lightImpact();
    setState(() {
      draggedShape = shape;
      isDragging = true;
      dragOffset = position;
    });
  }

  void _onShapeDragUpdate(Offset position) {
    if (draggedShape == null) return;

    // Calculate position relative to grid
    final gridWidgetKey = _gridKey;
    if (gridWidgetKey.currentContext != null) {
      final RenderBox? renderBox =
          gridWidgetKey.currentContext!.findRenderObject() as RenderBox?;
      if (renderBox != null) {
        final localPosition = renderBox.globalToLocal(position);
        
        // Check if cursor is over the grid
        if (localPosition.dx >= 0 && localPosition.dx < renderBox.size.width &&
            localPosition.dy >= 0 && localPosition.dy < renderBox.size.height) {
          // Calculate cell size from render box size
          final currentCellSize = renderBox.size.width / GameState.gridSize;
          final gridPos = _getGridPosition(localPosition, currentCellSize);
          
          if (gridPos != null) {
            // Snap to grid - position shape so touch point is at bottom center of shape
            // Center horizontally, position so bottom of shape aligns with touch point row
            final snappedX = (gridPos.x - draggedShape!.width / 2).round();
            // Position so bottom edge of shape is at the touch point row
            // If touch is at row y, and shape height is h, top should be at y - h + 1
            // But we want to allow placing on bottom row, so adjust calculation
            final snappedY = (gridPos.y - draggedShape!.height + 1).clamp(
              0, 
              GameState.gridSize - draggedShape!.height
            );
            
            // Clamp to valid positions
            final snappedPos = Point(
              snappedX.clamp(0, GameState.gridSize - draggedShape!.width),
              snappedY,
            );
            
            setState(() {
              dragPosition = snappedPos;
              dragOffset = position;
            });
            return;
          }
        }
        
        // Cursor is outside grid
        setState(() {
          dragPosition = null;
          dragOffset = position;
        });
      }
    }
  }

  void _onShapeDragEnd(Shape shape) {
    if (draggedShape == null || dragPosition == null) {
      setState(() {
        draggedShape = null;
        dragPosition = null;
        isDragging = false;
        dragOffset = null;
      });
      return;
    }

    // Check if placement is valid
    if (gameState.canPlaceShape(shape, dragPosition!)) {
      setState(() {
        gameState = gameState.placeShape(shape, dragPosition!);
        draggedShape = null;
        dragPosition = null;
        isDragging = false;
        dragOffset = null;
      });

      // Save game state after placement
      GameStorage.saveGameState(gameState);

      // Haptic feedback for successful placement
      HapticFeedback.mediumImpact();

      // Wait for clearing animation if any
      if (gameState.isClearing) {
        // Haptic feedback for clearing - give it a slight delay to feel the placement first
        Future.delayed(const Duration(milliseconds: 100), () {
          HapticFeedback.heavyImpact();
        });
        
        // Trigger water drop effects for each cleared row and column
        // Start first effect after 3 squares have animated (3 * 100ms = 300ms)
        // Then stagger subsequent effects by 3 squares (300ms) each
        final totalClears = gameState.rowsToClear.length + gameState.colsToClear.length;
        final initialDelay = 3 * 100; // Start after 3 squares
        final staggerDelay = 3 * 100; // 3 squares between each effect
        
        for (int i = 0; i < totalClears; i++) {
          final delay = initialDelay + (i * staggerDelay);
          Future.delayed(Duration(milliseconds: delay), () {
            if (mounted) {
              setState(() {
                _activeWaterDrops.add(i);
              });
              
              // Remove the effect after animation completes (1200ms for slower animation)
              Future.delayed(const Duration(milliseconds: 1200), () {
                if (mounted) {
                  setState(() {
                    _activeWaterDrops.remove(i);
                  });
                }
              });
            }
          });
        }
        
        // Wait for all water drop animations to complete (1200ms per effect + stagger)
        // Also need to account for cell fade animations
        final cellAnimationDuration = gameState.clearingCells.length * 100 + 500;
        final waterDropDuration = totalClears * 200 + 1200;
        final animationDuration = cellAnimationDuration > waterDropDuration 
            ? cellAnimationDuration 
            : waterDropDuration;
        Future.delayed(Duration(milliseconds: animationDuration), () {
          if (mounted) {
            setState(() {
              gameState = gameState.finishClearing();
            });
            
            // Save game state after clearing animation completes
            GameStorage.saveGameState(gameState);
            
            // Check for game over after clearing
            if (gameState.isGameOver) {
              // Clear saved state when game is over
              GameStorage.clearGameState();
              Future.delayed(const Duration(milliseconds: 100), () {
                HapticFeedback.heavyImpact();
              });
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _showGameOverDialog();
              });
            } else if (gameState.availableShapes.isEmpty) {
              // New shapes generated
              Future.delayed(const Duration(milliseconds: 100), () {
                HapticFeedback.lightImpact();
              });
            }
          }
        });
      } else {
        // Show game over dialog if needed
        if (gameState.isGameOver) {
          Future.delayed(const Duration(milliseconds: 100), () {
            HapticFeedback.heavyImpact();
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showGameOverDialog();
          });
        }
      }
    } else {
      // Invalid placement, return shape
      HapticFeedback.selectionClick();
      setState(() {
        draggedShape = null;
        dragPosition = null;
        isDragging = false;
        dragOffset = null;
      });
    }
  }

  void _showGameOverDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black,
        title: const Text(
          'Game Over',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          gameState.gameOverMessage ?? 'Final Score: ${gameState.score}',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _restartGame();
            },
            child: const Text(
              'Play Again',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  final GlobalKey _gridKey = GlobalKey();
  final GlobalKey _scoreKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final currentCellSize = cellSize;
    final gridHeight = currentCellSize * GameState.gridSize;
    final fixedGridTop = 100.0; // Fixed position from top
    
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Main game area
            Column(
              children: [
                // Score
                Padding(
                  key: _scoreKey,
                  padding: const EdgeInsets.all(12.0),
                  child: Text(
                    'Score: ${gameState.score}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                // Fixed grid position
                SizedBox(height: fixedGridTop - 80), // Adjust for score height
                // Grid - fixed position
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: SizedBox(
                      width: currentCellSize * GameState.gridSize,
                      height: gridHeight,
                      child: Stack(
                        children: [
                          GameGrid(
                            key: _gridKey,
                            grid: gameState.grid,
                            cellSize: currentCellSize,
                            clearingCells: gameState.clearingCells,
                          ),
                          // Grid preview - show shape snapped to grid
                          if (isDragging && draggedShape != null && dragPosition != null)
                            Positioned(
                              left: dragPosition!.x * currentCellSize,
                              top: dragPosition!.y * currentCellSize,
                              child: IgnorePointer(
                                child: Opacity(
                                  opacity: gameState.canPlaceShape(draggedShape!, dragPosition!) ? 0.7 : 0.3,
                                  child: DraggableShape(
                                    shape: draggedShape!,
                                    cellSize: currentCellSize,
                                    isDragging: true,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Spacer to push shapes to bottom
                const Spacer(),
                // Available shapes - fixed at bottom
                Container(
                  color: Colors.black,
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: gameState.availableShapes.map((shape) {
                      return _ShapeHolder(
                        shape: shape,
                        cellSize: currentCellSize,
                        onDragStart: (shape, position) =>
                            _onShapeDragStart(shape, position),
                        onDragUpdate: _onShapeDragUpdate,
                        onDragEnd: (shape) => _onShapeDragEnd(shape),
                        isDragging: isDragging && draggedShape == shape,
                        dragPosition: draggedShape == shape ? dragPosition : null,
                        dragOffset: draggedShape == shape ? dragOffset : null,
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            // Dragging overlay - show shape completely above touch point
            if (isDragging && draggedShape != null && dragOffset != null)
              Positioned(
                left: dragOffset!.dx - (draggedShape!.width * currentCellSize / 2), // Center horizontally
                top: dragOffset!.dy - (draggedShape!.height * currentCellSize) - 20, // Bottom of shape above thumb with gap
                child: IgnorePointer(
                  child: DraggableShape(
                    shape: draggedShape!,
                    cellSize: currentCellSize,
                    isDragging: true,
                  ),
                ),
              ),
            // Water drop effects for cleared rows/columns
            ..._activeWaterDrops.map((index) => IgnorePointer(
              child: WaterDropEffect(
                key: ValueKey('waterdrop_$index'),
                color: Colors.white,
              ),
            )),
          ],
        ),
      ),
    );
  }
}

class _ShapeHolder extends StatefulWidget {
  final Shape shape;
  final double cellSize;
  final Function(Shape, Offset) onDragStart;
  final Function(Offset) onDragUpdate;
  final Function(Shape) onDragEnd;
  final bool isDragging;
  final Point? dragPosition;
  final Offset? dragOffset;

  const _ShapeHolder({
    required this.shape,
    required this.cellSize,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.isDragging,
    this.dragPosition,
    this.dragOffset,
  });

  @override
  State<_ShapeHolder> createState() => _ShapeHolderState();
}

class _ShapeHolderState extends State<_ShapeHolder> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (details) {
        widget.onDragStart(widget.shape, details.globalPosition);
      },
      onPanUpdate: (details) {
        widget.onDragUpdate(details.globalPosition);
      },
      onPanEnd: (_) {
        widget.onDragEnd(widget.shape);
      },
      child: Opacity(
        opacity: widget.isDragging ? 0.3 : 1.0,
        child: DraggableShape(
          shape: widget.shape,
          cellSize: widget.cellSize,
          isDragging: false,
        ),
      ),
    );
  }
}

