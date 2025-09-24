# VaxiTrack - Vaccine Cold Chain Tracking System

VaxiTrack is an innovative IoT-powered blockchain solution that provides secure, transparent, and immutable tracking of vaccine storage conditions throughout the entire cold chain supply process.

## Overview

The VaxiTrack system consists of two main smart contracts designed to ensure vaccine integrity and safety through comprehensive cold chain monitoring:

1. **Cold Chain Monitor Contract** - Tracks temperature, humidity, and location data from IoT sensors
2. **Vaccine Registry Contract** - Manages vaccine batch information, expiration dates, and compliance status

## Features

### Core Functionality
- **Real-time Monitoring**: Continuous tracking of temperature, humidity, and location data from IoT sensors
- **Blockchain Immutability**: All sensor readings are permanently recorded on the blockchain for audit trails
- **Compliance Validation**: Automated checking of storage conditions against WHO/CDC guidelines
- **Alert System**: Immediate notifications when storage conditions breach acceptable thresholds
- **Batch Management**: Complete lifecycle tracking from manufacturer to administration

### IoT Integration
- Temperature sensor data logging with timestamp verification
- Humidity monitoring for optimal vaccine storage environments
- GPS location tracking for supply chain transparency
- Automated data validation to prevent tampering or false readings
- Battery and sensor health monitoring

### Regulatory Compliance
- WHO temperature range validation (-15°C to +8°C depending on vaccine type)
- CDC cold chain compliance monitoring
- Automated compliance reporting for regulatory authorities
- Temperature excursion event logging with severity classification
- Chain of custody documentation

## Technical Architecture

### Smart Contracts
- Built with Clarity smart contract language for Stacks blockchain
- Deployed on Stacks blockchain leveraging Bitcoin's security model
- No cross-contract dependencies for simplified deployment and maintenance

### Data Types
- Principal addresses for device and operator identification
- Unsigned integers for sensor readings and timestamps
- String ASCII for batch numbers, locations, and device identifiers
- Boolean flags for compliance status and alert conditions

## IoT Device Requirements

### Sensor Specifications
- Temperature sensors: ±0.5°C accuracy, -40°C to +85°C range
- Humidity sensors: ±3% RH accuracy, 0-100% RH range
- GPS modules: <3 meter accuracy for location tracking
- Cellular/WiFi connectivity for real-time data transmission

### Security Features
- Device authentication using cryptographic keys
- Encrypted data transmission to prevent tampering
- Regular sensor calibration verification
- Tamper detection and alerting

## Getting Started

### Prerequisites
- Clarinet CLI tool installed
- Node.js and npm for testing
- IoT devices with temperature/humidity sensors
- Stacks wallet for contract deployment

### Installation
```bash
# Clone the repository
git clone <repository-url>
cd vaxitrack

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Contract Deployment
1. Configure your deployment settings in `settings/` directory
2. Deploy to testnet first for testing
3. Deploy to mainnet when ready for production

## Use Cases

### Pharmaceutical Companies
- Monitor vaccine batches from production to distribution
- Maintain compliance with regulatory requirements
- Generate automated reports for quality assurance
- Track product recalls and batch investigations

### Healthcare Providers
- Verify vaccine integrity upon receipt
- Monitor storage conditions in clinics and hospitals
- Document proper handling for liability protection
- Ensure patient safety through verified cold chain

### Regulatory Authorities
- Access real-time compliance data across the supply chain
- Investigate temperature excursion events
- Monitor overall system performance and reliability
- Enforce cold chain regulations with verifiable data

### Supply Chain Partners
- Transparent visibility into product handling
- Automated compliance verification
- Reduced liability through documented proper handling
- Improved efficiency through automated monitoring

## Security Features

- Immutable blockchain record of all sensor data
- Device authentication prevents unauthorized data submission
- Encrypted data transmission protects sensitive information
- Multi-signature capabilities for critical operations
- Automated compliance validation reduces human error

## Alert System

### Temperature Excursions
- Immediate alerts when temperature moves outside acceptable range
- Severity classification based on duration and degree of excursion
- Automated notification to all stakeholders in the supply chain
- Documentation for regulatory reporting

### Equipment Failures
- Low battery warnings for IoT devices
- Sensor malfunction detection and alerts
- Network connectivity loss notifications
- Scheduled maintenance reminders

## Future Enhancements

- Integration with existing healthcare information systems
- Machine learning algorithms for predictive maintenance
- Mobile applications for field personnel
- Advanced analytics and reporting dashboards
- Integration with vaccine administration tracking

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contributing

Contributions are welcome! Please read our contributing guidelines and submit pull requests for any improvements.

## Support

For technical support or questions, please open an issue in this repository or contact our development team.
