# StratavaultGovernance

A multi-layer governance engine for decentralized decision-making with screening, voting, and timelock security mechanisms.

## Overview

StratavaultGovernance is a Clarity smart contract that implements a robust governance framework for the Stacks blockchain. It enforces a structured proposal lifecycle with owner oversight, community voting, and mandatory security delays before execution.

## Features

### 🏛️ Multi-Layer Governance
- **Screening Phase**: Owner reviews and approves proposals before community voting
- **Voting Phase**: Community members vote for/against proposals (144 blocks ~1 day)
- **Timelock Phase**: Security delay period (72 blocks) before execution for emergency response
- **Execution Phase**: Approved proposals execute after timelock expires

### 🔒 Security
- Owner-only screening approval prevents spam
- Duplicate vote prevention using voter tracking
- Mandatory timelock delay prevents flash execute attacks
- Clear state machine prevents invalid transitions

### 📊 Vote Tracking
- Separate counters for for-votes and against-votes
- Simple majority rule: `for-votes > against-votes` = PASSED
- Voter history prevents double-voting

## Proposal States

| State | Value | Description |
|-------|-------|-------------|
| DRAFT | 0 | Initial state (reserved) |
| SCREENING | 1 | Awaiting owner approval |
| VOTING | 2 | Community voting in progress |
| TIMELOCK | 3 | Passed - waiting for execution delay |
| EXECUTED | 4 | Successfully executed |
| CANCELLED | 5 | Failed vote or rejected |

## Constants

```clarity
VOTING-DURATION:  144 blocks (~1 day on Stacks)
TIMELOCK-DELAY:   72 blocks (~12 hours on Stacks)
CONTRACT-OWNER:   tx-sender (deployer address)
