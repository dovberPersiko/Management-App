import Foundation

/// A document in a response of Firestore's REST API.
struct FirestoreRESTDocument: Decodable {
    /// The full path, which ends with the document's identifier.
    let name: String
    let fields: [String: FirestoreValue]?

    var id: String {
        String(name.split(separator: "/").last ?? "")
    }

    /// Reads the fields as an ordinary `Decodable` type.
    func decode<Value: Decodable>(_ type: Value.Type) throws -> Value {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            let formats = [
                Date.ISO8601FormatStyle(includingFractionalSeconds: true),
                Date.ISO8601FormatStyle(),
            ]
            for format in formats {
                if let date = try? format.parse(text) {
                    return date
                }
            }
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unreadable date"))
        }
        return try decoder.decode(type, from: JSONEncoder().encode(fields ?? [:]))
    }
}
