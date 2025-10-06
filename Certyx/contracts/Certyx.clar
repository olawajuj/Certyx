;; Certyx Smart Contract
;; A comprehensive educational credential and course management system

;; Constants
(define-constant system-admin tx-sender)
(define-constant err-admin-required (err u400))
(define-constant err-not-found (err u401))
(define-constant err-unauthorized-access (err u402))
(define-constant err-invalid-parameter (err u403))
(define-constant err-duplicate-record (err u404))
(define-constant err-invalid-progression (err u405))
(define-constant err-funds-unavailable (err u406))

;; Data Variables
(define-data-var next-course-id uint u1)
(define-data-var next-achievement-id uint u1)
(define-data-var system-operational bool true)
(define-data-var credential-cost uint u1000000) ;; 1 STX in microSTX

;; Course Progression Enum
(define-constant progression-draft u0)
(define-constant progression-published u1)
(define-constant progression-concluded u2)
(define-constant progression-accredited u3)
(define-constant progression-archived u4)

;; Data Maps
(define-map educational-courses
  { course-id: uint }
  {
    instructor: principal,
    course-title: (string-ascii 100),
    syllabus: (string-ascii 500),
    subject-area: (string-ascii 50),
    enrollment-fee: uint,
    revenue-collected: uint,
    progression: uint,
    published-at: uint,
    accredited-at: (optional uint),
    accreditor: (optional principal)
  }
)

(define-map course-achievements
  { course-id: uint, achievement-id: uint }
  {
    achievement-name: (string-ascii 100),
    performance-value: uint,
    grade-unit: (string-ascii 20),
    recorded-at: uint,
    validated: bool,
    accreditor: (optional principal)
  }
)

(define-map course-enrollments
  { course-id: uint, student: principal }
  {
    tuition-paid: uint,
    enrolled-at: uint
  }
)

(define-map accredited-institutions
  { institution: principal }
  {
    institution-title: (string-ascii 100),
    accredited-at: uint,
    accreditor: principal
  }
)

(define-map learner-records
  { learner: principal }
  {
    full-name: (string-ascii 100),
    merit-points: uint,
    total-invested: uint,
    courses-created: uint,
    courses-finished: uint
  }
)

;; Authorization Maps
(define-map credential-accreditors
  { accreditor: principal }
  { validated: bool }
)

;; Public Functions

;; Publish a new educational course
(define-public (publish-course (course-title (string-ascii 100)) (syllabus (string-ascii 500)) (subject-area (string-ascii 50)) (enrollment-fee uint))
  (let (
    (course-id (var-get next-course-id))
    (timestamp burn-block-height)
  )
    (asserts! (var-get system-operational) (err u407))
    (asserts! (> enrollment-fee u0) err-invalid-parameter)
    
    (map-set educational-courses
      { course-id: course-id }
      {
        instructor: tx-sender,
        course-title: course-title,
        syllabus: syllabus,
        subject-area: subject-area,
        enrollment-fee: enrollment-fee,
        revenue-collected: u0,
        progression: progression-draft,
        published-at: timestamp,
        accredited-at: none,
        accreditor: none
      }
    )
    
    ;; Update learner records
    (update-learner-courses-created tx-sender)
    
    ;; Increment next course ID
    (var-set next-course-id (+ course-id u1))
    
    (ok course-id)
  )
)

;; Enroll in a course
(define-public (enroll-in-course (course-id uint) (tuition-paid uint))
  (let (
    (course (unwrap! (map-get? educational-courses { course-id: course-id }) err-not-found))
    (timestamp burn-block-height)
  )
    (asserts! (var-get system-operational) (err u407))
    (asserts! (> tuition-paid u0) err-invalid-parameter)
    (asserts! (is-eq (get progression course) progression-published) err-invalid-progression)
    
    ;; Transfer STX from sender to contract
    (try! (stx-transfer? tuition-paid tx-sender (as-contract tx-sender)))
    
    ;; Update course revenue
    (map-set educational-courses
      { course-id: course-id }
      (merge course { revenue-collected: (+ (get revenue-collected course) tuition-paid) })
    )
    
    ;; Record enrollment
    (map-set course-enrollments
      { course-id: course-id, student: tx-sender }
      {
        tuition-paid: (+ tuition-paid (default-to u0 (get tuition-paid (map-get? course-enrollments { course-id: course-id, student: tx-sender })))),
        enrolled-at: timestamp
      }
    )
    
    ;; Update learner records
    (update-learner-investment tx-sender tuition-paid)
    
    (ok true)
  )
)

;; Record student achievement
(define-public (record-achievement (course-id uint) (achievement-name (string-ascii 100)) (performance-value uint) (grade-unit (string-ascii 20)))
  (let (
    (course (unwrap! (map-get? educational-courses { course-id: course-id }) err-not-found))
    (achievement-id (var-get next-achievement-id))
    (timestamp burn-block-height)
  )
    (asserts! (var-get system-operational) (err u407))
    (asserts! (is-eq (get instructor course) tx-sender) err-unauthorized-access)
    (asserts! (>= (get progression course) progression-published) err-invalid-progression)
    
    (map-set course-achievements
      { course-id: course-id, achievement-id: achievement-id }
      {
        achievement-name: achievement-name,
        performance-value: performance-value,
        grade-unit: grade-unit,
        recorded-at: timestamp,
        validated: false,
        accreditor: none
      }
    )
    
    (var-set next-achievement-id (+ achievement-id u1))
    
    (ok achievement-id)
  )
)

;; Validate achievement (only authorized accreditors)
(define-public (validate-achievement (course-id uint) (achievement-id uint))
  (let (
    (achievement (unwrap! (map-get? course-achievements { course-id: course-id, achievement-id: achievement-id }) err-not-found))
    (accreditor-status (default-to { validated: false } (map-get? credential-accreditors { accreditor: tx-sender })))
  )
    (asserts! (var-get system-operational) (err u407))
    (asserts! (get validated accreditor-status) err-unauthorized-access)
    
    (map-set course-achievements
      { course-id: course-id, achievement-id: achievement-id }
      (merge achievement { validated: true, accreditor: (some tx-sender) })
    )
    
    (ok true)
  )
)

;; Accredit course (only authorized accreditors)
(define-public (accredit-course (course-id uint))
  (let (
    (course (unwrap! (map-get? educational-courses { course-id: course-id }) err-not-found))
    (accreditor-status (default-to { validated: false } (map-get? credential-accreditors { accreditor: tx-sender })))
    (timestamp burn-block-height)
  )
    (asserts! (var-get system-operational) (err u407))
    (asserts! (get validated accreditor-status) err-unauthorized-access)
    (asserts! (is-eq (get progression course) progression-concluded) err-invalid-progression)
    
    ;; Pay credential cost
    (try! (stx-transfer? (var-get credential-cost) tx-sender (as-contract tx-sender)))
    
    (map-set educational-courses
      { course-id: course-id }
      (merge course { 
        progression: progression-accredited,
        accredited-at: (some timestamp),
        accreditor: (some tx-sender)
      })
    )
    
    ;; Update instructor's merit points
    (increase-merit-points (get instructor course) u10)
    
    (ok true)
  )
)

;; Make course available (instructor only)
(define-public (make-course-available (course-id uint))
  (let (
    (course (unwrap! (map-get? educational-courses { course-id: course-id }) err-not-found))
  )
    (asserts! (var-get system-operational) (err u407))
    (asserts! (is-eq (get instructor course) tx-sender) err-unauthorized-access)
    (asserts! (is-eq (get progression course) progression-draft) err-invalid-progression)
    
    (map-set educational-courses
      { course-id: course-id }
      (merge course { progression: progression-published })
    )
    
    (ok true)
  )
)

;; Conclude course (instructor only)
(define-public (conclude-course (course-id uint))
  (let (
    (course (unwrap! (map-get? educational-courses { course-id: course-id }) err-not-found))
  )
    (asserts! (var-get system-operational) (err u407))
    (asserts! (is-eq (get instructor course) tx-sender) err-unauthorized-access)
    (asserts! (is-eq (get progression course) progression-published) err-invalid-progression)
    
    (map-set educational-courses
      { course-id: course-id }
      (merge course { progression: progression-concluded })
    )
    
    ;; Update learner records
    (update-learner-completion tx-sender)
    
    (ok true)
  )
)

;; Claim revenue (instructor only, for concluded courses)
(define-public (claim-revenue (course-id uint) (amount uint))
  (let (
    (course (unwrap! (map-get? educational-courses { course-id: course-id }) err-not-found))
  )
    (asserts! (var-get system-operational) (err u407))
    (asserts! (is-eq (get instructor course) tx-sender) err-unauthorized-access)
    (asserts! (>= (get progression course) progression-concluded) err-invalid-progression)
    (asserts! (<= amount (get revenue-collected course)) err-funds-unavailable)
    
    ;; Transfer STX from contract to instructor
    (try! (as-contract (stx-transfer? amount tx-sender (get instructor course))))
    
    ;; Update revenue collected
    (map-set educational-courses
      { course-id: course-id }
      (merge course { revenue-collected: (- (get revenue-collected course) amount) })
    )
    
    (ok true)
  )
)

;; Register learner record
(define-public (register-learner (full-name (string-ascii 100)))
  (begin
    (asserts! (var-get system-operational) (err u407))
    (asserts! (is-none (map-get? learner-records { learner: tx-sender })) err-duplicate-record)
    
    (map-set learner-records
      { learner: tx-sender }
      {
        full-name: full-name,
        merit-points: u0,
        total-invested: u0,
        courses-created: u0,
        courses-finished: u0
      }
    )
    
    (ok true)
  )
)

;; Admin Functions

;; Validate accreditor (system admin only)
(define-public (validate-accreditor (accreditor principal))
  (begin
    (asserts! (is-eq tx-sender system-admin) err-admin-required)
    
    (map-set credential-accreditors
      { accreditor: accreditor }
      { validated: true }
    )
    
    (ok true)
  )
)

;; Invalidate accreditor (system admin only)
(define-public (invalidate-accreditor (accreditor principal))
  (begin
    (asserts! (is-eq tx-sender system-admin) err-admin-required)
    
    (map-set credential-accreditors
      { accreditor: accreditor }
      { validated: false }
    )
    
    (ok true)
  )
)

;; Update credential cost (system admin only)
(define-public (update-credential-cost (cost uint))
  (begin
    (asserts! (is-eq tx-sender system-admin) err-admin-required)
    (var-set credential-cost cost)
    (ok true)
  )
)

;; Toggle system status (system admin only)
(define-public (toggle-system-status (operational bool))
  (begin
    (asserts! (is-eq tx-sender system-admin) err-admin-required)
    (var-set system-operational operational)
    (ok true)
  )
)

;; Private Functions

;; Update learner records for new course
(define-private (update-learner-courses-created (learner principal))
  (let (
    (record (default-to { full-name: "", merit-points: u0, total-invested: u0, courses-created: u0, courses-finished: u0 } 
                        (map-get? learner-records { learner: learner })))
  )
    (map-set learner-records
      { learner: learner }
      (merge record { courses-created: (+ (get courses-created record) u1) })
    )
  )
)

;; Update learner records for investment
(define-private (update-learner-investment (learner principal) (amount uint))
  (let (
    (record (default-to { full-name: "", merit-points: u0, total-invested: u0, courses-created: u0, courses-finished: u0 } 
                        (map-get? learner-records { learner: learner })))
  )
    (map-set learner-records
      { learner: learner }
      (merge record { 
        total-invested: (+ (get total-invested record) amount),
        merit-points: (+ (get merit-points record) u1)
      })
    )
  )
)

;; Update learner records for completion
(define-private (update-learner-completion (learner principal))
  (let (
    (record (default-to { full-name: "", merit-points: u0, total-invested: u0, courses-created: u0, courses-finished: u0 } 
                        (map-get? learner-records { learner: learner })))
  )
    (map-set learner-records
      { learner: learner }
      (merge record { 
        courses-finished: (+ (get courses-finished record) u1),
        merit-points: (+ (get merit-points record) u5)
      })
    )
  )
)

;; Increase merit points
(define-private (increase-merit-points (learner principal) (points uint))
  (let (
    (record (default-to { full-name: "", merit-points: u0, total-invested: u0, courses-created: u0, courses-finished: u0 } 
                        (map-get? learner-records { learner: learner })))
  )
    (map-set learner-records
      { learner: learner }
      (merge record { merit-points: (+ (get merit-points record) points) })
    )
  )
)

;; Read-only Functions

;; Get course details
(define-read-only (get-course (course-id uint))
  (map-get? educational-courses { course-id: course-id })
)

;; Get course achievement
(define-read-only (get-achievement (course-id uint) (achievement-id uint))
  (map-get? course-achievements { course-id: course-id, achievement-id: achievement-id })
)

;; Get student enrollment
(define-read-only (get-enrollment (course-id uint) (student principal))
  (map-get? course-enrollments { course-id: course-id, student: student })
)

;; Get learner record
(define-read-only (get-learner-record (learner principal))
  (map-get? learner-records { learner: learner })
)

;; Check if accreditor is validated
(define-read-only (is-validated-accreditor (accreditor principal))
  (default-to false (get validated (map-get? credential-accreditors { accreditor: accreditor })))
)

;; Get system metrics
(define-read-only (get-system-metrics)
  {
    total-courses: (- (var-get next-course-id) u1),
    total-achievements: (- (var-get next-achievement-id) u1),
    credential-cost: (var-get credential-cost),
    system-operational: (var-get system-operational)
  }
)

;; Get system vault balance
(define-read-only (get-system-vault)
  (stx-get-balance (as-contract tx-sender))
)