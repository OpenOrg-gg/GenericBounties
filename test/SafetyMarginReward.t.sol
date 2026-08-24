// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SafetyMarginReward} from "../src/SafetyMarginReward.sol";

contract SafetyMarginRewardTest {
    error UnexpectedSuccess();

    uint256 internal constant WAD = 1e18;
    uint256 internal constant MAX_MULTIPLIER = 1_100_000_000_000_000_000;

    function testZeroAtCriticalAndBelow() public pure {
        require(SafetyMarginReward.rewardMultiplier(0) == 0);
        require(SafetyMarginReward.rewardMultiplier(24_999) == 0);
        require(SafetyMarginReward.rewardMultiplier(25_000) == 0);
    }

    function testExactBountyPoints() public pure {
        require(SafetyMarginReward.rewardMultiplier(40_000) == WAD);
        require(SafetyMarginReward.rewardMultiplier(50_000) == MAX_MULTIPLIER);
        require(SafetyMarginReward.applyRewardMultiplier(1e18, 40_000) == 1e18);
        require(SafetyMarginReward.applyRewardMultiplier(1e18, 50_000) == 1_100_000_000_000_000_000);
        require(SafetyMarginReward.applyRewardMultiplier(1e18, 25_000) == 0);
    }

    function testNonlinearSkew() public pure {
        require(SafetyMarginReward.rewardMultiplier(32_500) == 250_000_000_000_000_000);
        require(SafetyMarginReward.rewardMultiplier(45_000) == 1_025_000_000_000_000_000);
        require(
            SafetyMarginReward.rewardMultiplier(39_000) - SafetyMarginReward.rewardMultiplier(38_000) >
            SafetyMarginReward.rewardMultiplier(26_000) - SafetyMarginReward.rewardMultiplier(25_000)
        );
    }

    function testTruncationRoundsDown() public pure {
        require(SafetyMarginReward.applyRewardMultiplier(1, 50_000) == 1);
        require(SafetyMarginReward.applyRewardMultiplier(9, 50_000) == 9);
        require(SafetyMarginReward.applyRewardMultiplier(3, 32_500) == 0);
        require(SafetyMarginReward.applyRewardMultiplier(4, 32_500) == 1);
    }

    function testOverflowRevertsSafely() public {
        try this.applyRewardMultiplierExternal(type(uint256).max, 50_000) {
            revert UnexpectedSuccess();
        } catch {}
    }

    function applyRewardMultiplierExternal(uint256 reward, uint256 marginBps) external pure returns (uint256) {
        return SafetyMarginReward.applyRewardMultiplier(reward, marginBps);
    }
}
