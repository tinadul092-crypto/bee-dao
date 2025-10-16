
## Overview

BeeDAO is a decentralized marketplace that connects farmers needing crop pollination services with beekeepers who have hives available for hire. This blockchain-based system ensures transparent, trustworthy transactions between agricultural producers and bee colony managers.

## How It Works

### For Beekeepers
1. **Register Hives**: Beekeepers register their hives on the platform, specifying:
   - Hive capacity (number of bees)
   - Health status and certifications
   - Available dates
   - Daily rental rates
   - Geographic location preferences

2. **Manage Availability**: Update hive availability and pricing in real-time
3. **Accept Bookings**: Receive notifications when farmers book their hives
4. **Get Paid**: Automatic payments upon successful completion of pollination services

### For Farmers
1. **Browse Hives**: Search available hives by location, capacity, and price
2. **Book Services**: Reserve hives for specific date ranges during bloom periods
3. **Make Payments**: Secure escrow payments that release upon service completion
4. **Rate & Review**: Provide feedback on pollination service quality

## Smart Contract Architecture

### Hive Registry Contract (`hive-registry.clar`)
- Manages hive registration and metadata
- Tracks hive availability schedules
- Handles beekeeper profiles and certifications
- Maintains hive health and capacity records

### Pollination Marketplace Contract (`pollination-marketplace.clar`)
- Manages booking requests and confirmations
- Handles escrow payments and releases
- Tracks service completion and disputes
- Manages farmer and beekeeper interactions

## Key Features

### 🔒 **Secure Escrow System**
- Funds are held in escrow until service completion
- Automated payment release based on agreed terms
- Dispute resolution mechanisms

### 📍 **Location-Based Matching**
- Farmers find hives in their geographic area
- Reduced transportation costs and bee stress
- Optimized pollination timing

### 🏆 **Reputation System**
- Ratings and reviews for both parties
- Performance history tracking
- Quality assurance mechanisms

### 📊 **Transparent Pricing**
- Market-driven pricing based on supply and demand
- Historical rate data for informed decisions
- No hidden fees or middleman markups

### 🌱 **Agricultural Integration**
- Crop-specific pollination requirements
- Bloom period scheduling
- Weather-dependent service adjustments

## Benefits

### For Farmers
- **Guaranteed Pollination**: Access to verified, healthy hives
- **Cost Transparency**: Clear pricing with no hidden fees
- **Quality Assurance**: Reputation-based beekeeper selection
- **Flexible Scheduling**: Book services when needed most

### For Beekeepers
- **Additional Revenue**: Monetize hive capacity during peak seasons
- **Efficient Utilization**: Maximize hive productivity
- **Direct Relationships**: Connect directly with farmers
- **Fair Compensation**: Market-rate payments without intermediaries

### For the Ecosystem
- **Enhanced Pollination**: Better crop yields through optimized bee services
- **Bee Colony Health**: Regular hive monitoring and care
- **Agricultural Sustainability**: Supporting both farming and beekeeping
- **Economic Efficiency**: Reduced transaction costs and improved matching

## Technical Specifications

- **Blockchain**: Stacks blockchain for Bitcoin-backed security
- **Smart Contract Language**: Clarity for predictable, safe execution
- **Payment System**: STX tokens for all transactions
- **Data Storage**: On-chain for critical data, decentralized storage for metadata

## Usage Examples

### Registering a Hive
```clarity
(contract-call? .hive-registry register-hive 
  { capacity: u50000,
    daily-rate: u100,
    location: "California Central Valley",
    health-cert: "USDA-2024-001" })
```

### Booking Pollination Services
```clarity
(contract-call? .pollination-marketplace create-booking
  u1 ;; hive-id
  u1711929600 ;; start-date (timestamp)
  u1712016000 ;; end-date (timestamp)
  u500 ;; payment amount
  "Almond orchard - 50 acres")
```

## Project Structure

```
bee-dao/
├── contracts/
│   ├── hive-registry.clar
│   └── pollination-marketplace.clar
├── tests/
│   ├── hive-registry_test.ts
│   └── pollination-marketplace_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

1. **Install Dependencies**
   ```bash
   npm install
   ```

2. **Check Contract Syntax**
   ```bash
   clarinet check
   ```

3. **Run Tests**
   ```bash
   clarinet test
   ```

4. **Deploy to Testnet**
   ```bash
   clarinet deploy --testnet
   ```

## Contributing

We welcome contributions from the community! Please read our contributing guidelines and submit pull requests for any improvements.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions, issues, or support, please contact our development team or create an issue in this repository.

---

*BeeDAO: Connecting agriculture and apiculture through blockchain technology* 🌾🐝