;; title: savings-group
;; version:
;; summary:
;; description:
;; Community Savings Group Smart Contract
;; A decentralized cooperative savings and loan system for community thrift societies

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_GROUP_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_MEMBER (err u102))
(define-constant ERR_GROUP_FULL (err u103))
(define-constant ERR_NOT_MEMBER (err u104))
(define-constant ERR_INVALID_AMOUNT (err u105))
(define-constant ERR_INSUFFICIENT_FUNDS (err u106))
(define-constant ERR_LOAN_NOT_FOUND (err u107))
(define-constant ERR_LOAN_ALREADY_APPROVED (err u108))
(define-constant ERR_ALREADY_VOTED (err u109))
(define-constant ERR_PAYOUT_NOT_AVAILABLE (err u110))
(define-constant ERR_ALREADY_CLAIMED (err u111))
(define-constant ERR_CYCLE_NOT_COMPLETE (err u112))
(define-constant ERR_INVALID_PARAMETERS (err u113))
(define-constant ERR_LOAN_NOT_APPROVED (err u114))
(define-constant ERR_REPAYMENT_FAILED (err u115))

(define-constant MIN_CONTRIBUTION u100000)
(define-constant MAX_MEMBERS u50)
(define-constant MIN_CYCLE_DURATION u10)
(define-constant LOAN_INTEREST_RATE u5)
(define-constant REPUTATION_BOOST u10)
(define-constant REPUTATION_PENALTY u20)
(define-constant MAX_LOAN_PERCENTAGE u70)

;; Data Variables
(define-data-var group-nonce uint u0)
(define-data-var loan-nonce uint u0)

;; Data Maps

;; Group storage with all group parameters
(define-map groups
  { group-id: uint }
  {
    creator: principal,
    name: (string-ascii 50),
    contribution-amount: uint,
    cycle-duration: uint,
    max-members: uint,
    current-members: uint,
    treasury-balance: uint,
    current-cycle: uint,
    cycle-start-block: uint,
    active: bool,
    total-contributions: uint
  }
)

;; Member information per group
(define-map group-members
  { group-id: uint, member: principal }
  {
    joined-at: uint,
    total-contributed: uint,
    missed-contributions: uint,
    reputation-score: uint,
    last-contribution-cycle: uint,
    is-active: bool,
    payout-turn: uint
  }
)

;; Contribution tracking
(define-map contributions
  { group-id: uint, member: principal, cycle: uint }
  {
    amount: uint,
    timestamp: uint,
    contributed: bool
  }
)

;; Loan requests
(define-map loans
  { loan-id: uint }
  {
    group-id: uint,
    borrower: principal,
    amount: uint,
    interest: uint,
    repayment-period: uint,
    requested-at: uint,
    approved: bool,
    repaid: bool,
    votes-for: uint,
    votes-against: uint,
    total-repaid: uint
  }
)

;; Loan votes tracking
(define-map loan-votes
  { loan-id: uint, voter: principal }
  { voted: bool, vote-for: bool }
)

;; Payout claims tracking
(define-map payout-claims
  { group-id: uint, cycle: uint, member: principal }
  { claimed: bool, amount: uint }
)

;; Member list per group (for iteration)
(define-map member-list
  { group-id: uint, index: uint }
  { member: principal }
)

;; Read-only functions

(define-read-only (get-group (group-id uint))
  (map-get? groups { group-id: group-id })
)

(define-read-only (get-member-info (group-id uint) (member principal))
  (map-get? group-members { group-id: group-id, member: member })
)

(define-read-only (get-contribution (group-id uint) (member principal) (cycle uint))
  (map-get? contributions { group-id: group-id, member: member, cycle: cycle })
)

(define-read-only (get-loan (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

(define-read-only (get-loan-vote (loan-id uint) (voter principal))
  (map-get? loan-votes { loan-id: loan-id, voter: voter })
)

(define-read-only (get-payout-claim (group-id uint) (cycle uint) (member principal))
  (map-get? payout-claims { group-id: group-id, cycle: cycle, member: member })
)

(define-read-only (is-member (group-id uint) (member principal))
  (match (get-member-info group-id member)
    member-data (get is-active member-data)
    false
  )
)

(define-read-only (calculate-loan-interest (amount uint))
  (/ (* amount LOAN_INTEREST_RATE) u100)
)

(define-read-only (get-current-cycle (group-id uint))
  (match (get-group group-id)
    group-data (ok (get current-cycle group-data))
    ERR_GROUP_NOT_FOUND
  )
)

(define-read-only (get-member-reputation (group-id uint) (member principal))
  (match (get-member-info group-id member)
    member-data (ok (get reputation-score member-data))
    ERR_NOT_MEMBER
  )
)

;; Public functions

;; Create a new savings group
(define-public (create-group (contribution-amount uint) (cycle-duration uint) (max-members uint) (name (string-ascii 50)))
  (let
    (
      (new-group-id (+ (var-get group-nonce) u1))
    )
    (asserts! (>= contribution-amount MIN_CONTRIBUTION) ERR_INVALID_PARAMETERS)
    (asserts! (>= cycle-duration MIN_CYCLE_DURATION) ERR_INVALID_PARAMETERS)
    (asserts! (and (> max-members u1) (<= max-members MAX_MEMBERS)) ERR_INVALID_PARAMETERS)
    
    (map-set groups
      { group-id: new-group-id }
      {
        creator: tx-sender,
        name: name,
        contribution-amount: contribution-amount,
        cycle-duration: cycle-duration,
        max-members: max-members,
        current-members: u1,
        treasury-balance: u0,
        current-cycle: u1,
        cycle-start-block: burn-block-height,
        active: true,
        total-contributions: u0
      }
    )
    
    (map-set group-members
      { group-id: new-group-id, member: tx-sender }
      {
        joined-at: burn-block-height,
        total-contributed: u0,
        missed-contributions: u0,
        reputation-score: u100,
        last-contribution-cycle: u0,
        is-active: true,
        payout-turn: u1
      }
    )
    
    (map-set member-list
      { group-id: new-group-id, index: u0 }
      { member: tx-sender }
    )
    
    (var-set group-nonce new-group-id)
    (ok new-group-id)
  )
)

;; Join an existing group
(define-public (join-group (group-id uint))
  (let
    (
      (group (unwrap! (get-group group-id) ERR_GROUP_NOT_FOUND))
      (current-members (get current-members group))
    )
    (asserts! (get active group) ERR_NOT_AUTHORIZED)
    (asserts! (< current-members (get max-members group)) ERR_GROUP_FULL)
    (asserts! (is-none (get-member-info group-id tx-sender)) ERR_ALREADY_MEMBER)
    
    (map-set group-members
      { group-id: group-id, member: tx-sender }
      {
        joined-at: burn-block-height,
        total-contributed: u0,
        missed-contributions: u0,
        reputation-score: u100,
        last-contribution-cycle: u0,
        is-active: true,
        payout-turn: (+ current-members u1)
      }
    )
    
    (map-set member-list
      { group-id: group-id, index: current-members }
      { member: tx-sender }
    )
    
    (map-set groups
      { group-id: group-id }
      (merge group { current-members: (+ current-members u1) })
    )
    
    (ok true)
  )
)

;; Make a contribution to the group
(define-public (contribute (group-id uint) (amount uint))
  (let
    (
      (group (unwrap! (get-group group-id) ERR_GROUP_NOT_FOUND))
      (member-data (unwrap! (get-member-info group-id tx-sender) ERR_NOT_MEMBER))
      (current-cycle (get current-cycle group))
      (required-amount (get contribution-amount group))
    )
    (asserts! (get active group) ERR_NOT_AUTHORIZED)
    (asserts! (get is-active member-data) ERR_NOT_MEMBER)
    (asserts! (>= amount required-amount) ERR_INVALID_AMOUNT)
    
    ;; Check if already contributed this cycle
    (asserts! (is-none (get-contribution group-id tx-sender current-cycle)) ERR_ALREADY_MEMBER)
    
    ;; Transfer funds to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Record contribution
    (map-set contributions
      { group-id: group-id, member: tx-sender, cycle: current-cycle }
      {
        amount: amount,
        timestamp: burn-block-height,
        contributed: true
      }
    )
    
    ;; Update member data
    (map-set group-members
      { group-id: group-id, member: tx-sender }
      (merge member-data {
        total-contributed: (+ (get total-contributed member-data) amount),
        last-contribution-cycle: current-cycle,
        reputation-score: (+ (get reputation-score member-data) REPUTATION_BOOST)
      })
    )
    
    ;; Update group treasury
    (map-set groups
      { group-id: group-id }
      (merge group {
        treasury-balance: (+ (get treasury-balance group) amount),
        total-contributions: (+ (get total-contributions group) amount)
      })
    )
    
    (ok true)
  )
)

;; Advance to next cycle
(define-public (advance-cycle (group-id uint))
  (let
    (
      (group (unwrap! (get-group group-id) ERR_GROUP_NOT_FOUND))
      (cycle-end-block (+ (get cycle-start-block group) (get cycle-duration group)))
    )
    (asserts! (>= burn-block-height cycle-end-block) ERR_CYCLE_NOT_COMPLETE)
    (asserts! (get active group) ERR_NOT_AUTHORIZED)
    
    (map-set groups
      { group-id: group-id }
      (merge group {
        current-cycle: (+ (get current-cycle group) u1),
        cycle-start-block: burn-block-height
      })
    )
    
    (ok true)
  )
)

;; Claim payout for the current cycle
(define-public (claim-payout (group-id uint))
  (let
    (
      (group (unwrap! (get-group group-id) ERR_GROUP_NOT_FOUND))
      (member-data (unwrap! (get-member-info group-id tx-sender) ERR_NOT_MEMBER))
      (current-cycle (get current-cycle group))
      (payout-turn (get payout-turn member-data))
      (treasury (get treasury-balance group))
      (payout-amount (/ treasury (get current-members group)))
    )
    (asserts! (get is-active member-data) ERR_NOT_MEMBER)
    (asserts! (is-eq (mod current-cycle (get current-members group)) (- payout-turn u1)) ERR_PAYOUT_NOT_AVAILABLE)
    (asserts! (is-none (get-payout-claim group-id current-cycle tx-sender)) ERR_ALREADY_CLAIMED)
    (asserts! (> treasury u0) ERR_INSUFFICIENT_FUNDS)
    
    ;; Record payout claim
    (map-set payout-claims
      { group-id: group-id, cycle: current-cycle, member: tx-sender }
      { claimed: true, amount: payout-amount }
    )
    
    ;; Update treasury
    (map-set groups
      { group-id: group-id }
      (merge group { treasury-balance: (- treasury payout-amount) })
    )
    
    ;; Transfer funds
    (try! (as-contract (stx-transfer? payout-amount tx-sender tx-sender)))
    
    (ok payout-amount)
  )
)

;; Request a loan from the group treasury
(define-public (request-loan (group-id uint) (amount uint) (repayment-period uint))
  (let
    (
      (group (unwrap! (get-group group-id) ERR_GROUP_NOT_FOUND))
      (member-data (unwrap! (get-member-info group-id tx-sender) ERR_NOT_MEMBER))
      (new-loan-id (+ (var-get loan-nonce) u1))
      (max-loan-amount (/ (* (get treasury-balance group) MAX_LOAN_PERCENTAGE) u100))
      (interest (calculate-loan-interest amount))
    )
    (asserts! (get is-active member-data) ERR_NOT_MEMBER)
    (asserts! (<= amount max-loan-amount) ERR_INVALID_AMOUNT)
    (asserts! (> repayment-period u0) ERR_INVALID_PARAMETERS)
    (asserts! (>= (get reputation-score member-data) u50) ERR_NOT_AUTHORIZED)
    
    (map-set loans
      { loan-id: new-loan-id }
      {
        group-id: group-id,
        borrower: tx-sender,
        amount: amount,
        interest: interest,
        repayment-period: repayment-period,
        requested-at: burn-block-height,
        approved: false,
        repaid: false,
        votes-for: u0,
        votes-against: u0,
        total-repaid: u0
      }
    )
    
    (var-set loan-nonce new-loan-id)
    (ok new-loan-id)
  )
)

;; Vote on a loan request
(define-public (vote-on-loan (loan-id uint) (vote-for bool))
  (let
    (
      (loan (unwrap! (get-loan loan-id) ERR_LOAN_NOT_FOUND))
      (group-id (get group-id loan))
      (member-data (unwrap! (get-member-info group-id tx-sender) ERR_NOT_MEMBER))
    )
    (asserts! (not (get approved loan)) ERR_LOAN_ALREADY_APPROVED)
    (asserts! (get is-active member-data) ERR_NOT_MEMBER)
    (asserts! (is-none (get-loan-vote loan-id tx-sender)) ERR_ALREADY_VOTED)
    
    (map-set loan-votes
      { loan-id: loan-id, voter: tx-sender }
      { voted: true, vote-for: vote-for }
    )
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan {
        votes-for: (if vote-for (+ (get votes-for loan) u1) (get votes-for loan)),
        votes-against: (if vote-for (get votes-against loan) (+ (get votes-against loan) u1))
      })
    )
    
    (ok true)
  )
)

;; Finalize loan approval after voting
(define-public (finalize-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (get-loan loan-id) ERR_LOAN_NOT_FOUND))
      (group-id (get group-id loan))
      (group (unwrap! (get-group group-id) ERR_GROUP_NOT_FOUND))
      (total-votes (+ (get votes-for loan) (get votes-against loan)))
      (required-votes (/ (get current-members group) u2))
    )
    (asserts! (not (get approved loan)) ERR_LOAN_ALREADY_APPROVED)
    (asserts! (>= total-votes required-votes) ERR_NOT_AUTHORIZED)
    (asserts! (> (get votes-for loan) (get votes-against loan)) ERR_NOT_AUTHORIZED)
    (asserts! (>= (get treasury-balance group) (get amount loan)) ERR_INSUFFICIENT_FUNDS)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan { approved: true })
    )
    
    ;; Update treasury
    (map-set groups
      { group-id: group-id }
      (merge group { treasury-balance: (- (get treasury-balance group) (get amount loan)) })
    )
    
    ;; Transfer loan to borrower
    (try! (as-contract (stx-transfer? (get amount loan) tx-sender (get borrower loan))))
    
    (ok true)
  )
)

;; Repay a loan
(define-public (repay-loan (loan-id uint) (amount uint))
  (let
    (
      (loan (unwrap! (get-loan loan-id) ERR_LOAN_NOT_FOUND))
      (group-id (get group-id loan))
      (group (unwrap! (get-group group-id) ERR_GROUP_NOT_FOUND))
      (total-due (+ (get amount loan) (get interest loan)))
      (remaining-due (- total-due (get total-repaid loan)))
    )
    (asserts! (is-eq tx-sender (get borrower loan)) ERR_NOT_AUTHORIZED)
    (asserts! (get approved loan) ERR_LOAN_NOT_APPROVED)
    (asserts! (not (get repaid loan)) ERR_ALREADY_CLAIMED)
    (asserts! (<= amount remaining-due) ERR_INVALID_AMOUNT)
    
    ;; Transfer repayment to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (let
      (
        (new-total-repaid (+ (get total-repaid loan) amount))
        (fully-repaid (>= new-total-repaid total-due))
      )
      (map-set loans
        { loan-id: loan-id }
        (merge loan {
          total-repaid: new-total-repaid,
          repaid: fully-repaid
        })
      )
      
      ;; Update treasury
      (map-set groups
        { group-id: group-id }
        (merge group { treasury-balance: (+ (get treasury-balance group) amount) })
      )
      
      (ok fully-repaid)
    )
  )
)

;; Mark missed contribution and apply penalty
(define-public (mark-missed-contribution (group-id uint) (member principal))
  (let
    (
      (group (unwrap! (get-group group-id) ERR_GROUP_NOT_FOUND))
      (member-data (unwrap! (get-member-info group-id member) ERR_NOT_MEMBER))
      (current-cycle (get current-cycle group))
    )
    (asserts! (is-eq tx-sender (get creator group)) ERR_NOT_AUTHORIZED)
    (asserts! (is-none (get-contribution group-id member current-cycle)) ERR_ALREADY_MEMBER)
    
    (map-set group-members
      { group-id: group-id, member: member }
      (merge member-data {
        missed-contributions: (+ (get missed-contributions member-data) u1),
        reputation-score: (if (> (get reputation-score member-data) REPUTATION_PENALTY)
                             (- (get reputation-score member-data) REPUTATION_PENALTY)
                             u0)
      })
    )
    
    (ok true)
  )
)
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

