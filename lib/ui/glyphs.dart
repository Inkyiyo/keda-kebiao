import 'package:prism_ui/icons/glyph.dart';

/// Custom stroke glyphs drawn on prism_ui's vector glyph engine (24x24 grid).
abstract final class KebiaoGlyphs {
  static const calendar = Glyph([
    GlyphPolyline([
      GlyphVertex(4.5, 6.5, 2),
      GlyphVertex(19.5, 6.5, 2),
      GlyphVertex(19.5, 19.5, 2),
      GlyphVertex(4.5, 19.5, 2),
    ], closed: true, role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(4.5, 10.5),
      GlyphVertex(19.5, 10.5),
    ], role: GlyphRole.detail),
    GlyphPolyline([
      GlyphVertex(8.5, 4),
      GlyphVertex(8.5, 7.5),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(15.5, 4),
      GlyphVertex(15.5, 7.5),
    ], role: GlyphRole.line),
  ]);

  static const clock = Glyph([
    GlyphCircle(12, 12, 8.5, role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(12, 7.5),
      GlyphVertex(12, 12, 0.3),
      GlyphVertex(15.5, 13.8),
    ], role: GlyphRole.line),
  ]);

  static const book = Glyph([
    GlyphPolyline([
      GlyphVertex(5, 5, 1.5),
      GlyphVertex(11.5, 5, 1.5),
      GlyphVertex(12, 7),
      GlyphVertex(12, 19),
      GlyphVertex(11, 18),
      GlyphVertex(5, 18, 1.5),
    ], closed: true, role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(19, 5, 1.5),
      GlyphVertex(12.5, 5, 1.5),
      GlyphVertex(12, 7),
      GlyphVertex(12, 19),
      GlyphVertex(13, 18),
      GlyphVertex(19, 18, 1.5),
    ], closed: true, role: GlyphRole.line),
  ]);

  static const settings = Glyph([
    GlyphCircle(12, 12, 3.2, role: GlyphRole.line),
    GlyphCircle(12, 12, 7.6, role: GlyphRole.line),
  ]);

  static const plus = Glyph([
    GlyphPolyline([
      GlyphVertex(12, 5.5),
      GlyphVertex(12, 18.5),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(5.5, 12),
      GlyphVertex(18.5, 12),
    ], role: GlyphRole.line),
  ]);

  static const refresh = Glyph([
    GlyphCircle(12, 12, 7.2, role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(16.5, 6),
      GlyphVertex(19.2, 8.8),
      GlyphVertex(15.5, 9.8),
    ], role: GlyphRole.line),
  ]);

  static const sun = Glyph([
    GlyphCircle(12, 12, 4.2, role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(12, 3.5), GlyphVertex(12, 5.5)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(12, 18.5), GlyphVertex(12, 20.5)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(3.5, 12), GlyphVertex(5.5, 12)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(18.5, 12), GlyphVertex(20.5, 12)], role: GlyphRole.line),
  ]);

  static const bell = Glyph([
    GlyphPolyline([
      GlyphVertex(7, 15.5),
      GlyphVertex(7, 10.5, 2),
      GlyphVertex(12, 5.5, 2),
      GlyphVertex(17, 10.5, 2),
      GlyphVertex(17, 15.5),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(5.5, 16),
      GlyphVertex(18.5, 16),
    ], role: GlyphRole.line),
    GlyphCircle(12, 18.5, 1.3, role: GlyphRole.line, solid: true),
  ]);

  static const sparkles = Glyph([
    GlyphPolyline([
      GlyphVertex(12, 4),
      GlyphVertex(14, 10),
      GlyphVertex(20, 12),
      GlyphVertex(14, 14),
      GlyphVertex(12, 20),
      GlyphVertex(10, 14),
      GlyphVertex(4, 12),
      GlyphVertex(10, 10),
    ], closed: true, role: GlyphRole.line),
  ]);

  static const trash = Glyph([
    GlyphPolyline([
      GlyphVertex(5, 7),
      GlyphVertex(19, 7),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(7, 7),
      GlyphVertex(8, 19, 1.5),
      GlyphVertex(16, 19, 1.5),
      GlyphVertex(17, 7),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(9.5, 4.8),
      GlyphVertex(14.5, 4.8),
    ], role: GlyphRole.line),
  ]);
}
