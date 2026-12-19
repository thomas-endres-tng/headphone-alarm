import Foundation

/// Alarm loudness independent of the current device volume (alarm-volume design D1).
public enum AlarmVolume {
    public static let range: ClosedRange<Double> = 0.05...1
    public static let `default` = 1.0
    /// Digital amplification limit (+12 dB) before the tone distorts.
    public static let maxBoost = 4.0

    /// How to reach the target: optionally raise the system volume, then apply `gain` to our tone.
    public struct Plan: Equatable, Sendable {
        /// Raise the device volume to this before playing (nil: leave it alone).
        public var systemVolume: Double?
        public var gain: Double
    }

    public static func clamped(_ volume: Double) -> Double {
        min(max(volume, range.lowerBound), range.upperBound)
    }

    /// Device at least as loud as the target → scale our tone down. Quieter → raise the device
    /// volume to the target and play unscaled.
    public static func plan(target: Double, deviceVolume: Double) -> Plan {
        let target = clamped(target)
        guard deviceVolume + 0.005 < target else {
            return Plan(systemVolume: nil, gain: min(1, target / max(deviceVolume, 0.01)))
        }
        return Plan(systemVolume: target, gain: 1)
    }

    /// Without touching the device volume (raising failed, or previews): scale, boosting ≤ 4×.
    public static func boostGain(target: Double, deviceVolume: Double) -> Double {
        min(maxBoost, clamped(target) / max(deviceVolume, 0.01))
    }
}
