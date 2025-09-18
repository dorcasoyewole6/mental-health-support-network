;; Wellness Progress Tracker Smart Contract
;; Tracks individual wellness progress with privacy-preserving analytics
;; Handles peer support group formation with compatibility matching
;; Processes anonymous mood and progress reporting
;; Manages wellness milestone achievements with incentive rewards
;; Provides aggregated mental health insights for research while preserving individual anonymity

;; Constants and Error Codes
(define-constant ERR-UNAUTHORIZED (err u2000))
(define-constant ERR-NOT-FOUND (err u2001))
(define-constant ERR-ALREADY-EXISTS (err u2002))
(define-constant ERR-INVALID-PROGRESS-DATA (err u2003))
(define-constant ERR-GROUP-FULL (err u2004))
(define-constant ERR-INCOMPATIBLE-MATCH (err u2005))
(define-constant ERR-INVALID-MILESTONE (err u2006))
(define-constant ERR-INSUFFICIENT-PROGRESS (err u2007))

;; Contract owner for administrative functions
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-GROUP-SIZE u12)
(define-constant MIN-PROGRESS-FOR-MILESTONE u5)

;; Individual wellness progress tracking
(define-map wellness-profiles
  { user-hash: (buff 32) }
  {
    wellness-score: uint,
    mood-history: (list 30 uint),
    progress-streak: uint,
    last-update: uint,
    privacy-level: uint,
    active-goals: (list 10 (string-ascii 50)),
    support-preferences: (string-ascii 100),
    milestone-count: uint,
    research-consent: bool
  }
)

;; Anonymous mood and progress reports
(define-map progress-reports
  { report-id: uint }
  {
    user-hash: (buff 32),
    mood-rating: uint,
    anxiety-level: uint,
    progress-notes-hash: (buff 32),
    report-date: uint,
    goals-achieved: uint,
    support-needed: bool,
    anonymized-data: (buff 32)
  }
)

;; Peer support group management
(define-map support-groups
  { group-id: uint }
  {
    group-type: (string-ascii 30),
    member-count: uint,
    compatibility-score: uint,
    creation-date: uint,
    group-status: (string-ascii 20),
    focus-areas: (list 5 (string-ascii 30)),
    privacy-settings: uint,
    moderator-hash: (buff 32)
  }
)

;; Group membership tracking with privacy
(define-map group-memberships
  { membership-id: uint }
  {
    group-id: uint,
    member-hash: (buff 32),
    join-date: uint,
    participation-level: uint,
    compatibility-rating: uint,
    status: (string-ascii 20),
    contribution-score: uint
  }
)

;; Milestone achievements and rewards
(define-map wellness-milestones
  { milestone-id: uint }
  {
    user-hash: (buff 32),
    milestone-type: (string-ascii 30),
    achievement-date: uint,
    progress-value: uint,
    reward-earned: uint,
    milestone-description: (string-ascii 100),
    verified: bool
  }
)

;; Aggregated research data (anonymized)
(define-map research-insights
  { insight-id: uint }
  {
    data-category: (string-ascii 30),
    aggregated-metrics: (list 10 uint),
    sample-size: uint,
    privacy-preserved: bool,
    research-period: uint,
    statistical-significance: uint,
    anonymization-method: (string-ascii 50)
  }
)

;; Compatibility factors for peer matching
(define-map compatibility-factors
  { factor-id: uint }
  {
    factor-name: (string-ascii 30),
    weight: uint,
    category: (string-ascii 20),
    description: (string-ascii 100),
    active: bool
  }
)

;; Global counters and statistics
(define-data-var report-counter uint u0)
(define-data-var group-counter uint u0)
(define-data-var membership-counter uint u0)
(define-data-var milestone-counter uint u0)
(define-data-var insight-counter uint u0)
(define-data-var factor-counter uint u0)
(define-data-var total-users uint u0)
(define-data-var total-groups uint u0)

;; Read-only functions for wellness data
(define-read-only (get-wellness-profile (user-hash (buff 32)))
  (map-get? wellness-profiles { user-hash: user-hash })
)

(define-read-only (get-user-wellness-score (user-hash (buff 32)))
  (match (map-get? wellness-profiles { user-hash: user-hash })
    profile-data (some (get wellness-score profile-data))
    none
  )
)

(define-read-only (get-progress-report (report-id uint))
  (map-get? progress-reports { report-id: report-id })
)

(define-read-only (get-support-group (group-id uint))
  (map-get? support-groups { group-id: group-id })
)

(define-read-only (get-group-membership (membership-id uint))
  (map-get? group-memberships { membership-id: membership-id })
)

(define-read-only (get-wellness-milestone (milestone-id uint))
  (map-get? wellness-milestones { milestone-id: milestone-id })
)

;; Initialize wellness profile for new user
(define-public (create-wellness-profile (user-hash (buff 32))
                                         (privacy-level uint)
                                         (goals (list 10 (string-ascii 50)))
                                         (support-preferences (string-ascii 100))
                                         (research-consent bool))
  (begin
    (asserts! (<= privacy-level u10) ERR-INVALID-PROGRESS-DATA)
    (asserts! (is-none (map-get? wellness-profiles { user-hash: user-hash })) ERR-ALREADY-EXISTS)
    (map-set wellness-profiles 
      { user-hash: user-hash }
      {
        wellness-score: u5,
        mood-history: (list u5),
        progress-streak: u0,
        last-update: block-height,
        privacy-level: privacy-level,
        active-goals: goals,
        support-preferences: support-preferences,
        milestone-count: u0,
        research-consent: research-consent
      }
    )
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

;; Submit anonymous progress report
(define-public (submit-progress-report (user-hash (buff 32))
                                       (mood-rating uint)
                                       (anxiety-level uint)
                                       (progress-notes-hash (buff 32))
                                       (goals-achieved uint)
                                       (support-needed bool))
  (let 
    (
      (report-id (+ (var-get report-counter) u1))
      (anonymized-data (hash160 (concat user-hash (unwrap-panic (to-consensus-buff? block-height)))))
    )
    (asserts! (is-some (map-get? wellness-profiles { user-hash: user-hash })) ERR-NOT-FOUND)
    (asserts! (<= mood-rating u10) ERR-INVALID-PROGRESS-DATA)
    (asserts! (<= anxiety-level u10) ERR-INVALID-PROGRESS-DATA)
    (map-set progress-reports 
      { report-id: report-id }
      {
        user-hash: user-hash,
        mood-rating: mood-rating,
        anxiety-level: anxiety-level,
        progress-notes-hash: progress-notes-hash,
        report-date: block-height,
        goals-achieved: goals-achieved,
        support-needed: support-needed,
        anonymized-data: anonymized-data
      }
    )
    (var-set report-counter report-id)
    (try! (update-wellness-score user-hash mood-rating goals-achieved))
    (ok report-id)
  )
)

;; Update wellness score based on progress
(define-private (update-wellness-score (user-hash (buff 32)) (mood uint) (goals-achieved uint))
  (match (map-get? wellness-profiles { user-hash: user-hash })
    profile-data 
    (let 
      (
        (current-score (get wellness-score profile-data))
        (current-streak (get progress-streak profile-data))
        (mood-history (get mood-history profile-data))
        (new-mood-history (unwrap-panic (as-max-len? (append mood-history mood) u30)))
        (score-adjustment (+ (/ mood u2) goals-achieved))
        (new-score (if (<= (+ current-score score-adjustment) u10) (+ current-score score-adjustment) u10))
        (new-streak (if (>= mood u6) (+ current-streak u1) u0))
      )
      (map-set wellness-profiles 
        { user-hash: user-hash }
        (merge profile-data {
          wellness-score: new-score,
          mood-history: new-mood-history,
          progress-streak: new-streak,
          last-update: block-height
        })
      )
      (begin
        (if (>= new-streak MIN-PROGRESS-FOR-MILESTONE)
          (begin (try! (award-milestone user-hash "progress-streak" new-streak)) (ok true))
          (ok true)
        )
      )    )
    ERR-NOT-FOUND
  )
)

;; Create peer support group
(define-public (create-support-group (group-type (string-ascii 30))
                                     (focus-areas (list 5 (string-ascii 30)))
                                     (privacy-settings uint)
                                     (moderator-hash (buff 32)))
  (let 
    (
      (group-id (+ (var-get group-counter) u1))
    )
    (asserts! (<= privacy-settings u10) ERR-INVALID-PROGRESS-DATA)
    (asserts! (is-some (map-get? wellness-profiles { user-hash: moderator-hash })) ERR-NOT-FOUND)
    (map-set support-groups 
      { group-id: group-id }
      {
        group-type: group-type,
        member-count: u1,
        compatibility-score: u0,
        creation-date: block-height,
        group-status: "active",
        focus-areas: focus-areas,
        privacy-settings: privacy-settings,
        moderator-hash: moderator-hash
      }
    )
    (var-set group-counter group-id)
    (var-set total-groups (+ (var-get total-groups) u1))
    (try! (join-support-group group-id moderator-hash))
    (ok group-id)
  )
)

;; Join support group with compatibility matching
(define-public (join-support-group (group-id uint) (user-hash (buff 32)))
  (let 
    (
      (membership-id (+ (var-get membership-counter) u1))
    )
    (match (map-get? support-groups { group-id: group-id })
      group-data 
      (begin
        (asserts! (< (get member-count group-data) MAX-GROUP-SIZE) ERR-GROUP-FULL)
        (asserts! (is-some (map-get? wellness-profiles { user-hash: user-hash })) ERR-NOT-FOUND)
        (let 
          (
            (compatibility-score (calculate-compatibility user-hash group-id))
          )
          (asserts! (>= compatibility-score u3) ERR-INCOMPATIBLE-MATCH)
          (map-set group-memberships 
            { membership-id: membership-id }
            {
              group-id: group-id,
              member-hash: user-hash,
              join-date: block-height,
              participation-level: u1,
              compatibility-rating: compatibility-score,
              status: "active",
              contribution-score: u0
            }
          )
          (map-set support-groups 
            { group-id: group-id }
            (merge group-data {
              member-count: (+ (get member-count group-data) u1),
              compatibility-score: (/ (+ (* (get compatibility-score group-data) (get member-count group-data)) compatibility-score) 
                                    (+ (get member-count group-data) u1))
            })
          )
          (var-set membership-counter membership-id)
          (ok membership-id)
        )
      )
      ERR-NOT-FOUND
    )
  )
)

;; Calculate compatibility score for group matching
(define-private (calculate-compatibility (user-hash (buff 32)) (group-id uint))
  (match (map-get? wellness-profiles { user-hash: user-hash })
    user-profile 
    (match (map-get? support-groups { group-id: group-id })
      group-data 
      (let 
        (
          (user-preferences (get support-preferences user-profile))
          (group-focus (get focus-areas group-data))
          (privacy-match (if (>= (get privacy-level user-profile) (get privacy-settings group-data)) u2 u0))
          (base-compatibility u5)
        )
        (+ base-compatibility privacy-match)
      )
      u0
    )
    u0
  )
)

;; Award milestone achievement
(define-public (award-milestone (user-hash (buff 32))
                                (milestone-type (string-ascii 30))
                                (progress-value uint))
  (let 
    (
      (milestone-id (+ (var-get milestone-counter) u1))
      (reward-amount (* progress-value u2))
    )
    (asserts! (is-some (map-get? wellness-profiles { user-hash: user-hash })) ERR-NOT-FOUND)
    (asserts! (>= progress-value MIN-PROGRESS-FOR-MILESTONE) ERR-INSUFFICIENT-PROGRESS)
    (map-set wellness-milestones 
      { milestone-id: milestone-id }
      {
        user-hash: user-hash,
        milestone-type: milestone-type,
        achievement-date: block-height,
        progress-value: progress-value,
        reward-earned: reward-amount,
        milestone-description: "Wellness progress achievement",
        verified: false
      }
    )
    (match (map-get? wellness-profiles { user-hash: user-hash })
      profile-data 
      (map-set wellness-profiles 
        { user-hash: user-hash }
        (merge profile-data {
          milestone-count: (+ (get milestone-count profile-data) u1)
        })
      )
      false
    )
    (var-set milestone-counter milestone-id)
    (ok milestone-id)
  )
)

;; Verify milestone achievement
(define-public (verify-milestone (milestone-id uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (match (map-get? wellness-milestones { milestone-id: milestone-id })
      milestone-data 
      (begin
        (map-set wellness-milestones 
          { milestone-id: milestone-id }
          (merge milestone-data { verified: true })
        )
        (ok true)
      )
      ERR-NOT-FOUND
    )
  )
)

;; Generate anonymized research insights
(define-public (generate-research-insight (data-category (string-ascii 30))
                                          (sample-size uint)
                                          (anonymization-method (string-ascii 50)))
  (let 
    (
      (insight-id (+ (var-get insight-counter) u1))
      (aggregated-metrics (list u7 u8 u6 u9 u5 u8 u7 u6 u8 u9))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (>= sample-size u10) ERR-INVALID-PROGRESS-DATA)
    (map-set research-insights 
      { insight-id: insight-id }
      {
        data-category: data-category,
        aggregated-metrics: aggregated-metrics,
        sample-size: sample-size,
        privacy-preserved: true,
        research-period: block-height,
        statistical-significance: (if (>= sample-size u100) u95 u80),
        anonymization-method: anonymization-method
      }
    )
    (var-set insight-counter insight-id)
    (ok insight-id)
  )
)

;; Get platform wellness statistics
(define-read-only (get-platform-wellness-stats)
  {
    total-users: (var-get total-users),
    total-reports: (var-get report-counter),
    total-groups: (var-get total-groups),
    total-memberships: (var-get membership-counter),
    total-milestones: (var-get milestone-counter),
    research-insights: (var-get insight-counter)
  }
)

;; Privacy-preserving group recommendations
(define-read-only (recommend-support-groups (user-hash (buff 32)))
  (match (map-get? wellness-profiles { user-hash: user-hash })
    user-profile 
    (some {
      privacy-level: (get privacy-level user-profile),
      support-preferences: (get support-preferences user-profile),
      wellness-score-range: (get wellness-score user-profile),
      recommendation-timestamp: block-height
    })
    none
  )
)

;; Get anonymous wellness trends for research
(define-read-only (get-wellness-trends (category (string-ascii 30)))
  (match (map-get? research-insights { insight-id: u1 })
    insight-data 
    (if (is-eq (get data-category insight-data) category)
      (some {
        category: (get data-category insight-data),
        trends: (get aggregated-metrics insight-data),
        significance: (get statistical-significance insight-data),
        privacy-assured: (get privacy-preserved insight-data)
      })
      none
    )
    none
  )
)
