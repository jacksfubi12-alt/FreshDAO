
## Overview

FreshDAO is a decentralized autonomous organization (DAO) that facilitates direct farmer-to-consumer sales through a transparent, blockchain-based marketplace. Our platform eliminates intermediaries, ensuring farmers receive fair prices while consumers get fresh, traceable produce.

## System Architecture

The FreshDAO platform consists of two main smart contracts:

### 1. Farmer Marketplace Contract (`farmer-marketplace.clar`)
- **Farmer Registration**: Secure farmer onboarding with verification requirements
- **Product Management**: Farmers can list, update, and manage their products
- **Order Processing**: Direct consumer-to-farmer transactions
- **Quality Tracking**: Product quality ratings and farmer reputation system
- **Payment Processing**: Secure STX-based payments with escrow functionality

### 2. DAO Governance Contract (`dao-governance.clar`)
- **Proposal System**: Community-driven governance proposals
- **Voting Mechanism**: Token-weighted voting for DAO decisions
- **Farmer Verification**: Community verification of new farmers
- **Policy Management**: Dynamic marketplace policies and fee structures
- **Treasury Management**: DAO treasury operations and fund allocation

## Key Features

### 🚜 For Farmers
- **Direct Sales**: Sell directly to consumers without middlemen
- **Fair Pricing**: Set your own prices and keep more profits
- **Reputation Building**: Build trust through transparent ratings
- **Product Showcase**: Detailed product listings with descriptions
- **Secure Payments**: Guaranteed payments through smart contracts

### 🛒 For Consumers
- **Fresh Produce**: Access to fresh, local farm products
- **Traceability**: Know exactly where your food comes from
- **Quality Assurance**: Rate and review products and farmers
- **Direct Communication**: Connect directly with farmers
- **Secure Transactions**: Protected payments and delivery tracking

### 🏛️ For the Community
- **Governance Rights**: Vote on platform policies and changes
- **Farmer Verification**: Help verify and approve new farmers
- **Fee Setting**: Collectively decide on marketplace fees
- **Dispute Resolution**: Community-driven dispute resolution
- **Treasury Control**: Manage DAO funds and allocations

## Smart Contract Functions

### Farmer Marketplace Functions
- `register-farmer`: Register as a verified farmer
- `add-product`: List a new product for sale
- `update-product`: Modify existing product details
- `place-order`: Place an order for products
- `complete-order`: Mark order as completed
- `rate-farmer`: Rate farmer performance
- `update-farmer-status`: Admin function to verify farmers

### DAO Governance Functions
- `create-proposal`: Submit governance proposals
- `vote-on-proposal`: Vote on active proposals
- `execute-proposal`: Execute passed proposals
- `verify-farmer-vote`: Vote to verify new farmers
- `update-marketplace-fee`: Update platform fees
- `withdraw-from-treasury`: Treasury fund withdrawals

## Data Structures

### Farmer Profile
```clarity
{
  owner: principal,
  name: (string-ascii 50),
  location: (string-ascii 100),
  certification: (string-ascii 50),
  verified: bool,
  rating: uint,
  total-orders: uint,
  registration-block: uint
}
```

### Product Listing
```clarity
{
  farmer: principal,
  name: (string-ascii 50),
  description: (string-ascii 200),
  price: uint,
  quantity: uint,
  category: (string-ascii 30),
  organic: bool,
  harvest-date: uint,
  active: bool
}
```

### Order
```clarity
{
  id: uint,
  buyer: principal,
  farmer: principal,
  product-id: uint,
  quantity: uint,
  total-price: uint,
  status: (string-ascii 20),
  order-block: uint
}
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet with STX tokens
- Basic understanding of Clarity smart contracts

### Installation
1. Clone the repository:
   ```bash
   git clone <repository-url>
   cd FreshDAO
   ```

2. Install dependencies:
   ```bash
   npm install
   ```

3. Check contract syntax:
   ```bash
   clarinet check
   ```

4. Run tests:
   ```bash
   clarinet test
   ```

### Deployment
1. Configure your deployment settings in `settings/`
2. Deploy to testnet:
   ```bash
   clarinet deploy --testnet
   ```

## Usage Examples

### Registering as a Farmer
```clarity
(contract-call? .farmer-marketplace register-farmer 
  "Green Valley Farm" 
  "Vermont, USA" 
  "USDA Organic")
```

### Listing a Product
```clarity
(contract-call? .farmer-marketplace add-product 
  "Fresh Tomatoes" 
  "Organic heirloom tomatoes, locally grown" 
  u500 
  u100 
  "Vegetables" 
  true 
  u12345)
```

### Placing an Order
```clarity
(contract-call? .farmer-marketplace place-order u1 u5)
```

### Creating a Governance Proposal
```clarity
(contract-call? .dao-governance create-proposal 
  "Reduce marketplace fees to 2%" 
  "fee-reduction" 
  u144)
```

## Economic Model

### Marketplace Fees
- **Base Fee**: 3% of transaction value
- **DAO Vote Adjustable**: Community can vote to change fees
- **Fee Distribution**: 
  - 60% to farmers as incentives
  - 30% to DAO treasury
  - 10% to platform maintenance

### Governance Tokens
- Earned through:
  - Farmer participation and good ratings
  - Consumer purchases and reviews
  - Community governance participation
- Used for:
  - Voting on proposals
  - Farmer verification
  - Policy decisions

## Roadmap

### Phase 1 (Current)
- ✅ Core marketplace functionality
- ✅ Basic DAO governance
- ✅ Farmer registration and verification

### Phase 2 (Q1 2024)
- 🔄 Advanced dispute resolution
- 🔄 Multi-token payment support
- 🔄 Mobile application interface

### Phase 3 (Q2 2024)
- 📋 Supply chain tracking
- 📋 Integration with delivery services
- 📋 Advanced analytics dashboard

## Contributing

We welcome contributions from the community! Please read our contributing guidelines and submit pull requests for any improvements.

### Development Setup
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## Security

This project has been developed with security as a priority. However, smart contracts carry inherent risks. Please:
- Review the code thoroughly before using
- Start with small transactions
- Report any security concerns immediately

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

- **Website**: https://freshdao.org
- **Discord**: https://discord.gg/freshdao
- **Twitter**: @FreshDAO
- **Email**: support@freshdao.org

## Acknowledgments

- Stacks ecosystem for the robust blockchain platform
- Local farming communities for their invaluable feedback
- Open source contributors who made this project possible

---

**"Connecting farms to tables, one block at a time"** 🌱➡️🍽️