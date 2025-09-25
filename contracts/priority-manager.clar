;; ThinkDAO Priority Manager Contract
;; Advanced priority ranking and curator management system

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-UNAUTHORIZED (err u202))
(define-constant ERR-INVALID-PARAMETERS (err u203))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u204))
(define-constant ERR-CATEGORY-FULL (err u205))
(define-constant ERR-ALREADY-RANKED (err u206))
(define-constant ERR-RANKING-CLOSED (err u207))
(define-constant ERR-CONSENSUS-NOT-REACHED (err u208))
(define-constant ERR-INVALID-VOTE (err u209))

;; Priority ranking tiers
(define-constant TIER-CRITICAL u1)
(define-constant TIER-HIGH u2)
(define-constant TIER-MEDIUM u3)
(define-constant TIER-LOW u4)
(define-constant TIER-DEFERRED u5)

;; Consensus mechanisms
(define-constant CONSENSUS-SIMPLE-MAJORITY u1)
(define-constant CONSENSUS-SUPERMAJORITY u2)
(define-constant CONSENSUS-QUADRATIC u3)
(define-constant CONSENSUS-WEIGHTED-STAKE u4)

;; Category limits and thresholds
(define-constant MAX-PROPOSALS-PER-CATEGORY u50)
(define-constant MIN-CURATOR-REPUTATION u100)
(define-constant RANKING-PERIOD u1008) ;; ~1 week
(define-constant CONSENSUS-THRESHOLD u75) ;; 75%
(define-constant EXPERT-CURATOR-THRESHOLD u500)
(define-constant PRIORITY-DECAY_RATE u95) ;; 5% decay per period

;; Data Variables
(define-data-var current-ranking-period uint u1)
(define-data-var total-active-curators uint u0)
(define-data-var global-priority-pool uint u0)
(define-data-var expert-curator-count uint u0)
(define-data-var ranking-algorithm uint CONSENSUS-WEIGHTED-STAKE)

;; Data Maps

;; Category-based priority rankings
(define-map category-priorities
  { category: uint, period: uint }
  {
    total-proposals: uint,
    critical-count: uint,
    high-count: uint,
    medium-count: uint,
    low-count: uint,
    deferred-count: uint,
    total-stake-weight: uint,
    consensus-reached: bool,
    last-updated: uint
  }
)

;; Individual proposal priority assignments
(define-map proposal-priorities
  { proposal-id: uint, period: uint }
  {
    category: uint,
    assigned-tier: uint,
    priority-score: uint,
    consensus-votes: uint,
    dissent-votes: uint,
    expert-consensus: bool,
    stake-weighted-score: uint,
    time-adjusted-score: uint,
    final-rank: uint
  }
)

;; Curator voting records and reputation
(define-map curator-votes
  { proposal-id: uint, curator: principal, period: uint }
  {
    assigned-tier: uint,
    confidence-score: uint,
    rationale-hash: (optional (buff 32)),
    vote-weight: uint,
    expertise-bonus: uint,
    consistency-score: uint
  }
)

;; Advanced curator reputation system
(define-map curator-reputation
  principal
  {
    overall-score: uint,
    category-expertise: (list 6 uint), ;; expertise per category
    prediction-accuracy: uint,
    consistency-rating: uint,
    influence-factor: uint,
    total-votes-cast: uint,
    successful-predictions: uint,
    expert-status: bool,
    specialization-bonus: uint,
    peer-recognition: uint
  }
)

;; Research category metadata and statistics
(define-map research-categories
  uint
  {
    name: (string-ascii 50),
    active-proposals: uint,
    total-funding-allocated: uint,
    success-rate: uint,
    average-completion-time: uint,
    expert-curators: (list 20 principal),
    priority-multiplier: uint,
    innovation-index: uint,
    market-demand: uint
  }
)

;; Consensus algorithms and their parameters
(define-map consensus-algorithms
  uint
  {
    name: (string-ascii 30),
    description: (string-ascii 200),
    weight-stake: bool,
    weight-reputation: bool,
    weight-expertise: bool,
    quorum-requirement: uint,
    threshold-percentage: uint,
    time-decay-factor: uint
  }
)

;; Priority adjustment history for transparency
(define-map priority-adjustments
  { proposal-id: uint, adjustment-id: uint }
  {
    old-tier: uint,
    new-tier: uint,
    reason-code: uint,
    adjustment-height: uint,
    adjusted-by: principal,
    community-approval: uint,
    impact-assessment: uint
  }
)

;; Read-only functions

;; Get category priority distribution
(define-read-only (get-category-priorities (category uint) (period uint))
  (map-get? category-priorities { category: category, period: period })
)

;; Get proposal priority information
(define-read-only (get-proposal-priority (proposal-id uint) (period uint))
  (map-get? proposal-priorities { proposal-id: proposal-id, period: period })
)

;; Get curator reputation details
(define-read-only (get-curator-reputation (curator principal))
  (map-get? curator-reputation curator)
)

;; Get research category information
(define-read-only (get-research-category (category uint))
  (map-get? research-categories category)
)

;; Calculate dynamic priority score
(define-read-only (calculate-dynamic-priority (proposal-id uint) (base-stake uint) (quality-score uint))
  (let
    (
      (current-period (var-get current-ranking-period))
      (time-factor (/ (* u100 (- current-period u1)) RANKING-PERIOD))
      (quality-multiplier (/ quality-score u100))
      (stake-factor (+ u100 (/ base-stake u1000)))
      (decay-factor (/ (* PRIORITY-DECAY_RATE (- current-period u1)) u100))
    )
    (/ (* (* (* base-stake quality-multiplier) stake-factor) decay-factor) u10000)
  )
)

;; Check if curator is qualified for expert status
(define-read-only (is-expert-curator (curator principal))
  (match (map-get? curator-reputation curator)
    reputation
    (and
      (>= (get overall-score reputation) EXPERT-CURATOR-THRESHOLD)
      (>= (get prediction-accuracy reputation) u80)
      (>= (get total-votes-cast reputation) u20)
    )
    false
  )
)

;; Calculate consensus strength for a proposal
(define-read-only (calculate-consensus-strength (proposal-id uint) (period uint))
  (match (map-get? proposal-priorities { proposal-id: proposal-id, period: period })
    priority
    (let
      (
        (total-votes (+ (get consensus-votes priority) (get dissent-votes priority)))
        (consensus-ratio (if (> total-votes u0) (/ (* (get consensus-votes priority) u100) total-votes) u0))
        (expert-weight (if (get expert-consensus priority) u150 u100))
        (stake-weight (/ (get stake-weighted-score priority) u100))
      )
      (/ (* (* consensus-ratio expert-weight) stake-weight) u10000)
    )
    u0
  )
)

;; Get top priority proposals in category
(define-read-only (get-top-priorities (category uint) (limit uint))
  ;; This would typically require iteration over proposals
  ;; For now, returning the category stats
  (map-get? category-priorities { category: category, period: (var-get current-ranking-period) })
)

;; Get platform-wide priority statistics
(define-read-only (get-priority-stats)
  {
    current-period: (var-get current-ranking-period),
    active-curators: (var-get total-active-curators),
    expert-curators: (var-get expert-curator-count),
    priority-pool: (var-get global-priority-pool),
    consensus-algorithm: (var-get ranking-algorithm)
  }
)

;; Public functions

;; Initialize category with metadata
(define-public (initialize-category
  (category uint)
  (name (string-ascii 50))
  (priority-multiplier uint)
  (innovation-index uint)
)
  (if (is-eq tx-sender CONTRACT-OWNER)
    (begin
      (map-set research-categories category
        {
          name: name,
          active-proposals: u0,
          total-funding-allocated: u0,
          success-rate: u0,
          average-completion-time: u0,
          expert-curators: (list),
          priority-multiplier: priority-multiplier,
          innovation-index: innovation-index,
          market-demand: u50
        }
      )
      (ok true)
    )
    ERR-OWNER-ONLY
  )
)

;; Register as curator with specialization
(define-public (register-curator (specializations (list 3 uint)))
  (let
    (
      (curator tx-sender)
      (current-height stacks-block-height)
    )
    (if (is-none (map-get? curator-reputation curator))
      (begin
        (map-set curator-reputation curator
          {
            overall-score: u100,
            category-expertise: (list u0 u0 u0 u0 u0 u0),
            prediction-accuracy: u50,
            consistency-rating: u50,
            influence-factor: u100,
            total-votes-cast: u0,
            successful-predictions: u0,
            expert-status: false,
            specialization-bonus: u0,
            peer-recognition: u0
          }
        )
        (var-set total-active-curators (+ (var-get total-active-curators) u1))
        (ok true)
      )
      ERR-ALREADY-RANKED
    )
  )
)

;; Submit priority ranking for proposal
(define-public (rank-proposal
  (proposal-id uint)
  (category uint)
  (assigned-tier uint)
  (confidence-score uint)
  (rationale-hash (optional (buff 32)))
)
  (let
    (
      (curator tx-sender)
      (current-period (var-get current-ranking-period))
      (vote-key { proposal-id: proposal-id, curator: curator, period: current-period })
    )
    (match (map-get? curator-reputation curator)
      curator-rep
      (if (and
        (>= (get overall-score curator-rep) MIN-CURATOR-REPUTATION)
        (>= assigned-tier u1)
        (<= assigned-tier u5)
        (>= confidence-score u1)
        (<= confidence-score u100)
        (is-none (map-get? curator-votes vote-key))
      )
        (let
          (
            (vote-weight (calculate-vote-weight curator category))
            (expertise-bonus (get-category-expertise curator category))
          )
          ;; Record curator vote
          (map-set curator-votes vote-key
            {
              assigned-tier: assigned-tier,
              confidence-score: confidence-score,
              rationale-hash: rationale-hash,
              vote-weight: vote-weight,
              expertise-bonus: expertise-bonus,
              consistency-score: (get consistency-rating curator-rep)
            }
          )
          
          ;; Update proposal priority aggregation
          (update-proposal-priority proposal-id category assigned-tier vote-weight current-period)
          
          ;; Update curator stats
          (map-set curator-reputation curator
            (merge curator-rep
              {
                total-votes-cast: (+ (get total-votes-cast curator-rep) u1)
              }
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

;; Finalize priority rankings for the period
(define-public (finalize-period-rankings)
  (if (is-eq tx-sender CONTRACT-OWNER)
    (let
      (
        (current-period (var-get current-ranking-period))
        (next-period (+ current-period u1))
      )
      ;; Process category consensus for each category
      (begin
        (process-category-consensus u1 current-period)
        (process-category-consensus u2 current-period)
        (process-category-consensus u3 current-period)
        (process-category-consensus u4 current-period)
        (process-category-consensus u5 current-period)
        (process-category-consensus u6 current-period)
        
        ;; Advance to next period
        (var-set current-ranking-period next-period)
        
        (ok next-period)
      )
    )
    ERR-OWNER-ONLY
  )
)

;; Adjust proposal priority based on new information
(define-public (adjust-priority
  (proposal-id uint)
  (new-tier uint)
  (reason-code uint)
  (impact-assessment uint)
)
  (let
    (
      (adjuster tx-sender)
      (current-period (var-get current-ranking-period))
    )
    (match (map-get? curator-reputation adjuster)
      curator-rep
      (if (get expert-status curator-rep)
        (match (map-get? proposal-priorities { proposal-id: proposal-id, period: current-period })
          current-priority
          (let
            (
              (adjustment-id (+ (get total-votes-cast curator-rep) u1))
              (old-tier (get assigned-tier current-priority))
            )
            ;; Record priority adjustment
            (map-set priority-adjustments { proposal-id: proposal-id, adjustment-id: adjustment-id }
              {
                old-tier: old-tier,
                new-tier: new-tier,
                reason-code: reason-code,
                adjustment-height: stacks-block-height,
                adjusted-by: adjuster,
                community-approval: u0,
                impact-assessment: impact-assessment
              }
            )
            
            ;; Update proposal priority
            (map-set proposal-priorities { proposal-id: proposal-id, period: current-period }
              (merge current-priority { assigned-tier: new-tier })
            )
            
            (ok true)
          )
          ERR-NOT-FOUND
        )
        ERR-INSUFFICIENT-REPUTATION
      )
      ERR-NOT-FOUND
    )
  )
)

;; Promote curator to expert status
(define-public (promote-to-expert (curator principal))
  (if (is-eq tx-sender CONTRACT-OWNER)
    (match (map-get? curator-reputation curator)
      curator-rep
      (if (is-expert-curator curator)
        (begin
          (map-set curator-reputation curator
            (merge curator-rep
              {
                expert-status: true,
                influence-factor: (+ (get influence-factor curator-rep) u50)
              }
            )
          )
          (var-set expert-curator-count (+ (var-get expert-curator-count) u1))
          (ok true)
        )
        ERR-INSUFFICIENT-REPUTATION
      )
      ERR-NOT-FOUND
    )
    ERR-OWNER-ONLY
  )
)

;; Update consensus algorithm parameters
(define-public (update-consensus-algorithm (algorithm-id uint))
  (if (is-eq tx-sender CONTRACT-OWNER)
    (begin
      (var-set ranking-algorithm algorithm-id)
      (ok true)
    )
    ERR-OWNER-ONLY
  )
)

;; Private helper functions

;; Calculate vote weight based on curator reputation and expertise
(define-private (calculate-vote-weight (curator principal) (category uint))
  (match (map-get? curator-reputation curator)
    curator-rep
    (let
      (
        (base-weight (get influence-factor curator-rep))
        (expertise-multiplier (+ u100 (get-category-expertise curator category)))
        (consistency-bonus (/ (get consistency-rating curator-rep) u10))
      )
      (/ (* (* base-weight expertise-multiplier) (+ u100 consistency-bonus)) u10000)
    )
    u100
  )
)

;; Get category-specific expertise level
(define-private (get-category-expertise (curator principal) (category uint))
  (match (map-get? curator-reputation curator)
    curator-rep
    (if (<= category u6)
      ;; In a real implementation, would index into the expertise list
      (/ (get overall-score curator-rep) u10)
      u0
    )
    u0
  )
)

;; Update proposal priority aggregation
(define-private (update-proposal-priority (proposal-id uint) (category uint) (assigned-tier uint) (vote-weight uint) (period uint))
  (let
    (
      (priority-key { proposal-id: proposal-id, period: period })
      (current-priority (default-to
        {
          category: category,
          assigned-tier: u0,
          priority-score: u0,
          consensus-votes: u0,
          dissent-votes: u0,
          expert-consensus: false,
          stake-weighted-score: u0,
          time-adjusted-score: u0,
          final-rank: u0
        }
        (map-get? proposal-priorities priority-key)
      ))
    )
    (map-set proposal-priorities priority-key
      (merge current-priority
        {
          category: category,
          assigned-tier: assigned-tier,
          consensus-votes: (+ (get consensus-votes current-priority) u1),
          stake-weighted-score: (+ (get stake-weighted-score current-priority) vote-weight)
        }
      )
    )
  )
)

;; Process consensus for a category
(define-private (process-category-consensus (category uint) (period uint))
  (let
    (
      (category-key { category: category, period: period })
      (current-stats (default-to
        {
          total-proposals: u0,
          critical-count: u0,
          high-count: u0,
          medium-count: u0,
          low-count: u0,
          deferred-count: u0,
          total-stake-weight: u0,
          consensus-reached: false,
          last-updated: stacks-block-height
        }
        (map-get? category-priorities category-key)
      ))
    )
    (map-set category-priorities category-key
      (merge current-stats
        {
          consensus-reached: true,
          last-updated: stacks-block-height
        }
      )
    )
  )
)

;; title: priority-manager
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

