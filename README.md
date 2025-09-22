# BTCTimelock

BTCTimelock is a cross-chain AMM liquidity pool with time-locked Bitcoin transactions built on the Stacks blockchain using Clarity smart contracts. This protocol enables users to create time-locked Bitcoin transactions while providing automated market maker functionality for decentralized trading.

## Features

- **Time-Locked Transactions**: Create Bitcoin transactions with customizable time locks (1-30 days)
- **AMM Liquidity Pool**: Automated market maker functionality for STX/BTC trading pairs
- **Cross-Chain Integration**: Bridge Bitcoin transactions with Stacks blockchain operations
- **Liquidity Provision**: Earn fees by providing liquidity to the AMM pool
- **Slippage Protection**: Built-in slippage protection for swaps and liquidity operations
- **LP Token System**: Fungible tokens representing liquidity provider positions

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Contract Version**: 1.0.0
- **Clarity Version**: 2
- **Epoch**: 2.5

### Key Parameters

- **Minimum Timelock Duration**: 1 day (144 blocks)
- **Maximum Timelock Duration**: 30 days (4,320 blocks)
- **AMM Fee**: 0.3% (3/1000)
- **Block Time**: ~10 minutes (Bitcoin block time)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Setup

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd BTCTimelock
   ```

2. **Navigate to contract directory**
   ```bash
   cd BTCTimelock_contract
   ```

3. **Install dependencies**
   ```bash
   npm install
   ```

4. **Run tests**
   ```bash
   npm test
   ```

5. **Check contract syntax**
   ```bash
   clarinet check
   ```

## Usage Examples

### Creating a Time-Locked Transaction

```clarity
;; Create a 7-day timelock for 1000 microSTX
(contract-call? .BTCTimelock create-timelock u1000 u1008 none)
```

### Adding Liquidity to AMM Pool

```clarity
;; Add 5000 microSTX and 2000 satoshis with minimum 100 LP tokens
(contract-call? .BTCTimelock add-liquidity u5000 u2000 u100)
```

### Swapping STX for BTC

```clarity
;; Swap 1000 microSTX for BTC with minimum 500 satoshis output
(contract-call? .BTCTimelock swap-stx-for-btc u1000 u500)
```

### Unlocking a Timelock

```clarity
;; Unlock timelock with ID 1 (after timelock period expires)
(contract-call? .BTCTimelock unlock-timelock u1)
```

## Contract Functions Documentation

### Public Functions

#### `create-timelock`
Creates a new time-locked transaction.

**Parameters:**
- `amount` (uint): Amount of STX to lock
- `duration` (uint): Lock duration in blocks
- `btc-txid` (optional buff 32): Associated Bitcoin transaction ID

**Returns:** Timelock ID

#### `unlock-timelock`
Unlocks a time-locked transaction after expiration.

**Parameters:**
- `timelock-id` (uint): ID of the timelock to unlock

**Returns:** Success response

#### `add-liquidity`
Adds liquidity to the AMM pool.

**Parameters:**
- `stx-amount` (uint): Amount of STX to add
- `btc-amount` (uint): Amount of BTC equivalent to add
- `min-lp-tokens` (uint): Minimum LP tokens to receive

**Returns:** Number of LP tokens minted

#### `remove-liquidity`
Removes liquidity from the AMM pool.

**Parameters:**
- `lp-tokens` (uint): Amount of LP tokens to burn
- `min-stx` (uint): Minimum STX to receive
- `min-btc` (uint): Minimum BTC to receive

**Returns:** Amounts of STX and BTC returned

#### `swap-stx-for-btc`
Swaps STX for BTC equivalent in the pool.

**Parameters:**
- `stx-amount` (uint): Amount of STX to swap
- `min-btc-out` (uint): Minimum BTC output

**Returns:** Amount of BTC received

#### `process-btc-transaction`
Processes a cross-chain Bitcoin transaction (owner only).

**Parameters:**
- `btc-txid` (buff 32): Bitcoin transaction ID
- `recipient` (principal): STX recipient address
- `amount` (uint): Transaction amount

**Returns:** Success response

### Read-Only Functions

#### `get-timelock`
Retrieves timelock information by ID.

#### `get-liquidity-position`
Gets liquidity position for a user.

#### `get-pool-info`
Returns current pool reserves and total liquidity.

#### `get-swap-output`
Calculates expected output for a swap.

#### `get-cross-chain-tx`
Gets cross-chain transaction status.

#### `can-unlock-timelock`
Checks if a timelock can be unlocked.

## Deployment Guide

### Local Development

1. **Start Clarinet console**
   ```bash
   clarinet console
   ```

2. **Deploy contract locally**
   ```clarity
   ::deploy_contracts
   ```

### Testnet Deployment

1. **Configure testnet settings**
   Edit `settings/Testnet.toml` with your configuration.

2. **Deploy to testnet**
   ```bash
   clarinet deployments generate --testnet
   clarinet deployments apply --testnet
   ```

### Mainnet Deployment

1. **Configure mainnet settings**
   Edit `settings/Mainnet.toml` with production configuration.

2. **Deploy to mainnet**
   ```bash
   clarinet deployments generate --mainnet
   clarinet deployments apply --mainnet
   ```

## Security Notes

### Important Considerations

1. **Timelock Security**: Once a timelock is created, funds cannot be accessed until the specified block height is reached.

2. **Owner Privileges**: The contract owner has exclusive rights to process cross-chain Bitcoin transactions.

3. **AMM Risks**:
   - Impermanent loss when providing liquidity
   - Slippage on large trades
   - Front-running potential

4. **Cross-Chain Risks**: Cross-chain operations require trust in the bridge mechanism and oracle data.

### Audit Status

This smart contract has not undergone a formal security audit. Use at your own risk, especially for large amounts.

### Best Practices

- Always use slippage protection parameters
- Verify timelock parameters before creation
- Monitor pool liquidity before large swaps
- Keep private keys secure for timelock operations

## Error Codes

- `u100`: Owner-only operation
- `u101`: Resource not found
- `u102`: Invalid amount
- `u103`: Timelock still active
- `u104`: Timelock expired
- `u105`: Insufficient balance
- `u106`: Insufficient liquidity
- `u107`: Slippage exceeded

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run the test suite
6. Submit a pull request

## License

This project is licensed under the ISC License.

## Support

For questions and support, please open an issue in the repository or contact the development team.

---

**Disclaimer**: This software is provided as-is without warranties. Users are responsible for understanding the risks associated with DeFi protocols and cross-chain transactions.