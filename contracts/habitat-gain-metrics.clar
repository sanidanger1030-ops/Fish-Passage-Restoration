;; Habitat Gain Metrics Contract
;; Connected stream miles, rearing habitat, and species occupancy

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-invalid-metric (err u303))
(define-constant err-already-exists (err u304))

;; Data Variables
(define-data-var project-count uint u0)
(define-data-var next-project-id uint u1)
(define-data-var total-stream-miles-connected uint u0)

;; Data Maps
(define-map restoration-projects
  { project-id: uint }
  {
    project-name: (string-ascii 100),
    barrier-id: uint,
    start-date: uint,
    completion-date: uint,
    status: (string-ascii 20),
    project-lead: principal,
    jurisdiction: (string-ascii 100),
    created-at: uint
  }
)

(define-map habitat-metrics
  { project-id: uint }
  {
    stream-miles-connected: uint,
    rearing-habitat-area: uint,
    spawning-habitat-area: uint,
    wetted-width-avg: uint,
    gradient-avg: uint,
    substrate-quality: uint,
    riparian-condition: uint,
    last-updated: uint
  }
)

(define-map species-occupancy
  { project-id: uint, species-id: uint }
  {
    species-name: (string-ascii 100),
    pre-restoration-present: bool,
    post-restoration-present: bool,
    population-estimate: uint,
    observation-date: uint,
    observer: principal,
    verification-status: bool
  }
)

(define-map project-species-count
  { project-id: uint }
  { species-count: uint }
)

(define-map authorized-biologists
  { biologist: principal }
  { authorized: bool, assessments-completed: uint }
)

(define-map ecological-value
  { project-id: uint }
  {
    biodiversity-score: uint,
    connectivity-score: uint,
    resilience-score: uint,
    total-value-score: uint,
    assessment-date: uint
  }
)

;; Authorization Functions
(define-public (authorize-biologist (biologist principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-biologists 
      { biologist: biologist } 
      { authorized: true, assessments-completed: u0 }
    ))
  )
)

(define-public (revoke-biologist (biologist principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-biologists 
      { biologist: biologist } 
      { authorized: false, assessments-completed: u0 }
    ))
  )
)

(define-read-only (is-authorized-biologist (biologist principal))
  (default-to false (get authorized (map-get? authorized-biologists { biologist: biologist })))
)

;; Project Management Functions
(define-public (create-restoration-project
  (project-name (string-ascii 100))
  (barrier-id uint)
  (start-date uint)
  (jurisdiction (string-ascii 100))
)
  (let
    (
      (project-id (var-get next-project-id))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-biologist tx-sender)) err-unauthorized)
    
    (map-set restoration-projects
      { project-id: project-id }
      {
        project-name: project-name,
        barrier-id: barrier-id,
        start-date: start-date,
        completion-date: u0,
        status: "active",
        project-lead: tx-sender,
        jurisdiction: jurisdiction,
        created-at: stacks-block-height
      }
    )
    
    (map-set habitat-metrics
      { project-id: project-id }
      {
        stream-miles-connected: u0,
        rearing-habitat-area: u0,
        spawning-habitat-area: u0,
        wetted-width-avg: u0,
        gradient-avg: u0,
        substrate-quality: u0,
        riparian-condition: u0,
        last-updated: stacks-block-height
      }
    )
    
    (map-set project-species-count { project-id: project-id } { species-count: u0 })
    
    (var-set next-project-id (+ project-id u1))
    (var-set project-count (+ (var-get project-count) u1))
    (ok project-id)
  )
)

(define-public (complete-project (project-id uint) (completion-date uint))
  (let
    (
      (project (unwrap! (map-get? restoration-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-eq tx-sender (get project-lead project))) err-unauthorized)
    
    (ok (map-set restoration-projects
      { project-id: project-id }
      (merge project { status: "completed", completion-date: completion-date })
    ))
  )
)

;; Habitat Metrics Functions
(define-public (update-habitat-metrics
  (project-id uint)
  (stream-miles uint)
  (rearing-area uint)
  (spawning-area uint)
  (wetted-width uint)
  (gradient uint)
  (substrate uint)
  (riparian uint)
)
  (let
    (
      (project (unwrap! (map-get? restoration-projects { project-id: project-id }) err-not-found))
      (current-metrics (unwrap! (map-get? habitat-metrics { project-id: project-id }) err-not-found))
      (old-miles (get stream-miles-connected current-metrics))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-eq tx-sender (get project-lead project))
                  (is-authorized-biologist tx-sender)) err-unauthorized)
    (asserts! (<= substrate u100) err-invalid-metric)
    (asserts! (<= riparian u100) err-invalid-metric)
    
    (map-set habitat-metrics
      { project-id: project-id }
      {
        stream-miles-connected: stream-miles,
        rearing-habitat-area: rearing-area,
        spawning-habitat-area: spawning-area,
        wetted-width-avg: wetted-width,
        gradient-avg: gradient,
        substrate-quality: substrate,
        riparian-condition: riparian,
        last-updated: stacks-block-height
      }
    )
    
    ;; Update total stream miles
    (var-set total-stream-miles-connected 
      (+ (- (var-get total-stream-miles-connected) old-miles) stream-miles))
    
    (ok true)
  )
)

;; Species Occupancy Functions
(define-public (record-species-occupancy
  (project-id uint)
  (species-id uint)
  (species-name (string-ascii 100))
  (pre-present bool)
  (post-present bool)
  (population uint)
)
  (let
    (
      (project (unwrap! (map-get? restoration-projects { project-id: project-id }) err-not-found))
      (species-data (map-get? project-species-count { project-id: project-id }))
      (current-count (default-to u0 (get species-count species-data)))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-authorized-biologist tx-sender)) err-unauthorized)
    
    (map-set species-occupancy
      { project-id: project-id, species-id: species-id }
      {
        species-name: species-name,
        pre-restoration-present: pre-present,
        post-restoration-present: post-present,
        population-estimate: population,
        observation-date: stacks-block-height,
        observer: tx-sender,
        verification-status: false
      }
    )
    
    (map-set project-species-count
      { project-id: project-id }
      { species-count: (+ current-count u1) }
    )
    
    (ok true)
  )
)

(define-public (verify-species-observation (project-id uint) (species-id uint))
  (let
    (
      (observation (unwrap! (map-get? species-occupancy 
        { project-id: project-id, species-id: species-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-authorized-biologist tx-sender)) err-unauthorized)
    
    (ok (map-set species-occupancy
      { project-id: project-id, species-id: species-id }
      (merge observation { verification-status: true })
    ))
  )
)

;; Ecological Value Assessment
(define-public (assess-ecological-value
  (project-id uint)
  (biodiversity uint)
  (connectivity uint)
  (resilience uint)
)
  (let
    (
      (project (unwrap! (map-get? restoration-projects { project-id: project-id }) err-not-found))
      (total-score (+ (+ biodiversity connectivity) resilience))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-authorized-biologist tx-sender)) err-unauthorized)
    (asserts! (<= biodiversity u100) err-invalid-metric)
    (asserts! (<= connectivity u100) err-invalid-metric)
    (asserts! (<= resilience u100) err-invalid-metric)
    
    (ok (map-set ecological-value
      { project-id: project-id }
      {
        biodiversity-score: biodiversity,
        connectivity-score: connectivity,
        resilience-score: resilience,
        total-value-score: total-score,
        assessment-date: stacks-block-height
      }
    ))
  )
)

;; Read-only Functions
(define-read-only (get-project (project-id uint))
  (ok (map-get? restoration-projects { project-id: project-id }))
)

(define-read-only (get-habitat-metrics (project-id uint))
  (ok (map-get? habitat-metrics { project-id: project-id }))
)

(define-read-only (get-species-occupancy (project-id uint) (species-id uint))
  (ok (map-get? species-occupancy { project-id: project-id, species-id: species-id }))
)

(define-read-only (get-ecological-value (project-id uint))
  (ok (map-get? ecological-value { project-id: project-id }))
)

(define-read-only (get-total-stream-miles)
  (ok (var-get total-stream-miles-connected))
)

(define-read-only (get-project-count)
  (ok (var-get project-count))
)

(define-read-only (get-species-count (project-id uint))
  (ok (get species-count (map-get? project-species-count { project-id: project-id })))
)

;; title: habitat-gain-metrics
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

