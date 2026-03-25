import Foundation

enum RelativeDateFormatter {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }()

    static func text(for date: Date) -> String {
        formatter.string(from: date)
    }
}
