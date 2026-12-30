import Foundation
import Testing
import TmbrCore

@Suite("DateFormat")
struct DateFormatTests {

    /// Noon in the current time zone, which is the one the formatter uses.
    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: 12)
        return try #require(Calendar(identifier: .gregorian).date(from: components))
    }

    @Test("shortDate is day, abbreviated month and year")
    func shortDate() throws {
        #expect(try date(2026, 12, 27).formatted(.shortDate) == "27 Dec 2026")
    }

    @Test("shortDate has no leading zero, and September is Sep")
    func shortDateSeptember() throws {
        #expect(try date(2026, 9, 5).formatted(.shortDate) == "5 Sep 2026")
    }
}
