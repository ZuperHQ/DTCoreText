import Foundation

private let romanNumerals = ["M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"]
private let romanValues: [Int] = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]

extension NSNumber {

  /// Returns the Roman numeral representation of the receiver's integer value.
  @objc public func romanNumeral() -> String {
    var n = self.intValue
    var result = ""

    // An untrusted <ol start="..."> can be huge; the loop below would emit n/1000 "M"s
    // (hang / out of memory). Above the cap, fall back to the decimal number.
    if n > 100_000 {
      return "\(n)"
    }

    for i in 0..<romanValues.count {
      while n >= romanValues[i] {
        n -= romanValues[i]
        result += romanNumerals[i]
      }
    }

    return result
  }
}
