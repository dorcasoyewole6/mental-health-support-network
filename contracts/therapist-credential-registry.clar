;; Therapist Credential Registry Smart Contract
;; Manages licensed therapist verification and credential validation
;; Handles anonymous patient-therapist matching based on specializations
;; Processes confidential session scheduling and secure communication
;; Maintains therapy session records with patient consent controls
;; Provides crisis intervention protocols with emergency response coordination

;; Constants and Error Codes
(define-constant ERR-UNAUTHORIZED (err u1000))
(define-constant ERR-NOT-FOUND (err u1001))
(define-constant ERR-ALREADY-EXISTS (err u1002))
(define-constant ERR-INVALID-CREDENTIALS (err u1003))
(define-constant ERR-SESSION-NOT-AVAILABLE (err u1004))
(define-constant ERR-CRISIS-PROTOCOL-FAILED (err u1005))
(define-constant ERR-INVALID-SPECIALIZATION (err u1006))

;; Contract owner for administrative functions
(define-constant CONTRACT-OWNER tx-sender)

;; Data structures for therapist credentials
(define-map therapist-credentials
  { therapist-id: principal }
  {
    license-number: (string-ascii 50),
    verified: bool,
    specializations: (list 10 (string-ascii 30)),
    verification-date: uint,
    status: (string-ascii 20),
    crisis-certified: bool,
    session-count: uint,
    rating: uint,
    contact-hash: (buff 32)
  }
)

;; Anonymous patient matching preferences
(define-map patient-preferences
  { patient-id: (buff 32) }
  {
    preferred-specializations: (list 5 (string-ascii 30)),
    crisis-support-needed: bool,
    session-frequency: uint,
    anonymity-level: uint,
    created-date: uint,
    status: (string-ascii 20)
  }
)

;; Session scheduling and management
(define-map therapy-sessions
  { session-id: uint }
  {
    therapist-id: principal,
    patient-hash: (buff 32),
    scheduled-time: uint,
    session-type: (string-ascii 30),
    status: (string-ascii 20),
    crisis-session: bool,
    encrypted-notes-hash: (buff 32),
    consent-level: uint
  }
)

;; Crisis intervention tracking
(define-map crisis-interventions
  { crisis-id: uint }
  {
    patient-hash: (buff 32),
    responding-therapist: principal,
    severity-level: uint,
    intervention-time: uint,
    resolution-status: (string-ascii 30),
    follow-up-required: bool,
    emergency-contacts-notified: bool
  }
)

;; Specialization registry for matching algorithms
(define-map specializations
  { specialization: (string-ascii 30) }
  {
    certified-count: uint,
    demand-level: uint,
    crisis-capable: bool,
    description: (string-ascii 100)
  }
)

;; Global counters for IDs
(define-data-var session-counter uint u0)
(define-data-var crisis-counter uint u0)
(define-data-var total-therapists uint u0)
(define-data-var total-patients uint u0)

;; Read-only functions for credential verification
(define-read-only (get-therapist-credentials (therapist-id principal))
  (map-get? therapist-credentials { therapist-id: therapist-id })
)

(define-read-only (is-therapist-verified (therapist-id principal))
  (match (map-get? therapist-credentials { therapist-id: therapist-id })
    therapist-data (get verified therapist-data)
    false
  )
)

(define-read-only (get-therapist-specializations (therapist-id principal))
  (match (map-get? therapist-credentials { therapist-id: therapist-id })
    therapist-data (some (get specializations therapist-data))
    none
  )
)

(define-read-only (is-crisis-certified (therapist-id principal))
  (match (map-get? therapist-credentials { therapist-id: therapist-id })
    therapist-data (get crisis-certified therapist-data)
    false
  )
)

;; Patient preferences management
(define-read-only (get-patient-preferences (patient-hash (buff 32)))
  (map-get? patient-preferences { patient-id: patient-hash })
)

;; Session management functions
(define-read-only (get-session-details (session-id uint))
  (map-get? therapy-sessions { session-id: session-id })
)

(define-read-only (get-crisis-intervention (crisis-id uint))
  (map-get? crisis-interventions { crisis-id: crisis-id })
)

;; Administrative function to register new therapist
(define-public (register-new-therapist (therapist-id principal) 
                                   (license-number (string-ascii 50))
                                   (therapist-specializations (list 10 (string-ascii 30)))
                                   (contact-hash (buff 32)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? therapist-credentials { therapist-id: therapist-id })) ERR-ALREADY-EXISTS)
    (map-set therapist-credentials 
      { therapist-id: therapist-id }
      {
        license-number: license-number,
        verified: false,
        specializations: therapist-specializations,
        verification-date: u0,
        status: "pending",
        crisis-certified: false,
        session-count: u0,
        rating: u5,
        contact-hash: contact-hash
      }
    )
    (var-set total-therapists (+ (var-get total-therapists) u1))
    (ok true)
  )
)

;; Verify therapist credentials
(define-public (verify-therapist (therapist-id principal) (crisis-certified bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-some (map-get? therapist-credentials { therapist-id: therapist-id })) ERR-NOT-FOUND)
    (match (map-get? therapist-credentials { therapist-id: therapist-id })
      therapist-data 
      (begin
        (map-set therapist-credentials 
          { therapist-id: therapist-id }
          (merge therapist-data {
            verified: true,
            verification-date: block-height,
            status: "active",
            crisis-certified: crisis-certified
          })
        )
        (ok true)
      )
      ERR-NOT-FOUND
    )
  )
)

;; Register patient preferences anonymously
(define-public (register-patient-preferences (patient-hash (buff 32))
                                              (patient-specializations (list 5 (string-ascii 30)))
                                              (crisis-support bool)
                                              (frequency uint)
                                              (anonymity-level uint))
  (begin
    (asserts! (<= anonymity-level u10) ERR-UNAUTHORIZED)
    (asserts! (> frequency u0) ERR-UNAUTHORIZED)
    (map-set patient-preferences 
      { patient-id: patient-hash }
      {
        preferred-specializations: patient-specializations,
        crisis-support-needed: crisis-support,
        session-frequency: frequency,
        anonymity-level: anonymity-level,
        created-date: block-height,
        status: "active"
      }
    )
    (var-set total-patients (+ (var-get total-patients) u1))
    (ok true)
  )
)

;; Schedule therapy session with consent controls
(define-public (schedule-session (therapist-id principal)
                                 (patient-hash (buff 32))
                                 (scheduled-time uint)
                                 (session-type (string-ascii 30))
                                 (consent-level uint))
  (let 
    (
      (session-id (+ (var-get session-counter) u1))
      (is-verified (is-therapist-verified therapist-id))
    )
    (asserts! is-verified ERR-INVALID-CREDENTIALS)
    (asserts! (<= consent-level u10) ERR-UNAUTHORIZED)
    (asserts! (> scheduled-time block-height) ERR-SESSION-NOT-AVAILABLE)
    (map-set therapy-sessions 
      { session-id: session-id }
      {
        therapist-id: therapist-id,
        patient-hash: patient-hash,
        scheduled-time: scheduled-time,
        session-type: session-type,
        status: "scheduled",
        crisis-session: false,
        encrypted-notes-hash: 0x00,
        consent-level: consent-level
      }
    )
    (var-set session-counter session-id)
    (ok session-id)
  )
)

;; Crisis intervention protocol
(define-public (initiate-crisis-intervention (patient-hash (buff 32))
                                              (severity-level uint)
                                              (responding-therapist principal))
  (let 
    (
      (crisis-id (+ (var-get crisis-counter) u1))
      (is-crisis-certified (is-crisis-certified responding-therapist))
    )
    (asserts! is-crisis-certified ERR-INVALID-CREDENTIALS)
    (asserts! (<= severity-level u10) ERR-CRISIS-PROTOCOL-FAILED)
    (asserts! (> severity-level u0) ERR-CRISIS-PROTOCOL-FAILED)
    (map-set crisis-interventions 
      { crisis-id: crisis-id }
      {
        patient-hash: patient-hash,
        responding-therapist: responding-therapist,
        severity-level: severity-level,
        intervention-time: block-height,
        resolution-status: "active",
        follow-up-required: (>= severity-level u7),
        emergency-contacts-notified: (>= severity-level u8)
      }
    )
    (var-set crisis-counter crisis-id)
    (ok crisis-id)
  )
)

;; Update session with encrypted notes
(define-public (update-session-notes (session-id uint) (notes-hash (buff 32)) (therapist-id principal))
  (match (map-get? therapy-sessions { session-id: session-id })
    session-data 
    (begin
      (asserts! (is-eq (get therapist-id session-data) therapist-id) ERR-UNAUTHORIZED)
      (map-set therapy-sessions 
        { session-id: session-id }
        (merge session-data {
          encrypted-notes-hash: notes-hash,
          status: "completed"
        })
      )
      (ok true)
    )
    ERR-NOT-FOUND
  )
)

;; Complete crisis intervention
(define-public (resolve-crisis-intervention (crisis-id uint) 
                                            (resolution-status (string-ascii 30))
                                            (therapist-id principal))
  (match (map-get? crisis-interventions { crisis-id: crisis-id })
    crisis-data 
    (begin
      (asserts! (is-eq (get responding-therapist crisis-data) therapist-id) ERR-UNAUTHORIZED)
      (map-set crisis-interventions 
        { crisis-id: crisis-id }
        (merge crisis-data {
          resolution-status: resolution-status
        })
      )
      (ok true)
    )
    ERR-NOT-FOUND
  )
)

;; Register specialization for matching
(define-public (register-specialization (specialization (string-ascii 30))
                                         (description (string-ascii 100))
                                         (crisis-capable bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (map-set specializations 
      { specialization: specialization }
      {
        certified-count: u0,
        demand-level: u1,
        crisis-capable: crisis-capable,
        description: description
      }
    )
    (ok true)
  )
)

;; Get total statistics for the platform
(define-read-only (get-platform-stats)
  {
    total-therapists: (var-get total-therapists),
    total-patients: (var-get total-patients),
    total-sessions: (var-get session-counter),
    total-crisis-interventions: (var-get crisis-counter)
  }
)

;; Privacy-preserving therapist matching based on specializations
(define-read-only (find-matching-therapists (patient-hash (buff 32)))
  (match (map-get? patient-preferences { patient-id: patient-hash })
    patient-prefs 
    (let 
      (
        (preferred-specs (get preferred-specializations patient-prefs))
        (needs-crisis-support (get crisis-support-needed patient-prefs))
      )
      (some {
        matching-criteria: preferred-specs,
        crisis-support-required: needs-crisis-support,
        anonymity-level: (get anonymity-level patient-prefs)
      })
    )
    none
  )
)
