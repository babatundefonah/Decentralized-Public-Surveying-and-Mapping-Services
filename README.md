# Decentralized Public Surveying and Mapping Services

A comprehensive blockchain-based system for managing public surveying and mapping services using Clarity smart contracts on the Stacks blockchain.

## System Overview

This system consists of five interconnected smart contracts that manage different aspects of public surveying and mapping:

### 1. Land Boundary Survey Verification Contract (`land-boundary-survey.clar`)
- Maintains accurate records of property boundaries and survey markers
- Verifies and stores boundary coordinates and measurements
- Tracks survey history and changes over time
- Manages surveyor certifications and permissions

### 2. Topographic Mapping Coordination Contract (`topographic-mapping.clar`)
- Creates and updates detailed topographic maps for construction and planning
- Manages elevation data and contour information
- Coordinates mapping projects and assignments
- Tracks mapping accuracy and quality metrics

### 3. Geographic Information System Management Contract (`gis-management.clar`)
- Maintains GIS databases for urban planning and emergency response
- Manages spatial data layers and metadata
- Provides data access controls and permissions
- Tracks data usage and analytics

### 4. Aerial Photography and Mapping Contract (`aerial-photography.clar`)
- Coordinates drone and satellite imagery for mapping and monitoring
- Manages flight schedules and airspace permissions
- Stores imagery metadata and quality assessments
- Tracks equipment and operator certifications

### 5. Survey Monument Maintenance Contract (`survey-monument.clar`)
- Preserves and maintains survey markers and reference points
- Tracks monument conditions and maintenance schedules
- Manages maintenance crew assignments and certifications
- Records monument history and modifications

## Key Features

- **Decentralized Data Management**: All surveying and mapping data is stored on-chain with cryptographic integrity
- **Access Control**: Role-based permissions for surveyors, administrators, and public access
- **Audit Trail**: Complete history of all changes and updates
- **Quality Assurance**: Built-in validation and verification mechanisms
- **Public Transparency**: Open access to public mapping data while protecting sensitive information

## Contract Architecture

Each contract follows a consistent pattern:
- Data structures for storing relevant information
- Access control mechanisms
- CRUD operations with proper validation
- Event logging for transparency
- Error handling with descriptive messages

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm for testing
- Basic understanding of Clarity smart contracts

### Installation

1. Clone the repository
2. Install dependencies: `npm install`
3. Run tests: `npm test`
4. Deploy contracts: `clarinet deploy`

### Usage

The contracts provide public functions for:
- Adding and updating survey data
- Querying mapping information
- Managing permissions and access
- Tracking maintenance and quality metrics

## Testing

The system includes comprehensive tests using Vitest:
- Unit tests for each contract function
- Integration tests for cross-contract interactions
- Edge case and error condition testing
- Performance and gas optimization tests

## Security Considerations

- All sensitive operations require proper authorization
- Input validation prevents malicious data injection
- Rate limiting prevents spam and abuse
- Audit logs provide complete traceability

## Contributing

Please read the PR-DETAILS.md file for information about contributing to this project.

## License

This project is licensed under the MIT License.
