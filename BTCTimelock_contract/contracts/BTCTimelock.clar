
;; title: BTCTimelock
;; version: 1.0.0
;; summary: Cross-chain AMM liquidity pool with time-locked Bitcoin transactions
;; description: A smart contract that enables time-locked Bitcoin transactions with AMM functionality

;; traits
;; No external traits needed for this contract

;; token definitions
(define-fungible-token btc-timelock-token)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-timelock-active (err u103))
(define-constant err-timelock-expired (err u104))
(define-constant err-insufficient-balance (err u105))
(define-constant err-insufficient-liquidity (err u106))
(define-constant err-slippage-exceeded (err u107))

;; Minimum time lock duration (1 day in blocks, assuming 10-minute blocks)
(define-constant min-timelock-duration u144)
;; Maximum time lock duration (30 days in blocks)
(define-constant max-timelock-duration u4320)
;; AMM fee (0.3% = 3/1000)
(define-constant amm-fee-numerator u3)
(define-constant amm-fee-denominator u1000)

;; data vars
(define-data-var total-liquidity uint u0)
(define-data-var reserve-stx uint u0)
(define-data-var reserve-btc uint u0)
(define-data-var next-timelock-id uint u1)

;; data maps
;; Timelock structure for Bitcoin transactions
(define-map timelocks
  uint
  {
    owner: principal,
    amount: uint,
    unlock-height: uint,
    btc-txid: (optional (buff 32)),
    status: (string-ascii 20) ;; "locked", "unlocked", "claimed"
  }
)

;; Liquidity provider positions
(define-map liquidity-positions
  principal
  {
    stx-amount: uint,
    btc-amount: uint,
    lp-tokens: uint,
    timestamp: uint
  }
)

;; Cross-chain transaction mapping
(define-map cross-chain-txs
  (buff 32) ;; Bitcoin transaction ID
  {
    stx-recipient: principal,
    amount: uint,
    processed: bool,
    timestamp: uint
  }
)

;; public functions

;; Create a time-locked Bitcoin transaction
(define-public (create-timelock (amount uint) (duration uint) (btc-txid (optional (buff 32))))
  (let
    (
      (timelock-id (var-get next-timelock-id))
      (unlock-height (+ block-height duration))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= duration min-timelock-duration) err-invalid-amount)
    (asserts! (<= duration max-timelock-duration) err-invalid-amount)

    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Store timelock data
    (map-set timelocks timelock-id {
      owner: tx-sender,
      amount: amount,
      unlock-height: unlock-height,
      btc-txid: btc-txid,
      status: "locked"
    })

    ;; Increment timelock ID
    (var-set next-timelock-id (+ timelock-id u1))

    (ok timelock-id)
  )
)

;; Unlock a time-locked transaction
(define-public (unlock-timelock (timelock-id uint))
  (let
    (
      (timelock-data (unwrap! (map-get? timelocks timelock-id) err-not-found))
    )
    (asserts! (is-eq (get owner timelock-data) tx-sender) err-owner-only)
    (asserts! (>= block-height (get unlock-height timelock-data)) err-timelock-active)
    (asserts! (is-eq (get status timelock-data) "locked") err-timelock-expired)

    ;; Update status
    (map-set timelocks timelock-id (merge timelock-data { status: "unlocked" }))

    ;; Transfer STX back to owner
    (as-contract (stx-transfer? (get amount timelock-data) tx-sender (get owner timelock-data)))
  )
)

;; Add liquidity to the AMM pool
(define-public (add-liquidity (stx-amount uint) (btc-amount uint) (min-lp-tokens uint))
  (let
    (
      (current-stx-reserve (var-get reserve-stx))
      (current-btc-reserve (var-get reserve-btc))
      (current-liquidity (var-get total-liquidity))
      (lp-tokens-to-mint
        (if (is-eq current-liquidity u0)
          ;; First liquidity provision - use geometric mean approximation
          (/ (+ stx-amount btc-amount) u2)
          ;; Subsequent liquidity provision
          (let
            (
              (stx-ratio (/ (* stx-amount current-liquidity) current-stx-reserve))
              (btc-ratio (/ (* btc-amount current-liquidity) current-btc-reserve))
            )
            (if (<= stx-ratio btc-ratio) stx-ratio btc-ratio)
          )
        )
      )
    )
    (asserts! (> stx-amount u0) err-invalid-amount)
    (asserts! (> btc-amount u0) err-invalid-amount)
    (asserts! (>= lp-tokens-to-mint min-lp-tokens) err-slippage-exceeded)

    ;; Transfer STX to contract
    (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

    ;; Mint LP tokens
    (try! (ft-mint? btc-timelock-token lp-tokens-to-mint tx-sender))

    ;; Update reserves
    (var-set reserve-stx (+ current-stx-reserve stx-amount))
    (var-set reserve-btc (+ current-btc-reserve btc-amount))
    (var-set total-liquidity (+ current-liquidity lp-tokens-to-mint))

    ;; Update user position
    (let
      (
        (current-position (default-to
          { stx-amount: u0, btc-amount: u0, lp-tokens: u0, timestamp: u0 }
          (map-get? liquidity-positions tx-sender)
        ))
      )
      (map-set liquidity-positions tx-sender {
        stx-amount: (+ (get stx-amount current-position) stx-amount),
        btc-amount: (+ (get btc-amount current-position) btc-amount),
        lp-tokens: (+ (get lp-tokens current-position) lp-tokens-to-mint),
        timestamp: block-height
      })
    )

    (ok lp-tokens-to-mint)
  )
)

;; Remove liquidity from the AMM pool
(define-public (remove-liquidity (lp-tokens uint) (min-stx uint) (min-btc uint))
  (let
    (
      (current-stx-reserve (var-get reserve-stx))
      (current-btc-reserve (var-get reserve-btc))
      (current-liquidity (var-get total-liquidity))
      (stx-to-return (/ (* lp-tokens current-stx-reserve) current-liquidity))
      (btc-to-return (/ (* lp-tokens current-btc-reserve) current-liquidity))
      (user-position (unwrap! (map-get? liquidity-positions tx-sender) err-not-found))
    )
    (asserts! (>= (get lp-tokens user-position) lp-tokens) err-insufficient-balance)
    (asserts! (>= stx-to-return min-stx) err-slippage-exceeded)
    (asserts! (>= btc-to-return min-btc) err-slippage-exceeded)

    ;; Burn LP tokens
    (try! (ft-burn? btc-timelock-token lp-tokens tx-sender))

    ;; Transfer STX back to user
    (try! (as-contract (stx-transfer? stx-to-return tx-sender tx-sender)))

    ;; Update reserves
    (var-set reserve-stx (- current-stx-reserve stx-to-return))
    (var-set reserve-btc (- current-btc-reserve btc-to-return))
    (var-set total-liquidity (- current-liquidity lp-tokens))

    ;; Update user position
    (map-set liquidity-positions tx-sender {
      stx-amount: (- (get stx-amount user-position) (/ (* lp-tokens (get stx-amount user-position)) (get lp-tokens user-position))),
      btc-amount: (- (get btc-amount user-position) (/ (* lp-tokens (get btc-amount user-position)) (get lp-tokens user-position))),
      lp-tokens: (- (get lp-tokens user-position) lp-tokens),
      timestamp: block-height
    })

    (ok { stx-amount: stx-to-return, btc-amount: btc-to-return })
  )
)

;; Swap STX for BTC equivalent
(define-public (swap-stx-for-btc (stx-amount uint) (min-btc-out uint))
  (let
    (
      (current-stx-reserve (var-get reserve-stx))
      (current-btc-reserve (var-get reserve-btc))
      (stx-amount-with-fee (- stx-amount (/ (* stx-amount amm-fee-numerator) amm-fee-denominator)))
      (btc-out (/ (* stx-amount-with-fee current-btc-reserve) (+ current-stx-reserve stx-amount-with-fee)))
    )
    (asserts! (> stx-amount u0) err-invalid-amount)
    (asserts! (>= btc-out min-btc-out) err-slippage-exceeded)
    (asserts! (< btc-out current-btc-reserve) err-insufficient-liquidity)

    ;; Transfer STX to contract
    (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

    ;; Update reserves
    (var-set reserve-stx (+ current-stx-reserve stx-amount))
    (var-set reserve-btc (- current-btc-reserve btc-out))

    (ok btc-out)
  )
)

;; Process cross-chain Bitcoin transaction
(define-public (process-btc-transaction (btc-txid (buff 32)) (recipient principal) (amount uint))
  (let
    (
      (existing-tx (map-get? cross-chain-txs btc-txid))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none existing-tx) err-not-found)

    ;; Record the cross-chain transaction
    (map-set cross-chain-txs btc-txid {
      stx-recipient: recipient,
      amount: amount,
      processed: true,
      timestamp: block-height
    })

    ;; Mint equivalent STX tokens or handle the cross-chain logic
    (ok true)
  )
)

;; read only functions

;; Get timelock information
(define-read-only (get-timelock (timelock-id uint))
  (map-get? timelocks timelock-id)
)

;; Get liquidity position
(define-read-only (get-liquidity-position (user principal))
  (map-get? liquidity-positions user)
)

;; Get pool reserves
(define-read-only (get-pool-info)
  {
    stx-reserve: (var-get reserve-stx),
    btc-reserve: (var-get reserve-btc),
    total-liquidity: (var-get total-liquidity)
  }
)

;; Calculate swap output
(define-read-only (get-swap-output (input-amount uint) (input-reserve uint) (output-reserve uint))
  (let
    (
      (input-with-fee (- input-amount (/ (* input-amount amm-fee-numerator) amm-fee-denominator)))
    )
    (/ (* input-with-fee output-reserve) (+ input-reserve input-with-fee))
  )
)

;; Get cross-chain transaction status
(define-read-only (get-cross-chain-tx (btc-txid (buff 32)))
  (map-get? cross-chain-txs btc-txid)
)

;; Check if timelock can be unlocked
(define-read-only (can-unlock-timelock (timelock-id uint))
  (match (map-get? timelocks timelock-id)
    timelock-data
      (and
        (>= block-height (get unlock-height timelock-data))
        (is-eq (get status timelock-data) "locked")
      )
    false
  )
)

;; private functions
;; (No private functions currently needed)
