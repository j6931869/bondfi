;; BondFi - Tokenized Savings Bonds Smart Contract
;; Community-based government funding through tokenized bonds

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-BOND-NOT-MATURE (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-BOND-EXPIRED (err u106))
(define-constant ERR-ALREADY-REDEEMED (err u107))
(define-constant ERR-INVALID-PARAMETERS (err u108))
(define-constant ERR-BOND-NOT-ACTIVE (err u109))
(define-constant ERR-MINIMUM-NOT-MET (err u110))

;; Interest rate precision (100 = 1.00%)
(define-constant INTEREST-PRECISION u10000)

;; Data Variables
(define-data-var next-bond-id uint u1)
(define-data-var contract-admin principal tx-sender)
(define-data-var total-bonds-issued uint u0)
(define-data-var total-value-locked uint u0)

;; Data Maps

;; Bond Information
(define-map bonds
  { bond-id: uint }
  {
    issuer: principal,
    name: (string-ascii 50),
    description: (string-ascii 200),
    face-value: uint,
    interest-rate: uint,  ;; Annual interest rate (basis points: 500 = 5%)
    maturity-blocks: uint,
    issue-block: uint,
    min-purchase: uint,
    max-purchase: uint,
    total-supply: uint,
    sold-amount: uint,
    is-active: bool,
    funding-goal: uint
  }
)

;; User Bond Holdings
(define-map user-bonds
  { user: principal, bond-id: uint }
  {
    amount: uint,
    purchase-block: uint,
    is-redeemed: bool,
    original-value: uint
  }
)

;; Governance Proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    bond-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 300),
    votes-for: uint,
    votes-against: uint,
    voting-deadline: uint,
    is-executed: bool,
    proposal-type: (string-ascii 20)
  }
)

;; User Votes
(define-map user-votes
  { user: principal, proposal-id: uint }
  { voted: bool, vote-for: bool }
)

;; Government Issuers Registry
(define-map authorized-issuers
  { issuer: principal }
  { is-authorized: bool, registration-block: uint }
)

;; Bond Statistics
(define-map bond-stats
  { bond-id: uint }
  {
    total-holders: uint,
    average-holding: uint,
    total-interest-paid: uint,
    redemption-rate: uint
  }
)

;; Read-only functions

;; Get bond information
(define-read-only (get-bond-info (bond-id uint))
  (map-get? bonds { bond-id: bond-id })
)

;; Get user bond holdings
(define-read-only (get-user-bonds (user principal) (bond-id uint))
  (map-get? user-bonds { user: user, bond-id: bond-id })
)

;; Calculate current bond value with interest
(define-read-only (calculate-bond-value (bond-id uint) (amount uint) (purchase-block uint))
  (let (
    (bond-info (unwrap! (get-bond-info bond-id) (err ERR-NOT-FOUND)))
    (current-block stacks-block-height)
    (blocks-held (- current-block purchase-block))
    (annual-rate (get interest-rate bond-info))
    (blocks-per-year u52560) ;; Approximate blocks per year
    (time-factor (/ blocks-held blocks-per-year))
  )
    (ok (+ amount (/ (* amount annual-rate time-factor) INTEREST-PRECISION)))
  )
)

;; Check if bond is mature
(define-read-only (is-bond-mature (bond-id uint) (purchase-block uint))
  (let (
    (bond-info (unwrap! (get-bond-info bond-id) (err ERR-NOT-FOUND)))
    (maturity-block (+ purchase-block (get maturity-blocks bond-info)))
  )
    (ok (>= stacks-block-height maturity-block))
  )
)

;; Get bond status
(define-read-only (get-bond-status (bond-id uint))
  (let (
    (bond-info (unwrap! (get-bond-info bond-id) (err ERR-NOT-FOUND)))
    (current-block stacks-block-height)
    (issue-block (get issue-block bond-info))
    (maturity-deadline (+ issue-block (get maturity-blocks bond-info)))
  )
    (ok {
      is-active: (get is-active bond-info),
      is-expired: (> current-block maturity-deadline),
      blocks-remaining: (if (> maturity-deadline current-block) (- maturity-deadline current-block) u0),
      funding-percentage: (/ (* (get sold-amount bond-info) u100) (get total-supply bond-info))
    })
  )
)

;; Get total user bond value
(define-read-only (get-user-total-value (user principal))
  (ok (var-get total-value-locked)) ;; Simplified for this implementation
)

;; Get proposal info
(define-read-only (get-proposal-info (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

;; Check if user is authorized issuer
(define-read-only (is-authorized-issuer (issuer principal))
  (default-to false (get is-authorized (map-get? authorized-issuers { issuer: issuer })))
)

;; Get bond statistics
(define-read-only (get-bond-statistics (bond-id uint))
  (map-get? bond-stats { bond-id: bond-id })
)

;; Public functions

;; Register as authorized government issuer
(define-public (register-issuer)
  (begin
    (map-set authorized-issuers
      { issuer: tx-sender }
      { is-authorized: true, registration-block: stacks-block-height }
    )
    (ok true)
  )
)

;; Issue a new bond
(define-public (issue-bond 
  (name (string-ascii 50))
  (description (string-ascii 200))
  (face-value uint)
  (interest-rate uint)
  (maturity-blocks uint)
  (min-purchase uint)
  (max-purchase uint)
  (total-supply uint)
  (funding-goal uint)
)
  (let (
    (bond-id (var-get next-bond-id))
    (issuer tx-sender)
  )
    ;; Validation
    (asserts! (is-authorized-issuer issuer) ERR-UNAUTHORIZED)
    (asserts! (> face-value u0) ERR-INVALID-PARAMETERS)
    (asserts! (> total-supply u0) ERR-INVALID-PARAMETERS)
    (asserts! (> maturity-blocks u0) ERR-INVALID-PARAMETERS)
    (asserts! (>= max-purchase min-purchase) ERR-INVALID-PARAMETERS)
    
    ;; Create bond
    (map-set bonds
      { bond-id: bond-id }
      {
        issuer: issuer,
        name: name,
        description: description,
        face-value: face-value,
        interest-rate: interest-rate,
        maturity-blocks: maturity-blocks,
        issue-block: stacks-block-height,
        min-purchase: min-purchase,
        max-purchase: max-purchase,
        total-supply: total-supply,
        sold-amount: u0,
        is-active: true,
        funding-goal: funding-goal
      }
    )
    
    ;; Initialize bond statistics
    (map-set bond-stats
      { bond-id: bond-id }
      {
        total-holders: u0,
        average-holding: u0,
        total-interest-paid: u0,
        redemption-rate: u0
      }
    )
    
    ;; Update counters
    (var-set next-bond-id (+ bond-id u1))
    (var-set total-bonds-issued (+ (var-get total-bonds-issued) u1))
    
    (ok bond-id)
  )
)

;; Purchase bond tokens
(define-public (purchase-bond (bond-id uint) (amount uint))
  (let (
    (bond-info (unwrap! (get-bond-info bond-id) ERR-NOT-FOUND))
    (buyer tx-sender)
    (purchase-cost (* amount (get face-value bond-info)))
    (existing-holding (default-to 
      { amount: u0, purchase-block: stacks-block-height, is-redeemed: false, original-value: u0 }
      (get-user-bonds buyer bond-id)
    ))
  )
    ;; Validations
    (asserts! (get is-active bond-info) ERR-BOND-NOT-ACTIVE)
    (asserts! (>= amount (get min-purchase bond-info)) ERR-MINIMUM-NOT-MET)
    (asserts! (<= (+ amount (get amount existing-holding)) (get max-purchase bond-info)) ERR-INVALID-AMOUNT)
    (asserts! (<= (+ (get sold-amount bond-info) amount) (get total-supply bond-info)) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer STX from buyer to contract
    (try! (stx-transfer? purchase-cost buyer (as-contract tx-sender)))
    
    ;; Update user bonds
    (map-set user-bonds
      { user: buyer, bond-id: bond-id }
      {
        amount: (+ (get amount existing-holding) amount),
        purchase-block: (if (> (get amount existing-holding) u0) 
                       (get purchase-block existing-holding) 
                       stacks-block-height),
        is-redeemed: false,
        original-value: (+ (get original-value existing-holding) purchase-cost)
      }
    )
    
    ;; Update bond sold amount
    (map-set bonds
      { bond-id: bond-id }
      (merge bond-info { sold-amount: (+ (get sold-amount bond-info) amount) })
    )
    
    ;; Update statistics
    (let (
      (current-stats (default-to 
        { total-holders: u0, average-holding: u0, total-interest-paid: u0, redemption-rate: u0 }
        (get-bond-statistics bond-id)
      ))
    )
      (map-set bond-stats
        { bond-id: bond-id }
        (merge current-stats {
          total-holders: (if (is-eq (get amount existing-holding) u0) 
                           (+ (get total-holders current-stats) u1)
                           (get total-holders current-stats))
        })
      )
    )
    
    ;; Update total value locked
    (var-set total-value-locked (+ (var-get total-value-locked) purchase-cost))
    
    (ok amount)
  )
)

;; Redeem mature bonds
(define-public (redeem-bond (bond-id uint))
  (let (
    (bond-info (unwrap! (get-bond-info bond-id) ERR-NOT-FOUND))
    (user-bond (unwrap! (get-user-bonds tx-sender bond-id) ERR-NOT-FOUND))
    (is-mature (unwrap! (is-bond-mature bond-id (get purchase-block user-bond)) ERR-NOT-FOUND))
    (bond-value (unwrap! (calculate-bond-value bond-id (get amount user-bond) (get purchase-block user-bond)) ERR-NOT-FOUND))
  )
    ;; Validations
    (asserts! is-mature ERR-BOND-NOT-MATURE)
    (asserts! (not (get is-redeemed user-bond)) ERR-ALREADY-REDEEMED)
    (asserts! (> (get amount user-bond) u0) ERR-INVALID-AMOUNT)
    
    ;; Transfer STX to user
    (try! (as-contract (stx-transfer? bond-value tx-sender tx-sender)))
    
    ;; Mark as redeemed
    (map-set user-bonds
      { user: tx-sender, bond-id: bond-id }
      (merge user-bond { is-redeemed: true })
    )
    
    ;; Update statistics
    (let (
      (current-stats (default-to 
        { total-holders: u0, average-holding: u0, total-interest-paid: u0, redemption-rate: u0 }
        (get-bond-statistics bond-id)
      ))
      (interest-paid (- bond-value (get original-value user-bond)))
    )
      (map-set bond-stats
        { bond-id: bond-id }
        (merge current-stats {
          total-interest-paid: (+ (get total-interest-paid current-stats) interest-paid),
          redemption-rate: (+ (get redemption-rate current-stats) u1)
        })
      )
    )
    
    (ok bond-value)
  )
)

;; Transfer bond ownership
(define-public (transfer-bond (bond-id uint) (amount uint) (recipient principal))
  (let (
    (sender-bond (unwrap! (get-user-bonds tx-sender bond-id) ERR-NOT-FOUND))
    (recipient-bond (default-to 
      { amount: u0, purchase-block: stacks-block-height, is-redeemed: false, original-value: u0 }
      (get-user-bonds recipient bond-id)
    ))
  )
    ;; Validations
    (asserts! (>= (get amount sender-bond) amount) ERR-INSUFFICIENT-FUNDS)
    (asserts! (not (get is-redeemed sender-bond)) ERR-ALREADY-REDEEMED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    ;; Calculate proportional original value
    (let (
      (proportion (/ (* amount INTEREST-PRECISION) (get amount sender-bond)))
      (transfer-original-value (/ (* (get original-value sender-bond) proportion) INTEREST-PRECISION))
    )
      ;; Update sender's holding
      (map-set user-bonds
        { user: tx-sender, bond-id: bond-id }
        (merge sender-bond {
          amount: (- (get amount sender-bond) amount),
          original-value: (- (get original-value sender-bond) transfer-original-value)
        })
      )
      
      ;; Update recipient's holding
      (map-set user-bonds
        { user: recipient, bond-id: bond-id }
        {
          amount: (+ (get amount recipient-bond) amount),
          purchase-block: (if (> (get amount recipient-bond) u0)
                             (get purchase-block recipient-bond)
                             (get purchase-block sender-bond)),
          is-redeemed: false,
          original-value: (+ (get original-value recipient-bond) transfer-original-value)
        }
      )
    )
    
    (ok true)
  )
)

;; Create governance proposal
(define-public (create-proposal 
  (bond-id uint)
  (title (string-ascii 100))
  (description (string-ascii 300))
  (proposal-type (string-ascii 20))
  (voting-period uint)
)
  (let (
    (proposal-id (var-get next-bond-id)) ;; Reusing counter for simplicity
    (bond-info (unwrap! (get-bond-info bond-id) ERR-NOT-FOUND))
    (user-bond (unwrap! (get-user-bonds tx-sender bond-id) ERR-UNAUTHORIZED))
  )
    ;; Only bond holders can create proposals
    (asserts! (> (get amount user-bond) u0) ERR-UNAUTHORIZED)
    
    ;; Create proposal
    (map-set proposals
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        bond-id: bond-id,
        title: title,
        description: description,
        votes-for: u0,
        votes-against: u0,
        voting-deadline: (+ stacks-block-height voting-period),
        is-executed: false,
        proposal-type: proposal-type
      }
    )
    
    (var-set next-bond-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

;; Vote on proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let (
    (proposal (unwrap! (get-proposal-info proposal-id) ERR-NOT-FOUND))
    (user-bond (unwrap! (get-user-bonds tx-sender (get bond-id proposal)) ERR-UNAUTHORIZED))
    (existing-vote (map-get? user-votes { user: tx-sender, proposal-id: proposal-id }))
  )
    ;; Validations
    (asserts! (> (get amount user-bond) u0) ERR-UNAUTHORIZED)
    (asserts! (<= stacks-block-height (get voting-deadline proposal)) ERR-BOND-EXPIRED)
    (asserts! (is-none existing-vote) ERR-UNAUTHORIZED)
    
    ;; Record vote
    (map-set user-votes
      { user: tx-sender, proposal-id: proposal-id }
      { voted: true, vote-for: vote-for }
    )
    
    ;; Update proposal vote counts
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        votes-for: (if vote-for (+ (get votes-for proposal) (get amount user-bond)) (get votes-for proposal)),
        votes-against: (if vote-for (get votes-against proposal) (+ (get votes-against proposal) (get amount user-bond)))
      })
    )
    
    (ok true)
  )
)

;; Admin function to deactivate bond
(define-public (deactivate-bond (bond-id uint))
  (let (
    (bond-info (unwrap! (get-bond-info bond-id) ERR-NOT-FOUND))
  )
    (asserts! (or (is-eq tx-sender (get issuer bond-info)) (is-eq tx-sender (var-get contract-admin))) ERR-UNAUTHORIZED)
    
    (map-set bonds
      { bond-id: bond-id }
      (merge bond-info { is-active: false })
    )
    
    (ok true)
  )
)

;; Emergency admin functions
(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-OWNER-ONLY)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

;; title: bondfi-core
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

