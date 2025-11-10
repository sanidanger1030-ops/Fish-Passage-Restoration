# Fish Passage Restoration

A blockchain-based system to quantify and reward barrier removals that increase aquatic connectivity and habitat access for fish populations.

## Overview

The Fish Passage Restoration project leverages blockchain technology to create a transparent, verifiable system for tracking and incentivizing the removal of barriers that impede fish migration and habitat access. By cataloging barriers, monitoring water conditions, measuring habitat improvements, and issuing restoration credits, this system creates economic incentives for ecological restoration.

## Problem Statement

Culverts, dams, and fish screens fragment river systems and prevent aquatic species from accessing critical spawning and rearing habitats. Traditional restoration efforts lack:
- Transparent tracking of barrier inventories
- Real-time environmental monitoring
- Quantifiable metrics for habitat improvements
- Financial incentives for restoration work
- Community engagement mechanisms

## Solution

This smart contract system provides:
- **Barrier Registry**: Comprehensive catalog of culverts, dams, and screens with passability assessments
- **Environmental Monitoring**: Integration with flow, temperature, and stage sensors near barriers
- **Habitat Metrics**: Quantification of connected stream miles and species occupancy gains
- **Economic Incentives**: Tokenized credits for verified restoration outcomes
- **Citizen Science**: Community-driven monitoring with rewards for observations and eDNA sampling

## Smart Contracts

### 1. Barrier Registry
Maintains a comprehensive database of aquatic barriers including:
- Barrier identification and location data
- Barrier type classification (culvert, dam, screen)
- Passability scores and condition assessments
- Historical modifications and restoration attempts
- Ownership and jurisdictional information

### 2. Hydrology Oracle
Provides real-time and historical environmental data:
- Flow regime measurements
- Water stage levels
- Temperature monitoring
- Seasonal variation tracking
- Data validation and quality control

### 3. Habitat Gain Metrics
Calculates and tracks restoration outcomes:
- Connected stream miles gained
- Available rearing habitat measurements
- Species occupancy and diversity metrics
- Population connectivity improvements
- Ecological value assessments

### 4. Restoration Credits
Manages the issuance and trading of restoration credits:
- Credit minting for verified access gains
- Survival improvement validation
- Credit transfer and trading mechanisms
- Retirement and burn functionality
- Audit trail for all credit transactions

### 5. Community Monitoring
Enables citizen science participation:
- Observation submission and validation
- eDNA sampling data collection
- Reward distribution for quality contributions
- Reputation system for observers
- Data quality verification mechanisms

## Technical Architecture

### Blockchain Platform
Built on Stacks blockchain using Clarity smart contracts for:
- Immutable record keeping
- Transparent verification
- Decentralized governance
- Secure token management

### Data Structure
Each contract maintains structured data maps and lists optimized for:
- Efficient querying
- Gas-optimized operations
- Scalable storage
- Cross-contract compatibility

### Access Control
Role-based permissions ensure:
- Admin functions are protected
- Data integrity is maintained
- Authorized actors can update records
- Transparent audit trails exist

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation
```bash
git clone <repository-url>
cd Fish-Passage-Restoration
npm install
```

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
```bash
clarinet deploy --network testnet
```

## Use Cases

### Restoration Organizations
- Track barrier removal projects
- Document habitat improvements
- Earn credits for verified outcomes
- Access funding through credit sales

### Government Agencies
- Maintain barrier inventories
- Monitor restoration progress
- Validate environmental improvements
- Allocate restoration funding efficiently

### Conservation Funders
- Purchase credits to support restoration
- Verify impact of funded projects
- Track return on conservation investment
- Support data-driven decision making

### Citizen Scientists
- Submit barrier observations
- Collect eDNA samples
- Earn rewards for contributions
- Participate in restoration monitoring

## Roadmap

**Phase 1: Core Infrastructure** (Q1 2025)
- Deploy barrier registry contract
- Launch hydrology oracle integration
- Establish initial habitat metrics

**Phase 2: Credit System** (Q2 2025)
- Implement restoration credit minting
- Create credit marketplace
- Develop validation protocols

**Phase 3: Community Engagement** (Q3 2025)
- Launch citizen science platform
- Deploy reward mechanisms
- Build mobile observation app

**Phase 4: Ecosystem Expansion** (Q4 2025)
- Integrate with regional databases
- Partner with restoration organizations
- Scale to multiple watersheds

## Contributing

We welcome contributions from:
- Smart contract developers
- Aquatic ecologists
- Hydrologists
- Conservation practitioners
- Community scientists

Please read CONTRIBUTING.md for details on our code of conduct and development process.

## License

This project is licensed under the MIT License - see LICENSE.md for details.

## Acknowledgments

- Aquatic restoration practitioners providing domain expertise
- Environmental monitoring equipment providers
- Blockchain technology community
- Citizen science volunteers

## Contact

For questions, suggestions, or collaboration opportunities:
- GitHub Issues: [Project Issues](https://github.com/ahmadlokogoma5-lang/Fish-Passage-Restoration/issues)
- Email: ahmadlokogoma5-lang@users.noreply.github.com

## References

- NOAA Fish Passage Engineering Guidelines
- American Fisheries Society Barrier Assessment Protocols
- Stream Habitat Restoration Guidelines
- Blockchain for Environmental Impact Verification

---

**Making waterways whole again, one barrier at a time.**
