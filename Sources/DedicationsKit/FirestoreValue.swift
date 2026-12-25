/// One value as Firestore's REST API writes it, such as `{"stringValue": "he"}`. Encoding it
/// gives the plain JSON value, which ordinary `Decodable` types read.
indirect enum FirestoreValue: Decodable, Encodable, Sendable {
    case null
    case boolean(Bool)
    case integer(Int)
    case double(Double)
    case string(String)
    case array([FirestoreValue])
    case map([String: FirestoreValue])

    private enum Kind: String, CodingKey {
        case nullValue, booleanValue, integerValue, doubleValue, timestampValue, stringValue
        case arrayValue, mapValue
    }

    private struct ArrayBody: Decodable {
        let values: [FirestoreValue]?
    }

    private struct MapBody: Decodable {
        let fields: [String: FirestoreValue]?
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Kind.self)
        if let value = try container.decodeIfPresent(Bool.self, forKey: .booleanValue) {
            self = .boolean(value)
        } else if let text = try container.decodeIfPresent(String.self, forKey: .integerValue),
            let value = Int(text)
        {
            self = .integer(value)
        } else if let value = try container.decodeIfPresent(Double.self, forKey: .doubleValue) {
            self = .double(value)
        } else if let value = try container.decodeIfPresent(String.self, forKey: .stringValue) {
            self = .string(value)
        } else if let value = try container.decodeIfPresent(String.self, forKey: .timestampValue)
        {
            self = .string(value)
        } else if let body = try container.decodeIfPresent(ArrayBody.self, forKey: .arrayValue) {
            self = .array(body.values ?? [])
        } else if let body = try container.decodeIfPresent(MapBody.self, forKey: .mapValue) {
            self = .map(body.fields ?? [:])
        } else if container.contains(.nullValue) {
            self = .null
        } else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown value type"))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .boolean(let value): try container.encode(value)
        case .integer(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let values): try container.encode(values)
        case .map(let fields): try container.encode(fields)
        }
    }
}
