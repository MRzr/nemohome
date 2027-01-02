import Foundation

/// Sunrise and sunset worked out from the date alone, without the phone's location: the latitude of
/// Czechia and the middle of the phone's time zone (for Central Europe that is 15° E, right in Czechia).
public enum Daylight {
    public enum Phase: String, CaseIterable, Sendable { case morning, day, sunset, night }

    public static let latitude = 49.8

    /// Minutes since local midnight; nil where the sun doesn't rise or set that day.
    public static func sun(on date: Date, timeZone: TimeZone = .current, latitude: Double = latitude) -> (rise: Int, set: Int)? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let day = calendar.ordinality(of: .day, in: .year, for: date) else { return nil }
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        let summer = timeZone.daylightSavingTimeOffset(for: noon) / 60
        let b = 2 * Double.pi * Double(day - 81) / 365
        // Equation of time and the sun's declination (good to a few minutes).
        let equation = 9.87 * sin(2 * b) - 7.53 * cos(b) - 1.5 * sin(b)
        let declination = 23.45 * Double.pi / 180 * sin(b)
        let phi = latitude * Double.pi / 180
        // −0.833°: the upper edge of the sun and the bending of light at the horizon.
        let cosH = (sin(-0.833 * Double.pi / 180) - sin(phi) * sin(declination)) / (cos(phi) * cos(declination))
        guard abs(cosH) < 1 else { return nil }
        let half = acos(cosH) * 180 / Double.pi * 4
        let middle = 12 * 60 - equation + summer
        return (Int((middle - half).rounded()), Int((middle + half).rounded()))
    }

    /// Morning from half an hour before sunrise to ten (or an hour and a half after a late sunrise),
    /// sunset from an hour before it to 45 minutes after, night the rest.
    /// `bySun` false: always 5–10, 10–18, 18–21.
    public static func phase(at date: Date, bySun: Bool = true, timeZone: TimeZone = .current) -> Phase {
        let times = boundaries(on: date, bySun: bySun, timeZone: timeZone)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let now = (parts.hour ?? 12) * 60 + (parts.minute ?? 0)
        if now < times[0] || now >= times[3] { return .night }
        if now < times[1] { return .morning }
        return now < times[2] ? .day : .sunset
    }

    /// Minutes since midnight when morning, day, sunset and night begin.
    public static func boundaries(on date: Date, bySun: Bool = true, timeZone: TimeZone = .current) -> [Int] {
        guard bySun, let sun = sun(on: date, timeZone: timeZone) else { return [5 * 60, 10 * 60, 18 * 60, 21 * 60] }
        return [sun.rise - 30, max(10 * 60, sun.rise + 90), sun.set - 60, sun.set + 45]
    }
}
