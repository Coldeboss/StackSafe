;; title: StackSafe
;; version: 1.0.0
;; summary: A decentralized savings vault for locking STX with yield rewards
;; description: Allows users to lock STX for chosen periods and earn yield boosted by DAO-governed reward multipliers

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-balance (err u101))
(define-constant err-vault-not-found (err u102))
(define-constant err-vault-locked (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-invalid-lock-period (err u105))
(define-constant err-multiplier-not-found (err u106))

;; Minimum lock period in blocks (~1 day = 144 blocks)
(define-constant min-lock-period u144)
;; Maximum lock period in blocks (~1 year = 52560 blocks)
(define-constant max-lock-period u52560)

;; data vars
;;
(define-data-var next-vault-id uint u1)
(define-data-var base-yield-rate uint u500) ;; 5% base yield (in basis points, 500 = 5%)
(define-data-var total-stx-locked uint u0)

;; data maps
;;

;; User vaults - stores information about each user's locked funds
(define-map vaults
  { vault-id: uint }
  {
    owner: principal,
    amount: uint,
    lock-start-block: uint,
    lock-end-block: uint,
    lock-period: uint,
    claimed: bool,
    reward-multiplier-id: uint
  }
)

;; User vault index - maps user to their vault IDs
(define-map user-vaults
  { user: principal }
  { vault-ids: (list 100 uint) }
)

;; Reward multipliers - DAO-governed multipliers for different lock periods
;; multiplier is in basis points (100 = 1x, 150 = 1.5x, 200 = 2x)
(define-map reward-multipliers
  { multiplier-id: uint }
  {
    min-lock-blocks: uint,
    multiplier: uint,
    active: bool
  }
)

;; private functions
;;

;; Calculate rewards based on amount, lock period, and multiplier
(define-private (calculate-rewards (amount uint) (lock-period uint) (multiplier uint))
  (let
    (
      (base-reward (/ (* amount (var-get base-yield-rate)) u10000))
      (time-bonus (/ (* base-reward lock-period) u52560)) ;; Scale by year
      (multiplied-reward (/ (* (+ base-reward time-bonus) multiplier) u100))
    )
    multiplied-reward
  )
)

;; Get the best multiplier for a given lock period
(define-private (get-best-multiplier-id (lock-period uint))
  (if (>= lock-period u52560) ;; 1 year
    u4
    (if (>= lock-period u26280) ;; 6 months
      u3
      (if (>= lock-period u4320) ;; 1 month
        u2
        u1 ;; default multiplier
      )
    )
  )
)

;; public functions
;;

;; Initialize default reward multipliers (called once by contract owner)
(define-public (initialize-multipliers)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    ;; 1 week - 1.0x multiplier
    (map-set reward-multipliers
      { multiplier-id: u1 }
      { min-lock-blocks: u1008, multiplier: u100, active: true }
    )

    ;; 1 month - 1.25x multiplier
    (map-set reward-multipliers
      { multiplier-id: u2 }
      { min-lock-blocks: u4320, multiplier: u125, active: true }
    )

    ;; 6 months - 1.5x multiplier
    (map-set reward-multipliers
      { multiplier-id: u3 }
      { min-lock-blocks: u26280, multiplier: u150, active: true }
    )

    ;; 1 year - 2.0x multiplier
    (map-set reward-multipliers
      { multiplier-id: u4 }
      { min-lock-blocks: u52560, multiplier: u200, active: true }
    )

    (ok true)
  )
)

;; Create a new vault and lock STX
(define-public (create-vault (amount uint) (lock-period uint))
  (let
    (
      (vault-id (var-get next-vault-id))
      (lock-end (+ block-height lock-period))
      (multiplier-id (get-best-multiplier-id lock-period))
      (current-user-vaults (default-to { vault-ids: (list) }
        (map-get? user-vaults { user: tx-sender })))
    )
    ;; Validations
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= lock-period min-lock-period) err-invalid-lock-period)
    (asserts! (<= lock-period max-lock-period) err-invalid-lock-period)

    ;; Transfer STX from user to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Create vault entry
    (map-set vaults
      { vault-id: vault-id }
      {
        owner: tx-sender,
        amount: amount,
        lock-start-block: block-height,
        lock-end-block: lock-end,
        lock-period: lock-period,
        claimed: false,
        reward-multiplier-id: multiplier-id
      }
    )

    ;; Update user's vault list
    (map-set user-vaults
      { user: tx-sender }
      { vault-ids: (unwrap-panic (as-max-len?
        (append (get vault-ids current-user-vaults) vault-id) u100)) }
    )

    ;; Update contract state
    (var-set next-vault-id (+ vault-id u1))
    (var-set total-stx-locked (+ (var-get total-stx-locked) amount))

    (ok vault-id)
  )
)

;; Withdraw from vault (with rewards if lock period completed)
(define-public (withdraw-from-vault (vault-id uint))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) err-vault-not-found))
      (vault-owner (get owner vault))
      (vault-amount (get amount vault))
      (lock-end (get lock-end-block vault))
      (vault-claimed (get claimed vault))
      (multiplier-id (get reward-multiplier-id vault))
      (multiplier-data (unwrap! (map-get? reward-multipliers
        { multiplier-id: multiplier-id }) err-multiplier-not-found))
      (multiplier (get multiplier multiplier-data))
      (lock-period (get lock-period vault))
    )
    ;; Validations
    (asserts! (is-eq tx-sender vault-owner) err-owner-only)
    (asserts! (not vault-claimed) err-vault-not-found)
    (asserts! (>= block-height lock-end) err-vault-locked)

    ;; Calculate rewards
    (let
      (
        (rewards (calculate-rewards vault-amount lock-period multiplier))
        (total-payout (+ vault-amount rewards))
      )

      ;; Transfer STX back to user (with rewards)
      (try! (as-contract (stx-transfer? total-payout tx-sender vault-owner)))

      ;; Mark vault as claimed
      (map-set vaults
        { vault-id: vault-id }
        (merge vault { claimed: true })
      )

      ;; Update total locked
      (var-set total-stx-locked (- (var-get total-stx-locked) vault-amount))

      (ok { withdrawn: total-payout, principal: vault-amount, rewards: rewards })
    )
  )
)

;; Emergency withdraw (forfeit rewards, only get principal back)
(define-public (emergency-withdraw (vault-id uint))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) err-vault-not-found))
      (vault-owner (get owner vault))
      (vault-amount (get amount vault))
      (vault-claimed (get claimed vault))
    )
    ;; Validations
    (asserts! (is-eq tx-sender vault-owner) err-owner-only)
    (asserts! (not vault-claimed) err-vault-not-found)

    ;; Transfer only principal back to user (no rewards)
    (try! (as-contract (stx-transfer? vault-amount tx-sender vault-owner)))

    ;; Mark vault as claimed
    (map-set vaults
      { vault-id: vault-id }
      (merge vault { claimed: true })
    )

    ;; Update total locked
    (var-set total-stx-locked (- (var-get total-stx-locked) vault-amount))

    (ok { withdrawn: vault-amount, penalty: true })
  )
)

;; DAO Governance: Update reward multiplier
(define-public (update-multiplier (multiplier-id uint) (min-lock-blocks uint)
                                   (multiplier uint) (active bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set reward-multipliers
      { multiplier-id: multiplier-id }
      { min-lock-blocks: min-lock-blocks, multiplier: multiplier, active: active }
    )
    (ok true)
  )
)

;; DAO Governance: Update base yield rate
(define-public (update-base-yield-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set base-yield-rate new-rate)
    (ok true)
  )
)

;; Owner can fund the contract with STX for rewards
(define-public (fund-rewards (amount uint))
  (begin
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (ok true)
  )
)

;; read only functions
;;

;; Get vault details
(define-read-only (get-vault (vault-id uint))
  (map-get? vaults { vault-id: vault-id })
)

;; Get user's vault IDs
(define-read-only (get-user-vaults (user principal))
  (map-get? user-vaults { user: user })
)

;; Get reward multiplier details
(define-read-only (get-multiplier (multiplier-id uint))
  (map-get? reward-multipliers { multiplier-id: multiplier-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  (ok {
    total-stx-locked: (var-get total-stx-locked),
    next-vault-id: (var-get next-vault-id),
    base-yield-rate: (var-get base-yield-rate),
    contract-balance: (stx-get-balance (as-contract tx-sender))
  })
)

;; Check if vault can be withdrawn
(define-read-only (can-withdraw (vault-id uint))
  (match (map-get? vaults { vault-id: vault-id })
    vault (ok {
      can-withdraw: (and
        (>= block-height (get lock-end-block vault))
        (not (get claimed vault))
      ),
      blocks-remaining: (if (>= block-height (get lock-end-block vault))
        u0
        (- (get lock-end-block vault) block-height)
      )
    })
    err-vault-not-found
  )
)

;; Preview rewards for a vault
(define-read-only (preview-rewards (vault-id uint))
  (match (map-get? vaults { vault-id: vault-id })
    vault (let
      (
        (multiplier-id (get reward-multiplier-id vault))
        (multiplier-data (unwrap! (map-get? reward-multipliers
          { multiplier-id: multiplier-id }) err-multiplier-not-found))
        (multiplier (get multiplier multiplier-data))
        (amount (get amount vault))
        (lock-period (get lock-period vault))
        (rewards (calculate-rewards amount lock-period multiplier))
      )
      (ok {
        principal: amount,
        rewards: rewards,
        total: (+ amount rewards),
        multiplier: multiplier
      })
    )
    err-vault-not-found
  )
)

;; Get current block height (helper for UI)
(define-read-only (get-current-block)
  (ok block-height)
)
