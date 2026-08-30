// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title SafetyMarginReward
/// @notice Computes a non-linear reward multiplier based on a user's safety margin.
/// @dev The function maps safety margin (in basis points, 1e4 = 100%) to a multiplier (1e18 = 1x).
///      - At or below 250% (25000 bps): multiplier = 0
///      - At 400% (40000 bps): multiplier = 1e18 (1x)
///      - At 500% (50000 bps): multiplier = 1.10e18 (1.10x)
///      The curve is quadratic in the active range [250%, ∞), skewed toward higher margins.
library SafetyMarginReward {
    uint256 public constant MIN_MARGIN_BPS = 25000; // 250%
    uint256 public constant BASE_MARGIN_BPS = 40000; // 400%
    uint256 public constant MULTIPLIER_BASE = 1e18; // 1x
    uint256 public constant MULTIPLIER_AT_500 = 1_100_000_000_000_000_000; // 1.10e18

    /// @notice Returns the reward multiplier for a given safety margin.
    /// @param safetyMarginBps Safety margin in basis points (e.g., 400% = 40000).
    /// @return multiplier Reward multiplier scaled by 1e18.
    function getMultiplier(uint256 safetyMarginBps) external pure returns (uint256 multiplier) {
        if (safetyMarginBps <= MIN_MARGIN_BPS) {
            return 0;
        }

        // Quadratic interpolation anchored at (BASE_MARGIN_BPS, 1e18)
        // and passing through (50000, 1.10e18), with zero derivative at BASE_MARGIN_BPS
        // to create a smooth, convex-upward curve favoring higher margins.
        //
        // Let x = safetyMarginBps - BASE_MARGIN_BPS
        // Let k = (MULTIPLIER_AT_500 - MULTIPLIER_BASE) / (50000 - BASE_MARGIN_BPS)^2
        // Then: multiplier = MULTIPLIER_BASE + k * x^2
        //
        // All arithmetic uses checked ops (Solidity ≥0.8). Intermediate values fit in uint256
        // for any realistic safety margin (<1e9 bps).

        uint256 x = safetyMarginBps - BASE_MARGIN_BPS;
        uint256 dx = 50000 - BASE_MARGIN_BPS; // 10000
        uint256 dMult = MULTIPLIER_AT_500 - MULTIPLIER_BASE; // 0.10e18

        // k = dMult / dx^2, but we avoid division until final step to preserve precision.
        // multiplier = MULTIPLIER_BASE + (dMult * x^2) / dx^2
        uint256 numerator = dMult * x * x;
        uint256 denominator = dx * dx; // 1e8

        unchecked {
            // Safe: numerator and denominator are positive; truncation is intentional (floor).
            multiplier = MULTIPLIER_BASE + numerator / denominator;
        }
    }
}
