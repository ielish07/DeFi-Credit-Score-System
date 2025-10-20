(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-insufficient-score (err u103))
(define-constant err-loan-exists (err u104))
(define-constant err-loan-not-found (err u105))
(define-constant err-loan-not-active (err u106))
(define-constant err-invalid-duration (err u107))
(define-constant err-insurance-exists (err u108))
(define-constant err-insurance-not-found (err u109))
(define-constant err-claim-not-valid (err u110))
(define-constant err-insufficient-pool (err u111))
(define-constant err-premium-overdue (err u112))

(define-data-var min-credit-score uint u300)
(define-data-var max-loan-amount uint u10000000000)
(define-data-var base-interest-rate uint u500)
(define-data-var loan-counter uint u0)
(define-data-var insurance-pool uint u0)
(define-data-var insurance-counter uint u0)
(define-data-var base-premium-rate uint u200)

(define-map credit-profiles
  { user: principal }
  {
    score: uint,
    transaction-count: uint,
    total-volume: uint,
    staking-amount: uint,
    staking-duration: uint,
    reputation-points: uint,
    last-updated: uint,
    default-count: uint
  }
)

(define-map user-stakes
  { user: principal }
  {
    amount: uint,
    start-block: uint,
    duration: uint,
    active: bool
  }
)

(define-map loans
  { loan-id: uint }
  {
    borrower: principal,
    amount: uint,
    interest-rate: uint,
    duration: uint,
    start-block: uint,
    repaid: bool,
    collateral: uint
  }
)

(define-map loan-payments
  { loan-id: uint, payment-id: uint }
  {
    amount: uint,
    block-height: uint
  }
)

(define-map insurance-policies
  { policy-id: uint }
  {
    holder: principal,
    loan-id: uint,
    coverage-amount: uint,
    premium-rate: uint,
    start-block: uint,
    duration: uint,
    active: bool,
    last-premium-paid: uint
  }
)

(define-map insurance-claims
  { claim-id: uint }
  {
    policy-id: uint,
    claimant: principal,
    amount: uint,
    filed-at: uint,
    approved: bool,
    paid: bool
  }
)

(define-read-only (get-credit-profile (user principal))
  (default-to
    {
      score: u0,
      transaction-count: u0,
      total-volume: u0,
      staking-amount: u0,
      staking-duration: u0,
      reputation-points: u0,
      last-updated: u0,
      default-count: u0
    }
    (map-get? credit-profiles { user: user })
  )
)

(define-read-only (get-user-stake (user principal))
  (map-get? user-stakes { user: user })
)

(define-read-only (get-loan (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

(define-read-only (get-insurance-policy (policy-id uint))
  (map-get? insurance-policies { policy-id: policy-id })
)

(define-read-only (get-insurance-claim (claim-id uint))
  (map-get? insurance-claims { claim-id: claim-id })
)

(define-read-only (get-insurance-pool-balance)
  (var-get insurance-pool)
)

(define-read-only (calculate-premium-rate (user principal))
  (let (
    (score (calculate-credit-score user))
    (base-rate (var-get base-premium-rate))
  )
    (if (>= score u800)
      (/ base-rate u2)
      (if (>= score u600)
        (- base-rate u50)
        (if (>= score u400)
          base-rate
          (+ base-rate u100)
        )
      )
    )
  )
)

(define-read-only (calculate-credit-score (user principal))
  (let (
    (profile (get-credit-profile user))
    (base-score u200)
    (transaction-score (* (get transaction-count profile) u5))
    (volume-score (/ (get total-volume profile) u1000000))
    (staking-score (* (get staking-amount profile) u2))
    (reputation-score (* (get reputation-points profile) u10))
    (default-penalty (* (get default-count profile) u50))
  )
    (+ base-score transaction-score volume-score staking-score reputation-score (- default-penalty))
  )
)

(define-read-only (get-loan-eligibility (user principal))
  (let (
    (score (calculate-credit-score user))
    (min-score (var-get min-credit-score))
  )
    {
      eligible: (>= score min-score),
      score: score,
      max-amount: (if (>= score min-score)
                    (let ((calculated-max (* score u10000))
                          (global-max (var-get max-loan-amount)))
                      (if (<= calculated-max global-max)
                        calculated-max
                        global-max))
                    u0)
    }
  )
)

(define-read-only (calculate-interest-rate (user principal))
  (let (
    (score (calculate-credit-score user))
    (base-rate (var-get base-interest-rate))
  )
    (if (>= score u800)
      base-rate
      (if (>= score u600)
        (+ base-rate u100)
        (if (>= score u400)
          (+ base-rate u200)
          (+ base-rate u300)
        )
      )
    )
  )
)

(define-public (update-transaction-activity (volume uint))
  (let (
    (current-profile (get-credit-profile tx-sender))
    (new-count (+ (get transaction-count current-profile) u1))
    (new-volume (+ (get total-volume current-profile) volume))
  )
    (map-set credit-profiles
      { user: tx-sender }
      (merge current-profile {
        transaction-count: new-count,
        total-volume: new-volume,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (stake-tokens (amount uint) (duration uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (and (>= duration u144) (<= duration u52560)) err-invalid-duration)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set user-stakes
      { user: tx-sender }
      {
        amount: amount,
        start-block: stacks-block-height,
        duration: duration,
        active: true
      }
    )
    
    (let (
      (current-profile (get-credit-profile tx-sender))
    )
      (map-set credit-profiles
        { user: tx-sender }
        (merge current-profile {
          staking-amount: amount,
          staking-duration: duration,
          last-updated: stacks-block-height
        })
      )
    )
    (ok true)
  )
)

(define-public (unstake-tokens)
  (let (
    (stake-info (unwrap! (get-user-stake tx-sender) err-unauthorized))
    (end-block (+ (get start-block stake-info) (get duration stake-info)))
  )
    (asserts! (get active stake-info) err-unauthorized)
    (asserts! (>= stacks-block-height end-block) err-unauthorized)
    
    (try! (as-contract (stx-transfer? (get amount stake-info) tx-sender tx-sender)))
    
    (map-set user-stakes
      { user: tx-sender }
      (merge stake-info { active: false })
    )
    
    (let (
      (current-profile (get-credit-profile tx-sender))
      (bonus-points (/ (get amount stake-info) u100000))
    )
      (map-set credit-profiles
        { user: tx-sender }
        (merge current-profile {
          reputation-points: (+ (get reputation-points current-profile) bonus-points),
          last-updated: stacks-block-height
        })
      )
    )
    (ok true)
  )
)

(define-public (request-loan (amount uint) (duration uint))
  (let (
    (eligibility (get-loan-eligibility tx-sender))
    (interest-rate (calculate-interest-rate tx-sender))
    (loan-id (+ (var-get loan-counter) u1))
    (collateral-required (/ amount u2))
  )
    (asserts! (get eligible eligibility) err-insufficient-score)
    (asserts! (<= amount (get max-amount eligibility)) err-invalid-amount)
    (asserts! (and (>= duration u144) (<= duration u26280)) err-invalid-duration)
    
    (try! (stx-transfer? collateral-required tx-sender (as-contract tx-sender)))
    
    (map-set loans
      { loan-id: loan-id }
      {
        borrower: tx-sender,
        amount: amount,
        interest-rate: interest-rate,
        duration: duration,
        start-block: stacks-block-height,
        repaid: false,
        collateral: collateral-required
      }
    )
    
    (var-set loan-counter loan-id)
    
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    
    (ok loan-id)
  )
)

(define-public (repay-loan (loan-id uint) (payment-amount uint))
  (let (
    (loan-info (unwrap! (get-loan loan-id) err-loan-not-found))
    (total-owed (+ (get amount loan-info) 
                   (/ (* (get amount loan-info) (get interest-rate loan-info)) u10000)))
  )
    (asserts! (is-eq (get borrower loan-info) tx-sender) err-unauthorized)
    (asserts! (not (get repaid loan-info)) err-loan-not-active)
    (asserts! (>= payment-amount total-owed) err-invalid-amount)
    
    (try! (stx-transfer? payment-amount tx-sender (as-contract tx-sender)))
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan-info { repaid: true })
    )
    
    (try! (as-contract (stx-transfer? (get collateral loan-info) tx-sender tx-sender)))
    
    (let (
      (current-profile (get-credit-profile tx-sender))
    )
      (map-set credit-profiles
        { user: tx-sender }
        (merge current-profile {
          reputation-points: (+ (get reputation-points current-profile) u25),
          last-updated: stacks-block-height
        })
      )
    )
    (ok true)
  )
)

(define-public (mark-default (loan-id uint))
  (let (
    (loan-info (unwrap! (get-loan loan-id) err-loan-not-found))
    (deadline (+ (get start-block loan-info) (get duration loan-info)))
    (borrower (get borrower loan-info))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get repaid loan-info)) err-loan-not-active)
    (asserts! (> stacks-block-height deadline) err-unauthorized)
    
    (let (
      (current-profile (get-credit-profile borrower))
    )
      (map-set credit-profiles
        { user: borrower }
        (merge current-profile {
          default-count: (+ (get default-count current-profile) u1),
          last-updated: stacks-block-height
        })
      )
    )
    (ok true)
  )
)

(define-public (add-reputation-points (user principal) (points uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (let (
      (current-profile (get-credit-profile user))
    )
      (map-set credit-profiles
        { user: user }
        (merge current-profile {
          reputation-points: (+ (get reputation-points current-profile) points),
          last-updated: stacks-block-height
        })
      )
    )
    (ok true)
  )
)

(define-public (set-min-credit-score (new-score uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set min-credit-score new-score)
    (ok true)
  )
)

(define-public (set-max-loan-amount (new-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set max-loan-amount new-amount)
    (ok true)
  )
)

(define-public (set-base-interest-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set base-interest-rate new-rate)
    (ok true)
  )
)

(define-public (purchase-insurance (loan-id uint) (coverage-amount uint) (duration uint))
  (let (
    (loan-info (unwrap! (get-loan loan-id) err-loan-not-found))
    (premium-rate (calculate-premium-rate tx-sender))
    (policy-id (+ (var-get insurance-counter) u1))
    (monthly-premium (/ (* coverage-amount premium-rate) u10000))
  )
    (asserts! (is-eq (get borrower loan-info) tx-sender) err-unauthorized)
    (asserts! (not (get repaid loan-info)) err-loan-not-active)
    (asserts! (<= coverage-amount (get amount loan-info)) err-invalid-amount)
    (asserts! (and (>= duration u144) (<= duration u26280)) err-invalid-duration)
    
    (try! (stx-transfer? monthly-premium tx-sender (as-contract tx-sender)))
    
    (map-set insurance-policies
      { policy-id: policy-id }
      {
        holder: tx-sender,
        loan-id: loan-id,
        coverage-amount: coverage-amount,
        premium-rate: premium-rate,
        start-block: stacks-block-height,
        duration: duration,
        active: true,
        last-premium-paid: stacks-block-height
      }
    )
    
    (var-set insurance-counter policy-id)
    (var-set insurance-pool (+ (var-get insurance-pool) monthly-premium))
    
    (ok policy-id)
  )
)

(define-public (pay-premium (policy-id uint))
  (let (
    (policy-info (unwrap! (get-insurance-policy policy-id) err-insurance-not-found))
    (monthly-premium (/ (* (get coverage-amount policy-info) (get premium-rate policy-info)) u10000))
  )
    (asserts! (is-eq (get holder policy-info) tx-sender) err-unauthorized)
    (asserts! (get active policy-info) err-insurance-not-found)
    
    (try! (stx-transfer? monthly-premium tx-sender (as-contract tx-sender)))
    
    (map-set insurance-policies
      { policy-id: policy-id }
      (merge policy-info {
        last-premium-paid: stacks-block-height
      })
    )
    
    (var-set insurance-pool (+ (var-get insurance-pool) monthly-premium))
    (ok true)
  )
)

(define-public (contribute-to-pool (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (var-set insurance-pool (+ (var-get insurance-pool) amount))
    
    (let (
      (current-profile (get-credit-profile tx-sender))
      (bonus-points (/ amount u1000000))
    )
      (map-set credit-profiles
        { user: tx-sender }
        (merge current-profile {
          reputation-points: (+ (get reputation-points current-profile) bonus-points),
          last-updated: stacks-block-height
        })
      )
    )
    (ok true)
  )
)

(define-public (file-insurance-claim (policy-id uint))
  (let (
    (policy-info (unwrap! (get-insurance-policy policy-id) err-insurance-not-found))
    (loan-info (unwrap! (get-loan (get loan-id policy-info)) err-loan-not-found))
    (loan-deadline (+ (get start-block loan-info) (get duration loan-info)))
    (claim-id (+ (var-get insurance-counter) u1))
  )
    (asserts! (is-eq (get holder policy-info) tx-sender) err-unauthorized)
    (asserts! (get active policy-info) err-insurance-not-found)
    (asserts! (not (get repaid loan-info)) err-loan-not-active)
    (asserts! (> stacks-block-height loan-deadline) err-claim-not-valid)
    
    (let (
      (premium-due-blocks u1440)
      (last-premium-block (get last-premium-paid policy-info))
    )
      (asserts! (<= (- stacks-block-height last-premium-block) premium-due-blocks) err-premium-overdue)
    )
    
    (map-set insurance-claims
      { claim-id: claim-id }
      {
        policy-id: policy-id,
        claimant: tx-sender,
        amount: (get coverage-amount policy-info),
        filed-at: stacks-block-height,
        approved: false,
        paid: false
      }
    )
    
    (var-set insurance-counter claim-id)
    (ok claim-id)
  )
)

(define-public (approve-claim (claim-id uint))
  (let (
    (claim-info (unwrap! (get-insurance-claim claim-id) err-claim-not-valid))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get approved claim-info)) err-claim-not-valid)
    
    (map-set insurance-claims
      { claim-id: claim-id }
      (merge claim-info { approved: true })
    )
    
    (ok true)
  )
)

(define-public (process-claim-payout (claim-id uint))
  (let (
    (claim-info (unwrap! (get-insurance-claim claim-id) err-claim-not-valid))
    (payout-amount (get amount claim-info))
    (current-pool (var-get insurance-pool))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get approved claim-info) err-claim-not-valid)
    (asserts! (not (get paid claim-info)) err-claim-not-valid)
    (asserts! (>= current-pool payout-amount) err-insufficient-pool)
    
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get claimant claim-info))))
    
    (map-set insurance-claims
      { claim-id: claim-id }
      (merge claim-info { paid: true })
    )
    
    (var-set insurance-pool (- current-pool payout-amount))
    (ok true)
  )
)

(define-read-only (check-policy-status (policy-id uint))
  (let (
    (policy-info (unwrap! (get-insurance-policy policy-id) (ok { status: "not-found", active: false, premium-current: false })))
    (premium-due-blocks u1440)
    (last-premium-block (get last-premium-paid policy-info))
    (premium-current (<= (- stacks-block-height last-premium-block) premium-due-blocks))
    (policy-end-block (+ (get start-block policy-info) (get duration policy-info)))
    (policy-expired (> stacks-block-height policy-end-block))
  )
    (ok {
      status: (if policy-expired "expired" (if premium-current "active" "premium-overdue")),
      active: (and (get active policy-info) (not policy-expired) premium-current),
      premium-current: premium-current
    })
  )
)

(define-public (set-base-premium-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set base-premium-rate new-rate)
    (ok true)
  )
)

(define-constant err-not-token-owner (err u201))
(define-constant err-invalid-recipient (err u202))

(define-data-var badge-counter uint u0)

(define-map badge-owners
  { token-id: uint }
  { owner: principal }
)

(define-map badge-uris
  { token-id: uint }
  { uri: (string-ascii 64) }
)

(define-constant badge-uri-gold "credit-badge:gold")
(define-constant badge-uri-silver "credit-badge:silver")
(define-constant badge-uri-bronze "credit-badge:bronze")
(define-constant badge-uri-basic "credit-badge:basic")

(define-read-only (get-badge-uri-by-score (score uint))
  (if (>= score u800)
    badge-uri-gold
    (if (>= score u600)
      badge-uri-silver
      (if (>= score u400)
        badge-uri-bronze
        badge-uri-basic
      )
    )
  )
)

(define-read-only (get-last-token-id)
  (var-get badge-counter)
)

(define-read-only (get-owner (token-id uint))
  (match (map-get? badge-owners { token-id: token-id })
    owner-data (some (get owner owner-data))
    none
  )
)

(define-read-only (get-token-uri (token-id uint))
  (match (map-get? badge-uris { token-id: token-id })
    uri-data (some (get uri uri-data))
    none
  )
)

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
  (let (
    (current-owner (unwrap! (get-owner token-id) err-not-token-owner))
  )
    (asserts! (is-eq sender current-owner) err-not-token-owner)
    (asserts! (not (is-eq sender recipient)) err-invalid-recipient)
    (map-set badge-owners { token-id: token-id } { owner: recipient })
    (ok true)
  )
)

(define-public (mint-credit-badge)
  (let (
    (new-id (+ (var-get badge-counter) u1))
    (score (calculate-credit-score tx-sender))
    (uri (get-badge-uri-by-score score))
  )
    (map-set badge-owners { token-id: new-id } { owner: tx-sender })
    (map-set badge-uris { token-id: new-id } { uri: uri })
    (var-set badge-counter new-id)
    (ok new-id)
  )
)
