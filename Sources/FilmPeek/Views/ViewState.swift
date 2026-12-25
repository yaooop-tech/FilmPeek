import SwiftUI

// Use the SwiftUI property wrapper explicitly. Some standalone Command Line
// Tools SDKs also declare an @State macro without shipping its compiler plugin.
typealias ViewState<Value> = SwiftUI.State<Value>
