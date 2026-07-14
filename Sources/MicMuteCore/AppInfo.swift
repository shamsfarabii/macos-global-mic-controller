/// Shared app metadata used across the core library, app bundle, and tests.
public enum AppInfo {
    public static let bundleIdentifier = "io.github.micmute"
    public static let displayName = "MicMute"
    public static let version = "1.0.0" // keep in sync with VERSION
    public static let minMacOS = "13.0"

    /// Isolated UserDefaults suite for XCTest.
    public static let testSuiteName = "\(bundleIdentifier).tests"

    /// Isolated UserDefaults suite for the CLI test harness.
    public static let harnessSuiteName = "\(bundleIdentifier).harness"
}
