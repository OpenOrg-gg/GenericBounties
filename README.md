# GenericBounties

## Reward Multiplier Math Function

This repository implements a non-linear reward multiplier function for token distribution based on user safety margin.

### Mathematical Equation

The reward multiplier `f(x)` where `x` is the safety margin (in percentage):

```
f(x) = {
    0,                                    if x ≤ 250
    (x - 250) / 150,                      if 250 < x ≤ 400
    1 + (x - 400) / 1000,                 if x > 400
}
```

### Key Points

| Safety Margin | Reward Rate |
|---------------|-------------|
| ≤ 250%        | 0x          |
| 400%          | 1x          |
| 500%          | 1.10x       |

### Non-linear Properties

The function is designed to be **skewed toward higher numbers**:

1. **Growth Tier (250% - 400%)**: Linear growth with rate `1/150 ≈ 0.00667` per percentage point
2. **Bonus Tier (> 400%)**: Slower linear growth with rate `1/1000 = 0.001` per percentage point

This creates a curve where:
- Early growth (250-400%) is aggressive to encourage users to reach the base threshold
- After 400%, the growth slows down but continues, rewarding higher safety margins at a diminishing rate

### Derivation

For the growth tier (250 < x ≤ 400):
- At x = 250, f(250) = 0
- At x = 400, f(400) = 1
- Linear interpolation: f(x) = (x - 250) / (400 - 250) = (x - 250) / 150

For the bonus tier (x > 400):
- At x = 400, f(400) = 1
- At x = 500, f(500) = 1.1
- Linear interpolation: f(x) = 1 + (x - 400) × (1.1 - 1) / (500 - 400) = 1 + (x - 400) / 1000

### Solidity Implementation

The contract uses fixed-point arithmetic with 1e18 precision (WAD):

```solidity
function calculateRewardMultiplier(uint256 safetyMargin) public pure returns (uint256) {
    if (safetyMargin <= 250) {
        return 0;
    }
    if (safetyMargin <= 400) {
        return (safetyMargin - 250) * 1e18 / 150;
    }
    return 1e18 + (safetyMargin - 400) * 1e15;
}
```

### Installation

```bash
npm install
```

### Testing

```bash
npx hardhat test
```

### Test Coverage

- Boundary cases (250%, 400%, 500%)
- Growth tier calculations
- Bonus tier calculations
- Non-linear behavior verification
- Safe math and overflow protection
- Rounding and precision tests
- Edge cases

## License

MIT