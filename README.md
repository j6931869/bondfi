## Overview

BondFi enables governments and communities to issue, manage, and trade savings bonds as digital tokens. The platform facilitates transparent funding mechanisms for community projects while providing investors with secure, yield-generating assets.

## Features

### Core Functionality
- **Bond Issuance**: Government entities can issue bonds with specified terms
- **Bond Purchase**: Community members can buy bonds using STX tokens
- **Interest Accrual**: Automatic interest calculation and distribution
- **Bond Redemption**: Mature bonds can be redeemed for principal + interest
- **Secondary Trading**: Bonds can be transferred between holders
- **Governance**: Basic voting mechanisms for bond terms and project funding

### Bond Properties
- Fixed maturity periods
- Interest rates set by issuer
- Minimum and maximum investment amounts
- Community voting on bond proposals

## Smart Contract Architecture

The BondFi platform consists of a single comprehensive smart contract:

- `bondfi-core.clar` - Main contract handling all bond operations

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation

```bash
# Clone and setup
git clone <repository>
cd bondfi
npm install

# Check contracts
clarinet check

# Run tests
npm test
```

### Usage

1. **Issue a Bond**: Government creates a new bond offering
2. **Purchase Bonds**: Investors buy bond tokens with STX
3. **Earn Interest**: Interest accrues over time
4. **Redeem**: Mature bonds can be redeemed for full value

## Contract Functions

### Public Functions
- `issue-bond`: Create new bond offering
- `purchase-bond`: Buy bond tokens
- `redeem-bond`: Redeem mature bonds
- `transfer-bond`: Transfer bonds between holders
- `vote-on-proposal`: Vote on governance proposals

### Read-Only Functions
- `get-bond-info`: Retrieve bond details
- `get-user-bonds`: Get user's bond holdings
- `calculate-interest`: Calculate current bond value
- `get-bond-status`: Check bond maturity status

## Development

### Project Structure
```
bondfi/
├── contracts/
│   └── bondfi-core.clar
├── tests/
├── settings/
├── docs/
├── README.md
└── package.json
```

### Testing
Run comprehensive tests with:
```bash
clarinet test
```

### Deployment
Deploy to Stacks testnet:
```bash
clarinet deploy --testnet
```

## Security Considerations

- All bond operations are protected by proper authorization checks
- Interest calculations use safe arithmetic to prevent overflow
- Bond transfers require proper ownership verification
- Government issuer verification through principal checks

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make changes and add tests
4. Run `clarinet check` to validate
5. Submit a pull request

## License

MIT License - see LICENSE file for details