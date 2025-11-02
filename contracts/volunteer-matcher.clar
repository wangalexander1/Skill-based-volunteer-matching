;; Volunteer Matcher Contract
;; Platform for matching skilled volunteers with nonprofit opportunities

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-not-verified (err u105))
(define-constant err-already-assigned (err u106))
(define-constant err-paused (err u107))
(define-constant err-invalid-status (err u108))

;; Status constants
(define-constant status-active u1)
(define-constant status-in-progress u2)
(define-constant status-completed u3)
(define-constant status-verified u4)

;; Data Variables
(define-data-var volunteer-nonce uint u0)
(define-data-var opportunity-nonce uint u0)
(define-data-var assignment-nonce uint u0)
(define-data-var platform-paused bool false)
(define-data-var total-hours-logged uint u0)
(define-data-var total-volunteers uint u0)
(define-data-var total-opportunities uint u0)

;; Data Maps
(define-map volunteers
    principal
    {
        name: (string-ascii 100),
        skills: (list 10 (string-ascii 50)),
        experience-level: uint,
        hours-available: uint,
        total-hours-contributed: uint,
        projects-completed: uint,
        reputation-score: uint,
        verified: bool,
        active: bool
    }
)

(define-map nonprofits
    principal
    {
        name: (string-ascii 100),
        verified: bool,
        opportunities-posted: uint,
        volunteers-engaged: uint,
        total-hours-received: uint
    }
)

(define-map opportunities
    uint
    {
        nonprofit: principal,
        title: (string-ascii 200),
        required-skills: (list 5 (string-ascii 50)),
        hours-needed: uint,
        experience-required: uint,
        status: uint,
        assigned-volunteer: (optional principal),
        created-at: uint,
        completed-at: (optional uint)
    }
)

(define-map assignments
    uint
    {
        opportunity-id: uint,
        volunteer: principal,
        nonprofit: principal,
        hours-logged: uint,
        status: uint,
        started-at: uint,
        completed-at: (optional uint),
        verified: bool
    }
)

(define-map volunteer-applications
    {volunteer: principal, opportunity-id: uint}
    {
        applied-at: uint,
        status: (string-ascii 20)
    }
)

(define-map skill-endorsements
    {volunteer: principal, skill: (string-ascii 50)}
    {
        endorsers: (list 20 principal),
        count: uint
    }
)

;; Private Functions

(define-private (calculate-match-score (volunteer-skills (list 10 (string-ascii 50))) (required-skills (list 5 (string-ascii 50))))
    (let
        (
            (skill-count (len volunteer-skills))
            (required-count (len required-skills))
        )
        ;; Simplified matching - returns base score
        (if (> skill-count u0) u75 u25)
    )
)

(define-private (update-reputation (volunteer principal) (hours-completed uint) (rating uint))
    (let
        (
            (volunteer-data (unwrap! (map-get? volunteers volunteer) false))
            (current-score (get reputation-score volunteer-data))
            (new-score (+ current-score rating))
        )
        (map-set volunteers volunteer (merge volunteer-data {
            reputation-score: new-score
        }))
        true
    )
)

;; Public Functions - Volunteer Management

(define-public (register-volunteer (name (string-ascii 100)) (skills (list 10 (string-ascii 50))) (experience-level uint) (hours-available uint))
    (begin
        (asserts! (not (var-get platform-paused)) err-paused)
        (asserts! (is-none (map-get? volunteers tx-sender)) err-already-exists)
        (asserts! (> (len skills) u0) err-invalid-input)
        (asserts! (> hours-available u0) err-invalid-input)
        
        (map-set volunteers tx-sender {
            name: name,
            skills: skills,
            experience-level: experience-level,
            hours-available: hours-available,
            total-hours-contributed: u0,
            projects-completed: u0,
            reputation-score: u100,
            verified: false,
            active: true
        })
        
        (var-set total-volunteers (+ (var-get total-volunteers) u1))
        (ok true)
    )
)

(define-public (update-volunteer-skills (skills (list 10 (string-ascii 50))) (hours-available uint))
    (let
        (
            (volunteer-data (unwrap! (map-get? volunteers tx-sender) err-not-found))
        )
        (asserts! (> (len skills) u0) err-invalid-input)
        
        (ok (map-set volunteers tx-sender (merge volunteer-data {
            skills: skills,
            hours-available: hours-available
        })))
    )
)

(define-public (verify-volunteer (volunteer principal))
    (let
        (
            (volunteer-data (unwrap! (map-get? volunteers volunteer) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (ok (map-set volunteers volunteer (merge volunteer-data {
            verified: true
        })))
    )
)

;; Public Functions - Nonprofit Management

(define-public (register-nonprofit (name (string-ascii 100)))
    (begin
        (asserts! (not (var-get platform-paused)) err-paused)
        (asserts! (is-none (map-get? nonprofits tx-sender)) err-already-exists)
        
        (ok (map-set nonprofits tx-sender {
            name: name,
            verified: false,
            opportunities-posted: u0,
            volunteers-engaged: u0,
            total-hours-received: u0
        }))
    )
)

(define-public (verify-nonprofit (nonprofit principal))
    (let
        (
            (nonprofit-data (unwrap! (map-get? nonprofits nonprofit) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (ok (map-set nonprofits nonprofit (merge nonprofit-data {
            verified: true
        })))
    )
)

;; Public Functions - Opportunity Management

(define-public (post-opportunity (title (string-ascii 200)) (required-skills (list 5 (string-ascii 50))) (hours-needed uint) (experience-required uint))
    (let
        (
            (opportunity-id (+ (var-get opportunity-nonce) u1))
            (nonprofit-data (unwrap! (map-get? nonprofits tx-sender) err-not-found))
        )
        (asserts! (not (var-get platform-paused)) err-paused)
        (asserts! (get verified nonprofit-data) err-not-verified)
        (asserts! (> (len required-skills) u0) err-invalid-input)
        (asserts! (> hours-needed u0) err-invalid-input)
        
        (map-set opportunities opportunity-id {
            nonprofit: tx-sender,
            title: title,
            required-skills: required-skills,
            hours-needed: hours-needed,
            experience-required: experience-required,
            status: status-active,
            assigned-volunteer: none,
            created-at: block-height,
            completed-at: none
        })
        
        (map-set nonprofits tx-sender (merge nonprofit-data {
            opportunities-posted: (+ (get opportunities-posted nonprofit-data) u1)
        }))
        
        (var-set opportunity-nonce opportunity-id)
        (var-set total-opportunities (+ (var-get total-opportunities) u1))
        (ok opportunity-id)
    )
)

(define-public (apply-to-opportunity (opportunity-id uint))
    (let
        (
            (opportunity (unwrap! (map-get? opportunities opportunity-id) err-not-found))
            (volunteer-data (unwrap! (map-get? volunteers tx-sender) err-not-found))
        )
        (asserts! (not (var-get platform-paused)) err-paused)
        (asserts! (get active volunteer-data) err-unauthorized)
        (asserts! (is-eq (get status opportunity) status-active) err-invalid-status)
        (asserts! (is-none (get assigned-volunteer opportunity)) err-already-assigned)
        
        (ok (map-set volunteer-applications
            {volunteer: tx-sender, opportunity-id: opportunity-id}
            {
                applied-at: block-height,
                status: "pending"
            }
        ))
    )
)

(define-public (assign-volunteer (opportunity-id uint) (volunteer principal))
    (let
        (
            (opportunity (unwrap! (map-get? opportunities opportunity-id) err-not-found))
            (volunteer-data (unwrap! (map-get? volunteers volunteer) err-not-found))
            (assignment-id (+ (var-get assignment-nonce) u1))
            (nonprofit-data (unwrap! (map-get? nonprofits tx-sender) err-not-found))
        )
        (asserts! (not (var-get platform-paused)) err-paused)
        (asserts! (is-eq (get nonprofit opportunity) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status opportunity) status-active) err-invalid-status)
        (asserts! (is-none (get assigned-volunteer opportunity)) err-already-assigned)
        
        (map-set opportunities opportunity-id (merge opportunity {
            assigned-volunteer: (some volunteer),
            status: status-in-progress
        }))
        
        (map-set assignments assignment-id {
            opportunity-id: opportunity-id,
            volunteer: volunteer,
            nonprofit: tx-sender,
            hours-logged: u0,
            status: status-in-progress,
            started-at: block-height,
            completed-at: none,
            verified: false
        })
        
        (map-set nonprofits tx-sender (merge nonprofit-data {
            volunteers-engaged: (+ (get volunteers-engaged nonprofit-data) u1)
        }))
        
        (var-set assignment-nonce assignment-id)
        (ok assignment-id)
    )
)

;; Public Functions - Hour Tracking

(define-public (log-hours (assignment-id uint) (hours uint))
    (let
        (
            (assignment (unwrap! (map-get? assignments assignment-id) err-not-found))
            (volunteer-data (unwrap! (map-get? volunteers tx-sender) err-not-found))
        )
        (asserts! (not (var-get platform-paused)) err-paused)
        (asserts! (is-eq (get volunteer assignment) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status assignment) status-in-progress) err-invalid-status)
        (asserts! (> hours u0) err-invalid-input)
        
        (map-set assignments assignment-id (merge assignment {
            hours-logged: (+ (get hours-logged assignment) hours)
        }))
        
        (var-set total-hours-logged (+ (var-get total-hours-logged) hours))
        (ok true)
    )
)

(define-public (complete-assignment (assignment-id uint))
    (let
        (
            (assignment (unwrap! (map-get? assignments assignment-id) err-not-found))
            (opportunity (unwrap! (map-get? opportunities (get opportunity-id assignment)) err-not-found))
        )
        (asserts! (not (var-get platform-paused)) err-paused)
        (asserts! (is-eq (get volunteer assignment) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status assignment) status-in-progress) err-invalid-status)
        
        (map-set assignments assignment-id (merge assignment {
            status: status-completed,
            completed-at: (some block-height)
        }))
        
        (map-set opportunities (get opportunity-id assignment) (merge opportunity {
            status: status-completed,
            completed-at: (some block-height)
        }))
        
        (ok true)
    )
)

(define-public (verify-contribution (assignment-id uint) (rating uint))
    (let
        (
            (assignment (unwrap! (map-get? assignments assignment-id) err-not-found))
            (volunteer-data (unwrap! (map-get? volunteers (get volunteer assignment)) err-not-found))
            (nonprofit-data (unwrap! (map-get? nonprofits tx-sender) err-not-found))
            (hours-logged (get hours-logged assignment))
        )
        (asserts! (not (var-get platform-paused)) err-paused)
        (asserts! (is-eq (get nonprofit assignment) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status assignment) status-completed) err-invalid-status)
        (asserts! (<= rating u100) err-invalid-input)
        
        (map-set assignments assignment-id (merge assignment {
            status: status-verified,
            verified: true
        }))
        
        (map-set volunteers (get volunteer assignment) (merge volunteer-data {
            total-hours-contributed: (+ (get total-hours-contributed volunteer-data) hours-logged),
            projects-completed: (+ (get projects-completed volunteer-data) u1),
            reputation-score: (+ (get reputation-score volunteer-data) rating)
        }))
        
        (map-set nonprofits tx-sender (merge nonprofit-data {
            total-hours-received: (+ (get total-hours-received nonprofit-data) hours-logged)
        }))
        
        (ok true)
    )
)

;; Public Functions - Skill Endorsements

(define-public (endorse-skill (volunteer principal) (skill (string-ascii 50)))
    (let
        (
            (endorsement (default-to
                {endorsers: (list), count: u0}
                (map-get? skill-endorsements {volunteer: volunteer, skill: skill})))
            (volunteer-data (unwrap! (map-get? volunteers volunteer) err-not-found))
        )
        (asserts! (not (var-get platform-paused)) err-paused)
        (asserts! (not (is-eq tx-sender volunteer)) err-unauthorized)
        
        (ok (map-set skill-endorsements
            {volunteer: volunteer, skill: skill}
            {
                endorsers: (unwrap-panic (as-max-len? (append (get endorsers endorsement) tx-sender) u20)),
                count: (+ (get count endorsement) u1)
            }
        ))
    )
)

;; Administrative Functions

(define-public (toggle-platform)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set platform-paused (not (var-get platform-paused))))
    )
)

;; Read-Only Functions

(define-read-only (get-volunteer (volunteer principal))
    (ok (map-get? volunteers volunteer))
)

(define-read-only (get-nonprofit (nonprofit principal))
    (ok (map-get? nonprofits nonprofit))
)

(define-read-only (get-opportunity (opportunity-id uint))
    (ok (map-get? opportunities opportunity-id))
)

(define-read-only (get-assignment (assignment-id uint))
    (ok (map-get? assignments assignment-id))
)

(define-read-only (get-application (volunteer principal) (opportunity-id uint))
    (ok (map-get? volunteer-applications {volunteer: volunteer, opportunity-id: opportunity-id}))
)

(define-read-only (get-skill-endorsements (volunteer principal) (skill (string-ascii 50)))
    (ok (map-get? skill-endorsements {volunteer: volunteer, skill: skill}))
)

(define-read-only (get-volunteer-impact (volunteer principal))
    (let
        (
            (volunteer-data (unwrap! (map-get? volunteers volunteer) err-not-found))
        )
        (ok {
            hours-contributed: (get total-hours-contributed volunteer-data),
            projects-completed: (get projects-completed volunteer-data),
            reputation: (get reputation-score volunteer-data)
        })
    )
)

(define-read-only (get-platform-stats)
    (ok {
        total-volunteers: (var-get total-volunteers),
        total-opportunities: (var-get total-opportunities),
        total-hours-logged: (var-get total-hours-logged),
        platform-paused: (var-get platform-paused)
    })
)


;; title: volunteer-matcher
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

