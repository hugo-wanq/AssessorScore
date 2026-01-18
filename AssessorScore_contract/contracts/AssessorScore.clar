;; title: AssessorScore
;; version: 1.0.0
;; summary: Insurance claim assessor reputation oracle
;; description: Tracks assessment accuracy, dispute rates, and settlement fairness
;;              with oracular baseline comparisons for insurance claim assessors

;; ==================== TRAITS ====================

;; ==================== CONSTANTS ====================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ASSESSOR-NOT-FOUND (err u101))
(define-constant ERR-ASSESSOR-EXISTS (err u102))
(define-constant ERR-INVALID-SCORE (err u103))
(define-constant ERR-ASSESSMENT-NOT-FOUND (err u104))
(define-constant ERR-ASSESSMENT-EXISTS (err u105))
(define-constant ERR-INVALID-STATUS (err u106))
(define-constant ERR-DISPUTE-NOT-FOUND (err u107))
(define-constant ERR-DISPUTE-EXISTS (err u108))
(define-constant ERR-ORACLE-NOT-SET (err u109))
(define-constant ERR-INVALID-AMOUNT (err u110))
(define-constant ERR-ALREADY-RESOLVED (err u111))

;; Score boundaries (0-1000 scale, representing 0.0-100.0%)
(define-constant MAX-SCORE u1000)
(define-constant MIN-SCORE u0)
(define-constant DEFAULT-SCORE u500)

;; Thresholds
(define-constant EXCELLENT-THRESHOLD u850)
(define-constant GOOD-THRESHOLD u700)
(define-constant FAIR-THRESHOLD u500)

;; Assessment statuses
(define-constant STATUS-PENDING u0)
(define-constant STATUS-APPROVED u1)
(define-constant STATUS-DISPUTED u2)
(define-constant STATUS-RESOLVED u3)

;; Dispute outcomes
(define-constant OUTCOME-PENDING u0)
(define-constant OUTCOME-ASSESSOR-FAVOR u1)
(define-constant OUTCOME-CLAIMANT-FAVOR u2)
(define-constant OUTCOME-PARTIAL u3)

;; ==================== DATA VARIABLES ====================

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Oracle principal for baseline comparisons
(define-data-var oracle-principal (optional principal) none)

;; Global baseline metrics (set by oracle)
(define-data-var baseline-accuracy uint u750)
(define-data-var baseline-dispute-rate uint u100)
(define-data-var baseline-fairness uint u750)

;; Counters
(define-data-var assessment-nonce uint u0)
(define-data-var dispute-nonce uint u0)

;; ==================== DATA MAPS ====================

;; Assessor registration and reputation data
(define-map assessors
    principal
    {
        registered-at: uint,
        is-active: bool,
        total-assessments: uint,
        accurate-assessments: uint,
        disputed-assessments: uint,
        resolved-in-favor: uint,
        total-claim-value: uint,
        total-settled-value: uint,
        accuracy-score: uint,
        dispute-rate-score: uint,
        fairness-score: uint,
        composite-score: uint,
        last-updated: uint
    }
)

;; Individual assessments
(define-map assessments
    uint
    {
        assessor: principal,
        claim-id: (string-ascii 64),
        claim-value: uint,
        assessed-value: uint,
        status: uint,
        created-at: uint,
        resolved-at: uint,
        final-value: uint
    }
)

;; Disputes against assessments
(define-map disputes
    uint
    {
        assessment-id: uint,
        disputant: principal,
        reason: (string-ascii 256),
        outcome: uint,
        created-at: uint,
        resolved-at: uint,
        resolution-notes: (string-ascii 256)
    }
)

;; Assessment to dispute mapping
(define-map assessment-disputes
    uint
    uint
)

;; Authorized oracles for data submission
(define-map authorized-oracles
    principal
    bool
)

;; ==================== PRIVATE FUNCTIONS ====================

;; Check if caller is contract owner
(define-private (is-owner)
    (is-eq tx-sender (var-get contract-owner))
)

;; Check if caller is authorized oracle
(define-private (is-oracle)
    (default-to false (map-get? authorized-oracles tx-sender))
)

;; Calculate accuracy score based on assessments
(define-private (calculate-accuracy-score (accurate uint) (total uint))
    (if (is-eq total u0)
        DEFAULT-SCORE
        (/ (* accurate MAX-SCORE) total)
    )
)

;; Calculate dispute rate score (lower dispute rate = higher score)
(define-private (calculate-dispute-rate-score (disputed uint) (total uint))
    (if (is-eq total u0)
        DEFAULT-SCORE
        (- MAX-SCORE (/ (* disputed MAX-SCORE) total))
    )
)

;; Calculate fairness score based on settlement ratios
(define-private (calculate-fairness-score (settled uint) (claimed uint))
    (if (is-eq claimed u0)
        DEFAULT-SCORE
        (let ((ratio (/ (* settled MAX-SCORE) claimed)))
            ;; Fairness is optimal around 70-90% settlement ratio
            ;; Penalize both too low and too high settlements
            (if (< ratio u700)
                ratio
                (if (> ratio u900)
                    (- MAX-SCORE (- ratio u900))
                    MAX-SCORE
                )
            )
        )
    )
)

;; Calculate composite score (weighted average)
(define-private (calculate-composite-score (accuracy uint) (dispute-rate uint) (fairness uint))
    ;; Weights: accuracy 40%, dispute-rate 30%, fairness 30%
    (/ (+ (+ (* accuracy u40) (* dispute-rate u30)) (* fairness u30)) u100)
)

;; Update assessor scores
(define-private (update-assessor-scores (assessor principal))
    (match (map-get? assessors assessor)
        assessor-data
        (let (
            (accuracy (calculate-accuracy-score
                (get accurate-assessments assessor-data)
                (get total-assessments assessor-data)))
            (dispute-rate (calculate-dispute-rate-score
                (get disputed-assessments assessor-data)
                (get total-assessments assessor-data)))
            (fairness (calculate-fairness-score
                (get total-settled-value assessor-data)
                (get total-claim-value assessor-data)))
        )
            (map-set assessors assessor
                (merge assessor-data {
                    accuracy-score: accuracy,
                    dispute-rate-score: dispute-rate,
                    fairness-score: fairness,
                    composite-score: (calculate-composite-score accuracy dispute-rate fairness),
                    last-updated: stacks-block-height
                })
            )
            true
        )
        false
    )
)

;; ==================== PUBLIC FUNCTIONS ====================

;; Register a new assessor
(define-public (register-assessor (assessor principal))
    (begin
        (asserts! (or (is-owner) (is-oracle)) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? assessors assessor)) ERR-ASSESSOR-EXISTS)
        (ok (map-set assessors assessor {
            registered-at: stacks-block-height,
            is-active: true,
            total-assessments: u0,
            accurate-assessments: u0,
            disputed-assessments: u0,
            resolved-in-favor: u0,
            total-claim-value: u0,
            total-settled-value: u0,
            accuracy-score: DEFAULT-SCORE,
            dispute-rate-score: DEFAULT-SCORE,
            fairness-score: DEFAULT-SCORE,
            composite-score: DEFAULT-SCORE,
            last-updated: stacks-block-height
        }))
    )
)

;; Deactivate an assessor
(define-public (deactivate-assessor (assessor principal))
    (begin
        (asserts! (or (is-owner) (is-eq tx-sender assessor)) ERR-NOT-AUTHORIZED)
        (match (map-get? assessors assessor)
            assessor-data
            (ok (map-set assessors assessor (merge assessor-data { is-active: false })))
            ERR-ASSESSOR-NOT-FOUND
        )
    )
)

;; Reactivate an assessor
(define-public (reactivate-assessor (assessor principal))
    (begin
        (asserts! (or (is-owner) (is-eq tx-sender assessor)) ERR-NOT-AUTHORIZED)
        (match (map-get? assessors assessor)
            assessor-data
            (ok (map-set assessors assessor (merge assessor-data { is-active: true })))
            ERR-ASSESSOR-NOT-FOUND
        )
    )
)

;; Record a new assessment
(define-public (record-assessment
    (assessor principal)
    (claim-id (string-ascii 64))
    (claim-value uint)
    (assessed-value uint))
    (let (
        (assessment-id (var-get assessment-nonce))
    )
        (asserts! (or (is-owner) (is-oracle)) ERR-NOT-AUTHORIZED)
        (asserts! (is-some (map-get? assessors assessor)) ERR-ASSESSOR-NOT-FOUND)
        (asserts! (> claim-value u0) ERR-INVALID-AMOUNT)

        ;; Create assessment record
        (map-set assessments assessment-id {
            assessor: assessor,
            claim-id: claim-id,
            claim-value: claim-value,
            assessed-value: assessed-value,
            status: STATUS-PENDING,
            created-at: stacks-block-height,
            resolved-at: u0,
            final-value: u0
        })

        ;; Update assessor stats
        (match (map-get? assessors assessor)
            assessor-data
            (begin
                (map-set assessors assessor
                    (merge assessor-data {
                        total-assessments: (+ (get total-assessments assessor-data) u1),
                        total-claim-value: (+ (get total-claim-value assessor-data) claim-value),
                        last-updated: stacks-block-height
                    })
                )
                (var-set assessment-nonce (+ assessment-id u1))
                (ok assessment-id)
            )
            ERR-ASSESSOR-NOT-FOUND
        )
    )
)

;; Approve and finalize an assessment
(define-public (approve-assessment (assessment-id uint) (final-value uint))
    (begin
        (asserts! (or (is-owner) (is-oracle)) ERR-NOT-AUTHORIZED)
        (match (map-get? assessments assessment-id)
            assessment
            (begin
                (asserts! (is-eq (get status assessment) STATUS-PENDING) ERR-INVALID-STATUS)

                ;; Update assessment
                (map-set assessments assessment-id
                    (merge assessment {
                        status: STATUS-APPROVED,
                        resolved-at: stacks-block-height,
                        final-value: final-value
                    })
                )

                ;; Update assessor stats - check if assessment was accurate
                (match (map-get? assessors (get assessor assessment))
                    assessor-data
                    (let (
                        (assessed (get assessed-value assessment))
                        (variance (if (> assessed final-value)
                            (- assessed final-value)
                            (- final-value assessed)))
                        (variance-pct (/ (* variance u100) final-value))
                        (is-accurate (< variance-pct u10)) ;; Within 10% is accurate
                    )
                        (map-set assessors (get assessor assessment)
                            (merge assessor-data {
                                accurate-assessments: (if is-accurate
                                    (+ (get accurate-assessments assessor-data) u1)
                                    (get accurate-assessments assessor-data)),
                                total-settled-value: (+ (get total-settled-value assessor-data) final-value),
                                last-updated: stacks-block-height
                            })
                        )
                        (update-assessor-scores (get assessor assessment))
                        (ok true)
                    )
                    ERR-ASSESSOR-NOT-FOUND
                )
            )
            ERR-ASSESSMENT-NOT-FOUND
        )
    )
)

;; File a dispute against an assessment
(define-public (file-dispute
    (assessment-id uint)
    (reason (string-ascii 256)))
    (let (
        (dispute-id (var-get dispute-nonce))
    )
        (asserts! (is-none (map-get? assessment-disputes assessment-id)) ERR-DISPUTE-EXISTS)
        (match (map-get? assessments assessment-id)
            assessment
            (begin
                (asserts! (or (is-eq (get status assessment) STATUS-PENDING)
                             (is-eq (get status assessment) STATUS-APPROVED)) ERR-INVALID-STATUS)

                ;; Create dispute
                (map-set disputes dispute-id {
                    assessment-id: assessment-id,
                    disputant: tx-sender,
                    reason: reason,
                    outcome: OUTCOME-PENDING,
                    created-at: stacks-block-height,
                    resolved-at: u0,
                    resolution-notes: ""
                })

                ;; Link dispute to assessment
                (map-set assessment-disputes assessment-id dispute-id)

                ;; Update assessment status
                (map-set assessments assessment-id
                    (merge assessment { status: STATUS-DISPUTED })
                )

                ;; Update assessor dispute count
                (match (map-get? assessors (get assessor assessment))
                    assessor-data
                    (begin
                        (map-set assessors (get assessor assessment)
                            (merge assessor-data {
                                disputed-assessments: (+ (get disputed-assessments assessor-data) u1),
                                last-updated: stacks-block-height
                            })
                        )
                        (update-assessor-scores (get assessor assessment))
                        (var-set dispute-nonce (+ dispute-id u1))
                        (ok dispute-id)
                    )
                    ERR-ASSESSOR-NOT-FOUND
                )
            )
            ERR-ASSESSMENT-NOT-FOUND
        )
    )
)

;; Resolve a dispute
(define-public (resolve-dispute
    (dispute-id uint)
    (outcome uint)
    (final-value uint)
    (resolution-notes (string-ascii 256)))
    (begin
        (asserts! (or (is-owner) (is-oracle)) ERR-NOT-AUTHORIZED)
        (asserts! (and (>= outcome OUTCOME-PENDING) (<= outcome OUTCOME-PARTIAL)) ERR-INVALID-STATUS)

        (match (map-get? disputes dispute-id)
            dispute
            (begin
                (asserts! (is-eq (get outcome dispute) OUTCOME-PENDING) ERR-ALREADY-RESOLVED)

                ;; Update dispute
                (map-set disputes dispute-id
                    (merge dispute {
                        outcome: outcome,
                        resolved-at: stacks-block-height,
                        resolution-notes: resolution-notes
                    })
                )

                ;; Update assessment
                (match (map-get? assessments (get assessment-id dispute))
                    assessment
                    (begin
                        (map-set assessments (get assessment-id dispute)
                            (merge assessment {
                                status: STATUS-RESOLVED,
                                resolved-at: stacks-block-height,
                                final-value: final-value
                            })
                        )

                        ;; Update assessor based on outcome
                        (match (map-get? assessors (get assessor assessment))
                            assessor-data
                            (begin
                                (map-set assessors (get assessor assessment)
                                    (merge assessor-data {
                                        resolved-in-favor: (if (is-eq outcome OUTCOME-ASSESSOR-FAVOR)
                                            (+ (get resolved-in-favor assessor-data) u1)
                                            (get resolved-in-favor assessor-data)),
                                        total-settled-value: (+ (get total-settled-value assessor-data) final-value),
                                        last-updated: stacks-block-height
                                    })
                                )
                                (update-assessor-scores (get assessor assessment))
                                (ok true)
                            )
                            ERR-ASSESSOR-NOT-FOUND
                        )
                    )
                    ERR-ASSESSMENT-NOT-FOUND
                )
            )
            ERR-DISPUTE-NOT-FOUND
        )
    )
)

;; Set oracle baselines
(define-public (set-baselines (accuracy uint) (dispute-rate uint) (fairness uint))
    (begin
        (asserts! (or (is-owner) (is-oracle)) ERR-NOT-AUTHORIZED)
        (asserts! (and (<= accuracy MAX-SCORE) (<= dispute-rate MAX-SCORE) (<= fairness MAX-SCORE)) ERR-INVALID-SCORE)
        (var-set baseline-accuracy accuracy)
        (var-set baseline-dispute-rate dispute-rate)
        (var-set baseline-fairness fairness)
        (ok true)
    )
)

;; Add authorized oracle
(define-public (add-oracle (oracle principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (ok (map-set authorized-oracles oracle true))
    )
)

;; Remove authorized oracle
(define-public (remove-oracle (oracle principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (ok (map-delete authorized-oracles oracle))
    )
)

;; Transfer ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; ==================== READ-ONLY FUNCTIONS ====================

;; Get assessor data
(define-read-only (get-assessor (assessor principal))
    (map-get? assessors assessor)
)

;; Get assessor composite score
(define-read-only (get-assessor-score (assessor principal))
    (match (map-get? assessors assessor)
        assessor-data
        (some (get composite-score assessor-data))
        none
    )
)

;; Get assessor reputation tier
(define-read-only (get-assessor-tier (assessor principal))
    (match (map-get? assessors assessor)
        assessor-data
        (let ((score (get composite-score assessor-data)))
            (if (>= score EXCELLENT-THRESHOLD)
                (some "excellent")
                (if (>= score GOOD-THRESHOLD)
                    (some "good")
                    (if (>= score FAIR-THRESHOLD)
                        (some "fair")
                        (some "poor")
                    )
                )
            )
        )
        none
    )
)

;; Get assessment data
(define-read-only (get-assessment (assessment-id uint))
    (map-get? assessments assessment-id)
)

;; Get dispute data
(define-read-only (get-dispute (dispute-id uint))
    (map-get? disputes dispute-id)
)

;; Get dispute by assessment
(define-read-only (get-dispute-for-assessment (assessment-id uint))
    (match (map-get? assessment-disputes assessment-id)
        dispute-id
        (map-get? disputes dispute-id)
        none
    )
)

;; Get baseline metrics
(define-read-only (get-baselines)
    {
        accuracy: (var-get baseline-accuracy),
        dispute-rate: (var-get baseline-dispute-rate),
        fairness: (var-get baseline-fairness)
    }
)

;; Compare assessor to baseline
(define-read-only (compare-to-baseline (assessor principal))
    (match (map-get? assessors assessor)
        assessor-data
        (some {
            accuracy-vs-baseline: (to-int (get accuracy-score assessor-data)) ,
            accuracy-baseline: (to-int (var-get baseline-accuracy)),
            accuracy-diff: (- (to-int (get accuracy-score assessor-data)) (to-int (var-get baseline-accuracy))),
            dispute-rate-vs-baseline: (to-int (get dispute-rate-score assessor-data)),
            dispute-rate-baseline: (to-int (var-get baseline-dispute-rate)),
            dispute-rate-diff: (- (to-int (get dispute-rate-score assessor-data)) (to-int (var-get baseline-dispute-rate))),
            fairness-vs-baseline: (to-int (get fairness-score assessor-data)),
            fairness-baseline: (to-int (var-get baseline-fairness)),
            fairness-diff: (- (to-int (get fairness-score assessor-data)) (to-int (var-get baseline-fairness))),
            overall-performance: (if (> (get composite-score assessor-data)
                (/ (+ (+ (var-get baseline-accuracy) (var-get baseline-dispute-rate)) (var-get baseline-fairness)) u3))
                "above-average"
                "below-average"
            )
        })
        none
    )
)

;; Check if principal is authorized oracle
(define-read-only (is-authorized-oracle (oracle principal))
    (default-to false (map-get? authorized-oracles oracle))
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Get current assessment nonce
(define-read-only (get-assessment-count)
    (var-get assessment-nonce)
)

;; Get current dispute nonce
(define-read-only (get-dispute-count)
    (var-get dispute-nonce)
)

;; Check if assessor is active
(define-read-only (is-assessor-active (assessor principal))
    (match (map-get? assessors assessor)
        assessor-data
        (get is-active assessor-data)
        false
    )
)
