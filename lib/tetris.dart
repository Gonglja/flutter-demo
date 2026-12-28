part of 'main.dart';

const tetrisAccent = 0xffff7ad9;
const tetrisColors = [
  0xff52e3ba, // I
  0xff80acff, // O
  0xffffbf73, // T
  0xffff7ad9, // S
  0xff7ef0ff, // Z
  0xffb48cff, // J
  0xffff6b7a, // L
];

const tetrisBaseShapes = [
  [[0, 0, 0, 0], [1, 1, 1, 1], [0, 0, 0, 0], [0, 0, 0, 0]],
  [[1, 1], [1, 1]],
  [[0, 1, 0], [1, 1, 1], [0, 0, 0]],
  [[0, 1, 1], [1, 1, 0], [0, 0, 0]],
  [[1, 1, 0], [0, 1, 1], [0, 0, 0]],
  [[1, 0, 0], [1, 1, 1], [0, 0, 0]],
  [[0, 0, 1], [1, 1, 1], [0, 0, 0]],
];

List<List<List<List<int>>>> _buildTetrisRotations() {
  final result = <List<List<List<int>>>>[];
  for (final base in tetrisBaseShapes) {
    var m = base.map((row) => List<int>.from(row)).toList();
    final rots = <List<List<int>>>[];
    final seen = <String>{};
    for (int r = 0; r < 4; r++) {
      final cells = <List<int>>[];
      int minX = 99, minY = 99;
      for (int y = 0; y < m.length; y++) {
        for (int x = 0; x < m[y].length; x++) {
          if (m[y][x] == 1) {
            cells.add([x, y]);
            if (x < minX) minX = x;
            if (y < minY) minY = y;
          }
        }
      }
      final norm = cells.map((c) => [c[0] - minX, c[1] - minY]).toList()
        ..sort((a, b) => a[1] != b[1] ? a[1] - b[1] : a[0] - b[0]);
      final key = norm.toString();
      if (seen.add(key)) rots.add(norm);
      final n = m.length;
      final rotated = List.generate(n, (_) => List<int>.filled(n, 0));
      for (int y = 0; y < n; y++) {
        for (int x = 0; x < n; x++) {
          rotated[x][n - 1 - y] = m[y][x];
        }
      }
      m = rotated;
    }
    result.add(rots);
  }
  return result;
}

final tetrisRotations = _buildTetrisRotations();
final tetrisRandom = Random();
final tetrisParticles = <TetrisParticle>[];

List<List<int>> tetrisGrid = List.generate(20, (_) => List.filled(10, 0));
int tetrisType = 0, tetrisNext = 0, tetrisRot = 0, tetrisX = 3, tetrisY = 0;
int tetrisTargetRot = 0, tetrisTargetX = 3;
int tetrisScore = 0, tetrisLines = 0, tetrisBest = 0, tetrisLevel = 6;
bool tetrisPaused = false;
bool tetrisAuto = true;
double tetrisTime = 0, tetrisThinkAcc = 0, tetrisDropAcc = 0;
double tetrisClearT = 0, tetrisComboT = 0;
String tetrisComboText = '';
List<int> tetrisClearRows = [];

class TetrisParticle {
  double x, y, vx, vy, life;
  int color;
  TetrisParticle(this.x, this.y, this.vx, this.vy, this.life, this.color);
}

int tetrisAlpha(int rgb, double a) =>
    ((a.clamp(0.0, 1.0) * 255).round() << 24) | (rgb & 0xffffff);

double tetrisTextWidth(String s, double size) {
  double w = 0;
  for (final r in s.runes) {
    w += r < 128 ? size * 0.56 : size;
  }
  return w;
}

bool _tetrisFits(int type, int rot, int px, int py) {
  for (final c in tetrisRotations[type][rot]) {
    final x = px + c[0], y = py + c[1];
    if (x < 0 || x >= 10 || y >= 20) return false;
    if (y >= 0 && tetrisGrid[y][x] != 0) return false;
  }
  return true;
}

double tetrisDropInterval() =>
    (0.20 - (tetrisLevel - 1) * 0.017).clamp(0.045, 0.20).toDouble();

double tetrisCurrentInterval() =>
    tetrisAuto ? tetrisDropInterval() : 0.55;

void tetrisKey(int code) {
  if (code == 28) {
    if (tetrisAuto) {
      tetrisPaused = !tetrisPaused;
    } else {
      tetrisHardDrop();
    }
  } else {
    if (tetrisAuto) tetrisTakeOver();
    switch (code) {
      case 105:
        tetrisMove(-1);
      case 106:
        tetrisMove(1);
      case 103:
        tetrisRotate();
      case 108:
        tetrisSoftDrop();
    }
  }
  PlatformDispatcher.instance.scheduleFrame();
}

void tetrisTakeOver() {
  if (!tetrisAuto) return;
  tetrisAuto = false;
  tetrisPaused = false;
  tetrisDropAcc = 0;
  tetrisThinkAcc = 0;
}

void tetrisToAuto() {
  tetrisAuto = true;
  tetrisPaused = false;
  tetrisDropAcc = 0;
  tetrisThinkAcc = 0;
  tetrisPlan();
}

void tetrisMove(int dx) {
  if (_tetrisFits(tetrisType, tetrisRot, tetrisX + dx, tetrisY)) {
    tetrisX += dx;
  }
}

void tetrisRotate() {
  final rots = tetrisRotations[tetrisType];
  if (rots.length <= 1) return;
  final next = (tetrisRot + 1) % rots.length;
  const kicks = [0, -1, 1, -2, 2];
  for (final k in kicks) {
    if (_tetrisFits(tetrisType, next, tetrisX + k, tetrisY)) {
      tetrisRot = next;
      tetrisX += k;
      return;
    }
  }
}

void tetrisSoftDrop() {
  if (_tetrisFits(tetrisType, tetrisRot, tetrisX, tetrisY + 1)) {
    tetrisY++;
    tetrisScore++;
    if (tetrisScore > tetrisBest) tetrisBest = tetrisScore;
  } else {
    tetrisLock();
  }
  tetrisDropAcc = 0;
}

void tetrisHardDrop() {
  int rows = 0;
  while (_tetrisFits(tetrisType, tetrisRot, tetrisX, tetrisY + 1)) {
    tetrisY++;
    rows++;
  }
  if (rows > 0) {
    tetrisScore += rows * 2;
    if (tetrisScore > tetrisBest) tetrisBest = tetrisScore;
  }
  tetrisLock();
  tetrisDropAcc = 0;
}

void tetrisReset() {
  tetrisGrid = List.generate(20, (_) => List.filled(10, 0));
  tetrisScore = 0;
  tetrisLines = 0;
  tetrisLevel = 6;
  tetrisPaused = false;
  tetrisAuto = true;
  tetrisTime = 0;
  tetrisThinkAcc = 0;
  tetrisDropAcc = 0;
  tetrisClearT = 0;
  tetrisComboT = 0;
  tetrisComboText = '';
  tetrisClearRows = [];
  tetrisParticles.clear();
  tetrisNext = tetrisRandom.nextInt(7);
  tetrisSpawn();
}

void tetrisSpawn() {
  tetrisType = tetrisNext;
  tetrisNext = tetrisRandom.nextInt(7);
  tetrisRot = 0;
  final cells = tetrisRotations[tetrisType][0];
  int width = 0;
  for (final c in cells) {
    if (c[0] + 1 > width) width = c[0] + 1;
  }
  tetrisX = (10 - width) ~/ 2;
  tetrisY = 0;
  tetrisThinkAcc = 0;
  tetrisDropAcc = 0;
  if (!_tetrisFits(tetrisType, tetrisRot, tetrisX, tetrisY)) {
    if (tetrisScore > tetrisBest) tetrisBest = tetrisScore;
    tetrisGrid = List.generate(20, (_) => List.filled(10, 0));
    tetrisScore = 0;
    tetrisLines = 0;
    tetrisComboText = '重新开始';
    tetrisComboT = 1.0;
    tetrisParticles.clear();
  }
  if (tetrisAuto) tetrisPlan();
}

void tetrisPlan() {
  final rots = tetrisRotations[tetrisType];
  double best = -1e9;
  int bestRot = 0, bestX = tetrisX;
  for (int r = 0; r < rots.length; r++) {
    for (int x = 0; x < 10; x++) {
      if (!_tetrisFits(tetrisType, r, x, 0)) continue;
      int y = 0;
      while (_tetrisFits(tetrisType, r, x, y + 1)) {
        y++;
      }
      final grid = tetrisGrid.map((row) => List<int>.from(row)).toList();
      for (final c in rots[r]) {
        final cx = x + c[0], cy = y + c[1];
        if (cy >= 0 && cy < 20 && cx >= 0 && cx < 10) {
          grid[cy][cx] = tetrisType + 1;
        }
      }
      int lines = 0;
      for (int row = 0; row < 20; row++) {
        bool full = true;
        for (int col = 0; col < 10; col++) {
          if (grid[row][col] == 0) {
            full = false;
            break;
          }
        }
        if (full) lines++;
      }
      final heights = List<int>.filled(10, 0);
      int aggregate = 0, holes = 0;
      for (int col = 0; col < 10; col++) {
        int h = 0;
        bool block = false;
        for (int row = 0; row < 20; row++) {
          if (grid[row][col] != 0) {
            if (!block) {
              h = 20 - row;
              block = true;
            }
          } else if (block) {
            holes++;
          }
        }
        heights[col] = h;
        aggregate += h;
      }
      int bumpiness = 0;
      for (int col = 0; col < 9; col++) {
        bumpiness += (heights[col] - heights[col + 1]).abs();
      }
      final value =
          -0.51 * aggregate + 0.76 * lines - 0.36 * holes - 0.18 * bumpiness;
      if (value > best) {
        best = value;
        bestRot = r;
        bestX = x;
      }
    }
  }
  tetrisTargetRot = bestRot;
  tetrisTargetX = bestX;
}

void tetrisThinkStep() {
  final rots = tetrisRotations[tetrisType];
  if (tetrisRot != tetrisTargetRot) {
    final total = rots.length;
    final cw = (tetrisTargetRot - tetrisRot + total) % total;
    final ccw = (tetrisRot - tetrisTargetRot + total) % total;
    final next = cw <= ccw
        ? (tetrisRot + 1) % total
        : (tetrisRot - 1 + total) % total;
    if (_tetrisFits(tetrisType, next, tetrisX, tetrisY)) {
      tetrisRot = next;
    } else {
      tetrisTargetRot = tetrisRot;
    }
    return;
  }
  if (tetrisX != tetrisTargetX) {
    final step = tetrisTargetX > tetrisX ? 1 : -1;
    if (_tetrisFits(tetrisType, tetrisRot, tetrisX + step, tetrisY)) {
      tetrisX += step;
    } else {
      tetrisTargetX = tetrisX;
    }
  }
}

void tetrisDropStep() {
  if (_tetrisFits(tetrisType, tetrisRot, tetrisX, tetrisY + 1)) {
    tetrisY++;
  } else {
    tetrisLock();
  }
}

void tetrisLock() {
  for (final c in tetrisRotations[tetrisType][tetrisRot]) {
    final x = tetrisX + c[0], y = tetrisY + c[1];
    if (y >= 0 && y < 20 && x >= 0 && x < 10) {
      tetrisGrid[y][x] = tetrisType + 1;
    }
  }
  final full = <int>[];
  for (int y = 0; y < 20; y++) {
    bool all = true;
    for (int x = 0; x < 10; x++) {
      if (tetrisGrid[y][x] == 0) {
        all = false;
        break;
      }
    }
    if (all) full.add(y);
  }
  if (full.isNotEmpty) {
    tetrisClearRows = List<int>.from(full);
    tetrisClearT = 0.32;
    for (final row in full) {
      for (int k = 0; k < 14; k++) {
        tetrisParticles.add(TetrisParticle(
          40 + tetrisRandom.nextDouble() * 360,
          160 + row * 36 + 18,
          (tetrisRandom.nextDouble() - 0.5) * 240,
          -60 - tetrisRandom.nextDouble() * 220,
          0.45 + tetrisRandom.nextDouble() * 0.35,
          tetrisColors[tetrisRandom.nextInt(tetrisColors.length)],
        ));
      }
    }
    for (final row in full.reversed) {
      tetrisGrid.removeAt(row);
      tetrisGrid.insert(0, List<int>.filled(10, 0));
    }
    final n = full.length;
    final gained = [0, 100, 300, 500, 800][n] * tetrisLevel;
    tetrisScore += gained;
    tetrisLines += n;
    if (tetrisScore > tetrisBest) tetrisBest = tetrisScore;
    tetrisComboText = n == 4
        ? '四连消 TETRIS! +$gained'
        : n == 3
        ? '三行消除! +$gained'
        : n == 2
        ? '双行消除! +$gained'
        : '消除一行 +$gained';
    tetrisComboT = 1.1;
  }
  tetrisSpawn();
}

void tetrisAdvance(int ms) {
  final dt = ms / 1000.0;
  tetrisTime += dt;
  if (tetrisClearT > 0) {
    tetrisClearT -= dt;
    if (tetrisClearT < 0) tetrisClearT = 0;
  }
  if (tetrisComboT > 0) {
    tetrisComboT -= dt;
    if (tetrisComboT < 0) tetrisComboT = 0;
  }
  for (final p in tetrisParticles) {
    p.life -= dt;
    p.x += p.vx * dt;
    p.y += p.vy * dt;
    p.vy += 520 * dt;
  }
  tetrisParticles.removeWhere((p) => p.life <= 0);
  if (tetrisParticles.length > 160) {
    tetrisParticles.removeRange(0, tetrisParticles.length - 160);
  }
  if (tetrisPaused) return;
  if (tetrisAuto) {
    tetrisThinkAcc += dt;
    while (tetrisThinkAcc >= 0.055) {
      tetrisThinkAcc -= 0.055;
      tetrisThinkStep();
    }
  }
  tetrisDropAcc += dt;
  final interval = tetrisCurrentInterval();
  while (tetrisDropAcc >= interval) {
    tetrisDropAcc -= interval;
    tetrisDropStep();
  }
}

void tetrisCell(
  Canvas c,
  double x,
  double y,
  double size,
  int rgb, {
  double opacity = 1.0,
  bool ghost = false,
}) {
  final outer = RRect.fromRectAndRadius(
    Rect.fromLTWH(x + 2, y + 2, size - 4, size - 4),
    Radius.circular(size * 0.2),
  );
  if (ghost) {
    c.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Color(tetrisAlpha(rgb, 0.45 * opacity)),
    );
    return;
  }
  c.drawRRect(
    outer,
    Paint()..color = Color(tetrisAlpha(rgb, 0.20 * opacity)),
  );
  c.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(x + 4.5, y + 4.5, size - 9, size - 9),
      Radius.circular(size * 0.16),
    ),
    Paint()..color = Color(tetrisAlpha(rgb, opacity)),
  );
  c.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(x + 8, y + 7, size - 16, size * 0.22),
      Radius.circular(size * 0.08),
    ),
    Paint()..color = Color(tetrisAlpha(0xffffff, 0.26 * opacity)),
  );
  c.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(x + 8, y + size - size * 0.28, size - 16, size * 0.13),
      Radius.circular(size * 0.06),
    ),
    Paint()..color = Color(tetrisAlpha(0x000000, 0.18 * opacity)),
  );
}

void drawTetris(
  Canvas c,
  void Function(double, double, double, double, int, [double]) box,
  void Function(String, double, double, double, [int, bool]) label,
) {
  box(30, 150, 380, 750, panel, 28);
  c.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(30, 150, 380, 750),
      const Radius.circular(28),
    ),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Color(
        tetrisAlpha(tetrisAccent, 0.35 + 0.15 * sin(tetrisTime * 2)),
      ),
  );
  box(40, 160, 360, 720, 0xff0c1726, 10);
  final gridPaint = Paint()
    ..color = const Color(0xff1b2c42)
    ..strokeWidth = 1;
  for (int i = 0; i <= 10; i++) {
    final x = 40.0 + i * 36;
    c.drawLine(Offset(x, 160), Offset(x, 880), gridPaint);
  }
  for (int i = 0; i <= 20; i++) {
    final y = 160.0 + i * 36;
    c.drawLine(Offset(40, y), Offset(400, y), gridPaint);
  }
  final scanY = 160 + ((tetrisTime * 90) % 720);
  c.drawRect(
    Rect.fromLTWH(40, scanY, 360, 2),
    Paint()..color = Color(tetrisAlpha(tetrisAccent, 0.10)),
  );

  int ghostY = tetrisY;
  while (_tetrisFits(tetrisType, tetrisRot, tetrisX, ghostY + 1)) {
    ghostY++;
  }
  if (ghostY != tetrisY) {
    for (final cell in tetrisRotations[tetrisType][tetrisRot]) {
      final gx = tetrisX + cell[0], gy = ghostY + cell[1];
      if (gy >= 0 && gy < 20 && gx >= 0 && gx < 10) {
        tetrisCell(
          c,
          40.0 + gx * 36,
          160.0 + gy * 36,
          36,
          tetrisColors[tetrisType],
          ghost: true,
        );
      }
    }
  }

  for (int y = 0; y < 20; y++) {
    for (int x = 0; x < 10; x++) {
      final v = tetrisGrid[y][x];
      if (v > 0) {
        tetrisCell(
          c,
          40.0 + x * 36,
          160.0 + y * 36,
          36,
          tetrisColors[v - 1],
        );
      }
    }
  }
  for (final cell in tetrisRotations[tetrisType][tetrisRot]) {
    final ax = tetrisX + cell[0], ay = tetrisY + cell[1];
    if (ay >= 0 && ay < 20 && ax >= 0 && ax < 10) {
      tetrisCell(
        c,
        40.0 + ax * 36,
        160.0 + ay * 36,
        36,
        tetrisColors[tetrisType],
      );
    }
  }

  if (tetrisClearT > 0) {
    final a = (tetrisClearT / 0.32).clamp(0.0, 1.0);
    for (final row in tetrisClearRows) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(42, 162 + row * 36, 356, 32),
          const Radius.circular(7),
        ),
        Paint()..color = Color(tetrisAlpha(0xffffff, 0.55 * a)),
      );
    }
  }

  c.save();
  c.clipRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(40, 160, 360, 720),
      const Radius.circular(10),
    ),
  );
  for (final p in tetrisParticles) {
    final a = (p.life / 0.6).clamp(0.0, 1.0);
    c.drawCircle(
      Offset(p.x, p.y),
      2.0 + 2.5 * a,
      Paint()..color = Color(tetrisAlpha(p.color, a)),
    );
  }
  c.restore();

  if (tetrisComboT > 0) {
    final a = (tetrisComboT / 0.35).clamp(0.0, 1.0);
    final tw = tetrisTextWidth(tetrisComboText, 28);
    box(46, 480, 348, 68, 0xcc0b1320, 22);
    label(
      tetrisComboText,
      30 + (380 - tw) / 2,
      495,
      28,
      tetrisAlpha(tetrisAccent, a),
    );
  }
  if (tetrisPaused && tetrisAuto) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(40, 160, 360, 720),
        const Radius.circular(10),
      ),
      Paint()..color = const Color(0x880b1320),
    );
    final tw = tetrisTextWidth('已暂停', 42);
    label('已暂停', 30 + (380 - tw) / 2, 515, 42, white);
  }

  box(430, 150, 260, 200, panel, 24);
  label('下一个', 452, 172, 24, muted);
  final nextCells = tetrisRotations[tetrisNext][0];
  int maxX = 0, maxY = 0;
  for (final cell in nextCells) {
    if (cell[0] > maxX) maxX = cell[0];
    if (cell[1] > maxY) maxY = cell[1];
  }
  const pcell = 24.0;
  final nw = (maxX + 1) * pcell, nh = (maxY + 1) * pcell;
  final ox = 430 + (260 - nw) / 2, oy = 210 + (110 - nh) / 2;
  for (final cell in nextCells) {
    tetrisCell(
      c,
      ox + cell[0] * pcell,
      oy + cell[1] * pcell,
      pcell,
      tetrisColors[tetrisNext],
    );
  }

  box(430, 365, 260, 190, panel, 24);
  label('得分', 452, 385, 24, muted);
  label('$tetrisScore', 666, 420, 46, mint, true);
  label('最高 $tetrisBest', 666, 505, 20, muted, true);

  box(430, 570, 260, 330, panel, 24);
  final rows = [
    ['消除行', '$tetrisLines'],
    ['等级', 'Lv.$tetrisLevel'],
    ['状态', tetrisAuto ? (tetrisPaused ? '暂停' : '自动') : '玩家'],
    ['间隔', '${(tetrisCurrentInterval() * 1000).round()} ms'],
  ];
  for (int i = 0; i < rows.length; i++) {
    final y = 596.0 + i * 68;
    label(rows[i][0], 452, y, 24, muted);
    label(
      rows[i][1],
      666,
      y - 1,
      26,
      i == 2
          ? (tetrisAuto ? (tetrisPaused ? amber : mint) : blue)
          : white,
      true,
    );
    if (i < rows.length - 1) box(452, y + 50, 218, 1, track);
  }
  label(tetrisAuto ? 'AI 自动演示' : '玩家模式', 452, 860, 20, muted);
  label(
    tetrisAuto ? '方向键或点按棋盘接管 · 确认键暂停' : '方向键移动/旋转/下落 · 确认键硬降',
    36,
    908,
    21,
    muted,
  );

  if (tetrisAuto) {
    box(30, 956, 310, 144, track, 24);
    final pauseText = tetrisPaused ? '继续演示' : '暂停演示';
    final ptw = tetrisTextWidth(pauseText, 29);
    label(pauseText, 30 + (310 - ptw) / 2, 1000, 29, mint);

    box(360, 956, 330, 144, track, 24);
    label('速度  Lv.$tetrisLevel', 384, 978, 24);
    box(384, 1043, 280, 12, panel);
    box(384, 1043, max(6.0, 280 * (tetrisLevel - 1) / 9), 12, blue);
  } else {
    const labels = ['左移', '旋转', '右移', '落下', 'AI'];
    for (int i = 0; i < labels.length; i++) {
      final bx = 30.0 + i * 134;
      box(bx, 956, 124, 144, track, 22);
      final tw = tetrisTextWidth(labels[i], 27);
      label(
        labels[i],
        bx + (124 - tw) / 2,
        1002,
        27,
        i == 4 ? tetrisAccent : (i == 3 ? mint : white),
      );
    }
  }
}
