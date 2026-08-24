// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title SafetyMarginReward
/// @notice Multiplier for cycle rewards based on safety margin.
/// @dev Margin is in basis points: 100% = 10_000. Multiplier is WAD: 1x = 1e18.
///      Equation:
///      m <= 25_000: R = 0
///      25_000 < m <= 40_000: R = ((m - 25_000) / 15_000)^2
///      40_000 < m < 50_000: R = 1 + 0.10 * ((m - 40_000) / 10_000)^2
///      m >= 50_000: R = 1.10
library SafetyMarginReward {
    uint256 internal constant WAD = 1e18;
    uint256 internal constant ZERO_MARGIN_BPS = 25_000;
    uint256 internal constant BASE_MARGIN_BPS = 40_000;
    uint256 internal constant MAX_MARGIN_BPS = 50_000;
    uint256 internal constant MAX_MULTIPLIER = 1_100_000_000_000_000_000;
    uint256 internal constant BONUS_MULTIPLIER = 100_000_000_000_000_000;

    function rewardMultiplier(uint256 marginBps) internal pure returns (uint256) {
        if (marginBps <= ZERO_MARGIN_BPS) {
            return 0;
        }

        if (marginBps <= BASE_MARGIN_BPS) {
            uint256 numerator = marginBps - ZERO_MARGIN_BPS;
            uint256 denominator = BASE_MARGIN_BPS - ZERO_MARGIN_BPS;
            return (numerator * numerator * WAD) / (denominator * denominator);
        }

        if (marginBps >= MAX_MARGIN_BPS) {
            return MAX_MULTIPLIER;
        }

        uint256 numerator = marginBps - BASE_MARGIN_BPS;
        uint256 denominator = MAX_MARGIN_BPS - BASE_MARGIN_BPS;
        return WAD + ((numerator * numerator * BONUS_MULTIPLIER) / (denominator * denominator));
    }

    function applyRewardMultiplier(uint256 reward, uint256 marginBps) internal pure returns (uint256) {
        uint256 multiplier = rewardMultiplier(marginBps);

        if (reward == 0 || multiplier == 0) {
            return 0;
        }

        require(reward <= type(uint256).max / multiplier);
        return (reward * multiplier) / WAD;
    }
}
