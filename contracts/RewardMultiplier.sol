// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title RewardMultiplier
 * @author HuiNeng6
 * @notice This contract implements a non-linear reward multiplier function based on safety margin.
 * @dev The function uses a piecewise linear approach with two different slopes to achieve the desired non-linear behavior.
 *
 * Mathematical Function:
 * ----------------------
 * Let x = safety margin (in percentage, e.g., 400 for 400%)
 * 
 * f(x) = {
 *   0,                                    if x <= 250
 *   (x - 250) / 150,                      if 250 < x <= 400
 *   1 + (x - 400) / 1000,                 if x > 400
 * }
 * 
 * Key Points:
 * - f(250) = 0 (or below)
 * - f(400) = 1.0 (1x multiplier)
 * - f(500) = 1.1 (1.10x multiplier)
 * 
 * The function is non-linear:
 * - In range (250, 400]: growth rate is 1/150 ≈ 0.00667 per percentage point
 * - In range (400, ∞): growth rate is 1/1000 = 0.001 per percentage point
 * - This slower growth after 400 creates the "skewed toward higher numbers" behavior
 * 
 * Derivation:
 * -----------
 * For growth tier (250 < x <= 400):
 * - At x = 250, f(250) = 0
 * - At x = 400, f(400) = 1
 * - Linear interpolation: f(x) = (x - 250) / (400 - 250) = (x - 250) / 150
 * 
 * For bonus tier (x > 400):
 * - At x = 400, f(400) = 1
 * - At x = 500, f(500) = 1.1
 * - Linear interpolation: f(x) = 1 + (x - 400) * (1.1 - 1) / (500 - 400)
 *                          = 1 + (x - 400) * 0.1 / 100
 *                          = 1 + (x - 400) / 1000
 * 
 * Solidity Implementation:
 * - Uses 1e18 as the base for fixed-point arithmetic (WAD precision)
 * - All internal calculations maintain precision
 * - Safety margin input is in percentage (e.g., 400 for 400%)
 */
contract RewardMultiplier {
    // Constants for fixed-point arithmetic (1e18 precision)
    uint256 public constant WAD = 1e18;
    uint256 public constant ONE_X = 1e18;        // 1.0x multiplier
    uint256 public constant ONE_POINT_ONE_X = 11e17; // 1.1x multiplier
    
    // Safety margin thresholds
    uint256 public constant MIN_THRESHOLD = 250;  // Below this, reward is 0
    uint256 public constant BASE_THRESHOLD = 400; // At this, reward is 1x
    uint256 public constant BONUS_THRESHOLD = 500; // At this, reward is 1.1x
    
    /**
     * @notice Calculates the reward multiplier based on safety margin
     * @param safetyMargin The safety margin in percentage (e.g., 400 for 400%)
     * @return The multiplier in WAD precision (1e18 = 1x, 1.1e18 = 1.1x)
     * 
     * @dev The function uses piecewise linear interpolation:
     *      - For safetyMargin <= 250: returns 0
     *      - For 250 < safetyMargin <= 400: linear from 0 to 1x
     *      - For safetyMargin > 400: linear from 1x upward (slower growth rate)
     */
    function calculateRewardMultiplier(uint256 safetyMargin) public pure returns (uint256) {
        // Below or at 250%, no reward
        if (safetyMargin <= MIN_THRESHOLD) {
            return 0;
        }
        
        // Between 250% and 400%, linear growth from 0 to 1x
        // Formula: (safetyMargin - 250) / 150
        // In WAD: (safetyMargin - 250) * 1e18 / 150
        if (safetyMargin <= BASE_THRESHOLD) {
            return (safetyMargin - MIN_THRESHOLD) * WAD / 150;
        }
        
        // Above 400%, slower linear growth from 1x upward
        // Formula: 1 + (safetyMargin - 400) / 1000
        // In WAD: 1e18 + (safetyMargin - 400) * 1e18 / 1000
        // Simplified: 1e18 + (safetyMargin - 400) * 1e15
        return ONE_X + (safetyMargin - BASE_THRESHOLD) * 1e15;
    }
    
    /**
     * @notice Calculates the actual reward amount by applying the multiplier
     * @param baseReward The base reward amount (in token units, e.g., 1e18 for 1 token)
     * @param safetyMargin The safety margin in percentage
     * @return The final reward amount after applying the multiplier
     */
    function calculateReward(uint256 baseReward, uint256 safetyMargin) public pure returns (uint256) {
        uint256 multiplier = calculateRewardMultiplier(safetyMargin);
        // Multiply first, then divide to maintain precision
        return baseReward * multiplier / WAD;
    }
    
    /**
     * @notice Returns a human-readable description of the multiplier for a given safety margin
     * @param safetyMargin The safety margin in percentage
     * @return multiplierWAD The multiplier in WAD precision
     * @return description A string describing the tier
     */
    function getMultiplierInfo(uint256 safetyMargin) public pure returns (uint256 multiplierWAD, string memory description) {
        multiplierWAD = calculateRewardMultiplier(safetyMargin);
        
        if (safetyMargin <= MIN_THRESHOLD) {
            description = "No reward (safety margin too low)";
        } else if (safetyMargin <= BASE_THRESHOLD) {
            description = "Growth tier: linear from 0x to 1x";
        } else if (safetyMargin <= BONUS_THRESHOLD) {
            description = "Bonus tier: linear from 1x to 1.1x";
        } else {
            description = "Super bonus tier: above 1.1x";
        }
    }
}