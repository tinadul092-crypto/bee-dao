;; Title: pollination-marketplace
;; Description: Smart contract for managing pollination service bookings and payments in the BeeDAO marketplace
;; Author: BeeDAO Development Team
;; Version: 1.0.0

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-params (err u203))
(define-constant err-already-exists (err u204))
(define-constant err-insufficient-payment (err u205))
(define-constant err-booking-not-active (err u206))
(define-constant err-service-not-complete (err u207))
(define-constant err-payment-failed (err u208))
(define-constant err-hive-unavailable (err u209))
(define-constant err-invalid-dates (err u210))
(define-constant err-booking-expired (err u211))
(define-constant err-dispute-exists (err u212))

;; Booking statuses
(define-constant status-pending u0)
(define-constant status-confirmed u1)
(define-constant status-active u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)
(define-constant status-disputed u5)

;; Data Variables
(define-data-var next-booking-id uint u1)
(define-data-var total-bookings uint u0)
(define-data-var total-volume uint u0) ;; Total STX volume processed
(define-data-var platform-fee-rate uint u25) ;; 2.5% = 25 basis points

;; Booking data structure
(define-map bookings uint {
  farmer: principal,
  hive-id: uint,
  start-date: uint,
  end-date: uint,
  daily-rate: uint,
  total-amount: uint,
  escrow-amount: uint,
  platform-fee: uint,
  status: uint,
  created-at: uint,
  confirmed-at: uint,
  completed-at: uint,
  description: (string-ascii 200),
  farmer-rating: uint,
  beekeeper-rating: uint
})

;; Escrow holdings for active bookings
(define-map escrow-balances uint uint) ;; booking-id -> amount held

;; Dispute records
(define-map disputes uint {
  booking-id: uint,
  initiator: principal,
  reason: (string-ascii 200),
  created-at: uint,
  resolved: bool,
  resolution: (string-ascii 200)
})

;; Farmer profiles
(define-map farmers principal {
  name: (string-ascii 50),
  farm-location: (string-ascii 100),
  crop-type: (string-ascii 50),
  total-bookings: uint,
  successful-bookings: uint,
  reputation-score: uint,
  joined-at: uint
})

;; Revenue tracking for beekeepers
(define-map beekeeper-earnings principal uint)

;; Platform revenue
(define-data-var platform-revenue uint u0)

;; Read-only functions

;; Get booking information
(define-read-only (get-booking (booking-id uint))
  (map-get? bookings booking-id)
)

;; Get farmer profile
(define-read-only (get-farmer (farmer principal))
  (map-get? farmers farmer)
)

;; Get escrow balance for a booking
(define-read-only (get-escrow-balance (booking-id uint))
  (map-get? escrow-balances booking-id)
)

;; Get dispute information
(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes dispute-id)
)

;; Get beekeeper total earnings
(define-read-only (get-beekeeper-earnings (beekeeper principal))
  (default-to u0 (map-get? beekeeper-earnings beekeeper))
)

;; Calculate total booking cost including platform fee
(define-read-only (calculate-booking-cost (daily-rate uint) (days uint))
  (let (
    (base-cost (* daily-rate days))
    (platform-fee (/ (* base-cost (var-get platform-fee-rate)) u1000))
    (total-cost (+ base-cost platform-fee))
  )
    (ok { 
      base-cost: base-cost,
      platform-fee: platform-fee,
      total-cost: total-cost
    })
  )
)

;; Get booking duration in days
(define-read-only (get-booking-duration (start-date uint) (end-date uint))
  (if (>= end-date start-date)
    (ok (+ (- end-date start-date) u1))
    (err err-invalid-dates)
  )
)

;; Check if booking can be cancelled
(define-read-only (can-cancel-booking (booking-id uint))
  (match (get-booking booking-id)
    booking-info (ok (or 
                    (is-eq (get status booking-info) status-pending)
                    (is-eq (get status booking-info) status-confirmed)
                  ))
    (err err-not-found)
  )
)

;; Get total marketplace statistics
(define-read-only (get-marketplace-stats)
  (ok {
    total-bookings: (var-get total-bookings),
    total-volume: (var-get total-volume),
    platform-revenue: (var-get platform-revenue),
    platform-fee-rate: (var-get platform-fee-rate)
  })
)

;; Public functions

;; Register farmer profile
(define-public (register-farmer (name (string-ascii 50)) (farm-location (string-ascii 100)) (crop-type (string-ascii 50)))
  (let (
    (existing-farmer (map-get? farmers tx-sender))
  )
    (asserts! (is-none existing-farmer) err-already-exists)
    (map-set farmers tx-sender {
      name: name,
      farm-location: farm-location,
      crop-type: crop-type,
      total-bookings: u0,
      successful-bookings: u0,
      reputation-score: u0,
      joined-at: stacks-block-height
    })
    (ok tx-sender)
  )
)

;; Create a new booking request
(define-public (create-booking (hive-id uint) (start-date uint) (end-date uint) (daily-rate uint) (description (string-ascii 200)))
  (let (
    (booking-id (var-get next-booking-id))
    (farmer-profile (unwrap! (map-get? farmers tx-sender) err-unauthorized))
    (days (unwrap! (get-booking-duration start-date end-date) err-invalid-dates))
    (cost-calc (unwrap! (calculate-booking-cost daily-rate days) err-invalid-params))
    (total-cost (get total-cost cost-calc))
    (platform-fee (get platform-fee cost-calc))
  )
    ;; Validate inputs
    (asserts! (> end-date start-date) err-invalid-dates)
    (asserts! (>= start-date stacks-block-height) err-invalid-params)
    (asserts! (> daily-rate u0) err-invalid-params)
    
    ;; Transfer payment to escrow
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    ;; Create booking record
    (map-set bookings booking-id {
      farmer: tx-sender,
      hive-id: hive-id,
      start-date: start-date,
      end-date: end-date,
      daily-rate: daily-rate,
      total-amount: (get base-cost cost-calc),
      escrow-amount: total-cost,
      platform-fee: platform-fee,
      status: status-pending,
      created-at: stacks-block-height,
      confirmed-at: u0,
      completed-at: u0,
      description: description,
      farmer-rating: u0,
      beekeeper-rating: u0
    })
    
    ;; Set escrow balance
    (map-set escrow-balances booking-id total-cost)
    
    ;; Update farmer stats
    (map-set farmers tx-sender
      (merge farmer-profile { total-bookings: (+ (get total-bookings farmer-profile) u1) })
    )
    
    ;; Update counters
    (var-set next-booking-id (+ booking-id u1))
    (var-set total-bookings (+ (var-get total-bookings) u1))
    
    (ok booking-id)
  )
)

;; Confirm booking (called by beekeeper - now requires beekeeper parameter)
(define-public (confirm-booking (booking-id uint) (beekeeper principal))
  (let (
    (booking-info (unwrap! (get-booking booking-id) err-not-found))
  )
    (asserts! (is-eq tx-sender beekeeper) err-unauthorized)
    (asserts! (is-eq (get status booking-info) status-pending) err-booking-not-active)
    
    ;; Update booking status
    (map-set bookings booking-id
      (merge booking-info { 
        status: status-confirmed,
        confirmed-at: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Start pollination service (automatically when start date is reached)
(define-public (start-service (booking-id uint))
  (let (
    (booking-info (unwrap! (get-booking booking-id) err-not-found))
  )
    (asserts! (is-eq (get status booking-info) status-confirmed) err-booking-not-active)
    (asserts! (>= stacks-block-height (get start-date booking-info)) err-invalid-params)
    
    (map-set bookings booking-id
      (merge booking-info { status: status-active })
    )
    
    (ok true)
  )
)

;; Complete service and release payment
(define-public (complete-service (booking-id uint) (beekeeper principal))
  (let (
    (booking-info (unwrap! (get-booking booking-id) err-not-found))
    (escrow-amount (unwrap! (get-escrow-balance booking-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender (get farmer booking-info)) (is-eq tx-sender beekeeper)) err-unauthorized)
    (asserts! (is-eq (get status booking-info) status-active) err-booking-not-active)
    (asserts! (>= stacks-block-height (get end-date booking-info)) err-invalid-params)
    
    ;; Calculate payments
    (let (
      (beekeeper-payment (get total-amount booking-info))
      (platform-fee (get platform-fee booking-info))
    )
      ;; Pay beekeeper
      (try! (as-contract (stx-transfer? beekeeper-payment tx-sender beekeeper)))
      
      ;; Pay platform fee
      (var-set platform-revenue (+ (var-get platform-revenue) platform-fee))
      
      ;; Update beekeeper earnings
      (map-set beekeeper-earnings beekeeper (+ (get-beekeeper-earnings beekeeper) beekeeper-payment))
      
      ;; Clear escrow
      (map-delete escrow-balances booking-id)
      
      ;; Update booking status
      (map-set bookings booking-id
        (merge booking-info { 
          status: status-completed,
          completed-at: stacks-block-height
        })
      )
      
      ;; Update farmer success count
      (let ((farmer-profile (unwrap! (get-farmer (get farmer booking-info)) err-not-found)))
        (map-set farmers (get farmer booking-info)
          (merge farmer-profile { 
            successful-bookings: (+ (get successful-bookings farmer-profile) u1)
          })
        )
      )
      
      ;; Update total volume
      (var-set total-volume (+ (var-get total-volume) escrow-amount))
      
      ;; Update beekeeper earnings for reputation tracking
      (map-set beekeeper-earnings beekeeper (+ (get-beekeeper-earnings beekeeper) u10))
      
      (ok true)
    )
  )
)

;; Cancel booking (before confirmation or service start)
(define-public (cancel-booking (booking-id uint))
  (let (
    (booking-info (unwrap! (get-booking booking-id) err-not-found))
    (escrow-amount (unwrap! (get-escrow-balance booking-id) err-not-found))
    (can-cancel (unwrap! (can-cancel-booking booking-id) err-booking-not-active))
  )
    (asserts! (is-eq tx-sender (get farmer booking-info)) err-unauthorized)
    (asserts! can-cancel err-booking-not-active)
    
    ;; Refund farmer (minus small cancellation fee)
    (let ((refund-amount (- escrow-amount (/ escrow-amount u20)))) ;; 5% cancellation fee
      (try! (as-contract (stx-transfer? refund-amount tx-sender (get farmer booking-info))))
      
      ;; Keep cancellation fee as platform revenue
      (var-set platform-revenue (+ (var-get platform-revenue) (- escrow-amount refund-amount)))
    )
    
    ;; Clear escrow
    (map-delete escrow-balances booking-id)
    
    ;; Update booking status
    (map-set bookings booking-id
      (merge booking-info { status: status-cancelled })
    )
    
    (ok true)
  )
)

;; Rate counterparty after service completion
(define-public (submit-rating (booking-id uint) (rating uint) (is-farmer-rating bool) (beekeeper principal))
  (let (
    (booking-info (unwrap! (get-booking booking-id) err-not-found))
  )
    (asserts! (is-eq (get status booking-info) status-completed) err-service-not-complete)
    (asserts! (<= rating u5) err-invalid-params)
    (asserts! (>= rating u1) err-invalid-params)
    
    (if is-farmer-rating
      (begin
        (asserts! (is-eq tx-sender (get farmer booking-info)) err-unauthorized)
        (map-set bookings booking-id
          (merge booking-info { farmer-rating: rating })
        )
      )
      (begin
        (asserts! (is-eq tx-sender beekeeper) err-unauthorized)
        (map-set bookings booking-id
          (merge booking-info { beekeeper-rating: rating })
        )
      )
    )
    
    (ok true)
  )
)

;; Admin function to update platform fee rate
(define-public (set-platform-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-rate u100) err-invalid-params) ;; Max 10%
    (var-set platform-fee-rate new-rate)
    (ok true)
  )
)

;; Emergency function to resolve disputes (admin only)
(define-public (resolve-dispute (dispute-id uint) (resolution (string-ascii 200)) (refund-farmer bool))
  (let (
    (dispute-info (unwrap! (get-dispute dispute-id) err-not-found))
    (booking-id (get booking-id dispute-info))
    (booking-info (unwrap! (get-booking booking-id) err-not-found))
    (escrow-amount (unwrap! (get-escrow-balance booking-id) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get resolved dispute-info)) err-already-exists)
    
    (if refund-farmer
      ;; Refund farmer
      (try! (as-contract (stx-transfer? escrow-amount tx-sender (get farmer booking-info))))
      ;; Pay beekeeper (requires beekeeper parameter since we can't call registry)
      (let ((beekeeper-payment (get total-amount booking-info)))
        ;; Note: This function would need beekeeper parameter in real implementation
        ;; For now, we'll just mark the dispute as resolved without payment
        (var-set platform-revenue (+ (var-get platform-revenue) (get platform-fee booking-info)))
      )
    )
    
    ;; Clear escrow and update dispute
    (map-delete escrow-balances booking-id)
    (map-set disputes dispute-id
      (merge dispute-info { resolved: true, resolution: resolution })
    )
    
    (ok true)
  )
)
