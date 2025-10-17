;; FreshDAO Governance Contract
;; DAO governance contract for voting on marketplace policies and farmer verification
;; Enables community-driven decision making and decentralized governance

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-VOTED (err u202))
(define-constant ERR-VOTING-ENDED (err u203))
(define-constant ERR-PROPOSAL-NOT-PASSED (err u204))
(define-constant ERR-PROPOSAL-ALREADY-EXECUTED (err u205))
(define-constant ERR-INSUFFICIENT-VOTING-POWER (err u206))
(define-constant ERR-INVALID-VOTING-PERIOD (err u207))
(define-constant ERR-FARMER-VERIFICATION-FAILED (err u208))
(define-constant ERR-INVALID-FEE-PERCENT (err u209))
(define-constant ERR-TREASURY-INSUFFICIENT (err u210))

(define-constant MIN-VOTING-PERIOD u144) ;; Minimum 1 day (144 blocks)
(define-constant MAX-VOTING-PERIOD u1440) ;; Maximum 10 days (1440 blocks)
(define-constant PROPOSAL-THRESHOLD u1000) ;; Minimum voting power to create proposal
(define-constant QUORUM-PERCENT u10) ;; 10% quorum required
(define-constant MAJORITY-PERCENT u51) ;; 51% majority required
(define-constant MAX-FEE-PERCENT u10) ;; Maximum 10% marketplace fee

;; Governance token distribution
(define-constant TOKENS-PER-FARMER-REGISTRATION u100)
(define-constant TOKENS-PER-SUCCESSFUL-ORDER u10)
(define-constant TOKENS-PER-RATING u5)
(define-constant TOKENS-PER-VERIFICATION u50)

;; Data Variables
(define-data-var next-proposal-id uint u1)
(define-data-var total-proposals uint u0)
(define-data-var dao-treasury uint u0)
(define-data-var total-governance-tokens uint u0)
(define-data-var current-marketplace-fee uint u3) ;; 3% initial fee

;; Data Maps

;; Governance token balances
(define-map governance-tokens principal uint)

;; Proposal system
(define-map proposals uint {
  proposer: principal,
  title: (string-ascii 100),
  description: (string-ascii 500),
  proposal-type: (string-ascii 30), ;; "fee-change", "farmer-verification", "treasury-withdrawal", "policy-change"
  target-address: (optional principal),
  target-value: (optional uint),
  votes-for: uint,
  votes-against: uint,
  total-votes: uint,
  voting-end-block: uint,
  executed: bool,
  passed: bool,
  created-block: uint
})

;; Voting records
(define-map proposal-votes {proposal-id: uint, voter: principal} {
  vote: bool, ;; true = for, false = against
  voting-power: uint,
  block-height: uint
})

;; Farmer verification votes
(define-map farmer-verification-votes {farmer: principal, voter: principal} {
  verified: bool,
  vote-block: uint
})

;; Farmer verification status
(define-map farmer-verification-status principal {
  votes-for: uint,
  votes-against: uint,
  total-votes: uint,
  verified: bool,
  verification-block: (optional uint)
})

;; Treasury withdrawal tracking
(define-map treasury-withdrawals uint {
  recipient: principal,
  amount: uint,
  purpose: (string-ascii 200),
  withdrawal-block: uint,
  approved-by: principal
})

;; Public Functions

;; Governance Token Management

;; Mint governance tokens (internal use)
(define-private (mint-governance-tokens (recipient principal) (amount uint))
  (let (
    (current-balance (default-to u0 (map-get? governance-tokens recipient)))
  )
    (map-set governance-tokens recipient (+ current-balance amount))
    (var-set total-governance-tokens (+ (var-get total-governance-tokens) amount))
    (ok amount)
  )
)

;; Award tokens for farmer registration
(define-public (award-farmer-tokens (farmer principal))
  (let (
    (caller tx-sender)
  )
    ;; Only marketplace contract can award tokens
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (mint-governance-tokens farmer TOKENS-PER-FARMER-REGISTRATION)
  )
)

;; Award tokens for successful orders
(define-public (award-order-tokens (buyer principal) (farmer principal))
  (let (
    (caller tx-sender)
  )
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (unwrap-panic (mint-governance-tokens buyer TOKENS-PER-SUCCESSFUL-ORDER))
    (mint-governance-tokens farmer TOKENS-PER-SUCCESSFUL-ORDER)
  )
)

;; Award tokens for rating/reviewing
(define-public (award-rating-tokens (rater principal))
  (let (
    (caller tx-sender)
  )
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (mint-governance-tokens rater TOKENS-PER-RATING)
  )
)

;; Proposal System

;; Create governance proposal
(define-public (create-proposal 
  (title (string-ascii 100)) 
  (description (string-ascii 500)) 
  (proposal-type (string-ascii 30)) 
  (target-address (optional principal)) 
  (target-value (optional uint)) 
  (voting-period uint)
)
  (let (
    (caller tx-sender)
    (proposal-id (var-get next-proposal-id))
    (caller-voting-power (default-to u0 (map-get? governance-tokens caller)))
  )
    (asserts! (>= caller-voting-power PROPOSAL-THRESHOLD) ERR-INSUFFICIENT-VOTING-POWER)
    (asserts! (and (>= voting-period MIN-VOTING-PERIOD) (<= voting-period MAX-VOTING-PERIOD)) ERR-INVALID-VOTING-PERIOD)
    
    ;; Validate proposal type specific parameters
    (if (is-eq proposal-type "fee-change")
      (asserts! (and (is-some target-value) (<= (unwrap-panic target-value) MAX-FEE-PERCENT)) ERR-INVALID-FEE-PERCENT)
      true
    )
    
    (map-set proposals proposal-id {
      proposer: caller,
      title: title,
      description: description,
      proposal-type: proposal-type,
      target-address: target-address,
      target-value: target-value,
      votes-for: u0,
      votes-against: u0,
      total-votes: u0,
      voting-end-block: (+ stacks-block-height voting-period),
      executed: false,
      passed: false,
      created-block: stacks-block-height
    })
    
    (var-set next-proposal-id (+ proposal-id u1))
    (var-set total-proposals (+ (var-get total-proposals) u1))
    (ok proposal-id)
  )
)

;; Vote on proposal
(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let (
    (caller tx-sender)
    (proposal-data (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (voter-power (default-to u0 (map-get? governance-tokens caller)))
    (vote-key {proposal-id: proposal-id, voter: caller})
  )
    (asserts! (< stacks-block-height (get voting-end-block proposal-data)) ERR-VOTING-ENDED)
    (asserts! (is-none (map-get? proposal-votes vote-key)) ERR-ALREADY-VOTED)
    (asserts! (> voter-power u0) ERR-INSUFFICIENT-VOTING-POWER)
    
    ;; Record vote
    (map-set proposal-votes vote-key {
      vote: vote,
      voting-power: voter-power,
      block-height: stacks-block-height
    })
    
    ;; Update proposal vote counts
    (map-set proposals proposal-id (merge proposal-data {
      votes-for: (if vote (+ (get votes-for proposal-data) voter-power) (get votes-for proposal-data)),
      votes-against: (if vote (get votes-against proposal-data) (+ (get votes-against proposal-data) voter-power)),
      total-votes: (+ (get total-votes proposal-data) voter-power)
    }))
    
    (ok true)
  )
)

;; Execute passed proposal
(define-public (execute-proposal (proposal-id uint))
  (let (
    (caller tx-sender)
    (proposal-data (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (total-tokens (var-get total-governance-tokens))
    (quorum-required (/ (* total-tokens QUORUM-PERCENT) u100))
    (votes-for (get votes-for proposal-data))
    (total-votes (get total-votes proposal-data))
    (majority-required (/ (* total-votes MAJORITY-PERCENT) u100))
  )
    (asserts! (>= stacks-block-height (get voting-end-block proposal-data)) ERR-VOTING-ENDED)
    (asserts! (not (get executed proposal-data)) ERR-PROPOSAL-ALREADY-EXECUTED)
    (asserts! (>= total-votes quorum-required) ERR-PROPOSAL-NOT-PASSED)
    (asserts! (>= votes-for majority-required) ERR-PROPOSAL-NOT-PASSED)
    
    ;; Mark proposal as passed and executed
    (map-set proposals proposal-id (merge proposal-data {
      executed: true,
      passed: true
    }))
    
    ;; Execute proposal based on type
    (if (is-eq (get proposal-type proposal-data) "fee-change")
      (begin
        (var-set current-marketplace-fee (unwrap-panic (get target-value proposal-data)))
        true
      )
      true
    )
    
    (if (is-eq (get proposal-type proposal-data) "treasury-withdrawal")
      (begin
        (unwrap-panic (withdraw-from-treasury 
          (unwrap-panic (get target-address proposal-data)) 
          (unwrap-panic (get target-value proposal-data))
          "Approved by governance vote"
        ))
        true
      )
      true
    )
    
    (ok true)
  )
)

;; Farmer Verification System

;; Vote to verify farmer
(define-public (verify-farmer-vote (farmer principal) (verified bool))
  (let (
    (caller tx-sender)
    (voter-power (default-to u0 (map-get? governance-tokens caller)))
    (vote-key {farmer: farmer, voter: caller})
    (current-status (default-to {votes-for: u0, votes-against: u0, total-votes: u0, verified: false, verification-block: none} 
                     (map-get? farmer-verification-status farmer)))
  )
    (asserts! (> voter-power u0) ERR-INSUFFICIENT-VOTING-POWER)
    (asserts! (is-none (map-get? farmer-verification-votes vote-key)) ERR-ALREADY-VOTED)
    
    ;; Record verification vote
    (map-set farmer-verification-votes vote-key {
      verified: verified,
      vote-block: stacks-block-height
    })
    
    ;; Update verification status
    (map-set farmer-verification-status farmer {
      votes-for: (if verified (+ (get votes-for current-status) voter-power) (get votes-for current-status)),
      votes-against: (if verified (get votes-against current-status) (+ (get votes-against current-status) voter-power)),
      total-votes: (+ (get total-votes current-status) voter-power),
      verified: (get verified current-status),
      verification-block: (get verification-block current-status)
    })
    
    ;; Check if farmer should be verified (simple majority)
    (let (
      (updated-status (unwrap-panic (map-get? farmer-verification-status farmer)))
      (votes-for (get votes-for updated-status))
      (votes-against (get votes-against updated-status))
    )
      (if (> votes-for votes-against)
        (map-set farmer-verification-status farmer (merge updated-status {
          verified: true,
          verification-block: (some stacks-block-height)
        }))
        true
      )
    )
    
    ;; Award tokens for verification participation
    (unwrap-panic (mint-governance-tokens caller TOKENS-PER-VERIFICATION))
    (ok true)
  )
)

;; Treasury Management

;; Add funds to treasury
(define-public (add-to-treasury (amount uint))
  (let (
    (caller tx-sender)
  )
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    (var-set dao-treasury (+ (var-get dao-treasury) amount))
    (ok true)
  )
)

;; Withdraw from treasury (governance only)
(define-private (withdraw-from-treasury (recipient principal) (amount uint) (purpose (string-ascii 200)))
  (let (
    (current-treasury (var-get dao-treasury))
  )
    (asserts! (>= current-treasury amount) ERR-TREASURY-INSUFFICIENT)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set dao-treasury (- current-treasury amount))
    (ok amount)
  )
)

;; Update marketplace fee (governance only)
(define-public (update-marketplace-fee (new-fee uint))
  (let (
    (caller tx-sender)
  )
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-fee MAX-FEE-PERCENT) ERR-INVALID-FEE-PERCENT)
    (var-set current-marketplace-fee new-fee)
    (ok true)
  )
)

;; Read-Only Functions

;; Get governance token balance
(define-read-only (get-governance-tokens (user principal))
  (default-to u0 (map-get? governance-tokens user))
)

;; Get proposal information
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get vote information
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes {proposal-id: proposal-id, voter: voter})
)

;; Get farmer verification status
(define-read-only (get-farmer-verification-status (farmer principal))
  (map-get? farmer-verification-status farmer)
)

;; Get current marketplace fee
(define-read-only (get-current-marketplace-fee)
  (var-get current-marketplace-fee)
)

;; Get DAO treasury balance
(define-read-only (get-dao-treasury)
  (var-get dao-treasury)
)

;; Get governance statistics
(define-read-only (get-governance-stats)
  {
    total-proposals: (var-get total-proposals),
    total-governance-tokens: (var-get total-governance-tokens),
    dao-treasury: (var-get dao-treasury),
    current-marketplace-fee: (var-get current-marketplace-fee)
  }
)

;; Check if proposal passed
(define-read-only (has-proposal-passed (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data 
      (let (
        (total-tokens (var-get total-governance-tokens))
        (quorum-required (/ (* total-tokens QUORUM-PERCENT) u100))
        (votes-for (get votes-for proposal-data))
        (total-votes (get total-votes proposal-data))
        (majority-required (/ (* total-votes MAJORITY-PERCENT) u100))
      )
        (and 
          (>= stacks-block-height (get voting-end-block proposal-data))
          (>= total-votes quorum-required)
          (>= votes-for majority-required)
        )
      )
    false
  )
)

;; Check if user can create proposal
(define-read-only (can-create-proposal (user principal))
  (>= (default-to u0 (map-get? governance-tokens user)) PROPOSAL-THRESHOLD)
)

;; Private Functions

;; Calculate required quorum
(define-private (calculate-quorum)
  (/ (* (var-get total-governance-tokens) QUORUM-PERCENT) u100)
)

;; Calculate required majority
(define-private (calculate-majority (total-votes uint))
  (/ (* total-votes MAJORITY-PERCENT) u100)
)

