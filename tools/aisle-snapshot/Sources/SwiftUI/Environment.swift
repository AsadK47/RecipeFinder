@_exported import Foundation  // as Apple's SwiftUI does
@_exported import Observation

/// Linux has no `SwiftUI`: the environment types `ShoppingListManager.swift` declares its key with. Nothing reads them.
public protocol EnvironmentKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

public struct EnvironmentValues {
    public subscript<Key: EnvironmentKey>(key: Key.Type) -> Key.Value {
        get { Key.defaultValue }
        set {}
    }
}
