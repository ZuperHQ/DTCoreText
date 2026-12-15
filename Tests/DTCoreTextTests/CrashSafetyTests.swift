import Testing
import Foundation
import CoreText
@testable import DTCoreText

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Zuper fork: hostile or unusual HTML must never crash parsing, layout or writing.
///
/// Two production crashes came from force unwraps in the Swift rewrite where 1.6.28 was safe:
/// - `CoreTextLayoutFrame.isLineFirst(inParagraph:)` ran `Unicode.Scalar(prevChar)!` on the UTF-16 unit before
///   a line. When a line starts right after an emoji outside the basic plane, that unit is a low surrogate and
///   `Unicode.Scalar(_:)` returns nil (Sentry ZUPER-IOS-HSB).
/// - `_buildLinesWithTypesetter` force-cast a missing paragraph style (Sentry ZUPER-IOS-HQ1).
///
/// A trap crashes the test process, which is the failure these tests exist to catch.
@Suite("Crash safety", .serialized)
struct CrashSafetyTests {

	/// Phone widths a note can get, narrow split view to Pro Max.
	private static let widths: [CGFloat] = Array(stride(from: 200, through: 440, by: 1))

	// MARK: - Emoji before a line break (ZUPER-IOS-HSB)

	@Test("A line that starts right after an emoji lays out", arguments: [
		"<p>Roof👍Done</p>",
		"<p>👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍</p>",
		"<p>Shingles replaced😀Gutters cleaned🏠Customer signed👍Paid in full✅Next visit in spring🌸</p>",
		"<div>Done👍<br>Next👍</div>",
		"👍",
		"<p>👍</p><p>👍</p>",
		"<p>👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦</p>",
		"<p dir='rtl'>שלום👍שלום👍שלום👍שלום👍שלום👍שלום👍שלום👍שלום👍</p>",
		"<ul><li>👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍</li></ul>",
	])
	func emojiBeforeLineBreak(html: String) throws {
		let attributed = try #require(TestHelpers.attributedString(fromHTML: html))
		for width in Self.widths {
			_ = Self.layOut(attributed, width: width)
		}
	}

	@Test("isLineFirst never traps and still finds paragraph starts")
	func isLineFirstWithSurrogates() throws {
		let attributed = try #require(TestHelpers.attributedString(fromHTML:
			"<p>👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍👍</p><p>Second paragraph</p>"))
		let frame = try #require(Self.layOut(attributed, width: 200))
		let lines = try #require(frame.lines as? [CoreTextLayoutLine])
		#expect(lines.count > 2, "the emoji run must wrap for this test to mean anything")

		let firsts = lines.map { frame.isLineFirst(inParagraph: $0) }
		#expect(firsts.first == true)
		let second = try #require(lines.firstIndex {
			(attributed.string as NSString).substring(with: $0.stringRange()).hasPrefix("Second")
		})
		#expect(firsts[second] == true, "a line after a newline starts a paragraph")
		// Lines that start after an emoji are wrapped lines, not paragraph starts.
		#expect(firsts[1..<second].allSatisfy { !$0 })
	}

	// MARK: - Missing paragraph style (ZUPER-IOS-HQ1)

	@Test("A run without a paragraph style lays out")
	func missingParagraphStyle() throws {
		let plain = NSMutableAttributedString(string: "No paragraph style here, long enough to wrap onto more lines 👍👍👍\nSecond")
		for width in Self.widths {
			_ = Self.layOut(plain, width: width)
		}
	}

	// MARK: - Fuzz

	/// Building blocks web notes, HubSpot, Outlook/Word pastes and the web editor produce, plus hostile values.
	private static let fragments: [String] = [
		"<br>", "<br />", " ", "&nbsp;", "\n", "\u{2028}", "\t", "",
		"Text", "a long word Pneumonoultramicroscopicsilicovolcanoconiosis",
		"👍", "😀", "🏠", "✅", "👨‍👩‍👧‍👦", "🇺🇸", "e\u{0301}", "\u{200B}", "\u{FEFF}",
		"שלום", "مرحبا", "日本語", "한국어",
		"<p>", "</p>", "<p></p>", "<div>", "</div>", "<div></div>", "<span>", "</span>",
		"<b>", "</b>", "<i>", "</i>", "<u>", "</u>", "<s>", "</s>", "<sub>", "</sub>", "<sup>", "</sup>",
		"<ul>", "</ul>", "<ol>", "</ol>", "<li>", "</li>", "<ol start='-5'>", "<ol start='99999999999'>",
		"<ul data-type='taskList'><li data-checked='true'>", "<blockquote>", "</blockquote>",
		"<pre>", "</pre>", "<code>", "</code>", "<h1>", "</h1>", "<h6>", "</h6>", "<hr>",
		"<table>", "</table>", "<tr>", "</tr>", "<td>", "</td>", "<td colspan='0' rowspan='-1'>", "<th>",
		"<a href='https://example.com'>", "<a href=''>", "<a>", "</a>",
		"<img src='https://example.invalid/a.jpg'>", "<img>", "<img width='-1' height='NaN'>",
		"<p dir='rtl'>", "<p dir='ltr'>", "<font size='0' color='#'>", "</font>",
		"<p style='font-size: ;'>", "<p style='line-height: -1'>", "<p style='font-size: 1e999px'>",
		"<p style='text-indent: -9999px'>", "<span style='color: rgb('>", "<span style='color: #zzzzzz'>",
		"<p style='margin: NaNpx'>", "<div style='padding-left: 100000px'>", "<p style='letter-spacing: -50px'>",
		"<style>p { font-size: ", "<style>/* unterminated", "</style>",
		"&#xD83D;", "&#0;", "&#99999999;", "&#;", "&amp;", "&bogus;", "&#x1F44D;",
		"<!-- comment", "-->", "<", ">", "</", "<p<p>", "<<>>",
	]

	@Test("Random HTML never crashes parsing, layout or writing")
	func fuzz() {
		var rng = SeededGenerator(seed: 5157)
		for iteration in 0..<400 {
			let count = Int.random(in: 1...40, using: &rng)
			let html = (0..<count).map { _ in Self.fragments.randomElement(using: &rng)! }.joined()
			// The seed is fixed, so a crash replays at the same iteration; the comment shows which document.
			guard let attributed = TestHelpers.attributedString(fromHTML: html), attributed.length > 0 else { continue }
			for width in [1, 20, 200, 320, 393, 440] as [CGFloat] {
				_ = Self.layOut(attributed, width: width)
			}
			_ = attributed.htmlString()
			_ = attributed.plainTextString
			_ = html.addingHTMLEntities()
			_ = iteration
		}
	}

	@Test("Odd frame sizes never crash", arguments: [CGFloat.zero, 0.5, 1, -10, .greatestFiniteMagnitude, .infinity, .nan])
	func oddWidths(width: CGFloat) throws {
		let attributed = try #require(TestHelpers.attributedString(fromHTML: "<p>Roof👍Done</p><ul><li>One</li></ul>"))
		_ = Self.layOut(attributed, width: width)
	}

	// MARK: - Tables at the grid limits (2.1.0-zuper.2 / zuper.3)

	@Test("A table with a clamped colspan stays a table", arguments: [
		// zuper.1 showed these as plain text ("A / B / C D") because start + span passed 1000
		"<table><tr><td>A</td><td colspan=\"5000\">B</td></tr><tr><td>C</td><td>D</td></tr></table>",
		"<table><tr><td colspan=\"0\" rowspan=\"-1\">A</td><td colspan=\"5000\">B</td></tr><tr><td>C</td><td>D</td></tr></table>",
		// the last cell starts at column 99 001 and would end at 100 001, past the 100 000-column
		// limit; the builder shrinks its span to 999 instead of the table turning into text
		"<table><tr><td>A</td>" + String(repeating: "<td colspan=\"1000\">x</td>", count: 100) + "</tr></table>",
	])
	func clampedColspanStaysTable(html: String) throws {
		let attributed = try #require(TestHelpers.attributedString(fromHTML: html))
		let frame = try #require(Self.layOut(attributed, width: 393))
		#expect(frame._dtTableFrameCount == 1, "the table must lay out as a grid, not as plain text")
	}

	@Test("Collapsed borders still collapse with a huge rowspan")
	func collapsedBordersWithHugeRowspan() throws {
		// zuper.1 skipped collapsing above 65534 × 4 grid entries, so every inner line drew twice
		let cell = "style=\"border: 1px solid black\""
		let html = "<table style=\"border-collapse: collapse\"><tr><td rowspan=\"65534\" \(cell)>A</td>"
			+ "<td \(cell)>B</td><td \(cell)>C</td><td \(cell)>D</td></tr>"
			+ "<tr><td \(cell)>E</td><td \(cell)>F</td><td \(cell)>G</td></tr></table>"
		let attributed = try #require(TestHelpers.attributedString(fromHTML: html))
		let frame = try #require(Self.layOut(attributed, width: 393))
		#expect(frame._dtTableFrameCount == 1)
		#expect(frame._dtSuppressedBorderBlockCount > 0, "shared inner borders must be drawn once")
	}

	@Test("A normal collapsed-border table collapses as before")
	func collapsedBordersNormalTable() throws {
		let cell = "style=\"border: 1px solid black\""
		let row = "<tr>" + String(repeating: "<td \(cell)>x</td>", count: 3) + "</tr>"
		let html = "<table style=\"border-collapse: collapse\">" + String(repeating: row, count: 3) + "</table>"
		let attributed = try #require(TestHelpers.attributedString(fromHTML: html))
		let frame = try #require(Self.layOut(attributed, width: 393))
		#expect(frame._dtTableFrameCount == 1)
		// equal widths keep the left / top border, so every cell right of or below another
		// (8 of the 9) loses at least one edge
		#expect(frame._dtSuppressedBorderBlockCount >= 8)
	}

	// MARK: - Helpers

	/// Lays out the whole string at `width` with unknown height, the way a self-sizing text view asks.
	@discardableResult
	private static func layOut(_ attributed: NSAttributedString, width: CGFloat) -> CoreTextLayoutFrame? {
		guard let layouter = CoreTextLayouter(attributedString: attributed) else { return nil }
		let rect = CGRect(x: 0, y: 0, width: width, height: CGFloat(CGFLOAT_HEIGHT_UNKNOWN))
		let frame = layouter.layoutFrame(with: rect, range: NSRange(location: 0, length: attributed.length))
		_ = frame?.frame
		_ = frame?.lines
		return frame
	}
}

/// SplitMix64: a fixed seed gives the same documents on every run.
private struct SeededGenerator: RandomNumberGenerator {
	private var state: UInt64
	init(seed: UInt64) { state = seed }
	mutating func next() -> UInt64 {
		state &+= 0x9E37_79B9_7F4A_7C15
		var z = state
		z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
		z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
		return z ^ (z >> 31)
	}
}
