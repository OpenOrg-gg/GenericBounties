const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("RewardMultiplier", function () {
  let rewardMultiplier;
  const WAD = BigInt("1000000000000000000"); // 1e18
  const ONE_X = WAD;
  const ONE_POINT_ONE_X = BigInt("1100000000000000000"); // 1.1e18
  
  before(async function () {
    const RewardMultiplier = await ethers.getContractFactory("RewardMultiplier");
    rewardMultiplier = await RewardMultiplier.deploy();
    await rewardMultiplier.waitForDeployment();
  });

  describe("Constants", function () {
    it("should have correct WAD constant", async function () {
      expect(await rewardMultiplier.WAD()).to.equal(WAD);
    });

    it("should have correct ONE_X constant", async function () {
      expect(await rewardMultiplier.ONE_X()).to.equal(ONE_X);
    });

    it("should have correct ONE_POINT_ONE_X constant", async function () {
      expect(await rewardMultiplier.ONE_POINT_ONE_X()).to.equal(ONE_POINT_ONE_X);
    });

    it("should have correct MIN_THRESHOLD (250)", async function () {
      expect(await rewardMultiplier.MIN_THRESHOLD()).to.equal(250);
    });

    it("should have correct BASE_THRESHOLD (400)", async function () {
      expect(await rewardMultiplier.BASE_THRESHOLD()).to.equal(400);
    });

    it("should have correct BONUS_THRESHOLD (500)", async function () {
      expect(await rewardMultiplier.BONUS_THRESHOLD()).to.equal(500);
    });
  });

  describe("calculateRewardMultiplier - Boundary Cases", function () {
    it("should return 0 for safety margin = 0", async function () {
      expect(await rewardMultiplier.calculateRewardMultiplier(0)).to.equal(0n);
    });

    it("should return 0 for safety margin = 100", async function () {
      expect(await rewardMultiplier.calculateRewardMultiplier(100)).to.equal(0n);
    });

    it("should return 0 for safety margin = 250 (exact threshold)", async function () {
      expect(await rewardMultiplier.calculateRewardMultiplier(250)).to.equal(0n);
    });

    it("should return 1x for safety margin = 400", async function () {
      expect(await rewardMultiplier.calculateRewardMultiplier(400)).to.equal(ONE_X);
    });

    it("should return 1.1x for safety margin = 500", async function () {
      expect(await rewardMultiplier.calculateRewardMultiplier(500)).to.equal(ONE_POINT_ONE_X);
    });
  });

  describe("calculateRewardMultiplier - Growth Tier (250 < x <= 400)", function () {
    it("should return ~0.00667x for safety margin = 251", async function () {
      const expected = WAD / 150n;
      expect(await rewardMultiplier.calculateRewardMultiplier(251)).to.equal(expected);
    });

    it("should return 0.5x for safety margin = 325", async function () {
      const expected = WAD / 2n;
      expect(await rewardMultiplier.calculateRewardMultiplier(325)).to.equal(expected);
    });

    it("should return ~0.67x for safety margin = 350", async function () {
      const expected = (WAD * 100n) / 150n;
      expect(await rewardMultiplier.calculateRewardMultiplier(350)).to.equal(expected);
    });
  });

  describe("calculateRewardMultiplier - Bonus Tier (x > 400)", function () {
    it("should return slightly above 1x for safety margin = 401", async function () {
      // 1 + 1/1000 = 1.001
      const expected = ONE_X + BigInt("1000000000000000"); // 1e15
      expect(await rewardMultiplier.calculateRewardMultiplier(401)).to.equal(expected);
    });

    it("should return 1.05x for safety margin = 450", async function () {
      // 1 + 50/1000 = 1.05
      const expected = (WAD * 105n) / 100n;
      expect(await rewardMultiplier.calculateRewardMultiplier(450)).to.equal(expected);
    });

    it("should return > 1.1x for safety margin = 600", async function () {
      // 1 + 200/1000 = 1.2
      const result = await rewardMultiplier.calculateRewardMultiplier(600);
      expect(result).to.be.gt(ONE_POINT_ONE_X);
    });
  });

  describe("calculateRewardMultiplier - Non-linear Behavior", function () {
    it("should grow faster in growth tier than bonus tier", async function () {
      // Growth tier: 50 units from 300 to 350, growth = 50/150 = 0.333x
      const growthTierStart = await rewardMultiplier.calculateRewardMultiplier(300);
      const growthTierEnd = await rewardMultiplier.calculateRewardMultiplier(350);
      const growthDelta = growthTierEnd - growthTierStart;
      
      // Bonus tier: 50 units from 450 to 500, growth = 50/1000 = 0.05x
      const bonusTierStart = await rewardMultiplier.calculateRewardMultiplier(450);
      const bonusTierEnd = await rewardMultiplier.calculateRewardMultiplier(500);
      const bonusDelta = bonusTierEnd - bonusTierStart;
      
      // Growth tier should have ~6.67x more growth per unit (0.00667 vs 0.001)
      expect(growthDelta).to.be.gt(bonusDelta);
    });

    it("should demonstrate skewed curve toward higher numbers", async function () {
      const at300 = await rewardMultiplier.calculateRewardMultiplier(300);
      const at450 = await rewardMultiplier.calculateRewardMultiplier(450);
      
      expect(at300).to.be.lt(ONE_X);
      expect(at450).to.be.gt(ONE_X);
      expect(at450).to.be.lt(ONE_POINT_ONE_X);
    });
  });

  describe("calculateReward - Integration Tests", function () {
    it("should calculate correct reward for base amount = 1e18 and safety margin = 400", async function () {
      const baseReward = BigInt("1000000000000000000");
      const safetyMargin = 400;
      const expected = baseReward;
      
      expect(await rewardMultiplier.calculateReward(baseReward, safetyMargin)).to.equal(expected);
    });

    it("should calculate correct reward for base amount = 1e18 and safety margin = 500", async function () {
      const baseReward = BigInt("1000000000000000000");
      const safetyMargin = 500;
      const expected = (baseReward * 11n) / 10n;
      
      expect(await rewardMultiplier.calculateReward(baseReward, safetyMargin)).to.equal(expected);
    });

    it("should calculate correct reward for base amount = 1e18 and safety margin = 250", async function () {
      const baseReward = BigInt("1000000000000000000");
      const safetyMargin = 250;
      const expected = 0n;
      
      expect(await rewardMultiplier.calculateReward(baseReward, safetyMargin)).to.equal(expected);
    });

    it("should calculate correct reward for large amounts", async function () {
      const baseReward = BigInt("1000000000000000000000000");
      const safetyMargin = 500;
      const expected = (baseReward * 11n) / 10n;
      
      expect(await rewardMultiplier.calculateReward(baseReward, safetyMargin)).to.equal(expected);
    });
  });

  describe("Safe Math and Overflow Protection", function () {
    it("should handle very large safety margin (10000) correctly", async function () {
      // 1 + 9600/1000 = 10.6x
      const result = await rewardMultiplier.calculateRewardMultiplier(10000);
      expect(result).to.be.gt(WAD * 10n);
    });

    it("should handle zero base reward correctly", async function () {
      const baseReward = 0n;
      const safetyMargin = 400;
      
      expect(await rewardMultiplier.calculateReward(baseReward, safetyMargin)).to.equal(0n);
    });

    it("should handle zero safety margin correctly", async function () {
      const baseReward = BigInt("1000000000000000000");
      const safetyMargin = 0;
      
      expect(await rewardMultiplier.calculateReward(baseReward, safetyMargin)).to.equal(0n);
    });
  });

  describe("Rounding and Precision", function () {
    it("should handle rounding correctly for odd divisions", async function () {
      const result = await rewardMultiplier.calculateRewardMultiplier(251);
      const expected = WAD / 150n;
      expect(result).to.equal(expected);
    });

    it("should maintain precision across multiple calculations", async function () {
      const baseReward = BigInt("1000000000000000000");
      const reward500 = await rewardMultiplier.calculateReward(baseReward, 500);
      const expected = (baseReward * 11n) / 10n;
      expect(reward500).to.equal(expected);
    });
  });

  describe("getMultiplierInfo", function () {
    it("should return correct info for safety margin <= 250", async function () {
      const [multiplier, description] = await rewardMultiplier.getMultiplierInfo(200);
      expect(multiplier).to.equal(0n);
      expect(description).to.equal("No reward (safety margin too low)");
    });

    it("should return correct info for safety margin in growth tier", async function () {
      const [multiplier, description] = await rewardMultiplier.getMultiplierInfo(300);
      expect(multiplier).to.be.gt(0n);
      expect(multiplier).to.be.lt(ONE_X);
      expect(description).to.equal("Growth tier: linear from 0x to 1x");
    });

    it("should return correct info for safety margin in bonus tier", async function () {
      const [multiplier, description] = await rewardMultiplier.getMultiplierInfo(450);
      expect(multiplier).to.be.gt(ONE_X);
      expect(multiplier).to.be.lt(ONE_POINT_ONE_X);
      expect(description).to.equal("Bonus tier: linear from 1x to 1.1x");
    });

    it("should return correct info for safety margin > 500", async function () {
      const [multiplier, description] = await rewardMultiplier.getMultiplierInfo(600);
      expect(multiplier).to.be.gt(ONE_POINT_ONE_X);
      expect(description).to.equal("Super bonus tier: above 1.1x");
    });
  });

  describe("Edge Cases", function () {
    it("should handle safety margin = 251 (just above minimum)", async function () {
      const result = await rewardMultiplier.calculateRewardMultiplier(251);
      expect(result).to.be.gt(0n);
      expect(result).to.be.lt((WAD * 10n) / 100n);
    });

    it("should handle safety margin = 399 (just below base)", async function () {
      const result = await rewardMultiplier.calculateRewardMultiplier(399);
      const expected = (WAD * 149n) / 150n;
      expect(result).to.equal(expected);
    });

    it("should handle safety margin = 401 (just above base)", async function () {
      const result = await rewardMultiplier.calculateRewardMultiplier(401);
      expect(result).to.be.gt(ONE_X);
      expect(result).to.be.lt((WAD * 101n) / 100n);
    });

    it("should handle safety margin = 499 (just below bonus)", async function () {
      const result = await rewardMultiplier.calculateRewardMultiplier(499);
      // 1 + 99/1000 = 1.099
      expect(result).to.be.gt(ONE_X);
      expect(result).to.be.lt(ONE_POINT_ONE_X);
    });

    it("should handle safety margin = 501 (just above bonus)", async function () {
      const result = await rewardMultiplier.calculateRewardMultiplier(501);
      // 1 + 101/1000 = 1.101
      expect(result).to.be.gt(ONE_POINT_ONE_X);
    });
  });
});