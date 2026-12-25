//
//  CardBackDesign.swift
//  hardway-craps
//
//  Selectable card-back designs, shared by every game. Mirrors the chip color sets:
//  the choice is stored in UserDefaults and every PlayingCardView updates when it changes.
//

import UIKit

extension Notification.Name {
  static let cardBackDesignDidChange = Notification.Name("CardBackDesignDidChange")
}

enum CardBackDesign: String, CaseIterable {
  case hardways
  case crimsonLattice
  case navyLattice
  case emerald
  case midnight
  case pinstripe
  case polkaDot
  case sunburst
  // Red and black collection
  case noirLattice
  case scarletStripes
  case harlequin
  case checkerboard
  case noirDots
  case noirSunburst
  case bullseye
  case chevron
  case waves
  case royalSpade
  case parlor

  private static let defaultsKey = "CardBackDesign"

  var displayName: String {
    switch self {
    case .hardways: return "Hardways"
    case .crimsonLattice: return "Crimson Lattice"
    case .navyLattice: return "Navy Lattice"
    case .emerald: return "Emerald"
    case .midnight: return "Midnight"
    case .pinstripe: return "Pinstripe"
    case .polkaDot: return "Polka Dot"
    case .sunburst: return "Sunburst"
    case .noirLattice: return "Noir Lattice"
    case .scarletStripes: return "Scarlet Stripes"
    case .harlequin: return "Harlequin"
    case .checkerboard: return "Checkerboard"
    case .noirDots: return "Noir Dots"
    case .noirSunburst: return "Noir Sunburst"
    case .bullseye: return "Bullseye"
    case .chevron: return "Chevron"
    case .waves: return "Waves"
    case .royalSpade: return "Royal Spade"
    case .parlor: return "Parlor"
    }
  }

  /// The selected design. Setting it saves the choice and tells every card to redraw.
  static var current: CardBackDesign {
    get {
      UserDefaults.standard.string(forKey: defaultsKey).flatMap(CardBackDesign.init(rawValue:))
        ?? .hardways
    }
    set {
      guard newValue != current else { return }
      UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
      NotificationCenter.default.post(name: .cardBackDesignDidChange, object: nil)
    }
  }

  /// Drawn designs get a white edge; Hardways is a finished image.
  var hasEdge: Bool { self != .hardways }

  /// White edge width for a card of the given width (shared by cards and previews).
  func edgeWidth(forCardWidth width: CGFloat) -> CGFloat {
    hasEdge ? max(1.5, width * 0.035) : 0
  }

  // MARK: - Rendering

  /// Drawn at the card's 60:88 aspect ratio and scaled to fit each card.
  private static let renderSize = CGSize(width: 120, height: 176)
  private static var cache: [CardBackDesign: UIImage] = [:]

  var image: UIImage? {
    if self == .hardways { return UIImage(named: "HardwaysCardBack") }
    if let cached = Self.cache[self] { return cached }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 3
    let image = UIGraphicsImageRenderer(size: Self.renderSize, format: format).image { context in
      draw(in: context.cgContext, rect: CGRect(origin: .zero, size: Self.renderSize))
    }
    Self.cache[self] = image
    return image
  }

  private struct Palette {
    let base: UIColor
    let pattern: UIColor
    let frame: UIColor
  }

  private var palette: Palette {
    switch self {
    case .hardways, .crimsonLattice:
      return Palette(base: rgb(170, 32, 42), pattern: rgb(214, 74, 80), frame: .white)
    case .navyLattice:
      return Palette(base: rgb(24, 48, 102), pattern: rgb(66, 104, 176), frame: .white)
    case .emerald:
      return Palette(base: rgb(14, 92, 62), pattern: rgb(54, 150, 108), frame: rgb(232, 214, 160))
    case .midnight:
      return Palette(base: rgb(22, 24, 34), pattern: rgb(200, 164, 84), frame: rgb(200, 164, 84))
    case .pinstripe:
      return Palette(base: rgb(40, 40, 44), pattern: rgb(90, 90, 98), frame: rgb(220, 220, 224))
    case .polkaDot:
      return Palette(base: rgb(232, 98, 64), pattern: rgb(255, 214, 196), frame: .white)
    case .sunburst:
      return Palette(base: rgb(92, 46, 140), pattern: rgb(132, 82, 186), frame: rgb(255, 210, 90))
    // Red on black.
    case .noirLattice, .noirDots, .noirSunburst, .chevron, .waves, .harlequin:
      return Palette(base: Self.ink, pattern: Self.scarlet, frame: Self.scarlet)
    // Black on red.
    case .scarletStripes, .checkerboard, .bullseye, .royalSpade:
      return Palette(base: Self.scarlet, pattern: Self.ink, frame: .white)
    case .parlor:
      return Palette(base: rgb(204, 34, 44), pattern: .white, frame: .white)
    }
  }

  private static let scarlet = rgb(196, 30, 42)
  private static let ink = rgb(18, 18, 20)

  private func draw(in ctx: CGContext, rect: CGRect) {
    // The pattern fills the whole image. The white edge, rounded corners and frame line
    // are drawn by PlayingCardView so they match each card's own corner radius.
    let colors = palette
    let field = rect
    colors.base.setFill()
    ctx.fill(field)

    ctx.saveGState()
    colors.pattern.setStroke()
    colors.pattern.setFill()
    switch self {
    case .hardways, .crimsonLattice, .navyLattice:
      drawLattice(in: ctx, rect: field, spacing: 12)
    case .emerald:
      drawConcentric(in: field)
    case .midnight:
      drawEmblem(in: field)
    case .pinstripe:
      drawStripes(in: ctx, rect: field, spacing: 7)
    case .polkaDot:
      drawDots(in: field, spacing: 14, radius: 3.2)
    case .sunburst:
      drawRays(in: ctx, rect: field, count: 24)
    case .noirLattice:
      drawLattice(in: ctx, rect: field, spacing: 10)
    case .scarletStripes:
      drawDiagonalStripes(in: field, spacing: 12, width: 5)
    case .harlequin:
      drawHarlequin(in: field, columns: 4, rows: 5)
    case .checkerboard:
      drawChecks(in: field, size: 13)
    case .noirDots:
      drawDots(in: field, spacing: 12, radius: 2.6)
    case .noirSunburst:
      drawRays(in: ctx, rect: field, count: 32)
    case .bullseye:
      drawRings(in: field, spacing: 9)
    case .chevron:
      drawChevrons(in: field, spacing: 14)
    case .waves:
      drawWaves(in: field, spacing: 10)
    case .royalSpade:
      drawSpade(in: field)
    case .parlor:
      drawParlor(in: ctx, rect: field)
    }
    ctx.restoreGState()
  }

  private func drawLattice(in ctx: CGContext, rect: CGRect, spacing: CGFloat) {
    let path = UIBezierPath()
    let span = rect.width + rect.height
    var offset = -rect.height
    while offset < span {
      path.move(to: CGPoint(x: rect.minX + offset, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.minX + offset + rect.height, y: rect.maxY))
      path.move(to: CGPoint(x: rect.minX + offset + rect.height, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.minX + offset, y: rect.maxY))
      offset += spacing
    }
    path.lineWidth = 1.6
    path.stroke()
  }

  private func drawStripes(in ctx: CGContext, rect: CGRect, spacing: CGFloat) {
    let path = UIBezierPath()
    var x = rect.minX + spacing / 2
    while x < rect.maxX {
      path.move(to: CGPoint(x: x, y: rect.minY))
      path.addLine(to: CGPoint(x: x, y: rect.maxY))
      x += spacing
    }
    path.lineWidth = 1.2
    path.stroke()
  }

  private func drawDots(in rect: CGRect, spacing: CGFloat, radius: CGFloat) {
    var row = 0
    var y = rect.minY + spacing / 2
    while y < rect.maxY + radius {
      var x = rect.minX + (row.isMultiple(of: 2) ? spacing / 2 : spacing)
      while x < rect.maxX + radius {
        UIBezierPath(ovalIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)).fill()
        x += spacing
      }
      y += spacing * 0.87
      row += 1
    }
  }

  private func drawRays(in ctx: CGContext, rect: CGRect, count: Int) {
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let radius = hypot(rect.width, rect.height)
    for i in stride(from: 0, to: count, by: 2) {
      let a0 = CGFloat(i) / CGFloat(count) * .pi * 2
      let a1 = CGFloat(i + 1) / CGFloat(count) * .pi * 2
      let ray = UIBezierPath()
      ray.move(to: center)
      ray.addLine(to: CGPoint(x: center.x + cos(a0) * radius, y: center.y + sin(a0) * radius))
      ray.addLine(to: CGPoint(x: center.x + cos(a1) * radius, y: center.y + sin(a1) * radius))
      ray.close()
      ray.fill()
    }
  }

  private func drawDiagonalStripes(in rect: CGRect, spacing: CGFloat, width: CGFloat) {
    let path = UIBezierPath()
    var offset = -rect.height
    while offset < rect.width {
      path.move(to: CGPoint(x: rect.minX + offset, y: rect.maxY))
      path.addLine(to: CGPoint(x: rect.minX + offset + rect.height, y: rect.minY))
      offset += spacing
    }
    path.lineWidth = width
    path.stroke()
  }

  private func drawHarlequin(in rect: CGRect, columns: Int, rows: Int) {
    let w = rect.width / CGFloat(columns)
    let h = rect.height / CGFloat(rows)
    for row in -1...rows {
      for column in -1...columns where (row + column).isMultiple(of: 2) {
        let center = CGPoint(x: rect.minX + (CGFloat(column) + 0.5) * w, y: rect.minY + (CGFloat(row) + 0.5) * h)
        let d = UIBezierPath()
        d.move(to: CGPoint(x: center.x, y: center.y - h / 2))
        d.addLine(to: CGPoint(x: center.x + w / 2, y: center.y))
        d.addLine(to: CGPoint(x: center.x, y: center.y + h / 2))
        d.addLine(to: CGPoint(x: center.x - w / 2, y: center.y))
        d.close()
        d.fill()
      }
    }
  }

  private func drawChecks(in rect: CGRect, size: CGFloat) {
    var row = 0
    var y = rect.minY
    while y < rect.maxY {
      var column = 0
      var x = rect.minX
      while x < rect.maxX {
        if (row + column).isMultiple(of: 2) {
          UIBezierPath(rect: CGRect(x: x, y: y, width: size, height: size)).fill()
        }
        x += size
        column += 1
      }
      y += size
      row += 1
    }
  }

  private func drawRings(in rect: CGRect, spacing: CGFloat) {
    let center = CGPoint(x: rect.midX, y: rect.midY)
    var radius = spacing / 2
    while radius < hypot(rect.width, rect.height) / 2 {
      let ring = UIBezierPath(arcCenter: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: true)
      ring.lineWidth = spacing / 2
      ring.stroke()
      radius += spacing
    }
  }

  private func drawChevrons(in rect: CGRect, spacing: CGFloat) {
    let path = UIBezierPath()
    let step = spacing
    var y = rect.minY - step
    while y < rect.maxY + step {
      var x = rect.minX
      path.move(to: CGPoint(x: x, y: y))
      var up = true
      while x < rect.maxX + step {
        x += step / 2
        path.addLine(to: CGPoint(x: x, y: y + (up ? -step / 2 : 0)))
        up.toggle()
      }
      y += step
    }
    path.lineWidth = 2.5
    path.lineJoinStyle = .miter
    path.stroke()
  }

  private func drawWaves(in rect: CGRect, spacing: CGFloat) {
    let path = UIBezierPath()
    var y = rect.minY
    while y < rect.maxY + spacing {
      path.move(to: CGPoint(x: rect.minX, y: y))
      var x = rect.minX
      var up = true
      let half: CGFloat = 10
      while x < rect.maxX {
        path.addQuadCurve(
          to: CGPoint(x: x + half, y: y),
          controlPoint: CGPoint(x: x + half / 2, y: y + (up ? -5 : 5)))
        x += half
        up.toggle()
      }
      y += spacing
    }
    path.lineWidth = 1.8
    path.stroke()
  }

  private func drawSpade(in rect: CGRect) {
    // A large spade in the center with small ones in the corners.
    func spade(_ center: CGPoint, _ size: CGFloat) {
      let config = UIImage.SymbolConfiguration(pointSize: size, weight: .regular)
      guard let image = UIImage(systemName: "suit.spade.fill", withConfiguration: config)?
        .withTintColor(Self.ink, renderingMode: .alwaysOriginal)
      else { return }
      image.draw(in: CGRect(
        x: center.x - image.size.width / 2, y: center.y - image.size.height / 2,
        width: image.size.width, height: image.size.height))
    }
    spade(CGPoint(x: rect.midX, y: rect.midY), 44)
    let inset: CGFloat = 16
    for corner in [
      CGPoint(x: rect.minX + inset, y: rect.minY + inset), CGPoint(x: rect.maxX - inset, y: rect.minY + inset),
      CGPoint(x: rect.minX + inset, y: rect.maxY - inset), CGPoint(x: rect.maxX - inset, y: rect.maxY - inset),
    ] {
      spade(corner, 10)
    }
  }

  /// Ornate red-and-white back: dot texture, double border with a diamond chain, corner
  /// rosettes with curls, side scrollwork, and a mirrored figure-eight medallion of rays.
  private func drawParlor(in ctx: CGContext, rect: CGRect) {
    let white = UIColor.white
    // Fine dot texture.
    white.withAlphaComponent(0.22).setFill()
    var y = rect.minY + 2
    var row = 0
    while y < rect.maxY {
      var x = rect.minX + (row.isMultiple(of: 2) ? 2 : 4)
      while x < rect.maxX {
        UIBezierPath(ovalIn: CGRect(x: x - 0.45, y: y - 0.45, width: 0.9, height: 0.9)).fill()
        x += 4
      }
      y += 3.4
      row += 1
    }

    white.setStroke()
    white.setFill()

    // Double border with a chain of small diamonds between the lines.
    let outer = rect.insetBy(dx: 5, dy: 5)
    let inner = rect.insetBy(dx: 14, dy: 14)
    for (frame, width) in [(outer, 1.6), (inner, 1.0)] as [(CGRect, CGFloat)] {
      let path = UIBezierPath(rect: frame)
      path.lineWidth = width
      path.stroke()
    }
    func diamond(_ c: CGPoint, _ w: CGFloat, _ h: CGFloat) -> UIBezierPath {
      let d = UIBezierPath()
      d.move(to: CGPoint(x: c.x, y: c.y - h / 2))
      d.addLine(to: CGPoint(x: c.x + w / 2, y: c.y))
      d.addLine(to: CGPoint(x: c.x, y: c.y + h / 2))
      d.addLine(to: CGPoint(x: c.x - w / 2, y: c.y))
      d.close()
      return d
    }
    let lane = (outer.minX + inner.minX) / 2
    let laneRight = (outer.maxX + inner.maxX) / 2
    var chainY = inner.minY + 20
    while chainY < inner.maxY - 18 {
      // Side scrollwork: alternating curls with a diamond between them.
      for (x, flip) in [(lane, 1.0), (laneRight, -1.0)] as [(CGFloat, CGFloat)] {
        diamond(CGPoint(x: x, y: chainY), 3, 4.5).fill()
        let curl = UIBezierPath()
        curl.move(to: CGPoint(x: x, y: chainY + 2.5))
        curl.addCurve(
          to: CGPoint(x: x, y: chainY + 9),
          controlPoint1: CGPoint(x: x + 3.5 * flip, y: chainY + 4),
          controlPoint2: CGPoint(x: x - 3.5 * flip, y: chainY + 7))
        curl.lineWidth = 0.8
        curl.stroke()
      }
      chainY += 11.5
    }
    var chainX = inner.minX + 18
    while chainX < inner.maxX - 16 {
      diamond(CGPoint(x: chainX, y: (outer.minY + inner.minY) / 2), 4.5, 3).fill()
      diamond(CGPoint(x: chainX, y: (outer.maxY + inner.maxY) / 2), 4.5, 3).fill()
      chainX += 8
    }

    // Corner rosettes with curls reaching along the borders.
    let corners: [(CGPoint, CGFloat, CGFloat)] = [
      (CGPoint(x: outer.minX + 9.5, y: outer.minY + 9.5), 1, 1),
      (CGPoint(x: outer.maxX - 9.5, y: outer.minY + 9.5), -1, 1),
      (CGPoint(x: outer.minX + 9.5, y: outer.maxY - 9.5), 1, -1),
      (CGPoint(x: outer.maxX - 9.5, y: outer.maxY - 9.5), -1, -1),
    ]
    for (c, sx, sy) in corners {
      // Eight-petal rosette.
      for i in 0..<8 {
        let a = CGFloat(i) / 8 * .pi * 2
        let petal = UIBezierPath(ovalIn: CGRect(x: -1.3, y: -4.6, width: 2.6, height: 4.2))
        petal.apply(CGAffineTransform(rotationAngle: a))
        petal.apply(CGAffineTransform(translationX: c.x, y: c.y))
        petal.fill()
      }
      UIBezierPath(arcCenter: c, radius: 6.2, startAngle: 0, endAngle: .pi * 2, clockwise: true).stroke()
      // Curls toward the next corner along each edge.
      for (dx, dy) in [(sx * 1.0, 0.0), (0.0, sy * 1.0)] as [(CGFloat, CGFloat)] {
        let start = CGPoint(x: c.x + dx * 7, y: c.y + dy * 7)
        let curl = UIBezierPath()
        curl.move(to: start)
        curl.addCurve(
          to: CGPoint(x: start.x + dx * 14 + dy * sx * 2, y: start.y + dy * 14 + dx * sy * 2),
          controlPoint1: CGPoint(x: start.x + dx * 5 + dy * sx * 5, y: start.y + dy * 5 + dx * sy * 5),
          controlPoint2: CGPoint(x: start.x + dx * 10 - dy * sx * 4, y: start.y + dy * 10 - dx * sy * 4))
        curl.lineWidth = 1
        curl.stroke()
        UIBezierPath(arcCenter: CGPoint(x: start.x + dx * 14 + dy * sx * 2, y: start.y + dy * 14 + dx * sy * 2),
                     radius: 1.3, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
      }
    }

    // Mirrored medallion: two ringed circles of rays meeting at a central hub.
    let field = inner.insetBy(dx: 8, dy: 10)
    let radius = min(field.width / 2, field.height / 4) - 1
    let centers = [
      CGPoint(x: field.midX, y: field.midY - radius),
      CGPoint(x: field.midX, y: field.midY + radius),
    ]
    for center in centers {
      ctx.saveGState()
      UIBezierPath(arcCenter: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: true).addClip()
      white.withAlphaComponent(0.55).setStroke()
      for i in 0..<36 {
        let a = CGFloat(i) / 36 * .pi * 2
        let ray = UIBezierPath()
        ray.move(to: CGPoint(x: center.x + cos(a) * radius * 0.25, y: center.y + sin(a) * radius * 0.25))
        ray.addLine(to: CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius))
        ray.lineWidth = 0.7
        ray.stroke()
      }
      ctx.restoreGState()
      white.setStroke()
      for (r, w) in [(radius, 1.6), (radius - 3, 0.8)] as [(CGFloat, CGFloat)] {
        let ring = UIBezierPath(arcCenter: center, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: true)
        ring.lineWidth = w
        ring.stroke()
      }
      // Fleur at the outer end of each medallion.
      let tipY = center.y + (center.y < field.midY ? -radius * 0.55 : radius * 0.55)
      diamond(CGPoint(x: center.x, y: tipY), 7, 11).fill()
      UIBezierPath(arcCenter: center, radius: 2.2, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
    }
    // Central hub where the circles meet.
    let hub = CGPoint(x: field.midX, y: field.midY)
    UIColor(red: 204 / 255, green: 34 / 255, blue: 44 / 255, alpha: 1).setFill()
    UIBezierPath(arcCenter: hub, radius: 5.5, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
    white.setFill()
    white.setStroke()
    let hubRing = UIBezierPath(arcCenter: hub, radius: 5.5, startAngle: 0, endAngle: .pi * 2, clockwise: true)
    hubRing.lineWidth = 1.2
    hubRing.stroke()
    let bar = UIBezierPath(roundedRect: CGRect(x: hub.x - 9, y: hub.y - 1.1, width: 18, height: 2.2), cornerRadius: 1.1)
    bar.apply(CGAffineTransform(translationX: -hub.x, y: -hub.y))
    bar.apply(CGAffineTransform(rotationAngle: -.pi / 5))
    bar.apply(CGAffineTransform(translationX: hub.x, y: hub.y))
    bar.fill()
  }

  private func drawConcentric(in rect: CGRect) {
    var inset: CGFloat = 8
    while inset < min(rect.width, rect.height) / 2 {
      let ring = UIBezierPath(roundedRect: rect.insetBy(dx: inset, dy: inset), cornerRadius: 4)
      ring.lineWidth = 2
      ring.stroke()
      inset += 8
    }
  }

  private func drawEmblem(in rect: CGRect) {
    // A centered diamond with a smaller one inside, plus corner pips.
    func diamond(_ center: CGPoint, _ w: CGFloat, _ h: CGFloat) -> UIBezierPath {
      let d = UIBezierPath()
      d.move(to: CGPoint(x: center.x, y: center.y - h / 2))
      d.addLine(to: CGPoint(x: center.x + w / 2, y: center.y))
      d.addLine(to: CGPoint(x: center.x, y: center.y + h / 2))
      d.addLine(to: CGPoint(x: center.x - w / 2, y: center.y))
      d.close()
      return d
    }
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let outer = diamond(center, rect.width * 0.62, rect.height * 0.5)
    outer.lineWidth = 2
    outer.stroke()
    diamond(center, rect.width * 0.3, rect.height * 0.24).fill()
    let inset: CGFloat = 16
    for corner in [
      CGPoint(x: rect.minX + inset, y: rect.minY + inset), CGPoint(x: rect.maxX - inset, y: rect.minY + inset),
      CGPoint(x: rect.minX + inset, y: rect.maxY - inset), CGPoint(x: rect.maxX - inset, y: rect.maxY - inset),
    ] {
      diamond(corner, 8, 11).fill()
    }
  }
}

private func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> UIColor {
  UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: 1)
}
