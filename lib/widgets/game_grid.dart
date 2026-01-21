import 'package:flutter/material.dart';
import '../models/game_state.dart';
import '../models/shape.dart';

class GameGrid extends StatefulWidget {
  final List<List<bool>> grid;
  final double cellSize;
  final Set<Point> clearingCells;

  const GameGrid({
    super.key,
    required this.grid,
    required this.cellSize,
    this.clearingCells = const {},
  });

  @override
  State<GameGrid> createState() => _GameGridState();
}

class _GameGridState extends State<GameGrid> with TickerProviderStateMixin {
  final Map<Point, AnimationController> _cellAnimations = {};
  final Map<Point, double> _cellOpacities = {};

  @override
  void initState() {
    super.initState();
    _initializeOpacities();
  }

  @override
  void dispose() {
    for (final controller in _cellAnimations.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(GameGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Use length and contains check for more reliable Set comparison
    final clearingChanged = widget.clearingCells.length != oldWidget.clearingCells.length ||
        widget.clearingCells.any((cell) => !oldWidget.clearingCells.contains(cell)) ||
        oldWidget.clearingCells.any((cell) => !widget.clearingCells.contains(cell));
    
    if (clearingChanged) {
      if (widget.clearingCells.isNotEmpty) {
        // Use WidgetsBinding to ensure animation starts after build
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.clearingCells.isNotEmpty) {
            _animateClearing();
          }
        });
      } else {
        _initializeOpacities();
      }
    }
    // Update opacities when grid changes
    _updateOpacities();
  }

  void _initializeOpacities() {
    // Dispose old animations
    for (final controller in _cellAnimations.values) {
      controller.dispose();
    }
    _cellAnimations.clear();
    _cellOpacities.clear();
    
    for (int y = 0; y < widget.grid.length; y++) {
      for (int x = 0; x < widget.grid[y].length; x++) {
        if (widget.grid[y][x]) {
          final cell = Point(x, y);
          _cellOpacities[cell] = 1.0;
        }
      }
    }
  }

  void _updateOpacities() {
    // Update opacities based on current grid state
    // But don't reset cells that are currently being cleared
    for (int y = 0; y < widget.grid.length; y++) {
      for (int x = 0; x < widget.grid[y].length; x++) {
        final cell = Point(x, y);
        // Only set opacity for new cells that aren't being cleared
        if (widget.grid[y][x] && 
            !_cellOpacities.containsKey(cell) && 
            !widget.clearingCells.contains(cell)) {
          _cellOpacities[cell] = 1.0;
        }
      }
    }
  }

  void _animateClearing() {
    // First, ensure all clearing cells have opacity set to 1.0 and are visible
    bool needsRebuild = false;
    for (final cell in widget.clearingCells) {
      if (!_cellOpacities.containsKey(cell) || _cellOpacities[cell] != 1.0) {
        _cellOpacities[cell] = 1.0;
        needsRebuild = true;
      }
    }
    
    // Force a rebuild to show cells before animation starts
    if (needsRebuild) {
      setState(() {});
    }
    
    // Small delay to ensure the rebuild has completed
    Future.delayed(const Duration(milliseconds: 16), () {
      if (!mounted || widget.clearingCells.isEmpty) return;
    
      // Group clearing cells by row and column for sequential animation
      final rows = <int, List<Point>>{};
      final cols = <int, List<Point>>{};
      
      for (final cell in widget.clearingCells) {
        // Check if this cell is part of a full row
        bool isInFullRow = true;
        for (int x = 0; x < GameState.gridSize; x++) {
          if (!widget.clearingCells.contains(Point(x, cell.y))) {
            isInFullRow = false;
            break;
          }
        }
        
        // Check if this cell is part of a full column
        bool isInFullCol = true;
        for (int y = 0; y < GameState.gridSize; y++) {
          if (!widget.clearingCells.contains(Point(cell.x, y))) {
            isInFullCol = false;
            break;
          }
        }
        
        if (isInFullRow) {
          rows.putIfAbsent(cell.y, () => []).add(cell);
        }
        if (isInFullCol) {
          cols.putIfAbsent(cell.x, () => []).add(cell);
        }
      }
      
      // Collect all cells to animate in order
      final cellsToAnimate = <Point>[];
      
      // Add row cells first (left to right, top to bottom)
      final sortedRows = rows.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
      for (final rowEntry in sortedRows) {
        final cells = rowEntry.value;
        cells.sort((a, b) => a.x.compareTo(b.x)); // Sort by x for left-to-right
        for (final cell in cells) {
          if (!cellsToAnimate.contains(cell)) {
            cellsToAnimate.add(cell);
          }
        }
      }
      
      // Add column cells (top to bottom, left to right)
      final sortedCols = cols.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
      for (final colEntry in sortedCols) {
        final cells = colEntry.value;
        cells.sort((a, b) => a.y.compareTo(b.y)); // Sort by y for top-to-bottom
        for (final cell in cells) {
          if (!cellsToAnimate.contains(cell)) {
            cellsToAnimate.add(cell);
          }
        }
      }
      
      // Animate each cell sequentially with proper delays
      for (int i = 0; i < cellsToAnimate.length; i++) {
        final cell = cellsToAnimate[i];
        final delay = i * 100; // 100ms between each cell for clear sequential effect
        
        Future.delayed(Duration(milliseconds: delay), () {
          if (mounted && widget.clearingCells.contains(cell)) {
            _animateCell(cell);
          }
        });
      }
    });
  }

  void _animateCell(Point cell) {
    if (!mounted) return;
    if (!widget.clearingCells.contains(cell)) return;
    
    // Dispose any existing animation for this cell
    _cellAnimations[cell]?.dispose();
    
    // Ensure opacity starts at 1.0
    if (!_cellOpacities.containsKey(cell) || _cellOpacities[cell] != 1.0) {
      _cellOpacities[cell] = 1.0;
    }
    
    // Force initial state to be visible
    setState(() {
      _cellOpacities[cell] = 1.0;
    });
    
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400), // Slower, more visible animation
    );
    
    // Use a smoother curve for a more satisfying fade
    final animation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: controller, 
        curve: Curves.easeInOut, // Smoother curve
      ),
    );
    
    _cellAnimations[cell] = controller;
    
    animation.addListener(() {
      if (mounted && widget.clearingCells.contains(cell)) {
        setState(() {
          _cellOpacities[cell] = animation.value;
        });
      }
    });
    
    controller.forward().then((_) {
      if (mounted) {
        _cellAnimations.remove(cell);
        // Keep opacity at 0 even after animation completes
        if (widget.clearingCells.contains(cell)) {
          _cellOpacities[cell] = 0.0;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.cellSize * GameState.gridSize,
      height: widget.cellSize * GameState.gridSize,
      decoration: BoxDecoration(
        color: Colors.black,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: CustomPaint(
        painter: GridPainter(
          grid: widget.grid,
          cellSize: widget.cellSize,
          cellOpacities: _cellOpacities,
        ),
      ),
    );
  }
}

class GridPainter extends CustomPainter {
  final List<List<bool>> grid;
  final double cellSize;
  final Map<Point, double> cellOpacities;

  GridPainter({
    required this.grid,
    required this.cellSize,
    required this.cellOpacities,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Draw grid lines
    for (int i = 0; i <= GameState.gridSize; i++) {
      // Vertical lines
      canvas.drawLine(
        Offset(i * cellSize, 0),
        Offset(i * cellSize, size.height),
        paint,
      );
      // Horizontal lines
      canvas.drawLine(
        Offset(0, i * cellSize),
        Offset(size.width, i * cellSize),
        paint,
      );
    }

    // Draw filled cells with opacity and scale for animation
    for (int y = 0; y < grid.length; y++) {
      for (int x = 0; x < grid[y].length; x++) {
        if (grid[y][x]) {
          final cell = Point(x, y);
          final opacity = cellOpacities[cell] ?? 1.0;
          
          // Only draw if opacity is greater than 0
          if (opacity > 0) {
            // Add a subtle scale effect as it fades (makes it more satisfying)
            final scale = 0.8 + (opacity * 0.2); // Scale from 0.8 to 1.0
            final centerX = (x + 0.5) * cellSize;
            final centerY = (y + 0.5) * cellSize;
            
            canvas.save();
            canvas.translate(centerX, centerY);
            canvas.scale(scale, scale);
            canvas.translate(-centerX, -centerY);
            
            final fillPaint = Paint()
              ..color = Color.fromRGBO(255, 255, 255, opacity)
              ..style = PaintingStyle.fill;

            canvas.drawRect(
              Rect.fromLTWH(
                x * cellSize + 1,
                y * cellSize + 1,
                cellSize - 2,
                cellSize - 2,
              ),
              fillPaint,
            );
            
            canvas.restore();
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(GridPainter oldDelegate) {
    return oldDelegate.grid != grid ||
        oldDelegate.cellSize != cellSize ||
        oldDelegate.cellOpacities != cellOpacities;
  }
}

