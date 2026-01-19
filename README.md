# LockTrust

A decentralized reputation protocol for timelock managers on the Stacks blockchain. LockTrust mints trustworthiness scores based on execution history, providing a transparent and verifiable way to assess the reliability of timelock managers.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

LockTrust addresses the trust problem in decentralized timelock systems by creating a reputation layer for timelock managers. The protocol tracks manager behavior over time, rewarding successful executions and penalizing failures or cancellations. This creates an on-chain track record that can be used by other protocols and users to assess manager reliability.

### Problem Statement

In decentralized finance and governance, timelocks are critical security mechanisms. However, there is no standardized way to evaluate the trustworthiness of entities managing these timelocks. LockTrust solves this by providing:

- Transparent reputation scores based on verifiable on-chain data
- Historical tracking of timelock management performance
- A scoring system that incentivizes reliable behavior

## Features

- **Manager Registration**: Any principal can register as a timelock manager and begin building reputation
- **Timelock Creation**: Managers can create timelocks with customizable delays within defined bounds
- **Trust Score System**: Dynamic scoring from 0-1000 based on execution history
- **Trust Tiers**: Five-tier classification system (Poor, Below Average, Average, Good, Excellent)
- **Execution Tracking**: Automatic tracking of successful executions, failures, and cancellations
- **Expiration Reporting**: Community-driven reporting mechanism for expired timelocks
- **Success Rate Calculation**: On-chain computation of manager success percentages

## Technical Specifications

### Blockchain

- **Network**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0

### Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `MIN_DELAY` | 144 blocks | Minimum timelock delay (~1 day) |
| `MAX_DELAY` | 52,560 blocks | Maximum timelock delay (~1 year) |
| `EXECUTION_WINDOW` | 1,440 blocks | Time window to execute after unlock (~10 days) |
| `BASE_SCORE` | 500 | Starting score for new managers |
| `MAX_SCORE` | 1,000 | Maximum achievable score |
| `POINTS_PER_SUCCESS` | 10 | Points gained per successful execution |
| `POINTS_PER_FAILURE` | 25 | Points lost per missed execution |
| `POINTS_PER_CANCELLATION` | 5 | Points lost per cancellation |

### Trust Tiers

| Tier | Score Range | Rating |
|------|-------------|--------|
| 4 | 900-1000 | Excellent |
| 3 | 700-899 | Good |
| 2 | 500-699 | Average |
| 1 | 300-499 | Below Average |
| 0 | 0-299 | Poor |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR_NOT_AUTHORIZED` | Caller not authorized for this action |
| u101 | `ERR_MANAGER_NOT_FOUND` | Manager not registered |
| u102 | `ERR_MANAGER_ALREADY_EXISTS` | Manager already registered |
| u103 | `ERR_TIMELOCK_NOT_FOUND` | Timelock does not exist |
| u104 | `ERR_TIMELOCK_ALREADY_EXISTS` | Timelock already exists |
| u105 | `ERR_TIMELOCK_NOT_READY` | Timelock not yet unlocked |
| u106 | `ERR_TIMELOCK_ALREADY_EXECUTED` | Timelock already executed |
| u107 | `ERR_TIMELOCK_EXPIRED` | Timelock has expired |
| u108 | `ERR_INVALID_DELAY` | Delay outside valid range |
| u109 | `ERR_INVALID_SCORE` | Invalid score value |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- npm or yarn

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/LockTrust.git
cd LockTrust
```

2. Install dependencies:

```bash
cd LockTrust_contract
npm install
```

3. Run Clarinet console for local development:

```bash
clarinet console
```

4. Run tests:

```bash
npm test
```

Or using Clarinet directly:

```bash
clarinet test
```

## Usage Examples

### Register as a Manager

```clarity
;; Register the caller as a new timelock manager
(contract-call? .LockTrust register-manager)
;; Returns: (ok true)
```

### Create a Timelock

```clarity
;; Create a timelock with a 7-day delay (1008 blocks)
(contract-call? .LockTrust create-timelock "Upgrade contract to v2" u1008)
;; Returns: (ok u1) - the timelock ID
```

### Execute a Timelock

```clarity
;; Execute timelock after the delay period has passed
(contract-call? .LockTrust execute-timelock u1)
;; Returns: (ok true)
```

### Cancel a Timelock

```clarity
;; Cancel a pending timelock (incurs minor reputation penalty)
(contract-call? .LockTrust cancel-timelock u1)
;; Returns: (ok true)
```

### Check Manager Reputation

```clarity
;; Get the full manager profile
(contract-call? .LockTrust get-manager 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get just the trust score
(contract-call? .LockTrust get-trust-score 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok u510)

;; Get the trust tier
(contract-call? .LockTrust get-trust-tier 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok u2) - Average tier

;; Get success rate (percentage * 100 for precision)
(contract-call? .LockTrust get-success-rate 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok u9500) - 95.00% success rate
```

### Check Timelock Status

```clarity
;; Get timelock details
(contract-call? .LockTrust get-timelock u1)

;; Check if timelock is ready for execution
(contract-call? .LockTrust is-timelock-ready u1)
;; Returns: (ok true) or (ok false)

;; Get blocks remaining until unlock
(contract-call? .LockTrust get-blocks-until-unlock u1)
;; Returns: (ok u500) - 500 blocks remaining
```

### Report Expired Timelocks

```clarity
;; Anyone can report an expired timelock to penalize negligent managers
(contract-call? .LockTrust report-expired-timelock u1)
;; Returns: (ok true)
```

## Contract Functions

### Public Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `register-manager` | none | `(ok true)` | Register caller as a new manager |
| `create-timelock` | `description: string-ascii 256`, `delay: uint` | `(ok uint)` | Create a new timelock, returns ID |
| `execute-timelock` | `timelock-id: uint` | `(ok true)` | Execute a ready timelock |
| `cancel-timelock` | `timelock-id: uint` | `(ok true)` | Cancel a pending timelock |
| `report-expired-timelock` | `timelock-id: uint` | `(ok true)` | Report an expired timelock |

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-manager` | `manager: principal` | `(optional {...})` | Get full manager data |
| `get-trust-score` | `manager: principal` | `(ok uint)` | Get manager trust score |
| `get-timelock` | `timelock-id: uint` | `(optional {...})` | Get timelock details |
| `is-timelock-ready` | `timelock-id: uint` | `(ok bool)` | Check if timelock can be executed |
| `get-blocks-until-unlock` | `timelock-id: uint` | `(ok uint)` | Get blocks until unlock |
| `get-trust-tier` | `manager: principal` | `(ok uint)` | Get manager trust tier (0-4) |
| `get-success-rate` | `manager: principal` | `(ok uint)` | Get success rate (percentage * 100) |
| `get-total-managers` | none | `(ok uint)` | Get total registered managers |
| `get-total-timelocks` | none | `(ok uint)` | Get total timelocks created |
| `get-next-timelock-id` | none | `(ok uint)` | Get next timelock ID |
| `is-registered-manager` | `manager: principal` | `bool` | Check if address is registered |
| `get-manager-timelock-count` | `manager: principal` | `(ok uint)` | Get manager's timelock count |

### Data Structures

#### Manager Record

```clarity
{
    trust-score: uint,           ;; Current reputation score (0-1000)
    total-timelocks: uint,       ;; Total timelocks created
    successful-executions: uint, ;; Successfully executed timelocks
    failed-executions: uint,     ;; Expired/failed timelocks
    cancelled-timelocks: uint,   ;; Cancelled timelocks
    registered-at: uint,         ;; Block height of registration
    last-activity: uint          ;; Block height of last activity
}
```

#### Timelock Record

```clarity
{
    manager: principal,          ;; Owner of the timelock
    description: string-ascii,   ;; Description (max 256 chars)
    created-at: uint,            ;; Creation block height
    unlock-at: uint,             ;; Block when execution becomes possible
    expires-at: uint,            ;; Block when execution window closes
    executed: bool,              ;; Whether successfully executed
    cancelled: bool              ;; Whether cancelled or failed
}
```

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet development environment:

```bash
cd LockTrust_contract
clarinet integrate
```

2. Deploy the contract using the Clarinet console:

```bash
clarinet console
```

### Testnet Deployment

1. Configure your testnet deployment settings in `settings/Testnet.toml`

2. Ensure you have testnet STX for deployment fees

3. Deploy using Clarinet:

```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Generate deployment plan:

```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Apply the deployment:

```bash
clarinet deployments apply --mainnet
```

## Security Notes

### Access Control

- Only registered managers can create timelocks
- Only the timelock owner can execute or cancel their timelocks
- Anyone can report expired timelocks (incentivizes accountability)
- Contract owner is set at deployment and cannot be changed

### Timelock Constraints

- Minimum delay of 144 blocks (~1 day) prevents rushed actions
- Maximum delay of 52,560 blocks (~1 year) prevents indefinite locks
- Execution window of 1,440 blocks (~10 days) balances flexibility with accountability

### Score Manipulation Resistance

- Scores are bounded (0-1000) preventing overflow
- Point penalties for failures (25) exceed rewards for success (10), incentivizing careful commitment
- Cancellations carry a smaller penalty (5), allowing reasonable flexibility while discouraging abuse

### Audit Recommendations

Before mainnet deployment, consider:

1. Professional smart contract audit
2. Extensive testnet testing with realistic scenarios
3. Gradual rollout with monitoring
4. Community review of the scoring mechanism

### Known Limitations

- Timelock descriptions are stored on-chain (gas cost consideration for long descriptions)
- No mechanism to transfer manager reputation
- No delegation or multi-sig support for timelock execution
- Score history is not preserved (only current state)

## Project Structure

```
LockTrust/
├── README.md
├── .gitignore
└── LockTrust_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── LockTrust.clar
    ├── settings/
    │   └── [deployment configs]
    └── tests/
        └── [test files]
```

## License

This project is open source. Please check the repository for license details.

---

Built on the Stacks blockchain using Clarity smart contracts.
