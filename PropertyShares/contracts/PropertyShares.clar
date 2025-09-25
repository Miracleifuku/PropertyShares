;; Simple PropertyShares - Real Estate Tokenization Platform
;; A simplified, error-free Clarity smart contract for tokenizing real estate assets

;; Contract constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INSUFFICIENT_FUNDS (err u402))
(define-constant ERR_INVALID_AMOUNT (err u400))
(define-constant ERR_PROPERTY_NOT_ACTIVE (err u403))
(define-constant ERR_INVALID_PERCENTAGE (err u405))
(define-constant ERR_PROPERTY_SOLD_OUT (err u406))
(define-constant ERR_MINIMUM_INVESTMENT (err u407))

;; Contract variables
(define-data-var contract-paused bool false)
(define-data-var total-properties-count uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (250/10000)

;; Property data structure
(define-map properties
    { property-id: uint }
    {
        owner: principal,
        name: (string-utf8 100),
        location: (string-utf8 200),
        total-value: uint,
        total-tokens: uint,
        tokens-sold: uint,
        price-per-token: uint,
        is-active: bool,
        created-at: uint,
        minimum-investment: uint
    }
)

;; Token ownership tracking
(define-map token-ownership
    { property-id: uint, owner: principal }
    { tokens: uint }
)

;; User investment tracking
(define-map user-investments
    { user: principal, property-id: uint }
    {
        tokens-owned: uint,
        total-invested: uint,
        investment-date: uint
    }
)

;; Property yield distributions
(define-map yield-distributions
    { property-id: uint, distribution-id: uint }
    {
        total-amount: uint,
        amount-per-token: uint,
        distribution-date: uint
    }
)

;; User yield claims
(define-map user-yield-claims
    { user: principal, property-id: uint, distribution-id: uint }
    { claimed: bool, amount: uint }
)

;; Read-only functions

;; Get property details
(define-read-only (get-property (property-id uint))
    (map-get? properties { property-id: property-id })
)

;; Get user token ownership for a property
(define-read-only (get-user-tokens (property-id uint) (user principal))
    (default-to u0 
        (get tokens 
            (map-get? token-ownership { property-id: property-id, owner: user })
        )
    )
)

;; Get user investment details
(define-read-only (get-user-investment (user principal) (property-id uint))
    (map-get? user-investments { user: user, property-id: property-id })
)

;; Check if user can invest in property
(define-read-only (can-invest (property-id uint) (amount uint))
    (match (get-property property-id)
        property
        (let (
            (remaining-tokens (- (get total-tokens property) (get tokens-sold property)))
            (tokens-to-buy (/ amount (get price-per-token property)))
        )
            (and
                (get is-active property)
                (>= amount (get minimum-investment property))
                (> remaining-tokens u0)
                (>= remaining-tokens tokens-to-buy)
                (not (var-get contract-paused))
            )
        )
        false
    )
)

;; Calculate investment amount for tokens
(define-read-only (calculate-investment-cost (property-id uint) (tokens uint))
    (match (get-property property-id)
        property (* tokens (get price-per-token property))
        u0
    )
)

;; Get property investment progress
(define-read-only (get-investment-progress (property-id uint))
    (match (get-property property-id)
        property
        {
            total-tokens: (get total-tokens property),
            tokens-sold: (get tokens-sold property),
            funding-percentage: (/ (* (get tokens-sold property) u10000) (get total-tokens property))
        }
        { total-tokens: u0, tokens-sold: u0, funding-percentage: u0 }
    )
)

;; Get yield distribution details
(define-read-only (get-yield-distribution (property-id uint) (distribution-id uint))
    (map-get? yield-distributions { property-id: property-id, distribution-id: distribution-id })
)

;; Check if user has claimed yield
(define-read-only (has-claimed-yield (user principal) (property-id uint) (distribution-id uint))
    (default-to false
        (get claimed
            (map-get? user-yield-claims { user: user, property-id: property-id, distribution-id: distribution-id })
        )
    )
)

;; Calculate user's yield entitlement
(define-read-only (calculate-user-yield (user principal) (property-id uint) (distribution-id uint))
    (let (
        (user-tokens (get-user-tokens property-id user))
    )
        (match (get-yield-distribution property-id distribution-id)
            distribution (* user-tokens (get amount-per-token distribution))
            u0
        )
    )
)

;; Get total properties count
(define-read-only (get-total-properties)
    (var-get total-properties-count)
)

;; Administrative functions

;; Add new property (only contract owner)
(define-public (add-property 
    (name (string-utf8 100))
    (location (string-utf8 200))
    (total-value uint)
    (total-tokens uint)
    (minimum-investment uint))
    (let (
        (property-id (+ (var-get total-properties-count) u1))
        (price-per-token (/ total-value total-tokens))
    )
        ;; Validation checks
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (not (var-get contract-paused)) ERR_PROPERTY_NOT_ACTIVE)
        (asserts! (> total-value u0) ERR_INVALID_AMOUNT)
        (asserts! (> total-tokens u0) ERR_INVALID_AMOUNT)
        (asserts! (> minimum-investment u0) ERR_INVALID_AMOUNT)
        
        ;; Create property
        (map-set properties
            { property-id: property-id }
            {
                owner: tx-sender,
                name: name,
                location: location,
                total-value: total-value,
                total-tokens: total-tokens,
                tokens-sold: u0,
                price-per-token: price-per-token,
                is-active: true,
                created-at: stacks-block-height,
                minimum-investment: minimum-investment
            }
        )
        
        ;; Update total properties count
        (var-set total-properties-count property-id)
        
        (ok property-id)
    )
)

;; Invest in property
(define-public (invest-in-property (property-id uint) (amount uint))
    (let (
        (property (unwrap! (get-property property-id) ERR_NOT_FOUND))
        (tokens-to-buy (/ amount (get price-per-token property)))
        (remaining-tokens (- (get total-tokens property) (get tokens-sold property)))
        (platform-fee (/ (* amount (var-get platform-fee-percentage)) u10000))
        (investment-amount (- amount platform-fee))
        (current-tokens (get-user-tokens property-id tx-sender))
    )
        ;; Validation checks
        (asserts! (can-invest property-id amount) ERR_PROPERTY_NOT_ACTIVE)
        (asserts! (>= tokens-to-buy u1) ERR_MINIMUM_INVESTMENT)
        (asserts! (>= remaining-tokens tokens-to-buy) ERR_PROPERTY_SOLD_OUT)
        
        ;; Update token ownership
        (map-set token-ownership
            { property-id: property-id, owner: tx-sender }
            { tokens: (+ current-tokens tokens-to-buy) }
        )
        
        ;; Update user investment record
        (map-set user-investments
            { user: tx-sender, property-id: property-id }
            {
                tokens-owned: (+ current-tokens tokens-to-buy),
                total-invested: (+ 
                    (match (get-user-investment tx-sender property-id)
                        investment (get total-invested investment)
                        u0
                    )
                    investment-amount
                ),
                investment-date: stacks-block-height
            }
        )
        
        ;; Update property
        (map-set properties
            { property-id: property-id }
            (merge property { tokens-sold: (+ (get tokens-sold property) tokens-to-buy) })
        )
        
        (ok tokens-to-buy)
    )
)

;; Distribute yield to property token holders
(define-public (distribute-yield (property-id uint) (distribution-id uint) (total-amount uint))
    (let (
        (property (unwrap! (get-property property-id) ERR_NOT_FOUND))
        (amount-per-token (/ total-amount (get tokens-sold property)))
    )
        ;; Only property owner can distribute yield
        (asserts! (is-eq tx-sender (get owner property)) ERR_UNAUTHORIZED)
        
        ;; Ensure property has sold tokens
        (asserts! (> (get tokens-sold property) u0) ERR_INVALID_AMOUNT)
        
        ;; Create yield distribution record
        (map-set yield-distributions
            { property-id: property-id, distribution-id: distribution-id }
            {
                total-amount: total-amount,
                amount-per-token: amount-per-token,
                distribution-date: stacks-block-height
            }
        )
        
        (ok true)
    )
)

;; Claim yield distribution
(define-public (claim-yield (property-id uint) (distribution-id uint))
    (let (
        (user-tokens (get-user-tokens property-id tx-sender))
        (distribution (unwrap! (get-yield-distribution property-id distribution-id) ERR_NOT_FOUND))
        (yield-amount (calculate-user-yield tx-sender property-id distribution-id))
        (already-claimed (has-claimed-yield tx-sender property-id distribution-id))
    )
        ;; Validation checks
        (asserts! (> user-tokens u0) ERR_UNAUTHORIZED)
        (asserts! (not already-claimed) ERR_ALREADY_EXISTS)
        (asserts! (> yield-amount u0) ERR_INVALID_AMOUNT)
        
        ;; Mark as claimed
        (map-set user-yield-claims
            { user: tx-sender, property-id: property-id, distribution-id: distribution-id }
            { claimed: true, amount: yield-amount }
        )
        
        (ok yield-amount)
    )
)

;; Transfer tokens between users
(define-public (transfer-tokens (property-id uint) (recipient principal) (tokens uint))
    (let (
        (sender-tokens (get-user-tokens property-id tx-sender))
        (recipient-tokens (get-user-tokens property-id recipient))
        (property (unwrap! (get-property property-id) ERR_NOT_FOUND))
        (transfer-value (* tokens (get price-per-token property)))
    )
        ;; Validation checks
        (asserts! (>= sender-tokens tokens) ERR_INSUFFICIENT_FUNDS)
        (asserts! (> tokens u0) ERR_INVALID_AMOUNT)
        (asserts! (get is-active property) ERR_PROPERTY_NOT_ACTIVE)
        
        ;; Update sender's tokens
        (map-set token-ownership
            { property-id: property-id, owner: tx-sender }
            { tokens: (- sender-tokens tokens) }
        )
        
        ;; Update recipient's tokens
        (map-set token-ownership
            { property-id: property-id, owner: recipient }
            { tokens: (+ recipient-tokens tokens) }
        )
        
        ;; Update sender investment record
        (match (get-user-investment tx-sender property-id)
            sender-investment
            (map-set user-investments
                { user: tx-sender, property-id: property-id }
                (merge sender-investment { tokens-owned: (- (get tokens-owned sender-investment) tokens) })
            )
            false ;; Should not happen if user has tokens
        )
        
        ;; Update recipient investment record
        (match (get-user-investment recipient property-id)
            existing-investment
            (map-set user-investments
                { user: recipient, property-id: property-id }
                (merge existing-investment { 
                    tokens-owned: (+ (get tokens-owned existing-investment) tokens)
                })
            )
            ;; Create new investment record for recipient
            (map-set user-investments
                { user: recipient, property-id: property-id }
                {
                    tokens-owned: tokens,
                    total-invested: transfer-value,
                    investment-date: stacks-block-height
                }
            )
        )
        
        (ok true)
    )
)

;; Update property status
(define-public (update-property-status (property-id uint) (is-active bool))
    (let (
        (property (unwrap! (get-property property-id) ERR_NOT_FOUND))
    )
        (asserts! (is-eq tx-sender (get owner property)) ERR_UNAUTHORIZED)
        
        (map-set properties
            { property-id: property-id }
            (merge property { is-active: is-active })
        )
        
        (ok true)
    )
)

;; Emergency pause contract
(define-public (pause-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set contract-paused true)
        (ok true)
    )
)

;; Resume contract
(define-public (resume-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set contract-paused false)
        (ok true)
    )
)

;; Update platform fee
(define-public (update-platform-fee (new-fee-percentage uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-fee-percentage u1000) ERR_INVALID_PERCENTAGE) ;; Max 10%
        (var-set platform-fee-percentage new-fee-percentage)
        (ok true)
    )
)