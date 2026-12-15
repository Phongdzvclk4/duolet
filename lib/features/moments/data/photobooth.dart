import 'dart:io';

import 'package:image/image.dart' as img;

enum BoothLayout {
  strip1x4('1×4', 1, 4),
  grid2x2('2×2', 2, 2),
  grid2x3('2×3', 2, 3),
  grid2x4('2×4', 2, 4);

  const BoothLayout(this.label, this.columns, this.rows);
  final String label;
  final int columns;
  final int rows;

  int get photoCount => columns * rows;
}

enum BoothFrameCategory {
  all('Tất cả'),
  cute('Cute'),
  teen('Teen'),
  basic('Basic'),
  love('Love');

  const BoothFrameCategory(this.label);
  final String label;
}

enum BoothFramePattern { solid, checker, dots, hearts, stripes }

class BoothFrame {
  const BoothFrame({
    required this.id,
    required this.name,
    required this.category,
    required this.backgroundHex,
    required this.accentHex,
    required this.textHex,
    required this.pattern,
    required this.caption,
  });

  final String id;
  final String name;
  final BoothFrameCategory category;
  final int backgroundHex;
  final int accentHex;
  final int textHex;
  final BoothFramePattern pattern;
  final String caption;
}

const boothFrames = <BoothFrame>[
  BoothFrame(
    id: 'basic-cream',
    name: 'Kem Basic',
    category: BoothFrameCategory.basic,
    backgroundHex: 0xFFFFF9F0,
    accentHex: 0xFFE6D4BF,
    textHex: 0xFF50373C,
    pattern: BoothFramePattern.solid,
    caption: 'duolet  /  PHOTOBOOTH',
  ),
  BoothFrame(
    id: 'basic-dark',
    name: 'Đen Tối Giản',
    category: BoothFrameCategory.basic,
    backgroundHex: 0xFF1E1C1E,
    accentHex: 0xFF474247,
    textHex: 0xFFF7EFE7,
    pattern: BoothFramePattern.solid,
    caption: 'duolet  •  STUDIO',
  ),
  BoothFrame(
    id: 'cute-pink',
    name: 'Hồng Nơ Cute',
    category: BoothFrameCategory.cute,
    backgroundHex: 0xFFFFEBF2,
    accentHex: 0xFFF29AB8,
    textHex: 0xFF9C3057,
    pattern: BoothFramePattern.dots,
    caption: 'cute moment  ♡  duolet',
  ),
  BoothFrame(
    id: 'cute-orange',
    name: 'Cam Carô',
    category: BoothFrameCategory.cute,
    backgroundHex: 0xFFFFF4E6,
    accentHex: 0xFFF6A55D,
    textHex: 0xFF8E4912,
    pattern: BoothFramePattern.checker,
    caption: 'orange day  •  duolet',
  ),
  BoothFrame(
    id: 'love-cherry',
    name: 'Love Cherry',
    category: BoothFrameCategory.love,
    backgroundHex: 0xFFFFE5EE,
    accentHex: 0xFFE86A8D,
    textHex: 0xFF9B2145,
    pattern: BoothFramePattern.hearts,
    caption: 'made for two  ♥  duolet',
  ),
  BoothFrame(
    id: 'love-cupid',
    name: 'Cupid Ngọt Ngào',
    category: BoothFrameCategory.love,
    backgroundHex: 0xFFFFF7D9,
    accentHex: 0xFFD9536F,
    textHex: 0xFF8C243C,
    pattern: BoothFramePattern.hearts,
    caption: 'cupid hotline  ♥  duolet',
  ),
  BoothFrame(
    id: 'teen-checker',
    name: 'Carô Đen Trắng',
    category: BoothFrameCategory.teen,
    backgroundHex: 0xFFF8F8F8,
    accentHex: 0xFF2B2B2B,
    textHex: 0xFF1A1A1A,
    pattern: BoothFramePattern.checker,
    caption: 'Y2K SNAP  •  duolet',
  ),
  BoothFrame(
    id: 'teen-sky',
    name: 'Xanh Pastel',
    category: BoothFrameCategory.teen,
    backgroundHex: 0xFFE5EEFF,
    accentHex: 0xFF8FB0F7,
    textHex: 0xFF2C4A88,
    pattern: BoothFramePattern.stripes,
    caption: 'cloudy date  •  duolet',
  ),
];

BoothFrame boothFrameById(String id) => boothFrames.firstWhere(
  (frame) => frame.id == id,
  orElse: () => boothFrames.first,
);

class BoothComposeRequest {
  const BoothComposeRequest({
    required this.paths,
    required this.layoutIndex,
    required this.frameId,
  });

  final List<String> paths;
  final int layoutIndex;
  final String frameId;
}

img.ColorRgb8 _rgb(int hex) =>
    img.ColorRgb8((hex >> 16) & 0xFF, (hex >> 8) & 0xFF, hex & 0xFF);

void _paintFramePattern(img.Image canvas, BoothFrame frame) {
  final accent = _rgb(frame.accentHex);
  final w = canvas.width;
  final h = canvas.height;
  switch (frame.pattern) {
    case BoothFramePattern.solid:
      img.drawRect(
        canvas,
        x1: 10,
        y1: 10,
        x2: w - 11,
        y2: h - 11,
        color: accent,
        thickness: 4,
      );
      break;
    case BoothFramePattern.checker:
      const cell = 24;
      for (var y = 0; y < h; y += cell) {
        for (var x = 0; x < w; x += cell) {
          final isEdge = x < cell || x >= w - cell || y < cell || y >= h - cell;
          if (isEdge && ((x ~/ cell) + (y ~/ cell)).isEven) {
            img.fillRect(
              canvas,
              x1: x,
              y1: y,
              x2: (x + cell - 1).clamp(0, w - 1),
              y2: (y + cell - 1).clamp(0, h - 1),
              color: accent,
            );
          }
        }
      }
      break;
    case BoothFramePattern.dots:
      for (var y = 20; y < h; y += 56) {
        for (var x = 20; x < w; x += 56) {
          final isEdge = x < 42 || x > w - 42 || y < 42 || y > h - 60;
          if (isEdge) {
            img.fillCircle(canvas, x: x, y: y, radius: 7, color: accent);
          }
        }
      }
      break;
    case BoothFramePattern.hearts:
      for (var y = 26; y < h; y += 72) {
        for (var x = 26; x < w; x += 72) {
          final isEdge = x < 48 || x > w - 48 || y < 48 || y > h - 72;
          if (isEdge) {
            img.fillCircle(canvas, x: x - 4, y: y, radius: 5, color: accent);
            img.fillCircle(canvas, x: x + 4, y: y, radius: 5, color: accent);
            img.fillPolygon(
              canvas,
              vertices: [
                img.Point(x - 9, y + 2),
                img.Point(x + 9, y + 2),
                img.Point(x, y + 12),
              ],
              color: accent,
            );
          }
        }
      }
      break;
    case BoothFramePattern.stripes:
      for (var x = 0; x < w; x += 36) {
        img.fillRect(canvas, x1: x, y1: 0, x2: x + 10, y2: 18, color: accent);
        img.fillRect(
          canvas,
          x1: x,
          y1: h - 18,
          x2: x + 10,
          y2: h - 1,
          color: accent,
        );
      }
      break;
  }
}

String composeBooth(List<String> paths) => composeBoothWithConfig(
  BoothComposeRequest(
    paths: paths,
    layoutIndex: BoothLayout.strip1x4.index,
    frameId: boothFrames.first.id,
  ),
);

String composeBoothWithConfig(BoothComposeRequest request) {
  final paths = request.paths;
  if (paths.isEmpty) {
    throw const FormatException('Cần ít nhất 1 ảnh để ghép PhotoBooth.');
  }
  final layout = BoothLayout
      .values[request.layoutIndex.clamp(0, BoothLayout.values.length - 1)];
  final frame = boothFrameById(request.frameId);

  const outerPad = 30;
  const gap = 20;
  const footerExtra = 80;

  final int tileW;
  final int tileH;
  if (layout == BoothLayout.strip1x4) {
    tileW = 660;
    tileH = 500;
  } else {
    tileW = 460;
    tileH = 460;
  }

  final canvasW =
      outerPad * 2 + layout.columns * tileW + (layout.columns - 1) * gap;
  final canvasH =
      outerPad * 2 +
      layout.rows * tileH +
      (layout.rows - 1) * gap +
      footerExtra;

  final canvas = img.Image(width: canvasW, height: canvasH)
    ..clear(_rgb(frame.backgroundHex));
  _paintFramePattern(canvas, frame);

  final decodedTiles = <img.Image>[];
  for (final path in paths) {
    final decoded = img.decodeImage(File(path).readAsBytesSync());
    if (decoded == null) throw const FormatException('Không thể ghép ảnh.');
    final oriented = img.bakeOrientation(decoded);
    final cropped = img.copyResizeCropSquare(oriented, size: tileW);
    decodedTiles.add(img.copyResize(cropped, width: tileW, height: tileH));
  }

  for (var i = 0; i < layout.photoCount; i++) {
    final row = i ~/ layout.columns;
    final col = i % layout.columns;
    final dstX = outerPad + col * (tileW + gap);
    final dstY = outerPad + row * (tileH + gap);
    final tile = decodedTiles[i % decodedTiles.length];
    img.compositeImage(canvas, tile, dstX: dstX, dstY: dstY);
  }

  final captionX = ((canvasW - frame.caption.length * 14) ~/ 2).clamp(
    24,
    canvasW - 100,
  );
  img.drawString(
    canvas,
    frame.caption,
    font: img.arial24,
    x: captionX,
    y: canvasH - 58,
    color: _rgb(frame.textHex),
  );

  final file = File(
    '${File(paths.first).parent.path}/booth_${DateTime.now().microsecondsSinceEpoch}.jpg',
  );
  file.writeAsBytesSync(img.encodeJpg(canvas, quality: 90), flush: true);
  return file.path;
}
