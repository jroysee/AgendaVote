# AgendaVote

Collaborative conference agenda voting platform enabling workshop prioritization and session scheduling through multi-round voting and escrow-based program commitment.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Data Structures](#data-structures)
- [Error Codes](#error-codes)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

AgendaVote is a decentralized application built on the Stacks blockchain using the Clarity smart contract language. It provides a transparent and trustless platform for conference organizers and participants to collaboratively build conference agendas through democratic voting mechanisms and financial commitment via escrow deposits.

The platform addresses common challenges in conference planning:
- Ensuring attendee interest aligns with scheduled sessions
- Creating accountability for session attendance through financial commitment
- Providing transparent, tamper-proof voting for session prioritization
- Supporting iterative refinement through multi-round voting

## Features

### Conference Management
- Create and manage conference events with customizable parameters
- Define escrow requirements for participant commitment
- Configure multi-round voting with up to 5 rounds
- Set voting duration based on block height
- Progress through conference lifecycle: Draft -> Voting -> Finalized -> Completed

### Session/Workshop Proposals
- Community-driven session proposals during draft or voting phases
- Support for various session types (workshops, talks, panels, etc.)
- Configurable session duration
- Maximum of 50 sessions per conference

### Multi-Round Voting System
- Weighted voting mechanism for session prioritization
- Per-round vote tracking prevents double voting within rounds
- Cumulative vote tallying across all rounds
- Block-height-based voting deadlines

### Escrow-Based Commitment System
- STX token deposits for program commitment
- Minimum escrow requirements set by conference organizers
- Session-specific commitment tracking
- Escrow lock mechanism until conference completion
- Automatic escrow release upon conference completion

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Smart Contract Language | Clarity |
| Contract Version | 1.0.0 |
| Maximum Sessions per Conference | 50 |
| Maximum Voting Rounds | 5 |
| Maximum Committed Sessions per User | 10 |

### Conference Status Codes
| Status | Code | Description |
|--------|------|-------------|
| Draft | 0 | Initial state, accepting session proposals |
| Voting | 1 | Active voting period |
| Finalized | 2 | Voting complete, sessions can be scheduled |
| Completed | 3 | Conference finished, escrow can be withdrawn |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/AgendaVote.git
cd AgendaVote
```

2. Install dependencies:
```bash
cd AgendaVote_contract
npm install
```

3. Verify installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

Or using vitest:
```bash
npm test
```

## Usage Examples

### Creating a Conference

```clarity
;; Create a new conference with:
;; - Name: "Stacks Summit 2024"
;; - Description: "Annual Stacks developer conference"
;; - Escrow amount: 100 STX (in microSTX: 100000000)
;; - Max voting rounds: 3
;; - Voting duration: 1000 blocks

(contract-call? .AgendaVote create-conference
    "Stacks Summit 2024"
    "Annual Stacks developer conference"
    u100000000
    u3
    u1000
)
;; Returns: (ok u1) - the new conference ID
```

### Proposing a Session

```clarity
;; Propose a workshop session for conference ID 1
(contract-call? .AgendaVote propose-session
    u1                              ;; conference-id
    "Building with Clarity"         ;; title
    "Learn Clarity smart contract development"  ;; description
    "workshop"                      ;; session-type
    u90                             ;; duration in minutes
)
;; Returns: (ok u1) - the new session ID
```

### Starting the Voting Phase

```clarity
;; Conference organizer starts voting (must be the organizer)
(contract-call? .AgendaVote start-voting u1)
;; Returns: (ok true)
```

### Voting for a Session

```clarity
;; Vote for session ID 1 with weight 5
(contract-call? .AgendaVote vote-for-session u1 u5)
;; Returns: (ok true)
```

### Depositing Escrow

```clarity
;; Deposit 150 STX escrow for conference ID 1
(contract-call? .AgendaVote deposit-escrow u1 u150000000)
;; Returns: (ok true)
```

### Committing to a Session

```clarity
;; Commit to attending session ID 1 at conference ID 1
(contract-call? .AgendaVote commit-to-session u1 u1)
;; Returns: (ok true)
```

### Reading Conference Data

```clarity
;; Get conference details
(contract-call? .AgendaVote get-conference u1)

;; Check if voting is active
(contract-call? .AgendaVote is-voting-active u1)

;; Get session commitment count
(contract-call? .AgendaVote get-session-commitment-count u1)
```

## Contract Functions

### Public Functions - Conference Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-conference` | name, description, escrow-amount, max-rounds, voting-duration | Creates a new conference event |
| `start-voting` | conference-id | Transitions conference from draft to voting status |
| `advance-voting-round` | conference-id | Advances to the next voting round |
| `finalize-conference` | conference-id | Finalizes the conference agenda |
| `complete-conference` | conference-id | Marks conference as completed, releases escrow |

### Public Functions - Session Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `propose-session` | conference-id, title, description, session-type, duration-minutes | Proposes a new session for a conference |
| `schedule-session` | session-id, time-slot | Schedules a session (organizer only) |

### Public Functions - Voting

| Function | Parameters | Description |
|----------|------------|-------------|
| `vote-for-session` | session-id, vote-weight | Casts a weighted vote for a session |

### Public Functions - Escrow and Commitment

| Function | Parameters | Description |
|----------|------------|-------------|
| `deposit-escrow` | conference-id, amount | Deposits STX as commitment escrow |
| `commit-to-session` | conference-id, session-id | Commits to attending a specific session |
| `withdraw-escrow` | conference-id | Withdraws escrow (if eligible) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-conference` | conference-id | Conference details (optional) |
| `get-session` | session-id | Session details (optional) |
| `get-vote` | session-id, voter, round | Vote record (optional) |
| `get-session-round-votes` | session-id, round | Total votes for session in round |
| `get-escrow-deposit` | conference-id, participant | Escrow deposit details (optional) |
| `get-session-commitment` | session-id, participant | Commitment status (optional) |
| `get-session-commitment-count` | session-id | Number of commitments |
| `get-conference-session` | conference-id, index | Session ID at index |
| `get-conference-count` | - | Total number of conferences |
| `get-session-count` | - | Total number of sessions |
| `is-voting-active` | conference-id | Boolean voting status |
| `get-conference-status` | conference-id | Conference status code (optional) |

## Data Structures

### Conference
```clarity
{
    organizer: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    status: uint,
    current-round: uint,
    max-rounds: uint,
    escrow-amount: uint,
    total-escrow: uint,
    session-count: uint,
    created-at: uint,
    voting-end-block: uint
}
```

### Session
```clarity
{
    conference-id: uint,
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    session-type: (string-ascii 20),
    duration-minutes: uint,
    votes: uint,
    is-scheduled: bool,
    time-slot: uint
}
```

### Escrow Deposit
```clarity
{
    amount: uint,
    deposited-at: uint,
    is-committed: bool,
    committed-sessions: (list 10 uint)
}
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_NOT_AUTHORIZED | Caller lacks permission for this action |
| u101 | ERR_CONFERENCE_NOT_FOUND | Conference ID does not exist |
| u102 | ERR_SESSION_NOT_FOUND | Session ID does not exist |
| u103 | ERR_VOTING_NOT_ACTIVE | Voting is not currently active |
| u104 | ERR_ALREADY_VOTED | User has already voted in this round |
| u105 | ERR_INSUFFICIENT_ESCROW | Escrow amount below minimum requirement |
| u106 | ERR_INVALID_ROUND | Invalid voting round number |
| u107 | ERR_CONFERENCE_EXISTS | Conference already exists |
| u108 | ERR_SESSION_EXISTS | Session already exists |
| u109 | ERR_ESCROW_LOCKED | Escrow cannot be withdrawn (committed) |
| u110 | ERR_INVALID_AMOUNT | Invalid amount specified |
| u111 | ERR_VOTING_CLOSED | Voting period has ended |
| u112 | ERR_ROUND_NOT_COMPLETE | Current round not yet complete |
| u113 | ERR_MAX_SESSIONS_REACHED | Maximum sessions limit reached |
| u114 | ERR_ALREADY_COMMITTED | Already committed to this session |
| u115 | ERR_NOT_COMMITTED | Not committed to this session |
| u116 | ERR_TRANSFER_FAILED | STX transfer failed |

## Deployment Guide

### Local Development (Clarinet)

1. Start the Clarinet console:
```bash
cd AgendaVote_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`.

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/?chain=testnet).

### Mainnet Deployment

1. Ensure thorough testing on testnet before mainnet deployment.

2. Configure `settings/Mainnet.toml` with your deployment wallet.

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify on the [Stacks Explorer](https://explorer.stacks.co/).

## Security Notes

### Access Control
- Conference management functions (start-voting, advance-round, finalize, complete, schedule-session) are restricted to the conference organizer only.
- The contract owner is set at deployment time and cannot be changed.

### Escrow Safety
- Escrow funds are locked when a participant commits to sessions.
- Withdrawal is only possible if:
  - The participant has not committed to any sessions, OR
  - The conference status is COMPLETED
- STX transfers use the standard `stx-transfer?` function with proper error handling.

### Voting Integrity
- Each participant can only vote once per session per round.
- Voting is time-bounded by the `voting-end-block`.
- Vote weights must be positive (greater than 0).

### Input Validation
- Maximum sessions per conference: 50
- Maximum voting rounds: 5
- String lengths are enforced (names: 100 chars, descriptions: 500 chars, session-type: 20 chars)

### Recommendations
1. Always verify the conference organizer address before participating.
2. Review the minimum escrow amount before depositing.
3. Understand that committed escrow is locked until conference completion.
4. Monitor voting deadlines through `is-voting-active` and `voting-end-block`.
5. Conduct thorough testing on testnet before mainnet deployment.

### Known Limitations
- The `withdraw-escrow` function has a bug in the `stx-transfer?` call where it passes `tx-sender` twice. This should be reviewed and fixed before production use.
- Session commitment tracking in `committed-sessions` list is not actively used in the commit function.

## License

This project is open source. Please check the repository for specific license information.

---

For questions, issues, or contributions, please open an issue or pull request on the project repository.
