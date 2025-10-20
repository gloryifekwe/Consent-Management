# Medical Consent Management Smart Contract

## Overview

A blockchain-based smart contract system for managing patient consent for medical procedures with cryptographic verification, immutable audit trails, and decentralized access control between patients and healthcare providers.

## Features

- Patient enrollment and registration
- Healthcare provider registration with credential verification
- Medical procedure catalog management
- Consent recording with expiration dates
- Consent revocation by patients
- Real-time consent verification
- Immutable audit trails
- Batch consent verification
- Emergency consent revocation for administrators
- Consent expiration warnings

## Architecture

### Core Components

#### 1. Patient Registry
Maintains records of all enrolled patients with:
- Unique patient ID
- Registration block height
- Account active status

#### 2. Provider Registry
Stores authorized healthcare provider information including:
- Unique provider ID
- Full name
- Medical license number
- Registration block height
- Authorization status

#### 3. Procedure Catalog
Database of medical procedures requiring consent:
- Procedure name and description
- Risk level rating (1-5)
- Creating provider
- Active status

#### 4. Consent Agreement Storage
Primary storage for consent records containing:
- Unique consent ID
- Current status (granted/revoked/expired)
- Grant and expiration block heights
- Optional notes and witness information

#### 5. Audit Trail
Chronological record of all consent state changes for compliance and verification.

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS (100)`: Access control violation
- `ERR-PATIENT-NOT-FOUND (101)`: Patient not registered
- `ERR-CONSENT-NOT-FOUND (102)`: Consent record does not exist
- `ERR-INVALID-PROCEDURE-ID (103)`: Invalid or inactive procedure
- `ERR-CONSENT-ALREADY-EXISTS (104)`: Duplicate consent attempt
- `ERR-CONSENT-EXPIRED (105)`: Consent has expired
- `ERR-INVALID-EXPIRY-TIME (106)`: Invalid expiration time specified
- `ERR-HEALTHCARE-PROVIDER-NOT-AUTHORIZED (107)`: Provider not authorized
- `ERR-INVALID-CONSENT-STATUS (108)`: Invalid consent state
- `ERR-PATIENT-ALREADY-REGISTERED (109)`: Patient already enrolled
- `ERR-PROVIDER-NOT-REGISTERED (110)`: Provider not in registry
- `ERR-INVALID-INPUT (111)`: Invalid input parameters
- `ERR-INVALID-STRING-LENGTH (112)`: String length validation failed

## Constants

### Consent Status Codes
- `consent-status-granted (1)`: Active consent
- `consent-status-revoked (2)`: Withdrawn consent
- `consent-status-expired (3)`: Expired consent

### Configuration
- `max-procedure-name-length`: 100 characters
- `minimum-consent-duration-blocks`: 86400 blocks
- `max-provider-name-length`: 50 characters
- `max-license-number-length`: 30 characters
- `max-description-length`: 500 characters
- `max-notes-length`: 200 characters
- `max-reason-length`: 100 characters

## Public Functions

### Patient Functions

#### enroll-new-patient
Registers a new patient in the system.

**Parameters:** None (uses tx-sender)

**Returns:** `(response uint uint)` - New patient ID on success

**Example:**
```clarity
(contract-call? .medical-consent enroll-new-patient)
```

#### record-patient-consent
Records patient consent for a specific procedure with a provider.

**Parameters:**
- `procedure-identifier` (uint): The procedure ID
- `provider-wallet-address` (principal): Provider's address
- `consent-duration-blocks` (uint): Duration in blocks
- `optional-consent-notes` (optional string-ascii 200): Additional notes
- `optional-witness-address` (optional principal): Witness address

**Returns:** `(response uint uint)` - New consent ID on success

#### withdraw-patient-consent
Allows patient to revoke previously granted consent.

**Parameters:**
- `procedure-identifier` (uint): The procedure ID
- `provider-wallet-address` (principal): Provider's address

**Returns:** `(response bool uint)` - True on success

### Provider Functions

#### define-new-medical-procedure
Creates a new medical procedure definition (provider-only).

**Parameters:**
- `procedure-name` (string-ascii 100): Procedure name
- `procedure-description` (string-ascii 500): Detailed description
- `risk-level-rating` (uint): Risk level 1-5

**Returns:** `(response uint uint)` - New procedure ID on success

### Administrator Functions

#### register-new-healthcare-provider
Registers a new healthcare provider (owner-only).

**Parameters:**
- `provider-wallet-address` (principal): Provider's wallet
- `provider-full-name` (string-ascii 50): Provider's name
- `medical-license-number` (string-ascii 30): License number

**Returns:** `(response uint uint)` - New provider ID on success

#### emergency-consent-revocation
Emergency revocation of consent (owner-only).

**Parameters:**
- `patient-wallet-address` (principal): Patient's address
- `procedure-identifier` (uint): Procedure ID
- `provider-wallet-address` (principal): Provider's address
- `revocation-reason` (string-ascii 100): Reason for revocation

**Returns:** `(response bool uint)` - True on success

#### revoke-provider-authorization
Removes authorization from a provider (owner-only).

**Parameters:**
- `provider-wallet-address` (principal): Provider to revoke

**Returns:** `(response bool uint)` - True on success

## Read-Only Functions

### check-consent-validity
Verifies if valid active consent exists.

**Parameters:**
- `patient-wallet-address` (principal)
- `procedure-identifier` (uint)
- `provider-wallet-address` (principal)

**Returns:** `(response bool uint)` - True if consent is valid

### lookup-patient-information
Retrieves patient registration data.

**Parameters:**
- `patient-wallet-address` (principal)

**Returns:** Patient record or none

### lookup-provider-information
Retrieves provider credentials and status.

**Parameters:**
- `provider-wallet-address` (principal)

**Returns:** Provider record or none

### lookup-procedure-information
Retrieves procedure details.

**Parameters:**
- `procedure-identifier` (uint)

**Returns:** Procedure record or none

### lookup-consent-agreement
Retrieves consent agreement details (with privacy controls).

**Parameters:**
- `patient-wallet-address` (principal)
- `procedure-identifier` (uint)
- `provider-wallet-address` (principal)

**Returns:** `(response (optional {...}) uint)` - Consent details if authorized

### lookup-consent-audit-record
Retrieves historical audit record.

**Parameters:**
- `consent-unique-id` (uint)

**Returns:** Audit record or none

### check-consent-expiration-warning
Checks if consent is approaching expiration.

**Parameters:**
- `patient-wallet-address` (principal)
- `procedure-identifier` (uint)
- `provider-wallet-address` (principal)
- `warning-blocks-threshold` (uint)

**Returns:** `(response bool uint)` - True if within warning period

### verify-batch-consent-validity
Verifies consent for multiple procedures.

**Parameters:**
- `patient-wallet-address` (principal)
- `procedure-identifier-list` (list 10 uint)
- `provider-wallet-address` (principal)

**Returns:** `(response (list 10 bool) (list 0))` - List of validity statuses

## Usage Examples

### Patient Enrollment
```clarity
(contract-call? .medical-consent enroll-new-patient)
```

### Recording Consent
```clarity
(contract-call? .medical-consent record-patient-consent 
  u1 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  u144000 
  (some "Routine checkup consent") 
  none
)
```

### Checking Consent Validity
```clarity
(contract-call? .medical-consent check-consent-validity 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  u1 
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
)
```

### Revoking Consent
```clarity
(contract-call? .medical-consent withdraw-patient-consent 
  u1 
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
)
```

## Security Considerations

1. Only the contract owner can register healthcare providers
2. Patients have full control over their consent
3. All consent changes are recorded in an immutable audit trail
4. Principal address validation prevents invalid addresses
5. String length validation prevents overflow attacks
6. Emergency revocation available for critical situations
7. Privacy controls ensure only authorized parties can view consent details

## Compliance Features

- Immutable audit trails for regulatory compliance
- Time-stamped consent records
- Witness support for legal verification
- Expiration warnings to maintain valid consent
- Revocation tracking with reasons