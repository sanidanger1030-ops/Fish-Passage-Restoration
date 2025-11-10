;; Restoration Credits Contract
;; Mint credits for verified access gains and survival improvements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-unauthorized (err u402))
(define-constant err-insufficient-balance (err u403))
(define-constant err-invalid-amount (err u404))
(define-constant err-not-verified (err u405))
(define-constant err-already-minted (err u406))

;; Credit multipliers (per unit of improvement)
(define-constant CREDITS-PER-STREAM-MILE u100)
(define-constant CREDITS-PER-HECTARE u50)
(define-constant CREDITS-PER-SPECIES u200)

;; Data Variables
(define-data-var total-credits-minted uint u0)
(define-data-var total-credits-retired uint u0)
(define-data-var next-credit-batch-id uint u1)

;; Data Maps
(define-map credit-balances
  { owner: principal }
  { balance: uint }
)

(define-map credit-batches
  { batch-id: uint }
  {
    project-id: uint,
    recipient: principal,
    amount: uint,
    minted-at: uint,
    verification-status: bool,
    verifier: (optional principal),
    stream-miles: uint,
    habitat-area: uint,
    species-count: uint,
    notes: (string-ascii 500)
  }
)

(define-map project-credits
  { project-id: uint }
  {
    total-minted: uint,
    last-mint-date: uint,
    already-minted: bool
  }
)

(define-map credit-transfers
  { transfer-id: uint }
  {
    from: principal,
    to: principal,
    amount: uint,
    timestamp: uint,
    transfer-type: (string-ascii 20)
  }
)

(define-map transfer-counts
  { owner: principal }
  { count: uint }
)

(define-map authorized-verifiers
  { verifier: principal }
  { authorized: bool, verifications-completed: uint }
)

(define-map retired-credits
  { owner: principal }
  { total-retired: uint }
)

;; Authorization Functions
(define-public (authorize-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers 
      { verifier: verifier } 
      { authorized: true, verifications-completed: u0 }
    ))
  )
)

(define-public (revoke-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers 
      { verifier: verifier } 
      { authorized: false, verifications-completed: u0 }
    ))
  )
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false (get authorized (map-get? authorized-verifiers { verifier: verifier })))
)

;; Credit Minting Functions
(define-public (mint-credits-for-project
  (project-id uint)
  (recipient principal)
  (stream-miles uint)
  (habitat-area uint)
  (species-count uint)
  (notes (string-ascii 500))
)
  (let
    (
      (batch-id (var-get next-credit-batch-id))
      (project-credit-data (map-get? project-credits { project-id: project-id }))
      (already-minted (default-to false (get already-minted project-credit-data)))
      (credit-amount (+ 
        (+ (* stream-miles CREDITS-PER-STREAM-MILE)
           (* habitat-area CREDITS-PER-HECTARE))
        (* species-count CREDITS-PER-SPECIES)))
      (current-balance (default-to u0 (get balance (map-get? credit-balances { owner: recipient }))))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-verifier tx-sender)) err-unauthorized)
    (asserts! (not already-minted) err-already-minted)
    (asserts! (> credit-amount u0) err-invalid-amount)
    
    ;; Record credit batch
    (map-set credit-batches
      { batch-id: batch-id }
      {
        project-id: project-id,
        recipient: recipient,
        amount: credit-amount,
        minted-at: stacks-block-height,
        verification-status: false,
        verifier: none,
        stream-miles: stream-miles,
        habitat-area: habitat-area,
        species-count: species-count,
        notes: notes
      }
    )
    
    ;; Update balances
    (map-set credit-balances
      { owner: recipient }
      { balance: (+ current-balance credit-amount) }
    )
    
    ;; Update project credits
    (map-set project-credits
      { project-id: project-id }
      {
        total-minted: credit-amount,
        last-mint-date: stacks-block-height,
        already-minted: true
      }
    )
    
    ;; Update totals
    (var-set total-credits-minted (+ (var-get total-credits-minted) credit-amount))
    (var-set next-credit-batch-id (+ batch-id u1))
    
    (ok batch-id)
  )
)

(define-public (verify-credit-batch (batch-id uint))
  (let
    (
      (batch (unwrap! (map-get? credit-batches { batch-id: batch-id }) err-not-found))
      (verifier-data (map-get? authorized-verifiers { verifier: tx-sender }))
      (verification-count (default-to u0 (get verifications-completed verifier-data)))
    )
    (asserts! (is-authorized-verifier tx-sender) err-unauthorized)
    (asserts! (not (get verification-status batch)) err-already-minted)
    
    (map-set credit-batches
      { batch-id: batch-id }
      (merge batch { 
        verification-status: true,
        verifier: (some tx-sender)
      })
    )
    
    (map-set authorized-verifiers
      { verifier: tx-sender }
      (merge (unwrap! verifier-data err-not-found) 
        { verifications-completed: (+ verification-count u1) }
      )
    )
    
    (ok true)
  )
)

;; Credit Transfer Functions
(define-public (transfer-credits (to principal) (amount uint))
  (let
    (
      (sender-balance (default-to u0 (get balance (map-get? credit-balances { owner: tx-sender }))))
      (recipient-balance (default-to u0 (get balance (map-get? credit-balances { owner: to }))))
      (transfer-count (default-to u0 (get count (map-get? transfer-counts { owner: tx-sender }))))
    )
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set credit-balances
      { owner: tx-sender }
      { balance: (- sender-balance amount) }
    )
    
    (map-set credit-balances
      { owner: to }
      { balance: (+ recipient-balance amount) }
    )
    
    (map-set credit-transfers
      { transfer-id: transfer-count }
      {
        from: tx-sender,
        to: to,
        amount: amount,
        timestamp: stacks-block-height,
        transfer-type: "transfer"
      }
    )
    
    (map-set transfer-counts
      { owner: tx-sender }
      { count: (+ transfer-count u1) }
    )
    
    (ok true)
  )
)

(define-public (retire-credits (amount uint))
  (let
    (
      (sender-balance (default-to u0 (get balance (map-get? credit-balances { owner: tx-sender }))))
      (retired-total (default-to u0 (get total-retired (map-get? retired-credits { owner: tx-sender }))))
      (transfer-count (default-to u0 (get count (map-get? transfer-counts { owner: tx-sender }))))
    )
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set credit-balances
      { owner: tx-sender }
      { balance: (- sender-balance amount) }
    )
    
    (map-set retired-credits
      { owner: tx-sender }
      { total-retired: (+ retired-total amount) }
    )
    
    (map-set credit-transfers
      { transfer-id: transfer-count }
      {
        from: tx-sender,
        to: tx-sender,
        amount: amount,
        timestamp: stacks-block-height,
        transfer-type: "retirement"
      }
    )
    
    (map-set transfer-counts
      { owner: tx-sender }
      { count: (+ transfer-count u1) }
    )
    
    (var-set total-credits-retired (+ (var-get total-credits-retired) amount))
    
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-balance (owner principal))
  (ok (default-to u0 (get balance (map-get? credit-balances { owner: owner }))))
)

(define-read-only (get-credit-batch (batch-id uint))
  (ok (map-get? credit-batches { batch-id: batch-id }))
)

(define-read-only (get-project-credits (project-id uint))
  (ok (map-get? project-credits { project-id: project-id }))
)

(define-read-only (get-total-minted)
  (ok (var-get total-credits-minted))
)

(define-read-only (get-total-retired)
  (ok (var-get total-credits-retired))
)

(define-read-only (get-retired-by-owner (owner principal))
  (ok (default-to u0 (get total-retired (map-get? retired-credits { owner: owner }))))
)

(define-read-only (get-transfer (owner principal) (transfer-id uint))
  (ok (map-get? credit-transfers { transfer-id: transfer-id }))
)

;; title: restoration-credits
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

