# LegalSecure

A specialized escrow smart contract for legal service payments on the Stacks blockchain, securing tokenized STX funds until case resolution or service delivery confirmation.

## Overview

LegalSecure provides a trustless escrow system designed specifically for legal services. It enables clients to securely deposit funds that are held until their attorney confirms service delivery, with built-in dispute resolution mechanisms and refund capabilities.

## Features

- **Secure Escrow Management**: Create, fund, and manage escrow agreements between clients and attorneys
- **Multi-Stage Workflow**: Supports complete lifecycle from creation through funding, delivery, and completion
- **Dispute Resolution**: Built-in dispute raising and resolution system with contract owner arbitration
- **Flexible Refunds**: Attorneys can initiate refunds; disputes can be resolved in favor of either party
- **Cancellation Support**: Unfunded escrows can be cancelled by the client
- **Status Tracking**: Comprehensive status system tracking escrow state throughout its lifecycle
- **Read-Only Queries**: Multiple helper functions to query escrow state and participant information

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Contract Version**: 1.0.0
- **Token**: STX (native Stacks token)

### Escrow Status Codes

| Code | Status | Description |
|------|--------|-------------|
| 1 | Created | Escrow created, awaiting funding |
| 2 | Funded | Client has deposited STX |
| 3 | Delivered | Attorney marked service as delivered |
| 4 | Completed | Client confirmed, funds released to attorney |
| 5 | Disputed | Dispute raised, awaiting resolution |
| 6 | Refunded | Funds returned to client |
| 7 | Cancelled | Escrow cancelled before funding |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller not authorized for this action |
| u101 | ERR-ESCROW-NOT-FOUND | Escrow ID does not exist |
| u102 | ERR-ESCROW-ALREADY-EXISTS | Escrow already exists |
| u103 | ERR-INVALID-AMOUNT | Amount must be greater than zero |
| u104 | ERR-ESCROW-NOT-FUNDED | Escrow has not been funded |
| u105 | ERR-ESCROW-ALREADY-RESOLVED | Escrow already resolved |
| u106 | ERR-INVALID-STATUS | Invalid status for this operation |
| u107 | ERR-TRANSFER-FAILED | STX transfer failed |
| u108 | ERR-DISPUTE-EXISTS | Dispute already exists for this escrow |
| u109 | ERR-NO-DISPUTE | No dispute exists for this escrow |
| u110 | ERR-SAME-PARTY | Client and attorney cannot be the same |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (latest version)
- [Stacks CLI](https://docs.stacks.co/docs/cli) (optional, for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd LegalSecure
```

2. Install dependencies and verify setup:
```bash
cd LegalSecure_contract
clarinet check
```

3. Run tests:
```bash
clarinet test
```

4. Launch local console for testing:
```bash
clarinet console
```

## Usage Examples

### Creating an Escrow

The client creates an escrow agreement specifying the attorney, amount, and case description:

```clarity
;; Client creates escrow for 1000 STX
(contract-call? .LegalSecure create-escrow
    'SP2ATTORNEY...
    u1000000000  ;; Amount in microSTX (1000 STX)
    u"Real estate closing - 123 Main St property transfer"
)
;; Returns: (ok u0) - escrow ID
```

### Funding an Escrow

The client funds the escrow with STX:

```clarity
;; Client funds escrow ID 0
(contract-call? .LegalSecure fund-escrow u0)
;; Returns: (ok true)
```

### Marking Service as Delivered

The attorney marks the service as delivered:

```clarity
;; Attorney marks delivery
(contract-call? .LegalSecure mark-delivered u0)
;; Returns: (ok true)
```

### Confirming Completion

The client confirms completion, releasing funds to the attorney:

```clarity
;; Client confirms and releases funds
(contract-call? .LegalSecure confirm-completion u0)
;; Returns: (ok true)
```

### Raising a Dispute

Either party can raise a dispute on a funded or delivered escrow:

```clarity
;; Client or attorney raises dispute
(contract-call? .LegalSecure raise-dispute
    u0
    u"Services not delivered as specified in agreement"
)
;; Returns: (ok true)
```

### Resolving a Dispute

The contract owner resolves disputes:

```clarity
;; Release to attorney (true) or refund to client (false)
(contract-call? .LegalSecure resolve-dispute u0 true)
;; Returns: (ok true)
```

### Initiating a Refund

The attorney can voluntarily refund the client:

```clarity
;; Attorney initiates refund
(contract-call? .LegalSecure initiate-refund u0)
;; Returns: (ok true)
```

### Cancelling an Escrow

The client can cancel an unfunded escrow:

```clarity
;; Client cancels before funding
(contract-call? .LegalSecure cancel-escrow u0)
;; Returns: (ok true)
```

### Querying Escrow Data

```clarity
;; Get escrow details
(contract-call? .LegalSecure get-escrow u0)

;; Get dispute details
(contract-call? .LegalSecure get-dispute u0)

;; Get total escrow count
(contract-call? .LegalSecure get-escrow-count)

;; Check if escrow is active
(contract-call? .LegalSecure is-escrow-active u0)

;; Check if address is party to escrow
(contract-call? .LegalSecure is-party u0 'SP2CLIENT...)

;; Get status name from code
(contract-call? .LegalSecure get-status-name u2)
;; Returns: "funded"
```

## Contract Functions Documentation

### Public Functions

#### create-escrow
```clarity
(define-public (create-escrow (attorney principal) (amount uint) (case-description (string-utf8 256))))
```
Creates a new escrow agreement. Called by the client.
- **Parameters**: Attorney's principal, amount in microSTX, case description (max 256 UTF-8 chars)
- **Returns**: `(ok uint)` - the escrow ID
- **Authorization**: Any user can create (becomes the client)

#### fund-escrow
```clarity
(define-public (fund-escrow (escrow-id uint)))
```
Funds the escrow with STX tokens.
- **Parameters**: Escrow ID
- **Returns**: `(ok true)` on success
- **Authorization**: Client only
- **Requirements**: Escrow must be in "created" status

#### mark-delivered
```clarity
(define-public (mark-delivered (escrow-id uint)))
```
Marks the legal service as delivered.
- **Parameters**: Escrow ID
- **Returns**: `(ok true)` on success
- **Authorization**: Attorney only
- **Requirements**: Escrow must be in "funded" status

#### confirm-completion
```clarity
(define-public (confirm-completion (escrow-id uint)))
```
Confirms service completion and releases funds to attorney.
- **Parameters**: Escrow ID
- **Returns**: `(ok true)` on success
- **Authorization**: Client only
- **Requirements**: Escrow must be in "delivered" status

#### raise-dispute
```clarity
(define-public (raise-dispute (escrow-id uint) (reason (string-utf8 256))))
```
Raises a dispute on an escrow.
- **Parameters**: Escrow ID, dispute reason (max 256 UTF-8 chars)
- **Returns**: `(ok true)` on success
- **Authorization**: Client or attorney
- **Requirements**: Escrow must be "funded" or "delivered", no existing dispute

#### resolve-dispute
```clarity
(define-public (resolve-dispute (escrow-id uint) (release-to-attorney bool)))
```
Resolves a dispute by releasing funds to attorney or refunding client.
- **Parameters**: Escrow ID, boolean (true = release to attorney, false = refund client)
- **Returns**: `(ok true)` on success
- **Authorization**: Contract owner only
- **Requirements**: Escrow must be in "disputed" status

#### cancel-escrow
```clarity
(define-public (cancel-escrow (escrow-id uint)))
```
Cancels an escrow before funding.
- **Parameters**: Escrow ID
- **Returns**: `(ok true)` on success
- **Authorization**: Client only
- **Requirements**: Escrow must be in "created" status

#### initiate-refund
```clarity
(define-public (initiate-refund (escrow-id uint)))
```
Attorney voluntarily refunds the client.
- **Parameters**: Escrow ID
- **Returns**: `(ok true)` on success
- **Authorization**: Attorney only
- **Requirements**: Escrow must be "funded" or "delivered"

### Read-Only Functions

#### get-escrow
```clarity
(define-read-only (get-escrow (escrow-id uint)))
```
Returns escrow details including client, attorney, amount, status, and timestamps.

#### get-dispute
```clarity
(define-read-only (get-dispute (escrow-id uint)))
```
Returns dispute details including who raised it, reason, and timestamp.

#### get-escrow-count
```clarity
(define-read-only (get-escrow-count))
```
Returns total number of escrows created.

#### is-escrow-active
```clarity
(define-read-only (is-escrow-active (escrow-id uint)))
```
Returns true if escrow is in funded, delivered, or disputed status.

#### get-status-name
```clarity
(define-read-only (get-status-name (status uint)))
```
Returns human-readable status name from status code.

#### is-party
```clarity
(define-read-only (is-party (escrow-id uint) (caller principal)))
```
Returns true if the given principal is the client or attorney for the escrow.

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks wallet and ensure you have testnet STX

2. Deploy using Clarinet:
```bash
cd LegalSecure_contract
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Or deploy using Stacks CLI:
```bash
stx deploy_contract LegalSecure_contract/contracts/LegalSecure.clar LegalSecure --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

### Post-Deployment

After deployment, note the contract address. Users will interact with the contract using:
```
<deployer-address>.LegalSecure
```

## Security Notes

### Access Control
- **Contract Owner**: Only the deploying address can resolve disputes. This is set at deployment time and cannot be changed.
- **Client Authorization**: Only the client can fund escrows, confirm completion, and cancel unfunded escrows.
- **Attorney Authorization**: Only the attorney can mark delivery and initiate refunds.
- **Party Validation**: Client and attorney must be different addresses.

### Fund Safety
- Funds are held in the contract until explicitly released through proper workflow.
- STX transfers use Clarity's native `stx-transfer?` ensuring atomic operations.
- Failed transfers will revert the entire transaction.

### Status Guards
- All state-changing functions verify the escrow is in the correct status before proceeding.
- Status transitions follow a defined workflow preventing invalid state changes.

### Dispute Mechanism
- Disputes can only be raised on active escrows (funded or delivered).
- Only one dispute can exist per escrow.
- Contract owner serves as arbiter for dispute resolution.

### Considerations
- The contract owner has significant power to resolve disputes. For production use, consider implementing a multi-sig or DAO governance for dispute resolution.
- Case descriptions are stored on-chain and are publicly visible. Do not include sensitive information.
- There is no time-lock mechanism; funds can remain in escrow indefinitely until resolved.
- The contract does not support partial refunds or split payments.

### Audit Recommendations
Before mainnet deployment with significant funds:
- Conduct a professional security audit
- Perform extensive testnet testing
- Consider adding time-lock mechanisms for long-running escrows
- Evaluate multi-signature requirements for dispute resolution

## Project Structure

```
LegalSecure/
├── README.md
└── LegalSecure_contract/
    ├── Clarinet.toml
    ├── contracts/
    │   └── LegalSecure.clar
    └── tests/
        └── (test files)
```

## License

[Add your license here]

## Contributing

[Add contribution guidelines here]
