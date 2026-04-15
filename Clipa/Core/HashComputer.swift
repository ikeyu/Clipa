import Foundation
import CryptoKit

enum HashComputer {
    static func hash(text: String) -> String {
        hash(data: Data(text.utf8))
    }

    static func hash(data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
