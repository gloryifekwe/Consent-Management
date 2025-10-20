;; Medical Consent Management Smart Contract
;; A blockchain-based system for managing patient consent for medical procedures with cryptographic
;; verification, immutable audit trails, and decentralized access control between patients and healthcare providers

;; Error codes for access control violations
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PATIENT-NOT-FOUND (err u101))
(define-constant ERR-CONSENT-NOT-FOUND (err u102))
(define-constant ERR-INVALID-PROCEDURE-ID (err u103))
(define-constant ERR-CONSENT-ALREADY-EXISTS (err u104))
(define-constant ERR-CONSENT-EXPIRED (err u105))
(define-constant ERR-INVALID-EXPIRY-TIME (err u106))
(define-constant ERR-HEALTHCARE-PROVIDER-NOT-AUTHORIZED (err u107))
(define-constant ERR-INVALID-CONSENT-STATUS (err u108))
(define-constant ERR-PATIENT-ALREADY-REGISTERED (err u109))
(define-constant ERR-PROVIDER-NOT-REGISTERED (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-INVALID-STRING-LENGTH (err u112))

;; Status codes representing different consent states
(define-constant consent-status-granted u1)
(define-constant consent-status-revoked u2)
(define-constant consent-status-expired u3)

;; System configuration and security settings
(define-constant contract-owner tx-sender)
(define-constant max-procedure-name-length u100)
(define-constant minimum-consent-duration-blocks u86400)
(define-constant max-provider-name-length u50)
(define-constant max-license-number-length u30)
(define-constant max-description-length u500)
(define-constant max-notes-length u200)
(define-constant max-reason-length u100)

;; Registry of all registered patients with their enrollment status
(define-map patient-registry
  principal
  {
    unique-patient-id: uint,
    registration-block-height: uint,
    account-active: bool
  }
)

;; Registry of authorized healthcare providers with credentials
(define-map provider-registry
  principal
  {
    unique-provider-id: uint,
    provider-full-name: (string-ascii 50),
    medical-license-number: (string-ascii 30),
    registration-block-height: uint,
    authorization-active: bool
  }
)

;; Catalog of medical procedures requiring patient consent
(define-map procedure-catalog
  uint
  {
    procedure-name: (string-ascii 100),
    procedure-description: (string-ascii 500),
    procedure-risk-level: uint,
    created-by-provider: principal,
    creation-block-height: uint,
    procedure-active: bool
  }
)

;; Primary storage for consent agreements between patients and providers
(define-map consent-agreement-storage
  {patient-address: principal, procedure-identifier: uint, provider-address: principal}
  {
    unique-consent-id: uint,
    current-consent-status: uint,
    consent-granted-block: uint,
    consent-expiration-block: uint,
    consent-revoked-block: (optional uint),
    consent-notes: (optional (string-ascii 200)),
    consent-witness: (optional principal)
  }
)

;; Chronological audit trail of all consent state changes
(define-map consent-audit-trail
  uint
  {
    patient-address: principal,
    procedure-identifier: uint,
    provider-address: principal,
    action-performed: (string-ascii 20),
    action-block-height: uint,
    previous-consent-status: (optional uint)
  }
)

;; Sequential ID generators for unique record identification
(define-data-var patient-id-counter uint u1)
(define-data-var provider-id-counter uint u1)
(define-data-var procedure-id-counter uint u1)
(define-data-var consent-id-counter uint u1)

;; Validates that a string does not exceed specified maximum length
(define-private (validate-string-max-length (input-string (string-ascii 500)) (maximum-length uint))
  (<= (len input-string) maximum-length)
)

;; Checks if a string contains at least one character
(define-private (validate-string-not-empty (input-string (string-ascii 500)))
  (> (len input-string) u0)
)

;; Validates provider name meets length and content requirements
(define-private (validate-provider-name-input (provider-name (string-ascii 50)))
  (and 
    (validate-string-not-empty provider-name)
    (validate-string-max-length provider-name max-provider-name-length)
  )
)

;; Validates medical license number format and length
(define-private (validate-license-number-input (license-number (string-ascii 30)))
  (and 
    (validate-string-not-empty license-number)
    (validate-string-max-length license-number max-license-number-length)
  )
)

;; Validates procedure name meets system requirements
(define-private (validate-procedure-name-input (procedure-name (string-ascii 100)))
  (and 
    (validate-string-not-empty procedure-name)
    (validate-string-max-length procedure-name max-procedure-name-length)
  )
)

;; Validates procedure description length and content
(define-private (validate-procedure-description-input (description-text (string-ascii 500)))
  (and 
    (validate-string-not-empty description-text)
    (validate-string-max-length description-text max-description-length)
  )
)

;; Validates optional consent notes if provided
(define-private (validate-consent-notes-input (notes-text (string-ascii 200)))
  (validate-string-max-length notes-text max-notes-length)
)

;; Validates reason text for administrative actions
(define-private (validate-reason-text-input (reason-text (string-ascii 100)))
  (and 
    (validate-string-not-empty reason-text)
    (validate-string-max-length reason-text max-reason-length)
  )
)

;; Ensures principal address is valid and not a default/zero address
(define-private (validate-principal-address (wallet-address principal))
  (not (is-eq wallet-address 'SP000000000000000000002Q6VF78))
)

;; Enrolls a new patient into the consent management system
(define-public (enroll-new-patient)
  (let (
    (caller-address tx-sender)
    (new-patient-id (var-get patient-id-counter))
  )
    (asserts! (validate-principal-address caller-address) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? patient-registry caller-address)) ERR-PATIENT-ALREADY-REGISTERED)
    
    (map-set patient-registry caller-address {
      unique-patient-id: new-patient-id,
      registration-block-height: block-height,
      account-active: true
    })
    
    (var-set patient-id-counter (+ new-patient-id u1))
    (ok new-patient-id)
  )
)

;; Registers a new healthcare provider with verification credentials
(define-public (register-new-healthcare-provider 
  (provider-wallet-address principal)
  (provider-full-name (string-ascii 50))
  (medical-license-number (string-ascii 30))
)
  (let (
    (new-provider-id (var-get provider-id-counter))
  )
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-principal-address provider-wallet-address) ERR-INVALID-INPUT)
    (asserts! (validate-provider-name-input provider-full-name) ERR-INVALID-STRING-LENGTH)
    (asserts! (validate-license-number-input medical-license-number) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-none (map-get? provider-registry provider-wallet-address)) ERR-PROVIDER-NOT-REGISTERED)
    
    (map-set provider-registry provider-wallet-address {
      unique-provider-id: new-provider-id,
      provider-full-name: provider-full-name,
      medical-license-number: medical-license-number,
      registration-block-height: block-height,
      authorization-active: true
    })
    
    (var-set provider-id-counter (+ new-provider-id u1))
    (ok new-provider-id)
  )
)

;; Creates a new medical procedure definition in the system catalog
(define-public (define-new-medical-procedure 
  (procedure-name (string-ascii 100))
  (procedure-description (string-ascii 500))
  (risk-level-rating uint)
)
  (let (
    (new-procedure-id (var-get procedure-id-counter))
    (caller-provider-data (map-get? provider-registry tx-sender))
  )
    (asserts! (validate-procedure-name-input procedure-name) ERR-INVALID-STRING-LENGTH)
    (asserts! (validate-procedure-description-input procedure-description) ERR-INVALID-STRING-LENGTH)
    (asserts! (and (>= risk-level-rating u1) (<= risk-level-rating u5)) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-some caller-provider-data) ERR-PROVIDER-NOT-REGISTERED)
    (asserts! (get authorization-active (unwrap-panic caller-provider-data)) ERR-HEALTHCARE-PROVIDER-NOT-AUTHORIZED)
    
    (map-set procedure-catalog new-procedure-id {
      procedure-name: procedure-name,
      procedure-description: procedure-description,
      procedure-risk-level: risk-level-rating,
      created-by-provider: tx-sender,
      creation-block-height: block-height,
      procedure-active: true
    })
    
    (var-set procedure-id-counter (+ new-procedure-id u1))
    (ok new-procedure-id)
  )
)

;; Records a patient's consent for a specific medical procedure with a provider
(define-public (record-patient-consent 
  (procedure-identifier uint)
  (provider-wallet-address principal)
  (consent-duration-blocks uint)
  (optional-consent-notes (optional (string-ascii 200)))
  (optional-witness-address (optional principal))
)
  (let (
    (patient-wallet-address tx-sender)
    (consent-lookup-key {patient-address: patient-wallet-address, procedure-identifier: procedure-identifier, provider-address: provider-wallet-address})
    (new-consent-id (var-get consent-id-counter))
    (calculated-expiry-block (+ block-height consent-duration-blocks))
    (patient-record (map-get? patient-registry patient-wallet-address))
    (provider-record (map-get? provider-registry provider-wallet-address))
    (procedure-record (map-get? procedure-catalog procedure-identifier))
  )
    (asserts! (> procedure-identifier u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address provider-wallet-address) ERR-INVALID-INPUT)
    (asserts! (>= consent-duration-blocks minimum-consent-duration-blocks) ERR-INVALID-EXPIRY-TIME)
    (asserts! (match optional-consent-notes
                some-notes (validate-consent-notes-input some-notes)
                true) ERR-INVALID-STRING-LENGTH)
    (asserts! (match optional-witness-address
                some-witness (validate-principal-address some-witness)
                true) ERR-INVALID-INPUT)
    (asserts! (is-some patient-record) ERR-PATIENT-NOT-FOUND)
    (asserts! (get account-active (unwrap-panic patient-record)) ERR-PATIENT-NOT-FOUND)
    (asserts! (is-some provider-record) ERR-PROVIDER-NOT-REGISTERED)
    (asserts! (get authorization-active (unwrap-panic provider-record)) ERR-HEALTHCARE-PROVIDER-NOT-AUTHORIZED)
    (asserts! (is-some procedure-record) ERR-INVALID-PROCEDURE-ID)
    (asserts! (get procedure-active (unwrap-panic procedure-record)) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-none (map-get? consent-agreement-storage consent-lookup-key)) ERR-CONSENT-ALREADY-EXISTS)
    
    (map-set consent-agreement-storage consent-lookup-key {
      unique-consent-id: new-consent-id,
      current-consent-status: consent-status-granted,
      consent-granted-block: block-height,
      consent-expiration-block: calculated-expiry-block,
      consent-revoked-block: none,
      consent-notes: optional-consent-notes,
      consent-witness: optional-witness-address
    })
    
    (map-set consent-audit-trail new-consent-id {
      patient-address: patient-wallet-address,
      procedure-identifier: procedure-identifier,
      provider-address: provider-wallet-address,
      action-performed: "granted",
      action-block-height: block-height,
      previous-consent-status: none
    })
    
    (var-set consent-id-counter (+ new-consent-id u1))
    (ok new-consent-id)
  )
)

;; Allows a patient to withdraw previously granted consent
(define-public (withdraw-patient-consent 
  (procedure-identifier uint)
  (provider-wallet-address principal)
)
  (let (
    (patient-wallet-address tx-sender)
    (consent-lookup-key {patient-address: patient-wallet-address, procedure-identifier: procedure-identifier, provider-address: provider-wallet-address})
    (existing-consent-record (map-get? consent-agreement-storage consent-lookup-key))
  )
    (asserts! (> procedure-identifier u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address provider-wallet-address) ERR-INVALID-INPUT)
    (asserts! (is-some existing-consent-record) ERR-CONSENT-NOT-FOUND)
    
    (let (
      (consent-details (unwrap-panic existing-consent-record))
      (consent-current-status (get current-consent-status consent-details))
      (consent-unique-id (get unique-consent-id consent-details))
    )
      (asserts! (is-eq consent-current-status consent-status-granted) ERR-INVALID-CONSENT-STATUS)
      
      (map-set consent-agreement-storage consent-lookup-key 
        (merge consent-details {
          current-consent-status: consent-status-revoked,
          consent-revoked-block: (some block-height)
        })
      )
      
      (map-set consent-audit-trail consent-unique-id {
        patient-address: patient-wallet-address,
        procedure-identifier: procedure-identifier,
        provider-address: provider-wallet-address,
        action-performed: "revoked",
        action-block-height: block-height,
        previous-consent-status: (some consent-current-status)
      })
      
      (ok true)
    )
  )
)

;; Verifies if a healthcare provider has valid active consent from a patient
(define-read-only (check-consent-validity 
  (patient-wallet-address principal)
  (procedure-identifier uint)
  (provider-wallet-address principal)
)
  (let (
    (consent-lookup-key {patient-address: patient-wallet-address, procedure-identifier: procedure-identifier, provider-address: provider-wallet-address})
    (consent-record (map-get? consent-agreement-storage consent-lookup-key))
  )
    (asserts! (validate-principal-address patient-wallet-address) ERR-INVALID-INPUT)
    (asserts! (> procedure-identifier u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address provider-wallet-address) ERR-INVALID-INPUT)
    
    (match consent-record
      consent-details 
        (let (
          (consent-current-status (get current-consent-status consent-details))
          (consent-expiration-block (get consent-expiration-block consent-details))
        )
          (if (and 
                (is-eq consent-current-status consent-status-granted)
                (< block-height consent-expiration-block)
              )
            (ok true)
            (if (>= block-height consent-expiration-block)
              ERR-CONSENT-EXPIRED
              ERR-INVALID-CONSENT-STATUS
            )
          )
        )
      ERR-CONSENT-NOT-FOUND
    )
  )
)

;; Retrieves patient registration information from the registry
(define-read-only (lookup-patient-information (patient-wallet-address principal))
  (if (validate-principal-address patient-wallet-address)
    (map-get? patient-registry patient-wallet-address)
    none
  )
)

;; Retrieves healthcare provider credentials and authorization status
(define-read-only (lookup-provider-information (provider-wallet-address principal))
  (if (validate-principal-address provider-wallet-address)
    (map-get? provider-registry provider-wallet-address)
    none
  )
)

;; Retrieves detailed information about a medical procedure
(define-read-only (lookup-procedure-information (procedure-identifier uint))
  (if (> procedure-identifier u0)
    (map-get? procedure-catalog procedure-identifier)
    none
  )
)

;; Retrieves complete consent agreement details with privacy controls
(define-read-only (lookup-consent-agreement 
  (patient-wallet-address principal)
  (procedure-identifier uint)
  (provider-wallet-address principal)
)
  (let (
    (consent-lookup-key {patient-address: patient-wallet-address, procedure-identifier: procedure-identifier, provider-address: provider-wallet-address})
  )
    (asserts! (validate-principal-address patient-wallet-address) ERR-INVALID-INPUT)
    (asserts! (> procedure-identifier u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address provider-wallet-address) ERR-INVALID-INPUT)
    
    (if (or 
          (is-eq tx-sender patient-wallet-address)
          (is-eq tx-sender provider-wallet-address)
          (is-eq tx-sender contract-owner)
        )
      (ok (map-get? consent-agreement-storage consent-lookup-key))
      ERR-UNAUTHORIZED-ACCESS
    )
  )
)

;; Retrieves historical audit record for a specific consent
(define-read-only (lookup-consent-audit-record (consent-unique-id uint))
  (if (> consent-unique-id u0)
    (map-get? consent-audit-trail consent-unique-id)
    none
  )
)

;; Emergency revocation function for system administrator in critical situations
(define-public (emergency-consent-revocation 
  (patient-wallet-address principal)
  (procedure-identifier uint)
  (provider-wallet-address principal)
  (revocation-reason (string-ascii 100))
)
  (let (
    (consent-lookup-key {patient-address: patient-wallet-address, procedure-identifier: procedure-identifier, provider-address: provider-wallet-address})
    (existing-consent-record (map-get? consent-agreement-storage consent-lookup-key))
  )
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-principal-address patient-wallet-address) ERR-INVALID-INPUT)
    (asserts! (> procedure-identifier u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address provider-wallet-address) ERR-INVALID-INPUT)
    (asserts! (validate-reason-text-input revocation-reason) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-some existing-consent-record) ERR-CONSENT-NOT-FOUND)
    
    (let (
      (consent-details (unwrap-panic existing-consent-record))
      (consent-unique-id (get unique-consent-id consent-details))
    )
      (map-set consent-agreement-storage consent-lookup-key 
        (merge consent-details {
          current-consent-status: consent-status-revoked,
          consent-revoked-block: (some block-height),
          consent-notes: (some revocation-reason)
        })
      )
      
      (map-set consent-audit-trail consent-unique-id {
        patient-address: patient-wallet-address,
        procedure-identifier: procedure-identifier,
        provider-address: provider-wallet-address,
        action-performed: "emergency-revoked",
        action-block-height: block-height,
        previous-consent-status: (some (get current-consent-status consent-details))
      })
      
      (ok true)
    )
  )
)

;; Removes authorization from a healthcare provider
(define-public (revoke-provider-authorization (provider-wallet-address principal))
  (let (
    (provider-record (map-get? provider-registry provider-wallet-address))
  )
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-principal-address provider-wallet-address) ERR-INVALID-INPUT)
    (asserts! (is-some provider-record) ERR-PROVIDER-NOT-REGISTERED)
    
    (map-set provider-registry provider-wallet-address
      (merge (unwrap-panic provider-record) {authorization-active: false})
    )
    
    (ok true)
  )
)

;; Checks if consent is approaching expiration within specified warning period
(define-read-only (check-consent-expiration-warning
  (patient-wallet-address principal)
  (procedure-identifier uint)
  (provider-wallet-address principal)
  (warning-blocks-threshold uint)
)
  (let (
    (consent-lookup-key {patient-address: patient-wallet-address, procedure-identifier: procedure-identifier, provider-address: provider-wallet-address})
    (consent-record (map-get? consent-agreement-storage consent-lookup-key))
  )
    (if (and 
          (validate-principal-address patient-wallet-address)
          (> procedure-identifier u0)
          (validate-principal-address provider-wallet-address)
          (> warning-blocks-threshold u0)
        )
      (match consent-record
        consent-details
          (let (
            (consent-expiration-block (get consent-expiration-block consent-details))
            (warning-threshold-block (+ block-height warning-blocks-threshold))
          )
            (ok (and 
                  (is-eq (get current-consent-status consent-details) consent-status-granted)
                  (> consent-expiration-block block-height)
                  (<= consent-expiration-block warning-threshold-block)
                ))
          )
        (ok false)
      )
      (ok false)
    )
  )
)

;; Helper function to verify consent status for a single procedure
(define-private (verify-individual-consent-status 
  (patient-wallet-address principal)
  (procedure-identifier uint) 
  (provider-wallet-address principal)
)
  (let (
    (consent-lookup-key {patient-address: patient-wallet-address, procedure-identifier: procedure-identifier, provider-address: provider-wallet-address})
    (consent-record (map-get? consent-agreement-storage consent-lookup-key))
  )
    (if (and 
          (validate-principal-address patient-wallet-address)
          (> procedure-identifier u0)
          (validate-principal-address provider-wallet-address)
        )
      (match consent-record
        consent-details
          (and 
            (is-eq (get current-consent-status consent-details) consent-status-granted)
            (< block-height (get consent-expiration-block consent-details))
          )
        false
      )
      false
    )
  )
)

;; Verifies consent validity for multiple procedures in a single call
(define-read-only (verify-batch-consent-validity
  (patient-wallet-address principal)
  (procedure-identifier-list (list 10 uint))
  (provider-wallet-address principal)
)
  (if (and 
        (validate-principal-address patient-wallet-address)
        (validate-principal-address provider-wallet-address)
      )
    (ok (map verify-procedure-consent procedure-identifier-list))
    (ok (list))
  )
)

;; Helper function that verifies consent for each procedure in batch operation
(define-private (verify-procedure-consent (procedure-identifier uint))
  (verify-individual-consent-status tx-sender procedure-identifier tx-sender)
)