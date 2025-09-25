;; ThinkDAO Research Curation Contract
;; A comprehensive token-curated research priority system

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant ERR-INSUFFICIENT-STAKE (err u104))
(define-constant ERR-INVALID-PARAMETERS (err u105))
(define-constant ERR-PROPOSAL-CLOSED (err u106))
(define-constant ERR-ALREADY-STAKED (err u107))
(define-constant ERR-INSUFFICIENT-BALANCE (err u108))
(define-constant ERR-INVALID-STATUS (err u109))
(define-constant ERR-DEADLINE-PASSED (err u110))

;; Research proposal statuses
(define-constant STATUS-PROPOSED u1)
(define-constant STATUS-ACTIVE u2)
(define-constant STATUS-FUNDED u3)
(define-constant STATUS-COMPLETED u4)
(define-constant STATUS-CANCELLED u5)

;; Research categories
(define-constant CATEGORY-COMPUTER-SCIENCE u1)
(define-constant CATEGORY-MEDICINE u2)
(define-constant CATEGORY-PHYSICS u3)
(define-constant CATEGORY-SOCIAL-SCIENCE u4)
(define-constant CATEGORY-ENGINEERING u5)
(define-constant CATEGORY-INTERDISCIPLINARY u6)

;; Configuration constants
(define-constant MIN-STAKE-AMOUNT u1000)
(define-constant MIN-FUNDING-THRESHOLD u50000)
(define-constant PROPOSAL-DURATION u2016) ;; ~2 weeks in blocks
(define-constant QUALITY-VOTING-PERIOD u1008) ;; ~1 week in blocks
(define-constant CURATOR-REWARD-PERCENTAGE u10) ;; 10%
(define-constant PLATFORM-FEE-PERCENTAGE u5) ;; 5%

;; Data Variables
(define-data-var next-proposal-id uint u1)
(define-data-var total-research-proposals uint u0)
(define-data-var total-funding-allocated uint u0)
(define-data-var platform-treasury uint u0)
(define-data-var curator-reward-pool uint u0)

;; Data Maps

;; Research proposals with comprehensive metadata
(define-map research-proposals
  uint
  {
    researcher: principal,
    title: (string-ascii 200),
    description: (string-ascii 1000),
    category: uint,
    funding-required: uint,
    total-staked: uint,
    unique-curators: uint,
    quality-score: uint,
    feasibility-score: uint,
    impact-score: uint,
    novelty-score: uint,
    submission-height: uint,
    deadline: uint,
    status: uint,
    funding-allocated: uint,
    milestones-completed: uint,
    total-milestones: uint
  }
)

;; Individual curator stakes on research proposals
(define-map curator-stakes
  { proposal-id: uint, curator: principal }
  {
    stake-amount: uint,
    stake-height: uint,
    confidence-level: uint, ;; 1-100
    expected-impact: uint,
    quality-vote: (optional uint),
    reward-earned: uint,
    slash-amount: uint
  }
)

;; Researcher profiles and track record
(define-map researcher-profiles
  principal
  {
    total-proposals: uint,
    funded-proposals: uint,
    completed-proposals: uint,
    total-funding-received: uint,
    reputation-score: uint,
    success-rate: uint,
    average-quality: uint,
    last-proposal-height: uint
  }
)

;; Curator profiles and performance metrics
(define-map curator-profiles
  principal
  {
    total-stakes: uint,
    successful-predictions: uint,
    failed-predictions: uint,
    total-rewards-earned: uint,
    total-slashed: uint,
    accuracy-score: uint,
    curation-power: uint,
    join-height: uint
  }
)

;; Research milestones and progress tracking
(define-map research-milestones
  { proposal-id: uint, milestone-id: uint }
  {
    description: (string-ascii 500),
    funding-percentage: uint,
    due-date: uint,
    completion-status: bool,
    completion-height: (optional uint),
    deliverable-hash: (optional (buff 32)),
    community-approval: uint
  }
)

;; Quality assessment votes
(define-map quality-votes
  { proposal-id: uint, voter: principal }
  {
    feasibility: uint,
    impact: uint,
    novelty: uint,
    vote-weight: uint,
    vote-height: uint
  }
)

;; Read-only functions

;; Get research proposal details
(define-read-only (get-research-proposal (proposal-id uint))
  (map-get? research-proposals proposal-id)
)

;; Get curator stake information
(define-read-only (get-curator-stake (proposal-id uint) (curator principal))
  (map-get? curator-stakes { proposal-id: proposal-id, curator: curator })
)

;; Get researcher profile
(define-read-only (get-researcher-profile (researcher principal))
  (map-get? researcher-profiles researcher)
)

;; Get curator profile
(define-read-only (get-curator-profile (curator principal))
  (map-get? curator-profiles curator)
)

;; Calculate research priority score
(define-read-only (calculate-priority-score (proposal-id uint))
  (match (map-get? research-proposals proposal-id)
    proposal
    (let
      (
        (base-stake (get total-staked proposal))
        (quality-multiplier (/ (+ (+ (get quality-score proposal) (get impact-score proposal)) (get novelty-score proposal)) u300))
        (time-weight (if (> (get deadline proposal) stacks-block-height)
          (/ (* u100 (- (get deadline proposal) stacks-block-height)) PROPOSAL-DURATION)
          u0
        ))
        (curator-diversity (get unique-curators proposal))
      )
      (/ (* (* base-stake quality-multiplier) (+ u100 time-weight)) (+ u100 curator-diversity))
    )
    u0
  )
)

;; Check if research is eligible for funding
(define-read-only (is-eligible-for-funding (proposal-id uint))
  (match (map-get? research-proposals proposal-id)
    proposal
    (and
      (is-eq (get status proposal) STATUS-ACTIVE)
      (>= (get total-staked proposal) MIN-FUNDING-THRESHOLD)
      (>= stacks-block-height (get deadline proposal))
      (>= (get quality-score proposal) u70)
    )
    false
  )
)

;; Calculate curator reward for successful prediction
(define-read-only (calculate-curator-reward (proposal-id uint) (curator principal))
  (match (map-get? research-proposals proposal-id)
    proposal
    (match (map-get? curator-stakes { proposal-id: proposal-id, curator: curator })
      stake
      (if (is-eq (get status proposal) STATUS-COMPLETED)
        (let
          (
            (stake-percentage (/ (* (get stake-amount stake) u10000) (get total-staked proposal)))
            (reward-pool (/ (* (get funding-allocated proposal) CURATOR-REWARD-PERCENTAGE) u100))
          )
          (/ (* reward-pool stake-percentage) u10000)
        )
        u0
      )
      u0
    )
    u0
  )
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-proposals: (var-get total-research-proposals),
    total-funding: (var-get total-funding-allocated),
    treasury-balance: (var-get platform-treasury),
    reward-pool: (var-get curator-reward-pool),
    next-proposal-id: (var-get next-proposal-id)
  }
)

;; Public functions

;; Submit a new research proposal
(define-public (submit-research-proposal
  (title (string-ascii 200))
  (description (string-ascii 1000))
  (category uint)
  (funding-required uint)
  (total-milestones uint)
)
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (researcher tx-sender)
      (current-height stacks-block-height)
      (deadline (+ current-height PROPOSAL-DURATION))
    )
    (if (and (>= category u1) (<= category u6) (> funding-required u0) (> total-milestones u0))
      (begin
        ;; Create research proposal
        (map-set research-proposals proposal-id
          {
            researcher: researcher,
            title: title,
            description: description,
            category: category,
            funding-required: funding-required,
            total-staked: u0,
            unique-curators: u0,
            quality-score: u0,
            feasibility-score: u0,
            impact-score: u0,
            novelty-score: u0,
            submission-height: current-height,
            deadline: deadline,
            status: STATUS-PROPOSED,
            funding-allocated: u0,
            milestones-completed: u0,
            total-milestones: total-milestones
          }
        )
        
        ;; Update researcher profile
        (let
          (
            (current-profile (default-to
              { total-proposals: u0, funded-proposals: u0, completed-proposals: u0,
                total-funding-received: u0, reputation-score: u50, success-rate: u0,
                average-quality: u0, last-proposal-height: u0 }
              (map-get? researcher-profiles researcher)
            ))
          )
          (map-set researcher-profiles researcher
            (merge current-profile
              {
                total-proposals: (+ (get total-proposals current-profile) u1),
                last-proposal-height: current-height
              }
            )
          )
        )
        
        ;; Update global counters
        (var-set next-proposal-id (+ proposal-id u1))
        (var-set total-research-proposals (+ (var-get total-research-proposals) u1))
        
        (ok proposal-id)
      )
      ERR-INVALID-PARAMETERS
    )
  )
)

;; Stake tokens on a research proposal
(define-public (stake-on-research
  (proposal-id uint)
  (stake-amount uint)
  (confidence-level uint)
  (expected-impact uint)
)
  (let
    (
      (curator tx-sender)
      (stake-key { proposal-id: proposal-id, curator: curator })
    )
    (match (map-get? research-proposals proposal-id)
      proposal
      (if (and
        (>= stake-amount MIN-STAKE-AMOUNT)
        (< stacks-block-height (get deadline proposal))
        (is-eq (get status proposal) STATUS-PROPOSED)
        (>= confidence-level u1)
        (<= confidence-level u100)
        (is-none (map-get? curator-stakes stake-key))
      )
        (begin
          ;; Record curator stake
          (map-set curator-stakes stake-key
            {
              stake-amount: stake-amount,
              stake-height: stacks-block-height,
              confidence-level: confidence-level,
              expected-impact: expected-impact,
              quality-vote: none,
              reward-earned: u0,
              slash-amount: u0
            }
          )
          
          ;; Update proposal totals
          (map-set research-proposals proposal-id
            (merge proposal
              {
                total-staked: (+ (get total-staked proposal) stake-amount),
                unique-curators: (+ (get unique-curators proposal) u1),
                status: STATUS-ACTIVE
              }
            )
          )
          
          ;; Update curator profile
          (let
            (
              (current-profile (default-to
                { total-stakes: u0, successful-predictions: u0, failed-predictions: u0,
                  total-rewards-earned: u0, total-slashed: u0, accuracy-score: u50,
                  curation-power: u1000, join-height: stacks-block-height }
                (map-get? curator-profiles curator)
              ))
            )
            (map-set curator-profiles curator
              (merge current-profile
                {
                  total-stakes: (+ (get total-stakes current-profile) u1),
                  curation-power: (+ (get curation-power current-profile) (/ stake-amount u10))
                }
              )
            )
          )
          
          (ok true)
        )
        ERR-INVALID-PARAMETERS
      )
      ERR-NOT-FOUND
    )
  )
)

;; Vote on research quality
(define-public (vote-on-quality
  (proposal-id uint)
  (feasibility uint)
  (impact uint)
  (novelty uint)
)
  (let
    (
      (voter tx-sender)
      (vote-key { proposal-id: proposal-id, voter: voter })
    )
    (match (map-get? research-proposals proposal-id)
      proposal
      (match (map-get? curator-stakes { proposal-id: proposal-id, curator: voter })
        stake
        (if (and
          (is-eq (get status proposal) STATUS-ACTIVE)
          (< stacks-block-height (+ (get deadline proposal) QUALITY-VOTING-PERIOD))
          (>= feasibility u1) (<= feasibility u100)
          (>= impact u1) (<= impact u100)
          (>= novelty u1) (<= novelty u100)
          (is-none (map-get? quality-votes vote-key))
        )
          (let
            (
              (vote-weight (/ (get stake-amount stake) u1000))
            )
            ;; Record quality vote
            (map-set quality-votes vote-key
              {
                feasibility: feasibility,
                impact: impact,
                novelty: novelty,
                vote-weight: vote-weight,
                vote-height: stacks-block-height
              }
            )
            
            ;; Update proposal quality scores (weighted average)
            (let
              (
                (current-total-weight (+ (get total-staked proposal) vote-weight))
                (new-feasibility (/ (+ (* (get feasibility-score proposal) (get total-staked proposal)) (* feasibility vote-weight)) current-total-weight))
                (new-impact (/ (+ (* (get impact-score proposal) (get total-staked proposal)) (* impact vote-weight)) current-total-weight))
                (new-novelty (/ (+ (* (get novelty-score proposal) (get total-staked proposal)) (* novelty vote-weight)) current-total-weight))
                (new-quality (/ (+ (+ new-feasibility new-impact) new-novelty) u3))
              )
              (map-set research-proposals proposal-id
                (merge proposal
                  {
                    quality-score: new-quality,
                    feasibility-score: new-feasibility,
                    impact-score: new-impact,
                    novelty-score: new-novelty
                  }
                )
              )
            )
            
            (ok true)
          )
          ERR-INVALID-PARAMETERS
        )
        ERR-UNAUTHORIZED
      )
      ERR-NOT-FOUND
    )
  )
)

;; Allocate funding to eligible research
(define-public (allocate-funding (proposal-id uint))
  (match (map-get? research-proposals proposal-id)
    proposal
    (if (is-eligible-for-funding proposal-id)
      (let
        (
          (funding-amount (get funding-required proposal))
          (platform-fee (/ (* funding-amount PLATFORM-FEE-PERCENTAGE) u100))
          (curator-reward (/ (* funding-amount CURATOR-REWARD-PERCENTAGE) u100))
          (net-funding (- funding-amount (+ platform-fee curator-reward)))
        )
        ;; Update proposal status and funding
        (map-set research-proposals proposal-id
          (merge proposal
            {
              status: STATUS-FUNDED,
              funding-allocated: net-funding
            }
          )
        )
        
        ;; Update researcher profile
        (match (map-get? researcher-profiles (get researcher proposal))
          researcher-profile
          (map-set researcher-profiles (get researcher proposal)
            (merge researcher-profile
              {
                funded-proposals: (+ (get funded-proposals researcher-profile) u1),
                total-funding-received: (+ (get total-funding-received researcher-profile) net-funding)
              }
            )
          )
          true
        )
        
        ;; Update platform totals
        (var-set total-funding-allocated (+ (var-get total-funding-allocated) funding-amount))
        (var-set platform-treasury (+ (var-get platform-treasury) platform-fee))
        (var-set curator-reward-pool (+ (var-get curator-reward-pool) curator-reward))
        
        (ok net-funding)
      )
      ERR-INVALID-STATUS
    )
    ERR-NOT-FOUND
  )
)

;; Complete research milestone
(define-public (complete-milestone
  (proposal-id uint)
  (milestone-id uint)
  (deliverable-hash (buff 32))
)
  (let
    (
      (researcher tx-sender)
    )
    (match (map-get? research-proposals proposal-id)
      proposal
      (if (and
        (is-eq (get researcher proposal) researcher)
        (is-eq (get status proposal) STATUS-FUNDED)
      )
        (begin
          ;; Record milestone completion
          (map-set research-milestones { proposal-id: proposal-id, milestone-id: milestone-id }
            {
              description: "Milestone completed",
              funding-percentage: (/ u100 (get total-milestones proposal)),
              due-date: (+ stacks-block-height u1008),
              completion-status: true,
              completion-height: (some stacks-block-height),
              deliverable-hash: (some deliverable-hash),
              community-approval: u0
            }
          )
          
          ;; Update proposal milestone count
          (let
            (
              (new-milestones-completed (+ (get milestones-completed proposal) u1))
              (new-status (if (is-eq new-milestones-completed (get total-milestones proposal)) STATUS-COMPLETED (get status proposal)))
            )
            (map-set research-proposals proposal-id
              (merge proposal
                {
                  milestones-completed: new-milestones-completed,
                  status: new-status
                }
              )
            )
            
            ;; If research completed, update researcher profile
            (if (is-eq new-status STATUS-COMPLETED)
              (match (map-get? researcher-profiles researcher)
                researcher-profile
                (map-set researcher-profiles researcher
                  (merge researcher-profile
                    {
                      completed-proposals: (+ (get completed-proposals researcher-profile) u1)
                    }
                  )
                )
                true
              )
              true
            )
          )
          
          (ok true)
        )
        ERR-UNAUTHORIZED
      )
      ERR-NOT-FOUND
    )
  )
)

;; Distribute rewards to successful curators
(define-public (distribute-curator-rewards (proposal-id uint) (curator principal))
  (let
    (
      (reward-amount (calculate-curator-reward proposal-id curator))
    )
    (if (> reward-amount u0)
      (match (map-get? curator-stakes { proposal-id: proposal-id, curator: curator })
        stake
        (begin
          ;; Update curator stake with reward
          (map-set curator-stakes { proposal-id: proposal-id, curator: curator }
            (merge stake { reward-earned: reward-amount })
          )
          
          ;; Update curator profile
          (match (map-get? curator-profiles curator)
            curator-profile
            (map-set curator-profiles curator
              (merge curator-profile
                {
                  successful-predictions: (+ (get successful-predictions curator-profile) u1),
                  total-rewards-earned: (+ (get total-rewards-earned curator-profile) reward-amount)
                }
              )
            )
            true
          )
          
          (ok reward-amount)
        )
        ERR-NOT-FOUND
      )
      (ok u0)
    )
  )
)

;; title: research-curation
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

