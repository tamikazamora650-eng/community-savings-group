
A blockchain-based cooperative savings and loan system that brings traditional thrift societies onto the Stacks blockchain. This smart contract digitizes the concept of rotating savings and credit associations (ROSCAs) and accumulating savings and credit associations (ASCAs), enabling community members to pool resources, contribute regularly, and access loans backed by their collective savings.

## Overview

The Community Savings Group contract allows users to create and participate in digital savings circles where members contribute a fixed amount regularly. Members can take turns receiving payouts, request loans against the group's treasury, and earn rewards for consistent participation. The system maintains transparency through on-chain records while preserving the communal trust model of traditional savings groups.

## Core Features

### Group Management
- Create savings groups with customizable parameters (contribution amount, cycle duration, member limits)
- Join existing groups as a member
- Track group status and membership
- Automated cycle progression

### Contribution System
- Regular member contributions to group treasury
- Contribution tracking and verification
- Missed contribution penalties
- Contribution history per member

### Payout Distribution
- Round-robin payout system where members take turns receiving accumulated funds
- Fair distribution algorithm
- Payout claim verification
- Cycle completion tracking

### Loan Mechanism
- Members can request loans from group treasury
- Loan approval through member voting
- Interest calculation on borrowed amounts
- Loan repayment tracking with penalties for defaults
- Collateral requirements based on contribution history

### Reputation System
- Member reliability scores based on contribution consistency
- Loan repayment history tracking
- Voting power weighted by reputation
- Penalty system for missed contributions and loan defaults

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Token Standard**: Native STX for contributions and payouts
- **Access Control**: Group-based permissions with member roles

## Project Structure

```
community-savings-group/
├── contracts/
│   └── savings-group.clar          # Main contract
├── tests/
│   └── savings-group.test.ts       # Test suite
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
│   ├── pr-description.md
│   ├── pr-title.txt
│   └── commit-message.txt
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation

1. Clone the repository
2. Navigate to project directory
3. Run `clarinet check` to verify contract syntax
4. Run `clarinet test` to execute test suite

### Usage

#### Creating a Group
```clarity
(contract-call? .savings-group create-group 
    u1000000      ;; contribution amount (1 STX in micro-STX)
    u30           ;; cycle duration in blocks
    u10           ;; maximum members
    "Monthly Savers")
```

#### Joining a Group
```clarity
(contract-call? .savings-group join-group u1)
```

#### Making a Contribution
```clarity
(contract-call? .savings-group contribute u1 u1000000)
```

#### Requesting a Loan
```clarity
(contract-call? .savings-group request-loan u1 u5000000 u100)
```

## Security Considerations

- All financial transactions are transparent and recorded on-chain
- Member contributions are locked until eligible for withdrawal
- Loan approval requires group consensus
- Default penalties discourage bad actors
- Group creator has admin privileges for critical operations

## Future Enhancements

- Multi-token support beyond STX
- Dynamic contribution amounts
- Emergency withdrawal mechanisms
- Inter-group lending
- Governance token for voting rights
- Insurance pool for defaults

## License

MIT License

## Contributing

Contributions welcome. Please ensure all tests pass before submitting pull requests.

## Contact

For questions or support, please open an issue in the repository.
