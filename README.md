# StackSafe

A decentralized savings vault that lets users lock STX tokens for a chosen period and earn yield boosted by DAO-governed reward multipliers on the Stacks blockchain.

## Overview

StackSafe is a Clarity smart contract that provides a secure, trustless savings mechanism for STX token holders. Users can create time-locked vaults with their STX tokens and earn rewards based on the lock duration and DAO-defined multipliers. The longer the lock period, the higher the reward multiplier applied to the base yield.

## Features

- **Time-Locked Vaults**: Lock STX tokens for periods ranging from 1 day to 1 year
- **Tiered Reward Multipliers**: Earn higher rewards for longer lock periods (1.0x to 2.0x)
- **Flexible Lock Periods**: Choose lock durations from 144 blocks (approximately 1 day) to 52,560 blocks (approximately 1 year)
- **Emergency Withdrawals**: Retrieve principal at any time by forfeiting rewards
- **DAO Governance**: Contract owner can adjust yield rates and multipliers to optimize returns
- **Multiple Vaults**: Each user can create up to 100 independent vaults
- **Transparent Rewards**: Preview potential rewards before lock period ends
- **Automatic Reward Calculation**: Rewards computed based on amount, lock period, and applicable multiplier

## Technical Specifications

### Blockchain Details

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 2
- **Epoch**: 2.5
- **Contract Name**: StackSafe

### Constants

- **Minimum Lock Period**: 144 blocks (approximately 1 day)
- **Maximum Lock Period**: 52,560 blocks (approximately 1 year)
- **Base Yield Rate**: 5% (500 basis points)
- **Maximum Vaults Per User**: 100

### Reward Multipliers

| Lock Period | Blocks | Multiplier | Effective APY |
|-------------|--------|------------|---------------|
| 1 week      | 1,008  | 1.0x       | 5%            |
| 1 month     | 4,320  | 1.25x      | 6.25%         |
| 6 months    | 26,280 | 1.5x       | 7.5%          |
| 1 year      | 52,560 | 2.0x       | 10%           |

### Error Codes

- `u100`: Owner-only operation
- `u101`: Insufficient balance
- `u102`: Vault not found
- `u103`: Vault still locked
- `u104`: Invalid amount (must be greater than 0)
- `u105`: Invalid lock period (outside min/max range)
- `u106`: Multiplier not found

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd StackSafe
```

2. Navigate to the contract directory:
```bash
cd StackSafe_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract setup:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Initialize the Contract

The contract owner must initialize the reward multipliers before users can create vaults:

```clarity
(contract-call? .StackSafe initialize-multipliers)
```

### Create a Vault

Lock 1000 STX for 30 days (approximately 4,320 blocks):

```clarity
(contract-call? .StackSafe create-vault u1000000000 u4320)
```

Note: STX amounts are in micro-STX (1 STX = 1,000,000 micro-STX)

### Check Vault Status

Query a specific vault by ID:

```clarity
(contract-call? .StackSafe get-vault u1)
```

### Preview Rewards

View expected rewards for a vault before withdrawal:

```clarity
(contract-call? .StackSafe preview-rewards u1)
```

### Check Withdrawal Eligibility

Determine if a vault can be withdrawn and blocks remaining:

```clarity
(contract-call? .StackSafe can-withdraw u1)
```

### Withdraw from Vault

Withdraw principal and rewards after lock period expires:

```clarity
(contract-call? .StackSafe withdraw-from-vault u1)
```

### Emergency Withdrawal

Withdraw principal only (forfeiting all rewards):

```clarity
(contract-call? .StackSafe emergency-withdraw u1)
```

### View User's Vaults

Get all vault IDs for a specific user:

```clarity
(contract-call? .StackSafe get-user-vaults 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### View Contract Statistics

Get overall contract metrics:

```clarity
(contract-call? .StackSafe get-contract-stats)
```

### Fund Contract Rewards Pool (Owner Only)

Add STX to the contract for paying rewards:

```clarity
(contract-call? .StackSafe fund-rewards u10000000000)
```

## Contract Functions Documentation

### Public Functions

#### `initialize-multipliers`
**Access**: Owner only
**Description**: Sets up the default reward multipliers for different lock periods. Must be called once during contract deployment.
**Returns**: `(response bool uint)`

#### `create-vault`
**Parameters**:
- `amount` (uint): Amount of STX to lock (in micro-STX)
- `lock-period` (uint): Number of blocks to lock funds

**Description**: Creates a new vault, transfers STX from user to contract, and assigns appropriate reward multiplier.
**Returns**: `(response uint uint)` - The vault ID on success

#### `withdraw-from-vault`
**Parameters**:
- `vault-id` (uint): ID of the vault to withdraw from

**Description**: Withdraws principal plus earned rewards after lock period expires. Only vault owner can call.
**Returns**: `(response {withdrawn: uint, principal: uint, rewards: uint} uint)`

#### `emergency-withdraw`
**Parameters**:
- `vault-id` (uint): ID of the vault to withdraw from

**Description**: Withdraws only the principal amount, forfeiting all rewards. Can be called at any time by vault owner.
**Returns**: `(response {withdrawn: uint, penalty: bool} uint)`

#### `update-multiplier`
**Access**: Owner only
**Parameters**:
- `multiplier-id` (uint): ID of the multiplier to update
- `min-lock-blocks` (uint): Minimum blocks required for this tier
- `multiplier` (uint): Multiplier value in basis points (100 = 1.0x)
- `active` (bool): Whether this multiplier is active

**Description**: Updates or creates a reward multiplier tier.
**Returns**: `(response bool uint)`

#### `update-base-yield-rate`
**Access**: Owner only
**Parameters**:
- `new-rate` (uint): New base yield rate in basis points (500 = 5%)

**Description**: Updates the base yield rate for all vaults.
**Returns**: `(response bool uint)`

#### `fund-rewards`
**Parameters**:
- `amount` (uint): Amount of STX to add to rewards pool

**Description**: Transfers STX to the contract to fund reward payouts.
**Returns**: `(response bool uint)`

### Read-Only Functions

#### `get-vault`
**Parameters**:
- `vault-id` (uint): Vault identifier

**Returns**: Optional vault data including owner, amount, lock periods, and claim status

#### `get-user-vaults`
**Parameters**:
- `user` (principal): User's principal address

**Returns**: Optional list of vault IDs owned by the user

#### `get-multiplier`
**Parameters**:
- `multiplier-id` (uint): Multiplier identifier

**Returns**: Optional multiplier data including min blocks, multiplier value, and active status

#### `get-contract-stats`
**Returns**: Contract statistics including total STX locked, next vault ID, base yield rate, and contract balance

#### `can-withdraw`
**Parameters**:
- `vault-id` (uint): Vault identifier

**Returns**: Boolean indicating if vault can be withdrawn and blocks remaining

#### `preview-rewards`
**Parameters**:
- `vault-id` (uint): Vault identifier

**Returns**: Projected rewards including principal, rewards, total payout, and applied multiplier

#### `get-current-block`
**Returns**: Current block height

## Deployment Guide

### Deploy to Testnet

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Initialize the contract:
```bash
clarinet deployments apply --testnet
```

4. Call `initialize-multipliers` function through the Stacks Explorer or CLI

### Deploy to Mainnet

1. Review and audit the contract code thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Ensure the deployment account has sufficient STX for:
   - Contract deployment fees
   - Initial reward pool funding

4. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

5. Initialize multipliers and fund the rewards pool

6. Verify contract deployment on Stacks Explorer

### Post-Deployment Steps

1. Call `initialize-multipliers` to set up reward tiers
2. Fund the contract with `fund-rewards` to ensure rewards can be paid
3. Test vault creation and withdrawal with small amounts
4. Monitor contract balance to ensure adequate reward funding
5. Set up monitoring for contract statistics and user activity

## Security Notes

### Audit Recommendations

- This contract has not undergone a professional security audit
- Conduct a thorough audit before mainnet deployment
- Test extensively on testnet with various scenarios

### Known Considerations

1. **Reward Funding**: Contract owner must ensure sufficient STX balance for reward payouts
2. **Lock Period Immutability**: Once created, vault lock periods cannot be modified
3. **Owner Privileges**: Contract owner can modify yield rates and multipliers, potentially affecting expected returns
4. **Maximum Vaults**: Each user is limited to 100 vaults due to list size constraints
5. **Block Time Assumptions**: Lock periods are measured in blocks, not precise time units
6. **No Compound Interest**: Rewards are calculated at withdrawal, not compounded during lock period

### Best Practices

- **Test Withdrawals**: Always verify lock period has ended before attempting withdrawal
- **Preview Rewards**: Use `preview-rewards` to verify expected payout before withdrawing
- **Emergency Use Only**: Use `emergency-withdraw` only when absolutely necessary as it forfeits all rewards
- **Verify Multipliers**: Check active multipliers before creating vaults
- **Monitor Contract Balance**: Ensure contract has sufficient funds to pay rewards
- **Small Test First**: Create a small vault first to test the process before locking large amounts

### Potential Risks

- **Smart Contract Risk**: Bugs or vulnerabilities in the contract code could lead to loss of funds
- **Governance Risk**: Contract owner has significant control over yield parameters
- **Liquidity Risk**: Funds are locked and cannot be accessed with rewards until lock period expires
- **Blockchain Risk**: Stacks network issues or reorganizations could affect vault operations
- **Reward Solvency**: Contract must maintain sufficient balance to pay all promised rewards

## Development

### Project Structure

```
StackSafe/
├── StackSafe_contract/
│   ├── contracts/
│   │   └── StackSafe.clar          # Main contract
│   ├── settings/
│   │   ├── Devnet.toml              # Devnet configuration
│   │   ├── Testnet.toml             # Testnet configuration
│   │   └── Mainnet.toml             # Mainnet configuration
│   ├── Clarinet.toml                # Project configuration
│   ├── package.json                 # Node dependencies
│   └── tsconfig.json                # TypeScript configuration
└── README.md                        # This file
```

### Testing

Run contract checks:
```bash
cd StackSafe_contract
clarinet check
```

Run tests (if test files exist):
```bash
clarinet test
```

Interactive console:
```bash
clarinet console
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Make your changes with clear commit messages
4. Test thoroughly on devnet and testnet
5. Submit a pull request with detailed description

## License

This project is provided as-is for educational and development purposes. Review and audit thoroughly before any production use.

## Support

For questions, issues, or contributions:
- Open an issue in the repository
- Review the Clarity documentation: https://docs.stacks.co/clarity
- Join the Stacks community: https://stacks.org/community

## Disclaimer

This smart contract is provided without warranty. Users should understand the risks of decentralized finance and smart contracts before using StackSafe. Always verify contract code and test with small amounts before committing significant funds.
