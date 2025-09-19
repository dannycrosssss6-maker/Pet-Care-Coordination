;; Pet Health Record Manager Smart Contract
;; This contract manages comprehensive pet health records with veterinary access control

;; Constants for error handling and system parameters
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PET-NOT-FOUND (err u101))
(define-constant ERR-OWNER-NOT-FOUND (err u102))
(define-constant ERR-VET-NOT-FOUND (err u103))
(define-constant ERR-RECORD-NOT-FOUND (err u104))
(define-constant ERR-ACCESS-DENIED (err u105))
(define-constant ERR-INVALID-DATA (err u106))
(define-constant ERR-ALREADY-EXISTS (err u107))
(define-constant ERR-VACCINATION-EXPIRED (err u108))
(define-constant ERR-EMERGENCY-ONLY (err u109))
(define-constant ERR-INVALID-MEDICAL-DATA (err u110))

;; System configuration constants
(define-constant MAX-PETS-PER-OWNER u20) ;; Maximum pets per owner
(define-constant MAX-RECORDS-PER-PET u1000) ;; Maximum health records per pet
(define-constant VACCINATION-REMINDER-PERIOD u8640) ;; Blocks before vaccination reminder (~60 days)
(define-constant EMERGENCY-ACCESS-DURATION u144) ;; Emergency access duration (~1 day)
(define-constant VET-LICENSE-VERIFICATION-PERIOD u52560) ;; Vet license verification period (~1 year)

;; Health record types and priorities
(define-constant RECORD-TYPE-VACCINATION "vaccination")
(define-constant RECORD-TYPE-CHECKUP "checkup")
(define-constant RECORD-TYPE-TREATMENT "treatment")
(define-constant RECORD-TYPE-SURGERY "surgery")
(define-constant RECORD-TYPE-MEDICATION "medication")
(define-constant RECORD-TYPE-EMERGENCY "emergency")

;; Priority levels for health records
(define-constant PRIORITY-LOW u1)
(define-constant PRIORITY-NORMAL u2)
(define-constant PRIORITY-HIGH u3)
(define-constant PRIORITY-CRITICAL u4)

;; Data variables for system management
(define-data-var contract-owner principal tx-sender)
(define-data-var total-pets uint u0)
(define-data-var total-owners uint u0)
(define-data-var total-veterinarians uint u0)
(define-data-var total-health-records uint u0)
(define-data-var emergency-access-enabled bool true)

;; Pet owner registration and profile management
(define-map pet-owners
  { owner-id: principal }
  {
    registration-block: uint,
    full-name: (string-ascii 64),
    contact-phone: (string-ascii 20),
    emergency-contact: (string-ascii 20),
    address: (string-utf8 256),
    total-pets: uint,
    active-pets: uint,
    last-activity: uint,
    notification-preferences: (string-ascii 32), ;; "email", "sms", "both", "none"
    emergency-authorized: bool
  }
)

;; Pet registration and basic information
(define-map pets
  { pet-id: uint }
  {
    owner-id: principal,
    pet-name: (string-ascii 32),
    species: (string-ascii 16), ;; "dog", "cat", "bird", "rabbit", "other"
    breed: (string-ascii 32),
    birth-date: uint, ;; Block height approximation
    gender: (string-ascii 8), ;; "male", "female", "unknown"
    weight: uint, ;; Weight in grams
    microchip-id: (optional (string-ascii 32)),
    registration-date: uint,
    last-checkup: uint,
    active-status: bool,
    special-needs: (string-utf8 256),
    allergies: (string-utf8 256)
  }
)

;; Veterinarian profiles and credentials
(define-map veterinarians
  { vet-id: principal }
  {
    registration-block: uint,
    full-name: (string-ascii 64),
    clinic-name: (string-ascii 64),
    license-number: (string-ascii 32),
    specialization: (string-ascii 32),
    contact-phone: (string-ascii 20),
    address: (string-utf8 256),
    verified-status: bool,
    license-expiry: uint,
    total-patients: uint,
    emergency-certified: bool,
    last-verification: uint
  }
)

;; Health records for comprehensive medical history
(define-map health-records
  { record-id: uint }
  {
    pet-id: uint,
    vet-id: principal,
    record-type: (string-ascii 16),
    visit-date: uint,
    diagnosis: (string-utf8 512),
    treatment: (string-utf8 512),
    medications: (string-utf8 256),
    notes: (string-utf8 1024),
    follow-up-required: bool,
    follow-up-date: uint,
    priority-level: uint,
    record-status: (string-ascii 16), ;; "active", "completed", "cancelled"
    created-block: uint
  }
)

;; Vaccination tracking and scheduling
(define-map vaccinations
  { vaccination-id: uint }
  {
    pet-id: uint,
    vet-id: principal,
    vaccine-name: (string-ascii 64),
    administration-date: uint,
    next-due-date: uint,
    batch-number: (string-ascii 32),
    manufacturer: (string-ascii 64),
    reaction-noted: bool,
    reaction-details: (optional (string-utf8 256)),
    reminder-sent: bool,
    vaccination-status: (string-ascii 16) ;; "current", "overdue", "upcoming"
  }
)

;; Access control for health record sharing
(define-map health-record-access
  { pet-id: uint, authorized-vet: principal }
  {
    granted-by: principal, ;; Pet owner who granted access
    access-level: (string-ascii 16), ;; "full", "read-only", "emergency", "limited"
    granted-date: uint,
    expiry-date: uint,
    access-reason: (string-utf8 256),
    active: bool,
    last-accessed: uint,
    access-count: uint
  }
)

;; Emergency access logs for audit trail
(define-map emergency-access-logs
  { log-id: uint }
  {
    pet-id: uint,
    accessing-vet: principal,
    access-time: uint,
    emergency-type: (string-ascii 32),
    justification: (string-utf8 512),
    owner-notified: bool,
    access-duration: uint,
    records-accessed: (list 10 uint)
  }
)

;; Medication tracking and reminders
(define-map pet-medications
  { medication-id: uint }
  {
    pet-id: uint,
    prescribed-by: principal,
    medication-name: (string-ascii 64),
    dosage: (string-ascii 32),
    frequency: (string-ascii 32), ;; "daily", "twice-daily", "weekly", "as-needed"
    start-date: uint,
    end-date: uint,
    instructions: (string-utf8 256),
    side-effects-noted: bool,
    medication-status: (string-ascii 16), ;; "active", "completed", "discontinued"
    refills-remaining: uint
  }
)

;; Register a new pet owner
(define-public (register-pet-owner
    (owner-id principal)
    (full-name (string-ascii 64))
    (contact-phone (string-ascii 20))
    (emergency-contact (string-ascii 20))
    (address (string-utf8 256))
  )
  (begin
    ;; Validate that the caller is registering themselves
    (asserts! (is-eq tx-sender owner-id) ERR-UNAUTHORIZED)
    
    ;; Check if owner already exists
    (asserts! (is-none (map-get? pet-owners { owner-id: owner-id })) ERR-ALREADY-EXISTS)
    
    ;; Validate required fields
    (asserts! (> (len full-name) u0) ERR-INVALID-DATA)
    (asserts! (> (len contact-phone) u0) ERR-INVALID-DATA)
    
    ;; Create pet owner profile
    (map-set pet-owners
      { owner-id: owner-id }
      {
        registration-block: stacks-block-height,
        full-name: full-name,
        contact-phone: contact-phone,
        emergency-contact: emergency-contact,
        address: address,
        total-pets: u0,
        active-pets: u0,
        last-activity: stacks-block-height,
        notification-preferences: "both",
        emergency-authorized: true
      }
    )
    
    ;; Update system statistics
    (var-set total-owners (+ (var-get total-owners) u1))
    
    (ok true)
  )
)

;; Register a new pet
(define-public (register-pet
    (pet-id uint)
    (pet-name (string-ascii 32))
    (species (string-ascii 16))
    (breed (string-ascii 32))
    (birth-date uint)
    (gender (string-ascii 8))
    (weight uint)
    (microchip-id (optional (string-ascii 32)))
    (allergies (string-utf8 256))
  )
  (let (
    (owner-profile (unwrap! (map-get? pet-owners { owner-id: tx-sender }) ERR-OWNER-NOT-FOUND))
  )
    ;; Check if owner has reached pet limit
    (asserts! (< (get total-pets owner-profile) MAX-PETS-PER-OWNER) ERR-INVALID-DATA)
    
    ;; Check if pet ID already exists
    (asserts! (is-none (map-get? pets { pet-id: pet-id })) ERR-ALREADY-EXISTS)
    
    ;; Validate required fields
    (asserts! (> (len pet-name) u0) ERR-INVALID-DATA)
    (asserts! (> weight u0) ERR-INVALID-DATA)
    
    ;; Register the pet
    (map-set pets
      { pet-id: pet-id }
      {
        owner-id: tx-sender,
        pet-name: pet-name,
        species: species,
        breed: breed,
        birth-date: birth-date,
        gender: gender,
        weight: weight,
        microchip-id: microchip-id,
        registration-date: stacks-block-height,
        last-checkup: u0,
        active-status: true,
        special-needs: u"",
        allergies: allergies
      }
    )
    
    ;; Update owner's pet count
    (map-set pet-owners
      { owner-id: tx-sender }
      (merge owner-profile {
        total-pets: (+ (get total-pets owner-profile) u1),
        active-pets: (+ (get active-pets owner-profile) u1),
        last-activity: stacks-block-height
      })
    )
    
    ;; Update system statistics
    (var-set total-pets (+ (var-get total-pets) u1))
    
    (ok pet-id)
  )
)

;; Register a veterinarian
(define-public (register-veterinarian
    (vet-id principal)
    (full-name (string-ascii 64))
    (clinic-name (string-ascii 64))
    (license-number (string-ascii 32))
    (specialization (string-ascii 32))
    (contact-phone (string-ascii 20))
    (address (string-utf8 256))
  )
  (begin
    ;; Validate that the caller is registering themselves
    (asserts! (is-eq tx-sender vet-id) ERR-UNAUTHORIZED)
    
    ;; Check if vet already exists
    (asserts! (is-none (map-get? veterinarians { vet-id: vet-id })) ERR-ALREADY-EXISTS)
    
    ;; Validate required fields
    (asserts! (> (len full-name) u0) ERR-INVALID-DATA)
    (asserts! (> (len license-number) u0) ERR-INVALID-DATA)
    
    ;; Create veterinarian profile
    (map-set veterinarians
      { vet-id: vet-id }
      {
        registration-block: stacks-block-height,
        full-name: full-name,
        clinic-name: clinic-name,
        license-number: license-number,
        specialization: specialization,
        contact-phone: contact-phone,
        address: address,
        verified-status: false, ;; Requires verification by system admin
        license-expiry: (+ stacks-block-height VET-LICENSE-VERIFICATION-PERIOD),
        total-patients: u0,
        emergency-certified: false,
        last-verification: stacks-block-height
      }
    )
    
    ;; Update system statistics
    (var-set total-veterinarians (+ (var-get total-veterinarians) u1))
    
    (ok true)
  )
)

;; Add a health record
(define-public (add-health-record
    (record-id uint)
    (pet-id uint)
    (record-type (string-ascii 16))
    (diagnosis (string-utf8 512))
    (treatment (string-utf8 512))
    (medications (string-utf8 256))
    (notes (string-utf8 1024))
    (follow-up-required bool)
    (priority-level uint)
  )
  (let (
    (pet-info (unwrap! (map-get? pets { pet-id: pet-id }) ERR-PET-NOT-FOUND))
    (vet-info (unwrap! (map-get? veterinarians { vet-id: tx-sender }) ERR-VET-NOT-FOUND))
  )
    ;; Validate veterinarian is verified
    (asserts! (get verified-status vet-info) ERR-ACCESS-DENIED)
    
    ;; Check if record ID already exists
    (asserts! (is-none (map-get? health-records { record-id: record-id })) ERR-ALREADY-EXISTS)
    
    ;; Validate priority level
    (asserts! (and (>= priority-level PRIORITY-LOW) (<= priority-level PRIORITY-CRITICAL)) ERR-INVALID-DATA)
    
    ;; Create health record
    (map-set health-records
      { record-id: record-id }
      {
        pet-id: pet-id,
        vet-id: tx-sender,
        record-type: record-type,
        visit-date: stacks-block-height,
        diagnosis: diagnosis,
        treatment: treatment,
        medications: medications,
        notes: notes,
        follow-up-required: follow-up-required,
        follow-up-date: (if follow-up-required (+ stacks-block-height u720) u0), ;; ~5 days
        priority-level: priority-level,
        record-status: "active",
        created-block: stacks-block-height
      }
    )
    
    ;; Update pet's last checkup
    (map-set pets
      { pet-id: pet-id }
      (merge pet-info {
        last-checkup: stacks-block-height
      })
    )
    
    ;; Update system statistics
    (var-set total-health-records (+ (var-get total-health-records) u1))
    
    (ok record-id)
  )
)

;; Grant access to veterinarian for pet health records
(define-public (grant-vet-access
    (pet-id uint)
    (authorized-vet principal)
    (access-level (string-ascii 16))
    (access-reason (string-utf8 256))
    (duration-blocks uint)
  )
  (let (
    (pet-info (unwrap! (map-get? pets { pet-id: pet-id }) ERR-PET-NOT-FOUND))
    (vet-info (unwrap! (map-get? veterinarians { vet-id: authorized-vet }) ERR-VET-NOT-FOUND))
  )
    ;; Validate that caller is the pet owner
    (asserts! (is-eq tx-sender (get owner-id pet-info)) ERR-UNAUTHORIZED)
    
    ;; Validate veterinarian is verified
    (asserts! (get verified-status vet-info) ERR-ACCESS-DENIED)
    
    ;; Grant access
    (map-set health-record-access
      { pet-id: pet-id, authorized-vet: authorized-vet }
      {
        granted-by: tx-sender,
        access-level: access-level,
        granted-date: stacks-block-height,
        expiry-date: (+ stacks-block-height duration-blocks),
        access-reason: access-reason,
        active: true,
        last-accessed: u0,
        access-count: u0
      }
    )
    
    (ok true)
  )
)

;; Read-only functions for data access
(define-read-only (get-pet-info (pet-id uint))
  (map-get? pets { pet-id: pet-id })
)

(define-read-only (get-owner-profile (owner-id principal))
  (map-get? pet-owners { owner-id: owner-id })
)

(define-read-only (get-vet-profile (vet-id principal))
  (map-get? veterinarians { vet-id: vet-id })
)

(define-read-only (get-health-record (record-id uint))
  (map-get? health-records { record-id: record-id })
)

(define-read-only (get-vaccination-record (vaccination-id uint))
  (map-get? vaccinations { vaccination-id: vaccination-id })
)

(define-read-only (get-access-permissions (pet-id uint) (vet-id principal))
  (map-get? health-record-access { pet-id: pet-id, authorized-vet: vet-id })
)

(define-read-only (get-system-stats)
  {
    total-pets: (var-get total-pets),
    total-owners: (var-get total-owners),
    total-veterinarians: (var-get total-veterinarians),
    total-health-records: (var-get total-health-records),
    emergency-access-enabled: (var-get emergency-access-enabled)
  }
)

;; Check if veterinarian has access to pet records
(define-read-only (has-vet-access (pet-id uint) (vet-id principal))
  (let (
    (access-info (map-get? health-record-access { pet-id: pet-id, authorized-vet: vet-id }))
  )
    (match access-info
      access-record
        (and
          (get active access-record)
          (<= stacks-block-height (get expiry-date access-record))
        )
      false
    )
  )
)

;; Private helper functions
(define-private (is-pet-owner (pet-id uint) (caller principal))
  (match (map-get? pets { pet-id: pet-id })
    pet-info (is-eq caller (get owner-id pet-info))
    false
  )
)

(define-private (is-verified-vet (vet-id principal))
  (match (map-get? veterinarians { vet-id: vet-id })
    vet-info (get verified-status vet-info)
    false
  )
)

;; System administration functions (owner only)
(define-public (verify-veterinarian (vet-id principal))
  (let (
    (vet-info (unwrap! (map-get? veterinarians { vet-id: vet-id }) ERR-VET-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    
    (map-set veterinarians
      { vet-id: vet-id }
      (merge vet-info {
        verified-status: true,
        last-verification: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (toggle-emergency-access)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (var-set emergency-access-enabled (not (var-get emergency-access-enabled)))
    (ok (var-get emergency-access-enabled))
  )
)
