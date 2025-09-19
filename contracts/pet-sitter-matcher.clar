;; Pet Sitter Matcher Smart Contract
;; This contract matches pet owners with qualified pet sitters based on pet needs and preferences

;; Constants for error handling and system parameters
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-SITTER-NOT-FOUND (err u201))
(define-constant ERR-OWNER-NOT-FOUND (err u202))
(define-constant ERR-BOOKING-NOT-FOUND (err u203))
(define-constant ERR-INVALID-RATING (err u204))
(define-constant ERR-BOOKING-CONFLICT (err u205))
(define-constant ERR-INSUFFICIENT-EXPERIENCE (err u206))
(define-constant ERR-LOCATION-TOO-FAR (err u207))
(define-constant ERR-INVALID-DATES (err u208))
(define-constant ERR-ALREADY-BOOKED (err u209))
(define-constant ERR-BACKGROUND-CHECK-REQUIRED (err u210))
(define-constant ERR-INSURANCE-REQUIRED (err u211))
(define-constant ERR-SITTER-UNAVAILABLE (err u212))

;; System configuration constants
(define-constant MAX-DISTANCE-KM u50) ;; Maximum matching distance in kilometers
(define-constant MIN-EXPERIENCE-MONTHS u6) ;; Minimum experience required
(define-constant MIN-RATING-THRESHOLD u35) ;; Minimum rating (3.5/5 = 35/10)
(define-constant BOOKING-ADVANCE-NOTICE u720) ;; Minimum advance booking (~5 days)
(define-constant MAX-PETS-PER-BOOKING u10) ;; Maximum pets per booking
(define-constant BACKGROUND_CHECK-VALIDITY-PERIOD u26280) ;; Background check validity (~6 months)
(define-constant INSURANCE-COVERAGE-MINIMUM u100000) ;; Minimum insurance coverage

;; Service types and specializations
(define-constant SERVICE-TYPE-DAYCARE "daycare")
(define-constant SERVICE-TYPE-OVERNIGHT "overnight")
(define-constant SERVICE-TYPE-WALKING "walking")
(define-constant SERVICE-TYPE-BOARDING "boarding")
(define-constant SERVICE-TYPE-SITTING "sitting")
(define-constant SERVICE-TYPE-GROOMING "grooming")

;; Experience levels
(define-constant EXPERIENCE-BEGINNER u1)
(define-constant EXPERIENCE-INTERMEDIATE u2)
(define-constant EXPERIENCE-ADVANCED u3)
(define-constant EXPERIENCE-EXPERT u4)

;; Data variables for system management
(define-data-var contract-owner principal tx-sender)
(define-data-var total-sitters uint u0)
(define-data-var total-bookings uint u0)
(define-data-var total-completed-services uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var system-emergency-contact principal tx-sender)

;; Pet sitter profiles and qualifications
(define-map pet-sitters
  { sitter-id: principal }
  {
    registration-date: uint,
    full-name: (string-ascii 64),
    bio: (string-utf8 512),
    contact-phone: (string-ascii 20),
    address: (string-utf8 256),
    location-lat: int, ;; Latitude in micro-degrees
    location-lng: int, ;; Longitude in micro-degrees
    experience-years: uint,
    experience-level: uint,
    specializations: (list 10 (string-ascii 16)), ;; List of pet species they can handle
    services-offered: (list 6 (string-ascii 16)), ;; Types of services offered
    hourly-rate: uint, ;; Rate in cents
    overnight-rate: uint, ;; Overnight rate in cents
    availability-status: bool,
    background-check-verified: bool,
    background-check-date: uint,
    insurance-verified: bool,
    insurance-expiry: uint,
    total-bookings: uint,
    completed-bookings: uint,
    average-rating: uint, ;; Rating out of 50 (5.0 = 50)
    total-reviews: uint,
    emergency-certified: bool,
    last-active: uint
  }
)

;; Pet owner preferences and requirements
(define-map owner-preferences
  { owner-id: principal }
  {
    preferred-services: (list 6 (string-ascii 16)),
    max-distance: uint, ;; Maximum distance in kilometers
    budget-min: uint, ;; Minimum acceptable rate
    budget-max: uint, ;; Maximum acceptable rate
    preferred-experience-level: uint,
    requires-background-check: bool,
    requires-insurance: bool,
    special-instructions: (string-utf8 512),
    emergency-contact: (string-ascii 20),
    notification-preferences: (string-ascii 32)
  }
)

;; Service bookings and scheduling
(define-map service-bookings
  { booking-id: uint }
  {
    owner-id: principal,
    sitter-id: principal,
    pet-ids: (list 10 uint), ;; List of pets in this booking
    service-type: (string-ascii 16),
    start-date: uint, ;; Start block height
    end-date: uint, ;; End block height
    total-cost: uint, ;; Total cost in cents
    platform-fee: uint, ;; Platform fee in cents
    special-instructions: (string-utf8 512),
    booking-status: (string-ascii 16), ;; "pending", "confirmed", "in-progress", "completed", "cancelled"
    created-date: uint,
    confirmation-deadline: uint,
    payment-status: (string-ascii 16), ;; "pending", "paid", "refunded"
    cancellation-reason: (optional (string-utf8 256))
  }
)

;; Sitter availability and scheduling
(define-map sitter-availability
  { sitter-id: principal, date: uint }
  {
    available-start: uint, ;; Available start time (block height)
    available-end: uint, ;; Available end time (block height)
    service-types: (list 6 (string-ascii 16)), ;; Available service types for this date
    max-pets: uint, ;; Maximum pets they can handle on this date
    hourly-rate: uint, ;; Special rate for this date (if different)
    booked: bool,
    booking-id: (optional uint)
  }
)

;; Reviews and ratings system
(define-map service-reviews
  { review-id: uint }
  {
    booking-id: uint,
    reviewer-id: principal, ;; Pet owner leaving review
    sitter-id: principal,
    overall-rating: uint, ;; Rating out of 5 (stored as uint 1-5)
    reliability-rating: uint,
    communication-rating: uint,
    pet-care-rating: uint,
    review-text: (string-utf8 1024),
    review-date: uint,
    verified-booking: bool,
    helpful-votes: uint,
    response-from-sitter: (optional (string-utf8 512))
  }
)

;; Matching algorithm preferences and weights
(define-map matching-criteria
  { criteria-id: uint }
  {
    distance-weight: uint, ;; Importance of distance (0-100)
    price-weight: uint, ;; Importance of price (0-100)
    rating-weight: uint, ;; Importance of rating (0-100)
    experience-weight: uint, ;; Importance of experience (0-100)
    availability-weight: uint, ;; Importance of availability (0-100)
    specialization-bonus: uint, ;; Bonus for matching specialization
    loyalty-bonus: uint ;; Bonus for repeat sitters
  }
)

;; Emergency contact and incident reporting
(define-map incident-reports
  { incident-id: uint }
  {
    booking-id: uint,
    reporting-party: principal,
    incident-type: (string-ascii 32), ;; "medical", "behavioral", "property", "emergency"
    description: (string-utf8 1024),
    severity-level: uint, ;; 1-5 scale
    timestamp: uint,
    resolved: bool,
    resolution-notes: (optional (string-utf8 512)),
    follow-up-required: bool
  }
)

;; Sitter verification and background checks
(define-map verification-records
  { sitter-id: principal }
  {
    identity-verified: bool,
    identity-verification-date: uint,
    background-check-status: (string-ascii 16), ;; "pending", "passed", "failed", "expired"
    background-check-provider: (string-ascii 64),
    references-checked: bool,
    reference-count: uint,
    insurance-provider: (string-ascii 64),
    insurance-policy-number: (string-ascii 32),
    first-aid-certified: bool,
    first-aid-expiry: uint,
    verification-level: (string-ascii 16) ;; "basic", "standard", "premium"
  }
)

;; Register as a pet sitter
(define-public (register-pet-sitter
    (sitter-id principal)
    (full-name (string-ascii 64))
    (bio (string-utf8 512))
    (contact-phone (string-ascii 20))
    (address (string-utf8 256))
    (location-lat int)
    (location-lng int)
    (experience-years uint)
    (specializations (list 10 (string-ascii 16)))
    (services-offered (list 6 (string-ascii 16)))
    (hourly-rate uint)
    (overnight-rate uint)
  )
  (begin
    ;; Validate that the caller is registering themselves
    (asserts! (is-eq tx-sender sitter-id) ERR-UNAUTHORIZED)
    
    ;; Validate required fields
    (asserts! (> (len full-name) u0) ERR-UNAUTHORIZED)
    (asserts! (> hourly-rate u0) ERR-UNAUTHORIZED)
    (asserts! (>= experience-years MIN-EXPERIENCE-MONTHS) ERR-INSUFFICIENT-EXPERIENCE)
    
    ;; Create pet sitter profile
    (map-set pet-sitters
      { sitter-id: sitter-id }
      {
        registration-date: stacks-block-height,
        full-name: full-name,
        bio: bio,
        contact-phone: contact-phone,
        address: address,
        location-lat: location-lat,
        location-lng: location-lng,
        experience-years: experience-years,
        experience-level: (calculate-experience-level experience-years),
        specializations: specializations,
        services-offered: services-offered,
        hourly-rate: hourly-rate,
        overnight-rate: overnight-rate,
        availability-status: true,
        background-check-verified: false,
        background-check-date: u0,
        insurance-verified: false,
        insurance-expiry: u0,
        total-bookings: u0,
        completed-bookings: u0,
        average-rating: u25, ;; Start with 2.5/5 rating
        total-reviews: u0,
        emergency-certified: false,
        last-active: stacks-block-height
      }
    )
    
    ;; Initialize verification record
    (map-set verification-records
      { sitter-id: sitter-id }
      {
        identity-verified: false,
        identity-verification-date: u0,
        background-check-status: "pending",
        background-check-provider: "",
        references-checked: false,
        reference-count: u0,
        insurance-provider: "",
        insurance-policy-number: "",
        first-aid-certified: false,
        first-aid-expiry: u0,
        verification-level: "basic"
      }
    )
    
    ;; Update system statistics
    (var-set total-sitters (+ (var-get total-sitters) u1))
    
    (ok sitter-id)
  )
)

;; Set owner preferences for matching
(define-public (set-owner-preferences
    (preferred-services (list 6 (string-ascii 16)))
    (max-distance uint)
    (budget-min uint)
    (budget-max uint)
    (preferred-experience-level uint)
    (requires-background-check bool)
    (requires-insurance bool)
    (special-instructions (string-utf8 512))
    (emergency-contact (string-ascii 20))
  )
  (begin
    ;; Validate input parameters
    (asserts! (<= max-distance MAX-DISTANCE-KM) ERR-LOCATION-TOO-FAR)
    (asserts! (< budget-min budget-max) ERR-UNAUTHORIZED)
    
    ;; Set owner preferences
    (map-set owner-preferences
      { owner-id: tx-sender }
      {
        preferred-services: preferred-services,
        max-distance: max-distance,
        budget-min: budget-min,
        budget-max: budget-max,
        preferred-experience-level: preferred-experience-level,
        requires-background-check: requires-background-check,
        requires-insurance: requires-insurance,
        special-instructions: special-instructions,
        emergency-contact: emergency-contact,
        notification-preferences: "both"
      }
    )
    
    (ok true)
  )
)

;; Create a service booking
(define-public (create-booking
    (booking-id uint)
    (sitter-id principal)
    (pet-ids (list 10 uint))
    (service-type (string-ascii 16))
    (start-date uint)
    (end-date uint)
    (special-instructions (string-utf8 512))
  )
  (let (
    (sitter-profile (unwrap! (map-get? pet-sitters { sitter-id: sitter-id }) ERR-SITTER-NOT-FOUND))
    (owner-prefs (map-get? owner-preferences { owner-id: tx-sender }))
  )
    ;; Validate booking dates
    (asserts! (> start-date stacks-block-height) ERR-INVALID-DATES)
    (asserts! (> end-date start-date) ERR-INVALID-DATES)
    (asserts! (> start-date (+ stacks-block-height BOOKING-ADVANCE-NOTICE)) ERR-INVALID-DATES)
    
    ;; Validate sitter availability
    (asserts! (get availability-status sitter-profile) ERR-SITTER-UNAVAILABLE)
    
    ;; Check if owner requires background check and sitter has it
    (match owner-prefs
      prefs
        (if (get requires-background-check prefs)
          (asserts! (get background-check-verified sitter-profile) ERR-BACKGROUND-CHECK-REQUIRED)
          true
        )
      true
    )
    
    ;; Calculate total cost
    (let (
      (duration-hours (/ (- end-date start-date) u6)) ;; Approximate hours
      (base-cost (* duration-hours (get hourly-rate sitter-profile)))
      (platform-fee (/ (* base-cost (var-get platform-fee-percentage)) u100))
      (total-cost (+ base-cost platform-fee))
    )
      ;; Create booking
      (map-set service-bookings
        { booking-id: booking-id }
        {
          owner-id: tx-sender,
          sitter-id: sitter-id,
          pet-ids: pet-ids,
          service-type: service-type,
          start-date: start-date,
          end-date: end-date,
          total-cost: total-cost,
          platform-fee: platform-fee,
          special-instructions: special-instructions,
          booking-status: "pending",
          created-date: stacks-block-height,
          confirmation-deadline: (+ stacks-block-height u144), ;; 1 day to confirm
          payment-status: "pending",
          cancellation-reason: none
        }
      )
      
      ;; Update system statistics
      (var-set total-bookings (+ (var-get total-bookings) u1))
      
      (ok booking-id)
    )
  )
)

;; Confirm a booking (by sitter)
(define-public (confirm-booking (booking-id uint))
  (let (
    (booking (unwrap! (map-get? service-bookings { booking-id: booking-id }) ERR-BOOKING-NOT-FOUND))
  )
    ;; Validate that caller is the assigned sitter
    (asserts! (is-eq tx-sender (get sitter-id booking)) ERR-UNAUTHORIZED)
    
    ;; Validate booking is still pending and within confirmation deadline
    (asserts! (is-eq (get booking-status booking) "pending") ERR-ALREADY-BOOKED)
    (asserts! (<= stacks-block-height (get confirmation-deadline booking)) ERR-INVALID-DATES)
    
    ;; Update booking status
    (map-set service-bookings
      { booking-id: booking-id }
      (merge booking {
        booking-status: "confirmed",
        payment-status: "paid"
      })
    )
    
    ;; Update sitter's booking count
    (let (
      (sitter-profile (unwrap-panic (map-get? pet-sitters { sitter-id: tx-sender })))
    )
      (map-set pet-sitters
        { sitter-id: tx-sender }
        (merge sitter-profile {
          total-bookings: (+ (get total-bookings sitter-profile) u1),
          last-active: stacks-block-height
        })
      )
    )
    
    (ok true)
  )
)

;; Complete a service and leave a review
(define-public (complete-service-with-review
    (booking-id uint)
    (review-id uint)
    (overall-rating uint)
    (reliability-rating uint)
    (communication-rating uint)
    (pet-care-rating uint)
    (review-text (string-utf8 1024))
  )
  (let (
    (booking (unwrap! (map-get? service-bookings { booking-id: booking-id }) ERR-BOOKING-NOT-FOUND))
  )
    ;; Validate that caller is the pet owner
    (asserts! (is-eq tx-sender (get owner-id booking)) ERR-UNAUTHORIZED)
    
    ;; Validate booking is completed or in progress
    (asserts! (or (is-eq (get booking-status booking) "completed")
                  (is-eq (get booking-status booking) "in-progress")) ERR-BOOKING-NOT-FOUND)
    
    ;; Validate rating values
    (asserts! (and (>= overall-rating u1) (<= overall-rating u5)) ERR-INVALID-RATING)
    (asserts! (and (>= reliability-rating u1) (<= reliability-rating u5)) ERR-INVALID-RATING)
    (asserts! (and (>= communication-rating u1) (<= communication-rating u5)) ERR-INVALID-RATING)
    (asserts! (and (>= pet-care-rating u1) (<= pet-care-rating u5)) ERR-INVALID-RATING)
    
    ;; Mark booking as completed
    (map-set service-bookings
      { booking-id: booking-id }
      (merge booking {
        booking-status: "completed"
      })
    )
    
    ;; Create review
    (map-set service-reviews
      { review-id: review-id }
      {
        booking-id: booking-id,
        reviewer-id: tx-sender,
        sitter-id: (get sitter-id booking),
        overall-rating: overall-rating,
        reliability-rating: reliability-rating,
        communication-rating: communication-rating,
        pet-care-rating: pet-care-rating,
        review-text: review-text,
        review-date: stacks-block-height,
        verified-booking: true,
        helpful-votes: u0,
        response-from-sitter: none
      }
    )
    
    ;; Update sitter's rating and completed bookings
    (update-sitter-rating (get sitter-id booking) overall-rating)
    
    ;; Update system statistics
    (var-set total-completed-services (+ (var-get total-completed-services) u1))
    
    (ok true)
  )
)

;; Read-only functions for data access
(define-read-only (get-sitter-profile (sitter-id principal))
  (map-get? pet-sitters { sitter-id: sitter-id })
)

(define-read-only (get-owner-preferences (owner-id principal))
  (map-get? owner-preferences { owner-id: owner-id })
)

(define-read-only (get-booking-details (booking-id uint))
  (map-get? service-bookings { booking-id: booking-id })
)

(define-read-only (get-service-review (review-id uint))
  (map-get? service-reviews { review-id: review-id })
)

(define-read-only (get-sitter-availability (sitter-id principal) (date uint))
  (map-get? sitter-availability { sitter-id: sitter-id, date: date })
)

(define-read-only (get-verification-status (sitter-id principal))
  (map-get? verification-records { sitter-id: sitter-id })
)

(define-read-only (get-system-stats)
  {
    total-sitters: (var-get total-sitters),
    total-bookings: (var-get total-bookings),
    total-completed-services: (var-get total-completed-services),
    platform-fee-percentage: (var-get platform-fee-percentage)
  }
)

;; Check if sitter meets owner requirements
(define-read-only (meets-requirements (sitter-id principal) (owner-id principal))
  (let (
    (sitter (map-get? pet-sitters { sitter-id: sitter-id }))
    (prefs (map-get? owner-preferences { owner-id: owner-id }))
  )
    (match sitter
      sitter-profile
        (match prefs
          owner-prefs
            (and
              ;; Check if sitter has background check if required
              (if (get requires-background-check owner-prefs)
                (get background-check-verified sitter-profile)
                true)
              ;; Check if sitter has insurance if required
              (if (get requires-insurance owner-prefs)
                (get insurance-verified sitter-profile)
                true)
              ;; Check if rate is within budget
              (and (>= (get hourly-rate sitter-profile) (get budget-min owner-prefs))
                   (<= (get hourly-rate sitter-profile) (get budget-max owner-prefs)))
              ;; Check if rating meets minimum threshold
              (>= (get average-rating sitter-profile) MIN-RATING-THRESHOLD)
            )
          false)
      false
    )
  )
)

;; Private helper functions
(define-private (calculate-experience-level (years uint))
  (if (>= years u36) ;; 3+ years
    EXPERIENCE-EXPERT
    (if (>= years u24) ;; 2+ years
      EXPERIENCE-ADVANCED
      (if (>= years u12) ;; 1+ years
        EXPERIENCE-INTERMEDIATE
        EXPERIENCE-BEGINNER
      )
    )
  )
)

(define-private (update-sitter-rating (sitter-id principal) (new-rating uint))
  (let (
    (sitter-profile (unwrap-panic (map-get? pet-sitters { sitter-id: sitter-id })))
    (current-total-reviews (get total-reviews sitter-profile))
    (current-average (get average-rating sitter-profile))
    (new-total-reviews (+ current-total-reviews u1))
    (new-average (/ (+ (* current-average current-total-reviews) (* new-rating u10)) new-total-reviews))
  )
    (map-set pet-sitters
      { sitter-id: sitter-id }
      (merge sitter-profile {
        average-rating: new-average,
        total-reviews: new-total-reviews,
        completed-bookings: (+ (get completed-bookings sitter-profile) u1)
      })
    )
  )
)

;; System administration functions
(define-public (verify-sitter-background (sitter-id principal))
  (let (
    (verification (unwrap! (map-get? verification-records { sitter-id: sitter-id }) ERR-SITTER-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    
    (map-set verification-records
      { sitter-id: sitter-id }
      (merge verification {
        background-check-status: "passed",
        identity-verified: true,
        identity-verification-date: stacks-block-height,
        verification-level: "standard"
      })
    )
    
    ;; Update sitter profile
    (let (
      (sitter-profile (unwrap-panic (map-get? pet-sitters { sitter-id: sitter-id })))
    )
      (map-set pet-sitters
        { sitter-id: sitter-id }
        (merge sitter-profile {
          background-check-verified: true,
          background-check-date: stacks-block-height
        })
      )
    )
    
    (ok true)
  )
)
