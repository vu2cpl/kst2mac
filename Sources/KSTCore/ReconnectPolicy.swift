import Foundation

/// How long to wait before each automatic reconnect after a dropped
/// session.
///
/// Starts quick, because most drops are a Wi-Fi blip or a router restart
/// and the operator wants to be back in the room. Doubles from there and
/// is capped, because ON4KST limits sessions per callsign and a client
/// hammering the login every few seconds while the old session is still
/// held on the server only collects refusals. It never gives up: an
/// unattended shack Mac should be back in the chat when the line returns,
/// however long that takes.
public enum ReconnectPolicy {
    public static let firstDelay: TimeInterval = 5
    public static let maxDelay: TimeInterval = 120

    /// Delay before attempt `attempt` (1-based).
    public static func delay(attempt: Int) -> TimeInterval {
        let n = max(1, attempt)
        guard n < 12 else { return maxDelay }   // 5·2^11 is already far past the cap
        return min(maxDelay, firstDelay * pow(2, Double(n - 1)))
    }
}
