import Foundation

extension JSONDecoder {
    /// Older rows carry Postgres-style times ("2026-09-10 20:55:59.8583+00"), newer ones ISO 8601.
    static let api: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let s = try decoder.singleValueContainer().decode(String.self)
            var t = s.replacingOccurrences(of: " ", with: "T")
            if t.hasSuffix("+00") { t += ":00" }
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = f.date(from: t) { return date }
            f.formatOptions = [.withInternetDateTime]
            if let date = f.date(from: t) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unreadable date \(s)"))
        }
        return d
    }()
}
