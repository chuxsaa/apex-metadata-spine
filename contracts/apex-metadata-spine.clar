;; apex-metadata-spine
;; Advanced decentralized framework for digital entity management and collaborative ecosystems
;; Built with Clarity for maximum security and transparent operations

(define-constant SYSTEM-OVERSEER tx-sender)
(define-constant FAULT-UNAUTHORIZED-OPERATION (err u306))
(define-constant FAULT-ADMIN-CLEARANCE-REQUIRED (err u307))
(define-constant FAULT-DUPLICATE-ENTRY (err u302))
(define-constant FAULT-FORMAT-VIOLATION (err u303))
(define-constant FAULT-OPERATION-BLOCKED (err u308))
(define-constant FAULT-ENTITY-MISSING (err u301))
(define-constant FAULT-BOUNDARY-EXCEEDED (err u304))
(define-constant FAULT-AUTHENTICATION-FAILED (err u305))

(define-data-var quantum-entity-sequence uint u0)
(define-data-var exhibition-sequence uint u0)

(define-map entity-repository
    {entity-ref: uint}
    {
        designation: (string-ascii 64),
        architect: (string-ascii 32),
        custodian: principal,
        span-duration: uint,
        genesis-height: uint,
        classification: (string-ascii 32),
        descriptors: (list 8 (string-ascii 24))
    }
)

(define-map authorization-matrix
    {entity-ref: uint, operator: principal}
    {validated: bool}
)

(define-map realm-collections
    {steward: principal, collection-ref: uint}
    {
        identifier: (string-ascii 64),
        summary: (string-ascii 128),
        birth-height: uint,
        revision-height: uint,
        element-tally: uint,
        visibility-flag: bool
    }
)

(define-map steward-sequence-tracker
    {steward: principal}
    {latest-collection-ref: uint}
)

(define-map collection-elements
    {steward: principal, collection-ref: uint, entity-ref: uint}
    {
        integration-height: uint,
        sequence-position: uint
    }
)

(define-map grant-chronicles
    {entity-ref: uint, issuer: principal, recipient: principal}
    {
        approval-height: uint,
        withdrawal-height: uint,
        status-active: bool
    }
)

(define-map evaluation-records
    {entity-ref: uint, evaluator: principal}
    {
        score-value: uint,
        commentary: (optional (string-ascii 256)),
        update-height: uint,
        initial-height: uint
    }
)

(define-map evaluation-aggregates
    {entity-ref: uint}
    {
        review-quantity: uint,
        recent-evaluation-height: uint
    }
)

(define-map exhibition-registry
    {exhibition-ref: uint}
    {
        title: (string-ascii 64),
        description: (string-ascii 256),
        founder: principal,
        concept: (string-ascii 32),
        creation-height: uint,
        modification-height: uint,
        content-quantity: uint,
        open-participation: bool
    }
)

(define-map exhibition-members
    {exhibition-ref: uint, member: principal}
    {
        participation-status: bool,
        join-height: uint,
        founder-status: bool
    }
)

(define-map exhibition-contents
    {exhibition-ref: uint, entity-ref: uint}
    {
        submitter: principal,
        addition-height: uint
    }
)

(define-private (verify-entity-presence (entity-ref uint))
    (is-some (map-get? entity-repository {entity-ref: entity-ref}))
)

(define-private (confirm-entity-custody (entity-ref uint) (operator principal))
    (match (map-get? entity-repository {entity-ref: entity-ref})
        entity-info (is-eq (get custodian entity-info) operator)
        false
    )
)

(define-private (extract-entity-span (entity-ref uint))
    (default-to u0 
        (get span-duration 
            (map-get? entity-repository {entity-ref: entity-ref})
        )
    )
)

(define-private (validate-descriptor-format (descriptor (string-ascii 24)))
    (and 
        (> (len descriptor) u0)
        (< (len descriptor) u25)
    )
)

(define-private (validate-descriptor-collection (descriptors (list 8 (string-ascii 24))))
    (and
        (> (len descriptors) u0)
        (<= (len descriptors) u8)
        (is-eq (len (filter validate-descriptor-format descriptors)) (len descriptors))
    )
)

(define-private (retrieve-latest-collection-ref (steward principal))
    (get latest-collection-ref (default-to {latest-collection-ref: u0} 
        (map-get? steward-sequence-tracker {steward: steward})))
)

(define-private (format-entity-reference (entity-ref uint))
    {entity-ref: entity-ref}
)

(define-private (integrate-exhibition-content (entity-info {entity-ref: uint}))
    (let
        ((entity-ref (get entity-ref entity-info)))
        (and 
            (verify-entity-presence entity-ref)
            (map-insert exhibition-contents
                {exhibition-ref: (var-get exhibition-sequence), entity-ref: entity-ref}
                {
                    submitter: tx-sender,
                    addition-height: block-height
                }
            )
        )
    )
)

(define-public (establish-quantum-entity 
        (designation (string-ascii 64))
        (architect (string-ascii 32))
        (span-duration uint)
        (classification (string-ascii 32))
        (descriptors (list 8 (string-ascii 24)))
    )
    (let
        ((fresh-entity-ref (+ (var-get quantum-entity-sequence) u1)))

        (asserts! (and (> (len designation) u0) (< (len designation) u65)) FAULT-FORMAT-VIOLATION)
        (asserts! (and (> (len architect) u0) (< (len architect) u33)) FAULT-FORMAT-VIOLATION)
        (asserts! (and (> span-duration u0) (< span-duration u10000)) FAULT-BOUNDARY-EXCEEDED)
        (asserts! (and (> (len classification) u0) (< (len classification) u33)) FAULT-FORMAT-VIOLATION)
        (asserts! (validate-descriptor-collection descriptors) FAULT-FORMAT-VIOLATION)

        (map-insert entity-repository
            {entity-ref: fresh-entity-ref}
            {
                designation: designation,
                architect: architect,
                custodian: tx-sender,
                span-duration: span-duration,
                genesis-height: block-height,
                classification: classification,
                descriptors: descriptors
            }
        )

        (map-insert authorization-matrix
            {entity-ref: fresh-entity-ref, operator: tx-sender}
            {validated: true}
        )

        (var-set quantum-entity-sequence fresh-entity-ref)
        (ok fresh-entity-ref)
    )
)

(define-public (migrate-entity-custody (entity-ref uint) (successor principal))
    (let
        ((entity-info (unwrap! (map-get? entity-repository {entity-ref: entity-ref}) FAULT-ENTITY-MISSING)))

        (asserts! (verify-entity-presence entity-ref) FAULT-ENTITY-MISSING)
        (asserts! (is-eq (get custodian entity-info) tx-sender) FAULT-AUTHENTICATION-FAILED)

        (map-set entity-repository
            {entity-ref: entity-ref}
            (merge entity-info {custodian: successor})
        )
        (ok true)
    )
)

(define-public (revise-entity-attributes 
        (entity-ref uint) 
        (updated-designation (string-ascii 64)) 
        (updated-span uint) 
        (updated-classification (string-ascii 32)) 
        (updated-descriptors (list 8 (string-ascii 24)))
    )
    (let
        ((entity-info (unwrap! (map-get? entity-repository {entity-ref: entity-ref}) FAULT-ENTITY-MISSING)))

        (asserts! (verify-entity-presence entity-ref) FAULT-ENTITY-MISSING)
        (asserts! (is-eq (get custodian entity-info) tx-sender) FAULT-AUTHENTICATION-FAILED)
        (asserts! (and (> (len updated-designation) u0) (< (len updated-designation) u65)) FAULT-FORMAT-VIOLATION)
        (asserts! (and (> updated-span u0) (< updated-span u10000)) FAULT-BOUNDARY-EXCEEDED)
        (asserts! (and (> (len updated-classification) u0) (< (len updated-classification) u33)) FAULT-FORMAT-VIOLATION)
        (asserts! (validate-descriptor-collection updated-descriptors) FAULT-FORMAT-VIOLATION)

        (map-set entity-repository
            {entity-ref: entity-ref}
            (merge entity-info {
                designation: updated-designation,
                span-duration: updated-span,
                classification: updated-classification,
                descriptors: updated-descriptors
            })
        )
        (ok true)
    )
)

(define-public (integrate-realm-element 
        (collection-ref uint)
        (entity-ref uint)
    )
    (let
        ((collection-info (unwrap! (map-get? realm-collections {steward: tx-sender, collection-ref: collection-ref}) FAULT-ENTITY-MISSING))
         (entity-info (unwrap! (map-get? entity-repository {entity-ref: entity-ref}) FAULT-ENTITY-MISSING))
         (operator-clearance (default-to {validated: false} (map-get? authorization-matrix {entity-ref: entity-ref, operator: tx-sender}))))

        (asserts! (verify-entity-presence entity-ref) FAULT-ENTITY-MISSING)
        (asserts! (or 
                    (is-eq (get custodian entity-info) tx-sender)
                    (get validated operator-clearance)
                  ) 
                FAULT-UNAUTHORIZED-OPERATION)

        (asserts! (is-none (map-get? collection-elements {steward: tx-sender, collection-ref: collection-ref, entity-ref: entity-ref})) 
                 FAULT-DUPLICATE-ENTRY)

        (ok true)
    )
)

(define-public (authorize-entity-access 
        (entity-ref uint)
        (beneficiary principal)
    )
    (let
        ((entity-info (unwrap! (map-get? entity-repository {entity-ref: entity-ref}) FAULT-ENTITY-MISSING)))

        (asserts! (verify-entity-presence entity-ref) FAULT-ENTITY-MISSING)
        (asserts! (is-eq (get custodian entity-info) tx-sender) FAULT-AUTHENTICATION-FAILED)
        (asserts! (not (is-eq tx-sender beneficiary)) FAULT-FORMAT-VIOLATION)

        (asserts! (is-none (map-get? authorization-matrix {entity-ref: entity-ref, operator: beneficiary})) 
                 FAULT-DUPLICATE-ENTRY)

        (map-insert authorization-matrix
            {entity-ref: entity-ref, operator: beneficiary}
            {validated: true}
        )

        (map-insert grant-chronicles
            {entity-ref: entity-ref, issuer: tx-sender, recipient: beneficiary}
            {
                approval-height: block-height,
                withdrawal-height: u0,
                status-active: true
            }
        )

        (ok true)
    )
)

(define-public (withdraw-entity-access 
        (entity-ref uint)
        (beneficiary principal)
    )
    (let
        ((entity-info (unwrap! (map-get? entity-repository {entity-ref: entity-ref}) FAULT-ENTITY-MISSING))
         (grant-record (unwrap! (map-get? grant-chronicles {entity-ref: entity-ref, issuer: tx-sender, recipient: beneficiary}) FAULT-ENTITY-MISSING)))

        (asserts! (verify-entity-presence entity-ref) FAULT-ENTITY-MISSING)
        (asserts! (is-eq (get custodian entity-info) tx-sender) FAULT-AUTHENTICATION-FAILED)
        (asserts! (get status-active grant-record) FAULT-UNAUTHORIZED-OPERATION)

        (ok true)
    )
)

(define-public (record-entity-evaluation 
        (entity-ref uint)
        (score-value uint)
        (commentary (optional (string-ascii 256)))
    )
    (let
        ((entity-info (unwrap! (map-get? entity-repository {entity-ref: entity-ref}) FAULT-ENTITY-MISSING))
         (operator-clearance (default-to {validated: false} (map-get? authorization-matrix {entity-ref: entity-ref, operator: tx-sender})))
         (prior-evaluation (map-get? evaluation-records {entity-ref: entity-ref, evaluator: tx-sender})))

        (asserts! (verify-entity-presence entity-ref) FAULT-ENTITY-MISSING)
        (asserts! (or 
                    (is-eq (get custodian entity-info) tx-sender)
                    (get validated operator-clearance)
                  ) 
                FAULT-UNAUTHORIZED-OPERATION)
        (asserts! (and (>= score-value u1) (<= score-value u5)) FAULT-FORMAT-VIOLATION)

        (if (is-some commentary)
            (asserts! (and 
                        (> (len (default-to "" commentary)) u0) 
                        (< (len (default-to "" commentary)) u257)
                      ) 
                    FAULT-FORMAT-VIOLATION)
            true
        )

        (if (is-some prior-evaluation)
            (map-set evaluation-records
                {entity-ref: entity-ref, evaluator: tx-sender}
                {
                    score-value: score-value,
                    commentary: commentary,
                    update-height: block-height,
                    initial-height: (get initial-height (unwrap! prior-evaluation FAULT-ENTITY-MISSING))
                }
            )
            (map-insert evaluation-records
                {entity-ref: entity-ref, evaluator: tx-sender}
                {
                    score-value: score-value,
                    commentary: commentary,
                    update-height: block-height,
                    initial-height: block-height
                }
            )
        )

        (match (map-get? evaluation-aggregates {entity-ref: entity-ref})
            current-aggregates (map-set evaluation-aggregates
                {entity-ref: entity-ref}
                (merge current-aggregates {
                    review-quantity: (if (is-some prior-evaluation) 
                                        (get review-quantity current-aggregates) 
                                        (+ (get review-quantity current-aggregates) u1)),
                    recent-evaluation-height: block-height
                })
            )
            (map-insert evaluation-aggregates
                {entity-ref: entity-ref}
                {
                    review-quantity: u1,
                    recent-evaluation-height: block-height
                }
            )
        )

        (ok true)
    )
)

(define-public (construct-thematic-exhibition
        (title (string-ascii 64))
        (description (string-ascii 256))
        (concept (string-ascii 32))
        (seed-entities (list 20 uint))
        (open-participation bool)
    )
    (let
        ((fresh-exhibition-ref (+ (var-get exhibition-sequence) u1))
         (validated-entities (filter verify-entity-presence seed-entities)))

        (asserts! (and (> (len title) u0) (< (len title) u65)) FAULT-FORMAT-VIOLATION)
        (asserts! (and (> (len description) u0) (< (len description) u257)) FAULT-FORMAT-VIOLATION)
        (asserts! (and (> (len concept) u0) (< (len concept) u33)) FAULT-FORMAT-VIOLATION)

        (map-insert exhibition-members
            {exhibition-ref: fresh-exhibition-ref, member: tx-sender}
            {
                participation-status: true,
                join-height: block-height,
                founder-status: true
            }
        )

        (map integrate-exhibition-content (map format-entity-reference validated-entities))

        (var-set exhibition-sequence fresh-exhibition-ref)

        (ok fresh-exhibition-ref)
    )
)

