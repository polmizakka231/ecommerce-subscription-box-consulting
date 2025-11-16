
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-input (err u101))
(define-constant err-subscriber-not-found (err u102))
(define-constant err-box-not-found (err u103))

(define-map subscription-boxes
  { box-id: uint }
  { name: (string-ascii 128), monthly-price: uint, product-count: uint, active: bool }
)

(define-map subscribers
  { subscriber-id: uint }
  { address: principal, box-id: uint, subscription-status: (string-ascii 16), churn-risk: uint, lifetime-value: uint }
)

(define-data-var box-counter uint u0)
(define-data-var subscriber-counter uint u0)
(define-data-var total-active-subscribers uint u0)
(define-data-var total-revenue uint u0)

(define-public (create-box (name (string-ascii 128)) (price uint) (product-count uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (> price u0) (> product-count u0)) err-invalid-input)
    (let ((box-id (var-get box-counter)))
      (map-set subscription-boxes
        { box-id: box-id }
        { name: name, monthly-price: price, product-count: product-count, active: true }
      )
      (var-set box-counter (+ box-id u1))
      (ok box-id)
    )
  )
)

(define-public (add-subscriber (box-id uint) (subscriber-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? subscription-boxes { box-id: box-id })
      box (begin
        (asserts! (get active box) err-box-not-found)
        (let ((subscriber-id (var-get subscriber-counter)))
          (map-set subscribers
            { subscriber-id: subscriber-id }
            { address: subscriber-address, box-id: box-id, subscription-status: "active", churn-risk: u0, lifetime-value: (get monthly-price box) }
          )
          (var-set subscriber-counter (+ subscriber-id u1))
          (var-set total-active-subscribers (+ (var-get total-active-subscribers) u1))
          (var-set total-revenue (+ (var-get total-revenue) (get monthly-price box)))
          (ok subscriber-id)
        )
      )
      err-box-not-found
    )
  )
)

(define-public (update-subscriber-status (subscriber-id uint) (new-status (string-ascii 16)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? subscribers { subscriber-id: subscriber-id })
      subscriber (begin
        (if (is-eq new-status "canceled")
          (var-set total-active-subscribers (- (var-get total-active-subscribers) u1))
          true
        )
        (map-set subscribers
          { subscriber-id: subscriber-id }
          { address: (get address subscriber), box-id: (get box-id subscriber), subscription-status: new-status, churn-risk: (get churn-risk subscriber), lifetime-value: (get lifetime-value subscriber) }
        )
        (ok true)
      )
      err-subscriber-not-found
    )
  )
)

(define-public (update-churn-metrics (subscriber-id uint) (risk-score uint) (add-revenue uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= risk-score u100) err-invalid-input)
    (match (map-get? subscribers { subscriber-id: subscriber-id })
      subscriber (begin
        (map-set subscribers
          { subscriber-id: subscriber-id }
          { address: (get address subscriber), box-id: (get box-id subscriber), subscription-status: (get subscription-status subscriber), churn-risk: risk-score, lifetime-value: (+ (get lifetime-value subscriber) add-revenue) }
        )
        (var-set total-revenue (+ (var-get total-revenue) add-revenue))
        (ok true)
      )
      err-subscriber-not-found
    )
  )
)

(define-read-only (get-box (box-id uint))
  (match (map-get? subscription-boxes { box-id: box-id })
    box (ok box)
    (err err-box-not-found)
  )
)

(define-read-only (get-subscriber (subscriber-id uint))
  (match (map-get? subscribers { subscriber-id: subscriber-id })
    subscriber (ok subscriber)
    (err err-subscriber-not-found)
  )
)

(define-read-only (get-business-metrics)
  (ok {
    total-boxes: (var-get box-counter),
    total-subscribers: (var-get subscriber-counter),
    active-subscribers: (var-get total-active-subscribers),
    total-revenue: (var-get total-revenue)
  })
)

