;; loan-syndication
;; Commercial loan syndication platform coordinating multi-lender loans,
;; managing participation shares, and automating payment distributions

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u101))
(define-constant ERR_INSUFFICIENT_FUNDS (err u102))
(define-constant ERR_LOAN_NOT_FOUND (err u103))
(define-constant ERR_LOAN_ALREADY_FUNDED (err u104))
(define-constant ERR_INVALID_PARTICIPATION (err u105))
(define-constant ERR_LENDER_NOT_FOUND (err u106))
(define-constant ERR_BORROWER_NOT_FOUND (err u107))
(define-constant ERR_PAYMENT_FAILED (err u108))
(define-constant ERR_LOAN_DEFAULTED (err u109))
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u110))

;; Loan parameters
(define-constant MIN_LOAN_AMOUNT u100000) ;; $1,000
(define-constant MAX_LOAN_AMOUNT u10000000000) ;; $100M
(define-constant MIN_PARTICIPATION_RATE u100) ;; 1%
(define-constant MAX_INTEREST_RATE u3000) ;; 30%
(define-constant MIN_LOAN_TERM u30) ;; 30 days
(define-constant MAX_LOAN_TERM u36500) ;; 100 years

;; data maps
;; Borrower registration and profiles
(define-map borrowers
  { borrower: principal }
  {
    company-name: (string-ascii 128),
    industry: (string-ascii 64),
    credit-rating: (string-ascii 8),
    annual-revenue: uint,
    years-in-business: uint,
    location: (string-ascii 128),
    kyc-verified: bool,
    total-borrowed: uint,
    default-history: uint,
    is-active: bool
  }
)

;; Lender registration and profiles
(define-map lenders
  { lender: principal }
  {
    institution-name: (string-ascii 128),
    lender-type: (string-ascii 32),
    available-capital: uint,
    min-participation: uint,
    max-exposure: uint,
    preferred-sectors: (string-ascii 256),
    kyc-verified: bool,
    total-lent: uint,
    portfolio-performance: uint,
    is-active: bool
  }
)

;; Loan applications and details
(define-map loans
  { loan-id: uint }
  {
    borrower: principal,
    loan-amount: uint,
    interest-rate: uint,
    loan-term: uint,
    purpose: (string-ascii 256),
    collateral-value: uint,
    collateral-type: (string-ascii 64),
    credit-rating: (string-ascii 8),
    application-timestamp: uint,
    funding-deadline: uint,
    total-funded: uint,
    status: (string-ascii 16),
    syndicate-lead: (optional principal),
    repayment-schedule: (string-ascii 32)
  }
)

;; Lender participation in loans
(define-map participations
  { loan-id: uint, lender: principal }
  {
    participation-amount: uint,
    participation-rate: uint,
    commitment-timestamp: uint,
    funding-status: (string-ascii 16),
    expected-return: uint
  }
)

;; Payment tracking and history
(define-map payments
  { loan-id: uint, payment-id: uint }
  {
    payment-amount: uint,
    principal-amount: uint,
    interest-amount: uint,
    payment-date: uint,
    due-date: uint,
    payment-status: (string-ascii 16),
    late-fees: uint
  }
)

;; Syndicate management
(define-map syndicates
  { loan-id: uint }
  {
    lead-lender: principal,
    total-lenders: uint,
    funding-target: uint,
    funded-amount: uint,
    syndication-fee: uint,
    formation-date: uint,
    closing-date: (optional uint)
  }
)

;; Contract state variables
(define-data-var loan-counter uint u0)
(define-data-var payment-counter uint u0)
(define-data-var total-loans-funded uint u0)
(define-data-var total-volume uint u0)
(define-data-var platform-fee-rate uint u250) ;; 2.5%
(define-data-var contract-paused bool false)

;; private functions
;; Calculate loan risk score based on borrower profile
(define-private (calculate-risk-score (borrower principal) (loan-amount uint) (collateral-value uint))
  (let (
    (borrower-data (unwrap! (map-get? borrowers { borrower: borrower }) u0))
    (ltv-ratio (if (> collateral-value u0) (/ (* loan-amount u100) collateral-value) u100))
    (revenue-ratio (if (> (get annual-revenue borrower-data) u0) 
                    (/ loan-amount (get annual-revenue borrower-data)) u100))
    (base-score u500)
  )
    (let (
      (rating-adjustment (if (is-eq (get credit-rating borrower-data) "AAA") u100
                          (if (is-eq (get credit-rating borrower-data) "AA") u80
                           (if (is-eq (get credit-rating borrower-data) "A") u60
                            (if (is-eq (get credit-rating borrower-data) "BBB") u40
                             (if (is-eq (get credit-rating borrower-data) "BB") u20 u0))))))
      (ltv-penalty (if (> ltv-ratio u80) u50 u0))
      (experience-bonus (if (> (get years-in-business borrower-data) u10) u30 u0))
      (default-penalty (* (get default-history borrower-data) u25))
    )
      (- (+ base-score rating-adjustment experience-bonus) (+ ltv-penalty default-penalty))
    )
  )
)

;; Calculate lender's expected return on participation
(define-private (calculate-expected-return (participation-amount uint) (interest-rate uint) (loan-term uint))
  (let (
    (annual-return (/ (* participation-amount interest-rate) u10000))
    (total-return (/ (* annual-return loan-term) u365))
  )
    total-return
  )
)

;; Validate loan application parameters
(define-private (validate-loan-application (loan-amount uint) (interest-rate uint) (loan-term uint) (collateral-value uint))
  (and
    (>= loan-amount MIN_LOAN_AMOUNT)
    (<= loan-amount MAX_LOAN_AMOUNT)
    (<= interest-rate MAX_INTEREST_RATE)
    (>= loan-term MIN_LOAN_TERM)
    (<= loan-term MAX_LOAN_TERM)
    (>= collateral-value (/ loan-amount u2)) ;; Minimum 50% LTV
  )
)

;; Distribute payment to syndicate members
(define-private (distribute-payment-to-lenders (loan-id uint) (payment-amount uint))
  (let (
    (syndicate-data (unwrap! (map-get? syndicates { loan-id: loan-id }) false))
    (total-funded (get funded-amount syndicate-data))
  )
    (if (> total-funded u0)
      true  ;; Simplified - in real implementation would iterate through all lenders
      false
    )
  )
)

;; public functions
;; Register as a borrower
(define-public (register-borrower (company-name (string-ascii 128)) (industry (string-ascii 64)) (credit-rating (string-ascii 8)) (annual-revenue uint) (years-in-business uint) (location (string-ascii 128)))
  (begin
    (asserts! (not (var-get contract-paused)) (err u999))
    (asserts! (> annual-revenue u0) ERR_INVALID_AMOUNT)
    (asserts! (> years-in-business u0) ERR_INVALID_AMOUNT)
    (map-set borrowers
      { borrower: tx-sender }
      {
        company-name: company-name,
        industry: industry,
        credit-rating: credit-rating,
        annual-revenue: annual-revenue,
        years-in-business: years-in-business,
        location: location,
        kyc-verified: false,
        total-borrowed: u0,
        default-history: u0,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Register as a lender
(define-public (register-lender (institution-name (string-ascii 128)) (lender-type (string-ascii 32)) (available-capital uint) (min-participation uint) (max-exposure uint) (preferred-sectors (string-ascii 256)))
  (begin
    (asserts! (not (var-get contract-paused)) (err u999))
    (asserts! (> available-capital u0) ERR_INVALID_AMOUNT)
    (asserts! (>= min-participation MIN_PARTICIPATION_RATE) ERR_INVALID_PARTICIPATION)
    (map-set lenders
      { lender: tx-sender }
      {
        institution-name: institution-name,
        lender-type: lender-type,
        available-capital: available-capital,
        min-participation: min-participation,
        max-exposure: max-exposure,
        preferred-sectors: preferred-sectors,
        kyc-verified: false,
        total-lent: u0,
        portfolio-performance: u100,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Apply for a syndicated loan
(define-public (apply-for-loan (loan-amount uint) (interest-rate uint) (loan-term uint) (purpose (string-ascii 256)) (collateral-value uint) (collateral-type (string-ascii 64)) (repayment-schedule (string-ascii 32)))
  (let (
    (loan-id (+ (var-get loan-counter) u1))
    (current-timestamp (+ stx-liquid-supply u1))
    (borrower-data (unwrap! (map-get? borrowers { borrower: tx-sender }) ERR_BORROWER_NOT_FOUND))
    (funding-deadline (+ current-timestamp u2160)) ;; 30 days
  )
    (asserts! (not (var-get contract-paused)) (err u999))
    (asserts! (get is-active borrower-data) ERR_NOT_AUTHORIZED)
    (asserts! (validate-loan-application loan-amount interest-rate loan-term collateral-value) ERR_INVALID_AMOUNT)
    
    ;; Create loan application
    (map-set loans
      { loan-id: loan-id }
      {
        borrower: tx-sender,
        loan-amount: loan-amount,
        interest-rate: interest-rate,
        loan-term: loan-term,
        purpose: purpose,
        collateral-value: collateral-value,
        collateral-type: collateral-type,
        credit-rating: (get credit-rating borrower-data),
        application-timestamp: current-timestamp,
        funding-deadline: funding-deadline,
        total-funded: u0,
        status: "pending",
        syndicate-lead: none,
        repayment-schedule: repayment-schedule
      }
    )
    
    ;; Update loan counter
    (var-set loan-counter loan-id)
    (ok loan-id)
  )
)

;; Participate in loan syndication
(define-public (participate-in-loan (loan-id uint) (participation-amount uint))
  (let (
    (loan-data (unwrap! (map-get? loans { loan-id: loan-id }) ERR_LOAN_NOT_FOUND))
    (lender-data (unwrap! (map-get? lenders { lender: tx-sender }) ERR_LENDER_NOT_FOUND))
    (current-timestamp (+ stx-liquid-supply u1))
    (participation-rate (if (> (get loan-amount loan-data) u0)
                        (/ (* participation-amount u10000) (get loan-amount loan-data)) u0))
    (expected-return (calculate-expected-return participation-amount (get interest-rate loan-data) (get loan-term loan-data)))
  )
    (asserts! (not (var-get contract-paused)) (err u999))
    (asserts! (is-eq (get status loan-data) "pending") ERR_LOAN_ALREADY_FUNDED)
    (asserts! (get is-active lender-data) ERR_NOT_AUTHORIZED)
    (asserts! (> participation-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (get available-capital lender-data) participation-amount) ERR_INSUFFICIENT_FUNDS)
    (asserts! (>= participation-rate (get min-participation lender-data)) ERR_INVALID_PARTICIPATION)
    (asserts! (< current-timestamp (get funding-deadline loan-data)) ERR_LOAN_NOT_FOUND)
    
    ;; Record participation
    (map-set participations
      { loan-id: loan-id, lender: tx-sender }
      {
        participation-amount: participation-amount,
        participation-rate: participation-rate,
        commitment-timestamp: current-timestamp,
        funding-status: "committed",
        expected-return: expected-return
      }
    )
    
    ;; Update loan funding status
    (let ((new-total-funded (+ (get total-funded loan-data) participation-amount)))
      (map-set loans
        { loan-id: loan-id }
        (merge loan-data {
          total-funded: new-total-funded,
          status: (if (>= new-total-funded (get loan-amount loan-data)) "funded" "pending")
        })
      )
    )
    
    ;; Update lender's available capital
    (map-set lenders
      { lender: tx-sender }
      (merge lender-data {
        available-capital: (- (get available-capital lender-data) participation-amount),
        total-lent: (+ (get total-lent lender-data) participation-amount)
      })
    )
    
    (ok true)
  )
)

;; Process loan payment
(define-public (make-payment (loan-id uint) (payment-amount uint))
  (let (
    (loan-data (unwrap! (map-get? loans { loan-id: loan-id }) ERR_LOAN_NOT_FOUND))
    (payment-id (+ (var-get payment-counter) u1))
    (current-timestamp (+ stx-liquid-supply u1))
    (interest-portion (/ (* payment-amount (get interest-rate loan-data)) u10000))
    (principal-portion (- payment-amount interest-portion))
  )
    (asserts! (not (var-get contract-paused)) (err u999))
    (asserts! (is-eq tx-sender (get borrower loan-data)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status loan-data) "active") ERR_LOAN_NOT_FOUND)
    (asserts! (> payment-amount u0) ERR_INVALID_AMOUNT)
    
    ;; Record payment
    (map-set payments
      { loan-id: loan-id, payment-id: payment-id }
      {
        payment-amount: payment-amount,
        principal-amount: principal-portion,
        interest-amount: interest-portion,
        payment-date: current-timestamp,
        due-date: current-timestamp,
        payment-status: "completed",
        late-fees: u0
      }
    )
    
    ;; Distribute payment to lenders
    (distribute-payment-to-lenders loan-id payment-amount)
    
    ;; Update counters
    (var-set payment-counter payment-id)
    
    (ok true)
  )
)

;; Form lending syndicate
(define-public (form-syndicate (loan-id uint) (syndication-fee uint))
  (let (
    (loan-data (unwrap! (map-get? loans { loan-id: loan-id }) ERR_LOAN_NOT_FOUND))
    (current-timestamp (+ stx-liquid-supply u1))
  )
    (asserts! (not (var-get contract-paused)) (err u999))
    (asserts! (is-eq (get status loan-data) "funded") ERR_LOAN_NOT_FOUND)
    (asserts! (or (is-eq tx-sender (get borrower loan-data)) (is-eq tx-sender CONTRACT_OWNER)) ERR_NOT_AUTHORIZED)
    
    ;; Create syndicate
    (map-set syndicates
      { loan-id: loan-id }
      {
        lead-lender: tx-sender,
        total-lenders: u1, ;; Simplified
        funding-target: (get loan-amount loan-data),
        funded-amount: (get total-funded loan-data),
        syndication-fee: syndication-fee,
        formation-date: current-timestamp,
        closing-date: none
      }
    )
    
    ;; Update loan status to active
    (map-set loans
      { loan-id: loan-id }
      (merge loan-data {
        status: "active",
        syndicate-lead: (some tx-sender)
      })
    )
    
    ;; Update platform statistics
    (var-set total-loans-funded (+ (var-get total-loans-funded) u1))
    (var-set total-volume (+ (var-get total-volume) (get loan-amount loan-data)))
    
    (ok true)
  )
)

;; Emergency pause contract
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Resume contract operations
(define-public (resume-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-borrower-info (borrower principal))
  (map-get? borrowers { borrower: borrower })
)

(define-read-only (get-lender-info (lender principal))
  (map-get? lenders { lender: lender })
)

(define-read-only (get-loan-info (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

(define-read-only (get-participation-info (loan-id uint) (lender principal))
  (map-get? participations { loan-id: loan-id, lender: lender })
)

(define-read-only (get-syndicate-info (loan-id uint))
  (map-get? syndicates { loan-id: loan-id })
)

(define-read-only (get-platform-stats)
  {
    total-loans: (var-get loan-counter),
    loans-funded: (var-get total-loans-funded),
    total-volume: (var-get total-volume),
    platform-fee-rate: (var-get platform-fee-rate),
    contract-paused: (var-get contract-paused)
  }
)

