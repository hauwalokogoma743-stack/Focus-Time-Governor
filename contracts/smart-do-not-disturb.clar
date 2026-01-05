;; smart-do-not-disturb.clar
;; Focus-Time-Governor: smart do-not-disturb and emergency unlock

;; This contract manages a simple do-not-disturb (DND) gate for a single
;; owner. It tracks focus and calendar context, priority contacts, and
;; an emergency-unlock flow. There are no traits or cross-contract calls.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; constants
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_PRIORITY (err u101))
(define-constant ERR_NO_REQUEST (err u102))
(define-constant ERR_ALREADY_RESOLVED (err u103))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; data vars
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; The owner is the principal that deployed the contract. In Clarinet
;; tests this is easily controlled via the deployer address.
(define-data-var owner principal tx-sender)

;; Global DND flag
(define-data-var dnd-active bool false)

;; Approximate focus score, controlled by the owner. Higher means deeper focus.
(define-data-var focus-score int 0)

;; Simple calendar / busy context flag
(define-data-var is-busy bool false)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; data maps
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Registry of priority contacts allowed to reach the owner during DND.
;; Keyed by contact principal.
(define-map priority-contacts
  { contact: principal }
  { added-at: uint })

;; Emergency unlock requests from priority contacts.
;; Each contact has at most one open request at a time.
(define-map emergency-requests
  { requester: principal }
  { requested-at: uint, approved: bool, resolved: bool })

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; private helpers
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-private (is-owner (who principal))
  (is-eq who (var-get owner)))

(define-private (ensure-owner)
  (is-owner tx-sender))

(define-private (priority-exists (who principal))
  (is-some (map-get? priority-contacts { contact: who })))

(define-private (get-request (who principal))
  (map-get? emergency-requests { requester: who }))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; public admin functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-public (set-dnd (active bool))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (ok (var-set dnd-active active))))

(define-public (set-focus-score (score int))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    ;; Keep score in a reasonable range [-100, 100].
    (asserts! (>= score -100) ERR_UNAUTHORIZED)
    (asserts! (<= score 100) ERR_UNAUTHORIZED)
    (ok (var-set focus-score score))))

(define-public (set-busy (busy bool))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (ok (var-set is-busy busy))))

(define-public (add-priority-contact (contact principal))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (map-set priority-contacts
      { contact: contact }
      { added-at: u0 })
    (ok true)))

(define-public (remove-priority-contact (contact principal))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (map-delete priority-contacts { contact: contact })
    (ok true)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; public emergency unlock functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-public (request-emergency-unlock)
  (let ((caller tx-sender))
    (begin
      (asserts! (priority-exists caller) ERR_NOT_PRIORITY)
      (map-set emergency-requests
        { requester: caller }
        { requested-at: u0, approved: false, resolved: false })
      (ok true))))

(define-public (approve-emergency-unlock (who principal))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (match (get-request who)
      request
        (if (get resolved request)
            ERR_ALREADY_RESOLVED
            (begin
              (map-set emergency-requests
                { requester: who }
                { requested-at: (get requested-at request), approved: true, resolved: true })
              (ok true)))
      ;; no open request
      (err u102))))

(define-public (reject-emergency-unlock (who principal))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (match (get-request who)
      request
        (if (get resolved request)
            ERR_ALREADY_RESOLVED
            (begin
              (map-set emergency-requests
                { requester: who }
                { requested-at: (get requested-at request), approved: false, resolved: true })
              (ok true)))
      (err u102))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; public query / decision functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Returns true if the given principal may interrupt the owner under
;; the current DND, focus, and emergency state.
(define-read-only (can-interrupt (who principal))
  (let
    ((dnd (var-get dnd-active))
     (busy (var-get is-busy))
     (score (var-get focus-score))
     (priority (priority-exists who))
     (req-opt (get-request who)))
    (if (not dnd)
        ;; When DND is off, everyone can interrupt.
        true
        (let
          ((approved-emergency
             (match req-opt
               request (and (get approved request) (not (get resolved request)))
               false)))
          (or
            ;; Priority contacts can interrupt if focus is not extreme.
            (and priority (<= score 80))
            ;; Anyone with an open approved emergency unlock may interrupt.
            approved-emergency
            ;; If user is not busy and focus score is low, allow interruptions.
            (and (not busy) (<= score 20)))))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; read-only getters
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-read-only (get-owner)
  (ok (var-get owner)))

(define-read-only (get-focus-score)
  (ok (var-get focus-score)))

(define-read-only (get-dnd-active)
  (ok (var-get dnd-active)))

(define-read-only (get-is-busy)
  (ok (var-get is-busy)))

(define-read-only (get-priority-contact (who principal))
  (ok (map-get? priority-contacts { contact: who })))

(define-read-only (get-emergency-request (who principal))
  (ok (map-get? emergency-requests { requester: who })))
