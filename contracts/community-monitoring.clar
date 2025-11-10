;; Community Monitoring Contract
;; Citizen science observations and eDNA sampling rewards

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u500))
(define-constant err-not-found (err u501))
(define-constant err-unauthorized (err u502))
(define-constant err-invalid-input (err u503))

;; Observation types
(define-constant OBS-TYPE-BARRIER u1)
(define-constant OBS-TYPE-SPECIES u2)
(define-constant OBS-TYPE-EDNA u3)

;; Data Variables
(define-data-var observer-count uint u0)
(define-data-var next-observation-id uint u1)
(define-data-var total-rewards-issued uint u0)

;; Data Maps
(define-map observers
  { observer: principal }
  {
    reputation: uint,
    total-observations: uint,
    rewards-earned: uint,
    active: bool
  }
)

(define-map observations
  { observation-id: uint }
  {
    observer: principal,
    obs-type: uint,
    barrier-id: (optional uint),
    species-name: (optional (string-ascii 100)),
    edna-sample-hash: (optional (string-ascii 64)),
    latitude: int,
    longitude: int,
    timestamp: uint,
    quality-score: uint,
    verified: bool,
    verifier: (optional principal),
    notes: (string-ascii 500)
  }
)

(define-map verification-queue
  { observation-id: uint }
  {
    queued-at: uint,
    priority: uint
  }
)

(define-map authorized-verifiers
  { verifier: principal }
  { authorized: bool, verifications: uint }
)

;; Observer Management
(define-public (register-observer)
  (let
    (
      (existing (map-get? observers { observer: tx-sender }))
    )
    (if (is-some existing)
      (ok false)
      (begin
        (map-set observers { observer: tx-sender } { reputation: u1, total-observations: u0, rewards-earned: u0, active: true })
        (var-set observer-count (+ (var-get observer-count) u1))
        (ok true)
      )
    )
  )
)

(define-public (deactivate-observer (observer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set observers { observer: observer } { reputation: u0, total-observations: u0, rewards-earned: u0, active: false }))
  )
)

(define-public (authorize-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers { verifier: verifier } { authorized: true, verifications: u0 }))
  )
)

(define-public (revoke-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers { verifier: verifier } { authorized: false, verifications: u0 }))
  )
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false (get authorized (map-get? authorized-verifiers { verifier: verifier })))
)

;; Observation Submission
(define-public (submit-observation
  (obs-type uint)
  (barrier-id (optional uint))
  (species-name (optional (string-ascii 100)))
  (edna-sample-hash (optional (string-ascii 64)))
  (latitude int)
  (longitude int)
  (notes (string-ascii 500))
)
  (let
    (
      (observer (default-to { reputation: u0, total-observations: u0, rewards-earned: u0, active: false } (map-get? observers { observer: tx-sender })))
      (observation-id (var-get next-observation-id))
      (priority (if (or (is-eq obs-type OBS-TYPE-SPECIES) (is-eq obs-type OBS-TYPE-EDNA)) u10 u5))
    )
    (asserts! (get active observer) err-unauthorized)
    (asserts! (or (is-some barrier-id) (is-some species-name) (is-some edna-sample-hash)) err-invalid-input)
    
    (map-set observations
      { observation-id: observation-id }
      {
        observer: tx-sender,
        obs-type: obs-type,
        barrier-id: barrier-id,
        species-name: species-name,
        edna-sample-hash: edna-sample-hash,
        latitude: latitude,
        longitude: longitude,
        timestamp: stacks-block-height,
        quality-score: u0,
        verified: false,
        verifier: none,
        notes: notes
      }
    )
    
    (map-set verification-queue { observation-id: observation-id } { queued-at: stacks-block-height, priority: priority })
    
    (map-set observers { observer: tx-sender }
      { reputation: (+ (get reputation observer) u1), total-observations: (+ (get total-observations observer) u1), rewards-earned: (get rewards-earned observer), active: true }
    )
    
    (var-set next-observation-id (+ observation-id u1))
    (ok observation-id)
  )
)

;; Verification and Rewards
(define-public (verify-observation (observation-id uint) (quality-score uint))
  (let
    (
      (observation (unwrap! (map-get? observations { observation-id: observation-id }) err-not-found))
      (observer (unwrap! (map-get? observers { observer: (get observer observation) }) err-not-found))
      (verifier-data (map-get? authorized-verifiers { verifier: tx-sender }))
      (verifications (default-to u0 (get verifications verifier-data)))
      (reward (if (>= quality-score u80) u10 (if (>= quality-score u50) u5 u1)))
    )
    (asserts! (is-authorized-verifier tx-sender) err-unauthorized)
    
    (map-set observations
      { observation-id: observation-id }
      (merge observation { verified: true, quality-score: quality-score, verifier: (some tx-sender) })
    )
    
    (map-set observers
      { observer: (get observer observation) }
      { reputation: (+ (get reputation observer) quality-score), total-observations: (get total-observations observer), rewards-earned: (+ (get rewards-earned observer) reward), active: true }
    )
    
    (map-set authorized-verifiers
      { verifier: tx-sender }
      (merge (unwrap! verifier-data err-not-found) { verifications: (+ verifications u1) })
    )
    
    (var-set total-rewards-issued (+ (var-get total-rewards-issued) reward))
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-observer (observer principal))
  (ok (map-get? observers { observer: observer }))
)

(define-read-only (get-observation (observation-id uint))
  (ok (map-get? observations { observation-id: observation-id }))
)

(define-read-only (get-observer-count)
  (ok (var-get observer-count))
)

(define-read-only (get-total-rewards)
  (ok (var-get total-rewards-issued))
)

(define-read-only (is-verified (observation-id uint))
  (ok (default-to false (get verified (map-get? observations { observation-id: observation-id }))))
)

;; title: community-monitoring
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

