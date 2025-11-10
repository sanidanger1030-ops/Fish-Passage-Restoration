;; Barrier Registry Contract
;; Catalog culverts, dams, and screens with passability scores

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-passability (err u103))
(define-constant err-unauthorized (err u104))

;; Barrier types
(define-constant BARRIER-TYPE-CULVERT u1)
(define-constant BARRIER-TYPE-DAM u2)
(define-constant BARRIER-TYPE-SCREEN u3)

;; Data Variables
(define-data-var barrier-count uint u0)
(define-data-var next-barrier-id uint u1)

;; Data Maps
(define-map barriers
  { barrier-id: uint }
  {
    name: (string-ascii 100),
    barrier-type: uint,
    latitude: int,
    longitude: int,
    passability-score: uint,
    condition: (string-ascii 50),
    installation-date: uint,
    last-assessment: uint,
    owner: principal,
    jurisdiction: (string-ascii 100),
    stream-name: (string-ascii 100),
    removal-status: bool,
    created-by: principal,
    created-at: uint
  }
)

(define-map barrier-history
  { barrier-id: uint, history-id: uint }
  {
    modification-date: uint,
    passability-before: uint,
    passability-after: uint,
    modification-type: (string-ascii 100),
    notes: (string-ascii 500),
    modified-by: principal
  }
)

(define-map assessors
  { assessor: principal }
  { authorized: bool, assessments-count: uint }
)

(define-map barrier-assessments
  { barrier-id: uint }
  { history-count: uint }
)

;; Authorization Functions
(define-public (authorize-assessor (assessor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set assessors { assessor: assessor } { authorized: true, assessments-count: u0 }))
  )
)

(define-public (revoke-assessor (assessor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set assessors { assessor: assessor } { authorized: false, assessments-count: u0 }))
  )
)

(define-read-only (is-authorized-assessor (assessor principal))
  (default-to false (get authorized (map-get? assessors { assessor: assessor })))
)

;; Barrier Registration Functions
(define-public (register-barrier
  (name (string-ascii 100))
  (barrier-type uint)
  (latitude int)
  (longitude int)
  (passability-score uint)
  (condition (string-ascii 50))
  (installation-date uint)
  (jurisdiction (string-ascii 100))
  (stream-name (string-ascii 100))
)
  (let
    (
      (barrier-id (var-get next-barrier-id))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-assessor tx-sender)) err-unauthorized)
    (asserts! (<= passability-score u100) err-invalid-passability)
    (asserts! (or (is-eq barrier-type BARRIER-TYPE-CULVERT) 
                  (is-eq barrier-type BARRIER-TYPE-DAM) 
                  (is-eq barrier-type BARRIER-TYPE-SCREEN)) err-invalid-passability)
    
    (map-set barriers
      { barrier-id: barrier-id }
      {
        name: name,
        barrier-type: barrier-type,
        latitude: latitude,
        longitude: longitude,
        passability-score: passability-score,
        condition: condition,
        installation-date: installation-date,
        last-assessment: stacks-block-height,
        owner: tx-sender,
        jurisdiction: jurisdiction,
        stream-name: stream-name,
        removal-status: false,
        created-by: tx-sender,
        created-at: stacks-block-height
      }
    )
    
    (map-set barrier-assessments { barrier-id: barrier-id } { history-count: u0 })
    (var-set next-barrier-id (+ barrier-id u1))
    (var-set barrier-count (+ (var-get barrier-count) u1))
    (ok barrier-id)
  )
)

;; Update Barrier Functions
(define-public (update-passability-score
  (barrier-id uint)
  (new-score uint)
  (notes (string-ascii 500))
)
  (let
    (
      (barrier (unwrap! (map-get? barriers { barrier-id: barrier-id }) err-not-found))
      (assessment-data (unwrap! (map-get? barrier-assessments { barrier-id: barrier-id }) err-not-found))
      (history-count (get history-count assessment-data))
      (old-score (get passability-score barrier))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-assessor tx-sender)) err-unauthorized)
    (asserts! (<= new-score u100) err-invalid-passability)
    
    (map-set barriers
      { barrier-id: barrier-id }
      (merge barrier { 
        passability-score: new-score,
        last-assessment: stacks-block-height
      })
    )
    
    (map-set barrier-history
      { barrier-id: barrier-id, history-id: history-count }
      {
        modification-date: stacks-block-height,
        passability-before: old-score,
        passability-after: new-score,
        modification-type: "passability-update",
        notes: notes,
        modified-by: tx-sender
      }
    )
    
    (map-set barrier-assessments 
      { barrier-id: barrier-id } 
      { history-count: (+ history-count u1) }
    )
    
    (ok true)
  )
)

(define-public (mark-barrier-removed
  (barrier-id uint)
  (notes (string-ascii 500))
)
  (let
    (
      (barrier (unwrap! (map-get? barriers { barrier-id: barrier-id }) err-not-found))
      (assessment-data (unwrap! (map-get? barrier-assessments { barrier-id: barrier-id }) err-not-found))
      (history-count (get history-count assessment-data))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-assessor tx-sender)) err-unauthorized)
    
    (map-set barriers
      { barrier-id: barrier-id }
      (merge barrier { removal-status: true })
    )
    
    (map-set barrier-history
      { barrier-id: barrier-id, history-id: history-count }
      {
        modification-date: stacks-block-height,
        passability-before: (get passability-score barrier),
        passability-after: u100,
        modification-type: "barrier-removed",
        notes: notes,
        modified-by: tx-sender
      }
    )
    
    (map-set barrier-assessments 
      { barrier-id: barrier-id } 
      { history-count: (+ history-count u1) }
    )
    
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-barrier (barrier-id uint))
  (ok (map-get? barriers { barrier-id: barrier-id }))
)

(define-read-only (get-barrier-history (barrier-id uint) (history-id uint))
  (ok (map-get? barrier-history { barrier-id: barrier-id, history-id: history-id }))
)

(define-read-only (get-barrier-count)
  (ok (var-get barrier-count))
)

(define-read-only (get-history-count (barrier-id uint))
  (ok (get history-count (map-get? barrier-assessments { barrier-id: barrier-id })))
)

(define-read-only (is-barrier-removed (barrier-id uint))
  (ok (default-to false (get removal-status (map-get? barriers { barrier-id: barrier-id }))))
)

(define-read-only (get-barrier-passability (barrier-id uint))
  (ok (get passability-score (map-get? barriers { barrier-id: barrier-id })))
)

;; title: barrier-registry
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

