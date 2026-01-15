# LaborVote

A transparent voting smart contract for union officer elections and collective bargaining approvals, built on the Stacks blockchain using Clarity.

## Overview

LaborVote provides a decentralized voting infrastructure for labor organizations, featuring member-weighted voting and oracle-based tabulation. The contract enables unions to conduct officer elections and approve collective bargaining proposals with full transparency and verifiability on the blockchain.

## Features

### Member-Weighted Voting
- Each union member is assigned a voting weight based on factors like seniority, role, or other criteria
- Votes are counted both by headcount and by total weight, ensuring fair representation
- Members must be active to participate in voting

### Officer Elections
- Create elections for union officer positions with up to 10 candidates
- Time-bounded voting periods defined in block heights
- Real-time vote tracking with candidate-specific tallies
- Quorum requirements ensure sufficient participation

### Collective Bargaining Proposals
- Submit proposals with title and detailed description
- Binary voting (for/against) with weighted tallies
- Automatic approval determination based on weighted majority

### Decentralized Tabulation Oracles
- Authorized oracles verify and finalize election results
- Oracle submissions are tracked to prevent duplicate tabulations
- Provides an additional layer of result verification

### Quorum Enforcement
- Configurable quorum threshold (default 50%)
- Elections and proposals cannot be finalized without meeting quorum
- Protects against decisions made with insufficient participation

## Technical Specifications

| Attribute | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Max Candidates per Election | 10 |
| Title Max Length | 100 characters |
| Description Max Length | 500 characters |
| Default Quorum | 50% (5000 basis points) |

### Election Status Codes
| Code | Status |
|------|--------|
| 0 | Pending |
| 1 | Active |
| 2 | Ended |
| 3 | Tabulated |

### Error Codes
| Code | Description |
|------|-------------|
| u100 | Not authorized |
| u101 | Already a member |
| u102 | Not a member |
| u103 | Election not found |
| u104 | Election not active |
| u105 | Already voted |
| u106 | Invalid candidate |
| u107 | Election ended |
| u108 | Election not ended |
| u109 | Already tabulated |
| u110 | Not an oracle |
| u111 | Invalid weight |
| u112 | Proposal not found |
| u113 | Proposal not active |
| u114 | Invalid election type |
| u115 | Quorum not met |
| u116 | Zero weight |

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js (for running tests)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/LaborVote.git
cd LaborVote
```

2. Install dependencies:
```bash
cd LaborVote_contract
npm install
```

3. Verify installation:
```bash
clarinet check
```

## Usage Examples

### Register Union Members

```clarity
;; Register a member with voting weight of 100
(contract-call? .LaborVote register-member 'ST1MEMBER... u100)

;; Register a senior member with higher weight
(contract-call? .LaborVote register-member 'ST2SENIOR... u150)
```

### Create an Officer Election

```clarity
;; Create an election for union president with 3 candidates
;; Duration: 1000 blocks
(contract-call? .LaborVote create-election
  "2024 Union President Election"
  "President"
  u1000
  (list 'ST1CANDIDATE1... 'ST2CANDIDATE2... 'ST3CANDIDATE3...)
)
```

### Cast a Vote

```clarity
;; Vote for candidate at index 0 in election 1
(contract-call? .LaborVote vote-election u1 u0)
```

### Create a Collective Bargaining Proposal

```clarity
;; Create a proposal for wage increase approval
(contract-call? .LaborVote create-proposal
  "Q1 2024 Wage Negotiation Approval"
  "Approve the negotiated 5% wage increase for all members effective March 1, 2024"
  u2000
)
```

### Vote on a Proposal

```clarity
;; Vote in favor of proposal 1
(contract-call? .LaborVote vote-proposal u1 true)

;; Vote against proposal 1
(contract-call? .LaborVote vote-proposal u1 false)
```

### Query Election Results

```clarity
;; Get election details
(contract-call? .LaborVote get-election u1)

;; Get candidate vote count
(contract-call? .LaborVote get-candidate u1 u0)

;; Check if quorum was met
(contract-call? .LaborVote has-election-quorum u1)
```

## Contract Functions

### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `add-oracle` | `oracle-address: principal` | Authorize an address as a tabulation oracle |
| `remove-oracle` | `oracle-address: principal` | Revoke oracle authorization |
| `set-quorum-threshold` | `new-threshold: uint` | Update quorum requirement (in basis points) |

### Member Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-member` | `member-address: principal, weight: uint` | Register a new union member with voting weight |
| `update-member-weight` | `member-address: principal, new-weight: uint` | Update an existing member's voting weight |
| `deactivate-member` | `member-address: principal` | Deactivate a member (removes voting rights) |
| `reactivate-member` | `member-address: principal` | Reactivate a previously deactivated member |

### Election Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-election` | `title: string-ascii, position: string-ascii, duration-blocks: uint, candidates: list` | Create a new officer election |
| `vote-election` | `election-id: uint, candidate-index: uint` | Cast a vote for a candidate |
| `end-election` | `election-id: uint` | Mark election as ended (callable after end-block) |
| `submit-tabulation` | `election-id: uint, winner-index: uint` | Oracle submits winner determination |
| `finalize-election` | `election-id: uint, winner-index: uint` | Finalize election and declare winner |

### Proposal Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-proposal` | `title: string-ascii, description: string-ascii, duration-blocks: uint` | Create a collective bargaining proposal |
| `vote-proposal` | `proposal-id: uint, vote-for: bool` | Vote for or against a proposal |
| `finalize-proposal` | `proposal-id: uint` | Finalize proposal and determine approval |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-member` | `member-address: principal` | Member details (weight, joined-at, active) |
| `get-election` | `election-id: uint` | Election details |
| `get-candidate` | `election-id: uint, candidate-index: uint` | Candidate vote counts |
| `get-member-vote` | `election-id: uint, voter: principal` | Member's vote record |
| `get-proposal` | `proposal-id: uint` | Proposal details |
| `get-proposal-vote` | `proposal-id: uint, voter: principal` | Member's proposal vote |
| `get-total-members` | none | Total active member count |
| `get-total-voting-weight` | none | Sum of all member weights |
| `get-election-count` | none | Total elections created |
| `get-proposal-count` | none | Total proposals created |
| `is-authorized-oracle` | `address: principal` | Check if address is an oracle |
| `get-quorum-threshold` | none | Current quorum requirement |
| `has-election-quorum` | `election-id: uint` | Check if election met quorum |
| `has-proposal-quorum` | `proposal-id: uint` | Check if proposal met quorum |
| `get-oracle-tabulation` | `election-id: uint, oracle: principal` | Get oracle's tabulation submission |

## Deployment Guide

### Local Development

1. Start the Clarinet console:
```bash
cd LaborVote_contract
clarinet console
```

2. Deploy and test interactively in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure your deployment settings in `settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Generate and review deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

## Testing

Run the test suite:

```bash
cd LaborVote_contract
npm test
```

Or using Clarinet:

```bash
clarinet test
```

## Security Considerations

### Access Control
- Only the contract owner (deployer) can register members, create elections, and manage oracles
- Only active members can vote
- Only authorized oracles can submit tabulations and finalize elections

### Vote Integrity
- Each member can only vote once per election or proposal
- Votes cannot be changed after submission
- All votes are recorded on-chain with full transparency

### Quorum Protection
- Elections and proposals cannot be finalized without meeting the quorum threshold
- Prevents decisions from being made with insufficient participation
- Quorum is calculated based on weighted votes, not just headcount

### Oracle System
- Multiple oracles can be authorized to prevent single points of failure
- Oracle tabulations are tracked to prevent duplicate submissions
- Oracles provide verification layer for election results

### Recommendations
- Set appropriate quorum thresholds based on your organization's requirements
- Authorize multiple trusted oracles for redundancy
- Regularly audit member lists and voting weights
- Consider implementing timelock mechanisms for critical parameter changes
- Monitor for unusual voting patterns or potential manipulation attempts

## Project Structure

```
LaborVote/
├── README.md
├── .gitignore
└── LaborVote_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── LaborVote.clar
    ├── settings/
    │   └── [deployment configurations]
    └── tests/
        └── [test files]
```

## License

This project is open source. Please review the license file for terms of use.

## Contributing

Contributions are welcome. Please submit pull requests with clear descriptions of changes and ensure all tests pass before submission.
