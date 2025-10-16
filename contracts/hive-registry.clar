;; Title: hive-registry
;; Description: Smart contract for managing hive registrations and availability in the BeeDAO pollination marketplace
;; Author: BeeDAO Development Team
;; Version: 1.0.0

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-hive-unavailable (err u105))
(define-constant err-invalid-dates (err u106))
(define-constant err-insufficient-capacity (err u107))

;; Data Variables
(define-data-var next-hive-id uint u1)
(define-data-var total-hives uint u0)

;; Hive data structure
(define-map hives uint {
  beekeeper: principal,
  capacity: uint,        ;; Number of bees in the hive
  daily-rate: uint,      ;; Daily rental rate in microSTX
  location: (string-ascii 100),
  health-cert: (string-ascii 50),
  created-at: uint,
  is-active: bool,
  total-bookings: uint,
  rating-sum: uint,
  rating-count: uint
})

;; Hive availability periods
(define-map hive-availability { hive-id: uint, start-date: uint } {
  end-date: uint,
  is-available: bool
})

;; Beekeeper profiles
(define-map beekeepers principal {
  name: (string-ascii 50),
  contact: (string-ascii 100),
  certification: (string-ascii 100),
  experience-years: uint,
  total-hives: uint,
  reputation-score: uint,
  joined-at: uint
})

;; Read-only functions

;; Get hive information by ID
(define-read-only (get-hive (hive-id uint))
  (map-get? hives hive-id)
)

;; Get beekeeper profile
(define-read-only (get-beekeeper (beekeeper principal))
  (map-get? beekeepers beekeeper)
)

;; Get hive availability for a specific period
(define-read-only (get-hive-availability (hive-id uint) (start-date uint))
  (map-get? hive-availability { hive-id: hive-id, start-date: start-date })
)

;; Check if hive is available for booking
(define-read-only (is-hive-available (hive-id uint) (start-date uint) (end-date uint))
  (let (
    (hive-info (unwrap! (get-hive hive-id) (err err-not-found)))
    (availability (map-get? hive-availability { hive-id: hive-id, start-date: start-date }))
  )
    (if (and 
          (get is-active hive-info)
          (>= end-date start-date)
          (match availability
            some-avail (and 
                         (get is-available some-avail)
                         (>= (get end-date some-avail) end-date)
                       )
            false
          )
        )
      (ok true)
      (ok false)
    )
  )
)

;; Get hive rating average
(define-read-only (get-hive-rating (hive-id uint))
  (let (
    (hive-info (unwrap! (get-hive hive-id) (err err-not-found)))
    (rating-count (get rating-count hive-info))
    (rating-sum (get rating-sum hive-info))
  )
    (if (> rating-count u0)
      (ok (/ rating-sum rating-count))
      (ok u0)
    )
  )
)

;; Get total number of hives
(define-read-only (get-total-hives)
  (var-get total-hives)
)

;; Get next available hive ID
(define-read-only (get-next-hive-id)
  (var-get next-hive-id)
)

;; Public functions

;; Register a new beekeeper profile
(define-public (register-beekeeper (name (string-ascii 50)) (contact (string-ascii 100)) (certification (string-ascii 100)) (experience-years uint))
  (let (
    (existing-beekeeper (map-get? beekeepers tx-sender))
  )
    (asserts! (is-none existing-beekeeper) err-already-exists)
    (map-set beekeepers tx-sender {
      name: name,
      contact: contact,
      certification: certification,
      experience-years: experience-years,
      total-hives: u0,
      reputation-score: u0,
      joined-at: stacks-block-height
    })
    (ok tx-sender)
  )
)

;; Register a new hive
(define-public (register-hive (capacity uint) (daily-rate uint) (location (string-ascii 100)) (health-cert (string-ascii 50)))
  (let (
    (hive-id (var-get next-hive-id))
    (beekeeper-profile (unwrap! (map-get? beekeepers tx-sender) err-unauthorized))
  )
    (asserts! (> capacity u0) err-invalid-params)
    (asserts! (> daily-rate u0) err-invalid-params)
    
    ;; Create hive record
    (map-set hives hive-id {
      beekeeper: tx-sender,
      capacity: capacity,
      daily-rate: daily-rate,
      location: location,
      health-cert: health-cert,
      created-at: stacks-block-height,
      is-active: true,
      total-bookings: u0,
      rating-sum: u0,
      rating-count: u0
    })
    
    ;; Update beekeeper profile
    (map-set beekeepers tx-sender
      (merge beekeeper-profile { total-hives: (+ (get total-hives beekeeper-profile) u1) })
    )
    
    ;; Update counters
    (var-set next-hive-id (+ hive-id u1))
    (var-set total-hives (+ (var-get total-hives) u1))
    
    (ok hive-id)
  )
)

;; Set hive availability period
(define-public (set-hive-availability (hive-id uint) (start-date uint) (end-date uint))
  (let (
    (hive-info (unwrap! (get-hive hive-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get beekeeper hive-info)) err-unauthorized)
    (asserts! (> end-date start-date) err-invalid-dates)
    
    (map-set hive-availability 
      { hive-id: hive-id, start-date: start-date }
      { end-date: end-date, is-available: true }
    )
    (ok true)
  )
)

;; Update hive daily rate
(define-public (update-daily-rate (hive-id uint) (new-rate uint))
  (let (
    (hive-info (unwrap! (get-hive hive-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get beekeeper hive-info)) err-unauthorized)
    (asserts! (> new-rate u0) err-invalid-params)
    
    (map-set hives hive-id
      (merge hive-info { daily-rate: new-rate })
    )
    (ok true)
  )
)

;; Toggle hive active status
(define-public (toggle-hive-status (hive-id uint))
  (let (
    (hive-info (unwrap! (get-hive hive-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get beekeeper hive-info)) err-unauthorized)
    
    (map-set hives hive-id
      (merge hive-info { is-active: (not (get is-active hive-info)) })
    )
    (ok (not (get is-active hive-info)))
  )
)

;; Mark hive as booked (called by marketplace contract)
(define-public (mark-hive-booked (hive-id uint) (start-date uint))
  (let (
    (hive-info (unwrap! (get-hive hive-id) err-not-found))
    (availability (unwrap! (map-get? hive-availability { hive-id: hive-id, start-date: start-date }) err-not-found))
  )
    (asserts! (get is-available availability) err-hive-unavailable)
    
    ;; Mark availability as booked
    (map-set hive-availability
      { hive-id: hive-id, start-date: start-date }
      (merge availability { is-available: false })
    )
    
    ;; Increment booking count
    (map-set hives hive-id
      (merge hive-info { total-bookings: (+ (get total-bookings hive-info) u1) })
    )
    
    (ok true)
  )
)

;; Add rating to hive (called after service completion)
(define-public (add-hive-rating (hive-id uint) (rating uint))
  (let (
    (hive-info (unwrap! (get-hive hive-id) err-not-found))
  )
    (asserts! (<= rating u5) err-invalid-params) ;; Rating should be 1-5
    (asserts! (>= rating u1) err-invalid-params)
    
    (map-set hives hive-id
      (merge hive-info {
        rating-sum: (+ (get rating-sum hive-info) rating),
        rating-count: (+ (get rating-count hive-info) u1)
      })
    )
    (ok true)
  )
)

;; Update beekeeper reputation (called after successful service)
(define-public (update-beekeeper-reputation (beekeeper principal) (points uint))
  (let (
    (beekeeper-profile (unwrap! (map-get? beekeepers beekeeper) err-not-found))
  )
    (map-set beekeepers beekeeper
      (merge beekeeper-profile {
        reputation-score: (+ (get reputation-score beekeeper-profile) points)
      })
    )
    (ok true)
  )
)
