# 🏦 DeFi Credit Score System

A decentralized credit scoring and microloan platform built on Stacks blockchain using Clarity smart contracts.

## 🚀 Overview

This smart contract creates on-chain credit profiles based on:
- 📊 Wallet transaction history
- 🔒 Staking behavior and duration
- ⭐ Community reputation points
- 💳 Loan repayment history

Users can leverage their credit scores to access microloans with competitive interest rates.

## ✨ Features

### 📈 Credit Scoring
- **Dynamic scoring** based on multiple factors
- **Transaction activity** tracking
- **Staking rewards** for long-term commitment
- **Reputation system** with community validation

### 💰 Microloan System
- **Collateralized loans** with 50% collateral requirement
- **Risk-based interest rates** (5-8% based on credit score)
- **Flexible loan durations** (1 day to 6 months)
- **Automated default tracking**

### 🔐 Staking Mechanism
- **Token staking** for credit score improvement
- **Duration-based rewards** (1 day to 1 year)
- **Reputation bonuses** for completed stakes

## 🛠 Usage Instructions

### Setting Up Credit Profile

```clarity
;; Update transaction activity (called automatically during transfers)
(contract-call? .Defi-Credit-Score-System update-transaction-activity u1000000)

;; Stake tokens to improve credit score (amount in microSTX, duration in blocks)
(contract-call? .Defi-Credit-Score-System stake-tokens u50000000 u1440) ;; 50 STX for 10 days

;; Check your credit profile
(contract-call? .Defi-Credit-Score-System get-credit-profile tx-sender)
```

### Requesting Loans

```clarity
;; Check loan eligibility
(contract-call? .Defi-Credit-Score-System get-loan-eligibility tx-sender)

;; Request a loan (amount in microSTX, duration in blocks)
(contract-call? .Defi-Credit-Score-System request-loan u10000000 u1440) ;; 10 STX for 10 days

;; Repay loan with interest
(contract-call? .Defi-Credit-Score-System repay-loan u1 u10500000) ;; Loan ID 1, 10.5 STX
```

### Staking Operations

```clarity
;; Unstake tokens after duration expires
(contract-call? .Defi-Credit-Score-System unstake-tokens)

;; Check stake status
(contract-call? .Defi-Credit-Score-System get-user-stake tx-sender)
```

## 📋 Contract Functions

### 🔍 Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-credit-profile` | Retrieve user's complete credit profile |
| `get-user-stake` | Check user's current staking information |
| `get-loan` | Get loan details by ID |
| `calculate-credit-score` | Calculate current credit score |
| `get-loan-eligibility` | Check if user is eligible for loans |
| `calculate-interest-rate` | Get interest rate based on credit score |

### ✍️ Public Functions

| Function | Description |
|----------|-------------|
| `update-transaction-activity` | Record transaction volume |
| `stake-tokens` | Stake STX tokens for credit improvement |
| `unstake-tokens` | Withdraw staked tokens after duration |
| `request-loan` | Apply for a microloan |
| `repay-loan` | Repay loan with interest |
| `mark-default` | Mark loan as defaulted (owner only) |
| `add-reputation-points` | Award reputation points (owner only) |

## 📊 Credit Score Calculation

```
Base Score: 200 points
+ Transaction Count × 5
+ Total Volume ÷ 1,000,000
+ Staking Amount × 2
+ Reputation Points × 10
- Default Count × 50
```

### 🎯 Score Tiers & Interest Rates

| Credit Score | Interest Rate | Loan Eligibility |
|--------------|---------------|------------------|
| 800+ | 5.0% | ✅ Premium |
| 600-799 | 6.0% | ✅ Standard |
| 400-599 | 7.0% | ✅ Basic |
| 300-399 | 8.0% | ✅ Limited |
| <300 | ❌ | Not Eligible |

## 🔧 Technical Details

### Contract Constants
- **Minimum Credit Score**: 300 points
- **Maximum Loan Amount**: 100 STX
- **Base Interest Rate**: 5.0%
- **Collateral Ratio**: 50%

### Staking Parameters
- **Minimum Duration**: 1 day (144 blocks)
- **Maximum Duration**: 1 year (52,560 blocks)
- **Reputation Bonus**: 1 point per 0.1 STX staked

### Loan Parameters
- **Minimum Duration**: 1 day (144 blocks)
- **Maximum Duration**: 6 months (26,280 blocks)
- **Collateral**: 50% of loan amount

## 🚀 Deployment

### Prerequisites
- Clarinet CLI installed
- Stacks wallet configured

### Commands

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## 🧪 Testing

```bash
# Run all tests
npm test

# Run specific test file
clarinet test tests/credit-score-test.ts
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Implement your changes
4. Add comprehensive tests
5. Submit a pull request

## 📜 License

MIT License - see LICENSE file for details

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co)
- [Clarity Language Reference](https://docs.stacks.co/clarity)
- [Clarinet Guide](https://docs.hiro.so/clarinet)

---

Built with ❤️ on Stacks blockchain
