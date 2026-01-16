# WorksVote

Municipal voting platform for construction and public works initiatives featuring transparent proposals, multi-phase approvals, and escrow-managed project funding.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

WorksVote is a decentralized governance smart contract built on the Stacks blockchain using Clarity. It enables municipalities to manage public works proposals through a transparent, multi-phase voting process with built-in escrow functionality for project funding.

The platform supports:
- Community-driven proposal submission
- Two-tier voting (community review followed by council approval)
- Secure escrow management for project budgets
- Milestone-based fund release
- Complete audit trail of all governance actions

## Features

### Multi-Phase Proposal Lifecycle

Proposals progress through seven distinct phases:

| Phase | Code | Description |
|-------|------|-------------|
| Draft | `u0` | Initial proposal creation |
| Community Review | `u1` | Open for community voting |
| Council Vote | `u2` | Council members deliberate |
| Approved | `u3` | Proposal passed both votes |
| In Progress | `u4` | Project execution underway |
| Completed | `u5` | Project finished |
| Rejected | `u6` | Proposal did not pass |

### Two-Tier Voting System

- **Community Voting**: Registered voters participate in the initial review phase
  - Requires 50% approval threshold (5000 basis points)
  - Time-bound voting period set at proposal creation

- **Council Voting**: Appointed council members make final approval decisions
  - Requires 60% approval threshold (6000 basis points)
  - 1440 block voting period (~10 days)

### Escrow-Managed Funding

- Secure on-chain escrow for proposal budgets
- Funds can only be released after proposal approval
- Owner-controlled fund disbursement to contractors
- Complete tracking of funded and released amounts

### Governance Structure

- **Contract Owner**: Full administrative control (add/remove council, release funds, assign contractors)
- **Council Members**: Voting rights on proposals during council phase
- **Registered Voters**: Community voting rights during community review phase

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Clarity Version | 3 |
| Contract Name | WorksVote |

### Data Structures

**Proposal Storage**
```clarity
{
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposer: principal,
    budget: uint,
    current-phase: uint,
    community-votes-for: uint,
    community-votes-against: uint,
    council-votes-for: uint,
    council-votes-against: uint,
    escrow-funded: uint,
    created-at: uint,
    voting-ends-at: uint,
    contractor: (optional principal)
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_NOT_AUTHORIZED | Caller lacks required permissions |
| u101 | ERR_PROPOSAL_NOT_FOUND | Proposal ID does not exist |
| u102 | ERR_INVALID_PHASE | Operation not valid for current phase |
| u103 | ERR_ALREADY_VOTED | Caller has already voted on this proposal |
| u104 | ERR_VOTING_CLOSED | Voting period has ended |
| u105 | ERR_INSUFFICIENT_FUNDS | Escrow balance too low |
| u106 | ERR_INVALID_AMOUNT | Amount must be greater than zero |
| u107 | ERR_PROPOSAL_NOT_APPROVED | Proposal has not been approved |
| u108 | ERR_PHASE_NOT_COMPLETE | Phase requirements not met |
| u109 | ERR_INVALID_PROPOSAL | Invalid proposal parameters |
| u110 | ERR_WITHDRAWAL_FAILED | Fund withdrawal failed |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later)
- [Node.js](https://nodejs.org/) (v16 or later, optional for testing tools)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/WorksVote.git
cd WorksVote
```

2. Navigate to the contract directory:
```bash
cd WorksVote_contract
```

3. Verify the installation:
```bash
clarinet check
```

4. Run the test suite:
```bash
clarinet test
```

## Usage

### Voter Registration

Before participating in community votes, users must register:

```clarity
(contract-call? .WorksVote register-voter)
```

### Creating a Proposal

Any user can create a proposal:

```clarity
(contract-call? .WorksVote create-proposal
    "Road Repair Project"
    "Repair of Main Street potholes and resurfacing of two blocks"
    u1000000000  ;; Budget in microSTX (1000 STX)
    u144         ;; Voting duration in blocks (~24 hours)
)
```

### Submitting for Review

The proposer submits their draft for community review:

```clarity
(contract-call? .WorksVote submit-for-review u1)
```

### Community Voting

Registered voters cast their votes:

```clarity
;; Vote in favor
(contract-call? .WorksVote community-vote u1 true)

;; Vote against
(contract-call? .WorksVote community-vote u1 false)
```

### Advancing to Council Vote

After the community voting period ends with sufficient approval:

```clarity
(contract-call? .WorksVote advance-to-council-vote u1)
```

### Council Voting

Council members cast their votes:

```clarity
(contract-call? .WorksVote council-vote u1 true)
```

### Finalizing Council Vote

After the council voting period ends:

```clarity
(contract-call? .WorksVote finalize-council-vote u1)
```

### Funding a Proposal

After approval, anyone can contribute to the escrow:

```clarity
(contract-call? .WorksVote fund-escrow u1 u500000000) ;; 500 STX
```

### Querying Proposal Information

```clarity
;; Get proposal details
(contract-call? .WorksVote get-proposal u1)

;; Check escrow balance
(contract-call? .WorksVote get-escrow-balance u1)

;; Get approval rates
(contract-call? .WorksVote get-community-approval-rate u1)
(contract-call? .WorksVote get-council-approval-rate u1)
```

## Contract Functions

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-voter` | None | Register caller as a community voter |
| `add-council-member` | `(member principal)` | Add a council member (owner only) |
| `remove-council-member` | `(member principal)` | Remove a council member (owner only) |
| `create-proposal` | `(title string-ascii 100)` `(description string-ascii 500)` `(budget uint)` `(voting-duration uint)` | Create a new proposal |
| `submit-for-review` | `(proposal-id uint)` | Submit draft proposal for community review |
| `community-vote` | `(proposal-id uint)` `(vote-for bool)` | Cast a community vote |
| `advance-to-council-vote` | `(proposal-id uint)` | Advance proposal to council voting |
| `council-vote` | `(proposal-id uint)` `(vote-for bool)` | Cast a council vote |
| `finalize-council-vote` | `(proposal-id uint)` | Finalize council voting and determine outcome |
| `fund-escrow` | `(proposal-id uint)` `(amount uint)` | Fund proposal escrow |
| `assign-contractor` | `(proposal-id uint)` `(contractor principal)` | Assign contractor to proposal (owner only) |
| `release-funds` | `(proposal-id uint)` `(amount uint)` `(recipient principal)` | Release escrow funds (owner only) |
| `complete-proposal` | `(proposal-id uint)` | Mark proposal as completed (owner only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-proposal` | `(proposal-id uint)` | Proposal details or none |
| `get-proposal-count` | None | Total number of proposals |
| `get-escrow-balance` | `(proposal-id uint)` | Escrow balance and released amount |
| `is-council-member` | `(address principal)` | Boolean indicating council membership |
| `is-registered-voter` | `(address principal)` | Boolean indicating voter registration |
| `get-voter-record` | `(proposal-id uint)` `(voter principal)` | Voting record for a specific voter |
| `get-total-escrow-balance` | None | Total escrow balance across all proposals |
| `get-council-member-count` | None | Number of active council members |
| `get-phase-milestone` | `(proposal-id uint)` `(phase uint)` | Phase completion details |
| `get-community-approval-rate` | `(proposal-id uint)` | Community approval rate in basis points |
| `get-council-approval-rate` | `(proposal-id uint)` | Council approval rate in basis points |

## Deployment Guide

### Local Development (Devnet)

1. Start the local Clarinet console:
```bash
cd WorksVote_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL environment.

### Testnet Deployment

1. Configure your testnet settings in `Clarinet.toml`.

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Alternatively, deploy via Stacks CLI:
```bash
stacks deploy WorksVote.clar --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet.

2. Update deployment configuration for mainnet:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully.

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. Add initial council members:
```clarity
(contract-call? .WorksVote add-council-member 'SP2...)
```

2. Verify council setup:
```clarity
(contract-call? .WorksVote get-council-member-count)
```

## Security Notes

### Access Control

- **Owner privileges are significant**: The contract owner can add/remove council members, assign contractors, release funds, and complete proposals. Ensure the owner address is secured appropriately (consider multi-sig for production).

- **Council member management**: Only the contract owner can modify council membership. Changes take effect immediately.

- **Voter registration is open**: Any address can register as a voter. Consider adding verification mechanisms for municipal deployments.

### Voting Security

- **Single vote per address**: Each address can only vote once per proposal per phase.

- **Time-bound voting**: Voting periods are enforced at the block height level.

- **Threshold enforcement**: Approval thresholds are checked before phase advancement.

### Escrow Security

- **Funds are held by the contract**: STX transfers to escrow are held in the contract's principal.

- **Owner-controlled release**: Only the contract owner can release escrow funds, providing a safeguard against unauthorized withdrawals.

- **Balance tracking**: Both individual proposal balances and total escrow balance are tracked.

### Recommendations

1. **Audit before mainnet**: Have the contract professionally audited before deploying with real funds.

2. **Test thoroughly**: Use Clarinet's testing framework to verify all edge cases.

3. **Monitor voting periods**: Ensure voting durations are appropriate for your governance timeline.

4. **Secure owner keys**: Consider using a multi-signature wallet for the contract owner address.

5. **Gradual fund release**: Release escrow funds in milestones rather than all at once to maintain contractor accountability.

6. **Community communication**: Establish clear off-chain communication channels for proposal discussions.

## License

This project is open source. See the LICENSE file for details.

---

Built on Stacks with Clarity
