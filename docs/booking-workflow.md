# Booking workflow audit

## Existing data and request flow

### Customer-created regular booking

```text
CreateBookingScreen
  -> BookingViewModel
  -> BookingRepository / BookingRepositoryImpl
  -> BookingFirestoreService.createBooking
  -> Firestore bookings/{bookingId} (customer-owned pending document)
  -> BookingViewModel.dispatchBooking
  -> POST /api/bookings/dispatch (Firebase ID token)
  -> booking_dispatch_service.js (trusted matching and assignment)
  -> Firestore booking offer fields and technician notification
  -> technician offer stream (authenticated API polling)
  -> POST /api/bookings/accept or /decline
  -> Firestore transaction and customer/technician booking streams
```

Booking creation and participant reads use Firestore directly. Dispatch,
availability, accept/decline, reschedule, cancel, conflict reporting,
proposal responses, job start, completion submission/confirmation, and dispute
reporting use the authenticated Express API. The API uses Firebase Admin and
must independently check ownership, assignment, technician approval, and
valid state transitions.

### Additional charges

```text
Technician job details
  -> AdditionalChargeRepository
  -> AdditionalChargeFirestoreService
  -> POST /api/additional-charges/request|respond|cancel
  -> additional_charge_service.js (trusted transaction)
  -> Firestore additional_charge_requests (read-only participant streams)
  -> customer/technician charge panel
```

Charge records have independent `pending`, `approved`, `rejected`, and
`cancelled` states. Request, decision, and cancellation operations notify the
other participant. Only approved charges are included in the trusted
completion-payment calculation; technician completion submission is blocked
while a charge is pending.

### Scheduling

Technicians report conflicts through `POST /api/bookings/conflict`. Customers
can accept or reject the proposal through
`POST /api/bookings/conflict/respond`, choose a different time through the
reschedule endpoint, or cancel. Accepting a proposal rechecks technician
eligibility and slot availability in a trusted transaction, reserves the new
slot, releases the old slot, and updates the booking. Rejecting leaves the
original appointment unchanged. Each report receives a unique
`scheduling_conflicts` document ID; prior reports remain available to both
participants as scheduling history.

### Notifications and rules

The API's existing notification service writes in-app notification documents
and optionally sends Firebase Cloud Messaging. Booking acceptance, conflict,
rescheduling, cancellation, charge decisions, job start, completion submission
and confirmation, disputes, and proposal decisions use it. Push delivery
depends on configured FCM credentials and has not been verified end to end.

Client booking updates, slot reservation writes, and additional-charge writes
are denied by `security/firestore.rules.proposed`; trusted API transactions
perform those writes. Booking creation and participant reads remain client
operations subject to rules. No Cloud Functions or scheduled reminders are
assumed.

## Observed regular-booking states

| State/data | Current meaning |
| --- | --- |
| `pending` | Customer-created booking eligible for dispatch. |
| `assigned` | Legacy offer/assignment state; technician can accept it. |
| `accepted` | Technician accepted and the slot is reserved. |
| `in_progress` | Set by the assigned technician through `POST /api/bookings/start`. |
| `rescheduled` | Unassigned booking ready for redispatch after rescheduling. |
| `completion_pending_customer` | Technician submitted completion; customer must confirm or report a problem. |
| `completed` | Both technician and customer completion confirmations are recorded. |
| `disputed` | Customer reported a problem after technician completion; technician is notified. |
| `cancelled` | Customer cancellation; the API releases the reservation. |
| Declined offer | Tracked on the booking's declined-technician list; not a terminal booking status. |

## Booking transition table

The implementation should preserve the separate emergency lifecycle and keep
charge and scheduling decisions outside the main booking status.

| Actor | From | Action | To |
| --- | --- | --- | --- |
| Customer/system | `pending` or `rescheduled` | Dispatch/offer | Booking remains offerable; offer state is recorded separately. |
| Offered technician | Offerable | Accept | `accepted` |
| Offered technician | Offerable | Decline | Booking remains offerable; technician is excluded from that offer. |
| Assigned technician | `accepted` | Start service | `in_progress` |
| Assigned technician | `in_progress` | Submit completion | `completion_pending_customer` |
| Booking customer | `completion_pending_customer` | Confirm work | `completed` |
| Booking customer | `completion_pending_customer` | Raise problem | `disputed` |
| Booking customer | Eligible nonterminal state | Cancel | `cancelled` |

Scheduling conflict states remain independent:
`pending_customer_response` -> `rescheduled` or `rejected`; cancellation records
`cancelled`. Additional charges remain independent:
`pending` -> `approved`, `rejected`, or technician `cancelled`.

## Infrastructure constraints

- Firebase Authentication ID tokens protect API endpoints; Firebase Admin
  bypasses Firestore rules, so every API mutation needs explicit authorization.
- Existing Render API is the trusted transaction host. No Cloud Function,
  Blaze-only feature, client-side price authority, or scheduled reminder is
  required by this design.
- Automatic reminders for unanswered proposals remain unsupported without a
  reliable scheduled backend. An in-app pending-action state is supportable.
- No production Firestore data should be modified for tests.
