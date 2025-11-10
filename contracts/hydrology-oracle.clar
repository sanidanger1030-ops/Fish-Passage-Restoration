;; Hydrology Oracle Contract
;; Flow regime, stage, and temperature sensors near barriers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-reading (err u203))
(define-constant err-sensor-inactive (err u204))

;; Measurement types
(define-constant MEASUREMENT-FLOW u1)
(define-constant MEASUREMENT-STAGE u2)
(define-constant MEASUREMENT-TEMPERATURE u3)

;; Data Variables
(define-data-var sensor-count uint u0)
(define-data-var next-sensor-id uint u1)
(define-data-var next-reading-id uint u1)

;; Data Maps
(define-map sensors
  { sensor-id: uint }
  {
    location-name: (string-ascii 100),
    barrier-id: uint,
    latitude: int,
    longitude: int,
    sensor-type: uint,
    installation-date: uint,
    last-maintenance: uint,
    active: bool,
    operator: principal,
    calibration-date: uint,
    created-at: uint
  }
)

(define-map sensor-readings
  { sensor-id: uint, reading-id: uint }
  {
    timestamp: uint,
    value: int,
    unit: (string-ascii 20),
    quality-flag: uint,
    recorded-by: principal,
    notes: (string-ascii 200)
  }
)

(define-map sensor-reading-counts
  { sensor-id: uint }
  { reading-count: uint }
)

(define-map authorized-operators
  { operator: principal }
  { authorized: bool, sensors-managed: uint }
)

(define-map sensor-statistics
  { sensor-id: uint }
  {
    min-value: int,
    max-value: int,
    last-reading: int,
    total-readings: uint
  }
)

;; Authorization Functions
(define-public (authorize-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-operators 
      { operator: operator } 
      { authorized: true, sensors-managed: u0 }
    ))
  )
)

(define-public (revoke-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-operators 
      { operator: operator } 
      { authorized: false, sensors-managed: u0 }
    ))
  )
)

(define-read-only (is-authorized-operator (operator principal))
  (default-to false (get authorized (map-get? authorized-operators { operator: operator })))
)

;; Sensor Management Functions
(define-public (register-sensor
  (location-name (string-ascii 100))
  (barrier-id uint)
  (latitude int)
  (longitude int)
  (sensor-type uint)
  (installation-date uint)
)
  (let
    (
      (sensor-id (var-get next-sensor-id))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-operator tx-sender)) err-unauthorized)
    (asserts! (or (is-eq sensor-type MEASUREMENT-FLOW)
                  (is-eq sensor-type MEASUREMENT-STAGE)
                  (is-eq sensor-type MEASUREMENT-TEMPERATURE)) err-invalid-reading)
    
    (map-set sensors
      { sensor-id: sensor-id }
      {
        location-name: location-name,
        barrier-id: barrier-id,
        latitude: latitude,
        longitude: longitude,
        sensor-type: sensor-type,
        installation-date: installation-date,
        last-maintenance: stacks-block-height,
        active: true,
        operator: tx-sender,
        calibration-date: stacks-block-height,
        created-at: stacks-block-height
      }
    )
    
    (map-set sensor-reading-counts { sensor-id: sensor-id } { reading-count: u0 })
    (map-set sensor-statistics 
      { sensor-id: sensor-id } 
      { min-value: 0, max-value: 0, last-reading: 0, total-readings: u0 }
    )
    
    (var-set next-sensor-id (+ sensor-id u1))
    (var-set sensor-count (+ (var-get sensor-count) u1))
    (ok sensor-id)
  )
)

(define-public (deactivate-sensor (sensor-id uint))
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-eq tx-sender (get operator sensor))) err-unauthorized)
    
    (ok (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { active: false })
    ))
  )
)

(define-public (activate-sensor (sensor-id uint))
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-eq tx-sender (get operator sensor))) err-unauthorized)
    
    (ok (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { active: true, calibration-date: stacks-block-height })
    ))
  )
)

;; Reading Recording Functions
(define-public (record-reading
  (sensor-id uint)
  (value int)
  (unit (string-ascii 20))
  (quality-flag uint)
  (notes (string-ascii 200))
)
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) err-not-found))
      (reading-data (unwrap! (map-get? sensor-reading-counts { sensor-id: sensor-id }) err-not-found))
      (reading-count (get reading-count reading-data))
      (stats (unwrap! (map-get? sensor-statistics { sensor-id: sensor-id }) err-not-found))
    )
    (asserts! (get active sensor) err-sensor-inactive)
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-eq tx-sender (get operator sensor))
                  (is-authorized-operator tx-sender)) err-unauthorized)
    
    (map-set sensor-readings
      { sensor-id: sensor-id, reading-id: reading-count }
      {
        timestamp: stacks-block-height,
        value: value,
        unit: unit,
        quality-flag: quality-flag,
        recorded-by: tx-sender,
        notes: notes
      }
    )
    
    (map-set sensor-reading-counts
      { sensor-id: sensor-id }
      { reading-count: (+ reading-count u1) }
    )
    
    (map-set sensor-statistics
      { sensor-id: sensor-id }
      {
        min-value: (if (or (is-eq (get total-readings stats) u0) (< value (get min-value stats))) value (get min-value stats)),
        max-value: (if (or (is-eq (get total-readings stats) u0) (> value (get max-value stats))) value (get max-value stats)),
        last-reading: value,
        total-readings: (+ (get total-readings stats) u1)
      }
    )
    
    (ok reading-count)
  )
)

;; Read-only Functions
(define-read-only (get-sensor (sensor-id uint))
  (ok (map-get? sensors { sensor-id: sensor-id }))
)

(define-read-only (get-reading (sensor-id uint) (reading-id uint))
  (ok (map-get? sensor-readings { sensor-id: sensor-id, reading-id: reading-id }))
)

(define-read-only (get-sensor-count)
  (ok (var-get sensor-count))
)

(define-read-only (get-reading-count (sensor-id uint))
  (ok (get reading-count (map-get? sensor-reading-counts { sensor-id: sensor-id })))
)

(define-read-only (get-sensor-statistics (sensor-id uint))
  (ok (map-get? sensor-statistics { sensor-id: sensor-id }))
)

(define-read-only (is-sensor-active (sensor-id uint))
  (ok (default-to false (get active (map-get? sensors { sensor-id: sensor-id }))))
)

(define-read-only (get-latest-reading (sensor-id uint))
  (let
    (
      (stats (map-get? sensor-statistics { sensor-id: sensor-id }))
    )
    (ok (get last-reading stats))
  )
)

;; title: hydrology-oracle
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

