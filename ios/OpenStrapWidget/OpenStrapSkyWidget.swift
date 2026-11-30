//
//  OpenStrapSkyWidget.swift
//  OpenStrapWidget
//
//  The Observatory widget: Today's sky on the home and lock screen. The next
//  prayer as a big serif countdown, the sun or moon on its half circle, the
//  five prayers with the next one lit, the Fajr alarm and the three rings —
//  the same look as the app's Today (FigCraft design, 2026-11-30).
//
//  Everything it shows was published by the app (`WidgetService.pushSky` and
//  `WidgetService.push`): prayer times from the cache the Fajr fetch fills, the
//  alarm the band holds, the rings as the app resolved them. The widget only
//  lays them out and moves the countdown along its own timeline.
//

import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
import CoreLocation
import AppIntents
#endif

// MARK: - PREVIEW-BEGIN (plain SwiftUI: also rendered on a Mac for previews)

struct SkyTime { let name: String; let at: Date; let sunrise: Bool }

struct SkyRing { let label: String; let value: String?; let frac: Double; let color: Color }

struct SkyData {
  var times: [SkyTime]
  var hijri: String
  var fajrNext: Date?
  var fajrEnabled: Bool
  var onBand: Bool
  var offset: Int
  var battPct: Int        // -1 = unknown
  var battDays: Double    // < 0 = unknown
  var rings: [SkyRing]
  /// A prayer buzz holds the band's one alarm; Fajr goes on after it.
  var afterPrayer: Bool = false
  /// False when the app's shared data never reached the widget (no App
  /// Group): the times then come from the widget's own fetch, and the Fajr
  /// row, which only the app can know, is hidden.
  var linked: Bool = true
  /// One quiet line saying why, when not linked (which group was tried).
  var note: String = ""
  /// Arabic words (owner, 2026-11-30: the widget's language is its own
  /// choice, apart from the app's).
  var ar: Bool = false

  static let empty = SkyData(times: [], hijri: "", fajrNext: nil, fajrEnabled: false, onBand: false,
                             offset: 0, battPct: -1, battDays: -1, rings: [])
}

enum SkyFamily { case small, medium, large, rectangular, circular, inline }

enum SkyLook {
  static func c(_ hex: Int, _ a: Double = 1) -> Color {
    Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
          blue: Double(hex & 0xFF) / 255, opacity: a)
  }
  static let pearl = c(0xF3EDE2), ink = c(0x1B2233)
  static let champagne = c(0xE8CFA0), bronze = c(0x86652B), onGold = c(0x1A1408)
  static let ember = c(0xFF9A4A), emberDeep = c(0xFF7A3A), emberLight = c(0xFFB36B)
  static let mint = c(0x7FE0C2), amber = c(0xF5B75A), peri = c(0x9AA8FF)
  static let gold = LinearGradient(colors: [c(0xF6E2B8), c(0xD4A866)], startPoint: .topLeading, endPoint: .bottomTrailing)

  static func serif(_ size: CGFloat, _ w: Font.Weight = .light) -> Font { .system(size: size, weight: w, design: .serif) }
  static func ui(_ size: CGFloat, _ w: Font.Weight = .semibold) -> Font { .system(size: size, weight: w) }
}

/// The widget's words in English or Arabic. Arabic keeps Western digits
/// (the owner's choice for Arabic text).
struct SkyWords {
  let ar: Bool
  private static let arNames = ["Fajr": "الفجر", "Sunrise": "الشروق", "Dhuhr": "الظهر", "Asr": "العصر",
                                "Maghrib": "المغرب", "Isha": "العشاء"]
  private static let arMonths = ["Muharram": "محرم", "Safar": "صفر", "Rabi I": "ربيع الأول", "Rabi II": "ربيع الآخر",
                                 "Jumada I": "جمادى الأولى", "Jumada II": "جمادى الآخرة", "Rajab": "رجب",
                                 "Sha'ban": "شعبان", "Ramadan": "رمضان", "Shawwal": "شوال",
                                 "Dhu al-Qa'dah": "ذو القعدة", "Dhu al-Hijjah": "ذو الحجة"]
  var locale: Locale { ar ? Locale(identifier: "ar@numbers=latn") : Locale(identifier: "en_US") }
  func name(_ n: String) -> String { ar ? (Self.arNames[n] ?? n) : n }
  func clock(_ d: Date) -> String { let f = DateFormatter(); f.locale = locale; f.dateFormat = "h:mm"; return f.string(from: d) }
  func meridiem(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = locale; f.dateFormat = "a"
    let s = f.string(from: d)
    return ar ? (s.contains("ص") || s.uppercased() == "AM" ? "ص" : "م") : s
  }
  func inLabel(_ n: String) -> String { ar ? "\(name(n)) بعد" : "\(n.uppercased()) IN" }
  var nextPrayer: String { ar ? "الصلاة القادمة" : "NEXT PRAYER" }
  func at(_ d: Date) -> String { ar ? "الساعة \(clock(d)) \(meridiem(d))" : "at \(clock(d)) \(meridiem(d))" }
  var hourUnit: String { ar ? "س" : "h" }
  var minUnit: String { ar ? "د" : "m" }
  var minWord: String { ar ? "دقيقة" : "min" }
  var noTimes: String { ar ? "تظهر مواقيت الصلاة بعد أن يجلبها التطبيق" : "Prayer times appear once the app has fetched them" }
  var fetching: String { ar ? "جارٍ جلب مواقيت الصلاة…" : "Fetching prayer times…" }
  var fajrAlarm: String { ar ? "منبه الفجر" : "Fajr alarm" }
  var off: String { ar ? "متوقف" : "Off" }
  func onBand(_ m: Int) -> String { ar ? "على السوار · +\(m) د" : "On your band · +\(m) min" }
  var afterIsha: String { ar ? "يُضبط بعد العشاء" : "Goes on after Isha" }
  var notYet: String { ar ? "لم يُضبط على السوار بعد" : "Not on the band yet" }
  var today: String { ar ? "اليوم" : "Today" }
  var tomorrow: String { ar ? "غدًا" : "Tomorrow" }
  var prayerTimes: String { ar ? "مواقيت الصلاة" : "Prayer times" }
  /// Arabic lines that start with a number still read right to left.
  func rtl(_ s: String) -> String { ar ? "\u{200F}" + s.replacingOccurrences(of: " ", with: " \u{200F}") : s }
  func ring(_ l: String) -> String {
    guard ar else { return l.uppercased() }
    return ["Recovery": "التعافي", "Strain": "الإجهاد", "Sleep": "النوم"][l] ?? l
  }
  /// "20 Jumada II 1448" with the month in Arabic.
  func hijri(_ h: String) -> String {
    guard ar, !h.isEmpty else { return h }
    for (en, a) in Self.arMonths.sorted(by: { $0.key.count > $1.key.count }) where h.contains(en) {
      return h.replacingOccurrences(of: en, with: a)
    }
    return h
  }
}

/// The sky at a moment: the same phases and colours as the app's Today sky.
struct SkyState {
  enum Phase { case night, fajr, dawn, morning, noon, afternoon, sunset, dusk }
  let phase: Phase
  let top, middle, horizon: Color
  /// 0 rising … 1 setting, for the body on the half circle.
  let progress: Double
  var isNight: Bool { phase == .night || phase == .fajr || phase == .dusk }
  var light: Bool { phase == .morning || phase == .noon || phase == .afternoon }
  var ink: Color { light ? SkyLook.ink : SkyLook.pearl }
  var accent: Color { light ? SkyLook.bronze : SkyLook.champagne }

  /// The sea under the horizon: the sky's colour mirrored at the line,
  /// darker toward the viewer (as in the app's Today).
  var sea: (top: Color, deep: Color, glint: Color) {
    func c(_ hex: Int) -> Color { SkyLook.c(hex) }
    switch phase {
    case .night: return (c(0x0B2228), c(0x03090C), SkyLook.pearl)
    case .fajr: return (c(0x2B2C52), c(0x070B1C), SkyLook.pearl)
    case .dawn: return (c(0xC98A7A), c(0x1E2A4A), c(0xFFC48A))
    case .morning: return (c(0x8FB4D6), c(0x3B78AE), c(0xFFF1D6))
    case .noon: return (c(0x88AFD2), c(0x3B78AE), c(0xFFF4E0))
    case .afternoon: return (c(0xA8B4BE), c(0x3B78AE), c(0xFFE2B0))
    case .sunset: return (c(0xD9906A), c(0x161E3A), c(0xFFB46A))
    case .dusk: return (c(0x4A3A58), c(0x0A0F22), SkyLook.pearl)
    }
  }

  static func at(_ now: Date, _ times: [SkyTime]) -> SkyState {
    let cal = Calendar.current
    let today = times.filter { cal.isDate($0.at, inSameDayAs: now) }
    func t(_ n: String) -> Date? { today.first { $0.name == n }?.at }
    guard let fajr = t("Fajr"), let rise = t("Sunrise"), let dhuhr = t("Dhuhr"),
          let asr = t("Asr"), let maghrib = t("Maghrib"), let isha = t("Isha") else {
      // No prayer times yet: still match the time of day from the clock.
      let h = Double(cal.component(.hour, from: now)) + Double(cal.component(.minute, from: now)) / 60
      let day = min(max((h - 6.5) / 11, 0), 1)
      let night = h >= 18 ? (h - 18) / 12.5 : (h + 6) / 12.5
      switch h {
      case ..<5: return make(.night, night)
      case ..<6.2: return make(.fajr, night)
      case ..<7.2: return make(.dawn, day)
      case ..<11: return make(.morning, day)
      case ..<15: return make(.noon, day)
      case ..<16.8: return make(.afternoon, day)
      case ..<18: return make(.sunset, day)
      case ..<19.2: return make(.dusk, night)
      default: return make(.night, night)
      }
    }
    let m: (Double) -> TimeInterval = { $0 * 60 }
    let dayProgress = min(max(now.timeIntervalSince(rise) / maghrib.timeIntervalSince(rise), 0), 1)
    // By night the moon crosses from Maghrib to the next sunrise.
    let nightProgress: Double = {
      if now >= maghrib {
        let nextRise = times.first { $0.sunrise && $0.at > now }?.at ?? rise.addingTimeInterval(86400)
        return min(max(now.timeIntervalSince(maghrib) / nextRise.timeIntervalSince(maghrib), 0), 1)
      }
      let lastMaghrib = maghrib.addingTimeInterval(-86400)
      return min(max(now.timeIntervalSince(lastMaghrib) / rise.timeIntervalSince(lastMaghrib), 0), 1)
    }()
    switch now {
    case ..<fajr: return make(.night, nightProgress)
    case ..<rise.addingTimeInterval(-m(20)): return make(.fajr, nightProgress)
    case ..<rise.addingTimeInterval(m(40)): return make(.dawn, dayProgress)
    case ..<dhuhr.addingTimeInterval(-m(60)): return make(.morning, dayProgress)
    case ..<asr: return make(.noon, dayProgress)
    case ..<maghrib.addingTimeInterval(-m(50)): return make(.afternoon, dayProgress)
    case ..<maghrib.addingTimeInterval(m(20)): return make(.sunset, dayProgress)
    case ..<isha: return make(.dusk, nightProgress)
    default: return make(.night, nightProgress)
    }
  }

  private static func make(_ p: Phase, _ progress: Double) -> SkyState {
    func c(_ hex: Int) -> Color { SkyLook.c(hex) }
    switch p {
    case .night: return SkyState(phase: p, top: c(0x02070A), middle: c(0x061A20), horizon: c(0x0D2C33), progress: progress)
    case .fajr: return SkyState(phase: p, top: c(0x060C20), middle: c(0x161F45), horizon: c(0x4A4570), progress: progress)
    case .dawn: return SkyState(phase: p, top: c(0x1F2C52), middle: c(0x6A6386), horizon: c(0xE9AD8C), progress: progress)
    case .morning: return SkyState(phase: p, top: c(0x9CC3E6), middle: c(0xC9DFEE), horizon: c(0xFBE3BD), progress: progress)
    case .noon: return SkyState(phase: p, top: c(0x8FBCE6), middle: c(0xC2DCEF), horizon: c(0xF2E9D8), progress: progress)
    case .afternoon: return SkyState(phase: p, top: c(0xA7C3DE), middle: c(0xE6DCCB), horizon: c(0xF6D3A2), progress: progress)
    case .sunset: return SkyState(phase: p, top: c(0x1E2A5A), middle: c(0xC46E7E), horizon: c(0xFFB765), progress: progress)
    case .dusk: return SkyState(phase: p, top: c(0x0A1530), middle: c(0x272A50), horizon: c(0x775066), progress: progress)
    }
  }
}

struct SkyBackground: View {
  let sky: SkyState
  var body: some View {
    ZStack {
      LinearGradient(colors: [sky.top, sky.middle, sky.horizon], startPoint: .top, endPoint: .bottom)
      if sky.isNight {
        Canvas { ctx, size in
          var g = SystemRandomNumberGenerator.seeded(7)
          for _ in 0..<36 {
            let x = Double.random(in: 0...1, using: &g) * size.width
            let y = Double.random(in: 0...0.75, using: &g) * size.height
            let r = Double.random(in: 0.4...1.1, using: &g)
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)),
                     with: .color(.white.opacity(Double.random(in: 0.25...0.8, using: &g))))
          }
        }
      }
    }
  }
}

/// A tiny deterministic generator so the stars never jump between refreshes.
extension SystemRandomNumberGenerator {
  static func seeded(_ s: UInt64) -> SeededGen { SeededGen(state: s &* 0x9E3779B97F4A7C15) }
}
struct SeededGen: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E3779B97F4A7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
    z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
    return z ^ (z >> 31)
  }
}

/// A still frame of the app's sea: mirrored sky at the line, small ripples
/// packed toward the horizon, and the path of light under the sun or moon.
struct SkySea: View {
  let sky: SkyState
  let glintX: CGFloat
  var body: some View {
    let sea = sky.sea
    Canvas { ctx, size in
      let band = min(size.height, 90.0)
      ctx.fill(Path(CGRect(origin: .zero, size: size)),
               with: .linearGradient(Gradient(stops: [.init(color: sea.top, location: 0),
                                                      .init(color: sea.deep, location: band / size.height)]),
                                     startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
      var g = SystemRandomNumberGenerator.seeded(11)
      for _ in 0..<140 {
        let u = Double.random(in: 0...1, using: &g), d = u * u
        let x = Double.random(in: -0.1...1.1, using: &g) * size.width
        let len = (2 + 16 * (0.12 + d)) * Double.random(in: 0.5...1.5, using: &g)
        let dark = Double.random(in: 0...1, using: &g) < 0.45
        let y = 1 + d * band
        var path = Path(); path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x + len, y: y))
        ctx.stroke(path, with: .color(dark ? Color.black.opacity(0.18) : Color.white.opacity(sky.isNight ? 0.08 : 0.16)),
                   style: StrokeStyle(lineWidth: 0.5 + 1.2 * d, lineCap: .round))
      }
      for _ in 0..<60 {
        let u = Double.random(in: 0...1, using: &g), d = pow(u, 1.6)
        let off = Double.random(in: 0...1, using: &g) + Double.random(in: 0...1, using: &g) - 1
        let x = glintX + off * (2 + 18 * d)
        let len = (1.5 + 9 * d) * Double.random(in: 0.5...1.5, using: &g)
        let y = 1 + d * band
        var path = Path(); path.move(to: CGPoint(x: x - len / 2, y: y)); path.addLine(to: CGPoint(x: x + len / 2, y: y))
        ctx.stroke(path, with: .color(sea.glint.opacity((0.85 - abs(off) * 0.7) * (1 - d * 0.5))),
                   style: StrokeStyle(lineWidth: 0.6 + 1.2 * d, lineCap: .round))
      }
    }
  }
}

/// The half circle on the horizon with the sun (by day) or the moon (by night).
struct SkyArc: View {
  let sky: SkyState
  var bodySize: CGFloat = 22
  /// How much sea shows under the horizon.
  var sea: CGFloat = 2
  /// How far the sea runs past the arc's sides (to the widget's edges when
  /// the arc spans it; none when it sits in a corner).
  var bleed: CGFloat = 40
  var body: some View {
    GeometryReader { geo in
      let w = geo.size.width, h = geo.size.height
      let horizon = h - sea
      // The ends of the arc sit a body and its glow in from the sides, so
      // the sun or moon is never cut at the edge (owner, on device).
      let r = min(w / 2 - bodySize * 0.9, horizon - bodySize * 0.9)
      let point: (Double) -> CGPoint = { f in
        let a = Double.pi * f
        return CGPoint(x: w / 2 - r * cos(a), y: horizon - r * sin(a))
      }
      ZStack {
        SkySea(sky: sky, glintX: point(sky.progress).x + bleed / 2)
          .frame(width: w + bleed, height: 400).position(x: w / 2, y: horizon + 200)
        Rectangle().fill(sky.ink.opacity(0.25)).frame(width: w, height: 0.7).position(x: w / 2, y: horizon)
        ForEach(0..<41, id: \.self) { i in
          let f = Double(i) / 40
          let behind = f < sky.progress - 0.02
          let ahead = f > sky.progress + 0.04
          if behind || ahead {
            Circle()
              .fill((behind ? (sky.isNight ? SkyLook.pearl : SkyLook.bronze) : sky.ink)
                .opacity(behind ? 0.12 + 0.55 * pow(f / max(sky.progress, 0.01), 2) : 0.28))
              .frame(width: behind ? 2.2 : 1.6, height: behind ? 2.2 : 1.6)
              .position(point(f))
          }
        }
        let p = point(sky.progress)
        if sky.isNight {
          // The moon: lit on the side facing the sun below the horizon.
          Circle()
            .fill(LinearGradient(stops: [.init(color: SkyLook.c(0xEFEEE6), location: 0),
                                         .init(color: SkyLook.c(0xB9B9B2), location: 0.55),
                                         .init(color: SkyLook.c(0x3A3B40), location: 0.95)],
                                 startPoint: .leading, endPoint: .trailing))
            .frame(width: bodySize, height: bodySize)
            .shadow(color: .white.opacity(0.35), radius: 8)
            .position(p)
        } else {
          Circle()
            .fill(RadialGradient(colors: [SkyLook.c(0xFFD27A), SkyLook.c(0xFF8A1E)], center: .center,
                                 startRadius: 0, endRadius: bodySize * 0.6))
            .frame(width: bodySize, height: bodySize)
            .shadow(color: SkyLook.c(0xFF9A2E).opacity(0.8), radius: 10)
            .position(p)
        }
      }
    }
  }
}

struct SkyModelNext {
  let name: String
  let at: Date
  static func after(_ now: Date, _ times: [SkyTime]) -> SkyModelNext? {
    guard let t = times.filter({ !$0.sunrise && $0.at > now }).min(by: { $0.at < $1.at }) else { return nil }
    return SkyModelNext(name: t.name, at: t.at)
  }
}

func skyClock(_ d: Date) -> String {
  let f = DateFormatter(); f.dateFormat = "h:mm"; return f.string(from: d)
}
func skyMeridiem(_ d: Date) -> String {
  let f = DateFormatter(); f.dateFormat = "a"; return f.string(from: d)
}

struct SkyCountdown: View {
  let next: SkyModelNext
  let now: Date
  let sky: SkyState
  var big: CGFloat = 54
  var words = SkyWords(ar: false)
  var body: some View {
    let left = max(0, Int(next.at.timeIntervalSince(now) / 60))
    let h = left / 60, m = left % 60
    VStack(alignment: .leading, spacing: 0) {
      Text(words.inLabel(next.name))
        .font(SkyLook.ui(big < 40 ? 9 : 10, .bold)).tracking(1.8).foregroundStyle(sky.accent)
      HStack(alignment: .firstTextBaseline, spacing: 1) {
        if h > 0 {
          Text("\(h)").font(SkyLook.serif(big))
          Text(words.hourUnit).font(SkyLook.serif(big * 0.32, .medium)).opacity(0.55).padding(.trailing, 4)
          Text(String(format: "%02d", m)).font(SkyLook.serif(big))
          Text(words.minUnit).font(SkyLook.serif(big * 0.32, .medium)).opacity(0.55)
        } else {
          Text("\(m)").font(SkyLook.serif(big * 1.15))
          Text(words.minWord).font(SkyLook.serif(big * 0.38)).opacity(0.55).padding(.leading, 3)
        }
      }
      .foregroundStyle(sky.ink)
      .lineLimit(1).minimumScaleFactor(0.5)
      Text(words.at(next.at))
        .font(SkyLook.ui(big < 40 ? 10 : 11)).foregroundStyle(sky.ink.opacity(0.7))
    }
  }
}

struct SkyRail: View {
  let times: [SkyTime]
  let next: String?
  let sky: SkyState
  let now: Date
  var compact = false
  var words = SkyWords(ar: false)
  /// The day the row shows: the next prayer's (after Isha, tomorrow's).
  var day: Date? = nil
  var body: some View {
    let today = times.filter { !$0.sunrise && Calendar.current.isDate($0.at, inSameDayAs: day ?? now) }
    HStack(spacing: 0) {
      ForEach(Array(today.enumerated()), id: \.offset) { _, t in
        let lit = t.name == next
        VStack(spacing: 1) {
          Text(words.name(t.name)).font(SkyLook.ui(compact ? 9 : 10.5, .bold)).lineLimit(1).minimumScaleFactor(0.7)
          Text(words.clock(t.at)).font(SkyLook.serif(compact ? 13 : 15, .medium))
        }
        .foregroundStyle(lit ? SkyLook.onGold : sky.ink.opacity(t.at < now && !lit ? 0.62 : 0.82))
        .frame(maxWidth: .infinity)
        .padding(.vertical, compact ? 5 : 7)
        .background {
          if lit {
            RoundedRectangle(cornerRadius: compact ? 12 : 16).fill(SkyLook.gold)
              .shadow(color: SkyLook.champagne.opacity(0.4), radius: 8)
          }
        }
      }
    }
    .padding(3)
    .background(RoundedRectangle(cornerRadius: compact ? 15 : 20)
      .fill(sky.light ? Color.white.opacity(0.62) : Color.white.opacity(0.08))
      .overlay(RoundedRectangle(cornerRadius: compact ? 15 : 20)
        .stroke(sky.light ? SkyLook.ink.opacity(0.10) : Color.white.opacity(0.18), lineWidth: 0.8)))
  }
}

struct SkyStone: View {
  let ring: SkyRing
  let sky: SkyState
  var size: CGFloat = 34
  var words = SkyWords(ar: false)
  var body: some View {
    VStack(spacing: 3) {
      ZStack {
        Circle().stroke(sky.ink.opacity(0.12), lineWidth: size * 0.065)
        if ring.frac > 0 {
          Circle().trim(from: 0, to: min(ring.frac, 1))
            .stroke(ring.color, style: StrokeStyle(lineWidth: size * 0.065, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .shadow(color: ring.color.opacity(0.5), radius: 3)
        }
        Text(ring.value ?? "–").font(SkyLook.ui(size * 0.27, .heavy)).foregroundStyle(sky.ink)
          .minimumScaleFactor(0.6).lineLimit(1).padding(3)
      }
      .frame(width: size, height: size)
      Text(words.ring(ring.label)).font(SkyLook.ui(7, .heavy)).tracking(words.ar ? 0 : 1)
        .foregroundStyle(sky.light ? sky.ink.opacity(0.6) : ring.color).lineLimit(1)
    }
  }
}

struct SkyFajrRow: View {
  let data: SkyData
  let sky: SkyState
  let now: Date
  var body: some View {
    let words = SkyWords(ar: data.ar)
    HStack(spacing: 10) {
      Circle().fill(LinearGradient(colors: [SkyLook.emberLight, SkyLook.emberDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
        .frame(width: 34, height: 34)
        .overlay(Image(systemName: "alarm").font(.system(size: 15, weight: .semibold)).foregroundStyle(SkyLook.c(0x1A0E05)))
        .shadow(color: SkyLook.ember.opacity(0.5), radius: 8)
      VStack(alignment: .leading, spacing: 1) {
        Text(words.fajrAlarm).font(SkyLook.serif(16, .medium)).foregroundStyle(sky.ink)
        HStack(spacing: 5) {
          Circle().fill(data.fajrEnabled && (data.onBand || data.afterPrayer) ? SkyLook.mint : SkyLook.champagne).frame(width: 6, height: 6)
          Text(!data.fajrEnabled ? words.off : (data.onBand ? words.onBand(data.offset)
                                          : data.afterPrayer ? words.afterIsha : words.notYet))
            .font(SkyLook.ui(11)).foregroundStyle(sky.ink.opacity(0.62)).lineLimit(1)
        }
      }
      Spacer(minLength: 4)
      if data.fajrEnabled, let at = data.fajrNext {
        VStack(alignment: .trailing, spacing: 0) {
          HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(words.clock(at)).font(SkyLook.serif(24, .regular))
            Text(words.meridiem(at)).font(SkyLook.ui(9, .bold)).opacity(0.6)
          }
          Text(Calendar.current.isDate(at, inSameDayAs: now) ? words.today : words.tomorrow)
            .font(SkyLook.ui(9, .bold)).opacity(0.5)
        }
        .foregroundStyle(sky.ink)
      }
    }
    .padding(.horizontal, 10).padding(.vertical, 8)
    .background(RoundedRectangle(cornerRadius: 20)
      .fill(sky.light ? Color.white.opacity(0.62) : Color.white.opacity(0.08))
      .overlay(RoundedRectangle(cornerRadius: 20)
        .stroke(sky.light ? SkyLook.ink.opacity(0.10) : Color.white.opacity(0.18), lineWidth: 0.8)))
  }
}

/// The widget's face for one moment and one family.
struct SkyWidgetFace: View {
  let data: SkyData
  let now: Date
  let family: SkyFamily

  var body: some View {
    face.environment(\.layoutDirection, data.ar ? .rightToLeft : .leftToRight)
      .environment(\.locale, SkyWords(ar: data.ar).locale)
  }

  /// The sun or moon on its arc, drawn left to right whatever the language
  /// (east is on the left of the arc either way).
  private func arc(_ sky: SkyState, _ size: CGFloat, sea: CGFloat = 2, bleed: CGFloat = 40) -> some View {
    SkyArc(sky: sky, bodySize: size, sea: sea, bleed: bleed).environment(\.layoutDirection, .leftToRight)
  }

  @ViewBuilder private var face: some View {
    let sky = SkyState.at(now, data.times)
    let next = SkyModelNext.after(now, data.times)
    let words = SkyWords(ar: data.ar)
    switch family {
    case .small:
      VStack(alignment: .leading, spacing: 0) {
        if let next { SkyCountdown(next: next, now: now, sky: sky, big: 36, words: words) } else { noTimes(sky) }
        Spacer(minLength: 0)
        arc(sky, 18).frame(height: 66)
      }
      .padding(14)
    case .medium:
      // A prayer counter (owner, 2026-11-30): the next prayer and a live
      // countdown to it, the sun or moon where it is now, all five times.
      VStack(spacing: 8) {
        HStack(alignment: .top, spacing: 8) {
          if let next {
            VStack(alignment: .leading, spacing: 1) {
              Text(data.hijri.isEmpty ? words.nextPrayer : "\(words.nextPrayer) · \(words.hijri(data.hijri))")
                .font(SkyLook.ui(9, .bold)).tracking(words.ar ? 0 : 1.4).foregroundStyle(sky.accent).lineLimit(1)
                .minimumScaleFactor(0.7)
              Text(words.name(next.name)).font(SkyLook.serif(28, .regular)).foregroundStyle(sky.ink).lineLimit(1)
              Text(next.at, style: .timer)
                .font(SkyLook.serif(24, .light)).monospacedDigit().foregroundStyle(sky.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
              Text(words.at(next.at)).font(SkyLook.ui(10)).foregroundStyle(sky.ink.opacity(0.7))
            }
          } else { noTimes(sky) }
          Spacer(minLength: 4)
          arc(sky, 22, bleed: 0).frame(width: 140, height: 76)
            // Only the sea is cut, at the bottom; the glow may spill up and out.
            .mask(Rectangle().padding(.horizontal, -40).padding(.top, -40))
        }
        Spacer(minLength: 0)
        SkyRail(times: data.times, next: next?.name, sky: sky, now: now, compact: true, words: words, day: next?.at)
      }
      .padding(14)
    case .large:
      VStack(spacing: 10) {
        HStack(alignment: .top) {
          if let next { SkyCountdown(next: next, now: now, sky: sky, big: 54, words: words) } else { noTimes(sky) }
          Spacer(minLength: 6)
          HStack(spacing: 8) { ForEach(Array(data.rings.enumerated()), id: \.offset) { SkyStone(ring: $1, sky: sky, size: 36, words: words) } }
        }
        arc(sky, 26).frame(maxHeight: .infinity)
        SkyRail(times: data.times, next: next?.name, sky: sky, now: now, words: words, day: next?.at)
        if data.linked { SkyFajrRow(data: data, sky: sky, now: now) }
        if !data.note.isEmpty {
          Text(data.note).font(SkyLook.ui(9)).foregroundStyle(sky.ink.opacity(0.45)).lineLimit(2)
        }
      }
      .padding(16)
    case .rectangular:
      if let next {
        let left = max(0, Int(next.at.timeIntervalSince(now) / 60))
        VStack(alignment: .leading, spacing: 0) {
          Text(words.inLabel(next.name)).font(SkyLook.ui(10, .bold)).tracking(words.ar ? 0 : 1.2)
          Text(words.rtl(left >= 60 ? "\(left / 60)\(words.hourUnit) \(String(format: "%02d", left % 60))\(words.minUnit)" : "\(left) \(words.minWord)"))
            .font(SkyLook.serif(24, .regular))
          Text(words.at(next.at)).font(SkyLook.ui(11)).opacity(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      } else {
        Text(words.noTimes).font(SkyLook.ui(11))
      }
    case .circular:
      if let next {
        let left = max(0, Int(next.at.timeIntervalSince(now) / 60))
        VStack(spacing: 0) {
          Text(words.name(next.name)).font(SkyLook.ui(9, .bold)).lineLimit(1).minimumScaleFactor(0.7)
          Text(words.rtl(left >= 60 ? "\(left / 60)\(words.hourUnit) \(String(format: "%02d", left % 60))" : "\(left)\(words.minUnit)"))
            .font(SkyLook.serif(16, .medium)).minimumScaleFactor(0.6)
        }
      } else {
        Image(systemName: "moon.stars")
      }
    case .inline:
      if let next {
        let left = max(0, Int(next.at.timeIntervalSince(now) / 60))
        Text(words.ar
             ? words.rtl("\(words.name(next.name)) بعد \(left >= 60 ? "\(left / 60)س \(left % 60)د" : "\(left) دقيقة") · \(words.clock(next.at))")
             : "\(next.name) in \(left >= 60 ? "\(left / 60)h \(left % 60)m" : "\(left) min") · \(skyClock(next.at))")
      } else {
        Text(words.prayerTimes)
      }
    }
  }

  private func noTimes(_ sky: SkyState) -> some View {
    let words = SkyWords(ar: data.ar)
    return Text(data.linked ? words.noTimes : words.fetching)
      .font(SkyLook.ui(11)).foregroundStyle(sky.ink.opacity(0.75))
  }
}

// MARK: - PREVIEW-END

#if canImport(WidgetKit) && os(iOS)

enum SkyStore {
  static func read() -> SkyData {
    let d = UserDefaults(suiteName: SW.appGroup)
    var times: [SkyTime] = []
    if let raw = d?.string(forKey: "sky_times"), let json = raw.data(using: .utf8),
       let list = try? JSONSerialization.jsonObject(with: json) as? [[String: Any]] {
      for e in list {
        guard let n = e["n"] as? String, let t = (e["t"] as? NSNumber)?.doubleValue else { continue }
        times.append(SkyTime(name: n, at: Date(timeIntervalSince1970: t), sunrise: (e["r"] as? NSNumber)?.intValue == 1))
      }
    }
    let fajr = d?.object(forKey: "fajr_next") as? Int ?? -1
    let snap = SW.read()
    func ring(_ label: String, _ r: SW.RingData, _ color: Color) -> SkyRing {
      SkyRing(label: label, value: r.measured ? r.value : nil, frac: r.measured ? max(r.frac, 0) : 0, color: color)
    }
    return SkyData(
      times: times.sorted { $0.at < $1.at },
      hijri: d?.string(forKey: "sky_hijri") ?? "",
      fajrNext: fajr > 0 ? Date(timeIntervalSince1970: Double(fajr)) : nil,
      fajrEnabled: d?.bool(forKey: "fajr_enabled") ?? false,
      onBand: d?.bool(forKey: "fajr_on_band") ?? false,
      offset: d?.object(forKey: "fajr_offset") as? Int ?? 0,
      battPct: d?.object(forKey: "batt_pct") as? Int ?? -1,
      battDays: d?.object(forKey: "batt_days") as? Double ?? -1,
      rings: snap.usable
        ? [ring("Recovery", snap.recovery, SkyLook.mint), ring("Strain", snap.strain, SkyLook.amber),
           ring("Sleep", snap.sleep, SkyLook.peri)]
        : [],
      afterPrayer: d?.bool(forKey: "fajr_after_prayer") ?? false)
  }

  static let placeholder: SkyData = {
    let cal = Calendar.current
    let base = cal.startOfDay(for: Date())
    func at(_ h: Int, _ m: Int) -> Date { cal.date(byAdding: .minute, value: h * 60 + m, to: base)! }
    let times = [SkyTime(name: "Fajr", at: at(5, 19), sunrise: false), SkyTime(name: "Sunrise", at: at(6, 41), sunrise: true),
                 SkyTime(name: "Dhuhr", at: at(12, 7), sunrise: false), SkyTime(name: "Asr", at: at(15, 9), sunrise: false),
                 SkyTime(name: "Maghrib", at: at(17, 32), sunrise: false), SkyTime(name: "Isha", at: at(18, 50), sunrise: false)]
    return SkyData(times: times + times.map { SkyTime(name: $0.name, at: $0.at.addingTimeInterval(86400), sunrise: $0.sunrise) },
                   hijri: "", fajrNext: at(5, 34).addingTimeInterval(86400), fajrEnabled: true, onBand: true, offset: 15,
                   battPct: 82, battDays: 9,
                   rings: [SkyRing(label: "Recovery", value: "71%", frac: 0.71, color: SkyLook.mint),
                           SkyRing(label: "Strain", value: "8.4", frac: 0.4, color: SkyLook.amber),
                           SkyRing(label: "Sleep", value: "6h42", frac: 0.84, color: SkyLook.peri)])
  }()
}

struct SkyEntry: TimelineEntry {
  let date: Date
  let data: SkyData
}

/// The widget's own language (owner, 2026-11-30: chosen apart from the
/// app's). "Same as the app" follows the choice in the app's Settings,
/// which only reaches the widget while the app can share data with it.
enum SkyLangOption: String, AppEnum {
  case app, english, arabic
  static var typeDisplayRepresentation: TypeDisplayRepresentation { "Language" }
  static var caseDisplayRepresentations: [SkyLangOption: DisplayRepresentation] {
    [.app: "Same as the app's choice", .english: "English", .arabic: "العربية"]
  }
}

struct SkyConfigIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource { "Sky" }
  static var description: IntentDescription { IntentDescription("Choose the widget's language.") }
  @Parameter(title: "Language", default: .app) var language: SkyLangOption
}

extension SkyConfigIntent {
  var arabic: Bool {
    switch language {
    case .english: return false
    case .arabic: return true
    case .app: return UserDefaults(suiteName: SW.appGroup)?.string(forKey: "sky_lang") == "ar"
    }
  }
}

struct SkyProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> SkyEntry { SkyEntry(date: Date(), data: SkyStore.placeholder) }

  func snapshot(for configuration: SkyConfigIntent, in context: Context) async -> SkyEntry {
    var data = context.isPreview ? SkyStore.placeholder : SkyStore.read()
    data.ar = configuration.arabic
    return SkyEntry(date: Date(), data: data)
  }

  func timeline(for configuration: SkyConfigIntent, in context: Context) async -> Timeline<SkyEntry> {
    await withCheckedContinuation { done in
      getTimeline(ar: configuration.arabic) { done.resume(returning: $0) }
    }
  }

  /// One entry a minute for the next hour: the countdown ticks, the next
  /// prayer rolls over and the sky changes phase without the app running.
  func getTimeline(ar: Bool, completion: @escaping (Timeline<SkyEntry>) -> Void) {
    func finish(_ d: SkyData) {
      var data = d
      data.ar = ar
      let start = Calendar.current.date(bySetting: .second, value: 0, of: Date()) ?? Date()
      let entries = (0..<60).map { SkyEntry(date: start.addingTimeInterval(Double($0) * 60), data: data) }
      completion(Timeline(entries: entries, policy: .after(start.addingTimeInterval(3600))))
    }
    let shared = SkyStore.read()
    if !shared.times.isEmpty { return finish(shared) }
    // The app's data never arrived (no shared App Group after sideloading):
    // the widget fetches the prayer times itself, for this phone's location.
    var own = shared
    own.linked = false
    own.note = ar ? "" : "Times fetched by the widget · app data not shared (\(SW.appGroup))"
    if let cached = SkyOwnTimes.cached(for: Date()) {
      own.times = cached.times
      own.hijri = cached.hijri
      return finish(own)
    }
    SkyOwnTimes.fetch { got in
      if let got {
        own.times = got.times
        own.hijri = got.hijri
      }
      finish(own)
    }
  }
}

struct OpenStrapSkyWidgetEntryView: View {
  @Environment(\.widgetFamily) var family
  var entry: SkyEntry

  var body: some View {
    let sky = SkyState.at(entry.date, entry.data.times)
    let fam: SkyFamily = {
      switch family {
      case .systemMedium: return .medium
      case .systemLarge, .systemExtraLarge: return .large
      case .accessoryRectangular: return .rectangular
      case .accessoryCircular: return .circular
      case .accessoryInline: return .inline
      default: return .small
      }
    }()
    let system = fam == .small || fam == .medium || fam == .large
    SkyWidgetFace(data: entry.data, now: entry.date, family: fam)
      .containerBackground(for: .widget) {
        if system { SkyBackground(sky: sky) } else { Color.clear }
      }
  }
}

struct OpenStrapSkyWidget: Widget {
  let kind: String = "OpenStrapSkyWidget"

  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: SkyConfigIntent.self, provider: SkyProvider()) { entry in
      OpenStrapSkyWidgetEntryView(entry: entry)
    }
    .configurationDisplayName("Sky")
    .description("The next prayer, the sun or moon on its arc, the Fajr alarm and your rings.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                        .accessoryRectangular, .accessoryCircular, .accessoryInline])
    .contentMarginsDisabled()
  }
}


/// The widget's own prayer times when the app's cannot reach it: AlAdhan
/// (method 16, as the app uses) for today and tomorrow at this phone's last
/// known location, or Sharjah (Al Majaz), the app's own fallback. Kept in the
/// widget's own defaults so it works offline until the next day.
enum SkyOwnTimes {
  private static let key = "sky_own_times_v1"

  static func cached(for day: Date) -> (times: [SkyTime], hijri: String)? {
    guard let d = UserDefaults.standard.dictionary(forKey: key),
          let stamp = d["day"] as? String, stamp == dayKey(day),
          let list = d["times"] as? [[String: Any]] else { return nil }
    let times: [SkyTime] = list.compactMap {
      guard let n = $0["n"] as? String, let t = $0["t"] as? Double else { return nil }
      return SkyTime(name: n, at: Date(timeIntervalSince1970: t), sunrise: ($0["r"] as? Bool) ?? false)
    }
    return times.isEmpty ? nil : (times.sorted { $0.at < $1.at }, d["hijri"] as? String ?? "")
  }

  static func fetch(_ done: @escaping ((times: [SkyTime], hijri: String)?) -> Void) {
    var lat = 25.3306, lon = 55.3885 // Sharjah, Al Majaz
    let lm = CLLocationManager()
    if let loc = lm.location {
      lat = loc.coordinate.latitude
      lon = loc.coordinate.longitude
    }
    let cal = Calendar.current
    let today = Date()
    let days = [today, cal.date(byAdding: .day, value: 1, to: today) ?? today]
    var results = [Int: ([SkyTime], String)]()
    let group = DispatchGroup()
    let lock = NSLock()
    for (i, day) in days.enumerated() {
      let f = DateFormatter()
      f.dateFormat = "dd-MM-yyyy"
      let ds = f.string(from: day)
      let lat2 = String(format: "%.2f", lat), lon2 = String(format: "%.2f", lon)
      guard let url = URL(string: "https://api.aladhan.com/v1/timings/\(ds)?latitude=\(lat2)&longitude=\(lon2)&method=16") else { continue }
      group.enter()
      URLSession.shared.dataTask(with: url) { data, _, _ in
        defer { group.leave() }
        guard let data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let body = json["data"] as? [String: Any],
              let timings = body["timings"] as? [String: String] else { return }
        var list: [SkyTime] = []
        for (name, sunrise) in [("Fajr", false), ("Sunrise", true), ("Dhuhr", false), ("Asr", false), ("Maghrib", false), ("Isha", false)] {
          guard let raw = timings[name] else { continue }
          let hm = raw.prefix(5).split(separator: ":").compactMap { Int($0) }
          guard hm.count == 2,
                let at = cal.date(bySettingHour: hm[0], minute: hm[1], second: 0, of: day) else { continue }
          list.append(SkyTime(name: name, at: at, sunrise: sunrise))
        }
        var hijri = ""
        if let date = body["date"] as? [String: Any], let h = date["hijri"] as? [String: Any],
           let dayN = h["day"] as? String, let year = h["year"] as? String,
           let m = (h["month"] as? [String: Any])?["number"] as? Int, (1...12).contains(m) {
          // The app's own month names (\"Jumada II\", not the transliteration).
          let names = ["Muharram", "Safar", "Rabi I", "Rabi II", "Jumada I", "Jumada II", "Rajab",
                       "Sha'ban", "Ramadan", "Shawwal", "Dhu al-Qa'dah", "Dhu al-Hijjah"]
          hijri = "\(Int(dayN) ?? 0) \(names[m - 1]) \(year)"
        }
        lock.lock(); results[i] = (list, hijri); lock.unlock()
      }.resume()
    }
    group.notify(queue: .main) {
      let times = (results[0]?.0 ?? []) + (results[1]?.0 ?? [])
      guard !times.isEmpty else { return done(nil) }
      let hijri = results[0]?.1 ?? ""
      UserDefaults.standard.set([
        "day": dayKey(today), "hijri": hijri,
        "times": times.map { ["n": $0.name, "t": $0.at.timeIntervalSince1970, "r": $0.sunrise] },
      ], forKey: key)
      done((times.sorted { $0.at < $1.at }, hijri))
    }
  }

  private static func dayKey(_ d: Date) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
    return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
  }
}

#endif
