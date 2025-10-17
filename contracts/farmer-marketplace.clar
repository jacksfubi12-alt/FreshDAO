;; FreshDAO Farmer Marketplace Contract
;; Main contract for farmer registration, product listing, and marketplace operations
;; Enables direct farmer-to-consumer sales with quality tracking and secure payments

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-FARMER-NOT-FOUND (err u101))
(define-constant ERR-PRODUCT-NOT-FOUND (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-INVALID-QUANTITY (err u104))
(define-constant ERR-ORDER-NOT-FOUND (err u105))
(define-constant ERR-FARMER-ALREADY-REGISTERED (err u106))
(define-constant ERR-PRODUCT-INACTIVE (err u107))
(define-constant ERR-INVALID-RATING (err u108))
(define-constant ERR-ALREADY-RATED (err u109))
(define-constant ERR-INSUFFICIENT-STOCK (err u110))

(define-constant MARKETPLACE-FEE-PERCENT u3) ;; 3% marketplace fee
(define-constant MIN-RATING u1)
(define-constant MAX-RATING u5)

;; Data Variables
(define-data-var next-product-id uint u1)
(define-data-var next-order-id uint u1)
(define-data-var total-farmers uint u0)
(define-data-var total-products uint u0)
(define-data-var total-orders uint u0)
(define-data-var marketplace-fee-percent uint MARKETPLACE-FEE-PERCENT)

;; Data Maps

;; Farmer profiles with comprehensive information
(define-map farmers principal {
  name: (string-ascii 50),
  location: (string-ascii 100),
  certification: (string-ascii 50),
  verified: bool,
  rating-sum: uint,
  rating-count: uint,
  total-orders: uint,
  total-sales: uint,
  registration-block: uint,
  active: bool
})

;; Product listings with detailed information
(define-map products uint {
  farmer: principal,
  name: (string-ascii 50),
  description: (string-ascii 200),
  price: uint, ;; Price per unit in micro-STX
  quantity: uint,
  category: (string-ascii 30),
  organic: bool,
  harvest-date: uint,
  active: bool,
  created-block: uint
})

;; Order management system
(define-map orders uint {
  buyer: principal,
  farmer: principal,
  product-id: uint,
  quantity: uint,
  total-price: uint,
  status: (string-ascii 20), ;; "pending", "confirmed", "shipped", "delivered", "completed", "cancelled"
  order-block: uint,
  completion-block: (optional uint)
})

;; Rating system to prevent double-rating
(define-map order-ratings {order-id: uint, rater: principal} bool)

;; Farmer verification tracking
(define-map farmer-verifiers {farmer: principal, verifier: principal} bool)

;; Public Functions

;; Farmer Registration
(define-public (register-farmer (name (string-ascii 50)) (location (string-ascii 100)) (certification (string-ascii 50)))
  (let (
    (caller tx-sender)
  )
    (asserts! (is-none (map-get? farmers caller)) ERR-FARMER-ALREADY-REGISTERED)
    (map-set farmers caller {
      name: name,
      location: location,
      certification: certification,
      verified: false,
      rating-sum: u0,
      rating-count: u0,
      total-orders: u0,
      total-sales: u0,
      registration-block: stacks-block-height,
      active: true
    })
    (var-set total-farmers (+ (var-get total-farmers) u1))
    (ok caller)
  )
)

;; Update farmer profile
(define-public (update-farmer-profile (name (string-ascii 50)) (location (string-ascii 100)) (certification (string-ascii 50)))
  (let (
    (caller tx-sender)
    (farmer-data (unwrap! (map-get? farmers caller) ERR-FARMER-NOT-FOUND))
  )
    (map-set farmers caller (merge farmer-data {
      name: name,
      location: location,
      certification: certification
    }))
    (ok true)
  )
)

;; Admin function to verify farmers
(define-public (update-farmer-verification (farmer principal) (verified bool))
  (let (
    (caller tx-sender)
    (farmer-data (unwrap! (map-get? farmers farmer) ERR-FARMER-NOT-FOUND))
  )
    ;; Only contract owner can verify farmers
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set farmers farmer (merge farmer-data {
      verified: verified
    }))
    (ok true)
  )
)

;; Product Management

;; Add new product listing
(define-public (add-product 
  (name (string-ascii 50)) 
  (description (string-ascii 200)) 
  (price uint) 
  (quantity uint) 
  (category (string-ascii 30)) 
  (organic bool) 
  (harvest-date uint)
)
  (let (
    (caller tx-sender)
    (product-id (var-get next-product-id))
  )
    (asserts! (is-some (map-get? farmers caller)) ERR-FARMER-NOT-FOUND)
    (asserts! (> quantity u0) ERR-INVALID-QUANTITY)
    (asserts! (> price u0) ERR-INVALID-QUANTITY)
    
    (map-set products product-id {
      farmer: caller,
      name: name,
      description: description,
      price: price,
      quantity: quantity,
      category: category,
      organic: organic,
      harvest-date: harvest-date,
      active: true,
      created-block: stacks-block-height
    })
    
    (var-set next-product-id (+ product-id u1))
    (var-set total-products (+ (var-get total-products) u1))
    (ok product-id)
  )
)

;; Update existing product
(define-public (update-product 
  (product-id uint) 
  (price uint) 
  (quantity uint) 
  (active bool)
)
  (let (
    (caller tx-sender)
    (product-data (unwrap! (map-get? products product-id) ERR-PRODUCT-NOT-FOUND))
  )
    (asserts! (is-eq caller (get farmer product-data)) ERR-NOT-AUTHORIZED)
    (asserts! (> price u0) ERR-INVALID-QUANTITY)
    
    (map-set products product-id (merge product-data {
      price: price,
      quantity: quantity,
      active: active
    }))
    (ok true)
  )
)

;; Order Processing

;; Place order for products
(define-public (place-order (product-id uint) (quantity uint))
  (let (
    (caller tx-sender)
    (order-id (var-get next-order-id))
    (product-data (unwrap! (map-get? products product-id) ERR-PRODUCT-NOT-FOUND))
    (farmer (get farmer product-data))
    (unit-price (get price product-data))
    (available-quantity (get quantity product-data))
    (total-price (* unit-price quantity))
    (marketplace-fee (/ (* total-price (var-get marketplace-fee-percent)) u100))
    (farmer-payment (- total-price marketplace-fee))
  )
    (asserts! (get active product-data) ERR-PRODUCT-INACTIVE)
    (asserts! (> quantity u0) ERR-INVALID-QUANTITY)
    (asserts! (<= quantity available-quantity) ERR-INSUFFICIENT-STOCK)
    
    ;; Transfer payment from buyer
    (try! (stx-transfer? total-price caller (as-contract tx-sender)))
    
    ;; Create order
    (map-set orders order-id {
      buyer: caller,
      farmer: farmer,
      product-id: product-id,
      quantity: quantity,
      total-price: total-price,
      status: "confirmed",
      order-block: stacks-block-height,
      completion-block: none
    })
    
    ;; Update product quantity
    (map-set products product-id (merge product-data {
      quantity: (- available-quantity quantity)
    }))
    
    ;; Update farmer stats
    (let (
      (farmer-data (unwrap! (map-get? farmers farmer) ERR-FARMER-NOT-FOUND))
    )
      (map-set farmers farmer (merge farmer-data {
        total-orders: (+ (get total-orders farmer-data) u1),
        total-sales: (+ (get total-sales farmer-data) farmer-payment)
      }))
    )
    
    (var-set next-order-id (+ order-id u1))
    (var-set total-orders (+ (var-get total-orders) u1))
    (ok order-id)
  )
)

;; Update order status
(define-public (update-order-status (order-id uint) (status (string-ascii 20)))
  (let (
    (caller tx-sender)
    (order-data (unwrap! (map-get? orders order-id) ERR-ORDER-NOT-FOUND))
  )
    (asserts! (is-eq caller (get farmer order-data)) ERR-NOT-AUTHORIZED)
    
    (map-set orders order-id (merge order-data {
      status: status
    }))
    (ok true)
  )
)

;; Complete order and transfer payment to farmer
(define-public (complete-order (order-id uint))
  (let (
    (caller tx-sender)
    (order-data (unwrap! (map-get? orders order-id) ERR-ORDER-NOT-FOUND))
    (total-price (get total-price order-data))
    (marketplace-fee (/ (* total-price (var-get marketplace-fee-percent)) u100))
    (farmer-payment (- total-price marketplace-fee))
    (farmer (get farmer order-data))
  )
    (asserts! (or (is-eq caller (get farmer order-data)) (is-eq caller (get buyer order-data))) ERR-NOT-AUTHORIZED)
    
    ;; Transfer payment to farmer
    (try! (as-contract (stx-transfer? farmer-payment tx-sender farmer)))
    
    ;; Update order status
    (map-set orders order-id (merge order-data {
      status: "completed",
      completion-block: (some stacks-block-height)
    }))
    (ok true)
  )
)

;; Rating System

;; Rate farmer after order completion
(define-public (rate-farmer (order-id uint) (rating uint))
  (let (
    (caller tx-sender)
    (order-data (unwrap! (map-get? orders order-id) ERR-ORDER-NOT-FOUND))
    (farmer (get farmer order-data))
    (farmer-data (unwrap! (map-get? farmers farmer) ERR-FARMER-NOT-FOUND))
    (rating-key {order-id: order-id, rater: caller})
  )
    (asserts! (is-eq caller (get buyer order-data)) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= rating MIN-RATING) (<= rating MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (is-none (map-get? order-ratings rating-key)) ERR-ALREADY-RATED)
    (asserts! (is-eq "completed" (get status order-data)) ERR-NOT-AUTHORIZED)
    
    ;; Record the rating
    (map-set order-ratings rating-key true)
    
    ;; Update farmer rating
    (map-set farmers farmer (merge farmer-data {
      rating-sum: (+ (get rating-sum farmer-data) rating),
      rating-count: (+ (get rating-count farmer-data) u1)
    }))
    (ok true)
  )
)

;; Read-Only Functions

;; Get farmer information
(define-read-only (get-farmer (farmer principal))
  (map-get? farmers farmer)
)

;; Get product information
(define-read-only (get-product (product-id uint))
  (map-get? products product-id)
)

;; Get order information
(define-read-only (get-order (order-id uint))
  (map-get? orders order-id)
)

;; Get farmer rating (average)
(define-read-only (get-farmer-rating (farmer principal))
  (match (map-get? farmers farmer)
    farmer-data 
      (let (
        (rating-sum (get rating-sum farmer-data))
        (rating-count (get rating-count farmer-data))
      )
        (if (> rating-count u0)
          (some (/ rating-sum rating-count))
          none
        )
      )
    none
  )
)

;; Get marketplace statistics
(define-read-only (get-marketplace-stats)
  {
    total-farmers: (var-get total-farmers),
    total-products: (var-get total-products),
    total-orders: (var-get total-orders),
    marketplace-fee-percent: (var-get marketplace-fee-percent)
  }
)

;; Get active products by farmer
(define-read-only (get-farmer-products (farmer principal))
  (ok farmer) ;; Simplified - would need more complex query logic in full implementation
)

;; Get marketplace fee percentage
(define-read-only (get-marketplace-fee)
  (var-get marketplace-fee-percent)
)

;; Check if farmer is verified
(define-read-only (is-farmer-verified (farmer principal))
  (match (map-get? farmers farmer)
    farmer-data (get verified farmer-data)
    false
  )
)

;; Private Functions

;; Calculate marketplace fee
(define-private (calculate-marketplace-fee (amount uint))
  (/ (* amount (var-get marketplace-fee-percent)) u100)
)

