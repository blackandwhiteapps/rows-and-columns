class Shape {
  final List<List<bool>> pattern;
  final String id;

  Shape({required this.pattern, required this.id});

  int get width => pattern.isNotEmpty ? pattern[0].length : 0;
  int get height => pattern.length;

  // Get all cells that are filled in this shape
  List<Point> getCells() {
    List<Point> cells = [];
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        if (pattern[y][x]) {
          cells.add(Point(x, y));
        }
      }
    }
    return cells;
  }

  // Get cells at a specific position on the grid
  List<Point> getCellsAt(Point position) {
    return getCells()
        .map((cell) => Point(cell.x + position.x, cell.y + position.y))
        .toList();
  }
}

class Point {
  final int x;
  final int y;

  Point(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Point &&
          runtimeType == other.runtimeType &&
          x == other.x &&
          y == other.y;

  @override
  int get hashCode => x.hashCode ^ y.hashCode;

  @override
  String toString() => 'Point($x, $y)';
}


