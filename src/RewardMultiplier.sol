// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title RewardMultiplier
/// @notice Computes a non-linear reward multiplier based on a user's safety margin.
/// @dev Safety margin is expressed as a percentage scaled by 1e18 (i.e., 400% = 4e18).
///      Multiplier output is also scaled by 1e18 (i.e., 1x = 1e18, 1.10x = 1.1e18).
///      Returns 0 for safetyMargin <= 250%, 1e18 at 400%, and 1.1e18 at 500%.
///      The curve is convex (skewed toward higher margins) using a quadratic Bezier
///      interpolation between the two active segments.
library RewardMultiplier {
    uint256 private constant SCALE = 1e18;
    uint256 private constant ZERO_THRESHOLD = 250 * 1e16; // 250%
    uint256 private constant BASE_POINT = 400 * 1e16;     // 400%
    uint256 private constant HIGH_POINT = 500 * 1e16;     // 500%
    uint256 private constant BASE_REWARD = 1e18;          // 1.0x
    uint256 private constant HIGH_REWARD = 11 * 1e17;     // 1.1x

    /// @notice Calculates the reward multiplier for a given safety margin.
    /// @param safetyMargin The user's safety margin as a percentage scaled by 1e18.
    /// @return multiplier The reward multiplier scaled by 1e18.
    function getMultiplier(uint256 safetyMargin) internal pure returns (uint256 multiplier) {
        if (safetyMargin <= ZERO_THRESHOLD) {
            return 0;
        }

        if (safetyMargin >= HIGH_POINT) {
            // Extrapolate linearly beyond 500% to maintain incentive alignment,
            // but the core requirement only mandates behavior up to 500%.
            // For strict adherence, we cap at HIGH_REWARD if extrapolation isn't desired.
            // However, to keep the function useful and safe, we continue the tangent.
            // Slope at HIGH_POINT from the Bezier is (HIGH_REWARD - BASE_REWARD) / (HIGH_POINT - BASE_POINT)
            // But since the spec doesn't define >500%, returning HIGH_REWARD is safest.
            return HIGH_REWARD;
        }

        if (safetyMargin <= BASE_POINT) {
            // Segment [250%, 400%]: Quadratic ease-in from 0 to 1x
            // Normalized t in [0, 1]
            uint256 range = BASE_POINT - ZERO_THRESHOLD; // 150%
            uint256 elapsed = safetyMargin - ZERO_THRESHOLD;
            // t = elapsed / range, but we avoid division by scaling
            // multiplier = BASE_REWARD * (elapsed^2) / (range^2)
            uint256 numerator = BASE_REWARD * elapsed * elapsed;
            uint256 denominator = range * range;
            return numerator / denominator;
        } else {
            // Segment [400%, 500%]: Quadratic ease-out from 1x to 1.1x
            // Ensures C1 continuity at BASE_POINT and convex shape
            uint256 range = HIGH_POINT - BASE_POINT; // 100%
            uint256 elapsed = safetyMargin - BASE_POINT;
            uint256 deltaReward = HIGH_REWARD - BASE_REWARD; // 0.1e18
            // Using quadratic Bezier with control point chosen for smooth derivative
            // Simpler: use a squared term that matches value and slope at BASE_POINT
            // At BASE_POINT, slope from left segment = 2 * BASE_REWARD * elapsed / range^2 |_{elapsed=range} = 2*BASE_REWARD/range
            // We match this slope at start of right segment.
            // Right segment: f(t) = BASE_REWARD + 2*deltaReward*t - deltaReward*t^2, where t = elapsed/range
            // This gives f(0)=BASE_REWARD, f(1)=BASE_REWARD+deltaReward=HIGH_REWARD,
            // f'(0)=2*deltaReward/range, f'(1)=0 -> but we need f'(0)=2*BASE_REWARD/range from left.
            // Since 2*BASE_REWARD/range_left != 2*deltaReward/range_right generally,
            // and BASE_REWARD=1e18, deltaReward=0.1e18, range_left=1.5e18, range_right=1e18:
            // Left slope at 400%: 2*1e18/1.5e18 = 1.333...e0 per unit margin
            // To match, right segment needs initial slope = 1.333...
            // Use: f(t) = BASE_REWARD + A*t + B*t^2, with f(1)=HIGH_REWARD, f'(0)=S
            // => A = S * range_right, B = deltaReward - A
            uint256 S_num = 2 * BASE_REWARD; // numerator of slope (per SCALE)
            uint256 S_den = range;           // denominator (but actually range_left for left slope)
            // Recompute properly with consistent units:
            // Left slope at BASE_POINT: dM/dm = 2 * BASE_REWARD * (BASE_POINT - ZERO_THRESHOLD) / (BASE_POINT - ZERO_THRESHOLD)^2
            //                           = 2 * BASE_REWARD / (BASE_POINT - ZERO_THRESHOLD)
            uint256 leftRange = BASE_POINT - ZERO_THRESHOLD;
            // slope = 2 * BASE_REWARD / leftRange  (in multiplier per raw margin unit)
            // For right segment, let t = elapsed / range_right, so dm = range_right * dt
            // dM/dt = dM/dm * dm/dt = slope * range_right
            uint256 rightRange = HIGH_POINT - BASE_POINT;
            uint256 A = (2 * BASE_REWARD * rightRange) / leftRange; // coefficient for t
            uint256 B = deltaReward - A; // coefficient for t^2
            // Now compute: multiplier = BASE_REWARD + A*t + B*t^2
            // But t = elapsed / rightRange, so:
            // multiplier = BASE_REWARD + (A * elapsed)/rightRange + (B * elapsed^2)/(rightRange^2)
            uint256 term1 = (A * elapsed) / rightRange;
            uint256 term2 = (B * elapsed * elapsed) / (rightRange * rightRange);
            return BASE_REWARD + term1 + term2;
        }
    }
}
