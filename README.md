# AssessorScore

A decentralized insurance claim assessor reputation oracle built on the Stacks blockchain using Clarity smart contracts. This system tracks assessment accuracy, dispute rates, and settlement fairness with oracular baseline comparisons to provide transparent and verifiable reputation scores for insurance claim assessors.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Data Structures](#data-structures)
- [Scoring System](#scoring-system)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

AssessorScore provides a trustless reputation system for insurance claim assessors. The contract maintains on-chain records of assessor performance metrics and calculates composite reputation scores based on:

- **Assessment Accuracy**: How closely assessments match final settlement values
- **Dispute Rate**: Frequency of disputes filed against assessments
- **Settlement Fairness**: Balance between claimed and settled amounts

The system supports oracle integration for industry baseline comparisons, allowing assessor performance to be measured against market standards.

## Features

### Core Functionality

- **Assessor Registration**: Register and manage insurance claim assessors with full lifecycle support (activation/deactivation)
- **Assessment Tracking**: Record and track individual claim assessments with claim values and assessed amounts
- **Dispute Management**: File and resolve disputes against assessments with multiple outcome types
- **Reputation Scoring**: Automated calculation of accuracy, dispute rate, and fairness scores
- **Composite Scoring**: Weighted average scoring combining all metrics (40% accuracy, 30% dispute rate, 30% fairness)
- **Tier Classification**: Automatic classification into reputation tiers (Excellent, Good, Fair, Poor)

### Oracle Integration

- **Baseline Metrics**: Oracle-provided industry baselines for performance comparison
- **Multi-Oracle Support**: Authorize multiple oracles for data submission
- **Baseline Comparison**: Compare individual assessor performance against industry standards

### Administrative Features

- **Access Control**: Owner and oracle-based permission system
- **Ownership Transfer**: Secure transfer of contract ownership
- **Oracle Management**: Add and remove authorized oracles

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Smart Contract Language | Clarity 3 |
| Epoch | Latest |
| Score Range | 0-1000 (representing 0.0%-100.0%) |
| Default Score | 500 |
| Accuracy Threshold | Within 10% variance considered accurate |

### Score Thresholds

| Tier | Minimum Score |
|------|---------------|
| Excellent | 850+ |
| Good | 700-849 |
| Fair | 500-699 |
| Poor | Below 500 |

### Assessment Statuses

| Status | Value | Description |
|--------|-------|-------------|
| Pending | 0 | Awaiting approval |
| Approved | 1 | Finalized and approved |
| Disputed | 2 | Under dispute |
| Resolved | 3 | Dispute resolved |

### Dispute Outcomes

| Outcome | Value | Description |
|---------|-------|-------------|
| Pending | 0 | Awaiting resolution |
| Assessor Favor | 1 | Resolved in favor of assessor |
| Claimant Favor | 2 | Resolved in favor of claimant |
| Partial | 3 | Partial resolution |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or higher)
- [Node.js](https://nodejs.org/) (v18 or higher recommended)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/AssessorScore.git
cd AssessorScore
```

2. Navigate to the contract directory:

```bash
cd AssessorScore_contract
```

3. Install dependencies and verify the setup:

```bash
clarinet check
```

4. Run tests:

```bash
clarinet test
```

### Project Structure

```
AssessorScore/
├── README.md
└── AssessorScore_contract/
    ├── Clarinet.toml
    ├── contracts/
    │   └── AssessorScore.clar
    └── tests/
        └── AssessorScore_test.ts
```

## Usage Examples

### Register an Assessor

```clarity
;; Contract owner or authorized oracle registers a new assessor
(contract-call? .AssessorScore register-assessor 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9BTJP)
```

### Record an Assessment

```clarity
;; Record a new assessment for a claim
(contract-call? .AssessorScore record-assessment
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9BTJP  ;; assessor principal
    "CLAIM-2024-001"                              ;; claim ID
    u1000000                                      ;; claim value (in micro-STX)
    u850000                                       ;; assessed value
)
```

### Approve an Assessment

```clarity
;; Approve and finalize an assessment with the actual settlement value
(contract-call? .AssessorScore approve-assessment
    u0          ;; assessment ID
    u875000     ;; final settled value
)
```

### File a Dispute

```clarity
;; Any user can file a dispute against an assessment
(contract-call? .AssessorScore file-dispute
    u0                                           ;; assessment ID
    "Assessment undervalued property damage"     ;; reason
)
```

### Resolve a Dispute

```clarity
;; Owner or oracle resolves the dispute
(contract-call? .AssessorScore resolve-dispute
    u0                                          ;; dispute ID
    u2                                          ;; outcome (claimant favor)
    u950000                                     ;; final value
    "Review found additional damages"           ;; resolution notes
)
```

### Query Assessor Reputation

```clarity
;; Get full assessor data
(contract-call? .AssessorScore get-assessor 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9BTJP)

;; Get composite score only
(contract-call? .AssessorScore get-assessor-score 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9BTJP)

;; Get reputation tier
(contract-call? .AssessorScore get-assessor-tier 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9BTJP)

;; Compare to industry baseline
(contract-call? .AssessorScore compare-to-baseline 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9BTJP)
```

### Set Industry Baselines

```clarity
;; Owner or oracle sets baseline metrics
(contract-call? .AssessorScore set-baselines
    u750    ;; accuracy baseline (75.0%)
    u100    ;; dispute rate baseline (10.0%)
    u750    ;; fairness baseline (75.0%)
)
```

## Contract Functions

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-assessor` | `(assessor principal)` | Register a new assessor in the system |
| `deactivate-assessor` | `(assessor principal)` | Deactivate an assessor (owner or self) |
| `reactivate-assessor` | `(assessor principal)` | Reactivate a deactivated assessor |
| `record-assessment` | `(assessor principal, claim-id string-ascii, claim-value uint, assessed-value uint)` | Record a new assessment |
| `approve-assessment` | `(assessment-id uint, final-value uint)` | Approve and finalize an assessment |
| `file-dispute` | `(assessment-id uint, reason string-ascii)` | File a dispute against an assessment |
| `resolve-dispute` | `(dispute-id uint, outcome uint, final-value uint, resolution-notes string-ascii)` | Resolve an existing dispute |
| `set-baselines` | `(accuracy uint, dispute-rate uint, fairness uint)` | Set industry baseline metrics |
| `add-oracle` | `(oracle principal)` | Authorize a new oracle (owner only) |
| `remove-oracle` | `(oracle principal)` | Remove an authorized oracle (owner only) |
| `transfer-ownership` | `(new-owner principal)` | Transfer contract ownership |

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-assessor` | `(assessor principal)` | `optional tuple` | Get full assessor data |
| `get-assessor-score` | `(assessor principal)` | `optional uint` | Get composite reputation score |
| `get-assessor-tier` | `(assessor principal)` | `optional string` | Get reputation tier classification |
| `get-assessment` | `(assessment-id uint)` | `optional tuple` | Get assessment details |
| `get-dispute` | `(dispute-id uint)` | `optional tuple` | Get dispute details |
| `get-dispute-for-assessment` | `(assessment-id uint)` | `optional tuple` | Get dispute linked to an assessment |
| `get-baselines` | none | `tuple` | Get current baseline metrics |
| `compare-to-baseline` | `(assessor principal)` | `optional tuple` | Compare assessor to baseline |
| `is-authorized-oracle` | `(oracle principal)` | `bool` | Check if principal is authorized oracle |
| `get-contract-owner` | none | `principal` | Get current contract owner |
| `get-assessment-count` | none | `uint` | Get total number of assessments |
| `get-dispute-count` | none | `uint` | Get total number of disputes |
| `is-assessor-active` | `(assessor principal)` | `bool` | Check if assessor is active |

## Data Structures

### Assessor Data

```clarity
{
    registered-at: uint,           ;; Block height of registration
    is-active: bool,               ;; Active status
    total-assessments: uint,       ;; Total assessments made
    accurate-assessments: uint,    ;; Assessments within accuracy threshold
    disputed-assessments: uint,    ;; Number of disputed assessments
    resolved-in-favor: uint,       ;; Disputes resolved in assessor's favor
    total-claim-value: uint,       ;; Sum of all claim values
    total-settled-value: uint,     ;; Sum of all settlement values
    accuracy-score: uint,          ;; Accuracy score (0-1000)
    dispute-rate-score: uint,      ;; Dispute rate score (0-1000)
    fairness-score: uint,          ;; Fairness score (0-1000)
    composite-score: uint,         ;; Weighted composite score
    last-updated: uint             ;; Last update block height
}
```

### Assessment Data

```clarity
{
    assessor: principal,           ;; Assessor who made the assessment
    claim-id: (string-ascii 64),   ;; External claim identifier
    claim-value: uint,             ;; Original claim amount
    assessed-value: uint,          ;; Assessor's valuation
    status: uint,                  ;; Current status (0-3)
    created-at: uint,              ;; Creation block height
    resolved-at: uint,             ;; Resolution block height
    final-value: uint              ;; Final settlement amount
}
```

### Dispute Data

```clarity
{
    assessment-id: uint,           ;; Linked assessment ID
    disputant: principal,          ;; Who filed the dispute
    reason: (string-ascii 256),    ;; Dispute reason
    outcome: uint,                 ;; Outcome code (0-3)
    created-at: uint,              ;; Filing block height
    resolved-at: uint,             ;; Resolution block height
    resolution-notes: (string-ascii 256)  ;; Resolution details
}
```

## Scoring System

### Accuracy Score

Calculated as the ratio of accurate assessments to total assessments:

```
accuracy_score = (accurate_assessments / total_assessments) * 1000
```

An assessment is considered accurate if the variance between assessed value and final value is less than 10%.

### Dispute Rate Score

Inverse of dispute frequency (lower disputes = higher score):

```
dispute_rate_score = 1000 - (disputed_assessments / total_assessments) * 1000
```

### Fairness Score

Based on the settlement ratio (settled value / claimed value):

- Ratios below 70%: Score equals the ratio
- Ratios 70-90%: Maximum score (1000)
- Ratios above 90%: Penalized (1000 - excess above 90%)

### Composite Score

Weighted average of all three scores:

```
composite_score = (accuracy * 0.40) + (dispute_rate * 0.30) + (fairness * 0.30)
```

## Deployment Guide

### Local Development

1. Start a local Clarinet console:

```bash
cd AssessorScore_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Generate deployment plan:

```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:

```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Generate mainnet deployment plan:

```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:

```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. **Add Authorized Oracles**: Call `add-oracle` to authorize trusted data providers

```clarity
(contract-call? .AssessorScore add-oracle 'SP_ORACLE_ADDRESS)
```

2. **Set Initial Baselines**: Configure industry baselines

```clarity
(contract-call? .AssessorScore set-baselines u750 u100 u750)
```

3. **Register Initial Assessors**: Begin registering assessors

```clarity
(contract-call? .AssessorScore register-assessor 'SP_ASSESSOR_ADDRESS)
```

## Security Notes

### Access Control

- **Owner Functions**: `add-oracle`, `remove-oracle`, `transfer-ownership` are restricted to the contract owner
- **Oracle Functions**: `register-assessor`, `record-assessment`, `approve-assessment`, `resolve-dispute`, `set-baselines` can be called by owner or authorized oracles
- **Self-Management**: Assessors can deactivate/reactivate their own accounts
- **Open Functions**: `file-dispute` can be called by any user

### Security Considerations

1. **Oracle Trust**: The system relies on authorized oracles for data integrity. Only authorize trusted and verified oracle providers.

2. **Ownership Transfer**: The `transfer-ownership` function immediately transfers control. Ensure the new owner address is correct before calling.

3. **Integer Overflow**: All calculations use unsigned integers with proper bounds checking. Scores are capped at MAX-SCORE (1000).

4. **Re-entrancy**: Clarity's design prevents re-entrancy attacks by default.

5. **Data Validation**: All inputs are validated for proper ranges and states before processing.

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-ASSESSOR-NOT-FOUND | Assessor does not exist |
| u102 | ERR-ASSESSOR-EXISTS | Assessor already registered |
| u103 | ERR-INVALID-SCORE | Score out of valid range |
| u104 | ERR-ASSESSMENT-NOT-FOUND | Assessment does not exist |
| u105 | ERR-ASSESSMENT-EXISTS | Assessment already exists |
| u106 | ERR-INVALID-STATUS | Invalid status for operation |
| u107 | ERR-DISPUTE-NOT-FOUND | Dispute does not exist |
| u108 | ERR-DISPUTE-EXISTS | Dispute already exists for assessment |
| u109 | ERR-ORACLE-NOT-SET | Oracle not configured |
| u110 | ERR-INVALID-AMOUNT | Invalid amount (e.g., zero) |
| u111 | ERR-ALREADY-RESOLVED | Dispute already resolved |

### Best Practices

1. **Regular Baseline Updates**: Keep baseline metrics current with industry standards
2. **Oracle Monitoring**: Monitor oracle activity for anomalies
3. **Backup Ownership**: Consider using a multisig wallet for contract ownership
4. **Audit Trail**: All state changes are recorded on-chain with block heights for auditability

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue or pull request on the project repository.
