;; Nature Education Coordinator
;; Manages outdoor education programs, educator certification, and conservation projects

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-unauthorized (err u402))
(define-constant err-invalid-input (err u403))
(define-constant err-program-full (err u404))
(define-constant err-not-certified (err u405))

;; Data Variables
(define-data-var program-counter uint u0)
(define-data-var project-counter uint u0)
(define-data-var curriculum-counter uint u0)

;; Data Maps

;; Educators
(define-map educators
  principal
  {
    certified: bool,
    specialization: (string-ascii 100),
    experience-years: uint,
    programs-led: uint,
    rating: uint,
    certified-at: uint
  }
)

;; Outdoor education programs
(define-map programs
  uint
  {
    name: (string-ascii 100),
    category: (string-ascii 50),
    educator: principal,
    max-participants: uint,
    enrolled: uint,
    location: (string-ascii 150),
    duration-hours: uint,
    age-group: (string-ascii 30),
    active: bool,
    created-at: uint
  }
)

;; Program participants
(define-map participants
  { program-id: uint, participant: principal }
  {
    enrolled-at: uint,
    attended: bool,
    completed: bool,
    certificate-earned: bool,
    feedback-rating: uint
  }
)

;; Conservation projects
(define-map conservation-projects
  uint
  {
    name: (string-ascii 100),
    description: (string-ascii 200),
    coordinator: principal,
    location: (string-ascii 150),
    target-volunteers: uint,
    current-volunteers: uint,
    impact-metric: (string-ascii 50),
    impact-value: uint,
    active: bool,
    created-at: uint
  }
)

;; Project volunteers
(define-map project-volunteers
  { project-id: uint, volunteer: principal }
  {
    joined-at: uint,
    hours-contributed: uint,
    tasks-completed: uint,
    active: bool
  }
)

;; Environmental curriculum
(define-map curriculum
  uint
  {
    title: (string-ascii 100),
    topic: (string-ascii 50),
    age-group: (string-ascii 30),
    creator: principal,
    duration-minutes: uint,
    learning-objectives: (string-ascii 200),
    materials-needed: (string-ascii 150),
    downloads: uint,
    created-at: uint
  }
)

;; Participant progress
(define-map participant-progress
  principal
  {
    programs-completed: uint,
    total-hours: uint,
    certificates-earned: uint,
    conservation-hours: uint,
    environmental-badges: uint
  }
)

;; Activity tracking
(define-map activities
  { program-id: uint, activity-type: (string-ascii 50) }
  {
    completed: bool,
    participants: uint,
    timestamp: uint
  }
)

;; Read-only functions

(define-read-only (get-educator (educator principal))
  (map-get? educators educator)
)

(define-read-only (get-program (program-id uint))
  (map-get? programs program-id)
)

(define-read-only (get-project (project-id uint))
  (map-get? conservation-projects project-id)
)

(define-read-only (get-curriculum (curriculum-id uint))
  (map-get? curriculum curriculum-id)
)

(define-read-only (get-participant-info (program-id uint) (participant principal))
  (map-get? participants { program-id: program-id, participant: participant })
)

(define-read-only (is-certified-educator (educator principal))
  (match (map-get? educators educator)
    educator-data (get certified educator-data)
    false
  )
)

(define-read-only (get-participant-progress (participant principal))
  (map-get? participant-progress participant)
)

;; Public functions

;; Register as educator
(define-public (register-educator
  (specialization (string-ascii 100))
  (experience-years uint)
)
  (begin
    (asserts! (> experience-years u0) err-invalid-input)
    (ok (map-set educators tx-sender
      {
        certified: true,
        specialization: specialization,
        experience-years: experience-years,
        programs-led: u0,
        rating: u50,
        certified-at: stacks-block-height
      }
    ))
  )
)

;; Create outdoor program
(define-public (create-program
  (name (string-ascii 100))
  (category (string-ascii 50))
  (max-participants uint)
  (location (string-ascii 150))
  (duration-hours uint)
  (age-group (string-ascii 30))
)
  (let
    (
      (program-id (+ (var-get program-counter) u1))
    )
    (asserts! (is-certified-educator tx-sender) err-not-certified)
    (asserts! (> max-participants u0) err-invalid-input)
    (var-set program-counter program-id)
    (ok (map-set programs program-id
      {
        name: name,
        category: category,
        educator: tx-sender,
        max-participants: max-participants,
        enrolled: u0,
        location: location,
        duration-hours: duration-hours,
        age-group: age-group,
        active: true,
        created-at: stacks-block-height
      }
    ))
  )
)

;; Enroll in program
(define-public (enroll-program (program-id uint))
  (let
    (
      (program (unwrap! (map-get? programs program-id) err-not-found))
    )
    (asserts! (< (get enrolled program) (get max-participants program)) err-program-full)
    (map-set participants
      { program-id: program-id, participant: tx-sender }
      {
        enrolled-at: stacks-block-height,
        attended: false,
        completed: false,
        certificate-earned: false,
        feedback-rating: u0
      }
    )
    (ok (map-set programs program-id
      (merge program { enrolled: (+ (get enrolled program) u1) })
    ))
  )
)

;; Mark program attendance
(define-public (mark-attendance (program-id uint) (participant principal))
  (let
    (
      (program (unwrap! (map-get? programs program-id) err-not-found))
      (participant-data (unwrap! (map-get? participants { program-id: program-id, participant: participant }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get educator program)) err-unauthorized)
    (ok (map-set participants
      { program-id: program-id, participant: participant }
      (merge participant-data { attended: true })
    ))
  )
)

;; Complete program
(define-public (complete-program (program-id uint))
  (let
    (
      (participant-data (unwrap! (map-get? participants { program-id: program-id, participant: tx-sender }) err-not-found))
      (program (unwrap! (map-get? programs program-id) err-not-found))
      (progress (default-to
        { programs-completed: u0, total-hours: u0, certificates-earned: u0, conservation-hours: u0, environmental-badges: u0 }
        (map-get? participant-progress tx-sender)
      ))
    )
    (asserts! (get attended participant-data) err-unauthorized)
    (map-set participants
      { program-id: program-id, participant: tx-sender }
      (merge participant-data { completed: true, certificate-earned: true })
    )
    (ok (map-set participant-progress tx-sender
      {
        programs-completed: (+ (get programs-completed progress) u1),
        total-hours: (+ (get total-hours progress) (get duration-hours program)),
        certificates-earned: (+ (get certificates-earned progress) u1),
        conservation-hours: (get conservation-hours progress),
        environmental-badges: (get environmental-badges progress)
      }
    ))
  )
)

;; Create conservation project
(define-public (create-conservation-project
  (name (string-ascii 100))
  (description (string-ascii 200))
  (location (string-ascii 150))
  (target-volunteers uint)
  (impact-metric (string-ascii 50))
)
  (let
    (
      (project-id (+ (var-get project-counter) u1))
    )
    (asserts! (> target-volunteers u0) err-invalid-input)
    (var-set project-counter project-id)
    (ok (map-set conservation-projects project-id
      {
        name: name,
        description: description,
        coordinator: tx-sender,
        location: location,
        target-volunteers: target-volunteers,
        current-volunteers: u0,
        impact-metric: impact-metric,
        impact-value: u0,
        active: true,
        created-at: stacks-block-height
      }
    ))
  )
)

;; Join conservation project
(define-public (join-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? conservation-projects project-id) err-not-found))
    )
    (map-set project-volunteers
      { project-id: project-id, volunteer: tx-sender }
      {
        joined-at: stacks-block-height,
        hours-contributed: u0,
        tasks-completed: u0,
        active: true
      }
    )
    (ok (map-set conservation-projects project-id
      (merge project { current-volunteers: (+ (get current-volunteers project) u1) })
    ))
  )
)

;; Log volunteer hours
(define-public (log-volunteer-hours (project-id uint) (hours uint))
  (let
    (
      (volunteer-data (unwrap! (map-get? project-volunteers { project-id: project-id, volunteer: tx-sender }) err-not-found))
      (progress (default-to
        { programs-completed: u0, total-hours: u0, certificates-earned: u0, conservation-hours: u0, environmental-badges: u0 }
        (map-get? participant-progress tx-sender)
      ))
    )
    (map-set project-volunteers
      { project-id: project-id, volunteer: tx-sender }
      (merge volunteer-data { hours-contributed: (+ (get hours-contributed volunteer-data) hours) })
    )
    (ok (map-set participant-progress tx-sender
      (merge progress { conservation-hours: (+ (get conservation-hours progress) hours) })
    ))
  )
)

;; Add curriculum
(define-public (add-curriculum
  (title (string-ascii 100))
  (topic (string-ascii 50))
  (age-group (string-ascii 30))
  (duration-minutes uint)
  (learning-objectives (string-ascii 200))
  (materials-needed (string-ascii 150))
)
  (let
    (
      (curriculum-id (+ (var-get curriculum-counter) u1))
    )
    (asserts! (is-certified-educator tx-sender) err-not-certified)
    (var-set curriculum-counter curriculum-id)
    (ok (map-set curriculum curriculum-id
      {
        title: title,
        topic: topic,
        age-group: age-group,
        creator: tx-sender,
        duration-minutes: duration-minutes,
        learning-objectives: learning-objectives,
        materials-needed: materials-needed,
        downloads: u0,
        created-at: stacks-block-height
      }
    ))
  )
)

;; Download curriculum
(define-public (download-curriculum (curriculum-id uint))
  (let
    (
      (curr (unwrap! (map-get? curriculum curriculum-id) err-not-found))
    )
    (ok (map-set curriculum curriculum-id
      (merge curr { downloads: (+ (get downloads curr) u1) })
    ))
  )
)

;; Update project impact
(define-public (update-impact (project-id uint) (impact-value uint))
  (let
    (
      (project (unwrap! (map-get? conservation-projects project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get coordinator project)) err-unauthorized)
    (ok (map-set conservation-projects project-id
      (merge project { impact-value: impact-value })
    ))
  )
)

