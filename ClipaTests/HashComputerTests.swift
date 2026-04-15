import XCTest
@testable import Clipa

final class HashComputerTests: XCTestCase {
    func test_sameTextProducesSameHash() {
        let a = HashComputer.hash(text: "hello")
        let b = HashComputer.hash(text: "hello")
        XCTAssertEqual(a, b)
    }

    func test_differentTextProducesDifferentHash() {
        let a = HashComputer.hash(text: "hello")
        let b = HashComputer.hash(text: "world")
        XCTAssertNotEqual(a, b)
    }

    func test_sameDataProducesSameHash() {
        let data = Data([0x01, 0x02, 0x03])
        XCTAssertEqual(HashComputer.hash(data: data), HashComputer.hash(data: data))
    }

    func test_hashIsHexLowercase64Chars() {
        let hash = HashComputer.hash(text: "hello")
        XCTAssertEqual(hash.count, 64)
        XCTAssertEqual(hash, hash.lowercased())
    }
}
