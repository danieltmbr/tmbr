import Foundation
import Testing
import TmbrCore

@Suite("DateFormat")
struct DateFormatTests {

    /// The exact text depends on the current locale, so only locale-independent facts are checked.
    @Test("shortDate is shorter than publishDate and has no time")
    func shortDate() throws {
        let components = DateComponents(year: 2026, month: 9, day: 27, hour: 12)
        let date = try #require(Calendar(identifier: .gregorian).date(from: components))
        let short = date.formatted(.shortDate)

        #expect(!short.isEmpty)
        #expect(short.count < date.formatted(.publishDate).count)
        #expect(!short.contains(":"))
    }
}
